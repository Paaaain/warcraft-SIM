-- sim/util.lua — 通用工具函数（不依赖模拟器状态）
local U                                   = {}

local sbyte, schar                        = string.byte, string.char
local sformat, sgsub, sfind, smatch, ssub = string.format, string.gsub, string.find, string.match, string.sub
local tconcat, tsort                      = table.concat, table.sort
local floor                               = math.floor

function U.trim(s)
    return (sgsub(sgsub(tostring(s), '^%s+', ''), '%s+$', ''))
end

function U.startswith(s, prefix)
    return ssub(s, 1, #prefix) == prefix
end

function U.endswith(s, suffix)
    return suffix == '' or ssub(s, - #suffix) == suffix
end

function U.split(s, sep)
    local out = {}
    if s == nil or s == '' then return out end
    local pattern = '([^' .. sep .. ']+)'
    for part in tostring(s):gmatch(pattern) do
        out[#out + 1] = part
    end
    return out
end

function U.keys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    tsort(out)
    return out
end

function U.count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

function U.copy(t, deep)
    local out = {}
    for k, v in pairs(t) do
        if deep and type(v) == 'table' then
            out[k] = U.copy(v, true)
        else
            out[k] = v
        end
    end
    return out
end

--- 把 Windows/Unix 路径统一成 /，去掉末尾分隔符
function U.normpath(p)
    p = tostring(p or ''):gsub('\\', '/')
    p = p:gsub('/+$', '')
    if p == '' then return '.' end
    return p
end

function U.dirname(p)
    p = U.normpath(p)
    local dir = smatch(p, '^(.*)/[^/]*$')
    if not dir or dir == '' then return '.' end
    return dir
end

function U.basename(p)
    p = U.normpath(p)
    return smatch(p, '([^/]*)$') or p
end

function U.joinpath(...)
    local parts = { ... }
    local out = {}
    for _, part in ipairs(parts) do
        part = U.normpath(part)
        if part ~= '.' and part ~= '' then
            out[#out + 1] = part
        end
    end
    local result = tconcat(out, '/')
    if result == '' then return '.' end
    return result
end

--- 相对路径拼接，允许 .. 上溯
function U.resolve(base, rel)
    base = U.normpath(base)
    local target = (rel:gsub('\\', '/'))
    local parts = {}
    for part in base:gmatch '[^/]+' do parts[#parts + 1] = part end
    for part in target:gmatch '[^/]+' do
        if part == '..' then
            if #parts > 0 then parts[#parts] = nil end
        elseif part ~= '.' then
            parts[#parts + 1] = part
        end
    end
    return tconcat(parts, '/')
end

function U.file_exists(path)
    local f = io.open(path, 'rb')
    if f then
        f:close()
        return true
    end
    return false
end

function U.readfile(path)
    local f, err = io.open(path, 'rb')
    if not f then return nil, err end
    local data = f:read 'a'
    f:close()
    return data
end

function U.writefile(path, data)
    local f, err = io.open(path, 'wb')
    if not f then return false, err end
    f:write(data)
    f:close()
    return true
end

function U.mkdir(path)
    -- Windows: cmd 的 mkdir 可自动创建多级目录
    if U.file_exists(path) then return true end
    os.execute('mkdir "' .. path:gsub('"', '""') .. '" >nul 2>nul')
    return U.file_exists(path)
end

--- 只保留用户脚本帧的简短调用栈，例如 "main.lua:12 <- init.lua:3"
---@param levels integer 最多回溯多少层
---@param skip integer  跳过顶部多少层（默认 0；调用方通常传 1 跳过自己）
function U.short_stack(levels, skip, simRoot)
    levels = levels or 8
    skip = (skip or 0) + 1
    local frames = {}
    for i = skip, 400 do
        local info = debug.getinfo(i, 'Sl')
        if not info then break end
        if info.currentline and info.currentline > 0 and info.source:sub(1, 1) == '@' then
            local src = info.source:sub(2)
            -- 过滤模拟器自身与 C 库的帧
            local internal = false
            if simRoot and simRoot ~= '' then
                local norm = src:gsub('\\', '/'):lower()
                local root = simRoot:gsub('\\', '/'):lower()
                if norm:sub(1, #root) == root then
                    internal = norm:find('/src/', 1, true) ~= nil
                        or norm:find('/run.lua', 1, true) ~= nil
                        or norm:find('/bin/', 1, true) ~= nil
                end
            end
            if not internal then
                frames[#frames + 1] = sformat('%s:%d', src:gsub('\\', '/'), info.currentline)
                if #frames >= levels then break end
            end
        end
    end
    return tconcat(frames, ' <- ')
end

--- 取调用位置，格式 "file.lua:line"
function U.callsite(skip, simRoot)
    skip = (skip or 0) + 1
    for i = skip, 400 do
        local info = debug.getinfo(i, 'Sl')
        if not info then break end
        if info.currentline and info.currentline > 0 and info.source:sub(1, 1) == '@' then
            local src = info.source:sub(2)
            local norm = src:gsub('\\', '/')
            local internal = false
            if simRoot and simRoot ~= '' then
                local root = simRoot:gsub('\\', '/'):lower()
                local low = norm:lower()
                if low:sub(1, #root) == root then
                    internal = low:find('/src/', 1, true) ~= nil
                        or low:find('/run.lua', 1, true) ~= nil
                        or low:find('/bin/', 1, true) ~= nil
                end
            end
            if not internal then
                return sformat('%s:%d', norm, info.currentline)
            end
        end
    end
    return '?'
end

function U.fmt_time(t)
    return sformat('%.2fs', t or 0)
end

function U.fmt_num(v)
    if math.type(v) == 'integer' then return sformat('%d', v) end
    if v == math.floor(v) and v < 1e15 and v > -1e15 then
        return sformat('%.1f', v)
    end
    return sformat('%.4g', v)
end

function U.fmt_bytes(kb)
    return sformat('%.1f KB', kb or 0)
end

function U.escape_md(s)
    return (tostring(s):gsub('|', '\\|'):gsub('\n', ' '))
end

--- 用纯 Lua 实现一个可复现的 PRNG（xorshift64*），避免不同 Lua 版本 math.random 差异
local RNG = {}
RNG.__index = RNG

function U.rng(seed)
    local self = setmetatable({
        state = (seed or 0x2545F4914F6CDD1D) ~ 0x9E3779B97F4A7C15,
    }, RNG)
    -- 保证状态不为 0
    if self.state == 0 then self.state = 0x2545F4914F6CDD1D end
    return self
end

local MASK = 0xFFFFFFFFFFFFFFFF

local function rotl(x, n)
    return ((x << n) | (x >> (64 - n))) & MASK
end

function RNG:next_u64()
    local x = self.state
    x = x ~ (x >> 12)
    x = x ~ (x << 25)
    x = x ~ (x >> 27)
    self.state = x
    return rotl(x * 2685821657736338717, 0) & MASK
end

function RNG:next_int(min, max)
    if min == max then return min end
    if min > max then min, max = max, min end
    local span = max - min + 1
    local v = self:next_u64() >> 11
    return min + (v % span)
end

function RNG:next_real()
    -- 53 位有效位
    return (self:next_u64() >> 11) / 9007199254740992.0
end

function RNG:next_real_range(min, max)
    return min + (max - min) * self:next_real()
end

--- 安全地格式化任意值，供日志与错误信息使用
function U.fmt(v)
    local tv = type(v)
    if tv == 'string' then return v end
    if tv == 'table' and getmetatable(v) and getmetatable(v).__tostring then
        local ok, s = pcall(tostring, v)
        if ok then return s end
    end
    return tostring(v)
end

--- 截断过长文本
function U.clip(s, n)
    s = tostring(s or '')
    n = n or 200
    if #s <= n then return s end
    return ssub(s, 1, n) .. '...'
end

return U
