-- tests/test_events.lua — 触发器 / 事件 / 条件 / 动作
local function define(h)
    h.test('触发器: 条件为假时事件动作不执行，TriggerExecute 不检查条件', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0 }
            local trig = jass.CreateTrigger()
            jass.TriggerAddCondition(trig, jass.Condition(function() return false end))
            jass.TriggerAddAction(trig, function() TEST.n = TEST.n + 1 end)
            TEST.eval = jass.TriggerEvaluate(trig)
            jass.TriggerRegisterPlayerChatEvent(trig, jass.Player(0), 'x', false)
            TEST.trig = trig
        ]])
        h.falsy(rawget(_G, 'TEST').eval, 'TriggerEvaluate 条件为假')
        rt.ctx:send_chat(0, 'x')
        rt:advance(0)
        h.eq(rawget(_G, 'TEST').n, 0, '事件条件为假不执行动作')
        -- TriggerExecute 直接执行动作（真实魔兽行为：不检查条件）
        rt:run_source([[jass.TriggerExecute(TEST.trig)]])
        h.eq(rawget(_G, 'TEST').n, 1, 'TriggerExecute 执行动作')
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
    end)

    h.test('触发器: TriggerEvaluate / GetTriggerExecCount', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { eval = nil, exec = 0 }
            local trig = jass.CreateTrigger()
            jass.TriggerAddAction(trig, function() TEST.exec = jass.GetTriggerExecCount(trig) end)
            TEST.eval = jass.TriggerEvaluate(trig)
            jass.TriggerExecute(trig)
            TEST.trig = trig
        ]])
        rt:advance(0)
        h.truthy(rawget(_G, 'TEST').eval, '空条件默认为真')
        h.eq(rawget(_G, 'TEST').exec, 1)
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
    end)

    h.test('事件: 玩家聊天', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { msg = nil }
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterPlayerChatEvent(trig, jass.Player(0), 'hi', false)
            jass.TriggerAddAction(trig, function()
                TEST.msg = jass.GetEventPlayerChatString()
            end)
            TEST.trig = trig
        ]])
        rt.ctx:send_chat(0, 'say hi there')
        rt:advance(0)
        h.eq(rawget(_G, 'TEST').msg, 'say hi there')
        -- 不匹配的聊天不触发
        rawget(_G, 'TEST').msg = nil
        rt.ctx:send_chat(0, 'nope')
        rt:advance(0)
        h.eq(rawget(_G, 'TEST').msg, nil)
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
    end)

    h.test('事件: 单位死亡 + 等待后事件上下文保持', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { deaths = 0, same = false, unit = nil }
            local unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            TEST.unit = unit
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterUnitEvent(trig, unit, EVENT_UNIT_DEATH)
            jass.TriggerAddAction(trig, function()
                local before = jass.GetTriggerUnit()
                TEST.deaths = TEST.deaths + 1
                jass.TriggerSleepAction(0.1)
                TEST.same = (before ~= nil and jass.GetTriggerUnit() == before)
            end)
            TEST.trig = trig
            sim.ctx:fire_unit_death(unit)
        ]])
        rt:advance(0.2)
        local t = rawget(_G, 'TEST')
        h.eq(t.deaths, 1)
        h.truthy(t.same, '等待后 GetTriggerUnit 仍是同一单位')
        rt:run_source([[jass.DestroyTrigger(TEST.trig); sim.ctx.handle:destroy(TEST.unit)]])
    end)

    h.test('事件: 区域进入', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { entered = 0 }
            local rect = jass.Rect(-64, -64, 64, 64)
            local region = jass.CreateRegion()
            jass.RegionAddRect(region, rect)
            local unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 500, 500, 270)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterEnterRegion(trig, region, nil)
            jass.TriggerAddAction(trig, function() TEST.entered = TEST.entered + 1 end)
            TEST.rect, TEST.region, TEST.unit, TEST.trig = rect, region, unit, trig
            sim.ctx:check_regions(unit, 500, 500, 0, 0)
        ]])
        rt:advance(0)
        h.eq(rawget(_G, 'TEST').entered, 1)
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.RemoveRegion(TEST.region)
            jass.RemoveRect(TEST.rect)
            sim.ctx.handle:destroy(TEST.unit)
        ]])
    end)

    h.test('事件: 触发器销毁时释放 condition', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            local trig = jass.CreateTrigger()
            jass.TriggerAddCondition(trig, jass.Condition(function() return true end))
            jass.DestroyTrigger(trig)
        ]])
        collectgarbage('collect')
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(#rep.leaks, 0, 'condition 随 trigger 释放')
    end)

    h.test('事件: TriggerSleepAction 只能在回调线程使用', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            jass.TriggerSleepAction(0.1)
        ]])
        h.falsy(ok, '主线程等待应失败')
        h.match(h.errors_text(rt), 'TriggerSleepAction')
    end)
end

return define
