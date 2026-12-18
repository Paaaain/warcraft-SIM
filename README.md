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

:: 6) 看 SLK 驱动的自动战斗（--verbose 显示武器/护甲属性与战报）
run.cmd examples\battle.lua --time 60 --verbose

:: 7) 运行自己的地图脚本（例如用 w3x2lni 构建出来的地图 Lua）
run.cmd F:\MyMap\scripts\main.lua --path F:\MyMap\scripts --time 30 --stubs 20

:: 8) 跑自测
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

### w3x2lni LNI 模式工程（读取 `table/*.ini` 物编）

w3x2lni 的 LNI 模式把地图自定义物编写成只含差异的 `table/unit.ini`、`ability.ini`、
`item.ini`、`buff.ini`、`upgrade.ini`、`destructable.ini`、`doodad.ini`、`misc.ini`。
测试这类工程时用 `--map` 提供地图/项目路径，模拟器会把 `table/*.ini` 叠加到 1.27a SLK 基本库
（在 `--slk` 之后），并处理 `_parent` 继承、新对象 ID、数值与名称覆盖：

```bat
:: --map 指向含 table\ 的工程根目录；也接受 table 目录本身或 project\map 等 map 子目录
run.cmd F:\MyMap\project\scripts\main.lua --map F:\MyMap\project --time 30 --stubs 20
```

- 支持 `table` 下 7 类对象表 + `misc.ini`；缺失的 `.ini` 会跳过，只读存在的文件；
- 新单位（如 `[H005] _parent = "Hmkg"`）会继承父单位并注册进 `jass.slk` / `ctx.unit_types`，
  `CreateUnit` 与 `sim.combat` 直接使用覆盖后的 HP、攻击、护甲、攻速等；
- LNI 的 `HP`、`dmgplus1` 等会同步出 `realHP`、`mindmg1/maxdmg1/avgdmg1`；技能等级数组
  （`Cool`/`DataA`/`targs` 等）展开为 `Cool1/Cool2...`；
- LNI 配置兼容旧版 w3x2lni/YDWE 语义：`[root]` 字段提升到结果根表（`[.root]` 仍是普通嵌套节），
  重复的 `[[.args]]` / `[[...]]` 头追加为数组元素，其他 `[section]` 保持嵌套；
- 找不到 `table/*.ini` 或解析/继承失败会记录为加载错误（退出码 1），基础数据仍可读；
- 加载信息在 `sim.ctx.slk_info.lni`（`table_dir`、`files`、`groups`、`errors`）。

`--map-path` 与 `--lni-map` 是 `--map` 的别名。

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

> 注意：本地没有 MPQ 读取；`data/slk/` 已内置 Warcraft III 1.27a 默认 SLK 基本库（837 个单位及
> 物品/技能/杂项等，见 [data/slk/README.md](data/slk/README.md)），地图自定义物编可用 `--slk DIR`
> 或 w3x2lni LNI 模式的 `--map DIR`（读 `table/*.ini`）叠加覆盖。地形/W3E 等仍未实现，缺失的 API
> 返回默认值并计入 stub 报告，而不是让脚本崩溃。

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
| `--slk DIR`       | 额外 SLK 数据目录（`units/*.slk`、`misc.slk`；覆盖 `data/slk` 同名记录） |
| `--map DIR`       | w3x2lni LNI 模式地图路径（读取 `table/*.ini` 物编；叠加在 `--slk` 之后；别名 `--map-path` / `--lni-map`） |
| `--players N`     | 在线用户数（默认 4；其余非中立槽位为电脑，12..15 为中立玩家）          |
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

未实现的 native（2 种，调用 4 次）：
  jass.japi.SimAutoLocation              3 次  首次: E:/MyMap/scripts/ui.lua:12
  jass.japi.SimAutoUnit                  1 次  首次: E:/MyMap/scripts/ui.lua:30
```

- **调用位置 + traceback**：错误按“消息 + 位置 + 来源”去重，重复的计时器错误只占一条、显示次数。
- **触发来源**：`计时器#0x...`、`触发器#0x...`、事件条件、`ForGroup` 回调等，一眼看出是哪个回调出的错。
- **参数校验**：`GetUnitX(nil)` 会给出 `GetUnitX: 参数类型错误，期望 unit 句柄，实际 null/nil`，而不是内部崩掉。
- **事件上下文**：`GetTriggerUnit` / `GetTriggerPlayer` / `GetEventDamage` 等在等待（`TriggerSleepAction`）之后仍然有效。
- **未实现 native 统计**（`--stubs`）：3490 个注解 native 现已全部实现；若以后新增未实现的注解函数或
  脚本动态 `register_japi`，会记录首次调用位置和次数；
  返回值按注解类型处理——对象类型（unit/ability/item/location/…）会自动生成一个**可用的占位对象**
  （见下一节），枚举返回 `0`，数组返回空 table，数字/布尔/字符串返回 `0/false/""`。
