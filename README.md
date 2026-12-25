# 魔兽虚拟 SIM · Warcraft III Lua 离线模拟器

**简体中文** | [English](README.en.md) | [繁體中文](README.zh-TW.md)

在 Windows 上不启动 Warcraft III，直接加载地图/框架的 Lua 源码，推进虚拟时间，
定位错误与句柄泄漏，并验证物编、JASS 初始化和地图逻辑。项目同时是一个通用 **AI Skill**：
放到任意魔兽地图仓库的 `.github\skills\warcraft-sim\` 即可让 AI 按统一流程使用 SIM。

## 核心能力

- **语法与运行错误**：Lua 5.3.5 真实执行，捕获语法 / 加载 / 回调错误、nil 访问、参数类型错误与死循环。
- **虚拟时间**：计时器、触发器、事件、调度器回调按虚拟时钟推进，支持 `--warmup`、`--sample`。
- **句柄与泄漏**：追踪 location、group、timer、trigger、frame 等句柄的创建/销毁/引用，报告泄漏位置与销毁后使用。
- **JASS native**：`jass.common` / `code` / `japi` / `ai` 注解 native 3490/3490 有本地实现；多数为状态建模，不等同真实引擎。
- **物编数据**：`jass.slk` 从 `data/lni/Custom/*.ini` 读取基础对象；`--map` 叠加地图 `table/*.ini`。
- **JASS 初始化**：Rust 源码级 JASS 虚拟机（`bin/jass_vm.dll`）解析并执行 `war3map.j` 的 `globals` / `config` → `main`；`common.j` 声明/常量与纯函数在 VM 内直接执行，状态型 native 经 host hook 调用 SIM；Lua 侧不再自带 JASS 解释器。
- **宿主库**：`jass.log/console/runtime/debug/hook/bignum/message/selector/storm` 等；`jass.japi` 兼容常见平台扩展。
- **战斗辅助**：基于物编的简化伤害/护甲/攻防/攻速/射程模拟与 `sim.combat` 接口。
- **AI Skill**：一次性 `sim` 断言脚本、报告输出、明确的能力边界和安装器。

## JASS 虚拟机（Rust DLL）

JASS 的词法、语法、类型检查、字节码执行与全局变量由 Rust `jass-vm` 负责，不再在 Lua 中
维护一套 JASS 解析/解释器：

- `bin/jass_vm.dll`：32 位 Windows Lua 5.3 C 模块（入口 `luaopen_jass_vm`），由
  `jass-vm/crates/jass-vm-lua` 构建；
- `src/sim/jass_prelude.lua`：运行时从 `data/api_db.lua` 只生成 non-common 扩展声明
  （`jass.code` / `jass.japi` / `jass.ai`）；`common.j` 的类型、native 与常量由 VM 内置；
- `src/sim/modules/globals.lua`：为 `jass.globals` 提供 Lua 侧全局变量表/数组代理与入口调度，
  调用 DLL 执行 `war3map.j`。JASS native 调用经 hook 回到 SIM 的
  `jass.common` / `code` / `japi` / `ai` 实现；JASS `code` 值会转换为 Lua 回调，交给 SIM
  的触发器/调度器调用（JASS 条件与动作因此仍按虚拟时间驱动）。
- **句柄 ID 分配与计数在 VM 内**：`jass-vm` 的 `HandleAllocator` 维护 `created_total` /
  `destroyed_total` / `alive` / `max_id` / 按类型 `counts`，DLL 提供
  `handle_alloc` / `handle_release` / `handle_stats` / `handle_count`。`src/sim/handle.lua`
  只保留句柄状态、代理与泄漏定位，不再在 Lua 里递增计数；`jass.globals` 与句柄表共享
  同一个 VM 实例（`src/sim/jass_vm.lua`），因此启动阶段的 player 句柄也计入 VM。
- **非 common native 的 Lua 绑定 API**：`vm:register_native(name, callback)` /
  `vm:unregister_native(name)` / `vm:registered_natives()` 可把 `japi`、Blizzard.j、
  common.ai 等非 `common.j` 函数注册进 VM（逐函数优先，未绑定名称回退通用 hook）。
- **common.j 声明/类型/常量已内置 VM**：`jass-vm/src/common.j` 保存 93 个句柄类型、
  1162 个 native 声明与 426 个常量；`vm:load` 自动先加载它，Lua 扩展 prelude 只含
  non-common 模块。空 prelude 也能使用 `common.j` 类型与枚举常量；核心 `Host` 已默认
  注册 75 个纯函数，`Engine::load_with_common` 与 `jass-vm` CLI 默认 prelude 也使用
  内置 common.j（另加 `Print`/`GetGameTime` 两个宿主扩展）。
- **common.j 纯函数已内置 VM（阶段一/二）**：75 个不依赖 SIM 世界状态的 common.j
  native（`Convert*`、转换/字符串/数学、`GetHandleId` 等）由 Rust VM 直接执行，JASS
  调用不再经过 Lua hook；状态型 common 除已迁移的 475 个外仍暂由 VM native API
  绑定 SIM；另有 44 个非状态桩（9 个 core 存档/放置/常量桩 + 21 个空操作/查询桩 +
  11 个可见性/结构常量查询桩 + 2 个 Player/GetLocalPlayer handle 解析查询 +
  1 个 UnitShareVision 空操作）
  已迁入 bridge。当前改动仅在
  `feat/jass-vm-dll`，`main` 保持 `v1.0.0`。
- **状态型 common 迁移：RNG 切片**：`SetRandomSeed` / `GetRandomInt` / `GetRandomReal`
  的状态已移入 VM bridge（xorshift64*，与 SIM `U.rng` 序列一致）；`ctx.rng` 改为 VM
  适配器，JASS 与 Lua/AI/BJ/战斗调用共享同一条随机序列。
- **状态型 common 迁移：游戏状态切片**：`GetGameSpeed` / `SetGameSpeed` /
  `GetGameDifficulty` / `SetGameDifficulty` / `PauseGame` 已移入 VM bridge；
  `ctx.game.speed` / `difficulty` / `paused` 改为 VM 元表代理（直接读写同样生效），
  AI 难度映射、JAPI `NetSetGameSpeed`、Blizzard.j 电影模式等继续共用状态。
- **状态型 common 迁移：gamecache 切片**：`FlushGameCache` / `FlushStoredMission` 与
  24 个 `Store*/GetStored*/HaveStored*/FlushStored*/SyncStored*` 由 VM cache 状态执行；
  gamecache Lua 包装与 JASS 原生共享 VM 条目，`RestoreUnit` 从 VM cache 读取。
- **状态型 common 迁移：hashtable 切片**：97 个 `Save*/Load*/HaveSaved*/RemoveSaved*`、
  `FlushParentHashtable`、`FlushChildHashtable` 由 VM typed hashtable 状态执行；
  `state.parents` 保留为兼容代理，JAPI `handle_type` 与全部 `*Handle` 类型继续可用。
- **状态型 common 迁移：core/pool 切片**：`EndGame`、`IsGameTypeSupported`、
  `SetGameTypeSupported` 与 unit/item pool 权重状态迁入 VM；`ctx.game.ended` 为代理字段，
  `PlaceRandom*` 用 VM RNG + VM pool 状态加权抽取（世界对象创建仍由 Lua 完成）。
- **core 存档/放置/常量桩迁移**：`SaveGameExists`、`LoadGame`、`SaveGameCache`、
  `ReloadGameCachesFromDisk`、`ReloadGame`、`GetGamePlacement`、`SetGamePlacement`、
  `GetTournamentFinishSoonTimeRemaining`、`GetGameTypeSelected` 由 bridge 返回兼容默认值。
- **状态型 common 迁移：time/game state 切片**：`GetIntegerGameState`、`GetFloatGameState`、
  `GetTimeOfDayScale`、`SuspendTimeOfDay` 由 VM bridge 执行；`ctx.game.time_of_day` /
  `time_scale` / `tod_suspended` / `time_of_day_start` 与 int/float game state 表迁入 VM。
- **状态型 common 迁移：core 收尾**：`SetIntegerGameState`、`SetFloatGameState`、
  `SetTimeOfDayScale` 迁入 VM bridge；`game_time` / `day_length` 与 LUA 事件钩子（弱值盒）
  保持 game-state 边沿事件。`common_core.lua` 仅剩 `SaveGame` / `RestartGame` /
  `GetLocalizedHotkey`。
- **状态型 common 迁移：group 切片**：单位组成员表（有序 list + set）迁入 VM；
  `GroupAddUnit` / `GroupRemoveUnit` / `GroupClear` / `IsUnitInGroup` 由 bridge 执行；
  `state.list` / `state.set` 保留透明代理，`ForGroup`/枚举仍由 Lua 遍历 VM 状态。
  另修复跨 runtime 失效 group 被 `bj_lastCreatedGroup` 复用的问题。
- **状态型 common 迁移：force 切片**：玩家组成员索引表迁入 VM；
  `ForceAddPlayer` / `ForceRemovePlayer` / `ForceClear` / `IsPlayerInForce` 由 bridge
  执行；`state.list` / `state.set` 保持玩家索引代理，`ForForce`/`ForceEnum*` 仍由 Lua
  遍历 VM 状态；新增 player handle id → index 映射及 force 句柄归属校验。
- **状态型 common 迁移：region 切片**：区域矩形容器迁入 VM；`RegionAddCell` /
  `RegionClearCell` / `IsPointInRegion` 由 bridge 执行，`state.rects` 保留矩形快照列表
  代理，区域 enter/leave 事件检测与 `RegionAddRect`/`RegionClearRect` 继续共用 VM 状态。
- **状态型 common 迁移：rect 切片**：矩形坐标迁入 VM；`GetRectMin*/Max*/Center*`、
  `SetRect`、`MoveRectTo` 与 `RegionAddRect`/`RegionClearRect` 由 bridge 执行；
  rect 状态保留 minx/miny/maxx/maxy 透明属性代理，`bj` 初始区域/可玩区域 rect 重建。
- **状态型 common 迁移：location 切片**：点坐标迁入 VM；`GetLocationX/Y/Z`、
  `MoveLocation`、`IsLocationInRegion`、`RegionAddCellAtLoc`/`RegionClearCellAtLoc`、
  `MoveRectToLoc`、`SetRectFromLoc` 由 bridge 执行；所有 location 创建路径统一挂
  x/y/z 透明属性代理。
- **状态型 common 迁移：timerdialog 切片**：计时器窗口状态（timer/title/颜色/speed/
  real_time_remaining/decoupled/shown）迁入 VM；7 个 TimerDialog* 属性/显示函数由
  bridge 执行，透明字段/颜色/句柄代理兼容现有测试与 UI/BJ 代码。
- **状态型 common 迁移：quest/questitem 切片**：quest 标量字段、questitem 字段与
  quest.items 列表迁入 VM；16 个 Quest*/IsQuest*/QuestItem* 函数由 bridge 执行；
  新增通用 object-field 标量存储与透明字段/列表代理。
- **状态型 common 迁移：dialog / defeatcondition / fogmodifier 切片**：dialog 的
  message、shown 标记、buttons 列表与 button 字段，defeatcondition description、
  fogmodifier running 迁入 VM；2 个 Dialog* + 1 个 DefeatCondition* + 2 个 FogModifier*
  函数由 bridge 执行，透明字段/列表/map 代理兼容现有代码与测试。
- **状态型 common 迁移：image 切片**：image 的尺寸/位置/原点/渲染标志/类型/高度与
  RGBA 颜色迁入通用 object-field 存储（新增 Real 字段）；8 个 ShowImage/SetImage*
  函数由 bridge 执行，透明标量/颜色快照代理兼容现有 UI/BJ 测试。
- **状态型 common 迁移：ubersplat / lightning 切片**：ubersplat 的坐标/颜色/渲染/显示
  状态与 lightning 的 code/可见性/两端坐标/RGBA 颜色迁入 VM；5 个 Ubersplat* 与 8 个
  Lightning/MoveLightning* 函数由 bridge 执行，透明标量/颜色快照代理兼容现有代码。
- **状态型 common 迁移：leaderboard 切片**：排行榜 label/颜色/样式/shown/size 与全部
  items 迁入 Rust VM 类型化状态；23 个 Leaderboard* 函数由 bridge 执行；SIM 包装改为
  VM 操作，状态以只读快照（`vm:lb_snapshot`）兼容测试与调试字段读取。
- **状态型 common 迁移：texttag / weathereffect 切片**：texttag 全部属性与调度字段、
  weathereffect enabled 迁入通用 object-field 存储；6 个 SetTextTag* 与
  EnableWeatherEffect 由 bridge 执行；TextTag 调度字段由 Lua 调度器经同一透明代理读写。
- **状态型 common 迁移：music / cinefilter 全局状态**：音乐与电影滤镜状态迁入通用
  object-field 存储（固定状态 id），22 个 PlayMusic*/SetMusic*/CineFilter* 函数由 bridge
  执行；`ctx.game.music` 与 `ctx.game.cine_filter` 保留透明字段/颜色/UV/map_music 代理，
  并在安装时初始化以兼容 JASS-first 访问。
- **状态型 common 迁移：sound 切片**：sound 的全部音频属性、位置/cone/velocity/stacked
  与调度字段迁入通用 object-field 存储；17 个 SetSound*/GetSound*/RegisterStackedSound/
  AttachSoundToUnit 函数由 bridge 执行；Lua 调度/销毁逻辑经同一透明代理读写 VM 字段。
- **状态型 common 迁移：multiboard 切片**：多面板 meta 与全部 cell 状态迁入 Rust VM
  类型化状态；22 个 Multiboard*/IsMultiboard* 函数由 bridge 执行；SIM 保留 live
  items/row/cell 代理与只读 meta 快照，item handle→(board,row,col) 映射写入 VM。
- **状态型 common 迁移：start location / prio 切片**：出生点 defined 坐标与 prio 槽位
  迁入通用 object-field 存储；8 个 DefineStartLocation*/GetStartLocationX/Y/
  *StartLocPrio* 函数由 bridge 执行；`ctx.game.start_locations` 保留 live map 代理。
- **状态型 common 迁移：map meta / players / teams 切片**：map description/flag/教学/
  重开/录像/玩家数/队伍数迁入固定状态 id 的 object-field 存储；9 个 SetMapDescription/
  SetTutorialCleared/DisableRestartMission/SetMapFlag/IsMapFlagSet/SetPlayers/SetTeams/
  GetPlayers/GetTeams 由 bridge 执行；`ctx.game.meta` 保留 raw 后备表 + VM 字段/flag map
  代理。修复 JASS enum（Value::Handle）取整数为 0 的问题。
- **状态型 common 迁移：campaign / UI flags / difficulty / tax 切片**：campaign
  available/missions/buttons 与 menu_race/force_select_*，UI occlusion/user_control/
  user_ui/reserved_local_hero_buttons，default_difficulty 与 (src,other,resource) 税率
  迁入 VM object-field；14 个 SetCampaign*/SetMissionAvailable/UI/难度/税率函数由
  bridge 执行；`ctx.game.campaign`/`meta.ui` 保留 raw 后备表 + VM 嵌套 map 代理。
- **状态型 common 迁移：UI 输入/显示状态补全**：`interface_visible` / `interface_fade` /
  `interface_last` / `forced_keys` 列表 / `last_forced_key` / `force_ui_cancel_count` /
  `last_force_ui_cancel_at` 迁入 UI 固定状态；`ShowInterface` / `ForceUIKey` /
  `ForceUICancel` 由 VM bridge 执行；`meta.ui.forced_keys` 保留 live 列表代理。
- **状态型 common 迁移：world 设置切片**：world 的 filters / densities / volume /
  environment / fog（terrain/legacy/unit）迁入固定状态 id 的 object-field 存储；19 个
  *FilterState/*Density/VolumeGroup*/SetSkyModel/SetTerrainFog*/SetWater* 函数由 bridge
  执行；`ctx.game.world` 保留 raw 后备表 + 嵌套 live 代理并在安装时预初始化。
- **状态型 common 迁移：terrain / pathing / camera noise 切片**：terrain defaults/
  tiles/cliffs、pathing（图块×pathingtype）与 camera_noise source/target 迁入 world
  固定状态；10 个 GetTerrain*/SetTerrain*/IsTerrainPathable/CameraSet*Noise* 函数由
  bridge 执行；`world.terrain/pathing/camera_noise` 保留嵌套 live 代理。
- **状态型 common 迁移：blight / fog state 切片**：枯化 cells+ops 与战争迷雾
  player×图块 cells+ops 迁入 world 固定状态；5 个 SetBlight*/IsPointBlighted 与 3 个
  SetFogState* 函数由 bridge 执行；`world.blight/fog_states/fog_state_ops` 保留列表/
  行代理并兼容测试直读。
- **状态型 common 迁移：fog enable / doodad animation**：`fog_enabled/fog_mask_enabled`
  迁入固定状态，4 个 FogEnable/IsFogEnabled/FogMaskEnable/IsFogMaskEnabled 由 bridge
  执行；doodad animation 请求列表迁入 world ops 存储，2 个 SetDoodadAnimation* 由
  bridge 执行；`world.doodad_animations` 保留 live 列表代理。
- **状态型 common 迁移：camera 切片**：镜头标量、camera fields map 与 bounds 数组迁入
  固定状态；21 个 GetCamera*/SetCamera*/PanCamera*/ResetToGameCamera/CameraSetSmoothingFactor
  函数由 bridge 执行；`ctx.game.camera` 保留 raw 后备表 + VM 标量/fields map/bounds
  live 代理并预初始化。
- **cinematic subtitles + 非状态空操作/查询桩**：`ForceCinematicSubtitles` 的状态迁入
  固定状态；common_game 的 20 个空操作（选择/小地图开关/控制器/电影播放等）与
  `GetCameraMargin` 查询共 21 个保持原语义迁入 bridge，声明按 common.j 精确类型。
- **状态型 common 迁移：player 标量状态切片**：16 个玩家的 name/color/controller/
  slot_state/race/team/start_location/handicap/handicap_xp/selectable/online 等标量字段
  迁入固定状态；21 个 GetPlayer*/SetPlayer*/ForcePlayerStartLocation 函数由 bridge
  执行；`ctx.player_by_id` / handle rec.state 改为 raw 后备表 + VM 标量 live 代理，
  通过 after_init_players 钩子在玩家初始化后包裹。
- **状态型 common 迁移：camera setup + 可见性常量查询**：camerasetup 句柄的 x/y 与
  camerafield 字段表迁入固定状态，9 个 CameraSetup* 函数由 bridge 执行（fields 代理
  支持 `__pairs`）；CreateCameraSetup 仍创建 Lua 句柄并包裹状态代理。另将 10 个可见性
  常量查询与 GetPlayerStructureCount 共 11 个非状态查询桩按 common.j 精确声明迁入 bridge。
- **状态型 common 迁移：ping / alliance / player score**：`ctx.game.pings` 列表迁入
  VM（2 个 PingMinimap* 由 bridge 执行）；玩家 alliance 表改为嵌套 live 代理（行支持
  `__pairs`），2 个 Get/SetPlayerAlliance 由 bridge 执行；`st.scores` 改为 live map
  代理，GetPlayerScore 由 bridge 执行。
- **状态型 common 迁移：player_state / tech / abilities 映射**：`player_state`、
  `tech_researched`、`tech_count`、`tech_max`、`abilities` 改为 live map 代理并迁入
  `0xFFFF000B`；GetPlayerState、6 个科技函数与 SetPlayerAbilityAvailable 共 8 个由
  bridge 执行；SetPlayerState 后在下一轮切片也迁入 bridge，并用玩家状态事件钩子维持事件检查。
- **状态型 common 迁移：player 关系 / observer / race pref 查询**：IsPlayerAlly /
  IsPlayerEnemy 由 VM alliance/team 计算；IsPlayerObserver 读取 VM player_state
  OBSERVER 枚举；IsPlayerRacePrefSet 读取 VM race 位掩码与 race_selectable 字段；
  race_selectable 也迁入 player 标量 VM 字段。共 4 个 native 由 bridge 执行。
- **状态型 common 迁移：hash flush / sound environment / player handle**：3 个
  FlushGameCache/FlushParentHashtable/FlushChildHashtable 清 VM cache/hashtable 状态；
  NewSoundEnvironment 的 sound_environment 迁入固定状态；新增 index→player handle
  反向映射，Player/GetLocalPlayer 返回 VM 中真实 player handle。
- **状态型 common 迁移：stock 切片**：全局/单位库存迁入 world 固定状态；6 个
  Add*/Remove*Stock、SetAllItem/UnitTypeSlots 由 bridge 执行；AllStock 系列仍留 Lua 但
  经同一 VM 代理同步全部单位；world.stock 与 unit_state(unit).stock、by_unit[id]
  为 live 代理且 by_unit 与单位库存同对象。
- **状态型 common 迁移：race-select / player leaderboard / multiboard suppress**：
  SetPlayerRaceSelectable 写 VM race_selectable；PlayerSetLeaderboard 以 handle id 存入
  player VM（Get 仍留 Lua 做有效性校验）；MultiboardSuppressDisplay 写既有多面板
  suppressed 字段；另迁移 UnitShareVision 非状态空操作。
- **状态型 common 迁移：SetPlayerState 事件钩子**：SetPlayerState 迁入 bridge（读旧值、
  写 VM player_state map、经 registry 回调 Lua player_state_hook），JASS 直接调用与 Lua
  包装共享 VM map，TriggerRegisterPlayerStateEvent 的比较/触发语义保持。
- **离线代码检查（不启动 Warcraft、不执行脚本）**：`run.cmd <脚本> --check` 会递归
  检查主脚本目录、`--path` 与 `--map` 下所有 `.lua` 的语法，校验字面量 `require`
  目标，并自动发现 `war3map.j`
  做完整 JASS 语法/类型/名称检查（未知函数、参数数量/类型、重复声明、返回值等）。
  JASS 检查使用 VM 内置 `common.j` + API 数据库扩展声明，不需要本机安装 Warcraft，
  也不调用 native/不初始化全局；`vm:check(extension_prelude, script)` 提供结构化诊断。
- 完整 Rust 源码、测试与重建方法在 [jass-vm/README.md](jass-vm/README.md)。需要重建 DLL 时：
  `cd jass-vm` → `rustup target add i686-pc-windows-msvc` →
  `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc`，把生成的
  `jass_vm_lua.dll` 复制并重命名为 `bin/jass_vm.dll`（`jass_vm_lua` 是 cargo 目标名，
  用于避开与 CLI 的 PDB 同名冲突；Lua 入口仍是 `luaopen_jass_vm`）。

## 快速开始

需要 Windows 与 PowerShell / cmd；`bin\lua53.exe`、`bin\lua53.dll` 与 `bin\jass_vm.dll`
已随仓库提供。如果 Lua 运行时不完整，执行 `setup.cmd` 修复或下载官方 Lua 5.3 运行时。

```powershell
# 查看命令行帮助
.\run.cmd --help

