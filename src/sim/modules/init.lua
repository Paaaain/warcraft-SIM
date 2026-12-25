-- sim/modules/init.lua — 手工实现的宿主模块（jass.log / jass.storm / jass.lni / ffi ...）
--
-- 这些模块在真实平台里由 C 层 jass.dll 提供。本地虚拟机尽量给出“行为可用”的实现；
-- 无法离线实现的部分（网络、slk 数据、lpeg）提供安全的空实现，并把调用记入日志，
-- 避免地图脚本因为缺少宿主 API 直接崩溃。
local U = require 'sim.util'
local GCHash = require 'sim.gchash'
local Message = require 'sim.modules.message'
local Log = require 'sim.modules.log'
local Console = require 'sim.modules.console'
local BigNum = require 'sim.modules.bignum'
local Hook = require 'sim.modules.hook'
local RuntimeModule = require 'sim.modules.runtime'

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
-- jass.slk — LNI INI 物编数据（基础 data/lni/Custom；可叠加 --slk 与 --map 的地图 INI）
-----------------------------------------------------------------------------
local function make_slk(ctx)
    return require('sim.modules.slk').new(ctx)
end

-----------------------------------------------------------------------------
-- jass.runtime
-----------------------------------------------------------------------------
local function make_runtime(ctx)
    return RuntimeModule.new(ctx, ctx.api)
end

-----------------------------------------------------------------------------
-- jass.debug
-----------------------------------------------------------------------------
local function make_debug(ctx, api)
    local debuglib = {}
    ctx.gchash = GCHash.new()
    local TYPE_DEF = {
        boolean = 'B', integer = 'I', real = 'R', string = 'S', code = 'C',
        handle = 'H', nothing = 'V', void = 'V',
    }
    local function typedef_char(type_name)
        local name = tostring(type_name or 'nothing'):lower()
        return TYPE_DEF[name] or 'H' -- unit/player/... 等具体句柄类型在 debug.typedef 中统一为 H
    end
    local signature_by_function = {}
    for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
        local mod = api.modules[mod_name]
        local sigs = api.db.modules[mod_name] and api.db.modules[mod_name].functions
        if type(mod) == 'table' and sigs then
            for name, sig in pairs(sigs) do
                local fn = mod[name]
                if type(fn) == 'function' then signature_by_function[fn] = sig end
            end
        end
    end
    local function signature_for(code)
        if type(code) == 'string' then
            for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
                local mod = api.db.modules[mod_name]
                local sig = mod and mod.functions[code]
                if sig then return sig end
            end
            return nil
        end
        if type(code) ~= 'function' then return nil end
        if signature_by_function[code] then return signature_by_function[code] end
        for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
            local mod = api.modules[mod_name]
            local sigs = api.db.modules[mod_name] and api.db.modules[mod_name].functions
            if type(mod) == 'table' and sigs then
                for name, sig in pairs(sigs) do
                    if mod[name] == code then return sig end
                end
            end
        end
        return nil
    end
    function debuglib.handlemax()
        return ctx.handle:max_id()
    end

    function debuglib.handlecount()
        return ctx.handle:alive_count()
    end

    function debuglib.h2i(handle)
        local rec = ctx.handle:rec_of(handle)
        if rec then return rec.id end
        -- level 0 下本来就用整数表示句柄，h2i 对原始整数是恒等转换。
        if type(handle) == 'number' and ctx.runtime and ctx.runtime.handle_level == 0 then
            return handle
        end
        return 0
    end

    function debuglib.i2h(handle)
        local rec = ctx.handle.recs[handle]
        if rec then return ctx.handle:wrap(rec) end
        -- level 0 下句柄本身就是整数；其他级别未知 id 没有可还原的句柄。
        if type(handle) == 'number' and ctx.runtime and ctx.runtime.handle_level == 0 then
            return handle
        end
        return nil
    end

    function debuglib.handledef(handle)
        local rec = ctx.handle:rec_of(handle)
        if not rec then return nil end
        return { type = '+' .. rec.type:sub(1, 3), reference = rec.id }
    end

    function debuglib.functiondef(code)
        local sig = signature_for(code)
        if not sig then return nil end
        local out = { typedef_char(sig.returns and sig.returns[1]) }
        for i, param in ipairs(sig.params or {}) do
            -- params 项可能是 {name, type} 或注解生成后的扩展表
            local type_name = type(param) == 'table' and (param[2] or param.type) or nil
            out[i + 1] = typedef_char(type_name)
        end
        return out
    end

    function debuglib.globaldef(name)
        local info = ctx.globals_info
        local def = info and info.definition_map and info.definition_map[name]
        if def then
            local type_name = tostring(def.type or ''):lower()
            local char = ({ integer = 'I', real = 'R', boolean = 'B', string = 'S', code = 'C' })[type_name]
                or 'H'
            return def.array and (char .. '[]') or char
        end
        -- 少量 Blizzard/平台常量也按值类型给出定义。
        for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
            local mod = api.modules[mod_name]
            local value = mod and mod[name]
            if value ~= nil and type(value) ~= 'function' then
                if type(value) == 'boolean' then return 'B' end
                if type(value) == 'string' then return 'S' end
                if type(value) == 'number' then
                    return math.type(value) == 'integer' and 'I' or 'R'
                end
            end
        end
        return nil
    end

    function debuglib.currentpos()
        local site = U.callsite(2, ctx.simRoot)
        local file, line = site:match '^(.*):(%d+)$'
        return file or site, tonumber(line) or 0
    end

    function debuglib.handle_ref(handle)
        ctx.handle:ref(handle)
    end

    function debuglib.handle_unref(handle)
        ctx.handle:unref(handle)
    end

    function debuglib.gchash(tbl, hash)
        return ctx.gchash:bind(tbl, hash)
    end

    return debuglib
