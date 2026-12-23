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

:: 6) 看 LNI 物编驱动的自动战斗（--verbose 显示武器/护甲属性与战报）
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

## 作为通用 AI Skill 使用

本仓库根目录自带 [`SKILL.md`](SKILL.md)，整个目录就是一个可移植的 Agent Skill：把**完整项目目录**
（不要只复制 `SKILL.md`）放到任意魔兽地图仓库的 `.github\skills\warcraft-sim\`，AI 即可依据
该文件在项目内调用 SIM、编写一次性检查脚本并根据报告修复/验证。也可以用内置安装器：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<SIM>\tools\install_skill.ps1" -TargetProject "<地图仓库>" -Force
```

Skill 资料：

- [`SKILL.md`](SKILL.md) — AI 触发场景、标准工作流、命令速查与必须遵守的边界；
- [`references/recipes.md`](references/recipes.md) — 常见命令与 `sim` 断言脚本模板；
- [`references/boundaries.md`](references/boundaries.md) — 能力/非能力对照表和不可过度承诺项；
- [`tools/install_skill.ps1`](tools/install_skill.ps1) — 复制运行时到地图工程的安装器。

**明确边界**：SIM 只是在 Windows 上运行的离线 Lua 状态模拟器，**不是 Warcraft III 引擎**，
不读取 MPQ/W3X/W3M 压缩包，不负责打包/渲染/音频/寻路/联机同步；LNI 物编、JASS 初始化、
宿主库和平台 API 都有明确的状态建模/占位边界（见 [`docs/jass-dependencies.md`](docs/jass-dependencies.md)
与 [`references/boundaries.md`](references/boundaries.md)）。SIM 通过只是离线回归证据，
不能替代真实游戏内验证，也不会在技能使用过程中自动提交/推送或修改无关文件。

---

## 跑真实地图工程

### 用 w3x2lni 构建出来的地图 Lua

```bat
:: 从 w3x 里取出 war3map.lua，或者直接指向构建目录里的入口
run.cmd F:\MyMap\build\scripts\war3map.lua --path F:\MyMap\build\scripts --time 30 --sample 2
```

### 地图物编：基础 `data/lni` 与地图 `table/*.ini`（地图优先）

`jass.slk` 与 YDWE 原理一致：**基础对象表全部从 `data/lni/Custom/*.ini` 读取，不读取或写入任何 `*.slk` 文件**。`unit.ini`、`item.ini`、`ability.ini`、`buff.ini`、`upgrade.ini`、`destructable.ini`、`doodad.ini` 与 `misc.ini` 均按 LNI INI 解析，运行时不再带原生 SLK 解析器。基础记录保留 data/lni 的原始小写字段和数组（如 `cool[1]`、`dataa[2]`、本地化 `name`、内部 `_name`），并保留旧字段名兼容读取（`HP`→`hp`、`Cool1`→`cool[1]`、`misc.Misc.DefenseArmor`→`misc.Misc.defensearmor`）。

**覆盖优先级（低→高）**：`data/lni/Custom` 基础 INI → `--slk DIR`（额外 LNI 覆盖目录，文件布局同 `data/lni/Custom`）→ `--map DIR` 的地图 `table/*.ini`。地图物编始终采用最高优先级，只覆盖它实际提供的字段，其余继承基础或低优先级数据。`lni_data_dir` 配置可改为 `data/lni/Melee`（或指向 `data/lni` 根目录，此时默认选择 `Custom`）。

加载信息：`ctx.slk_info.base_dir`、`dirs`、`files`（全部为实际读取的 `.ini`）、`backend = "lni"`、`lni`（地图覆盖信息）与 `slk_override`（额外覆盖信息）。地图新对象继承与单位战斗属性重算逻辑保持不变。

