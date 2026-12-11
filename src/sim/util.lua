-- sim/src/sim/util.lua — 基础工具
local U = {}

local pathmap = require 'sim.pathmap'

U.pack = table.pack
U.unpack = table.unpack

-- Windows 上标准 Lua 的 fopen 使用 ANSI 代码页，UTF-8 的中文路径打不开。
-- 这里把 UTF-8 字符转换成当前代码页字节（生成表见 src/sim/pathmap.lua）。
local IS_WINDOWS = package.config:sub(1, 1) == '\\'
function U.ansi(p)
    p = tostring(p)
    if not IS_WINDOWS or not p:find '[\128-\255]' then return p end
    local out = {}
    local i = 1
    while i <= #p do
        local b = p:byte(i)
        if b < 0x80 then
            out[#out + 1] = string.char(b)
            i = i + 1
        else
            local len = 1
            if b >= 0xF0 then
                len = 4
            elseif b >= 0xE0 then
                len = 3
            elseif b >= 0xC0 then
                len = 2
            end
            local ch = p:sub(i, i + len - 1)
            out[#out + 1] = pathmap[ch] or ch
            i = i + len
        end
    end
    return table.concat(out)
end

function U.trim(s)
    return (tostring(s):gsub('^%s+', ''):gsub('%s+$', ''))
end

function U.dirname(p)
    return (tostring(p):gsub('[\\/][^\\/]*$', ''))
end

function U.basename(p)
    return tostring(p):match '[^\\/]+$' or tostring(p)
end

function U.file_exists(p)
    local f = io.open(U.ansi(p), 'rb')
    if f then
        f:close()
        return true
    end
    return false
end

function U.read_file(p)
    local f = io.open(U.ansi(p), 'rb')
    if not f then return nil end
    local data = f:read 'a'
    f:close()
    return data
end

function U.write_file(p, data)
    local f = assert(io.open(U.ansi(p), 'wb'))
    f:write(data)
    f:close()
end

-- loadfile 的 UTF-8 路径版本：源码名保留原始 UTF-8，报错位置仍是可读的中文路径
function U.loadfile(p)
    local data = U.read_file(p)
    if not data then
        return nil, tostring(p) .. ': No such file or directory'
    end
    return load(data, '@' .. tostring(p), 't')
end

function U.mkdir(p)
    os.execute('mkdir "' .. U.ansi(tostring(p):gsub('/', '\\')) .. '" 2>nul')
end

function U.split(s, sep)
    local out = {}
    local pattern = '([^' .. sep .. ']+)'
    for piece in tostring(s):gmatch(pattern) do out[#out + 1] = piece end
    return out
end

function U.round(v)
    return math.floor(v + 0.5)
end

function U.is_int(v)
    return type(v) == 'number' and math.type(v) == 'integer'
end

function U.to_int(v)
    if type(v) ~= 'number' then return nil end
    return math.tointeger(v) or math.floor(v)
end

-- 数值比较：'==' | '!=' | '<' | '<=' | '>' | '>='  （JASS limitop 语义）
U.COMPARE = {
    ['=='] = function(a, b) return a == b end,
    ['!='] = function(a, b) return a ~= b end,
    ['<'] = function(a, b) return a < b end,
    ['<='] = function(a, b) return a <= b end,
    ['>'] = function(a, b) return a > b end,
    ['>='] = function(a, b) return a >= b end,
}

function U.compare(op, a, b)
    local fn = U.COMPARE[op]
    if not fn then return false end
    return fn(a, b)
end

function U.deepcopy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local out = {}
    seen[value] = out
    for k, v in pairs(value) do
        out[U.deepcopy(k, seen)] = U.deepcopy(v, seen)
    end
    return setmetatable(out, getmetatable(value))
end

-- 判断是否属于 sim 自身实现（traceback 里要跳过）
local function isInternalSource(src)
    local s = tostring(src or ''):gsub('\\', '/')
    return s:find('/sim/src/sim/', 1, true) ~= nil
        or s:find('/sim/src/', 1, true) == 1
        or s:find('^sim/src/', 1, true) ~= nil
        or s:find('/sim/gen/', 1, true) ~= nil
        or s:find('^sim/gen/', 1, true) ~= nil
end

-- 抓取创建位置（跳过 sim 内部帧）
function U.trace(skip)
    skip = (skip or 1) + 1
    local parts = {}
    local level = skip
    local firstSrc, firstLine
    while #parts < 6 do
        local i = debug.getinfo(level, 'Sl')
        if not i then break end
        local src = (i.source or ''):gsub('^@', '')
        firstSrc = firstSrc or src
        firstLine = firstLine or i.currentline
        if not isInternalSource(src) then
            parts[#parts + 1] = ('%s:%d'):format(src, i.currentline)
        end
        if i.what == 'main' then break end
        level = level + 1
    end
    if #parts == 0 then
        return ('%s:%d'):format(firstSrc or '?', firstLine or 0)
    end
    return table.concat(parts, ' <- ')
end

function U.nowrap(...)
    local n = select('#', ...)
    local t = {}
    for i = 1, n do t[i] = tostring((select(i, ...))) end
    return table.concat(t, '\t')
end

function U.printf(fmt, ...)
    return string.format(fmt, ...)
end

return U
