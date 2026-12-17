# 查漏补缺审计（2026-12-18）

这次审计从“还能制作什么”出发，先把**已经断掉的测试与文档**接回来，再把 `jass.common`
剩余缺口补齐；最后按“还缺什么、先做哪个”列出下一批可制作项。

## 1. 本次已补的缺口

| 缺口 | 处理 | 结果 |
| --- | --- | --- |
| `test.cmd` 指向的 `tests/run.lua` 已被删除，README 仍宣称 66+ 用例 | 从上一提交恢复整套测试（核心用例 + `tests/manual` 集成自测） | 66/66 恢复通过 |
| `jass.common` 154 个 native 仍走通用层 | 新增 4 个扩展模块，全部独立实现 | `jass.common` 1163/1163（100%） |
| 覆盖文档只列已实现，看不到还缺什么 | `tools/gen_coverage.lua` 同时生成“未实现”清单 | 1316 个剩余缺口可直接检索 |
| 玩家控制器/槽位默认值用了自定义编号（用户=2、使用中=2） | 改为 common.j 枚举：USER=0 / COMPUTER=1 / NEUTRAL=3，PLAYING=1 / LEFT=2 | 与 `GetPlayerController`/`GetPlayerSlotState` 常量一致 |
| 一次测试里 boot 多个 Runtime 时，按正序 dispose 会把 `print` 恢复成已释放 Runtime 的包装，汇总被吞 | `tests/helper.lua` 改为 LIFO 释放 | 测试汇总恢复；多 Runtime 用例安全 |
| `ffi.new('OVERLAPPED[1]')[0].hEvent` 返回数字而不是结构体，真实 Lua-Frame 的 `filewatch.lua` 加载即崩 | `src/sim/modules/ffi.lua` 支持结构体数组（字段读写 + `ffi.fill` 清空），标量缓冲行为保持不变 | 真实 Lua-Frame（配合其 `simdata`）`--time 1` smoke：已加载、0 错误、0 泄漏、退出码 0 |
| `jass.lni` 靠手写简化解析（不支持 `<default>`、继承、`[[...]]` 数组等完整语义） | 从 [actboy168/lni](https://github.com/actboy168/lni.git) 源码编译 `bin/lni.dll`（Lua 5.3 x86，/MT，仅依赖 lua53.dll），`make_lni` 优先调用原生 `luaopen_lni`，DLL 缺失时才 fallback | 原生 LNI 语义与报错行为接入；`tests/test_lni.lua` 4 个用例通过；真实 Lua-Frame 继续 0 错误/0 泄漏 |
| 没有物编 SLK 数据，`jass.slk` 只是宽松空对象，无法做基于真实属性的战斗演示 | 新增 SYLK 解析/合并模块 `src/sim/modules/slk.lua`，并内置 Warcraft III 1.27a 默认 SLK 基本库 `data/slk/`（837 单位、273 物品、799 技能、237 buff、89 科技、247 可破坏物、469 doodad、283 misc，含 unitabilities）；`CreateUnit` 自动获得 SLK 属性；新增 `sim.combat`（护甲/攻防类型/骰子伤害/攻速/射程/移速）与 `examples/battle.lua`；`--slk DIR` 可叠加自定义数据 | `tests/test_slk.lua` 4 个 + `tests/test_combat.lua` 4 个通过；footman vs grunt 自动对战 38.75s、54 次攻击、0 泄漏 |
| w3x2lni LNI 模式地图的自定义物编在 `table/*.ini`，只看默认 SLK 会得到旧属性/缺少新单位 | 新增 `src/sim/modules/lni_objects.lua` 与 `--map DIR`（`--map-path`/`--lni-map` 别名）：读取 7 类对象表 + misc，按 `_parent` 做修改/新建/继承链；单位 HP/realHP、伤害派生列同步，技能等级数组展开；misc 在 Combat 构造前覆盖；`slk_info.lni` 记录诊断 | `tests/test_lni_objects.lua` 4 个通过；真实 `map-project01`（849 单位/0 错误）与 Green-TD Source2（1541 单位、1814 技能/0 错误）LNI 表 smoke 通过 |

### 1.1 新增的 154 个 native（按模块）

- `common_event_ext.lua`（11）：`And` / `Or` / `Not`、`TriggerRegisterFilterUnitEvent`、
  `TriggerRegisterGameStateEvent`、`TriggerRegisterPlayerStateEvent`、`TriggerRegisterUnitInRange`、
  `TriggerRegisterVariableEvent`、`GetSpellAbilityId`、`GetSpellTargetLoc`、`ExecuteFunc`。
  - `And/Or/Not` 可嵌套、短路、带销毁检查；玩家状态事件、时间/整数游戏状态事件、单位进入范围事件、
    全局变量轮询均接入 `context.lua`；过滤回调错误现在会被错误系统记录。
  - 变量事件差异：Lua 全局赋值无法拦截，`Sched:advance` 在事件后/推进结束时轮询，同值重复赋值不可见。
- `common_world_ext.lua`（72）：地形/悬崖/可通行、枯化、地形变形、地形雾/单位雾、玩家雾格、水体、天空、
  昼夜/入场模型、doodad 动画、镜头噪声、音量组、库存、Preload、随机选择、物编效果/音效查询、密度/过滤。
- 地形按 128 图块量化；`TerrainDeform*` 按毫秒计时并自动/手动销毁；无渲染与 W3E 地形数据（物编 SLK 见下文），
    只维护可读回状态（字段清单见文件头）。
- `common_meta_ext.lua`（66）：地图名称/说明/标志/教学/录像、战役/任务/按钮、ChangeLevel、开始位置与优先级、
  DefeatCondition、玩家关系/观察者/种族偏好/税率/单位所有者转移/RemovePlayer/CripplePlayer、AI 状态、
  版本、作弊、界面/输入、英雄缓存、存档目录、锦标赛；并让 `GetPlayerTaxRate`、`SetPlayers/SetTeams` 可读回。
  - AI 与 UI 等只做状态建模，不运行真实 AI/渲染；`jass.ai` 仍为 0%。
- `common_data_ext.lua`（5）：`HaveSavedHandle` / `RemoveSavedHandle`、`FlushStoredMission`、`RestoreUnit`
  （按保存单位恢复类型/生命/魔法/等级/经验/属性）、零参 `string()`（注解残留的安全实现）。

### 1.2 测试与覆盖（当前）

- `test.cmd`：**151 / 151 通过**（新增 17 事件 + 21 世界 + 22 元数据 + 5 存档 + 1 覆盖守卫 + 1 玩家枚举回归 + 2 FFI 回归 + 4 LNI 回归 + 4 SLK + 4 LNI 物编 + 4 战斗）。
- `bin\lua53.exe tools\lint.lua`：**82 个文件，0 语法错误**。
- native 覆盖：**2174 / 3490（62%）**。

| 模块 | 已实现 / 总数 | 覆盖率 | 剩余可制作 |
| --- | ---: | ---: | ---: |
| `jass.common` | 1163 / 1163 | 100% | 0 |
| `jass.code`（Blizzard.j） | 343 / 925 | 37% | 582 |
| `jass.japi`（平台扩展） | 668 / 1159 | 58% | 491 |
| `jass.ai`（common.ai） | 0 / 243 | 0% | 243 |

## 2. 还可以制作什么（按优先级）

### P0：补齐“事件派发深度”，让触发器回调真的跑起来

这是比 native 数量更影响查错价值的一层。`data/api_db.lua` 有 123 个 `EVENT_*` 常量，但运行时目前
实际主动派发的大约只有 13 个：

- 已有：单位死亡、单位受伤、6 种命令事件、玩家聊天、玩家状态上限、游戏状态上限、全局变量上限；
  以及区域进入/离开、触发器计时器、对话框点击（需 `sim.fire_event` 手动模拟）。
- 注册了却不会自动触发的高价值事件：
  `EVENT_PLAYER_UNIT_SELECTED/DESELECTED`、`EVENT_PLAYER_UNIT_PICKUP_ITEM/DROP_ITEM`、
  `EVENT_PLAYER_ALLIANCE_CHANGED`、`EVENT_PLAYER_LEAVE`、`EVENT_PLAYER_VICTORY/DEFEAT`、
  `EVENT_GAME_SAVE/LOADED`、`EVENT_UNIT_ATTACKED`、`EVENT_PLAYER_UNIT_SPELL_CAST/EFFECT`、
  建造/训练/研究类事件。

建议下一批按“能直接挂到现有写操作上”的顺序做：

1. `SelectUnit` / `ClearSelection` → 选中/取消选中事件（含 playerunitevent）；
2. 物品获得/丢弃入口（`UnitAddItem*` / `UnitRemoveItem*` / `UnitDropItem*`）→ pickup/drop；
3. `SetPlayerAlliance` → ALLIANCE_CHANGED；`RemovePlayer` → PLAYER_LEAVE；
4. `SaveGame` / 读档、`EndGame` → SAVE/LOADED、VICTORY/DEFEAT；
5. 最后做攻击/施法/建造类（需要补攻击与技能模型），并与 `GetEventDamageSource` 等响应函数联测。

可顺手做：`sim.click_dialog(...)`、`sim.use_item(...)` 这类高层“玩家操作”助手，让 UI 回调也能自动化触发。

### P1：冷门 native 的批量补齐（按性价比）

- **`jass.code`（582 个）**：大多是 Blizzard.j 的简单转发/包装。优先做：
  - 对话框/排行榜/多面板/计时器窗口的 `*BJ` 建/显/毁包装；
  - 库存包装（`Add*ToStockBJ`、`UpdateEachStockBuilding*`）、单位rally/掉落包装；
  - 声音/音乐/音量包装、`TriggerRegisterUnitInRangeSimple`、`TriggerRegisterGameStateEventTimeOfDay`。
  可以先从“只转发到已实现 common + 修改 `bj_` 全局”的小函数自动生成候选清单，再人工核语义。
- **`jass.japi`（491 个，其中 403 个 `Dz*`）**：平台专用/渲染占位居多，不必追数量。优先：
  - `DzEffectGroup*` 一组（与现有 effect 句柄结合，收益明确）；
  - 位运算 `DzBit*`、`GetEventDamage`/`GetEventDamageSource` 等少量高频 API；
  - 其余 `Dz*` 用平台默认实现按需补，并在文档写明不模拟内存编辑。
- **`jass.ai`（243 个）**：`StartMeleeAI/StartCampaignAI` 已在 common 中记录状态，但 `jass.ai`
  仍是 0%。可先做“AI 状态与命令队列”层（`GetAiPlayer`、`GetGold`、`GetUnitCount*`、
  `SetBuildUnit*`、`SuicideOn*` 等），有调度器后再做真正的建造/攻击循环；不建议一次性全部空实现。

### P2：已有函数里的语义空洞（下一步质量提升）

- `GetPlayerStructureCount` 目前恒返回 0；建议给 `register_unit_type` 增加 `building=true` 元信息并用它计数。
- 若干 UI/镜头 setter 仍为空实现（`SetCameraBounds`、`SetCameraRotateMode`、`SetCinematicScene` 等），
  可复用本次世界模块的“状态建模 + 测试断言”方式补读回字段。
- 战斗目前只是 SLK 驱动的演示级模拟：没有攻击前摇/后摇、弹道飞行、闪避/暴击、技能与英雄成长、
  命令队列、寻路和地图自定义物编（可用 `--slk` 覆盖 1.27a 默认基本库）。下一步可接 `dmgpt1` 前摇、
  投射物、法术/技能事件与 `UnitDamageTarget` 的攻防类型参数，再做更完整的战斗结算。
- 可增加 `--strict-stubs`（有未实现 native 调用时退出码 1）和 CI 工作流，让覆盖率回退在提交前被发现。

## 3. 如何继续查缺口

- 静态清单：[native-coverage.md](native-coverage.md) 末尾按模块列出了所有未实现函数。
- 运行期：`run.cmd <map.lua> --stubs 50` 会按调用次数列出真实卡点；`--warn-stubs` 首次调用即警告。
- 测试：`test.cmd`（全量 151）；`test.cmd 覆盖`（全 common 实现守卫）、
  `test.cmd 扩展`（事件 + 世界扩展）；完整事件/世界/元数据/存档扩展均可由全量测试运行。
