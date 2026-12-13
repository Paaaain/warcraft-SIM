---@meta yasio

---@alias yasio.transport_handle lightuserdata
---@alias yasio.buffer_type
---|0 # yasio.BUFFER_DEFAULT
---|1 # yasio.BUFFER_RAW
---|2 # yasio.BUFFER_FAST

---@alias yasio.channel_kind integer
---@alias yasio.event_kind integer
---@alias yasio.option integer
---@alias yasio.timer_id lightuserdata

---@class yasio.endpoint
local endpoint = {}

---@return string
function endpoint:ip() end

---@return integer
function endpoint:port() end

---@class yasio.io_transport
local io_transport = {}

---@return yasio.endpoint
function io_transport:remote_endpoint() end

---@return yasio.endpoint
function io_transport:local_endpoint() end

---@class yasio.io_event
local io_event = {}

---@return yasio.event_kind
function io_event:kind() end

---@return integer
function io_event:status() end

---@return boolean
function io_event:passive() end

---@param buffer_type yasio.buffer_type|nil @yasio.BUFFER_DEFAULT => ibstream, yasio.BUFFER_RAW => string, yasio.BUFFER_FAST => fast_ibstream
---@return yasio.ibstream|yasio.fast_ibstream|string|nil
function io_event:packet(buffer_type) end

---@return integer
function io_event:cindex() end

---@return integer
function io_event:source_id() end

---@return yasio.transport_handle|nil
function io_event:transport() end

---@return integer
function io_event:timestamp() end

---@class yasio.io_service
local io_service = {}

---@overload fun():yasio.io_service
---@overload fun(channel_count:integer):yasio.io_service
--- 创建服务实例。
---
--- 参数：
--- - `endpoints`：可为 `{host:string, port:integer}` 或该表的数组；用于初始远端地址。
--- - 构造重载：可不带参数或仅指定 `channel_count`（不同平台绑定有所差异）。
--- 返回：`yasio.io_service`。
---@param endpoints table @Either {host:string, port:integer} or an array of that table.
---@return yasio.io_service
function io_service.new(endpoints) end

--- 启动服务并设置事件回调。
--- 回调形参：`ev:yasio.io_event`，需根据 `ev:kind()` 处理打开、关闭、数据包等事件。
---@param callback fun(ev:yasio.io_event)
function io_service:start(callback) end

function io_service:stop() end

--- 设置选项（参阅 `yasio.init` 中的 `YOPT_*` 常量）。
--- 常用：
--- - `YOPT_S_CONNECT_TIMEOUT`（秒）
--- - `YOPT_C_REMOTE_HOST` / `YOPT_C_REMOTE_PORT`
--- - `YOPT_C_UNPACK_PARAMS`（解包参数，如头长度、大小端等）
---@param opt yasio.option
---@param ... unknown @Refer to YOPT_* docs; Lua binding forwards the variadic arguments directly.
function io_service:set_option(opt, ...) end

--- 分发事件。
--- 参数：`max_count` 最大派发数（原生默认约 128）。
--- 返回：已派发的事件数量。
---@param max_count integer|nil @Defaults to 128 in native code.
---@return integer @Number of events dispatched.
function io_service:dispatch(max_count) end

--- 打开通道。
--- - `index`：通道索引（从 0 或 1 取决于绑定）
--- - `kind`：参见 `yasio.YCK_*` 常量。
---@param index integer
---@param kind yasio.channel_kind
function io_service:open(index, kind) end

---@overload fun(self:yasio.io_service, index:integer):boolean
---@param transport yasio.transport_handle
---@return boolean
function io_service:is_open(transport) end

---@overload fun(self:yasio.io_service, index:integer)
---@param transport yasio.transport_handle
function io_service:close(transport) end

---@overload fun(self:yasio.io_service, transport:yasio.transport_handle, data:yasio.obstream):integer
---@param transport yasio.transport_handle
---@param data string
--- 写入数据到已连接传输；返回值 `<0` 表示失败。
--- - 支持 `yasio.obstream`/`yasio.fast_obstream` 或字符串。
--- - 字符串形式需与远端协议一致（长度字段、大小端、校验等）。
---@return integer @<0 on failure.
function io_service:write(transport, data) end

