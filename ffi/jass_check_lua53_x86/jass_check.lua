-- jass_check.lua — FFI wrapper for jass_check.dll (Lua 5.3 x86).
-- Wraps jass_vm::check_with_common: parse/type-check JASS against embedded
-- common.j + optional extension prelude. Does not execute scripts.
--
--   local jc = require 'jass_check'
--   local r, err = jc.check(script_text, prelude_text)
--   local r2 = jc.check_file('war3map.j', prelude_text)

local M = {
    _VERSION = '0.1.0',
    _wrapper = 'ffi',
    _lua_target = '5.3 x86',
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
local ffi_ok, ffi = pcall(require, 'ffi')
local cdef_done = false
local lib = nil
local lib_path = nil
local load_errors = {}

local CDEF = [[
const char* jass_check_version(void);
const char* jass_check_lua_compat(void);
const char* jass_check_last_error(void);
char* jass_check_json(const char* extension_prelude, const char* script);
char* jass_check_json_len(const char* extension_prelude, const char* script, size_t* out_len);
char* jass_check_file_json(const char* extension_prelude, const char* script_path);
char* jass_check_file_json_len(const char* extension_prelude, const char* script_path, size_t* out_len);
void jass_check_free(char* ptr);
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
    add(dir .. '/jass_check.dll')
    add(dir .. '/jass_check_lua53_x86.dll')
    add(dir .. '/jass_check_lua54_x86.dll')
    add('jass_check.dll')
    return out
end

function M.load_dll(path)
    if lib then return lib end
    if not ffi_ok then return nil, '无法加载 ffi 模块: ' .. tostring(ffi) end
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
            lib_path = candidate
            M.dll_path = candidate
            return lib
        end
        load_errors[#load_errors + 1] = candidate .. ': ' .. tostring(handle)
    end
    return nil, '无法加载 jass_check DLL:\n  ' .. table.concat(load_errors, '\n  ')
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
        local v = c_str(handle, 'jass_check_version')
        if v then return v end
    end
    return M._VERSION
end

function M.lua_compat()
    local handle = M.load_dll()
    if handle then
        local v = c_str(handle, 'jass_check_lua_compat')
        if v then return v end
    end
    return nil
end

local function to_cstr(text)
    local n = #text
    local buf = ffi.new('char[?]', n + 1)
    if n > 0 then ffi.copy(buf, text, n) end
    buf[n] = 0
    return buf
end

local function call_raw(handle, prelude, text, is_file)
    local pbuf = nil
    if type(prelude) == 'string' and prelude ~= '' then
        pbuf = to_cstr(prelude)
    end
    local sbuf = to_cstr(text)
    local out_len = ffi.new('size_t[1]')
    local ptr
    if is_file then
        ptr = handle.jass_check_file_json_len(pbuf, sbuf, out_len)
    else
        ptr = handle.jass_check_json_len(pbuf, sbuf, out_len)
    end
    if ptr == nil or tonumber(ffi.cast('intptr_t', ptr)) == 0 then
        local ep = handle.jass_check_last_error()
        local msg = (ep ~= nil) and ffi.string(ep) or 'unknown error'
        return nil, msg
    end
    local length = tonumber(out_len[0])
    local json
    if length and length > 0 then
        json = ffi.string(ptr, length)
    else
        json = ffi.string(ptr)
    end
    handle.jass_check_free(ptr)
    return json
end

local function pick_args(a, b, c)
    if type(a) == 'table' then return b, c end
    return a, b
end

local function do_check(script, prelude, is_file, want_raw)
    if type(script) ~= 'string' then
        return nil, 'jass_check: script/path must be a string'
    end
    local handle, err = M.load_dll()
    if not handle then return nil, err end
    local ok, result, call_err = pcall(function()
        return call_raw(handle, prelude, script, is_file)
    end)
    if not ok then return nil, 'jass_check FFI 调用失败: ' .. tostring(result) end
    if result == nil then return nil, call_err or 'jass_check: unknown error' end
    if want_raw then return result end
    return json_decode(result)
end

function M.check(a, b, c)
    local script, prelude = pick_args(a, b, c)
    return do_check(script, prelude, false, false)
end

function M.check_json(a, b, c)
    local script, prelude = pick_args(a, b, c)
    return do_check(script, prelude, false, true)
end

function M.check_file(a, b, c)
    local path, prelude = pick_args(a, b, c)
    return do_check(path, prelude, true, false)
end

function M.check_file_json(a, b, c)
    local path, prelude = pick_args(a, b, c)
    return do_check(path, prelude, true, true)
end

M.load = M.check
M.validate = M.check
M.validate_file = M.check_file

return M
