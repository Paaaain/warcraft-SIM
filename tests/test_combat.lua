-- tests/test_combat.lua — SLK 驱动的战斗公式与自动对战
local function define(h)
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    h.test('战斗: 护甲减伤与攻防类型倍率读取 SLK misc', function()
        local rt = h.runtime()
        local c = rt.ctx.combat
        h.near(c:armor_multiplier(0), 1.0)
        h.near(c:armor_multiplier(2), 1 - (0.06 * 2) / (1 + 0.06 * 2), 1e-9)
        h.near(c:armor_multiplier(10), 1 - (0.06 * 10) / (1 + 0.06 * 10), 1e-9)
        h.near(c:armor_multiplier(-5), 1.26, 1e-9, '负护甲查表')
        h.near(c:armor_multiplier(-99), 1.71, 1e-9, '负护甲封顶 -20')

        h.near(c:damage_multiplier('normal', 'large'), 1.0)
        h.near(c:damage_multiplier('normal', 'medium'), 1.5)
        h.near(c:damage_multiplier('pierce', 'medium'), 0.75)
        h.near(c:damage_multiplier('pierce', 'unarmored'), 1.5)
        h.near(c:damage_multiplier('siege', 'fortified'), 1.5)
        h.near(c:damage_multiplier('hero', 'hero'), 1.0)
        h.near(c:damage_multiplier('normal', 'divine'), 0.05)
        h.near(c:damage_multiplier('unknown', 'unknown'), 1.0, 1e-9, '未知类型保持 1.0')
    end)

    h.test('战斗: attack 使用 SLK 伤害/护甲并派发伤害与死亡事件', function()
        local rt = h.runtime({ seed = 123 })
        rt:run_source([==[
            TEST = { damages = {}, deaths = 0 }
            local a = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 0)
            local b = sim.ctx:create_unit(sim.player(1), fourCC('ogru'), 60, 0, 180)
            TEST.a, TEST.b = a, b
            TEST.before = jass.GetUnitState(b, UNIT_STATE_LIFE)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterUnitEvent(trig, b, EVENT_UNIT_DAMAGED)
            jass.TriggerAddAction(trig, function()
                TEST.damages[#TEST.damages + 1] = jass.GetEventDamage()
            end)
            local dtrig = jass.CreateTrigger()
            jass.TriggerRegisterUnitEvent(dtrig, b, EVENT_UNIT_DEATH)
            jass.TriggerAddAction(dtrig, function() TEST.deaths = TEST.deaths + 1 end)
            TEST.trig, TEST.dtrig = trig, dtrig
            -- 真实 1.27a 数据里房屋 weapsOn=0（没有攻击）；农民 weapsOn=3，是有攻击的
            TEST.house = sim.ctx:create_unit(sim.player(0), fourCC('hhou'), 500, 0, 0)
            TEST.far = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 3000, 0, 0)
            TEST.no_attack = sim.combat:attack(TEST.house, b)
            TEST.far_attack = sim.combat:attack(TEST.far, b, { check_range = true })
            TEST.res = sim.combat:attack(a, b, { average = true, check_range = true })
        ]==])
        local t = rawget(_G, 'TEST')
        local r = t.res
        h.truthy(r, '射程内应能攻击')
        h.near(r.raw, 12.5)
        h.near(r.armor_multiplier, 1 - 0.06 / 1.06, 1e-9)
        h.near(r.type_multiplier, 1.0)
        h.near(r.final, 11.79, 1e-9)
        h.truthy(r.applied)
        h.falsy(r.killed)
        h.near(r.hp_before, 700)
        h.near(r.hp_after, 688.21, 1e-9)
        h.eq(#t.damages, 1, 'EVENT_UNIT_DAMAGED 应派发一次')
        h.near(t.damages[1], 11.79, 1e-9)
        h.eq(t.deaths, 0)
        h.eq(t.no_attack, nil, 'weapsOn=0 的单位不能攻击')
        h.eq(t.far_attack, nil, '超出 rangeN1 的攻击应被 check_range 拒绝')

        -- 把目标打到残血再攻击：伤害事件 + 死亡事件都应出现
        rt:run_source([==[
            jass.SetUnitState(TEST.b, UNIT_STATE_LIFE, 5)
            TEST.res2 = sim.combat:attack(TEST.a, TEST.b, { average = true })
            TEST.dead_life = jass.GetUnitState(TEST.b, UNIT_STATE_LIFE)
        ]==])
        h.truthy(t.res2.killed)
        h.truthy(t.res2.hp_before <= 5)
        h.eq(t.deaths, 1, '应派发 EVENT_UNIT_DEATH')
        h.eq(t.dead_life, 0)
        h.eq(#t.damages, 2)

        rt:run_source([==[
            jass.RemoveUnit(TEST.house)
            jass.RemoveUnit(TEST.far)
            jass.DestroyTrigger(TEST.trig)
            jass.DestroyTrigger(TEST.dtrig)
            jass.RemoveUnit(TEST.a)
            jass.RemoveUnit(TEST.b)
        ]==])
    end)

    h.test('战斗: duel 按 SLK 速度接近/射程/攻速自动推进并判定胜者', function()
        local rt = h.runtime({ seed = 42 })
        rt:run_source([==[
            TEST = { done = 0, deaths = 0 }
            local a = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 0)
            local b = sim.ctx:create_unit(sim.player(1), fourCC('ogru'), 300, 0, 180)
            TEST.a, TEST.b = a, b
            TEST.ax0, TEST.bx0 = jass.GetUnitX(a), jass.GetUnitX(b)
            TEST.ax1, TEST.bx1 = TEST.ax0, TEST.bx0
            local dtrig = jass.CreateTrigger()
            jass.TriggerRegisterUnitEvent(dtrig, a, EVENT_UNIT_DEATH)
            jass.TriggerAddAction(dtrig, function() TEST.deaths = TEST.deaths + 1 end)
            TEST.dtrig = dtrig
            TEST.battle = sim.combat.duel(a, b, {
                average = true, max_time = 60, tick = 0.05,
                on_done = function(bt)
                    TEST.done = TEST.done + 1
                    TEST.winner = bt.winner
                    TEST.reason = bt.reason
                    TEST.attacks = bt.attacks
                    TEST.ax1 = jass.GetUnitX(TEST.a)
                    TEST.bx1 = jass.GetUnitX(TEST.b)
                end,
            })
        ]==])
        local t = rawget(_G, 'TEST')
        rt:advance(60)
        local battle = t.battle
        h.truthy(battle.done)
        h.eq(battle.reason, 'death')
        h.eq(battle.winner, t.b, '兽族步兵应获胜')
        h.eq(battle.loser, t.a)
        h.eq(t.done, 1, 'on_done 只回调一次')
        h.eq(t.deaths, 1)
        h.truthy(battle.attacks > 10, '应产生多轮攻击')
        h.eq(#battle.log, battle.attacks)
        h.truthy(t.ax1 > t.ax0, '近战单位应沿 x 轴接近目标')
        h.truthy(t.bx1 < t.bx0)
        h.truthy(battle.log[1].time < battle.log[#battle.log].time)

        -- 同一攻击者的连续出手间隔应符合 SLK 的 cool1（tick=0.05 的量化误差内）
        local C = rt.api.modules['jass.common']
        local last_by = {}
        local cooldown = {}
        cooldown[t.a] = 1.35
        cooldown[t.b] = 1.6
        for _, entry in ipairs(battle.log) do
            local prev = last_by[entry.attacker]
            if prev then
                local delta = entry.time - prev
                h.truthy(delta >= cooldown[entry.attacker] - 1e-6,
                    '攻击间隔不应短于 cooldown: ' .. delta)
                h.truthy(delta <= cooldown[entry.attacker] + 0.06,
                    '攻击间隔不应偏离 tick: ' .. delta)
            end
            last_by[entry.attacker] = entry.time
        end
        h.eq(C.GetUnitState(t.a, C.UNIT_STATE_LIFE), 0)
        h.falsy(C.GetUnitState(t.b, C.UNIT_STATE_LIFE) <= 0)
        rt:run_source([[
            jass.DestroyTrigger(TEST.dtrig)
            jass.RemoveUnit(TEST.a)
            jass.RemoveUnit(TEST.b)
        ]])
    end)

    h.test('战斗: max_time 超时结束，无武器/未接近时不产生伤害', function()
        local rt = h.runtime({ seed = 7 })
        rt:run_source([==[
            TEST = {}
            local a = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 0)
            local b = sim.ctx:create_unit(sim.player(1), fourCC('hhou'), 40, 0, 180)
            TEST.a, TEST.b = a, b
            TEST.battle = sim.combat.duel(a, b, {
                average = true, max_time = 2, tick = 0.05,
                on_done = function(bt) TEST.reason = bt.reason end,
            })
        ]==])
        local t = rawget(_G, 'TEST')
        rt:advance(3)
        h.truthy(t.battle.done)
        h.eq(t.battle.reason, 'timeout')
        h.eq(t.battle.winner, nil, '超时无胜者')
        h.truthy(t.battle.attacks >= 1, '无武器房屋会挨打但不还手')
        h.truthy(t.battle.damage_done[t.a] > 0)

        rt:run_source([==[
            jass.RemoveUnit(TEST.a)
            jass.RemoveUnit(TEST.b)
            TEST.c = sim.ctx:create_unit(sim.player(0), fourCC('hhou'), 0, 0, 0)
            TEST.d = sim.ctx:create_unit(sim.player(1), fourCC('hhou'), 10, 0, 180)
            TEST.idle = sim.combat.duel(TEST.c, TEST.d, { max_time = 0.5, tick = 0.05 })
        ]==])
        rt:advance(0.6)
        h.truthy(t.idle.done)
        h.eq(t.idle.reason, 'timeout')
        h.eq(t.idle.attacks, 0, '双方都没有武器时不应出手')
        rt:run_source([[
            jass.RemoveUnit(TEST.c)
            jass.RemoveUnit(TEST.d)
        ]])
    end)
end

return define
