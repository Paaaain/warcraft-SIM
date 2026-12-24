# jass-vm — Rust 源码级 JASS 虚拟机

**简体中文** | [English](README.en.md) | [繁體中文](README.zh-TW.md)

本分支（`feat/jass-vm-rust`）只保留 **Rust** 相关的 JASS/Lua 工具代码与数据：源码级 JASS
虚拟机、内置宿主、命令行、最小 prelude、上游规范/许可证、示例和测试。原 Lua SIM 运行时代码
不在此分支。Rust VM 可构建为主分支 Lua SIM 直接加载的 `jass_vm.dll`；SIM 侧的接入改动在
配套分支 `feat/jass-vm-dll`（见下方“与 Lua SIM 集成”）。

## 功能

- **完整 JASS 语言**（Warcraft III 1.27b 语义）：词法/语法、类型检查、字节码编译与执行；
  支持 1.29 整数 `%` 扩展。
- 变量/常量/数组/递归/代码值/全部表达式/短路求值/`if`/`loop`/`return`/`debug`。
- 32 位整数回绕、确定性软浮点实数、每线程 300,000 操作上限、线程休眠/恢复与错误隔离。
- 内置宿主：转换、字符串、数学、随机、输出、计时器、触发器/条件/动作、
  `TriggerSleepAction`、`ExecuteFunc`、玩家/句柄与 `GetHandleId`。
- 未实现的游戏 native 可按声明返回默认 stub（`--strict-natives` 可要求全部实现）。
- **Lua 语法检查**：Rust 调用随附的现成 Lua 5.3 运行时编译检查，不执行 Lua；可递归检查地图 `.lua` 文件。
- **自定义 native 注册**：`Engine::load_with_natives` 在加载前注册；可新增或覆盖内置实现。
- **Lua 5.3 C 模块 DLL**：`jass-vm-lua` crate 导出 `luaopen_jass_vm`，可由 32 位
  Windows Lua 5.3 `require`；提供 JASS 执行、native hook、全局/数组访问与统计。

## 快速开始

要求 Rust 1.85+（本机以 Rust 1.100 验证）；零第三方 crates，可离线构建。

```powershell
cd jass-vm
cargo test --offline --workspace
cargo run --release -- examples/hello.j --time 1
cargo run --release -- examples/triggers.j --time 1

# JASS 类型检查 / Lua 语法检查
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>
cargo run --release -- lua-check <地图脚本目录>
cargo run --release -- --check <单个文件.lua>

# 构建供主分支 Lua SIM 加载的 32 位 DLL
rustup target add i686-pc-windows-msvc
cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc
# -> target/i686-pc-windows-msvc/release/jass_vm_lua.dll
# 部署到主分支 SIM 时复制并重命名为 bin/jass_vm.dll
```

也可使用 `cargo build --release` 后运行 `jass-vm\target\release\jass-vm.exe`。

## 与 Lua SIM 集成

分支 `feat/jass-vm-dll` 基于 `main`，复用本分支的 Rust `jass-vm`，并做以下接入：

- `bin/jass_vm.dll`：本分支 `jass-vm-lua` 的 32 位构建产物；
- `src/sim/jass_prelude.lua`：从 `data/api_db.lua` 生成 native/类型/常量声明；
- `src/sim/modules/globals.lua`：不再包含 Lua 版 JASS 解释器，改为调用 DLL 执行
  `war3map.j`；JASS native 调用经 hook 转回 SIM 的 `jass.common/code/japi/ai`，JASS 的
  code 值转换为 SIM 事件系统可调用的 Lua 回调（触发器条件/动作仍由 SIM 调度）。

在本地 292 个 main SIM 检查上全部通过，包括 `jass.globals` 的 8 项测试与
`jass.debug.globaldef`。集成分支同样包含完整 Rust VM 源码，可单独检出验证。

## 自定义 native（Rust 嵌入）

```rust
use jass_vm::{Engine, SourceFile, Value};
use std::rc::Rc;

let sources = [
    SourceFile::from_path("prelude/core.j")?,
    SourceFile::new(
        "custom.j",
        "native AddMul takes integer a, integer b, integer c returns integer\n\
         function main takes nothing returns nothing\n\
         call Print(I2S(AddMul(2, 3, 4)))\nendfunction",
    ),
];
let mut engine = Engine::load_with_natives(&sources, true, |_host, natives| {
    natives.register(
        "native AddMul takes integer a, integer b, integer c returns integer",
        Rc::new(|_vm, args| {
            let (Value::Integer(a), Value::Integer(b), Value::Integer(c)) =
                (&args[0], &args[1], &args[2])
            else { unreachable!() };
            Ok(Some(Value::Integer(a + b * c)))
        }),
    );
})?;
let stats = engine.run_entry(None, 0.0, 100_000)?;
```

完整 API、CLI、Lua 检查范围和测试说明见 [jass-vm/README.md](jass-vm/README.md)。

## 目录

```text
.
├─ jass-vm/                    # Rust Cargo workspace
│  ├─ crates/jass-vm/          # VM 宿主、CLI、Lua 语法检查器
│  ├─ crates/jass-vm-lua/      # Lua 5.3 C 模块 DLL 桥接
│  ├─ crates/ow3-jass/         # JASS 词法/语法/类型/字节码/VM（openwar3）
│  ├─ crates/ow3-math/         # Warcraft 确定性实数运算（openwar3）
│  ├─ prelude/core.j           # 内置最小 JASS prelude
│  ├─ examples/                # JASS 示例
│  ├─ specs/                   # 语言/数学规范与表
│  ├─ licenses/                # 上游许可证
│  └─ vendor/lua/              # 现成 Lua 5.3.5 运行时（仅用于 Lua 检查）
├─ README*.md
├─ LICENSE
└─ THIRD_PARTY_NOTICES.md
```

## 边界

这是 **JASS 语言虚拟机**，不是 vJASS 编译器或完整魔兽引擎：不包含单位/技能/地形/寻路等
游戏逻辑，游戏 native 默认为 stub；计时器是简化 `f64` 秒调度，随机数和 `StringHash`
是宿主近似实现；Lua 通过现成 5.3 运行时只做语法检查，不执行。DLL 仅面向 32 位 Windows
Lua 5.3，JASS `TriggerSleepAction` 在 SIM 回调中不会与 SIM 自身的调度器合并。详细边界见
[jass-vm/README.md](jass-vm/README.md)。

核心 JASS 解析/类型检查/字节码/VM 与数学运算基于 MIT/Apache-2.0 的
[openwar3](https://github.com/NCrashed/openwar3)，来源与修改记录见
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 `jass-vm/licenses/`。
