-- bignum.lua — FFI wrapper for bignum.dll (Lua 5.4 x86), compatible with the
-- public jass.bignum API: hex/bin/new/sha1 + big:powmod()/tostring/#.
-- No SIM dependencies. Load the DLL through LuaJIT-style `ffi`.
--
--   local bn = require 'bignum'
--   local a = bn.new(bn.bin('00000005'))
--   local e = bn.new(bn.bin('00000075'))
--   local m = bn.new(bn.bin('00000013'))
--   print(bn.hex(tostring(a:powmod(e, m))))   --> '01'
--   print(bn.hex(bn.sha1('abc')))

local M = {
    _VERSION = '0.1.0',
    _wrapper = 'ffi',
    _lua_target = '5.4 x86',
}

--- 小端二进制字节串 -> 大写十六进制（大端数值表示），与 jass.bignum.hex 一致。
function M.hex(binary)
    local data = tostring(binary or '')
    local out = {}
    for i = #data, 1, -1 do
        out[#out + 1] = string.format('%02X', data:byte(i))
    end
    return table.concat(out)
end

--- 大端十六进制字符串 -> 小端二进制字节串（要求偶数长度；非法字符按 0，YDWE 语义）。
function M.bin(hex)
    local text = tostring(hex or '')
    if #text % 2 ~= 0 then
        error('jass.bignum.bin: hexadecimal string must have even length', 2)
    end
    local function nibble(ch)
        local byte = ch:byte()
        if byte >= 48 and byte <= 57 then return byte - 48 end
        if byte >= 65 and byte <= 70 then return byte - 55 end
        if byte >= 97 and byte <= 102 then return byte - 87 end
        return 0
    end
    local count = #text // 2
    local out = {}
    for i = 1, count do
        local hi = nibble(text:sub(i * 2 - 1, i * 2 - 1))
        local lo = nibble(text:sub(i * 2, i * 2))
        out[count - i + 1] = string.char((hi << 4) | lo)
    end
    return table.concat(out)
end

local function canonical(bytes)
    local n = #bytes
    while n > 0 and bytes:byte(n) == 0 do n = n - 1 end
    if n == #bytes then return bytes end
    return bytes:sub(1, n)
end

local Big = {}
Big.__index = Big

local function new_big(bytes)
    return setmetatable({ bytes = canonical(bytes) }, Big)
end

function M.new(binary)
    local data = binary == nil and '' or tostring(binary)
    return new_big(data)
end

function Big.__tostring(self) return self.bytes end
function Big.__len(self) return #self.bytes end

-- ---------------------------------------------------------------------------
-- FFI DLL
-- ---------------------------------------------------------------------------

local ffi_ok, ffi = pcall(require, 'ffi')
local cdef_done = false
local lib = nil
local load_errors = {}

local CDEF = [[
const char* bignum_version(void);
const char* bignum_lua_compat(void);
const char* bignum_last_error(void);
int bignum_sha1(const uint8_t* data, size_t len, uint8_t* out20);
int bignum_powmod(const uint8_t* base, size_t blen,
                  const uint8_t* exp, size_t elen,
                  const uint8_t* modulus, size_t mlen,
                  uint8_t* out, size_t out_cap);
]]

local function script_dir()
    local src = debug.getinfo(1, 'S').source or ''
    src = src:gsub('^@', ''):gsub('\\', '/')
    return src:match('^(.*)/[^/]*$') or '.'
end

local function candidates(extra)
    local out, seen = {}, {}
    local function add(p)
        if type(p) == 'string' and p ~= '' and not seen[p] then
            seen[p] = true
            out[#out + 1] = p
        end
    end
    add(extra)
    add(M.dll_path)
    local dir = script_dir()
    add(dir .. '/bignum.dll')
    add(dir .. '/bignum_lua53_x86.dll')
    add(dir .. '/bignum_lua54_x86.dll')
    add('bignum.dll')
    return out
end

function M.load_dll(path)
    if lib then return lib end
    if not ffi_ok then
        return nil, '无法加载 ffi 模块: ' .. tostring(ffi)
    end
    if not cdef_done then
        local ok, err = pcall(ffi.cdef, CDEF)
        if not ok and not tostring(err):lower():find('redefin') then
            return nil, 'ffi.cdef 失败: ' .. tostring(err)
        end
        cdef_done = true
    end
    load_errors = {}
    for _, candidate in ipairs(candidates(path)) do
        local ok, handle = pcall(ffi.load, candidate)
        if ok and handle then
            lib = handle
            M.dll_path = candidate
            return lib
        end
        load_errors[#load_errors + 1] = candidate .. ': ' .. tostring(handle)
    end
    return nil, '无法加载 bignum DLL:\n  ' .. table.concat(load_errors, '\n  ')
end

function M.use_dll(path)
    lib = nil
    cdef_done = false
    M.dll_path = path
    return M.load_dll(path)
end

local function require_lib()
    local handle, err = M.load_dll()
    if not handle then error(err, 3) end
    return handle
end

function M.version()
    local handle = M.load_dll()
    if handle then
        local p = handle.bignum_version()
        if p ~= nil then return ffi.string(p) end
    end
    return M._VERSION
end

function M.lua_compat()
    local handle = M.load_dll()
    if handle then
        local p = handle.bignum_lua_compat()
        if p ~= nil then return ffi.string(p) end
    end
    return nil
end

local function lib_error(handle)
    local p = handle.bignum_last_error()
    local msg = (p ~= nil) and ffi.string(p) or 'unknown error'
    return (msg:gsub('^bignum:', 'jass.bignum:'))
end

local function input_buffer(data)
    local n = #data
    local buf = ffi.new('uint8_t[?]', math.max(1, n))
    if n > 0 then ffi.copy(buf, data, n) end
    return buf, n
end

function M.sha1(data)
    local handle = require_lib()
    local text = data == nil and '' or tostring(data)
    local buf, n = input_buffer(text)
    local out = ffi.new('uint8_t[20]')
    local rc = handle.bignum_sha1(buf, n, out)
    if rc ~= 0 then error(lib_error(handle), 2) end
    return ffi.string(out, 20)
end

local function validate(value, label)
    if type(value) ~= 'table' or getmetatable(value) ~= Big then
        error('jass.bignum: ' .. (label or 'value') .. ' must be a jbignum_t', 3)
    end
    return value.bytes
end

function Big:powmod(exponent, modulus)
    local handle = require_lib()
    local base_bytes = validate(self, 'base')
    local exp_bytes = validate(exponent, 'exponent')
    local mod_bytes = validate(modulus, 'modulus')
    local bbuf, blen = input_buffer(base_bytes)
    local ebuf, elen = input_buffer(exp_bytes)
    local mbuf, mlen = input_buffer(mod_bytes)
    local cap = math.max(1, mlen)
    local out = ffi.new('uint8_t[?]', cap)
    local n = handle.bignum_powmod(bbuf, blen, ebuf, elen, mbuf, mlen, out, cap)
    if n < 0 then error(lib_error(handle), 2) end
    local result = (n > 0) and ffi.string(out, n) or ''
    return new_big(result)
end

M._new_big = new_big
M._sha1 = M.sha1

return M
