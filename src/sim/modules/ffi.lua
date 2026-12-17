-- sim/modules/ffi.lua — LuaJIT 风格 FFI 的本地模拟
--
-- 真实平台用 LuaJIT + jass.dll 提供 ffi；地图脚本常用来：
--   * ffi.cdef 声明 WinAPI
--   * ffi.new('char[?]', n) 分配缓冲
--   * ffi.C.MultiByteToWideChar / WideCharToMultiByte 做编码转换
--   * ffi.string(buffer, len) 取回字符串
--
-- 本模块用 table 模拟 cdata 缓冲，并实现上述两个编码转换函数（UTF-8/UTF-16/ANSI 近似）。
-- 其它 C 函数返回 0，调用不会崩溃；需要真实 C 行为时请在本地补桩。

local M = {}

local function u32(n) return n & 0xFFFFFFFF end

-- 简易 UTF-8 编码/解码 -------------------------------------------------------
local function utf8_decode(s)
    local out = {}
    local i = 1
    local n = #s
    while i <= n do
        local b = s:byte(i)
        local cp, extra
        if b < 0x80 then
            cp, extra = b, 0
        elseif b >= 0xC2 and b <= 0xDF then
            cp, extra = b & 0x1F, 1
        elseif b >= 0xE0 and b <= 0xEF then
            cp, extra = b & 0x0F, 2
        elseif b >= 0xF0 and b <= 0xF4 then
            cp, extra = b & 0x07, 3
        else
            cp, extra = 0xFFFD, 0
        end
        for k = 1, extra do
            local c = s:byte(i + k)
            if not c or c < 0x80 or c > 0xBF then
                cp = 0xFFFD
                break
            end
            cp = (cp << 6) | (c & 0x3F)
        end
        out[#out + 1] = cp
        i = i + extra + 1
    end
    return out
end

local function utf8_encode(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 | (cp >> 6), 0x80 | (cp & 0x3F))
    elseif cp < 0x10000 then
        return string.char(0xE0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3F), 0x80 | (cp & 0x3F))
    end
    return string.char(0xF0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3F),
        0x80 | ((cp >> 6) & 0x3F), 0x80 | (cp & 0x3F))
end

-----------------------------------------------------------------------------
-- cdata 缓冲
-----------------------------------------------------------------------------
local buffer_mt = {}
buffer_mt.__index = function(self, key)
    if type(key) == 'number' then return self.data[key] or 0 end
    return nil
end
buffer_mt.__newindex = function(self, key, value)
    if type(key) == 'number' then
        self.data[key] = value
    else
        rawset(self, key, value)
    end
end
buffer_mt.__len = function(self) return self.size end
buffer_mt.__tostring = function(self)
    return string.format('cdata<%s[%d]>', self.elem, self.size)
end

local function new_buffer(elem, size)
    return setmetatable({
        __ffi_buffer = true,
        elem = elem,
        size = size,
        data = {},
    }, buffer_mt)
end

-- 结构体数组：ffi.new('OVERLAPPED[1]') 里的 [0] 应返回可按字段读写的结构体。
-- 常见 WinAPI 结构体（OVERLAPPED、FILE_NOTIFY_INFORMATION 等）没有 cdef 布局可查，
-- 这里用普通 table 作为结构体，字段任意赋值；ffi.fill 会清空字段。
local struct_array_mt = {}
struct_array_mt.__index = function(self, key)
    if type(key) == 'number' then
        local value = self.data[key]
        if value == nil then
            value = {}
            self.data[key] = value
        end
        return value
    end
    return nil
end
struct_array_mt.__newindex = function(self, key, value)
    if type(key) == 'number' then
        self.data[key] = value
    else
        rawset(self, key, value)
    end
end
struct_array_mt.__len = function(self) return self.size end
struct_array_mt.__tostring = function(self)
    return string.format('cdata<%s[%d]>', self.elem, self.size)
end

local function new_struct_array(elem, size)
    return setmetatable({
        __ffi_struct_array = true,
        elem = elem,
        size = size,
        data = {},
    }, struct_array_mt)
end

