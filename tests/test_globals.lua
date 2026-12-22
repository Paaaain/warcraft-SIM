-- tests/test_globals.lua — jass.globals：读取 war3map.j 的全局变量
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local U = require 'sim.util'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    h.test('jass.globals: 从 war3map.j 读取常量、标量、字符串、数组与 InitGlobals', function()
        local path = h.write_tmp('globals_basic/war3map.j', [==[
// 注释里的 globals 不应被当成块
globals
    constant integer MAX_COUNT = 10
    integer udg_count = 42 // 行注释
    real udg_rate = -1.25
    boolean udg_enabled = true
    string udg_name = "hello // not \"comment\"\nnext"
    string udg_empty = ""
    unit udg_target = null
    integer array udg_values
    string array udg_labels
    boolean array udg_flags
    code udg_callback = null
    integer udg_default
    /* 块注释
       integer udg_hidden = 1
    */
    integer udg_hex = 0x10
    integer udg_fourcc = 'hfoo'
    real udg_calc = 1 + 2 * 3
endglobals
function InitGlobals takes nothing returns nothing
    set udg_count = 99
    set udg_values[0] = 7
    set udg_values[2] = -3
    set udg_name = "changed"
    set udg_rate = -2.5
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local ok, err = rt:run_source([==[
            TEST = {}
            local g = require 'jass.globals'
            TEST.count = g.udg_count
            TEST.rate = g.udg_rate
            TEST.enabled = g.udg_enabled
            TEST.name = g.udg_name
            TEST.empty = g.udg_empty
            TEST.target = g.udg_target
            TEST.default = g.udg_default
            TEST.hex = g.udg_hex
            TEST.fourcc = g.udg_fourcc
            TEST.calc = g.udg_calc
            TEST.max = g.MAX_COUNT
            g.MAX_COUNT = 1
            TEST.max_after_write = g.MAX_COUNT
            TEST.values = { g.udg_values[0], g.udg_values[1], g.udg_values[2] }
            TEST.labels = { g.udg_labels[0], g.udg_labels[5] }
            TEST.flags = { g.udg_flags[0], g.udg_flags[9] }
            g.udg_values[1] = 12
            g.udg_values[3] = 30
            g.udg_labels[2] = "hello"
            g.udg_flags[4] = true
            TEST.values_after = { g.udg_values[1], g.udg_values[3], g.udg_labels[2], g.udg_flags[4] }
            TEST.out_of_range = pcall(function() g.udg_values[8192] = 1 end)
            TEST.fractional = pcall(function() g.udg_values[1.5] = 1 end)
            g.udg_callback = function() return 'called' end
            TEST.callback = g.udg_callback()
            TEST.callback_type = type(g.udg_callback)
            g.udg_target = 123
            TEST.target_set = g.udg_target
            g.udg_target = nil
            TEST.target_cleared = g.udg_target == nil
            local count, seen = 0, {}
            for k in pairs(g) do count = count + 1; seen[k] = true end
            TEST.pair_count = count
            TEST.pair_names = seen.udg_count and seen.udg_values and seen.udg_target and seen.udg_callback
            TEST.missing = g.udg_not_declared
        ]==], '=globals_basic')
        h.truthy(ok, err or h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.count, 99, 'InitGlobals 的 set 应覆盖声明初值')
        h.near(got.rate, -2.5)
        h.eq(got.enabled, true)
        h.eq(got.name, 'changed')
        h.eq(got.empty, '')
        h.eq(got.target, nil)
        h.eq(got.default, 0)
        h.eq(got.hex, 16)
        h.eq(got.fourcc, fourcc('hfoo'))
        h.near(got.calc, 7)
        h.eq(got.max, 10)
        h.eq(got.max_after_write, 10, 'constant 全局变量只读')
        h.eq(got.values[1], 7)
        h.eq(got.values[2], 0, '未赋值数组元素返回整型默认值 0')
        h.eq(got.values[3], -3)
        h.eq(got.labels[1], '')
        h.eq(got.labels[2], '')
        h.eq(got.flags[1], false, '未赋值 boolean 数组元素返回 false')
        h.eq(got.flags[2], false)
        h.eq(got.values_after[1], 12)
        h.eq(got.values_after[2], 30)
        h.eq(got.values_after[3], 'hello')
        h.eq(got.values_after[4], true)
        h.eq(got.out_of_range, false, '数组下标超过 8191 应报错')
        h.eq(got.fractional, false, '数组下标必须是整数')
        h.eq(got.callback, 'called')
        h.eq(got.callback_type, 'function')
        h.eq(got.target_set, 123)
        h.eq(got.target_cleared, true)
        h.eq(got.pair_count, 15, 'pairs 应包含已声明变量（含 null）')
        h.truthy(got.pair_names)
        h.eq(got.missing, nil)

        local info = rt.ctx.globals_info
        h.truthy(info.loaded)
        h.eq(info.source, U.normpath(path))
        h.eq(#info.definitions, 15)
        h.eq(info.definitions[1].name, 'MAX_COUNT')
        h.eq(info.definitions[1].type, 'integer')
        h.eq(info.definitions[1].constant, true)
        h.eq(info.definitions[8].name, 'udg_values')
        h.eq(info.definitions[8].array, true)
        h.eq(#info.errors, 0)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('jass.globals: InitGlobals 控制流、函数初始化与未解析表达式降级', function()
        local path = h.write_tmp('globals_init/war3map.j', [==[
globals
    hashtable udg_table = InitHashtable()
    constant integer udg_sum = 1 + 2 * 3
    integer udg_count = 1
    integer udg_bad = MissingFunction()
    integer array udg_values
endglobals
function InitGlobals takes nothing returns nothing
    set udg_count = 5
    set udg_values[1] = udg_sum + udg_count
    if true then
        set udg_count = 777
    endif
    loop
        exitwhen true
        set udg_count = 888
    endloop
    set udg_count = udg_count + 1
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local g = rt.api.modules['jass.globals']
        h.eq(type(g.udg_table), 'table')
        h.truthy(rt.ctx.handle:is_valid(g.udg_table), 'InitHashtable() 应生成有效句柄')
        h.eq(g.udg_sum, 7)
        h.eq(g.udg_count, 778, '完整解释 InitGlobals：if 分支执行，loop 的 exitwhen 生效')
        h.eq(g.udg_values[1], 12, '顶层赋值可使用前面已初始化的常量和其他变量')
        h.eq(g.udg_bad, 0, '未知初始化函数保留类型默认值')
        local warnings = rt.ctx.globals_info.warnings
        h.truthy(#warnings >= 1)
        h.match(warnings[1], 'MissingFunction')
        h.eq(#rt.ctx.errors.list, 0, '未知 JASS 初始化函数只记警告，不算加载错误')
        h.eq(table.concat(rt.ctx.globals_info.entries, ','), 'InitGlobals',
            '没有 main 时回退执行 InitGlobals')
    end)

    h.test('jass.globals: --map 工程自动发现 map/war3map.j 并与地图 LNI 共存', function()
        local root = SIM_ROOT .. '/tests/tmp/globals_map_project'
        h.write_tmp('globals_map_project/map/war3map.j', [==[
globals
    integer udg_map_gold = 321
endglobals
]==])
        h.write_tmp('globals_map_project/table/unit.ini', [==[
[hfoo]
_parent = "hfoo"
HP = 777
]==])
        local rt = h.runtime({ map_dir = root })
        local g = rt.api.modules['jass.globals']
        h.eq(g.udg_map_gold, 321)
        h.eq(rt.ctx.globals_info.source,
            U.normpath(root .. '/map/war3map.j'):gsub('^%./', ''))
        h.eq(rt.ctx:unit_type_info(fourcc('hfoo')).hp, 777, '同一工程的地图 LNI 仍生效')
        h.truthy(rt.ctx.slk_info.lni and rt.ctx.slk_info.lni.table_dir)
        h.eq(#rt.ctx.errors.list, 0)

        local sub = h.runtime({ map_dir = root .. '/map' })
        h.eq(sub.api.modules['jass.globals'].udg_map_gold, 321, '--map 指向 map 子目录也能找到')
        h.eq(sub.ctx.slk_info.lni and sub.ctx.slk_info.lni.table_dir, U.normpath(root .. '/table'))

        h.write_tmp('globals_only_project/war3map.j', [==[
globals
    integer udg_solo = 456
endglobals
]==])
        local solo = h.runtime({ map_dir = SIM_ROOT .. '/tests/tmp/globals_only_project' })
        h.eq(solo.api.modules['jass.globals'].udg_solo, 456)
        h.truthy(solo.ctx.slk_info.lni.skipped, '只有 war3map.j 的 --map 不应误报缺少 LNI table')
        h.eq(#solo.ctx.errors.list, 0)

        local direct = h.runtime({ map_dir = root .. '/map/war3map.j' })
        h.eq(direct.api.modules['jass.globals'].udg_map_gold, 321, '--map 可直接指向 war3map.j 文件')
        h.truthy(direct.ctx.slk_info.lni.skipped)
        h.eq(#direct.ctx.errors.list, 0)
    end)

    h.test('jass.globals: CreateUnit/SetUnitState 等初始化调用在玩家就绪后执行', function()
        local path = h.write_tmp('globals_calls/war3map.j', [==[
globals
    player udg_player = Player(0)
    unit udg_var_unit = CreateUnit(Player(1), 'hfoo', -11.0, -22.0, 0.0)
    group udg_group = CreateGroup()
    trigger udg_trigger = CreateTrigger()
    timer udg_timer = CreateTimer()
    integer array udg_ids
endglobals
function InitGlobals takes nothing returns nothing
    set udg_player = Player(0)
    set udg_var_unit = CreateUnit(Player(0), 'hpea', 300.0, 400.0, 0.0)
    call SetUnitState(udg_var_unit, UNIT_STATE_LIFE, 123.0)
    call SetPlayerState(Player(1), PLAYER_STATE_RESOURCE_GOLD, 9999)
    call CreateUnit(Player(1), 'hhou', -50.0, -60.0, 0.0)
    set udg_ids[0] = GetUnitTypeId(udg_var_unit)
    set udg_ids[1] = GetPlayerId(GetOwningPlayer(udg_var_unit))
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local C = rt.api.modules['jass.common']
        local g = rt.api.modules['jass.globals']
        h.eq(C.GetPlayerId(g.udg_player), 0)
        h.eq(rt.ctx.handle:id_of(g.udg_player), rt.ctx.handle:id_of(C.Player(0)),
            'Player(0) 应返回玩家槽位初始化后的同一句柄')
        h.eq(C.GetUnitTypeId(g.udg_var_unit), fourcc('hpea'))
        h.eq(C.GetPlayerId(C.GetOwningPlayer(g.udg_var_unit)), 0)
        h.near(C.GetUnitX(g.udg_var_unit), 300.0)
        h.near(C.GetUnitY(g.udg_var_unit), 400.0)
        h.near(C.GetUnitState(g.udg_var_unit, C.UNIT_STATE_LIFE), 123.0)
        h.eq(g.udg_ids[0], fourcc('hpea'))
        h.eq(g.udg_ids[1], 0)
        h.eq(C.GetPlayerState(C.Player(1), C.PLAYER_STATE_RESOURCE_GOLD), 9999)
        h.truthy(rt.ctx.handle:is_valid(g.udg_group), 'CreateGroup() 初始化调用')
        h.truthy(rt.ctx.handle:is_valid(g.udg_trigger), 'CreateTrigger() 初始化调用')
        h.truthy(rt.ctx.handle:is_valid(g.udg_timer), 'CreateTimer() 初始化调用')

        local units = {}
        for unit in rt.ctx.handle:iter_alive 'unit' do units[#units + 1] = unit end
        h.eq(#units, 3, 'globals 初值、InitGlobals 赋值与 call CreateUnit 应共创建 3 个单位')
        local hfoo_count, hpea_count, hhou_count = 0, 0, 0
        for _, unit in ipairs(units) do
            local id = C.GetUnitTypeId(unit)
            if id == fourcc('hfoo') then hfoo_count = hfoo_count + 1 end
            if id == fourcc('hpea') then hpea_count = hpea_count + 1 end
            if id == fourcc('hhou') then hhou_count = hhou_count + 1 end
        end
        h.eq(hfoo_count, 1, 'globals 块中的 CreateUnit 初值应生效')
        h.eq(hpea_count, 1, 'InitGlobals 的 set ... CreateUnit 应生效')
        h.eq(hhou_count, 1, 'InitGlobals 的顶层 call CreateUnit 应执行')

        local info = rt.ctx.globals_info
        h.eq(info.assignments, 4)
        h.eq(info.calls, 3)
        h.truthy(info.finalized)
        h.eq(#info.warnings, 0)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('jass.globals: 缺少文件/globals 时为空，损坏脚本记录加载错误', function()
        local rt = h.runtime()
        local g = rt.api.modules['jass.globals']
        h.eq(type(g), 'table')
        h.falsy(rt.ctx.globals_info.loaded)
        h.eq(rt.ctx.globals_info.source, nil)
        h.eq(#rt.ctx.globals_info.definitions, 0)
        h.eq(g.unknown, nil)
        g.extra = 5
        h.eq(g.extra, 5)
        h.eq(#rt.ctx.errors.list, 0, '没有 war3map.j 不是错误')

        local rt_missing = h.runtime({ war3map_j = SIM_ROOT .. '/tests/tmp/no_such_war3map.j' })
        h.falsy(rt_missing.ctx.globals_info.loaded)
        h.eq(#rt_missing.ctx.globals_info.errors, 1)
        h.match(rt_missing.ctx.globals_info.errors[1], '找不到指定的 war3map.j')
        h.eq(#rt_missing.ctx.errors.list, 1, '显式指定但找不到的文件应记录错误')

        local empty = h.write_tmp('globals_empty/war3map.j',
            'function main takes nothing returns nothing\nendfunction\n')
        local rt_empty = h.runtime({ war3map_j = empty })
        h.truthy(rt_empty.ctx.globals_info.loaded)
        h.eq(#rt_empty.ctx.globals_info.definitions, 0)
        h.eq(#rt_empty.ctx.errors.list, 0)

        local bad = h.write_tmp('globals_bad/war3map.j', [==[
globals
    integer udg_x = 1
function InitGlobals takes nothing returns nothing
    set udg_x = 2
endfunction
]==])
        local rt_bad = h.runtime({ war3map_j = bad })
        h.falsy(rt_bad.ctx.globals_info.loaded)
        h.eq(type(rt_bad.api.modules['jass.globals']), 'table')
        h.eq(#rt_bad.ctx.globals_info.errors, 1)
        h.match(rt_bad.ctx.globals_info.errors[1], 'endglobals')
        h.eq(#rt_bad.ctx.errors.list, 1)
    end)

    h.test('jass.globals: 从 main 执行 config → 自定义函数链 → 局部变量/循环/返回值', function()
        local path = h.write_tmp('globals_main/war3map.j', [==[
globals
    integer udg_stage = 0
    integer array udg_counts
    integer array udg_ret
    unit udg_main_unit = null
endglobals

function Boost takes integer n returns integer
    if n > 0 then
        return n * 2
    endif
    return 0
endfunction

function Helper takes integer n returns nothing
    set udg_stage = udg_stage + Boost(n)
    set udg_counts[0] = n
endfunction

function InitLoop takes nothing returns nothing
    local integer i = 0
    loop
        exitwhen i >= 3
        set udg_counts[i] = udg_counts[i] + i
        set i = i + 1
    endloop
    set udg_ret[0] = Boost(4)
    set udg_ret[1] = Boost(-1)
endfunction

function InitGlobals takes nothing returns nothing
    call Helper(2)
    set udg_main_unit = CreateUnit(Player(0), 'hfoo', 100.0, 200.0, 0.0)
endfunction

function InitCustomTriggers takes nothing returns nothing
    call InitLoop()
    set udg_stage = udg_stage + 10
endfunction

function ExecuteInit takes nothing returns nothing
    set udg_stage = udg_stage + 100
endfunction

function config takes nothing returns nothing
    call SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_GOLD, 2500)
    set udg_stage = udg_stage + 1
endfunction

function main takes nothing returns nothing
    call InitGlobals()
    call InitCustomTriggers()
    call ExecuteFunc("ExecuteInit")
    call CreateUnit(Player(1), 'hpea', 300.0, 400.0, 0.0)
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local C = rt.api.modules['jass.common']
        local g, info = rt.api.modules['jass.globals'], rt.ctx.globals_info
        h.eq(g.udg_stage, 115, 'config + Helper/Boost + InitCustomTriggers + ExecuteFunc')
        h.eq(C.GetPlayerState(C.Player(0), C.PLAYER_STATE_RESOURCE_GOLD), 2500,
            'config 先于 main 执行')
        h.eq(g.udg_counts[0], 2, 'InitGlobals → Helper 写入数组，再被循环累加')
        h.eq(g.udg_counts[1], 1, 'loop 局部变量 i 驱动数组赋值')
        h.eq(g.udg_counts[2], 2)
        h.eq(g.udg_counts[3], 0, '数组未赋值元素默认 0')
        h.eq(g.udg_ret[0], 8, '函数返回值可参与赋值表达式')
        h.eq(g.udg_ret[1], 0, 'if/return 分支')
        h.eq(C.GetUnitTypeId(g.udg_main_unit), fourcc('hfoo'))
        h.eq(C.GetPlayerId(C.GetOwningPlayer(g.udg_main_unit)), 0)
        h.eq(C.GetUnitX(g.udg_main_unit), 100.0)
        h.eq(C.GetUnitY(g.udg_main_unit), 200.0)
        local units = {}
        for unit in rt.ctx.handle:iter_alive 'unit' do units[#units + 1] = unit end
        h.eq(#units, 2, 'main 调用链创建的 hfoo + call CreateUnit 的 hpea')
        h.eq(#info.entries, 2)
        h.eq(info.entries[1], 'config', '真实引擎入口顺序：config 先')
        h.eq(info.entries[2], 'main')
        h.truthy(info.main_found and info.config_found)
        h.eq(info.assignments, 14, '统计实际执行的 set（含嵌套调用与循环）')
        h.eq(info.calls, 7, '统计实际执行的 call 语句（表达式内的函数调用另计）')
        h.eq(#info.warnings, 0)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('jass.globals: main→InitCustomTriggers 创建触发器并桥接 JASS 动作/条件', function()
        local path = h.write_tmp('globals_triggers/war3map.j', [==[
globals
    trigger gg_trg_Test = null
    boolean udg_allow = true
    integer udg_action_count = 0
    unit udg_trigger_unit = null
endglobals

function Trig_Test_Conditions takes nothing returns boolean
    return udg_allow
endfunction

function Trig_Test_Actions takes nothing returns nothing
    set udg_action_count = udg_action_count + 1
    set udg_trigger_unit = CreateUnit(Player(0), 'hfoo', 50.0, 60.0, 0.0)
endfunction

function InitTrig_Test takes nothing returns nothing
    set gg_trg_Test = CreateTrigger()
    call TriggerRegisterTimerEvent(gg_trg_Test, 1.0, true)
    call TriggerAddCondition(gg_trg_Test, Condition(function Trig_Test_Conditions))
    call TriggerAddAction(gg_trg_Test, function Trig_Test_Actions)
endfunction

function InitCustomTriggers takes nothing returns nothing
    call InitTrig_Test()
endfunction

function main takes nothing returns nothing
    call InitCustomTriggers()
endfunction
]==])
        local rt = h.runtime({ war3map_j = path })
        local C = rt.api.modules['jass.common']
        local g, info = rt.api.modules['jass.globals'], rt.ctx.globals_info
        h.truthy(rt.ctx.handle:is_valid(g.gg_trg_Test), 'InitTrig_Test 应创建并注册触发器全局')
        h.eq(#info.warnings, 0, h.errors_text(rt))

        rt:advance(1.0)
        h.eq(g.udg_action_count, 1, 'main→InitCustomTriggers 注册的 JASS action 应被触发')
        h.eq(C.GetUnitTypeId(g.udg_trigger_unit), fourcc('hfoo'))
        local unit_count = 0
        for _ in rt.ctx.handle:iter_alive 'unit' do unit_count = unit_count + 1 end
        h.eq(unit_count, 1, 'JASS action 内的 CreateUnit 应生效')

        g.udg_allow = false
        rt:advance(1.0)
        h.eq(g.udg_action_count, 1, 'JASS condition 返回 false 时不应执行 action')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('jass.globals: 多 globals 块/BOM/CRLF 与 CLI 路径选项', function()
        local path = h.write_tmp('globals_bom/war3map.j',
            '\239\187\191globals\r\n integer udg_a=1\r\nendglobals\r\n'
            .. 'globals\r\n integer udg_b=2\r\nendglobals\r\n')
        local rt = h.runtime({ war3map_j = path })
        local g = rt.api.modules['jass.globals']
        h.eq(g.udg_a, 1)
        h.eq(g.udg_b, 2)
        h.eq(#rt.ctx.globals_info.definitions, 2)
        h.eq(#rt.ctx.errors.list, 0)

        local CLI = require 'sim.cli'
        local opts, err = CLI.parse({ 'map.lua', '--war3map-j', 'x/war3map.j' })
        h.eq(err, nil)
        h.eq(opts.war3map_j, 'x/war3map.j')
        local opts2, err2 = CLI.parse({ 'map.lua', '--globals-file', 'y/war3map.j' })
        h.eq(err2, nil)
        h.eq(opts2.war3map_j, 'y/war3map.j')
    end)
end

return define
