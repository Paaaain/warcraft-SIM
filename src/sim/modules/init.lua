-- sim/modules/init.lua — 手工实现的宿主模块（jass.log / jass.storm / jass.lni / ffi ...）
--
-- 这些模块在真实平台里由 C 层 jass.dll 提供。本地虚拟机尽量给出“行为可用”的实现；
-- 无法离线实现的部分（网络、slk 数据、lpeg）提供安全的空实现，并把调用记入日志，
-- 避免地图脚本因为缺少宿主 API 直接崩溃。
local U = require 'sim.util'

local M = {}

local function tostring_args(...)
    local n = select('#', ...)
    if n == 0 then return '' end
    local first = select(1, ...)
    if n > 1 and type(first) == 'string' and first:find('%%', 1, true) then
        local ok, formatted = pcall(string.format, ...)
        if ok then return formatted end
    end
    local parts = {}
    for i = 1, n do parts[i] = U.fmt((select(i, ...))) end
    return table.concat(parts, ' ')
end

local function get_env(ctx)
    return rawget(_G, '_G')
end

-----------------------------------------------------------------------------
-- jass.log
-----------------------------------------------------------------------------
local function make_log(ctx)
    local log = {}
    log.level = 'trace'
    log.path = nil
    local levels = { trace = 1, debug = 2, info = 3, warn = 4, error = 5, fatal = 6 }
    for name, _ in pairs(levels) do
        log[name] = function(...)
            ctx:log(name, tostring_args(...))
        end
    end
    function log.set_level(level) log.level = level end

    function log.close() end

    return log
end

