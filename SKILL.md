---
name: warcraft-sim
description: "通用魔兽争霸 III 地图 Lua 离线 SIM（模拟器）技能。用于在 Windows 上不启动游戏而验证任意魔兽 Lua 地图/框架工程：语法检查、加载与初始化冒烟、虚拟时间运行、报错/泄漏/stub 定位、针对性逻辑断言、LNI 物编与 war3map.j 初始化变量查询。用户说“跑一下 SIM”“检查地图 Lua”“看报错/泄漏/stub”“验证这次改动”“查物编或 JASS 全局”时使用。仅做离线状态模拟，不是完整魔兽引擎，不读 MPQ/W3X。"
license: MIT
---

# Warcraft III Lua SIM（通用技能）

本技能所在目录就是一个完整的 `warcraft-SIM` 运行时（含 `run.cmd`、`bin/`、`data/`、`src/`）。
它可以在**不启动 Warcraft III**的情况下加载地图 Lua、推进虚拟时间并收集错误/句柄/调用报告。

## 先明确边界

**能做什么**

- 对地图/框架的 Lua 源码做语法检查、顶层加载和初始化冒烟，并离线检查 `war3map.j` 的 JASS 语法/类型/名称；
- 按虚拟时钟推进计时器、触发器、调度器回调，检查错误、泄漏、native 调用与 stub；
- 提供 `jass.common/code/japi/ai` 的本地状态模型（注解 native 3490/3490 均有实现，但不等于真实引擎行为）；
- 读取 LNI 物编（基础 `data/lni/Custom` + 地图 `table/*.ini` 覆盖），提供 `jass.slk`、基础战斗公式；
- 用 Rust JASS 虚拟机（`bin/jass_vm.dll`）执行 `war3map.j` 的 `globals` + `config`→`main` 初始化链，并从 `jass.globals` 读取全局变量；
- 用 `sim` 助手写一次性断言脚本，做局段泄漏检查与定向回归。

**不能做什么（AI 必须如实说明）**

- 不是 Warcraft III 引擎：没有渲染、模型/贴图、音频、寻路、碰撞、真实 UI/控件树、输入循环；
- 不直接读取 MPQ/W3X/W3M 压缩包、不生成地图、不打包地图、不注入 war3.exe；
- 不保证真实引擎等价：native 多为状态建模/简化公式，AI/对战/UI/内存/多人同步是简化或安全默认；
- 不代表真实联机/异步/同步语义，不替代真实游戏或 World Editor 测试；
- JASS 语法/类型/执行由 Rust 虚拟机负责，但 JASS native 仍是 SIM 的简化实现；不编译 vJASS/Zinc，JASS 回调内的 `TriggerSleepAction` 暂未与 SIM 调度器合并，复杂 JASSHelper/混淆/引擎内存语义不保证；
- `ffi`/`lpeglabel` 是模拟子集；`yasio` 无真实 socket；`libxl.excel` 支持 `excel_data.lua` 快照，也通过 Rust `bin/xlsx_reader.dll` 解析 `.xlsx/.xlsm`（含超级表/ListObject、样式、公式缓存、批注、图表等；加密 xlsx 与旧 .xls/.xlsb 不支持）；
- 模拟报告只能作为**离线回归证据**，不要宣称“已在游戏内验证/保证线上无问题”。

更细的边界与当前实现见本目录的 [references/boundaries.md](references/boundaries.md)；
运行实现以仓库 `src/` 与 `data/` 为准。

## 路径与调用方式

把包含本 `SKILL.md` 的目录记为 `<SIM>`。`run.cmd` 会从自身位置推导运行时/数据路径，
因此当前工作目录不重要；尽量使用绝对路径，避免项目路径中的中文/空格被 shell 拆开。

- 本技能安装到地图项目后的推荐位置：`<地图仓库>\.github\skills\warcraft-sim\`
- 也适用于 `tools\sim`、`tools\warcraft-SIM`、本仓库根目录，或任何可读位置。
- 传 Lua 脚本路径：`<地图仓库>\scripts\xxx.lua`；通过 `--path` 提供 `require`/`import` 搜索根。

推荐先跑语法与 0 秒冒烟：

```powershell
$sim = '<SIM>\run.cmd'
$proj = '<地图仓库>'

