-- tools/gen_api.lua — 从 .meta 注解生成 API 数据库 data/api_db.lua
--
-- 数据来源（相对项目根目录）：
--   data/meta/jass/{common,code,ai,japi}.lua  外置 Lua 运行时的模块注解
--   data/meta/native/*.lua                    各对战平台 JAPI 注解（合并进 jass.japi）
--
-- 生成内容：
--   模块 -> 函数签名（参数名/类型、返回类型）
--   模块 -> 常量（已求值）
--   类型继承表、对象句柄类型集合
--
-- 用法: bin\lua53.exe tools\gen_api.lua [--check]
--   --check  只统计不写文件（用于 CI/回归比较）

local ROOT      = (arg and arg[0] or ''):gsub('\\', '/')
ROOT            = ROOT:match '^(.*)/tools/[^/]+$' or '.'
package.path    = ROOT .. '/src/?.lua;' .. ROOT .. '/src/?/init.lua;' .. package.path

local META      = ROOT .. '/data/meta'
local OUT       = ROOT .. '/data/api_db.lua'

local checkOnly = false
for i = 1, #(arg or {}) do
    if arg[i] == '--check' then checkOnly = true end
end

---------------------------------------------------------------------------
-- 读文件
---------------------------------------------------------------------------
local function readfile(path)
    local f, err = io.open(path, 'rb')
    if not f then error('无法读取 ' .. path .. ': ' .. tostring(err)) end
    local data = f:read 'a'
    f:close()
    return data
end

local function lines(path)
    local out = {}
    for line in (readfile(path) .. '\n'):gmatch '(.-)\r?\n' do
        out[#out + 1] = line
    end
    return out
end

local function stripComment(s)
    return (s:gsub('%s+%-%-.*$', ''))
end

local function trim(s)
    return (s:gsub('^%s+', ''):gsub('%s+$', ''))
end

---------------------------------------------------------------------------
-- 常量表达式求值
---------------------------------------------------------------------------
-- 常量里的 Convert* 视为恒等映射（句柄类常量只需要一个稳定的整数标识）
local CONVERT_NAMES = {
    'ConvertRace', 'ConvertAllianceType', 'ConvertRacePref', 'ConvertIGameState',
    'ConvertFGameState', 'ConvertPlayerState', 'ConvertPlayerScore',
    'ConvertPlayerGameResult', 'ConvertUnitState', 'ConvertAIDifficulty',
    'ConvertGameEvent', 'ConvertPlayerEvent', 'ConvertPlayerUnitEvent',
    'ConvertWidgetEvent', 'ConvertDialogEvent', 'ConvertUnitEvent',
    'ConvertLimitOp', 'ConvertUnitType', 'ConvertGameSpeed', 'ConvertPlacement',
    'ConvertStartLocPrio', 'ConvertMapDifficulty', 'ConvertGameDifficulty',
    'ConvertGameType', 'ConvertMapFlag', 'ConvertMapVisibility', 'ConvertMapSetting',
    'ConvertMapDensity', 'ConvertMapControl', 'ConvertPlayerColor',
    'ConvertPlayerSlotState', 'ConvertVolumeGroup', 'ConvertCameraField',
    'ConvertBlendMode', 'ConvertRarityControl', 'ConvertTexMapFlags',
    'ConvertFogState', 'ConvertEffectType', 'ConvertVersion', 'ConvertSoundType',
    'ConvertPathingType', 'ConvertAttackType', 'ConvertDamageType',
    'ConvertWeaponType', 'ConvertItemType',
}

-- 四字码字符串 -> 32 位有符号整数（与 jass 的 'hfoo' 常量一致）
local function fourcc(s)
    if #s ~= 4 then return nil, 'fourcc 长度不是 4: ' .. s end
    local a, b, c, d = s:byte(1, 4)
    local v = ((a * 256 + b) * 256 + c) * 256 + d
    if v > 0x7FFFFFFF then v = v - 0x100000000 end
    return v
end

-- 返回: value, warning
local function evalExpr(expr, declaredType, env)
    expr = trim(stripComment(trim(expr)))
    if expr == '' then return nil, 'empty expr' end
    if expr == 'null' then return nil end
    if declaredType:match '%[%]$' then return nil end

    -- 字符串字面量：string 类型原样保留，其它类型视为 FourCC
    local quoted = expr:match "^'(.-)'$" or expr:match '^"(.-)"$'
    if quoted then
        if declaredType == 'string' then return quoted end
        local v, err = fourcc(quoted)
        return v, err
    end

    -- 只接受 Convert*(数字) 这种调用；其它调用（CreateTimer 等）延迟到运行时创建
    local calls = {}
    for name in expr:gmatch '([%a_][%w_]*)%s*%(' do
        calls[#calls + 1] = name
    end
    for _, name in ipairs(calls) do
        local isConvert = false
        for _, c in ipairs(CONVERT_NAMES) do
            if c == name then
                isConvert = true
                break
            end
        end
        if not isConvert then
            return nil, 'skip call ' .. name
        end
    end

    local chunk, err = load('return (' .. expr .. ')', 'const', 't', env)
    if not chunk then return nil, 'parse: ' .. tostring(err) end
    local ok, value = pcall(chunk)
    if not ok then return nil, 'eval: ' .. tostring(value) end
    if value == nil then return nil end
    if type(value) == 'number' then
        if declaredType == 'integer' then
            return math.tointeger(value) or math.floor(value)
        end
        return value + 0.0
    end
    if type(value) == 'boolean' then return value end
    if type(value) == 'string' then
        if declaredType == 'string' then return value end
        local v = fourcc(value)
        return v
    end
    return nil, 'unexpected ' .. type(value)
end

---------------------------------------------------------------------------
-- 解析注解
---------------------------------------------------------------------------
---@class ParsedModule
---@field functions table<string, table>
---@field constants table<string, any>
---@field const_types table<string, string>
---@field const_exprs table<string, string>

local function parseModuleFile(path, moduleName, into)
    local ls = lines(path)
    local curClass = nil
    local pendingParams, pendingReturns = {}, {}
    local funcs, consts = 0, 0
    local unresolved = 0
    local env = into.env or {}
    local order = into.const_order or {}

    for _, raw in ipairs(ls) do
        local line = raw:gsub('\r$', '')
        local cls = line:match '^%-%-%-@class%s+([%w_%.%-]+)'
        if cls then
            curClass = cls
            local rest = stripComment(line:gsub('^%-%-%-@class%s+[%w_%.%-]+', ''))
            rest = rest:gsub('^%s*:%s*', ''):gsub('^%s+', '')
            local parent = rest:match '^([%w_%.]+)'
            if parent and parent ~= '' and into.types then
                into.types[cls] = parent
            end
        end

        local fname, arglist = line:match '^function%s+[%w_%.]+%.([%w_]+)%s*%((.*)%)%s*end%s*$'
        if not fname then
            fname, arglist = line:match '^function%s+([%w_]+)%s*%((.*)%)%s*end%s*$'
        end
        if fname then
            local argNames = {}
            for name in arglist:gmatch '[^,%s]+' do
                argNames[#argNames + 1] = (name:gsub('%?$', ''))
            end

            local params = {}
            for i, pa in ipairs(pendingParams) do
                local pname, ptype = pa:match '^([%w_%.%?]+)%s+([^%s,]+)'
                if pname then
                    params[#params + 1] = {
                        name = (pname:gsub('%?$', '')),
                        type = ptype,
                    }
                end
            end
            -- 注解缺失时用函数参数名 + any 补齐
            if #params < #argNames then
                for i = #params + 1, #argNames do
                    params[i] = { name = argNames[i], type = 'any' }
                end
            end
            -- 注解比实际参数多时（文档错误）截断到参数个数，除非函数没有参数列表
            if #argNames > 0 and #params > #argNames then
                for i = #params, #argNames + 1, -1 do params[i] = nil end
            end

            local returns = {}
            for _, r in ipairs(pendingReturns) do
                local rt = r:match '^([^,%s]+)'
                if rt then returns[#returns + 1] = rt end
            end

            local key = fname
            local prev = into.functions[key]
            local score = #params
            local prevScore = prev and #prev.params or -1
            if not prev or score > prevScore then
                into.functions[key] = {
                    name = fname,
                    params = params,
                    returns = returns,
                    source = into.source_label,
                }
            end
            funcs = funcs + 1
            pendingParams, pendingReturns = {}, {}
        else
            local ret = line:match '^%-%-%-@return%s+(.+)$'
            if ret then
                local r = stripComment(ret)
                if r ~= '' then pendingReturns[#pendingReturns + 1] = r end
            end
            local par = line:match '^%-%-%-@param%s+(.+)$'
            if par then
                local p = stripComment(par)
                if p ~= '' then pendingParams[#pendingParams + 1] = p end
            end

            local fld, ftype, expr = line:match '^%-%-%-@field%s+([%w_%.]+)%s+([^%s]+)%s+@%s*(.-)%s*$'
            if fld and curClass == moduleName then
                ftype = ftype:gsub('%?$', '')
                local value, warn = evalExpr(expr, ftype, env)
                if warn then
                    unresolved = unresolved + 1
                    if into.warnings then
                        into.warnings[#into.warnings + 1] =
                            ('%s.%s (%s) = %q -> %s'):format(moduleName, fld, ftype, expr, warn)
                    end
                end
                into.constants[fld] = value
                into.const_types[fld] = ftype
                into.const_exprs[fld] = trim(expr)
                order[#order + 1] = fld
                if value ~= nil or expr == 'null' then
                    env[fld] = value
                end
                consts = consts + 1
            end
        end
    end
    into.env = env
    into.const_order = order
    return funcs, consts, unresolved
end

---------------------------------------------------------------------------
-- 组装
---------------------------------------------------------------------------
local modules = {}
-- 模块顺序很重要：code.lua 的常量会引用 common.lua 的常量
local files = {
    { 'jass/common.lua',           'jass.common' },
    { 'jass/ai.lua',               'jass.ai' },
    { 'jass/code.lua',             'jass.code' },
    { 'jass/japi.lua',             'jass.japi' },
    { 'native/BlizzardNative.lua', 'jass.japi' },
    { 'native/KKNative.lua',       'jass.japi' },
    { 'native/KKPreNative.lua',    'jass.japi' },
    { 'native/DZNative.lua',       'jass.japi' },
    { 'native/YYNative.lua',       'jass.japi' },
    { 'native/MerkavaApi.lua',     'jass.japi' },
}

local env = {}
for _, c in ipairs(CONVERT_NAMES) do env[c] = function(x) return x end end

local types = {}
local warnings = {}
local stats = {}

for _, entry in ipairs(files) do
    local rel, mod = entry[1], entry[2]
    local m = modules[mod]
    if not m then
        m = {
            name = mod,
            functions = {},
            constants = {},
            const_types = {},
            const_exprs = {},
            sources = {},
            env = env,
            types = types,
            warnings = warnings,
        }
        modules[mod] = m
    end
    m.source_label = rel
    local funcs, consts, unresolved = parseModuleFile(META .. '/' .. rel, mod, m)
    m.sources[#m.sources + 1] = rel
    print(('%-30s -> %-12s funcs=%4d constants=%4d unresolved=%d'):format(
        rel, mod, funcs, consts, unresolved))
end

---------------------------------------------------------------------------
-- 类型分类
---------------------------------------------------------------------------
-- 实际需要“句柄对象”的类型（CreateUnit 返回值这类）；其余 handle 系类型按整数枚举处理
local OBJECT_TYPES = {
    agent = true,
    widget = true,
    unit = true,
    item = true,
    destructable = true,
    ability = true,
    buff = true,
    force = true,
    group = true,
    trigger = true,
    triggeraction = true,
    triggercondition = true,
    timer = true,
    location = true,
    region = true,
    rect = true,
    boolexpr = true,
    conditionfunc = true,
    filterfunc = true,
    sound = true,
    effect = true,
    dialog = true,
    button = true,
    quest = true,
    questitem = true,
    defeatcondition = true,
    timerdialog = true,
    leaderboard = true,
    multiboard = true,
    multiboarditem = true,
    trackable = true,
    hashtable = true,
    gamecache = true,
    event = true,
    player = true,
    image = true,
    ubersplat = true,
    lightning = true,
    texttag = true,
    fogmodifier = true,
    terraindeformation = true,
    unitpool = true,
    itempool = true,
    camerasetup = true,
    dzeffectgroup = true,
    weathereffect = true,
    framehandle = true,
    frame = true,
}

-- 方便运行期判断“这个类型是不是句柄对象”
local objectTypes = {}
for name in pairs(OBJECT_TYPES) do objectTypes[name] = true end

---------------------------------------------------------------------------
-- 输出
---------------------------------------------------------------------------
local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    return keys
end

local function quote(s)
    return string.format('%q', s)
end

local buf = {}
local function w(s) buf[#buf + 1] = s end

w '-- @generated by tools/gen_api.lua — 请勿手工修改'
w '-- 来源: data/meta/jass/*.lua, data/meta/native/*.lua（由 Lua-Frame .meta 注解复制而来）'
w '-- 重新生成: bin\\lua53.exe tools\\gen_api.lua'
w 'return {'
w '  version = 1,'
w '  stats = {'
local totalFuncs, totalConsts = 0, 0
for _, mod in ipairs(sortedKeys(modules)) do
    totalFuncs = totalFuncs + (function()
        local n = 0
        for _ in pairs(modules[mod].functions) do n = n + 1 end
        return n
    end)()
    totalConsts = totalConsts + (function()
        local n = 0
        for _ in pairs(modules[mod].constants) do n = n + 1 end
        return n
    end)()
end
w(('    functions = %d,'):format(totalFuncs))
w(('    constants = %d,'):format(totalConsts))
w(('    modules = %d,'):format(#sortedKeys(modules)))
w '  },'

w '  modules = {'
for _, mod in ipairs(sortedKeys(modules)) do
    local m = modules[mod]
    w(('    [%s] = {'):format(quote(mod)))

    w '      functions = {'
    for _, name in ipairs(sortedKeys(m.functions)) do
        local fn = m.functions[name]
        local params = {}
        for _, p in ipairs(fn.params) do
            params[#params + 1] = ('{ %s, %s }'):format(quote(p.name), quote(p.type))
        end
        local returns = {}
        for _, r in ipairs(fn.returns) do returns[#returns + 1] = quote(r) end
        w(('        [%s] = { params = { %s }, returns = { %s } },'):format(
            quote(name), table.concat(params, ', '), table.concat(returns, ', ')))
    end
    w '      },'

    w '      constants = {'
    for _, name in ipairs(sortedKeys(m.constants)) do
        local value = m.constants[name]
        local literal
        if value == nil then
            literal = 'nil'
        elseif type(value) == 'string' then
            literal = quote(value)
        elseif type(value) == 'boolean' then
            literal = tostring(value)
        elseif math.type(value) == 'integer' then
            literal = string.format('%d', value)
        else
            literal = string.format('%.17g', value)
        end
        w(('        [%s] = %s,'):format(quote(name), literal))
    end
    w '      },'

    w '      const_types = {'
    for _, name in ipairs(sortedKeys(m.const_types)) do
        w(('        [%s] = %s,'):format(quote(name), quote(m.const_types[name])))
    end
    w '      },'
    w '    },'
end
w '  },'

w '  types = {'
for _, name in ipairs(sortedKeys(types)) do
    w(('    [%s] = { super = %s },'):format(quote(name), quote(types[name])))
end
w '  },'
w '  object_types = {'
for _, name in ipairs(sortedKeys(objectTypes)) do
    w(('    [%s] = true,'):format(quote(name)))
end
w '  },'
w '}'

local out = table.concat(buf, '\n') .. '\n'

if checkOnly then
    local existing = io.open(OUT, 'rb')
    if not existing then
        print('[check] 生成结果不存在: ' .. OUT)
        os.exit(1)
    end
    local old = existing:read 'a'
    existing:close()
    if old ~= out then
        print '[check] data/api_db.lua 与注解不一致，请重新运行 tools/gen_api.lua'
        os.exit(1)
    end
    print '[check] OK: data/api_db.lua 是最新的'
else
    local f = assert(io.open(OUT, 'wb'))
    f:write(out)
    f:close()
    print(('已生成 %s: %d 个函数, %d 个常量, %d 个类型, %.1f KB'):format(
        OUT, totalFuncs, totalConsts, #sortedKeys(types), #out / 1024))
end

if #warnings > 0 then
    print(('\n常量求值警告 (%d):'):format(#warnings))
    for i = 1, math.min(#warnings, 30) do print('  ' .. warnings[i]) end
end
