-- examples/errors.lua — 演示错误收集：回调里的运行错误、null 句柄、触发器动作错误
--   run.cmd examples\errors.lua --time 1 --verbose
--
-- 所有错误都发生在回调线程里，所以加载不会被中断；脚本会清理自己创建的句柄，
-- 最终退出码 1 只是因为存在错误。
local timer = nil
local null_timer = nil
local cleanup = nil

-- 1) 计时器回调里访问 nil 字段（每次到期都会出错，报告里会去重显示次数）
timer = jass.CreateTimer()
jass.TimerStart(timer, 0.1, true, function()
    local t = nil
    print(t.value)
end)

-- 2) 对 null 句柄调用需要单位参数的 native：参数校验给出明确错误
null_timer = jass.CreateTimer()
jass.TimerStart(null_timer, 0.05, false, function()
    jass.GetUnitX(nil)
end)

-- 3) 触发器动作里主动 error
local trigger = jass.CreateTrigger()
jass.TriggerAddAction(trigger, function()
    error('这是触发器动作里的自定义错误')
end)
jass.TriggerExecute(trigger)
jass.DestroyTrigger(trigger)   -- 动作已同步执行（遇到 wait 才挂起），可以安全销毁

-- 4) 0.55 秒后清理计时器，避免报告把“故意出错的计时器”算成泄漏
cleanup = jass.CreateTimer()
jass.TimerStart(cleanup, 0.55, false, function()
    jass.DestroyTimer(timer)
    jass.DestroyTimer(null_timer)
    jass.DestroyTimer(cleanup)
end)

print('errors 示例结束')
