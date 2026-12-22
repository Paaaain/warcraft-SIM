-- examples/battle.lua — 使用 LNI 物编数据模拟一场自动对战
--
--   run.cmd examples\battle.lua --time 60 --verbose
--
-- 数据来自 data/lni（步兵 hfoo 对兽族步兵 ogru），伤害、护甲、攻速、射程、移速均读物编 INI。
-- `sim.combat.duel` 会按移动速度接近目标、进入射程后按冷却自动出手；
-- 伤害走真实 UnitDamageTarget，所以 EVENT_UNIT_DAMAGED / EVENT_UNIT_DEATH 也会正常派发。
-- 这里用 average=true 走期望伤害，方便看到稳定的演示结果；去掉它就会按骰子随机。
local sim = require 'sim'

local function describe(unit)
    local s = sim.combat.stats(unit)
    return ('%s | HP %.0f | 攻击 %.1f（%.0f~%.0f） | 间隔 %.2fs | 射程 %.0f | 护甲 %.0f（%s） | 攻/甲 %s/%s'):format(
        s.name, s.hp, s.attack, s.attack_min, s.attack_max, s.attack_cooldown,
        s.attack_range, s.armor, s.armor_type, s.attack_type, s.armor_type)
end

local footman = CreateUnit(Player(0), fourCC('hfoo'), 0.0, 0.0, 0.0)
local grunt = CreateUnit(Player(1), fourCC('ogru'), 300.0, 0.0, 180.0)

print('[SLK] ' .. describe(footman))
print('[SLK] ' .. describe(grunt))
print('双方相距 300，开始自动接近并交战...')

local battle = sim.combat.duel(footman, grunt, {
    average = true,
    max_time = 60,
    on_done = function(bt)
        local elapsed = bt.end_time - bt.start_time
        local winner_name = bt.winner and sim.combat.stats(bt.winner).name or '无（超时/中止）'
        print(('战斗结束：胜者=%s，原因=%s，耗时 %.2fs，共 %d 次攻击'):format(
            winner_name, tostring(bt.reason), elapsed, bt.attacks))
        local footman_name = sim.combat.stats(footman).name
        local grunt_name = sim.combat.stats(grunt).name
        print(('累计伤害：%s=%.1f，%s=%.1f'):format(
            footman_name, bt.damage_done[footman] or 0,
            grunt_name, bt.damage_done[grunt] or 0))
        -- 清理战斗参与者，保证示例退出时没有句柄残留
        if bt.winner then
            for _, unit in ipairs({ bt.attacker, bt.defender }) do
                if unit == bt.winner then
                    print(('胜者剩余生命：%.1f / %.0f'):format(
                        sim.combat.stats(unit).hp, sim.combat.stats(unit).max_hp))
                end
            end
        end
        RemoveUnit(footman)
        RemoveUnit(grunt)
    end,
})

if battle.done then
    print('战斗已立即结束')
end
