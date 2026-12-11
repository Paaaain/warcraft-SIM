-- sim/tools/gen.lua
-- 把 .meta 下的纯注解定义文件转换为可加载的 API 数据库。
--
--   lua54.exe sim\tools\gen.lua           生成
--   lua54.exe sim\tools\gen.lua --check   校验是否与磁盘一致（有漂移则退出码 1）
--
-- 输入：.meta/client/**.lua、.meta/native/*.lua
-- 输出：sim/gen/api_db.lua、sim/gen/constants.lua、sim/gen/types.lua
--
-- 解析内容：
--   * function mod.Name(a, b) end        -> 名称、参数、返回类型
--   * function Class:method(...) end     -> 方法表
--   * ---@field NAME type @ expr         -> 常量（expr 可求值：ConvertRace(1) / 'Hamg' / bj_PI/180.0）
--   * ---@class X :base                  -> 句柄类型继承
--   * ---@enum Name { ... }              -> 枚举值

local function dirname(path)
    return (path:gsub('[\\/][^\\/]*$', ''))
end

local toolsDir  = dirname(arg[0]:gsub('\\', '/'))
local simDir    = dirname(toolsDir)
local rootDir   = dirname(simDir)
local metaDir   = rootDir .. '/.meta'
local outDir    = simDir .. '/gen'

local checkOnly = false
for _, a in ipairs(arg) do
    if a == '--check' then checkOnly = true end
end

-- ---------------------------------------------------------------------------
-- 文件 -> 模块映射
-- ---------------------------------------------------------------------------

-- .meta/native 下的文件都是 jass.japi 的追加声明（平台 DLL 接口）。
local NATIVE_FILES = {
    'BlizzardNative.lua', 'DZNative.lua', 'KKNative.lua',
    'KKPreNative.lua', 'MerkavaApi.lua', 'YYNative.lua',
}

-- 明确跳过的文件（不属于 .meta/client 的运行时接口）
local SKIP_FILES = { ['class.d.lua'] = true }

local function moduleForPath(rel)
    -- rel 形如 'client/jass/common.lua'
    local base = rel:match '([^/]+)%.lua$'
    if not base then return nil end
    if SKIP_FILES[base] then return nil end
    if rel:match '^native/' then return 'jass.japi' end
    if rel:match '^client/jass/' then return 'jass.' .. base end
    if rel:match '^client/' then
        if base == 'basic' then return '_G' end
        return base
    end
    return nil
end

local function readFileLines(path)
    local f = assert(io.open(path, 'rb'))
    local data = f:read 'a'
    f:close()
    local lines = {}
    for line in (data .. '\n'):gmatch '([^\n]*)\n' do
        lines[#lines + 1] = line:gsub('\r$', '')
    end
    return lines
end

local function trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end

local function stripComment(s)
    return trim((s:gsub('%s+%-%-.*$', '')))
end

-- ---------------------------------------------------------------------------
-- 常量求值
-- ---------------------------------------------------------------------------

local function fourcc(s)
    local n = 0
    for i = 1, 4 do
        n = n * 256 + (s:byte(i) or 0)
    end
    return n
end

local TYPE_DEFAULTS = {
    boolean = false,
    integer = 0,
    real = 0.0,
    number = 0.0,
    string = '',
}

local function makeEvalEnv(symbols)
    return setmetatable({}, {
        __index = function(_, k)
            local v = symbols[k]
            if v ~= nil then return v end
            if k == 'null' or k == 'nil' then return 0 end
            if k:match '^Convert%u' then return function(i) return i end end
            if k == 'FourCC' or k == 'Fourcc' or k == 'fourcc' then
                return function(s) return fourcc(tostring(s)) end
            end
            error('unresolved identifier: ' .. k, 0)
        end,
        __newindex = function() error('常量表达式不能赋值', 0) end,
    })
end

-- 返回 ok, value
local function evalExpr(raw, declaredType, symbols)
    local expr = stripComment(raw)
    if expr == '' then return false end

    if expr == 'true' then return true, true end
    if expr == 'false' then return true, false end

    local quoted = expr:match "^'(.-)'$" or expr:match '^"(.-)"$'
    if quoted then
        if declaredType == 'string' then return true, quoted end
        return true, fourcc(quoted)
    end

    local env = makeEvalEnv(symbols)
    local chunk, err = load('return (' .. expr .. ')', '=const', 't', env)
    if not chunk then return false, err end
    local ok, value = pcall(chunk)
    if not ok then return false, value end

    if declaredType == 'string' then
        return true, tostring(value)
    end
    if type(value) == 'number' and declaredType == 'integer' then
        return true, math.tointeger(value) or value
    end
    return true, value
end

-- ---------------------------------------------------------------------------
-- 注解解析
-- ---------------------------------------------------------------------------

local PARAM_TYPES = {} -- 解析期间复用

local function parseParams(sig)
    local out = {}
    for token in sig:gmatch '[^,]+' do
        token = trim(token)
        if token ~= '' then
            if token == '...' then
                out[#out + 1] = { name = '...', type = 'any', vararg = true }
            else
                local name = token:match '^([%w_]+)' or token
                out[#out + 1] = { name = name, type = PARAM_TYPES[name] or 'any' }
            end
        end
    end
    return out
end

local function parseFile(path, module)
    local lines = readFileLines(path)
    local res = {
        module = module,
        functions = {},
        methods = {},
        statics = {},
        classes = {},    -- 有序：{name=, base=}
        classOrder = {},
        fields = {},     -- class -> { {name=, type=, expr=} }
        enums = {},
        globals = {},    -- 无前缀函数
        globalvars = {}, -- _G.X = value
    }

    -- 本文件里声明的类（用于区分 `Class.ctor()` 与模块函数）
    local localClasses = {}
    local moduleTail = module:match '([%w_]+)$' or module

    local ann = { params = {}, returns = {}, variadic = false }
    local currentClass = nil
    local pendingEnum = nil
    local enumDepth = nil

    local function resetAnn()
        ann = { params = {}, returns = {}, variadic = false }
    end

    for _, line in ipairs(lines) do
        -- 枚举体
        if enumDepth ~= nil then
            local value = line:match '^%s*(0[xX]%x+)' or line:match '^%s*(-?%d+)'
            if value then
                res.enums[enumDepth][#res.enums[enumDepth] + 1] = tonumber(value)
            end
            if line:match '^%s*%}' or line:match '^local%s+%w+%s*=%s*%{.-%}' then
                if line:match '^%s*%}' then enumDepth = nil end
            end
        elseif line:match '^%-%-%-@class' then
            local name, base = line:match '^%-%-%-@class%s+([%w_%.]+)%s*:?%s*([%w_%.]*)'
            currentClass = name
            if name then
                localClasses[name] = true
                localClasses[name:match '([%w_]+)$'] = true
                if not res.classOrder[name] then
                    res.classOrder[name] = true
                    res.classes[#res.classes + 1] = { name = name, base = (base ~= '' and base) or nil }
                end
                res.fields[name] = res.fields[name] or {}
            end
            resetAnn()
        elseif line:match '^%-%-%-@enum' then
            local name = line:match '^%-%-%-@enum%s+([%w_%.]+)'
            if name then
                res.enums[name] = {}
                pendingEnum = name
            end
            resetAnn()
        elseif line:match '^%-%-%-@param' then
            local name, opt, typ = line:match '^%-%-%-@param%s+([%w_%.]+)(%??)%s+([^%s%-]+)'
            if name then
                PARAM_TYPES[name] = typ
                ann.params[#ann.params + 1] = { name = name, type = typ, optional = opt == '?' }
            end
        elseif line:match '^%-%-%-@vararg' then
            ann.variadic = true
        elseif line:match '^%-%-%-@return' then
            local typ, rest = line:match '^%-%-%-@return%s+([^%s]+)%s*(.*)$'
            if typ then
                ann.returns[#ann.returns + 1] = { type = typ, name = stripComment(rest) }
            end
        elseif line:match '^%-%-%-@field' then
            local body = line:match '^%-%-%-@field%s+(.+)$'
            -- 先去掉行尾注释，避免把注释里的 `@ ...` 当成初始值
            if body then body = stripComment(body) end
            if body and currentClass then
                local name, rest = body:match '^([^%s]+)%s+(.+)$'
                -- 跳过索引签名（[string]/[integer]），但保留显式键（['0']）
                if name and not name:match '^%[%a[%w_%.]*%]$' then
                    name = name:gsub("^%['(.-)'%]$", '%1')
                    local typ, expr = rest:match '^(.-)%s+@%s+(.+)$'
                    if not typ then
                        typ, expr = rest, nil
                    end
                    typ = stripComment(typ)
                    if expr then expr = stripComment(expr) end
                    -- 形如 ---@field SHIFT 0 / ---@field bj_PI real
                    if expr == nil and (typ:match '^%-?%d' or typ:match "^'" or typ == 'true' or typ == 'false') then
                        expr, typ = typ, nil
                    end
                    if typ == nil then
                        if expr and (expr == 'true' or expr == 'false') then
                            typ = 'boolean'
                        elseif expr and expr:match "^'" then
                            typ = 'string'
                        elseif expr and expr:match '^%-?%d+$' then
                            typ = 'integer'
                        else
                            typ = 'real'
                        end
                    end
                    if not typ:match '^fun' and not typ:match '^function' then
                        table.insert(res.fields[currentClass], { name = name, type = typ, expr = expr })
                    end
                end
            end
        elseif line:match '^%-%-%-@alias' or line:match '^%-%-%-@%w+' then
            -- 其它注解不影响签名
        elseif line:match '^function%s' then
            local prefix, name, sig
            local a, sep, b, s = line:match '^function%s+([%w_]+)([%.:])([%w_]+)%s*(%b())'
            if a then
                prefix, name, sig = a, b, s
            else
                local gname, gsig = line:match '^function%s+([%w_]+)%s*(%b())'
                if gname then name, sig = gname, gsig end
            end

            if name and sig then
                local params = parseParams(sig:sub(2, -2))
                -- 注解里有而签名里没有的类型信息补上
                for _, p in ipairs(params) do
                    for _, ap in ipairs(ann.params) do
                        if ap.name == p.name then p.type = ap.type end
                    end
                end
                local returns = {}
                for _, r in ipairs(ann.returns) do
                    returns[#returns + 1] = r.type
                end
                local entry = {
                    name = name,
                    params = params,
                    returns = returns,
                    variadic = ann.variadic,
                }
                if sep == ':' then
                    res.methods[prefix] = res.methods[prefix] or {}
                    res.methods[prefix][name] = entry
                elseif a and localClasses[a] and a ~= moduleTail and a ~= 'mt' then
                    -- 类级构造器，如 obstream.new / io_service.new
                    res.statics[prefix] = res.statics[prefix] or {}
                    res.statics[prefix][name] = entry
                elseif a then
                    res.functions[#res.functions + 1] = entry
                else
                    res.globals[#res.globals + 1] = entry
                end
                resetAnn()
            end
        elseif line:match '^_G%.' then
            local name, value = line:match '^_G%.([%w_]+)%s*=%s*(.+)$'
            local typ = nil
            for _, ap in ipairs(ann.params) do typ = typ end
            if name then
                res.globalvars[#res.globalvars + 1] = {
                    name = name,
                    value = stripComment(value),
                    type = ann.globalType or typ,
                }
            end
            resetAnn()
        elseif line:match '^local%s+%w+%s*=%s*%{' and pendingEnum then
            -- 单行枚举表：local enum = { 0xE00001, ... }
            local body = line:match '{(.*)}'
            if body then
                for value in body:gmatch '0[xX]%x+' do
                    table.insert(res.enums[pendingEnum], tonumber(value))
                end
            else
                enumDepth = pendingEnum
            end
            pendingEnum = nil
        elseif line:match '^%-%-%-@string' or line:match '^%-%-%-@boolean' then
            -- basic.lua 用 ---@string / ---@boolean 标注全局变量类型
            ann.globalType = line:match '^%-%-%-@(%w+)'
        end
    end

    return res
end

-- ---------------------------------------------------------------------------
-- 收集文件
-- ---------------------------------------------------------------------------

local function listLua(dir)
    local out = {}
    local p = io.popen('dir /b /s "' .. dir .. '" 2>nul')
    if p then
        for line in p:lines() do
            if line:lower():match '%.lua$' then out[#out + 1] = line end
        end
        p:close()
    end
    table.sort(out)
    return out
end

-- 避免依赖 dir 命令的备选方案：用 lfs 不可用，直接枚举已知目录
local function collect()
    local files = {}
    local dirs = { 'client', 'client/jass', 'native' }
    local function addDir(rel)
        local abs = metaDir .. '/' .. rel
        local p = io.popen('dir /b "' .. abs:gsub('/', '\\') .. '" 2>nul')
        if not p then return end
        for name in p:lines() do
            if name:lower():match '%.lua$' then
                files[#files + 1] = { rel = rel .. '/' .. name, abs = abs .. '/' .. name }
            end
        end
        p:close()
    end
    for _, d in ipairs(dirs) do addDir(d) end
    table.sort(files, function(a, b) return a.rel < b.rel end)
    return files
end

-- ---------------------------------------------------------------------------
-- 主流程
-- ---------------------------------------------------------------------------

local parsed = {}
local stats = { files = 0, functions = 0, methods = 0, constants = 0, unresolved = 0, modules = 0 }

for _, f in ipairs(collect()) do
    local module = moduleForPath(f.rel)
    if module then
        local ok, res = pcall(parseFile, f.abs, module)
        if not ok then
            io.stderr:write(('解析失败 %s: %s\n'):format(f.rel, tostring(res)))
            os.exit(1)
        end
        res.rel = f.rel
        parsed[#parsed + 1] = res
        stats.files = stats.files + 1
        stats.functions = stats.functions + #res.functions
        for _ in pairs(res.methods) do stats.methods = stats.methods + 1 end
    end
end

-- 常量求值：全局符号表 + 多轮不动点（处理前向引用）
local symbols = {}
local resolvedByModule = {}
local pending = {}

for _, res in ipairs(parsed) do
    resolvedByModule[res.module] = resolvedByModule[res.module] or {}
    for class, list in pairs(res.fields) do
        for _, field in ipairs(list) do
            pending[#pending + 1] = {
                module = res.module,
                class = class,
                field = field,
            }
        end
    end
end

local function store(module, class, field, value)
    local m = resolvedByModule[module]
    m[class] = m[class] or {}
    m[class][field.name] = value
    symbols[field.name] = value
end

-- 先落地没有表达式的字段（直接用类型默认值），它们可能被后续表达式引用
local stillPending = {}
for _, item in ipairs(pending) do
    local field = item.field
    if field.expr == nil or field.expr == '' then
        -- 只带类型、不带初始值的字段用类型默认值；类型也不是已知类型的（纯文档）直接忽略
        local def = TYPE_DEFAULTS[field.type]
        if def ~= nil then
            store(item.module, item.class, field, def)
        end
    else
        stillPending[#stillPending + 1] = item
    end
end

for _ = 1, 20 do
    local progress = false
    local nextPending = {}
    for _, item in ipairs(stillPending) do
        local ok, value = evalExpr(item.field.expr, item.field.type, symbols)
        if ok then
            store(item.module, item.class, item.field, value)
            progress = true
        else
            nextPending[#nextPending + 1] = item
        end
    end
    stillPending = nextPending
    if not progress or #stillPending == 0 then break end
end

if #stillPending > 0 then
    -- 形如 `CreateGroup()` 的全局变量初始化表达式：留到运行时求值（会创建真实句柄）
    local initPending = {}
    for _, item in ipairs(stillPending) do
        local expr = stripComment(item.field.expr)
        if expr:match '^[%w_]+%s*%b()$' then
            initPending[#initPending + 1] = item
        end
    end
    local initSet = {}
    for _, item in ipairs(initPending) do initSet[item.field.name] = true end

    local nextPending = {}
    for _, item in ipairs(stillPending) do
        if not initSet[item.field.name] then nextPending[#nextPending + 1] = item end
    end
    stillPending = nextPending

    for _, item in ipairs(initPending) do
        local m = resolvedByModule[item.module]
        m[item.class] = m[item.class] or {}
        m[item.class][item.field.name] = { init = stripComment(item.field.expr) }
    end
end

-- 剩余无法求值的表达式是文档描述（如 `@ 单位数据`），直接忽略
stats.docOnly = #stillPending

for _, m in pairs(resolvedByModule) do
    for _, list in pairs(m) do
        for _ in pairs(list) do stats.constants = stats.constants + 1 end
    end
end

local moduleCount = {}
for _, res in ipairs(parsed) do
    if not moduleCount[res.module] then
        moduleCount[res.module] = true
        stats.modules = stats.modules + 1
    end
end

-- ---------------------------------------------------------------------------
-- 序列化
-- ---------------------------------------------------------------------------

local function qstr(s)
    return string.format('%q', s)
end

local function serialize(value, indent)
    indent = indent or ''
    local t = type(value)
    if t == 'string' then return qstr(value) end
    if t == 'number' then
        if math.type(value) == 'integer' then return string.format('%d', value) end
        if value ~= value then return '(0/0)' end
        if value == math.huge then return 'math.huge' end
        if value == -math.huge then return '-math.huge' end
        return string.format('%.17g', value)
    end
    if t == 'boolean' then return tostring(value) end
    if t == 'nil' then return 'nil' end
    if t == 'table' then
        -- 数组
        local isArray = true
        local n = 0
        for k in pairs(value) do
            n = n + 1
            if math.type(k) ~= 'integer' then
                isArray = false
                break
            end
        end
        if isArray and n == #value then
            local parts = {}
            for i = 1, #value do parts[i] = serialize(value[i], indent .. '  ') end
            return '{ ' .. table.concat(parts, ', ') .. ' }'
        end
        -- 记录（键排序，保证稳定输出）
        local keys = {}
        for k in pairs(value) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local lines = {}
        for _, k in ipairs(keys) do
            local key = type(k) == 'number' and ('[' .. k .. ']') or ('[' .. qstr(k) .. ']')
            lines[#lines + 1] = indent .. '  ' .. key .. ' = ' .. serialize(value[k], indent .. '  ') .. ','
        end
        return '{\n' .. table.concat(lines, '\n') .. '\n' .. indent .. '}'
    end
    error('无法序列化类型: ' .. t)
end

local function writeIfChanged(path, content)
    local existing
    local f = io.open(path, 'rb')
    if f then
        existing = f:read 'a'; f:close()
    end
    if existing == content then return false end
    if checkOnly then return 'drift' end
    local out = assert(io.open(path, 'wb'))
    out:write(content)
    out:close()
    return true
end

-- api_db.lua ---------------------------------------------------------------
local apiLines = {
    '-- @generated by sim/tools/gen.lua — 请勿手工修改',
    '-- 来源: .meta/client/**.lua, .meta/native/*.lua',
    'return {',
    ('  stats = %s,'):format(serialize(stats)),
    '  modules = {',
}

local modules = {}
for _, res in ipairs(parsed) do
    modules[res.module] = modules[res.module] or { functions = {}, order = #modules + 1 }
    for _, fn in ipairs(res.functions) do
        modules[res.module].functions[#modules[res.module].functions + 1] = fn
    end
end

local moduleNames = {}
for name in pairs(modules) do moduleNames[#moduleNames + 1] = name end
table.sort(moduleNames)

for _, name in ipairs(moduleNames) do
    local m = modules[name]
    apiLines[#apiLines + 1] = ('    [%s] = {'):format(qstr(name))
    apiLines[#apiLines + 1] = '      functions = {'
    for _, fn in ipairs(m.functions) do
        local params = {}
        for _, p in ipairs(fn.params) do
            params[#params + 1] = '{ ' .. qstr(p.name) .. ', ' .. qstr(p.type) .. ' }'
        end
        apiLines[#apiLines + 1] = ('        { name = %s, params = { %s }, returns = %s%s },'):format(
            qstr(fn.name),
            table.concat(params, ', '),
            serialize(fn.returns),
            fn.variadic and ', variadic = true' or ''
        )
    end
    apiLines[#apiLines + 1] = '      },'
    apiLines[#apiLines + 1] = '    },'
end
apiLines[#apiLines + 1] = '  },'

-- globals
apiLines[#apiLines + 1] = '  globals = {'
for _, res in ipairs(parsed) do
    for _, fn in ipairs(res.globals) do
        local params = {}
        for _, p in ipairs(fn.params) do
            params[#params + 1] = '{ ' .. qstr(p.name) .. ', ' .. qstr(p.type) .. ' }'
        end
        apiLines[#apiLines + 1] = ('    { name = %s, params = { %s }, returns = %s },'):format(
            qstr(fn.name), table.concat(params, ', '), serialize(fn.returns))
    end
end
apiLines[#apiLines + 1] = '  },'

apiLines[#apiLines + 1] = '  globalvars = {'
local seenGlobalVar = {}
for _, res in ipairs(parsed) do
    for _, gv in ipairs(res.globalvars) do
        if not seenGlobalVar[gv.name] then
            seenGlobalVar[gv.name] = true
            local ok, value = evalExpr(gv.value or '', gv.type or 'string', symbols)
            if ok and value == nil then ok = false end
            if ok then
                apiLines[#apiLines + 1] = ('    { name = %s, value = %s, type = %s },'):format(
                    qstr(gv.name), serialize(value), qstr(gv.type or 'string'))
            else
                apiLines[#apiLines + 1] = ('    { name = %s, type = %s },'):format(
                    qstr(gv.name), qstr(gv.type or 'string'))
            end
        end
    end
end
apiLines[#apiLines + 1] = '  },'

-- methods
apiLines[#apiLines + 1] = '  methods = {'
local methodClasses = {}
for _, res in ipairs(parsed) do
    for class, list in pairs(res.methods) do
        methodClasses[class] = methodClasses[class] or {}
        for name, fn in pairs(list) do methodClasses[class][name] = fn end
    end
end
local methodNames = {}
for class in pairs(methodClasses) do methodNames[#methodNames + 1] = class end
table.sort(methodNames)
for _, class in ipairs(methodNames) do
    apiLines[#apiLines + 1] = ('    [%s] = {'):format(qstr(class))
    local fnames = {}
    for name in pairs(methodClasses[class]) do fnames[#fnames + 1] = name end
    table.sort(fnames)
    for _, name in ipairs(fnames) do
        local fn = methodClasses[class][name]
        local params = {}
        for _, p in ipairs(fn.params) do
            params[#params + 1] = '{ ' .. qstr(p.name) .. ', ' .. qstr(p.type) .. ' }'
        end
        apiLines[#apiLines + 1] = ('      [%s] = { params = { %s }, returns = %s },'):format(
            qstr(name), table.concat(params, ', '), serialize(fn.returns))
    end
    apiLines[#apiLines + 1] = '    },'
end
apiLines[#apiLines + 1] = '  },'

-- statics（类级构造器，如 obstream.new）
apiLines[#apiLines + 1] = '  statics = {'
local staticClasses = {}
for _, res in ipairs(parsed) do
    for class, list in pairs(res.statics) do
        staticClasses[class] = staticClasses[class] or {}
        for name, fn in pairs(list) do staticClasses[class][name] = fn end
    end
end
local staticNames = {}
for class in pairs(staticClasses) do staticNames[#staticNames + 1] = class end
table.sort(staticNames)
for _, class in ipairs(staticNames) do
    apiLines[#apiLines + 1] = ('    [%s] = {'):format(qstr(class))
    local fnames = {}
    for name in pairs(staticClasses[class]) do fnames[#fnames + 1] = name end
    table.sort(fnames)
    for _, name in ipairs(fnames) do
        local fn = staticClasses[class][name]
        local params = {}
        for _, p in ipairs(fn.params) do
            params[#params + 1] = '{ ' .. qstr(p.name) .. ', ' .. qstr(p.type) .. ' }'
        end
        apiLines[#apiLines + 1] = ('      [%s] = { params = { %s }, returns = %s },'):format(
            qstr(name), table.concat(params, ', '), serialize(fn.returns))
    end
    apiLines[#apiLines + 1] = '    },'
end
apiLines[#apiLines + 1] = '  },'

-- enums
apiLines[#apiLines + 1] = '  enums = {'
local enumNames = {}
for _, res in ipairs(parsed) do
    for name, values in pairs(res.enums) do enumNames[name] = values end
end
local sortedEnums = {}
for name in pairs(enumNames) do sortedEnums[#sortedEnums + 1] = name end
table.sort(sortedEnums)
for _, name in ipairs(sortedEnums) do
    apiLines[#apiLines + 1] = ('    [%s] = %s,'):format(qstr(name), serialize(enumNames[name]))
end
apiLines[#apiLines + 1] = '  },'

apiLines[#apiLines + 1] = '}'

-- constants.lua ------------------------------------------------------------
local constLines = {
    '-- @generated by sim/tools/gen.lua — 请勿手工修改',
    '-- 模块/类名 -> 常量表',
    'return {',
}
local allClasses = {}
for _, res in ipairs(parsed) do
    for class in pairs(resolvedByModule[res.module]) do allClasses[class] = true end
end
local classList = {}
for class in pairs(allClasses) do classList[#classList + 1] = class end
table.sort(classList)
for _, class in ipairs(classList) do
    local values
    for _, res in ipairs(parsed) do
        local m = resolvedByModule[res.module]
        if m[class] then
            values = m[class]
            break
        end
    end
    constLines[#constLines + 1] = ('  [%s] = %s,'):format(qstr(class), serialize(values))
end
constLines[#constLines + 1] = '}'

-- types.lua ----------------------------------------------------------------
local typeLines = {
    '-- @generated by sim/tools/gen.lua — 请勿手工修改',
    '-- 句柄类型继承链: name = { base = ... }',
    'return {',
}
local allTypes = {}
for _, res in ipairs(parsed) do
    for _, cls in ipairs(res.classes) do
        if not allTypes[cls.name] then
            allTypes[cls.name] = cls.base
        end
    end
end
local typeNames = {}
for name in pairs(allTypes) do typeNames[#typeNames + 1] = name end
table.sort(typeNames)
for _, name in ipairs(typeNames) do
    if allTypes[name] then
        typeLines[#typeLines + 1] = ('  [%s] = { base = %s },'):format(qstr(name), qstr(allTypes[name]))
    else
        typeLines[#typeLines + 1] = ('  [%s] = {},'):format(qstr(name))
    end
end
typeLines[#typeLines + 1] = '}'

-- ---------------------------------------------------------------------------
-- 写出
-- ---------------------------------------------------------------------------

os.execute('mkdir "' .. outDir:gsub('/', '\\') .. '" 2>nul')

local outputs = {
    { file = outDir .. '/api_db.lua',    content = table.concat(apiLines, '\n') .. '\n' },
    { file = outDir .. '/constants.lua', content = table.concat(constLines, '\n') .. '\n' },
    { file = outDir .. '/types.lua',     content = table.concat(typeLines, '\n') .. '\n' },
}

local drift = false
for _, o in ipairs(outputs) do
    local r = writeIfChanged(o.file, o.content)
    if r == 'drift' then
        drift = true
        io.stderr:write('生成结果与磁盘不一致: ' .. o.file .. '\n')
    end
end

print(('文件 %d / 模块 %d / 函数 %d / 方法类 %d / 常量 %d / 未解析 %d'):format(
    stats.files, stats.modules, stats.functions, stats.methods, stats.constants, stats.unresolved))

if checkOnly and drift then os.exit(1) end
