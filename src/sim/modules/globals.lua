-- sim/modules/globals.lua — jass.globals：由 Rust JASS 虚拟机读取/执行 war3map.j
--
-- 与上一版 Lua 解释器不同，本模块不再在 Lua 里定义 JASS 的词法、语法、类型
-- 检查或求值器。真正解析、检查并运行 JASS 的是 Rust 虚拟机：
--   * bin/jass_vm.dll 提供 Lua 5.3 C 接口（jass_vm 模块）；
--   * 运行时用 data/api_db.lua 生成声明 prelude（sim/jass_prelude.lua）；
--   * JASS native 调用通过 hook 转回 SIM 的 jass.common/code/japi/ai 实现，
--     JASS code 值则转换为可在 SIM 事件系统中调用的 Lua 回调；
--   * 本文件只保留 globals_info、Lua 侧全局变量/数组代理、常量只读与警告
--     收集，以及 config → main（无 main 时 InitGlobals）的入口调度。
--
-- 源文件查找顺序：显式 war3map_j/globals_file → --map 指向的工程（含 map/ 子目录）
-- → 脚本/--path 所在目录 → --data/--fixtures/--data-path → 当前目录。
local U = require 'sim.util'
local Prelude = require 'sim.jass_prelude'

local M = {}

local NULL = {}
local MAX_ARRAY_INDEX = 8191
local DEFAULT_VALUES = {
    integer = 0,
    real = 0.0,
    boolean = false,
    string = '',
}

M.NULL = NULL

local MODULE_ORDER = { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }

