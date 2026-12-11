-- 干净的脚本示例：所有句柄都正确释放，退出码 0
--
--   sim\run.cmd sim\examples\clean.lua --time 3 --stubs
local jass   = require 'jass.common'
local bj     = require 'jass.code'

local player = jass.Player(0)

-- 1) 单位
local unit   = jass.CreateUnit(player, 0x48666F6F, 0.0, 0.0, 270.0)

-- 2) 点：用完立刻释放
local loc    = jass.GetUnitLoc(unit)
jass.SetUnitPositionLoc(unit, loc)
jass.RemoveLocation(loc)

-- 3) 单位组
local group = jass.CreateGroup()
jass.GroupEnumUnitsInRange(group, 0.0, 0.0, 1000.0, nil)
local count = 0
jass.ForGroup(group, function() count = count + 1 end)
jass.DestroyGroup(group)

-- 4) 计时器：周期触发，结束时销毁
local ticks = 0
local timer = jass.CreateTimer()
jass.TimerStart(timer, 0.5, true, function() ticks = ticks + 1 end)

-- 5) 触发器：响应死亡事件
local deaths = 0
local trigger = jass.CreateTrigger()
bj.TriggerRegisterAnyUnitEventBJ(trigger, jass.EVENT_PLAYER_UNIT_DEATH)
jass.TriggerAddAction(trigger, function() deaths = deaths + 1 end)

local function main()
    print(('单位组数量: %d'):format(count))
    jass.KillUnit(unit)
    jass.TriggerSleepAction(1.6)
    print(('计时器触发: %d 次, 死亡事件: %d 次'):format(ticks, deaths))

    jass.DestroyTimer(timer)
    jass.DestroyTrigger(trigger)
    jass.RemoveUnit(unit)
end

main()