同一工程中的 `war3map.j` 也会被 `jass.globals` 自动发现并解释（`map/war3map.j` 或工程根下的 `war3map.j`）：读取 `globals ... endglobals` 声明，并从真实入口 `main` 开始执行初始化（按引擎顺序先调用 `config`）。也可用 `--war3map-j FILE` 显式指定文件。

#### w3x2lni LNI 模式工程（读取 `table/*.ini` 物编）

w3x2lni 的 LNI 模式把地图自定义物编写成只含差异的 `table/unit.ini`、`ability.ini`、
`item.ini`、`buff.ini`、`upgrade.ini`、`destructable.ini`、`doodad.ini`、`misc.ini`。
测试这类工程时用 `--map` 提供地图/项目路径，模拟器会把 `table/*.ini` 叠加到 data/lni 的 INI 基本库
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
- 找不到 `table/*.ini` 或 LNI 解析/继承失败会记录加载错误（退出码 1），基础数据仍可读；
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

> 注意：本地没有 MPQ 读取；`data/lni/Custom/` 已包含 Warcraft III 的 LNI 基础物编（836 个单位及
> 物品/技能/杂项等，见 [data/lni/README.md](data/lni/README.md)），地图自定义物编可用 `--map DIR`
>（读 LNI `table/*.ini`）叠加覆盖，`--slk DIR` 也可追加 INI 覆盖目录。地形/W3E 等仍未实现，缺失的 API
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
| `--lni-data DIR`  | 基础 LNI 物编目录（默认 `data/lni/Custom`；可指向 `data/lni` 或 `Melee`） |
| `--slk DIR`       | 额外 LNI 覆盖目录（`unit.ini` 等；覆盖 data/lni 基础记录，低于地图物编） |
| `--map DIR`       | 地图/项目路径（读取 `table/*.ini` 物编；叠加在 `--slk` 之后，最高优先级；别名 `--map-path` / `--lni-map`） |
| `--war3map-j FILE` | 指定 `jass.globals` 读取的 `war3map.j`（默认从 `--map`/脚本/`--path` 目录自动查找） |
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

### `jass.debug.gchash` 与固定遍历顺序

`require 'jass.debug'.gchash(tbl, hash)` 可以为 table 绑定一个整数哈希，避免 `pairs` 的顺序因对象地址不同而变化：

```lua
local dbg = require 'jass.debug'
local entries = {}
for i = 1, 10 do
    local key = { id = i }
    dbg.gchash(key, i) -- 按稳定哈希排序 table 键
    entries[key] = i
end
for key in pairs(entries) do
    print(key.id) -- 每次都按 key 的 gchash 升序输出
end
```

- 标记表作为**其他表的键**时，外层表的 `pairs`/`next` 按标记表的 gchash 升序排列；相同哈希按首次绑定次序排列。
- 标记表**自身**的 `pairs`/`next` 也会固定（数值、字符串、布尔等键有稳定的类型/字典序），无需为了稳定顺序再包一层排序。
- 未标记且不含标记 table 键的普通表仍直接使用原始 `pairs`/`next`；table 的 `__pairs` 元方法优先于本机制。
- gchash 按无符号 32 位整数处理，负数会规范化；重复调用会更新哈希。它是本地 SIM 的纯 Lua 迭代包装，不改变表的底层布局，C 库内部的 `lua_next` 也不在包装范围内。

### `jass.debug` 的句柄调试接口

- `h2i(handle)` / `i2h(id)`：在 `runtime.handle_level ~= 0` 时完成句柄代理与整数 ID 的往返；未知 ID 返回 `nil`，无效句柄转整数返回 `0`。SIM 的句柄代理本身仍是 table，但在 level 0 下 `h2i` / `i2h` 也兼容原始整数。
- `handle_ref(handle)` / `handle_unref(handle)`：手动增减句柄的显式引用计数，适用于 `runtime.handle_level == 0` 的脚本；计数保存在句柄记录的 `rec.refcount`（可用 `ctx.handle:ref_count(handle)` 查询），独立于句柄存活数量，不阻止 `Destroy*`，也不会影响泄漏判定。计数不会低于 0，无效句柄会被安全忽略。
- `handlemax()`：当前已分配的最大句柄 ID，销毁不会回退该值。
- `handlecount()`：当前未销毁的句柄总数，包括玩家等预置句柄。