- **死循环保护**：`--cpu-limit` / `--event-limit` 命中后报告“模拟事件数超过上限”，不会卡死。

打印输出用 `--verbose` 查看（`print` / `jass.log` / `DisplayTextToPlayer` / `BJDebugMsg` 都会被记录）。

---

## 未实现 native 的返回值：自动占位对象

`jass.common` / `jass.code` / `jass.japi` / `jass.ai` 的 3490 个注解函数现已全部有独立实现。
通用层仍然保留，用于以后新增的注解函数或脚本通过 `api:register_japi` 动态声明的未实现 native：
它不会返回 `nil` 让脚本在下一行崩掉，而是按**返回类型**自动生成一个可用的占位对象。

```lua
local sim = require 'sim'
local api = sim.ctx.api
api:register_japi([[
native SimAutoLocation takes nothing returns location
native SimAutoUnit takes nothing returns unit
]])
local japi = api.modules['jass.japi']
local loc = japi.SimAutoLocation()        -- 未实现，注解返回 location
print(tostring(loc), GetLocationX(loc))   -- location:0x100024  0.0
RemoveLocation(loc)                       -- 可以用标准 API 正常销毁

local u = japi.SimAutoUnit()              -- 未实现，注解返回 unit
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
  jass.japi.SimAutoLocation          -> location   调用 3 次，生成 2 个
  jass.japi.SimAutoUnit              -> unit       调用 1 次，生成 1 个
```

- `--count-synthetic`：把它们也计入泄漏退出码（严格模式：未实现 API 也算问题）；
- `sim.synthetic()`：脚本内查看本次自动生成了哪些对象；
- `sim.register_object_type('unit', function(ctx) ... end)`：覆盖某类型的默认工厂，让占位对象带上
  你需要的默认坐标/血量/所有者。

可以运行 `run.cmd examples\auto_objects.lua --time 0 --verbose` 查看完整效果
（示例用 `register_japi` 动态声明两个测试 native）。

---

## 支持范围

已实现（3490 / 3490 个注解 native 均有独立实现；模拟深度与限制见下文）：

- **触发器/事件**：`TriggerRegister*` 系列（单位事件、玩家事件、聊天、区域进入/离开、死亡、计时器到期、玩家/游戏状态阈值、单位进入范围、过滤单位事件、全局变量）、`And/Or/Not` 组合条件、条件、动作、`TriggerEvaluate/Execute`、`ExecuteFunc`、`TriggerSleepAction` 协程等待；
- **计时器**：单次/周期、暂停/恢复、剩余时间、回调内销毁；
- **单位/物品/可破坏物**：创建、位置、血量、所有者、命令、伤害、死亡事件、物品栏、技能等级；
- **单位组/玩家组/点/矩形/区域**：枚举、过滤回调（`GetFilterUnit`/`GetEnumUnit`/`GetFilterPlayer`）、`ForGroup`/`ForForce`；
- **玩家**：名称、颜色、队伍、联盟、资源、科技、单位数量、聊天、选择、观察者、税率、单位所有者转移、RemovePlayer；
- **世界/环境**：地形/通行/枯化、地形变形、战争迷雾状态、雾效、水体、天空/昼夜模型、doodad 动画、镜头噪声、音量组、商店库存、Preload、随机物编选择；
- **SLK 数据/战斗模拟**：`jass.slk` 解析 `data/slk` 内置的 Warcraft III 1.27a 默认 SLK 基本库（837 单位 + 物品/技能/buff/科技/可破坏物/doodad/misc，`--slk` 可叠加覆盖）；`CreateUnit` 自动读取 SLK 的 HP/名称/速度/攻击属性；`sim.combat` 提供基于 SLK 护甲、攻防类型、骰子伤害、攻速与射程的自动对战；
- **UI/表现**：对话框、任务、排行榜、多面板、飘字、特效、音效、图片、闪电、天气、计时器窗口；
- **地图/战役**：地图名/说明/标志、战役/任务/按钮、开始位置与优先级、DefeatCondition、版本/难度、作弊、AI 启动/暂停/命令状态记录；
- **平台接口**：`jass.japi` 全部 1159 个接口（Frame 系列、鼠标/键盘、md5、Dz 单位/技能/特效扩展等；UI/内存编辑类为状态建模或安全默认）；`frame` 已作为 `handle` 子类加入类型表，`Frame*/DzFrame*` 的帧句柄参数/返回值元数据使用 `frame`（索引、颜色、flag 等仍为 integer）；
- **宿主模块**：`jass.log`、`jass.runtime`、`jass.storm`（本地文件）、`jass.lni`（原生 `bin/lni.dll`，actboy168/lni 解析器 + `[root]`/经典重复数组兼容补丁）、`ffi`（模拟 cdata + Win32 编码转换）、`lpeglabel`（纯 Lua LPeg 子集）、`jass.debug`、`jass.selector` 等；
- **Blizzard.j（jass.code）**：全部 925 个包装函数（`BJDebugMsg`、`PolledWait`、Melee 初始化、排行榜/多面板/对话框/库存/镜头/声音包装等；多数转发 `jass.common` 或维护 `bj_` 全局，复杂 UI/电影等用合理简化）；
- **AI 脚本（jass.ai）**：全部 243 个 `common.ai` 函数（`ctx.ai` 状态建模：AI 启动/暂停、攻击波、建造顺序、船长、资源查询、显示文本等；不是真实战术 AI）。

