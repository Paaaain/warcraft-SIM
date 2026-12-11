-- sim/src/sim/init.lua — 启动 / 运行被测脚本 / 报告
local U = require 'sim.util'

local Sim = {}

-- sim 源码根目录（sim/src），由 run.lua 或测试用例设置
function Sim.bootstrap(simRoot)
    package.path = table.concat({
        simRoot .. '/src/?.lua',
        simRoot .. '/src/?/init.lua',
        simRoot .. '/gen/?.lua',
        package.path,
    }, ';')
end

-- 让 require 支持 UTF-8 路径：默认 Lua searcher 用 fopen，打不开中文文件名
function Sim.installSearcher()
    if package.__sim_unicode_searcher then return end
    package.__sim_unicode_searcher = true
    local function searcher(name)
        local tried = {}
        local searchName = name:gsub('%.', '/')
        for template in package.path:gmatch '[^;]+' do
            local filename = template:gsub('%?', function() return searchName end)
            local chunk, err = U.loadfile(filename)
            if chunk then return chunk, filename end
            if err and not tostring(err):match 'No such file' then
                tried[#tried + 1] = '\n\t' .. tostring(err)
            end
        end
        return table.concat(tried)
    end
    table.insert(package.searchers, 2, searcher)
end

-- 启动一个虚拟环境
-- opts: { path=脚本目录, data_dir=, log_path=, map_name=, verbose=, seed=, ignore_types=, trace= }
function Sim.boot(opts)
    opts = opts or {}
    local simRoot = opts.sim_root or (package.path:match '([^;]+)/src/%?%.lua' or 'sim')
    opts.sim_root = simRoot
    Sim.bootstrap(simRoot)
    Sim.installSearcher()

    if opts.seed then math.randomseed(opts.seed) else math.randomseed(os.time()) end

    local Ctx = require 'sim.context'
    local ctx = Ctx.new(opts)
    ctx.simRoot = simRoot

    -- 每次 boot 都是独立的虚拟环境：清掉上一个环境的模块缓存，让 package.preload 重新生效
    for name in pairs(ctx.api) do
        package.loaded[name] = nil
    end

    -- 测试助手模块（地图脚本里可以 local sim = require 'sim'）
    local helper = Sim.helper(ctx)
    package.loaded['sim'] = helper
    package.preload['sim'] = function() return helper end
    ctx.helper = helper

    return ctx, helper
end

-- 加载被测脚本
function Sim.load(ctx, scriptPath)
    local path = scriptPath
    if not U.file_exists(path) then
        error('脚本不存在: ' .. tostring(scriptPath), 0)
    end
    ctx.scriptPath = path
    local dir = U.dirname(path)
    if dir ~= '' and dir ~= '.' then
        ctx.cfg.path = ctx.cfg.path ~= '' and ctx.cfg.path or dir
        -- 地图脚本常见的两种模块根：脚本目录本身，以及脚本目录下的 core/；
        -- 少数脚本用 `scripts.xxx` 前缀，因此也把上一级目录加入搜索路径。
        package.path = table.concat({
            dir .. '/?.lua',
            dir .. '/?/init.lua',
            dir .. '/core/?.lua',
            dir .. '/core/?/init.lua',
            dir .. '/../?.lua',
            package.path,
        }, ';')
    end
    local chunk, err = U.loadfile(path)
    if not chunk then
        error(('脚本加载失败 %s\n%s'):format(path, tostring(err)), 0)
    end
    local ok, result = pcall(chunk)
    if not ok then
        error(('脚本运行失败 %s\n%s'):format(path, tostring(result)), 0)
    end
    return result
end

function Sim.callMain(ctx, name)
    name = name or 'main'
    local fn = rawget(_G, name)
    if type(fn) ~= 'function' then return false, '未定义 ' .. tostring(name) end
    local ok, err = pcall(fn)
    if not ok then
        error(('%s() 执行失败: %s'):format(name, tostring(err)), 0)
    end
    return true
end

function Sim.run(ctx, seconds)
    ctx.sched:advance(seconds or 0)
end

-- 泄漏报告（相对于基线）
function Sim.report(ctx, opts)
    opts = opts or {}
    local baseline = opts.baseline or ctx.baselineSnapshot or ctx.handle:snapshot()
    local rep = ctx.leak:build(baseline, ctx.handle:snapshot(), opts)
    return rep
end

function Sim.helper(ctx)
    local h = {}
    h.ctx = ctx

    function h.tick(seconds)
        ctx.sched:advance(seconds or 0)
        return ctx.sched.now
    end

    h.run = h.tick

    function h.now() return ctx.sched.now end

    -- 泄漏检查：在 fn 执行（以及可选的时间推进）前后对比句柄
    function h.leakcheck(fn, opts)
        if type(fn) == 'number' then
            local seconds = fn
            fn = opts
            opts = nil
            local rep = ctx.leak:watch(function()
                fn()
                ctx.sched:advance(seconds)
            end, opts)
            return rep
        end
        return ctx.leak:watch(fn, opts)
    end

    function h.assert_no_leak(rep, opts)
        return ctx.leak.assertNoLeak(rep, opts)
    end

    function h.snapshot() return ctx.handle:snapshot() end

    function h.diff(before, after)
        return ctx.handle:diff(before or ctx.handle:snapshot(), after or ctx.handle:snapshot())
    end

    function h.player(index) return ctx:player(index) end

    function h.unit(typeId, playerIndex, x, y, face)
        return ctx:newUnit(typeId, ctx.players[playerIndex or 0].handle, x, y, face)
    end

    -- 教仿真器认识一种单位类型（英雄/血量/魔法等），影响 IsUnitType / selector.hero
    function h.register_unit_type(typeId, meta)
        return ctx:registerUnitType(typeId, meta)
    end

    function h.group() return ctx:common 'CreateGroup' () end

    function h.messages()
        local out = {}
        for _, m in ipairs(ctx.messages) do out[#out + 1] = m end
        return out
    end

    function h.last_message()
        return ctx.messages[#ctx.messages]
    end

    function h.chat(playerIndex, text)
        ctx:sendChat(playerIndex or 0, text, text)
    end

    function h.click_dialog(dialog, index)
        return ctx:clickDialogButton(dialog, index)
    end

    function h.const(name)
        local C = ctx.consts['jass.common']
        return C[name]
    end

    -- 未被实现（走了通用层）的调用统计
    function h.stubs(sortByCount)
        local list = {}
        for key, rec in pairs(ctx.stub.calls) do
            list[#list + 1] = { name = key, count = rec.count }
        end
        if sortByCount then
            table.sort(list, function(a, b)
                if a.count ~= b.count then return a.count > b.count end
                return a.name < b.name
            end)
        else
            table.sort(list, function(a, b) return a.name < b.name end)
        end
        return list
    end

    function h.errors() return ctx.errors end

    h.input = ctx.input

    return h
end

return Sim
