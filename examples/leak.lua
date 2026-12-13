-- examples/leak.lua — 故意制造泄漏：退出码 1，报告里能看到每个泄漏的创建位置
--   run.cmd examples\leak.lua --time 1 --md logs\leak.md --json logs\leak.json
-- 全局 jass 汇总表依次查 jass.common / jass.code / jass.japi，直接使用即可\n
-- 泄漏 1：点没有 RemoveLocation
local loc = jass.Location(0.0, 0.0)

-- 泄漏 2：单位组没有 DestroyGroup
local group = jass.CreateGroup()

-- 泄漏 3：计时器只启动不销毁（周期回调里每 0.25 秒又泄漏一个点）
local timer = jass.CreateTimer()
jass.TimerStart(timer, 0.25, true, function()
    local tmp = jass.Location(1.0, 1.0)   -- 每次都漏
end)

-- 泄漏 4：boolexpr 没有 DestroyBoolExpr
local filter = jass.Filter(function() return true end)

print(('创建了 loc=%s group=%s timer=%s filter=%s'):format(
    tostring(loc), tostring(group), tostring(timer), tostring(filter)))