& $sim "$proj\scripts\main.lua" --check
& $sim "$proj\scripts\main.lua" --path "$proj\scripts" --time 0 --stubs 20 --no-leak --verbose
```

常见项目目录可能还要带：

```powershell
--map "$proj\package"          # 地图 LNI table/*.ini + 自动寻找 war3map.j
--data "$proj\build\sim-data" # jass.storm / 生成文件 / libxl excel_data.lua 所在目录
--fixtures "$proj\fixtures"   # 只读数据回退目录
--path "$proj\scripts;$proj\scripts\core"
--slk '<额外 INI 物编覆盖目录>'   # 可选，低于地图 table 覆盖
--lni-data '<data/lni 的 Melee 或 Custom 目录>' # 可选，默认 data/lni/Custom
--war3map-j "$proj\map\war3map.j" # 显式指定 JASS 初始化脚本
--call main                    # 加载后调用全局 main
--time 10 --warmup 2 --sample 1 --json "$tmp\run.json" --md "$tmp\run.md"
```

注意：`--map` 指向含 `table/` 的工程根、`table` 目录本身或工程 `map/` 子目录均可。
如果项目已有自己的入口/兼容脚本约定，以项目内 `.github/skills/release-sim/config.json`
或项目文档为准；不要破坏它。

## AI 标准工作流

1. **确定范围**：确认用户要验证的入口脚本、`--path`、`--map`、`--data`、临时目录。
   不确定时先读项目 README/技能配置/入口文件的第一行 `require`，不要猜入口。
2. **先离线检查**：用 `--check` 一次检查主脚本及项目/`--path`/`--map` 下全部 `.lua` 语法、字面量 `require` 目标，并自动检查 `war3map.j` 的 JASS 语法/类型/名称（不启动 Warcraft、不执行）；失败先修静态问题，不要继续跑长时仿真。
3. **0 秒冒烟**：`--time 0 --stubs 20 --no-leak --verbose`，先确认加载阶段没有语法/运行错误。
   初始化常驻句柄（frame/texttag/sound/trigger/timer 等）不是业务泄漏，不能只看退出码。
4. **按需要推进时间**：用 `--time N`（可选 `--warmup`、`--sample`）并保留报告；
   排查泄漏用 `--report-limit`、`--json` 和报告里的创建位置。
5. **定向断言**：为本次改动写一个一次性 Lua 检查脚本（放项目的忽略临时目录，
   如 `<proj>\build\sim-tmp\check_xxx.lua`，不要写进已跟踪源码），用 `sim` 助手断言：
   `sim.tick`、`sim.leakcheck`、`sim.assert_no_leak`、`sim.fire_event`、
   `sim.register`、`sim.combat.*`、`sim.errors` 等。模板见 [references/recipes.md](references/recipes.md)。
6. **只改目标文件并复跑**：改完重新做 2→5；最终报告实际执行的命令、退出码、
   通过/失败项，以及“这是 SIM 离线结果”的边界提示。

退出码：`0` 正常；`1` 有错误或 strict 泄漏（或语法失败等）；`2` 参数/环境错误。
`--no-leak` 可先区分“加载/运行错误”和“初始化常驻句柄泄漏”；`--warmup N` 可把
初始化阶段排除在基线外。详细参数见 `run.cmd --help`。

`--check` 是纯离线的静态检查：Lua 走真实 Lua 5.3 的 `loadfile` 语法检查（递归项目
`.lua`），并用轻量词法扫描校验字面量 `require` 目标（搜索顺序匹配 SIM 的脚本目录/
`--path`/`package.path`）；JASS 由 VM 内置 `common.j` + API 声明做语法/类型/名称/参数/
重复声明检查（`vm:check`，不初始化全局、不调用 native）。它不能替代运行期逻辑/泄漏/
游戏行为检查：动态 `require(...)`、条件加载、未定义全局与运行时断言仍需 `--time 0`
或定向测试覆盖。

## 常见任务速查

| 用户需求 | 做法 |
| --- | --- |
| 离线检查代码（不启动 Warcraft/不执行） | `run.cmd <file.lua> --check`：递归 Lua 语法 + 字面量 require 目标 + `war3map.j` JASS 语法/类型/名称 |
| 冒烟加载、找启动报错 | `--time 0 --stubs 20 --verbose --no-leak` |
| 看未实现 native | `--stubs 50`；报告会列出 stub 名称/调用次数/位置 |
| 检查泄漏 | `--time 30 --sample 2 --json logs\run.json`，或临时脚本用 `sim.leakcheck(fn)` |
| 模拟定时器/触发器 | `--time N --warmup W`；必要时 `--seed` 固定随机 |
| 读地图物编 | `--map <工程根>`；代码里 `require 'jass.slk'`，或在测试里 `ctx:unit_type_info` |
| 读 JASS 初始变量 | `--map <工程根>` 或 `--war3map-j <war3map.j>`；`require 'jass.globals'` |
| 校验战斗公式 | `require 'sim'` 后 `sim.combat.stats/attack/duel(...)` |

## 写一次性检查脚本（推荐给 AI）

在地图项目的忽略临时目录写 `check_<change>.lua`，让它在 SIM 的 Lua 环境里加载项目并断言，
不要把临时断言脚本留在 `scripts/`：

```lua
-- 放在 <proj>/build/sim-tmp/check_change.lua；用 run.cmd 该脚本运行
local function main()
    local mod = require 'my_module'       -- 通过 --path 指向项目模块根
    assert(mod.value == 42, 'value 应为 42')
    -- 模拟推进一步并检查行为
    jass.TimerStart(jass.CreateTimer(), 0.1, false, function()
        TEST.after_timer = true
    end)
    sim.tick(0.2)
    assert(TEST.after_timer == true)
    print('check_change: PASS')
