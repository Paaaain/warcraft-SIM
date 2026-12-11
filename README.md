# sim — 魔兽争霸 III Lua 脚本本地虚拟环境

把 `.meta/client` 里的**纯注解定义**（3554 个函数、1900+ 常量、95 个句柄类）变成可以真正运行的
Lua 虚拟运行时，用于：

- 不启动游戏就能跑地图 Lua 脚本（定时器、触发器、事件、单位、单位组、哈希表、UI、帧……）；
- **句柄泄漏检查**：记录每个句柄的创建位置、销毁、引用计数，导出按类型统计的报告。

运行载体是纯 Lua 5.4（`sim\setup.ps1` 会自动下载官方 LuaBinaries 的 `lua54.exe`），
不需要 C/C++ 编译器。

---

## 快速开始

```bat
:: 1) 下载 Lua 运行时（只做一次；已存在则跳过）
sim\setup.cmd

:: 2) 跑一个干净的示例（所有句柄都正确释放，退出码 0）
sim\run.cmd sim\examples\clean.lua --time 3

:: 3) 跑一个故意泄漏的示例（退出码 1，报告里能看到 6 个泄漏）
sim\run.cmd sim\examples\leak.lua --time 1

:: 4) 运行自测
sim\test.cmd
```

被测脚本就是普通的地图 Lua 文件，可以直接 `require 'jass.common'`、`import ".module"`。

---

## 命令行

```
sim\run.cmd <脚本.lua> [选项]
```

| 选项                   | 说明                                                                |
| ---------------------- | ------------------------------------------------------------------- |
| `--time N`             | 脚本加载后推进 N 虚拟秒（默认 0）                                   |
| `--sample N`           | 每 N 秒采样一次瞬时句柄总数，打印增长趋势（判断“是否持续增长”）     |
| `--warmup N`           | 先把仿真推进 N 秒，再以“稳定后”的状态作为泄漏基线（忽略初始化噪音） |
| `--leak` / `--no-leak` | 是否输出句柄报告（默认输出）                                        |
| `--no-strict`          | 有泄漏时也返回 0（默认有泄漏返回 1）                                |
| `--json FILE`          | 导出 JSON 报告                                                      |
| `--md FILE`            | 导出 Markdown 报告                                                  |
| `--ignore a,b`         | 忽略指定句柄类型（如 `unit,item`）                                  |
| `--stubs [N]`          | 列出走到“通用层”的函数（默认前 30），用于决定下一步补哪些实现       |
| `--call NAME`          | 运行结束后调用全局函数（如 `main`）                                 |
| `--seed N`             | 随机种子（`GetRandomInt` 等）                                       |
| `--data DIR`           | 数据目录（`storm` 文件、日志），默认 `sim\.data`                    |
| `--fixtures DIR`       | 只读数据目录；`storm.load` 在 `--data` 找不到文件时回退到这里       |
| `--path DIR`           | 追加 `package.path` 搜索目录（可重复；用于地图的 `core/` 等模块根） |
| `--players N`          | 在线玩家数量（默认 4），其余玩家槽位为电脑/空槽                     |
| `--jass-root DIR`      | `.j` 文件根目录（默认 `Jass/`）                                     |
| `--jass-strict`        | 只使用 `.j` 声明（默认）                                            |
| `--no-jass-strict`     | 叠加 `.meta` 生成数据作为补充                                       |
| `--verbose`            | 打印 `DisplayTextToPlayer` / 日志输出                               |
| `--no-trace`           | 不记录句柄创建栈（更快，但泄漏报告没有位置信息）                    |

退出码：`0` 正常；`1` 有泄漏/运行错误（`--strict`）；`2` 用法或环境初始化失败。

---

## JASS 源码（.j）驱动注册

`jass.common` / `jass.code` / `jass.japi` 的函数签名不再写死在 sim 源码里，而是从 `.j` 文件读取：

| 来源                      | 注册到        | 规则                                   |
| ------------------------- | ------------- | -------------------------------------- |
| `Jass/Base/Common.j`      | `jass.common` | 所有 `native` / `constant native`      |
| `Jass/Base/Blizzard.j` 等 | `jass.code`   | 所有 `function`                        |
| `Jass/Japi/*.j`           | `jass.japi`   | 只取 `native` / `constant native` 部分 |

- 解析器是 [jass_source.lua](src/sim/jass_source.lua)；
  `register_japi(text)` 复用同一个解析器，因此地图里写的 native 声明与 `.j` 文件行为一致。
