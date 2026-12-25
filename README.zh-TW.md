# 魔獸虛擬 SIM · Warcraft III Lua 離線模擬器

[简体中文](README.md) | [English](README.en.md) | **繁體中文**

在 Windows 上不啟動 Warcraft III，直接載入地圖／框架的 Lua 原始碼，推進虛擬時間，
定位錯誤與句柄洩漏，並驗證物編、JASS 初始化與地圖邏輯。本專案同時是一個通用 **AI Skill**：
放到任意魔獸地圖倉庫的 `.github\skills\warcraft-sim\`，即可讓 AI 依統一流程使用 SIM。

## 核心能力

- **語法與執行錯誤**：以真實 Lua 5.3.5 執行，擷取語法／載入／回呼錯誤、nil 存取、參數型別錯誤與死迴圈。
- **虛擬時間**：計時器、觸發器、事件與排程器回呼依虛擬時鐘推進，支援 `--warmup`、`--sample`。
- **句柄與洩漏**：追蹤 location、group、timer、trigger、frame 等句柄的建立／銷毀／參考，回報洩漏位置與銷毀後使用。
- **JASS native**：`jass.common`／`code`／`japi`／`ai` 註解 native 3490/3490 皆有本機實作；多數為狀態模型，不等同真實引擎。
- **物編資料**：`jass.slk` 從 `data/lni/Custom/*.ini` 讀取基礎物件；`--map` 疊加地圖 `table/*.ini`。
- **JASS 初始化**：由 Rust 原始碼級 JASS 虛擬機器（`bin/jass_vm.dll`）解析並執行 `war3map.j` 的 `globals`／`config`→`main`；`common.j` 聲明／常數與純函式在 VM 內直接執行，狀態型 native 經 host hook 呼叫 SIM；Lua 端不再內建 JASS 解譯器。
- **宿主函式庫**：`jass.log/console/runtime/debug/hook/bignum/message/selector/storm` 等，以及 `jass.japi` 常見平台擴充。
- **戰鬥輔助**：基於物編的簡化傷害／護甲／攻防／攻速／射程模擬與 `sim.combat` 介面。
- **AI Skill**：一次性 `sim` 斷言腳本、報告輸出、明確能力邊界與安裝器。

## JASS 虛擬機器（Rust DLL）

JASS 的詞法、語法、型別檢查、位元組碼執行與全域變數由 Rust `jass-vm` 負責，Lua 端不再
維護另一套 JASS 解析／解譯器：

- `bin/jass_vm.dll`：32 位元 Windows Lua 5.3 C 模組（入口 `luaopen_jass_vm`），由
  `jass-vm/crates/jass-vm-lua` 建置；
- `src/sim/jass_prelude.lua`：執行時由 `data/api_db.lua` 只產生 non-common 擴充聲明
  （`jass.code` / `jass.japi` / `jass.ai`）；`common.j` 的型別、native 與常數由 VM 內建；
- `src/sim/modules/globals.lua`：`jass.globals` 的 Lua 端全域變數表／陣列代理與入口排程，
  呼叫 DLL 執行 `war3map.j`。JASS native 呼叫經 hook 回到 SIM 的
  `jass.common`／`code`／`japi`／`ai` 實作；JASS `code` 值會轉成 Lua 回呼，交由 SIM 的
  觸發器／排程器呼叫，因此 JASS 條件與動作仍依虛擬時間驅動。
- **句柄 ID 分配與計數在 VM 內**：`jass-vm` 的 `HandleAllocator` 維護
  `created_total`／`destroyed_total`／`alive`／`max_id`／各型別 `counts`，DLL 提供
  `handle_alloc`／`handle_release`／`handle_stats`／`handle_count`。`src/sim/handle.lua`
  只保留句柄狀態、代理與洩漏定位，不再於 Lua 內累加計數；`sim/jass_vm.lua` 讓每個
  runtime 與 `jass.globals` 共用同一個 VM，啟動期的 player 句柄也由 VM 計數。
- **非 common native 的 Lua 綁定 API**：`vm:register_native(name, callback)`／
  `vm:unregister_native(name)`／`vm:registered_natives()` 可把 `japi`、Blizzard.j、
  common.ai 等非 `common.j` 函式註冊進 VM（逐函式優先，未綁定名稱回退通用 hook）。
- **common.j 聲明／型別／常數已內建 VM**：`jass-vm/src/common.j` 保存 93 個句柄型別、
  1162 個 native 聲明與 426 個常數；`vm:load` 自動先載入它，Lua 擴充 prelude 只含
  non-common 模組。空 prelude 也能使用 `common.j` 型別與列舉常數；核心 `Host` 已預設
  註冊 75 個純函式，`Engine::load_with_common` 與 `jass-vm` CLI 預設 prelude 也使用
  內建 common.j（另加 `Print`／`GetGameTime` 兩個宿主擴充）。
- **common.j 純函式已內建 VM（階段一／二）**：75 個不依賴 SIM 世界狀態的 common.j
  native（`Convert*`、轉換／字串／數學、`GetHandleId` 等）由 Rust VM 直接執行，JASS
  呼叫不再經過 Lua hook；狀態型 common 除已遷移的 475 個外仍暫由 VM native API
  綁定 SIM；另有 44 個非狀態樁（9 個 core 存檔／放置／常數樁 + 21 個空操作／查詢樁 +
  11 個可見性／結構常數查詢樁 + 2 個 Player/GetLocalPlayer handle 解析查詢 +
  1 個 UnitShareVision 空操作）
  已遷入 bridge。目前改動僅在
  `feat/jass-vm-dll`，`main` 維持 `v1.0.0`。
- **狀態型 common 遷移：RNG 切片**：`SetRandomSeed`／`GetRandomInt`／`GetRandomReal`
  的狀態已移入 VM bridge（xorshift64*，與 SIM `U.rng` 序列一致）；`ctx.rng` 改為 VM
  適配器，JASS 與 Lua／AI／BJ／戰鬥呼叫共享同一條隨機序列。
- **狀態型 common 遷移：遊戲狀態切片**：`GetGameSpeed`／`SetGameSpeed`／
  `GetGameDifficulty`／`SetGameDifficulty`／`PauseGame` 已移入 VM bridge；
  `ctx.game.speed`／`difficulty`／`paused` 改為 VM 元表代理（直接讀寫同樣生效），
  AI 難度映射、JAPI `NetSetGameSpeed`、Blizzard.j 電影模式等繼續共用狀態。
- **狀態型 common 遷移：gamecache 切片**：`FlushGameCache`／`FlushStoredMission` 與
  24 個 `Store*/GetStored*/HaveStored*/FlushStored*/SyncStored*` 由 VM cache 狀態執行；
  gamecache Lua 包裝與 JASS 原生共享 VM 條目，`RestoreUnit` 從 VM cache 讀取。
- **狀態型 common 遷移：hashtable 切片**：97 個 `Save*/Load*/HaveSaved*/RemoveSaved*`、
  `FlushParentHashtable`、`FlushChildHashtable` 由 VM typed hashtable 狀態執行；
  `state.parents` 保留為相容代理，JAPI `handle_type` 與全部 `*Handle` 類型繼續可用。
- **狀態型 common 遷移：core/pool 切片**：`EndGame`、`IsGameTypeSupported`、
  `SetGameTypeSupported` 與 unit/item pool 權重狀態遷入 VM；`ctx.game.ended` 為代理欄位，
  `PlaceRandom*` 用 VM RNG + VM pool 狀態加權抽取（世界物件建立仍由 Lua 完成）。
- **core 存檔／放置／常數樁遷移**：`SaveGameExists`、`LoadGame`、`SaveGameCache`、
  `ReloadGameCachesFromDisk`、`ReloadGame`、`GetGamePlacement`、`SetGamePlacement`、
  `GetTournamentFinishSoonTimeRemaining`、`GetGameTypeSelected` 由 bridge 回傳相容預設值。
- **狀態型 common 遷移：time/game state 切片**：`GetIntegerGameState`、`GetFloatGameState`、
  `GetTimeOfDayScale`、`SuspendTimeOfDay` 由 VM bridge 執行；`ctx.game.time_of_day`／
  `time_scale`／`tod_suspended`／`time_of_day_start` 與 int/float game state 表遷入 VM。
- **狀態型 common 遷移：core 收尾**：`SetIntegerGameState`、`SetFloatGameState`、
  `SetTimeOfDayScale` 遷入 VM bridge；`game_time`／`day_length` 與 Lua 事件鉤子（弱值盒）
  保持 game-state 邊緣事件。`common_core.lua` 僅剩 `SaveGame`／`RestartGame`／
  `GetLocalizedHotkey`。
- **狀態型 common 遷移：group 切片**：單位組成員表（有序 list + set）遷入 VM；
  `GroupAddUnit`／`GroupRemoveUnit`／`GroupClear`／`IsUnitInGroup` 由 bridge 執行；
  `state.list`／`state.set` 保留透明代理，`ForGroup`／枚舉仍由 Lua 遍歷 VM 狀態。
  另修正跨 runtime 失效 group 被 `bj_lastCreatedGroup` 重用的問題。
- **狀態型 common 遷移：force 切片**：玩家組成員索引表遷入 VM；
  `ForceAddPlayer`／`ForceRemovePlayer`／`ForceClear`／`IsPlayerInForce` 由 bridge
  執行；`state.list`／`state.set` 保持玩家索引代理，`ForForce`／`ForceEnum*` 仍由 Lua
  遍歷 VM 狀態；新增 player handle id → index 映射及 force 句柄歸屬校驗。
- **狀態型 common 遷移：region 切片**：區域矩形容器遷入 VM；`RegionAddCell`／
  `RegionClearCell`／`IsPointInRegion` 由 bridge 執行，`state.rects` 保留矩形快照列表
  代理，區域 enter/leave 事件檢測與 `RegionAddRect`／`RegionClearRect` 繼續共用 VM 狀態。
- **狀態型 common 遷移：rect 切片**：矩形座標遷入 VM；`GetRectMin*/Max*/Center*`、
  `SetRect`、`MoveRectTo` 與 `RegionAddRect`／`RegionClearRect` 由 bridge 執行；
  rect 狀態保留 minx/miny/maxx/maxy 透明屬性代理，`bj` 初始區域／可玩區域 rect 重建。
- **狀態型 common 遷移：location 切片**：點座標遷入 VM；`GetLocationX/Y/Z`、
  `MoveLocation`、`IsLocationInRegion`、`RegionAddCellAtLoc`／`RegionClearCellAtLoc`、
  `MoveRectToLoc`、`SetRectFromLoc` 由 bridge 執行；所有 location 建立路徑統一掛
  x/y/z 透明屬性代理。
- **狀態型 common 遷移：timerdialog 切片**：計時器視窗狀態（timer／title／顏色／speed／
  real_time_remaining／decoupled／shown）遷入 VM；7 個 TimerDialog* 屬性／顯示函式由
  bridge 執行，透明欄位／顏色／句柄代理相容現有 UI／BJ 測試與程式碼。
- **狀態型 common 遷移：quest／questitem 切片**：quest 純量欄位、questitem 欄位與
  quest.items 列表遷入 VM；16 個 Quest*／IsQuest*／QuestItem* 函式由 bridge 執行；
  新增通用 object-field 純量儲存與透明欄位／列表代理。
- **狀態型 common 遷移：dialog／defeatcondition／fogmodifier 切片**：dialog 的
  message、shown 標記、buttons 列表與 button 欄位，defeatcondition description、
  fogmodifier running 遷入 VM；2 個 Dialog* + 1 個 DefeatCondition* + 2 個 FogModifier*
  函式由 bridge 執行，透明欄位／列表／map 代理相容現有程式碼與測試。
- **狀態型 common 遷移：image 切片**：image 的尺寸／位置／原點／渲染旗標／型別／高度與
  RGBA 顏色遷入通用 object-field 儲存（新增 Real 欄位）；8 個 ShowImage／SetImage*
  函式由 bridge 執行，透明純量／顏色快照代理相容現有 UI／BJ 測試。
- **狀態型 common 遷移：ubersplat／lightning 切片**：ubersplat 的座標／顏色／渲染／顯示
  狀態與 lightning 的 code／可見性／兩端座標／RGBA 顏色遷入 VM；5 個 Ubersplat* 與 8 個
  Lightning／MoveLightning* 函式由 bridge 執行，透明純量／顏色快照代理相容現有程式碼。
- **狀態型 common 遷移：leaderboard 切片**：排行榜 label／顏色／樣式／shown／size 與全部
  items 遷入 Rust VM 型別化狀態；23 個 Leaderboard* 函式由 bridge 執行；SIM 包裝改為
  VM 操作，狀態以唯讀快照（`vm:lb_snapshot`）相容測試與除錯欄位讀取。
- **狀態型 common 遷移：texttag／weathereffect 切片**：texttag 全部屬性與排程欄位、
  weathereffect enabled 遷入通用 object-field 儲存；6 個 SetTextTag* 與
  EnableWeatherEffect 由 bridge 執行；TextTag 排程欄位由 Lua 排程器經同一透明代理讀寫。
- **狀態型 common 遷移：music／cinefilter 全域狀態**：音樂與電影濾鏡狀態遷入通用
  object-field 儲存（固定狀態 id），22 個 PlayMusic*／SetMusic*／CineFilter* 函式由
  bridge 執行；`ctx.game.music` 與 `ctx.game.cine_filter` 保留透明欄位／顏色／UV／
  map_music 代理，並在安裝時初始化以相容 JASS-first 存取。
- **狀態型 common 遷移：sound 切片**：sound 的全部音訊屬性、位置／cone／velocity／
  stacked 與排程欄位遷入通用 object-field 儲存；17 個 SetSound*／GetSound*／
  RegisterStackedSound／AttachSoundToUnit 函式由 bridge 執行；Lua 排程／銷毀邏輯經同一
  透明代理讀寫 VM 欄位。
- **狀態型 common 遷移：multiboard 切片**：多面板 meta 與全部 cell 狀態遷入 Rust VM
  型別化狀態；22 個 Multiboard*／IsMultiboard* 函式由 bridge 執行；SIM 保留 live
  items／row／cell 代理與唯讀 meta 快照，item handle→(board,row,col) 映射寫入 VM。
- **狀態型 common 遷移：start location／prio 切片**：出生點 defined 座標與 prio 槽位
  遷入通用 object-field 儲存；8 個 DefineStartLocation*／GetStartLocationX/Y／
  *StartLocPrio* 函式由 bridge 執行；`ctx.game.start_locations` 保留 live map 代理。
- **狀態型 common 遷移：map meta／players／teams 切片**：map description／flag／教學／
  重開／錄影／玩家數／隊伍數遷入固定狀態 id 的 object-field 儲存；9 個 SetMapDescription／
  SetTutorialCleared／DisableRestartMission／SetMapFlag／IsMapFlagSet／SetPlayers／
  SetTeams／GetPlayers／GetTeams 由 bridge 執行；`ctx.game.meta` 保留 raw 後備表 + VM
  欄位／flag map 代理。修正 JASS enum（Value::Handle）取整數為 0 的問題。
- **狀態型 common 遷移：campaign／UI flags／difficulty／tax 切片**：campaign
  available／missions／buttons 與 menu_race／force_select_*、UI occlusion／user_control／
  user_ui／reserved_local_hero_buttons、default_difficulty 與稅率遷入 VM object-field；
  14 個 SetCampaign*／SetMissionAvailable／UI／難度／稅率函式由 bridge 執行；
  `ctx.game.campaign`／`meta.ui` 保留 raw 後備表 + VM 巢狀 map 代理。
- **狀態型 common 遷移：UI 輸入／顯示狀態補全**：`interface_visible`／`interface_fade`／
  `interface_last`／`forced_keys` 列表／`last_forced_key`／`force_ui_cancel_count`／
  `last_force_ui_cancel_at` 遷入 UI 固定狀態；`ShowInterface`／`ForceUIKey`／
  `ForceUICancel` 由 VM bridge 執行；`meta.ui.forced_keys` 保留 live 列表代理。
- **狀態型 common 遷移：world 設定切片**：world 的 filters／densities／volume／
  environment／fog（terrain/legacy/unit）遷入固定狀態 id 的 object-field 儲存；19 個
  *FilterState／*Density／VolumeGroup*／SetSkyModel／SetTerrainFog*／SetWater* 函式由
  bridge 執行；`ctx.game.world` 保留 raw 後備表 + 巢狀 live 代理並在安裝時預初始化。
- **狀態型 common 遷移：terrain／pathing／camera noise 切片**：terrain defaults／
  tiles／cliffs、pathing（圖塊×pathingtype）與 camera_noise source／target 遷入 world
  固定狀態；10 個 GetTerrain*／SetTerrain*／IsTerrainPathable／CameraSet*Noise* 函式由
  bridge 執行；`world.terrain/pathing/camera_noise` 保留巢狀 live 代理。
- **狀態型 common 遷移：blight／fog state 切片**：枯化 cells+ops 與戰爭迷霧
  player×圖塊 cells+ops 遷入 world 固定狀態；5 個 SetBlight*／IsPointBlighted 與 3 個
  SetFogState* 函式由 bridge 執行；`world.blight/fog_states/fog_state_ops` 保留列表／
  行代理並相容測試直讀。
- **狀態型 common 遷移：fog enable／doodad animation**：`fog_enabled/fog_mask_enabled`
  遷入固定狀態，4 個 FogEnable/IsFogEnabled/FogMaskEnable/IsFogMaskEnabled 由 bridge
  執行；doodad animation 請求列表遷入 world ops 儲存，2 個 SetDoodadAnimation* 由
  bridge 執行；`world.doodad_animations` 保留 live 列表代理。
- **狀態型 common 遷移：camera 切片**：鏡頭純量、camera fields map 與 bounds 陣列遷入
  固定狀態；21 個 GetCamera*／SetCamera*／PanCamera*／ResetToGameCamera／
  CameraSetSmoothingFactor 函式由 bridge 執行；`ctx.game.camera` 保留 raw 後備表 + VM
  純量／fields map／bounds live 代理並預初始化。
- **cinematic subtitles + 非狀態空操作／查詢樁**：`ForceCinematicSubtitles` 的狀態遷入
  固定狀態；common_game 的 20 個空操作與 `GetCameraMargin` 查詢共 21 個保持原語意
  遷入 bridge，宣告按 common.j 精確型別。
- **狀態型 common 遷移：player 純量狀態切片**：16 個玩家的 name／color／controller／
  slot_state／race／team／start_location／handicap／handicap_xp／selectable／online 等
  純量欄位遷入固定狀態；21 個 GetPlayer*／SetPlayer*／ForcePlayerStartLocation 函式由
  bridge 執行；`ctx.player_by_id`／handle rec.state 改為 raw 後備表 + VM 純量 live
  代理，透過 after_init_players 鉤子在玩家初始化後包裹。
- **狀態型 common 遷移：camera setup + 可見性常數查詢**：camerasetup 句柄的 x／y 與
  camerafield 欄位表遷入固定狀態，9 個 CameraSetup* 函式由 bridge 執行（fields 代理
  支援 __pairs）；CreateCameraSetup 仍建立 Lua 句柄並包裹狀態代理。另將 10 個可見性
  常數查詢與 GetPlayerStructureCount 共 11 個非狀態查詢樁按 common.j 精確宣告遷入 bridge。
- **狀態型 common 遷移：ping／alliance／player score**：`ctx.game.pings` 列表遷入 VM
  （2 個 PingMinimap* 由 bridge 執行）；玩家 alliance 表改為巢狀 live 代理（行支援
  __pairs），2 個 Get／SetPlayerAlliance 由 bridge 執行；`st.scores` 改為 live map
  代理，GetPlayerScore 由 bridge 執行。
- **狀態型 common 遷移：player_state／tech／abilities 映射**：`player_state`、
  `tech_researched`、`tech_count`、`tech_max`、`abilities` 改為 live map 代理並遷入
  `0xFFFF000B`；GetPlayerState、6 個科技函式與 SetPlayerAbilityAvailable 共 8 個由
  bridge 執行；SetPlayerState 於下一輪切片也遷入 bridge，並以玩家狀態事件鉤子維持事件檢查。
- **狀態型 common 遷移：player 關係／observer／race pref 查詢**：IsPlayerAlly／
  IsPlayerEnemy 由 VM alliance／team 計算；IsPlayerObserver 讀 VM player_state
  OBSERVER 列舉；IsPlayerRacePrefSet 讀 VM race 位元遮罩與 race_selectable 欄位；
  race_selectable 亦遷入 player 純量 VM 欄位。共 4 個 native 由 bridge 執行。
- **狀態型 common 遷移：hash flush／sound environment／player handle**：3 個
  FlushGameCache／FlushParentHashtable／FlushChildHashtable 清 VM cache／hashtable
  狀態；NewSoundEnvironment 的 sound_environment 遷入固定狀態；新增 index→player
  handle 反向映射，Player／GetLocalPlayer 回傳 VM 中真實 player handle。
- **狀態型 common 遷移：stock 切片**：全域／單位庫存遷入 world 固定狀態；6 個
  Add*／Remove*Stock、SetAllItem/UnitTypeSlots 由 bridge 執行；AllStock 系列仍留 Lua
  但經同一 VM 代理同步全部單位；world.stock 與 unit_state(unit).stock、by_unit[id]
  為 live 代理且 by_unit 與單位庫存同物件。
- **狀態型 common 遷移：race-select／player leaderboard／multiboard suppress**：
  SetPlayerRaceSelectable 寫 VM race_selectable；PlayerSetLeaderboard 以 handle id 存入
  player VM（Get 仍留 Lua 做有效性檢查）；MultiboardSuppressDisplay 寫既有多面板
  suppressed 欄位；另遷移 UnitShareVision 非狀態空操作。
- **狀態型 common 遷移：SetPlayerState 事件鉤子**：SetPlayerState 遷入 bridge（讀舊值、
  寫 VM player_state map、經 registry 回呼 Lua player_state_hook），JASS 直接呼叫與 Lua
  包裝共享 VM map，TriggerRegisterPlayerStateEvent 的比較／觸發語意保持。
- **離線程式碼檢查（不啟動 Warcraft、不執行腳本）**：`run.cmd <指令碼> --check` 會遞迴
  檢查主指令碼目錄、`--path` 與 `--map` 下所有 `.lua` 的語法，驗證字面量 `require`
  目標，並自動尋找 `war3map.j`
  做完整 JASS 語法／型別／名稱檢查（未知函式、參數數量／型別、重複宣告、回傳值等）。
  JASS 檢查使用 VM 內建 `common.j` + API 資料庫擴充宣告，不需要本機安裝 Warcraft，
  也不呼叫 native／不初始化全域；`vm:check(extension_prelude, script)` 提供結構化診斷。
- 完整 Rust 原始碼、測試與重建方式見 [jass-vm/README.md](jass-vm/README.md)。重建 DLL：
  `cd jass-vm` → `rustup target add i686-pc-windows-msvc` →
  `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc`，把產生的
  `jass_vm_lua.dll` 複製並重新命名為 `bin/jass_vm.dll`（`jass_vm_lua` 是 cargo 目標名稱，
  用於避開與 CLI 的 PDB 同名衝突；Lua 入口仍是 `luaopen_jass_vm`）。

## 快速開始

需要 Windows 與 PowerShell／cmd；`bin\lua53.exe`、`bin\lua53.dll` 與 `bin\jass_vm.dll`
已隨倉庫提供。若 Lua 執行環境不完整，請執行 `setup.cmd` 修復或下載官方 Lua 5.3 執行環境。

```powershell
# 查看命令列說明
.\run.cmd --help

