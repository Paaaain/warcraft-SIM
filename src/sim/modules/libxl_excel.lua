-- sim/modules/libxl_excel.lua — libxl.excel 的离线回退 + Rust XLSX DLL
--
-- 两条读取路径：
--   1) 真实 .xlsx/.xlsm：优先用 Rust 构建的 xlsx_reader.dll（本仓库
--      jass-vm/crates/xlsx-reader + xlsx-reader-lua），直接解析 OOXML，
--      支持共享字符串/富文本、样式/日期、公式缓存、合并单元格、批注、
--      超链接、数据验证、条件格式、Excel 超级表（ListObject/tableParts）、
--      自动筛选/排序、图表/图片绘图锚点、数据透视表/查询表等；
--   2) 旧快照 excel_data.lua：当未调用 xlsx 读取时保持原行为，支持热更新。
--
-- 典型用法：
--   local excel = require 'libxl.excel'
--   local wb, err = excel:read('path/to/book.xlsx') -- 或 excel:load(path)
--   local wb2 = excel:load()                        -- 旧快照（若存在）
--   若工程自身 scripts/package.path 里有真正的 libxl/excel.lua，标准 Lua
--   searcher 仍优先；本模块只在没有该文件时作为 package.searchers 回退。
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

-- ---------------------------------------------------------------------------
-- Rust xlsx_reader.dll
-- ---------------------------------------------------------------------------
local DLL_CACHE = nil
local DLL_PATH = nil
local DLL_ERRORS = nil