- 平台接口同时支持 `DzXxx` 与 `Xxx` 两种写法：`.j` 只声明 `DzXxx` 时，`japi.Xxx` 会自动回退。
- 默认 `--jass-strict`：只使用 `.j` 声明。`.j` 较旧时可用 `--no-jass-strict` 叠加 `.meta`；
  也可运行 [gen_jass_compat.lua](tools/gen_jass_compat.lua) 生成 `DbCompat.j` 补齐缺少的新补丁函数。
- `Jass/Japi/SimCompat.j` 声明 sim 提供语义、但标准 `.j` 中没有的 native（如 `GetTriggerEvent`）；
  真实行为在 `src/sim/natives_japi.lua` 中实现。

---

## 调试 `packs\scripts`（地图工程，可选）

地图工程一般不是一个单文件，而是带 `core/`、`配置/`、`系统/` 等目录的模块树。把入口脚本交给 sim 即可：

```bat
run.cmd packs\scripts\init.lua --warmup 35 --time 60 --sample 10 ^
        --fixtures stubs\mapdata --no-strict
```

- `Sim.load` 会自动把脚本目录、脚本目录下的 `core/`、以及上一级目录加入 `package.path`，
  因此 `require 'core.xxx'`、`require 'util.xxx'`、`require 'scripts.core.xxx'` 都能解析。
- Windows 上标准 Lua 的 `fopen` 使用 ANSI 代码页，中文模块名（`require '配置'`）默认打不开。
  sim 内置了一个 `package.searchers`，会按 `src/sim/pathmap.lua` 把 UTF-8 路径转成当前代码页字节。
  如果地图新增了中文文件名，用 `tools\gen_pathmap.ps1` 重新生成映射表。
- `stubs/` 提供地图构建期生成物的本地替代：
    - `stubs/symbol/*`：`symbol.unit/item/rect/ability/spellbook/orderSkill`（名称 ↔ FourCC、ID 池、预设区域）；
    - `stubs/libxl/excel.lua`：最小 `state.xlsx`（成长属性），其它表返回 nil（地图走“未找到数据表”分支）；
    - `stubs/mapdata/`：最小 `.iniconfig` / `config.lni`，让配置、模式选择能启动。
      真实数据存在时应优先使用真实数据；这些桩只用于在没有 MPQ/Excel 的环境里跑通逻辑。
- 默认只把前 4 个玩家槽设为在线；`--players N` 可调整。

---

## 泄漏报告怎么看

```
类型             之前   结束   增量  判定
location                0        1       +1  泄漏
unit                    0        1       +1  世界对象(增加)

未销毁句柄明细 (1):
  [location] 0x100018  CreateLocation  创建于 sim\examples\leak.lua:11
```

判定规则（`sim/src/sim/handle.lua`）：

- **transient（瞬时句柄）**：`location`、`group`、`force`、`rect`、`region`、`boolexpr`、
  `conditionfunc`、`filterfunc`、`trigger`、`triggeraction`、`triggercondition`、`timer`、
  `timerdialog`、`dialog`、`button`、`quest`、`questitem`、`effect`、`texttag`、`sound`、
  `lightning`、`image`、`ubersplat`、`fogmodifier`、`weathereffect`、`trackable`、
  `leaderboard`、`multiboard`、`multiboarditem`、`frame`、`texture`、`fontstring` …
  → **结束时仍存活就是泄漏**。
- **persistent（世界对象）**：`unit`、`item`、`destructable`、`player`、`ability`、
  `hashtable`、`gamecache` → 存活是正常的，只作为“世界对象增加”提示（`--ignore` 可隐藏）。
- **GC 回收标记**：明细里带 `(Lua已回收)` 的句柄表示 Lua 侧引用已经消失但从未 `Destroy*`，
  就是典型的“局部变量没销毁”型泄漏；基线之前就已存在的这类句柄会单独列在
  “基线之前就已泄漏的句柄”里（仅供参考，不计入退出码，可用
  `sim.assert_no_leak(rep, {include_pre=true})` 把它也算进来）。
- **使用问题**：`double_destroy`（重复销毁）、`use_after_destroy`（销毁后使用）、
  `ref_underflow`（引用计数下溢）。
- **Lua 堆**：报告最后一行是 Lua 侧内存变化（`sim.leakcheck` 会在前后各做一次
  `collectgarbage`），大量未释放的 table / 字符串会表现为持续增长。

