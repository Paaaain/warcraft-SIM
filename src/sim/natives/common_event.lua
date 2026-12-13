-- sim/natives/common_event.lua — 触发器 / 计时器 / 事件 / boolexpr
local H = require 'sim.check'
local U = require 'sim.util'

local R = {}

local function new_trigger_state()
    return {
        conditions     = {},
        actions        = {},
        registrations  = {},
        enabled        = true,
        wait_on_sleeps = false,
        eval_count     = 0,
        exec_count     = 0,
    }
end

local function boolexpr_state(ctx, value, where)
    if value == nil then return nil end
    if type(value) == 'function' then
        return { fn = value, kind = 'function' }
    end
    local rec = ctx.handle:rec_of(value)
    if rec then
        if rec.destroyed then
            ctx.handle:record_use_after_destroy(rec, where)
            error(where .. ': boolexpr 已销毁', 3)
        end
        return rec.state
    end
    H.fail(where, 'boolexpr', type(value))
end

--- 触发器销毁时，一并销毁它独占的 condition boolexpr
local function destroy_owned_conditions(ctx, trigger_state)
    for _, cond in ipairs(trigger_state.conditions) do
        local handle = cond.handle
        if handle then
            local rec = ctx.handle:rec_of(handle)
            if rec and not rec.destroyed and rec.state and rec.state.owned_by_trigger == trigger_state then
                rec.state.fn = nil
                ctx.handle:destroy(handle, 'DestroyTrigger')
            end
        end
    end
    trigger_state.conditions = {}
    trigger_state.actions = {}
end

-- 计时器内部实现（放在 install 外面，避免闭包层级过深）
local function schedule_timer_expiry(ctx, timer, state)
    local rec = ctx.handle:rec_of(timer)
    if not rec or rec.destroyed or not state.running then return end
    local wait = (state.next_expire or ctx.sched.now) - ctx.sched.now
    if wait < 0 then wait = 0 end
    local gen = state.generation
    ctx.sched:delay(wait, function()
        local r = ctx.handle:rec_of(timer)
        if not r or r.destroyed or state.generation ~= gen or not state.running then
            return
        end
        local origin = string.format('计时器#%#x 到期（%s %.2fs）',
            r.id, state.periodic and '周期' or '单次', state.timeout or 0)
        state.last_expire = ctx.sched.now
        if not state.periodic then
            state.running = false
        end
        local ev = {
            id = 0,
            origin = origin,
            data = { timer = timer },
        }
        -- 1) TriggerRegisterTimerExpireEvent 的触发器
        ctx:fire_event('timerexpire', r.id, { timer = timer, origin = origin })
        -- 2) TimerStart 注册的回调（独立线程，允许等待；立即执行到第一次等待）
        if type(state.callback) == 'function' then
            ctx.sched:spawn_now(state.callback, origin, ev)
        end
        -- 3) 周期计时器：按上次到期时间 + timeout 继续
        if state.periodic and state.running then
            state.next_expire = (state.last_expire or ctx.sched.now) + state.timeout
            schedule_timer_expiry(ctx, timer, state)
        end
    end, '计时器等待')
end