-----------------------------------------------------------------------------
-- jass.storm — 本地文件读写
--   路径按 war3 方式用 \；这里映射到 --data / --fixtures 目录
-----------------------------------------------------------------------------
local function make_storm(ctx)
    local roots = {}
    local function add_root(p)
        if p and p ~= '' then roots[#roots + 1] = U.normpath(p) end
    end
    add_root(ctx.cfg.data_dir)
    add_root(ctx.cfg.fixtures)
    for _, p in ipairs(ctx.cfg.data_paths or {}) do add_root(p) end
    add_root(ctx.cfg.path)

    local function norm(p)
        p = tostring(p):gsub('\\', '/')
        p = p:gsub('^@', '')
        p = p:gsub('^/+', '')
        p = p:gsub('//+', '/')
        return p
    end

    local storm = {}
    function storm.load(path)
        local rel = norm(path)
        for _, root in ipairs(roots) do
            local full = U.joinpath(root, rel)
            local data = U.readfile(full)
            if data then
                return data
            end
        end
        ctx:log('warn', '[storm] 找不到文件: ' .. rel)
        return nil
    end

    function storm.save(path, data)
        local rel = norm(path)
        local root = ctx.cfg.data_dir or '.'
        local full = U.joinpath(root, rel)
        local dir = U.dirname(full)
        if dir ~= '.' and not U.file_exists(dir) then
            U.mkdir(dir)
        end
        local ok, err = U.writefile(full, data or '')
        if not ok then
            ctx:log('error', '[storm] 写入失败: ' .. tostring(err))
        end
        return ok
    end

    function storm.exists(path)
        local rel = norm(path)
        for _, root in ipairs(roots) do
            if U.file_exists(U.joinpath(root, rel)) then return true end
        end
        return false
    end

    return storm
end

-----------------------------------------------------------------------------
-- jass.lni — 优先加载原生 lni.dll（https://github.com/actboy168/lni，Lua 5.3 构建）
--
-- 真实平台（w3x2lni / Lua-Frame）使用 actboy168/lni 的 C++ 解析器：支持
-- <default>、继承 `B:A`、嵌套 section、`[[...]]` 数组、长字符串等完整语法。
-- 本机 bin/lni.dll 就是按该仓库源码编译的同 ABI 模块；这里直接调用它，
-- 只有 dll 缺失/加载失败时才退回到下面的简化解析器（仅用于无 dll 的兜底）。
-----------------------------------------------------------------------------
local function load_native_lni(ctx)
    -- 只从模拟器自己的根目录找 bin/lni.dll，避免加载被测地图目录里的同名文件。
    local roots = { ctx.simRoot or '.', rawget(_G, 'SIM_ROOT') or '.' }
    local tried = {}
    local last_error
    for _, root in ipairs(roots) do
        local path = U.joinpath(root, 'bin/lni.dll')
        if not tried[path] then
            tried[path] = true
            local open, err = package.loadlib(path, 'luaopen_lni')
            if open then
                local ok, mod = pcall(open)
                if ok and type(mod) == 'function' then
                    return mod, path
                elseif not ok then
                    last_error = tostring(mod)
                else
                    last_error = 'luaopen_lni 返回值不是解析函数: ' .. type(mod)
                end
            else
                last_error = err or last_error
            end
        end
    end
    ctx.lni_load_error = last_error
    return nil
end

-----------------------------------------------------------------------------
-- fallback：仅当 bin/lni.dll 不可用时使用的简化 LNI 解析
--   [section] 分段；key = value 赋值；支持嵌套 [.section]（按前导点计层级）、
--   顶层 [root] 扁平化与重复 [[section]] 数组（与经典 LNI 语义一致）。
-----------------------------------------------------------------------------
local function parse_lni(text)
    local root = {}
    local cur = root
    local stack = { [0] = root }
    local split_arrays = setmetatable({}, { __mode = 'k' })
    local function trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end
    local function clear_below(level)
        for i = level + 1, 64 do stack[i] = nil end
    end
    local function open_section(level, name)
        local parent = stack[level - 1] or root
        local t = parent
        for part in name:gmatch '[^%.]+' do
            local child = rawget(t, part)
            if type(child) ~= 'table' or split_arrays[child] then
                child = {}
                rawset(t, part, child)
            end
            t = child
        end
        cur = t
        stack[level] = t
        clear_below(level)
    end
    local function open_split(level, name)
        local parent = stack[level - 1] or root
        local arr = rawget(parent, name)
        if type(arr) ~= 'table' or not split_arrays[arr] then
            arr = {}
            rawset(parent, name, arr)
            split_arrays[arr] = true
        end
        local element = {}
        arr[#arr + 1] = element
        cur = element
        stack[level] = element
        clear_below(level)
    end
    for raw in tostring(text):gmatch '[^\r\n]+' do
        local line = raw:gsub('%s+%-%-.*$', '')
        if not line:match '^%s*$' and not line:match '^%s*[#;]' then
            local split = line:match '^%s*%[%[(.-)%]%]%s*$'
            local section = split or line:match '^%s*%[(.-)%]%s*$'
            if section then
                section = trim(section)
                local dots = section:match '^%.*' or ''
                local name = trim(section:sub(#dots + 1))
                local level = #dots + 1
                if not split and level == 1 and name == 'root' then
                    cur = root
                    stack[1] = root
                    clear_below(1)
                elseif split then
                    open_split(level, name)
                else
                    open_section(level, name)
                end
            else
                local key, value = line:match '^%s*([%w_%.%-]+)%s*=%s*(.-)%s*$'
                if key then
                    local v = value
                    local quoted = v:match '^"(.*)"$' or v:match "^'(.*)'$"
                    if quoted then
                        v = quoted
                    elseif v == 'true' then
                        v = true
                    elseif v == 'false' then
                        v = false
                    elseif tonumber(v) then
                        v = tonumber(v)
                    end
                    -- 嵌套 key a.b.c
                    if key:find '%.' then
                        local parts = {}
                        for p in key:gmatch '[^%.]+' do parts[#parts + 1] = p end
                        local t = cur
                        for i = 1, #parts - 1 do
                            if type(t[parts[i]]) ~= 'table' then t[parts[i]] = {} end
                            t = t[parts[i]]
                        end
                        t[parts[#parts]] = v
                    else
                        cur[key] = v
                    end
                end
            end
        end
    end
    return root
end

local function make_lni(ctx)
    local native, path = load_native_lni(ctx)
    if native then
        ctx.lni_backend = 'native'
        ctx.lni_path = path
        ctx.lni_parse = native
        return native
    end
    ctx.lni_backend = 'fallback'
    ctx:log('warn', '[lni] 无法加载 bin/lni.dll，退回简化解析器' ..
        (ctx.lni_load_error and ('：' .. tostring(ctx.lni_load_error)) or ''))
    local parser = function(text, name, options)
        local ok, data = pcall(parse_lni, text)
        if not ok then
            ctx:log('error', '[lni] 解析失败: ' .. tostring(data))
            data = {}
        end
        return data, {}, {}
    end
    ctx.lni_parse = parser
    return parser
end

-----------------------------------------------------------------------------
-- jass.slk — 物编 SLK 数据（data/slk/ 示例数据或 --slk 指定的导出目录）
-----------------------------------------------------------------------------
local function make_slk(ctx)
    return require('sim.modules.slk').new(ctx)
end

-----------------------------------------------------------------------------
-- jass.runtime
-----------------------------------------------------------------------------
local function make_runtime(ctx)
    local runtime = {
        console = false,
        version = 'Lua 5.3.5 / wc3sim',
        handle_level = 2,
        sleep = false,
        catch_crash = true,
        debugger = 0,
    }
    runtime.error_handle = function(err)
        local msg = tostring(err)
        ctx:log('error', msg)
        return msg
    end
    return runtime
end

-----------------------------------------------------------------------------
-- jass.debug
-----------------------------------------------------------------------------
local function make_debug(ctx, api)
    local debuglib = {}
    function debuglib.handlemax()
        return ctx.handle.next_id - 1
    end

    function debuglib.handlecount()
        local n = 0
        for _, rec in pairs(ctx.handle.recs) do
            if not rec.destroyed then n = n + 1 end
        end
        return n
    end

    function debuglib.h2i(handle)
        return ctx.handle:id_of(handle)
    end

    function debuglib.i2h(handle)
        local rec = ctx.handle.recs[handle]
        return rec and ctx.handle:wrap(rec) or nil
    end

    function debuglib.handledef(handle)
        local rec = ctx.handle:rec_of(handle)
        if not rec then return nil end
        return { type = '+' .. rec.type:sub(1, 3), reference = rec.id }
    end

    function debuglib.functiondef(code)
        return {}
    end

    function debuglib.globaldef(name)
        return 'unknown'
    end

    function debuglib.currentpos()
        local site = U.callsite(2, ctx.simRoot)
        local file, line = site:match '^(.*):(%d+)$'
        return file or site, tonumber(line) or 0
    end

    function debuglib.handle_ref(handle) end

    function debuglib.handle_unref(handle) end

    function debuglib.gchash(tbl, hash) end

    return debuglib
end

-----------------------------------------------------------------------------
-- jass.console
-----------------------------------------------------------------------------
local function make_console(ctx)
    local console = { enable = true }
    function console.write(...)
        ctx:emit(tostring_args(...), 'console')
        return true
    end

    function console.read(callback)
        if type(callback) == 'function' then callback(nil) end
    end

    return console
end

-----------------------------------------------------------------------------
-- jass.message
-----------------------------------------------------------------------------
local function ctx_root()
    return rawget(_G, 'SIM_ROOT') or '.'
end

local function load_keyboard_constants()
    local keys = {}
    local data = U.readfile(U.joinpath(ctx_root(), 'data/meta/jass/message.lua'))
    if not data then return keys end
    local cur = nil
    for line in data:gmatch '[^\r\n]+' do
        local cls = line:match '^%-%-%-@class%s+([%w_%.]+)'
        if cls then cur = cls end
        local name, value = line:match '^%-%-%-@field%s+([%w_%.]+)%s+[%w_]+%s+@%s*(%d+)'
        if name and cur == 'message.keyboard' then
            keys[name] = tonumber(value)
        end
    end
    return keys
end

local function make_message(ctx)
    local message = {}
    message.keyboard = load_keyboard_constants()
    message.hook = {}
    message.orderhook = {}
    function message.mouse() return 0.0, 0.0 end

    function message.screen_to_world(x, y) return 0.0, 0.0 end

    function message.world_to_screen(x, y, z) return 0.0, 0.0 end

    function message.button(x, y) return 0, 0, 0 end

    function message.common_selector() return 0, 0, 0 end

    function message.selection() return nil end

    function message.load_window_infos() return {} end

    function message.unit_overhead(handle) return 0.0 end

    function message.order_immediate(order, state, flags) end

    function message.order_point(order, state, x, y, flags) end

    function message.order_target(order, state, x, y, widget, flags) end

    function message.origin_load(path)
        local storm = ctx.api and ctx.api.modules['jass.storm']
        if storm then return storm.load(path) end
        return nil
    end

    return message
end

-----------------------------------------------------------------------------
-- jass.selector
-----------------------------------------------------------------------------
local function make_selector(ctx)
    local selector = {}
    function selector.hero()
        local out = {}
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.hero then out[#out + 1] = unit end
        end
        return out
    end

    function selector.unit_in_range(x, y, radius) -- 平台扩展，宽松支持
        local out = {}
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local dx, dy = rec.state.x - (x or 0), rec.state.y - (y or 0)
            if dx * dx + dy * dy <= (radius or 0) * (radius or 0) then out[#out + 1] = unit end
        end
        return out
    end

    return selector
end

-----------------------------------------------------------------------------
-- jass.globals
-----------------------------------------------------------------------------
local function make_globals(ctx)
    return {}
end

-----------------------------------------------------------------------------
-- jass.bignum — 简化实现：数值范围受限，但 hex/bin/sha1 可用
-----------------------------------------------------------------------------
local function make_sha1()
    local function u32(n) return n & 0xFFFFFFFF end
    local function rol(x, n) return ((x << n) | (x >> (32 - n))) & 0xFFFFFFFF end
    local function process(chunk)
        local w = {}
        for i = 1, 16 do
            local a, b, c, d = chunk:byte((i - 1) * 4 + 1, i * 4)
            w[i] = (a << 24) | (b << 16) | (c << 8) | d
        end
        for i = 17, 80 do
            w[i] = rol(w[i - 3] ~ w[i - 8] ~ w[i - 14] ~ w[i - 16], 1)
        end
        local a, b, c, d, e = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
        for i = 1, 80 do
            local f, k
            if i <= 20 then
                f = (b & c) | ((~b) & d); k = 0x5A827999
            elseif i <= 40 then
                f = b ~ c ~ d; k = 0x6ED9EBA1
            elseif i <= 60 then
                f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC
            else
                f = b ~ c ~ d; k = 0xCA62C1D6
            end
            local temp = u32(rol(a, 5) + f + e + k + w[i])
            e, d, c, b, a = d, c, rol(b, 30), a, temp
        end
        return u32(0x67452301 + a), u32(0xEFCDAB89 + b), u32(0x98BADCFE + c),
            u32(0x10325476 + d), u32(0xC3D2E1F0 + e)
    end
    return function(data)
        local len = #data
        local bits = len * 8
        data = data .. '\128'
        while #data % 64 ~= 56 do data = data .. '\0' end
        local high = (bits // 0x100000000) & 0xFFFFFFFF
        local low = bits & 0xFFFFFFFF
        data = data .. string.pack('>I4I4', high, low)
        local h1, h2, h3, h4, h5 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
        for i = 1, #data, 64 do
            local a, b, c, d, e = process(data:sub(i, i + 63))
            h1 = u32(h1 + a); h2 = u32(h2 + b); h3 = u32(h3 + c)
            h4 = u32(h4 + d); h5 = u32(h5 + e)
        end
        return string.pack('>I4I4I4I4I4', h1, h2, h3, h4, h5)
    end
end
local function make_bignum(ctx)
    local sha1 = make_sha1()
    local bigmt = {}
    bigmt.__index = bigmt
    bigmt.__tostring = function(self)
        return (self.bytes or ''):gsub('.', function(c) return string.format('%02X', c:byte()) end)
    end
    bigmt.__len = function(self) return #(self.bytes or '') end
    function bigmt:powmod(exponent, modulus)
        return self
    end

    local bignum = {}
    function bignum.hex(binary)
        local out = {}
        for i = #binary, 1, -1 do out[#out + 1] = string.format('%02X', binary:byte(i)) end
        return table.concat(out)
    end

    function bignum.bin(hex)
        hex = tostring(hex):gsub('%s', '')
        if #hex % 2 ~= 0 then hex = '0' .. hex end
        local bytes = {}
        for i = 1, #hex, 2 do bytes[#bytes + 1] = string.char(tonumber(hex:sub(i, i + 1), 16) or 0) end
        local out = {}
        for i = #bytes, 1, -1 do out[#out + 1] = bytes[i] end
        return table.concat(out)
    end

    function bignum.new(binary)
        return setmetatable({ bytes = binary or '' }, bigmt)
    end

    bignum.sha1 = function(data) return sha1(data or '') end
    return bignum
end

-----------------------------------------------------------------------------
-- jass.hook — 默认转发到 jass.common，可覆盖
-----------------------------------------------------------------------------
local function make_hook(ctx, api)
    return setmetatable({}, {
        __index = function(_, key)
            local common = api.modules['jass.common']
            local code = api.modules['jass.code']
            return (common and common[key]) or (code and code[key])
        end,
        __metatable = false,
    })
end

-----------------------------------------------------------------------------
-- jass.dzapi / network / debugger / snapshot —— 平台/网络扩展，安全空实现
-----------------------------------------------------------------------------
local function make_dzapi(ctx)
    local dz = {}
    return setmetatable(dz, {
        __index = function(t, key)
            local fn = function(...) return nil end
            rawset(t, key, fn)
            return fn
        end,
        __metatable = false,
    })
end

local function make_network(ctx)
    local network = {}
    function network.set_yasio_update_callback(callback) return false end

    return network
end

local function make_debugger(ctx)
    return { connect = function() return false end, enabled = false }
end

local function make_snapshot(ctx)
    return {}
end

-----------------------------------------------------------------------------
-- libxl —— Excel 读取，本地无数据时返回空表
-----------------------------------------------------------------------------
local function make_libxl(ctx)
    local libxl = {}
    function libxl:load()
        return {}
    end

    function libxl:open(path)
        return self
    end

    function libxl:sheet(name)
        return {}
    end

    return libxl
end

-----------------------------------------------------------------------------
-- yasio —— 网络 transporte，本地给空实现
-----------------------------------------------------------------------------
local function make_yasio(ctx)
    local yasio = {}
    local endpoint_mt = {
        ip = function() return '127.0.0.1' end,
        port = function() return 0 end,
    }
    local function make_endpoint()
        return setmetatable({}, { __index = endpoint_mt })
    end
    local service_mt = {}
    function service_mt:start(callback) return true end

    function service_mt:stop() end

    function service_mt:set_option(...) end

    function service_mt:dispatch(max_count) return 0 end

    function service_mt:open(index, kind) return nil end

    function service_mt:is_open(transport) return false end

    function service_mt:close(transport) end

    function service_mt:write(transport, data) return 0 end

    function service_mt:write_to(transport, data, ip, port) return 0 end

    function service_mt:native_ptr() return 0 end

    local service = { new = function(endpoints) return setmetatable({}, { __index = service_mt }) end }
    yasio.new = service.new
    yasio.endpoint = make_endpoint
    -- 二进制流
    local stream_mt = {}
    local function new_stream(capacity)
        return setmetatable({ buf = {}, capacity = capacity or 0 }, { __index = stream_mt })
    end
    function stream_mt:write_i8(v) self.buf[#self.buf + 1] = string.char(v & 0xFF) end

    function stream_mt:write_u8(v) self:write_i8(v) end

    function stream_mt:write_i16(v) self.buf[#self.buf + 1] = string.pack('<i2', v) end

    function stream_mt:write_u16(v) self.buf[#self.buf + 1] = string.pack('<I2', v) end

    function stream_mt:write_i32(v) self.buf[#self.buf + 1] = string.pack('<i4', v) end

    function stream_mt:write_u32(v) self.buf[#self.buf + 1] = string.pack('<I4', v) end

    function stream_mt:write_i64(v) self.buf[#self.buf + 1] = string.pack('<i8', v) end

    function stream_mt:write_u64(v) self.buf[#self.buf + 1] = string.pack('<i8', v) end

    function stream_mt:write_bool(v) self:write_i8(v and 1 or 0) end

    function stream_mt:write_ix(v) self:write_i32(v) end

    function stream_mt:data() return table.concat(self.buf) end

    yasio.obstream = { new = new_stream }
    yasio.ibstream = { new = new_stream }
    return yasio
end

-----------------------------------------------------------------------------
-- 安装
-----------------------------------------------------------------------------
function M.install(ctx, api)
    local out = {}
    out['jass.log'] = make_log(ctx)
    out['jass.storm'] = make_storm(ctx)
    out['jass.lni'] = make_lni(ctx)
    out['jass.slk'] = make_slk(ctx)
    out['jass.runtime'] = make_runtime(ctx)
    out['jass.debug'] = make_debug(ctx, api)
    out['jass.console'] = make_console(ctx)
    out['jass.message'] = make_message(ctx)
    out['jass.selector'] = make_selector(ctx)
    out['jass.globals'] = make_globals(ctx)
    out['jass.bignum'] = make_bignum(ctx)
    out['jass.hook'] = make_hook(ctx, api)
    out['jass.dzapi'] = make_dzapi(ctx)
    out['network'] = make_network(ctx)
    out['debugger'] = make_debugger(ctx)
    out['snapshot'] = make_snapshot(ctx)
    out['libxl'] = make_libxl(ctx)
    out['yasio'] = make_yasio(ctx)
    out['lpeglabel'] = require 'sim.modules.lpeglabel'.new(ctx, api)
    local ffi_factory = require 'sim.modules.ffi'
    out['ffi'] = ffi_factory.new(ctx, api)
    return out
end

M.parse_lni = parse_lni
M.tostring_args = tostring_args

return M