# 離線檢查：Lua 語法 + JASS 語法／型別／名稱（不執行）
.\run.cmd "D:\MyMap\scripts\main.lua" --check

# 載入冒煙測試（0 秒，列出未實作 native，暫時略過初始化常駐句柄檢查）
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --time 0 --stubs 20 --no-leak --verbose

# 推進 10 秒，讀取地圖物編與 LNI 工程
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --map "D:\MyMap\package" --time 10 --sample 1 --json "D:\MyMap\build\sim-tmp\run.json"
```

`run.cmd` 會依自身位置解析執行器與資料目錄，可從任意目前目錄呼叫；地圖路徑建議使用絕對路徑。
結束碼：`0` 正常，`1` 有錯誤或 strict 洩漏，`2` 參數或環境錯誤。

### 常用選項

| 選項 | 作用 |
| --- | --- |
| `--check` | 不執行腳本的離線檢查：Lua 遞迴語法 + 字面量 require 目標 + `war3map.j` 的 JASS 語法／型別／名稱檢查 |
| `--time N` | 載入後推進 N 秒虛擬時間 |
| `--warmup N` | 先推進 N 秒再建立洩漏基準 |
| `--sample N` | 每 N 秒取樣一次句柄數量 |
| `--no-leak`／`--strict`／`--no-strict` | 控制洩漏檢查與結束碼 |
| `--stubs [N]` | 列出未實作的 native |
| `--verbose` | 顯示 print、日誌與遊戲訊息 |
| `--json FILE`／`--md FILE` | 匯出 JSON／Markdown 報告 |
| `--path DIR` | 追加 Lua 模組搜尋目錄，可重複 |
| `--map DIR` | 地圖工程／`table` 目錄，讀取 LNI 物編並自動尋找 `war3map.j` |
| `--data DIR` | `jass.storm`、產生檔案、`excel_data.lua` 的資料目錄 |
| `--war3map-j FILE` | 明確指定 JASS 初始化腳本 |
| `--compat [5.1]` | 相容舊地圖的 Lua 5.1 介面 |

完整參數與執行模型見 [SKILL.md](SKILL.md) 與 `run.cmd --help`。

## 作為 AI Skill 使用

將**整個專案目錄**放到地圖倉庫的 `.github\skills\warcraft-sim\`，或使用內建安裝器：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\install_skill.ps1" -TargetProject "D:\MyMap" -Force
```

