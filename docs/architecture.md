# 架构说明

```
run.lua
  └─ sim/cli.lua              解析命令行
  └─ sim/runtime.lua          生命周期：boot → load_script → warmup → advance → report
       ├─ sim/context.lua     世界状态、事件索引、触发器执行、输出捕获
       │    ├─ sim/handle.lua     句柄注册表（创建位置/GC/销毁/使用问题）
       │    ├─ sim/sched.lua      虚拟时钟、最小堆事件队列、协程线程
       │    ├─ sim/errors.lua     错误收集/去重
       │    └─ sim/leak.lua       泄漏判定/采样
        ├─ sim/api.lua         从 data/api_db.lua 生成模块函数表；未实现的走通用层
        │    └─ sim/natives/*  各 native 实现（注册到 api.impls）
        ├─ sim/object_types.lua 句柄对象类型注册表：泄漏分类 + 各类型默认工厂（自动占位对象）
        ├─ sim/combat.lua      LNI 物编驱动的简化战斗模拟（伤害公式 / attack / 自动 duel）
        ├─ sim/globals.lua     import / jass / japi / log / 常量 / 全局函数 / 兼容层
        ├─ sim/modules/*       jass.log/storm/lni/slk/runtime/debug/message/ffi 等宿主模块
        │    ├─ slk.lua        data/lni/Custom 等 INI 基础物编、--slk/--map 合并、单位属性注册
        │    └─ lni_objects.lua w3x2lni LNI 模式 table/*.ini 物编叠加（_parent 继承/新对象）
        └─ sim/report.lua      控制台/JSON/Markdown 报告
```

## 句柄

- 每个句柄是 `{ __rec = rec }` 的 table 代理，元表提供 `__tostring` / `__gc`。
- `rec` 存在 `handle.recs[id]`，保存：类型、状态、创建时间、创建调用栈/位置、销毁信息、GC 标记。
- 代理本身不被注册表强引用（`proxies` 是弱表），所以 Lua GC 能回收；`__gc` 时标记 `collected`。
- 状态放在 `rec.state`，销毁时置空，同时保留 `state_backup` 供泄漏报告使用。
- `Handle:expect` 统一做类型/存活校验：`GetUnitX(nil)` 会得到带 native 名的明确错误。
- 类型继承来自 `data/api_db.types`：`frame` 是 `handle` 的子类（`types.frame.super == "handle"`），
  `Frame*` / `DzFrame*` 的帧句柄参数和返回值元数据使用 `frame` 句柄（索引/颜色/flag 等仍为 `integer`）；
  JAPI 帧缓存键使用句柄 id（`frame_key`），不能用 `tonumber(frame)`。

## 虚拟时钟与线程

- `Sched` 用最小堆按 `(time, seq)` 排序事件；`advance(n)` 逐个执行到期事件。
- 触发器动作、计时器回调都跑在 coroutine 里：
  - `TriggerSleepAction` → `sched:wait(seconds)`：挂起协程，往队列里压入 resume 事件；
  - 事件上下文（`GetTriggerUnit` 等）保存在线程上下文里，等待后仍然有效；
  - 事件/`TriggerExecute` 采用“立即执行到第一次等待”的语义。
- 同一时刻的事件按入队顺序执行；`--cpu-limit`/`--event-limit` 防止死循环。

## 状态事件 / 进入范围 / 全局变量事件（`common_event_ext.lua`）

除了 `fire_event(family, id, data)` 的索引派发，以下事件由现有写操作主动挂钩：

- `SetPlayerState` 写入后按 `limitop` 比较新值并触发 `TriggerRegisterPlayerStateEvent`；
- `SetTimeOfDay`、时间推进（`on_time_changed`）、`SetFloat/SetIntegerGameState` 触发
  `TriggerRegisterGameStateEvent`（边沿触发，比较由假变真才触发一次）；
- 单位移动/创建调用 `Ctx:check_unit_in_range`，维护 `range_index` 和每登记 `inside` 表，
  实现 `TriggerRegisterUnitInRange` 的进入/离开再进入语义；