end

-----------------------------------------------------------------------------
-- jass.console
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-- jass.message
-----------------------------------------------------------------------------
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
-----------------------------------------------------------------------------
-- jass.bignum — 简化实现：数值范围受限，但 hex/bin/sha1 可用
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-- jass.hook — 默认转发到 jass.common，可覆盖
-----------------------------------------------------------------------------
-----------------------------------------------------------------------------
-- jass.dzapi / network / debugger / snapshot —— 平台/网络扩展，安全空实现
-----------------------------------------------------------------------------
local function make_dzapi(ctx)
    local dz = {}
    return setmetatable(dz, {
        __index = function(t, key)
            -- 部分 DzAPI 名称在 jass.japi 已有真实实现（或 Dz 前缀别名），直接复用。
            local japi = ctx.api and ctx.api.modules['jass.japi']
            if type(japi) == 'table' then
                local value = japi[key]
                if value == nil and type(key) == 'string' and not key:match '^Dz' then
                    value = japi['Dz' .. key]
                end
                if value ~= nil then
                    rawset(t, key, value)
                    return value
                end
            end
            local fn = function(...) return nil end
            rawset(t, key, fn)
            return fn
        end,
        __metatable = false,
    })
end

local function make_network(ctx)
    local network = {}
    local state = { callback = nil, calls = 0, last_error = nil }
    ctx.network_state = state
    function network.set_yasio_update_callback(callback)
        if callback == nil then
            state.callback = nil
            return true
        end
        if type(callback) ~= 'function' then return false end
        state.callback = callback
        return true
    end
    function network.poll(...)
        local callback = state.callback
        if type(callback) ~= 'function' then return false end
        state.calls = state.calls + 1
        local ok, err = pcall(callback, ...)
        if not ok then
            state.last_error = tostring(err)
            ctx.errors:capture('runtime', err, { origin = 'network.set_yasio_update_callback' })
            return false
        end
        state.last_error = nil
        return true
    end
    network.dispatch = network.poll

    return network
end

local function make_debugger(ctx)
    local state = { enabled = false, port = 0, connections = 0 }
    function state:set_port(port)
        local n = math.tointeger(tonumber(port) or 0) or 0
        self.port = n
        self.enabled = n > 0
        return self
    end
    function state:connect(port)
        if port ~= nil then self:set_port(port) end
        self.enabled = true
        self.connections = self.connections + 1
        return true
    end
    function state:disconnect()
        self.enabled = false
        self.port = 0
        return true
    end
    ctx.debugger_state = state
    return state
