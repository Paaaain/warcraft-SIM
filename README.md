# 魔兽虚拟 Sim

魔兽争霸 III 地图 Lua 脚本的**本地虚拟机**：不启动游戏，就能加载地图 Lua 脚本、推进虚拟时间、触发计时器/触发器/事件，并自动找出：

- **运行错误**：回调里的 nil 访问、参数类型错误、未实现的 native、死循环；
- **句柄泄漏**：点、单位组、计时器、触发器、对话框、Frame……哪些创建后忘了销毁，创建在哪一行；
- **逻辑问题**：重复销毁、销毁后使用、句柄/世界对象持续增长。

运行载体是纯 Lua **5.3.5**（`bin\lua53.exe`，Windows 32 位构建，64 位整数），不需要编译器、不需要安装游戏。

```
run.cmd examples\leak.lua --time 3
```

---

## 快速开始

```bat
:: 1) 检查/安装 Lua 运行时（项目已自带 bin\lua53.exe，一般无需执行）
setup.cmd

:: 2) 跑一个干净的示例（退出码 0）
run.cmd examples\clean.lua --time 2

:: 3) 跑一个故意泄漏的示例（退出码 1，报告里能看到每个泄漏的创建行号）
run.cmd examples\leak.lua --time 1

:: 4) 看错误诊断（运行错误、null 句柄、触发器动作错误）
run.cmd examples\errors.lua --time 1 --verbose

:: 5) 看“未实现 native 的自动占位对象”
run.cmd examples\auto_objects.lua --time 0

:: 6) 运行自己的地图脚本（例如用 w3x2lni 构建出来的地图 Lua）
run.cmd F:\MyMap\scripts\main.lua --path F:\MyMap\scripts --time 30 --stubs 20

:: 7) 跑自测
test.cmd
```

被测脚本就是普通的地图 Lua：可以使用 `import '.module'`、`require 'jass.common'`、
全局 `jass` / `japi` / `log`、以及 `RACE_HUMAN` 这类 JASS 常量。
为了兼容 JASS 转 Lua 的写法，`jass.common` / `jass.code` / `jass.japi` 里的函数同时挂到了全局
（`CreateUnit(...)` 和 `jass.common.CreateUnit(...)` 都能调用）。

---

## 跑真实地图工程

### 用 w3x2lni 构建出来的地图 Lua

```bat
:: 从 w3x 里取出 war3map.lua，或者直接指向构建目录里的入口
run.cmd F:\MyMap\build\scripts\war3map.lua --path F:\MyMap\build\scripts --time 30 --sample 2
```

### 直接跑 Lua-Frame / 自研框架源码

工程源码按“入口 + import 相对模块”组织时，直接把入口交给虚拟机即可：

```bat
run.cmd "E:\Warcraft III\Projects\Lua-Frame\source\client\main.lua" --time 1 --stubs 20 --verbose
```

虚拟机会：

- 用 `import` 解析 `.模块` / `..模块` 相对导入；
- 提供 `jass.*` / `japi` / `ffi` / `libxl` / `jass.storm` / `jass.lni` / `lpeglabel` 等宿主模块的本地实现或安全桩；
- 捕获框架初始化过程中的错误，并列出还缺哪些 native（`--stubs`）。

如果框架日志里出现“未知颜色/找不到 ini.cfg”之类警告，属于缺少地图 MPQ 数据，可以用 `--data DIR`
把导出的地图文件（如 `table\ini.cfg`、`*.lni`）放进去，`jass.storm.load` 会从该目录读取。

> 注意：本地没有 MPQ 读取与对象编辑器 SLK 数据，依赖真实物编/地形的表现与战斗计算不会完全一致；
> 这类 API 会返回默认值并计入 stub 报告，而不是让脚本崩溃。

---

## 命令行

```
run.cmd <脚本.lua> [选项] [-- 脚本参数...]
```

### 运行控制