安裝後 AI 會從該 skill 目錄的 [SKILL.md](SKILL.md) 取得觸發情境、標準流程、指令速查與安全邊界；
安裝器只複製執行器、原始碼、資料、Skill 資料與授權聲明，不會修改地圖腳本，也不會自動提交或推送。

- [SKILL.md](SKILL.md)：Agent Skill 主入口
- [references/recipes.md](references/recipes.md)：常用指令與一次性 `sim` 檢查腳本範本
- [references/boundaries.md](references/boundaries.md)：能力／非能力對照表
- [tools/install_skill.ps1](tools/install_skill.ps1)：Skill 安裝器

## 目錄結構

```text
.
├─ SKILL.md                    # AI Skill 入口與使用規範
├─ references/                 # Skill 邊界與範本
├─ tools/install_skill.ps1     # 安裝到地圖倉庫
├─ run.cmd / run.lua           # 執行器
├─ setup.cmd / setup.ps1       # Lua 執行環境修復／下載
├─ bin/                        # Lua 5.3.5、jass_vm.dll 與 LNI 解析函式庫
├─ src/                        # SIM 原始碼（jass_prelude.lua + DLL 介接）
├─ data/                       # api_db、meta 與 LNI 物編基礎資料
├─ jass-vm/                    # Rust JASS 虛擬機器原始碼、測試與授權
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README*.md                  # 多語言說明
```