### `jass.message` 本地输入与命令模拟

`jass.message` 现在维护真实的本地输入状态，而不是返回固定 0：

- `keyboard` 完整加载键码表（字母、数字 `['0']`..`['9']`、功能键、方向键等）；`button(x,y)` 读取命令按钮的技能/命令/flag，`common_selector()` 读取当前目标指示器。
- `mouse()` / `screen_to_world()` / `world_to_screen()` 使用相机目标位置、距离、视野角与旋转角做可逆的本地投影。归一化屏幕 x 为 0~0.8、y 自上而下 0~0.6；`world_to_screen` 还返回第三个缩放值。鼠标位置与 `ctx.japi.input` 的 `mouse_x/mouse_y`、`terrain_x/terrain_y` 双向同步。
- `selection()` 读取 `SelectUnit` / `ClearSelection` 标记或 japi 本地选择状态；`unit_overhead(unit)` 由显式/物编高度或模型缩放估算，并叠加当前飞行高度。
- `message.hook(msg)` 接收 key_down/key_up、mouse_down/mouse_up、mouse_ability/mouse_item、select_unit 事件；返回 nil/false 屏蔽，可改写 `code`、`state` 等字段。用 `sim.message:dispatch_hook{ type='key_down', code=65 }` 注入异步事件；被屏蔽的按键不会更新 japi 输入状态。
- `order_immediate` / `order_point` / `order_target` 发布本地命令：没有选中单位、`order_hook` 返回 nil/false 或单位拒绝时返回 false；hook 可修改命令数组（如 `info[2]`）再放行。成功命令同步到选中单位并由 `common_selector()` 读回；`message.order_enable_debug = true` 后日志记录每次命令及放行/屏蔽原因。
- `load_window_infos()` 默认按存活 frame 的标题和控件类型生成窗口信息，也可用 `sim.message:set_window_infos({...})` 注入；`origin_load(path)` 经 `jass.storm.load` 读取文件。

宿主/测试驱动输入使用 `sim.message`（即 `ctx.message_state`，避免与 `ctx:message()` 游戏消息方法重名）：`set_mouse(x,y)`、`set_mouse_pixel(x,y)`、`set_button(...)`、`set_common_selector(...)`、`set_unit_overhead(...)`、`dispatch_hook(event)`。事件和已尝试命令分别记录在 `sim.message.events` / `sim.message.history` 中。

### 其他 `jass` 宿主模块

