# VM 缺口清单（离线代码检查视角）

快照：`feat/jass-vm-dll`（2026-12-24，离线检查 + 核心 common.j 集成之后）。
目标：不启动 Warcraft，尽可能完整地检查地图代码。

## 当前已经内置到 VM 的内容

- `crates/jass-vm/src/common.j`：由 `data/api_db.lua` 生成的内置 common.j 声明
  （93 个句柄类型、1162 个 native 声明、426 个常量）。
- `crates/jass-vm/src/common.rs`：75 个纯 common.j 实现（44 个 `Convert*`、
  转换/字符串/数学、`GetHandleId`），由 DLL bridge 跳过 Lua hook 直接执行。
- SIM Lua 侧不再重复实现这 75 个纯函数：`vm:pure_natives()` 暴露 VM 内置名单，
  `src/sim/natives/common_core.lua` 直接经 `vm:call_name` 转发（VM 未加载时自动
  加载 common-only 骨架）；需要 SIM 句柄适配的 `GetHandleId` 仍走 Lua 桥接。
- 重复的 `jass-vm/vendor/lua` 运行时副本已删除；Lua 语法检查统一使用仓库根
  `bin/lua53.exe`（`JASS_VM_LUA`/`--lua-exe` 仍可覆盖）。
- `vm:check`：对 common.j + 调用方扩展 prelude + `war3map.j` 做不执行的
  语法/类型/名称/参数/重复声明检查。
- `run.cmd <script.lua> --check`：递归检查项目/`--path`/`--map` 下 Lua 语法，
  校验字面量 `require` 目标，自动发现 `war3map.j` 并做上述 JASS 检查。
- `Host::build_natives` 默认注册 75 个纯 common.j 实现；`Engine::load_with_common`
  自动带上内置 common.j；`jass-vm` CLI 默认 prelude 已改为内置 common.j +
  `prelude/host_extras.j`（`Print`、`GetGameTime`）。
- **状态型 common 首个切片（RNG）已迁移**：`SetRandomSeed` / `GetRandomInt` /
  `GetRandomReal` 由 VM bridge 的 `Rng` 状态执行（与 `sim.util.U.rng` 位级一致）；
  新增 `vm:rng_seed` / `vm:rng_next_int` / `vm:rng_next_real`，SIM 的 `ctx.rng`
  改为 VM 适配器，JASS 与 Lua 调用共享同一序列。
- **状态型 common 第二切片（游戏状态）已迁移**：`GetGameSpeed` / `SetGameSpeed` /
  `GetGameDifficulty` / `SetGameDifficulty` / `PauseGame` 由 VM bridge 状态执行；
  新增 `vm:game_get_speed` / `game_set_speed` / `game_get_difficulty` /
  `game_set_difficulty` / `game_get_paused` / `game_set_paused`。SIM `ctx.game`
  的 `speed` / `difficulty` / `paused` 改为元表代理，直接读写也会落到 VM。
- **状态型 common 第三切片（gamecache）已迁移**：24 个 Store/GetStored/HaveStored/
  FlushStored 动态原生 + `FlushGameCache` / `FlushStoredMission` 共 26 个由 VM
  bridge 的 cache 状态执行；`SyncStored*` 仍为无副作用空操作。DLL 新增
  `vm:cache_set/get/has/remove/flush/flush_prefix`；SIM 的 gamecache Lua 包装改为
  VM 适配，`RestoreUnit` 从 VM cache 读取单位 id 再还原句柄。
- **状态型 common 第四切片（hashtable）已迁移**：97 个 hashtable 原生
  （`InitHashtable` 之外的 `Save*/Load*/HaveSaved*/RemoveSaved*`、`FlushParentHashtable`、
  `FlushChildHashtable`）由 VM bridge 的 typed hashtable 状态执行；新增
  `vm:hashtable_set/get/remove/flush/flush_child`。SIM 的 `state.parents` 保留为只读
  兼容代理（JAPI `handle_type`/`entry.kind` 继续可用），Lua 包装和 JASS 镜像共享状态；
  `InitHashtable` 仍由 Lua 分配句柄，`RestoreUnit` 等世界逻辑仍在 Lua。
- **状态型 common 第五切片（core/pool）已迁移**：`EndGame`、`IsGameTypeSupported`、
  `SetGameTypeSupported` 由 VM 状态执行（`ctx.game.ended` 为 VM 代理字段）；
  `UnitPoolAddUnitType` / `UnitPoolRemoveUnitType` / `ItemPoolAddItemType` /
  `ItemPoolRemoveItemType` 的权重表迁入 VM，`PlaceRandomUnit` / `PlaceRandomItem`
  的加权抽取改用 VM RNG 与 VM pool 状态；`Create*Pool` / `Destroy*Pool` 的句柄生命周期
  与 `PlaceRandom*` 的世界对象创建仍由 Lua 完成。
- **core 存档/放置/常量桩（非状态）已迁移**：`SaveGameExists`、`LoadGame`、
  `SaveGameCache`、`ReloadGameCachesFromDisk`、`ReloadGame`、`GetGamePlacement`、
  `SetGamePlacement`、`GetTournamentFinishSoonTimeRemaining`、`GetGameTypeSelected`
  共 9 个由 bridge 返回兼容默认值；`SaveGame` / `RestartGame` 的 Lua 警告日志暂留 Lua。
- **状态型 common 第七切片（time/game state）已迁移**：`GetIntegerGameState`、
  `GetFloatGameState`、`GetTimeOfDayScale`、`SuspendTimeOfDay` 由 VM bridge 执行；
  `time_of_day` / `time_scale` / `tod_suspended` / `time_of_day_start` 及
  `int_state` / `float_state` 状态表移入 VM，`ctx.game` 对应字段为 VM 代理。
  `SetIntegerGameState` / `SetFloatGameState` 仍走 Lua 包装以保留事件边沿检查和
  `SetTimeOfDay` 联动（写入落到 VM）；`SetTimeOfDayScale` 仍做时间基准换算。
- **状态型 common 第八切片（core 收尾）已迁移**：`SetIntegerGameState`、
  `SetFloatGameState`、`SetTimeOfDayScale` 由 VM bridge 执行；新增 `game_time` /
  `day_length` VM 状态与 `set_game_state_hook`（SIM 以弱值盒注册 `check_game_state_event`），
  使 JASS 写入仍触发 game-state 边沿事件。`ctx.game.game_time` 改为 VM 代理。
  至此 `common_core.lua` 仅剩 `SaveGame` / `RestartGame` / `GetLocalizedHotkey`。
