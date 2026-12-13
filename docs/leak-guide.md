# 泄漏检查指南

魔兽地图 Lua 的泄漏几乎都是“句柄创建后没有 Destroy/Remove”。虚拟机的目标是把“哪一行、哪个类型、什么时候创建”直接指出来。

## 1. 先跑一遍初始化

```bat
run.cmd MyMap\main.lua --time 0 --stubs 20
```

- 看 `错误`：初始化阶段的错误通常是致命的，先修。
- 看 `未实现的 native`：如果地图依赖的 API 还没实现，行为可能不对，先补或换。
- 看 `脚本加载阶段创建且仍未销毁的句柄`：常驻触发器/计时器属于正常；点/单位组/对话框等瞬时句柄出现在这里要警惕。

## 2. 推进时间，观察增长

```bat
run.cmd MyMap\main.lua --time 60 --sample 5 --json logs\run.json --md logs\run.md
```

- `句柄检查` 表：`增量` 为正的 transient 类型就是泄漏。
- `未销毁句柄明细`：每条带 `创建于 文件:行`，按类型批量看，通常是同一个函数漏了销毁。
- `采样趋势`：`total` 持续增长说明后台循环（计时器/触发器）里在漏。
- `Lua 堆`：句柄下表没有变化但堆持续增长，多半是 Lua table/字符串泄漏（例如事件监听没有取消、全局缓存无限增长）。

## 3. 常用排查手法

### 区分“世界对象”和“泄漏”

单位、物品、可破坏物、玩家、哈希表属于世界对象，存活是正常的，报告只提示“世界对象增加”。
真正要清零的是 transient 类型。

### 用 warmup 排除初始化噪音

```bat
run.cmd MyMap\main.lua --warmup 5 --time 60
```

先跑 5 秒再建立基线，预加载产生的常驻对象不会被算进去。

### 局段检查

```lua
local sim = require 'sim'

local report = sim.leakcheck(function()
    for i = 1, 100 do
        local loc = jass.GetUnitLoc(hero)   -- 每轮漏一个点
    end
end)
sim.assert_no_leak(report)
```

`assert_no_leak` 会在测试里直接失败，把前 10 个泄漏的创建位置打印出来。

### 只看某个类型

```bat
run.cmd main.lua --time 30 --ignore unit,item,destructable
```

### 采样间隔

计时器周期 0.1s 时用 `--sample 1`；周期很长（10s+）时用 `--sample 5`。
采样点太多会截断，报告只展示前 20 个。

## 4. 每种类型的典型修法

| 类型 | 创建 | 销毁 | 常见错误 |
| --- | --- | --- | --- |
| `location` | `Location` / `GetUnitLoc` / `GetRectCenter` | `RemoveLocation` | 循环里创建、函数返回前忘了删 |
| `group` | `CreateGroup` / `GetUnitsInRectAll` | `DestroyGroup` | 全局复用没销毁；`FirstOfGroup` 后忘了清 |
| `force` | `CreateForce` | `DestroyForce` | 函数内临时 force |
| `rect` / `region` | `Rect` / `CreateRegion` | `RemoveRect` / `RemoveRegion` | 区域触发器注册后 region 仍要留着；rect 可删 |
| `timer` | `CreateTimer` | `DestroyTimer` | 周期计时器任务结束后没停 |
| `trigger` | `CreateTrigger` | `DestroyTrigger` | 注册了事件但从不销毁 |
| `boolexpr`/`conditionfunc` | `Condition` / `Filter` | `DestroyBoolExpr` | 注意：`DestroyTrigger` 会释放挂在它上面的 condition，独立创建的 filter 要自己删 |
| `dialog` / `button` | `CreateDialog` / `DialogAddButton` | 目前魔兽没有公开销毁接口的按常驻处理 | 不要在循环里反复创建对话框 |
| `frame` | `CreateFrame` | `DestroyFrame` | UI 重载时旧帧没删 |
| `effect` | `AddSpecialEffect*` | `DestroyEffect` | 一次性特效播完没删 |
| `texttag` | `CreateTextTag` | `DestroyTextTag` | 浮动文字没清理 |
| `sound` | `CreateSound` | 播放完 `KillSoundWhenDone` 或不再复用时销毁 | 每次攻击都 `CreateSound` |

## 5. 报告字段的判定细节

- `之前 / 结束 / 增量`：基线（加载 + warmup 之后）与结束时的存活数量。
- `判定`：
  - `泄漏`：transient 类型在窗口内新增且仍存活；
  - `基线前已有`：基线时就有、结束时仍在（例如地图常驻对象），不计入窗口泄漏；
  - `世界对象(增加)`：persistent 类型新增；
  - `减少`：结束时比基线少。
- `初始化阶段泄漏（Lua 侧已回收、无法再销毁）`：脚本加载时创建、之后 Lua 已 GC 但没销毁。
  因为它们再也不可能被销毁，虚拟机把它们计入结论（退出码 1）。
- `use_after_destroy` / `double_destroy`：句柄使用问题，即使没有泄漏也值得修。
- `自动占位对象`：未实现 native 按返回类型自动生成的句柄，默认单独列出、不计入泄漏。
  如果希望“未实现 API 也算问题”，用 `--count-synthetic` 把它们计入退出码。

## 6. 退出码

- `0`：没有错误、没有泄漏（或 `--no-strict` 忽略泄漏）。
- `1`：有错误或有泄漏。
- `2`：参数/环境错误。

适合放进 CI/提交前检查：

```bat
run.cmd tests\smoke.lua --time 10 --quiet --json logs\smoke.json
if errorlevel 1 exit /b 1
```
