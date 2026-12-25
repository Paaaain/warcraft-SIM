# Warcraft SIM · Offline Warcraft III Lua Simulator

[简体中文](README.md) | **English** | [繁體中文](README.zh-TW.md)

Run Warcraft III map/framework Lua on Windows **without launching the game**: advance virtual time,
find runtime errors and handle leaks, and validate object data, JASS initialization and map logic.
The project is also a reusable **AI Skill**: place it under `.github\skills\warcraft-sim\` in any
Warcraft map repository and let an AI follow a consistent SIM workflow.

## Highlights

- **Syntax and runtime errors**: real Lua 5.3.5 execution; catches syntax/load/callback errors, nil access, type errors and runaway loops.
- **Virtual time**: timers, triggers, events and scheduler callbacks advance on a virtual clock with `--warmup` and `--sample`.
- **Handles and leaks**: tracks creation/destruction/references of locations, groups, timers, triggers, frames, etc., and reports leak locations and use-after-free.
- **JASS natives**: local implementations for all 3490 annotated `jass.common` / `code` / `japi` / `ai` natives; most are state models, not engine-equivalent behavior.
- **Object data**: `jass.slk` loads base data from `data/lni/Custom/*.ini`; `--map` overlays map `table/*.ini`.
- **JASS initialization**: a Rust source-level JASS virtual machine (`bin/jass_vm.dll`) parses and runs `war3map.j` globals and its `config` → `main` chain; common.j declarations/constants and pure functions run inside the VM, while stateful natives call SIM through a host hook; Lua no longer carries a JASS interpreter.
- **Host libraries**: `jass.log/console/runtime/debug/hook/bignum/message/selector/storm` and compatibility extensions in `jass.japi`.
- **Combat helpers**: simplified damage/armor/attack-speed/range simulation and the `sim.combat` API.
- **AI Skill**: disposable `sim` assertion scripts, reports, explicit boundaries and an installer.

## JASS virtual machine (Rust DLL)

JASS lexing, parsing, type checking, bytecode execution and global storage live in the Rust
`jass-vm`; there is no Lua-side JASS parser/interpreter any more:

- `bin/jass_vm.dll`: a 32-bit Windows Lua 5.3 C module (`luaopen_jass_vm`), built from
  `jass-vm/crates/jass-vm-lua`;
- `src/sim/jass_prelude.lua`: generates only non-common extension declarations
  (`jass.code` / `jass.japi` / `jass.ai`) from `data/api_db.lua`; the VM embeds
  `common.j` types, natives and constants itself;
- `src/sim/modules/globals.lua`: the `jass.globals` Lua adapter for global/array proxies and
  entry scheduling; it asks the DLL to run `war3map.j`. JASS native calls are hooked back to
  SIM's `jass.common` / `code` / `japi` / `ai` implementations, and JASS `code` values become
  Lua callbacks driven by SIM's trigger/scheduler.
- **Handle IDs and counters live in the VM**: `HandleAllocator` in `jass-vm` owns
  `created_total` / `destroyed_total` / `alive` / `max_id` / per-type `counts`, exposed by the
  DLL as `handle_alloc` / `handle_release` / `handle_stats` / `handle_count`.
  `src/sim/handle.lua` keeps only state/proxies/leak metadata and no longer increments
  counters; `sim/jass_vm.lua` shares one VM per runtime with `jass.globals`, so boot-time
  player handles are counted by the VM too.
- **Lua native binding API for non-common functions**: `vm:register_native(name, callback)` /
  `vm:unregister_native(name)` / `vm:registered_natives()` bind individual functions from
  `japi`, Blizzard.j, common.ai and other non-`common.j` modules into the VM; per-name binds
  take precedence, and unbound names fall back to the generic hook.
- **Built-in common.j declarations/types/constants**: `jass-vm/src/common.j` contains 93
  handle types, 1162 native declarations and 426 constants; `vm:load` always loads it first,
  so an empty Lua prelude can still use common.j types and enum constants. The core `Host`
  now registers the 75 pure functions by default; `Engine::load_with_common` and the
  `jass-vm` CLI default prelude also use built-in common.j (plus `Print`/`GetGameTime`
  host extras).
- **Built-in common.j pure functions (phases 1–2)**: 75 stateless common.j natives
  (`Convert*`, conversions, strings, math, `GetHandleId`, …) execute inside the Rust VM
  instead of the Lua hook. Apart from the 475 migrated stateful natives, stateful
  common.j natives are still bound from Lua through the VM native API for now. Forty-four
  non-stateful stubs were also moved into the bridge (nine core save/placement/constant
  stubs, 21 no-op/query stubs, 11 visibility/structure constant queries, and 2
  Player/GetLocalPlayer handle queries, and 1 UnitShareVision no-op). These changes live on
  `feat/jass-vm-dll`; `main` stays at `v1.0.0`.
- **Stateful common migration: RNG slice**: `SetRandomSeed` / `GetRandomInt` / `GetRandomReal`
  state now lives in the VM bridge (xorshift64*, sequence-compatible with SIM `U.rng`);
  `ctx.rng` is a VM adapter so JASS and Lua/AI/BJ/combat share one random sequence.
- **Stateful common migration: game-state slice**: `GetGameSpeed` / `SetGameSpeed` /
  `GetGameDifficulty` / `SetGameDifficulty` / `PauseGame` state now lives in the VM bridge;
  `ctx.game.speed` / `difficulty` / `paused` are VM metatable proxies (direct reads/writes
  work too), shared by AI difficulty mapping, JAPI `NetSetGameSpeed`, Blizzard.j cinematic
  mode, etc.
- **Stateful common migration: gamecache slice**: `FlushGameCache` / `FlushStoredMission`
  and 24 `Store*/GetStored*/HaveStored*/FlushStored*/SyncStored*` natives use VM cache state;
  JASS natives and Lua gamecache wrappers share VM entries, and `RestoreUnit` reads the
  saved unit id from VM cache.
- **Stateful common migration: hashtable slice**: 97 `Save*/Load*/HaveSaved*/RemoveSaved*`,
  `FlushParentHashtable` and `FlushChildHashtable` natives use typed VM hashtable state;
  `state.parents` remains a compatibility proxy, preserving JAPI `handle_type` and all
  `*Handle` value types.
- **Stateful common migration: core/pool slice**: `EndGame`, `IsGameTypeSupported`,
  `SetGameTypeSupported` and unit/item pool weights now live in VM state; `ctx.game.ended`
  is a proxy field, and `PlaceRandom*` selects with VM RNG from VM pool state while Lua
  still creates the world objects.
- **Core save/placement/constant stubs**: `SaveGameExists`, `LoadGame`, `SaveGameCache`,
  `ReloadGameCachesFromDisk`, `ReloadGame`, `GetGamePlacement`, `SetGamePlacement`,
  `GetTournamentFinishSoonTimeRemaining` and `GetGameTypeSelected` now return compatible
  defaults from the bridge.
- **Stateful common migration: time/game-state slice**: `GetIntegerGameState`,
  `GetFloatGameState`, `GetTimeOfDayScale` and `SuspendTimeOfDay` run in the VM bridge;
  `ctx.game.time_of_day` / `time_scale` / `tod_suspended` / `time_of_day_start` and the
  int/float game-state tables now live in VM state.
- **Stateful common migration: core finish**: `SetIntegerGameState`, `SetFloatGameState`
  and `SetTimeOfDayScale` now run in the VM bridge; `game_time` / `day_length` plus a
  weak-box Lua event hook preserve game-state edge events. Only `SaveGame`, `RestartGame`
  and `GetLocalizedHotkey` remain in `common_core.lua`.
- **Stateful common migration: group slice**: unit-group membership (ordered list + set)
  now lives in VM state; `GroupAddUnit`, `GroupRemoveUnit`, `GroupClear` and
  `IsUnitInGroup` run in the bridge, with transparent `state.list` / `state.set` proxies
  for `ForGroup`/enumeration. Stale cross-runtime group handles in `bj_lastCreatedGroup`
  are no longer reused.
- **Stateful common migration: force slice**: player-group membership indices now live in
  VM state; `ForceAddPlayer`, `ForceRemovePlayer`, `ForceClear` and `IsPlayerInForce`
  run in the bridge, with player-index `state.list` / `state.set` proxies for
  `ForForce`/`ForceEnum*`. A VM player handle-id→index map and force ownership checks
  were added.
- **Stateful common migration: region slice**: region rect containers now live in VM
  state; `RegionAddCell`, `RegionClearCell` and `IsPointInRegion` run in the bridge,
  while `state.rects` is a rect-snapshot list proxy shared by region enter/leave event
  checks and `RegionAddRect`/`RegionClearRect`.
- **Stateful common migration: rect slice**: rect coordinates now live in VM state;
  `GetRectMin*/Max*/Center*`, `SetRect`, `MoveRectTo` plus `RegionAddRect`/
  `RegionClearRect` run in the bridge; a transparent minx/miny/maxx/maxy property proxy
  keeps bj/code_ext/context code working, and initial bj area rects are rebuilt when stale.
- **Stateful common migration: location slice**: location coordinates now live in VM
  state; `GetLocationX/Y/Z`, `MoveLocation`, `IsLocationInRegion`,
  `RegionAddCellAtLoc`/`RegionClearCellAtLoc`, `MoveRectToLoc` and `SetRectFromLoc`
  run in the bridge; every location creation path gets a transparent x/y/z property proxy.
- **Stateful common migration: timerdialog slice**: timer-dialog state (timer/title/
  colors/speed/real_time_remaining/decoupled/shown) now lives in VM state; 7
  TimerDialog* property/display natives run in the bridge with transparent field/color/
  handle proxies for existing UI/BJ tests and code.
- **Stateful common migration: quest/questitem slice**: quest scalar fields, questitem
  fields and the quest.items list now live in VM state; 16 Quest*/IsQuest*/QuestItem*
  natives run in the bridge, backed by a generic object-field scalar store and
  transparent field/list proxies.
- **Stateful common migration: dialog / defeatcondition / fogmodifier slice**: dialog
  message, per-player shown flags, buttons list and button fields, defeatcondition
  description and fogmodifier running state now live in VM; 2 Dialog*, 1
  DefeatCondition* and 2 FogModifier* natives run in the bridge with transparent proxies.
- **Stateful common migration: image slice**: image size/position/origin/render flags/
  type/height and RGBA color now live in the generic object-field store (with a new Real
  field value); 8 ShowImage/SetImage* natives run in the bridge with transparent scalar/
  color-snapshot proxies.
- **Stateful common migration: ubersplat / lightning slice**: ubersplat position/color/
  render/show state and lightning code/visibility/endpoints/RGBA color now live in VM;
  5 Ubersplat* and 8 Lightning/MoveLightning* natives run in the bridge with transparent
  scalar/color-snapshot proxies.
- **Stateful common migration: leaderboard slice**: leaderboard label/colors/style/shown/
  size and all items now live in typed Rust VM state; 23 Leaderboard* natives run in the
  bridge; SIM wrappers call VM operations and a read-only snapshot view keeps tests and
  direct field reads compatible.
- **Stateful common migration: texttag / weathereffect slice**: all texttag properties and
  scheduling fields plus weathereffect enabled now live in the generic object-field store;
  6 SetTextTag* natives and EnableWeatherEffect run in the bridge while the Lua scheduler
  reads/writes the same transparent proxy.
- **Stateful common migration: music / cinefilter global state**: music and cinematic
  filter state now lives in the generic object-field store under fixed state ids; 22
  PlayMusic*/SetMusic*/CineFilter* natives run in the bridge, with transparent music and
  cine_filter proxies initialized at install time for JASS-first access.
- **Stateful common migration: sound slice**: all sound audio properties, placement/cone/
  velocity/stacked fields and scheduling fields now live in the generic object-field
  store; 17 SetSound*/GetSound*/RegisterStackedSound/AttachSoundToUnit natives run in the
  bridge while Lua scheduling/destroy logic uses the same transparent proxy.
- **Stateful common migration: multiboard slice**: multiboard meta and all cell state now
  live in typed Rust VM state; 22 Multiboard*/IsMultiboard* natives run in the bridge;
  SIM keeps live items/row/cell proxies plus a read-only meta snapshot, and stores the
  item-handle→(board,row,col) mapping in VM for bridged single-cell setters.
- **Stateful common migration: start location / prio slice**: defined start coordinates
  and prio slots now live in the generic object-field store; 8 DefineStartLocation*/
  GetStartLocationX/Y/*StartLocPrio* natives run in the bridge; ctx.game.start_locations
  keeps live map proxies.
- **Stateful common migration: map meta / players / teams slice**: map description/flags/
  tutorial/restart/replay/player-count/team-count now live in a fixed-state-id object-
  field store; 9 SetMapDescription/SetTutorialCleared/DisableRestartMission/SetMapFlag/
  IsMapFlagSet/SetPlayers/SetTeams/GetPlayers/GetTeams natives run in the bridge;
  ctx.game.meta keeps a raw fallback table plus VM-backed fields/flag map. Also fixed
  JASS enum (Value::Handle) integer coercion that previously yielded 0.
- **Stateful common migration: campaign / UI flags / difficulty / tax slice**: campaign
  available/missions/buttons and menu_race/force_select_*, UI occlusion/user_control/
  user_ui/reserved_local_hero_buttons, default_difficulty and tax rates now live in VM
  object-field; 14 SetCampaign*/SetMissionAvailable/UI/difficulty/tax natives run in the
  bridge; ctx.game.campaign/meta.ui keep raw fallback tables plus VM nested map proxies.
- **Stateful common migration: UI input/display state**: interface_visible/interface_fade/
  interface_last/forced_keys list/last_forced_key/force_ui_cancel_count/
  last_force_ui_cancel_at now live in UI fixed state; ShowInterface/ForceUIKey/
  ForceUICancel run in the bridge; meta.ui.forced_keys keeps a live list proxy.
- **Stateful common migration: world settings slice**: world filters/densities/volume/
  environment/fog (terrain/legacy/unit) now live in a fixed-state-id object-field store;
  19 *FilterState/*Density/VolumeGroup*/SetSkyModel/SetTerrainFog*/SetWater* natives run in
  the bridge; ctx.game.world keeps a raw fallback table plus nested live proxies
  initialized at install time.
- **Stateful common migration: terrain / pathing / camera noise slice**: terrain defaults/
  tiles/cliffs, per-tile × pathingtype pathing and camera_noise source/target now live in
  world fixed state; 10 GetTerrain*/SetTerrain*/IsTerrainPathable/CameraSet*Noise* natives
  run in the bridge; world.terrain/pathing/camera_noise keep nested live proxies.
- **Stateful common migration: blight / fog state slice**: blight cells+ops and
  per-player fog-state cells+ops now live in world fixed state; 5 SetBlight*/IsPointBlighted
  and 3 SetFogState* natives run in the bridge; world.blight/fog_states/fog_state_ops keep
  list/row proxies compatible with direct test reads.
- **Stateful common migration: fog enable / doodad animation**: fog_enabled/fog_mask_enabled
  now live in fixed state with 4 FogEnable/IsFogEnabled/FogMaskEnable/IsFogMaskEnabled
  natives in the bridge; doodad animation request list now lives in world ops storage
  with 2 SetDoodadAnimation* natives in the bridge and a live world.doodad_animations proxy.
- **Stateful common migration: camera slice**: camera scalars, camera fields map and
  bounds array now live in fixed state; 21 GetCamera*/SetCamera*/PanCamera*/
  ResetToGameCamera/CameraSetSmoothingFactor natives run in the bridge; ctx.game.camera
  keeps a raw fallback table plus VM scalar/fields map/bounds live proxies initialized at
  install time.
- **Cinematic subtitles + non-stateful no-op/query stubs**: ForceCinematicSubtitles now
  has fixed state; common_game's 20 no-ops (selection/minimap/controller/cinematic playback
  etc.) and GetCameraMargin query moved into the bridge with exact common.j declarations
  and unchanged semantics.
- **Stateful common migration: player scalar state slice**: 16 players' name/color/
  controller/slot_state/race/team/start_location/handicap/handicap_xp/selectable/online
  scalars now live in fixed state; 21 GetPlayer*/SetPlayer*/ForcePlayerStartLocation
  natives run in the bridge; ctx.player_by_id / handle rec.state are raw fallback +
  VM scalar live proxies wrapped after init_players via an after_init_players hook.
- **Stateful common migration: camera setup + visibility constant queries**: camerasetup
  handle x/y and per-camerafield map now live in fixed state; 9 CameraSetup* natives run
  in the bridge (fields proxy supports __pairs); CreateCameraSetup still creates the Lua
  handle and wraps its state. Ten visibility constant queries plus GetPlayerStructureCount
  (11 non-state queries) also moved to the bridge with exact common.j declarations.
- **Stateful common migration: ping / alliance / player score**: ctx.game.pings list now
  lives in VM (2 PingMinimap* natives in the bridge); the player alliance table became a
  nested live proxy (rows support __pairs) with 2 Get/SetPlayerAlliance natives in the
  bridge; st.scores became a live map proxy with GetPlayerScore in the bridge.
- **Stateful common migration: player_state / tech / abilities maps**: player_state,
  tech_researched, tech_count, tech_max and abilities became live map proxies backed by
  0xFFFF000B; 8 natives (GetPlayerState, six tech functions, SetPlayerAbilityAvailable)
  run in the bridge; SetPlayerState moved into the bridge in the next slice with a
  player-state event hook to keep event checks intact.
- **Stateful common migration: player relation / observer / race pref queries**:
  IsPlayerAlly/IsPlayerEnemy compute from VM alliance/team; IsPlayerObserver reads VM
  player_state OBSERVER enums; IsPlayerRacePrefSet reads the VM race mask and the
  race_selectable scalar field. 4 natives now run in the bridge.
- **Stateful common migration: hash flush / sound environment / player handle**: 3
  flush natives clear VM cache/hashtable state; NewSoundEnvironment stores its
  sound_environment string in fixed state; a reverse index→player-handle map lets
  Player/GetLocalPlayer return real VM player handles.
- **Stateful common migration: stock slice**: global and unit stock now live in world
  fixed state; 6 Add*/Remove*Stock and SetAllItem/UnitTypeSlots natives run in the
  bridge; AllStock variants stay in Lua but write through the same VM proxies and sync
  every unit. world.stock, unit_state(unit).stock and by_unit[id] are live proxies, with
  by_unit returning the same object as the unit's stock.
- **Stateful common migration: race-select / player leaderboard / multiboard suppress**:
  SetPlayerRaceSelectable writes VM race_selectable; PlayerSetLeaderboard stores the
  handle id in player VM (Get stays in Lua for handle validity checks);
  MultiboardSuppressDisplay writes the existing multiboard suppressed field; plus the
  UnitShareVision non-stateful no-op.
- **Stateful common migration: SetPlayerState event hook**: SetPlayerState runs in the
  bridge (reads old value, writes VM player_state map, invokes Lua player_state_hook
  through the registry); JASS direct calls and the Lua wrapper share the VM map, keeping
  TriggerRegisterPlayerStateEvent comparison/trigger semantics.
- **Offline code check (no Warcraft, no script execution)**: `run.cmd <script> --check`
  recursively syntax-checks every `.lua` under the entry directory, `--path` and `--map`,
  validates literal `require` targets,
  then finds `war3map.j` and runs full JASS syntax/type/name validation (unknown functions,
  arity/argument types, duplicate declarations, returns, …). JASS validation uses the
  VM-built `common.j` plus API-database extension declarations, needs no installed
  Warcraft, and executes no natives or global initialisers; `vm:check(extension_prelude, script)`
  returns structured diagnostics.
- Full Rust source, tests and rebuild instructions are in [jass-vm/README.md](jass-vm/README.md).
  To rebuild the DLL: `cd jass-vm`, `rustup target add i686-pc-windows-msvc`,
  `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc`, then copy/rename the
  produced `jass_vm_lua.dll` to `bin/jass_vm.dll` (`jass_vm_lua` is the cargo target name, kept
  distinct from the CLI's PDB; the Lua entry point remains `luaopen_jass_vm`).

## Quick start

Requires Windows with PowerShell or cmd. `bin\lua53.exe`, `bin\lua53.dll` and `bin\jass_vm.dll`
are included; run `setup.cmd` if the Lua runtime is missing or broken.

```powershell
# Show CLI help
.\run.cmd --help

