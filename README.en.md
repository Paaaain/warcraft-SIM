# jass-vm — Source-Level JASS Virtual Machine in Rust

[简体中文](README.md) | **English** | [繁體中文](README.zh-TW.md)

This branch (`feat/jass-vm-rust`) keeps only **Rust**-related tooling and data: a source-level
JASS virtual machine, built-in host, CLI, minimal prelude, upstream specs/licenses, examples
and tests. The former Lua SIM runtime is not part of this branch. The Rust VM also builds as
`jass_vm.dll`, a Lua 5.3 C module for the main-branch SIM; the SIM-side integration lives on
the companion branch `feat/jass-vm-dll`.

## Features

- **Complete classic JASS language** (Warcraft III 1.27b semantics): lexer/parser, type checker,
  bytecode compiler and execution; also supports the 1.29 integer `%` operator.
- Variables, constants, arrays, recursion, code values, all expressions, short-circuiting,
  `if`/`loop`/`return`/`debug`.
- 32-bit wrapping integers, deterministic soft-float reals, 300,000 operations per thread,
  thread sleep/resume and error isolation.
- Built-in host: conversions, strings, math, random, output, timers, triggers/conditions/actions,
  `TriggerSleepAction`, `ExecuteFunc`, players and `GetHandleId`.
- Missing game natives can be typed stubs (default) or required via `--strict-natives`.
- **Lua syntax check** via the bundled existing Lua 5.3 runtime (no execution), recursive over map `.lua` files.
- **Custom native registration** with `Engine::load_with_natives`: add or override host natives.
- **Lua 5.3 C-module DLL**: the `jass-vm-lua` crate exports `luaopen_jass_vm` and runs JASS
  from the 32-bit Windows Lua 5.3 runtime, with a native hook plus global/array access and stats.

## Quick start

Rust 1.85+ (tested with 1.100); zero third-party crates and offline builds work.

```powershell
cd jass-vm
cargo test --offline --workspace
cargo run --release -- examples/hello.j --time 1
cargo run --release -- examples/triggers.j --time 1

# JASS type check / Lua syntax check
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>
cargo run --release -- lua-check <map-scripts-dir>
cargo run --release -- --check <single-file.lua>

# Build the 32-bit DLL loaded by the main-branch Lua SIM
rustup target add i686-pc-windows-msvc
cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc
# -> target/i686-pc-windows-msvc/release/jass_vm_lua.dll
# Copy/rename to bin/jass_vm.dll when deploying to the main-branch SIM
```

Or run `jass-vm\target\release\jass-vm.exe` after `cargo build --release`.

See [jass-vm/README.md](jass-vm/README.md) for the full API, CLI, Lua checker coverage and tests.

## Lua SIM integration

Branch `feat/jass-vm-dll` is based on `main`, reuses this branch's Rust `jass-vm`, and adds:

- `bin/jass_vm.dll`, built from `jass-vm-lua` for 32-bit Windows Lua 5.3;
- `src/sim/jass_prelude.lua`, which generates JASS type/native/constant declarations from
  `data/api_db.lua`;
- a rewritten `src/sim/modules/globals.lua` with no Lua JASS interpreter: the DLL parses,
  checks and runs `war3map.j`; a native hook forwards calls to SIM's `jass.common/code/japi/ai`,
  and JASS code values become Lua callbacks for SIM's trigger scheduler.

All 292 local main-branch SIM checks pass, including the 8 `jass.globals` tests and
`jass.debug.globaldef`. The integration branch carries the complete Rust VM source as well.

## Boundaries

This is a **JASS language VM**, not a vJASS compiler or a complete Warcraft engine: unit, ability,
terrain and pathfinding logic are not included and game natives are stubs by default; timer
ordering uses simplified `f64` seconds, and randomness/`StringHash` are host approximations.
Lua is syntax-checked by the existing 5.3 runtime only, never executed. The DLL targets 32-bit
Windows Lua 5.3 only; JASS `TriggerSleepAction` is not merged with the SIM scheduler inside
callbacks. See [jass-vm/README.md](jass-vm/README.md) for details.

The core JASS parser/checker/bytecode/VM and deterministic math come from the MIT/Apache-2.0
[openwar3](https://github.com/NCrashed/openwar3) project; attribution and modifications are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `jass-vm/licenses/`.