- **`jass.log`**：按 `trace < debug < info < warn < error < fatal` 过滤；`log.level` 可读写（无效值保持原级别），达到级别的调用返回带时间戳和级别的完整日志行并写入 `ctx.logs`。设置 `log.path` 后同步追加到文件（自动创建父目录），`log.close()` 停止文件输出；`set_level` 也可用。
- **`jass.console`**：`enable` 默认 `false`；`write(...)` 写入 `ctx.output`。`read(callback)` 改为异步轮询语义：没有输入时不调用回调，有输入时每次消费一条并返回 `true`。用 `sim.console:push_input('文本')`（也支持 `console.push_input`）注入控制台输入；回调异常记入模拟器错误。
- **`jass.bignum`**：纯 Lua 无符号任意精度整数。`new(binary)` 接受小端序二进制并规范化去掉高位零，`tostring(value)` / `#value` 返回最少的小端字节，`hex(bin)/bin(hex)` 完成大端十六进制与小端二进制的互换；`value:powmod(exponent, modulus)` 使用 Knuth 长除法实现真正的模幂（支持 RSA 规模），原值不变。`sha1(data)` 返回标准 20 字节摘要（已修复旧实现重复累加与多块状态处理）。
- **`jass.hook`**：给 `hook.<函数名>` 赋函数即安装钩子，回调最后一个参数是原函数，可返回原调用结果或直接拦截；钩子同时作用于 `jass.common` / `jass.code` 模块表、同名全局函数和 `jass` 汇总表，重复赋值更新回调，赋 `nil` 或其他非函数值恢复原函数。对不存在的 native 名赋值会被忽略。
- **`jass.runtime`**：`handle_level`（0~2，非法赋值忽略）、`console`、`sleep`、`catch_crash`、`debugger`、`error_handle` 均通过属性校验/同步；`console` 与 `jass.console.enable` 双向一致，`version` / `can_sleep` 只读。`error_handle` 已接入错误收集器：每次错误捕获（包括重复错误）都收到格式化消息，回调自身抛错只记录日志不会递归；默认回调写入 `ctx.logs`。`perftrace()` 返回调用/事件/条件/动作计数摘要。SIM 的等待始终由调度器安全模拟，`runtime.sleep` 只反映在 `can_sleep`（当前是否在可等待回调线程中）。
- **`jass.globals`**：从 `war3map.j` 解析 JASS 全局变量并暴露为可读写的 Lua 表（`g.udg_x`）。支持 `globals ... endglobals` 中的标量、`constant`（只读）、数组（0..8191，默认值遵循 JASS：integer/real=0、boolean=false、string=""、句柄=null）与常见字面量/算术/`$hex` 初始化。内置 JASS 子集解释器从 `config` → `main` 执行完整初始化调用链：支持自定义函数与参数/返回值、局部变量、`if/elseif/else`、`loop/exitwhen`、`set`、`call`、数组、`ExecuteFunc` 以及 `function Func` 回调引用；`InitCustomTriggers` 注册的 JASS action/condition 在后续触发时仍可回调执行。常见 `CreateUnit()`、`CreateGroup()`、`CreateTrigger()`、`SetUnitState()`、`SetPlayerState()`、`InitHashtable()` 等 `jass.common`/`jass.japi` 调用会实际执行；未知 native/函数或解析/执行失败保留默认值并记入 `ctx.globals_info.warnings`，不算加载错误。没有 `main` 时退回到 `InitGlobals`。`null` 句柄读作 `nil`；也可把函数赋给 `code` 变量。
  声明初值与初始化调用会延迟到玩家槽位初始化完成后执行，确保 `Player(0)` 与 `CreateUnit()` 拿到的是正式玩家/单位句柄；这些初始化期间创建的句柄在泄漏基线之前，不算泄漏。文件自动发现顺序：显式 `war3map_j`/`globals_file` → `--map`（工程根、`map/` 子目录或直接 `.j`）→ 脚本/`--path`/`--data`/`--fixtures` 目录 → 当前目录；没有 `war3map.j` 时为空表。解析失败会记入 `ctx.errors`，`ctx.globals_info` 提供 `loaded/source/finalized/definitions/entries/main_found/config_found/functions/assignments/calls/vm_steps/errors/warnings`。