# Offline check: Lua syntax + JASS syntax/type/names (no execution)
.\run.cmd "D:\MyMap\scripts\main.lua" --check

# Load smoke test (0 seconds, list stubs, skip init-handle leak check)
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --time 0 --stubs 20 --no-leak --verbose

# Run for 10 virtual seconds with map LNI object data and a JSON report
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --map "D:\MyMap\package" --time 10 --sample 1 --json "D:\MyMap\build\sim-tmp\run.json"
```

`run.cmd` resolves the runtime and data directories from its own location, so it can be invoked
from any working directory. Prefer absolute paths for map files. Exit codes: `0` success, `1`
errors/strict leaks, `2` usage or environment error.

### Common options

| Option | Purpose |
| --- | --- |
| `--check` | Offline check without executing: recursive Lua syntax + literal require targets + JASS syntax/type/name validation of `war3map.j` |
| `--time N` | Advance N virtual seconds after loading |
| `--warmup N` | Advance N seconds before taking the leak baseline |
| `--sample N` | Sample handle counts every N seconds |
| `--no-leak` / `--strict` / `--no-strict` | Control leak checking and exit behavior |
| `--stubs [N]` | List unimplemented natives |
| `--verbose` | Show prints, logs and game messages |
| `--json FILE` / `--md FILE` | Write JSON / Markdown reports |
| `--path DIR` | Add a Lua module search directory (repeatable) |
| `--map DIR` | Map project / `table` directory: load LNI data and discover `war3map.j` |
| `--data DIR` | Data directory for `jass.storm`, generated files and `excel_data.lua` |
| `--war3map-j FILE` | Explicit JASS initialization file |
| `--compat [5.1]` | Lua 5.1 compatibility helpers for older maps |

See [SKILL.md](SKILL.md) (Simplified Chinese) and `run.cmd --help` for full details.

## Use as an AI Skill

Copy the **entire project directory** to `.github\skills\warcraft-sim\` in the map repository, or use the installer:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\install_skill.ps1" -TargetProject "D:\MyMap" -Force
```

