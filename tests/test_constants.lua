-- 生成数据与常量：确保 .meta 的常量被正确求值
local function fourcc(s)
    local n = 0
    for i = 1, 4 do n = n * 256 + (s:byte(i) or 0) end
    return n
end

test('common 常量值正确', function(ctx)
    local C = require('jass.common')
    assert(C.RACE_HUMAN == 1, 'RACE_HUMAN 应为 1，实际 ' .. tostring(C.RACE_HUMAN))
    assert(C.RACE_ORC == 2, 'RACE_ORC')
    assert(C.PLAYER_COLOR_RED == 0, 'PLAYER_COLOR_RED')
    assert(C.PLAYER_COLOR_BLUE == 1, 'PLAYER_COLOR_BLUE')
    assert(C.MAP_LOCK_SPEED == 16384, 'MAP_LOCK_SPEED 应为 8192*2')
    assert(C.FALSE == false and C.TRUE == true, 'TRUE/FALSE')
    assert(C.PLAYER_NEUTRAL_PASSIVE == 15, 'PLAYER_NEUTRAL_PASSIVE')
end)

test('bj / ai 常量与表达式求值', function(ctx)
    local bj = require('jass.code')
    local ai = require('jass.ai')
    assert(math.abs(bj.bj_PI - 3.14159) < 1e-9, 'bj_PI')
    assert(math.abs(bj.bj_DEGTORAD - math.pi / 180) < 1e-6, 'bj_DEGTORAD = bj_PI/180.0')
    assert(bj.bj_MELEE_STARTING_GOLD_V0 == 750, 'bj_MELEE_STARTING_GOLD_V0')
    assert(ai.ARCHMAGE == fourcc('Hamg'), 'ARCHMAGE 应为 fourcc Hamg')
    assert(ai.FOOTMEN == ai.FOOTMAN, 'FOOTMEN 别名应等于 FOOTMAN')
end)

test('常量初始化表达式求值（bj_lastCreatedGroup）', function(ctx)
    local bj = require('jass.code')
    local g = bj.bj_lastCreatedGroup
    assert(g ~= nil, 'bj_lastCreatedGroup 应被初始化为真实 group')
    assert(tostring(g):match('^group:'), '应为 group 句柄，实际 ' .. tostring(g))
end)

test('message.keyboard 嵌套常量', function(ctx)
    local message = require('jass.message')
    assert(message.keyboard.A == 65, 'keyboard.A')
    assert(message.keyboard['0'] == 48, "keyboard['0']")
    assert(message.keyboard.F12 == 779, 'keyboard.F12')
end)

test('API 覆盖面（声明均可调用）', function(ctx)
    local db = require('api_db')
    assert(db.stats.functions > 3000, '函数声明数应 > 3000')
    local C = require('jass.common')
    local bj = require('jass.code')
    local japi = require('jass.japi')
    assert(type(C.CreateUnit) == 'function')
    assert(type(C.TriggerAddAction) == 'function')
    assert(type(bj.TriggerRegisterAnyUnitEventBJ) == 'function')
    assert(type(japi.CreateFrame) == 'function', 'jass.japi 应合并 native/*.lua')
    assert(type(japi.DzGetMouseX) == 'function', 'KK/DZ 接口应可用')
end)

test('枚举类型返回整数而不是新句柄', function(ctx)
    local C = require('jass.common')
    local before = ctx.handle:count()
    local race = C.ConvertRace(1)
    assert(race == 1, 'ConvertRace(1) 应返回 1')
    local color = C.ConvertPlayerColor(3)
    assert(color == 3, 'ConvertPlayerColor(3) 应返回 3')
    assert(ctx.handle:count() == before, '不应产生新句柄')
end)