end
main()
```

更完整的模板（错误断言、泄漏窗口、事件注入、战斗/物编）见
[references/recipes.md](references/recipes.md)。运行后在报告的 `errors`/`leaks`/`stubs`
里确认没有未预期项；临时脚本与日志最后清理。

## 安装到地图项目

把**整个项目目录**（不要只复制 `SKILL.md`）放到地图仓库的
`.github\skills\warcraft-sim\` 即可被识别。也可用内置安装器（自动排除 `.git`/日志/临时文件）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SIM>\tools\install_skill.ps1" -TargetProject "<地图仓库>" -Force
# 安装到 <地图仓库>\.github\skills\warcraft-sim\
```

安装后 AI 直接读取该目录的 `SKILL.md`，入口为 `.github\skills\warcraft-sim\run.cmd`。
如果原项目已有 `.github/skills/release-sim`，二者可以并存：`release-sim` 是项目打包流程，
本技能是通用 SIM 运行/验证指南；不要修改 `release-sim` 的配置或把本技能的默认路径硬编码进去。

## 安全与编辑边界

- **只读运行**：默认不要修改已跟踪文件；用户要求修复时只改与问题相关的文件，不顺手重构。
- **不要自动提交/推送**：除非用户明确要求，SIM 技能不执行 `git commit`/`git push`。
- **临时文件隔离**：检查脚本、报告、落盘日志放项目已忽略的临时目录（如 `build/sim-tmp/`），
  用完清理；不要写进 `scripts/` 或仓库根。
- **数据目录**：`--data` 里的 `jass.storm.save`/日志/生成的 ui 文件是运行产物；不要把珍贵源码
  指向 `--data` 让脚本覆盖。
- **不要破坏 SIM 自身**：它作为项目技能时应视为依赖；改 SIM 本体只在本仓库或用户明确要求时做。
- **不要把 SIM 通过当作游戏兼容性证明**；也不要用它绕过真实引擎测试/打包校验。
- **未知/不可信脚本**：不要运行与任务无关的脚本；截图/日志可能含路径/玩家文本，注意隐私。

## 更多资料

- [references/boundaries.md](references/boundaries.md)：能力/非能力对照表；
- [references/recipes.md](references/recipes.md)：常用命令与检查脚本模板。