运行结束后报告会给出 native 覆盖率；`--stubs` 会列出仍走“通用层”的函数，按调用次数排序，方便决定下一步补什么。
当前实现进度见 [docs/native-coverage.md](docs/native-coverage.md)（自动生成：3490 / 3490 个注解函数已全部有独立实现（100%）：
`jass.common` 1163/1163、`jass.code` 925/925、`jass.japi` 1159/1159、`jass.ai` 243/243）。
“有独立实现”不等于完整引擎等价，各模块的模拟深度与下一步质量提升见 [docs/gap-audit.md](docs/gap-audit.md)。

### 已知限制（与真实魔兽的差异）

- 句柄是 Lua **table 代理**（真实平台可能是 userdata/整数）：`type(handle)` 是 `table`，`tostring` 类似 `location:0x100018`；`GetHandleId` 返回模拟 id。
- 没有真实渲染、寻路、完整战斗引擎、MPQ 读取和网络；`data/slk` 是 1.27a 默认 SLK 基本库，战斗模拟是简化公式（无攻击前摇/弹道/闪避/暴击/寻路），未实现的 API 返回合理默认值并计入 stub 报告。
- `jass.slk` 读取 `data/slk` 的 1.27a 默认数据并保留未收录对象的宽松占位；`jass.lni` 由原生 `bin/lni.dll` 提供（完整 LNI 语法，含
  `<default>`、继承、嵌套节、长字符串，并兼容 `[root]` 根对象与经典重复 `[[...]]` 数组；仅在 DLL 缺失时退回简化解析）；`jass.message` 的鼠标/键盘接口返回 0。
- `lpeglabel` 是纯 Lua 的 LPeg 子集实现（支持常见构造器与捕获），不是完整 C 库；极端语法可能不兼容。
- `jass.ai` 已全部实现，但做的是简化状态层（攻击波、建造顺序、船长、资源、显示文本等），不执行真实战术 AI；
  `StartMeleeAI` / `StartCampaignAI` / `PauseCompAI` / `CommandAI` 只记录 AI 模式/状态。
- `jass.code` 的 Melee 初始化、电影、镜头、对话框等多为转发/简化状态（无渲染、无真实游戏初始化）；
  `jass.japi` 的 C 内存编辑、UI 渲染、Excel/BLP 等平台能力为状态建模或明确的安全默认值。
- 世界/环境与地图元数据接口大多只维护可查询的本地状态（无渲染、无 W3E/MPQ 数据）；具体默认值与差异见
  `src/sim/natives/common_world_ext.lua` 与 `common_meta_ext.lua` 文件头。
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
| `sim.combat.stats(unit)`                                    | 读取单位当前战斗属性（来自 SLK + 运行时生命/魔法）                  |
| `sim.combat.attack(attacker, target, opts)`                 | 立即攻击一次，按 SLK 算护甲/克制/伤害并走 `UnitDamageTarget`        |
| `sim.combat.duel(a, b, opts)`                               | 推进一场自动对战（接近/射程/攻速/死亡），返回 battle 对象           |

