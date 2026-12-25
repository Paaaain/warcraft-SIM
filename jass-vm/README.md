# jass-vm — Rust 源码级 JASS 虚拟机

`jass-vm` 是一个独立的 Rust Cargo workspace：读取 JASS 源码，完成词法/语法分析、类型检查、
字节码编译、线程化执行，并提供嵌入式和命令行宿主；同时通过随项目保留的现成 Lua 5.3
运行时检查地图 Lua 源码。它还能构建成 Lua 5.3 可直接 `require` 的 Windows DLL
（`jass_vm.dll`），供集成分支 `feat/jass-vm-dll` 的 Lua SIM 把 JASS 初始化交给 Rust 虚拟机执行。

> 目标：**完整的经典 JASS 语言虚拟机**（以 Warcraft III 1.27b 语义为基准），并额外支持
> 1.29 引入的整数 `%` 运算符。它不是 vJASS/Zinc 编译器，也不是完整 Warcraft III 游戏引擎。
> 游戏 native 由宿主提供；本项目自带的宿主只实现无引擎依赖的 native 和一套可运行的调度层。

## 覆盖范围

### JASS 语言与运行时

- 完整声明语法：`type X extends Y`、`globals`/`endglobals`、`constant`、数组、`native`、
  `constant function`、局部变量、`debug` 语句。
- 全部表达式：函数调用、数组元素存取、`function F` 代码值、全部门类型/字符串/数值运算、
  经典优先级（`or` 高于 `and`）、短路求值、负号/`not`、括号。
- 控制流：`if`/`elseif`/`else`/`endif`、`loop`/`exitwhen`/`endloop`、`return`、递归。
- 字面量：十进制/八进制/十六进制（`$`、`0x`）、`1`/`4` 字符 rawcode、多行字符串、转义、
  `null`、十六进制整数、`5.`/`.25` 实数。
- 与 Warcraft III 一致的类型检查、隐式 `integer`→`real` 提升、`null` 规则与错误诊断。
- 32 位整数（溢出回绕；除零/最小整数除 −1 终止线程）；`real` 使用 `ow3-math` 的确定性
  软浮点运算（不是普通 Rust `f32` 运算）。
- 每线程 300,000 条操作上限、线程休眠/恢复、操作计数在恢复后重置。
- `ExecuteFunc` 独立线程、触发器 action 每项独立线程、错误只终止当前线程。

### 内置宿主（`crates/jass-vm`）

- 转换：`I2S`、`S2I`、`R2S`、`R2SW`、`S2R`、`I2R`、`R2I`；
- 字符串：`StringLength`、`SubString`、`StringCase`、`StringHash`（见下方边界）；
- 确定性数学：`Sin`、`Cos`、`Tan`、`Asin`、`Acos`、`Atan`、`Atan2`、`SquareRoot`、`Pow`、
  `Deg2Rad`、`Rad2Deg`；
- 随机/时间：`SetRandomSeed`、`GetRandomInt`、`GetRandomReal`、`GetGameTime`；
- 文本：`Print`（扩展）、`DisplayTextToPlayer`、`DisplayTimedTextToPlayer`；
- 玩家/句柄：`Player`、`GetLocalPlayer`、`GetPlayerId`、`GetPlayerName`、`GetHandleId`；
- 计时器：`CreateTimer`、`TimerStart`、`DestroyTimer`、`TimerGetRemaining/Elapsed/Timeout`、
  `PauseTimer`、`ResumeTimer`；
- 线程/触发器：`TriggerSleepAction`、`CreateTrigger`、`DestroyTrigger`、
  `TriggerAddAction`、`TriggerAddCondition`、`Condition`、`Filter`、
  `TriggerRegisterTimerEvent`、`TriggerExecute`、`TriggerEvaluate`、`EnableTrigger`、
  `DisableTrigger`、`IsTriggerEnabled`、`GetTriggeringTrigger`、`ExecuteFunc`。
- 默认加载内置 `common.j` + `prelude/host_extras.j`（仅 `Print`、`GetGameTime`；
  `prelude/core.j` 保留给测试/最小嵌入示例）；有 `--prelude` 时不会自动加载内置
  common.j，此时应传入完整 `Common.j` / `Blizzard.j`。
- 未实现的 native：默认按声明返回类型填默认值（由 VM 计为 stub，CLI 会列出调用次数）；
  加 `--strict-natives` 可将缺失 native 变成加载错误。

### Lua 代码检查（使用现成 Lua 5.3 运行时）

- `jass-vm lua-check <file-or-dir>...`：检查 `.lua` 文件；目录会递归查找所有 `.lua`
  （跳过 `.git`、`target`、`node_modules`）。
- `jass-vm --check file.lua`（或 `--parse-only file.lua`，无 `--prelude` 时）自动使用 Lua 检查。
- Rust 只负责递归收集文件，把路径列表一次性通过 stdin 交给现有 Lua 5.3 进程；由 Lua 自己的
  `loadfile` 编译每个 chunk，因此语法判断（含 `goto` 标签可见性、`break`/vararg 上下文等）
  与 Lua 5.3 一致。错误信息保留 Lua 原始的 `file:line: message`。
- Lua 运行时位于 `jass-vm/vendor/lua/bin/lua53.exe`（现有 5.3.5 Windows 二进制，MIT）；
  可用 `--lua-exe PATH` 或环境变量 `JASS_VM_LUA` 替换。
- **只编译检查，不执行 Lua 顶层 chunk，不检查全局名/类型/运行时语义**；它不是 Lua SIM。
- 在本机三个真实地图/框架源码目录（1392 + 414 + 41 个 `.lua` 文件）上，使用该现成 Lua 运行时
  检查全部通过。

### Lua C 模块 DLL（`jass_vm.dll`）

`crates/jass-vm-lua` 是独立 cdylib，导出 Lua 5.3 入口 `luaopen_jass_vm`，由集成分支 SIM 的
`bin/jass_vm.dll` 使用（32 位 Windows Lua 5.3.5；运行时链接 `bin/lua53.dll`）：

```powershell
rustup target add i686-pc-windows-msvc
cd jass-vm
cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc
# 产物：target/i686-pc-windows-msvc/release/jass_vm_lua.dll
# 部署时复制并重命名为 jass_vm.dll（集成分支 SIM 使用 bin/jass_vm.dll）
```

cdylib 文件名使用 `jass_vm_lua`，是为了避免与 CLI 的 `jass-vm.exe` 在 MSVC
工作区 release 构建中争用同名 `.pdb`；Lua 入口仍是 `luaopen_jass_vm`。把产物重命名为
`jass_vm.dll` 后可用 `local jv = require 'jass_vm'`（或直接
`package.loadlib(".../jass_vm_lua.dll", "luaopen_jass_vm")`）：