function R.install(ctx, api)
    local common = {}
    local constants = api.modules['jass.common']
    local EVENT_PLAYER_CHAT = (constants and constants.EVENT_PLAYER_CHAT) or 16

    -------------------------------------------------------------------
    -- 触发器
    -------------------------------------------------------------------
    common.CreateTrigger = function()
        return ctx.handle:create('trigger', new_trigger_state())
    end
    common.DestroyTrigger = function(_, trig)
        local rec = ctx.handle:rec_of(H.handle(ctx, trig, 'trigger', 'DestroyTrigger'))
        if not rec or rec.destroyed then return end
        local state = rec.state
        destroy_owned_conditions(ctx, state)
        ctx:unregister_trigger(trig)
        ctx.handle:destroy(trig, 'DestroyTrigger')
    end
    common.ResetTrigger = function(_, trig)
        local state = H.state(ctx, trig, 'trigger', 'ResetTrigger')
        state.eval_count, state.exec_count = 0, 0
    end
    common.EnableTrigger = function(_, trig)
        H.state(ctx, trig, 'trigger', 'EnableTrigger').enabled = true
    end
    common.DisableTrigger = function(_, trig)
        H.state(ctx, trig, 'trigger', 'DisableTrigger').enabled = false
    end
    common.IsTriggerEnabled = function(_, trig)
        return H.state(ctx, trig, 'trigger', 'IsTriggerEnabled').enabled
    end
    common.TriggerWaitOnSleeps = function(_, trig, flag)
        H.state(ctx, trig, 'trigger', 'TriggerWaitOnSleeps').wait_on_sleeps =
            H.boolean(flag, 'TriggerWaitOnSleeps')
    end
    common.IsTriggerWaitOnSleeps = function(_, trig)
        return H.state(ctx, trig, 'trigger', 'IsTriggerWaitOnSleeps').wait_on_sleeps
    end

    common.TriggerAddCondition = function(_, trig, condition)
        local state = H.state(ctx, trig, 'trigger', 'TriggerAddCondition')
        local bs = boolexpr_state(ctx, condition, 'TriggerAddCondition')
        if not bs then return nil end
        local entry = { fn = bs.fn, handle = condition, state = bs }
        state.conditions[#state.conditions + 1] = entry
        if type(condition) ~= 'function' then
            bs.owned_by_trigger = state
        end
        return condition
    end
    common.TriggerAddAction = function(_, trig, action)
        local state = H.state(ctx, trig, 'trigger', 'TriggerAddAction')
        local fn = H.code(ctx, action, 'TriggerAddAction')
        state.actions[#state.actions + 1] = { fn = fn }
        return true
    end
    common.TriggerRemoveCondition = function(_, trig, condition)
        local state = H.state(ctx, trig, 'trigger', 'TriggerRemoveCondition')
        for i, entry in ipairs(state.conditions) do
            if entry.handle == condition or entry.fn == condition then
                table.remove(state.conditions, i)
                return
            end
        end
    end
    common.TriggerRemoveAction = function(_, trig, action)
        local state = H.state(ctx, trig, 'trigger', 'TriggerRemoveAction')
        for i, entry in ipairs(state.actions) do
            if entry.fn == action or entry.handle == action then
                table.remove(state.actions, i)
                return
            end
        end
    end
    common.TriggerClearConditions = function(_, trig)
        local state = H.state(ctx, trig, 'trigger', 'TriggerClearConditions')
        destroy_owned_conditions(ctx, state)
        state.conditions = {}
    end
    common.TriggerClearActions = function(_, trig)
        H.state(ctx, trig, 'trigger', 'TriggerClearActions').actions = {}
    end
    common.TriggerEvaluate = function(_, trig)
        H.handle(ctx, trig, 'trigger', 'TriggerEvaluate')
        local rec = ctx.handle:rec_of(trig)
        rec.state.eval_count = rec.state.eval_count + 1
        return ctx:evaluate_trigger(trig)
    end
    common.TriggerExecute = function(_, trig)
        H.handle(ctx, trig, 'trigger', 'TriggerExecute')
        local rec = ctx.handle:rec_of(trig)
        rec.state.exec_count = rec.state.exec_count + 1
        ctx:execute_trigger(trig)
    end
    common.TriggerExecuteWait = function(_, trig)
        common.TriggerExecute(_, trig)
    end
    common.TriggerSyncStart = function() end
    common.TriggerSyncReady = function() end
    common.GetTriggerEvalCount = function(_, trig)
        return H.state(ctx, trig, 'trigger', 'GetTriggerEvalCount').eval_count
    end
    common.GetTriggerExecCount = function(_, trig)
        return H.state(ctx, trig, 'trigger', 'GetTriggerExecCount').exec_count
    end

    -------------------------------------------------------------------
    -- 事件登记
    -------------------------------------------------------------------
    common.TriggerRegisterUnitEvent = function(_, trig, unit, event)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterUnitEvent')
        H.state(ctx, unit, 'unit', 'TriggerRegisterUnitEvent')
        return ctx:register_event(trig, 'unitevent',
            H.integer(event, 'TriggerRegisterUnitEvent'), { unit = unit })
    end
    common.TriggerRegisterPlayerUnitEvent = function(_, trig, player, event, filter)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterPlayerUnitEvent')
        H.handle(ctx, player, 'player', 'TriggerRegisterPlayerUnitEvent')
        return ctx:register_event(trig, 'playerunitevent',
            H.integer(event, 'TriggerRegisterPlayerUnitEvent'),
            { player = player, filter = boolexpr_state(ctx, filter, 'TriggerRegisterPlayerUnitEvent') })
    end
    common.TriggerRegisterPlayerEvent = function(_, trig, player, event)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterPlayerEvent')
        H.handle(ctx, player, 'player', 'TriggerRegisterPlayerEvent')
        return ctx:register_event(trig, 'playerevent',
            H.integer(event, 'TriggerRegisterPlayerEvent'), { player = player })
    end
    common.TriggerRegisterGameEvent = function(_, trig, event)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterGameEvent')
        return ctx:register_event(trig, 'gameevent',
            H.integer(event, 'TriggerRegisterGameEvent'), {})
    end
    common.TriggerRegisterDeathEvent = function(_, trig, widget)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterDeathEvent')
        H.any_handle(ctx, widget, 'TriggerRegisterDeathEvent')
        return ctx:register_event(trig, 'widgetevent', 'death', { unit = widget })
    end
    common.TriggerRegisterEnterRegion = function(_, trig, region, filter)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterEnterRegion')
        H.handle(ctx, region, 'region', 'TriggerRegisterEnterRegion')
        return ctx:register_event(trig, 'enterregion', 'enter',
            { region = region, filter = boolexpr_state(ctx, filter, 'TriggerRegisterEnterRegion') })
    end
    common.TriggerRegisterLeaveRegion = function(_, trig, region, filter)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterLeaveRegion')
        H.handle(ctx, region, 'region', 'TriggerRegisterLeaveRegion')
        return ctx:register_event(trig, 'leaveregion', 'leave',
            { region = region, filter = boolexpr_state(ctx, filter, 'TriggerRegisterLeaveRegion') })
    end
    common.TriggerRegisterPlayerChatEvent = function(_, trig, player, chat, exact)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterPlayerChatEvent')
        H.handle(ctx, player, 'player', 'TriggerRegisterPlayerChatEvent')
        local reg = ctx:register_event(trig, 'playerevent', EVENT_PLAYER_CHAT, { player = player })
        reg.chat = H.string(chat, 'TriggerRegisterPlayerChatEvent')
        reg.exact = H.boolean(exact, 'TriggerRegisterPlayerChatEvent')
        return reg
    end
    common.TriggerRegisterPlayerAllianceChange = function(_, trig, player, alliance)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterPlayerAllianceChange')
        H.handle(ctx, player, 'player', 'TriggerRegisterPlayerAllianceChange')
        return ctx:register_event(trig, 'playerevent',
            H.integer(1, 'TriggerRegisterPlayerAllianceChange'), { player = player })
    end
    common.TriggerRegisterUnitStateEvent = function(_, trig, unit, state, op, limit)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterUnitStateEvent')
        H.state(ctx, unit, 'unit', 'TriggerRegisterUnitStateEvent')
        local reg = ctx:register_event(trig, 'unitstateevent',
            H.integer(state, 'TriggerRegisterUnitStateEvent'), { unit = unit })
        reg.op = H.integer(op, 'TriggerRegisterUnitStateEvent')
        reg.limit = H.real(limit, 'TriggerRegisterUnitStateEvent')
        return reg
    end
    common.TriggerRegisterTimerEvent = function(_, trig, period, periodic)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterTimerEvent')
        period = H.real(period, 'TriggerRegisterTimerEvent')
        local is_periodic = H.boolean(periodic, 'TriggerRegisterTimerEvent')
        local registration = ctx:register_event(trig, 'timer', 'timer', {})
        local function tick()
            if not registration.active then return end
            local rec = ctx.handle:rec_of(trig)
            if not rec or rec.destroyed then return end
            ctx.sched:delay(period, function()
                if not registration.active then return end
                local r = ctx.handle:rec_of(trig)
                if not r or r.destroyed then return end
                local ev = { trigger = trig, id = 0, origin = 'TriggerRegisterTimerEvent' }
                if ctx:run_conditions(r.state, ev) then
                    ctx:start_trigger_actions(trig, ev)
                end
                if is_periodic then tick() end
            end, 'TriggerRegisterTimerEvent')
        end
        tick()
        return registration
    end
    common.TriggerRegisterTimerExpireEvent = function(_, trig, timer)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterTimerExpireEvent')
        H.handle(ctx, timer, 'timer', 'TriggerRegisterTimerExpireEvent')
        return ctx:register_event(trig, 'timerexpire', ctx.handle:id_of(timer), {})
    end

    -------------------------------------------------------------------
    -- 事件响应取值
    -------------------------------------------------------------------
    local function ev()
        return ctx.current_event or {}
    end
    local function evdata()
        local e = ctx.current_event
        return (e and e.data) or {}
    end
    common.GetTriggeringTrigger = function() return ev().trigger end
    common.GetTriggerEventId = function() return ev().id or 0 end
    common.GetTriggerUnit = function() return ev().unit end
    common.GetTriggerPlayer = function() return ev().player end
    common.GetTriggerWidget = function() return ev().widget end
    common.GetTriggeringRegion = function() return evdata().region end
    common.GetEnteringUnit = function() return ev().unit end
    common.GetLeavingUnit = function() return ev().unit end
    common.GetExpiredTimer = function()
        local e = ctx.current_event
        if not e then return nil end
        if e.data and e.data.timer then return e.data.timer end
        return e.timer
    end
    common.GetEventDamage = function() return evdata().damage or 0.0 end
    common.GetEventDamageSource = function() return evdata().source end
    common.GetEventTargetUnit = function() return evdata().target end
    common.GetEventPlayerChatString = function() return evdata().chat or '' end
    common.GetEventPlayerChatStringMatched = function() return evdata().matched or '' end
    common.GetEventGameState = function() return evdata().game_state or 0 end
    common.GetEventUnitState = function() return evdata().unit_state or 0 end
    common.GetEventDetectingPlayer = function() return ev().player end
    common.GetIssuedOrderId = function() return evdata().order_id or 0 end
    common.GetOrderPointX = function() return evdata().x or 0.0 end
    common.GetOrderPointY = function() return evdata().y or 0.0 end
    common.GetOrderTarget = function() return evdata().target_widget end
    common.GetOrderTargetUnit = function() return evdata().target end
    common.GetOrderTargetDestructable = function() return evdata().target end
    common.GetOrderTargetItem = function() return evdata().target end
    common.GetSpellAbility = function() return evdata().ability end
    common.GetSpellAbilityUnit = function() return evdata().source end
    common.GetSpellTargetUnit = function() return evdata().target end
    common.GetSpellTargetX = function() return evdata().x or 0.0 end
    common.GetSpellTargetY = function() return evdata().y or 0.0 end
    common.GetSpellTargetDestructable = function() return evdata().target end
    common.GetSpellTargetItem = function() return evdata().target end
    common.GetTriggeringTrackable = function() return evdata().trackable end
    common.GetTriggeringClickedTrackable = function() return evdata().trackable end
    common.GetClickedButton = function() return evdata().button end
    common.GetClickedDialog = function() return evdata().dialog end

    -------------------------------------------------------------------
    -- boolexpr
    -------------------------------------------------------------------
    common.Condition = function(_, fn)
        local code = H.code(ctx, fn, 'Condition')
        return ctx.handle:create('conditionfunc', { fn = code, kind = 'condition' })
    end
    common.Filter = function(_, fn)
        local code = H.code(ctx, fn, 'Filter')
        return ctx.handle:create('filterfunc', { fn = code, kind = 'filter' })
    end
    common.DestroyBoolExpr = function(_, expr)
        if expr == nil then return end
        if type(expr) == 'function' then return end
        local rec = ctx.handle:rec_of(expr)
        if not rec then return end
        if rec.destroyed then return end
        if rec.state then rec.state.fn = nil end
        ctx.handle:destroy(expr, 'DestroyBoolExpr')
    end
    common.DestroyCondition = common.DestroyBoolExpr
    common.DestroyFilter = common.DestroyBoolExpr

    -- 等待：只能在回调线程里使用（由调度器协程实现）
    common.TriggerSleepAction = function(_, seconds)
        ctx.sched:wait(H.real(seconds, 'TriggerSleepAction'))
    end
    common.TriggerWaitForSound = function(_, sound, timeout)
        ctx.sched:wait(H.real(timeout, 'TriggerWaitForSound'))
    end
    common.TriggerWaitForSound = common.TriggerWaitForSound
    common.TriggerSyncReady = function() end

    -------------------------------------------------------------------
    -- 计时器
    -------------------------------------------------------------------
    common.CreateTimer = function()
        return ctx.handle:create('timer', {
            timeout = 0.0,
            periodic = false,
            running = false,
            paused = false,
            callback = nil,
            generation = 0,
        })
    end
    common.DestroyTimer = function(_, timer)
        local state = H.state(ctx, timer, 'timer', 'DestroyTimer')
        state.running = false
        state.paused = false
        state.generation = (state.generation or 0) + 1
        state.callback = nil
        ctx.handle:destroy(timer, 'DestroyTimer')
    end
    common.TimerStart = function(_, timer, timeout, periodic, handler)
        local state = H.state(ctx, timer, 'timer', 'TimerStart')
        state.timeout = math.max(0.0, H.real(timeout, 'TimerStart'))
        state.periodic = H.boolean(periodic, 'TimerStart')
        state.callback = H.opt_code(ctx, handler, 'TimerStart')
        state.paused = false
        state.started_at = ctx.sched.now
        state.next_expire = ctx.sched.now + state.timeout
        state.running = true
        state.generation = (state.generation or 0) + 1
        schedule_timer_expiry(ctx, timer, state)
    end
    common.TimerGetRemaining = function(_, timer)
        local state = H.state(ctx, timer, 'timer', 'TimerGetRemaining')
        if state.paused then return state.remaining or 0.0 end
        if not state.running then return 0.0 end
        return math.max(0.0, (state.next_expire or 0) - ctx.sched.now)
    end
    common.TimerGetElapsed = function(_, timer)
        local state = H.state(ctx, timer, 'timer', 'TimerGetElapsed')
        if not state.running or state.paused then return 0.0 end
        return math.max(0.0, ctx.sched.now - (state.started_at or ctx.sched.now))
    end
    common.TimerGetTimeout = function(_, timer)
        return H.state(ctx, timer, 'timer', 'TimerGetTimeout').timeout or 0.0
    end
    common.PauseTimer = function(_, timer)
        local state = H.state(ctx, timer, 'timer', 'PauseTimer')
        if not state.running then return end
        state.paused = true
        state.remaining = math.max(0.0, (state.next_expire or 0) - ctx.sched.now)
        state.running = false
        state.generation = (state.generation or 0) + 1
    end
    common.ResumeTimer = function(_, timer)
        local state = H.state(ctx, timer, 'timer', 'ResumeTimer')
        if not state.paused then return end
        state.paused = false
        state.running = true
        state.started_at = ctx.sched.now
        state.next_expire = ctx.sched.now + (state.remaining or state.timeout or 0)
        state.generation = (state.generation or 0) + 1
        schedule_timer_expiry(ctx, timer, state)
    end

    api:impls_table('jass.common', common)
    return common
end

return R
