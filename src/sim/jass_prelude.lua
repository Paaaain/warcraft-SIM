-- sim/jass_prelude.lua — 由 SIM 的 API 数据库生成 JASS 前置声明
--
-- Rust JASS 虚拟机负责 JASS 的词法、语法、类型检查与执行；它需要一个
-- common.j / Blizzard.j 式的声明环境来解析 native 与枚举常量。离线的
-- API 数据库已经保存了这些签名，因此在使用前按需生成一段 JASS prelude：
--   * 句柄类型继承树（type X extends Y）；
--   * jass.common / jass.code / jass.japi / jass.ai 的 native 声明；
--   * 可表达为 JASS 字面量的常量，以及通过 Convert* 生成的枚举句柄常量。
-- 不生成任何 JASS 语句或函数实现；真正的执行由 bin/jass_vm.dll 完成。

local P = {}

local MODULES = { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }

local PRIMITIVES = {
    integer = true, real = true, boolean = true, string = true,
    code = true, nothing = true, handle = true, any = true,
}

-- JASS 保留字；API 数据库里有一个名叫 string 的函数，必须跳过。
local KEYWORDS = {}
for _, word in ipairs {
    'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function',
    'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return', 'then',
    'true', 'until', 'while', 'integer', 'real', 'boolean', 'string', 'code',
    'handle', 'nothing', 'type', 'extends', 'constant', 'native', 'takes',
    'returns', 'globals', 'endglobals', 'array', 'debug', 'set', 'call',
    'loop', 'endloop', 'exitwhen', 'endif', 'endfunction',
} do
    KEYWORDS[word] = true
end

local function valid_identifier(name)
    return type(name) == 'string'
        and name:match('^[A-Za-z_][A-Za-z0-9_]*$') ~= nil
        and not name:match('_$')
        and not KEYWORDS[name]
end

local function normalize_type(db, type_name)
    if type(type_name) ~= 'string' then return nil end
    if type_name == 'code?' or type_name == 'fun()' then return 'code' end
    if type_name == 'number' then return 'real' end
    if type_name == 'string?' then return 'string' end
    if type_name == 'boolean?' then return 'boolean' end
    -- Array-valued API annotations are not JASS parameter types.
    if type_name:find('%[%]$') then return nil end
    if PRIMITIVES[type_name] or (db.types and db.types[type_name]) then
        return type_name
    end
    return nil
end

local function escape_string(value)
    if value:find('%z') then return nil end
    value = value:gsub('\\', '\\\\')
        :gsub('"', '\\"')
        :gsub('\n', '\\n')
        :gsub('\r', '\\r')
        :gsub('\t', '\\t')
    return '"' .. value .. '"'
end

local function real_literal(value)
    local text = string.format('%.9g', value)
    if text:find('[eE]') then
        text = string.format('%.9f', value)
    end
    if not text:find('%.') then text = text .. '.0' end
    return text
end

local function sorted_keys(map)
    local keys = {}
    for key in pairs(map or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

--- 生成 JASS 前置声明文本；db 为 data/api_db.lua 返回的数据库。
---@param db table
---@return string
function P.build(db)
    local out = {}
    local function add(line) out[#out + 1] = line end
    local types = db.types or {}
    local modules = db.modules or {}

    -- 类型必须按父类型在前排列。
    local function type_depth(name)
        local depth = 0
        local current = name
        while types[current] and types[current].super do
            current = types[current].super
            depth = depth + 1
            if depth > 64 then break end
        end
        return depth
    end
    local type_names = {}
    for name, info in pairs(types) do
        if not PRIMITIVES[name] and info.super then
            type_names[#type_names + 1] = name
        end
    end
    table.sort(type_names, function(a, b)
        local da, dbv = type_depth(a), type_depth(b)
        if da ~= dbv then return da < dbv end
        return a < b
    end)
    for _, name in ipairs(type_names) do
        add(('type %s extends %s'):format(name, types[name].super))
    end

    -- 先收集所有可用的 native，避免重名（common/japi 有少量重复）。
    local emitted = {}
    for _, mod_name in ipairs(MODULES) do
        local mod = modules[mod_name]
        local functions = mod and mod.functions or {}
        for _, name in ipairs(sorted_keys(functions)) do
            if not emitted[name] and valid_identifier(name) then
                local signature = functions[name]
                local params = {}
                local ok = true
                for _, parameter in ipairs(signature.params or {}) do
                    local type_name = normalize_type(db, parameter[2])
                    if not type_name then
                        ok = false
                        break
                    end
                    params[#params + 1] = ('%s p%d'):format(type_name, #params)
                end
                local returns = 'nothing'
                if signature.returns and signature.returns[1] and signature.returns[1] ~= '' then
                    returns = normalize_type(db, signature.returns[1])
                    if not returns then ok = false end
                end
                if ok then
                    emitted[name] = true
                    add(('native %s takes %s returns %s'):format(
                        name, #params > 0 and table.concat(params, ', ') or 'nothing', returns))
                end
            end
        end
    end

    -- 枚举类 Convert*：用于把单位状态、玩家状态等句柄类型常量初始化成与
    -- SIM 原生函数参数兼容的 JASS 句柄值。
    local convert = {}
    for _, mod_name in ipairs(MODULES) do
        local functions = modules[mod_name] and modules[mod_name].functions or {}
        for name, signature in pairs(functions) do
            local returns = signature.returns
            local params = signature.params or {}
            if name:match('^Convert') and returns and #returns == 1
                and #params == 1 and params[1][2] == 'integer' then
                convert[returns[1]] = convert[returns[1]] or name
            end
        end
    end

    local constants = {}
    local seen_constant = {}
    for _, mod_name in ipairs(MODULES) do
        local mod = modules[mod_name]
        local values = mod and mod.constants or {}
        local const_types = mod and mod.const_types or {}
        for _, name in ipairs(sorted_keys(const_types)) do
            if valid_identifier(name) and not seen_constant[name] and values[name] ~= nil then
                local type_name = normalize_type(db, const_types[name])
                local value = values[name]
                local declaration
                if type_name == 'integer' then
                    if type(value) == 'number' and value == math.floor(value)
                        and value >= -2147483648 and value <= 2147483647 then
                        declaration = ('constant integer %s = %d'):format(name, value)
                    end
                elseif type_name == 'real' then
                    if type(value) == 'number' then
                        declaration = ('constant real %s = %s'):format(name, real_literal(value))
                    end
                elseif type_name == 'boolean' then
                    if type(value) == 'boolean' then
                        declaration = ('constant boolean %s = %s'):format(name, tostring(value))
                    end
                elseif type_name == 'string' then
                    if type(value) == 'string' then
                        local escaped = escape_string(value)
                        if escaped then
                            declaration = ('constant string %s = %s'):format(name, escaped)
                        end
                    end
                elseif type_name and not PRIMITIVES[type_name] and convert[type_name]
                    and type(value) == 'number' and value == math.floor(value) then
                    declaration = ('constant %s %s = %s(%d)'):format(
                        type_name, name, convert[type_name], value)
                end
                if declaration then
                    seen_constant[name] = true
                    constants[#constants + 1] = declaration
                end
            end
        end
    end
    if #constants > 0 then
        add('globals')
        for _, line in ipairs(constants) do add(line) end
        add('endglobals')
    end

    return table.concat(out, '\n') .. '\n'
end

return P