```lua
local vm = jv.new()
vm:set_native_hook(function(name, args, info)
    -- args: 原始 JASS 值；句柄=id 整数，code=函数索引整数
    -- info = { params = {类型名...}, returns = 返回类型名 }
    -- 返回 (值, 可选警告)
end)
-- VM 自动先加载内置 common.j（类型/native/常量）；prelude_text 只放
-- jass.code / jass.japi / jass.ai 等 non-common 扩展。
-- 因此 globals()/functions() 中地图脚本固定为 script == 1，预置声明为 0。
assert(vm:load(prelude_text, script_text))
vm:call_name('main')
vm:get_global('udg_x'); vm:set_global('udg_x', 42)
vm:get_array('udg_values', 0); vm:set_array('udg_values', 0, 7)
vm:globals(); vm:functions(); vm:stats(); vm:warnings(); vm:call_index(index)
-- 不执行的离线检查：true, {files, functions, globals}；
-- 或 false, { {file='war3map.j', line=..., column=..., message=...}, ... }
local ok_check, result = vm:check(prelude_text, script_text)
-- 句柄 ID 与计数由 VM 持有；SIM 的 Handle 表只保存状态/代理：
-- handle_alloc 返回 (id, sequence)；handle_release(id) 更新 destroyed/counts
local id, seq = vm:handle_alloc('unit')
vm:handle_release(id)
vm:handle_stats()  -- {created, destroyed, alive, max_id, next_id, counts}
vm:handle_count('unit')
-- 状态型 common 首个切片：RNG 状态在 VM（bridge）内，SIM ctx.rng 为适配器
vm:rng_seed(123); vm:rng_next_int(1, 10); vm:rng_next_real()
-- 第二个切片：游戏速度/难度/暂停状态；SIM ctx.game 对应字段为 VM 代理
vm:game_get_speed(); vm:game_set_speed(3)
vm:game_get_difficulty(); vm:game_set_difficulty(1)
vm:game_get_paused(); vm:game_set_paused(true)
vm:game_get_ended(); vm:game_set_ended(true)
vm:game_type_supported(3); vm:game_type_set(3, true)
vm:game_get_time_of_day(); vm:game_set_time_of_day(10.5)
vm:game_get_time_scale(); vm:game_set_time_scale(2.0); vm:game_get_tod_suspended()
vm:game_state_get_int(1); vm:game_state_set_int(1, 0)
vm:game_get_game_time(); vm:game_set_game_time(0.0); vm:game_set_day_length(480.0)
vm:game_state_set_float(2, 12.5)
-- group 成员状态
vm:group_add(handle_id, unit_id); vm:group_contains(handle_id, unit_id)
-- force 成员按玩家索引存储；player_set_index 建立玩家句柄到索引的映射
vm:player_set_index(player_handle_id, 0); vm:force_add(...)
-- region 矩形容器
vm:region_list_len(handle_id); vm:region_contains(handle_id, x, y)
-- rect 坐标
vm:rect_get_field(handle_id, 0); vm:rect_set_field(handle_id, 0, 0.0)
-- location 坐标
vm:location_get_field(handle_id, 0); vm:location_set_fields(handle_id, 1.0, 2.0, 0.0)
-- 计时器窗口
vm:td_init(handle_id, timer_id, '剩余时间'); vm:td_get_bool(handle_id, 1)
-- quest/questitem 通用标量字段
vm:obj_set_field(handle_id, 'title', '任务'); vm:obj_get_field(handle_id, 'title')
vm:obj_clear_prefix(handle_id, 'shown:')
-- image 使用 object field 的 bool/int/real/string：颜色存为 color:r/g/b/a
vm:obj_set_field(handle_id, 'pos_x', 30.0); vm:obj_set_field(handle_id, 'shown', true)
-- gamecache 状态：key 为 mission\0key
vm:cache_set(handle_id, key, 'integer', 42); vm:cache_get(handle_id, key, 'integer')
-- hashtable 状态：parent/child 整数键，entry 打包为 kind/value/handle_type
vm:hashtable_set(handle_id, 1, 2, 'integer', 42, nil); vm:hashtable_get(handle_id, 1, 2)
-- pool 加权状态 / VM RNG 抽取
vm:pool_add(handle_id, type_id, 1.0); vm:pool_pick(handle_id)

-- 非 common.j 的 native 可通过 VM 的 Lua native API 逐个注册；
-- 回调签名与 set_native_hook 相同，优先级高于通用 hook。
vm:register_native('JapiCustom', function(name, args, info)
    return 1 -- 可返回 (值, 可选警告)
end)
vm:registered_natives(); vm:unregister_native('JapiCustom')
```

模块自己负责解析、检查、编译、执行、全局变量访问与 `set`/`call` 统计；宿主只经 hook 提供
native 实现。`ExecuteFunc` 与 `TriggerSleepAction` 仍使用 VM 内置实现（其余同名 API native
可以由 hook 覆盖）。Lua 层不复制 JASS 词法/语法/求值器。

`vm:register_native(name, callback)` 把某个已声明的 native 绑定到独立 Lua 回调
（`vm:unregister_native(name)` 移除并回退通用 hook；注册名可用
`vm:registered_natives()` 查询）。回调的 `name, args, info` 与通用 hook 相同，
返回 `(值, 可选警告)`。`ExecuteFunc` 与 `TriggerSleepAction` 是 VM 保留内置，
不走该绑定。japi / Blizzard.j / common.ai 等非 common 模块由 Lua 侧注册到 VM。

`vm:check(extension_prelude, script)` 是 check-only 接口：它只做解析、类型与名称检查
（未知函数/变量、参数数量/类型、重复声明、返回值等），**不执行全局初始化、不调用
native、不需要 Lua hook 或 native 实现**；输入同样自动加上 VM 内置的 `common.j`。
返回 `(true, {files, functions, globals})`，失败返回 `(false, errors)`，其中每个
error 含 `file/line/column/message`。SIM 的 `run.cmd <脚本> --check` 就是用它来做
`war3map.j` 的离线检查（同时递归检查项目 `.lua` 语法）。

### XLSX 读取 DLL（`xlsx_reader.dll`）

`crates/xlsx-reader` + `crates/xlsx-reader-lua` 提供无第三方依赖的 Rust `.xlsx/.xlsm`
读取器，编译成 32 位 Lua 5.3 C 模块 `bin/xlsx_reader.dll`（入口
`luaopen_libxl_excel`，另有 `xlsx_read_json` 等 C ABI）。SIM 的 `libxl.excel` 回退
模块会自动加载它：

```powershell
cd jass-vm
cargo build --offline --release -p xlsx-reader-lua --target i686-pc-windows-msvc
Copy-Item target\i686-pc-windows-msvc\release\xlsx_reader.dll ..\bin\xlsx_reader.dll -Force
cargo test --offline -p xlsx-reader
```

```lua
local excel = require 'libxl.excel'
local wb, err = excel:read('path/to/book.xlsx')  -- 或 excel:load(path) / excel:read_xlsx(path)
local snap = excel:load()                        -- 旧 excel_data.lua 快照，行为不变
```

`wb` 含 `sheets[] / tables[] / styles / shared_strings / defined_names / theme /
properties / drawings（sheet 内）/ media[] / pivot_tables[] / features` 等。Excel 超级表
（ListObject / `tableParts`）输出 `name/display_name/ref/bounds/header_row_count/
totals_row_count/columns[]（含 totalsRowFormula/calculatedColumnFormula）/
auto_filter（filters/customFilters/dynamicFilter/top10...）/sort_state/tableStyleInfo/
attributes`；结构化引用公式按原文本保留。支持共享字符串/富文本、样式/日期、公式缓存
（含共享公式平移）、合并单元格、批注、超链接、数据验证、条件格式、冻结窗格、隐藏表、
图表/图片/形状、透视表/查询表/外部链接元数据。只读、不计算公式、不渲染；加密 xlsx 与
旧 OLE `.xls/.xlsb` 会返回明确错误。详细字段与边界见
[`crates/xlsx-reader/README.md`](crates/xlsx-reader/README.md)。

另外提供给其他 Lua 项目通过 `ffi` 模块加载的纯 C ABI 分发包：
[`../ffi/xlsx_reader_lua53_x86/`](../ffi/xlsx_reader_lua53_x86/) 与
[`../ffi/xlsx_reader_lua54_x86/`](../ffi/xlsx_reader_lua54_x86/)。它们由
`crates/xlsx-reader-ffi` 分别带 `--features lua53` / `--features lua54` 编译为 32 位
x86 DLL，不链接 lua53/lua54，目录内自带 `xlsx.lua`（`ffi.load` + `ffi.cdef` + JSON
解码）和示例；C ABI 为 `xlsx_read_json(path)` / `xlsx_read_json_len(path, out_len)` /
`xlsx_free(ptr)` / `xlsx_version()` / `xlsx_lua_compat()` / `xlsx_last_error()`。

同目录还有两个纯 C ABI 的 FFI 包：`crates/bignum-ffi` → `ffi/bignum_lua53_x86/`、
`ffi/bignum_lua54_x86/`（大整数模幂/SHA-1，兼容 `jass.bignum` API）；以及
`crates/jass-check-ffi` → `ffi/jass_check_lua53_x86/`、`ffi/jass_check_lua54_x86/`
（复用 `jass_vm::check_with_common`，返回 JSON 诊断，不执行脚本）。

### 状态型 common：RNG 切片

`SetRandomSeed`、`GetRandomInt`、`GetRandomReal` 已从 Lua hook 迁到 VM bridge：

- VM 使用 `crates/jass-vm/src/rng.rs` 的 xorshift64* `Rng`，与 SIM
  `sim.util.U.rng` 的种子变换、`next_int`/`next_real` 序列位级一致；