- 全局变量无法拦截 Lua 赋值，`Sched:advance` 在事件后和推进结束时轮询 `_G` 中的同名变量，
  变化且满足 `limitop` 才触发 `TriggerRegisterVariableEvent`（同值重复赋值不可见）。

事件过滤回调在事件上下文中执行（`GetTriggerUnit` / `GetFilterUnit` 可见），抛错会被错误系统记录。
`TriggerRegisterUnitInRange` 的登记是 `trigger.registrations` 的一部分，`DestroyTrigger` 会统一失效；
目标单位被移除时对应登记也会失效。

## API 数据库与通用层

`data/api_db.lua` 由 `tools/gen_api.lua` 从 `data/meta/jass/*.lua`（Lua-Frame `.meta` 注解）生成：

- `modules['jass.common'].functions[name] = { params, returns }`；
- `modules[...].constants[name] = 已求值常量`（`Convert*(n)` 视为恒等映射，`'hfoo'` 转 FourCC）；
- `object_types` 标记哪些类型是真正的句柄对象；
- 每个函数生成包装器：先查 `api.impls[module][name]`，找不到就进入通用层：
  - 对象返回类型（unit/ability/item/location/…）→ 通过 `sim/object_types.lua` 的工厂生成
    “自动占位对象”，同一个 native 的同一返回值位置缓存复用；
  - 枚举 → `0`；数组 → 空 table；数字/布尔/字符串 → `0/false/""`；
  - 记录首次调用位置与次数，报告为“未实现的 native”/“自动占位对象”。

## 对象类型注册表

`src/sim/object_types.lua` 集中维护两件事：

1. **泄漏分类**：transient / persistent / owned（`sim/leak.lua` 从这里取，避免两处定义漂移）；
2. **默认工厂**：每个句柄类型如何创建“可用的空对象”。工厂优先调用已实现的 `Create*/Location/Rect`
   等 native，保证 state 结构与其他模块一致；没有工厂的类型退化为“对应类型 + 空 state 的句柄”。

扩展方式：`ObjectTypes.register(type_name, fn)`，脚本侧也可 `sim.register_object_type(type, fn)`。

## LNI 物编数据与战斗模拟

- `src/sim/modules/slk.lua` 与 YDWE 的 jass.slk 原理一致，只读取 LNI INI、不再运行时解析 SLK：
  默认读取 `data/lni/Custom/` 的 `unit.ini` / `item.ini` / `ability.ini` / `buff.ini` /
  `upgrade.ini` / `destructable.ini` / `doodad.ini` / `misc.ini`（836 单位、273 物品、799 技能、
  245 buff、89 科技、247 可破坏物、469 doodad），也可通过 `lni_data_dir` 选用 `Melee`。
  记录保留 LNI 原始小写字段与数组，并提供旧驼峰/`Cool1` 等访问别名。
  `jass.slk.unit` 同时支持 4CC 整数与 4 字符字符串键，未知 ID 返回宽松占位记录。
- 加载时把单位数据写入 `ctx.unit_types`（`hp`、`name`、`internal_name`、`attack_min/max`、
  `attack_cooldown`、`attack_range`、`attack_type`、`armor_type`、`move_speed` 等），
  因此 `CreateUnit` 的初始生命/名称/速度与 `sim.combat` 的属性都来自 LNI 基础物编。
- `src/sim/modules/lni_objects.lua`：`--map DIR` 时读取 w3x2lni LNI 模式工程的
  `table/{unit,ability,item,buff,upgrade,destructable,doodad,misc}.ini`，在 data/lni 基础库
  和 `--slk`（额外 INI 覆盖目录）之上叠加，地图数据优先级最高。对象段按 `_parent` 解析修改/新建及继承链；技能等级数组展开为
  `Cool1/Cool2...`；单位 `HP`、`dmgplus1` 等同步派生列（`realHP`、`min/max/avgdmg1`）
  后重新注册 `ctx.unit_types`。`--map` 接受项目根（含 `table/`）、`table` 目录本身或
  `project/map` 等可回找父级 `table/` 的子目录；找不到/解析失败记入 `ctx.errors` 与
  `ctx.slk_info.lni`。
