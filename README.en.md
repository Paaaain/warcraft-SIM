# Warcraft SIM · Offline Warcraft III Lua Simulator

[简体中文](README.md) | **English** | [繁體中文](README.zh-TW.md)

Load a Warcraft III map/framework's Lua sources on Windows without starting Warcraft III,
advance virtual time, find errors and handle leaks, and validate object data and JASS
initialization. The project is also a general **AI Skill**: copy it to any Warcraft map
repository's `.github\skills\warcraft-sim\` and let an AI use SIM in a consistent way.

## Highlights

- **Syntax and runtime errors**: real Lua 5.3.5 execution; catches syntax/load/callback errors,
  nil access, bad argument types and infinite loops.
- **Virtual time**: timers, triggers, events and scheduled callbacks advance on a virtual clock,
  with `--warmup` and `--sample`.
- **Handles and leaks**: tracks creation/destruction/references for location, group, timer,
  trigger, frame and other handles, reporting leak sites and use-after-destroy.
- **JASS virtual machine**: Rust VM (`bin/jass_vm.dll`) executes `war3map.j` globals and the
  `config` → `main` chain. `common.j` declarations, constants, 75 pure functions, 475 stateful
  natives and 44 stubs live in the VM.
- **JASS natives**: all 3490/3490 annotated `jass.common` / `code` / `japi` / `ai` natives have
  local implementations; most are state models or simplified formulas, not engine-equivalent.
- **Object data**: `jass.slk` reads `data/lni/Custom/*.ini`; `--map` overlays map `table/*.ini`.
- **Host libraries**: `jass.log/console/runtime/debug/hook/bignum/message/selector/storm` etc.;
  `jass.japi` supports common platform extensions.
- **Combat helper**: simplified damage/armor/attack-type/speed/range model and `sim.combat`.
- **AI Skill**: one-off `sim` assertion scripts, reports, boundaries and installer.

## JASS virtual machine

- Rust source lives in [jass-vm/](jass-vm/); `bin/jass_vm.dll` is a 32-bit Windows Lua 5.3 C module
  (entry point `luaopen_jass_vm`) handling JASS lexing, parsing, type checking, bytecode execution
  and globals.
- `common.j` types, 1162 native declarations and 426 constants are built into the VM. The 75 pure
  functions (`Convert*`, string/number/math conversions, ...) run in `jass-vm/src/common.rs`.
  SIM no longer duplicates them: it obtains the list via `vm:pure_natives()` and forwards Lua
  calls through `vm:call_name` to the same VM natives.
- 475 stateful common natives have moved into the VM bridge; SIM keeps world state, events and
  scheduling, with transparent Lua proxies sharing VM state. Remaining stateful natives are
  still implemented by Lua SIM and called through the VM native hook; `jass.code`, `jass.japi`
  and `jass.ai` functions are bound through the same hook.
- `jass.globals` loads and executes `war3map.j` in the VM; JASS conditions/actions become Lua
  callbacks driven by the SIM scheduler.
- Rebuild: in `jass-vm`, run
  `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc` and copy
  `target/i686-pc-windows-msvc/release/jass_vm_lua.dll` to `bin/jass_vm.dll`.
  API, tests and design: [jass-vm/README.md](jass-vm/README.md).

## Quick start

Windows with PowerShell / cmd is required. `bin\lua53.exe`, `bin\lua53.dll` and
`bin\jass_vm.dll` ship with the repository. Run `setup.cmd` if the Lua runtime is incomplete.

```powershell
# Show CLI help
.\run.cmd --help

# Offline check: Lua syntax + JASS syntax/types/names (no execution)
.\run.cmd "D:\MyMap\scripts\main.lua" --check

# Load smoke test (0 seconds, list stubs, skip baseline-handle leak check)
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --time 0 --stubs 20 --no-leak --verbose

# Run 10 virtual seconds with map object data and a JSON report
.\run.cmd "D:\MyMap\scripts\main.lua" --path "D:\MyMap\scripts" --map "D:\MyMap\package" --time 10 --sample 1 --json "D:\MyMap\build\sim-tmp\run.json"
```

`run.cmd` resolves the runtime and data directories from its own location, so it works from any
current directory. Absolute map paths are recommended. Exit codes: `0` normal, `1` errors or
strict leak failures, `2` argument/environment error.

### Common options