- bridge 的 `Shared` 持有每 runtime 的 RNG 状态；DLL 暴露
  `vm:rng_seed(seed)`、`vm:rng_next_int(low, high)`、`vm:rng_next_real()`；
- SIM 的 `ctx.rng` 已改为 VM 适配器，所以 JASS `GetRandomInt/GetRandomReal`
  与 Lua 的 `jass.common.*`、AI/BJ/战斗等调用共享同一条随机序列；
- `Host` 内置 RNG 也改用同一算法，Rust CLI/嵌入方的随机序列与 SIM 对齐。

### 状态型 common：游戏状态切片

`GetGameSpeed`、`SetGameSpeed`、`GetGameDifficulty`、`SetGameDifficulty`、`PauseGame`
已迁入 VM bridge 状态（默认速度/难度 2、未暂停）。`ctx.game` 的 `speed` / `difficulty` /
`paused` 改为元表代理，其他字段仍是普通 Lua 字段；因此直接写
`ctx.game.speed = 3`、`ctx.game.difficulty = 1`、`ctx.game.paused = true` 也会落到 VM
（JAPI `NetSetGameSpeed`、AI 难度映射、`CinematicModeBJ` 的保存/恢复等均继续共用状态）。
DLL 提供 `vm:game_get_speed` / `game_set_speed` / `game_get_difficulty` /
`game_set_difficulty` / `game_get_paused` / `game_set_paused`。

### 状态型 common：gamecache 切片

`FlushGameCache`、`FlushStoredMission` 与 24 个动态
`Store*/GetStored*/HaveStored*/FlushStored*/SyncStored*` 已由 VM bridge 的 cache 状态
执行（`SyncStored*` 仍为无副作用空操作）。JASS 调用由 bridge 闭包处理，SIM Lua 的
gamecache 包装改为调用 `vm:cache_set` / `cache_get` / `cache_has` / `cache_remove` /
`cache_flush` / `cache_flush_prefix`；`RestoreUnit` 从 VM cache 取单位 id 后还原句柄。
`InitGameCache` 仍由 Lua 分配 gamecache 句柄（句柄/状态边界），但条目数据在 VM。

### 状态型 common：hashtable 切片

97 个 hashtable 原生已由 VM bridge 的 typed hashtable 状态执行：`Save*` / `Load*` /
`HaveSaved*` / `RemoveSaved*`（标量与全部 `*Handle` 类型）、`FlushParentHashtable`、
`FlushChildHashtable`。`InitHashtable` 仍由 Lua 分配句柄。SIM 的 `state.parents` 是
只读兼容代理（保留 JAPI `kind`/`value`/`handle_type` 读写和 `Load*` 的句柄代理转换），
Lua 包装与 JASS bridge 共享同一份 VM 条目；DLL 提供 `vm:hashtable_set` /
`hashtable_get` / `hashtable_remove` / `hashtable_flush` / `hashtable_flush_child`。

### 状态型 common：core/pool 切片

`EndGame`、`IsGameTypeSupported`、`SetGameTypeSupported` 由 VM bridge 状态执行；
`ctx.game.ended` 是 VM 代理字段。`UnitPoolAddUnitType` / `UnitPoolRemoveUnitType` /
`ItemPoolAddItemType` / `ItemPoolRemoveItemType` 的权重表迁入 VM，
`PlaceRandomUnit` / `PlaceRandomItem` 使用 VM RNG 从 VM pool 状态加权抽取，再交给
Lua SIM 创建单位/物品。DLL 提供 `vm:game_get_ended` / `game_set_ended` /
`game_type_supported` / `game_type_set` / `pool_add` / `pool_remove` / `pool_clear` /
`pool_pick`。

### core 非状态桩

`SaveGameExists`、`LoadGame`、`SaveGameCache`、`ReloadGameCachesFromDisk`、`ReloadGame`、
`GetGamePlacement`、`SetGamePlacement`、`GetTournamentFinishSoonTimeRemaining`、
`GetGameTypeSelected` 共 9 个函数已由 bridge 直接返回兼容默认值（不持有状态，也不计入
475 个状态型迁移）。

### 状态型 common：time/game state 切片

`GetIntegerGameState`、`GetFloatGameState`、`GetTimeOfDayScale`、`SuspendTimeOfDay`
由 VM bridge 执行；`time_of_day` / `time_scale` / `tod_suspended` / `time_of_day_start`
和 int/float game state 表迁入 VM，`ctx.game` 对应字段为 VM 代理。
`SetIntegerGameState` / `SetFloatGameState` 仍经 Lua 包装以保留 game-state 事件边沿
检查与 `SetTimeOfDay` 联动，但写入落到 VM；`SetTimeOfDayScale` 仍负责时间基准换算。
DLL 提供 `vm:game_get/set_time_of_day`、`game_get/set_time_scale`、
`game_get/set_tod_suspended`、`game_get/set_tod_start`、`game_state_get/set_int`、
`game_state_get/set_float`。

### 状态型 common：core setter 收尾

`SetIntegerGameState`、`SetFloatGameState`、`SetTimeOfDayScale` 也已由 VM bridge 执行；
`game_time` / `day_length` 为 VM 状态，`ctx.game.game_time` 是代理。SIM 通过
`vm:set_game_state_hook` 以**弱值盒**注册 `check_game_state_event`，JASS 写入仍能触发
game-state 边沿事件，同时不会用 Lua registry 强引用整个 VM/runtime。至此 `common_core.lua`
只剩 `SaveGame` / `RestartGame` / `GetLocalizedHotkey`。

### 状态型 common：group 切片

单位组成员表（有序 list + set）迁入 VM；`GroupAddUnit` / `GroupRemoveUnit` /
`GroupClear` / `IsUnitInGroup` 由 VM bridge 执行。SIM 的 `state.list` / `state.set`
是透明代理（支持 `#`、`ipairs`、`table.remove`、赋值 `{}` 清空），因此 common_group、
bj、code_ext、JAPI 的既有写法不改；`ForGroup`/枚举/`FirstOfGroup` 仍由 Lua 执行。
新增 DLL API：`vm:group_add` / `group_remove` / `group_clear` / `group_contains` /
`group_set` / `group_list_len` / `group_list_get` / `group_list_set` / `group_list_remove`。
另修复跨 runtime 已释放 group 句柄被 `bj_lastCreatedGroup` 误用的问题。

### 状态型 common：force 切片

玩家组（force）成员索引表迁入 VM；`ForceAddPlayer` / `ForceRemovePlayer` /
`ForceClear` / `IsPlayerInForce` 由 VM bridge 执行。SIM `state.list` / `state.set`
是玩家索引代理，`ForForce` / `ForceEnum*` 仍由 Lua 遍历 VM 状态。VM 通过
`vm:player_set_index(handle, index)` 建立 player handle id→SIM index 映射，供 bridge
转换 JASS 玩家引用；force 句柄同样带跨 runtime 归属校验，避免 `bj_FORCE_ALL_PLAYERS`
等旧句柄复用。

### 状态型 common：region 切片

区域（region）矩形容器迁入 VM；`RegionAddCell` / `RegionClearCell` /
`IsPointInRegion` 由 VM bridge 执行。SIM 的 `state.rects` 是矩形快照列表代理，
`RegionAddRect` / `RegionClearRect` / `RegionAddCellAtLoc` / `RegionClearCellAtLoc` /
`IsLocationInRegion` / `IsUnitInRegion` 与 `Ctx:region_contains` 的 enter/leave 检测
继续通过该代理读写 VM 状态。DLL 提供 `region_clear`、`region_list_len` /
`region_list_get` / `region_list_set` / `region_list_remove`、`region_contains`。

### 状态型 common：rect 切片

矩形坐标迁入 VM；`GetRectMinX` / `GetRectMinY` / `GetRectMaxX` / `GetRectMaxY` /
`GetRectCenterX` / `GetRectCenterY` / `SetRect` / `MoveRectTo` 与
`RegionAddRect` / `RegionClearRect` 由 VM bridge 执行。SIM rect 状态保留
minx/miny/maxx/maxy 透明属性代理，bj/code_ext/context 直接字段读写继续工作；
rect 句柄加入跨 runtime 归属校验，`bj` 会重建失效的初始镜头/可玩区域 rect。
DLL 提供 `vm:rect_get_field(handle, index)` / `rect_set_field(handle, index, value)`。