AI agents read [SKILL.md](SKILL.md) for triggers, the standard workflow, command quick reference and
safety boundaries. The installer copies only the runtime, source, data, Skill references and
license notices; it does not modify map scripts or commit/push anything.

- [SKILL.md](SKILL.md) — Agent Skill entry point (Simplified Chinese)
- [references/recipes.md](references/recipes.md) — command and assertion-script recipes
- [references/boundaries.md](references/boundaries.md) — capability boundary table
- [tools/install_skill.ps1](tools/install_skill.ps1) — Skill installer

## Repository layout

```text
.
├─ SKILL.md                    # AI Skill entry and usage rules
├─ references/                 # Skill boundaries and recipes
├─ tools/install_skill.ps1     # Install into a map repository
├─ run.cmd / run.lua           # Runner
├─ setup.cmd / setup.ps1       # Runtime repair/download
├─ bin/                        # Lua 5.3.5, jass_vm.dll and LNI parser library
├─ src/                        # SIM source (jass_prelude.lua + DLL adapter)
├─ data/                       # api_db, meta and base LNI object data
├─ jass-vm/                    # Rust JASS VM source, tests and licenses
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README*.md                  # Multilingual documentation
```

The published repository keeps runtime/Skill files plus these README files only. Local development
directories (`tests/`, `examples/`, `docs/`, `third_party/`) and `test.cmd` are ignored.