| 选项          | 说明                                            |
| ------------- | ----------------------------------------------- |
| `--time N`    | 加载后推进 N 虚拟秒（默认 0，只跑初始化）       |
| `--warmup N`  | 先推进 N 秒再建立泄漏基线（忽略初始化噪音）     |
| `--sample N`  | 每 N 虚拟秒采样一次瞬时句柄数，观察是否持续增长 |
| `--call NAME` | 加载后调用全局函数 `NAME`（如 `main`）          |
| `--check`     | 只做语法检查，不执行                            |

### 泄漏检查

| 选项                        | 说明                                                 |
| --------------------------- | ---------------------------------------------------- |
| `--leak` / `--no-leak`      | 开关句柄检查（默认开）                               |
| `--strict` / `--no-strict`  | 有泄漏时是否返回退出码 1（默认开）                   |
| `--ignore a,b,c`            | 忽略这些句柄类型（如 `unit,item`）                   |
| `--count-synthetic`         | 把“未实现 native 自动生成的占位对象”也计入泄漏退出码 |
| `--no-trace`                | 不记录句柄创建位置（更快，但报告没有位置）           |
| `--json FILE` / `--md FILE` | 导出 JSON / Markdown 报告                            |

### 错误诊断

| 选项               | 说明                                             |
| ------------------ | ------------------------------------------------ |
| `--max-errors N`   | 最多记录 N 种错误（默认 20）                     |
| `--report-limit N` | 报告每类明细最多显示 N 条（默认 30）             |
| `--stubs [N]`      | 列出未实现的 native（默认前 30 个）              |
| `--warn-stubs`     | 首次调用未实现 native 时立即警告                 |
| `--cpu-limit N`    | 单次推进最多消耗 N 秒 CPU（默认 30，死循环保护） |
| `--event-limit N`  | 单次推进最多处理 N 个事件（默认 500000）         |
| `--verbose`        | 打印 `print` / 日志 / `DisplayTextToPlayer` 输出 |
| `--quiet`          | 只返回退出码，不打印报告                         |

### 环境

| 选项              | 说明                                                                   |
| ----------------- | ---------------------------------------------------------------------- |
| `--path DIR`      | 追加模块搜索目录（可重复）                                             |
| `--data DIR`      | 数据目录（`jass.storm.load/save`、日志）                               |
| `--fixtures DIR`  | 只读数据目录（storm.load 找不到时回退）                                |
| `--data-path DIR` | storm.load 额外搜索目录（可重复）                                      |
| `--players N`     | 在线玩家数（默认 4，其余槽位为电脑/空）                                |
| `--seed N`        | 随机种子（默认当前时间）                                               |
| `--name NAME`     | `MAPNAME`（默认 SimMap）                                               |
| `--war-version V` | `WARVERSION`（默认 1.27a）                                             |
| `--day-length N`  | 游戏内一天对应的现实秒数（默认 480）                                   |
| `--compat [5.1]`  | 兼容模式：补充 `unpack` / `bit` / `loadstring` / `setfenv` 等 5.1 接口 |

退出码：`0` 正常；`1` 有错误或（默认 strict 下）有泄漏；`2` 用法/环境错误。

---

## 泄漏报告怎么看

```
句柄检查（窗口 3.00s）:
  类型             之前 结束 增量  判定
  location                0        4     +4  泄漏
  timer                   0        1     +1  泄漏
  unit                    2        3     +1  世界对象(增加)

未销毁句柄明细 (5):
  [location] 0x100018  创建于 E:/MyMap/scripts/unit.lua:42（Lua已回收）
  ...

初始化阶段泄漏（Lua 侧已回收、无法再销毁，已计入结论）(1):
  [group] 0x100010  创建于 E:/MyMap/scripts/main.lua:15（Lua已回收）
```

判定规则（`src/sim/leak.lua`）：