### 状态型 common：location 切片

点（location）坐标迁入 VM；`GetLocationX` / `GetLocationY` / `GetLocationZ` /
`MoveLocation` / `IsLocationInRegion` / `RegionAddCellAtLoc` / `RegionClearCellAtLoc` /
`MoveRectToLoc` / `SetRectFromLoc` 由 VM bridge 执行。所有
`ctx.handle:create('location', ...)` 创建路径统一挂 x/y/z 透明属性代理（由 handle.lua
集中处理），Distance/Angle/GetUnitLoc/GetRectCenter 等现有读写继续工作。
DLL 提供 `vm:location_get_field` / `location_set_field` / `location_set_fields`。

### 状态型 common：timerdialog 切片

计时器窗口状态（timer、title、title_color/time_color、speed、real_time_remaining、
decoupled、shown）迁入 VM；`TimerDialogSetTitle` / `TimerDialogSetTitleColor` /
`TimerDialogSetTimeColor` / `TimerDialogSetSpeed` / `TimerDialogSetRealTimeRemaining` /
`TimerDialogDisplay` / `IsTimerDialogDisplayed` 由 VM bridge 执行。SIM 状态保留透明
字段/颜色/句柄代理；`CreateTimerDialog`/`DestroyTimerDialog` 的句柄生命周期仍在 Lua。
DLL 提供 `td_init` / `td_get_timer` / `td_set_timer` / `td_get_title` / `td_set_title` /
`td_get_color` / `td_set_color` / `td_get_number` / `td_set_number` / `td_get_bool` /
`td_set_bool`。

### 状态型 common：quest / questitem 切片

quest 标量字段（title/description/icon/required/completed/failed/discovered/enabled）、
questitem 字段（quest/description/completed）与 quest.items 有序列表迁入 VM；
16 个 `QuestSet*` / `IsQuest*` / `QuestItemSet*` / `IsQuestItemCompleted` 由 VM bridge
执行。新增通用 object-field 标量存储操作 `vm:obj_get_field(handle, key)` /
`obj_set_field(handle, key, value)`；quest.items 复用 group list VM 存储。
SIM 状态以透明字段/列表代理兼容 bj/common_ui/测试。

### 状态型 common：dialog / defeatcondition / fogmodifier 切片

dialog 的 message、按玩家 `shown:<index>` 标记、buttons 列表与 button 的
dialog/text/hotkey/quit/score_screen 字段迁入 VM；`DialogSetMessage`、`DialogDisplay`
由 VM bridge 执行。`DefeatConditionSetDescription`、`FogModifierStart` /
`FogModifierStop` 也已迁入（defeatcondition description、fogmodifier running）。
SIM 状态以透明字段/列表/shown map 代理兼容现有 common_ui/common_meta_ext/code_ext/测试。
DLL 新增 `vm:obj_clear_prefix(handle, prefix)` 用于清理按玩家 shown 字段。

### 状态型 common：image 切片

image 的 file、尺寸、位置、原点、image_type、shown/render/render_always/above_water/
water_alpha/constant_height、height 与 RGBA 颜色迁入通用 object-field 存储（Real 以
`FieldValue::Real` 保存）；`ShowImage` / `SetImagePosition` / `SetImageColor` /
`SetImageRender` / `SetImageRenderAlways` / `SetImageAboveWater` / `SetImageType` /
`SetImageConstantHeight` 由 VM bridge 执行。SIM image 状态保留透明标量/颜色快照代理；
颜色存为 `color:r/g/b/a` 字段。`CreateImage`/`DestroyImage` 句柄生命周期仍在 Lua。

### 状态型 common：ubersplat / lightning 切片

ubersplat 的 x/y/name/color/paused/no_birth_time/shown/render/render_always/finished 与
lightning 的 code/check_visibility/x1/y1/z1/x2/y2/z2/color 迁入通用 object-field 存储；
`SetUbersplatRender` / `SetUbersplatRenderAlways` / `ShowUbersplat` / `ResetUbersplat` /
`FinishUbersplat`、`MoveLightning` / `MoveLightningEx` / `SetLightningColor` /
`GetLightningColorA/B/G/R` 共 13 个 native 由 VM bridge 执行。SIM 状态保留透明标量/
颜色快照代理；ubersplat 颜色为 0..255、lightning 颜色为 0.0..1.0 浮点数。

### 状态型 common：leaderboard 切片

排行榜 label、label_color/value_color、style、shown、size 与 items 列表（label/value/
player_id/颜色/条目样式）迁入 Rust VM 类型化状态；23 个 `Leaderboard*` 函数由 VM bridge
执行。SIM 的 leaderboard 包装改为调用 `vm:lb_op(op, handle, ...)`（add/remove/remove_player/
clear/sort/set_item_*/set_label*/set_style/set_value_color/display/set_size/is_displayed/
item_count/get_label/player_index/has_player），状态以只读快照 `vm:lb_snapshot(handle)`
返回 `{label,shown,size,label_color,value_color,style,items}` 兼容测试/调试字段读取。
`CreateLeaderboard`/`DestroyLeaderboard` 与 `PlayerGet/SetLeaderboard` 的句柄/玩家关联仍在 Lua。

### 状态型 common：texttag / weathereffect 切片

texttag 的 text/height/x/y/z/color/velocity/visible/suspended/permanent/age_base/age_time/
lifespan/fadepoint/expire_seq/unit 与 weathereffect enabled 迁入通用 object-field 存储；
`SetTextTagText` / `SetTextTagPos` / `SetTextTagColor` / `SetTextTagVelocity` /
`SetTextTagVisibility` / `SetTextTagFadepoint` / `EnableWeatherEffect` 共 7 个 native 由
VM bridge 执行。TextTag 的调度字段仍由 Lua 调度器经同一透明代理读写
（SetTextTagSuspended/Permanent/Age/Lifespan/PosUnit 保留 Lua 调度/单位坐标逻辑）；
SIM 状态保留透明标量/颜色/unit 句柄代理。

### 状态型 common：music / cinefilter 全局状态

音乐状态（name/playing/thematic/from_ms/position_ms/volume/map_music）与电影滤镜状态
（shown/texture/blend_mode/duration/start_color/end_color/start_uv/end_uv/tex_flags）
迁入通用 object-field 存储，使用固定状态 id（`0xFFFF0001` / `0xFFFF0002`）而不占用
真实句柄；12 个音乐函数与 10 个 CineFilter 函数共 22 个 native 由 VM bridge 执行。
SIM 的 `ctx.game.music` / `ctx.game.cine_filter` 保留透明字段/颜色/UV/map_music 代理，
并在安装时初始化以兼容 JASS-first 访问。

### 状态型 common：sound 切片

sound 的 file/label/looping/is_3d/fade 参数/volume/channel/pitch/位置/距离/cone/velocity/
playing/started_at/position_ms/duration_ms/kill_when_done/kill_seq/unit/stacked 等字段
迁入通用 object-field 存储（cone_orientation/velocity 存为分量字段）；17 个
`SetSound*` / `GetSoundDuration` / `RegisterStackedSound` / `UnregisterStackedSound` /
`AttachSoundToUnit` / `GetSoundIsLoading` / `GetSoundFileDuration` 由 VM bridge 执行。
StartSound/StopSound/KillSoundWhenDone/GetSoundIsPlaying/SetSoundPlayPosition/
TriggerWaitForSound 仍由 Lua 处理调度/销毁，但经同一透明代理读写 VM 字段。

### 状态型 common：multiboard 切片

多面板 title/title_color/rows/cols/shown/minimized 与二维 cells（value/icon/width/
show_value/show_icon/value_color）迁入 Rust VM 类型化状态；22 个 `Multiboard*` /
`IsMultiboard*` 函数由 VM bridge 执行。DLL 新增 `vm:mb_op` / `vm:mb_snapshot` /
`vm:mb_get_cell`；SIM 的 multiboard 状态保留 live items/row/cell 代理与只读 meta 快照，
旧 Lua 包装与测试可直接读写 `state.items[r][c]`。multiboarditem 句柄的
(board,row,col) 映射写入 VM 的 `mb_board`/`mb_row`/`mb_column` object field，
供 bridge 的单格 setter 使用；MultiboardGetItem/ReleaseItem 与创建/销毁句柄仍在 Lua。

