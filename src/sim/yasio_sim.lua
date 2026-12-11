-- sim/src/sim/yasio_sim.lua — yasio 的进程内回环实现
--
-- 说明：没有真实 socket。io_service 写入的数据会在下一次 dispatch 时作为
-- 收到的数据包回环给同一个服务（或已注册的 peer），足以驱动地图脚本的
-- 封包/解包逻辑与协议测试。
local Y                    = {}

local YEK_ON_OPEN          = 1
local YEK_ON_CLOSE         = 2
local YEK_ON_PACKET        = 3
local YEK_CONNECT_RESPONSE = 4
local YEK_CONNECT_FAILURE  = 5

local function f16(v)
    -- IEEE 754 half：仅用于协议兼容，精度有限
    if v == 0 then return 0.0 end
    local sign = 0
    if v < 0 then
        sign = 0x8000; v = -v
    end
    local e = math.floor(math.log(v, 2))
    local m = v / (2 ^ e) - 1
    local exp = e + 15
    if exp <= 0 then return 0.0 end
    if exp >= 31 then return sign + 0x7BFF end
    return sign + exp * 1024 + math.floor(m * 1024 + 0.5)
end

local function toFloat16(h)
    local sign = (h & 0x8000) ~= 0 and -1 or 1
    local exp = (h >> 10) & 0x1F
    local m = h & 0x3FF
    if exp == 0 then return sign * m / 1024 * 2 ^ -14 end
    if exp == 31 then return sign * math.huge end
    return sign * (1 + m / 1024) * 2 ^ (exp - 15)
end

-- ---------------------------------------------------------------------------
-- 流
-- ---------------------------------------------------------------------------
local function makeStream(isReader)
    local S = {}
    S.__index = S

    function S.new(data)
        -- obstream.new(capacity) / ibstream.new(data)
        local buf = type(data) == 'string' and data or ''
        return setmetatable({ buf = buf, pos = 0 }, S)
    end

    S.__call = function(self, data) return S.new(data) end

    function S:length() return #self.buf end

    function S:to_string() return self.buf end

    function S:save() return self.buf end

    function S:seek(pos)
        self.pos = pos or 0
        return true
    end

    function S:load(data)
        self.buf = data or ''
        self.pos = 0
    end

    function S:write_bytes(s) self.buf = self.buf .. tostring(s or '') end

    function S:read_bytes(n, all)
        if all then
            local out = self.buf:sub(self.pos + 1)
            self.pos = #self.buf
            return out
        end
        n = n or 0
        local out = self.buf:sub(self.pos + 1, self.pos + n)
        self.pos = self.pos + n
        return out
    end

    function S:write_bool(v) self.buf = self.buf .. (v and '\1' or '\0') end

    function S:read_bool()
        local b = self.buf:byte(self.pos + 1) or 0
        self.pos = self.pos + 1
        return b ~= 0
    end

    local function writeRaw(self, fmt, v)
        self.buf = self.buf .. string.pack(fmt, v)
    end
    local function readRaw(self, fmt, size)
        local ok, v = pcall(string.unpack, fmt, self.buf, self.pos + 1)
        self.pos = self.pos + size
        if not ok then return 0 end
        return v
    end

    function S:write_u8(v) writeRaw(self, '<I1', v or 0) end

    function S:read_u8() return readRaw(self, '<I1', 1) end

    function S:write_i8(v) writeRaw(self, '<i1', v or 0) end

    function S:read_i8() return readRaw(self, '<i1', 1) end

    function S:write_u16(v) writeRaw(self, '<I2', v or 0) end

    function S:read_u16() return readRaw(self, '<I2', 2) end

    function S:write_i16(v) writeRaw(self, '<i2', v or 0) end

    function S:read_i16() return readRaw(self, '<i2', 2) end

    function S:write_u32(v) writeRaw(self, '<I4', v or 0) end

    function S:read_u32() return readRaw(self, '<I4', 4) end

    function S:write_i32(v) writeRaw(self, '<i4', v or 0) end

    function S:read_i32() return readRaw(self, '<i4', 4) end

    function S:write_u64(v) writeRaw(self, '<I8', v or 0) end

    function S:read_u64() return readRaw(self, '<I8', 8) end

    function S:write_i64(v) writeRaw(self, '<i8', v or 0) end

    function S:read_i64() return readRaw(self, '<i8', 8) end

    function S:write_f(v) writeRaw(self, '<f', v or 0) end

    function S:read_f() return readRaw(self, '<f', 4) end

    function S:write_lf(v) writeRaw(self, '<d', v or 0) end

    function S:read_lf() return readRaw(self, '<d', 8) end

    function S:write_f16(v) writeRaw(self, '<I2', f16(v or 0)) end

    function S:read_f16() return toFloat16(readRaw(self, '<I2', 2)) end

    -- 变长整数（LEB128 / zigzag）
    function S:write_uvarint(v)
        v = math.tointeger(v) or 0
        repeat
            local byte = v & 0x7F
            v = v >> 7
            if v ~= 0 then byte = byte | 0x80 end
            self.buf = self.buf .. string.char(byte)
        until v == 0
    end

    function S:read_uvarint()
        local result, shift = 0, 0
        while true do
            local byte = self.buf:byte(self.pos + 1)
            self.pos = self.pos + 1
            if not byte then return result end
            result = result | ((byte & 0x7F) << shift)
            if (byte & 0x80) == 0 then break end
            shift = shift + 7
        end
        return result
    end

    S.write_v = S.write_uvarint
    S.read_v = S.read_uvarint
    function S:write_ix(v)
        v = math.tointeger(v) or 0
        self:write_uvarint((v << 1) ~ (v >> 63))
    end

    function S:read_ix()
        local u = self:read_uvarint()
        return (u >> 1) ~ -(u & 1)
    end

    -- 前端操作（用于 fast_obstream 的 push/pop）
    function S:push8(v) self.buf = string.char(v or 0) .. self.buf end

    function S:push16(v) self.buf = string.pack('<I2', v or 0) .. self.buf end

    function S:push32(v) self.buf = string.pack('<I4', v or 0) .. self.buf end

    function S:pop8()
        local b = self.buf:byte(1) or 0
        self.buf = self.buf:sub(2)
        return b
    end

    function S:pop16()
        local v = string.unpack('<I2', self.buf .. '\0\0')
        self.buf = self.buf:sub(3)
        return v
    end

    function S:pop32()
        local v = string.unpack('<I4', self.buf .. '\0\0\0\0')
        self.buf = self.buf:sub(5)
        return v
    end

    return S
