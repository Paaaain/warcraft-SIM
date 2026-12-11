-- sim/src/sim/jass_source.lua — 读取 JASS 源码（.j）里的函数/native 声明
--
-- 地图运行时的标准库和平台接口都来自 .j 文件：
--   Jass/Base/*.j  native -> jass.common，function -> jass.code
--   Jass/Japi/*.j  native -> jass.japi
-- register_japi 也复用这里的解析器，因此地图里写的 native 声明与 .j 文件的处理完全一致。
local U = require 'sim.util'

local J = {}

local function trim(s)
    return (tostring(s):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function stripComment(line)
    local index = line:find('//', 1, true)
    if index then line = line:sub(1, index - 1) end
    return line
end

local function parseParams(text)
    local params = {}
    text = trim(text or '')
    if text == '' or text:lower() == 'nothing' then return params end
    for item in text:gmatch '[^,]+' do
        item = trim(item)
        if item ~= '' then
            local typ, name = item:match '^(%S+)%s+([%w_]+)$'
            if not typ then
                typ = item:match '^(%S+)$'
                name = 'arg' .. (#params + 1)
            end
            if typ then
                params[#params + 1] = { name or ('arg' .. (#params + 1)), typ }
            end
        end
    end
    return params
end

--- 解析一段 JASS 文本，返回 native/function 声明列表
---@param text string
---@return table[]
function J.parse(text)
    local declarations = {}
    text = tostring(text or ''):gsub('^\239\187\191', '') -- UTF-8 BOM
    for rawLine in (text .. '\n'):gmatch '([^\n]*)\n' do
        local line = trim(stripComment((rawLine:gsub('\r$', ''))))
        if line ~= '' then
            local constant = false
            local rest = line:match '^constant%s+(.+)$'
            if rest then
                constant = true
            else
                rest = line
            end
            rest = rest:gsub('^private%s+', ''):gsub('^public%s+', '')
            local kind, name, takes, returns =
                rest:match '^(%a+)%s+([%w_]+)%s+takes%s+(.-)%s+returns%s+([%w_]+)%s*$'
            if name and (kind == 'native' or kind == 'function') then
                local returnsList = {}
                if returns:lower() ~= 'nothing' then returnsList[1] = returns end
                declarations[#declarations + 1] = {
                    kind     = kind,
                    name     = name,
                    params   = parseParams(takes),
                    returns  = returnsList,
                    constant = constant,
                }
            end
        end
    end
    return declarations
end

--- 把声明转换成 api_db 使用的签名格式
---@param declaration table
---@return table
function J.toSig(declaration)
    return {
        name     = declaration.name,
        params   = declaration.params,
        returns  = declaration.returns,
        variadic = false,
    }
end

--- 列出目录下的 .j 文件（按文件名排序）
---@param dir string
---@return string[]
function J.listFiles(dir)
    local files = {}
    local command
    if package.config:sub(1, 1) == '\\' then
        command = 'dir /b /a-d "' .. tostring(dir):gsub('/', '\\') .. '\\*.j" 2>nul'
    else
        command = 'ls -1 "' .. tostring(dir) .. '" 2>/dev/null'
    end
    local pipe = io.popen(command)
    if not pipe then return files end
    for line in pipe:lines() do
        line = line:gsub('\r$', '')
        if line:lower():match '%.j$' then files[#files + 1] = line end
    end
    pipe:close()
    table.sort(files)
    return files
end

--- 解析目录下所有 .j 文件
---@param dir string
---@return table[] declarations
---@return string[] errors
function J.loadDir(dir)
    local declarations, errors = {}, {}
    for _, fileName in ipairs(J.listFiles(dir)) do
        local path = tostring(dir):gsub('/$', '') .. '/' .. fileName
        local text = U.read_file(path)
        if not text then
            errors[#errors + 1] = '无法读取 ' .. path
        else
            for _, declaration in ipairs(J.parse(text)) do
                declaration.source = path
                declarations[#declarations + 1] = declaration
            end
        end
    end
    return declarations, errors
end

return J