### 状态型 common：start location / prio 切片

出生点 defined 坐标、prio_count 与 prio 槽位迁入通用 object-field 存储（固定状态 id
`0xFFFF0004`）；`DefineStartLocation`、`DefineStartLocationLoc`、`GetStartLocationX/Y`、
`SetStartLocPrioCount`、`SetStartLocPrio`、`GetStartLocPrioSlot`、`GetStartLocPrio`
共 8 个 native 由 VM bridge 执行；`GetStartLocationLoc` 仍在 Lua 创建新 location 句柄。
SIM 的 `ctx.game.start_locations` 保留 live defined/prio_count/prio map 代理并在安装时
预初始化，兼容 JASS-first 与直接字段读取。

### 状态型 common：map meta / players / teams 切片

map_description/map_flags/tutorial_cleared/disable_restart_mission/do_not_save_replay(_at)/
num_players/num_teams/default_num_* 迁入固定状态 id `0xFFFF0005` 的 object-field 存储；
`SetMapDescription`、`SetTutorialCleared`、`DisableRestartMission`、`SetMapFlag`、
`IsMapFlagSet`、`SetPlayers`、`SetTeams`、`GetPlayers`、`GetTeams` 共 9 个 native 由 VM
bridge 执行。`ctx.game.meta` 为 raw 后备表 + VM 字段/`map_flags` map 的透明代理并在安装时
预初始化；`SetMapName`/`DoNotSaveReplay` 因需同步 MAPNAME/时间戳仍保留 Lua 包装（经代理
写 VM）。同时修正 bridge 对 JASS enum（`Value::Handle`）取整数返回 0 的问题，使 mapflag/
startlocprio 数值与 Lua 常量一致。

### 状态型 common：campaign / UI flags / difficulty / tax 切片

campaign 的 available/missions/buttons 与 menu_race/menu_race_ex/force_select_* 迁入固定
状态 id `0xFFFF0006` 的 object-field 存储；6 个 SetCampaignAvailable/SetMissionAvailable/
SetCustomCampaignButtonVisible/GetCustomCampaignButtonVisible/SetCampaignMenuRace/
SetCampaignMenuRaceEx 由 VM bridge 执行。UI occlusion/user_control/user_ui/
reserved_local_hero_buttons 迁入 `0xFFFF0007`，4 个 Enable*/SetReservedLocalHeroButtons
由 bridge 执行。GetDefaultDifficulty/SetDefaultDifficulty 使用 META default_difficulty 并
回退 VM 当前游戏难度；GetPlayerTaxRate/SetPlayerTaxRate 的 (src,other,resource) 税率
迁入 META object-field。SIM `ctx.game.campaign`/`ctx.game.meta.ui` 保留 raw 后备表 +
VM 字段/嵌套 map 透明代理并在安装时预初始化。

### 状态型 common：UI 输入 / 显示状态补全

`interface_visible` / `interface_fade` / `interface_last`（visible/fade/time）/
`forced_keys`（键 + 时间列表）/ `last_forced_key` / `force_ui_cancel_count` /
`last_force_ui_cancel_at` 迁入 UI 固定状态 id `0xFFFF0007` 的 object-field 存储；
`ShowInterface`、`ForceUIKey`、`ForceUICancel` 共 3 个 native 由 VM bridge 执行。
SIM 的 `ctx.game.meta.ui.forced_keys` 为 live 列表代理（支持 `#`、索引、追加、key/time 表），
`interface_last` 为快照表；Lua 包装经同一代理写 VM，与 bridge 共享状态。

### 状态型 common：world 设置切片

world 的 filters（ally_color_state/creep_camp_filter）、densities（creature/resource）、
volume（按 volume group）、environment（sky/day_night/intro/water_deforms/water_color）、
fog（terrain 7 字段 + legacy/unit a..e）迁入固定状态 id `0xFFFF0008` 的 object-field
存储；`Get/SetAllyColorFilterState`、`Get/SetCreepCampFilterState`、
`Get/SetCreatureDensity`、`Get/SetResourceDensity`、`VolumeGroupReset/SetVolume`、
`SetDayNightModels`、`SetSkyModel`、`SetIntroShotModel`、`SetWaterBaseColor`、
`SetWaterDeforms`、`SetTerrainFogEx`、`SetTerrainFog`、`SetUnitFog`、`ResetTerrainFog`
共 19 个 native 由 VM bridge 执行。SIM 的 `ctx.game.world` 为 raw 后备表 + filters/
densities/volume/environment/fog 嵌套 live 代理并在安装时预初始化；`VolumeGroupReset`
的 Lua 包装改为逐组写代理（与 bridge 的 clear-prefix 语义一致）；`VolumeGroupSetVolume`
bridge 声明参数类型为 `volumegroup`。

### 状态型 common：terrain / pathing / camera noise 切片

world.terrain defaults（default_type/default_variation/default_cliff）、tiles（按图块
type/variation + exists）、cliffs（按图块）与 pathing（按图块 × pathingtype）迁入
world 固定状态 id `0xFFFF0008` 的 object-field 存储；`GetTerrainType` /
`GetTerrainVariance` / `GetTerrainCliffLevel` / `SetTerrainType`（square/circle area
铺图块）/ `SetTerrainPathable` / `IsTerrainPathable` 由 VM bridge 执行。
camera_noise source/target 的 magnitude/velocity/vertical_only 迁入 VM；
`CameraSetSourceNoise/Ex`、`CameraSetTargetNoise/Ex` 由 bridge 执行。SIM 的
`world.terrain`（tiles/cliffs live 代理，支持直接注入 cliffs）、`world.pathing`
（图块行 × pathingtype 代理）与 `world.camera_noise` 嵌套代理继续兼容测试直读。

### 状态型 common：blight / fog state 切片

枯化 cells（按图块）与 blight ops 列表（kind/player/x/y/radius/add/minx/miny/maxx/maxy）
迁入 world 固定状态 id `0xFFFF0008` 的 object-field 存储；`IsPointBlighted`、`SetBlight`、
`SetBlightPoint`、`SetBlightLoc`、`SetBlightRect` 共 5 个 native 由 VM bridge 执行。
战争迷雾 state 按 `player × 图块` 的 cells 与 fog_state_ops 列表迁入 VM；
`SetFogStateRadius`、`SetFogStateRadiusLoc`、`SetFogStateRect` 共 3 个 native 由
bridge 执行。SIM 的 `world.blight`（cells live map + ops 列表代理）、
`world.fog_states`（按玩家行代理，未写入玩家返回 nil）、`world.fog_state_ops`
（ops 列表）保持兼容直读；Lua 包装的 `remember` 追加和状态写入经代理落到 VM，
fog 包装新增 `fog_cells` 辅助先写存在标记再取行代理。

### 状态型 common：fog enable / doodad animation

战争迷雾总开关 `fog_enabled` / `fog_mask_enabled` 迁入固定状态 id `0xFFFF0009` 的
object-field 存储，`FogEnable` / `IsFogEnabled` / `FogMaskEnable` / `IsFogMaskEnabled`
共 4 个 native 由 VM bridge 执行（缺省 true；Lua 包装同时同步 ctx.game 字段）。
`world.doodad_animations` 请求列表迁入 world 固定状态 ops 存储，`SetDoodadAnimation` /
`SetDoodadAnimationRect` 共 2 个 native 由 bridge 执行；list 代理保留 mode/x/y/radius/
doodad_id/nearest_only/anim_name/anim_random/minx/miny/maxx/maxy 字段，Lua `remember`
路径与 bridge 共享状态。

### 状态型 common：camera 切片

