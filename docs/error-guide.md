# 错误诊断指南

虚拟机会捕获并结构化记录四类问题：**加载/运行错误**、**未实现 API**、**句柄使用问题**、**死循环/超时**。

## 1. 加载错误（脚本根本没跑起来）

```
错误 (1 种, 1 次):
演示.lua:12: '=' expected near 'xxx'  [演示.lua:12]
  触发: 加载 E:/Map/演示.lua
```

- 顶层代码的错误会中止加载，直接看 traceback 即可。
- `--check` 可以只做语法检查，不执行脚本：

```bat
run.cmd MyMap\main.lua --check
```

- `import` 找不到模块时，错误里会列出尝试过的每个路径：

```
import: 找不到模块 ".units"
  已尝试:
    E:/Map/scripts/units.lua
    E:/Map/scripts/units/init.lua
```

## 2. 运行错误（回调里的异常）

地图 Lua 的错误大多发生在异步回调里：计时器、触发器动作、条件、`ForGroup`、事件。

```
错误 (2 种, 6 次):
attempt to index a nil value (local 't')  [E:/Map/scripts/ai.lua:88]
  触发: 计时器#0x100010 到期（周期 0.10s）（重复 5 次）

E:/Map/scripts/ai.lua:88: attempt to index a nil value (local 't')
E:/Map/scripts/ai.lua:88: in function <E:/Map/scripts/ai.lua:85>
```

- **去重**：同样的错误 + 位置 + 触发来源只占一条，`重复 N 次` 显示发生次数。
- **触发来源**：`计时器#0x... 到期`、`触发器#0x...`、`ForGroup 的回调`、`事件条件` 等。
- **行号**：错误消息本身带 `文件:行`；traceback 已过滤模拟器内部帧。
- **默认继续执行**：一个计时器回调出错不会停掉整个模拟；`--max-errors` 达到上限才中止。
- 想中断在第一个错误：把 `--max-errors 1` 即可。

### 常见运行错误

| 错误信息 | 含义 | 修法 |
| --- | --- | --- |
| `attempt to index a nil value` | 访问 nil 的字段/方法 | 回调里对象可能已被销毁，先判空 |
| `GetUnitX: 参数类型错误，期望 unit 句柄，实际 null/nil` | 传了 null 单位 | `GetUnitX(nil)` 在真实魔兽里也会崩；先判空 |
| `使用已销毁的句柄 unit:0x100123` | 句柄 Destroy 后继续用 | 检查生命周期/加缓存失效 |
| `TriggerSleepAction 只能在回调线程里使用` | 在主线程等待 | 把等待放进触发器动作或计时器回调 |
| `模拟事件数超过上限` / `模拟在 N 秒 CPU 时间内没有结束` | 死循环或过快循环 | 检查 `TimerStart(t, 0, true, ...)`、零延迟自循环 |

## 3. 未实现 API

当前 `jass.common` / `code` / `japi` / `ai` 的 3490 个注解函数已全部有独立实现；此报告只在
以后新增注解函数，或脚本用 `api:register_japi` 动态声明了未实现 native 时出现。

```
未实现的 native（2 种，调用 4 次）：
  jass.japi.SimAutoLocation              3 次  首次: E:/Map/ui.lua:12
  jass.japi.SimAutoUnit                  1 次  首次: E:/Map/ui.lua:30
```

- 通用层会按注解返回类型给默认值：
  - 对象类型（unit/ability/item/location/…）→ **自动占位对象**（可用句柄，同函数缓存复用，
    可用标准 Destroy/Remove API 销毁；见 `--count-synthetic`）；
  - 枚举 → `0`，数组 → 空 table，数字/布尔/字符串 → `0/false/""`。
- 按调用次数排序，优先补高频函数（`--stubs N` 调整数量）。报告里的“自动占位对象”一节会列出
  哪些未实现函数生成了对象、调用了几次。
- 补实现参考 [native-module-contract.md](native-module-contract.md)。

## 4. 句柄使用问题

```
句柄使用问题:
  double_destroy: 2 次
    [trigger] 0x100011 销毁于 main.lua:88，使用于 main.lua:91
  use_after_destroy: 1 次
    [location] 0x100018 销毁于 unit.lua:42，使用于 unit.lua:47
```

- `double_destroy`：重复 Destroy（多数来自“销毁后又走了一遍清理”）。
- `use_after_destroy`：销毁后仍被当作参数使用；真实魔兽里可能崩溃或读到脏数据。
- 这两类不计入泄漏，但通常是逻辑 bug。

## 5. 超时与死循环

```bat
run.cmd main.lua --time 10 --cpu-limit 10 --event-limit 200000
```

- `--cpu-limit`：单次 `advance` 允许消耗的最大 CPU 秒数（默认 30）。
- `--event-limit`：单次 `advance` 处理的最大事件数（默认 500000）。
- 触发后会记录 `runaway` 错误并停止推进，报告里显示中止原因。

常见原因：

```lua
-- 1) 零延迟周期计时器：每帧无限递归
jass.TimerStart(t, 0.0, true, function() ... end)

-- 2) 触发器动作里重新触发自己
jass.TriggerRegisterTimerEvent(trig, 0.0, false)
jass.TriggerAddAction(trig, function() jass.TriggerExecute(trig) end)
```

## 6. 让错误更容易读

- `--verbose` 打印 `print` / `jass.log` / `DisplayTextToPlayer`，把错误前后的业务日志串起来。
- 在脚本里加日志：

```lua
log.info('进入 AI 回合', 'round=', round)
```

- 用 `--seed` 固定随机数，问题可复现：

```bat
run.cmd main.lua --time 30 --seed 12345
```

- 用 `--json logs\run.json` 把结构化结果交给其他工具/CI 分析。
