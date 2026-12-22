-- sim/modules/libxl_excel.lua — libxl.excel 的离线回退
--
-- 地图构建产物通常把 Excel 表格编译成 `libxl.excel` + `libxl.<hash>` 模块；源码工程里
-- 这些文件由打包工具生成，直接跑 SIM 时可能不存在。外部 release-sim 兼容脚本常把它
-- 预加载成 `{ load = function() return {} end }`。这里提供一个内置回退：
--   * 若工程 scripts/package.path 中自带真正的 libxl.excel，标准 Lua 文件 searcher
--     会先命中，不会走到本回退；
--   * 否则在 --data 等目录里寻找已经导出的 `excel_data.lua` 快照并让 load() 返回它；
--   * 没有快照时返回空表，且 load() 每次都重新读取，方便热更新。
local U = require 'sim.util'

local M = {}

local function load_lua_file(path)
    local chunk, err = loadfile(path)
    if chunk then return chunk end
    local f = io.open(path, 'rb')
    if not f then return nil, err end
    local src = f:read 'a'
    f:close()
    return load(src, '@' .. path:gsub('\\', '/'), 't')
end

--- @return table|nil path 找到的 excel_data.lua
local function find_snapshot(ctx)
    local cfg = ctx and ctx.cfg or {}
    local candidates, seen = {}, {}
    local function add(path)
        if type(path) ~= 'string' or path == '' then return end
        local norm = U.normpath(path)
        if not seen[norm] then
            seen[norm] = true
            candidates[#candidates + 1] = norm
        end
    end
    local function add_dir(dir)
        if type(dir) ~= 'string' or dir == '' then return end
        add(U.joinpath(dir, 'excel_data.lua'))
        add(U.joinpath(dir, 'sim-data/excel_data.lua'))
        add(U.joinpath(dir, 'build/sim-tmp/sim-data/excel_data.lua'))
    end

    add(cfg.excel_data or cfg.excel_data_file)
    add_dir(cfg.data_dir)
    add_dir(cfg.fixtures)
    for _, path in ipairs(cfg.data_paths or {}) do
        add(path)
        add_dir(path)
    end
    add_dir(cfg.path)
    add_dir(cfg.map_dir)
    if type(cfg.map_dir) == 'string' and cfg.map_dir ~= '' then
        local parent = U.dirname(cfg.map_dir)
        if parent ~= '.' then
            add_dir(parent)
            local grandparent = U.dirname(parent)
            if grandparent ~= '.' then add_dir(grandparent) end
        end
    end
    add_dir('.')
    for _, path in ipairs(candidates) do
        if U.file_exists(path) then return path end
    end
    return nil
end

local function read_snapshot(ctx)
    local path = find_snapshot(ctx)
    if not path then return {}, nil end
    local chunk, err = load_lua_file(path)
    if not chunk then
        ctx:log('warn', ('[libxl.excel] 读取快照失败 %s: %s'):format(path, tostring(err)))
        return {}, path
    end
    local ok, data = pcall(chunk)
    if not ok or type(data) ~= 'table' then
        ctx:log('warn', ('[libxl.excel] 快照不是 table %s: %s'):format(path, tostring(data)))
        return {}, path
    end
    return data, path
end

function M.new(ctx)
    local module = {
        snapshot_path = nil,
        data = {},
    }
    function module:load()
        local data, path = read_snapshot(ctx)
        self.data = data
        self.snapshot_path = path
        return data
    end
    module:load()
    return module
end

--- package.searchers 的回退：只在没有真实 libxl/excel.lua 文件时命中。
function M.make_searcher()
    return function(name)
        if name ~= 'libxl.excel' then return nil end
        return function()
            local sim = rawget(_G, 'sim')
            local ctx = sim and sim.ctx
            if not ctx then ctx = { cfg = {}, log = function() end } end
            return M.new(ctx)
        end
    end
end

return M
