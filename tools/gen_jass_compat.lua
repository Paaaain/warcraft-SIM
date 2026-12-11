-- sim/tools/gen_jass_compat.lua
-- 从 .meta 生成的 api_db 中补充 .j 文件里缺少的声明。
--
--   lua54.exe tools\gen_jass_compat.lua
--
-- 输出：
--   Jass/Base/DbCompat.j  jass.common 的 native + jass.code 的 function
--   Jass/Japi/DbCompat.j  jass.japi 的 native
--
-- 这些文件让 --jass-strict 也能拿到新补丁的标准函数；
-- 真正的 .j 文件（Common.j / Blizzard.j / Jass/Japi/*.j）仍然是优先来源。
local function dirname(path)
    return (path:gsub('[\\/][^\\/]*$', ''))
end

local toolsDir = dirname(arg[0]:gsub('\\', '/'))
local rootDir = toolsDir:match '[\\/]' and dirname(toolsDir) or '.'

package.path = table.concat({
    rootDir .. '/src/?.lua',
    rootDir .. '/src/?/init.lua',
    rootDir .. '/gen/?.lua',
    package.path,
}, ';')

local J = require 'sim.jass_source'
local db = require 'api_db'

local function jassType(typeName)
    if not typeName or typeName == '' then return 'integer' end
    local t = typeName:gsub('|nil$', ''):gsub('%?$', ''):gsub('%*$', ''):gsub('%[%]$', '')
    t = t:match '^([^|]+)' or t
    if t:match '^fun' or t == 'function' then return 'code' end
    if t == 'number' or t == 'float' or t == 'double' then return 'real' end
    if t == 'any' or t == 'unknown' or t == 'nil' or t == 'void' then return 'integer' end
    return t
end

local function safeName(name, index)
    name = tostring(name or '')
    if name == '...' or name == '' or not name:match '^[%a_][%w_]*$' then
        return 'arg' .. index
    end
    return name
end

local function formatParams(params)
    if not params or #params == 0 then return 'nothing' end
    local out = {}
    for index, param in ipairs(params) do
        out[#out + 1] = ('%s %s'):format(jassType(param[2]), safeName(param[1], index))
    end
    return table.concat(out, ', ')
end

local function formatReturn(returns)
    if not returns or #returns == 0 then return 'nothing' end
    return jassType(returns[1])
end

local function collectByKind(dir, kind)
    local names = {}
    for _, declaration in ipairs(J.loadDir(dir)) do
        -- 忽略上一次生成的 DbCompat.j，保证生成器可重复执行
        if declaration.kind == kind and not tostring(declaration.source or ''):match('DbCompat%.j$') then
            names[declaration.name] = true
        end
    end
    return names
end

local baseNatives = collectByKind(rootDir .. '/Jass/Base', 'native')
local baseFunctions = collectByKind(rootDir .. '/Jass/Base', 'function')
local japiNatives = collectByKind(rootDir .. '/Jass/Japi', 'native')
local japiFunctions = collectByKind(rootDir .. '/Jass/Japi', 'function')

local function writeCompat(path, title, entries)
    table.sort(entries, function(a, b) return a.name < b.name end)
    local lines = {
        '//===========================================================================',
        '// ' .. title,
        '// 由 tools/gen_jass_compat.lua 从 .meta 生成，请勿手工修改。',
        '//===========================================================================',
        '',
    }
    for _, entry in ipairs(entries) do
        lines[#lines + 1] = ('%s %s takes %s returns %s'):format(
            entry.kind, entry.name, entry.params, entry.returns)
    end
    lines[#lines + 1] = ''
    local file = assert(io.open(path, 'wb'))
    file:write(table.concat(lines, '\r\n'))
    file:close()
    return #entries
end

local baseEntries = {}
for _, fn in ipairs(db.modules['jass.common'].functions or {}) do
    if not baseNatives[fn.name] then
        baseEntries[#baseEntries + 1] = {
            kind    = 'native',
            name    = fn.name,
            params  = formatParams(fn.params),
            returns = formatReturn(fn.returns),
        }
        baseNatives[fn.name] = true
    end
end
for _, fn in ipairs(db.modules['jass.code'].functions or {}) do
    if not baseFunctions[fn.name] then
        baseEntries[#baseEntries + 1] = {
            kind    = 'function',
            name    = fn.name,
            params  = formatParams(fn.params),
            returns = formatReturn(fn.returns),
        }
        baseFunctions[fn.name] = true
    end
end

local japiEntries = {}
for _, fn in ipairs(db.modules['jass.japi'].functions or {}) do
    -- .j 里已经用 function 定义的接口应由地图 register_japi 注册，这里只补 native
    if not japiNatives[fn.name] and not japiFunctions[fn.name] then
        japiEntries[#japiEntries + 1] = {
            kind    = 'native',
            name    = fn.name,
            params  = formatParams(fn.params),
            returns = formatReturn(fn.returns),
        }
        japiNatives[fn.name] = true
    end
end

local baseCount = writeCompat(rootDir .. '/Jass/Base/DbCompat.j',
    'DbCompat.j — 补充 .j 中缺少的标准库声明', baseEntries)
local japiCount = writeCompat(rootDir .. '/Jass/Japi/DbCompat.j',
    'DbCompat.j — 补充 .j 中缺少的平台接口声明', japiEntries)

print(('Base/DbCompat.j: %d 条'):format(baseCount))
print(('Japi/DbCompat.j: %d 条'):format(japiCount))