> `hashtable` / `gamecache` 按世界对象处理：引擎里 `FlushParentHashtable` 只是清数据、
> 不会释放句柄，所以这类全局单例不该被误报成泄漏。

如果要看“后台循环里是否每秒都在漏”，用采样模式：

```bat
sim\run.cmd my_test.lua --time 30 --sample 2
```

```
===== 句柄采样（瞬时句柄总数）=====
  t=  2.00s  total=9  group=4 timer=5
  t=  4.00s  total=11  group=6 timer=5
  趋势: +2（9 -> 11）  <- 持续增长，疑似泄漏
```

---

## 在测试脚本里做局段泄漏检查

`require 'sim'` 会拿到绑定到当前虚拟环境的助手模块：

```lua
local sim  = require 'sim'
local jass = require 'jass.common'

-- 只检查这段代码前后的句柄增量
local report = sim.leakcheck(function()
    local u   = jass.CreateUnit(jass.Player(0), 0x48666F6F, 0, 0, 0)
    local loc = jass.GetUnitLoc(u)        -- 忘了 RemoveLocation
end)

sim.assert_no_leak(report)                 -- 抛错并打印创建位置
```

常用接口：

| 接口                                                                     | 说明                                                                 |
| ------------------------------------------------------------------------ | -------------------------------------------------------------------- |
| `sim.tick(seconds)`                                                      | 推进虚拟时间（触发定时器/触发器/协程）                               |
| `sim.now()`                                                              | 当前虚拟时间                                                         |
| `sim.leakcheck(fn)` / `sim.leakcheck(seconds, fn)`                       | 局段泄漏检查，返回报告表                                             |
| `sim.assert_no_leak(rep, {include_gc=true})`                             | 有泄漏则抛错                                                         |
| `sim.snapshot()` / `sim.diff(a, b)`                                      | 手动取快照与差异                                                     |
| `sim.unit(typeId, playerIndex, x, y, face)`                              | 直接造单位                                                           |
| `sim.register_unit_type(typeId, {hero=true, max_life=800, name='英雄'})` | 教仿真器认识单位类型（影响 `IsUnitType`、血量上限、`selector.hero`） |
| `sim.chat(playerIndex, text)`                                            | 模拟聊天事件                                                         |
| `sim.click_dialog(dialog, index)`                                        | 模拟点击对话框按钮                                                   |
| `sim.messages()` / `sim.last_message()`                                  | `DisplayTextToPlayer` / `post_message` 记录                          |
| `sim.stubs()`                                                            | 当前走了通用层的函数列表                                             |
| `sim.errors()`                                                           | 运行期错误（协程里的异常也会被捕获）                                 |
| `sim.input`                                                              | 鼠标/按键状态（japi 的 `DzGetMouseX` 等读它）                        |

---

## 目录结构

```
sim\
  setup.ps1 / setup.cmd         下载并校验 Lua 5.4 运行时
  bin\lua54.exe, lua54.dll      运行时（由 setup 下载）
  run.cmd / run.lua             命令行入口
  test.cmd                      自测入口
  src\sim\
    context.lua                 装配上下文：模块表、属性记忆、子系统
    handle.lua                  句柄注册表 / 引用计数 / 泄漏判定
    leak.lua                    快照、差异、报告（控制台 / JSON / Markdown）
    scheduler.lua               虚拟时钟、定时器堆、协程（TriggerSleepAction）
    world.lua                   玩家 / 单位 / 物品 / 可破坏物 / 状态
    geometry.lua                点 / 矩形 / 区域 + 进入离开事件
    events.lua                  触发器、事件分发、事件响应栈
    store.lua                   哈希表 / 游戏缓存
    ui.lua                      对话框 / 任务 / 排行榜 / 多面板 / 计时窗口
    frames.lua                  japi 帧注册（帧泄漏检测）
    natives_common.lua          jass.common 真实语义
    natives_bj.lua              jass.code（BJ）真实语义
    natives_ai.lua              jass.ai
    natives_japi.lua            jass.japi（DZ/KK/YY/Merkava/Blizzard）
    extras.lua                  debug/log/console/storm/lni/slk/selector/hook/
                                globals/message/ffi/lpeglabel/yasio/network/snapshot
    bignum.lua                  纯 Lua 大整数 + SHA-1
    lpeg_sim.lua                lpeglabel 子集
    yasio_sim.lua               进程内回环网络
    generic.lua                 类型驱动的通用兜底层
    globals.lua                 _G.PATH / import / register_japi / post_message
    init.lua                    启动、加载脚本、报告（`require 'sim'` 的助手也在这里）
    pathmap.lua                 UTF-8 -> Windows ANSI 路径映射（gen_pathmap.ps1 生成）
    jass_source.lua             解析 Jass/Base、Jass/Japi 下的 .j 声明
  tools\gen.lua                 从 .meta 生成 API 数据库
  tools\gen_jass_compat.lua     从 .meta 生成 Jass/Base、Jass/Japi 的 DbCompat.j
  tools\gen_pathmap.ps1         从 packs\scripts 的文件名生成 pathmap.lua
  gen\api_db.lua, constants.lua, types.lua   生成结果（勿手改）
  Jass\Base\*.j                 标准库（Common.j / Blizzard.j / Cheats.j / DbCompat.j）
  Jass\Japi\*.j                 平台 native（含 DbCompat.j / SimCompat.j）
  stubs\                        地图构建期生成物的本地替代（symbol / libxl / LNI 数据）
  tests\                        自测（104 个用例）
  examples\                     clean.lua / leak.lua
```