| 分类                     | 类型                                                                                                                                                                                                                                                                                                                                                                                           | 判定                           |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------ |
| **transient 瞬时句柄**   | `location` `group` `force` `rect` `region` `boolexpr` `conditionfunc` `filterfunc` `trigger` `timer` `timerdialog` `dialog` `button` `quest` `questitem` `defeatcondition` `effect` `texttag` `sound` `lightning` `image` `ubersplat` `weathereffect` `trackable` `fogmodifier` `leaderboard` `multiboard` `multiboarditem` `terraindeformation` `camerasetup` `unitpool` `itempool` `frame` … | 结束时仍存活 = 泄漏            |
| **persistent 世界对象**  | `unit` `item` `destructable` `player` `ability` `buff` `hashtable` `gamecache`                                                                                                                                                                                                                                                                                                                 | 存活正常，只提示“世界对象增加” |
| **owned 由所属对象管理** | `event` `triggeraction` `triggercondition`                                                                                                                                                                                                                                                                                                                                                     | 随 trigger 释放，不算泄漏      |

报告里的关键信息：

- **创建位置**：`创建于 xxx.lua:42`，直接定位到漏掉 `RemoveLocation` / `DestroyGroup` / `DestroyTimer` 的那行。
- **（Lua已回收）**：Lua 侧代理对象已经被 GC 回收、但从未调用 Destroy。典型“局部变量没销毁”型泄漏；
  这类句柄已经不可能再被释放，所以属于确定的泄漏。
- **初始化阶段泄漏**：脚本顶层加载时创建、之后 Lua 已回收且没销毁的句柄，同样计入结论
  （常驻的触发器/计时器因为仍被调度器引用，不会被误报）。
- **句柄使用问题**：`double_destroy`（重复销毁）、`use_after_destroy`（销毁后使用）。
- **自动占位对象**：未实现 native 按返回类型生成的对象会在报告里单独列出，默认不计入泄漏；
  需要严格模式（未实现 API 也算问题）时加 `--count-synthetic`。
- **采样趋势**：`--sample 1` 观察瞬时句柄总数是否持续增长，适合“后台循环里每秒都在漏”的场景。
- **Lua 堆**：前后两次 `collectgarbage` 后的内存变化，大量 table/字符串泄漏表现为持续增长。

脚本内也可以做局段检查：

```lua
local sim = require 'sim'

local report = sim.leakcheck(function()
    local loc = jass.GetUnitLoc(someUnit)   -- 忘了 RemoveLocation
end)
sim.assert_no_leak(report)                  -- 抛错并打印创建位置

-- 只检查一段代码，不抛错：
local rep = sim.leakcheck(function() ... end)
print('泄漏数:', rep.leak_count)
```

---

## 错误诊断

运行期错误会被捕获并结构化记录，默认不会中断整个模拟（计时器/触发器下一轮继续执行）：

```
错误 (2 种, 6 次):
attempt to index a nil value (local 't')  [E:/MyMap/scripts/ai.lua:88]
  触发: 计时器#0x100010 到期（周期 0.10s）（重复 5 次）
  E:/MyMap/scripts/ai.lua:88: attempt to index a nil value (local 't')

未实现的 native（3 种，调用 5 次）：
  jass.common.CreateTextTag              3 次  首次: E:/MyMap/scripts/ui.lua:12
  jass.japi.DzFrameSetText               2 次  首次: E:/MyMap/scripts/ui.lua:30
```

- **调用位置 + traceback**：错误按“消息 + 位置 + 来源”去重，重复的计时器错误只占一条、显示次数。
- **触发来源**：`计时器#0x...`、`触发器#0x...`、事件条件、`ForGroup` 回调等，一眼看出是哪个回调出的错。
- **参数校验**：`GetUnitX(nil)` 会给出 `GetUnitX: 参数类型错误，期望 unit 句柄，实际 null/nil`，而不是内部崩掉。
- **事件上下文**：`GetTriggerUnit` / `GetTriggerPlayer` / `GetEventDamage` 等在等待（`TriggerSleepAction`）之后仍然有效。
- **未实现 native 统计**（`--stubs`）：本地没实现的 API 会记录首次调用位置和次数；
  返回值按注解类型处理——对象类型（unit/ability/item/location/…）会自动生成一个**可用的占位对象**
  （见下一节），枚举返回 `0`，数组返回空 table，数字/布尔/字符串返回 `0/false/""`。