-- 常见标量数组类型继续走字节/数值 buffer；其它名字按结构体数组处理。
local PRIMITIVE_ARRAY_ELEMS = {}
for _, name in ipairs {
    'char', 'signed char', 'unsigned char', 'short', 'unsigned short', 'int',
    'unsigned int', 'long', 'unsigned long', 'long long', 'unsigned long long',
    'int8_t', 'uint8_t', 'int16_t', 'uint16_t', 'int32_t', 'uint32_t', 'int64_t',
    'uint64_t', 'size_t', 'ssize_t', 'ptrdiff_t', 'intptr_t', 'uintptr_t',
    'float', 'double', 'bool', 'DWORD', 'WORD', 'BYTE', 'WCHAR', 'UINT', 'INT',
    'LONG', 'ULONG', 'HANDLE', 'wchar_t',
} do PRIMITIVE_ARRAY_ELEMS[name] = true end

local function parse_ctype(ct)
    local elem, dim = tostring(ct):match '^([%w_]+)%s*%[(%??%d*)%]$'
    if not elem then
        return tostring(ct), false, nil
    end
    return elem, dim == '?', tonumber(dim) or nil
end

-----------------------------------------------------------------------------
-- 编码转换（模拟 WinAPI）
-----------------------------------------------------------------------------
local function read_bytes(src, len)
    -- src 可以是 Lua 字符串，也可以是 char[] 缓冲
    if type(src) == 'string' then
        if len and len > 0 then return src:sub(1, len) end
        return src
    end
    if type(src) == 'table' and src.__ffi_buffer then
        local out = {}
        local n = len and len > 0 and len or src.size
        for i = 1, n do out[i] = string.char(src.data[i] or 0) end
        return table.concat(out)
    end
    return ''
end