---

## 工作原理

### 1. 生成器：把注解变成数据

```bat
sim\bin\lua54.exe sim\tools\gen.lua           :: 重新生成
sim\bin\lua54.exe sim\tools\gen.lua --check   :: 校验是否与 .meta 不同步（CI 用）
```

- 解析 `---@param` / `---@return` / `---@field` / `function mod.Name(...) end`；
- 常量按表达式**真正求值**：
  `@ ConvertRace(1)` → `1`、`@ 'Hamg'` → `0x48616D67`、`@ bj_PI/180.0` → `0.01745…`、
  `@ 8192*2` → `16384`、`@ COPTER` → 引用已有常量；`@ CreateGroup()` 这类初始化表达式
  留到运行时执行，生成真实的 group 句柄；
- 输出 `gen/api_db.lua`（3554 个函数签名 + 3 个类级构造器）、`gen/constants.lua`（1901 个常量）、
  `gen/types.lua`（句柄继承链）。

> `jass.common` / `jass.code` / `jass.japi` 的函数签名在启动时会以 `Jass/Base`、`Jass/Japi`
> 下的 `.j` 文件为准（默认 strict；`--no-jass-strict` 时再叠加 `.meta` 生成数据）。

### 2. 三层分发

每个模块表的 `__index` 依次尝试：

1. **常量**（`jass.common.RACE_HUMAN`）；
2. **语义层**（`ctx.semantic[module][name]`，手写的真实行为）；
3. **通用层**（`generic.lua`，按签名给默认值）。

所以**任何声明过的函数都能调用**，不会出现 `attempt to call a nil value`。

通用层的规则：

- `Convert*(n)` → 原样返回 `n`（JASS 的枚举句柄本来就是整数）；
- `Destroy*(h)` / `Release*(h)` → 释放句柄；
- `SetXxx(obj, v)` / `GetXxx(obj)` → 属性记忆（会自动对齐 `DzFrameSetText` / `DzFrameGetText`）；
- 其它 → 按声明（`.j` 或 `.meta`）的返回类型给默认值，返回对象类型时分配**真实句柄**（因此也能被泄漏检测统计）；
- `jass.code` 里形如 `KillUnitBJ` 且 `jass.common` 有同参数个数的 `KillUnit` 时自动委托。

### 3. 句柄与泄漏

- 对象句柄是带 `__gc` 终结器的包装，因此“Lua 已回收但从未销毁”可以被捕获；
- 每个句柄记录创建位置（`debug.getinfo` 跳过 sim 自身帧，直接指向你的脚本行号）；
- `jass.debug` 的 `handlecount / handlemax / handledef / h2i / i2h / handle_ref / handle_unref` 都是真实实现。

### 4. 时间与协程

`ctx.sched` 是虚拟时钟：定时器、`TriggerRegisterTimerEvent`、`TriggerSleepAction`、
`PolledWait`、`ai.Sleep`、`console.read`、`network` 更新回调都由它驱动。
触发器动作在协程里执行，所以 `TriggerSleepAction` 会真正“挂起当前执行流”，
事件响应（`GetTriggerUnit` 等）按协程隔离，嵌套触发不会串味。

---

## 已实现的语义（重点）

