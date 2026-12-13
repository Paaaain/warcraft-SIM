-- sim/modules/lpeglabel.lua — 纯 Lua 的 LPeg / lpeglabel 子集实现（Lua 5.3，无 C 库）
--
-- 背景：
--   真实平台用 C 扩展 lpeglabel.dll 提供 LPeg（带标签失败）能力；本地虚拟机不能加载
--   原生库，所以这里用纯 Lua 写一个 PEG 解释器子集，让依赖 LPeg 的地图脚本（典型：
--   Lua-Frame 的 engine/override/string.lua 颜色标记解析、utility/tool/json.lua）真正
--   能够匹配，而不是拿到空实现后报 “attempt to perform arithmetic on a table value”。
--
-- 支持面（与 LPeg 1.x / lpeglabel 对齐的部分）：
--   * 构造器：P / R / S / V / B / C / Carg / Cb / Cc / Cf / Cg / Cmt / Cp / Cs / Ct / T
--   * 运算：A * B（序列）、A + B（有序选择）、A - B（差集/前瞻取差）、A ^ n（重复）、
--           A / action（替换捕获）、#A（and 前瞻）、-A（not 前瞻）、A % func（累加捕获）
--   * lpeg.match(pat, s, init, ...) 与 pat:match(s, init, ...)：
--       - 成功且无捕获 → 返回结束位置（1 基，指向最后一个匹配字符的下一个位置）；
--       - 成功有捕获   → 返回捕获值（多个捕获展开成多返回值）；
--       - 普通失败     → 返回 nil, 'fail', 最远失败位置（lpeglabel 语义）；
--       - T(label)     → 抛出标签失败，返回 nil, label, 抛出位置。
--   * P{...} 递归语法：表[1] 是起始规则名（字符串）或模式本身，V(name) 引用规则。
--   * locale() / setmaxstack() / version() / type() 等无害辅助接口。
--
-- 与真实 lpeglabel 的差异（完整清单见文件末尾 DIFFERENCES 注释）：
--   1) 标签的“恢复规则”未实现：语法表里与 label 同名的规则不会被当作恢复规则，
--      标签一律向外抛出（Lua-Frame 的用法不依赖恢复规则）；
--   2) 捕获采用“边匹配边求值”，函数捕获可能在后续匹配失败时也被调用（LPeg 未定义
--      求值时机，这里更积极）；% 累加捕获只覆盖常见序列/重复场景；
--   3) 纯 Lua 性能远低于 C 版；pattern 是 table 不是 userdata（type(p) == 'table'）；
--   4) 可空重复（如 P('')^0）会主动终止，真实 LPeg 视为非法循环；
--   5) version 按本项目 data/meta/lpeglabel.lua 的声明实现为函数（真实 lpeg 是字符串）。
local M = {}