end

local ibstream = makeStream(true)
local obstream = makeStream(false)

-- ---------------------------------------------------------------------------
-- io_event
-- ---------------------------------------------------------------------------
local io_event = {}
io_event.__index = io_event
function io_event:kind() return self._kind end

function io_event:status() return self._status or 0 end

function io_event:passive() return self._passive or false end

function io_event:packet(bufferType)
    if bufferType == 1 then return self._data end -- BUFFER_RAW
    return obstream.new(self._data or '')
end

function io_event:cindex() return self._cindex or 0 end

function io_event:source_id() return self._source or 0 end

function io_event:transport() return self._transport end

function io_event:timestamp() return self._ts or 0 end

-- ---------------------------------------------------------------------------
-- io_service
-- ---------------------------------------------------------------------------
local io_service = {}
io_service.__index = io_service

function io_service.new(endpoints)
    local self = setmetatable({
        endpoints = endpoints,
        events = {},
        opened = {},
        callback = nil,
        started = false,
        transports = {},
    }, io_service)
    return self
end

function io_service:start(callback)
    self.callback = callback
    self.started = true
    self:pushEvent(YEK_ON_OPEN, '', nil)
end

function io_service:stop() self.started = false end

function io_service:pushEvent(kind, data, transport, status)
    self.events[#self.events + 1] = {
        _kind = kind,
        _data = data or '',
        _transport = transport,
        _status = status or 0,
        _ts = os.time(),
    }
end

function io_service:dispatch(maxCount)
    local n = 0
    local limit = maxCount or 128
    while #self.events > 0 and n < limit do
        local ev = table.remove(self.events, 1)
        n = n + 1
        if self.callback then
            local ok, err = pcall(self.callback, setmetatable(ev, io_event))
            if not ok then
                io.stderr:write('yasio 回调错误: ' .. tostring(err) .. '\n')
            end
        end
    end
    return n
end

function io_service:set_option(opt, ...) return true end

