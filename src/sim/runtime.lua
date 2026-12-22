-- sim/runtime.lua — 一次模拟运行的生命周期
--
--   Runtime.new(cfg) -> boot() -> load_script() -> [warmup] -> advance(time) -> report
--
-- 运行结束后可通过 dispose() 还原全局环境（测试里连续跑多个用例时需要）。
local U = require 'sim.util'

local Runtime = {}
Runtime.__index = Runtime

local DEFAULT_CFG = {
    time            = 0,
    warmup          = 0,
    sample          = 0,
    leak            = true,
    strict          = true,
    trace           = true,
    verbose         = false,
    quiet           = false,
    show_print      = false,
    warn_stubs      = false,
    call            = nil,
    seed            = nil,
    data_dir        = '',
    fixtures        = '',
    data_paths      = {},
    slk_dir         = '',
    lni_data_dir    = '',
    map_dir         = '',
    war3map_j       = '',
    path            = '',
    paths           = {},
    players         = 4,
    map_name        = 'SimMap',
    war_version     = '1.27a',
    map_version     = '',
    build_date      = '',
    local_mode      = true,
    local_mode_set  = false,
    log_path        = '',
    max_errors      = 20,
    event_limit     = 500000,
    cpu_limit       = 30,
    day_length      = 480,
    report_limit    = 30,
    stubs           = 0,
    ignore          = {},
    json            = nil,
    md              = nil,
    compat          = nil,
    count_synthetic = false,
}

function Runtime.new(cfg)
    cfg = cfg or {}
    for k, v in pairs(DEFAULT_CFG) do
        if cfg[k] == nil then cfg[k] = v end
    end
    local self = setmetatable({
        cfg = cfg,
        simRoot = cfg.sim_root or rawget(_G, 'SIM_ROOT') or '.',
        ctx = nil,
        api = nil,
        db = nil,
        script_path = nil,
        script_ok = false,
        load_error = nil,
        started_clock = os.clock(),
        init_snapshot = nil,
        baseline = nil,
        final = nil,
        report = nil,
    }, Runtime)
    return self
end

function Runtime:now()
    return self.ctx and self.ctx.sched.now or 0
end

--- 推进虚拟时间（测试/脚本内常用）
function Runtime:advance(seconds)
    local ctx = self:boot()
    return ctx.sched:advance(seconds or 0)
end

function Runtime:errors()
    return self.ctx and self.ctx.errors.list or {}
end

--- 加载 API 数据库
function Runtime:load_db()
    if self.db then return self.db end
    local path = U.joinpath(self.simRoot, 'data/api_db.lua')
    local chunk, err = loadfile(path)
    if not chunk then
        error('无法加载 API 数据库 ' .. path .. ': ' .. tostring(err), 0)
    end
    local ok, db = pcall(chunk)
    if not ok then
        error('API 数据库执行失败: ' .. tostring(db), 0)
    end
    self.db = db
    return db
end

