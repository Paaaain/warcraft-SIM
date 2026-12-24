-- sim/jass_prelude.lua — 由 SIM 的 API 数据库生成 JASS 扩展前置声明
--
-- common.j 的类型、native 与常量已由 Rust VM 内置（jass-vm/src/common.j）；
-- 这里只生成 non-common 扩展（jass.code = Blizzard.j、jass.ai = common.ai、
-- jass.japi），由 Lua side 经 VM native API 注册/绑定。P.build_common 仅用于
-- 开发时重新生成 VM 内置的 common.j 资源。真正的执行由 bin/jass_vm.dll 完成。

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

local function build(db, opts)
    opts = opts or {}
    local include_types = opts.include_types ~= false
    local selected_modules = opts.modules or MODULES
    local skip_natives = opts.skip_natives or {}
    local skip_constants = opts.skip_constants or {}
    local out = {}
    local function add(line) out[#out + 1] = line end
    local types = db.types or {}
    local modules = db.modules or {}

    if include_types then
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
    end

    -- 先收集所有可用的 native，避免重名（common/japi 有少量重复）。
    local emitted = {}
    for _, mod_name in ipairs(selected_modules) do
        local mod = modules[mod_name]
        local functions = mod and mod.functions or {}
        for _, name in ipairs(sorted_keys(functions)) do
            if not emitted[name] and not skip_natives[name] and valid_identifier(name) then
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
    for _, mod_name in ipairs(selected_modules) do
        local mod = modules[mod_name]
        local values = mod and mod.constants or {}
        local const_types = mod and mod.const_types or {}
        for _, name in ipairs(sorted_keys(const_types)) do
            if valid_identifier(name) and not seen_constant[name]
                and not skip_constants[name] and values[name] ~= nil then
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

--- 生成完整 JASS 前置声明（兼容调试/旧调用；运行时不使用）。
function P.build(db)
    return build(db, {})
end

--- 生成 VM 内置的 common.j：类型 + jass.common native + jass.common 常量。
function P.build_common(db)
    return build(db, {
        include_types = true,
        modules = { 'jass.common' },
    })
end

--- 生成 Lua 侧扩展声明：仅 jass.code / jass.japi / jass.ai 的 native 与常量，
--- 跳过所有已在 common.j 中声明的 native/常量（类型也由 common.j 提供）。
function P.build_extensions(db)
    local common = db.modules and db.modules['jass.common'] or {}
    local skip_natives = {}
    for name in pairs(common.functions or {}) do skip_natives[name] = true end
    local skip_constants = {}
    for name in pairs(common.constants or {}) do skip_constants[name] = true end
    return build(db, {
        include_types = false,
        modules = { 'jass.code', 'jass.japi', 'jass.ai' },
        skip_natives = skip_natives,
        skip_constants = skip_constants,
    })
end

return P
