# jass-vm — Rust 源码级 JASS 虚拟机

`jass-vm` 是一个独立的 Rust Cargo workspace：读取 JASS 源码，完成词法/语法分析、类型检查、
字节码编译、线程化执行，并提供嵌入式和命令行宿主。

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
- 最小 `prelude/core.j` 声明了上述类型/native；有 `--prelude` 时不会自动加载它。
- 未实现的 native：默认按声明返回类型填默认值（由 VM 计为 stub，CLI 会列出调用次数）；
  加 `--strict-natives` 可将缺失 native 变成加载错误。

## 构建与测试

要求 Rust 1.85+（本机以 Rust 1.100 验证）；workspace 零第三方依赖，可离线构建。

```powershell
cd jass-vm
cargo test --offline --workspace
cargo build --release
```

当前测试：**45 个**（核心词法/解析/类型检查/VM 35 个，数学 2 个，宿主/集成 6 个，CLI 2 个）。

## 命令行用法

```powershell
# 使用内置 core prelude：递归、字符串、数学、计时器、TriggerSleepAction
cargo run --release -- examples/hello.j --time 1

# 触发器条件/动作
cargo run --release -- examples/triggers.j --time 1

# 用真实 Common.j + Blizzard.j 做完整类型检查（不执行）
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>

# 执行真实地图脚本并推进 1 秒虚拟时间
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --time 1 <war3map.j>
```

选项：

| 选项 | 作用 |
| --- | --- |
| `--prelude FILE` | 先加载的前置 JASS 文件，可重复（顺序：`Common.j` → `Blizzard.j` → 地图脚本） |
| `--no-core` | 没有 `--prelude` 时不加载内置最小 prelude |
| `--entry NAME` | 全局初始化后调用的入口（默认存在 `main` 时调用 `main`） |
| `--time SECONDS` | 入口线程之后继续处理计时器/触发器/休眠的最大虚拟秒数（默认 0） |
| `--max-events N` | 最多处理的调度唤醒数（默认 100000，防止零延迟定时器死循环） |
| `--check` | 只解析并类型检查，不执行 |
| `--parse-only` | 只做词法/语法检查 |
| `--strict-natives` | 任何声明了但没有宿主实现的 native 都视为加载错误 |
| `--quiet` | 隐藏状态和 stub 汇总（程序输出/错误仍显示） |
| `--help` / `--version` | 帮助/版本 |

退出码：`0` 正常；`1` 解析/类型/加载或运行时错误，或触达 `--max-events`；`2` 参数/文件读取错误。
运行时错误（包括定时器/触发器独立线程中的错误）会输出到 stderr。

### 真实地图检查记录

在本机一张 VJASS 编译后的 `war3map.j` + 1.27.1 `Common.j` + `Blizzard.j` 上：

- `--check`：`checked 3 file(s) OK: 2103 function(s), 952 global(s)`；
- `--time 1` 冒烟：`main` 正常结束，无运行时错误，仍有未实现的游戏 native 以 stub 默认值运行。
  这是语言/初始化层面的验证，不代表地图玩法在真实引擎中通过。

## 作为 Rust 库嵌入

`crates/jass-vm/src/lib.rs` 暴露 `SourceFile`、`Engine`、`RunStats`：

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
`ow3_jass::vm::{Natives, Vm}`，或扩展 `host.rs` 的 `build_natives`。`Natives::register`
接收完整 native 声明字符串和 `Rc<dyn Fn(&mut Vm, &[Value]) ...>` 回调。

## 能证明什么、不能证明什么

**可以**：验证 JASS 语法/类型/字节码语义、运算与边界行为、递归/数组/字符串、代码值/回调、
`ExecuteFunc`、`TriggerSleepAction`、触发器条件与动作、计时器调度、操作上限、线程错误隔离。

**不能**：

- 不编译 vJASS/Zinc 源码；请先用 JassHelper/w3x2lni 等生成普通 JASS（`war3map.j`）。
- 不提供完整魔兽游戏原生库：单位、物品、技能、地形、寻路、UI、音效、多人同步等大多数 native
  在真实地图里会走 stub 默认值。`--strict-natives` 对真实 `Common.j` 通常会提示大量缺失实现。
- 计时器调度是 `f64` 秒的简化队列，不是引擎 0.005s tick/软浮点的逐帧逐位复刻；
  周期计时器、暂停/恢复、事件顺序适合逻辑测试，不应作为逐帧回放器。
- 随机数是固定种子 xorshift，不是 Warcraft III 的随机数生成器；`StringHash` 是大小写敏感的
  FNV-1a 近似，不是游戏 SStrHash2。若需逐位一致，请替换对应 host native。
- 没有真实 MPQ/W3X 解包、地图加载、存档/读档、调试器、JASS 字节码文件（.jvm）读写。
- `ExecuteFunc`、触发器动作等采用本地同步/可休眠线程调度；与真实游戏线程时序的细微差异不在保证内。
- SIM（Lua 版本）与 Rust `jass-vm` 是两个独立执行环境：没有互相共享单位/句柄状态。

## 来源与许可

`crates/ow3-jass` 与 `crates/ow3-math` 取自 [NCrashed/openwar3](https://github.com/NCrashed/openwar3)
提交 `95a6f26cb8ba56a80d85fbfd4ab0f96e0c8fd140` 的 JASS/数学实现（上游许可为 MIT OR Apache-2.0）。
上游许可证副本在 [`licenses/`](licenses/)；`specs/` 保留语言与数学规范参考。

本项目对其做了集成修改：

- 在 `ow3-jass` 中增加 1.29 风格整数 `%`（`BinaryOperator::Modulo`，同 `*`/`/` 优先级，仅整数，
  截断余数，除零抛错）；
- 新增 `crates/jass-vm`：本 README、CLI、可嵌入 `Engine`、native host、触发器/计时器调度、
  prelude、示例和测试。

`jass-vm` 新增代码沿用本仓库 MIT 许可； vendored 代码仍按 MIT OR Apache-2.0 提供。

---

**English summary:** `jass-vm` is a source-level JASS virtual machine in Rust: full classic
1.27b syntax/type checking/bytecode execution plus the 1.29 integer `%` operator. It embeds
openwar3's `ow3-jass`/`ow3-math` (MIT/Apache-2.0) and adds a host/CLI with conversions, strings,
deterministic math, timers, triggers and cooperative threads. It is not a vJASS compiler or a
complete Warcraft engine: gameplay natives are stubs unless supplied by the embedder, and timer
ordering/randomness/StringHash are host approximations, not bit-exact engine replicas.