镜头标量（x/y/z/distance/far_z/aoa/fov/roll/rotation/smoothing_factor）、按 camera field
的字段表与 bounds[1..4] 迁入固定状态 id `0xFFFF000A` 的 object-field 存储；
`GetCameraField` / `SetCameraField` / `AdjustCameraField`、`SetCameraPosition` /
`PanCameraTo` / `PanCameraToTimed` / `PanCameraToWithZ` / `PanCameraToTimedWithZ` /
`ResetToGameCamera`、`GetCameraTargetPositionX/Y/Z`、`GetCameraEyePositionX/Y/Z`、
`GetCameraBoundMinX/MinY/MaxX/MaxY`、`SetCameraBounds`、`CameraSetSmoothingFactor`
共 21 个 native 由 VM bridge 执行。SIM 的 `ctx.game.camera` 为 raw 后备表 + VM
标量/fields map/bounds 数组的 live 代理并预初始化，兼容 bj/code_ext 直接写
camera.bounds / camera.fields / camera.smoothing_factor；Lua 的 SetCameraBounds /
CameraSetSmoothingFactor 也改为写同一代理。CameraSetup* 句柄生命周期与 GetCamera*Loc
仍在 Lua（坐标从 VM 代理读取）。

### cinematic subtitles + 非状态空操作/查询桩

`ForceCinematicSubtitles` 的 `cinematic_subtitles` 迁入固定状态 id `0xFFFF0009` 的
object-field 存储并由 bridge 执行（Lua 包装同步 ctx.game 字段）。另将 common_game 的
20 个空操作（Enable*Select/Enable*FogBoundary/SetAltMinimapIcon/SyncSelections/
SetCameraQuickPosition/StopCamera/SetCameraRotateMode/SetCamera*Controller/
SetCinematicCamera/SetCinematicScene/EndCinematicScene/SetIntroShotText/Play*Cinematic/
SetOp/EdCinematicAvailable）与 `GetCameraMargin` 查询共 21 个非状态函数迁入 bridge
（保持原 no-op / 0.0 语义，声明按 common.j 精确类型）。

### 状态型 common：player 标量状态切片

16 个玩家的标量字段 name/color/controller/slot_state/race/team/start_location/handicap/
handicap_xp/selectable/on_score_screen/online/has_left 迁入固定状态 id `0xFFFF000B` 的
object-field 存储；`GetPlayerId` / `GetPlayerName` / `SetPlayerName` /
`GetPlayerColor` / `SetPlayerColor` / `GetPlayerController` / `SetPlayerController` /
`GetPlayerSlotState` / `GetPlayerRace` / `SetPlayerRacePreference` /
`GetPlayerSelectable` / `GetPlayerTeam` / `SetPlayerTeam` / `GetPlayerStartLocation` /
`SetPlayerStartLocation` / `ForcePlayerStartLocation` / `GetPlayerHandicap` /
`SetPlayerHandicap` / `GetPlayerHandicapXP` / `SetPlayerHandicapXP` /
`SetPlayerOnScoreScreen` 共 21 个 native 由 VM bridge 执行。`ctx.player_by_id[i]` 与
player handle 的 rec.state 改为 raw 后备表 + VM 标量 live 代理（alliance/resources/
player_state/techs/object_limits/index 等仍在 raw）；因 native 安装早于 `init_players`，
新增 `Ctx.after_init_players` 钩子（common_game 安装时注册）延后包裹并同步 rec.state；
Lua 包装与 direct 写 `player_by_id[i].slot_state` 都经代理落 VM。

### 状态型 common：camera setup + 可见性常量查询

camerasetup 句柄的 x/y、按 camerafield 的字段表与字段键列表迁入固定状态 id
`0xFFFF000C` 的 object-field 存储（key 含 setup 句柄 id）；`CameraSetupSetField` /
`CameraSetupGetField` / `CameraSetupSetDestPosition` / `CameraSetupGetDestPositionX/Y`、
`CameraSetupApply` / `CameraSetupApplyWithZ` / `CameraSetupApplyForceDuration` /
`CameraSetupApplyForceDurationWithZ` 共 9 个 native 由 VM bridge 执行。
`CreateCameraSetup` 仍在 Lua 创建句柄，但 rec.state 改为 raw 后备 + VM x/y/fields live
代理（fields 支持 `__pairs`，兼容 code_ext 遍历字段）；GetCameraSetupDestPositionLoc
仍创建 location。另将 10 个常量可见性查询（IsUnitVisible/Detected/IsVisibleToPlayer/
IsLocationVisible 返回 true；IsUnitFogged/Masked、IsLocationFogged/Masked、IsFoggedToPlayer/
IsMaskedToPlayer 返回 false）与 `GetPlayerStructureCount`（返回 0）共 11 个非状态查询桩
按 common.j 精确声明迁入 bridge。

### 状态型 common：ping / alliance / player score

`ctx.game.pings` 历史列表（x/y/duration/time）迁入固定状态 id `0xFFFF000D` 的
object-field 存储，`PingMinimap` / `PingMinimapEx` 共 2 个 native 由 bridge 执行；
列表代理支持 `#`/索引/追加，Lua 包装路径继续记录 ctx.sched.now。玩家联盟按
source × other × alliancetype 的布尔表迁入 `0xFFFF000B`（嵌套 alliance/dst/flag 与 key
列表，行代理支持 `__pairs`），`GetPlayerAlliance` / `SetPlayerAlliance` 共 2 个 native
由 bridge 执行；is_ally / AI / common_unit 的 pairs 读取保持兼容。玩家分数按
player × playerscore 迁入 VM，`GetPlayerScore` 由 bridge 执行；`st.scores` 改为 live
map 代理，`alliance` 改为嵌套 live 代理。

### 状态型 common：player_state / tech / abilities 映射

玩家资源/状态表 `player_state[id]`（含 gold/lumber/food_used/food_cap/food_made/
hero_tokens/gold_gathered/lumber_gathered 默认值种子）迁入 `0xFFFF000B`；
`GetPlayerState` 由 bridge 执行；SetPlayerState 后来也迁入 bridge，并新增 Lua
player_state_hook 回调以保留 TriggerRegisterPlayerStateEvent 的事件检查与旧值/新值
比较。科技 `tech_researched` / `tech_count` / `tech_max` 与 `abilities`
表改为 live map 代理；`GetPlayerTechCount` / `GetPlayerTechMaxAllowed` /
`GetPlayerTechResearched` / `SetPlayerTechMaxAllowed` / `SetPlayerTechResearched` /
`AddPlayerTechResearched` 与 `SetPlayerAbilityAvailable` 共 7 个 native 由 bridge 执行。

### 状态型 common：player 关系 / observer / race pref 查询

`IsPlayerAlly` / `IsPlayerEnemy` 由 bridge 根据 VM 的 alliance 嵌套表（逐 flag 检查）
与 team 字段计算（同一玩家 ally=true、enemy=false；同队 ally=true；与旧 is_ally 规则
一致）。`IsPlayerObserver` 读取 player_state VM map 的 OBSERVER(11)/OBSERVER_ON_DEATH(10)。
`IsPlayerRacePrefSet` 读取 VM race 位掩码并支持 RACE_PREF_USER_SELECTABLE(64) 的
race_selectable 字段；race_selectable 也迁入 player 标量 VM 字段
（SetPlayerRaceSelectable 仍为 Lua 包装，经代理写 VM）。

### 状态型 common：hash flush / sound environment / player handle

`FlushGameCache`、`FlushParentHashtable`、`FlushChildHashtable` 直接调用 Shared 的
cache/hashtable flush 方法并清 VM 状态（声明按 common.j）。`NewSoundEnvironment` 的
sound_environment 字符串迁入 `0xFFFF0009` 的 object-field 存储（Lua 包装同步写
ctx.game 字段）。另新增 `player_handles`（index -> handle）反向映射，`Player` /
`GetLocalPlayer` 共 2 个 native 返回 VM 中真实 player handle（与 Lua 包装的
Player(0..15) 同一 handle id）；这两个是 handle 解析查询，计入非状态桩。

### 状态型 common：stock 切片

全局库存与单位库存迁入 world 固定状态 id `0xFFFF0008` 的 object-field 存储（key 形如
`stock:global:item:<type>:current/max/exists` 与 `stock:unit:<unitHandleId>:unit:<type>:...`）。
`AddItemToStock` / `AddUnitToStock` / `RemoveItemFromStock` / `RemoveUnitFromStock` /
`SetAllItemTypeSlots` / `SetAllUnitTypeSlots` 共 6 个 native 由 bridge 执行；
`AddItemToAllStock` / `AddUnitToAllStock` / `RemoveItemFromAllStock` /
`RemoveUnitFromAllStock` 仍留 Lua（需遍历存活单位），但经同一 VM 代理写入并同步全部
单位库存。SIM 的 `ctx.game.world.stock` 改为 live 代理（items/units/by_unit/
item_type_slots/unit_type_slots），`items[type]` 返回 current/max live 条目、不存在
返回 nil；`by_unit[unitId]` 返回与 `ctx:unit_state(unit).stock` 同一个单位库存代理
（缓存按 unit handle id）。新增 `ctx.ensure_unit_stock` 钩子（Ctx:unit_state 中调用），
在 JASS-first bridge 写入后懒挂单位库存代理。

