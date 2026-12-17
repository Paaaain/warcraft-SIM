-- tests/test_scheduler.lua — 虚拟时钟 / 计时器 / 等待线程
local function define(h)
    h.test('计时器: 单次回调', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0 }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.5, false, function()
                TEST.n = TEST.n + 1
                jass.DestroyTimer(t)
            end)
        ]])
        rt:advance(1.0)
        h.eq(rawget(_G, 'TEST').n, 1, '回调次数')
        h.near(rt.ctx.sched.now, 1.0)
        h.eq(rt.ctx.handle.counts.timer or 0, 0, '计时器已销毁')
    end)

    h.test('计时器: 周期回调与回调内销毁', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0, times = {} }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.2, true, function()
                TEST.n = TEST.n + 1
                TEST.times[TEST.n] = jass.TimerGetElapsed(t) > 0
                if TEST.n >= 3 then jass.DestroyTimer(t) end
            end)
        ]])
        rt:advance(2.0)
        local t = rawget(_G, 'TEST')
        h.eq(t.n, 3, '周期次数')
        h.truthy(t.times[1], 'TimerGetElapsed 可用')
    end)

    h.test('计时器: 同一时刻按注册顺序执行', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { order = {} }
            local t1 = jass.CreateTimer()
            local t2 = jass.CreateTimer()
            jass.TimerStart(t1, 0.1, false, function() TEST.order[#TEST.order + 1] = 'a'; jass.DestroyTimer(t1) end)
            jass.TimerStart(t2, 0.1, false, function() TEST.order[#TEST.order + 1] = 'b'; jass.DestroyTimer(t2) end)
        ]])
        rt:advance(0.2)
        local order = rawget(_G, 'TEST').order
        h.eq(order[1], 'a')
        h.eq(order[2], 'b')
    end)

    h.test('计时器: 暂停/恢复', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { fired = false }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.5, false, function() TEST.fired = true; jass.DestroyTimer(t) end)
            TEST.timer = t
        ]])
        rt:advance(0.25)
        rt:run_source([[
            jass.PauseTimer(TEST.timer)
            TEST.remaining = jass.TimerGetRemaining(TEST.timer)
        ]])
        h.near(rawget(_G, 'TEST').remaining, 0.25, 1e-6, '剩余时间')
        rt:advance(1.0)
        h.falsy(rawget(_G, 'TEST').fired, '暂停期间不触发')
        rt:run_source([[jass.ResumeTimer(TEST.timer)]])
        rt:advance(0.3)
        h.truthy(rawget(_G, 'TEST').fired, '恢复后触发')
    end)

    h.test('计时器: TriggerSleepAction 顺序', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { order = {} }
            local trig = jass.CreateTrigger()
            jass.TriggerAddAction(trig, function()
                TEST.order[#TEST.order + 1] = 'start'
                jass.TriggerSleepAction(0.25)
                TEST.order[#TEST.order + 1] = 'after-sleep'
            end)
            jass.TriggerExecute(trig)
            TEST.order[#TEST.order + 1] = 'after-execute'
            TEST.trig = trig
        ]])
        rt:advance(0)
        h.eq(table.concat(rawget(_G, 'TEST').order, ','), 'start,after-execute')
        rt:advance(0.5)
        h.eq(table.concat(rawget(_G, 'TEST').order, ','), 'start,after-execute,after-sleep')
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
    end)

    h.test('调度: 推进过程中产生的事件也会执行', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0 }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.1, false, function()
                TEST.n = TEST.n + 1
                local t2 = jass.CreateTimer()
                jass.TimerStart(t2, 0.1, false, function()
                    TEST.n = TEST.n + 10
                    jass.DestroyTimer(t2)
                end)
                jass.DestroyTimer(t)
            end)
        ]])
        rt:advance(1.0)
        h.eq(rawget(_G, 'TEST').n, 11)
    end)

    h.test('调度: 同一个时间点的事件不会漏', function()
        local rt = h.runtime()
        h.eq(rt:advance(0), 0, '空队列')
        rt:run_source([[
            TEST = { n = 0 }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.0, false, function() TEST.n = 1; jass.DestroyTimer(t) end)
        ]])
        rt:advance(0)
        h.eq(rawget(_G, 'TEST').n, 1, '零延迟计时器在 advance(0) 执行')
    end)
end

return define
