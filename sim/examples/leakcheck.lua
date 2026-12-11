-- 在脚本内做“局段泄漏检查”的示例（这才是日常最常用的姿势）
--
--   sim\run.cmd sim\examples\leakcheck.lua --no-strict
--
-- 注意：第一次演示真的留下了一个泄漏（为了让断言失败），
-- 所以整次运行结束时报告里会有 1 个 location 泄漏；用 --no-strict 可让退出码为 0。
local sim    = require 'sim'
local jass   = require 'jass.common'
local bj     = require 'jass.code'

local player = jass.Player(0)

-- 一个“释放技能”的典型实现：这里故意漏掉了一个点
local function cast_skill(caster, target)
    local casterLoc = jass.GetUnitLoc(caster) -- 泄漏点：没有 RemoveLocation
    local targetLoc = jass.GetUnitLoc(target)

    local group = jass.CreateGroup()
    jass.GroupEnumUnitsInRange(group, jass.GetLocationX(targetLoc), jass.GetLocationY(targetLoc), 300.0, nil)
    jass.UnitDamageTarget(caster, target, 50.0, jass.ConvertAttackType(0), jass.ConvertDamageType(0),
        jass.ConvertWeaponType(0), false, false, false)

    jass.DestroyGroup(group)
    jass.RemoveLocation(targetLoc)
    -- casterLoc 忘了释放
end

local caster = jass.CreateUnit(player, 0x48616D67, 0.0, 0.0, 0)
local target = jass.CreateUnit(player, 0x68706561, 100.0, 0.0, 0)

-- 1) 有泄漏的版本：断言会失败，报告里能直接看到 cast_skill 的行号
local report = sim.leakcheck(function()
    cast_skill(caster, target)
end)
print(('第一次：泄漏 %d 个'):format(report.summary.leakCount))
local ok, err = pcall(sim.assert_no_leak, report)
print('断言结果:', ok, tostring(err):match 'location' and '(定位到 location)' or '')

-- 2) 修好之后：断言通过
local function cast_skill_fixed(c1, c2)
    local casterLoc = jass.GetUnitLoc(c1)
    local targetLoc = jass.GetUnitLoc(c2)
    jass.RemoveLocation(casterLoc)
    jass.RemoveLocation(targetLoc)
end

local clean = sim.leakcheck(function()
    cast_skill_fixed(caster, target)
end)
sim.assert_no_leak(clean)
print '第二次：无泄漏'

-- 3) 连续施放 100 次也不应该增长
local stress = sim.leakcheck(function()
    for i = 1, 100 do cast_skill_fixed(caster, target) end
end)
print(('压测 100 次：泄漏 %d 个'):format(stress.summary.leakCount))