- **状态型 common 第九切片（group）已迁移**：单位组成员表迁入 VM（有序 list + set）；
  `GroupAddUnit`、`GroupRemoveUnit`、`GroupClear`、`IsUnitInGroup` 由 VM bridge 执行；
  `state.list` / `state.set` 保留透明代理，`table.remove`/`ipairs`/`#` 等现有 bj/code_ext/JAPI
  写法继续工作。`ForGroup`、枚举、`FirstOfGroup` 等世界遍历仍由 Lua 执行（状态在 VM）。
  同时为 group 句柄增加跨 runtime 归属校验，避免已释放 runtime 的 `bj_lastCreatedGroup`
  被新 runtime 误用，`bj` 初始化会重建失效的 `bj_lastCreatedGroup`。
- **状态型 common 第十切片（force）已迁移**：玩家组（force）成员索引表迁入 VM；
  `ForceAddPlayer`、`ForceRemovePlayer`、`ForceClear`、`IsPlayerInForce` 由 VM bridge
  执行；`state.list` / `state.set` 保持玩家索引代理，`ForForce` / `ForceEnum*` 仍由 Lua
  遍历 VM 状态。VM 新增 player handle id → SIM player index 映射（`player_set_index`），
  bridge 用该映射转换 JASS 玩家引用；force 句柄也加入跨 runtime 归属校验，避免
  `bj_FORCE_ALL_PLAYERS` 等旧句柄复用。
- **状态型 common 第十一切片（region）已迁移**：区域（region）矩形容器迁入 VM；
  `RegionAddCell`、`RegionClearCell`、`IsPointInRegion` 由 VM bridge 执行；SIM 的
  `state.rects` 保留为矩形快照列表代理（`#`/`ipairs`/`table.remove`/append 兼容），
  `RegionAddRect` / `RegionClearRect` / `RegionAddCellAtLoc` / `RegionClearCellAtLoc` /
  `IsLocationInRegion` / `IsUnitInRegion` 仍由 Lua 经代理读写 VM 状态；`Ctx:region_contains`
  的 enter/leave 区域事件检测继续走该代理。
- **状态型 common 第十二切片（rect）已迁移**：矩形（rect）坐标迁入 VM；
  `GetRectMinX` / `GetRectMinY` / `GetRectMaxX` / `GetRectMaxY` / `GetRectCenterX` /
  `GetRectCenterY` / `SetRect` / `MoveRectTo` 由 VM bridge 执行；rect 状态保留透明
  属性代理（minx/miny/maxx/maxy），common_group/bj/code_ext/context 直接字段读写兼容。
  同时将 `RegionAddRect` / `RegionClearRect` 迁入 bridge，从 VM rect 读坐标写入 VM region。
  rect 句柄加入跨 runtime 归属校验，`bj` 初始化会重建失效的初始镜头/可玩区域 rect。
- **状态型 common 第十三切片（location）已迁移**：点（location）坐标迁入 VM；
  `GetLocationX` / `GetLocationY` / `GetLocationZ` / `MoveLocation` /
  `IsLocationInRegion` / `RegionAddCellAtLoc` / `RegionClearCellAtLoc` /
  `MoveRectToLoc` / `SetRectFromLoc` 由 VM bridge 执行；所有 `ctx.handle:create('location', ...)`
  创建路径统一挂 x/y/z 透明属性代理，existing `loc.x/loc.y/loc.z` 读写与
  `DistanceBetweenPoints`/`AngleBetweenPoints`/`GetUnitLoc`/`GetRectCenter` 等代码继续可用。
- **状态型 common 第十四切片（timerdialog / UI 首切片）已迁移**：计时器窗口状态
  （timer handle、title、title_color/time_color、speed、real_time_remaining、decoupled、
  shown）迁入 VM；`TimerDialogSetTitle` / `TimerDialogSetTitleColor` /
  `TimerDialogSetTimeColor` / `TimerDialogSetSpeed` / `TimerDialogSetRealTimeRemaining` /
  `TimerDialogDisplay` / `IsTimerDialogDisplayed` 由 VM bridge 执行。SIM timerdialog 状态
  保留透明字段/颜色/句柄代理（颜色读取返回快照表），`common_ui`、`code_ext`、`bj`
  的测试与字段读取兼容；`CreateTimerDialog`/`DestroyTimerDialog` 的句柄生命周期仍在 Lua。
- **状态型 common 第十五切片（quest / questitem）已迁移**：quest 标量字段
  （title/description/icon/required/completed/failed/discovered/enabled）与 questitem
  字段（quest/description/completed）、quest 的 items 有序列表迁入 VM；新增通用
  object-field 标量存储（`vm:obj_get_field`/`obj_set_field`），items 复用 group list
  VM 存储。`QuestSet*` / `IsQuest*` / `QuestItemSet*` / `IsQuestItemCompleted` 共 16 个
  native 由 VM bridge 执行；SIM 状态以透明字段/列表代理兼容 bj/common_ui/测试；
  `CreateQuest`/`DestroyQuest`/`QuestCreateItem` 的句柄生命周期仍在 Lua。
- **状态型 common 第十六切片（dialog / button / defeatcondition / fogmodifier）已迁移**：
  dialog 的 message、按玩家 shown 标记、buttons 有序列表与 button 的 dialog/text/hotkey/
  quit/score_screen 字段迁入 VM；`DialogSetMessage`、`DialogDisplay` 由 VM bridge 执行。
  同时 `DefeatConditionSetDescription` 与 `FogModifierStart` / `FogModifierStop` 迁入 VM
  （defeatcondition description、fogmodifier running）；SIM 状态继续以透明字段/列表/
  shown map 代理兼容 common_ui / common_meta_ext / code_ext / 测试。
- **状态型 common 第十七切片（image / UI 状态扩展）已迁移**：image 的 file、尺寸、位置、
  原点、image_type、shown/render/render_always/above_water/water_alpha/constant_height、
  height 与 RGBA 颜色迁入通用 object-field 存储（新增 Real 字段值）；`ShowImage` /
  `SetImagePosition` / `SetImageColor` / `SetImageRender` / `SetImageRenderAlways` /
  `SetImageAboveWater` / `SetImageType` / `SetImageConstantHeight` 共 8 个 native 由
  VM bridge 执行；SIM image 状态保留透明标量/颜色快照代理。`CreateImage`/`DestroyImage`
  句柄生命周期仍在 Lua。