# 离线检查：Lua 语法 + JASS 语法/类型/名称（不执行）
.\run.cmd "D:\MyMap\scripts\main.lua" --check

# 加载冒烟（0 秒，列出未实现 native，暂不检查初始化常驻句柄）
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --time 0 --stubs 20 --no-leak --verbose

# 推进 10 秒，读取地图物编和 LNI 工程
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --map "D:\MyMap\package" --time 10 --sample 1 --json "D:\MyMap\build\sim-tmp\run.json"
```

`run.cmd` 会从自身位置解析运行器和数据目录，可以从任意当前目录调用；地图路径建议使用绝对路径。
退出码：`0` 正常，`1` 有错误或 strict 泄漏，`2` 参数或环境错误。

### 常用选项

| 选项 | 作用 |
| --- | --- |
| `--check` | 不执行脚本的离线检查：Lua 递归语法 + 字面量 require 目标 + `war3map.j` 的 JASS 语法/类型/名称检查 |
| `--time N` | 加载后推进 N 秒虚拟时间 |
| `--warmup N` | 先推进 N 秒再建立泄漏基线 |
| `--sample N` | 每 N 秒采样一次句柄数量 |
| `--no-leak` / `--strict` / `--no-strict` | 控制泄漏检查与退出码 |
| `--stubs [N]` | 列出未实现的 native |
| `--verbose` | 显示 print、日志和游戏消息 |
| `--json FILE` / `--md FILE` | 导出 JSON / Markdown 报告 |
| `--path DIR` | 追加 Lua 模块搜索目录，可重复 |
| `--map DIR` | 地图工程 / `table` 目录，读取 LNI 物编并自动发现 `war3map.j` |
| `--data DIR` | `jass.storm`、生成文件、`excel_data.lua` 的数据目录 |
| `--war3map-j FILE` | 显式指定 JASS 初始化脚本 |
| `--compat [5.1]` | 兼容旧地图的 Lua 5.1 接口 |

完整参数与运行模型见 [SKILL.md](SKILL.md) 和 `run.cmd --help`。

## 作为 AI Skill 使用

把**整个项目目录**放到地图仓库的 `.github\skills\warcraft-sim\`，或用内置安装器：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\install_skill.ps1" -TargetProject "D:\MyMap" -Force
```