- `jass.lni`：原生 `third_party/lni` C 解析器（vendored，带 `[root]`/重复 `[[...]]` 数组
  兼容补丁）；`ctx.lni_parser` 返回 Lua 表，配置中的 `[root]` 字段提升到结果根表，其他
  `[section]` 保持嵌套；DLL 不可用时用 `sim.modules.init` 的简化 fallback。
- `src/sim/modules/globals.lua`：`jass.globals` 离线版。没有原生 JASS VM，改为读取工程中的
  `war3map.j`（`--map`/脚本目录自动发现或 `--war3map-j`），解析 `globals ... endglobals`，
  并内置轻量 JASS 子集解释器，按引擎顺序执行 `config` → `main` 的完整初始化调用链：
  自定义函数/参数/返回值、局部变量、`if/elseif/else`、`loop/exitwhen`、数组、`set`/`call`、
  `ExecuteFunc`、`function Func` 回调引用（触发器 JASS action/condition 也会桥接回调）。
  涉及 `Player(0)`/`CreateUnit()`/`SetUnitState()` 等调用的初始化延迟到 `ctx:init_players`
  之后执行，避免生成与正式玩家槽位不同的临时句柄；无 `main` 时回退 `InitGlobals`。
  `ctx.globals_info` 记录入口、定义、执行的赋值/调用计数、错误和无法求值的警告。
- `src/sim/natives/japi_compat_ext.lua` 与 `src/sim/modules/libxl_excel.lua`：真实
  Lua-Frame/YDWE 地图仍在使用的宿主依赖补丁（`GetUnitTargs`、`SetStatbarShow`、
  `SetTextTagFont`、`FixLocust` 等兼容字段，以及 `libxl.excel` 的 `excel_data.lua`
  回退 searcher；工程自带 `libxl/excel.lua` 仍优先）。完整清单见 `docs/jass-dependencies.md`。
- `src/sim/combat.lua`：伤害 = 骰子伤害 × 攻防类型倍率（`Misc.DamageBonus*`）×
  护甲减伤（`Misc.DefenseArmor` / 负护甲表）；`attack` 走真实 `UnitDamageTarget` 所以会派发
  `EVENT_UNIT_DAMAGED`、死亡事件；`duel` 用调度器按 `spd` 直线接近、`rangeN1` 判断射程、
  `cool1` 控制攻速。它是演示级模拟，不含前摇/弹道/闪避/暴击/寻路。

## 扩展点

- 新增 native：`src/sim/natives/<name>.lua`，返回 `{ install = function(ctx, api) ... end }`，
  在 `natives/init.lua` 的 `MODULES` 里注册。
- `common_event_ext.lua` / `common_world_ext.lua` / `common_meta_ext.lua` / `common_data_ext.lua`
  补齐了 `jass.common` 的最后 154 个函数（事件、世界环境、地图/玩家元数据、存档辅助）。
- `code_ext_a/b.lua` 补齐 `jass.code` 的 582 个 Blizzard.j 函数；`japi_unit_ext.lua` +
  `japi_misc_ext.lua` 补齐 `jass.japi` 的 491 个平台接口；`ai.lua` 补齐 `jass.ai` 的 243 个
  common.ai 函数。四模块合计 3490/3490 有独立实现；复杂渲染/C 内存/AI 策略仍是状态建模或安全默认。
- 地图专用桩：设置 `package.path`（`--path`）或 `--data` 目录，让 `require`/`storm.load` 找到数据；
  w3x2lni LNI 模式物编用 `--map` 读取 `table/*.ini`。
- 新平台 API：把注解放进 `data/meta/`，重新运行 `bin\lua53.exe tools\gen_api.lua`。

## 与真实引擎的边界

- 无渲染/寻路/完整战斗引擎/物理/MPQ/网络；`data/lni/` 是 INI 物编基础数据，战斗模拟见上节。
  将来新增的未实现注解函数仍会返回默认值并进入 stub 报告。
- 句柄代理是 table（真实平台可能是 userdata/整数），`type()` 和序列化行为不同。
- 虚拟时钟是离散事件驱动的，与游戏帧循环（0.03s 一帧）不完全一致；
  `TriggerSleepAction` 按精确秒数计算，不额外取整到帧。