| Option | Purpose |
| --- | --- |
| `--check` | Static check without execution: recursive Lua syntax + literal require targets + JASS check of `war3map.j` |
| `--time N` | Advance N virtual seconds after loading |
| `--warmup N` | Advance N seconds before establishing the leak baseline |
| `--sample N` | Sample handle counts every N seconds |
| `--no-leak` / `--strict` / `--no-strict` | Control leak checking and exit code |
| `--stubs [N]` | List unimplemented natives |
| `--verbose` | Show print output, logs and game messages |
| `--json FILE` / `--md FILE` | Export JSON / Markdown report |
| `--path DIR` | Add a Lua module search directory (repeatable) |
| `--map DIR` | Map project / `table` directory: LNI object data and auto-detected `war3map.j` |
| `--data DIR` | Data directory for `jass.storm`, generated files and `excel_data.lua` |
| `--war3map-j FILE` | Explicit JASS initialization script |
| `--compat [5.1]` | Lua 5.1 compatibility interfaces for older maps |

See [SKILL.md](SKILL.md) and `run.cmd --help` for the full command reference.

## Using as an AI Skill

Place the **whole project directory** at `.github\skills\warcraft-sim\` in the map repository, or
use the bundled installer:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\tools\install_skill.ps1" -TargetProject "D:\MyMap" -Force
```

The installed [SKILL.md](SKILL.md) gives an AI the trigger conditions, minimal workflow, command
quick reference and safety boundaries. The installer only copies the runner, source, data, skill
materials and licenses; it does not modify map scripts or commit/push anything.

- [SKILL.md](SKILL.md): Agent Skill entry point
- [references/recipes.md](references/recipes.md): common commands and one-off check-script templates
- [references/boundaries.md](references/boundaries.md): capability/non-capability matrix
- [references/jass-ydwe-compat.md](references/jass-ydwe-compat.md): `jass.*` behavior comparison with YDWE master
- [ffi/README.md](ffi/README.md): Lua 5.3/5.4 x86 XLSX/bignum/jass_check FFI DLL packages

## Repository layout

```text
.
├─ SKILL.md                    # AI Skill entry point and usage rules
├─ references/                 # Boundaries, recipes, YDWE behavior comparison
├─ tools/install_skill.ps1     # Install into a map repository
├─ run.cmd / run.lua           # Runner
├─ setup.cmd / setup.ps1       # Lua runtime repair/download
├─ bin/                        # Lua 5.3.5, jass_vm.dll, xlsx_reader.dll, lni.dll
├─ src/                        # SIM Lua source and VM/native adapters
├─ data/                       # api_db, meta and base LNI object data
├─ jass-vm/                    # Rust JASS VM, FFI DLL sources, tests and licenses
├─ ffi/                        # Standalone Lua 5.3/5.4 x86 FFI packages
├─ LICENSE / THIRD_PARTY_NOTICES.md
└─ README*.md                  # Multilingual documentation
```

Local development-only directories (`tests/`, `examples/`, `docs/`, `third_party/`, `logs/` and
`test.cmd`) are git-ignored and not shipped with the repository.

## Object data

- Base data: `data/lni/Custom/*.ini` (default) or `data/lni/Melee/*.ini` (`--lni-data` switches).
- Precedence (low → high): base LNI → `--slk DIR` extra INI → map `table/*.ini` via `--map DIR`.
- `--map` accepts a project root, a `table` directory or the project's `map/` subdirectory; new
  objects can inherit via `_parent`.
- `data/meta/` + `data/api_db.lua` hold native signatures and platform annotations.

## Boundaries

**This is an offline state simulator, not the Warcraft III engine.**

- No rendering, models/textures, audio, pathfinding, collision, real UI layout or input loop.
- Does not read MPQ/W3X/W3M archives, build/package maps or inject into the game process.
- Many natives are state models or simplified formulas; `ffi` and `lpeglabel` are subsets;
  `yasio` has no real sockets.
- JASS syntax/types/execution are handled by the Rust VM, but JASS natives are still provided by
  SIM; it is not a vJASS/Zinc compiler, and JASS-callback `TriggerSleepAction` is not fully
  merged with the SIM scheduler.
- `libxl.excel` supports `excel_data.lua` snapshots and parses `.xlsx/.xlsm` through the Rust
  `bin/xlsx_reader.dll` (tables/ListObjects, styles, cached formulas, comments, charts, ...);
  encrypted xlsx and legacy `.xls/.xlsb` are unsupported. `excel:read_bytes(data)` /
  `excel:read_json_bytes(data)` parse xlsx bytes already in memory without a filesystem path.
- Reports are **offline regression evidence only**; they do not replace real game validation.

See [references/boundaries.md](references/boundaries.md) for details and
[jass-vm/README.md](jass-vm/README.md) / [jass-vm/GAPS.md](jass-vm/GAPS.md) for more.

## License

MIT. Third-party licenses and sources (Lua 5.3.5, LNI, openwar3, ...) are listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [jass-vm/licenses/](jass-vm/licenses/).