- **状态型 common 第十八切片（ubersplat / lightning）已迁移**：ubersplat 的 x/y/name/
  color/paused/no_birth_time/shown/render/render_always/finished 字段迁入通用 object-field
  存储；`SetUbersplatRender` / `SetUbersplatRenderAlways` / `ShowUbersplat` /
  `ResetUbersplat` / `FinishUbersplat` 由 VM bridge 执行。lightning 的 code、check_visibility、
  两端坐标、RGBA 颜色迁入 VM；`MoveLightning` / `MoveLightningEx` / `SetLightningColor` /
  `GetLightningColorA/B/G/R` 由 bridge 执行。SIM 状态保留透明标量/颜色快照代理；
  Create/Destroy 句柄生命周期仍在 Lua。
- **状态型 common 第十九切片（leaderboard）已迁移**：排行榜的 label/颜色/样式/shown/
  size 与 items（label/value/player_id/颜色/条目样式）整体迁入 Rust VM 类型化状态；
  `IsLeaderboardDisplayed`、`LeaderboardAddItem/Clear/Display/GetItemCount/GetLabelText/
  GetPlayerIndex/HasPlayerItem/RemoveItem/RemovePlayerItem/SetItem*/SetLabel*/SetStyle/
  SetSizeByItemCount/SetValueColor/SortItemsBy*` 共 23 个 native 由 VM bridge 执行。
Lua SIM 的 leaderboard 包装改为调用 VM 操作（`vm:lb_op`），状态以只读快照
（`vm:lb_snapshot`）兼容测试与调试字段读取；`CreateLeaderboard`/`DestroyLeaderboard`
与 `Player*Leaderboard` 的句柄/玩家关联仍在 Lua。
- **状态型 common 第二十切片（texttag / weathereffect）已迁移**：texttag 的 text/height/
  x/y/z/color/velocity/visible/suspended/permanent/age_base/age_time/lifespan/fadepoint/
  expire_seq/unit 与 weathereffect enabled 迁入通用 object-field 存储；
  `SetTextTagText` / `SetTextTagPos` / `SetTextTagColor` / `SetTextTagVelocity` /
  `SetTextTagVisibility` / `SetTextTagFadepoint` / `EnableWeatherEffect` 共 7 个 native 由
  VM bridge 执行。TextTag 的调度字段由 Lua 调度器经同一透明代理读写（
  SetTextTagSuspended/Permanent/Age/Lifespan/PosUnit 仍由 Lua 处理调度/单位坐标）；
  SIM 状态保留透明标量/颜色/unit 句柄代理。
- **状态型 common 第二十一模块（music / cinefilter 全局状态）已迁移**：音乐状态
  （name/playing/thematic/from_ms/position_ms/volume/map_music）与电影滤镜状态
  （shown/texture/blend_mode/duration/start_color/end_color/start_uv/end_uv/tex_flags）
  迁入通用 object-field 存储（固定状态 id 隔离，不占用真实句柄）；12 个音乐函数
  （PlayMusic/PlayMusicEx/StopMusic/ResumeMusic/SetMusicVolume/SetMusicPlayPosition/
  SetThematicMusicPlayPosition/PlayThematicMusic/PlayThematicMusicEx/EndThematicMusic/
  ClearMapMusic/SetMapMusic）与 10 个 CineFilter 函数（DisplayCineFilter/
  IsCineFilterDisplayed/SetCineFilterTexture/BlendMode/TexMapFlags/Duration/StartColor/
  EndColor/StartUV/EndUV）共 22 个 native 由 VM bridge 执行。SIM 的 ctx.game.music 与
  ctx.game.cine_filter 保留透明字段/颜色/UV/map_music 代理，并在安装时初始化以兼容
  JASS-first 访问。
- **状态型 common 第二十二切片（sound）已迁移**：sound 的 file/label/looping/is_3d/
  fade 参数/volume/channel/pitch/位置/距离/cone/velocity/playing/started_at/position_ms/
  duration_ms/kill_when_done/kill_seq/unit/stacked 等字段迁入通用 object-field 存储；
  `SetSoundVolume/Channel/Pitch/Position/Distances/DistanceCutoff/ConeAngles/
  ConeOrientation/Velocity/ParamsFromLabel/Duration`、`GetSoundDuration`、
  `RegisterStackedSound`、`UnregisterStackedSound`、`AttachSoundToUnit`、
  `GetSoundIsLoading`、`GetSoundFileDuration` 共 17 个 native 由 VM bridge 执行。
  StartSound/StopSound/KillSoundWhenDone/GetSoundIsPlaying/SetSoundPlayPosition/
  TriggerWaitForSound 仍由 Lua 处理调度/销毁，但经同一透明代理读写 VM 字段；
  创建/销毁句柄仍在 Lua。
- **状态型 common 第二十三切片（multiboard）已迁移**：多面板 title/title_color/rows/cols/
  shown/minimized 与二维 cells（value/icon/width/show_value/show_icon/value_color）整体
  迁入 Rust VM 类型化状态；`MultiboardSetTitleText/Color`、`MultiboardGetRowCount/
  ColumnCount/TitleText`、`MultiboardDisplay/Minimize`、`IsMultiboardDisplayed/Minimized`、
  `MultiboardSetRowCount/ColumnCount/Clear`、`MultiboardSetItem*/MultiboardSetItems*`
  共 22 个 native 由 VM bridge 执行。SIM 的 multiboard 状态保留只读 meta 快照与
  live items/row/cell 代理，旧 Lua 包装和测试可继续直接读写 `state.items[r][c]`；
  multiboarditem 句柄到 (board,row,col) 的映射写入 VM 以便 bridge 的单格 setter 使用；
  MultiboardGetItem/ReleaseItem 与创建/销毁句柄仍在 Lua；MultiboardSuppressDisplay
  写入 `ctx.game` 与 VM 固定状态 id，供 bridge 的 IsMultiboardDisplayed 使用。
