-- examples/clean.lua — 所有句柄都正确释放：退出码 0
--   run.cmd examples\clean.lua --time 2
-- 全局 jass 汇总表依次查 jass.common / jass.code / jass.japi，直接使用即可\n
local function remove_location(loc)
    jass.RemoveLocation(loc)
end

-- 1) 点：创建后释放
local loc = jass.Location(100.0, 200.0)
print(('点坐标: %.1f, %.1f'):format(jass.GetLocationX(loc), jass.GetLocationY(loc)))
remove_location(loc)

-- 2) 单位组：创建后销毁
local group = jass.CreateGroup()
print('单位组数量:', jass.CountUnitsInGroup(group))
jass.DestroyGroup(group)

-- 3) 计时器：周期执行 3 次后自己销毁
local ticks = 0
local timer = jass.CreateTimer()
jass.TimerStart(timer, 0.2, true, function()
    ticks = ticks + 1
    local tmp = jass.Location(0.0, 0.0)   -- 回调里创建的点要立刻释放
    jass.RemoveLocation(tmp)
    if ticks >= 3 then
        jass.DestroyTimer(timer)
        print('计时器完成:', ticks, '次')
    end
end)

-- 4) 触发器：条件 + 动作，结束时销毁
local trigger = jass.CreateTrigger()
local condition = jass.Condition(function()
    return true
end)
jass.TriggerAddCondition(trigger, condition)
jass.TriggerAddAction(trigger, function()
    print('触发器执行')
end)
jass.TriggerExecute(trigger)
jass.DestroyTrigger(trigger)   -- 会一并释放挂在上面的 condition

print('clean 示例结束')

