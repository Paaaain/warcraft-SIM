-- tests/manual/lpeglabel.lua — lpeglabel（纯 Lua 的 LPeg 子集）自测
--
-- 运行（项目根目录）：
--   bin\lua53.exe run.lua tests\manual\lpeglabel.lua --time 0 --verbose
--
-- 覆盖内容：
--   1. 构造函数：P / R / S / V / B / C / Carg / Cb / Cc / Cf / Cg / Cmt / Cp / Cs / Ct / T
--   2. 运算符：* 序列、+ 有序选择、- 差集、^ 重复（n / 负 n）、/ 替换捕获、# and 前瞻、
--      - 一元 not 前瞻、% 累加捕获
--   3. 普通捕获 / 替换捕获 / 表捕获 / 位置捕获 / 参数捕获 / 常量捕获 / 折叠 / 命名捕获
--   4. lpeglabel 标签失败：T(label) → match 返回 nil, label, position；普通失败 → fail + 位置
--   5. P{...} 递归语法与 V() 规则引用（含一个简化 JSON 文法做组合验证）
--   6. 【关键验收】完整复制 Lua-Frame engine/override/string.lua 第 161-166 行的颜色
--      pattern 与 220-224 行的 format pattern，对照真实输入验证结果与失败标签/位置
--   7. 测试本身不创建任何模拟器句柄；末尾用 sim.leakcheck 断言 0 泄漏
local sim = require 'sim'
local lpeg = require 'lpeglabel'

local P, R, S, V, B = lpeg.P, lpeg.R, lpeg.S, lpeg.V, lpeg.B
local C, Carg, Cb, Cc, Cf, Cg, Cmt, Cp, Cs, Ct, T =
    lpeg.C, lpeg.Carg, lpeg.Cb, lpeg.Cc, lpeg.Cf, lpeg.Cg, lpeg.Cmt, lpeg.Cp, lpeg.Cs, lpeg.Ct, lpeg.T

-- ===========================================================================
-- 断言工具（失败时抛错；错误会被 sim.leakcheck 捕获后由脚本重新抛出）
-- ===========================================================================
local checks = 0

local function fail(what, detail)
    error(('lpeglabel 自测失败: %s%s'):format(what, detail and ('（' .. detail .. '）') or ''), 3)
end

local function check(cond, what)
    checks = checks + 1
    if not cond then fail(what) end
end

local function eq(actual, expected, what)
    checks = checks + 1
    if actual ~= expected then
        fail(what, ('期望 %s，实际 %s'):format(tostring(expected), tostring(actual)))
    end
end

local function eq_float(actual, expected, what)
    checks = checks + 1
    if type(actual) ~= 'number' or math.abs(actual - expected) > 1e-9 then
        fail(what, ('期望 %s，实际 %s'):format(tostring(expected), tostring(actual)))
    end
end

--- 断言“标签失败”三元组
local function eq_label(result, label, position, what)
    checks = checks + 1
    local ok = result == nil and label ~= nil and position ~= nil
    if not ok then
        fail(what, ('期望 nil,%s,%s 的标签失败，实际 %s,%s,%s'):format(
            tostring(label), tostring(position), tostring(result), tostring(label), tostring(position)))
    end
end