---@overload fun(self:yasio.io_service, transport:yasio.transport_handle, data:yasio.fast_obstream, ip:string, port:integer):integer
---@param transport yasio.transport_handle
---@param data string
---@param ip string
---@param port integer
--- 向指定地址写入（适用于 UDP 等无连接传输）；返回值 `<0` 表示失败。
--- - 对 KCP/UDP 等，需确保远端可达且会话正确。
---@return integer @<0 on failure.
function io_service:write_to(transport, data, ip, port) end

---@return lightuserdata
function io_service:native_ptr() end

---@class yasio.obstream
local obstream = {}

---@overload fun():yasio.obstream
---@param capacity integer|nil
---@return yasio.obstream
function obstream.new(capacity) end

---@param count integer
function obstream:push32(count) end

---@param count integer
function obstream:push16(count) end

---@param count integer
function obstream:push8(count) end

---@param count integer
function obstream:pop32(count) end

---@param count integer
function obstream:pop16(count) end

---@param count integer
function obstream:pop8(count) end

---@param value integer
function obstream:write_ix(value) end

---@param value boolean
function obstream:write_bool(value) end

---@param value integer
function obstream:write_i8(value) end

---@param value integer
function obstream:write_i16(value) end

---@param value integer
function obstream:write_i32(value) end

---@param value integer
function obstream:write_i64(value) end

---@param value integer
function obstream:write_u8(value) end

---@param value integer
function obstream:write_u16(value) end

---@param value integer
function obstream:write_u32(value) end

---@param value integer
function obstream:write_u64(value) end

---@param value number
function obstream:write_f(value) end

---@param value number
function obstream:write_lf(value) end

---@param value number
function obstream:write_f16(value) end

---@param data string
---@param length_field_bits integer|nil @-1 (variant length, default), 32, 16, or 8.
function obstream:write_v(data, length_field_bits) end

---@param data string
function obstream:write_bytes(data) end

---@return integer
function obstream:length() end

---@return string
function obstream:to_string() end

---@param path string
function obstream:save(path) end

---@class yasio.fast_obstream: yasio.obstream
local fast_obstream = obstream

---@class yasio.ibstream
local ibstream      = {}

---@overload fun():yasio.ibstream
---@overload fun(blob:string):yasio.ibstream
---@overload fun(obs:yasio.obstream):yasio.ibstream
---@return yasio.ibstream
function ibstream.new(blob_or_obs) end

---@param path string
---@return boolean
function ibstream:load(path) end

---@return integer
function ibstream:read_ix() end

---@return boolean
function ibstream:read_bool() end

---@return integer
function ibstream:read_i8() end

---@return integer
function ibstream:read_i16() end

---@return integer
function ibstream:read_i32() end

---@return integer
function ibstream:read_i64() end

---@return integer
function ibstream:read_u8() end

---@return integer
function ibstream:read_u16() end

---@return integer
function ibstream:read_u32() end

---@return integer
function ibstream:read_u64() end

---@return number
function ibstream:read_f16() end

---@return number
function ibstream:read_f() end

---@return number
function ibstream:read_lf() end

---@param length_field_bits integer|nil @-1 (variant length, default), 32, 16, or 8.
---@return string
function ibstream:read_v(length_field_bits) end

---@param len integer
---@return string
function ibstream:read_bytes(len) end

---@param offset integer
---@param whence integer @SEEK_SET, SEEK_CUR, SEEK_END
---@return integer
function ibstream:seek(offset, whence) end

---@return integer
function ibstream:length() end

---@return string
function ibstream:to_string() end

---@class yasio.fast_ibstream: yasio.ibstream
local fast_ibstream              = ibstream

---@class yasio
local yasio                      = {}

---yasio channel kinds
---@type integer
yasio.YCK_TCP_CLIENT             = 5
---@type integer
yasio.YCK_TCP_SERVER             = 6
---@type integer
yasio.YCK_UDP_CLIENT             = 9
---@type integer
yasio.YCK_UDP_SERVER             = 10
---@type integer
yasio.YCK_KCP_CLIENT             = 25
---@type integer
yasio.YCK_KCP_SERVER             = 26
---@type integer
yasio.YCK_SSL_CLIENT             = 37

---yasio channel flags
---@type integer
yasio.YCF_REUSEADDR              = 512
---@type integer
yasio.YCF_EXCLUSIVEADDRUSE       = 1024

