# jass-vm — Source-Level JASS Virtual Machine in Rust

[简体中文](README.md) | **English** | [繁體中文](README.zh-TW.md)

This branch (`feat/jass-vm-rust`) keeps only **Rust**-related tooling and data: a source-level
JASS virtual machine, built-in host, CLI, minimal prelude, upstream specs/licenses, examples
and tests. The former Lua SIM runtime is not part of this branch.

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
```

Or run `jass-vm\target\release\jass-vm.exe` after `cargo build --release`.

See [jass-vm/README.md](jass-vm/README.md) for the full API, CLI, Lua checker coverage and tests.

## Boundaries

This is a **JASS language VM**, not a vJASS compiler or a complete Warcraft engine: unit, ability,
terrain and pathfinding logic are not included and game natives are stubs by default; timer
ordering uses simplified `f64` seconds, and randomness/`StringHash` are host approximations.
Lua is syntax-checked by the existing 5.3 runtime only, never executed. See
[jass-vm/README.md](jass-vm/README.md) for details.

The core JASS parser/checker/bytecode/VM and deterministic math come from the MIT/Apache-2.0
[openwar3](https://github.com/NCrashed/openwar3) project; attribution and modifications are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and `jass-vm/licenses/`.