---@param ctx table 模拟器上下文
---@param api table API 实例
---@return table lpeg 模块表
function M.new(ctx, api)
    -- 常用标准库函数本地化（模式匹配是热点路径，减少全局查找）
    local type, select, error, tostring = type, select, error, tostring
    local getmetatable, setmetatable, rawset = getmetatable, setmetatable, rawset
    local str_sub, str_byte = string.sub, string.byte
    local tbl_pack, tbl_unpack = table.pack, table.unpack
    local tbl_concat = table.concat
    local math_huge = math.huge

    local FAIL_LABEL = 'fail'          -- 普通失败时返回的标签（lpeglabel 约定）

    --[[ ===================================================================
         一、模式节点
         ------------------------------------------------------------------
         每个模式都是一个带 PAT_MT 元表的 table：
           { kind = '节点类型', ... }
         match 时按 kind 分派到 MATCH[kind]，成功返回 (新位置, 捕获列表)，
         普通失败返回 nil（并记录最远失败位置 st.fail），
         标签失败返回 nil 并把 st.throw_label / st.throw_pos 置位后整体上抛。
    =================================================================== ]]

    local PAT = {}                                 -- 模式方法表
    local PAT_MT = { __index = PAT, __name = 'lpeg.pattern' }

    --- 创建一个模式节点
    local function node(kind, fields)
        local n = { kind = kind }
        if fields then
            for k, v in pairs(fields) do n[k] = v end
        end
        return setmetatable(n, PAT_MT)
    end

    -- 空模式 / 恒失败模式（单例，可安全共享；语法绑定遍历时跳过无子节点者）
    local EMPTY = node('empty')
    local FAILN = node('failnode')

    -- 前向声明（这些函数之间互相引用）
    local m                 -- 匹配分派：m(node, st, pos, caps_ctx)
    local to_pattern        -- 任意值 -> 模式节点
    local fixed_length      -- 模式固定长度（lpeg.B 用），无法确定时返回 nil
    local do_match          -- 顶层匹配实现
    local new_grammar       -- P{table} 语法
    local match_acc         -- 累加捕获（%），序列/重复匹配器会调用

    --[[ ===================================================================
         二、捕获与辅助工具
    =================================================================== ]]

    --- 创建一个捕获项
    -- 捕获项字段：
    --   start/finish  该捕获对应的子串区间（1 基，finish 为开区间；值捕获 start==finish）
    --   values        捕获值数组；n 为有效值个数（允许中间出现 nil）
    --   key           命名的 Cg 分组名（非 nil 表示命名分组）
    local function newcap(startp, endp, values, n, key)
        return {
            start = startp,
            finish = endp,
            values = values,
            n = n or #values,
            key = key,
        }
    end

    --- 把子匹配返回的捕获列表追加到目标列表（返回新列表或原列表）
    local function append_caps(dst, src)
        if not src or #src == 0 then return dst end
        if not dst then dst = {} end
        local dn = #dst
        for i = 1, #src do
            dn = dn + 1
            dst[dn] = src[i]
        end
        return dst
    end

    --- 收集捕获列表里的值（默认跳过命名分组，和 LPeg “命名分组通常不产出值”一致）
    local function gather(caps, include_named)
        local vals, n = {}, 0
        if caps then
            for i = 1, #caps do
                local c = caps[i]
                if include_named or c.key == nil then
                    local cv, cn = c.values, c.n
                    for j = 1, cn do
                        n = n + 1
                        vals[n] = cv[j]
                    end
                end
            end
        end
        return vals, n
    end

    --- 值转换为字符串（Cs 替换捕获 / 字符串捕获模板用）
    --- 任务约定：数字转字符串；其它类型给出明确错误，而不是静默拼接。
    local function value_to_string(v, where)
        local tv = type(v)
        if tv == 'string' then return v end
        if tv == 'number' then return tostring(v) end
        error(('lpeg.%s：替换值必须是字符串或数字，实际是 %s'):format(where, tv), 0)
    end

    --- Cs 替换捕获：用内部捕获值替换它们匹配到的子串，拼出最终字符串
    --- 与 LPeg 一致：每个内部捕获只取“第一个值”做替换，没有值的捕获保留原文。
    local function substitute(st, startp, endp, caps)
        local pieces = {}
        local cursor = startp
        if caps then
            for i = 1, #caps do
                local c = caps[i]
                -- 只有带值、按顺序、且未被外层捕获覆盖的捕获才做替换
                if c.key == nil and c.n > 0 and c.start >= cursor and c.finish <= endp then
                    if c.start > cursor then
                        pieces[#pieces + 1] = str_sub(st.s, cursor, c.start - 1)
                    end
                    pieces[#pieces + 1] = value_to_string(c.values[1], 'Cs')
                    cursor = c.finish
                end
            end
        end
        if cursor <= endp then
            pieces[#pieces + 1] = str_sub(st.s, cursor, endp - 1)
        end
        return tbl_concat(pieces)
    end

    --- 记录最远失败位置，并返回 nil（普通失败）
    local function fail_at(st, pos)
        if pos > st.fail then st.fail = pos end
        return nil
    end

    --- 抛出标签失败（lpeglabel.T）：整体上抛，直到 match 顶层
    local function throw_at(st, label, pos)
        st.throw_label = label
        st.throw_pos = pos
        return nil
    end

    --- 在“前瞻/谓词”语义下运行子模式：
    --- 谓词内的标签失败不向外传播（lpeglabel 约定），视为子模式失败。
    --- 同时回滚 Cg 命名分组记录，保证谓词不产生捕获。
    local function run_predicate(st, body, pos)
        local saved_glen = st.glen
        local saved_label, saved_pos = st.throw_label, st.throw_pos
        st.throw_label, st.throw_pos = nil, nil
        local p2 = m(body, st, pos)
        local threw = st.throw_label ~= nil
        st.throw_label, st.throw_pos = saved_label, saved_pos
        st.glen = saved_glen
        if threw then return nil end
        return p2
    end

    --[[ ===================================================================
         三、语法表（P{...}）与任意值转模式
    =================================================================== ]]

    --- 遍历模式的直接子模式（用于绑定 V() 引用）
    local function each_child(n, fn)
        local k = n.kind
        if k == 'seq' or k == 'choice' then
            local items = n.items
            for i = 1, #items do fn(items[i]) end
        elseif k == 'diff' then
            fn(n.a); fn(n.b)
        elseif k == 'rep' or k == 'and_pred' or k == 'not_pred' or k == 'behind'
            or k == 'cap_c' or k == 'cap_cs' or k == 'cap_ct'
            or k == 'cap_cg' or k == 'cap_cf' or k == 'cap_cmt'
            or k == 'cap_action' or k == 'cap_acc' then
            fn(n.body)
        end
    end

    --- 把语法规则里所有尚未绑定的 V() 引用绑定到该语法
    local function bind_refs(grammar, rule, seen)
        if type(rule) ~= 'table' then return end
        if seen[rule] then return end
        seen[rule] = true
        if rule.kind == 'ref' then
            rule.grammar = grammar
            return
        end
        -- 嵌套语法在它自己的 P{} 里已经完成绑定，不再改写
        if rule.kind == 'grammar' then return end
        each_child(rule, function(child) bind_refs(grammar, child, seen) end)
    end

    --- 构造语法：表[1] 为起始规则名（字符串）或起始规则模式
    new_grammar = function(tbl)
        local initial_spec = tbl[1]
        if initial_spec == nil then
            error('lpeg.P：语法表缺少起始规则（表[1] 必须是规则名或模式）', 0)
        end
        local g = node('grammar', { rules = {} })
        local rules = g.rules
        if type(initial_spec) == 'string' then
            g.initial_key = initial_spec
        else
            rules[1] = to_pattern(initial_spec)
            g.initial_key = 1
        end
        for k, v in pairs(tbl) do
            if k ~= 1 then
                local tk = type(k)
                if tk ~= 'string' and tk ~= 'number' then
                    error(('lpeg.P：语法规则名只能是字符串或数字，实际是 %s'):format(tk), 0)
                end
                rules[k] = to_pattern(v)
            end
        end
        local initial = rules[g.initial_key]
        if initial == nil then
            error(('lpeg.P：语法缺少起始规则 %q'):format(tostring(g.initial_key)), 0)
        end
        g.initial = initial
        local seen = {}
        for _, rule in pairs(rules) do bind_refs(g, rule, seen) end
        return g
    end

    --- 数字模式：n>=0 匹配 n 个任意字符；n<0 表示“剩余字符不足 |n| 个”（即 -P(|n|)）
    local function number_node(v)
        if v ~= v or v == math_huge or v == -math_huge then
            error('lpeg.P：数字参数必须是有限整数', 0)
        end
        if v % 1 ~= 0 then
            error('lpeg.P：数字参数必须是整数', 0)
        end
        v = v // 1
        if v == 0 then return EMPTY end
        if v > 0 then return node('anyn', { n = v }) end
        return node('neg_n', { n = -v })
    end

    --- 任意值 -> 模式节点（LPeg.P 的转换规则）
    function to_pattern(v)
        local tv = type(v)
        if tv == 'table' then
            if getmetatable(v) == PAT_MT then return v end
            return new_grammar(v)               -- 表 -> 语法
        elseif tv == 'string' then
            if #v == 0 then return EMPTY end
            return node('lit', { s = v })       -- 字符串 -> 字面量
        elseif tv == 'number' then
            return number_node(v)
        elseif tv == 'boolean' then
            return v and EMPTY or FAILN         -- 布尔 -> 恒成功 / 恒失败
        elseif tv == 'function' then
            -- 函数 -> 空串上的 match-time 捕获（LPeg.P(function) 语义）
            return node('cap_cmt', { body = EMPTY, func = v })
        end
        error(('lpeg：无法把 %s 转换为模式'):format(tv), 0)
    end

    --- 计算模式固定长度（只用于 lpeg.B；无法确定返回 nil）
    function fixed_length(n)
        local k = n.kind
        if k == 'lit' then return #n.s
        elseif k == 'empty' or k == 'cap_cp' or k == 'cap_carg' or k == 'cap_cc' then
            return 0
        elseif k == 'anyn' then return n.n
        elseif k == 'set' or k == 'range' then return 1
        elseif k == 'and_pred' or k == 'not_pred' or k == 'behind' then return 0
        elseif k == 'seq' then
            local total = 0
            local items = n.items
            for i = 1, #items do
                local l = fixed_length(items[i])
                if l == nil then return nil end
                total = total + l
            end
            return total
        elseif k == 'choice' then
            local len
            local items = n.items
            for i = 1, #items do
                local l = fixed_length(items[i])
                if l == nil then return nil end
                if len == nil then
                    len = l
                elseif len ~= l then
                    return nil
                end
            end
            return len
        elseif k == 'cap_c' or k == 'cap_cs' or k == 'cap_ct' or k == 'cap_cg'
            or k == 'cap_cf' or k == 'cap_cmt' or k == 'cap_action' then
            return fixed_length(n.body)
        end
        return nil
    end

    --[[ ===================================================================
         四、运算符（模式元方法）
    =================================================================== ]]

    --- 序列（顺带把嵌套的 seq 拉平，降低匹配递归深度）
    local function make_seq(a, b)
        local items = {}
        local function push(p)
            if p.kind == 'seq' then
                local sub = p.items
                for i = 1, #sub do items[#items + 1] = sub[i] end
            else
                items[#items + 1] = p
            end
        end
        push(to_pattern(a))
        push(to_pattern(b))
        return node('seq', { items = items })
    end

    --- 有序选择（同样拉平嵌套 choice；保持从左到右的优先级）
    local function make_choice(a, b)
        local items = {}
        local function push(p)
            if p.kind == 'choice' then
                local sub = p.items
                for i = 1, #sub do items[#items + 1] = sub[i] end
            else
                items[#items + 1] = p
            end
        end
        push(to_pattern(a))
        push(to_pattern(b))
        return node('choice', { items = items })
    end

    PAT_MT.__mul = function(a, b) return make_seq(a, b) end
    PAT_MT.__add = function(a, b) return make_choice(a, b) end
    PAT_MT.__sub = function(a, b)
        return node('diff', { a = to_pattern(a), b = to_pattern(b) })
    end
    PAT_MT.__pow = function(a, n)
        if type(n) ~= 'number' or n % 1 ~= 0 then
            error('lpeg：重复次数必须是整数', 2)
        end
        n = n // 1
        local body = to_pattern(a)
        if n >= 0 then
            return node('rep', { body = body, minrep = n, maxrep = nil })
        end
        return node('rep', { body = body, minrep = 0, maxrep = -n })
    end
    PAT_MT.__unm = function(a) return node('not_pred', { body = to_pattern(a) }) end
    PAT_MT.__len = function(a) return node('and_pred', { body = to_pattern(a) }) end

    --- A / 右侧：函数捕获、字符串捕获、编号捕获、查表捕获
    PAT_MT.__div = function(a, b)
        local body = to_pattern(a)
        local tb = type(b)
        if tb == 'function' then
            return node('cap_action', { body = body, mode = 'func', target = b })
        elseif tb == 'string' then
            return node('cap_action', { body = body, mode = 'string', target = b })
        elseif tb == 'number' then
            if b % 1 ~= 0 then
                error('lpeg：编号捕获（p / n）的 n 必须是整数', 2)
            end
            return node('cap_action', { body = body, mode = 'number', target = b // 1 })
        elseif tb == 'table' then
            if getmetatable(b) == PAT_MT then
                error('lpeg：/ 右侧不能是模式（真实 lpeglabel 也不支持）', 2)
            end
            return node('cap_action', { body = body, mode = 'table', target = b })
        end
        error('lpeg：/ 右侧必须是函数、字符串、数字或表', 2)
    end

    --- A % func：累加捕获（把前一个捕获值作为第一个参数传入 func）
    PAT_MT.__mod = function(a, b)
        if type(b) ~= 'function' then
            error('lpeg：% 右侧必须是函数', 2)
        end
        return node('cap_acc', { body = to_pattern(a), func = b })
    end

    PAT_MT.__tostring = function() return 'pattern' end

    --[[ ===================================================================
         五、捕获构造器
    =================================================================== ]]

    --- 普通捕获：外层捕获值 + 内部捕获值（LPeg 文档：C 的捕获在前，内部捕获随后）
    local function cap_c(p) return node('cap_c', { body = to_pattern(p) }) end
    local function cap_cs(p) return node('cap_cs', { body = to_pattern(p) }) end
    local function cap_ct(p) return node('cap_ct', { body = to_pattern(p) }) end

    --[[ ===================================================================
         六、匹配器
    =================================================================== ]]

    local MATCH = {}

    ---------------------------------------------------------------------
    -- 基础模式
    ---------------------------------------------------------------------
    MATCH.empty = function(node_, st, pos) return pos end

    MATCH.failnode = function(node_, st, pos) return fail_at(st, pos) end

    MATCH.lit = function(node_, st, pos)
        local lit = node_.s
        local len = #lit
        if pos + len - 1 <= st.len and str_sub(st.s, pos, pos + len - 1) == lit then
            return pos + len
        end
        return fail_at(st, pos)
    end

    MATCH.anyn = function(node_, st, pos)
        local n = node_.n
        if pos + n - 1 <= st.len then return pos + n end
        -- 字符不足：把失败位置记到串尾之后（最远失败位置更符合直觉）
        return fail_at(st, st.len + 1)
    end

    MATCH.neg_n = function(node_, st, pos)
        -- P(-n)：剩余字符不足 n 个才成功（等价 -P(n)）
        if st.len - pos + 1 < node_.n then return pos end
        return fail_at(st, pos)
    end

    MATCH.set = function(node_, st, pos)
        local b = str_byte(st.s, pos)
        if b ~= nil and node_.set[b] then return pos + 1 end
        return fail_at(st, pos)
    end

    MATCH.range = function(node_, st, pos)
        local b = str_byte(st.s, pos)
        if b ~= nil then
            local ranges = node_.ranges
            for i = 1, #ranges do
                local r = ranges[i]
                if b >= r[1] and b <= r[2] then return pos + 1 end
            end
        end
        return fail_at(st, pos)
    end

    ---------------------------------------------------------------------
    -- 组合模式
    ---------------------------------------------------------------------
    MATCH.seq = function(node_, st, pos, caps_ctx)
        local items = node_.items
        local out
        for i = 1, #items do
            local item = items[i]
            if item.kind == 'cap_acc' then
                local p2 = match_acc(item, st, pos, out or caps_ctx)
                if not p2 then return nil end
                pos = p2
            else
                -- 把当前捕获上下文传下去：嵌套重复里的 % 累加捕获要能找到
                -- “前一个捕获值”（LPeg 的常见写法 number * ("," * number % add)^0）
                local p2, caps = m(item, st, pos, out)
                if not p2 then return nil end
                out = append_caps(out, caps)
                pos = p2
            end
        end
        return pos, out
    end

    MATCH.choice = function(node_, st, pos, caps_ctx)
        local items = node_.items
        for i = 1, #items do
            local saved_glen = st.glen
            local p2, caps = m(items[i], st, pos, caps_ctx)
            if p2 then return p2, caps end
            -- 标签失败不被有序选择捕获，直接上抛（lpeglabel 语义）
            if st.throw_label ~= nil then return nil end
            st.glen = saved_glen               -- 回滚失败分支里的命名分组
        end
        return nil
    end

    MATCH.diff = function(node_, st, pos)
        -- A - B 等价于 !B A：B 里的标签失败按谓词规则吞掉
        if run_predicate(st, node_.b, pos) then return fail_at(st, pos) end
        return m(node_.a, st, pos)
    end

    MATCH.and_pred = function(node_, st, pos)
        if run_predicate(st, node_.body, pos) then return pos end
        return fail_at(st, pos)
    end

    MATCH.not_pred = function(node_, st, pos)
        if run_predicate(st, node_.body, pos) then return fail_at(st, pos) end
        return pos
    end

    MATCH.behind = function(node_, st, pos)
        local startp = pos - node_.len
        if startp < 1 then return fail_at(st, pos) end
        local p2 = run_predicate(st, node_.body, startp)
        if p2 ~= nil and p2 == pos then return pos end
        return fail_at(st, pos)
    end

    MATCH.rep = function(node_, st, pos, caps_ctx)
        local out
        local acc_ctx = caps_ctx                -- % 累加捕获可用的外层捕获上下文
        local count = 0
        local minrep, maxrep = node_.minrep, node_.maxrep
        -- 必选部分：p^n（n>=0）的 n 次
        while count < minrep do
            local p2, caps = m(node_.body, st, pos, out or acc_ctx)
            if not p2 then return nil end        -- 普通失败/标签失败都整体失败
            out = append_caps(out, caps)
            pos = p2
            count = count + 1
        end
        -- 可选部分：贪婪匹配，不回溯
        while maxrep == nil or count < maxrep do
            local saved_glen = st.glen
            local p2, caps = m(node_.body, st, pos, out or acc_ctx)
            if not p2 then
                st.glen = saved_glen             -- 回滚本轮失败产生的命名分组
                if st.throw_label ~= nil then return nil end
                break
            end
            if p2 == pos then
                -- 空匹配保护：真实 LPeg 会视为非法循环；这里最多再收一轮捕获就停止
                out = append_caps(out, caps)
                break
            end
            out = append_caps(out, caps)
            pos = p2
            count = count + 1
        end
        return pos, out
    end

    MATCH.throw = function(node_, st, pos)
        return throw_at(st, node_.label, pos)
    end

    MATCH.grammar = function(node_, st, pos)
        return m(node_.initial, st, pos)
    end

    MATCH.ref = function(node_, st, pos)
        local g = node_.grammar
        if not g then
            error('lpeg.V：该引用没有绑定语法表（V() 必须出现在 P{...} 内）', 0)
        end
        local rule = g.rules[node_.key]
        if rule == nil then
            error(('lpeg.V：语法中没有规则 %q'):format(tostring(node_.key)), 0)
        end
        return m(rule, st, pos)
    end

    ---------------------------------------------------------------------
    -- 捕获模式
    ---------------------------------------------------------------------
    MATCH.cap_c = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local own = newcap(pos, p2, { str_sub(st.s, pos, p2 - 1) }, 1)
        if caps then
            local out = { own }
            for i = 1, #caps do out[#out + 1] = caps[i] end
            return p2, out
        end
        return p2, { own }
    end

    MATCH.cap_cs = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local str = substitute(st, pos, p2, caps)
        return p2, { newcap(pos, p2, { str }, 1) }
    end

    MATCH.cap_ct = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local t = {}
        local idx = 0
        if caps then
            for i = 1, #caps do
                local c = caps[i]
                if c.key ~= nil then
                    rawset(t, c.key, c.values[1])       -- 命名分组：取第一个值
                else
                    local cv, cn = c.values, c.n
                    for j = 1, cn do
                        idx = idx + 1
                        rawset(t, idx, cv[j])           -- 匿名捕获：按顺序追加
                    end
                end
            end
        end
        return p2, { newcap(pos, p2, { t }, 1) }
    end

    MATCH.cap_cg = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local vals, n = gather(caps)
        if n == 0 then
            -- LPeg 规则：分组内没有任何捕获值时，用整段匹配子串作为分组值
            -- （经典用法 Cg(P"="^0, "init") 靠这个拿到等号串）
            vals = { str_sub(st.s, pos, p2 - 1) }
            n = 1
        end
        if node_.named then
            local glen = st.glen + 1
            st.glen = glen
            st.groups[glen] = { key = node_.key, values = vals, n = n }
        end
        return p2, { newcap(pos, p2, vals, n, node_.key) }
    end

    MATCH.cap_cb = function(node_, st, pos)
        local key = node_.key
        for i = st.glen, 1, -1 do
            local g = st.groups[i]
            if g.key == key then
                local vals = {}
                for j = 1, g.n do vals[j] = g.values[j] end
                return pos, { newcap(pos, pos, vals, g.n) }
            end
        end
        -- 与 LPeg 一致：后向引用找不到分组时是明确错误，不是普通失败
        error(('lpeg.Cb：找不到名为 %q 的分组'):format(tostring(key)), 0)
    end

    MATCH.cap_carg = function(node_, st, pos)
        local n = node_.n
        if n > st.nargs then
            -- 与 LPeg 一致：引用不存在的额外参数是明确错误
            error(('lpeg.Carg：引用不存在的额外参数 #%d（match 只收到 %d 个）')
                :format(n, st.nargs), 0)
        end
        local v = st.args[n]
        return pos, { newcap(pos, pos, { v }, 1) }
    end

    MATCH.cap_cc = function(node_, st, pos)
        return pos, { newcap(pos, pos, node_.values, node_.n) }
    end

    MATCH.cap_cp = function(node_, st, pos)
        return pos, { newcap(pos, pos, { pos }, 1) }
    end

    MATCH.cap_cf = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        -- 与 LPeg 一致：第一个有值的捕获作为初始累积值，之后每个捕获的全部值
        -- 作为额外参数传给折叠函数，返回值成为新的累积值。
        local acc
        local started = false
        if caps then
            for i = 1, #caps do
                local c = caps[i]
                if c.n > 0 then
                    if not started then
                        acc = c.values[1]
                        started = true
                    else
                        acc = node_.func(acc, tbl_unpack(c.values, 1, c.n))
                    end
                end
            end
        end
        if not started then
            error('lpeg.Cf：折叠模式没有可用的初始捕获值', 0)
        end
        return p2, { newcap(pos, p2, { acc }, 1) }
    end

    MATCH.cap_cmt = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local vals, n = gather(caps)
        if n == 0 then
            -- 与 LPeg 一致：patt 内没有捕获值时，回调会收到整段匹配子串
            vals, n = { str_sub(st.s, pos, p2 - 1) }, 1
        end
        local rets = tbl_pack(node_.func(st.s, p2, tbl_unpack(vals, 1, n)))
        local first = rets[1]
        local newpos
        if first == true then
            newpos = p2                            -- true：成功但不消耗
        elseif type(first) == 'number' and first % 1 == 0 then
            newpos = first // 1
            if newpos < p2 or newpos > st.len + 1 then
                error(('lpeg.Cmt：返回的新位置 %d 越界（应在 %d..%d）')
                    :format(newpos, p2, st.len + 1), 0)
            end
        else
            return fail_at(st, p2)                 -- false/nil：匹配失败
        end
        local out
        if rets.n > 1 then
            local extra = {}
            for i = 2, rets.n do extra[i - 1] = rets[i] end
            out = { newcap(pos, newpos, extra, rets.n - 1) }
        end
        return newpos, out
    end

    MATCH.cap_action = function(node_, st, pos)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        local mode = node_.mode
        local target = node_.target

        if mode == 'func' then
            local vals, n = gather(caps)
            local rets
            if n == 0 then
                -- 没有任何捕获值（含完全没有捕获）时，把整段匹配子串作为唯一参数
                rets = tbl_pack(target(str_sub(st.s, pos, p2 - 1)))
            else
                rets = tbl_pack(target(tbl_unpack(vals, 1, n)))
            end
            if rets.n == 0 then return p2 end       -- 函数无返回值：不产生捕获
            return p2, { newcap(pos, p2, rets, rets.n) }

        elseif mode == 'string' then
            local vals, n = gather(caps)
            local parts = {}
            local tpl = target
            local i = 1
            while i <= #tpl do
                local c = str_sub(tpl, i, i)
                if c == '%' then
                    local d = str_sub(tpl, i + 1, i + 1)
                    if d == '' then
                        parts[#parts + 1] = '%'        -- 末尾单独一个 %：按字面处理
                        i = i + 1
                    elseif d == '%' then
                        parts[#parts + 1] = '%'
                        i = i + 2
                    elseif d == '0' then
                        parts[#parts + 1] = str_sub(st.s, pos, p2 - 1)
                        i = i + 2
                    elseif d >= '1' and d <= '9' then
                        local k = str_byte(d) - 48
                        if k > n then
                            error(('lpeg：字符串捕获 %%{n} 引用了不存在的捕获 %d'):format(k), 0)
                        end
                        parts[#parts + 1] = value_to_string(vals[k], '字符串捕获')
                        i = i + 2
                    else
                        -- 与 LPeg 一致：% 后跟非数字时原样输出该字符
                        parts[#parts + 1] = d
                        i = i + 2
                    end
                else
                    parts[#parts + 1] = c
                    i = i + 1
                end
            end
            return p2, { newcap(pos, p2, { tbl_concat(parts) }, 1) }

        elseif mode == 'number' then
            local k = target
            if k == 0 then return p2 end            -- / 0：丢弃所有捕获
            local vals, n = gather(caps)
            if n == 0 then
                -- 没有捕获值时，“第 1 个捕获”就是整段匹配子串（LPeg numcap 规则）
                vals, n = { str_sub(st.s, pos, p2 - 1) }, 1
            end
            if k > n then
                error(('lpeg：编号捕获引用了不存在的捕获 %d'):format(k), 0)
            end
            return p2, { newcap(pos, p2, { vals[k] }, 1) }

        elseif mode == 'table' then
            local vals, n = gather(caps)
            local key
            if n > 0 then
                key = vals[1]
            else
                key = str_sub(st.s, pos, p2 - 1)    -- 无捕获时用整段匹配做 key
            end
            local v = target[key]
            if v == nil then return p2 end          -- 表里没有该键：不产出值
            return p2, { newcap(pos, p2, { v }, 1) }
        end

        error('lpeg：内部错误：未知的替换捕获模式 ' .. tostring(mode), 0)
    end

    --- 累加捕获：把“当前捕获上下文里最后一个值”作为 func 的第一个参数，
    --- func 的返回值替换那个值；本模式自身不产出捕获。
    match_acc = function(node_, st, pos, out)
        local p2, caps = m(node_.body, st, pos)
        if not p2 then return nil end
        if not out or #out == 0 then
            error('lpeg：累加捕获（% ）之前没有可累加的捕获', 0)
        end
        local last = out[#out]
        if last.n == 0 then
            error('lpeg：累加捕获（% ）之前最后一个捕获没有值', 0)
        end
        local prev = last.values[last.n]
        local vals, n = gather(caps)
        local rets = tbl_pack(node_.func(prev, tbl_unpack(vals, 1, n)))
        last.values[last.n] = rets[1]
        return p2
    end

    MATCH.cap_acc = function(node_, st, pos, caps_ctx)
        return match_acc(node_, st, pos, caps_ctx)
    end

    ---------------------------------------------------------------------
    -- 匹配分派
    ---------------------------------------------------------------------
    m = function(node_, st, pos, caps_ctx)
        local f = MATCH[node_.kind]
        if f == nil then
            error('lpeg：内部错误：未知模式节点 ' .. tostring(node_.kind), 0)
        end
        return f(node_, st, pos, caps_ctx)
    end

    --[[ ===================================================================
         七、顶层匹配
    =================================================================== ]]

    --- 把 init 规整为 1 基位置（与 LPeg.initposition 一致）
    local function normalize_init(init, len, start_default)
        if init == nil then return start_default end
        if type(init) ~= 'number' then
            error('lpeg.match：init 必须是整数', 0)
        end
        if init % 1 ~= 0 then
            error('lpeg.match：init 必须是整数', 0)
        end
        local start = init // 1
        if start >= 1 then
            if start > len + 1 then start = len + 1 end
        else
            -- 0 与负数从串尾计数（LPeg 规则）：0 表示串尾，-1 表示最后一个字符
            start = len + start + 1
            if start < 1 then start = 1 end
        end
        return start
    end

    --- 顶层匹配实现
    function do_match(pat, subject, init, ...)
        local node_ = to_pattern(pat)
        local ts = type(subject)
        if ts ~= 'string' then
            error(('lpeg.match：第 2 个参数必须是字符串（实际是 %s）'):format(ts), 0)
        end
        local len = #subject
        local start = normalize_init(init, len, 1)

        local args = tbl_pack(...)
        local st = {
            s = subject,
            len = len,
            args = args,
            nargs = args.n,
            fail = start,          -- 最远普通失败位置
            throw_label = nil,     -- T(label) 抛出的标签
            throw_pos = nil,       -- 标签抛出位置
            groups = {},           -- 已完成的命名分组（Cb 用）
            glen = 0,
        }

        local p2, caps = m(node_, st, start)
        if p2 then
            if caps == nil or #caps == 0 then return p2 end
            local vals, n = gather(caps)
            -- 与 LPeg 一致：捕获存在但没有产出任何值时，返回结束位置
            if n == 0 then return p2 end
            return tbl_unpack(vals, 1, n)
        end
        if st.throw_label ~= nil then
            return nil, st.throw_label, st.throw_pos
        end
        local fpos = st.fail
        if fpos < 1 then fpos = 1 end
        if fpos > len + 1 then fpos = len + 1 end
        return nil, FAIL_LABEL, fpos
    end

    --- pat:match(subject, init, ...)
    PAT.match = function(self, subject, init, ...)
        return do_match(self, subject, init, ...)
    end

    --[[ ===================================================================
         八、lpeg 模块表 / 构造器 API
    =================================================================== ]]

    local lpeg = {}

    function lpeg.P(v)
        if v == nil then error('lpeg.P：参数不能是 nil', 2) end
        return to_pattern(v)
    end

    function lpeg.R(...)
        local n = select('#', ...)
        local ranges = {}
        for i = 1, n do
            local range = select(i, ...)
            if type(range) ~= 'string' or #range ~= 2 then
                error('lpeg.R：每个参数必须是长度为 2 的字符串（例如 "09"、"az"）', 2)
            end
            local lo, hi = str_byte(range, 1, 2)
            ranges[#ranges + 1] = { lo, hi }
        end
        if #ranges == 0 then return FAILN end      -- lpeg.R() 恒失败
        return node('range', { ranges = ranges })
    end

    function lpeg.S(s)
        if type(s) ~= 'string' then
            error('lpeg.S：参数必须是字符串', 2)
        end
        if #s == 0 then return FAILN end           -- lpeg.S("") 恒失败
        local set = {}
        for i = 1, #s do
            set[str_byte(s, i)] = true
        end
        return node('set', { set = set })
    end

    function lpeg.V(v)
        if v == nil then error('lpeg.V：参数不能是 nil', 2) end
        return node('ref', { key = v })
    end

    function lpeg.B(p)
        local body = to_pattern(p)
        local len = fixed_length(body)
        if len == nil then
            error('lpeg.B：只支持长度固定的模式（如字符串、P(数字)、字符集）', 2)
        end
        return node('behind', { body = body, len = len })
    end

    function lpeg.C(p) return cap_c(p) end
    function lpeg.Cs(p) return cap_cs(p) end
    function lpeg.Ct(p) return cap_ct(p) end

    function lpeg.Cp() return node('cap_cp') end

    function lpeg.Carg(n)
        if type(n) ~= 'number' or n % 1 ~= 0 or n < 1 then
            error('lpeg.Carg：参数必须是 >= 1 的整数序号', 2)
        end
        return node('cap_carg', { n = n // 1 })
    end

    function lpeg.Cb(key)
        if key == nil then error('lpeg.Cb：分组名不能是 nil', 2) end
        return node('cap_cb', { key = key })
    end

    function lpeg.Cc(...)
        local n = select('#', ...)
        if n == 0 then return EMPTY end          -- 与 LPeg 一致：无值时等同空模式
        local vals = tbl_pack(...)
        return node('cap_cc', { values = vals, n = n })
    end

    function lpeg.Cf(p, func)
        if type(func) ~= 'function' then
            error('lpeg.Cf：第 2 个参数必须是函数', 2)
        end
        return node('cap_cf', { body = to_pattern(p), func = func })
    end

    function lpeg.Cg(p, key)
        return node('cap_cg', { body = to_pattern(p), key = key, named = key ~= nil })
    end

    function lpeg.Cmt(p, func)
        if type(func) ~= 'function' then
            error('lpeg.Cmt：第 2 个参数必须是函数', 2)
        end
        return node('cap_cmt', { body = to_pattern(p), func = func })
    end

    function lpeg.T(label)
        local tl = type(label)
        if tl ~= 'string' and (tl ~= 'number' or label % 1 ~= 0) then
            error('lpeg.T：标签必须是字符串或整数', 2)
        end
        return node('throw', { label = label })
    end

    function lpeg.match(pat, subject, init, ...)
        return do_match(pat, subject, init, ...)
    end

    function lpeg.type(v)
        if type(v) == 'table' and getmetatable(v) == PAT_MT then
            return 'pattern'
        end
        return nil
    end

    function lpeg.version()
        return '1.1.0 (lpeglabel sim, pure Lua)'
    end

    function lpeg.setmaxstack(n)
        -- 纯 Lua 实现不维护 LPeg 的回溯栈；保留接口，返回设置值即可
        return n
    end

    function lpeg.locale(t)
        t = t or {}
        local R, S, P = lpeg.R, lpeg.S, lpeg.P
        t.alnum  = R('09', 'AZ', 'az')
        t.alpha  = R('AZ', 'az')
        t.cntrl  = R('\0\31') + P('\127')
        t.digit  = R('09')
        t.graph  = R('!\126')
        t.lower  = R('az')
        t.print  = R(' \126')
        t.punct  = R('!/') + R(':@') + R('[`') + R('{~')
        t.space  = S(' \t\n\v\f\r')
        t.upper  = R('AZ')
        t.xdigit = R('09', 'AF', 'af')
        return t
    end

    ---------------------------------------------------------------------
    -- 与真实 lpeglabel 的差异（供查阅）
    ---------------------------------------------------------------------
    -- DIFFERENCES:
    --   * 标签恢复规则未实现：真实 lpeglabel 会在语法表里查找与 label 同名的规则做
    --     错误恢复并继续匹配；这里 T(label) 一律整体失败。对 Lua-Frame 的用法无影响
    --     （其 label 只用于报错，不与规则同名）。
    --   * 捕获求值时机：捕获是边匹配边求值的，p / func 可能在随后失败的分支里也被
    --     调用（LPeg 官方文档明确“不保证求值时机”，通常无副作用）。
    --   * Cf/Cg/Cb/Cmt/% 为基本语义实现：Cf 只折叠匿名值；Cb 取最近一个已完成命名
    --     分组；% 只支持序列/重复里的常见写法；Cmt 的位置校验与 LPeg 一致。
    --   * patt 是 table（type(p)=='table'），不是 userdata；lpeg.type 仍返回 'pattern'。
    --   * lpeg.B 允许内部含捕获（真 LPeg 会拒绝）；locale() 按 ASCII 近似 C locale。
    --   * 重复体匹配空串时主动停止（真实 LPeg 视为非法循环）；深层递归仍可能触发
    --     Lua 栈溢出错误（由模拟器 xpcall 捕获）。
    --   * lpeg.version 是函数（按 data/meta/lpeglabel.lua 声明），真实 lpeg 是字符串。
    --   * 性能：解释执行，明显慢于 C 版；大文本替换建议保持在几十 KB 量级内。

    return lpeg
end

return M