- **死循环保护**：`--cpu-limit` / `--event-limit` 命中后报告“模拟事件数超过上限”，不会卡死。

打印输出用 `--verbose` 查看（`print` / `jass.log` / `DisplayTextToPlayer` / `BJDebugMsg` 都会被记录）。

---

## 未实现 native 的返回值：自动占位对象

本地不可能实现全部 3000+ native，但很多未实现函数在注解里声明了返回类型。虚拟机不会直接返回
`nil` 让脚本在下一行崩掉，而是按**返回类型**自动生成一个可用的占位对象：

```lua
local loc = GetStartLocationLoc(0)        -- 未实现，注解返回 location
print(tostring(loc), GetLocationX(loc))   -- location:0x100024  0.0
RemoveLocation(loc)                       -- 可以用标准 API 正常销毁

local u = jass.GetAllianceTarget()        -- 未实现，注解返回 unit
print(GetUnitX(u), GetUnitState(u, UNIT_STATE_LIFE))  -- 0.0  100.0
```

规则：

- **按注解返回类型分派**：`unit` / `ability` / `item` / `location` / `group` / `timer` / `trigger` /
  `effect` / `dialog` / `frame` … 生成对应类型的真实句柄对象，注册到句柄系统，可以被已实现的
  `Get*/Set*/Destroy*` 正常操作；
- **同函数缓存**：同一个 native 的同一个返回值位置多次调用返回**同一个对象**（可以比较引用、放进单位组）；
  如果脚本把它销毁了，下次调用会重新生成；
- **不局限于固定函数**：任何“注解里声明了对象返回类型、但本地未实现”的函数都会走这条规则；
- 枚举类句柄（`race` / `playercolor` …）仍返回 `0`，数组类型返回空 table，数字/布尔/字符串返回 `0/false/""`；
- 基础类型 `handle` / `agent` 没有具体语义，仍返回 `nil`（这类函数通常会调用更具体的 Get 接口）。

报告里会单独列出这些对象，并且**默认不计入泄漏**（它们只是实现缺失的占位物）：

```
自动占位对象（2 种，1 个；由未实现 native 生成，默认不计入泄漏）：
  jass.common.GetStartLocationLoc    -> location   调用 3 次，生成 2 个
  jass.ai.GetAllianceTarget          -> unit       调用 1 次，生成 1 个
```

- `--count-synthetic`：把它们也计入泄漏退出码（严格模式：未实现 API 也算问题）；
- `sim.synthetic()`：脚本内查看本次自动生成了哪些对象；
- `sim.register_object_type('unit', function(ctx) ... end)`：覆盖某类型的默认工厂，让占位对象带上
  你需要的默认坐标/血量/所有者。

可以运行 `run.cmd examples\auto_objects.lua --time 0` 查看完整效果。

---

## 支持范围

已经实现（持续扩充中）：

- **触发器/事件**：`TriggerRegister*` 系列（单位事件、玩家事件、聊天、区域进入/离开、死亡、计时器到期）、条件、动作、`TriggerEvaluate/Execute`、`TriggerSleepAction` 协程等待；
- **计时器**：单次/周期、暂停/恢复、剩余时间、回调内销毁；
- **单位/物品/可破坏物**：创建、位置、血量、所有者、命令、伤害、死亡事件、物品栏、技能等级；
- **单位组/玩家组/点/矩形/区域**：枚举、过滤回调（`GetFilterUnit`/`GetEnumUnit`/`GetFilterPlayer`）、`ForGroup`/`ForForce`；
- **玩家**：名称、颜色、队伍、联盟、资源、科技、单位数量、聊天、选择；
- **UI/表现**：对话框、任务、排行榜、多面板、飘字、特效、音效、图片、闪电、天气、计时器窗口；
- **平台接口**：`jass.japi` 的 Frame 系列、鼠标/键盘、md5 等常用接口；
- **宿主模块**：`jass.log`、`jass.runtime`、`jass.storm`（本地文件）、`jass.lni`（简化解析）、`ffi`（模拟 cdata + Win32 编码转换）、`lpeglabel`（纯 Lua LPeg 子集）、`jass.debug`、`jass.selector` 等；
- **Blizzard.j（jass.code）**：常用包装函数（`BJDebugMsg`、`PolledWait`、`GetTimeOfDay`、`CountUnitsInGroup`、`GetUnitsInRectAll` 等）。

