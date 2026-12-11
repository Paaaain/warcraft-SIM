-- sim/run.lua — 命令行入口
--
--   lua54.exe sim\run.lua <脚本.lua> [选项]
--
-- 选项：
--   --time N        运行多少虚拟秒（默认 0）
--   --warmup N      建立泄漏基线前先运行 N 秒
--   --leak          输出句柄检查报告（默认开启）
--   --no-leak       不输出报告
--   --no-strict     有泄漏时也返回 0
--   --json FILE     导出 JSON 报告
--   --md FILE       导出 Markdown 报告
--   --ignore a,b    忽略这些句柄类型
--   --stubs [N]     输出调用到通用层的函数（默认前 30）
--   --call NAME     运行结束后调用全局函数（如 main）
--   --seed N        随机种子
--   --data DIR      数据目录（storm/日志）
--   --verbose       打印输出与日志
local function dirname(p) return (tostring(p):gsub('[\\/][^\\/]*$', '')) end

local script = (arg and arg[0] or 'run.lua'):gsub('\\', '/')
local simRoot = dirname(script)

package.path = table.concat({
    simRoot .. '/src/?.lua',
    simRoot .. '/src/?/init.lua',
    simRoot .. '/gen/?.lua',
    simRoot .. '/stubs/?.lua',
    package.path,
}, ';')

local Sim = require 'sim.init'

local opts = {
    time        = 0,
    warmup      = 0,
    sample      = 0,
    leak        = true,
    strict      = true,
    stubs       = 0,
    trace       = true,
    verbose     = false,
    call        = nil,
    seed        = nil,
    ignore      = {},
    json        = nil,
    md          = nil,
    data_dir    = simRoot .. '/.data',
    fixtures    = '',
    players     = 4,
    jass_root   = '',
    jass_strict = true,
    log_path    = '',
    map_name    = 'SimMap',
    paths       = {},
}

local scripts = {}

