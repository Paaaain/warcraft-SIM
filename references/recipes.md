# SIM 常用命令与检查脚本模板

以下占位符：`<SIM>` 是含 `SKILL.md` 的目录；`<proj>` 是地图仓库根（用绝对路径）。
临时输出建议放 `<proj>\build\sim-tmp\`（或项目 `.gitignore` 已忽略的目录）。

## 1. 语法与冒烟

```powershell
$sim = '<SIM>\run.cmd'; $proj = '<proj>'; $tmp = "$proj\build\sim-tmp"
& $sim "$proj\scripts\main.lua" --check
& $sim "$proj\scripts\main.lua" --path "$proj\scripts" --time 0 --stubs 20 --no-leak --verbose
```

若入口通过 `import`/`require` 引用多个目录，`--path` 可重复或分号分隔：

```powershell
--path "$proj\scripts;$proj\scripts\core;$proj\scripts\share"
```

## 2. 带时间、报告与物编

```powershell
& $sim "$proj\scripts\main.lua" --path "$proj\scripts" `
  --map "$proj\package" --data "$tmp\data" --time 10 --warmup 1 --sample 1 `
  --json "$tmp\run.json" --md "$tmp\run.md" --verbose
```

- `--map` 支持工程根（含 `table\`）、`table` 目录本身、`map` 子目录或直接 `war3map.j`；
- LNI 基础数据默认 `data\lni\Custom`，可用 `--lni-data DIR` 切换；
- 额外全局 INI 覆盖用 `--slk DIR`（低于地图 `--map` 物编）；
- `--war3map-j FILE` 显式指定 JASS 初始化脚本；
- `--data DIR` 是 `jass.storm.load/save` 的落盘目录，`excel_data.lua` 也可放这里；
- `--fixtures DIR` 是只读数据回退；`--data-path DIR` 可追加 storm 搜索目录。

## 3. 定向检查脚本模板

把脚本放临时目录，`package.path` 交给 SIM 的 `--path` 设置；脚本里直接全局使用
`sim`、`jass`、`jass.*` 模块和原生函数。

```lua
-- <proj>/build/sim-tmp/check_change.lua
-- 运行：
-- & $sim "$proj\build\sim-tmp\check_change.lua" --path "$proj\scripts" --map "$proj\package" --time 0 --no-leak --verbose
local function main()
    local mod = require 'your.module'
    assert(mod.answer == 42, 'answer expected 42, got ' .. tostring(mod.answer))

    -- 1) 事件/回调
    local fired = 0
    local trg = CreateTrigger()
    TriggerRegisterTimerEvent(trg, 0.1, false)
    TriggerAddAction(trg, function()
        fired = fired + 1
    end)
    sim.tick(0.2)
    assert(fired == 1, 'timer should fire once')

    -- 2) 泄漏窗口：只关注 cb 内新增的句柄
    local report = sim.leakcheck(function()
        local u = CreateUnit(Player(0), fourCC('hfoo'), 0, 0, 0)
        RemoveUnit(u)
    end)
    print(('leak window: %d'):format(report.leak_count or -1))

    print('check_change: PASS')
end
main()
```

如果 `fourCC` 在当前注解库不可用，可用四字符数值或项目已有哈希函数；运行前检查
`sim.errors()` 与报告里的未实现 stub 调用。

### 常用 `sim` 助手

- `sim.tick(seconds)` / `sim.advance(seconds)` / `sim.now()`
- `sim.leakcheck(fn)` / `sim.assert_no_leak(report)`
- `sim.player(i)`、`sim.messages()`、`sim.logs()`、`sim.output()`、`sim.errors()`
- `sim.register(module, name, fn)`：临时替换/补 native（只在本次 Runtime 有效）
- `sim.register_unit_type(id, meta)`、`sim.combat.stats/attack/duel`
- `sim.fire_event(family, id, data)`、`sim.current_event()`
- `sim.message`、`sim.console` 注入输入/消息

## 4. 判断报告

- 先看 `errors`：加载/运行错误；用位置定位到项目文件；
- 再看 `leaks`：注意基线（`warmup`）与初始化常驻句柄；业务窗口用 `sim.leakcheck` 更可靠；
- `stubs`：未实现 native 的名称/次数/位置；`stubs=0` 不等于真实引擎等价；
- 报告可写 `--json`/`--md`；修完只重跑相关检查，最后清理 `<tmp>`。

## 5. 作为 AI 使用的注意

- 不要直接修改 `<SIM>` 内部文件来让测试通过；兼容桩应在项目自己的临时检查脚本里做，
  或遵循项目原有 `.github\skills\release-sim\config.json` 的配置。
- 不要自动 `git add/commit/push`；用户未要求时不改版本文件。
- 不要把“SIM 通过”写成“游戏实测通过”。边界详见 `references/boundaries.md`。