### 状态型 common：race-select / player leaderboard / multiboard suppress

`SetPlayerRaceSelectable` 写 player VM 的 race_selectable 字段；`PlayerSetLeaderboard`
将 leaderboard handle id 写入 player VM 的 leaderboard 字段，Lua PlayerGetLeaderboard
改为按 id 包装并校验句柄有效性（Get 仍留 Lua）；`MultiboardSuppressDisplay` 写既有
`0xFFFF0003` 的 suppressed object-field（Lua 包装同步 ctx.game 字段）。另将
`UnitShareVision`（原本仅校验 unit/player、无状态效果）作为非状态空操作按 common.j
声明迁入 bridge。

### 内置 common.j：声明/类型/常量 + 纯函数

`crates/jass-vm/src/common.j` 是由 `data/api_db.lua` 的 `jass.common` 模块生成的
**VM 内置 common.j 声明环境**：93 个句柄类型、1162 个 native 声明、426 个枚举/原始常量。
`vm:load` 会在 Lua 传入的扩展 prelude 之前自动加载它，调用者即使传空 prelude 也能解析
`common.j` 类型与常量（`vm:globals()` 中它们属于 `script == 0`）。`src/sim/jass_prelude.lua`
现在只生成 `jass.code` / `jass.japi` / `jass.ai` 的扩展声明，并跳过所有 common 重名项。

`crates/jass-vm/src/common.rs` 已把 **75 个纯 common.j native** 写进 VM，宿主不提供
Lua hook 时也能运行（`test` 中普通 JASS 脚本调用它们不会再进入 Lua）：

- 44 个枚举转换 `Convert*`；
- 转换/数值/字符串：`I2R`、`R2I`、`I2S`、`S2I`、`R2S`、`S2R`、`R2SW`、`StringLength`、
  `SubString`、`StringCase`、`StringHash`、`GetLocalizedString`、`GetObjectName`、
  `UnitId2String`、`AbilityId2String`、`OrderId2String`、`UnitId`、`AbilityId`、`OrderId`；
- 数学：`Deg2Rad`、`Rad2Deg`、`Sin`、`Cos`、`Tan`、`Asin`、`Acos`、`Atan`、`Atan2`、
  `SquareRoot`、`Pow`；
- `GetHandleId`（读取 VM 分配的句柄 id）。

JASS 集成里这些名字由 VM built-in 优先处理，Lua hook 不再覆盖；主分支 `main` 仍停留在
`v1.0.0`（纯 Lua SIM），本阶段及后续改动只在 `feat/jass-vm-dll` 验证，稳定后再合并。
从这一层开始，纯函数注册已下沉到 `Host::build_natives`（Rust 核心引擎也直接可用），
CLI 默认 prelude 也已改为内置 common.j + host extras；DLL bridge 不再自行注册它们。
依赖 SIM 世界状态的 common.j（单位、玩家、事件、UI、物编等）仍通过 VM 的 native
API 由 Lua 绑定（RNG 3 + 游戏状态 10 + 游戏类型 2 + gamecache 26 + hashtable 97 + pool 4 + time 3 + group 4 + force 4 + region 5 + rect 8 + location 9 + timerdialog 7 + quest 16 + dialog/defeat/fog 5 + image 8 + ubersplat/lightning 13 + leaderboard 23 + texttag/weather 7 + music/cinefilter 22 + sound 17 + multiboard 22 + start location 8 + map meta 9 + campaign/UI/diff/tax 14 + UI input/display 3 + world settings 19 + terrain/pathing/camera noise 10 + blight/fog 8 + fog enable/doodad 6 + camera 21 + ForceCinematicSubtitles 1 + player 标量状态 21 + camera setup 9 + ping/alliance/score 5 + player_state/tech/abilities 8 + SetPlayerState 1 + player 关系/observer/race pref 4 + hash flush/sound env 4 + stock 6 + race-select/leaderboard/suppress 3 已迁入 VM；另有 44 个非状态桩（9 core + 21 空操作/查询 + 11 可见性/结构查询 + 2 Player handle 查询 + 1 UnitShareVision 空操作）；其余 568 个见 [GAPS.md](GAPS.md)）；后续按子系统
迁移这些实现与状态。

句柄的 ID 分配与计数也属于 VM 的 `jass-vm::HandleAllocator`（`crates/jass-vm/src/handles.rs`）：
从 `0x100000` 起分配、不复用 ID，维护 created/destroyed/alive/max 与按类型 counts。
集成分支的 `src/sim/jass_vm.lua` 让每个 SIM runtime 只创建一个 VM 实例，`Handle.new` 在
启动时就使用它分配 player 等句柄；`src/sim/handle.lua` 只保存 recs/state/代理和泄漏明细，
`jass.debug.handlemax/handlecount`、`ctx.handle.counts` 都从 VM 统计读取，Lua 不再累加计数。

集成分支 `feat/jass-vm-dll` 的 SIM 集成：`src/sim/jass_prelude.lua` 从 `data/api_db.lua` 生成 non-common 扩展声明，
`src/sim/modules/globals.lua` 已改为调用 `bin/jass_vm.dll`（旧 Lua JASS 解释器已移除）。
接入后在共享的本地 292 个 Lua SIM 检查上全部通过（包括 JASS 全局、原生调用、触发器
动作/条件桥接与 `jass.debug.globaldef`）。

## 构建与测试

要求 Rust 1.85+（本机以 Rust 1.100 验证）；workspace 零第三方依赖，可离线构建。

```powershell
cd jass-vm
cargo test --offline --workspace
cargo build --release
cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc
```

当前测试：**55 个** + 1 个 doctest（上游核心/词法/VM 35 个、数学 2 个、宿主/自定义 native
集成 8 个、common 内置 2 个、check-only 1 个、核心 common 加载 1 个、RNG 1 个、HandleAllocator 1 个、CLI 4 个，其中 CLI 使用随附的真实 Lua 5.3 运行检查；另外通过集成分支 SIM 的
292 个 Lua 集成检查验证 DLL 路径）。

尚未补齐的 VM 项（1.32 API 目录、状态型 common 实现、静态检查边界）见
[GAPS.md](GAPS.md)。

## 命令行用法

```powershell
# 默认使用内置 common.j + host extras：I2S/R2S、计时器、TriggerSleepAction 等
cargo run --release -- examples/hello.j --time 1

# 触发器条件/动作
cargo run --release -- examples/triggers.j --time 1

# Lua 源码语法检查（文件或目录）
cargo run --release -- lua-check <地图脚本目录>
cargo run --release -- --check <单个文件.lua>

# 用真实 Common.j + Blizzard.j 做完整类型检查（不执行）
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>

# 执行真实地图脚本并推进 1 秒虚拟时间
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --time 1 <war3map.j>
```

选项：

| 选项                   | 作用                                                                         |
| ---------------------- | ---------------------------------------------------------------------------- |
| `--prelude FILE`       | 先加载的前置 JASS 文件，可重复；一旦给出则不再加载内置 common.j              |
| `--no-core`            | 没有 `--prelude` 时不加载内置 common.j + host extras                         |
| `--entry NAME`         | 全局初始化后调用的入口（默认存在 `main` 时调用 `main`）                      |
| `--time SECONDS`       | 入口线程之后继续处理计时器/触发器/休眠的最大虚拟秒数（默认 0）               |
| `--max-events N`       | 最多处理的调度唤醒数（默认 100000，防止零延迟定时器死循环）                  |
| `--check`              | 只解析并类型检查，不执行；单个 `.lua`（无 `--prelude`）时走 Lua 检查         |
| `--parse-only`         | 只做词法/语法检查；单个 `.lua`（无 `--prelude`）时走 Lua 检查                |
| `--strict-natives`     | 任何声明了但没有宿主实现的 native 都视为加载错误                             |
| `--quiet`              | 隐藏状态和 stub 汇总（程序输出/错误仍显示）                                  |
| `--help` / `--version` | 帮助/版本                                                                    |