运行结束后报告会给出 native 覆盖率；`--stubs` 会列出仍走“通用层”的函数，按调用次数排序，方便决定下一步补什么。
当前实现进度见 [docs/native-coverage.md](docs/native-coverage.md)（自动生成：3490 个注解函数中已实现约 58%，
其中 `jass.common` 约 87%；未覆盖的主要是 Blizzard.j 冷门包装、AI 函数和平台扩展接口）。

### 已知限制（与真实魔兽的差异）

- 句柄是 Lua **table 代理**（真实平台可能是 userdata/整数）：`type(handle)` 是 `table`，`tostring` 类似 `location:0x100018`；`GetHandleId` 返回模拟 id。
- 没有真实渲染、寻路、战斗结算、物编 SLK 数据、MPQ 读取和网络：这些 API 返回合理默认值并计入 stub 报告。
- `jass.slk` / `jass.lni` 只提供最小可用实现；`jass.message` 的鼠标/键盘接口返回 0。
- `lpeglabel` 是纯 Lua 的 LPeg 子集实现（支持常见构造器与捕获），不是完整 C 库；极端语法可能不兼容。
- `jass.ai`（common.ai 的 AI 脚本接口）暂未实现，仍走通用层。
- 随机数使用内置可复现 PRNG（`--seed`），与游戏引擎的随机序列不同。
- 游戏内一天默认 480 秒、开场时间 08:00，可用 `--day-length` 调整。
- 运行时是 64 位整数；若地图依赖 32 位整数溢出行为（`FourCC` 高位、`math.maxinteger`），结果可能不同。
- `--compat 5.1` 只提供 `unpack`/`bit`/`loadstring` 等常用 5.1 接口，`setfenv` 为无害降级（不真正切换函数环境）。

---

## 在脚本里做局段泄漏检查

`require 'sim'` 会拿到当前虚拟环境的助手：

| 接口                                                        | 说明                                                                |
| ----------------------------------------------------------- | ------------------------------------------------------------------- |
| `sim.tick(seconds)` / `sim.advance`                         | 推进虚拟时间                                                        |
| `sim.now()`                                                 | 当前虚拟时间                                                        |
| `sim.leakcheck(fn)`                                         | 执行 `fn` 并返回泄漏报告（`leak_count` / `leaks` / `heap_before`…） |
| `sim.assert_no_leak(report, opts)`                          | 有泄漏时抛错（`opts.include_pre` 连初始化阶段的一起算）             |
| `sim.snapshot()`                                            | 句柄快照（可自己做前后对比）                                        |
| `sim.player(i)`                                             | 玩家句柄                                                            |
| `sim.register_unit_type(id, {hp=..., hero=true, name=...})` | 告诉模拟器单位类型元信息                                            |
| `sim.messages()` / `sim.logs()` / `sim.output()`            | 捕获的消息/日志/print                                               |
| `sim.stubs(sortByCount)`                                    | 未实现 native 列表                                                  |
| `sim.errors()`                                              | 错误列表                                                            |
| `sim.fire_event(family, id, data)`                          | 手动触发事件（测试触发器用）                                        |

---

## 目录结构

