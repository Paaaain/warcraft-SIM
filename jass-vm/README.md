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
- Lua 运行时位于仓库根目录的 `bin/lua53.exe`（现有 5.3.5 Windows 二进制，MIT）；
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
-- 状态型 bridge API（按模块分组）：rng_*；game_* / game_state_*；
-- cache_*；hashtable_*；group_* / force_* / region_* / rect_* / location_*；
-- td_*；obj_get_field / obj_set_field / obj_clear_prefix；pool_*；
-- lb_*；mb_*；player_set_index 等。完整签名与语义以 GAPS.md 和源码为准。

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
local wb_bytes, err2 = excel:read_bytes(xlsx_bytes) -- 直接解析二进制数据，无需路径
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
`xlsx_read_json_bytes(data, len)` / `xlsx_read_json_bytes_len(data, len, out_len)` /
`xlsx_free(ptr)` / `xlsx_version()` / `xlsx_lua_compat()` / `xlsx_last_error()`；
FFI 包装同时提供 `xlsx.read_bytes(data)` 与 `xlsx.read_json_bytes(data)`。

同目录还有两个纯 C ABI 的 FFI 包：`crates/bignum-ffi` → `ffi/bignum_lua53_x86/`、
`ffi/bignum_lua54_x86/`（大整数模幂/SHA-1，兼容 `jass.bignum` API）；以及
`crates/jass-check-ffi` → `ffi/jass_check_lua53_x86/`、`ffi/jass_check_lua54_x86/`
（复用 `jass_vm::check_with_common`，返回 JSON 诊断，不执行脚本）。

### 状态型 common 与 VM bridge

475 个状态型 common native 已迁移到 VM bridge，覆盖：

- RNG、游戏速度/难度/暂停、time/game state、gamecache、hashtable、pool；
- group、force、region、rect、location；
- timerdialog、quest/questitem、dialog/defeatcondition/fogmodifier、image、ubersplat/lightning；
- leaderboard、multiboard、texttag/weathereffect、music/cinefilter、sound；
- start location、map meta、campaign/UI flags、difficulty/tax、world/terrain/pathing、
  blight/fog state、camera/camera setup；
- player 标量/state/tech/ability/alliance/score/race 等，以及 stock、race-select、
  leaderboard 关联与 44 个非状态桩。

SIM 保留世界对象创建、事件派发与调度器，Lua 包装通过透明代理共享 VM 状态；其余 common.j
native 经 VM 的 Lua native hook 调用。逐项迁移记录保存在 [GAPS.md](GAPS.md) 和 git 历史中，
不再在 README 维护流水账。

`common.j` 的 75 个纯函数（`Convert*`、字符串/数值/数学转换等）由 VM 实现；SIM 的
`common_core.lua` 通过 `vm:pure_natives()` 获取名单并转发 `vm:call_name`，不再保存第二份实现。
`GetHandleId` 需要 SIM 句柄适配，仍由 Lua 桥接。`vm:is_loaded()` 可用于按需加载 common-only
骨架；`vm:call_name` 也可用于从 Lua 调用 VM native。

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
- 保留现有 Lua 5.3.5 运行时（仓库根 `bin/lua53.exe`、`lua53.dll`，LuaBinaries/MIT）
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
