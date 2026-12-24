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
- **JASS initialization**: `jass.globals` reads `war3map.j` and interprets a common `config`→`main` init subset.
- **Host libraries**: `jass.log/console/runtime/debug/hook/bignum/message/selector/storm` and compatibility extensions in `jass.japi`.
- **Combat helpers**: simplified damage/armor/attack-speed/range simulation and the `sim.combat` API.
- **AI Skill**: disposable `sim` assertion scripts, reports, explicit boundaries and an installer.

## Quick start

Requires Windows with PowerShell or cmd. `bin\lua53.exe` and `bin\lua53.dll` are included; run
`setup.cmd` if the runtime is missing or broken.

```powershell
# Show CLI help
.\run.cmd --help

# Syntax check only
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
| `--check` | Syntax check only; do not execute |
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

## Rust JASS VM

This branch adds the standalone Rust subproject [jass-vm/](jass-vm/README.md): JASS lexer/parser,
type checker, bytecode compiler and virtual execution. It covers classic JASS 1.27b semantics and
also supports the 1.29 integer `%` operator. The host includes a minimal prelude,
conversion/string/math/random natives, timers, triggers, `TriggerSleepAction` and `ExecuteFunc`;
full game natives still come from the embedder.

```powershell
cd jass-vm
cargo test --offline --workspace
cargo run --release -- examples/hello.j --time 1
cargo run --release -- --prelude <Common.j> --prelude <Blizzard.j> --check <war3map.j>
```

The core parser/checker/bytecode/VM and deterministic real arithmetic are based on openwar3's
`ow3-jass` and `ow3-math` (MIT/Apache-2.0; see `jass-vm/licenses/` and `THIRD_PARTY_NOTICES.md`).
It is a source-level JASS VM, not a vJASS compiler or a complete Warcraft engine; boundaries are in
[jass-vm/README.md](jass-vm/README.md).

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
├─ bin/                        # Lua 5.3.5 and LNI parser library
├─ src/                        # SIM source
├─ data/                       # api_db, meta and base LNI object data
├─ jass-vm/                    # Rust JASS VM (standalone Cargo workspace)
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
- No real sockets, HTTP or debugger protocol; `libxl.excel` needs an exported `excel_data.lua` and does not parse binary xlsx.
- `jass.globals` interprets a common JASS initialization subset, not a complete JASS VM.
- A passing SIM run is offline regression evidence only; **it cannot replace real in-game testing** or prove production safety.

See [references/boundaries.md](references/boundaries.md) for details.

## License

- Project code: MIT, see [LICENSE](LICENSE).
- Bundled Lua 5.3.5 and other third-party notices: see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- Warcraft III and platform names belong to their respective owners.

---

**Languages:** [简体中文](README.md) | English | [繁體中文](README.zh-TW.md)
