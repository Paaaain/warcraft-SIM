-- sim/offline_check.lua — run.lua --check 的离线代码检查
--
-- 不启动 Warcraft、不执行地图脚本：
--   * Lua：主脚本 + 项目目录 / --path / --map 下的 .lua 全部 loadfile 语法检查；
--   * JASS：自动发现 war3map.j，用 Rust VM 的 check-only 接口做语法、类型、
--     未知函数/变量/参数数量与重复声明检查（不初始化全局、不调用 native）。
-- 纯 JASS 声明（common.j + jass.code/japi/ai 扩展）来自仓库内的 API 数据库，
-- 因此不需要本机安装 Warcraft。

local U = require 'sim.util'

local M = {}

local SKIP_SEGMENTS = {
    ['.git'] = true,
    ['node_modules'] = true,
    ['logs'] = true,
    ['bin'] = true,
    ['jass-vm'] = true,
    ['sim-tmp'] = true,
    ['tmp'] = true,
}

local function norm(path)
    return U.normpath(path):gsub('^%./', '')
end

local function relative_to(root, path)
    local root_norm = norm(root)
    local path_norm = norm(path)
    if root_norm ~= '.' then
        local root_low, path_low = root_norm:lower(), path_norm:lower()
        if path_low == root_low then return '' end
        if path_low:sub(1, #root_low + 1) == root_low .. '/' then
            return path_norm:sub(#root_norm + 2)
        end
    end
    return path_norm
end

local function should_skip(relative)
    for segment in relative:lower():gmatch '[^/]+' do
        if SKIP_SEGMENTS[segment] then return true end
    end
    return false
end

local function absolute_path(path)
    local p = norm(path)
    if p:match '^%a:/' or p:match '^/' then return p end
    local win_path = p:gsub('/', '\\')
    local pipe = io.popen('for %I in ("' .. win_path .. '") do @echo %~fI')
    if pipe then
        local line = pipe:read('*l')
        pipe:close()
        if line and line ~= '' then return norm(line) end
    end
    return p
end

local function collect_lua_from_root(root, out, seen)
    local root_norm = norm(root)
    local absolute_root = absolute_path(root_norm)
    if U.file_exists(root_norm) then
        local rel = relative_to(root_norm, root_norm)
        if not should_skip(rel) and not seen[root_norm] and root_norm:lower():match '%.lua$' then
            seen[root_norm] = true
            out[#out + 1] = root_norm
        end
        return
    end

    -- Lua 5.3 没有标准目录遍历库；SIM 只支持 Windows，使用 dir /s。
    local win_path = root_norm:gsub('/', '\\')
    local pipe = io.popen('dir /b /s /a-d "' .. win_path .. '\\*.lua" 2>nul')
    if not pipe then return end
    for line in pipe:lines() do
        line = line:gsub('\r$', '')
        if line ~= '' then
            local path = norm(line)
            if not seen[path] and not should_skip(relative_to(absolute_root, path)) then
                seen[path] = true
                out[#out + 1] = path
            end
        end
    end
    pipe:close()
end

--- 找出需要做语法检查的 Lua 文件（去重、按路径排序）。
--- 根目录来自主脚本目录、--path 与 --map；已生成/临时目录跳过。
function M.find_lua_files(opts)
    local out, seen = {}, {}
    local roots = {}
    if type(opts.script) == 'string' and opts.script ~= '' then
        roots[#roots + 1] = U.dirname(opts.script)
    end
    for _, path in ipairs(opts.paths or {}) do
        roots[#roots + 1] = path
    end
    if type(opts.map_dir) == 'string' and opts.map_dir ~= '' then
        roots[#roots + 1] = opts.map_dir
    end

    if type(opts.script) == 'string' and opts.script ~= '' then
        local main = absolute_path(opts.script)
        if not seen[main] then
            seen[main] = true
            out[#out + 1] = main
        end
    end
    for _, root in ipairs(roots) do collect_lua_from_root(root, out, seen) end
    table.sort(out)
    return out
end

--- 对找到的所有 Lua 文件做 loadfile 语法检查（不执行）。
function M.check_lua(opts)
    local files = M.find_lua_files(opts)
    local errors = {}
    for _, file in ipairs(files) do
        local chunk, err = loadfile(file)
        if not chunk then
            errors[#errors + 1] = {
                file = file,
                message = tostring(err),
            }
        end
    end
    return files, errors
end

local function load_extension_prelude(sim_root)
    local db_path = U.joinpath(sim_root or rawget(_G, 'SIM_ROOT') or '.', 'data/api_db.lua')
    local chunk, err = loadfile(db_path)
    if not chunk then return nil, '无法加载 API 数据库 ' .. db_path .. ': ' .. tostring(err) end
    local ok, db = pcall(chunk)
    if not ok then return nil, 'API 数据库执行失败: ' .. tostring(db) end
    local Prelude = require 'sim.jass_prelude'
    local ok_build, text = pcall(Prelude.build_extensions, db)
    if not ok_build then return nil, '无法生成 JASS 扩展声明: ' .. tostring(text) end
    return text
end

--- 自动发现 war3map.j 并用 VM 做不执行的完整 JASS 检查。
function M.check_jass(opts, sim_root)
    local result = { found = false, errors = {} }
    if type(opts.war3map_j) == 'string' and opts.war3map_j ~= ''
        and not U.file_exists(opts.war3map_j) then
        result.found = true
        result.path = opts.war3map_j
        result.errors[#result.errors + 1] = {
            file = opts.war3map_j,
            message = '找不到指定的 war3map.j',
        }
        return result
    end

    local Globals = require 'sim.modules.globals'
    local path = Globals.find_source({ cfg = opts })
    if not path then return result end
    result.found = true
    result.path = path

    local text, read_error = U.readfile(path)
    if not text then
        result.errors[#result.errors + 1] = {
            file = path,
            message = '无法读取 war3map.j: ' .. tostring(read_error),
        }
        return result
    end
    local prelude, prelude_error = load_extension_prelude(sim_root)
    if not prelude then
        result.errors[#result.errors + 1] = {
            file = path,
            message = tostring(prelude_error),
        }
        return result
    end

    local JassVM = require 'sim.jass_vm'
    local vm, vm_error = JassVM.get({ simRoot = sim_root, cfg = opts })
    if not vm then
        result.errors[#result.errors + 1] = {
            file = path,
            message = tostring(vm_error),
        }
        return result
    end
    local call_ok, check_ok, data = pcall(vm.check, vm, prelude, text)
    if not call_ok then
        result.errors[#result.errors + 1] = {
            file = path,
            message = 'JASS 检查接口失败: ' .. tostring(check_ok),
        }
        return result
    end
    if check_ok then
        result.report = data
        return result
    end
    if type(data) ~= 'table' or #data == 0 then
        result.errors[#result.errors + 1] = {
            file = path,
            message = 'JASS 检查失败（未返回诊断详情）',
        }
        return result
    end
    for _, item in ipairs(data) do
        if item.file == 'war3map.j' then item.file = path end
        result.errors[#result.errors + 1] = item
    end
    return result
end

--- 执行离线检查并打印摘要；返回进程退出码（0 通过、1 有错误）。
function M.run(opts, sim_root)
    local lua_files, lua_errors = M.check_lua(opts)
    local jass = M.check_jass(opts, sim_root)
    local total = #lua_errors + #jass.errors

    if total > 0 then
        for _, item in ipairs(lua_errors) do
            io.stderr:write('[Lua 语法错误] ' .. tostring(item.message) .. '\n')
        end
        for _, item in ipairs(jass.errors) do
            if item.line then
                io.stderr:write(('[JASS 检查错误] %s:%s:%s: %s\n'):format(
                    tostring(item.file), tostring(item.line), tostring(item.column),
                    tostring(item.message)))
            else
                io.stderr:write(('[JASS 检查错误] %s: %s\n'):format(
                    tostring(item.file), tostring(item.message)))
            end
        end
        io.stderr:write(('[检查失败] %d 个错误（Lua %d 个文件；JASS %s）\n'):format(
            total, #lua_files, jass.found and jass.path or '未找到 war3map.j'))
        return 1
    end

    if not opts.quiet then
        io.write(('[语法检查通过] %s（Lua %d 个文件）\n'):format(opts.script, #lua_files))
        if jass.found then
            local report = jass.report or {}
            io.write(('[JASS 检查通过] %s（%d 个函数/声明，%d 个全局）\n'):format(
                jass.path, tonumber(report.functions) or 0, tonumber(report.globals) or 0))
        else
            io.write('[JASS 检查] 未找到 war3map.j，跳过静态检查\n')
        end
    end
    return 0
end

return M