`jass.storm`、`jass.selector` 等保留原有可用状态层；本轮已补 `jass.japi` 兼容字段、`jass.message` 列表扩展、`register_japi` 自动转发、`SetUnitUserData` 句柄兼容、`post_message`、`libxl.excel` 的 `excel_data.lua` 回退、`network`/`debugger`/`snapshot` 接口；`yasio` 的真实网络、真实 HTTP/调试器/二进制 xlsx 解析仍是安全占位边界。完整依赖清单与剩余边界见 [docs/jass-dependencies.md](docs/jass-dependencies.md)。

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
- **物编数据/战斗模拟**：`jass.slk` 读取 `data/lni/Custom` 的 INI 基础物编（836 单位 + 物品/技能/buff/科技/可破坏物/doodad/misc），地图 `table/*.ini` 最高优先级覆盖；`CreateUnit` 自动读取物编的 HP/名称/速度/攻击属性；`sim.combat` 提供基于物编护甲、攻防类型、骰子伤害、攻速与射程的自动对战；
- **UI/表现**：对话框、任务、排行榜、多面板、飘字、特效、音效、图片、闪电、天气、计时器窗口；
- **地图/战役**：地图名/说明/标志、战役/任务/按钮、开始位置与优先级、DefeatCondition、版本/难度、作弊、AI 启动/暂停/命令状态记录；
- **平台接口**：`jass.japi` 全部 1159 个接口（Frame 系列、鼠标/键盘、md5、Dz 单位/技能/特效扩展等；UI/内存编辑类为状态建模或安全默认）；`frame` 已作为 `handle` 子类加入类型表，`Frame*/DzFrame*` 的帧句柄参数/返回值元数据使用 `frame`（索引、颜色、flag 等仍为 integer）；
- **宿主模块**：`jass.log`（级别过滤/文件日志）、`jass.console`（输出/输入队列）、`jass.runtime`、`jass.storm`（本地文件）、`jass.lni`（原生 `bin/lni.dll`，actboy168/lni 解析器 + `[root]`/经典重复数组兼容补丁）、`ffi`（模拟 cdata + Win32 编码转换）、`lpeglabel`（纯 Lua LPeg 子集）、`jass.debug`、`jass.message`（输入钩子、坐标投影与本地命令）、`jass.bignum`（任意精度模幂/SHA-1）、`jass.hook`（拦截模块与全局函数）、`jass.selector`、`jass.globals`（解析 `war3map.j` 的 JASS 全局变量）等；
- **Blizzard.j（jass.code）**：全部 925 个包装函数（`BJDebugMsg`、`PolledWait`、Melee 初始化、排行榜/多面板/对话框/库存/镜头/声音包装等；多数转发 `jass.common` 或维护 `bj_` 全局，复杂 UI/电影等用合理简化）；
- **AI 脚本（jass.ai）**：全部 243 个 `common.ai` 函数（`ctx.ai` 状态建模：AI 启动/暂停、攻击波、建造顺序、船长、资源查询、显示文本等；不是真实战术 AI）。

运行结束后报告会给出 native 覆盖率；`--stubs` 会列出仍走“通用层”的函数，按调用次数排序，方便决定下一步补什么。
当前实现进度见 [docs/native-coverage.md](docs/native-coverage.md)（自动生成：3490 / 3490 个注解函数已全部有独立实现（100%）：
`jass.common` 1163/1163、`jass.code` 925/925、`jass.japi` 1159/1159、`jass.ai` 243/243）。
“有独立实现”不等于完整引擎等价，各模块的模拟深度与下一步质量提升见 [docs/gap-audit.md](docs/gap-audit.md)。

### 已知限制（与真实魔兽的差异）