local function add_search_dir(dirs, seen, path)
    if type(path) ~= 'string' or path == '' then return end
    local norm = U.normpath(path):gsub('^%./', '')
    if norm == '' or seen[norm] then return end
    seen[norm] = true
    dirs[#dirs + 1] = norm
end

--- 仅在 --map 指向的工程中查找 war3map.j（也支持直接传 war3map.j 文件）。
function M.find_map_source(map_dir)
    if type(map_dir) ~= 'string' or map_dir == '' then return nil end
    local direct = U.normpath(map_dir)
    if U.file_exists(direct) then return direct:gsub('^%./', '') end
    local dirs, seen = {}, {}
    local dir = U.normpath(map_dir):gsub('^%./', '')
    add_search_dir(dirs, seen, dir)
    add_search_dir(dirs, seen, U.joinpath(dir, 'map'))
    local parent = U.dirname(dir)
    if parent ~= '.' and parent ~= dir then
        add_search_dir(dirs, seen, parent)
        add_search_dir(dirs, seen, U.joinpath(parent, 'map'))
    end
    for _, candidate in ipairs(dirs) do
        local path = U.joinpath(candidate, 'war3map.j')
        if U.file_exists(path) then return path end
    end
    return nil
end

--- 找到要读取的 war3map.j；找不到返回 nil（不视为错误）。
function M.find_source(ctx)
    local cfg = ctx and ctx.cfg or {}
    local function existing(path)
        if type(path) ~= 'string' or path == '' then return nil end
        local norm = U.normpath(path)
        if U.file_exists(norm) then return norm end
        return nil
    end
    for _, key in ipairs { 'war3map_j', 'globals_file', 'jass_globals' } do
        local path = existing(cfg[key])
        if path then return path end
    end

    local dirs, seen = {}, {}
    local function add_with_map(path)
        if type(path) ~= 'string' or path == '' then return end
        local dir = U.normpath(path):gsub('^%./', '')
        add_search_dir(dirs, seen, dir)
        add_search_dir(dirs, seen, U.joinpath(dir, 'map'))
        local parent = U.dirname(dir)
        if parent ~= '.' and parent ~= dir then
            add_search_dir(dirs, seen, parent)
            add_search_dir(dirs, seen, U.joinpath(parent, 'map'))
        end
    end

    local map_source = M.find_map_source(cfg.map_dir)
    if map_source then return map_source end
    if type(cfg.script) == 'string' and cfg.script ~= '' then
        add_with_map(U.dirname(cfg.script))
    end
    if type(cfg.path) == 'string' and cfg.path ~= '' then add_with_map(cfg.path) end
    for _, path in ipairs(cfg.paths or {}) do add_with_map(path) end
    for _, key in ipairs { 'data_dir', 'fixtures' } do
        if type(cfg[key]) == 'string' and cfg[key] ~= '' then add_with_map(cfg[key]) end
    end
    for _, path in ipairs(cfg.data_paths or {}) do add_with_map(path) end
    add_with_map('.')

    for _, dir in ipairs(dirs) do
        local path = U.joinpath(dir, 'war3map.j')
        if U.file_exists(path) then return path end
    end
    return nil
end

local function default_for(type_name)
    return DEFAULT_VALUES[tostring(type_name or ''):lower()]
end

local function is_handle_type(type_name)
    type_name = tostring(type_name or '')
    return type_name ~= 'integer' and type_name ~= 'real' and type_name ~= 'boolean'
        and type_name ~= 'string' and type_name ~= 'code' and type_name ~= 'nothing'
        and type_name ~= 'null'
end

local function main_module_lookup(api, name)
    if not api or type(api.modules) ~= 'table' then return nil end
    for _, module_name in ipairs(MODULE_ORDER) do
        local module = api.modules[module_name]
        if type(module) == 'table' then
            local value = module[name]
            if value ~= nil then return value end
        end
    end
    return nil
end

local function capture(ctx, message)
    ctx.errors:capture('load', message, { origin = '加载 war3map.j 全局变量' })
    ctx:log('error', message)
end

-----------------------------------------------------------------------------
-- Rust JASS VM DLL
-----------------------------------------------------------------------------
local vm_module

local function load_vm_module(root, configured)
    if vm_module then return vm_module end
    local candidates = {}
    local explicit = configured
    if type(explicit) ~= 'string' or explicit == '' then
        explicit = rawget(_G, 'JASS_VM_DLL')
    end
    if type(explicit) == 'string' and explicit ~= '' then candidates[#candidates + 1] = explicit end
    candidates[#candidates + 1] = U.joinpath(root or rawget(_G, 'SIM_ROOT') or '.', 'bin', 'jass_vm.dll')
    local errors = {}
    for _, path in ipairs(candidates) do
        local loader, err = package.loadlib(path, 'luaopen_jass_vm')
        if loader then
            local ok, mod = pcall(loader)
            if ok and type(mod) == 'table' then
                vm_module = mod
                return mod
            end
            errors[#errors + 1] = tostring(mod)
        else
            errors[#errors + 1] = tostring(err)
        end
    end
    return nil, ('无法加载 Rust JASS VM DLL（jass_vm.dll）: %s'):format(table.concat(errors, '; '))
end

local prelude_cache = setmetatable({}, { __mode = 'k' })

local function build_prelude(api)
    local db = api and api.db
    if not db or not db.modules then return '' end
    local cached = prelude_cache[db]
    if cached == nil then
        local ok, text = pcall(Prelude.build, db)
        if not ok then return nil, tostring(text) end
        prelude_cache[db] = text
        cached = text
    end
    return cached
end

-----------------------------------------------------------------------------
-- JASS 全局值 <-> Lua 值
-----------------------------------------------------------------------------
local function make_code_callback(state, index)
    local vm = state.vm
    return function()
        local result, err = vm:call_index(index)
        if err then error(err, 0) end
        return result
    end
end

local function raw_to_lua(state, type_name, raw)
    if raw == nil then
        if type_name == 'string' then return '' end
        if type_name == 'boolean' then return false end
        if type_name == 'integer' then return 0 end
        if type_name == 'real' then return 0.0 end
        return nil
    end
    if is_handle_type(type_name) then
        if type(raw) == 'number' then
            local rec = state.ctx.handle.recs[raw]
            if rec then return state.ctx.handle:wrap(rec) end
        end
        return raw
    end
    if type_name == 'code' then
        if type(raw) == 'number' then
            return make_code_callback(state, raw)
        end
        return nil
    end
    return raw
end

local function lua_to_vm_value(state, type_name, value)
    if value == nil then return nil end
    if is_handle_type(type_name) then
        if type(value) == 'table' or type(value) == 'userdata' then
            local id = state.ctx.handle:id_of(value)
            if id and id ~= 0 then return id end
            return nil
        end
        return value
    end
    if type_name == 'code' then
        -- Lua 函数无法直接变成 JASS 的 code 索引；由全局表覆盖层保留。
        if type(value) == 'number' then return value end
        return nil, 'code globals only accept JASS function indexes from Lua'
    end
    return value
end

local function read_scalar(state, def)
    local name = def.name
    local vm = state.vm
    if not vm then return default_for(def.type) end
    if state.overlay_set[name] then return state.overlay[name] end
    if type(def.type) == 'code' then
        local raw, err = vm:get_global(name)
        if err then return nil end
        if raw == nil then return nil end
        return make_code_callback(state, raw)
    end
    local raw, err = vm:get_global(name)
    if err then return default_for(def.type) end
    return raw_to_lua(state, def.type, raw)
end

local function make_array_proxy(state, def)
    local name = def.name
    local proxy = {}
    local values = {}
    local meta = {
        __index = function(_, key)
            if type(key) ~= 'number' or key ~= math.floor(key)
                or key < 0 or key > MAX_ARRAY_INDEX then
                return nil
            end
            if state.overlay_set[name] then
                local whole = state.overlay[name]
                if type(whole) == 'table' then
                    local v = whole[key]
                    if v ~= nil then return v end
                end
            end
            local raw, err = state.vm:get_array(name, key)
            if err then return nil end
            return raw_to_lua(state, def.type, raw)
        end,
        __newindex = function(_, key, value)
            if type(key) ~= 'number' or key ~= math.floor(key) then
                error('JASS 数组下标必须是整数', 2)
            end
            if key < 0 or key > MAX_ARRAY_INDEX then
                error(('JASS 数组下标越界: %s（允许 0..%d）'):format(tostring(key), MAX_ARRAY_INDEX), 2)
            end
            local converted, convert_error = lua_to_vm_value(state, def.type, value)
            if convert_error then error(convert_error, 2) end
            local ok, err = state.vm:set_array(name, key, converted)
            if not ok then error(tostring(err), 2) end
            -- 读取始终来自 Rust VM；这里只保留 pairs() 所需的镜像。
            values[key] = value
        end,
        __pairs = function()
            return next, values, nil
        end,
        __metatable = false,
    }
    return setmetatable(proxy, meta)
end

local function make_global_table(state)
    local globals = {}
    local meta = {
        __index = function(_, key)
            if type(key) ~= 'string' then return nil end
            local def = state.defs[key]
            if def then
                if state.overlay_set[key] then
                    local value = state.overlay[key]
                    if def.array and value == nil then return state.proxies[key] end
                    return value
                end
                if def.array then
                    local proxy = state.proxies[key]
                    if not proxy then
                        proxy = make_array_proxy(state, def)
                        state.proxies[key] = proxy
                    end
                    return proxy
                end
                return read_scalar(state, def)
            end
            if state.overlay_set[key] then return state.overlay[key] end
            return nil
        end,
        __newindex = function(_, key, value)
            if type(key) ~= 'string' then rawset(globals, key, value); return end
            local def = state.defs[key]
            if def and def.constant then return end -- JASS constant 只读
            if def and def.array and value == nil then return end
            if not def then
                if not state.extra_set[key] then
                    state.extra_set[key] = true
                    state.extra_order[#state.extra_order + 1] = key
                end
                state.overlay_set[key] = true
                state.overlay[key] = value
                state.values[key] = value == nil and NULL or value
                return
            end
            -- 对 nil 值保留 Lua 侧语义（旧哑 VM 读回 nil），不写回 Rust 类型默认值。
            if value == nil then
                state.overlay_set[key] = true
                state.overlay[key] = nil
                state.values[key] = NULL
                return
            end
            if def.array then
                -- 整个数组赋值比较罕见；保留为覆盖层，不破坏 VM 数组。
                state.overlay_set[key] = true
                state.overlay[key] = value
                return
            end
            if type(def.type) == 'code' and type(value) == 'function' then
                state.overlay_set[key] = true
                state.overlay[key] = value
                state.values[key] = value
                return
            end
            local converted, convert_error = lua_to_vm_value(state, def.type, value)
            if convert_error then
                state.overlay_set[key] = true
                state.overlay[key] = value
                state.values[key] = value
                return
            end
            local ok = state.vm and state.vm:set_global(key, converted)
            if ok then
                state.overlay_set[key] = nil
                state.overlay[key] = nil
                state.values[key] = value
            else
                state.overlay_set[key] = true
                state.overlay[key] = value
                state.values[key] = value
            end
        end,
        __pairs = function()
            local index = 0
            return function()
                index = index + 1
                local name
                if index <= #state.order then
                    name = state.order[index]
                else
                    local extra_index = index - #state.order
                    if extra_index > #state.extra_order then return nil end
                    name = state.extra_order[extra_index]
                end
                return name, globals[name]
            end
        end,
        __metatable = false,
    }
    return setmetatable(globals, meta)
end

-----------------------------------------------------------------------------
-- 将 JASS native 调用桥接回 SIM
-----------------------------------------------------------------------------
local function default_return(type_name)
    type_name = tostring(type_name or '')
    if type_name == 'integer' then return 0 end
    if type_name == 'real' then return 0.0 end
    if type_name == 'boolean' then return false end
    if type_name == 'string' then return '' end
    if type_name == 'code' then return nil end
    if is_handle_type(type_name) then return nil end
    return nil
end

local function encode_return(ctx, type_name, value)
    type_name = tostring(type_name or '')
    if type_name == 'nothing' or type_name == '' then return nil end
    if type_name == 'code' then
        return nil
    end
    if is_handle_type(type_name) then
        if value == nil then return nil end
        if type(value) == 'number' then return value end
        local id = ctx.handle:id_of(value)
        if id and id ~= 0 then return id end
        return nil
    end
    if type_name == 'boolean' then
        if value == nil then return false end
        return value and true or false
    end
    return value
end

local function make_hook(ctx, api, state)
    local function decode_argument(type_name, value)
        if value == nil then return nil end
        if type_name == 'code' then
            if type(value) == 'number' then
                return make_code_callback(state, value)
            end
            return nil
        end
        if is_handle_type(type_name) then
            if type(value) == 'number' then
                local rec = ctx.handle.recs[value]
                if rec then return ctx.handle:wrap(rec) end
                return value
            end
            return value
        end
        return value
    end

    return function(name, args, info)
        local fn = main_module_lookup(api, name)
        if type(fn) ~= 'function' then
            local fallback = rawget(_G, name)
            if type(fallback) == 'function' then fn = fallback end
        end
        if type(fn) ~= 'function' then
            return default_return(info.returns),
                ('未知函数 %s()，初始化表达式按未解析处理'):format(tostring(name))
        end
        local params = info.params or {}
        local sim_args = {}
        for index = 1, #params do
            sim_args[index] = decode_argument(params[index], args[index])
        end
        local ok, result
        if #params == 0 then
            ok, result = pcall(fn)
        else
            ok, result = pcall(fn, table.unpack(sim_args, 1, #params))
        end
        if not ok then
            return default_return(info.returns),
                ('函数 %s() 执行失败: %s'):format(tostring(name), tostring(result))
        end
        return encode_return(ctx, info.returns, result)
    end
end

-----------------------------------------------------------------------------
-- 模块实例
-----------------------------------------------------------------------------
--- 创建 jass.globals 实例。
function M.new(ctx, api)
    local state = {
        defs = {},
        values = {},
        order = {},
        extra_set = {},
        extra_order = {},
        overlay = {},
        overlay_set = {},
        proxies = {},
        warnings = {},
        vm = nil,
        ctx = ctx,
        api = api,
    }
    local info = {
        loaded = false,
        finalized = false,
        source = nil,
        path = nil,
        definitions = {},
        definition_map = {},
        values = state.values,
        assignments = 0,
        calls = 0,
        vm_steps = 0,
        errors = {},
        warnings = state.warnings,
        functions = {},
        entries = {},
        config_found = false,
        main_found = false,
    }
    ctx.globals_info = info
    local globals = make_global_table(state)
    ctx.globals = globals

    local path = M.find_source(ctx)
    if not path then
        local cfg = ctx.cfg or {}
        local explicit = cfg.war3map_j or cfg.globals_file or cfg.jass_globals
        if type(explicit) == 'string' and explicit ~= '' then
            local msg = ('[globals] 找不到指定的 war3map.j: %s'):format(explicit)
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
        end
        return globals
    end
    info.source, info.path = path, path

    local finalized = false
    local function initialize()
        if finalized then return end
        finalized = true
        local text, read_error = U.readfile(path)
        if not text then
            local msg = ('[globals] 无法读取 %s: %s'):format(path, tostring(read_error))
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
            ctx.globals_finalize = nil
            return
        end

        local cfg = ctx.cfg or {}
        local dll, dll_error = load_vm_module(ctx.simRoot, cfg.jass_vm_dll)
        if not dll then
            local msg = ('[globals] %s'):format(tostring(dll_error))
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
            ctx.globals_finalize = nil
            return
        end

        local prelude, prelude_error = build_prelude(api)
        if not prelude then
            local msg = ('[globals] 无法生成 JASS API 声明: %s'):format(tostring(prelude_error))
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
            ctx.globals_finalize = nil
            return
        end

        local vm = dll.new()
        state.vm = vm
        vm:set_native_hook(make_hook(ctx, api, state))
        local ok, err = vm:load(prelude, text)
        if not ok then
            local message = tostring(err)
            if not message:find('endglobals', 1, true) then
                message = message .. '（请检查 globals/endglobals 块是否完整）'
            end
            local msg = ('[globals] 解析 %s 失败: %s'):format(path, message)
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
            ctx.globals_finalize = nil
            return
        end
        info.loaded = true

        local script_index = prelude ~= '' and 1 or 0
        local metadata = vm:globals()
        for _, def in ipairs(metadata) do
            if def.script == script_index then
                local entry = {
                    name = def.name,
                    type = def.type,
                    array = def.array,
                    constant = def.constant,
                    line = def.line,
                }
                if not state.defs[def.name] then
                    state.order[#state.order + 1] = def.name
                end
                state.defs[def.name] = entry
            end
        end
        local function_set = {}
        for _, fn in ipairs(vm:functions()) do
            if fn.script == script_index then
                function_set[fn.name] = true
                info.functions[#info.functions + 1] = fn.name
            end
        end
        table.sort(info.functions)
        info.config_found = function_set['config'] == true
        info.main_found = function_set['main'] == true

        local warnings = vm:warnings()
        for _, warning in ipairs(warnings) do
            state.warnings[#state.warnings + 1] = warning
        end

        local function run_entry(name)
            info.entries[#info.entries + 1] = name
            local result, run_error = vm:call_name(name)
            if run_error then
                local warning = ('执行 %s() 初始化失败: %s'):format(name, tostring(run_error))
                state.warnings[#state.warnings + 1] = warning
                ctx:log('warn', ('[globals] %s'):format(warning))
            end
            return result
        end

        -- 真实引擎先调用 config 配置玩家/队伍/出生点，再调用 main。
        -- 无 main 的简化脚本退回直接执行 InitGlobals（兼容上一版静态初始化行为）。
        if info.config_found then run_entry('config') end
        if info.main_found then
            run_entry('main')
        elseif function_set['InitGlobals'] then
            run_entry('InitGlobals')
        end

        local stats = vm:stats()
        info.assignments = stats.assignments or 0
        info.calls = stats.calls or 0
        info.vm_steps = stats.operations or 0

        info.definitions = {}
        for _, name in ipairs(state.order) do
            local def = state.defs[name]
            local current
            if def.array then
                local proxy = state.proxies[name]
                if not proxy then
                    proxy = make_array_proxy(state, def)
                    state.proxies[name] = proxy
                end
                current = proxy
            else
                current = read_scalar(state, def)
            end
            state.values[name] = current == nil and NULL or current
            info.definitions[#info.definitions + 1] = {
                name = name,
                type = def.type,
                array = def.array,
                constant = def.constant,
                line = def.line,
                value = current,
            }
        end
        info.definition_map = state.defs
        info.values = state.values
        info.finalized = true
        ctx.globals_finalize = nil
    end

    if ctx.players_initialized then
        initialize()
    else
        ctx.globals_finalize = initialize
    end
    return globals
end

return M