```
run.cmd / run.lua           命令行入口
setup.cmd / setup.ps1       检查/安装 Lua 5.3 运行时
test.cmd / tests/           自测（核心用例 + tests/manual 模块全量自测 + 集成测试）
bin/                        lua53.exe + lua53.dll（Lua 5.3.5）
src/sim/
  handle.lua                句柄注册表（创建位置、GC 标记、销毁追踪）
  sched.lua                 虚拟时钟 + 协程线程（TriggerSleepAction）
  context.lua               世界状态、事件索引、触发器条件/动作
  leak.lua                  泄漏判定与报告
  object_types.lua          句柄对象类型注册表（unit/ability/item… 的默认工厂 + 泄漏分类）
  errors.lua                错误收集/去重
  report.lua                控制台/JSON/Markdown 报告
  api.lua                   注解函数表 + 通用层（未实现统计/返回默认值）
  globals.lua               import / jass / japi / log / 常量 / 全局函数
  compat.lua                --compat 5.1 兼容层
  natives/                  各 API 模块实现（common_*.lua / japi.lua / bj.lua）
  modules/                  jass.log/storm/lni/ffi 等宿主模块
data/
  api_db.lua                由 .meta 注解生成的函数/常量数据库（3490 函数、1237 常量）
  meta/                     注解源文件（来自 Lua-Frame .meta，可重新生成）
tools/
  gen_api.lua               重新生成 data/api_db.lua
  gen_coverage.lua          生成 docs/native-coverage.md
  lint.lua                  全项目语法检查
examples/                   干净/泄漏/错误/自动占位对象示例 + demo_map 多文件示例
docs/                       架构、泄漏指南、错误指南、覆盖情况、native 开发契约
```

---

## 扩展 native

```lua
-- src/sim/natives/myapi.lua
local H = require 'sim.check'
local R = {}
function R.install(ctx, api)
    api:impl('jass.common', 'MyNative', function(_, unit, value)
        local st = H.state(ctx, unit, 'unit', 'MyNative')
        st.custom = H.integer(value, 'MyNative')
        return true
    end)
end
return R
```

把文件名加进 `src/sim/natives/init.lua` 的 `MODULES` 列表即可。
详细契约见 [docs/native-module-contract.md](docs/native-module-contract.md)。

---

## 测试

```
test.cmd                 # 全部（66+ 用例：核心 61 + 各 native 模块集成自测 5）
test.cmd 泄漏            # 只跑名字包含“泄漏”的用例
```

- 核心用例：句柄/调度/触发器/单位组/玩家/哈希表/泄漏/错误/import/自动占位对象。
- 集成用例：`tests/manual/{units,ui,japi,bj}.lua` 是各 native 模块的全量自测脚本，
  `tests/test_integration.lua` 会把它们再跑一遍并断言 0 错误 / 0 泄漏。
- `bin\lua53.exe tools\lint.lua`：全项目 Lua 语法检查。
- `bin\lua53.exe tools\gen_api.lua`：从 `data/meta/` 重新生成 API 数据库。
- `bin\lua53.exe tools\gen_coverage.lua`：更新 docs/native-coverage.md。

更多文档：

- [docs/leak-guide.md](docs/leak-guide.md) — 泄漏报告逐项解释与排查手法
- [docs/error-guide.md](docs/error-guide.md) — 错误诊断与死循环排查
- [docs/architecture.md](docs/architecture.md) — 运行时/调度器/句柄/事件架构
- [docs/native-coverage.md](docs/native-coverage.md) — 已实现 native 一览
- [docs/native-module-contract.md](docs/native-module-contract.md) — 扩展 native 的契约

---

## 许可与致谢

- 本项目代码：MIT License（见 `LICENSE`）。
- 内置 Lua 5.3.5 解释器：LuaBinaries / Lua.org，MIT License（见 `THIRD_PARTY_NOTICES.md`）。
- `data/api_db.lua` 与 `data/meta/` 由图鉴注解生成，函数/常量命名与语义来自 Warcraft III 的
  common.j / Blizzard.j 及各对战平台 JAPI 文档；相关名称版权归 Blizzard Entertainment 及平台方所有。