- **状态型 common 第二十四切片（start location / prio）已迁移**：出生点 defined 坐标、
  prio_count 与 prio 槽位迁入通用 object-field 存储（固定状态 id `0xFFFF0004`）；
  `DefineStartLocation`、`DefineStartLocationLoc`、`GetStartLocationX/Y`、
  `SetStartLocPrioCount`、`SetStartLocPrio`、`GetStartLocPrioSlot`、`GetStartLocPrio`
  共 8 个 native 由 VM bridge 执行；`GetStartLocationLoc` 仍在 Lua 创建新 location 句柄
  （坐标从 VM 代理读取）。SIM 的 `ctx.game.start_locations` 保留 live defined/prio_count/
  prio map 代理并在安装时预初始化，兼容 JASS-first 与直接字段读取。
- **状态型 common 第二十五切片（map meta / players / teams）已迁移**：map_description/
  map_flags/tutorial_cleared/disable_restart_mission/do_not_save_replay(_at)/num_players/
  num_teams/default_num_* 迁入固定状态 id `0xFFFF0005` 的 object-field 存储；
  `SetMapDescription`、`SetTutorialCleared`、`DisableRestartMission`、`SetMapFlag`、
  `IsMapFlagSet`、`SetPlayers`、`SetTeams`、`GetPlayers`、`GetTeams` 共 9 个 native 由 VM
  bridge 执行。SIM `ctx.game.meta` 改为 raw 后备表 + VM 字段/`map_flags` map 的透明代理
  并在安装时预初始化；`SetMapName`/`DoNotSaveReplay` 因需同步 MAPNAME/时间戳仍保留 Lua
  包装（经代理写入 VM）。同时修复 bridge 对 JASS enum 值（`Value::Handle`）取整数时
  返回 0 的问题，使 MAP_LOCK_SPEED 等 mapflag 数值与 Lua 常量一致。
- **状态型 common 第二十六切片（campaign / UI flags / default difficulty / tax）已迁移**：
  campaign 的 available/missions/buttons 与 menu_race/menu_race_ex/force_select_* 迁入
  固定状态 id `0xFFFF0006` 的 object-field 存储；6 个 `SetCampaignAvailable` /
  `SetMissionAvailable` / `SetCustomCampaignButtonVisible` /
  `GetCustomCampaignButtonVisible` / `SetCampaignMenuRace` / `SetCampaignMenuRaceEx` 由
  VM bridge 执行。UI flags 的 occlusion/user_control/user_ui/reserved_local_hero_buttons
  迁入状态 id `0xFFFF0007`；`EnableOcclusion` / `EnableUserControl` / `EnableUserUI` /
  `SetReservedLocalHeroButtons` 由 bridge 执行。`GetDefaultDifficulty` /
  `SetDefaultDifficulty` 使用 META 状态 default_difficulty 并回退 VM 当前游戏难度；
  `GetPlayerTaxRate` / `SetPlayerTaxRate` 的 (src,other,resource) 税率迁入 META
  object-field。SIM 的 `ctx.game.campaign` / `ctx.game.meta.ui` 保留 raw 后备表 +
  VM 字段/嵌套 map 透明代理并在安装时预初始化。
- **状态型 common 第二十七切片（UI 输入/显示状态补全）已迁移**：`interface_visible` /
  `interface_fade` / `interface_last` / `forced_keys`（键 + 时间列表）/ `last_forced_key` /
  `force_ui_cancel_count` / `last_force_ui_cancel_at` 迁入 UI 固定状态 id `0xFFFF0007`
  的 object-field 存储；`ShowInterface`、`ForceUIKey`、`ForceUICancel` 共 3 个 native 由
  VM bridge 执行。SIM 的 `ctx.game.meta.ui.forced_keys` 为 live 列表代理（支持 `#`、
  索引、追加、key/time 表），`interface_last` 为快照表；Lua 包装经同一代理写 VM，
  与 bridge 共享状态。
- **状态型 common 第二十八切片（world filters / densities / volume / environment / fog）
  已迁移**：世界设置迁入固定状态 id `0xFFFF0008` 的 object-field 存储：
  filters（ally_color_state/creep_camp_filter）、densities（creature/resource）、
  volume（按 volume group）、environment（sky/day_night/intro/water_deforms/water_color）、
  fog（terrain 7 字段 + legacy/unit a..e）逐字段迁入 VM；`Get/SetAllyColorFilterState`、
  `Get/SetCreepCampFilterState`、`Get/SetCreatureDensity`、`Get/SetResourceDensity`、
  `VolumeGroupReset/SetVolume`、`SetDayNightModels`、`SetSkyModel`、`SetIntroShotModel`、
  `SetWaterBaseColor`、`SetWaterDeforms`、`SetTerrainFogEx`、`SetTerrainFog`、
  `SetUnitFog`、`ResetTerrainFog` 共 19 个 native 由 VM bridge 执行。SIM 的
  `ctx.game.world` 为 raw 后备表 + filters/densities/volume/environment/fog 嵌套 live
  代理并在安装时预初始化；`VolumeGroupReset` 的 Lua 包装改为逐组写代理（与 bridge 的
  clear-prefix 语义一致）；修正 `VolumeGroupSetVolume` 的 bridge 声明参数类型
  （`volumegroup`，此前误写 `soundtype` 会破坏 VM 全局解析）。
- **状态型 common 第二十九切片（terrain / pathing / camera noise）已迁移**：
  terrain defaults（default_type/default_variation/default_cliff）、tiles（按图块
  type/variation + exists）、cliffs（按图块）与 pathing（按图块 × pathingtype）迁入
  world 固定状态 id `0xFFFF0008` 的 object-field 存储；`GetTerrainType` /
  `GetTerrainVariance` / `GetTerrainCliffLevel` / `SetTerrainType`（square/circle
  area 铺图块）/ `SetTerrainPathable` / `IsTerrainPathable` 由 VM bridge 执行。
  camera_noise source/target 的 magnitude/velocity/vertical_only 迁入 VM；
  `CameraSetSourceNoise/Ex`、`CameraSetTargetNoise/Ex` 由 bridge 执行。SIM 的
  `world.terrain`（tiles/cliffs/ops live 代理，另支持注入 cliffs）、`world.pathing`
  （按图块行 × pathingtype 代理）与 `world.camera_noise` 嵌套代理继续兼容测试直读。
