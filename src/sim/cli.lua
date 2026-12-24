-- sim/cli.lua — 命令行参数解析
local CLI = {}

CLI.VERSION = '0.1.0'

CLI.USAGE = [[
魔兽虚拟 Sim — 魔兽争霸 III 地图 Lua 本地虚拟机

用法:
  run.cmd <脚本.lua> [选项] [-- 脚本参数...]

运行控制:
  --time N          加载后推进 N 虚拟秒（默认 0，只跑初始化）
  --warmup N        先推进 N 秒再建立泄漏基线（忽略初始化噪音）
  --sample N        每 N 虚拟秒采样一次瞬时句柄数，观察是否持续增长
  --call NAME       运行结束后调用全局函数 NAME（例如 main）
  --check           离线完整检查：Lua 语法 + 字面量 require 目标（主脚本/项目/--path/--map）+ JASS 语法/类型/名称检查，不执行脚本

泄漏检查:
  --leak / --no-leak      开关句柄检查（默认开）
  --strict / --no-strict  有泄漏时是否返回退出码 1（默认开）
  --ignore a,b,c          忽略这些句柄类型（如 unit,item）
  --count-synthetic       把“未实现 native 自动生成的占位对象”也计入泄漏退出码
  --no-trace              不记录句柄创建位置（更快，但报告没有位置）

错误诊断:
  --max-errors N    最多记录 N 种错误（默认 20）
  --report-limit N  报告里每类明细最多显示 N 条（默认 30）
  --stubs [N]       列出未实现的 native（默认前 30 个）
  --warn-stubs      首次调用未实现 native 时立即警告
  --cpu-limit N     单次推进最多消耗 N 秒 CPU（默认 30，死循环保护）
  --event-limit N   单次推进最多处理 N 个事件（默认 500000）
  --verbose         打印 print / 日志 / DisplayTextToPlayer 输出
  --quiet           只输出退出码，不打印报告

环境:
  --path DIR        追加模块搜索目录（可重复）
  --data DIR        数据目录（storm 读取/保存、日志），默认空
  --fixtures DIR    只读数据目录（storm.load 回退目录）
  --data-path DIR   storm.load 额外搜索目录（可重复）
  --lni-data DIR    基础 LNI 数据目录（默认 data/lni/Custom；也可指向 data/lni 或 Melee 目录）
  --slk DIR         额外 LNI 覆盖目录（unit.ini/item.ini/...；覆盖基础 LNI，低于地图物编）
  --map DIR         地图/项目目录：读取 LNI table/*.ini 物编并叠加，地图数据最高优先
  --war3map-j FILE  指定要读取 JASS 全局变量的 war3map.j（默认从 --map/脚本目录自动查找）
  --players N       在线玩家数量（默认 4）
  --seed N          随机种子（省略时使用当前时间）
  --name NAME       地图名（MAPNAME，默认 SimMap）
  --war-version V   魔兽版本号（WARVERSION，默认 1.27a）
  --day-length N    游戏内一天对应的现实秒数（默认 480）
  --compat [5.1]    兼容模式：为 5.1/LuaJIT 脚本补充 unpack/bit/setfenv
  --log FILE        这次运行的输出文字记录文件

报告:
  --json FILE       导出 JSON 报告
  --md FILE         导出 Markdown 报告
  --help            显示本帮助
  --version         显示版本

示例:
  run.cmd examples\leak.lua --time 3
  run.cmd examples\leak.lua --time 10 --sample 2 --json out\leak.json --md out\leak.md
  run.cmd F:\MyMap\scripts\main.lua --path F:\MyMap\scripts --time 30 --stubs 20
]]

local function split_list(s)
    local out = {}
    for part in tostring(s):gmatch '[^,;%s]+' do
        if part ~= '' then out[#out + 1] = part end
    end
    return out
end

local function parse_number(s, name, errs)
    local n = tonumber(s)
    if not n then
        errs[#errs + 1] = string.format('%s 需要数字，得到 %q', name, tostring(s))
        return 0
    end
    return n
end

---@param argv table  Lua 的 arg 表（arg[1] 开始）
---@return table|nil opts, string|nil err, table errors
function CLI.parse(argv)
    local opts = {
        paths = {},
        data_paths = {},
        ignore = {},
        script = nil,
        script_args = {},
        help = false,
        version = false,
        sim_root = rawget(_G, 'SIM_ROOT') or '.',
    }
    local errs = {}
    local i = 1
    local n = #(argv or {})
    local function next_arg()
        i = i + 1
        return argv[i]
    end
    local after_dashdash = false

    while i <= n do
        local a = argv[i]
        if after_dashdash then
            opts.script_args[#opts.script_args + 1] = a
        elseif a == '--' then
            after_dashdash = true
        elseif a == '--help' or a == '-h' then
            opts.help = true
        elseif a == '--version' then
            opts.version = true
        elseif a == '--time' then
            opts.time = parse_number(next_arg(), '--time', errs)
        elseif a == '--warmup' then
            opts.warmup = parse_number(next_arg(), '--warmup', errs)
        elseif a == '--sample' then
            opts.sample = parse_number(next_arg(), '--sample', errs)
        elseif a == '--call' then
            opts.call = next_arg()
        elseif a == '--check' then
            opts.check_only = true
        elseif a == '--leak' then
            opts.leak = true
        elseif a == '--no-leak' then
            opts.leak = false
        elseif a == '--strict' then
            opts.strict = true
        elseif a == '--no-strict' then
            opts.strict = false
        elseif a == '--ignore' then
            local list = split_list(next_arg())
            for _, name in ipairs(list) do opts.ignore[#opts.ignore + 1] = name end
        elseif a == '--count-synthetic' then
            opts.count_synthetic = true
        elseif a == '--no-count-synthetic' then
            opts.count_synthetic = false
        elseif a == '--no-trace' then
            opts.trace = false
        elseif a == '--trace' then
            opts.trace = true
        elseif a == '--max-errors' then
            opts.max_errors = parse_number(next_arg(), '--max-errors', errs)
        elseif a == '--report-limit' then
            opts.report_limit = parse_number(next_arg(), '--report-limit', errs)
        elseif a == '--stubs' then
            local nextv = argv[i + 1]
            if nextv and tonumber(nextv) then
                opts.stubs = tonumber(nextv)
                i = i + 1
            else
                opts.stubs = 30
            end
        elseif a == '--warn-stubs' then
            opts.warn_stubs = true
        elseif a == '--cpu-limit' then
            opts.cpu_limit = parse_number(next_arg(), '--cpu-limit', errs)
        elseif a == '--event-limit' then
            opts.event_limit = parse_number(next_arg(), '--event-limit', errs)
        elseif a == '--verbose' then
            opts.verbose = true
        elseif a == '--quiet' then
            opts.quiet = true
        elseif a == '--path' then
            local v = next_arg()
            if v then opts.paths[#opts.paths + 1] = v end
        elseif a == '--data' then
            opts.data_dir = next_arg() or ''
        elseif a == '--fixtures' then
            opts.fixtures = next_arg() or ''
        elseif a == '--data-path' then
            local v = next_arg()
            if v then opts.data_paths[#opts.data_paths + 1] = v end
        elseif a == '--slk' then
            opts.slk_dir = next_arg() or ''
        elseif a == '--lni-data' or a == '--lni-base' then
            opts.lni_data_dir = next_arg() or ''
        elseif a == '--map' or a == '--map-path' or a == '--lni-map' then
            opts.map_dir = next_arg() or ''
        elseif a == '--war3map-j' or a == '--globals-file' then
            opts.war3map_j = next_arg() or ''
        elseif a == '--players' then
            opts.players = parse_number(next_arg(), '--players', errs)
        elseif a == '--seed' then
            opts.seed = parse_number(next_arg(), '--seed', errs)
        elseif a == '--name' then
            opts.map_name = next_arg()
        elseif a == '--war-version' then
            opts.war_version = next_arg()
        elseif a == '--day-length' then
            opts.day_length = parse_number(next_arg(), '--day-length', errs)
        elseif a == '--compat' then
            local v = argv[i + 1]
            if v and not v:match '^%-%-' then
                opts.compat = v
                i = i + 1
            else
                opts.compat = '5.1'
            end
        elseif a == '--log' then
            opts.log_path = next_arg() or ''
        elseif a == '--json' then
            opts.json = next_arg()
        elseif a == '--md' then
            opts.md = next_arg()
        elseif a:sub(1, 2) == '--' then
            errs[#errs + 1] = '未知选项: ' .. a
        else
            if not opts.script then
                opts.script = a
            else
                opts.script_args[#opts.script_args + 1] = a
            end
        end
        i = i + 1
    end

    if opts.seed == nil then opts.seed = os.time() end
    if opts.data_dir == nil then opts.data_dir = '' end
    return opts, (#errs > 0 and table.concat(errs, '\n') or nil), errs
end

return CLI
