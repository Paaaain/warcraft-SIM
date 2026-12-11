-- sim/src/sim/events.lua — 触发器 / 事件分发 / 事件响应栈
local U = require 'sim.util'

local E = {}

local COMPARE_KEYS = {
    unit      = true,
    playerid  = true,
    eventid   = true,
    region    = true,
    timer     = true,
    dialog    = true,
    button    = true,
    widget    = true,
    trackable = true,
    alliance  = true,
    state     = true,
    player    = true,
    token     = true,
}

function E.install(ctx)
    local C = ctx.consts['jass.common'] or {}
    ctx.triggers = ctx.triggers or {}
    ctx.triggerData = {}

    -- limitop（常量是整数句柄）-> 比较运算
    local OP = {
        [C.LESS_THAN] = '<',
        [C.LESS_THAN_OR_EQUAL] = '<=',
        [C.EQUAL] = '==',
        [C.GREATER_THAN_OR_EQUAL] = '>=',
        [C.GREATER_THAN] = '>',
        [C.NOT_EQUAL] = '!=',
    }
    local function opString(op)
        if type(op) == 'string' then return op end
        return OP[op] or '=='
    end

    -- ---------------------------------------------------------------
    -- 响应栈（按协程隔离，支持触发器嵌套）
    -- ---------------------------------------------------------------
    function ctx:coKey()
        return coroutine.running() or 'main'
    end

    function ctx:pushResponse(frame)
        local key = self:coKey()
        local stack = self.responses[key]
        if not stack then
            stack = {}
            self.responses[key] = stack
        end
        stack[#stack + 1] = frame
    end

    function ctx:popResponse()
        local key = self:coKey()
        local stack = self.responses[key]
        if stack then
            stack[#stack] = nil
            if #stack == 0 then self.responses[key] = nil end
        end
    end

    function ctx:response()
        local key = self:coKey()
        local stack = self.responses[key]
        return stack and stack[#stack] or nil
    end

    -- ---------------------------------------------------------------
    -- 触发器
    -- ---------------------------------------------------------------
    function ctx:createTrigger()
        local h = self.handle:new('trigger', 'CreateTrigger')
        local data = {
            handle = h,
            events = {},
            conditions = {},
            actions = {},
            enabled = true,
            exec_count = 0,
            eval_count = 0,
        }
        self.triggers[#self.triggers + 1] = data
        self.triggerData[self.handle:id(h)] = data
        return h
    end

    function ctx:trigger(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.triggerData[rec.id]
    end

    function ctx:destroyTrigger(h)
        local data = self:trigger(h)
        if not data then return false end
        for _, desc in ipairs(data.events) do
            local rec = desc.event and self.handle:rec(desc.event)
            if rec then
                if self.eventData then self.eventData[rec.id] = nil end
                self.handle:destroy(desc.event, { reason = 'DestroyTrigger' })
            end
        end
        data.events = {}
        for _, c in ipairs(data.conditions) do
            if self.handle:rec(c.handle) then
                self.handle:destroy(c.handle, { reason = 'DestroyBoolExpr' })
            end
        end
        for _, a in ipairs(data.actions) do
            if self.handle:rec(a.handle) then
                self.handle:destroy(a.handle, { reason = 'DestroyTrigger' })
            end
        end
        for i = #self.triggers, 1, -1 do
            if self.triggers[i] == data then table.remove(self.triggers, i) end
        end
        self.triggerData[self.handle:id(h)] = nil
        return self.handle:destroy(h, { reason = 'DestroyTrigger' })
    end

    -- boolexpr / conditionfunc / filterfunc
    function ctx:booleanExpr(fn, typeName, ctor)
        local h = self.handle:new(typeName or 'boolexpr', ctor or 'Condition')
        self.boolData = self.boolData or {}
        self.boolData[self.handle:id(h)] = { fn = fn }
        return h
    end

    function ctx:boolFn(h)
        self.boolData = self.boolData or {}
        local rec = self.handle:rec(h)
        if not rec then return nil end
        local data = self.boolData[rec.id]
        return data and data.fn
    end

    function ctx:addCondition(triggerHandle, boolHandle)
        local t = self:trigger(triggerHandle)
        if not t then return nil end
        local fn = self:boolFn(boolHandle)
        local entry = { handle = boolHandle, fn = fn }
        t.conditions[#t.conditions + 1] = entry
        return boolHandle
    end

    function ctx:removeCondition(triggerHandle, boolHandle)
        local t = self:trigger(triggerHandle)
        if not t then return end
        for i = #t.conditions, 1, -1 do
            if t.conditions[i].handle == boolHandle then
                table.remove(t.conditions, i)
            end
        end
        self.handle:destroy(boolHandle, { reason = 'TriggerRemoveCondition' })
    end

    function ctx:addAction(triggerHandle, fn, codeHandle)
        local t = self:trigger(triggerHandle)
        if not t then return nil end
        local h = codeHandle or self.handle:new('triggeraction', 'TriggerAddAction')
        local entry = { handle = h, fn = fn }
        t.actions[#t.actions + 1] = entry
        return h
    end

    function ctx:removeAction(triggerHandle, actionHandle)
        local t = self:trigger(triggerHandle)
        if not t then return end
        for i = #t.actions, 1, -1 do
            if t.actions[i].handle == actionHandle then
                table.remove(t.actions, i)
            end
        end
        self.handle:destroy(actionHandle, { reason = 'TriggerRemoveAction' })
    end

    -- ---------------------------------------------------------------
    -- 事件句柄（TriggerRegister* 的返回值）
    -- ---------------------------------------------------------------
    function ctx:newEvent(triggerHandle, desc)
        local h = self.handle:new('event', 'TriggerRegisterEvent')
        self.eventData = self.eventData or {}
        self.eventData[self.handle:id(h)] = { trigger = triggerHandle, desc = desc }
        desc.event = h
        return h
    end

    function ctx:removeEvent(triggerHandle, eventHandle)
        local rec = self.handle:rec(eventHandle)
        if not rec then return false end
        local t = self:trigger(triggerHandle)
        if t then
            for i = #t.events, 1, -1 do
                if t.events[i].event == eventHandle then table.remove(t.events, i) end
            end
        end
        if self.eventData then self.eventData[rec.id] = nil end
        return self.handle:destroy(eventHandle, { reason = 'TriggerRemoveEvent' })
    end

    -- ---------------------------------------------------------------
    -- 分发
    -- ---------------------------------------------------------------
    function ctx:eventMatches(desc, kind, payload)
        if desc.kind ~= kind then return false end
        if kind == 'chat' then
            if desc.playerid ~= nil and payload.playerid ~= nil and desc.playerid ~= payload.playerid then
                return false
            end
            local text = payload.text or ''
            if desc.exact then return text == (desc.text or '') end
            return text:sub(1, #(desc.text or '')) == (desc.text or '')
        end
        if kind == 'variable' then
            return desc.name == payload.name
        end
        for k, v in pairs(desc) do
            if COMPARE_KEYS[k] and payload[k] ~= nil and payload[k] ~= v then
                return false
            end
        end
        if desc.limit ~= nil then
            if not U.compare(opString(desc.op), payload.value or 0, desc.limit) then
                return false
            end
        end
        return true
    end

    function ctx:fireTrigger(t, payload)
        local self_ = self
        self.sched:spawn(function()
            self_:pushResponse(payload)
            local ok, err = pcall(function()
                local pass = true
                for _, cond in ipairs(t.conditions) do
                    t.eval_count = t.eval_count + 1
                    if cond.fn then
                        local r = cond.fn()
                        if r == false then
                            pass = false
                            break
                        end
                    end
                end
                if pass then
                    t.exec_count = t.exec_count + 1
                    for _, act in ipairs(t.actions) do
                        if act.fn then act.fn() end
                    end
                end
            end)
            self_:popResponse()
            if not ok then
                self.errors[#self.errors + 1] = {
                    message = ('触发器执行出错 %.2fs: %s'):format(self.sched.now, tostring(err)),
                    at = self.sched.now,
                }
            end
        end)
    end

    -- 发出事件；返回是否有触发器被触发
    function ctx:emit(kind, payload)
        payload = payload or {}
        payload.kind = kind
        if payload.playerid == nil and payload.unit ~= nil then
            payload.playerid = self:unitOwnerId(payload.unit)
        end
        local fired = false
        local snapshot = {}
        for i = 1, #self.triggers do snapshot[i] = self.triggers[i] end
        if kind ~= 'variable' then
            for _, t in ipairs(snapshot) do
                if t.enabled then
                    for _, desc in ipairs(t.events) do
                        if self:eventMatches(desc, kind, payload) then
                            payload.trigger = t.handle
                            payload.eventDesc = desc
                            payload.event = desc.event
                            self:fireTrigger(t, payload)
                            fired = true
                            break
                        end
                    end
                end
            end
        end
        -- 变量事件
        if kind == 'variable' then
            for _, t in ipairs(snapshot) do
                if t.enabled then
                    for _, desc in ipairs(t.events) do
                        if desc.kind == 'variable' and desc.name == payload.name then
                            local op = opString(desc.op)
                            if U.compare(op, payload.value, desc.limit) then
                                payload.trigger = t.handle
                                payload.event = desc.event
                                self:fireTrigger(t, payload)
                                fired = true
                            end
                        end
                    end
                end
            end
        end
        return fired
    end

    function ctx:emitGameEvent(eventid, extra)
        local payload = { eventid = eventid }
        for k, v in pairs(extra or {}) do payload[k] = v end
        self:emit('gameevent', payload)
    end

    -- TriggerEvaluate: 只跑条件
    function ctx:triggerEvaluate(triggerHandle)
        local t = self:trigger(triggerHandle)
        if not t then return false end
        for _, cond in ipairs(t.conditions) do
            t.eval_count = t.eval_count + 1
            if cond.fn then
                local ok, r = pcall(cond.fn)
                if not ok or r == false then return false end
            end
        end
        return true
    end

    function ctx:triggerExecute(triggerHandle)
        local t = self:trigger(triggerHandle)
        if not t then return end
        local self_ = self
        self.sched:spawn(function()
            self_:pushResponse { trigger = triggerHandle }
            t.exec_count = t.exec_count + 1
            for _, act in ipairs(t.actions) do
                if act.fn then act.fn() end
            end
            self_:popResponse()
        end)
    end
end

return E