- **状态型 common 第三十切片（blight / fog state + ops）已迁移**：枯化 cells（按图块）
  与 blight ops 列表（kind/player/x/y/radius/add/minx/miny/maxx/maxy）迁入 world 固定
  状态 `0xFFFF0008` 的 object-field 存储，`IsPointBlighted`、`SetBlight`、
  `SetBlightPoint`、`SetBlightLoc`、`SetBlightRect` 共 5 个 native 由 VM bridge 执行。
  战争迷雾 state 按 `player × 图块` 的 cells 与 fog_state_ops 列表迁入 VM；
  `SetFogStateRadius`、`SetFogStateRadiusLoc`、`SetFogStateRect` 共 3 个 native 由
  bridge 执行。SIM 的 `world.blight`（cells live map + ops 列表代理）、
  `world.fog_states`（按玩家行代理，未写入玩家返回 nil）、`world.fog_state_ops`
  （ops 列表）保持兼容直读；Lua 包装的 `remember` 追加和状态写入经代理落到 VM，
  fog 包装新增 `fog_cells` 辅助先写存在标记再取行代理。
- **状态型 common 第三十一模块（fog enable / doodad animation）已迁移**：战争迷雾
  总开关 `fog_enabled` / `fog_mask_enabled` 迁入固定状态 id `0xFFFF0009` 的
  object-field 存储，`FogEnable` / `IsFogEnabled` / `FogMaskEnable` /
  `IsFogMaskEnabled` 共 4 个 native 由 VM bridge 执行（缺省 true；Lua 包装同时同步
  `ctx.game.fog_enabled/fog_mask_enabled`）。`world.doodad_animations` 请求列表迁入
  world 固定状态 ops 存储，`SetDoodadAnimation` / `SetDoodadAnimationRect` 共 2 个
  native 由 bridge 执行；list 代理保留 mode/x/y/radius/doodad_id/nearest_only/anim_name/
  anim_random/minx/miny/maxx/maxy 字段，Lua `remember` 路径与 bridge 共享状态。
- **状态型 common 第三十二切片（camera）已迁移**：镜头标量（x/y/z/distance/far_z/aoa/
  fov/roll/rotation/smoothing_factor）、按 camera field 的字段表与 bounds[1..4] 迁入固定
  状态 id `0xFFFF000A` 的 object-field 存储；`GetCameraField` / `SetCameraField` /
  `AdjustCameraField`、`SetCameraPosition` / `PanCameraTo` / `PanCameraToTimed` /
  `PanCameraToWithZ` / `PanCameraToTimedWithZ` / `ResetToGameCamera`、
  `GetCameraTargetPositionX/Y/Z`、`GetCameraEyePositionX/Y/Z`、
  `GetCameraBoundMinX/MinY/MaxX/MaxY`、`SetCameraBounds`、`CameraSetSmoothingFactor`
  共 21 个 native 由 VM bridge 执行。SIM 的 `ctx.game.camera` 为 raw 后备表 + VM
  标量/fields map/bounds 数组的 live 代理并预初始化，兼容 bj/code_ext 直接写
  `camera.bounds` / `camera.fields` / `camera.smoothing_factor`；Lua 的 SetCameraBounds /
  CameraSetSmoothingFactor 也改为写同一代理。CameraSetup* 句柄生命周期与 GetCamera*Loc
  仍在 Lua（坐标从 VM 代理读取）。
- **状态型 common 第三十三模块（cinematic subtitles + 非状态空操作/查询桩）**：
  `ForceCinematicSubtitles` 的 `cinematic_subtitles` 迁入 `0xFFFF0009` 的 object-field
  存储并由 bridge 执行（Lua 包装同步 ctx.game 字段），状态型合计 +1。另将 common_game
  的 20 个空操作函数（Enable*Select/Enable*FogBoundary/SetAltMinimapIcon/SyncSelections/
  SetCameraQuickPosition/StopCamera/SetCameraRotateMode/SetCamera*Controller/
  SetCinematicCamera/SetCinematicScene/EndCinematicScene/SetIntroShotText/Play*Cinematic/
  SetOp/EdCinematicAvailable）与 `GetCameraMargin` 共 21 个非状态查询/空操作迁入 bridge
  （不回退 Lua，保持原 no-op / 0.0 语义，声明按 common.j 精确类型）；非状态桩合计
  9 core + 21 = 30。
- **状态型 common 第三十四切片（player 标量状态）已迁移**：16 个玩家的标量字段
  name/color/controller/slot_state/race/team/start_location/handicap/handicap_xp/
  selectable/on_score_screen/online/has_left 迁入固定状态 id `0xFFFF000B` 的
  object-field 存储；`GetPlayerId` / `GetPlayerName` / `SetPlayerName` /
  `GetPlayerColor` / `SetPlayerColor` / `GetPlayerController` / `SetPlayerController` /
  `GetPlayerSlotState` / `GetPlayerRace` / `SetPlayerRacePreference` /
  `GetPlayerSelectable` / `GetPlayerTeam` / `SetPlayerTeam` / `GetPlayerStartLocation` /
  `SetPlayerStartLocation` / `ForcePlayerStartLocation` / `GetPlayerHandicap` /
  `SetPlayerHandicap` / `GetPlayerHandicapXP` / `SetPlayerHandicapXP` /
  `SetPlayerOnScoreScreen` 共 21 个 native 由 bridge 执行。`ctx.player_by_id[i]` 与
  player handle 的 rec.state 改为 **raw 后备表 + VM 标量 live 代理**（alliance/resources/
  player_state/techs/object_limits/index 等仍在 raw）；因 native 安装早于
  `init_players`，新增 `Ctx.after_init_players` 钩子（common_game 安装时注册）延后包裹并
  同步 rec.state；Lua 包装与 direct 写 `player_by_id[i].slot_state` 都经代理落 VM。