local i = 1
while i <= #arg do
    local a = arg[i]
    local function nextArg()
        i = i + 1
        return arg[i]
    end
    if a == '--time' then
        opts.time = tonumber(nextArg()) or 0
    elseif a == '--path' then
        opts.paths[#opts.paths + 1] = nextArg()
    elseif a == '--warmup' then
        opts.warmup = tonumber(nextArg()) or 0
    elseif a == '--leak' then
        opts.leak = true
    elseif a == '--no-leak' then
        opts.leak = false
    elseif a == '--no-strict' then
        opts.strict = false
    elseif a == '--strict' then
        opts.strict = true
    elseif a == '--json' then
        opts.json = nextArg()
    elseif a == '--md' then
        opts.md = nextArg()
    elseif a == '--stubs' then
        local n = tonumber(arg[i + 1])
        opts.stubs = n and n or 30
        if n then i = i + 1 end
    elseif a == '--sample' then
        opts.sample = tonumber(nextArg()) or 0
    elseif a == '--call' then
        opts.call = nextArg()
    elseif a == '--seed' then
        opts.seed = tonumber(nextArg())
    elseif a == '--data' then
        opts.data_dir = nextArg()
    elseif a == '--fixtures' then
        opts.fixtures = nextArg()
    elseif a == '--players' then
        opts.players = tonumber(nextArg())
    elseif a == '--jass-root' then
        opts.jass_root = nextArg()
    elseif a == '--jass-strict' then
        opts.jass_strict = true
    elseif a == '--no-jass-strict' then
        opts.jass_strict = false
    elseif a == '--log-dir' then
        opts.log_path = nextArg()
    elseif a == '--verbose' then
        opts.verbose = true
    elseif a == '--ignore' then
        for t in (nextArg() or ''):gmatch '[^,]+' do opts.ignore[#opts.ignore + 1] = t end
    elseif a == '--no-trace' then
        opts.trace = false
    elseif a == '--help' or a == '-h' then
        io.write [[
用法: lua54 sim\run.lua <脚本.lua> [选项]

  --time N      运行 N 虚拟秒
  --sample N    每 N 秒采样一次瞬时句柄数（观察增长趋势）
  --warmup N    基线前先运行 N 秒
  --json FILE   导出 JSON 报告
  --md FILE     导出 Markdown 报告
  --stubs [N]   列出走了通用层的函数
  --call NAME   运行结束后调用全局函数
  --path DIR    追加模块搜索目录（可重复）
  --fixtures DIR  storm.load 的只读回退目录
  --players N   在线玩家数量（默认 4）
  --jass-root DIR  .j 文件根目录（默认 Jass/）
  --jass-strict  只使用 .j 声明（默认）
  --no-jass-strict  叠加 .meta 生成数据作为补充
]]
        os.exit(0)
    else
        scripts[#scripts + 1] = a
    end
    i = i + 1
end

if #scripts == 0 then
    io.stderr:write '缺少被测脚本路径（--help 查看用法）\n'
    os.exit(2)
end

local ok, ctxOrErr = pcall(function()
    local ctx = Sim.boot {
        sim_root       = simRoot,
        data_dir       = opts.data_dir,
        log_path       = opts.log_path,
        map_name       = opts.map_name,
        verbose        = opts.verbose,
        seed           = opts.seed,
        trace          = opts.trace,
        ignore_types   = opts.ignore,
        fixtures_dir   = opts.fixtures,
        online_players = opts.players,
        jass_root      = opts.jass_root,
        jass_strict    = opts.jass_strict,
    }
    for _, dir in ipairs(opts.paths) do
        local d = dir:gsub('\\', '/')
        package.path = d .. '/?.lua;' .. d .. '/?/init.lua;' .. package.path
    end
    return ctx
end)

if not ok then
    io.stderr:write('虚拟环境初始化失败:\n' .. tostring(ctxOrErr) .. '\n')
    os.exit(2)
end

local ctx = ctxOrErr
local errors = 0

-- 基线：默认在脚本加载之前（用于发现脚本自身的句柄泄漏）
local baseline = ctx.handle:snapshot()
local memStart = collectgarbage 'count'

for _, path in ipairs(scripts) do
    local loaded, err = pcall(Sim.load, ctx, path)
    if not loaded then
        io.stderr:write('加载失败:\n' .. tostring(err) .. '\n')
        errors = errors + 1
    end
end

if opts.call then
    local called, err = pcall(Sim.callMain, ctx, opts.call)
    if not called then
        io.stderr:write('调用失败: ' .. tostring(err) .. '\n')
        errors = errors + 1
    end
end

-- --warmup：先跑一段时间，再把“稳定后”的状态作为基线（忽略初始化噪音）
if opts.warmup > 0 then
    local okRun = pcall(Sim.run, ctx, opts.warmup)
    if not okRun then errors = errors + 1 end
    baseline = ctx.handle:snapshot()
end

ctx.baselineSnapshot = baseline

-- 运行主体（可选按间隔采样，观察句柄数是否持续增长）
local samples = nil
if opts.time > 0 then
    if opts.sample and opts.sample > 0 then
        samples = {}
        local H = ctx.handle
        local elapsed = 0.0
        while elapsed < opts.time - 1e-9 do
            local step = math.min(opts.sample, opts.time - elapsed)
            local okRun, err = pcall(Sim.run, ctx, step)
            if not okRun then
                io.stderr:write('运行出错: ' .. tostring(err) .. '\n')
                errors = errors + 1
                break
            end
            elapsed = elapsed + step
            local snap = H:snapshot()
            local transient = 0
            local detail = {}
            for typ, n in pairs(snap.counts) do
                if H:isTransient(typ) then
                    transient = transient + n
                    detail[#detail + 1] = { type = typ, count = n }
                end
            end
            table.sort(detail, function(a, b) return a.type < b.type end)
            samples[#samples + 1] = { at = snap.at, transient = transient, detail = detail }
        end
    else
        local okRun, err = pcall(Sim.run, ctx, opts.time)
        if not okRun then
            io.stderr:write('运行出错: ' .. tostring(err) .. '\n')
            errors = errors + 1
        end
    end
end

if samples and #samples > 0 then
    io.write '\n===== 句柄采样（瞬时句柄总数）=====\n'
    for _, s in ipairs(samples) do
        local parts = {}
        for _, d in ipairs(s.detail) do parts[#parts + 1] = ('%s=%d'):format(d.type, d.count) end
        io.write(('  t=%6.2fs  total=%d  %s\n'):format(s.at, s.transient, table.concat(parts, ' ')))
    end
    if #samples >= 2 then
        local first, last = samples[1].transient, samples[#samples].transient
        io.write(('  趋势: %+d（%d -> %d）%s\n'):format(
            last - first, first, last,
            (last - first) > 0 and '  <- 持续增长，疑似泄漏' or ''))
    end
end

-- 运行期错误
if #ctx.errors > 0 then
    io.stderr:write(('\n运行期错误 %d 条（前 10 条）:\n'):format(#ctx.errors))
    for idx = 1, math.min(#ctx.errors, 10) do
        io.stderr:write(('  %s\n'):format(ctx.errors[idx].message))
    end
end

local rep
if opts.leak then
    collectgarbage 'collect'
    local memEnd = collectgarbage 'count'
    rep = Sim.report(ctx)
    rep.mem = { before_kb = memStart, after_kb = memEnd, delta_kb = memEnd - memStart }
    ctx.leak:print(rep)
end

if opts.stubs > 0 then
    local helper = ctx.helper
    local list = helper.stubs(true)
    if #list == 0 then
        io.write '没有调用到通用层。\n'
    else
        io.write(('\n以下 %d 个函数走了通用层（按调用次数排序，前 %d）:\n'):format(#list, math.min(#list, opts.stubs)))
        for idx = 1, math.min(#list, opts.stubs) do
            io.write(('  %-46s %d\n'):format(list[idx].name, list[idx].count))
        end
        io.write '（如需真实行为，在 sim/src/sim/natives_*.lua 里补实现）\n'
    end
end

if opts.json and rep then
    local f = assert(io.open(opts.json, 'wb'))
    f:write(require 'sim.leak'.toJSON(rep))
    f:close()
    io.write(('JSON 报告: %s\n'):format(opts.json))
end

if opts.md and rep then
    local f = assert(io.open(opts.md, 'wb'))
    f:write(require 'sim.leak'.toMarkdown(rep))
    f:close()
    io.write(('Markdown 报告: %s\n'):format(opts.md))
end

local leaked = rep and (rep.summary.leakCount > 0)
if opts.strict and (leaked or errors > 0) then
    os.exit(1)
end
os.exit(0)