---yasio event kinds
---@type integer
yasio.YEK_ON_OPEN                = 1
---@type integer
yasio.YEK_ON_CLOSE               = 2
---@type integer
yasio.YEK_ON_PACKET              = 3
---@type integer
yasio.YEK_CONNECT_RESPONSE       = 1
---@type integer
yasio.YEK_CONNECTION_LOST        = 2
---@type integer
yasio.YEK_PACKET                 = 3

---buffer helpers
---@type integer
yasio.BUFFER_DEFAULT             = 0
---@type integer
yasio.BUFFER_RAW                 = 1
---@type integer
yasio.BUFFER_FAST                = 2

---selected io_service options (values are supplied by the native library at runtime)
---@type integer
yasio.YOPT_S_CONNECT_TIMEOUT     = 0
---@type integer
yasio.YOPT_S_DNS_CACHE_TIMEOUT   = 0
---@type integer
yasio.YOPT_S_DNS_QUERIES_TIMEOUT = 0
---@type integer
yasio.YOPT_S_TCP_KEEPALIVE       = 0
---@type integer
yasio.YOPT_S_EVENT_CB            = 0
---@type integer
yasio.YOPT_C_UNPACK_PARAMS       = 0
---@type integer
yasio.YOPT_C_UNPACK_STRIP        = 0
---@type integer
yasio.YOPT_C_UNPACK_NO_BSWAP     = 0
---@type integer
yasio.YOPT_C_LFBFD_PARAMS        = 0
---@type integer
yasio.YOPT_C_LOCAL_HOST          = 0
---@type integer
yasio.YOPT_C_LOCAL_PORT          = 0
---@type integer
yasio.YOPT_C_LOCAL_ENDPOINT      = 0
---@type integer
yasio.YOPT_C_REMOTE_HOST         = 0
---@type integer
yasio.YOPT_C_REMOTE_PORT         = 0
---@type integer
yasio.YOPT_C_REMOTE_ENDPOINT     = 0
---@type integer
yasio.YOPT_C_ENABLE_MCAST        = 0
---@type integer
yasio.YOPT_C_DISABLE_MCAST       = 0
---@type integer
yasio.YOPT_C_KCP_CONV            = 0
---@type integer
yasio.YOPT_C_KCP_NODELAY         = 0
---@type integer
yasio.YOPT_C_KCP_WINDOW_SIZE     = 0
---@type integer
yasio.YOPT_C_KCP_MTU             = 0
---@type integer
yasio.YOPT_C_KCP_RTO_MIN         = 0
---@type integer
yasio.YOPT_C_MOD_FLAGS           = 0

---@type string
yasio.version                    = ''

---@type yasio.endpoint
yasio.endpoint                   = endpoint
---@type yasio.io_transport
yasio.io_transport               = io_transport
---@type yasio.io_event
yasio.io_event                   = io_event
---@type yasio.io_service
yasio.io_service                 = io_service
---@type yasio.obstream
yasio.obstream                   = obstream
---@type yasio.fast_obstream
yasio.fast_obstream              = fast_obstream
---@type yasio.ibstream
yasio.ibstream                   = ibstream
---@type yasio.fast_ibstream
yasio.fast_ibstream              = fast_ibstream

---@return integer
function yasio.highp_clock() end

---@return integer
function yasio.highp_time() end

---@param packet_userdata userdata @yasio::packet_t passed from callbacks.
---@param offset integer|nil
---@return lightuserdata
function yasio.unwrap_ptr(packet_userdata, offset) end

---@param packet_userdata userdata
---@param offset integer|nil
---@return integer
function yasio.unwrap_len(packet_userdata, offset) end

-- Extra timers exposed by luaopen_yasio_axlua (Axmol/cocos2d-x Lua binding).
---@param delay_sec number
---@param callback fun()
---@return yasio.timer_id|nil
function yasio.delay(delay_sec, callback) end

---@param repeat_count integer @Use math.huge for infinite in native binding.
---@param interval_sec number
---@param callback fun()
---@return yasio.timer_id|nil
function yasio.loop(repeat_count, interval_sec, callback) end

---@param timer_id yasio.timer_id
function yasio.kill(timer_id) end

return yasio