- **状态型 common 第三十五切片（camera setup + 可见性常量查询）已迁移**：camerasetup
  句柄的 x/y、按 camerafield 的字段表与字段键列表迁入固定状态 id `0xFFFF000C` 的
  object-field 存储（key 含 setup 句柄 id）；`CameraSetupSetField` / `CameraSetupGetField` /
  `CameraSetupSetDestPosition` / `CameraSetupGetDestPositionX/Y`、`CameraSetupApply` /
  `CameraSetupApplyWithZ` / `CameraSetupApplyForceDuration` /
  `CameraSetupApplyForceDurationWithZ` 共 9 个 native 由 VM bridge 执行。`CreateCameraSetup`
  仍在 Lua 创建句柄，但 rec.state 改为 raw 后备 + VM x/y/fields live 代理（fields 支持
  `__pairs`，兼容 code_ext 遍历字段）；GetCameraSetupDestPositionLoc 仍创建 location。
  另将 10 个常量可见性查询（IsUnitVisible/Detected/IsVisibleToPlayer/IsLocationVisible
  返回 true；IsUnitFogged/Masked/IsLocationFogged/Masked/IsFoggedToPlayer/IsMaskedToPlayer
  返回 false）与 `GetPlayerStructureCount`（返回 0）共 11 个非状态查询桩按 common.j 精确
  声明迁入 bridge；非状态桩合计 9 core + 21 空操作/查询 + 11 可见性/结构查询 = 41。
- **状态型 common 第三十六切片（ping / alliance / player score）已迁移**：
  `ctx.game.pings` 历史列表（x/y/duration/time）迁入固定状态 id `0xFFFF000D` 的
  object-field 存储，`PingMinimap` / `PingMinimapEx` 共 2 个 native 由 bridge 执行；
  列表代理支持 `#`/索引/追加，Lua 包装路径继续记录 ctx.sched.now。玩家联盟按
  `source × other × alliancetype` 的布尔表迁入 `0xFFFF000B`（嵌套 alliance/dst/flag
  与 key 列表，行代理支持 `__pairs`），`GetPlayerAlliance` / `SetPlayerAlliance` 共 2 个
  native 由 bridge 执行；is_ally / AI / common_unit 的 pairs 读取保持兼容。玩家分数
  按 player × playerscore 迁入 VM，`GetPlayerScore` 由 bridge 执行；`st.scores` 改为
  live map 代理，`alliance` 改为嵌套 live 代理。stateful 合计 449。
- **状态型 common 第三十七切片（player_state / tech / abilities 映射）已迁移**：
  玩家资源/状态表 `player_state[id]`（含 gold/lumber/food_used/food_cap/food_made/
  hero_tokens/gold_gathered/lumber_gathered 默认值种子）迁入 `0xFFFF000B`；
`GetPlayerState` 由 bridge 执行；SetPlayerState 后来也迁入 bridge，并新增 Lua
player_state_hook 回调以保留 TriggerRegisterPlayerStateEvent 的事件检查与旧值/新值
比较。科技 `tech_researched` / `tech_count` / `tech_max` 与
  `abilities` 表改为 live map 代理；`GetPlayerTechCount` / `GetPlayerTechMaxAllowed` /
  `GetPlayerTechResearched` / `SetPlayerTechMaxAllowed` / `SetPlayerTechResearched` /
  `AddPlayerTechResearched` 与 `SetPlayerAbilityAvailable` 共 7 个 native 由 bridge
  执行（AI 直写 tech_researched/tech_count 与 bj 直写 abilities 的兼容保持）。
  stateful 合计 457。
- **状态型 common 第三十八切片（player 关系 / observer / race pref 查询）已迁移**：
  `IsPlayerAlly` / `IsPlayerEnemy` 由 bridge 根据 VM 的 alliance 嵌套表（逐 flag 检查）
  与 team 字段计算（同一玩家 ally=true、enemy=false；同队 ally=true；与旧 is_ally 规则
  一致）。`IsPlayerObserver` 读取 `player_state` VM map 的 OBSERVER(11)/
  OBSERVER_ON_DEATH(10)。`IsPlayerRacePrefSet` 读取 VM race 位掩码并支持
  RACE_PREF_USER_SELECTABLE(64) 的 `race_selectable` 字段；`race_selectable` 也迁入
  player 标量 VM 字段（SetPlayerRaceSelectable 仍为 Lua 包装，经代理写 VM，JASS 直接
  调用走 Lua hook）。共 4 个 native 由 bridge 执行，stateful 合计 461。
- **状态型 common 第三十九模块（hash flush / sound environment / player handle）已迁移**：
  `FlushGameCache`、`FlushParentHashtable`、`FlushChildHashtable` 直接调用 Shared 的
  cache/hashtable flush 方法并清 VM 状态（声明按 common.j），共 3 个 native；
  `NewSoundEnvironment` 的 sound_environment 字符串迁入 `0xFFFF0009` 的 object-field
  存储（Lua 包装同步写 ctx.game 字段）。另新增 `player_handles`（index -> handle）
  反向映射，`Player` / `GetLocalPlayer` 共 2 个 native 返回 VM 中真实 player handle
  （与 Lua 包装的 Player(0..15) 同一 handle id）；这两个是 handle 解析查询，计入非状态
  桩。stateful 合计 465，非状态桩合计 43。
- **状态型 common 第四十切片（stock）已迁移**：全局库存与单位库存迁入 world 固定状态
  id `0xFFFF0008` 的 object-field 存储（key 形如
  `stock:global:item:<type>:current/max/exists` 与
  `stock:unit:<unitHandleId>:unit:<type>:...`）。`AddItemToStock` / `AddUnitToStock` /
  `RemoveItemFromStock` / `RemoveUnitFromStock` / `SetAllItemTypeSlots` /
  `SetAllUnitTypeSlots` 共 6 个 native 由 bridge 执行；`AddItemToAllStock` /
  `AddUnitToAllStock` / `RemoveItemFromAllStock` / `RemoveUnitFromAllStock` 仍留 Lua
  （需遍历存活单位），但经同一 VM 代理写入并同步全部单位库存。SIM 的
  `ctx.game.world.stock` 改为 live 代理（items/units/by_unit/item_type_slots/
  unit_type_slots），`items[type]` 返回 current/max live 条目、不存在返回 nil；
  `by_unit[unitId]` 返回与 `ctx:unit_state(unit).stock` 同一个单位库存代理（缓存按
  unit handle id）。新增 `ctx.ensure_unit_stock` 钩子（在 `Ctx:unit_state` 中调用），
  在 JASS-first bridge 写入后懒挂单位库存代理。stateful
  合计 471。
- **状态型 common 第四十一切片（race-select / player leaderboard / multiboard suppress）**
  已迁移：`SetPlayerRaceSelectable` 写 player VM 的 `race_selectable` 字段；
  `PlayerSetLeaderboard` 将 leaderboard handle id 写入 player VM 的 `leaderboard` 字段，
  Lua PlayerGetLeaderboard 改为按 id 包装并校验句柄有效性（Get 仍留 Lua）；
  `MultiboardSuppressDisplay` 写既有 `0xFFFF0003` 的 suppressed object-field（Lua 包装
  同步 ctx.game 字段）。另将 `UnitShareVision`（原本仅校验 unit/player、无状态效果）作为
  非状态空操作按 common.j 声明迁入 bridge。stateful 合计 474，非状态桩合计 44。