---

## SLK 数据与战斗模拟

`jass.slk` 由 `src/sim/modules/slk.lua` 解析 `data/slk/`（Warcraft III 1.27a 默认 SLK 基本库）：

- 单位：`unitbalance.slk`（HP/护甲/速度/费用等）+ `unitui.slk`（名称/模型/说明）+
  `unitweapons.slk`（射程/攻速/伤害骰子/攻防类型）+ `unitdata.slk`（种族/碰撞等）+
  `unitabilities.slk`（`abilList` / `heroAbilList`）按 ID 合并，共 837 个单位；
- 物品 273、技能 799、buff 237、科技 89、可破坏物 247、doodad 469，均为同版本默认数据；
- `misc.slk` 提供 283 项默认杂项数据，含 `Misc.DefenseArmor=0.06`、`Misc.DamageBonus*` 攻防倍率表等公式常量。

加载后，`require 'jass.slk'` 的 `unit[id]` 可直接读取（`id` 支持 `fourCC('hfoo')` 或 `'hfoo'`），
同时单位数据会在启动时写入 `ctx.unit_types`：`CreateUnit` 得到的 HP、名称、等级、速度、攻击范围等
自动来自 SLK。用 `--slk DIR` 可叠加自定义/地图导出的 SLK（同名字段覆盖 `data/slk` 默认基本库）。
来源、数量与格式说明见 [data/slk/README.md](data/slk/README.md)。

战斗模拟（`src/sim/combat.lua`）：

- `sim.combat.stats(unit)` 返回装备/数值快照：`hp`、`armor`、`armor_type`、`attack_min/max/avg`、
  `attack_cooldown`、`attack_range`、`attack_type`、`move_speed`、`has_attack` 等；
- `sim.combat.attack(a, b, {average=true, check_range=true})`：按 `dice/sides/dmgplus` 掷伤害（或期望值），
  乘 `DamageBonus*` 攻防类型倍率与 `DefenseArmor` 护甲减伤，再调用真实 `UnitDamageTarget`，
  因此 `EVENT_UNIT_DAMAGED`、`EVENT_UNIT_DEATH` 与触发器动作都会正常触发；
- `sim.combat.duel(a, b, {average=false, approach=true, tick=0.05, max_time=60, on_done=fn})`：
  用调度器让双方按 `spd` 接近、进入 `rangeN1` 后按 `cool1` 冷却出手，直到一方死亡或超时，
  返回的 battle 对象包含 `done / winner / loser / reason / attacks / log / damage_done`；
- 示例：`run.cmd examples\battle.lua --time 60 --verbose`（`footman` vs `grunt`，默认用期望伤害，结果稳定）。

注意：这是演示级战斗模拟，没有攻击前摇/弹道/闪避/暴击/命令队列/寻路；伤害骰子与护甲公式参考
1.27 常见规则。默认对象数据已是 1.27a SLK 基本库；地图自定义改动可通过 `--slk` 覆盖。

---

## 目录结构

```
run.cmd / run.lua           命令行入口
setup.cmd / setup.ps1       检查/安装 Lua 5.3 运行时
test.cmd / tests/           自测（核心用例 + tests/manual 模块全量自测 + 集成测试）
bin/                        lua53.exe + lua53.dll（Lua 5.3.5）+ lni.dll（原生 LNI）
src/sim/
  handle.lua                句柄注册表（创建位置、GC 标记、销毁追踪）
  sched.lua                 虚拟时钟 + 协程线程（TriggerSleepAction）
  context.lua               世界状态、事件索引、触发器条件/动作
  leak.lua                  泄漏判定与报告
  object_types.lua          句柄对象类型注册表（unit/ability/item… 的默认工厂 + 泄漏分类）
  errors.lua                错误收集/去重
  report.lua                控制台/JSON/Markdown 报告
  api.lua                   注解函数表 + 通用层（未实现统计/返回默认值）
  combat.lua                SLK 驱动的简化战斗模拟（attack / duel）
  globals.lua               import / jass / japi / log / 常量 / 全局函数
  compat.lua                --compat 5.1 兼容层
  natives/                  各 API 模块实现（common_*.lua / japi.lua / bj.lua）
  modules/                  jass.log/storm/lni/slk/ffi 等宿主模块（slk.lua = SYLK 解析/合并；
                            lni_objects.lua = w3x2lni LNI table/*.ini 物编叠加）
data/
  api_db.lua                由 .meta 注解生成的函数/常量数据库（3490 函数、1237 常量）
  meta/                     注解源文件（来自 Lua-Frame .meta，可重新生成）
  slk/                      Warcraft III 1.27a 默认 SLK 基本库（units/、doodads/、misc.slk）
tools/
  gen_api.lua               重新生成 data/api_db.lua
  gen_coverage.lua          生成 docs/native-coverage.md
  lint.lua                  全项目语法检查
examples/                   干净/泄漏/错误/自动占位对象/战斗模拟示例 + demo_map 多文件示例
docs/                       架构、泄漏指南、错误指南、覆盖情况、查漏补缺审计、native 开发契约
third_party/lni/            vendored actboy168/lni 源码与许可证（bin/lni.dll 的来源）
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
test.cmd                 # 全部（250 用例：核心/扩展 + code/japi/ai 补充用例 + 模块集成自测）
test.cmd 泄漏            # 只跑名字包含“泄漏”的用例
```

