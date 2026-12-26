-- xlsx.lua — self-contained FFI wrapper for xlsx_reader.dll (Lua 5.4 x86).
-- Loads the sibling pure-C-ABI DLL through LuaJIT-style `ffi` and decodes the
-- JSON result to plain Lua tables. No SIM / jass-vm dependencies.
--
--   local xlsx = require 'xlsx'
--   local wb, err = xlsx.read('book.xlsx')        -- or xlsx:read('book.xlsx')
--   local json, err = xlsx.read_json('book.xlsx')
--   print(xlsx.version(), xlsx.lua_compat())
--
-- null inside JSON arrays becomes `xlsx.json_null` (so array indices stay
-- stable); null object fields are omitted (nil). Use xlsx.is_null(v).

local M = {
    _VERSION = '0.1.0',
    _wrapper = 'ffi',
    _lua_target = '5.4 x86',
}

local NULL = {}
M.json_null = NULL
function M.is_null(v) return v == NULL end

-- ---------------------------------------------------------------------------
-- JSON decoder (pure Lua 5.3/5.4; no SIM modules)
-- ---------------------------------------------------------------------------

local function utf8_codepoint(cp)
    if cp < 0x80 then
        return string.char(cp)
    elseif cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
    elseif cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096),
            0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    end
    return string.char(0xF0 + math.floor(cp / 262144),
        0x80 + math.floor(cp / 4096) % 64,
        0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

local function json_decode(text)
    if type(text) ~= 'string' then return nil, 'json_decode: text must be a string' end
    local len = #text
    local pos = 1

    local function fail(msg)
        error(string.format('%s at byte %d', msg, pos), 0)
    end
    local function skip_ws()
        while pos <= len do
            local b = text:byte(pos)
            if b == 32 or b == 9 or b == 10 or b == 13 then pos = pos + 1 else break end
        end
    end
    local function parse_string()
        pos = pos + 1 -- opening quote
        local out = {}
        local start = pos
        while pos <= len do
            local b = text:byte(pos)
            if b == 34 then -- quote
                if pos > start then out[#out + 1] = text:sub(start, pos - 1) end
                pos = pos + 1
                return table.concat(out)
            elseif b == 92 then -- backslash
                if pos > start then out[#out + 1] = text:sub(start, pos - 1) end
                pos = pos + 1
                local esc = text:sub(pos, pos)
                if esc == '"' then out[#out + 1] = '"'
                elseif esc == '\\' then out[#out + 1] = '\\'
                elseif esc == '/' then out[#out + 1] = '/'
                elseif esc == 'b' then out[#out + 1] = '\b'
                elseif esc == 'f' then out[#out + 1] = '\f'
                elseif esc == 'n' then out[#out + 1] = '\n'
                elseif esc == 'r' then out[#out + 1] = '\r'
                elseif esc == 't' then out[#out + 1] = '\t'
                elseif esc == 'u' then
                    local hex = text:sub(pos + 1, pos + 4)
                    if #hex ~= 4 or not hex:match('^%x%x%x%x$') then fail('bad \\u escape') end
                    local cp = tonumber(hex, 16)
                    pos = pos + 4
                    if cp >= 0xD800 and cp <= 0xDBFF then
                        if text:sub(pos + 1, pos + 2) ~= '\\u' then fail('missing low surrogate') end
                        local low = text:sub(pos + 3, pos + 6)
                        if not low:match('^%x%x%x%x$') then fail('bad low surrogate') end
                        low = tonumber(low, 16)
                        cp = 0x10000 + (cp - 0xD800) * 0x400 + (low - 0xDC00)
                        pos = pos + 6
                    end
                    out[#out + 1] = utf8_codepoint(cp)
                else
                    fail('bad escape')
                end
                pos = pos + 1
                start = pos
            elseif b < 32 then
                fail('control character in string')
            else
                pos = pos + 1
            end
        end
        fail('unterminated string')
    end
    local parse_value
    local function parse_array()
        pos = pos + 1 -- [
        local arr = {}
        skip_ws()
        if text:byte(pos) == 93 then pos = pos + 1; return arr end
        while true do
            skip_ws()
            local v = parse_value()
            arr[#arr + 1] = (v == NULL) and NULL or v
            skip_ws()
            local b = text:byte(pos)
            if b == 44 then pos = pos + 1
            elseif b == 93 then pos = pos + 1; return arr
            else fail('expected , or ]') end
        end
    end
    local function parse_object()
        pos = pos + 1 -- {
        local obj = {}
        skip_ws()
        if text:byte(pos) == 125 then pos = pos + 1; return obj end
        while true do
            skip_ws()
            if text:byte(pos) ~= 34 then fail('expected string key') end
            local key = parse_string()
            skip_ws()
            if text:byte(pos) ~= 58 then fail('expected :') end
            pos = pos + 1
            skip_ws()
            local value = parse_value()
            if value ~= NULL then obj[key] = value end
            skip_ws()
            local b = text:byte(pos)
            if b == 44 then pos = pos + 1
            elseif b == 125 then pos = pos + 1; return obj
            else fail('expected , or }') end
        end
    end
    parse_value = function()
        skip_ws()
        if pos > len then fail('unexpected end') end
        local b = text:byte(pos)
        if b == 34 then return parse_string()
        elseif b == 123 then return parse_object()
        elseif b == 91 then return parse_array()
        elseif text:sub(pos, pos + 3) == 'true' then pos = pos + 4; return true
        elseif text:sub(pos, pos + 4) == 'false' then pos = pos + 5; return false
        elseif text:sub(pos, pos + 3) == 'null' then pos = pos + 4; return NULL
        end
        local num = text:match('^-?%d+%.?%d*[eE]?[+-]?%d*', pos)
        if num then
            pos = pos + #num
            local n = tonumber(num)
            if n == nil then fail('bad number') end
            return n
        end
        fail('unexpected value')
    end

    local ok, value = pcall(function()
        skip_ws()
        local v = parse_value()
        skip_ws()
        if pos <= len then fail('trailing data') end
        return v
    end)
    if not ok then return nil, tostring(value) end
    if value == NULL then return nil end
    return value
end

M._decode_json = json_decode
M.json_decode = json_decode

-- ---------------------------------------------------------------------------
-- FFI loading
-- ---------------------------------------------------------------------------

local ffi_ok, ffi = pcall(require, 'ffi')
local cdef_done = false
local lib = nil
local lib_path = nil
local load_errors = {}

local CDEF = [[
const char* xlsx_version(void);
const char* xlsx_reader_version(void);
const char* xlsx_lua_compat(void);
const char* xlsx_last_error(void);
char* xlsx_read_json(const char* path);
char* xlsx_read_json_len(const char* path, size_t* out_len);
char* xlsx_read_json_bytes(const uint8_t* data, size_t len);
char* xlsx_read_json_bytes_len(const uint8_t* data, size_t len, size_t* out_len);
void xlsx_free(char* ptr);
uint32_t xlsx_abi_version(void);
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
    add(dir .. '/xlsx_reader.dll')
    add(dir .. '/xlsx_reader_lua53_x86.dll')
    add(dir .. '/xlsx_reader_lua54_x86.dll')
    add('xlsx_reader.dll')
    return out
end

--- load_dll([path]) -> ffi lib | nil, err. Override path with `xlsx.dll_path=...`.
function M.load_dll(path)
    if lib then return lib end
    if not ffi_ok then
        return nil, '无法加载 ffi 模块: ' .. tostring(ffi)
    end
    if not cdef_done then
        local ok, err = pcall(ffi.cdef, CDEF)
        if not ok then
            -- Already-defined declarations are acceptable on wrapper reload.
            if not tostring(err):lower():find('redefin') then
                return nil, 'ffi.cdef 失败: ' .. tostring(err)
            end
        end
        cdef_done = true
    end
    load_errors = {}
    for _, candidate in ipairs(candidates(path)) do
        local ok, handle = pcall(ffi.load, candidate)
        if ok and handle then
            lib = handle
            lib_path = candidate
            M.dll_path = candidate
            return lib
        end
        load_errors[#load_errors + 1] = candidate .. ': ' .. tostring(handle)
    end
    return nil, '无法加载 xlsx_reader DLL:\n  ' .. table.concat(load_errors, '\n  ')
end

function M.use_dll(path)
    lib = nil
    lib_path = nil
    cdef_done = false
    M.dll_path = path
    return M.load_dll(path)
end

function M.has_reader()
    local handle, err = M.load_dll()
    return handle ~= nil, handle and lib_path or err
end

local function c_str(handle, name)
    local p = handle[name]()
    if p == nil then return nil end
    return ffi.string(p)
end

function M.version()
    local handle = M.load_dll()
    if handle then
        local v = c_str(handle, 'xlsx_version')
        if v then return v end
    end
    return M._VERSION
end

function M.lua_compat()
    local handle = M.load_dll()
    if handle then
        local v = c_str(handle, 'xlsx_lua_compat')
        if v then return v end
    end
    return nil
end

local function looks_like_xlsx(data)
    if #data < 4 then return false end
    local sig = data:sub(1, 4)
    return sig == 'PK\003\004' or sig == 'PK\005\006' or sig == 'PK\007\008'
end

--- read_json(path_or_bytes) -> JSON string | nil, err
function M.read_json(a, b)
    local path = (type(a) == 'table') and b or a
    if type(path) ~= 'string' or path == '' then
        return nil, 'xlsx.read_json: path or binary data must be a non-empty string'
    end
    if looks_like_xlsx(path) then return M.read_json_bytes(path) end
    local handle, err = M.load_dll()
    if not handle then return nil, err end
    local ok, result, err = pcall(function()
        local n = #path
        local buf = ffi.new('char[?]', n + 1)
        ffi.copy(buf, path, n)
        buf[n] = 0
        local out_len = ffi.new('size_t[1]')
        local ptr
        if handle.xlsx_read_json_len ~= nil then
            ptr = handle.xlsx_read_json_len(buf, out_len)
        else
            ptr = handle.xlsx_read_json(buf)
        end
        if ptr == nil or tonumber(ffi.cast('intptr_t', ptr)) == 0 then
            local ep = handle.xlsx_last_error()
            local msg = (ep ~= nil) and ffi.string(ep) or 'unknown error'
            return nil, msg
        end
        local length = tonumber(out_len[0])
        local out
        if length and length > 0 then
            out = ffi.string(ptr, length)
        else
            out = ffi.string(ptr)
        end
        handle.xlsx_free(ptr)
        return out
    end)
    if not ok then return nil, 'xlsx FFI 调用失败: ' .. tostring(result) end
    if result == nil then return nil, err or 'xlsx: unknown error' end
    return result
end

--- read(path) -> workbook table | nil, err
function M.read(a, b)
    local json, err = M.read_json(a, b)
    if not json then return nil, err end
    return json_decode(json)
end

--- read_json_bytes(data) -> JSON string | nil, err
--- `data` is the raw .xlsx/.xlsm byte string; no filesystem path is needed.
function M.read_json_bytes(a, b)
    local data = (type(a) == 'table') and b or a
    if type(data) ~= 'string' then
        return nil, 'xlsx.read_json_bytes: data must be a binary string'
    end
    local handle, err = M.load_dll()
    if not handle then return nil, err end
    local ok, result, err = pcall(function()
        local n = #data
        local buf = ffi.new('uint8_t[?]', math.max(1, n))
        if n > 0 then ffi.copy(buf, data, n) end
        local out_len = ffi.new('size_t[1]')
        local ptr
        if handle.xlsx_read_json_bytes_len ~= nil then
            ptr = handle.xlsx_read_json_bytes_len(buf, n, out_len)
        else
            ptr = handle.xlsx_read_json_bytes(buf, n)
        end
        if ptr == nil or tonumber(ffi.cast('intptr_t', ptr)) == 0 then
            local ep = handle.xlsx_last_error()
            local msg = (ep ~= nil) and ffi.string(ep) or 'unknown error'
            return nil, msg
        end
        local length = tonumber(out_len[0])
        local out
        if length and length > 0 then
            out = ffi.string(ptr, length)
        else
            out = ffi.string(ptr)
        end
        handle.xlsx_free(ptr)
        return out
    end)
    if not ok then return nil, 'xlsx FFI 调用失败: ' .. tostring(result) end
    if result == nil then return nil, err or 'xlsx: unknown error' end
    return result
end

--- read_bytes(data) -> workbook table | nil, err
--- `data` is the raw .xlsx/.xlsm byte string; no filesystem path is needed.
function M.read_bytes(a, b)
    local json, err = M.read_json_bytes(a, b)
    if not json then return nil, err end
    return json_decode(json)
end

M.load = M.read
M.read_xlsx = M.read
M.load_xlsx = M.read
M.open = M.read
M.load_bytes = M.read_bytes
M.read_xlsx_bytes = M.read_bytes
M.open_bytes = M.read_bytes

return M