- **单位**：创建/移除/击杀、坐标与朝向、生命/魔法、`IsUnitType` 标志、技能增删与等级、
  物品栏、命令（含 `GetOrderPointX` 等事件响应）、伤害事件（`GetEventDamage`）、
  团队与联盟、玩家状态（金币/木材/人口）。
- **事件**：死亡、被攻击/伤害、命令、进入/离开区域、单位进入范围、聊天（精确/前缀）、
  对话框点击、玩家状态、单位状态、游戏状态（时间）、计时器、单位/游戏变量、追踪物。
- **单位组**：范围内/矩形/按玩家/按类型/当前选中枚举、过滤条件、`ForGroup`/`GetEnumUnit`、
  `FirstOfGroup`、合并与随机取。
- **UI**：对话框按钮、任务与任务项、排行榜、多面板项目（必须 `MultiboardReleaseItem`）、
  计时窗口、文本标签、特效、闪电、图像、地表贴图、迷雾、天气、追踪物。
- **存储**：哈希表（整数/字符串/句柄键相互隔离、child/parent flush）、游戏缓存、BJ 存档包装。
- **japi / Frame**：`CreateFrame` 系列返回**值句柄**，参与泄漏检测，
  `DestroyFrame` 会级联销毁子帧；`DzFrameSet*/Get*` 走属性记忆。

---

## 能力边界（重要）

| 项目                                     | 说明                                                                                                               |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| 渲染 / 音频 / 真实网络                   | 不实现。`yasio` 是进程内回环（写入的数据在下一次 dispatch 作为收到的包），足以驱动封包/解包逻辑                    |
| `ffi`                                    | 只记录 `cdef` 并提供安全桩：`new/sizeof/typeof/cast/load` 可调用，真实 C 调用返回 0（`cfg.ffi_strict` 可改为抛错） |
| `lpeglabel`                              | 支持 `P/S/R/C/Ct/Cc/Cp/Cg/Cb/B`、运算符与 `match`；语法（grammar）、`Carg/Cmt/Cs/Cf` 会明确报错                    |
| `storm`                                  | 文件读写在 `--data` 目录下（绝对路径直接放行）；读不到时回退 `--fixtures`                                          |
| 时间                                     | 虚拟时间，与真实帧率无关；周期定时器不会丢帧                                                                       |
| 中文模块名 / 路径                        | Windows 下自动按代码页转换（`src/sim/pathmap.lua`）；新增文件名需重新生成映射表                                    |
| 平台数据（SLK / Excel）                  | 没有真实数据时按空记录处理；`stubs/` 提供最小替代，用于跑通逻辑而非还原数值                                        |
| Lua 版本                                 | 5.4（地图运行时可能是 5.3/LuaJIT 变体，`ffi` 已按桩处理）                                                          |
| `hashtable`                              | 归入世界对象：引擎里没有销毁语义，报告不把它算作泄漏                                                               |
| `Class` 库（`.meta/native/class.d.lua`） | 属于地图侧库，不在 `.meta/client` 范围内，未实现                                                                   |

---

## 如何补一个真实实现

跑一次 `--stubs` 看看你的脚本用到哪些通用层函数，然后：

```lua
-- sim/src/sim/natives_common.lua 里，M 是 jass.common 的语义表
d('SetUnitFacingTimed', function(u, facing, duration)
    local data = ctx:unit(u)
    if data then data.facing = facing end
end)
```

- `jass.code`（BJ）→ `sim/src/sim/natives_bj.lua`
- `jass.ai` → `sim/src/sim/natives_ai.lua`
- `jass.japi` / UI → `sim/src/sim/natives_japi.lua`
- 需要新句柄类型：在 `handle.lua` 的 `TRANSIENT` / `PERSISTENT` 里登记

补完跑 `sim\test.cmd`，再补一个用例到 `sim/tests/test_*.lua`。

---

## 维护

- 修改 `.meta` 后执行 `sim\bin\lua54.exe sim\tools\gen.lua`（或 `--check` 验证没跑偏）；
- 修改 `.meta` 后同时执行 `sim\bin\lua54.exe sim\tools\gen_jass_compat.lua`，
  重新生成 `Jass/Base/DbCompat.j`、`Jass/Japi/DbCompat.j`；
- 新增/修改 `Jass/Base`、`Jass/Japi` 下的 `.j` 文件后无需改 sim 源码，启动时会自动解析；
- `sim\.data` 是运行时数据目录（日志、strom 文件、测试产物），可随时删除。