雲端倉庫只保留執行、Skill 功能相關檔案與本說明；本機開發用的 `tests/`、`examples/`、
`docs/`、`third_party/` 與 `test.cmd` 等已加入 `.gitignore`，不隨倉庫發布。

## 物編與資料

- 基礎物編：`data/lni/Custom/*.ini`（預設）或 `data/lni/Melee/*.ini`（可用 `--lni-data` 切換）。
- 優先順序（低→高）：基礎 LNI → `--slk DIR` 額外 INI → `--map DIR` 的地圖 `table/*.ini`。
- `--map` 支援工程根、`table` 目錄本身、`map` 子目錄；新物件可依 `_parent` 繼承並重新計算戰鬥屬性。
- `data/lni/README.md` 說明基礎資料來源與欄位；`data/meta/` + `data/api_db.lua` 儲存 native 簽名與平台註解。

## 明確邊界

**這是離線狀態模擬器，不是 Warcraft III 引擎。**

- 不做渲染、模型／貼圖、音訊、尋路、碰撞、真實 UI 排版或完整輸入迴圈。
- 不讀取 MPQ/W3X/W3M 壓縮包，不產生／打包地圖，不注入遊戲程序。
- native 多為狀態模型或簡化公式，不等同引擎記憶體／平台行為；`ffi`、`lpeglabel` 為子集。
- 無真實 socket／HTTP／除錯器協定；`libxl.excel` 既支援舊 `excel_data.lua` 快照，也可透過
  Rust 建置的 `bin/xlsx_reader.dll` 直接解析 `.xlsx/.xlsm`（共用字串／富文字、樣式／日期、
  公式快取、合併儲存格、註解、超連結、資料驗證、條件格式、Excel 超級表／ListObject、
  自動篩選／排序、圖表／圖片、資料透視表／查詢表等）；加密 xlsx 與舊版二進位 .xls/.xlsb 不支援。
  其他 Lua 專案可透過 `ffi` 載入獨立分發的純 C ABI DLL：
  [`ffi/xlsx_reader_lua53_x86`](ffi/xlsx_reader_lua53_x86/) 與
  [`ffi/xlsx_reader_lua54_x86`](ffi/xlsx_reader_lua54_x86/)（均為 x86，自帶 `xlsx.lua`
  FFI 包裝與 JSON 解碼，不依賴 lua53/lua54 DLL）。
  同一目錄另有 `bignum`（大整數模冪／SHA-1）與 `jass_check`（JASS 解析／型別檢查）的
  Lua 5.3/5.4 x86 FFI 套件，清單與用法見 [`ffi/README.md`](ffi/README.md)。
- `jass.globals` 已由 Rust JASS 虛擬機器執行；涵蓋 JASS 語言與初始化流程，但遊戲 native 仍由
  SIM 的簡化實作／stub 提供。未知 JASS 函式仍依舊行為記錄警告並回退型別預設值；JASS 回呼中的
  `TriggerSleepAction` 暫未與 SIM 排程器合併；它不是 vJASS／Zinc 編譯器。
- SIM 通過只代表離線回歸證據，**不能取代真實遊戲內驗證**，也不能宣稱線上無問題。

詳細邊界見 [references/boundaries.md](references/boundaries.md)。

## 授權

- 本專案程式碼：MIT，見 [LICENSE](LICENSE)。
- 內建 Lua 5.3.5 與其他元件的授權聲明見 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- Warcraft III 與各平台相關名稱歸其權利人所有。

---

**語言 / Languages：** [简体中文](README.md) | [English](README.en.md) | 繁體中文