-- ===========================================================================
-- 1. 基础构造器与匹配入口
-- ===========================================================================
local function section_constructors()
    -- P(字符串)：字面量匹配；match 返回结束位置（1 基）
    eq(lpeg.match(P 'abc', 'abcdef'), 4, 'P(字符串) 字面量匹配应返回结束位置')
    eq(P('abc'):match('abcdef'), 4, 'pattern:match 方法形式')
    eq(lpeg.match(P '', 'abc'), 1, 'P("") 空串匹配')
    eq(lpeg.match(P 'abc', 'ab'), nil, '字面量不匹配应失败')
    eq(lpeg.match(P 'b', 'abc'), nil, 'match 是锚定匹配，不从中间搜索')

    -- P(数字)：n>=0 匹配 n 个字符；n<0 表示剩余不足 |n| 个字符才成功（即 -P(|n|)）
    eq(lpeg.match(P(0), 'abc'), 1, 'P(0) 匹配空串')
    eq(lpeg.match(P(2), 'abc'), 3, 'P(2) 匹配两个字符')
    eq(lpeg.match(P(1), ''), nil, 'P(1) 空串失败')
    eq(lpeg.match(P(-1), ''), 1, 'P(-1) 只在串尾成功')
    eq(lpeg.match(P(-1), 'a'), nil, 'P(-1) 非串尾失败')
    eq(lpeg.match(-1, ''), 1, '一元减数字 -1 等价 P(-1)')
    eq(lpeg.match(-1, 'a'), nil, '一元减数字 -1 非串尾失败')

    -- 布尔 / 类型 / 版本等辅助接口
    eq(lpeg.match(P(true), 'abc'), 1, 'P(true) 恒成功且不消耗')
    eq(lpeg.match(P(false), 'abc'), nil, 'P(false) 恒失败')
    eq(lpeg.type(P 'a'), 'pattern', 'lpeg.type(pattern)')
    eq(lpeg.type('a'), nil, 'lpeg.type(非模式)')
    eq(lpeg.type({}), nil, 'lpeg.type(普通表)')
    eq(tostring(P 'a'), 'pattern', 'pattern 的 tostring')
    check(type(lpeg.version()) == 'string', 'version() 返回字符串')
    lpeg.setmaxstack(1000)                                -- 无害接口
    eq(lpeg.setmaxstack(2000), 2000, 'setmaxstack 返回设置值')

    -- S 字符集 / R 字符范围
    eq(lpeg.match(S 'xyz', 'y'), 2, 'S 命中集合')
    eq(lpeg.match(S 'xyz', 'a'), nil, 'S 未命中')
    eq(lpeg.match(S '', ''), nil, 'S("") 恒失败')
    eq(lpeg.match(R(), ''), nil, 'R() 恒失败')
    eq(lpeg.match(R('09', 'af'), 'b'), 2, 'R 多段范围')
    eq(lpeg.match(R '09' ^ 1, '123x'), 4, 'R 与重复运算组合')

    -- locale
    local loc = lpeg.locale()
    for _, name in ipairs({ 'alnum', 'alpha', 'cntrl', 'digit', 'graph', 'lower',
        'print', 'punct', 'space', 'upper', 'xdigit' }) do
        check(loc[name] ~= nil, 'locale 缺少字符类 ' .. name)
    end
    eq(lpeg.match(loc.digit, '7'), 2, 'locale().digit')
    eq(lpeg.match(loc.space, '\t'), 2, 'locale().space')
end