安装后 AI 从该 skill 目录的 [SKILL.md](SKILL.md) 获取触发场景、标准工作流、命令速查和安全边界；
安装器只复制运行器、源码、数据、Skill 资料和许可声明，不修改地图脚本，也不会自动提交或推送。

- [SKILL.md](SKILL.md)：Agent Skill 主入口
- [references/recipes.md](references/recipes.md)：常用命令与一次性 `sim` 检查脚本模板
- [references/boundaries.md](references/boundaries.md)：能力 / 非能力对照表
- [tools/install_skill.ps1](tools/install_skill.ps1)：Skill 安装器

## 目录结构

```text
.
├─ SKILL.md                    # AI Skill 入口与使用规范
├─ references/                 # Skill 边界与配方
├─ tools/install_skill.ps1     # 安装到地图仓库
├─ run.cmd / run.lua           # 运行器
├─ setup.cmd / setup.ps1       # Lua 运行时修复/下载
├─ bin/                        # Lua 5.3.5、jass_vm.dll 与 LNI 解析库
├─ src/                        # SIM 源码（jass_prelude.lua + DLL 适配）
├─ data/                       # api_db、meta 与 LNI 物编基础数据
├─ jass-vm/                    # Rust JASS 虚拟机源码、测试与许可证
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README*.md                  # 多语言说明
```

