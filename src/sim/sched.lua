-- sim/sched.lua — 虚拟时钟与调度器
--
-- 魔兽里的触发器动作、计时器回调都是独立“线程”：动作里可以 TriggerSleepAction 等待。
-- 本地虚拟机用 coroutine 实现线程，用最小堆保存事件：
--   * 计时器到期、线程等待唤醒、事件派发都作为事件进入队列；
--   * advance(n) 按虚拟时间推进，逐个执行事件；
--   * 同一时刻的事件按入队顺序执行（先注册的触发器先响应）。
local Sched   = {}
Sched.__index = Sched

-----------------------------------------------------------------------------
-- 最小堆（按 time, seq 排序）
-----------------------------------------------------------------------------
local function heap_less(a, b)
    if a.time ~= b.time then return a.time < b.time end
    return a.seq < b.seq
end

local function heap_push(self, ev)
    local heap = self.heap
    local n = #heap + 1
    heap[n] = ev
    local i = n
    while i > 1 do
        local parent = i // 2
        if heap_less(heap[i], heap[parent]) then
            heap[i], heap[parent] = heap[parent], heap[i]
            i = parent
        else
            break
        end
    end
end

local function heap_pop(self)
    local heap = self.heap
    local n = #heap
    if n == 0 then return nil end
    local top = heap[1]
    heap[1] = heap[n]
    heap[n] = nil
    n = n - 1
    local i = 1
    while true do
        local left, right = i * 2, i * 2 + 1
        local smallest = i
        if left <= n and heap_less(heap[left], heap[smallest]) then smallest = left end
        if right <= n and heap_less(heap[right], heap[smallest]) then smallest = right end
        if smallest == i then break end
        heap[i], heap[smallest] = heap[smallest], heap[i]
        i = smallest
    end
    return top
end

-----------------------------------------------------------------------------
function Sched.new(ctx)
    return setmetatable({
        ctx = ctx,
        now = 0.0,
        heap = {},
        seq = 0,
        processed = 0,
        threads = 0,
        waits = 0,
        current_co = nil,
        thread_ctx = setmetatable({}, { __mode = 'k' }), -- co -> {origin=, event=}
        abort_reason = nil,
        advance_clock = nil,
        limits_checked = 0,
    }, Sched)
end

function Sched:push(time, fn, kind, origin, data)
    if time < self.now then time = self.now end
    self.seq = self.seq + 1
    heap_push(self, {
        time = time,
        seq = self.seq,
        fn = fn,
        kind = kind or 'event',
        origin = origin,
        data = data,
    })
end

function Sched:at(time, fn, origin)
    self:push(time, fn, 'event', origin)
end

function Sched:delay(seconds, fn, origin)
    self:push(self.now + math.max(0, tonumber(seconds) or 0), fn, 'event', origin)
end

function Sched:peek()
    return self.heap[1]
end

function Sched:pop()
    return heap_pop(self)
end

function Sched:pending()
    return #self.heap
end

-----------------------------------------------------------------------------
-- 线程（协程）执行
-----------------------------------------------------------------------------
--- 启动一个回调线程（排队到当前时刻，等当前事件结束再执行）
---@param fn function
---@param origin string    人类可读的来源（计时器/触发器/事件）
---@param event table?     事件上下文（GetTriggerUnit 等从这里取）
function Sched:spawn(fn, origin, event, ...)
    self.threads = self.threads + 1
    local args = table.pack(...)
    local co = coroutine.create(function()
        return fn(table.unpack(args, 1, args.n))
    end)
    local info = { origin = origin, event = event }
    self.thread_ctx[co] = info
    self:push(self.now, function()
        self:run_thread(co, info)
    end, 'thread', origin)
    return co
end

--- 立即启动回调线程（执行到第一次等待或结束），模拟魔兽“事件触发时同步执行动作”
function Sched:spawn_now(fn, origin, event, ...)
    self.threads = self.threads + 1
    local args = table.pack(...)
    local co = coroutine.create(function()
        return fn(table.unpack(args, 1, args.n))
    end)
    local info = { origin = origin, event = event }
    self.thread_ctx[co] = info
    local saved_co, saved_info = self.current_co, self.current_info
    self:run_thread(co, info)
    self.current_co, self.current_info = saved_co, saved_info
    return co
