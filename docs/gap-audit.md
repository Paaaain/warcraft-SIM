# 查漏补缺审计（2026-12-18）

这次审计从“还能制作什么”出发，先把**已经断掉的测试与文档**接回来，再把 `jass.common`
剩余缺口补齐；随后又按用户要求补齐了 `jass.code` / `jass.japi` / `jass.ai` 的全部剩余
native，达到 **3490 / 3490（100%）** 独立实现；最后按“还缺什么、先做哪个”列出下一批可制作项。

## 1. 本次已补的缺口

| 缺口 | 处理 | 结果 |
| --- | --- | --- |
| `test.cmd` 指向的 `tests/run.lua` 已被删除，README 仍宣称 66+ 用例 | 从上一提交恢复整套测试（核心用例 + `tests/manual` 集成自测） | 66/66 恢复通过 |
| `jass.common` 154 个 native 仍走通用层 | 新增 4 个扩展模块，全部独立实现 | `jass.common` 1163/1163（100%） |
| 覆盖文档只列已实现，看不到还缺什么 | `tools/gen_coverage.lua` 同时生成“未实现”清单 | 缺口清单已清空；文档列出 3490 个已实现 native |
| 玩家控制器/槽位默认值用了自定义编号（用户=2、使用中=2） | 改为 common.j 枚举：USER=0 / COMPUTER=1 / NEUTRAL=3，PLAYING=1 / LEFT=2 | 与 `GetPlayerController`/`GetPlayerSlotState` 常量一致 |
| 一次测试里 boot 多个 Runtime 时，按正序 dispose 会把 `print` 恢复成已释放 Runtime 的包装，汇总被吞 | `tests/helper.lua` 改为 LIFO 释放 | 测试汇总恢复；多 Runtime 用例安全 |
| `ffi.new('OVERLAPPED[1]')[0].hEvent` 返回数字而不是结构体，真实 Lua-Frame 的 `filewatch.lua` 加载即崩 | `src/sim/modules/ffi.lua` 支持结构体数组（字段读写 + `ffi.fill` 清空），标量缓冲行为保持不变 | 真实 Lua-Frame（配合其 `simdata`）`--time 1` smoke：已加载、0 错误、0 泄漏、退出码 0 |
| `jass.lni` 靠手写简化解析（不支持 `<default>`、继承、`[[...]]` 数组等完整语义） | 从 [actboy168/lni](https://github.com/actboy168/lni.git) 源码编译 `bin/lni.dll`（Lua 5.3 x86，/MT，仅依赖 lua53.dll），`make_lni` 优先调用原生 `luaopen_lni`，DLL 缺失时才 fallback | 原生 LNI 语义与报错行为接入；当轮 `tests/test_lni.lua` 4 个用例通过（后续补到 5 个）；真实 Lua-Frame 继续 0 错误/0 泄漏 |
| LNI 的 `[root]` 与经典重复 `[[.arg]]` 语义不一致：`[root]` 被当成普通节嵌套，重复数组头只保留最后一个元素 | 给 vendored `third_party/lni` 的 C handler 加兼容补丁：顶层 `[root]` 扁平化到结果根表（重复 `[root]` 合并，`[.root]` 不扁平化）；重复 `[[section]]` 头追加数组元素（保留现代反引号数组）；重建 `bin/lni.dll`；fallback 同步 | `tests/test_lni.lua` 5 个用例通过（含 `[root]` + 重复 `[[.arg]]` 示例）；真实 Lua-Frame `config[root].ini` 解析出 `args[1]=string, args[2]=unit`；绿色循环圈 root 配置字段提升到根表 |
| 没有物编数据，`jass.slk` 只是宽松空对象，无法做基于真实属性的战斗演示 | `src/sim/modules/slk.lua` 按 YDWE 原理读取 `data/lni/Custom` 的 LNI INI 基础物编（836 单位、273 物品、799 技能、245 buff、89 科技、247 可破坏物、469 doodad、misc），不再解析/读写 `*.slk`；保留旧驼峰/数组访问兼容。地图 `table/*.ini` 最高优先，`--slk` 也读取额外 INI 覆盖层；`CreateUnit` 自动获得物编属性；`sim.combat` 按护甲/攻防类型/骰子/攻速/射程/移速运行 | `tests/test_slk.lua`、`tests/test_lni_base.lua`、`tests/test_lni_objects.lua`、`tests/test_combat.lua` 通过；全量 276 用例通过 |
| w3x2lni LNI 模式地图的自定义物编在 `table/*.ini`，只看默认 SLK 会得到旧属性/缺少新单位 | 新增 `src/sim/modules/lni_objects.lua` 与 `--map DIR`（`--map-path`/`--lni-map` 别名）：读取 7 类对象表 + misc，按 `_parent` 做修改/新建/继承链；单位 HP/realHP、伤害派生列同步，技能等级数组展开；misc 在 Combat 构造前覆盖；`slk_info.lni` 记录诊断 | `tests/test_lni_objects.lua` 4 个通过；真实 `map-project01`（849 单位/0 错误）与 Green-TD Source2（1541 单位、1814 技能/0 错误）LNI 表 smoke 通过 |
| `jass.code` 剩余 582 个 Blizzard.j 包装缺失 | 新增 `src/sim/natives/code_ext_a.lua`（291）与 `code_ext_b.lua`（291）：Leaderboard/Multiboard/Dialog/TimerDialog/Stock/Queue/Camera/Cinematic/Sound/Melee 起手、`Save*/Load*HandleBJ` 等；多数转发 common/japi 或维护 `bj_` 全局 | `jass.code` **925/925（100%）**；`test_code_ext_a/b.lua` 各 23 个用例通过 |
| `jass.japi` 剩余 491 个平台接口缺失 | 新增 `japi_unit_ext.lua`（270：DzUnitAddBuff*、单位/技能字段、英雄属性、Orders）与 `japi_misc_ext.lua`（221：DzBit/DzString、Effect/EffectGroup、Item、XLSX、队列、定时器与脚本 helper 等）；可读回状态优先，C 内存/渲染类为安全默认 | `jass.japi` **1159/1159（100%）**；`test_japi_unit_ext.lua` 10 个 + `test_japi_misc_ext.lua` 16 个用例通过 |
| `jass.ai` 243 个 common.ai 函数全部未实现 | 新增 `src/sim/natives/ai.lua`：`ctx.ai` 状态层（AI 启动/难度、攻击波、建造顺序、船长、城镇/扩张、资源/人口、显示文本与命令队列）；`BuildLoop`/`CampaignBasics` 在线程内按虚拟时钟 Sleep | `jass.ai` **243/243（100%）**；`test_ai.lua` 23 个用例通过；全库 `3490/3490` |
| 全量覆盖后旧测试依赖“仍有未实现函数”作样本 | `test_auto_objects.lua` 与 `test_errors.lua` 在四模块全覆盖时用 `api:register_japi` 动态声明一个测试专用未实现 native；`test_common_coverage.lua` 改为断言四模块 100% 与新增模块已装载 | 当轮 246/246 通过（连同后续 frame/LNI 用例现为 250/250）；未来新增注解函数/动态声明的通用层兜底仍被测试覆盖 |
| `jass.globals` 只有空表，Lua 侧无法读取 JASS 地图全局变量 | 新增 `src/sim/modules/globals.lua`：解析 `war3map.j` 并向其内置轻量 JASS 解释器提供 `config`→`main` 初始化调用链（自定义函数/参数/局部变量/分支/循环/数组/返回值/`ExecuteFunc`/`function` 回调）；支持 `CreateUnit()`/`CreateGroup()`/`SetUnitState()` 等调用并延迟到玩家槽位初始化后执行；JASS 触发器 action/condition 也可回调；`--war3map-j` 显式指定，`--map` 自动发现 | `tests/test_globals.lua` 8 个用例通过（含 main 调用链与触发器回调）；真实 JASS 地图 `war3map.j` 初始化解释 smoke 通过 |
| jass 宿主库仍有真实工程依赖缺口（`jass.message.create_list`、`jass.japi.GetUnitTargs/SetStatbarShow/...`、`libxl.excel`、`register_japi` 转发、句柄式 UserData 等） | 新增 `jass_compat_ext` / `libxl_excel.lua`；补 `jass.debug.functiondef/globaldef`、`message` 列表 API、`basic.post_message`、`network/debugger/snapshot` 契约、`jass.dzapi` 到 japi 的复用；`register_japi` 自动转发 common/code/ai 已有实现；`SetUnitUserData` 接受句柄 | `tests/test_host_dependencies.lua` 6 个用例通过；三套真实地图工程 `require` 依赖核对；详见 `docs/jass-dependencies.md` |
| 缺少面向任意魔兽项目的通用 AI Skill 包装与能力边界说明 | 新增根目录 `SKILL.md`（frontmatter、触发场景、标准工作流、命令/权限/边界），`references/boundaries.md` 与 `references/recipes.md`，以及 `tools/install_skill.ps1`（安装到地图仓库 `.github\skills\warcraft-sim`）；README 增补安装与边界说明 | `tests/test_skill.lua` 2 个用例覆盖清单、链接、通用性；安装器在临时地图工程自测通过（安装 + 已安装 runner 冒烟） |
| `common_data.kind_of_suffix` 生成 camelCase 句柄 kind（textTag 等），复合句柄 `Save/Load` 失败 | 改为小写 kind（texttag/timerdialog/multiboarditem 等） | 33 类复合句柄 `Load*HandleBJ` 往返测试通过 |
| `CreateBlightedGoldmine` 实现误带 unitId 参数（common.j 是 4 参），且旧测试用错金矿 ID | 按标准 4 参创建 `ugol`（Haunted Gold Mine），兼容旧 5 参探测；`BlightGoldMineForPlayerBJ` 按真实语义验证 | `BlightGoldMineForPlayer` 往返与手动单位自测通过 |
| JAPI 的 frame 参数/返回值元数据全是 `integer`，类型表里没有 `frame` | 在 `data/meta/jass/common.lua` 增加 `frame : handle`；扫描 278 个帧相关函数，把其中 215 个参数/85 个返回值改为 `frame`（保留控件类型字符串、索引、颜色、flag 等 integer）；重新生成 `data/api_db.lua` | `types.frame.super == "handle"`；`test_frame_handle.lua` 3 个用例通过；修复 `frame_key` 缓存与 `CreateFrameByTagName` 名称传递 |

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
  - AI 与 UI 等只做状态建模，不运行真实 AI/渲染；`jass.ai` 的 243 个接口已由 1.2 节的 `ai.lua` 补齐为状态层。
- `common_data_ext.lua`（5）：`HaveSavedHandle` / `RemoveSavedHandle`、`FlushStoredMission`、`RestoreUnit`
  （按保存单位恢复类型/生命/魔法/等级/经验/属性）、零参 `string()`（注解残留的安全实现）。

### 1.2 本轮补齐的 1316 个 native

- `code_ext_a.lua`（291）+ `code_ext_b.lua`（291）：Blizzard.j 的全部剩余包装/流程函数。
  A 组偏排行榜/多面板/对话框/计时器窗口/雾效/图片/天气/镜头/电影/声音/Melee 前半/存档读取；
  B 组偏 Melee 后半/选择/排队触发器/库存补货/音效音乐/玩家/单位/地形/相机/掉落/`Save*HandleBJ` 等。
  复杂渲染/电影/Melee 初始化只做状态/单位/转发模拟；`bj_*` 全局保持与既有 `bj.lua` 一致。
- `japi_unit_ext.lua`（270）+ `japi_misc_ext.lua`（221）：单位 buff、单位/技能/物品/可破坏物/
  升级/存档字段、英雄主属性、Orders、`DzUnit*`/`DzGetUnit*`/`DzSetUnit*`、位运算/字符串、
  Effect/EffectGroup、`DzXlsx` 文本表、队列与定时器等。大量 C 层接口是“按 key 记忆 + 合理
  默认”；EffectGroup 与位/字符串有实际逻辑；状态存放在 `ctx.japi`。
- `ai.lua`（243）：`ctx.ai` 状态层，含建造顺序/攻击波/船长/城镇/扩张/资源人口/命令队列/
  文本显示等；`CampaignAI`/`StandardAI` 启动调度线程，`BuildLoop` 等可随虚拟时钟运行。
  复杂战术推演是确定性简化，不是完整 AI 引擎。

### 1.3 测试与覆盖（当前）

- `test.cmd`：**250 / 250 通过**（含 3 个 frame 句柄、5 个 LNI 解析用例；早先 151 用例继续通过）。
- `bin\lua53.exe tools\lint.lua`：**109 个文件，0 语法错误**。
- native 覆盖：**3490 / 3490（100%）**，无通用层缺口。

| 模块 | 已实现 / 总数 | 覆盖率 | 剩余可制作 |
| --- | ---: | ---: | ---: |
| `jass.common` | 1163 / 1163 | 100% | 0 |
| `jass.code`（Blizzard.j） | 925 / 925 | 100% | 0 |
| `jass.japi`（平台扩展） | 1159 / 1159 | 100% | 0 |
| `jass.ai`（common.ai） | 243 / 243 | 100% | 0 |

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

### P1：native 全覆盖后的语义深化（按性价比）

覆盖率已经不是缺口（3490/3490 独立实现），但“有实现”不等于“真引擎等价”；下一批优先：

- **`jass.code`**：核对/加厚 Melee 起手与胜负流程、`QueuedTrigger*` 的真实延迟队列、
  `Leaderboard*`/`Multiboard*` 边界与对话框按钮过滤事件；把更多 `common` 仍为 no-op 的
  镜头/声音/界面包装补成可读回状态（`code_ext_a/b.lua` 已先做了部分 `ctx.game.camera` 等回退状态）。
- **`jass.japi`**：让单位/技能字段状态与战斗、SLK、common 句柄更深度互通（例如 buff 周期效果、
  `DzEffectGroup*` 与 `jass.common` effect 生命周期统一、`DzXlsx` 真正解析二进制 xlsx）；
  C 内存/渲染类接口仍需在文档中明确“状态建模或安全默认”。
- **`jass.ai`**：当前 `ctx.ai` 是状态层 + 线程化 `BuildLoop`/`CampaignBasics`；下一步可让
  建造顺序真正消费资源/训练队列、攻击波真正驱动单位移动与战斗，再验证 `Captain*` 反馈。

### P2：已有函数里的语义空洞（下一步质量提升）

- `GetPlayerStructureCount` 目前恒返回 0；建议给 `register_unit_type` 增加 `building=true` 元信息并用它计数。
- 若干 UI/镜头 setter 仍为空实现（`SetCameraBounds`、`SetCameraRotateMode`、`SetCinematicScene` 等），
  可复用本次世界模块的“状态建模 + 测试断言”方式补读回字段。
- 战斗目前只是 LNI 物编驱动的演示级模拟：没有攻击前摇/后摇、弹道飞行、闪避/暴击、技能与英雄成长、
  命令队列和寻路；地图自定义物编已支持 `--slk` INI / `--map` `table/*.ini`。下一步可接 `dmgpt1` 前摇、
  投射物、法术/技能事件与 `UnitDamageTarget` 的攻防类型参数，再做更完整的战斗结算。
- 可增加 `--strict-stubs`（有未实现 native 调用时退出码 1）和 CI 工作流，让覆盖率回退在提交前被发现。

## 3. 如何继续查缺口

- 静态清单：[native-coverage.md](native-coverage.md) 按模块列出了全部已实现函数；当前未实现清单为空。
- 运行期：`run.cmd <map.lua> --stubs 50` 会按调用次数列出真实卡点；`--warn-stubs` 首次调用即警告。
- 测试：`test.cmd`（全量 250）；`test.cmd 覆盖`（四模块 100% 实现守卫）、
  `test.cmd 扩展`（事件 + 世界扩展）；code/japi/ai 扩展行为用例也都在全量测试里。
