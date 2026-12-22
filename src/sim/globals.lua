-- sim/globals.lua — 安装/还原地图脚本可见的全局环境
--
-- 真实运行时里，地图脚本能直接看到：
--   import / register_japi / PATH / LOGPATH / MAPNAME / WARVERSION ...
--   jass、japi、log 三个汇总表
--   require 'jass.common'、require 'jass.code'、require 'jass.log' ...
-- 这里把上述内容注入 _G，并在 uninstall 时还原。
local U = require 'sim.util'

local G = {}

--- 取某个模块的函数签名表（api.db.modules[mod].functions）
local function db_functions_for(api, mod_name)
    local mod = api.db and api.db.modules[mod_name]
    return mod and mod.functions or {}
end

local MANUAL_MODULES = {
    'jass.log', 'jass.storm', 'jass.lni', 'jass.slk', 'jass.runtime',
    'jass.debug', 'jass.console', 'jass.message', 'jass.selector',
    'jass.globals', 'jass.bignum', 'jass.hook', 'jass.dzapi',
    'ffi', 'libxl', 'yasio', 'network', 'lpeglabel', 'debugger', 'snapshot',
}

local function make_loader(ctx)
    local loaded = ctx.imports

    local function pick_base()
        return rawget(_G, 'PATH') or ctx.cfg.path or '.'
    end

    local function load_path(path)
        local chunk, err = loadfile(path)
        if chunk then return chunk end
        -- 中文路径兜底：io.open 读入后 load
        local f = io.open(path, 'rb')
        if not f then return nil, err end
        local src = f:read 'a'
        f:close()
        local chunk2, err2 = load(src, '@' .. path:gsub('\\', '/'), 't')
        if chunk2 then return chunk2 end
        return nil, err2
    end

    local function run_module(path)
        local norm = U.normpath(path)
        local cached = loaded[norm]
        if cached ~= nil then
            if cached == true then return true end
            return cached
        end
        loaded[norm] = true -- 循环 import 的哨兵
        local chunk, err = load_path(path)
        if not chunk then
            loaded[norm] = nil
            return nil, err
        end
        local ok, result = xpcall(chunk, function(e)
            return debug.traceback(tostring(e), 2)
        end)
        if not ok then
            loaded[norm] = nil
            error(result, 0)
        end
        if result == nil then result = true end
        loaded[norm] = result
        package.loaded[norm] = result
        return result
    end

    --- import 的实现：支持 ".module"（当前文件目录）、"..module"（上一级）
    local function import(name)
        if type(name) ~= 'string' or name == '' then
            error('import: 模块名必须是字符串', 2)
        end
        local dots = name:match '^(%.*)' or ''
        if dots == '' then
            local ok, result = pcall(require, name)
            if ok then return result end
            -- require 找不到时，回退到按脚本目录搜索
            local base = pick_base()
            local rel = name:gsub('%.', '/')
            local candidates = {
                U.joinpath(base, rel .. '.lua'),
                U.joinpath(base, rel, 'init.lua'),
            }
            for _, path in ipairs(candidates) do
                if U.file_exists(path) then
                    return run_module(path)
                end
            end
            error(result, 2)
        end

        local caller = debug.getinfo(2, 'S')
        local source = caller and caller.source or ''
        local base
        if source:sub(1, 1) == '@' then
            base = U.dirname(source:sub(2))
        else
            base = pick_base()
        end
        for _ = 2, #dots do
            base = U.dirname(base)
        end
        local rest = name:sub(#dots + 1)
        local rel = rest:gsub('%.', '/')
        local candidates = {
            U.joinpath(base, rel .. '.lua'),
            U.joinpath(base, rel, 'init.lua'),
        }
        for _, path in ipairs(candidates) do
            if U.file_exists(path) then
                return run_module(path)
            end
        end
        error(string.format('import: 找不到模块 %q\n  已尝试:\n    %s', name,
            table.concat(candidates, '\n    ')), 2)
    end

    return import
end

--- 安装全局环境
---@param ctx table 上下文
---@param api table API 实例
function G.install(ctx, api)
    local cfg = ctx.cfg
    local saved = {}
    local created = {}

    local function set_global(name, value)
        local old = rawget(_G, name)
        if old == nil then created[#created + 1] = name else saved[name] = old end
        rawset(_G, name, value)
    end

    local script_dir = cfg.path or '.'
    set_global('PATH', script_dir)
    set_global('LOGPATH', cfg.log_path ~= '' and cfg.log_path or (cfg.data_dir or ''))
    set_global('MAPVERSION', cfg.map_version or '')
    set_global('BUILDDATE', cfg.build_date or '')
    set_global('LOCAL', cfg.local_mode ~= false)
    set_global('MAPNAME', cfg.map_name or 'SimMap')
    set_global('SAFEMAPNAME', (cfg.map_name or 'SimMap'):gsub('[^%w_]', '_'))
    set_global('WARVERSION', cfg.war_version or '1.27a')

    set_global('fourCC', function(value)
        if type(value) == 'number' then return value end
        local text = tostring(value or '')
        if #text ~= 4 then return nil end
        local a, b, c, d = text:byte(1, 4)
        local v = ((a * 256 + b) * 256 + c) * 256 + d
        if v > 0x7FFFFFFF then v = v - 0x100000000 end
        return v
    end)

    set_global('import', make_loader(ctx))
    set_global('register_japi', function(definition)
        return api:register_japi(definition)
    end)
    ctx.post_messages = ctx.post_messages or {}
    set_global('post_message', function(url, body)
        local record = {
            url = tostring(url or ''),
            body = tostring(body or ''),
            time = ctx.sched and ctx.sched.now or 0,
        }
        ctx.post_messages[#ctx.post_messages + 1] = record
        -- 离线环境不发送真实 HTTP；保留 basic 库的 post_message 调用契约与可检查状态。
        ctx:log('debug', ('[post_message] %s (%d bytes)'):format(record.url, #record.body))
        return true
    end)

    ---------------------------------------------------------------------
    -- 模块表
    ---------------------------------------------------------------------
    local modules = api.modules
    ctx.api = api

    local extra = require 'sim.modules'.install(ctx, api)
    for mod_name, instance in pairs(extra) do
        modules[mod_name] = instance
        package.preload[mod_name] = function() return instance end
        package.loaded[mod_name] = instance
    end
    -- libxl.excel 的离线回退 searcher：放在 Lua 文件 searcher 之后，工程自带模块优先。
    local libxl_excel = require 'sim.modules.libxl_excel'
    local host_searcher = libxl_excel.make_searcher()
    table.insert(package.searchers, 3, host_searcher)
    ctx.host_searchers = ctx.host_searchers or {}
    ctx.host_searchers[#ctx.host_searchers + 1] = host_searcher
    if ctx.gchash then
        require('sim.gchash').install(ctx.gchash, set_global)
    end

    for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.ai', 'jass.japi' } do
        if modules[mod_name] then
            package.preload[mod_name] = function() return modules[mod_name] end
            package.loaded[mod_name] = modules[mod_name]
        end
    end

    -- jass 汇总表：依次查 common -> code -> japi -> ai
    local jass_lookup = { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }
    local jass_proxy = setmetatable({}, {
        __index = function(_, key)
            for _, mod_name in ipairs(jass_lookup) do
                local m = modules[mod_name]
                local v = m and m[key]
                if v ~= nil then return v end
            end
            return nil
        end,
        __metatable = false,
    })
    set_global('jass', jass_proxy)
    set_global('japi', modules['jass.japi'])
    set_global('log', modules['jass.log'])
    package.preload['jass'] = function() return jass_proxy end
    package.loaded['jass'] = jass_proxy

    -- 函数也挂到全局：JASS 转 Lua 的脚本、以及习惯直接写 CreateUnit(...) 的地图代码
    -- 依赖这一点（真实平台同样暴露了大量全局 JASS 函数/常量）。
    local installed_functions = 0
    for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
        local m = modules[mod_name]
        if m then
            for fname in pairs(db_functions_for(api, mod_name)) do
                if rawget(_G, fname) == nil then
                    rawset(_G, fname, m[fname])
                    created[#created + 1] = fname
                    installed_functions = installed_functions + 1
                end
            end
        end
    end
    ctx.installed_functions = installed_functions

    ---------------------------------------------------------------------
    -- 常量（同时挂到全局，JASS 转 Lua 的脚本会直接使用）
    ---------------------------------------------------------------------
    local installed, skipped = api:install_constants(_G)
    ctx.constant_count = installed
    ctx.constant_skipped = skipped

    ---------------------------------------------------------------------
    -- 兼容模式（LuaJIT / Lua 5.1 地图脚本）
    ---------------------------------------------------------------------
    if cfg.compat then
        local added = require 'sim.compat'.install(ctx, set_global)
        ctx.compat_globals = added
    end

    ---------------------------------------------------------------------
    -- print
    ---------------------------------------------------------------------
    set_global('print', function(...) ctx:print(...) end)
    ctx.saved_globals = saved
    ctx.created_globals = created
    return true
end

--- 还原全局环境
function G.uninstall(ctx)
    if not ctx then return end
    if ctx.host_searchers then
        for i = #package.searchers, 1, -1 do
            for _, searcher in ipairs(ctx.host_searchers) do
                if package.searchers[i] == searcher then
                    table.remove(package.searchers, i)
                    break
                end
            end
        end
        ctx.host_searchers = nil
    end
    for name, value in pairs(ctx.saved_globals or {}) do
        rawset(_G, name, value)
    end
    for _, name in ipairs(ctx.created_globals or {}) do
        rawset(_G, name, nil)
    end
    local names = {
        'jass.common', 'jass.code', 'jass.ai', 'jass.japi', 'jass.log', 'jass.storm',
        'jass.lni', 'jass.slk', 'jass.runtime', 'jass.debug', 'jass.console',
        'jass.message', 'jass.selector', 'jass.globals', 'jass.bignum', 'jass.hook',
        'jass.dzapi', 'jass', 'ffi', 'libxl', 'yasio', 'network', 'lpeglabel',
        'debugger', 'snapshot', 'libxl.excel', 'sim',
    }
    for _, name in ipairs(names) do
        package.loaded[name] = nil
        package.preload[name] = nil
    end
    ctx.saved_globals = nil
    ctx.created_globals = nil
end

return G
