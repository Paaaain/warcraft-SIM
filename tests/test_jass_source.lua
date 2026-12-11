-- JASS 源码（.j）驱动的标准库注册
local J = require 'sim.jass_source'

test('jass_source 解析 native / function / constant native', function(ctx)
    local declarations = J.parse('\239\187\191' .. [[
// comment
constant native ConvertRace takes integer i returns race
native CreateUnit takes player id, integer unitid, real x, real y, real face returns unit
function BJDebugMsg takes string msg returns nothing
]])
    assert(#declarations == 3, '应解析 3 条声明，实际 ' .. #declarations)

    assert(declarations[1].kind == 'native' and declarations[1].constant, 'constant native')
    assert(declarations[1].name == 'ConvertRace')
    assert(#declarations[1].params == 1 and declarations[1].params[1][2] == 'integer')
    assert(declarations[1].returns[1] == 'race')

    assert(declarations[2].name == 'CreateUnit')
    assert(#declarations[2].params == 5, '参数数量')
    assert(declarations[2].params[5][1] == 'face', '参数名')
    assert(declarations[2].returns[1] == 'unit')

    assert(declarations[3].kind == 'function')
    assert(#declarations[3].returns == 0, 'returns nothing -> 无返回值')
end)

test('jass.common / jass.code / jass.japi 从 .j 注册', function(ctx)
    local C    = require 'jass.common'
    local bj   = require 'jass.code'
    local japi = require 'jass.japi'
    assert(type(C.CreateUnit) == 'function', 'jass.common 来自 Common.j')
    assert(type(bj.BJDebugMsg) == 'function', 'jass.code 来自 Blizzard.j')
    assert(type(japi.DzAPI_Map_HasMallItem) == 'function', 'jass.japi 来自 DzAPI.j native')
    assert(type(japi.FrameGetItemBarButton) == 'function', 'DzXxx/Xxx 别名')
    assert(type(japi.TimerDialogSetRemainingSeconds) == 'function', 'MerkavaApi.j native')
    assert(#ctx.sigOf['jass.japi'].ChangeModel.params == 3, 'Merkava ChangeModel 签名')
    assert(ctx.sigOf['jass.japi'].SetCmScriptCallback.params[1][2] == 'code', 'callback 映射为 code')
end)

test('register_japi 与 .j 使用同一解析器', function(ctx)
    local count = register_japi [[
constant native SimJassNative takes unit u, integer n returns real
native SimJassNative2 takes nothing returns string
]]
    assert(count == 2, '应注册 2 个函数')
    local japi = require 'jass.japi'
    assert(japi.SimJassNative(0, 0) == 0.0, '返回 real 默认值')
    assert(japi.SimJassNative2() == '', '返回 string 默认值')
    assert(ctx.sigOf['jass.japi'].SimJassNative.params[2][2] == 'integer', '保留参数类型')
end)