end

--- 运行/恢复一个线程到下一次 yield 或结束
function Sched:run_thread(co, info)
    local ctx = self.ctx
    self.current_co = co
    self.current_info = info
    ctx:enter_callback(info)
    local ok, err = coroutine.resume(co)
    ctx:leave_callback()
    self.current_co = nil
    self.current_info = nil
    if not ok then
        self.thread_ctx[co] = nil
        ctx.errors:capture_thread(co, err, info.origin)
    elseif coroutine.status(co) ~= 'suspended' then
        self.thread_ctx[co] = nil
    end
end

--- 当前线程等待指定虚拟秒数；只能在回调线程里调用
function Sched:wait(seconds)
    local ctx = self.ctx
    if not self.current_co then
        error('TriggerSleepAction/PolledWait 只能在触发器动作、计时器回调等线程里使用', 3)
    end
    seconds = tonumber(seconds) or 0
    if seconds < 0 then seconds = 0 end
    local co = self.current_co
    local info = self.current_info
    self.waits = self.waits + 1
    self:push(self.now + seconds, function()
        self:run_thread(co, info)
    end, 'resume', info.origin)
    coroutine.yield()
end

-----------------------------------------------------------------------------
-- 事件派发 / 时间推进
-----------------------------------------------------------------------------
function Sched:dispatch(ev)
    local ctx = self.ctx
    local ok, err = xpcall(ev.fn, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    if not ok then
        ctx.errors:capture('runtime', err, {
            origin = ev.origin or ('调度事件 ' .. tostring(ev.kind)),
        })
    end
end

function Sched:check_limits()
    local ctx = self.ctx
    local cfg = ctx.cfg
    self.limits_checked = self.limits_checked + 1
    if self.limits_checked % 8 ~= 0 then return end
    if cfg.cpu_limit and cfg.cpu_limit > 0 and self.advance_clock then
        if os.clock() - self.advance_clock > cfg.cpu_limit then
            ctx:abort_runaway(string.format(
                '模拟在 %.1f 秒 CPU 时间内没有结束（虚拟时间 %.2fs，已处理事件 %d 个）',
                os.clock() - self.advance_clock, self.now, self.processed))
            return
        end
    end
    if cfg.event_limit and cfg.event_limit > 0 and self.processed > cfg.event_limit then
        ctx:abort_runaway(string.format('模拟事件数超过上限 %d（虚拟时间 %.2fs）', cfg.event_limit, self.now))
    end
end

--- 推进虚拟时间
---@param seconds number
---@return integer processed 本次处理的事件数
function Sched:advance(seconds)
    local ctx = self.ctx
    seconds = tonumber(seconds) or 0
    if seconds < 0 then seconds = 0 end
    local target = self.now + seconds
    local processed = 0
    self.advance_clock = os.clock()

    while true do
        if ctx.aborted then break end
        local ev = self:peek()
        if not ev or ev.time > target + 1e-9 then break end
        self:pop()
        if ev.time > self.now then
            self.now = ev.time
            ctx:on_time_changed(self.now)
        end
        self:dispatch(ev)
        processed = processed + 1
        self.processed = self.processed + 1
        if self.processed % 1024 == 0 then
            self:check_limits()
        end
        -- 全局变量事件（TriggerRegisterVariableEvent）轮询：每条事件派发后检查一次，
        -- 让“在计时器/触发器回调里修改全局变量”能在同一虚拟时刻被后续事件看到。
        if not ctx.aborted and ctx.check_variable_events then
            ctx:check_variable_events()
        end
    end

    if self.now < target then
        self.now = target
        ctx:on_time_changed(self.now)
    end
    -- 推进结束再检查一次（覆盖脚本顶层赋值后直接 tick 的场景，以及时间推进/连锁赋值）。
    -- 最多 16 轮，防止变量事件动作反复修改同一变量造成自激死循环。
    if not ctx.aborted and ctx.check_variable_events then
        local rounds = 0
        while ctx:check_variable_events() > 0 and rounds < 16 do
            rounds = rounds + 1
        end
    end
    self.advance_clock = nil
    return processed
end

return Sched