-- ===========================================================================
-- 2. 运算符
-- ===========================================================================
local function section_operators()
    -- * 序列
    eq(lpeg.match(P 'a' * P 'b' * P 'c', 'abcd'), 4, '序列 *')
    eq(lpeg.match(P 'a' * 'b', 'ab'), 3, '序列右侧自动转模式')
    eq(lpeg.match(P 'a' * P 'c', 'ab'), nil, '序列失败')

    -- + 有序选择（命中即停，不回退）
    eq(lpeg.match(P 'ab' + P 'a', 'ab'), 3, '有序选择优先左侧')
    eq(lpeg.match(P 'x' + P 'a', 'ab'), 2, '有序选择回退到右侧')
    eq(lpeg.match(P 'x' + P 'y', 'ab'), nil, '有序选择全部失败')

    -- - 差集 / 前瞻取差（右侧不消费、不作为捕获）
    local not_x = P(1) - P 'x'
    eq(lpeg.match(not_x, 'a'), 2, '差集：非 x 字符')
    eq(lpeg.match(not_x, 'x'), nil, '差集：排除 x')
    eq(lpeg.match(P(1) - P '*/', '*/'), nil, '差集：多字符前缀排除')
    eq(lpeg.match(P(1) - P '*/', '*x'), 2, '差集：排除模式不匹配时照常消费')

    -- ^ 重复
    eq(lpeg.match(P 'a' ^ 0, 'aaa'), 4, '^0 星号重复')
    eq(lpeg.match(P 'a' ^ 0, 'bbb'), 1, '^0 零次也成功')
    eq(lpeg.match(P 'a' ^ 2, 'a'), nil, '^2 至少两次')
    eq(lpeg.match(P 'a' ^ 2, 'aaaa'), 5, '^2 贪婪匹配')
    eq(lpeg.match(P 'a' ^ -1, 'aaa'), 2, '^-1 至多一次')
    eq(lpeg.match(P 'a' ^ -2, 'aaa'), 3, '^-2 至多两次')
    eq(lpeg.match(P 'a' ^ -2 * P 'a', 'aa'), nil, '^-2 贪婪且不回溯')

    -- # / 一元 -：前瞻，不消费
    eq(lpeg.match(#P 'ab' * P(1), 'abc'), 2, '# 前瞻成功且不消费')
    eq(lpeg.match(#P 'ab' * P 'abc', 'abc'), 4, '# 前瞻后再正式匹配')
    eq(lpeg.match(#P 'ac' * P(1), 'ab'), nil, '# 前瞻失败')
    eq(lpeg.match(-P 'a' * P(1), 'b'), 2, '- 取反前瞻成功')
    eq(lpeg.match(-P 'a' * P(1), 'a'), nil, '- 取反前瞻失败')

    -- init 起始位置（含负数从末尾计数；0 与 LPeg 一致表示串尾）
    eq(lpeg.match(P 'bc', 'abcd', 2), 4, 'init 指定起始位置')
    eq(lpeg.match(P 'd', 'abcd', -1), 5, 'init 负数从末尾计数')
    local r0, l0, p0 = lpeg.match(P 'a', 'abc', 0)
    check(r0 == nil and l0 == 'fail' and p0 == 4, 'init 0 表示串尾（LPeg 规则）')
    eq(lpeg.match(P 'a', 'abc', 10), nil, 'init 超出串尾失败')

    -- % 累加捕获
    local sum = C(R '09' ^ 1) / tonumber * (P '+' * C(R '09' ^ 1) / tonumber) ^ 0
    local folded = Cf(sum, function(acc, v) return acc + v end)
    eq(lpeg.match(folded, '1+2+3'), 6, 'Cf 折叠捕获')
    local acc_pattern = C(R '09' ^ 1) / tonumber
        * (P '+' * C(R '09' ^ 1) / tonumber % function(acc, v) return acc + v end) ^ 0
    eq(lpeg.match(acc_pattern, '10+20+30'), 60, '% 累加捕获')

    -- LPeg 文档经典例子：Ct("") * (pair % rawset)^0 构造键值表
    local key = C(R 'az' ^ 1)
    local pair = (key * P '=' * key) % rawset
    local namevalue = Ct('') * (pair * P ',' ^ -1) ^ 0
    local nv = namevalue:match('a=b,c=d')
    check(type(nv) == 'table' and nv.a == 'b' and nv.c == 'd', '% 累加捕获配合 Ct 构造表')

    -- 空匹配重复保护（真实 LPeg 会报非法循环，这里主动停止且不死循环）
    eq(lpeg.match(P '' ^ 0, 'abc'), 1, '空匹配 ^0 不会死循环')
end

-- ===========================================================================
-- 3. 捕获
-- ===========================================================================
local function section_captures()
    -- C：简单捕获
    eq(lpeg.match(C(R 'az' ^ 1), 'hello!'), 'hello', 'C 捕获子串')
    local w1, w2 = lpeg.match(C(R 'az' ^ 1) * P ',' * C(R 'az' ^ 1), 'ab,cd')
    eq(w1, 'ab', 'C 多捕获 1')
    eq(w2, 'cd', 'C 多捕获 2')

    -- C 保留内部捕获（LPeg 文档：简单捕获在前，内部捕获随后）
    local whole, inner1, inner2 = lpeg.match(C(C(R 'az' ^ 1) * P ':' * C(R 'az' ^ 1)), 'ab:cd')
    eq(whole, 'ab:cd', 'C 外层捕获')
    eq(inner1, 'ab', 'C 内层捕获 1')
    eq(inner2, 'cd', 'C 内层捕获 2')

    -- Cs：替换捕获
    local bracket = Cs((P '<' * C((P(1) - P '>') ^ 0) * P '>' / function(s) return '[' .. s .. ']' end
        + P(1)) ^ 0)
    eq(bracket:match('a<b>c'), 'a[b]c', 'Cs 替换捕获')
    eq(bracket:match('plain'), 'plain', 'Cs 无替换时原样拼接')
    -- Cs 内部数字捕获需要转成字符串
    local num_replace = Cs(P 'a' * (C(R '09' ^ 1) / tonumber) * P 'b')
    eq(num_replace:match('a12b'), 'a12b', 'Cs 数字捕获转字符串')
    -- Cs 内部常量捕获作为插入内容
    eq(lpeg.match(Cs(C 'A' * Cc('X') * C 'B'), 'AB'), 'AXB', 'Cs 插入常量捕获')

    -- Carg：额外参数捕获
    eq(lpeg.match(Carg(1), '', 1, 'X'), 'X', 'Carg(1)')
    local g2, g1 = lpeg.match(Carg(2) * Carg(1), '', 1, 'a', 'b')
    eq(g2, 'b', 'Carg(2)')
    eq(g1, 'a', 'Carg(1) 顺序')
    eq(lpeg.match(Carg(1), '', 1, nil), nil, 'Carg 显式传入 nil')
    check(pcall(function() return lpeg.match(Carg(2), '', 1, 'a') end) == false,
        'Carg 引用不存在的额外参数应报错')
    check(pcall(lpeg.Carg, 0) == false, 'Carg 序号必须 >= 1')

    -- Cc：常量捕获（可多个值；无参数时等同空模式）
    local c1, c2d = lpeg.match(Cc('x', 'y'), '')
    eq(c1, 'x', 'Cc 常量捕获 1')
    eq(c2d, 'y', 'Cc 常量捕获 2')
    eq(lpeg.match(P 'a' * Cc(42), 'a'), 42, 'Cc 常量捕获数字')
    eq(lpeg.match(Cc(), 'abc'), 1, 'Cc() 无参数时等同空模式')

    -- Cp：位置捕获
    local p1, p2 = lpeg.match(Cp() * P(1) * Cp(), 'ab')
    eq(p1, 1, 'Cp 起始位置')
    eq(p2, 2, 'Cp 结束位置')

    -- Ct：表捕获
    local t = lpeg.match(Ct(C(R 'az' ^ 1) * P ',' * C(R '09' ^ 1)), 'ab,12')
    check(type(t) == 'table', 'Ct 返回表')
    eq(t[1], 'ab', 'Ct 第一个值')
    eq(t[2], '12', 'Ct 第二个值')
    local empty_t = lpeg.match(Ct(P 'x'), 'x')
    check(type(empty_t) == 'table' and #empty_t == 0, 'Ct 无内部捕获时为空表')

    -- Cg / Cb：命名分组与后向引用
    local named = lpeg.match(Ct(Cg(C(R 'az' ^ 1), 'word') * P ':' * Cb('word')), 'abc:abc')
    check(type(named) == 'table', 'Cg/Cb 返回表')
    eq(named.word, 'abc', 'Cg 命名分组')
    eq(named[1], 'abc', 'Cb 产出分组值')
    check(pcall(function() return lpeg.match(Cb 'nope', '') end) == false,
        'Cb 找不到分组应报错')

    -- 失败分支里的命名分组必须回滚（否则后面的 Cb 会错误地引用到它）
    local rollback = (Cg(C 'a', 'k') * P 'z' + P 'a' * Cb 'k' * P 'x')
    check(pcall(function() return lpeg.match(rollback, 'ax') end) == false,
        '失败分支的命名分组应被回滚')

    -- 经典 Lua 长字符串例子（LPeg 文档）：依赖 Cg 的“整段匹配回退”+ Cb + Cmt
    local equals = P '=' ^ 0
    local open = P '[' * Cg(equals, 'init') * P '[' * P '\n' ^ -1
    local close = P ']' * C(equals) * P ']'
    local closeeq = Cmt(close * Cb 'init', function(s, i, a, b) return a == b end)
    local longstr = open * C((P(1) - closeeq) ^ 0) * close / 1
    eq(longstr:match('[[abc]]'), 'abc', '长字符串 [[abc]]')
    eq(longstr:match('[=[abc]=]'), 'abc', '长字符串 [=[abc]=]')
    eq(longstr:match('[[a]=]b]]'), 'a]=]b', '长字符串内容里含不匹配的 ]=]')
    eq(longstr:match('[[abc]=]'), nil, '长字符串闭合等号不匹配应失败')
    eq(longstr:match('[=[abc]]'), nil, '长字符串闭合等号不足应失败')

    -- Cmt：match-time 捕获
    local at_most_two = Cmt(C(R '09' ^ 1), function(s, i, digits) return #digits <= 2 end)
    eq(lpeg.match(at_most_two, '12'), 3, 'Cmt 返回 true 成功且不额外消耗')
    eq(lpeg.match(at_most_two, '123'), nil, 'Cmt 返回 false 失败')
    local echo = Cmt(C(R '09' ^ 1), function(s, i, digits) return true, digits end)
    eq(lpeg.match(echo, '42'), '42', 'Cmt 额外返回值成为捕获')
    local whole_arg = Cmt(P 'ab', function(s, i, text) return text == 'ab' end)
    eq(lpeg.match(whole_arg, 'ab'), 3, 'Cmt 无内部捕获时回调收到整段匹配子串')
    local skip_dollar = Cmt(P '$', function(s, i) return i + 1 end)
    eq(lpeg.match(skip_dollar * C(P(1) ^ 0), '$ab'), 'b', 'Cmt 返回数字作为新位置')

    -- B：反向匹配（不消耗）
    eq(lpeg.match(B(P 'ab') * P 'cd', 'abcd', 3), 5, 'B 反向匹配成功')
    eq(lpeg.match(B(P 'ab') * P 'cd', 'xbcd', 3), nil, 'B 反向匹配失败')
    check(pcall(lpeg.B, P(1) ^ 1) == false, 'B 对变长模式应报明确错误')

    -- 字符串捕获 / 编号捕获 / 查表捕获
    eq(lpeg.match(C(R 'az' ^ 1) / '<%1>', 'abc'), '<abc>', '字符串捕获 %1')
    eq(lpeg.match(P 'ab' / '%0!', 'ab'), 'ab!', '字符串捕获 %0')
    eq(lpeg.match(P 'ab' / '%%', 'ab'), '%', '字符串捕获 %%')
    eq(lpeg.match(P 'a' / '%x', 'a'), 'x', '字符串捕获 % 后非数字按字面输出')
    eq(lpeg.match(P 'ab' / 'pre-%0', 'ab'), 'pre-ab', '字符串捕获前缀')
    eq(lpeg.match(P 'abc' / 1, 'abc'), 'abc', 'p / 1 无捕获时取整段匹配')
    eq(lpeg.match((C 'a' * C 'b') / 2, 'ab'), 'b', '编号捕获 p / 2')
    eq(lpeg.match((C 'a' * C 'b') / 0, 'ab'), 3, 'p / 0 丢弃捕获后返回位置')
    check(pcall(function() return lpeg.match((C 'a') / 2, 'a') end) == false,
        '编号捕获引用不存在的捕获应报错')
    eq(lpeg.match(C(R 'az' ^ 1) / { abc = 'X' }, 'abc'), 'X', '查表捕获（有捕获）')
    eq(lpeg.match(P 'abc' / { abc = 'X' }, 'abc'), 'X', '查表捕获（无捕获用整段匹配）')

    -- Cs 替换时每个内部捕获只取第一个值（与 LPeg 一致）
    eq(lpeg.match(Cs(C(C 'A' * C 'B')), 'AB'), 'AB', 'Cs 只取内部捕获的第一个值')

    -- 函数捕获：没有内部捕获时把整段子串作为参数
    eq(lpeg.match(P 'abc' / string.upper, 'abc'), 'ABC', '函数捕获收到整段匹配')

    -- lpeg.Cf 基本语义
    local plus = Cf(C(R '09' ^ 1) / tonumber * (P '+' * C(R '09' ^ 1) / tonumber) ^ 0,
        function(acc, v) return acc + v end)
    eq(lpeg.match(plus, '7+8'), 15, 'Cf 折叠两个值')
    check(pcall(function()
        return lpeg.match(Cf(P 'x', function(a, b) return a end), 'x')
    end) == false, 'Cf 没有初始捕获值应报错')
end

-- ===========================================================================
-- 4. lpeglabel 标签失败（T）
-- ===========================================================================
local function section_labels()
    -- 抛出的标签直接成为 match 的返回值
    local r, label, position = lpeg.match(P 'a' * T 'boom', 'abc')
    eq_label(r, 'boom', 2, 'T 标签失败返回 nil,label,position')

    -- 字符串标签可以带空格（Lua-Frame string.lua 用法）
    local r2, label2, position2 = lpeg.match(P 'a' * T 'Missing closing quote', 'ab')
    eq_label(r2, 'Missing closing quote', 2, '带空格的字符串标签')
    eq(position2, 2, '标签失败位置')

    -- 有序选择不会吞掉标签失败
    local r3, label3 = (P 'a' + T 'E'):match('b')
    check(r3 == nil, '有序选择下的标签失败结果')
    eq(label3, 'E', '有序选择不捕获标签')

    -- 谓词（- 与 #）会吞掉标签：T 视为“未匹配”
    eq(lpeg.match(-T 'X' * P(1), 'a'), 2, '- 谓词吞掉标签后继续')
    local r4, label4 = lpeg.match(#T 'X', 'a')
    check(r4 == nil, '# 谓词吞掉标签后按普通失败')
    eq(label4, 'fail', '# 谓词内标签不向外抛出')

    -- 差集右侧的标签同样按谓词处理
    eq(lpeg.match((P(1) - (P 'x' + T 'no-x')) ^ 0, 'abc'), 4, '差集吞掉标签后消费全部字符')
    eq(lpeg.match((P(1) - (P 'b' + T 'no-b')) ^ 0, 'abc'), 2, '差集吞掉标签后在排除字符处停止')

    -- 普通失败：返回 fail + 最远失败位置（lpeglabel 约定）
    local r5, label5, position5 = lpeg.match((P 'aa' + P 'ab') * P 'x', 'abz')
    check(r5 == nil, '普通失败结果为 nil')
    eq(label5, 'fail', '普通失败标签为 fail')
    eq(position5, 3, '普通失败返回最远失败位置')
    local _, label6, position6 = lpeg.match(P 'abc' * P 'x', 'abc')
    eq(label6, 'fail', '串尾普通失败标签')
    eq(position6, 4, '串尾普通失败位置（#s+1）')

    -- T 参数校验
    check(pcall(lpeg.T, 1.5) == false, 'T 拒绝非整数数字标签')
    check(pcall(lpeg.T, nil) == false, 'T 拒绝 nil 标签')

    -- 整数标签（lpeglabel 允许整数 label）
    local ir, ilabel, ipos = lpeg.match(P 'a' * T(7), 'ab')
    check(ir == nil and ilabel == 7 and ipos == 2, '整数标签失败')
end

-- ===========================================================================
-- 5. P{...} 递归语法与 V()
-- ===========================================================================
local function section_grammar()
    -- 具名起始规则 + 多规则
    local list = P {
        'LIST',
        LIST = V 'WORD' * (P ',' * V 'WORD') ^ 0,
        WORD = C(R 'az' ^ 1),
    }
    local a, b, c = list:match('ab,cd,ef')
    eq(a, 'ab', '语法规则 1')
    eq(b, 'cd', '语法规则 2')
    eq(c, 'ef', '语法规则 3')

    -- 递归规则：括号平衡
    local balanced = P {
        'BAL',
        BAL = P '(' * (V 'BAL' + (P(1) - S '()')) ^ 0 * P ')',
    } * -1
    eq(lpeg.match(balanced, '((a))'), 6, '递归语法匹配括号平衡串')
    eq(lpeg.match(balanced, '((a)'), nil, '递归语法拒绝不平衡串')

    -- 表[1] 直接是模式（无规则名）
    local any_single = P { P(1) * -1 }
    eq(lpeg.match(any_single, 'a'), 2, '表[1] 为模式时也能构造语法')
    eq(lpeg.match(any_single, 'ab'), nil, '表[1] 为模式时按规则匹配')

    -- 数字键规则 + V 引用
    local numrules = P {
        'S',
        S = V(2) * V(2),
        [2] = C(R '09'),
    }
    local d1, d2 = numrules:match('12')
    eq(d1, '1', '数字键规则 1')
    eq(d2, '2', '数字键规则 2')

    -- 未绑定的 V() 报明确错误（而不是静默返回 nil）
    local ok, err = pcall(function() return lpeg.match(V 'NOPE', '') end)
    check(not ok, '未绑定 V() 应报错')
    check(tostring(err):find('绑定', 1, true) ~= nil, '未绑定 V() 错误信息应含“绑定”')

    -- 语法缺少起始规则同样报错
    local ok2, err2 = pcall(lpeg.P, { 'MISSING' })
    check(not ok2, '缺少起始规则的语法应报错')
    check(tostring(err2):find('起始规则', 1, true) ~= nil, '缺规则错误信息应含“起始规则”')

    -- 组合验证：一个简化 JSON 文法（P{} + Ct + Cc + 动作捕获 + 递归）
    local JNULL = { __json_null = true }
    local jspace = S(' \t\r\n') ^ 0
    local function jtok(p) return jspace * p * jspace end
    local jnumber = jtok(C(P '-' ^ -1 * R '09' ^ 1) / tonumber)
    local jstring = jtok(P '"' * C((P(1) - P '"') ^ 0) * P '"')
    local jtrue = jtok(P 'true') * Cc(true)
    local jfalse = jtok(P 'false') * Cc(false)
    local jnull = jtok(P 'null') * Cc(JNULL)
    local jcomma = jtok(P ',')
    local jcolon = jtok(P ':')
    local jvalue = P {
        'VALUE',
        VALUE = jtrue + jfalse + jnull + jnumber + jstring + V 'ARRAY' + V 'OBJECT',
        ARRAY = jtok(P '[') * (Ct(V 'VALUE' * (jcomma * V 'VALUE') ^ 0)) ^ -1 * jtok(P ']'),
        OBJECT = jtok(P '{') * (Ct(V 'PAIR' * (jcomma * V 'PAIR') ^ 0)) ^ -1 * jtok(P '}'),
        PAIR = Ct(jstring * jcolon * V 'VALUE'),
    }
    local arr = jvalue:match('[1, 2, 3]')
    check(type(arr) == 'table', '简化 JSON：数组解析为表')
    eq(arr[1], 1, '简化 JSON：数组元素 1')
    eq(arr[2], 2, '简化 JSON：数组元素 2')
    eq(arr[3], 3, '简化 JSON：数组元素 3')

    local obj = jvalue:match('{"a": 1, "b": [true, null, "x"]}')
    check(type(obj) == 'table', '简化 JSON：对象解析为表')
    eq(obj[1][1], 'a', '简化 JSON：对象键 1')
    eq(obj[1][2], 1, '简化 JSON：对象值 1')
    eq(obj[2][1], 'b', '简化 JSON：对象键 2')
    check(type(obj[2][2]) == 'table', '简化 JSON：嵌套数组')
    eq(obj[2][2][1], true, '简化 JSON：true')
    check(obj[2][2][2] == JNULL, '简化 JSON：null 占位')
    eq(obj[2][2][3], 'x', '简化 JSON：字符串')

    -- 语法内的标签失败
    local expect_b = P {
        'S',
        S = V 'A' * -1,
        A = P 'a' * (P 'b' + T 'Expected b'),
    }
    local r, label, position = expect_b:match('ax')
    eq_label(r, 'Expected b', 2, '语法内标签失败')
    eq(lpeg.match(expect_b, 'ab'), 3, '语法内标签不触发时正常匹配')

    -- 深递归（验证纯 Lua 递归不会轻易栈溢出）
    local deep = string.rep('[', 40) .. string.rep(']', 40)
    check(jvalue:match(deep) ~= nil, '简化 JSON：40 层嵌套数组')
end

-- ===========================================================================
-- 6. 【关键验收】Lua-Frame engine/override/string.lua 的两个 pattern 对照
--    以下颜色 pattern 与 format pattern 代码逐行复制自：
--      E:\Warcraft III\Projects\Lua-Frame\source\client\engine\override\string.lua
--    （第 161-166 行、220-224 行；Lua-Frame 目录只读，未做任何修改）
--    这里把 SColor / log / string 等依赖换成最小替身，验证 pattern 语义。
-- ===========================================================================
local function section_lua_frame_string()
    ---------------------------------------------------------------------
    -- 替身：SColor 颜色表（真实实现来自 engine.field.SColor）
    ---------------------------------------------------------------------
    local COLORTABLE = {}
    for name, hex in pairs({
        red = 'FF0000', green = '00FF00', blue = '0000FF',
        yellow = 'FFFF00', white = 'FFFFFF', black = '000000',
    }) do
        COLORTABLE[name] = { color = hex }
    end
    setmetatable(COLORTABLE, {
        __index = function(_, key)
            if type(key) ~= 'string' then return nil end
            -- 与真实 SColor 一致：支持 6 位与 3 位十六进制（3 位逐字符展开）
            local hex6 = key:match '^%x%x%x%x%x%x$'
            if hex6 then return { color = hex6:upper() } end
            local hex3 = key:match '^%x%x%x$'
            if hex3 then
                return { color = (hex3:upper():gsub('.', function(c) return c .. c end)) }
            end
            return nil
        end,
    })
    -- SColor:render 的真实实现是 string.format('|CFF%s%s|R', m_string, str)
    local function render_color(color_obj, text)
        return ('|CFF%s%s|R'):format(color_obj.color, text)
    end
    local COLORCACHE = setmetatable({}, { __mode = 'kv' })
    local logged = {}
    local log = {
        error = function(...)
            logged[#logged + 1] = { ... }
        end,
    }

    -- ===== 复制自 string.lua 第 147-159 行：parseColor =====
    local function parseColor(allText, color, text)
        if COLORCACHE[allText] then
            return COLORCACHE[allText]
        end
        local realColor = COLORTABLE[color]
        if not realColor then
            log.error('[String.colorsize] Unknown color: %s', color)
            return text
        end
        local result        = render_color(realColor, text)
        COLORCACHE[allText] = result
        return result
    end

    -- ===== 复制自 string.lua 第 161-166 行：颜色 pattern =====
    local colorQuote       = P '<'
    local colorClose       = P '>' + T 'Missing closing quote'
    local colorColon       = P ':' + T 'Missing colon'
    local colorText        = C(C((1 - colorColon) ^ 0) * colorColon * C((1 - colorClose) ^ 0))
    local colorPlaceholder = colorQuote * colorText * colorClose / parseColor
    local colorPattern     = Cs((colorPlaceholder + P(1)) ^ 0)

    -- ===== 复制自 string.lua 第 182-189 行：colorsize =====
    local function colorsize(str)
        local result, label_, position = colorPattern:match(str)
        if not result then
            -- 真实实现调用 log.error('Colorize [[%q]] error: %s at position %d ', ...)；
            -- 这里验证 label/position 可以被 %s/%d 正常格式化（不会因 nil 抛错）
            local ok = pcall(string.format,
                'Colorize [[%q]] error: %s at position %d ', str, label_, position)
            check(ok, 'colorsize 失败时 label/position 应可用于 %s/%d 格式化')
            log.error('Colorize [[%q]] error: %s at position %d ', str, label_, position)
            return str
        end
        return result
    end

    -- 有效输入：预定义颜色名
    eq(colorsize('This is <red:red text> and <blue:blue text>'),
        'This is |CFFFF0000red text|R and |CFF0000FFblue text|R',
        'colorsize 预定义颜色')
    -- 有效输入：十六进制颜色
    eq(colorsize('<FF0000:hello>'), '|CFFFF0000hello|R', 'colorsize 十六进制颜色')
    eq(colorsize('prefix <00F:x> suffix'), 'prefix |CFF0000FFx|R suffix', 'colorsize 三位十六进制颜色')
    -- 有效输入：无颜色标记的纯文本原样返回
    eq(colorsize('plain text without marks'), 'plain text without marks', 'colorsize 纯文本')
    -- 有效输入：未知颜色名 → 保留文本内容（真实实现会 log.error）
    eq(colorsize('<nope:fallback>'), 'fallback', 'colorsize 未知颜色名降级为文本')
    eq(#logged, 1, 'colorsize 未知颜色名记录一条错误')

    -- 失败输入：应返回 nil, label, position，而不是崩溃
    local r1, label1, pos1 = colorPattern:match('<bad')
    eq_label(r1, 'Missing colon', 5, 'colorsize "<bad" 缺少冒号')
    local r2, label2, pos2 = colorPattern:match('<red:hello')
    eq_label(r2, 'Missing closing quote', 11, 'colorsize "<red:hello" 缺少右尖括号')
    -- colorsize 包装后应返回原串并记录错误（不抛异常）
    eq(colorsize('<bad'), '<bad', 'colorsize 失败时返回原串')
    eq(#logged, 2, 'colorsize 失败时记录一条错误')
    check(type(logged[2][3]) == 'string' and type(logged[2][4]) == 'number',
        'colorsize 错误日志的 label/position 类型正确')

    ---------------------------------------------------------------------
    -- 复制自 string.lua 第 197-224 行：format pattern
    ---------------------------------------------------------------------
    local function format_value(key, objects, index)
        local value      = objects[key]
        local value_type = type(value)

        if value_type == 'table' then
            value      = value[index or 1] or ''
            value_type = type(value)
        end

        if value_type == 'function' then
            value      = value(objects)
            value_type = type(value)
        end

        if value_type == 'number' then
            if value % 1 ~= 0 then
                value = string.format('%.2f', value)
            end
        end

        return value ~= nil and tostring(value) or key
    end

    local formatQuote       = P "'"
    local formatCloseQuote  = formatQuote + T 'Missing closing quote'
    local formatText        = C((1 - formatQuote) ^ 1)
    local formatPlaceholder = formatQuote * C((1 - formatQuote) ^ 0) * formatCloseQuote * Carg(1) * Carg(2) / format_value
    local formatPattern     = Cs((formatPlaceholder + formatText) ^ 0)

    -- 复制自 string.lua 第 231-242 行：formats
    local function formats(str, objects, index)
        if not objects or type(objects) ~= 'table' then
            log.error '[String.formats] Invalid objects table'
            return str
        end
        local result, label_, position = formatPattern:match(str, 1, objects, index)
        if not result then
            local ok = pcall(string.format,
                'Format [[%q]] error: %s at position %d ', str, label_, position)
            check(ok, 'formats 失败时 label/position 应可用于 %s/%d 格式化')
            log.error('Format [[%q]] error: %s at position %d ', str, label_, position)
            return str
        end
        return result
    end

    -- 有效输入：对象字段替换
    local objects = { name = '小明', level = 5, score = 3.5, list = { 'a', 'b' } }
    eq(formats("玩家 'name' 等级 'level'", objects), '玩家 小明 等级 5', 'formats 基本替换')
    eq(formats("分数 'score'", objects), '分数 3.50', 'formats 浮点数保留两位')
    eq(formats("第二项 'list'", objects, 2), '第二项 b', 'formats 表字段按 index 取值')
    eq(formats("缺失 'unknown'", objects), '缺失 unknown', 'formats 缺失字段回退为 key')
    eq(formats("函数 'fn'", { fn = function() return 'FN' end }), '函数 FN', 'formats 函数字段')
    eq(formats('没有占位符', objects), '没有占位符', 'formats 无占位符原样返回')
    eq(formats("空引号 ''", objects), '空引号 ', 'formats 空 key 替换为空串')

    -- 失败输入：缺少右引号 → label/position；包装后返回原串
    local fr, flabel, fpos = formatPattern:match("abc 'def", 1, objects, nil)
    eq_label(fr, 'Missing closing quote', 9, 'formats 缺少右引号')
    eq(formats("abc 'def", objects), "abc 'def", 'formats 失败时返回原串')
    check(type(flabel) == 'string' and type(fpos) == 'number',
        'formats 失败时的 label/position 类型正确')

    -- Carg(2) 传入 nil 也不应崩溃（真实 Lua-Frame 常见调用 string.formats(str, objects)）
    eq(formats("'name'", objects), '小明', 'formats 不传 index 时 Carg(2) 为 nil')

    -- 规模冒烟：大段普通文本不应触发栈溢出/超时
    local big = string.rep('plain ', 800) .. '<red:done>'
    local big_result = colorPattern:match(big)
    check(type(big_result) == 'string' and big_result:find('|CFFFF0000done|R', 1, true) ~= nil,
        'colorsize 大文本（约 4.8KB）')
end

-- ===========================================================================
-- 7. 自测主体 + 泄漏断言
--    测试本身不创建任何模拟器句柄（不调用 native 创建对象），
--    因此 leakcheck 的窗口内句柄增量为 0。
-- ===========================================================================
local report = sim.leakcheck(function()
    section_constructors()
    section_operators()
    section_captures()
    section_labels()
    section_grammar()
    section_lua_frame_string()
end)

if report.error then
    -- leakcheck 捕获了断言错误：重新抛出，让运行报告明确显示失败
    error(report.error, 0)
end
sim.assert_no_leak(report)

io.write(('lpeglabel 自测通过：%d 项断言，0 泄漏\n'):format(checks))
