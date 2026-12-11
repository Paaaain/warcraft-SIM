-- 定时器与协程
test('一次性定时器只触发一次', function(ctx, sim)
    local C = require('jass.common')
    local count = 0
    local t = C.CreateTimer()
    C.TimerStart(t, 0.3, false, function() count = count + 1 end)
    sim.tick(2.0)
    assert(count == 1, '应只触发 1 次，实际 ' .. count)
    assert(C.TimerGetElapsed(t) >= 0.29, 'elapsed 应累计')
    assert(C.TimerGetRemaining(t) == 0.0, '非周期定时器结束后 remaining 为 0')
    C.DestroyTimer(t)
end)

test('周期定时器按间隔触发', function(ctx, sim)
    local C = require('jass.common')
    local count = 0
    local t = C.CreateTimer()
    C.TimerStart(t, 0.5, true, function() count = count + 1 end)
    sim.tick(2.6)
    assert(count == 5, '2.6s / 0.5s 应触发 5 次，实际 ' .. count)
    C.DestroyTimer(t)
end)

test('PauseTimer 暂停、ResumeTimer 恢复', function(ctx, sim)
    local C = require('jass.common')
    local count = 0
    local t = C.CreateTimer()
    C.TimerStart(t, 0.2, true, function() count = count + 1 end)
    sim.tick(0.5)
    local after = count
    C.PauseTimer(t)
    sim.tick(1.0)
    assert(count == after, '暂停后不应继续触发')
    C.ResumeTimer(t)
    sim.tick(0.5)
    assert(count > after, '恢复后应继续触发')
    C.DestroyTimer(t)
end)

test('DestroyTimer 之后不再触发', function(ctx, sim)
    local C = require('jass.common')
    local count = 0
    local t = C.CreateTimer()
    C.TimerStart(t, 0.1, true, function() count = count + 1 end)
    sim.tick(0.25)
    C.DestroyTimer(t)
    local snapshot = count
    sim.tick(1.0)
    assert(count == snapshot, '销毁后不应再触发')
end)

test('GetExpiredTimer 在回调内可取到自身', function(ctx, sim)
    local C = require('jass.common')
    local seen = nil
    local t = C.CreateTimer()
    C.TimerStart(t, 0.1, false, function() seen = C.GetExpiredTimer() end)
    sim.tick(0.2)
    assert(seen == t, 'GetExpiredTimer 应返回该定时器')
    C.DestroyTimer(t)
end)

test('TriggerSleepAction 让出并按时恢复', function(ctx, sim)
    local C = require('jass.common')
    local resumeAt = nil
    local trig = C.CreateTrigger()
    C.TriggerAddAction(trig, function()
        C.TriggerSleepAction(0.5)
        resumeAt = ctx.sched.now
    end)
    C.TriggerExecute(trig)
    sim.tick(0.2)
    assert(resumeAt == nil, '0.2s 时不应恢复')
    sim.tick(0.4)
    assert(resumeAt ~= nil, '0.6s 时应已恢复')
    assert(math.abs(resumeAt - 0.5) < 1e-6, '应在 0.5s 恢复，实际 ' .. tostring(resumeAt))
    C.DestroyTrigger(trig)
end)

test('定时器回调出错会被捕获', function(ctx, sim)
    local C = require('jass.common')
    local t = C.CreateTimer()
    C.TimerStart(t, 0.1, false, function() error('boom') end)
    sim.tick(0.2)
    local found = false
    for _, e in ipairs(ctx.errors) do
        if e.message:match('boom') then found = true end
    end
    assert(found, '应记录回调异常')
    C.DestroyTimer(t)
    -- 清空错误，避免被测试框架判为失败
    for i = #ctx.errors, 1, -1 do ctx.errors[i] = nil end
end)

test('周期定时器不存在泄漏（销毁即可）', function(ctx, sim)
    local C = require('jass.common')
    local rep = sim.leakcheck(function()
        local t = C.CreateTimer()
        C.TimerStart(t, 0.1, true, function() end)
        sim.tick(0.35)
        C.DestroyTimer(t)
    end)
    assert(rep.summary.leakCount == 0, '不应有泄漏: ' .. rep.summary.leakCount)
end)