云端仓库只保留运行、Skill 功能相关文件及本说明；本地开发用的 `tests/`、`examples/`、
`docs/`、`third_party/` 和 `test.cmd` 等已加入 `.gitignore`，不随仓库发布。

## 物编与数据

- 基础物编：`data/lni/Custom/*.ini`（默认）或 `data/lni/Melee/*.ini`（`--lni-data` 可切换）。
- 优先级（低→高）：基础 LNI → `--slk DIR` 额外 INI → `--map DIR` 的地图 `table/*.ini`。
- `--map` 支持工程根、`table` 目录本身、`map` 子目录；新对象可按 `_parent` 继承并重新计算战斗属性。
- `data/lni/README.md` 说明基础数据来源与字段。
- `data/meta/` + `data/api_db.lua` 保存 native 签名与平台注解。

## 明确边界

**这是离线状态模拟器，不是 Warcraft III 引擎。**

- 不做渲染、模型/贴图、音频、寻路、碰撞、真实 UI 布局或完整输入循环。
- 不读取 MPQ/W3X/W3M 压缩包，不生成/打包地图，不注入游戏进程。
- native 多为状态建模或简化公式，不等同引擎内存/平台行为；`ffi`、`lpeglabel` 是子集。
- 无真实 socket / HTTP / 调试器协议；`libxl.excel` 既支持旧 `excel_data.lua` 快照，也可通过
  Rust 构建的 `bin/xlsx_reader.dll` 直接解析 `.xlsx/.xlsm`（共享字符串/富文本、样式/日期、
  公式缓存、合并单元格、批注、超链接、数据验证、条件格式、Excel 超级表/ListObject、
  自动筛选/排序、图表/图片、数据透视表/查询表等）；加密 xlsx 与旧版二进制 .xls/.xlsb 不支持。
  其他 Lua 项目可通过 `ffi` 加载独立分发的纯 C ABI DLL：
  [`ffi/xlsx_reader_lua53_x86`](ffi/xlsx_reader_lua53_x86/) 与
  [`ffi/xlsx_reader_lua54_x86`](ffi/xlsx_reader_lua54_x86/)（均为 x86，自带 `xlsx.lua`
  FFI 包装和 JSON 解码，不依赖 lua53/lua54 DLL）。
  同一目录下还有 `bignum`（大整数模幂/SHA-1）与 `jass_check`（JASS 解析/类型检查）的
  Lua 5.3/5.4 x86 FFI 包，清单与用法见 [`ffi/README.md`](ffi/README.md)。
- `jass.globals` 已由 Rust JASS 虚拟机执行；它覆盖 JASS 语言与初始化流程，但游戏 native 仍由
  SIM 的简化实现/stub 提供。未知 JASS 函数仍按旧行为记录警告并回退类型默认值；JASS 回调内的
  `TriggerSleepAction` 暂未与 SIM 调度器合并；它不是 vJASS/Zinc 编译器。
- SIM 通过只代表离线回归证据，**不能替代真实游戏内验证**，也不能用于宣称线上无问题。

详细边界见 [references/boundaries.md](references/boundaries.md)。

## 许可

- 本项目代码：MIT，见 [LICENSE](LICENSE)。
- 内置 Lua 5.3.5 与其他组件的许可声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- Warcraft III 及各平台相关名称归其权利人所有。

---

**语言 / Languages：** 简体中文 | [English](README.en.md) | [繁體中文](README.zh-TW.md)
