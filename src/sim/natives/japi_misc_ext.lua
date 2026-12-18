-- sim/natives/japi_misc_ext.lua — jass.japi 平台扩展（其余缺失函数：位运算 / 字符串 / 特效组 / 表格 / 杂项）
--
-- 这些名字来自 data/api_db.lua 中 jass.japi 尚未实现的平台函数，按性质分组成对建模：
--   * DzBit*：32 位有符号整数位运算（Lua 5.3 原生位运算符实现，结果折算回 JASS 有符号整数）；
--   * DzString*：Java 风格字符串函数，索引/偏移 0 起点，找不到返回 -1，默认大小写敏感；
--   * DzEffect* / DzEffectGroup*：复用 japi.lua 的 state.japi_effect 属性表与 common.j 的 effect 句柄；
--   * DzItem*：复用 japi.lua 的 state.japi 物品属性表（matrix/size/color）；
--   * DzTextTag*：读写 common.j texttag 句柄 state 上的字体/阴影/起始透明度；
--   * DzXlsx*：没有 zip/xlsx 解析库，纯文本 CSV/TSV 可以真实解析（工作表名固定 Sheet1），
--     二进制 .xlsx 只建立空工作簿句柄；两者都支持宿主或测试直接写入 S.xlsx.docs 注入单元格；
--   * DzQueue*/Local*Order：把订单下发给 common.j 的 Issue*OrderById 实现（虚拟环境没有订单队列执行器，
--     所以 Queue 订单立即成为当前订单，并在 ust.orders 里留下顺序记录）；
--   * 计时器/脚本辅助（timer_* / compile_script / do_script / execute_func / get_code_* / wait_execute_func*）：
--     计时器基于虚拟时钟，脚本按“同名 Lua 全局函数或已编译脚本”解析；
--   * 平台开关、剪贴板、QQ/JAR/png2tga/网络购买等无法真正落地：记录到 ctx.japi 状态，返回安全默认值。
--
-- 约定（写测试/宿主注入时参考）：
--   * 位下标 0 = 最低位；字节下标 0 = 最低字节；DzBitToInt 的第 1 个字节是最低字节
--     （DzBitToInt(DzBitGetByte(i,0), DzBitGetByte(i,1), DzBitGetByte(i,2), DzBitGetByte(i,3)) == i）；
--   * DzStringFind* 返回 0 起点下标，找不到为 -1；DzStringInsert 的 whichPosition 是 0 起点插入点；
--   * DzEffectGroupAt / DzGroupGetUnitAt 的下标从 0 开始；
--   * DzXlsx 的 row/column 从 1 开始（Excel 习惯）；单元格类型 0=空 1=布尔 2=整数 3=小数 4=字符串；
--   * 所有状态都在 ctx.japi 上（S.xlsx / S.timers / S.object_db / S.string_table / S.options / S.on_build ...），
--     宿主可以直接读写这些表来驱动查询接口。
--
-- 不允许压盖 japi.lua 或 japi_unit_ext.lua 已注册的实现：安装时若同名实现已存在会保留原实现。

local H = require 'sim.check'

local R = {}

-------------------------------------------------------------------------------
-- 参数/状态小工具（局部函数，不依赖模块外状态）
-------------------------------------------------------------------------------
local function num_int(v)
    if v == nil then return 0 end
    local n = tonumber(v)
    if not n then return 0 end
    return math.tointeger(n) or math.floor(n)
end

local function num_real(v)
    if v == nil then return 0.0 end
    local n = tonumber(v)
    if not n then return 0.0 end
    return n + 0.0
end

local function bool_arg(v)
    return v == true or v == 1
end

local function bool_default(v, default)
    if v == nil then return default end
    return v == true or v == 1
end

local function str_arg(v)
    if v == nil then return '' end
    return tostring(v)
end