end

local function make_snapshot(ctx)
    local function copy(value, seen)
        if type(value) ~= 'table' then return value end
        if rawget(value, '__rec') ~= nil or ctx.handle:rec_of(value) then return value end
        if seen[value] then return seen[value] end
        local out = {}
        seen[value] = out
        for k, v in pairs(value) do out[copy(k, seen)] = copy(v, seen) end
        return out
    end
    --- 快照当前传入值（深拷贝普通表；句柄代理保持原引用），返回带 n 的参数表。
    return function(...)
        local packed = table.pack(...)
        local out = { n = packed.n }
        local seen = {}
        for i = 1, packed.n do out[i] = copy(packed[i], seen) end
        return out
    end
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
    out['jass.log'] = Log.new(ctx, tostring_args)
    out['jass.storm'] = make_storm(ctx)
    out['jass.lni'] = make_lni(ctx)
    out['jass.slk'] = make_slk(ctx)
    out['jass.runtime'] = make_runtime(ctx)
    out['jass.debug'] = make_debug(ctx, api)
    out['jass.console'] = Console.new(ctx, tostring_args)
    out['jass.message'] = Message.new(ctx, api)
    out['jass.selector'] = make_selector(ctx)
    out['jass.globals'] = require('sim.modules.globals').new(ctx, api)
    out['jass.bignum'] = BigNum.new()
    out['jass.hook'] = Hook.new(ctx, api)
    out['jass.dzapi'] = make_dzapi(ctx)
    out['network'] = make_network(ctx)
    out['debugger'] = make_debugger(ctx)
    out['snapshot'] = make_snapshot(ctx)
    out['libxl'] = make_libxl(ctx)
    out['yasio'] = make_yasio(ctx)
    out['lpeglabel'] = require 'sim.modules.lpeglabel'.new(ctx, api)
    local ffi_factory = require 'sim.modules.ffi'
    out['ffi'] = ffi_factory.new(ctx, api)

    -- -----------------------------------------------------------------------
    -- YDWE 兼容：jass.common 是动态代理，而不是纯静态表。
    --   * 先找 common 的 native/常量；
    --   * 再找 jass.code 的 Blizzard.j 函数/常量（SIM 把这块拆到了 jass.code）；
    --   * 最后回退到 jass.globals（地图 war3map.j 的全局变量）。
    -- YDWE 的 __pairs 只迭代 JASS 函数；SIM 的 common 原始表还含 426 个常量，
    -- 这里过滤为函数，避免 pairs(jass.common) 比 YDWE 多出常量。
    -- unknown 的 jass.common 赋值在 YDWE 被忽略，只有有效 JASS 全局才写入。
    -- -----------------------------------------------------------------------
    local common = api.modules['jass.common']
    local code = api.modules['jass.code']
    local ai = api.modules['jass.ai']
    local globals = out['jass.globals']
    if type(common) == 'table' and getmetatable(common) == nil then
        setmetatable(common, {
            __index = function(_, key)
                local value = rawget(common, key)
                if value ~= nil then return value end
                if code then
                    value = rawget(code, key)
                    if value ~= nil then return value end
                end
                if globals then return globals[key] end
                return nil
            end,
            __newindex = function(_, key, value)
                if rawget(common, key) ~= nil then
                    rawset(common, key, value)
                    return
                end
                -- 与 YDWE 一样，只写已声明的 JASS 全局；未知名称忽略。
                local def = ctx.globals_info and ctx.globals_info.definition_map
                    and ctx.globals_info.definition_map[key]
                if def and globals then globals[key] = value end
            end,
            __pairs = function(self)
                local key
                return function()
                    while true do
                        key = next(self, key)
                        if key == nil then return nil end
                        local value = rawget(self, key)
                        if type(value) == 'function' then return key, value end
                    end
                end
            end,
        })
    end
    if type(ai) == 'table' and getmetatable(ai) == nil then
        -- YDWE 的 jass.ai 是只读动态代理（__newindex 无操作）。
        setmetatable(ai, {
            __newindex = function(_, _, _) end,
        })
    end
    return out
end

M.parse_lni = parse_lni
M.tostring_args = tostring_args

return M
