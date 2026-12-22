-- sim/natives/japi_compat_ext.lua — 真实 Lua-Frame 地图仍在使用的平台兼容接口
--
-- 这些不是 common.j/本仓库注解清单里的函数，而是部分 YDWE/Lua-Frame 版本提供的
-- jass.japi 扩展（未列入 1.27a 注解库，因此直接挂到 jass.japi 表上，不改变 native 覆盖总数）：
--   * GetUnitTargs / SetUnitTargs：选取/目标类型标志，复用现有 DzGet/SetUnitAsAttackTargetType 状态；
--   * FixLocust：Locust 相关兼容开关（只记录状态）；
--   * SetStatbarShow / GetStatbarShow：单位血条显示开关；
--   * SetTextTagFont：文字标签字体设置。
-- 这些函数在真实平台也都是状态/内存修改；本地以可读回状态建模，避免地图因 nil 调用直接中止。
local H = require 'sim.check'

local R = {}

function R.install(ctx, api)
    local japi = api.modules['jass.japi']
    if type(japi) ~= 'table' then return end
    local S = ctx.japi
    if type(S) ~= 'table' then
        S = {}
        ctx.japi = S
    end
    S.options = S.options or {}

    local function define(name, fn)
        -- 若未来注解库/平台实现已提供同名函数，不覆盖它。
        if japi[name] == nil then japi[name] = fn end
    end
    local function truthy(value)
        return value == true or value == 1 or value == '1' or value == 'true'
    end

    define('FixLocust', function(enable)
        S.options.fix_locust = truthy(enable)
    end)

    local get_targs = api:impl_of('jass.japi', 'DzGetUnitAsAttackTargetType')
    local set_targs = api:impl_of('jass.japi', 'DzSetUnitAsAttackTargetType')
    define('GetUnitTargs', function(unit)
        if get_targs then return get_targs(ctx, unit) end
        local rec = ctx.handle:rec_of(unit)
        local st = rec and rec.type == 'unit' and rec.state
        local bag = type(st) == 'table' and st.japi
        if bag and bag.target_flags ~= nil then return tonumber(bag.target_flags) or 0 end
        return 0
    end)
    define('SetUnitTargs', function(unit, value)
        if set_targs then
            set_targs(ctx, unit, value)
            return
        end
        local st = H.state(ctx, unit, 'unit', 'SetUnitTargs')
        st.japi = st.japi or {}
        st.japi.target_flags = math.tointeger(tonumber(value) or 0) or 0
    end)

    define('SetStatbarShow', function(unit, flag)
        local st = H.state(ctx, unit, 'unit', 'SetStatbarShow')
        local value = flag == nil and true or truthy(flag)
        st.statbar_show = value
        st.japi = st.japi or {}
        st.japi.statbar_show = value
    end)
    define('GetStatbarShow', function(unit)
        local st = H.state(ctx, unit, 'unit', 'GetStatbarShow')
        if st.statbar_show ~= nil then return st.statbar_show end
        local bag = st.japi
        if bag and bag.statbar_show ~= nil then return bag.statbar_show end
        return true
    end)

    define('SetTextTagFont', function(file_name, flag)
        local path = file_name == nil and '' or tostring(file_name)
        S.options.texttag_font = { path = path, flag = math.tointeger(tonumber(flag) or 0) or 0 }
        -- 同步当前的文字标签，便于后续查询/调试；新建 texttag 默认继承该字体设置。
        for _, rec in ctx.handle:iter_alive 'texttag' do
            local st = rec.state
            if type(st) == 'table' then st.font = path end
        end
    end)
end

return R
