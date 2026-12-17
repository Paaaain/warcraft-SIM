-- examples/auto_objects.lua — 未实现 native 的“自动占位对象”
--
--   run.cmd examples\auto_objects.lua --time 0
--   run.cmd examples\auto_objects.lua --time 0 --count-synthetic   :: 把占位对象计入泄漏退出码
--
-- 注解数据库里声明了返回类型、但本地还没实现的函数，通用层会按返回类型生成一个
-- 可用的句柄对象（同一个函数多次调用返回同一个对象），而不是返回 nil 让脚本崩掉。
local sim = require 'sim'

-- 1) 未实现 native 返回 location：拿到一个真实的 location 句柄
--    jass.common 已全部实现；这里改用 jass.code 里仍未实现的 LoadLocationHandleBJ
local start_loc = jass.LoadLocationHandleBJ(nil, 0, 0)
print('自动 location =', tostring(start_loc), 'x =', GetLocationX(start_loc))
RemoveLocation(start_loc)                          -- 用标准 API 正常销毁

-- 2) 未实现 native 返回 unit：拿到一个真实 unit 句柄，可以读坐标/血量
local ai_unit = jass.GetAllianceTarget()           -- jass.ai 里未实现
print('自动 unit =', tostring(ai_unit), 'x =', GetUnitX(ai_unit),
    'life =', GetUnitState(ai_unit, UNIT_STATE_LIFE))

-- 3) 同一个函数多次调用返回缓存对象，可以比较引用
local a = jass.LoadLocationHandleBJ(nil, 0, 0)
local b = jass.LoadLocationHandleBJ(nil, 0, 0)
print('缓存复用:', a == b)
RemoveLocation(a)

-- 4) 看看本次运行自动生成了哪些占位对象
for _, stat in ipairs(sim.synthetic(true)) do
    print(('  %s -> %s（调用 %d 次，生成 %d 个）'):format(
        stat.module .. '.' .. stat.name, stat.type, stat.calls, stat.created))
end