## Object data

- Base data: `data/lni/Custom/*.ini` (default) or `data/lni/Melee/*.ini` (`--lni-data`).
- Priority (low → high): base LNI → extra INI via `--slk DIR` → map `table/*.ini` via `--map DIR`.
- `--map` accepts the project root, the `table` directory itself or a `map` subdirectory; new objects can inherit via `_parent` and recalculate combat stats.
- See `data/lni/README.md` for data provenance and fields; `data/meta/` + `data/api_db.lua` hold native signatures and annotations.

## Boundaries

**This is an offline state simulator, not the Warcraft III engine.**

- No rendering, models/textures, audio, pathfinding, collision, real UI layout or full input loop.
- Does not read MPQ/W3X/W3M archives, build/package maps or inject into the game process.
- Natives are mostly state models or simplified formulas, not engine/platform-equivalent behavior; `ffi` and `lpeglabel` are subsets.
- No real sockets, HTTP or debugger protocol; `libxl.excel` reads legacy `excel_data.lua`
  snapshots and also parses `.xlsx/.xlsm` directly through the Rust-built
  `bin/xlsx_reader.dll` (shared strings/rich text, styles/dates, cached formulas, merges,
  comments, hyperlinks, data validation, conditional formatting, Excel Tables/ListObjects,
  autoFilter/sortState, charts/images, pivot/query tables, ...). Encrypted xlsx and legacy
  binary .xls/.xlsb are rejected.
  Standalone pure-C-ABI x86 DLLs for other Lua FFI projects are in
  [`ffi/xlsx_reader_lua53_x86`](ffi/xlsx_reader_lua53_x86/) and
  [`ffi/xlsx_reader_lua54_x86`](ffi/xlsx_reader_lua54_x86/) (each ships `xlsx.lua`
  with an FFI loader and JSON decoder and does not link lua53/lua54 DLLs).
  The same directory also ships Lua 5.3/5.4 x86 FFI packages for `bignum`
  (big-int modular exponentiation/SHA-1) and `jass_check` (JASS parse/type checking);
  see [`ffi/README.md`](ffi/README.md).
- `jass.globals` now runs on the Rust JASS VM, which covers the JASS language and initialization flow; game natives are still SIM's simplified models/stubs. Unknown JASS functions keep the old warning-plus-default fallback, JASS `TriggerSleepAction` is not merged with the SIM scheduler inside callbacks, and this is not a vJASS/Zinc compiler.
- A passing SIM run is offline regression evidence only; **it cannot replace real in-game testing** or prove production safety.

See [references/boundaries.md](references/boundaries.md) for details.

## License

- Project code: MIT, see [LICENSE](LICENSE).
- Bundled Lua 5.3.5 and other third-party notices: see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- Warcraft III and platform names belong to their respective owners.

---

**Languages:** [简体中文](README.md) | English | [繁體中文](README.zh-TW.md)