- 核心用例：句柄/调度/触发器/单位组/玩家/哈希表/泄漏/错误/import/自动占位对象；
  扩展用例另覆盖 boolexpr/事件阈值/进入范围/变量事件、世界环境与库存、地图/玩家元数据、存档辅助和四模块覆盖守卫。
- SLK/战斗用例：`test_slk.lua`（SYLK 解析/合并/自动属性）与 `test_combat.lua`（伤害公式/事件/自动对战）。
- LNI 物编用例：`test_lni_objects.lua`（`--map` 读取 `table/*.ini`、`_parent` 继承、新对象、
  misc/技能数组覆盖与错误路径；fixture 在 `tests/fixtures/lni_map/`）。
- LNI 解析用例：`test_lni.lua`（原生 C 解析器；`[root]` 根对象、重复 `[[.arg]]`/`[[A]]` 数组、
  普通 `[*]` 嵌套、`[.root]` 嵌套、`<default>`/继承/长字符串与错误行号）。
- 帧句柄用例：`test_frame_handle.lua`（`types.frame.super == "handle"`、Frame/DzFrame 签名、
  句柄父子/查找/销毁与命令按钮子控件按 frame 句柄缓存）。
- native 全覆盖用例：`test_code_ext_a/b.lua`（Blizzard.j 包装/Melee/排行榜/对话框/存档句柄等）、
  `test_japi_unit_ext.lua` + `test_japi_misc_ext.lua`（单位/技能字段、buff、位/字符串、EffectGroup、
  XLSX、队列/定时器等）与 `test_ai.lua`（AI 状态/建造/攻击波/船长/命令队列），共 95 个新增用例；
  `test_common_coverage.lua` 断言四模块 `3490/3490` 全部独立实现。
- 集成用例：`tests/manual/{units,ui,japi,bj}.lua` 是各 native 模块的全量自测脚本，
  `tests/test_integration.lua` 会把它们再跑一遍并断言 0 错误 / 0 泄漏。
- `bin\lua53.exe tools\lint.lua`：全项目 Lua 语法检查。
- `bin\lua53.exe tools\gen_api.lua`：从 `data/meta/` 重新生成 API 数据库。
- `bin\lua53.exe tools\gen_coverage.lua`：更新 docs/native-coverage.md。

更多文档：

- [docs/leak-guide.md](docs/leak-guide.md) — 泄漏报告逐项解释与排查手法
- [docs/error-guide.md](docs/error-guide.md) — 错误诊断与死循环排查
- [docs/architecture.md](docs/architecture.md) — 运行时/调度器/句柄/事件架构
- [docs/native-coverage.md](docs/native-coverage.md) — 已实现 / 未实现 native 全量清单
- [docs/gap-audit.md](docs/gap-audit.md) — 查漏补缺审计与下一批可制作项
- [docs/native-module-contract.md](docs/native-module-contract.md) — 扩展 native 的契约

---

## 许可与致谢

- 本项目代码：MIT License（见 `LICENSE`）。
- 内置 Lua 5.3.5 解释器：LuaBinaries / Lua.org，MIT License（见 `THIRD_PARTY_NOTICES.md`）。
- `data/api_db.lua` 与 `data/meta/` 由图鉴注解生成，函数/常量命名与语义来自 Warcraft III 的
  common.j / Blizzard.j 及各对战平台 JAPI 文档；相关名称版权归 Blizzard Entertainment 及平台方所有。
