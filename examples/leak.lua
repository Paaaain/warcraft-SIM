-- 故意制造泄漏的示例：每个错误都会出现在报告里，退出码 1
--
--   sim\run.cmd sim\examples\leak.lua --time 1 --json sim\.data\leak.json --md sim\.data\leak.md
local jass = require 'jass.common'
local japi = require 'jass.japi'

local player = jass.Player(0)
local unit = jass.CreateUnit(player, 0x48666F6F, 0.0, 0.0, 270.0)

-- 泄漏 1：point 没有 RemoveLocation
local loc = jass.GetUnitLoc(unit)

-- 泄漏 2：单位组没有 DestroyGroup
local group = jass.CreateGroup()
jass.GroupEnumUnitsInRange(group, 0.0, 0.0, 1000.0, nil)

-- 泄漏 3：多面板项目没有 MultiboardReleaseItem
local mb = jass.CreateMultiboard()
jass.MultiboardSetRowCount(mb, 1)
jass.MultiboardSetColumnCount(mb, 1)
local item = jass.MultiboardGetItem(mb, 1, 1)

-- 泄漏 4：Frame 没有 DestroyFrame
local frame = japi.CreateFrame('FRAME', nil, 0)

-- 泄漏 5：定时器只启动不销毁
local timer = jass.CreateTimer()
jass.TimerStart(timer, 0.2, true, function() end)

print(('loc=%s group=%s item=%s frame=%s timer=%s'):format(
    tostring(loc), tostring(group), tostring(item), tostring(frame), tostring(timer)))
