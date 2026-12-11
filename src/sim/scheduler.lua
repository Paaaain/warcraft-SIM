-- sim/src/sim/scheduler.lua — 虚拟时钟 / 定时调度 / 协程
--
-- 地图脚本里的 `TriggerSleepAction` 会阻塞当前“线程”，这里用协程实现：
-- 触发器动作、定时器回调都在协程里跑，sleep 让出，到点由虚拟时钟唤醒。
local S = {}
S.__index = S

local EPS = 1e-9

local function push(heap, item)
    local n = #heap + 1
    heap[n] = item
    while n > 1 do
        local parent = n // 2
        local p, c = heap[parent], heap[n]
        if p.at < c.at - EPS or (math.abs(p.at - c.at) <= EPS and p.seq <= c.seq) then break end
        heap[parent], heap[n] = c, p
        n = parent
    end
end

local function pop(heap)
    local n = #heap
    if n == 0 then return nil end
    local top = heap[1]
    heap[1] = heap[n]
    heap[n] = nil
    n = n - 1
    local i = 1
    while true do
        local l, r = i * 2, i * 2 + 1
        local best = i
        if l <= n then
            local a, b = heap[l], heap[best]
            if a.at < b.at - EPS or (math.abs(a.at - b.at) <= EPS and a.seq < b.seq) then best = l end
        end
        if r <= n then
            local a, b = heap[r], heap[best]
            if a.at < b.at - EPS or (math.abs(a.at - b.at) <= EPS and a.seq < b.seq) then best = r end
        end
        if best == i then break end
        heap[i], heap[best] = heap[best], heap[i]
        i = best
    end
    return top
end

function S.new(opts)
    opts = opts or {}
    local self = setmetatable({}, S)
    self.now = opts.now or 0.0
    self.seq = 0
    self.heap = {}
    self.running = nil -- 当前协程
    self.errors = {}
    self.onError = opts.on_error
    self.maxSteps = opts.max_steps or 2e6
    self.steps = 0
    self.finished = false
    return self
end

function S:schedule(at, fn, tag)
    self.seq = self.seq + 1
    push(self.heap, { at = at, seq = self.seq, fn = fn, tag = tag })
end

function S:pending()
    return #self.heap
end

function S:spawn(fn, ...)
    local co = coroutine.create(fn)
    self.running = co
    local ok, err = coroutine.resume(co, ...)
    self.running = nil
    if not ok then
        self:reportError(err)
    end
    return co
end

function S:__resume(co, ...)
    local prev = self.running
    self.running = co
    local ok, err = coroutine.resume(co, ...)
    self.running = prev
    if not ok then self:reportError(err) end
    return ok
end

function S:reportError(err)
    local trace
    local co = self.running
    if coroutine.isyieldable and coroutine.isyieldable() then
        trace = debug.traceback(tostring(err), 2)
    else
        trace = debug.traceback(tostring(err), 2)
    end
    self.errors[#self.errors + 1] = { message = tostring(err), trace = trace, at = self.now }
    if self.onError then self.onError(err, trace) end
end

-- 协程内调用：让出到指定虚拟时间
function S:sleep(seconds)
    if not coroutine.isyieldable() then
        -- 主线程里调用：直接推进时间
        self:advance(math.max(0, seconds or 0))
        return
    end
    local co = coroutine.running()
    local at = self.now + math.max(0, seconds or 0)
    self:schedule(at, function()
        self:__resume(co)
    end, 'sleep')
    coroutine.yield()
end

function S:yield()
    coroutine.yield()
end

function S:step()
    local item = pop(self.heap)
    if not item then return false end
    if item.at > self.now then self.now = item.at end
    self.steps = self.steps + 1
    if self.steps > self.maxSteps then
        error('调度步数超过上限（可能是 0 间隔定时器）', 0)
    end
    item.fn()
    return true
end

function S:advance(seconds)
    local target = self.now + math.max(0, seconds or 0)
    while true do
        local nxt = self.heap[1]
        if not nxt or nxt.at > target + EPS then break end
        self:step()
    end
    if self.now < target then self.now = target end
end

-- 推进到没有待处理事件或达到上限
function S:drain(limit)
    limit = limit or self.now + 3600
    while self.heap[1] and self.heap[1].at <= limit + EPS do
        self:step()
    end
    if self.now < limit then self.now = limit end
end

return S
