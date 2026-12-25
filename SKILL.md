---
name: warcraft-sim
description: "通用魔兽争霸 III 地图 Lua 离线 SIM（模拟器）技能。用于在 Windows 上不启动游戏而验证任意魔兽 Lua 地图/框架工程：语法检查、加载与初始化冒烟、虚拟时间运行、报错/泄漏/stub 定位、针对性逻辑断言、LNI 物编与 war3map.j 初始化变量查询。用户说“跑一下 SIM”“检查地图 Lua”“看报错/泄漏/stub”“验证这次改动”“查物编或 JASS 全局”时使用。仅做离线状态模拟，不是完整魔兽引擎，不读 MPQ/W3X。"
license: MIT
---

# Warcraft III Lua SIM

本技能所在目录就是一个完整的 `warcraft-SIM` 运行时（含 `run.cmd`、`bin/`、`data/`、`src/`）。
它不启动 Warcraft III，直接加载地图 Lua、推进虚拟时间并收集错误、句柄与调用报告。

## 边界

- 可做：Lua 语法/加载/运行检查；虚拟计时器/触发器/事件；错误、句柄泄漏、native 调用与 stub 报告；
  LNI 物编与 `war3map.j` 全局变量查询；`sim` 一次性断言脚本。
- Rust JASS VM（`bin/jass_vm.dll`）执行 `war3map.j` 的 `globals` + `config`→`main`；
  `common.j` 声明/常量、75 个纯函数与 475 个状态型 native 在 VM 内；其余 native 由 SIM 的
  Lua 状态模型提供，经 VM native hook 调用。**不是 Warcraft III 引擎**：native 多为简化状态/公式，
  不保证真实引擎等价；AI、战斗、UI、内存、多人同步不等价，JASS 回调内的 `TriggerSleepAction`
  暂未与 SIM 调度器合并。
- 不做：渲染/模型/音频/寻路/碰撞/真实 UI 或输入循环；不读 MPQ/W3X/W3M、不打包地图、不注入游戏；
  不编译 vJASS/Zinc；`ffi`、`lpeglabel` 是子集。
- `libxl.excel` 支持 `excel_data.lua` 快照与 `.xlsx/.xlsm`（Rust `bin/xlsx_reader.dll`；不含加密 xlsx/旧 .xls/.xlsb）。
- 报告只是**离线回归证据**，不要宣称已在游戏内验证或线上无问题。

更详细的能力矩阵见 [references/boundaries.md](references/boundaries.md)。

## 调用

记 `SKILL.md` 所在目录为 `<SIM>`。`run.cmd` 自动解析运行器与数据路径，可从任意当前目录调用；
路径建议用绝对路径。地图仓库安装位置通常为 `<repo>\.github\skills\warcraft-sim\`。

```powershell
$sim = '<SIM>\run.cmd'
$proj = '<地图仓库>'

# 1) 不执行的离线检查
& $sim "$proj\scripts\main.lua" --check

# 2) 加载冒烟（0 秒，列出未实现 native，暂不检查初始化常驻句柄泄漏）
& $sim "$proj\scripts\main.lua" --path "$proj\scripts" --time 0 --stubs 20 --no-leak --verbose
```

常用补充参数：

```text
--map <工程根>                 地图 LNI table/*.ini，并自动寻找 war3map.j
--data <sim-data>              jass.storm/生成文件/excel_data.lua 所在目录
--path <dir>                   追加 Lua 搜索目录（可重复）
--war3map-j <file>             显式指定 JASS 初始化脚本
--call main                   加载后调用全局 main
--time N --warmup W --sample S  推进/预热/采样
--json <file> --md <file>      导出报告
```

退出码：`0` 正常；`1` 有错误或 strict 泄漏；`2` 参数/环境错误。完整说明见 `run.cmd --help`。

## 最短流程

1. `--check` 先过静态检查（Lua 递归语法、字面量 require 目标、JASS 语法/类型/名称）。
2. `--time 0 --stubs 20 --no-leak --verbose` 做加载冒烟；初始化常驻句柄不算业务泄漏。
3. 按需 `--time N`（可加 `--warmup`/`--sample`/报告）或写一次性断言脚本验证本次改动；
   改完复跑并报告实际命令、退出码和结果。

`--check` 只做静态检查：不初始化 JASS 全局、不调用 native，不覆盖动态 `require`、条件加载、
未定义全局和运行时逻辑；这些仍需 `--time 0` 或定向断言。

## 任务速查

| 需求 | 做法 |
| --- | --- |
| 离线检查代码（不执行） | `run.cmd <file.lua> --check` |
| 查启动报错 | `--time 0 --stubs 20 --verbose --no-leak` |
| 查未实现 native | `--stubs 50`，报告含名称/次数/位置 |
| 查句柄泄漏 | `--time 30 --sample 2 --json ...` 或 `sim.leakcheck(fn)` |
| 模拟计时器/触发器 | `--time N --warmup W`；可加 `--seed` |
| 读地图物编 | `--map <工程根>`；`require 'jass.slk'` |
| 读 JASS 全局 | `--map` 或 `--war3map-j`；`require 'jass.globals'` |
| 校验战斗公式 | `require 'sim'` 后 `sim.combat.stats/attack/duel(...)` |

## 一次性检查脚本

脚本放在地图项目的忽略临时目录（如 `<proj>/build/sim-tmp/check_change.lua`），不要留在 `scripts/`：

```lua
local mod = require 'my_module'       -- 用 --path 指向模块根
assert(mod.value == 42, 'value 应为 42')
jass.TimerStart(jass.CreateTimer(), 0.1, false, function()
    TEST.after_timer = true
end)
sim.tick(0.2)
assert(TEST.after_timer == true)
```

模板与更多示例见 [references/recipes.md](references/recipes.md)。临时脚本、报告和日志用完清理。

## 安装到地图项目

把整个项目目录放到 `<地图仓库>\.github\skills\warcraft-sim\`，或运行
`tools\install_skill.ps1 -TargetProject "<地图仓库>" -Force`。安装器只复制运行时、数据、Skill
资料与许可，不修改地图脚本，也不会自动提交/推送。

## 安全

- 默认只读；用户要求修复时只改与问题相关的文件，不顺手重构。
- 检查脚本/报告放项目已忽略的临时目录（如 `build/sim-tmp/`），不写入 `scripts/`。
- 不要把有价值源码指向 `--data`；该目录会有运行产物（日志、存档、生成文件）。
- 不要把 SIM 通过当作游戏兼容性证明，也不要用它绕过真实引擎测试/打包校验。
- 不执行与任务无关的代码；日志/截图可能含路径或玩家文本，注意隐私。
- 不自动 `git commit`/`git push`，除非用户明确要求。

## 更多资料

- [references/boundaries.md](references/boundaries.md)：能力/非能力对照表
- [references/recipes.md](references/recipes.md)：常用命令与检查脚本模板
- [README.md](README.md)：项目说明与快速开始
