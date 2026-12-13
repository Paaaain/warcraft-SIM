# Native 模块开发契约

本文件给并行开发 native 模块的人看。先读：
- `src/sim/context.lua`（ctx 提供的世界状态/事件/输出）
- `src/sim/handle.lua`（句柄注册表）
- `src/sim/check.lua`（参数校验助手 H）
- `src/sim/api.lua`（impl 注册与通用层）
- `src/sim/natives/common_event.lua`、`common_group.lua`、`common_core.lua`（已实现模块的写法示例）
- `data/api_db.lua`（函数签名数据库，查名字/参数/返回类型）

## 模块文件格式

```lua
-- sim/natives/<name>.lua
local H = require 'sim.check'
local U = require 'sim.util'
local R = {}

function R.install(ctx, api)
    local common = {}
    common.SomeNative = function(_, a, b) ... end   -- 注意第一个参数是 "无用的 self"
    api:impls_table('jass.common', common)
    return common
end
return R
```

- 包装器调用实现时是 `impl(ctx, ...用户参数)`；因此实现函数签名写 `function(_, arg1, arg2)` 或 `function(ctx, ...)` 都可以（本文件统一用 `_`）。
- 只注册 `jass.common` / `jass.code` / `jass.japi` / `jass.ai` 里真实存在的名字；`data/api_db.lua` 可查。注册不存在的名字不会报错，但也没人调用，白费。
- 返回多个值时直接 `return a, b`。
- 拿常量：`local C = api.modules['jass.common']`，`C.EVENT_UNIT_DEATH` 等。
- **未实现的函数**会由通用层按注解返回类型兜底：对象类型（unit/ability/item/location/…）返回
  “自动占位对象”，枚举返回 0，数组返回空 table。也就是说：补实现之前，调用方拿到的是**非 nil 句柄**，
  所以测试里不要假设“未实现 == nil”。补齐实现后占位对象自然消失。

## 句柄

```lua
local h = ctx.handle:create('timer', state)      -- type 必须是 .meta 里的类型名
local st = H.state(ctx, h, 'timer', 'WhereName')  -- 校验类型/存活并取 state
H.handle(ctx, h, 'unit', 'WhereName')             -- 只要校验，返回 proxy
H.opt_handle(ctx, maybe, 'unit', 'WhereName')     -- 允许 null
ctx.handle:destroy(h, 'DestroyXxx')               -- 标记销毁（不要直接改字段）
ctx.handle:is_valid(h)
ctx.handle:rec_of(h).state                        -- 底层取 state（确定存活时可用）
```

- 创建后必须让脚本能通过 `DestroyXxx/RemoveXxx` 销毁；**不要自己提前销毁用户句柄**，除非语义就是所有权转移（如 DestroyTrigger 销毁挂在它上面的 condition）。
- `unit` 的 state 由 `ctx:create_unit(owner, type_id, x, y, facing)` 创建，字段：`type_id, owner, x, y, z, facing, hp, max_hp, mana, max_mana, hero, alive, name, level, ...`。不要另造 unit state。
- 移动单位：
  ```lua
  local st = H.state(ctx, unit, 'unit', 'SetUnitPosition')
  local ox, oy = st.x, st.y
  st.x, st.y = nx, ny
  ctx:check_regions(unit, ox, oy, nx, ny)   -- 区域进入/离开触发器
  ```
- 单位死亡：`ctx:fire_unit_death(unit, killer, source)`（会置 alive=false 并派发事件）。
- 事件响应函数（GetTriggerUnit 等）已经在 `common_event.lua` 实现，不要重复注册。
- 事件派发：`ctx:fire_event('unitevent', C.EVENT_UNIT_DEATH, {unit=u, player=p, ...})`。
  已注册的 family：`unitevent, playerunitevent, playerevent, gameevent, widgetevent, timerexpire, enterregion, leaveregion, trackable`。

## 可用 ctx 方法

```
ctx:now() / ctx.sched:now
ctx:player(i)                     玩家句柄（0..15，已初始化）
ctx:player_state(p)               玩家状态表
ctx:create_unit(owner, type_id, x, y, facing)
ctx:unit_state(u)
ctx:check_regions(u, ox, oy, nx, ny)
ctx:fire_unit_death(u, killer, source)
ctx:fire_event(family, event_id, data)
ctx:message(kind, player, text)   DisplayTextToPlayer 等
ctx:log(level, text)
ctx.rng:next_int(a,b) / next_real_range(a,b)
ctx:register_unit_type(type_id, {hp=..., hero=..., name=...})
ctx.handle, ctx.sched, ctx.errors, ctx.db, ctx.api
ctx:unit_type_info(type_id)
```

## 时间 / 线程

- 计时器实现见 `common_event.lua`，不要重复。
- 阻塞等待只能用 `TriggerSleepAction`（已实现）；回调本身由调度器在 coroutine 中执行，可以调用它。
- 不要 `os.execute`/`io.popen`。

## 代码风格

- Lua 5.3（无 `bit` 库；用位运算符 `& | ~ << >>`；`math.tointeger` 可用）。
- 文件内局部函数用 `local function`；不要污染全局。
- 注释用中文，说明“模拟到什么程度、和真实魔兽的差异”。
- 对未实现的参数/行为不要静默崩溃：要么按合理默认值处理，要么 `error('<Native>: ...')` 让上层捕获，并写清楚信息。

## 自测方式

在项目根目录：

```
bin\lua53.exe run.lua tests\manual\<你的>.lua --time 2 --verbose --stubs 30
```

- 期望：你的脚本能跑通；报告里 `native 调用（实现 N / 通用层 M）` 的 M 对你覆盖的函数应为 0；错误为 0；泄漏为 0（测试脚本自己负责清理）。
- 临时脚本放 `tests/manual/`，不要改 `run.lua/run.cmd`、`src/sim/natives/init.lua`、其他人的模块文件。

## 不要碰的文件

- `src/sim/*.lua`（核心）
- `src/sim/natives/init.lua`
- 其他 `src/sim/natives/*.lua`
- `run.lua`、`run.cmd`、`test.cmd`、`data/api_db.lua`、`data/meta/**`

只改分配给自己的那一个 native 模块文件（以及自己的 tests/manual 脚本）。
