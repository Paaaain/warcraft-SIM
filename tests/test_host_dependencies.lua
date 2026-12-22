-- tests/test_host_dependencies.lua — jass 宿主库补充依赖与 Lua-Frame 兼容字段
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    h.test('宿主依赖: jass.message 句柄列表 create_list/list_add/list_remove/list_enum_range', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local msg = rt.api.modules['jass.message']
        local p = C.Player(0)
        local u0 = C.CreateUnit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
        local u1 = C.CreateUnit(p, fourcc('hfoo'), 100.0, 0.0, 0.0)
        local u2 = C.CreateUnit(p, fourcc('hfoo'), 500.0, 0.0, 0.0)
        local list = msg.create_list()
        h.eq(type(list), 'table')
        h.truthy(list.__message_list)
        h.neq(msg.create_list(), list, '每次 create_list 返回不同 token')
        h.truthy(msg.list_add(list, u0))
        h.truthy(msg.list_add(list, u1))
        h.truthy(msg.list_add(list, u2))
        h.truthy(msg.list_add(list, u1), '重复加入不报错')
        h.eq(msg.list_size(list), 3)
        h.truthy(msg.list_contains(list, u1))
        local near = msg.list_enum_range(list, 0.0, 0.0, 150.0)
        h.eq(#near, 2, '按单位坐标范围枚举')
        h.truthy((near[1] == u0 and near[2] == u1) or (near[1] == u1 and near[2] == u0))
        h.truthy(msg.list_remove(list, u1))
        h.falsy(msg.list_remove(list, u1), '已移除项再次移除返回 false')
        h.eq(msg.list_size(list), 2)
        h.eq(#msg.list_enum_range(list, 0.0, 0.0, 150.0), 1)
        h.truthy(msg.list_clear(list))
        h.eq(msg.list_size(list), 0)
        h.falsy(msg.list_add({}, u0))
        h.falsy(msg.list_remove(nil, u0))
    end)

    h.test('宿主依赖: jass.japi 的 UnitTargs/Statbar/Locust/TextTagFont 兼容接口', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local japi = rt.api.modules['jass.japi']
        local u = C.CreateUnit(C.Player(0), fourcc('hfoo'), 0.0, 0.0, 0.0)
        local default_targs = japi.GetUnitTargs(u)
        h.truthy(default_targs ~= 0, '普通单位默认目标类型非 0')
        japi.SetUnitTargs(u, 0)
        h.eq(japi.GetUnitTargs(u), 0)
        japi.SetUnitTargs(u, default_targs)
        h.eq(japi.GetUnitTargs(u), default_targs)
        h.eq(type(require('jass').GetUnitTargs), 'function', 'jass 汇总代理也能访问兼容字段')

        h.eq(japi.GetStatbarShow(u), true, '血条默认显示')
        japi.SetStatbarShow(u, false)
        h.eq(japi.GetStatbarShow(u), false)
        h.eq(C.IsUnitHidden(u), false, '血条开关不改变单位隐藏状态')
        japi.SetStatbarShow(u, true)
        h.eq(japi.GetStatbarShow(u), true)

        japi.FixLocust(true)
        h.eq(rt.ctx.japi.options.fix_locust, true)
        japi.FixLocust(false)
        h.eq(rt.ctx.japi.options.fix_locust, false)

        japi.SetTextTagFont('fonts\\font.ttf', 1)
        h.eq(rt.ctx.japi.options.texttag_font.path, 'fonts\\font.ttf')
        h.eq(rt.ctx.japi.options.texttag_font.flag, 1)
    end)

    h.test('宿主依赖: register_japi 转发已有实现、SetUnitUserData 接受句柄、post_message', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local u = C.CreateUnit(C.Player(0), fourcc('hfoo'), 123.0, 45.0, 0.0)
        C.SetUnitUserData(u, u)
        h.eq(C.GetUnitUserData(u), rt.ctx.handle:id_of(u), '句柄形式 user data 存为句柄 id')
        C.SetUnitUserData(u, -1)
        h.eq(C.GetUnitUserData(u), -1, '整数形式保持原语义')

        local ok, err = rt:run_source(([==[
            TEST = {}
            register_japi [[
                native GetUnitX takes unit whichUnit returns real
                native UnitAlive takes unit whichUnit returns boolean
            ]]
            local j = require 'jass.japi'
            local u = CreateUnit(Player(0), %d, 123.0, 45.0, 0.0)
            TEST.x = j.GetUnitX(u)
            TEST.common_x = GetUnitX(u)
            TEST.alive = j.UnitAlive(u)
            TEST.alive_impl = sim.ctx.api:impl_of('jass.japi', 'UnitAlive') ~= nil
            post_message('http://example.test/hook', 'hello body')
        ]==]):format(fourcc('hfoo')), '=host_forward')
        h.truthy(ok, err or h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.near(got.x, 123.0, 1e-6)
        h.near(got.common_x, 123.0, 1e-6)
        h.eq(got.alive, true)
        h.truthy(got.alive_impl, 'register_japi 应转发 common 已有实现而非通用占位')
        h.truthy(rt.api:impl_of('jass.japi', 'GetUnitX') ~= nil)
        h.eq(#rt.ctx.post_messages, 1)
        h.eq(rt.ctx.post_messages[1].url, 'http://example.test/hook')
        h.eq(rt.ctx.post_messages[1].body, 'hello body')
    end)

    h.test('宿主依赖: libxl.excel 从 --data 的 excel_data.lua 回退读取并支持刷新', function()
        local dir = SIM_ROOT .. '/tests/tmp/libxl_excel_data'
        h.write_tmp('libxl_excel_data/excel_data.lua',
            [[return { ['单位\\unit.xlsx'] = { hp = 10, name = 'old' } }]] .. '\n')
        local rt = h.runtime({ data_dir = dir })
        local ok, err = rt:run_source([==[
            TEST = {}
            local excel = require 'libxl.excel'
            TEST.module_methods = type(excel.load)
            local data = excel:load()
            TEST.hp = data['单位\\unit.xlsx'].hp
            TEST.name = data['单位\\unit.xlsx'].name
            TEST.has_path = type(excel.snapshot_path) == 'string'
        ]==], '=libxl_excel')
        h.truthy(ok, err or h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.module_methods, 'function')
        h.eq(got.hp, 10)
        h.eq(got.name, 'old')
        h.truthy(got.has_path)

        h.write_tmp('libxl_excel_data/excel_data.lua',
            [[return { ['单位\\unit.xlsx'] = { hp = 20, name = 'new' } }]] .. '\n')
        local ok2, err2 = rt:run_source([==[
            TEST = {}
            local excel = require 'libxl.excel'
            local data = excel:load()
            TEST.hp = data['单位\\unit.xlsx'].hp
            TEST.name = data['单位\\unit.xlsx'].name
        ]==], '=libxl_excel_reload')
        h.truthy(ok2, err2 or h.errors_text(rt))
        got = rawget(_G, 'TEST')
        h.eq(got.hp, 20, '热更新后 load() 应读取新快照')
        h.eq(got.name, 'new')
    end)

    h.test('宿主依赖: network/debugger/snapshot 接口与 jass.debug 定义查询', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local network = require 'network'
            TEST.set_cb = network.set_yasio_update_callback(function(v)
                TEST.callback_value = (TEST.callback_value or 0) + v
            end)
            TEST.poll = network.poll(3)
            network.set_yasio_update_callback(nil)
            TEST.poll_empty = network.poll()

            local runtime = require 'jass.runtime'
            runtime.debugger = 4279
            TEST.debug_port = runtime.debugger
            TEST.debugger_enabled = require('debugger').enabled

            local snapshot = require 'snapshot'
            TEST.snapshot_type = type(snapshot)
            local source = { a = 1, nested = { b = 2 } }
            local snap = snapshot(source, 'tag')
            source.a = 99
            source.nested.b = 99
            TEST.snapshot_a = snap[1].a
            TEST.snapshot_b = snap[1].nested.b
            TEST.snapshot_tag = snap[2]
            TEST.snapshot_n = snap.n

            local C = require 'jass.common'
            local dbg = require 'jass.debug'
            local getx = dbg.functiondef(C.GetUnitX)
            local make = dbg.functiondef(C.CreateUnit)
            TEST.fn_getx = table.concat(getx or {}, ',')
            TEST.fn_make = table.concat(make or {}, ',')
            TEST.fn_by_name = table.concat(dbg.functiondef('GetUnitTypeId') or {}, ',')
            TEST.fn_unknown = dbg.functiondef(function() end)
            TEST.g_unknown = dbg.globaldef('udg_not_defined')
        ]==], '=host_misc')
        h.truthy(ok, err or h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.set_cb)
        h.truthy(got.poll)
        h.falsy(got.poll_empty, '没有回调时 poll 返回 false')
        h.eq(got.callback_value, 3)
        h.eq(rt.ctx.network_state.calls, 1)
        h.eq(got.debug_port, 4279)
        h.truthy(got.debugger_enabled)
        h.eq(rt.ctx.debugger_state.port, 4279)
        h.eq(got.snapshot_type, 'function')
        h.eq(got.snapshot_a, 1, 'snapshot 应深拷贝普通表')
        h.eq(got.snapshot_b, 2)
        h.eq(got.snapshot_tag, 'tag')
        h.eq(got.snapshot_n, 2)
        h.eq(got.fn_getx, 'R,H', 'functiondef 首项为返回值，其后为参数：GetUnitX')
        h.eq(got.fn_make, 'H,H,I,R,R,R', 'CreateUnit(unit/player/integer/real/real/real)')
        h.eq(got.fn_by_name, 'I,H')
        h.eq(got.fn_unknown, nil, '未知函数返回 nil')
        h.eq(got.g_unknown, nil)
    end)

    h.test('宿主依赖: jass.debug.globaldef 返回 war3map.j 全局类型与数组后缀', function()
        local path = h.write_tmp('host_dependency_globals/war3map.j', [==[
globals
    integer udg_i = 1
    real udg_r = 1.5
    boolean udg_b = true
    string udg_s = "x"
    code udg_c = null
    unit udg_u = null
    integer array udg_arr
endglobals
function main takes nothing returns nothing
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local dbg = rt.api.modules['jass.debug']
        h.eq(dbg.globaldef('udg_i'), 'I')
        h.eq(dbg.globaldef('udg_r'), 'R')
        h.eq(dbg.globaldef('udg_b'), 'B')
        h.eq(dbg.globaldef('udg_s'), 'S')
        h.eq(dbg.globaldef('udg_c'), 'C')
        h.eq(dbg.globaldef('udg_u'), 'H')
        h.eq(dbg.globaldef('udg_arr'), 'I[]')
        h.eq(dbg.globaldef('udg_nope'), nil)
    end)
end

return define