`lua-check` 子命令：`jass-vm lua-check [--quiet] [--lua-exe PATH] <file-or-dir>...`。

退出码：`0` 正常；`1` 解析/类型/加载或运行时错误，或触达 `--max-events`；`2` 参数/文件读取错误。
运行时错误（包括定时器/触发器独立线程中的错误）会输出到 stderr。

### 真实地图检查记录

在本机一张 VJASS 编译后的 `war3map.j` + 1.27.1 `Common.j` + `Blizzard.j` 上：

- `--check`：`checked 3 file(s) OK: 2103 function(s), 952 global(s)`；
- `--time 1` 冒烟：`main` 正常结束，无运行时错误，仍有未实现的游戏 native 以 stub 默认值运行。
  这是语言/初始化层面的验证，不代表地图玩法在真实引擎中通过。

## 作为 Rust 库嵌入

`crates/jass-vm/src/lib.rs` 暴露 `SourceFile`、`Engine`、`RunStats`：

默认嵌入可以直接让核心 VM 自动带上内置 common.j（随后通常再传 non-common 扩展
声明，例如 Blizzard.j/AI 的声明）：

```rust
use jass_vm::{Engine, SourceFile};

let sources = [
    SourceFile::from_path("Blizzard.declarations.j")?, // 可选：non-common 扩展声明
    SourceFile::new("test.j", "function main takes nothing returns nothing\n call Print(I2S(42))\nendfunction"),
];
let mut engine = Engine::load_with_common(&sources, false)?;
let stats = engine.run_entry(None, 1.0, 100_000)?;
```

`Engine::load_with_common` 自动把 `common.j` 放到 sources 最前面；`Host::build_natives`
默认注册 75 个纯 common.j 实现，因此不再需要 SIM/Lua hook。需要自定义 prelude 的旧路径
仍可使用 `Engine::load`：

```rust
use jass_vm::{Engine, SourceFile};

let sources = vec![
    SourceFile::from_path("prelude/core.j")?,
    SourceFile::new("test.j", "function main takes nothing returns nothing\n call Print(\"hi\")\nendfunction"),
];
let mut engine = Engine::load(&sources, false)?; // false = missing natives become stubs
let stats = engine.run_entry(None, 1.0, 100_000)?;
println!("{:?}", stats.output);
```

需要自己的游戏 native 时，可直接使用 vendored `ow3-jass` 的
`ow3_jass::vm::{Natives, Vm}`，或扩展 `host.rs` 的 `build_natives`。更推荐用
`Engine::load_with_natives` 在加载前注册自定义 native（回调内置安装之后、VM 绑定之前运行，
因此也可以覆盖内置实现；签名不一致会在加载时报错）：

```rust
use std::rc::Rc;
use jass_vm::{Engine, SourceFile, Value};

let script = SourceFile::new(
    "custom.j",
    r#"
native AddMul takes integer a, integer b, integer c returns integer
function main takes nothing returns nothing
    call Print(I2S(AddMul(2, 3, 4)))
endfunction
"#,
);
let sources = [SourceFile::from_path("prelude/core.j")?, script];
let mut engine = Engine::load_with_natives(&sources, true, |_host, natives| {
    natives.register(
        "native AddMul takes integer a, integer b, integer c returns integer",
        Rc::new(|_vm, args| {
            let (Value::Integer(a), Value::Integer(b), Value::Integer(c)) =
                (&args[0], &args[1], &args[2])
            else {
                unreachable!()
            };
            Ok(Some(Value::Integer(a + b * c)))
        }),
    );
})?;
let stats = engine.run_entry(None, 0.0, 100_000)?;
assert_eq!(stats.output, vec!["14"]);
```

`NativeFn = Rc<dyn Fn(&mut Vm, &[Value]) -> Result<Option<Value>, RuntimeError>>`，
`Value`、`Natives`、`NativeFn`、`RuntimeError`、`Vm` 均已从 crate 根重新导出。

## 能证明什么、不能证明什么

**可以**：验证 JASS 语法/类型/字节码语义、运算与边界行为、递归/数组/字符串、代码值/回调、
`ExecuteFunc`、`TriggerSleepAction`、触发器条件与动作、计时器调度、操作上限、线程错误隔离；
也可以用现成 Lua 5.3 运行时对地图 Lua 源码做编译级语法检查。

**不能**：

- 不编译 vJASS/Zinc 源码；请先用 JassHelper/w3x2lni 等生成普通 JASS（`war3map.j`）。
- Lua 检查只调用现有 Lua 5.3 的 `loadfile` 编译语法，不执行 chunk、不做类型/名字/运行时检查；
  它不是 Lua SIM，不能运行 Lua 地图脚本。
- 不提供完整魔兽游戏原生库：单位、物品、技能、地形、寻路、UI、音效、多人同步等大多数 native
  在真实地图里会走 stub 默认值。`--strict-natives` 对真实 `Common.j` 通常会提示大量缺失实现。
- 计时器调度是 `f64` 秒的简化队列，不是引擎 0.005s tick/软浮点的逐帧逐位复刻；
  周期计时器、暂停/恢复、事件顺序适合逻辑测试，不应作为逐帧回放器。
- 随机数是固定种子 xorshift，不是 Warcraft III 的随机数生成器；`StringHash` 是大小写敏感的
  FNV-1a 近似，不是游戏 SStrHash2。若需逐位一致，请替换对应 host native。
- 没有真实 MPQ/W3X 解包、地图加载、存档/读档、调试器、JASS 字节码文件（.jvm）读写。
- `ExecuteFunc`、触发器动作等采用本地同步/可休眠线程调度；与真实游戏线程时序的细微差异不在保证内。
- 本分支只保留 Rust `jass-vm`（及其 JASS 数据/规范/测试）；不包含原 Lua SIM 运行时，
  也不执行 Lua 地图脚本。

## 来源与许可

`crates/ow3-jass` 与 `crates/ow3-math` 取自 [NCrashed/openwar3](https://github.com/NCrashed/openwar3)
提交 `95a6f26cb8ba56a80d85fbfd4ab0f96e0c8fd140` 的 JASS/数学实现（上游许可为 MIT OR Apache-2.0）。
上游许可证副本在 [`licenses/`](licenses/)；`specs/` 保留语言与数学规范参考。

本项目对其做了集成修改：

- 在 `ow3-jass` 中增加 1.29 风格整数 `%`（`BinaryOperator::Modulo`，同 `*`/`/` 优先级，仅整数，
  截断余数，除零抛错）；
- 新增 `crates/jass-vm`：本 README、CLI、可嵌入 `Engine`、native host、触发器/计时器调度、
  Lua 检查桥接、prelude、示例和测试；
- 保留现有 Lua 5.3.5 运行时（`vendor/lua/bin/lua53.exe`、`lua53.dll`，LuaBinaries/MIT）
  用于 Lua 语法检查；`jass_vm.dll` 也动态链接该运行时，便于离线使用；
- 新增 `crates/jass-vm-lua`：手写 Lua 5.3 C API FFI（无第三方 crate），把 JASS VM
  暴露为 `luaopen_jass_vm` DLL；为 SIM 集成增加计数器、全局/数组访问、`call_name`/
  `call_index`、块注释和 native hook；Lua 侧适配位于 `src/sim/`。

`jass-vm` 新增代码沿用本仓库 MIT 许可； vendored 代码仍按 MIT OR Apache-2.0 提供。

---

**English summary:** `jass-vm` is a source-level JASS virtual machine in Rust: full classic
1.27b syntax/type checking/bytecode execution plus the 1.29 integer `%` operator. It embeds
openwar3's `ow3-jass`/`ow3-math` (MIT/Apache-2.0) and adds a host/CLI with conversions, strings,
deterministic math, timers, triggers and cooperative threads. It is not a vJASS compiler or a
complete Warcraft engine: gameplay natives are stubs unless supplied by the embedder, and timer
ordering/randomness/StringHash are host approximations, not bit-exact engine replicas.