function R.install(ctx, api)
    local handle = ctx.handle
    local S = ctx.japi or {}
    ctx.japi = S

    S.logged = S.logged or {}
    S.options = S.options or {}
    S.model_cache = S.model_cache or {}
    -- 平台开关默认值（Disable*/Enable* 系列会改写这里，测试可直接读 S.options）
    local option_defaults = {
        item_preselect_ui = true,
        unit_preselect_ui = true,
        loading_press_a_key = true,
        remove_extra_dead_hero = true,
        attack_speed_limit = true,
        hashtable_set_null = false,
        blp_size_limit_unlocked = false,
        opcode_limit_unlocked = false,
        move_speed_bonuses_stack = false,
        buffbar_show_duplicated = false,
    }
    for key, value in pairs(option_defaults) do
        if S.options[key] == nil then S.options[key] = value end
    end

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    --- 取存活句柄记录；无效/已销毁返回 nil（不抛错，查询类接口按默认值处理）
    local function rec_alive(value, where)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec then
            if where then
                log_once('bad_handle:' .. where,
                    ('[japi-misc] %s: 参数不是有效句柄，已忽略'):format(where))
            end
            return nil
        end
        if rec.destroyed then
            handle:record_use_after_destroy(rec, where)
            return nil
        end
        return rec
    end

    local function state_of(value, type_name, where)
        local rec = rec_alive(value, where)
        if not rec then return nil, nil end
        if type_name and rec.type ~= type_name then return nil, rec end
        return rec.state, rec
    end

    local function widget_state(value, where)
        local rec = rec_alive(value, where)
        if not rec then return nil, nil end
        if rec.type ~= 'unit' and rec.type ~= 'item' and rec.type ~= 'destructable' then
            return nil, rec
        end
        return rec.state, rec
    end

    local function bag_of(st)
        st.japi = st.japi or {}
        return st.japi
    end

    local function valid_widget(value)
        local rec = rec_alive(value, nil)
        if not rec then return nil end
        if rec.type == 'unit' or rec.type == 'item' or rec.type == 'destructable' then
            return rec.state, rec
        end
        return nil, rec
    end

    local function current_event_data()
        local ev = ctx.current_event
        if not ev then return nil end
        if type(ev.data) == 'table' then return ev.data end
        return ev
    end

    ---------------------------------------------------------------------------
    -- 1. 位运算（32 位有符号整数）
    ---------------------------------------------------------------------------
    local U32 = 0xFFFFFFFF
    local function u32(v) return num_int(v) & U32 end
    local function s32(v)
        v = num_int(v) & U32
        if v >= 0x80000000 then return v - 0x100000000 end
        return v
    end
    local MAX_BIT = 31
    local MAX_BYTE = 3

    local impls = {}

    impls.DzBitAnd = function(_, a, b) return s32(u32(a) & u32(b)) end
    impls.DzBitOr = function(_, a, b) return s32(u32(a) | u32(b)) end
    impls.DzBitXor = function(_, a, b) return s32(u32(a) ~ u32(b)) end
    impls.DzBitNot = function(_, i) return s32(~u32(i)) end

    impls.DzBitShiftLeft = function(_, i, bits)
        local n = num_int(bits)
        if n == 0 then return s32(i) end
        if n >= 32 or n <= -32 then return 0 end
        if n < 0 then return s32(u32(i) >> (-n)) end
        return s32(u32(i) << n)
    end
    impls.DzBitShiftRight = function(_, i, bits)
        local n = num_int(bits)
        local s = s32(i)
        if n == 0 then return s end
        if n >= 32 then return s < 0 and -1 or 0 end
        if n <= -32 then return 0 end
        if n < 0 then return s32(u32(i) << (-n)) end
        -- 算术右移（与 C 语言有符号 int 的 >> 保持一致；负数高位补 1）
        return s32(s >> n)
    end

    impls.DzBitGet = function(_, i, bit_index)
        local idx = num_int(bit_index)
        if idx < 0 or idx > MAX_BIT then return 0 end
        return (u32(i) >> idx) & 1
    end
    impls.DzBitSet = function(_, i, bit_index, bit_value)
        local v = u32(i)
        local idx = num_int(bit_index)
        if idx < 0 or idx > MAX_BIT then return s32(v) end
        if num_int(bit_value) ~= 0 then
            v = v | (1 << idx)
        else
            v = v & ~(1 << idx)
        end
        return s32(v)
    end
    impls.DzBitGetByte = function(_, i, byte_index)
        local idx = num_int(byte_index)
        if idx < 0 or idx > MAX_BYTE then return 0 end
        return (u32(i) >> (idx * 8)) & 0xFF
    end
    impls.DzBitSetByte = function(_, i, byte_index, byte_value)
        local v = u32(i)
        local idx = num_int(byte_index)
        if idx < 0 or idx > MAX_BYTE then return s32(v) end
        local shift = idx * 8
        local mask = 0xFF << shift
        v = (v & ~mask) | ((num_int(byte_value) & 0xFF) << shift)
        return s32(v)
    end
    -- 4 个字节拼整数：b1 是最低字节，依次 b2<<8, b3<<16, b4<<24
    impls.DzBitToInt = function(_, b1, b2, b3, b4)
        local v = (num_int(b1) & 0xFF)
            | ((num_int(b2) & 0xFF) << 8)
            | ((num_int(b3) & 0xFF) << 16)
            | ((num_int(b4) & 0xFF) << 24)
        return s32(v)
    end

    ---------------------------------------------------------------------------
    -- 2. 字符串（Java 风格：0 起点、找不到 -1、默认大小写敏感）
    ---------------------------------------------------------------------------
    local function lower_if(s, case_sensitive)
        if case_sensitive then return s end
        return s:lower()
    end

    local function make_char_set(which, case_sensitive)
        local set = {}
        local w = lower_if(str_arg(which), case_sensitive)
        for i = 1, #w do set[w:sub(i, i)] = true end
        return set
    end

    impls.DzStringContains = function(_, s, which, case_sensitive)
        s = str_arg(s)
        local needle = lower_if(str_arg(which), bool_default(case_sensitive, true))
        local hay = lower_if(s, bool_default(case_sensitive, true))
        return hay:find(needle, 1, true) ~= nil
    end

    impls.DzStringFind = function(_, s, which, off, case_sensitive)
        s = str_arg(s)
        local cs = bool_default(case_sensitive, true)
        local needle = lower_if(str_arg(which), cs)
        local hay = lower_if(s, cs)
        local start = num_int(off)
        if start < 0 then start = 0 end
        if start > #hay then
            if needle == '' then return #hay end
            return -1
        end
        local found = hay:find(needle, start + 1, true)
        if found then return found - 1 end
        return -1
    end

    impls.DzStringFindFirstOf = function(_, s, which, off, case_sensitive)
        s = str_arg(s)
        local cs = bool_default(case_sensitive, true)
        local hay = lower_if(s, cs)
        local set = make_char_set(which, cs)
        local start = num_int(off)
        if start < 0 then start = 0 end
        for i = start + 1, #hay do
            if set[hay:sub(i, i)] then return i - 1 end
        end
        return -1
    end

    impls.DzStringFindFirstNotOf = function(_, s, which, off, case_sensitive)
        s = str_arg(s)
        local cs = bool_default(case_sensitive, true)
        local hay = lower_if(s, cs)
        local set = make_char_set(which, cs)
        local start = num_int(off)
        if start < 0 then start = 0 end
        for i = start + 1, #hay do
            if not set[hay:sub(i, i)] then return i - 1 end
        end
        return -1
    end

    impls.DzStringFindLastOf = function(_, s, which, off, case_sensitive)
        s = str_arg(s)
        local cs = bool_default(case_sensitive, true)
        local hay = lower_if(s, cs)
        local set = make_char_set(which, cs)
        local last = #hay - 1
        if off ~= nil then
            last = num_int(off)
            if last > #hay - 1 then last = #hay - 1 end
        end
        if last < 0 then return -1 end
        for i = last + 1, 1, -1 do
            if set[hay:sub(i, i)] then return i - 1 end
        end
        return -1
    end

    impls.DzStringFindLastNotOf = function(_, s, which, off, case_sensitive)
        s = str_arg(s)
        local cs = bool_default(case_sensitive, true)
        local hay = lower_if(s, cs)
        local set = make_char_set(which, cs)
        local last = #hay - 1
        if off ~= nil then
            last = num_int(off)
            if last > #hay - 1 then last = #hay - 1 end
        end
        if last < 0 then return -1 end
        for i = last + 1, 1, -1 do
            if not set[hay:sub(i, i)] then return i - 1 end
        end
        return -1
    end

    impls.DzStringInsert = function(_, s, position, which)
        s = str_arg(s)
        local pos = num_int(position)
        if pos < 0 then pos = 0 end
        if pos > #s then pos = #s end
        return s:sub(1, pos) .. str_arg(which) .. s:sub(pos + 1)
    end

    impls.DzStringReplace = function(_, s, which, replace_with, case_sensitive)
        s = str_arg(s)
        local needle = str_arg(which)
        if needle == '' then return s end
        local cs = bool_default(case_sensitive, true)
        local hay = lower_if(s, cs)
        local nd = lower_if(needle, cs)
        local repl = str_arg(replace_with)
        local out = {}
        local i = 1
        while true do
            local a, b = hay:find(nd, i, true)
            if not a then
                out[#out + 1] = s:sub(i)
                break
            end
            out[#out + 1] = s:sub(i, a - 1)
            out[#out + 1] = repl
            i = b + 1
        end
        return table.concat(out)
    end

    impls.DzStringReverse = function(_, s)
        -- 按字节反转（与 JASS 字符串的字节语义一致；UTF-8 多字节不保证可读）
        return str_arg(s):reverse()
    end

    local function trim_left(s)
        local out = str_arg(s):gsub('^%s+', '')
        return out
    end
    local function trim_right(s)
        local out = str_arg(s):gsub('%s+$', '')
        return out
    end

    impls.DzStringTrimLeft = function(_, s) return trim_left(s) end
    impls.DzStringTrimRight = function(_, s) return trim_right(s) end
    impls.DzStringTrim = function(_, s) return trim_right(trim_left(s)) end

    ---------------------------------------------------------------------------
    -- 3. 特效属性（与 japi.lua 的 state.japi_effect 共用同一张表）
    ---------------------------------------------------------------------------
    local function effect_state(value, where)
        return state_of(value, 'effect', where)
    end

    local function effect_props(st)
        local p = st.japi_effect
        if not p then
            p = {
                x = num_real(st.x),
                y = num_real(st.y),
                z = num_real(st.z),
                size = 1.0,
                color = 0xFFFFFFFF,
                visible = true,
                fog_visible = true,
                mask_visible = true,
                speed = 1.0,
                matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 },
            }
            st.japi_effect = p
        end
        if p.vertex_color == nil then p.vertex_color = p.color or 0xFFFFFFFF end
        if p.vertex_alpha == nil then p.vertex_alpha = 255 end
        if p.always_render == nil then p.always_render = false end
        if p.fog_visible == nil then p.fog_visible = true end
        if p.mask_visible == nil then p.mask_visible = true end
        if p.visible == nil then p.visible = true end
        if p.group_blacklist == nil then p.group_blacklist = false end
        return p
    end

    local function effect_xy(st)
        local p = st.japi_effect
        if p and p.x ~= nil then return num_real(p.x), num_real(p.y) end
        return num_real(st.x), num_real(st.y)
    end

    impls.DzGetEffectVertexColor = function(_, effect)
        local st = effect_state(effect, 'DzGetEffectVertexColor')
        if not st then return 0xFFFFFFFF end
        return num_int(effect_props(st).vertex_color)
    end

    impls.DzGetEffectVertexAlpha = function(_, effect)
        local st = effect_state(effect, 'DzGetEffectVertexAlpha')
        if not st then return 255 end
        return num_int(effect_props(st).vertex_alpha)
    end

    impls.DzSetEffectVertexColor = function(_, effect, color)
        local st = effect_state(effect, 'DzSetEffectVertexColor')
        if not st then return end
        local p = effect_props(st)
        p.vertex_color = num_int(color)
        p.color = num_int(color)
    end

    impls.DzSetEffectVertexAlpha = function(_, effect, alpha)
        local st = effect_state(effect, 'DzSetEffectVertexAlpha')
        if not st then return end
        local p = effect_props(st)
        local a = num_int(alpha) & 0xFF
        p.vertex_alpha = a
        -- 与 EXGetEffectColor 的 0xAARRGGBB 表示保持同步
        p.color = (num_int(p.color or 0xFFFFFFFF) & 0x00FFFFFF) | (a << 24)
    end

    impls.DzSetEffectPos = function(_, effect, x, y, z)
        local st = effect_state(effect, 'DzSetEffectPos')
        if not st then return end
        local p = effect_props(st)
        local nx, ny, nz = num_real(x), num_real(y), num_real(z)
        p.x, p.y, p.z = nx, ny, nz
        st.x, st.y, st.z = nx, ny, nz
    end

    impls.DzSetEffectScale = function(_, effect, scale)
        local st = effect_state(effect, 'DzSetEffectScale')
        if not st then return end
        effect_props(st).size = num_real(scale)
    end

    impls.DzSetEffectVisible = function(_, effect, enable)
        local st = effect_state(effect, 'DzSetEffectVisible')
        if not st then return end
        effect_props(st).visible = bool_arg(enable)
    end

    impls.DzSetEffectFogVisible = function(_, effect, is_visible)
        local st = effect_state(effect, 'DzSetEffectFogVisible')
        if not st then return end
        effect_props(st).fog_visible = bool_arg(is_visible)
    end

    impls.DzSetEffectMaskVisible = function(_, effect, is_visible)
        local st = effect_state(effect, 'DzSetEffectMaskVisible')
        if not st then return end
        effect_props(st).mask_visible = bool_arg(is_visible)
    end

    impls.DzSetEffectAlwaysRender = function(_, effect, flag)
        local st = effect_state(effect, 'DzSetEffectAlwaysRender')
        if not st then return false end
        effect_props(st).always_render = bool_arg(flag)
        return true
    end

    impls.DzSetEffectGroupBlacklist = function(_, effect, flag)
        local st = effect_state(effect, 'DzSetEffectGroupBlacklist')
        if not st then return false end
        effect_props(st).group_blacklist = bool_arg(flag)
        return true
    end

    impls.DzSetEffectTeamColor = function(_, effect, player_id)
        local st = effect_state(effect, 'DzSetEffectTeamColor')
        if not st then return end
        effect_props(st).team_color = num_int(player_id)
    end

    impls.DzSetEffectModel = function(_, effect, model)
        local st = effect_state(effect, 'DzSetEffectModel')
        if not st then return end
        local path = str_arg(model)
        effect_props(st).model = path
        st.model = path
        if path ~= '' then S.model_cache[path] = true end
    end

    impls.DzSetEffectAnimation = function(_, effect, index, flag)
        local st = effect_state(effect, 'DzSetEffectAnimation')
        if not st then return end
        local p = effect_props(st)
        p.animation = num_int(index)
        p.animation_flag = num_int(flag)
        st.animation = num_int(index)
    end

    impls.DzPlayEffectAnimation = function(_, effect, anim, link)
        local st = effect_state(effect, 'DzPlayEffectAnimation')
        if not st then return end
        local p = effect_props(st)
        p.animation = str_arg(anim)
        p.animation_link = str_arg(link)
        st.animation = str_arg(anim)
    end

    impls.DzSetEffectAttachedModelScale = function(_, effect, sx, sy, sz)
        local st = effect_state(effect, 'DzSetEffectAttachedModelScale')
        if not st then return false end
        effect_props(st).attached_scale = { num_real(sx), num_real(sy), num_real(sz) }
        return true
    end

    impls.DzEffectReplayBirth = function(_, effect)
        local st = effect_state(effect, 'DzEffectReplayBirth')
        if not st then return end
        local p = effect_props(st)
        p.replayed = true
        p.replay_count = (p.replay_count or 0) + 1
    end

    impls.DzEffectBindEffect = function(_, agent, attach_name, effect)
        local bind = api:impl_of('jass.japi', 'BindEffect')
        if bind then
            bind(ctx, agent, attach_name, effect)
            return
        end
        local st = effect_state(effect, 'DzEffectBindEffect')
        if not st then return end
        local p = effect_props(st)
        p.bound_to = agent
        p.attach_point = str_arg(attach_name)
    end

    impls.DzUpdateEffectSmartPosition = function(_, effect)
        local st, rec = effect_state(effect, 'DzUpdateEffectSmartPosition')
        if not st or not rec then return false end
        local p = effect_props(st)
        local target = p.bound_to or st.target
        local ts = rec_alive(target, nil)
        if ts and ts.state then
            local x, y = num_real(ts.state.x), num_real(ts.state.y)
            local z = num_real(ts.state.z)
            p.x, p.y, p.z = x, y, z
            st.x, st.y, st.z = x, y, z
        end
        p.smart_position_updated_at = ctx.sched.now
        return true
    end

    impls.DzDieEffectTimed = function(_, effect, seconds)
        local st, rec = effect_state(effect, 'DzDieEffectTimed')
        if not st or not rec then return false end
        local delay = num_real(seconds)
        local function die()
            local r = handle:rec_of(effect)
            if not r or r.destroyed then return end
            local destroy = api:impl_of('jass.common', 'DestroyEffect')
            if destroy then
                destroy(ctx, effect)
            else
                handle:destroy(effect, 'DzDieEffectTimed')
            end
        end
        if delay <= 0.0 then
            die()
        else
            ctx.sched:delay(delay, die, 'DzDieEffectTimed')
        end
        return true
    end

    ---------------------------------------------------------------------------
    -- 4. 特效组（dzeffectgroup 句柄：{ list=effect[], set=handleId -> count }）
    ---------------------------------------------------------------------------
    local function effect_group_state(value, where)
        return state_of(value, 'dzeffectgroup', where)
    end

    local function group_clear(st)
        local old = #st.list
        st.list = {}
        st.set = {}
        return old
    end

    local function group_add(st, effect, allow_duplicate)
        local id = handle:id_of(effect)
        if id == 0 then return false end
        local count = st.set[id] or 0
        if count > 0 and not allow_duplicate then return false end
        st.list[#st.list + 1] = effect
        st.set[id] = count + 1
        return true
    end

    impls.DzEffectGroupCreate = function()
        local group = handle:create('dzeffectgroup', { list = {}, set = {} })
        S.effect_groups = S.effect_groups or {}
        S.effect_groups[handle:id_of(group)] = group
        return group
    end

    impls.DzEffectGroupDestroy = function(_, group)
        local st, rec = effect_group_state(group, 'DzEffectGroupDestroy')
        if not st or not rec then return false end
        group_clear(st)
        if S.effect_groups then S.effect_groups[rec.id] = nil end
        handle:destroy(group, 'DzEffectGroupDestroy')
        return true
    end

    impls.DzEffectGroupAdd = function(_, group, effect, allow_duplicate)
        local st = effect_group_state(group, 'DzEffectGroupAdd')
        if not st then return 0 end
        if not effect_state(effect, 'DzEffectGroupAdd') then return #st.list end
        group_add(st, effect, bool_arg(allow_duplicate))
        return #st.list
    end

    impls.DzEffectGroupRemove = function(_, group, effect, first_only)
        local st = effect_group_state(group, 'DzEffectGroupRemove')
        if not st then return false end
        local id = handle:id_of(effect)
        if id == 0 then return false end
        local removed = 0
        local i = 1
        while i <= #st.list do
            if handle:id_of(st.list[i]) == id then
                table.remove(st.list, i)
                removed = removed + 1
                if bool_arg(first_only) then break end
            else
                i = i + 1
            end
        end
        if removed > 0 then
            local left = (st.set[id] or removed) - removed
            if left > 0 then st.set[id] = left else st.set[id] = nil end
            return true
        end
        return false
    end

    impls.DzEffectGroupContains = function(_, group, effect)
        local st = effect_group_state(group, 'DzEffectGroupContains')
        if not st then return false end
        local id = handle:id_of(effect)
        if id == 0 then return false end
        return (st.set[id] or 0) > 0
    end

    impls.DzEffectGroupGetSize = function(_, group)
        local st = effect_group_state(group, 'DzEffectGroupGetSize')
        if not st then return 0 end
        return #st.list
    end

    impls.DzEffectGroupAt = function(_, group, index)
        local st = effect_group_state(group, 'DzEffectGroupAt')
        if not st then return nil end
        local i = num_int(index) + 1 -- 0 起点
        local effect = st.list[i]
        if effect == nil then return nil end
        if not handle:is_valid(effect) then return nil end
        return effect
    end

    impls.DzEffectGroupClear = function(_, group)
        local st = effect_group_state(group, 'DzEffectGroupClear')
        if not st then return 0 end
        return group_clear(st)
    end

    local function enum_effects_into(st, clear, allow_duplicate, predicate)
        if clear then group_clear(st) end
        local added = 0
        for effect, rec in handle:iter_alive 'effect' do
            if not rec.destroyed and predicate(rec.state, effect) then
                if group_add(st, effect, allow_duplicate) then added = added + 1 end
            end
        end
        return added
    end

    impls.DzEffectGroupEnumRange = function(_, group, x, y, radius, clear, allow_duplicate)
        local st = effect_group_state(group, 'DzEffectGroupEnumRange')
        if not st then return 0 end
        local px, py = num_real(x), num_real(y)
        local r = math.max(0.0, num_real(radius))
        local r2 = r * r
        return enum_effects_into(st, bool_arg(clear), bool_arg(allow_duplicate), function(es)
            local ex, ey = effect_xy(es)
            local dx, dy = ex - px, ey - py
            return dx * dx + dy * dy <= r2
        end)
    end

    impls.DzEffectGroupEnumRect = function(_, group, rect, clear, allow_duplicate)
        local st = effect_group_state(group, 'DzEffectGroupEnumRect')
        if not st then return 0 end
        local rs = state_of(rect, 'rect', 'DzEffectGroupEnumRect')
        if not rs then return 0 end
        return enum_effects_into(st, bool_arg(clear), bool_arg(allow_duplicate), function(es)
            local ex, ey = effect_xy(es)
            return ex >= rs.minx and ex <= rs.maxx and ey >= rs.miny and ey <= rs.maxy
        end)
    end

    impls.DzGetEnumEffect = function()
        local e = ctx.enum_effect
        if e == nil then e = S.enum_effect end
        if e ~= nil and not handle:is_valid(e) then return nil end
        return e
    end

    impls.DzForEffectGroup = function(_, group, callback)
        local st = effect_group_state(group, 'DzForEffectGroup')
        if not st then return 0 end
        local fn = H.code(ctx, callback, 'DzForEffectGroup')
        if not fn then return 0 end
        local snapshot = {}
        for _, effect in ipairs(st.list) do
            if handle:is_valid(effect) then snapshot[#snapshot + 1] = effect end
        end
        local saved_enum = ctx.enum_effect
        local count = 0
        for _, effect in ipairs(snapshot) do
            ctx.enum_effect = effect
            local ok, err = xpcall(function() return fn(effect) end, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            if not ok then
                ctx.enum_effect = saved_enum
                ctx.errors:capture('runtime', err, { origin = 'DzForEffectGroup 的回调' })
                error('DzForEffectGroup: 回调出错，已中止本次枚举', 0)
            end
            count = count + 1
        end
        ctx.enum_effect = saved_enum
        return count
    end

    impls.DzHandle2EffectGroup = function(_, handle_id)
        local rec = handle:rec_of(handle_id)
        if not rec or rec.destroyed or rec.type ~= 'dzeffectgroup' then return nil end
        return handle:wrap(rec)
    end

    ---------------------------------------------------------------------------
    -- 5. 物品属性（与 japi.lua 的 EXItemMat*/EXSetItemSize/EXSetItemColor 共用 state.japi）
    ---------------------------------------------------------------------------
    local function item_bag(value, where)
        local st = state_of(value, 'item', where)
        if not st then return nil end
        local bag = bag_of(st)
        if bag.matrix == nil then bag.matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 } end
        if bag.size == nil then bag.size = 0.0 end
        if bag.color == nil then bag.color = 0xFFFFFFFF end
        if bag.collision_size == nil then bag.collision_size = 0.0 end
        return bag
    end

    impls.DzItemGetSize = function(_, item)
        local bag = item_bag(item, 'DzItemGetSize')
        return bag and num_real(bag.size) or 0.0
    end
    impls.DzItemSetSize = function(_, item, size)
        local bag = item_bag(item, 'DzItemSetSize')
        if bag then bag.size = num_real(size) end
    end
    impls.DzItemGetVertexColor = function(_, item)
        local bag = item_bag(item, 'DzItemGetVertexColor')
        return bag and num_int(bag.color) or 0xFFFFFFFF
    end
    impls.DzItemMatReset = function(_, item)
        local bag = item_bag(item, 'DzItemMatReset')
        if bag then bag.matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 } end
    end
    impls.DzItemMatRotateX = function(_, item, value)
        local bag = item_bag(item, 'DzItemMatRotateX')
        if bag then bag.matrix[4] = num_real(value) end
    end
    impls.DzItemMatRotateY = function(_, item, value)
        local bag = item_bag(item, 'DzItemMatRotateY')
        if bag then bag.matrix[5] = num_real(value) end
    end
    impls.DzItemMatRotateZ = function(_, item, value)
        local bag = item_bag(item, 'DzItemMatRotateZ')
        if bag then bag.matrix[6] = num_real(value) end
    end
    impls.DzItemMatScale = function(_, item, x, y, z)
        local bag = item_bag(item, 'DzItemMatScale')
        if bag then
            bag.matrix[1], bag.matrix[2], bag.matrix[3] = num_real(x), num_real(y), num_real(z)
        end
    end
    impls.DzGetItemCollisionSize = function(_, item)
        local bag = item_bag(item, 'DzGetItemCollisionSize')
        return bag and num_real(bag.collision_size) or 0.0
    end
    impls.DzSetItemCollisionSize = function(_, item, size)
        local bag = item_bag(item, 'DzSetItemCollisionSize')
        if bag then bag.collision_size = num_real(size) end
    end

    ---------------------------------------------------------------------------
    -- 6. 文字标签（texttag）：阴影颜色 / 起始透明度 / 字体 / 最大数量
    ---------------------------------------------------------------------------
    local function texttag_state(value, where)
        return state_of(value, 'texttag', where)
    end

    impls.DzTextTagSetShadowColor = function(_, tag, color)
        local st = texttag_state(tag, 'DzTextTagSetShadowColor')
        if st then st.japi_shadow_color = num_int(color) end
    end
    impls.DzTextTagGetShadowColor = function(_, tag)
        local st = texttag_state(tag, 'DzTextTagGetShadowColor')
        if st and st.japi_shadow_color ~= nil then return num_int(st.japi_shadow_color) end
        return 0xFF000000
    end
    impls.DzTextTagSetStartAlpha = function(_, tag, alpha)
        local st = texttag_state(tag, 'DzTextTagSetStartAlpha')
        if st then st.japi_start_alpha = num_int(alpha) end
    end
    impls.DzTextTagSetFont = function(_, file_name)
        S.texttag_font = str_arg(file_name)
    end
    impls.DzTextTagGetFont = function()
        return str_arg(S.texttag_font)
    end
    impls.SetTextTagMaxCount = function(_, count)
        S.texttag_max_count = num_int(count)
    end

    ---------------------------------------------------------------------------
    -- 7. 单位组 / 选中单位查询
    ---------------------------------------------------------------------------
    impls.DzGroupGetCount = function(_, group)
        local st = state_of(group, 'group', 'DzGroupGetCount')
        if not st then return 0 end
        return #st.list
    end

    impls.DzGroupGetUnitAt = function(_, group, index)
        local st = state_of(group, 'group', 'DzGroupGetUnitAt')
        if not st then return nil end
        local i = num_int(index) + 1 -- 0 起点
        local unit = st.list[i]
        if unit ~= nil and handle:is_valid(unit) then return unit end
        return nil
    end

    local function selected_units()
        local list = {}
        if type(S.local_selected_units) == 'table' then
            for _, unit in ipairs(S.local_selected_units) do
                if handle:is_valid(unit) then list[#list + 1] = unit end
            end
            return list
        end
        for unit, rec in handle:iter_alive 'unit' do
            if rec.state.selected == true then list[#list + 1] = unit end
        end
        if #list == 0 and S.input and S.input.select_unit ~= nil then
            local rec = rec_alive(S.input.select_unit, nil)
            if rec and rec.type == 'unit' then list[1] = handle:wrap(rec) end
        end
        return list
    end

    impls.DzGetLocalSelectUnitCount = function()
        return #selected_units()
    end

    impls.DzGetLocalSelectUnit = function(_, index)
        local list = selected_units()
        return list[num_int(index) + 1]
    end

    impls.DzGetSelectedLeaderUnit = function()
        local saved = S.selected_leader_unit
        if saved ~= nil then
            local rec = rec_alive(saved, nil)
            if rec and rec.type == 'unit' then return handle:wrap(rec) end
        end
        local list = selected_units()
        for _, unit in ipairs(list) do
            local rec = handle:rec_of(unit)
            if rec and rec.state.hero then return unit end
        end
        return list[1]
    end

    impls.GetPlayerSelectedUnit = function(_, player_index)
        local idx = num_int(player_index)
        local rec = handle:rec_of(player_index)
        if rec and rec.type == 'player' and rec.state then idx = num_int(rec.state.index) end
        if type(S.player_selected_units) == 'table' then
            local list = S.player_selected_units[idx]
            if type(list) == 'table' then
                for _, unit in ipairs(list) do
                    if handle:is_valid(unit) then return unit end
                end
            end
        end
        local fallback = nil
        for unit, rec in handle:iter_alive 'unit' do
            local st = rec.state
            if st.selected == true then
                if st.selected_by == idx then return unit end
                if (st.selected_by == nil) and fallback == nil then fallback = unit end
            end
        end
        return fallback
    end

    local function valid_item_handle(value)
        local rec = rec_alive(value, nil)
        if rec and rec.type == 'item' then return handle:wrap(rec) end
        return nil
    end

    impls.DzGetLastSelectedItem = function()
        local data = current_event_data()
        if data and data.item ~= nil then
            local item = valid_item_handle(data.item)
            if item then return item end
        end
        return valid_item_handle(S.last_selected_item)
    end

    impls.DzGetPlayerLastSelectedItem = function(_, player)
        local pst = ctx:player_state(player)
        local idx = pst and pst.index or -1
        local table_ = S.player_last_selected_item
        if type(table_) == 'table' then
            local item = valid_item_handle(table_[idx])
            if item then return item end
        end
        return nil
    end

    impls.DzGetActivePatron = function(_, store, player)
        local ust, urec = state_of(store, 'unit', 'DzGetActivePatron')
        local pst = ctx:player_state(player)
        local pidx = pst and pst.index or -1
        if not urec then return nil end
        local bag = ust.japi
        if bag and bag.active_patron ~= nil then
            local ap = bag.active_patron
            if type(ap) == 'table' then ap = ap[pidx] end
            local rec = rec_alive(ap, nil)
            if rec and rec.type == 'unit' then return handle:wrap(rec) end
        end
        local map = S.active_patron
        if type(map) == 'table' then
            local by_store = map[urec.id]
            if type(by_store) == 'table' then
                local u = by_store[pidx]
                if handle:is_valid(u) then return u end
            end
            local u = map[urec.id .. ':' .. tostring(pidx)]
            if handle:is_valid(u) then return u end
        end
        return nil
    end

    ---------------------------------------------------------------------------
    -- 8. 构建/目标/选择/换装事件上下文
    ---------------------------------------------------------------------------
    local function context_value(store_name, keys, default)
        local data = current_event_data()
        if data then
            for _, key in ipairs(keys) do
                if data[key] ~= nil then return data[key] end
            end
        end
        local store = S[store_name]
        if type(store) == 'table' then
            for _, key in ipairs(keys) do
                if store[key] ~= nil then return store[key] end
            end
        end
        for _, key in ipairs(keys) do
            if S[key] ~= nil then return S[key] end
        end
        return default
    end

    impls.DzGetOnBuildAgent = function()
        return context_value('on_build', { 'agent', 'on_build_agent', 'build_agent', 'builder' }, nil)
    end
    impls.DzGetOnBuildOrderId = function()
        return num_int(context_value('on_build', { 'order_id', 'on_build_order_id' }, 0))
    end
    impls.DzGetOnBuildOrderType = function()
        return num_int(context_value('on_build', { 'order_type', 'on_build_order_type' }, 0))
    end
    impls.DzGetOnTargetAbilId = function()
        return num_int(context_value('on_target', { 'abil_id', 'on_target_abil_id', 'ability_id' }, 0))
    end
    impls.DzGetOnTargetAgent = function()
        return context_value('on_target', { 'agent', 'on_target_agent', 'target' }, nil)
    end
    impls.DzGetOnTargetInstantTarget = function()
        return context_value('on_target', { 'instant_target', 'on_target_instant_target' }, nil)
    end
    impls.DzGetOnTargetOrderId = function()
        return num_int(context_value('on_target', { 'order_id', 'on_target_order_id' }, 0))
    end
    impls.DzGetOnTargetOrderType = function()
        return num_int(context_value('on_target', { 'order_type', 'on_target_order_type' }, 0))
    end

    impls.DzGetSwapItemSlotEventFromSlotID = function()
        return num_int(context_value('swap_item_slot', { 'from_slot', 'from_slot_id', 'from' }, 0))
    end
    impls.DzGetSwapItemSlotEventToSlotID = function()
        return num_int(context_value('swap_item_slot', { 'to_slot', 'to_slot_id', 'to' }, 0))
    end

    impls.DzAsyncGetCurrentBuildingAbilityId = function()
        return num_int(context_value('async_building', { 'ability_id', 'building_ability_id' }, 0))
    end
    impls.DzAsyncGetCurrentBuildingUnitId = function()
        return num_int(context_value('async_building', { 'unit_id', 'building_unit_id' }, 0))
    end
    impls.DzGetLocalChatRecipient = function()
        return num_int(S.local_chat_recipient or 0)
    end

    impls.GetCmEventId = function()
        local ev = ctx.current_event
        if ev then
            if ev.data and ev.data.cm_event_id ~= nil then return num_int(ev.data.cm_event_id) end
            if ev.id ~= nil then return num_int(ev.id) end
        end
        return num_int(S.cm_event_id or 0)
    end

    impls.GetCmUnit = function()
        local ev = ctx.current_event
        local unit = nil
        if ev then
            if ev.data and ev.data.cm_unit ~= nil then unit = ev.data.cm_unit end
            if unit == nil then unit = ev.unit end
            if unit == nil and ev.data and ev.data.unit ~= nil then unit = ev.data.unit end
        end
        if unit == nil then unit = S.cm_unit end
        if unit ~= nil and handle:is_valid(unit) then return unit end
        return nil
    end

    impls.RegisterCmScriptEvent = function(_, event_id)
        S.cm_events = S.cm_events or {}
        S.cm_events[num_int(event_id)] = true
        return true
    end

    impls.SetCmScriptCallback = function(_, callback)
        S.cm_callback = callback
    end

    impls.GetCurrentFilter = function()
        if ctx.current_filter ~= nil then return ctx.current_filter end
        local ev = ctx.current_event
        if ev and ev.filter ~= nil then return ev.filter end
        if S.current_filter ~= nil then return S.current_filter end
        return nil
    end

    ---------------------------------------------------------------------------
    -- 9. 物编 DB 创建 + 字段写入（SetItem/Destructable/UpgradeField*）
    ---------------------------------------------------------------------------
    S.object_db = S.object_db or {}
    local DB_KINDS = { ability = true, buff = true, destructable = true, doodad = true,
        item = true, unit = true, upgrade = true }
    for kind in pairs(DB_KINDS) do
        S.object_db[kind] = S.object_db[kind] or {}
    end

    local function new_db_record(kind, id, parent_id)
        local store = S.object_db[kind]
        local rec = {
            kind = kind,
            id = num_int(id),
            parent = num_int(parent_id),
            fields = {},
            levels = {},
            created_at = ctx.sched.now,
        }
        store[rec.id] = rec
        return rec
    end

    for kind in pairs(DB_KINDS) do
        local name = 'Create' .. kind:sub(1, 1):upper() .. kind:sub(2) .. 'DB'
        impls[name] = function(_, parent_id, child_id)
            local child = num_int(child_id)
            if child == 0 then return false end
            new_db_record(kind, child, parent_id)
            return true
        end
    end

    local function db_record(kind, id)
        local store = S.object_db[kind]
        local key = num_int(id)
        local rec = store[key]
        if not rec then rec = new_db_record(kind, key, 0) end
        return rec
    end

    local FIELD_KINDS = { 'integer', 'real', 'string' }
    local FIELD_CONVERT = {
        integer = num_int,
        real = num_real,
        string = str_arg,
    }
    local FIELD_NAMES = {
        integer = 'Integer',
        real = 'Real',
        string = 'String',
    }

    local function install_field_setter(kind, with_level)
        for _, field_kind in ipairs(FIELD_KINDS) do
            local name = 'Set' .. kind:sub(1, 1):upper() .. kind:sub(2) ..
                'Field' .. FIELD_NAMES[field_kind]
            local convert = FIELD_CONVERT[field_kind]
            if with_level then
                impls[name] = function(_, id, field_id, level, value)
                    local rec = db_record(kind, id)
                    local lv = num_int(level)
                    if lv < 1 then lv = 1 end
                    rec.levels[lv] = rec.levels[lv] or {}
                    local slot = rec.levels[lv][num_int(field_id)]
                    if type(slot) ~= 'table' then slot = {}; rec.levels[lv][num_int(field_id)] = slot end
                    slot[field_kind] = convert(value)
                    return true
                end
            else
                impls[name] = function(_, id, field_id, value)
                    local rec = db_record(kind, id)
                    local slot = rec.fields[num_int(field_id)]
                    if type(slot) ~= 'table' then slot = {}; rec.fields[num_int(field_id)] = slot end
                    slot[field_kind] = convert(value)
                    return true
                end
            end
        end
    end

    install_field_setter('item', false)
    install_field_setter('destructable', false)
    install_field_setter('upgrade', true)

    ---------------------------------------------------------------------------
    -- 10. 哈希表句柄（DzSaveHandleId / SaveDzEffectGroupHandle 等）
    ---------------------------------------------------------------------------
    local function hashtable_state(value, where)
        return state_of(value, 'hashtable', where)
    end

    local function hash_get(st, parent, child)
        local bucket = st.parents[parent]
        return bucket and bucket[child]
    end

    local function hash_set(st, parent, child, entry)
        local bucket = st.parents[parent]
        if not bucket then
            bucket = {}
            st.parents[parent] = bucket
        end
        bucket[child] = entry
    end

    impls.DzSaveHandleId = function(_, table_handle, parent_key, child_key, handle_id)
        local st = hashtable_state(table_handle, 'DzSaveHandleId')
        if not st then return false end
        local id = handle_id
        if type(id) == 'table' then id = handle:id_of(id) end
        hash_set(st, num_int(parent_key), num_int(child_key),
            { kind = 'integer', value = num_int(id) })
        return true
    end

    impls.DzSaveHandleIdEx = function(_, table_handle, parent_key, child_key, handle_id, handle_type)
        local st = hashtable_state(table_handle, 'DzSaveHandleIdEx')
        if not st then return false end
        local id = handle_id
        if type(id) == 'table' then id = handle:id_of(id) end
        hash_set(st, num_int(parent_key), num_int(child_key), {
            kind = 'integer',
            value = num_int(id),
            handle_type = num_int(handle_type),
        })
        return true
    end

    impls.DzLoadHandleId = function(_, table_handle, parent_key, child_key)
        local st = hashtable_state(table_handle, 'DzLoadHandleId')
        if not st then return 0 end
        local entry = hash_get(st, num_int(parent_key), num_int(child_key))
        if entry and entry.kind == 'integer' then return num_int(entry.value) end
        if entry and entry.kind == 'handle' and entry.value ~= nil then
            return handle:id_of(entry.value)
        end
        return 0
    end

    impls.SaveDzEffectGroupHandle = function(_, table_handle, parent_key, child_key, group)
        local st = hashtable_state(table_handle, 'SaveDzEffectGroupHandle')
        if not st then return false end
        if not effect_group_state(group, 'SaveDzEffectGroupHandle') then return false end
        hash_set(st, num_int(parent_key), num_int(child_key), {
            kind = 'handle',
            value = group,
            handle_type = 'dzeffectgroup',
        })
        return true
    end

    impls.LoadDzEffectGroupHandle = function(_, table_handle, parent_key, child_key)
        local st = hashtable_state(table_handle, 'LoadDzEffectGroupHandle')
        if not st then return nil end
        local entry = hash_get(st, num_int(parent_key), num_int(child_key))
        if not entry then return nil end
        if entry.kind ~= 'handle' and entry.kind ~= 'dzeffectgroup' then return nil end
        local rec = rec_alive(entry.value, 'LoadDzEffectGroupHandle')
        if rec and rec.type == 'dzeffectgroup' then return handle:wrap(rec) end
        return nil
    end

    ---------------------------------------------------------------------------
    -- 11. XLSX（CSV/TSV 文本直读；二进制 xlsx 只能建立空工作簿）
    ---------------------------------------------------------------------------
    S.xlsx = S.xlsx or { next_handle = 0, docs = {}, failed = {} }
    S.xlsx.docs = S.xlsx.docs or {}
    S.xlsx.failed = S.xlsx.failed or {}
    S.xlsx.next_handle = S.xlsx.next_handle or 0

    local TYPE_EMPTY, TYPE_BOOLEAN, TYPE_INTEGER, TYPE_FLOAT, TYPE_STRING = 0, 1, 2, 3, 4

    local function classify_cell(text)
        local trimmed = text:match('^%s*(.-)%s*$')
        if trimmed == '' then return { type = TYPE_EMPTY, value = '' } end
        local lower = trimmed:lower()
        if lower == 'true' then return { type = TYPE_BOOLEAN, value = true } end
        if lower == 'false' then return { type = TYPE_BOOLEAN, value = false } end
        if trimmed:match('^[+-]?%d+$') then
            local int = math.tointeger(tonumber(trimmed))
            if int then return { type = TYPE_INTEGER, value = int } end
        end
        local number = tonumber(trimmed)
        if number then return { type = TYPE_FLOAT, value = number + 0.0 } end
        return { type = TYPE_STRING, value = text }
    end

    local function parse_csv_text(text, delimiter)
        text = text:gsub('^\239\187\191', '')
        delimiter = delimiter or ','
        local rows, row, field, in_quotes = {}, {}, {}, false
        local col = 0
        local function end_field()
            col = col + 1
            row[col] = table.concat(field)
            field = {}
        end
        local function end_row()
            if col > 0 or #field > 0 then end_field() end
            if col > 0 then
                rows[#rows + 1] = row
                row, col = {}, 0
            end
        end
        local i, n = 1, #text
        while i <= n do
            local ch = text:sub(i, i)
            if in_quotes then
                if ch == '"' then
                    if text:sub(i + 1, i + 1) == '"' then
                        field[#field + 1] = '"'
                        i = i + 1
                    else
                        in_quotes = false
                    end
                else
                    field[#field + 1] = ch
                end
            else
                if ch == '"' and #field == 0 then
                    in_quotes = true
                elseif ch == delimiter then
                    end_field()
                elseif ch == '\n' then
                    end_row()
                elseif ch ~= '\r' then
                    field[#field + 1] = ch
                end
            end
            i = i + 1
        end
        if #field > 0 or col > 0 then
            end_field()
            rows[#rows + 1] = row
        end
        return rows
    end

    local function sheet_from_rows(rows)
        local cells, max_col = {}, 0
        for r, row in ipairs(rows) do
            local c_row = {}
            for c, value in ipairs(row) do
                c_row[c] = classify_cell(value)
                if c > max_col then max_col = c end
            end
            cells[r] = c_row
        end
        return { cells = cells, row_count = #rows, col_count = max_col }
    end

    local function xlsx_doc(handle_id)
        return S.xlsx.docs[num_int(handle_id)]
    end

    local function xlsx_sheet(handle_id, sheet_name)
        local doc = xlsx_doc(handle_id)
        if not doc then return nil end
        local name = str_arg(sheet_name)
        if name == '' then name = doc.sheet_names and doc.sheet_names[1] or 'Sheet1' end
        return doc.sheets[name]
    end

    local function xlsx_cell(handle_id, sheet_name, row, column)
        local sheet = xlsx_sheet(handle_id, sheet_name)
        if not sheet then return nil end
        local r = sheet.cells[num_int(row)]
        if type(r) ~= 'table' then return nil end
        return r[num_int(column)]
    end

    local function xlsx_count(sheet, field, other)
        if not sheet then return 0 end
        if sheet[field] ~= nil then return num_int(sheet[field]) end
        local max = 0
        if sheet.cells then
            for key in pairs(sheet.cells) do
                if key > max then max = key end
            end
        end
        sheet[field] = max
        return max
    end

    impls.DzXlsxOpen = function(_, file_path)
        local path = str_arg(file_path)
        if path == '' then return 0 end
        local f = io.open(path, 'rb')
        if not f then
            S.xlsx.failed[#S.xlsx.failed + 1] = path
            return 0
        end
        local content = f:read('a') or ''
        f:close()
        S.xlsx.next_handle = S.xlsx.next_handle + 1
        local doc_id = S.xlsx.next_handle
        local doc = { handle = doc_id, path = path, sheets = {}, sheet_names = {} }
        if content:sub(1, 2) == 'PK' then
            doc.zip = true
            doc.note = 'binary xlsx/zip is not parsed in local sim; workbook is empty'
            log_once('xlsx_zip', '[japi-misc] DzXlsxOpen: 本地没有 zip/xlsx 解析库，二进制工作簿按空表建立句柄')
        else
            local delimiter = ','
            if not content:find(',', 1, true) and content:find('\t', 1, true) then delimiter = '\t' end
            doc.sheets.Sheet1 = sheet_from_rows(parse_csv_text(content, delimiter))
            doc.sheet_names[1] = 'Sheet1'
        end
        S.xlsx.docs[doc_id] = doc
        return doc_id
    end

    impls.DzXlsxClose = function(_, doc_handle)
        local id = num_int(doc_handle)
        if S.xlsx.docs[id] == nil then return false end
        S.xlsx.docs[id] = nil
        return true
    end

    impls.DzXlsxWorksheetGetCellBoolean = function(_, doc_handle, sheet_name, row, column)
        local cell = xlsx_cell(doc_handle, sheet_name, row, column)
        if not cell then return false end
        if cell.type == TYPE_BOOLEAN then return cell.value == true end
        if cell.type == TYPE_INTEGER or cell.type == TYPE_FLOAT then return num_real(cell.value) ~= 0.0 end
        if cell.type == TYPE_STRING then
            local v = str_arg(cell.value):lower()
            return v == 'true' or v == '1'
        end
        return false
    end

    impls.DzXlsxWorksheetGetCellFloat = function(_, doc_handle, sheet_name, row, column)
        local cell = xlsx_cell(doc_handle, sheet_name, row, column)
        if not cell then return 0.0 end
        if cell.type == TYPE_BOOLEAN then return cell.value and 1.0 or 0.0 end
        if cell.type == TYPE_INTEGER or cell.type == TYPE_FLOAT then return num_real(cell.value) end
        if cell.type == TYPE_STRING then return tonumber(cell.value) or 0.0 end
        return 0.0
    end

    impls.DzXlsxWorksheetGetCellInteger = function(_, doc_handle, sheet_name, row, column)
        local cell = xlsx_cell(doc_handle, sheet_name, row, column)
        if not cell then return 0 end
        if cell.type == TYPE_BOOLEAN then return cell.value and 1 or 0 end
        if cell.type == TYPE_INTEGER then return num_int(cell.value) end
        if cell.type == TYPE_FLOAT then return math.tointeger(cell.value) or math.floor(cell.value) end
        if cell.type == TYPE_STRING then
            local number = tonumber(cell.value)
            if number then return num_int(number) end
        end
        return 0
    end

    impls.DzXlsxWorksheetGetCellString = function(_, doc_handle, sheet_name, row, column)
        local cell = xlsx_cell(doc_handle, sheet_name, row, column)
        if not cell then return '' end
        if cell.type == TYPE_BOOLEAN then return cell.value and 'TRUE' or 'FALSE' end
        if cell.type == TYPE_STRING then return str_arg(cell.value) end
        if cell.type == TYPE_EMPTY then return '' end
        return tostring(cell.value)
    end

    impls.DzXlsxWorksheetGetCellType = function(_, doc_handle, sheet_name, row, column)
        local cell = xlsx_cell(doc_handle, sheet_name, row, column)
        return cell and cell.type or TYPE_EMPTY
    end

    impls.DzXlsxWorksheetGetColumnCount = function(_, doc_handle, sheet_name)
        local sheet = xlsx_sheet(doc_handle, sheet_name)
        if not sheet then return 0 end
        return xlsx_count(sheet, 'col_count')
    end

    impls.DzXlsxWorksheetGetRowCount = function(_, doc_handle, sheet_name)
        local sheet = xlsx_sheet(doc_handle, sheet_name)
        if not sheet then return 0 end
        return xlsx_count(sheet, 'row_count')
    end

    ---------------------------------------------------------------------------
    -- 12. 平台开关 / 状态设置（写入 S.options 等，供宿主/测试读回）
    ---------------------------------------------------------------------------
    local function set_option(key, value)
        S.options[key] = value
    end

    impls.DzDisableItemPreselectUi = function() set_option('item_preselect_ui', false) end
    impls.DzDisableUnitPreselectUi = function() set_option('unit_preselect_ui', false) end
    impls.DzDisableLoadingPressAKey = function() set_option('loading_press_a_key', false) end
    impls.DzDisableRemoveExtraDeadHero = function() set_option('remove_extra_dead_hero', false) end
    impls.DzDisableAttackSpeedLimit = function() set_option('attack_speed_limit', false) end
    impls.DzEnableHashtableSetNull = function(_, is_enable)
        set_option('hashtable_set_null', bool_arg(is_enable))
    end
    impls.DzSetBuffBarShowDuplicatedBuff = function(_, flag)
        set_option('buffbar_show_duplicated', bool_arg(flag))
    end
    impls.DzSetMoveSpeedBonusesStack = function(_, is_enable)
        set_option('move_speed_bonuses_stack', bool_arg(is_enable))
    end
    impls.DzUnlockBlpSizeLimit = function(_, enable)
        set_option('blp_size_limit_unlocked', bool_arg(enable))
    end
    impls.DzUnlockOpCodeLimit = function(_, enable)
        set_option('opcode_limit_unlocked', bool_arg(enable))
    end

    impls.DzBuffBarResize = function(_, row, col)
        S.buffbar = { row = num_int(row), col = num_int(col) }
    end

    impls.DzEnableDrawSkillPanel = function(_, unit, is_enable)
        local st = state_of(unit, 'unit', 'DzEnableDrawSkillPanel')
        if st then bag_of(st).draw_skill_panel = bool_arg(is_enable) end
    end

    impls.DzEnableDrawSkillPanelByPlayer = function(_, player, is_enable)
        local pst = ctx:player_state(player)
        if pst then pst.japi_draw_skill_panel = bool_arg(is_enable) end
    end

    impls.DzSetSpeed = function(_, ratio)
        local r = num_real(ratio)
        S.speed_ratio = r
        ctx.game.speed_ratio = r
    end

    impls.DzSetGameConstantFoodCeiling = function(_, value)
        local v = num_int(value)
        S.game_constants = S.game_constants or {}
        S.game_constants.food_ceiling = v
        ctx.game.food_ceiling = v
    end

    impls.DzSetGlobalUnitMinMaxMoveSpeed = function(_, building_min, building_max, unit_min, unit_max,
        gc_building_min, gc_building_max, gc_unit_min, gc_unit_max, harvest_min, windwalk_max)
        S.move_speed_limits = {
            building_min = num_real(building_min),
            building_max = num_real(building_max),
            unit_min = num_real(unit_min),
            unit_max = num_real(unit_max),
            gc_building_min = num_real(gc_building_min),
            gc_building_max = num_real(gc_building_max),
            gc_unit_min = num_real(gc_unit_min),
            gc_unit_max = num_real(gc_unit_max),
            harvest_min = num_real(harvest_min),
            windwalk_max = num_real(windwalk_max),
        }
    end

    impls.DzSetMinMaxAttackSpeedFactor = function(_, min_factor, max_factor)
        S.attack_speed_factor = { min = num_real(min_factor), max = num_real(max_factor) }
    end

    impls.DzSetHashtableLimit = function(_, max_count)
        S.hashtable_limit = num_int(max_count)
    end

    impls.DzSetPlayerPathFindingLimit = function(_, player, limit1, limit2, limit3, limit4)
        local pst = ctx:player_state(player)
        if not pst then return false end
        pst.pathfinding_limit = { num_int(limit1), num_int(limit2), num_int(limit3), num_int(limit4) }
        return true
    end

    impls.DzRemovePlayerTechResearched = function(_, player, tech_id, remove_levels)
        local pst = ctx:player_state(player)
        if not pst then return end
        pst.tech_researched = pst.tech_researched or {}
        local id = num_int(tech_id)
        local levels = math.max(0, num_int(remove_levels))
        local old = pst.tech_researched[id] or 0
        pst.tech_researched[id] = math.max(0, old - levels)
    end

    impls.DzSetWidgetSpriteScale = function(_, widget, scale)
        local st = widget_state(widget, 'DzSetWidgetSpriteScale')
        if st then bag_of(st).sprite_scale = num_real(scale) end
    end

    impls.DzSetWidgetTexture = function(_, agent, texture_path, replace_id)
        local st = widget_state(agent, 'DzSetWidgetTexture')
        if not st then return end
        local bag = bag_of(st)
        bag.textures = bag.textures or {}
        bag.textures[num_int(replace_id)] = str_arg(texture_path)
    end

    impls.DzWidgetSetMinimapIcon = function(_, unit, path)
        local st = state_of(unit, 'unit', 'DzWidgetSetMinimapIcon')
        if st then bag_of(st).minimap_icon = str_arg(path) end
    end

    impls.DzWidgetSetMinimapIconEnable = function(_, unit, enable)
        local st = state_of(unit, 'unit', 'DzWidgetSetMinimapIconEnable')
        if st then bag_of(st).minimap_icon_enabled = bool_arg(enable) end
    end

    impls.DzUpdateMinimap = function()
        S.minimap_update_count = (S.minimap_update_count or 0) + 1
        S.last_minimap_update = ctx.sched.now
    end

    impls.DzSetClipboard = function(_, content)
        S.clipboard = str_arg(content)
        return true
    end

    impls.DzOpenQQGroupUrl = function(_, url)
        S.qq_urls = S.qq_urls or {}
        S.qq_urls[#S.qq_urls + 1] = str_arg(url)
        log_once('qq_url', '[japi-misc] DzOpenQQGroupUrl: 本地不启动浏览器/QQ，已记录 URL 并返回 false')
        return false
    end

    impls.DzWriteLog = function(_, msg)
        local text = str_arg(msg)
        S.written_logs = S.written_logs or {}
        S.written_logs[#S.written_logs + 1] = { time = ctx.sched.now, text = text }
        ctx:log('info', text)
    end

    impls.DzPlayerSendChat = function(_, player, msg, recipient)
        local rec = handle:rec_of(player)
        local player_proxy = nil
        if rec and rec.type == 'player' and not rec.destroyed then player_proxy = handle:wrap(rec) end
        local text = str_arg(msg)
        local target = num_int(recipient)
        S.sent_chats = S.sent_chats or {}
        S.sent_chats[#S.sent_chats + 1] = {
            player = player_proxy, text = text, recipient = target, time = ctx.sched.now,
        }
        ctx:message('chat', player_proxy, text, { channel = target, recipient = target })
    end

    impls.DzPositionCanPlaceAround = function(_, x, y, collision_size, collision_type)
        local px, py = num_real(x), num_real(y)
        local cs = math.max(0.0, num_real(collision_size))
        S.last_place_query = {
            x = px, y = py, collision_size = cs, collision_type = num_int(collision_type),
        }
        -- 没有寻路网格：只做地图边界检查（与 common CreateUnit 的世界边界一致）
        local inside = px >= -16384.0 and px <= 16384.0 and py >= -16384.0 and py <= 16384.0
        return inside
    end

    ---------------------------------------------------------------------------
    -- 13. 杂项状态查询/转换
    ---------------------------------------------------------------------------
    impls.DzConvertScreenPositionX = function(_, x, y)
        S.last_screen_position = { x = num_real(x), y = num_real(y) }
        return num_real(x)
    end
    impls.DzConvertScreenPositionY = function(_, x, y)
        S.last_screen_position = { x = num_real(x), y = num_real(y) }
        return num_real(y)
    end

    impls.DzConvertWorldPosition = function(_, x, y, z, callback)
        local wx, wy, wz = num_real(x), num_real(y), num_real(z)
        S.converted_world_position = { x = wx, y = wy, z = wz }
        local fn = H.opt_code(ctx, callback, 'DzConvertWorldPosition')
        if fn then
            local ok, err = xpcall(function() return fn(wx, wy, wz) end, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            if not ok then
                ctx.errors:capture('runtime', err, { origin = 'DzConvertWorldPosition 的回调' })
                return false
            end
        end
        return true
    end

    impls.DzGetConvertWorldPositionX = function()
        local p = S.converted_world_position
        return p and num_real(p.x) or 0.0
    end
    impls.DzGetConvertWorldPositionY = function()
        local p = S.converted_world_position
        return p and num_real(p.y) or 0.0
    end

    S.string_table = S.string_table or { by_string = {}, by_id = {}, count = 0, next_id = 0 }
    S.string_table.by_string = S.string_table.by_string or {}
    S.string_table.by_id = S.string_table.by_id or {}
    S.string_table.count = S.string_table.count or 0
    S.string_table.next_id = S.string_table.next_id or 0

    impls.DzConvertStr2Targs = function(_, targs)
        local text = str_arg(targs)
        if text == '' then return 0 end
        local st = S.string_table
        local id = st.by_string[text]
        if id then return id end
        st.next_id = st.next_id + 1
        id = st.next_id
        st.by_string[text] = id
        st.by_id[id] = text
        st.count = st.count + 1
        return id
    end

    impls.DzConvertTargs2Str = function(_, id)
        local key = num_int(id)
        if key == 0 then return '' end
        return S.string_table.by_id[key] or ''
    end

    impls.DzGetJassStringTableCount = function()
        return S.string_table.count
    end

    impls.ReleaseString = function(_, text)
        local s = str_arg(text)
        local st = S.string_table
        local id = st.by_string[s]
        if not id then return false end
        st.by_string[s] = nil
        st.by_id[id] = nil
        st.count = math.max(0, st.count - 1)
        return true
    end

    impls.ReleaseAllString = function()
        local st = S.string_table
        st.by_string = {}
        st.by_id = {}
        st.count = 0
        st.next_id = 0
    end

    impls.DumpAllString = function(_, file_path)
        local path = str_arg(file_path)
        S.dump_all_string_path = path
        local ids = {}
        for id in pairs(S.string_table.by_id) do ids[#ids + 1] = id end
        table.sort(ids)
        local lines = {}
        for _, id in ipairs(ids) do lines[#lines + 1] = S.string_table.by_id[id] end
        if path ~= '' then
            local ok, err = pcall(function()
                local f = assert(io.open(path, 'wb'))
                f:write(table.concat(lines, '\n'))
                if #lines > 0 then f:write('\n') end
                f:close()
            end)
            if not ok then
                log_once('dump_all_string_fail', '[japi-misc] DumpAllString: 写入失败 ' .. tostring(err))
            end
        end
    end

    ---------------------------------------------------------------------------
    -- 14. 模型缓存 / 内存
    ---------------------------------------------------------------------------
    impls.DzModelRemoveFromCache = function(_, path)
        S.model_cache[str_arg(path)] = nil
    end
    impls.DzModelRemoveAllFromCache = function()
        S.model_cache = {}
    end
    impls.ReleaseModel = function(_, path)
        local p = str_arg(path)
        if p == '' then return false end
        S.model_cache[p] = nil
        return true
    end
    impls.ReleaseMemory = function()
        S.memory_release_count = (S.memory_release_count or 0) + 1
        S.memory_released_at = ctx.sched.now
    end

    ---------------------------------------------------------------------------
    -- 15. 脚本 / 代码辅助（Lua 全局函数与已编译脚本）
    ---------------------------------------------------------------------------
    S.compiled_scripts = S.compiled_scripts or {}
    S.code_runtime = S.code_runtime or { by_name = {}, by_id = {}, next_id = 1 }
    S.code_runtime.by_name = S.code_runtime.by_name or {}
    S.code_runtime.by_id = S.code_runtime.by_id or {}
    S.code_runtime.next_id = S.code_runtime.next_id or 1

    local function resolve_callable(name)
        local key = str_arg(name)
        if key == '' then return nil end
        if type(S.functions) == 'table' and type(S.functions[key]) == 'function' then
            return S.functions[key]
        end
        local global_fn = rawget(_G, key)
        if type(global_fn) == 'function' then return global_fn end
        local compiled = S.compiled_scripts[key]
        if type(compiled) == 'function' then return compiled end
        return nil
    end

    local function note_missing_code(where, name)
        S.missing_code = S.missing_code or {}
        S.missing_code[#S.missing_code + 1] = { where = where, name = str_arg(name), time = ctx.sched.now }
        log_once('missing_code:' .. where .. ':' .. str_arg(name),
            ('[japi-misc] %s: 找不到名为 %q 的全局函数/脚本，已忽略'):format(where, str_arg(name)))
    end

    impls.execute_func = function(_, name)
        local fn = resolve_callable(name)
        if not fn then note_missing_code('execute_func', name); return end
        return fn()
    end

    impls.compile_script = function(_, first, second)
        local a, b = str_arg(first), str_arg(second)
        local name, source = a, b
        local chunk, err = nil, nil
        if source ~= '' then chunk, err = load(source, '@' .. (name ~= '' and name or 'compiled_script')) end
        if not chunk then
            -- 容忍 (source, name) 的传参顺序
            local alt, alt_err = load(a, '@' .. (b ~= '' and b or 'compiled_script'))
            if alt then
                name, source, chunk, err = b, a, alt, nil
            else
                err = err or alt_err
            end
        end
        if not chunk then
            S.compile_errors = S.compile_errors or {}
            S.compile_errors[#S.compile_errors + 1] = {
                name = name, error = tostring(err), time = ctx.sched.now,
            }
            log_once('compile_error:' .. name,
                ('[japi-misc] compile_script: 编译 %q 失败: %s'):format(name, tostring(err)))
            return
        end
        if name == '' then name = 'compiled_script' end
        S.compiled_scripts[name] = chunk
        S.last_compiled_script = name
    end

    impls.do_script = function(_, name, async)
        local key = str_arg(name)
        local fn = S.compiled_scripts[key]
        if type(fn) ~= 'function' then
            local global_fn = rawget(_G, key)
            if type(global_fn) == 'function' then fn = global_fn end
        end
        if type(fn) ~= 'function' and key ~= '' then
            local chunk = load(key, '@do_script')
            if chunk then fn = chunk end
        end
        if type(fn) ~= 'function' then
            note_missing_code('do_script', name)
            return
        end
        if bool_arg(async) then
            ctx.sched:delay(0.0, function() return fn() end, 'do_script: ' .. key)
        else
            return fn()
        end
    end

    impls.get_code_id = function(_, name)
        return resolve_callable(name)
    end

    impls.get_code_addr = function(_, name)
        local key = str_arg(name)
        if key == '' or not resolve_callable(key) then return 0 end
        local rt = S.code_runtime
        local id = rt.by_name[key]
        if not id then
            id = rt.next_id
            rt.next_id = id + 1
            rt.by_name[key] = id
            rt.by_id[id] = key
        end
        return id
    end

    impls.get_code_name = function(_, id)
        return S.code_runtime.by_id[num_int(id)] or ''
    end

    local function wait_execute(delay, name, ...)
        local args = table.pack(...)
        local count = args.n
        ctx.sched:delay(math.max(0.0, num_real(delay)), function()
            local fn = resolve_callable(name)
            if not fn then note_missing_code('wait_execute_func', name); return end
            return fn(table.unpack(args, 1, count))
        end, 'wait_execute_func: ' .. str_arg(name))
    end

    impls.wait_execute_func = function(_, delay, name, a)
        return wait_execute(delay, name, a)
    end
    impls.wait_execute_func2 = function(_, delay, name, a, b)
        return wait_execute(delay, name, a, b)
    end
    impls.wait_execute_func3 = function(_, delay, name, a, b, c)
        return wait_execute(delay, name, a, b, c)
    end
    impls.wait_execute_func4 = function(_, delay, name, a, b, c, d)
        return wait_execute(delay, name, a, b, c, d)
    end
    impls.wait_execute_func5 = function(_, delay, name, a, b, c, d, e)
        return wait_execute(delay, name, a, b, c, d, e)
    end

    ---------------------------------------------------------------------------
    -- 16. 虚拟秒表：timer_start / timer_end / timer_destroy
    ---------------------------------------------------------------------------
    S.timers = S.timers or { next_id = 1, list = {} }
    S.timers.list = S.timers.list or {}
    S.timers.next_id = S.timers.next_id or 1

    impls.timer_start = function()
        local id = S.timers.next_id
        S.timers.next_id = id + 1
        S.timers.list[id] = { started = ctx.sched.now, elapsed = 0.0, running = true }
        return id
    end

    impls.timer_end = function(_, id)
        local rec = S.timers.list[num_int(id)]
        if not rec then return 0.0 end
        if rec.running then
            rec.elapsed = rec.elapsed + (ctx.sched.now - rec.started)
            rec.running = false
        end
        return rec.elapsed + 0.0
    end

    impls.timer_destroy = function(_, id)
        S.timers.list[num_int(id)] = nil
    end

    ---------------------------------------------------------------------------
    -- 17. 订单转发（DzQueue* / Local*Order）
    ---------------------------------------------------------------------------
    local QUEUE_FORWARD = {
        DzQueueGroupImmediateOrderById = 'GroupImmediateOrderById',
        DzQueueGroupPointOrderById = 'GroupPointOrderById',
        DzQueueGroupTargetOrderById = 'GroupTargetOrderById',
        DzQueueIssueBuildOrderById = 'IssueBuildOrderById',
        DzQueueIssueImmediateOrderById = 'IssueImmediateOrderById',
        DzQueueIssueInstantPointOrderById = 'IssueInstantPointOrderById',
        DzQueueIssueInstantTargetOrderById = 'IssueInstantTargetOrderById',
        DzQueueIssueNeutralImmediateOrderById = 'IssueNeutralImmediateOrderById',
        DzQueueIssueNeutralPointOrderById = 'IssueNeutralPointOrderById',
        DzQueueIssueNeutralTargetOrderById = 'IssueNeutralTargetOrderById',
        DzQueueIssuePointOrderById = 'IssuePointOrderById',
        DzQueueIssueTargetOrderById = 'IssueTargetOrderById',
    }
    for dz_name, common_name in pairs(QUEUE_FORWARD) do
        local common_impl = api:impl_of('jass.common', common_name)
        impls[dz_name] = function(_, ...)
            if not common_impl then return false end
            -- 参数无效/目标不存在时平台接口应返回 false，而不是把 common 的参数校验错误抛给地图
            local ok, result = pcall(common_impl, ctx, ...)
            if not ok then
                log_once('order_forward:' .. dz_name,
                    ('[japi-misc] %s: 订单参数无效或目标不可用，返回 false'):format(dz_name))
                return false
            end
            return result
        end
    end

    local function local_units()
        return selected_units()
    end

    impls.LocalOrder = function(_, order_id, arg2)
        local id = num_int(order_id)
        local units = local_units()
        local impl = api:impl_of('jass.common', 'IssueImmediateOrderById')
        local any = false
        for _, unit in ipairs(units) do
            if impl and impl(ctx, unit, id) then
                any = true
                local rec = handle:rec_of(unit)
                if rec and rec.state then
                    rec.state.orders = rec.state.orders or {}
                    rec.state.orders[#rec.state.orders + 1] = { kind = 'local_immediate', id = id, time = ctx.sched.now }
                end
            end
        end
        S.local_orders = S.local_orders or {}
        S.local_orders[#S.local_orders + 1] = {
            kind = 'immediate', order_id = id, arg2 = num_int(arg2), units = #units, any = any,
        }
    end

    impls.LocalPointOrder = function(_, order_id, x, y, arg4)
        local id = num_int(order_id)
        local px, py = num_real(x), num_real(y)
        local units = local_units()
        local impl = api:impl_of('jass.common', 'IssuePointOrderById')
        local any = false
        for _, unit in ipairs(units) do
            if impl and impl(ctx, unit, id, px, py) then
                any = true
                local rec = handle:rec_of(unit)
                if rec and rec.state then
                    rec.state.orders = rec.state.orders or {}
                    rec.state.orders[#rec.state.orders + 1] = {
                        kind = 'local_point', id = id, x = px, y = py, time = ctx.sched.now,
                    }
                end
            end
        end
        S.local_orders = S.local_orders or {}
        S.local_orders[#S.local_orders + 1] = {
            kind = 'point', order_id = id, x = px, y = py, arg4 = num_int(arg4),
            units = #units, any = any,
        }
    end

    impls.LocalTargetOrder = function(_, order_id, target, arg3)
        local id = num_int(order_id)
        local units = local_units()
        local impl = api:impl_of('jass.common', 'IssueTargetOrderById')
        local any = false
        for _, unit in ipairs(units) do
            if impl and target ~= nil and target ~= 0 and impl(ctx, unit, id, target) then
                any = true
                local rec = handle:rec_of(unit)
                if rec and rec.state then
                    rec.state.orders = rec.state.orders or {}
                    rec.state.orders[#rec.state.orders + 1] = {
                        kind = 'local_target', id = id, target = target, time = ctx.sched.now,
                    }
                end
            end
        end
        S.local_orders = S.local_orders or {}
        S.local_orders[#S.local_orders + 1] = {
            kind = 'target', order_id = id, target = target, arg3 = num_int(arg3),
            units = #units, any = any,
        }
    end

    ---------------------------------------------------------------------------
    -- 18. 其余平台/单位查询与小工具
    ---------------------------------------------------------------------------
    impls.DzGetAttackAbility = function(_, unit)
        local st = state_of(unit, 'unit', 'DzGetAttackAbility')
        if not st then return nil end
        local bag = bag_of(st)
        local cached = bag.attack_ability
        if cached ~= nil and handle:is_valid(cached) then return cached end
        local ex = api:impl_of('jass.japi', 'EXGetUnitAbility')
        if ex then
            local ability = ex(ctx, unit, 0x4161746B) -- 'Aatk'
            if ability ~= nil then bag.attack_ability = ability end
            return ability
        end
        return nil
    end

    impls.QueueUnitPrimaryAnim = function(_, unit, anim_id, anim_flags, notify_change)
        local st = state_of(unit, 'unit', 'QueueUnitPrimaryAnim')
        if not st then return end
        local bag = bag_of(st)
        bag.primary_anim_queue = bag.primary_anim_queue or {}
        bag.primary_anim_queue[#bag.primary_anim_queue + 1] = {
            anim_id = num_int(anim_id),
            anim_flags = num_int(anim_flags),
            notify_change = bool_arg(notify_change),
            time = ctx.sched.now,
        }
    end

    impls.GetEventDamage = function()
        local impl = api:impl_of('jass.common', 'GetEventDamage')
        if impl then return impl(ctx) end
        local data = current_event_data()
        return data and num_real(data.damage) or 0.0
    end

    impls.RequestExtraBooleanData3 = function(_, ...)
        local impl = api:impl_of('jass.japi', 'RequestExtraBooleanData')
        if impl then return impl(ctx, ...) end
        return false
    end

    impls.EXGetRandomInteger = function(_, low, high)
        local impl = api:impl_of('jass.common', 'GetRandomInt')
        if impl then return impl(ctx, low, high) end
        local lo, hi = num_int(low), num_int(high)
        if lo > hi then lo, hi = hi, lo end
        return ctx.rng:next_int(lo, hi)
    end

    impls.AddJreEnv = function(_, env)
        S.jre_env = S.jre_env or {}
        S.jre_env[#S.jre_env + 1] = str_arg(env)
        return true
    end

    impls.NetGetGameSpeed = function()
        return num_int(ctx.game.speed or 2)
    end

    impls.NetSetGameSpeed = function(_, speed)
        if speed ~= nil then ctx.game.speed = num_int(speed) end
    end

    impls.SetOwner = function(_, owner)
        S.owner = str_arg(owner)
    end

    impls.TrySeach = function()
        S.try_search_count = (S.try_search_count or 0) + 1
    end

    impls.EXPolygon = function(_, text, a, b, c, d, e)
        S.polygons = S.polygons or {}
        S.polygons[#S.polygons + 1] = {
            text = str_arg(text), a = num_int(a), b = num_int(b), c = c,
            d = num_int(d), e = num_int(e), time = ctx.sched.now,
        }
        return true
    end

    impls.EXSendRmtScriptData = function(_, player, event_id, data)
        S.rmt_script_data = S.rmt_script_data or {}
        S.rmt_script_data[#S.rmt_script_data + 1] = {
            player = player, event_id = str_arg(event_id), data = str_arg(data), time = ctx.sched.now,
        }
        log_once('rmt_script', '[japi-misc] EXSendRmtScriptData: 本地没有远程脚本通道，记录后返回 false')
        return false
    end

    impls.EXNetCommonBuyProduct = function(_, player, product_id)
        S.net_common_buy = S.net_common_buy or {}
        S.net_common_buy[#S.net_common_buy + 1] = {
            player = player, product_id = num_int(product_id), time = ctx.sched.now,
        }
        log_once('net_common_buy', '[japi-misc] EXNetCommonBuyProduct: 本地没有平台商城，返回 false')
        return false
    end

    impls.EXNetDelRandSav = function(_, player, rkey)
        S.net_rand_sav_ops = S.net_rand_sav_ops or {}
        S.net_rand_sav_ops[#S.net_rand_sav_ops + 1] = {
            op = 'del', player = player, rkey = str_arg(rkey), time = ctx.sched.now,
        }
        log_once('net_rand_sav', '[japi-misc] EXNetDelRandSav: 本地没有平台存档，返回 false')
        return false
    end

    impls.EXNetGenRandSav = function(_, player, rkey, gkey)
        S.net_rand_sav_ops = S.net_rand_sav_ops or {}
        S.net_rand_sav_ops[#S.net_rand_sav_ops + 1] = {
            op = 'gen', player = player, rkey = str_arg(rkey), gkey = str_arg(gkey), time = ctx.sched.now,
        }
        log_once('net_rand_sav', '[japi-misc] EXNetGenRandSav: 本地没有平台存档，返回 false')
        return false
    end

    impls.RunJarFile = function(_, path)
        S.jar_file_attempts = S.jar_file_attempts or {}
        S.jar_file_attempts[#S.jar_file_attempts + 1] = str_arg(path)
        log_once('run_jar', '[japi-misc] RunJarFile: 本地不启动 Java 进程，记录后返回 false')
        return false
    end

    impls.png2tga_file = function(_, path)
        S.png2tga_attempts = S.png2tga_attempts or {}
        S.png2tga_attempts[#S.png2tga_attempts + 1] = str_arg(path)
        log_once('png2tga', '[japi-misc] png2tga_file: 本地没有 PNG 解码/图像写出能力，记录后返回 false')
        return false
    end

    -- 短名字别名：DisableItemPreselectUi 与 DzDisableItemPreselectUi 共用实现（两者都在分配表里）
    impls.DisableItemPreselectUi = impls.DzDisableItemPreselectUi

    ---------------------------------------------------------------------------
    -- 19. 注册（不覆盖其他模块已注册的实现）
    ---------------------------------------------------------------------------
    local registered, skipped = 0, 0
    for name, fn in pairs(impls) do
        if fn == nil or api:impl_of('jass.japi', name) ~= nil then
            if fn ~= nil then skipped = skipped + 1 end
            impls[name] = nil
        else
            registered = registered + 1
        end
    end
    -- 兼容短别名（DisableItemPreselectUi 已在分配表里显式注册；这里只兜底数据库里存在的其他短名）
    local db_functions = api.db.modules['jass.japi'].functions
    local aliases = {}
    for name, fn in pairs(impls) do
        local short = name:match '^Dz(.+)$'
        if short and db_functions[short] and api:impl_of('jass.japi', short) == nil
            and impls[short] == nil then
            aliases[short] = fn
        end
    end
    api:impls_table('jass.japi', impls)
    if next(aliases) ~= nil then api:impls_table('jass.japi', aliases) end
    S.misc_ext_registered = registered
    S.misc_ext_skipped = skipped

    return impls
end

return R