local function read_wide(src, len)
    if type(src) == 'string' then
        -- 直接把字符串按 UTF-8 解码成码点
        return utf8_decode(src)
    end
    if type(src) == 'table' and src.__ffi_buffer then
        local out = {}
        local n = len and len > 0 and len or src.size
        for i = 1, n do
            local unit = src.data[i] or 0
            -- 处理代理对
            if unit >= 0xD800 and unit <= 0xDBFF then
                local low = src.data[i + 1] or 0
                if low >= 0xDC00 and low <= 0xDFFF then
                    out[#out + 1] = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
                    n = n - 1
                    i = i + 1
                else
                    out[#out + 1] = unit
                end
            else
                out[#out + 1] = unit
            end
        end
        return out
    end
    return {}
end

local function write_wide(dst, codepoints, limit)
    local count = 0
    for _, cp in ipairs(codepoints) do
        if cp >= 0x10000 then
            local v = cp - 0x10000
            local hi = 0xD800 + (v >> 10)
            local lo = 0xDC00 + (v & 0x3FF)
            if dst then
                dst.data[count + 1] = hi; dst.data[count + 2] = lo
            end
            count = count + 2
        else
            if dst then dst.data[count + 1] = cp end
            count = count + 1
        end
    end
    return count
end

local function write_bytes(dst, bytes, limit)
    if not dst then return #bytes end
    local n = limit and limit > 0 and math.min(limit, #bytes) or #bytes
    for i = 1, n do dst.data[i] = bytes:byte(i) end
    return n
end

local function codepoints_to_utf8(cps)
    local parts = {}
    for _, cp in ipairs(cps) do parts[#parts + 1] = utf8_encode(cp) end
    return table.concat(parts)
end

local function codepoints_to_ansi(cps)
    local parts = {}
    for _, cp in ipairs(cps) do
        if cp < 256 then
            parts[#parts + 1] = string.char(cp)
        else
            parts[#parts + 1] = '?'
        end
    end
    return table.concat(parts)
end

local function c_multi_byte_to_wide(ctx, codePage, flags, src, cb, dst, cch)
    local bytes = read_bytes(src, cb)
    local cps
    if codePage == 65001 then
        cps = utf8_decode(bytes)
    else
        -- ANSI 代码页：按单字节近似
        cps = {}
        for i = 1, #bytes do cps[i] = bytes:byte(i) end
    end
    if dst == nil then return #cps end
    return write_wide(dst, cps, cch)
end

local function c_wide_to_multi_byte(ctx, codePage, flags, src, cch, dst, cb, defchar, used)
    local cps = read_wide(src, cch)
    local bytes
    if codePage == 65001 then
        bytes = codepoints_to_utf8(cps)
    else
        bytes = codepoints_to_ansi(cps)
    end
    if dst == nil then return #bytes end
    return write_bytes(dst, bytes, cb)
end

-----------------------------------------------------------------------------
-- ffi 模块
-----------------------------------------------------------------------------
function M.new(ctx, api)
    local ffi = {
        os = 'Windows',
        arch = 'x86',
        C = nil, -- 下面赋值
    }

    ffi.cdef = function(def, ...) return nil end

    ffi.load = function(name, global)
        return setmetatable({}, {
            __index = function(_, fname)
                return function(...) return 0 end
            end,
            __name = tostring(name),
        })
    end

    ffi.new = function(ct, nelem, init, ...)
        local elem, dynamic, declared = parse_ctype(ct)
        local size
        if type(nelem) == 'number' then
            size = nelem > 0 and nelem or 1
        elseif dynamic then
            size = 1
        elseif declared then
            size = declared
        else
            size = 1
        end
        -- 非标量数组（例如 OVERLAPPED[1]）按“结构体数组”模拟；[0].field 可读写。
        if declared and not dynamic and not PRIMITIVE_ARRAY_ELEMS[elem] then
            return new_struct_array(elem, size)
        end
        -- ffi.new('char[1]', 0) 里的第二个参数其实是初始值
        local buf = new_buffer(elem, size)
        if init ~= nil and type(init) == 'number' then
            buf.data[1] = init
        end
        return buf
    end

    ffi.typeof = function(ct, ...)
        return { __ffi_ctype = true, ctype = tostring(ct) }
    end

    ffi.cast = function(ct, value)
        if type(value) == 'number' then return value end
        if type(value) == 'string' then return value end
        return 0
    end

    ffi.gc = function(cdata, finalizer) return cdata end
    ffi.sizeof = function(ct, nelem)
        local elem = type(ct) == 'table' and ct.elem or tostring(ct)
        local base = (elem == 'wchar_t') and 2 or 4
        if type(ct) == 'table' and ct.__ffi_struct_array then base = 32 end
        return base * (nelem or 1)
    end
    ffi.alignof = function(ct) return 4 end
    ffi.offsetof = function(ct, field) return 0 end
    ffi.istype = function(ct, obj) return false end
    ffi.errno = function(newerr) return 0 end
    ffi.abi = function(param) return false end
    ffi.metatype = function(ct, metatable) return ct end

    ffi.string = function(ptr, len)
        if type(ptr) == 'string' then
            if len then return ptr:sub(1, len) end
            return ptr
        end
        if type(ptr) == 'table' and ptr.__ffi_buffer then
            if ptr.elem == 'wchar_t' then
                local cps = read_wide(ptr, len)
                return codepoints_to_utf8(cps)
            end
            return read_bytes(ptr, len)
        end
        return ''
    end

    ffi.copy = function(dst, src, len)
        if type(dst) == 'table' and dst.__ffi_buffer then
            if type(src) == 'string' then
                for i = 1, math.min(len or #src, dst.size) do
                    dst.data[i] = src:byte(i) or 0
                end
            elseif type(src) == 'table' and src.__ffi_buffer then
                for i = 1, math.min(len or src.size, dst.size) do
                    dst.data[i] = src.data[i] or 0
                end
            end
        end
        return dst
    end

    ffi.fill = function(dst, len, c)
        if type(dst) == 'table' and dst.__ffi_struct_array then
            -- 结构体按字段存储；清空每个元素即等价于填 0。
            for key in pairs(dst.data) do dst.data[key] = {} end
        elseif type(dst) == 'table' and dst.__ffi_buffer then
            for i = 1, math.min(len or dst.size, dst.size) do
                dst.data[i] = c or 0
            end
        end
        return dst
    end

    local C = {}
    setmetatable(C, {
        __index = function(t, name)
            local fn
            if name == 'MultiByteToWideChar' then
                fn = function(codePage, flags, src, cb, dst, cch)
                    return c_multi_byte_to_wide(ctx, codePage, flags, src, cb, dst, cch)
                end
            elseif name == 'WideCharToMultiByte' then
                fn = function(codePage, flags, src, cch, dst, cb, defchar, used)
                    return c_wide_to_multi_byte(ctx, codePage, flags, src, cch, dst, cb, defchar, used)
                end
            elseif name == 'lstrlenW' then
                fn = function(p) return #read_wide(p) end
            elseif name == 'lstrlenA' then
                fn = function(p) return #read_bytes(p) end
            elseif name == 'GetLastError' then
                fn = function() return 0 end
            else
                fn = function(...) return 0 end
            end
            rawset(t, name, fn)
            return fn
        end,
        __metatable = false,
    })
    ffi.C = C

    return ffi
end

return M
