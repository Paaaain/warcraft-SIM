-- examples/auto_objects.lua — 通用层的“自动占位对象”
--
--   run.cmd examples\auto_objects.lua --time 0 --verbose
--   run.cmd examples\auto_objects.lua --time 0 --count-synthetic --verbose
--
-- jass.common / code / japi / ai 的 3490 个函数现已全部有独立实现；
-- 通用层的自动占位仍保留给以后新增的注解函数或脚本动态 register_japi 声明。
-- 这里用 register_japi 动态声明两个“未实现”的测试 native 来演示占位对象：
-- 通用层会按返回类型生成可用的句柄（同一函数多次调用返回同一个对象），而不是返回 nil 让脚本崩掉。
local sim = require 'sim'
local api = sim.ctx.api
local japi = api.modules['jass.japi']

api:register_japi([[
native SimAutoLocation takes nothing returns location
native SimAutoUnit takes nothing returns unit
]])

-- 1) 未实现 native 返回 location：拿到一个真实的 location 句柄
local start_loc = japi.SimAutoLocation()
print('自动 location =', tostring(start_loc), 'x =', GetLocationX(start_loc))
RemoveLocation(start_loc)                          -- 用标准 API 正常销毁

-- 2) 未实现 native 返回 unit：拿到一个真实 unit 句柄，可以读坐标/血量
local ai_unit = japi.SimAutoUnit()
print('自动 unit =', tostring(ai_unit), 'x =', GetUnitX(ai_unit),
    'life =', GetUnitState(ai_unit, UNIT_STATE_LIFE))

-- 3) 同一个函数多次调用返回缓存对象，可以比较引用
local a = japi.SimAutoLocation()
local b = japi.SimAutoLocation()
print('缓存复用:', a == b)
RemoveLocation(a)

-- 4) 看看本次运行自动生成了哪些占位对象
for _, stat in ipairs(sim.synthetic(true)) do
    print(('  %s -> %s（调用 %d 次，生成 %d 个）'):format(
        stat.module .. '.' .. stat.name, stat.type, stat.calls, stat.created))
end