function io_service:open(index, kind)
    local t = index or (#self.transports + 1)
    self.opened[t] = true
    self.transports[t] = { index = t, kind = kind }
    self:pushEvent(YEK_CONNECT_RESPONSE, '', t, 0)
    return t
end

function io_service:is_open(transport)
    if transport == nil then return false end
    return self.opened[transport] == true
end

function io_service:close(transport)
    if transport == nil then
        for t in pairs(self.opened) do
            self.opened[t] = nil
            self:pushEvent(YEK_ON_CLOSE, '', t, 0)
        end
        return
    end
    self.opened[transport] = nil
    self:pushEvent(YEK_ON_CLOSE, '', transport, 0)
end

function io_service:write(transport, data)
    if transport == nil then transport = 1 end
    if not self.opened[transport] then return -1 end
    local payload = type(data) == 'table' and data:to_string() or tostring(data or '')
    -- 回环：下一次 dispatch 时作为收到的包
    self:pushEvent(YEK_ON_PACKET, payload, transport, 0)
    return #payload
end

function io_service:write_to(transport, data, ip, port)
    if transport == nil then transport = 1 end
    if not self.opened[transport] then return -1 end
    local payload = type(data) == 'table' and data:to_string() or tostring(data or '')
    self:pushEvent(YEK_ON_PACKET, payload, transport, 0)
    return #payload
end

function io_service:native_ptr()
    return setmetatable({}, { __name = 'io_service' })
end

-- ---------------------------------------------------------------------------
-- 模块
-- ---------------------------------------------------------------------------
function Y.new(ctx)
    local y = {
        version = '3.0.0-sim',
        BUFFER_DEFAULT = 0,
        BUFFER_RAW = 1,
        BUFFER_FAST = 2,
        YEK_ON_OPEN = YEK_ON_OPEN,
        YEK_ON_CLOSE = YEK_ON_CLOSE,
        YEK_ON_PACKET = YEK_ON_PACKET,
        YEK_CONNECT_RESPONSE = YEK_CONNECT_RESPONSE,
        YEK_CONNECT_FAILURE = YEK_CONNECT_FAILURE,
        ibstream = ibstream,
        obstream = obstream,
        io_service = io_service,
        io_event = io_event,
        endpoint = {},
        io_transport = {},
    }

    for _, name in ipairs {
        'YOPT_S_CONNECT_TIMEOUT', 'YOPT_S_DNS_CACHE_TIMEOUT', 'YOPT_S_DNS_QUERIES_TIMEOUT',
        'YOPT_S_TCP_KEEPALIVE', 'YOPT_S_EVENT_CB', 'YOPT_C_UNPACK_PARAMS',
        'YOPT_C_UNPACK_STRIP', 'YOPT_C_UNPACK_NO_BSWAP', 'YOPT_C_LFBFD_PARAMS',
        'YOPT_C_LOCAL_HOST', 'YOPT_C_LOCAL_PORT', 'YOPT_C_LOCAL_ENDPOINT',
        'YOPT_C_REMOTE_HOST', 'YOPT_C_REMOTE_PORT', 'YOPT_C_REMOTE_ENDPOINT',
        'YOPT_C_ENABLE_MCAST', 'YOPT_C_DISABLE_MCAST', 'YOPT_C_KCP_CONV',
        'YOPT_C_KCP_NODELAY', 'YOPT_C_KCP_WINDOW_SIZE', 'YOPT_C_KCP_MTU',
        'YOPT_C_KCP_RTO_MIN', 'YOPT_C_MOD_FLAGS',
    } do
        y[name] = y[name] or 0
    end

    function y.highp_clock()
        return math.floor(os.clock() * 1000)
    end

    y.highp_time = y.highp_clock

    function y.unwrap_ptr(packet, offset)
        return packet
    end

    function y.unwrap_len(packet, offset)
        if type(packet) == 'string' then return #packet end
        return 0
    end

    y._timers = {}
    y._nextTimer = 0

    local function newTimerId()
        y._nextTimer = y._nextTimer + 1
        y._timers[y._nextTimer] = true
        return y._nextTimer
    end

    function y.delay(delay_sec, callback)
        if not ctx then return nil end
        local id = newTimerId()
        ctx.sched:schedule(ctx.sched.now + (delay_sec or 0), function()
            if not y._timers[id] then return end
            y._timers[id] = nil
            callback()
        end, 'yasio-delay')
        return id
    end

    function y.loop(repeat_count, interval_sec, callback)
        if not ctx then return nil end
        local id = newTimerId()
        local remaining = repeat_count
        local interval = interval_sec or 0
        local function tick()
            ctx.sched:schedule(ctx.sched.now + interval, function()
                if not y._timers[id] then return end
                callback()
                remaining = remaining - 1
                if remaining > 0 then
                    tick()
                else
                    y._timers[id] = nil
                end
            end, 'yasio-loop')
        end
        tick()
        return id
    end

    function y.kill(timer_id)
        if timer_id ~= nil then y._timers[timer_id] = nil end
    end

    function y.set_timeout(delay, callback)
        if not ctx then return nil end
        local id = ctx.handle:newValue('timer', 'yasio.set_timeout')
        ctx.sched:schedule(ctx.sched.now + (delay or 0), function()
            callback()
        end, 'yasio-timer')
        return id
    end

    function y.clear_timeout(id) end

    function y.set_interval(delay, callback)
        if not ctx then return nil end
        local id = ctx.handle:newValue('timer', 'yasio.set_interval')
        local function tick()
            ctx.sched:schedule(ctx.sched.now + (delay or 0), function()
                callback()
                tick()
            end, 'yasio-interval')
        end
        tick()
        return id
    end

    function y.clear_interval(id) end

    return y
end

return Y