local function dll_candidates(ctx)
    local cfg = ctx and ctx.cfg or {}
    local root = (ctx and (ctx.simRoot or (cfg and cfg.sim_root)))
        or rawget(_G, 'SIM_ROOT') or '.'
    local out, seen = {}, {}
    local function add(path)
        if type(path) ~= 'string' or path == '' then return end
        local norm = U.normpath(path)
        if not seen[norm] then
            seen[norm] = true
            out[#out + 1] = norm
        end
    end
    add(rawget(_G, 'XLSX_READER_DLL'))
    add(cfg.xlsx_reader_dll or cfg.xlsx_dll)
    add(U.joinpath(root, 'bin', 'xlsx_reader.dll'))
    add(U.joinpath(root, 'bin', 'libxl_excel.dll'))
    add(U.joinpath('.', 'bin', 'xlsx_reader.dll'))
    return out
end

--- 加载 Rust XLSX DLL（带缓存）。返回 module、path、errors。
local function load_xlsx_dll(ctx)
    if DLL_CACHE then return DLL_CACHE, DLL_PATH end
    local errors = {}
    for _, path in ipairs(dll_candidates(ctx)) do
        if U.file_exists(path) then
            local loader, err = package.loadlib(path, 'luaopen_libxl_excel')
            if not loader then
                errors[#errors + 1] = path .. ': ' .. tostring(err)
            else
                local ok, mod = pcall(loader)
                if ok and type(mod) == 'table' and type(mod.read) == 'function' then
                    DLL_CACHE = mod
                    DLL_PATH = path
                    return DLL_CACHE, DLL_PATH, errors
                end
                errors[#errors + 1] = path .. ': ' .. tostring(mod)
            end
        end
    end
    DLL_ERRORS = errors
    return nil, nil, errors
end

local function read_xlsx_path(ctx, path)
    if type(path) ~= 'string' or path == '' then
        return nil, 'libxl.excel: 需要 xlsx 文件路径'
    end
    local mod, dll_path, errors = load_xlsx_dll(ctx)
    if not mod then
        return nil, ('libxl.excel: 找不到可用的 xlsx_reader.dll（候选 bin/xlsx_reader.dll）: %s')
            :format(table.concat(errors or {}, '; '))
    end
    local wb, err = mod.read(path)
    if wb == nil then
        return nil, ('libxl.excel: 读取 xlsx 失败 %s: %s'):format(tostring(path), tostring(err))
    end
    wb.dll_path = dll_path
    return wb
end

local function read_xlsx_data(ctx, data)
    if type(data) ~= 'string' then
        return nil, 'libxl.excel: 需要 xlsx 二进制字符串'
    end
    local mod, dll_path, errors = load_xlsx_dll(ctx)
    if not mod then
        return nil, ('libxl.excel: 找不到可用的 xlsx_reader.dll（候选 bin/xlsx_reader.dll）: %s')
            :format(table.concat(errors or {}, '; '))
    end
    local wb, err = mod.read_bytes(data)
    if wb == nil then
        return nil, ('libxl.excel: 解析 xlsx 二进制数据失败: %s'):format(tostring(err))
    end
    wb.dll_path = dll_path
    return wb
end

local function looks_like_xlsx(data)
    if type(data) ~= 'string' or #data < 4 then return false end
    local sig = data:sub(1, 4)
    return sig == 'PK\003\004' or sig == 'PK\005\006' or sig == 'PK\007\008'
end

function M.new(ctx)
    local module = {
        snapshot_path = nil,
        data = {},
        engine = nil,
        source_path = nil,
    }

    --- read(path_or_bytes): 解析 xlsx 路径，或直接解析 xlsx 二进制数据。
    function module:read(path)
        if looks_like_xlsx(path) then return self:read_bytes(path) end
        local wb, err = read_xlsx_path(ctx, path)
        if wb then
            self.engine = 'rust-xlsx'
            self.source_path = path
        end
        return wb, err
    end

    --- read_bytes(data): 直接解析内存中的 .xlsx/.xlsm 二进制数据，不需要文件路径。
    function module:read_bytes(data)
        local wb, err = read_xlsx_data(ctx, data)
        if wb then
            self.engine = 'rust-xlsx'
            self.source_path = nil
        end
        return wb, err
    end

    --- read_json(path_or_bytes): 返回 UTF-8 JSON 字符串（调试/外部消费）。
    function module:read_json(path)
        if looks_like_xlsx(path) then return self:read_json_bytes(path) end
        local mod = load_xlsx_dll(ctx)
        if not mod then return nil, 'libxl.excel: 找不到 xlsx_reader.dll' end
        local json, err = mod.read_json(path)
        if json == nil then
            return nil, ('libxl.excel: 读取 xlsx 失败 %s: %s'):format(tostring(path), tostring(err))
        end
        return json
    end

    --- read_json_bytes(data): 二进制 xlsx 数据 -> UTF-8 JSON 字符串。
    function module:read_json_bytes(data)
        local mod = load_xlsx_dll(ctx)
        if not mod then return nil, 'libxl.excel: 找不到 xlsx_reader.dll' end
        if type(data) ~= 'string' then
            return nil, 'libxl.excel: 需要 xlsx 二进制字符串'
        end
        local json, err = mod.read_json_bytes(data)
        if json == nil then
            return nil, ('libxl.excel: 解析 xlsx 二进制数据失败: %s'):format(tostring(err))
        end
        return json
    end

    --- has_rust_reader(): 返回 DLL 是否可用及其路径。
    function module:has_rust_reader()
        local mod, path = load_xlsx_dll(ctx)
        return mod ~= nil, path
    end

    --- load([path]):
    ---   带路径 -> 通过 Rust DLL 直接读取 xlsx（等价 read）；
    ---   无参数 -> 旧行为：读取 excel_data.lua 快照并支持热更新。
    function module:load(target)
        if type(target) == 'string' and target ~= '' then
            local wb, err = self:read(target)
            if wb then self.data = wb end
            return wb, err
        end
        local data, path = read_snapshot(ctx)
        self.data = data
        self.snapshot_path = path
        self.engine = path and 'snapshot' or nil
        return data
    end

    -- 兼容常见别名（不同工程对 libxl.excel 的封装习惯不同）。
    module.load_xlsx = module.load
    module.read_xlsx = module.read
    module.xlsx = module.read
    module.load_bytes = module.read_bytes
    module.read_xlsx_bytes = module.read_bytes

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