- 句柄是 Lua **table 代理**（真实平台可能是 userdata/整数）：`type(handle)` 是 `table`，`tostring` 类似 `location:0x100018`；`GetHandleId` 返回模拟 id。
- 没有真实渲染、寻路、完整战斗引擎、MPQ 读取和网络；`data/lni` 是 INI 物编基础库，战斗模拟是简化公式（无攻击前摇/弹道/闪避/暴击/寻路），未实现的 API 返回合理默认值并计入 stub 报告。
- `jass.slk` 只读取 `data/lni`（默认 `Custom`）的 INI 数据并保留未收录对象的宽松占位；`jass.lni` 由原生 `bin/lni.dll` 提供（完整 LNI 语法，含
  `<default>`、继承、嵌套节、长字符串，并兼容 `[root]` 根对象与经典重复 `[[...]]` 数组；仅在 DLL 缺失时退回简化解析）；`jass.message` 使用本地输入状态和简化投影，不读取真实 Windows 消息循环或操作真实鼠标键盘。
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
| `sim.message`                                               | `jass.message` 输入状态助手（注入鼠标、按钮、事件和窗口信息）       |
| `sim.console`                                               | `jass.console` 控制台状态助手（`push_input` 注入一行异步输入）      |
| `sim.stubs(sortByCount)`                                    | 未实现 native 列表                                                  |
| `sim.errors()`                                              | 错误列表                                                            |
| `sim.fire_event(family, id, data)`                          | 手动触发事件（测试触发器用）                                        |
| `sim.combat.stats(unit)`                                    | 读取单位当前战斗属性（来自 LNI 物编 + 运行时生命/魔法）              |
| `sim.combat.attack(attacker, target, opts)`                 | 立即攻击一次，按 LNI 物编算护甲/克制/伤害并走 `UnitDamageTarget`    |
| `sim.combat.duel(a, b, opts)`                               | 推进一场自动对战（接近/射程/攻速/死亡），返回 battle 对象           |

---

## LNI 物编数据与战斗模拟

`jass.slk` 由 `src/sim/modules/slk.lua` 只解析 `data/lni/Custom/` 下的 INI（与 YDWE 的 jass.slk 原理一致）：

- `unit.ini`：836 个单位，字段包括 `hp`、`def`、`deftype`、`spd`、`dice1/sides1/dmgplus1`、`rangen1`、`cool1`、`weapson`、`abillist`、本地化 `name` 与内部 `_name` 等；启动时派生 `realhp`、`realm`、`mindmg1/maxdmg1/avgdmg1` 供战斗逻辑使用。
- `item.ini` 273、`ability.ini` 799、`buff.ini` 245、`upgrade.ini` 89、`destructable.ini` 247、`doodad.ini` 469；技能/升级的等级数组保持 Lua 表（如 `cool[1]`、`dataa[2]`），也兼容 `Cool1`/`DataA2` 访问。
- `misc.ini` 提供杂项公式常量；键保留 LNI 小写形式（如 `Misc.defensearmor`），同时兼容 `Misc.DefenseArmor` / `InfoPanel` 等旧访问名。