--- 启动虚拟环境（不加载地图脚本）
function Runtime:boot()
    if self.ctx then return self.ctx end
    local Ctx = require 'sim.context'
    local API = require 'sim.api'
    local Globals = require 'sim.globals'

    self:load_db()
    local ctx = Ctx.new(self.cfg)
    ctx.db = self.db
    ctx.simRoot = self.simRoot
    self.ctx = ctx

    local api = API.new(ctx, self.db)
    self.api = api
    ctx.api = api

    -- 先注册 native 实现，再安装全局环境（模块实例会引用 api）
    require 'sim.natives'.install(ctx, api)

    Globals.install(ctx, api)

    -- sim 助手模块（测试脚本可以 local sim = require 'sim'；同时暴露全局 sim 方便本地调试）
    local helper = self:make_helper()
    package.loaded['sim'] = helper
    package.preload['sim'] = function() return helper end
    rawset(_G, 'sim', helper)
    if ctx.created_globals then ctx.created_globals[#ctx.created_globals + 1] = 'sim' end
    ctx.helper = helper

    ctx:init_players(self.cfg.players)
    -- jass.globals 的初始化调用（CreateUnit/SetUnitState 等）依赖已就绪的玩家与战斗数据。
    if ctx.globals_finalize then ctx.globals_finalize() end

    -- 记录“脚本加载前”的句柄，用于区分初始化阶段泄漏
    self.init_snapshot = ctx.leak:snapshot()
    -- 记录 boot 之后的 package.loaded，dispose 时清掉脚本加载的模块
    self.loaded_before = {}
    for name in pairs(package.loaded) do self.loaded_before[name] = true end

    if self.cfg.data_dir ~= '' then
        U.mkdir(self.cfg.data_dir)
    end
    return ctx
end

--- sim 助手：给测试脚本提供时间推进 / 泄漏检查等接口
function Runtime:make_helper()
    local ctx = self.ctx
    local helper = { ctx = ctx }
    helper.cfg = self.cfg
    -- SLK 数据驱动的战斗模拟（依赖 make_slk 已经挂好的 ctx.slk / ctx.unit_types）
    local Combat = require 'sim.combat'
    local combat = Combat.new(ctx)
    ctx.combat = combat
    -- 对外暴露的 sim.combat 同时支持 sim.combat.duel(a,b) 与 sim.combat:duel(a,b)
    local combat_api = {}
    setmetatable(combat_api, { __index = function(_, k) return combat[k] end })
    for _, name in ipairs({
        'stats', 'roll_damage', 'attack', 'duel', 'armor_multiplier',
        'damage_multiplier', 'stop_all', 'active_battles',
    }) do
        combat_api[name] = function(...)
            if select(1, ...) == combat_api then
                return combat[name](combat, select(2, ...))
            end
            return combat[name](combat, ...)
        end
    end
    helper.combat = combat_api
    helper.message = ctx.message_state
    helper.console = ctx.console_state

    function helper.tick(seconds)
        ctx.sched:advance(seconds or 0)
        return ctx.sched.now
    end

    helper.advance = helper.tick
    helper.run = helper.tick

    function helper.now() return ctx.sched.now end

    function helper.time() return ctx.sched.now end

    function helper.leakcheck(fn, opts)
        return ctx.leak:watch(fn, opts)
    end

    function helper.assert_no_leak(report, opts)
        return ctx.leak:assert_no_leak(report, opts)
    end

    function helper.snapshot() return ctx.leak:snapshot() end

    function helper.diff(before, after)
        local snap = ctx.leak:snapshot()
        local b = before or snap
        local a = after or snap
        local out = {}
        local types = {}
        for t in pairs(b.types) do types[t] = true end
        for t in pairs(a.types) do types[t] = true end
        for t in pairs(types) do
            local bc, ac = b.types[t] or 0, a.types[t] or 0
            if bc ~= ac then out[t] = { before = bc, after = ac, delta = ac - bc } end
        end
        return out
    end

    function helper.player(index) return ctx:player(index) end

    function helper.messages() return ctx.messages end

    function helper.logs() return ctx.logs end

    function helper.output() return ctx.output end

    function helper.errors() return ctx.errors.list end

    function helper.stubs(sortByCount, limit)
        return ctx.api:stub_list(limit or 30, sortByCount)
    end

    function helper.synthetic(sortByCalls, limit)
        return ctx.api:synthetic_list(limit or 30, sortByCalls)
    end

    --- 覆盖某个返回类型的“自动占位对象”工厂（如自定义 unit 的默认属性）
    function helper.register_object_type(type_name, factory_fn)
        local ObjectTypes = require 'sim.object_types'
        ObjectTypes.register(type_name, factory_fn)
    end

    function helper.register(module, name, fn)
        ctx.api:impl(module, name, fn)
    end

    function helper.register_unit_type(type_id, meta)
        return ctx:register_unit_type(type_id, meta)
    end

    function helper.fire_event(family, event_id, data)
        return ctx:fire_event(family, event_id, data)
    end

    function helper.current_event() return ctx.current_event end

    function helper.now_str() return U.fmt_time(ctx.sched.now) end

    function helper.fail(msg) error(msg, 2) end

    return helper
end

--- 把脚本目录加入 package.path
function Runtime:add_script_path(script_path)
    local dir = U.dirname(script_path)
    self.cfg.path = dir
    rawset(_G, 'PATH', dir)
    local parts = {
        U.joinpath(dir, '?.lua'),
        U.joinpath(dir, '?/init.lua'),
        U.joinpath(dir, 'core/?.lua'),
        U.joinpath(dir, 'core/?/init.lua'),
        U.joinpath(dir, '../?.lua'),
    }
    for _, extra in ipairs(self.cfg.paths or {}) do
        parts[#parts + 1] = U.joinpath(extra, '?.lua')
        parts[#parts + 1] = U.joinpath(extra, '?/init.lua')
    end
    parts[#parts + 1] = package.path
    package.path = table.concat(parts, ';')
end

--- 加载被测脚本（只执行顶层代码）
function Runtime:load_script(script_path)
    local ctx = self:boot()
    script_path = script_path or self.cfg.script
    if not script_path or script_path == '' then
        error('未指定要运行的地图脚本', 0)
    end
    self.script_path = script_path
    self:add_script_path(script_path)

    local chunk, err = loadfile(script_path)
    if not chunk then
        local f = io.open(script_path, 'rb')
        if f then
            local src = f:read 'a'
            f:close()
            chunk, err = load(src, '@' .. script_path:gsub('\\', '/'), 't')
        end
    end
    if not chunk then
        self.load_error = tostring(err)
        ctx.errors:capture('load', err, { origin = '加载 ' .. script_path })
        return false
    end

    ctx.errors.script_path = script_path
    local ok, run_err = xpcall(chunk, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    if not ok then
        self.load_error = tostring(run_err)
        ctx.errors:capture('load', run_err, { origin = '运行 ' .. script_path .. ' 顶层代码' })
        return false
    end
    self.script_ok = true
    self.after_load = ctx.leak:snapshot()
    if self.cfg.verbose then
        ctx:emit(string.format('脚本加载完成: %s (%.1f ms)', script_path, (os.clock() - self.started_clock) * 1000))
    end
    return true
end

--- 调用脚本里的全局函数（--call）
function Runtime:call(name)
    local ctx = self.ctx
    local fn = rawget(_G, name)
    if type(fn) ~= 'function' then
        ctx.errors:capture('custom', string.format('--call %s: 全局函数不存在', name), { origin = 'main' })
        return false
    end
    local ok, err = xpcall(fn, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    if not ok then
        ctx.errors:capture('runtime', err, { origin = string.format('%s() 调用', name) })
        return false
    end
    return true
end

--- 完整运行：加载 -> main -> warmup -> 推进时间 -> 生成报告
---@return integer exit_code
function Runtime:run(script_path)
    local ctx = self:boot()
    local cfg = self.cfg

    local load_ok = self:load_script(script_path)
    if load_ok and cfg.call then
        self:call(cfg.call)
    end
    if load_ok and cfg.warmup > 0 then
        ctx.sched:advance(cfg.warmup)
    end
    if load_ok then
        -- 建立泄漏基线（加载阶段产生的常驻对象不算泄漏）
        self.baseline = ctx.leak:snapshot()
        if cfg.sample and cfg.sample > 0 then
            ctx.leak:start_sampling(cfg.sample)
        end
        ctx.sched:advance(cfg.time or 0)
        collectgarbage 'collect'
        collectgarbage 'collect'
        self.final = ctx.leak:snapshot()
    else
        self.baseline = self.init_snapshot or ctx.leak:snapshot()
        self.final = ctx.leak:snapshot()
    end

    local Leak = require 'sim.leak'
    self.report = ctx.leak:build(self.baseline, self.final, {
        ignore = cfg.ignore,
    })
    return self:finish(load_ok)
end

--- 生成并输出报告，返回退出码
function Runtime:finish(load_ok)
    local Report = require 'sim.report'
    local code = Report.output(self, load_ok)
    return code
end

function Runtime:dispose()
    local Globals = require 'sim.globals'
    -- 清掉脚本通过 require 加载的模块，避免下一个 Runtime 复用旧状态
    for name in pairs(package.loaded) do
        if not (self.loaded_before and self.loaded_before[name]) then
            package.loaded[name] = nil
        end
    end
    if self.ctx then
        Globals.uninstall(self.ctx)
    end
    self.ctx = nil
    self.api = nil
end

--- 在已 boot 的环境里直接执行一段 Lua 源码（测试用）
---@return boolean ok
---@return any result
function Runtime:run_source(source, chunkname)
    local ctx = self:boot()
    local chunk, err = load(source, chunkname or '=(sim source)', 't')
    if not chunk then
        ctx.errors:capture('load', err, { origin = chunkname or 'run_source' })
        return false, err
    end
    local ok, result = xpcall(chunk, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    if not ok then
        ctx.errors:capture('load', result, { origin = chunkname or 'run_source' })
        return false, result
    end
    return true, result
end

return Runtime