- **状态型 common 第四十二切片（SetPlayerState 事件钩子）已迁移**：`SetPlayerState`
  现由 VM bridge 执行：先读旧值、写 VM player_state map、再经 registry 回调调用 Lua
  `ctx.player_state_hook`（新增 `set_player_state_hook` C API 与 Shared
  player_state_hook_ref），从而保留 TriggerRegisterPlayerStateEvent 的比较/触发语义；
  JASS 直接调用与 Lua 包装共享同一 VM map（Lua 包装仍走原路径）。stateful 合计 475。

## 缺口 1：1.32.8 API 声明不完整（离线检查的主要缺口）

与 Warcraft III 脚本对比（1.27.1 与 1.32.8 的 `Common.j` / `Blizzard.j`）：

| 对象 | 1.27.1 | 1.32.8 |
| --- | --- | --- |
| VM/common.j 的 native | 全部覆盖（VM 1162；实际 1160，另 2 个扩展名） | **缺 374** |
| 类型 | 全部覆盖（VM 93；实际 91，另 2 个扩展类型） | **缺 43** |
| 常量 | 全部覆盖（426/426） | **缺 1253** |
| Blizzard.j 函数声明（`jass.code`） | 全部覆盖（API 925；实际 923） | **缺 62** |

1.32.8 缺失 native 的构成：`Blz*` 283 个、`Automation*` 4 个、其余 87 个
（`ConvertAbility*`、`ConvertUnitWeapon*`、`ConvertFrame*`、`MathRound`、
`RequestExtra*`、`TriggerRegisterCommandEvent` 等）。
缺失类型主要是 frame / ability / unit / item 字段枚举及
`framehandle`、`oskeytype`、`subanimtype` 等。
缺失常量主要来自 `ABILITY_*`（727）、`OSKEY_*`（189）、`UNIT_*`（119）、
`SUBANIM_*`（52）、`ORIGIN_*`（23）等。

后果：对 1.32.8 的 `war3map.j`，`--check` 会把合法的 `Blz*` / 新常量报告为
未知函数/未知常量（目前 API 数据库是 1.27 时代数据）。
如果目标是检查 Reforged/1.32 地图，**需要按版本补齐 common.j 与 Blizzard.j 目录**；
若只检查 1.27 地图，这一项不缺声明。

## 缺口 2：568 个 common.j native 仍由 Lua 实现

在 SIM 集成中，以下 common.j native 仍由 Lua hook 提供状态/执行；
VM 目前只拥有它们的声明，不拥有实现与状态：

| Lua 源文件（主要归属，已去重） | 剩余 common native |
| --- | ---: |
| `common_unit.lua`（单位/物品/可破坏物/英雄/技能/命令） | 295 |
| `common_ui.lua`（UI/effect…；timerdialog 7 + quest 16 + dialog 2 + fog 2 + image 8 + ubersplat/lightning 13 + leaderboard 23 + texttag/weather 7 + music/cinefilter 22 + sound 17 + multiboard 22 + cinematic subtitles 1 + sound environment 1 + PlayerSetLeaderboard/MultiboardSuppressDisplay 2 已迁移） | 65 |
| `common_data.lua`（pool/stock…；gamecache 26 + hashtable 97 + pool 4 + flush 3 已迁移） | 5 |
| `common_game.lua`（selection/资源/科技…；force 4 + fog enable 4 + camera 21 + 空操作/查询桩 21 + player 标量 21 + camera setup 9 + 可见性/结构查询桩 11 + ping/alliance/score 5 + player_state/tech/abilities 8 + SetPlayerState 1 + Player/GetLocalPlayer 2 + UnitShareVision 1 已迁移） | 19 |
| `common_event.lua`（timer/trigger/boolexpr/events…） | 81 |
| `common_world_ext.lua`（world 设置 19 + terrain/pathing/camera noise 10 + blight/fog 8 + doodad 2 + stock 6 迁移） | 27 |
| `common_meta_ext.lua`（defeatcondition 1 + start location 8 + map meta 9 + campaign/UI/diff/tax 14 + UI 输入显示 3 + player 关系/observer/race pref 4 + SetPlayerRaceSelectable 1 迁移） | 26 |
| `common_group.lua`（trackable…；group 4 + region 5 + rect 8 + location 9 等已迁移） | 35 |
| `common_core.lua`（仅 SaveGame/RestartGame/GetLocalizedHotkey；RNG 3 + 游戏状态 10 + 游戏类型 2 + time 3 + 9 个桩已迁移） | 3 |
| `common_event_ext.lua` | 11 |
| `common_data_ext.lua` | 1 |
| **合计** | **568** |

另外，`common_unit.lua` 等还有 13 个名字在两处重复登记（上面按主要归属计入）。
这些实现里没有“未实现 common native”；缺口是**实现/状态还在 Lua**，
不是声明缺失。若最终目标只是静态检查，这一项不是阻塞项；若要让执行也完全在
VM 内，则需要按子系统迁移状态模型。