加载后，`require 'jass.slk'` 的 `unit[id]` 可直接读取（`id` 支持 `fourCC('hfoo')` 或 `'hfoo'`），
同时单位数据会在启动时写入 `ctx.unit_types`：`CreateUnit` 得到的 HP、名称、等级、速度、攻击范围等
自动来自 LNI 物编。`--slk DIR` 可追加一层 LNI INI 覆盖（同名字段覆盖基础 INI），地图 `--map DIR` 的 `table/*.ini` 最后叠加并优先采用。
来源与结构说明见 [data/lni/README.md](data/lni/README.md)。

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
1.27 常见规则。默认对象数据已是 data/lni 的 INI 基本库；地图自定义改动通过 `--map`（最高优先级）或 `--slk` 的 INI 覆盖。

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
  combat.lua                LNI 物编驱动的简化战斗模拟（attack / duel）
  globals.lua               import / jass / japi / log / 常量 / 全局函数
  compat.lua                --compat 5.1 兼容层
  natives/                  各 API 模块实现（common_*.lua / japi.lua / bj.lua）
  modules/                  jass.log/storm/lni/slk/ffi 等宿主模块（slk.lua = data/lni INI 读取/合并；
                             lni_objects.lua = w3x2lni LNI table/*.ini 物编叠加）
data/
  api_db.lua                由 .meta 注解生成的函数/常量数据库（3490 函数、1237 常量）
  meta/                     注解源文件（来自 Lua-Frame .meta，可重新生成）
  lni/                      Warcraft III LNI INI 基础物编（Custom/、Melee/ 各 8 个 .ini）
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
test.cmd                 # 全部（292 用例：核心/扩展 + code/japi/ai 补充用例 + 模块集成自测）
test.cmd 泄漏            # 只跑名字包含“泄漏”的用例
```

- 核心用例：句柄/调度/触发器/单位组/玩家/哈希表/泄漏/错误/import/自动占位对象；
  扩展用例另覆盖 boolexpr/事件阈值/进入范围/变量事件、世界环境与库存、地图/玩家元数据、存档辅助和四模块覆盖守卫。
- 物编/战斗用例：`test_slk.lua`（data/lni INI 基础、覆盖合并、自动属性）与 `test_combat.lua`（伤害公式/事件/自动对战）。
- LNI 物编用例：`test_lni_objects.lua`（`--map` 读取 `table/*.ini`、`_parent` 继承、新对象、
  misc/技能数组覆盖与错误路径；fixture 在 `tests/fixtures/lni_map/`）。
- LNI 解析用例：`test_lni.lua`（原生 C 解析器；`[root]` 根对象、重复 `[[.arg]]`/`[[A]]` 数组、
  普通 `[*]` 嵌套、`[.root]` 嵌套、`<default>`/继承/长字符串与错误行号）。
- 帧句柄用例：`test_frame_handle.lua`（`types.frame.super == "handle"`、Frame/DzFrame 签名、
  句柄父子/查找/销毁与命令按钮子控件按 frame 句柄缓存）。
- 宿主模块用例：`test_gchash.lua`（稳定 pairs/next 顺序与 __pairs 兼容）、`test_debug.lua`
  （句柄计数、显式引用计数和 h2i/i2h 往返）、`test_message.lua`（输入注入、坐标投影、消息钩子和本地命令）
  与 `test_host_modules.lua`（日志过滤/落盘、控制台输入队列、任意精度模幂/SHA-1、钩子拦截、runtime 属性与错误回调）。
- `jass.globals` 用例：`test_globals.lua`（war3map.j 声明/注释/字符串/数组/常量、`config→main` 自定义函数链/局部变量/循环/返回值/`ExecuteFunc`、CreateUnit 等调用、JASS 触发器 action/condition 回调桥接、函数初始化降级、`--map` 自动发现、损坏脚本、BOM/多 globals 块与 CLI 选项）。
- 宿主依赖用例：`test_host_dependencies.lua`（message 句柄列表、japi 目标类型/血条/字体兼容字段、register_japi 转发、SetUnitUserData 句柄、post_message、libxl.excel 快照回退、network/debugger/snapshot、debug.functiondef/globaldef）。
- AI Skill 用例：`test_skill.lua`（SKILL.md frontmatter/资料链接/无具体工程硬编码、运行时与安装器清单自包含）。
- 物编基础用例：`test_lni_base.lua`（data/lni Custom/Melee 选择、全部文件为 .ini、LNI 原始字段与旧驼峰/数组别名兼容、misc 别名）；`test_lni_objects.lua` 覆盖基础 INI → `--slk` INI → 地图 `table/*.ini` 的优先级与继承。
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
- [docs/jass-dependencies.md](docs/jass-dependencies.md) — jass 宿主库依赖清单、补齐项与剩余平台边界
- [SKILL.md](SKILL.md) — 通用 AI Skill 入口（安装到地图项目 `.github\skills\warcraft-sim\` 使用）
- [docs/native-module-contract.md](docs/native-module-contract.md) — 扩展 native 的契约

---

## 许可与致谢

- 本项目代码：MIT License（见 `LICENSE`）。
- 内置 Lua 5.3.5 解释器：LuaBinaries / Lua.org，MIT License（见 `THIRD_PARTY_NOTICES.md`）。
- `data/api_db.lua` 与 `data/meta/` 由图鉴注解生成，函数/常量命名与语义来自 Warcraft III 的
  common.j / Blizzard.j 及各对战平台 JAPI 文档；相关名称版权归 Blizzard Entertainment 及平台方所有。