已迁移：`common_core` 的 RNG 3 个（`SetRandomSeed`、`GetRandomInt`、`GetRandomReal`）
与游戏状态 5 个（`GetGameSpeed`、`SetGameSpeed`、`GetGameDifficulty`、
`SetGameDifficulty`、`PauseGame`）；`common_data` 的 gamecache 26 个；hashtable 97 个
（含 `common_data_ext` 的 `HaveSavedHandle`/`RemoveSavedHandle`）；本轮新增
`EndGame` 与游戏类型 2 个、pool 权重状态 4 个，共 138 个状态型 native；另有 9 个 core
非状态存档/放置/常量桩（`SaveGameExists`、`LoadGame`、`SaveGameCache`、
`ReloadGameCachesFromDisk`、`ReloadGame`、`GetGamePlacement`、`SetGamePlacement`、
`GetTournamentFinishSoonTimeRemaining`、`GetGameTypeSelected`）迁入 bridge；随后新增
time/game state 4 个、core setter 3 个、group 4 个、force 4 个、region 5 个、rect 8 个、
location 9 个、timerdialog 7 个、quest 16 个、dialog/defeat/fog 5 个、image 8 个与
ubersplat/lightning 13 个、leaderboard 23 个、texttag/weather 7 个、music/cinefilter 22 个，
sound 17 个、multiboard 22 个、start location 8 个、map meta 9 个，状态型合计 332 个。
随后新增 campaign/UI flags/difficulty/tax 14 个，状态型合计 346 个。
随后补全 ShowInterface/ForceUIKey/ForceUICancel 3 个，状态型合计 349 个。
随后新增 world 设置 19 个，状态型合计 368 个。
随后新增 terrain/pathing/camera noise 10 个，状态型合计 378 个。
随后新增 blight/fog state 8 个，状态型合计 386 个。
随后新增 fog enable 4 + doodad animation 2 个，状态型合计 392 个。
随后新增 camera 21 个，状态型合计 413 个。
随后新增 ForceCinematicSubtitles 1 个（状态型合计 414 个）与 21 个非状态空操作/查询桩
（非状态桩合计 30 个，含 9 个 core 桩）。
随后新增 player 标量状态 21 个，状态型合计 435 个。
随后新增 camera setup 9 个（状态型合计 444 个）与 11 个可见性/结构常量查询桩
（非状态桩合计 41 个）。
随后新增 ping 2 + alliance 2 + player score 1 个，状态型合计 449 个。
随后新增 player_state（GetPlayerState）1 + tech 6 + abilities 1 个，状态型合计 457 个；
SetPlayerState 随后迁入 bridge，并通过 player_state_hook 维持玩家状态事件。
随后新增 IsPlayerAlly/IsPlayerEnemy/IsPlayerObserver/IsPlayerRacePrefSet 4 个，状态型
合计 461 个；race_selectable 迁入 player VM 标量字段。
随后新增 FlushGameCache/FlushParentHashtable/FlushChildHashtable 3 个与
NewSoundEnvironment 1 个（状态型合计 465 个），以及 Player/GetLocalPlayer 2 个 handle
解析 native（非状态桩合计 43 个）。
随后新增 stock 6 个，状态型合计 471 个。
随后新增 SetPlayerRaceSelectable/PlayerSetLeaderboard/MultiboardSuppressDisplay 3 个
（状态型合计 474 个）与 UnitShareVision 1 个非状态空操作（非状态桩合计 44 个）。
随后新增 SetPlayerState 1 个（带 Lua 玩家状态事件钩子），状态型合计 475 个。
建议后续迁移顺序（从自包含到强耦合）：

1. `common_data`（hashtable/game cache/pool）——状态较独立；
2. `common_group`（group/region/force/trackable）；
3. `common_core` + `common_game`（time/random/game state/camera）；
4. `common_event`（timer/trigger/boolexpr，必须与 SIM 调度器统一）；
5. `common_unit`（295，依赖单位/世界状态，最大）；
6. `common_ui`（208，部分仅表现层/可安全默认值，但测试会检查 Lua 状态）。

## 原缺口 3（已补齐）：核心 VM 自动使用内置 common.j

- `Host::build_natives` 现在默认注册 75 个纯 common.j 实现；DLL bridge 不再单独
  注册纯函数，只负责跳过这些名字的 Lua hook。
- 新增 `Engine::load_with_common`：自动把内置 common.j 放到 sources 最前面，
  Rust 嵌入方可直接使用内置 common.j，无需 SIM/Lua hook。
- `jass-vm` CLI 默认 prelude 已从最小 `prelude/core.j` 改为内置 common.j +
  `prelude/host_extras.j`（`Print`、`GetGameTime`）；`--prelude` 或 `--no-core`
  仍可选择自己的 prelude 或禁用默认 prelude。

仍需注意的运行期边界：

- `Host` 自带 33 个状态型 common 名（timer/trigger/player/random/time 等）；
  SIM 集成时其中除 `ExecuteFunc` / `TriggerSleepAction` 保留、RNG 3 个由 bridge 状态
  实现外，其余被 Lua hook 覆盖，Host 的 timer/trigger/player 状态与 SIM 的 Lua 状态
  并不共享。另有游戏状态 5 个（RNG 之外）由 bridge 状态实现；`ctx.game` 的对应字段
  是 VM 代理。RNG 的 SIM 适配器使用 bridge 状态（不是 Host 的内部 RNG），但两边算法一致。
- `TriggerSleepAction` 仍未与 SIM 调度器合并；`ExecuteFunc` /
  `TriggerSleepAction` 是保留内置，不能通过 `vm:register_native` 覆盖。

## 缺口 4：静态检查边界

- `run --check` 的 Lua 部分会做 `loadfile` 语法检查，并用轻量词法扫描校验
  **字面量 `require` 目标**（`require 'x'`、`require("x")`、`require [[x]]`，
  搜索顺序与 `Runtime:add_script_path` 的脚本目录/`--path`/`package.path` 一致；
  SIM 启动时预装的 `sim`、`jass.*`、`network` 等模块视为可解析）。
  注释/字符串内的 require 不算；动态 `require(variable)`、`pcall(require, 'x')`
  等间接形式不检查；未定义全局、运行时语义仍需 `--time 0` 或定向测试。
- JASS 检查不检查“声明的 native 是否有实现”（这对离线检查是合理的），
  也不执行全局初始化；它检查的是语法/类型/名称/参数/重复声明。
- `vm:check` 的扩展 prelude 由调用方提供；`run --check` 自动从
  `data/api_db.lua` 生成（1.27 时代）。如果直接调用 DLL 且不传扩展声明，
  只能看到 common.j 范围。
- 若地图把完整的 `Blizzard.j` 函数实现直接内联进 `war3map.j`，当前扩展 prelude
  已把这些名字声明为 native，会与脚本内实现发生重复声明；这种“整包脚本”场景
  需要单独处理。

## 下一步优先级

1. **P0**：补 1.32.8 的 common.j / Blizzard.j 声明目录，并提供版本选择
   （至少让 `--check` 可按地图版本使用 1.27 或 1.32 目录）。
2. **P2**：状态型 common 实现迁移（若最终要求执行也在 VM；
   按上面的 1→6 顺序）。
3. **P2**：`TriggerSleepAction` 与 SIM 调度器合并；决定保留 native 的覆盖方式。
