use std::process::ExitCode;

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use jass_vm::{Engine, SourceFile, check_lua_files, find_lua_runtime};

const HELP: &str = "\
jass-vm — Warcraft III JASS virtual machine

USAGE:
    jass-vm [OPTIONS] <script.j>
    jass-vm lua-check [--quiet] [--lua-exe <PATH>] <file-or-directory>...

SOURCE OPTIONS:
    By default the VM loads its built-in common.j plus host extras (Print,
    GetGameTime).

    --prelude <FILE>       Load FILE before the main script (repeatable).
                           When any --prelude is given, the built-in common.j
                           is not loaded; pass full Common.j/Blizzard.j/AI.
    --no-core              Do not load the built-in common.j + host extras
                           when no --prelude is given.
    --entry <NAME>         Function to call after global initialisation.
                           Defaults to main when it exists.
    --time <SECONDS>       Run timers / trigger sleeps for up to this many
                           virtual seconds after the entry thread (default 0).
    --max-events <N>       Maximum scheduled wake-ups to process (default 100000).

VALIDATION:
    --check                Parse and type-check only; do not execute.
                           With a single .lua file (and no --prelude), runs
                           the Lua runtime syntax checker instead.
    --parse-only           Syntax check only.
    --strict-natives       Fail if any declared native has no host implementation
                           (default: return a typed default and report a stub).

OUTPUT:
    --quiet                Suppress status and stub summary (program output and
                           errors are still printed).
    --help, -h             Show this help.
    --version, -V          Show version.

LUA CHECK:
    lua-check <path>...    Validate Lua 5.x syntax for files, or recursively
                           for every .lua file under directories. The checker
                           uses the existing Lua 5.3 runtime bundled at
                           jass-vm/vendor/lua/bin/lua53.exe (or --lua-exe /
                           JASS_VM_LUA). It compiles chunks but does not run
                           them and does not do type/name checking.
";

#[derive(Default)]
struct Options {
    files: Vec<String>,
    preludes: Vec<String>,
    entry: Option<String>,
    time: f64,
    max_events: usize,
    check: bool,
    parse_only: bool,
    strict_natives: bool,
    no_core: bool,
    lua_exe: Option<String>,
    quiet: bool,
    help: bool,
    version: bool,
}

fn parse_args() -> Result<Options, String> {
    let mut options = Options {
        max_events: 100_000,
        ..Options::default()
    };
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--prelude" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--prelude requires a file path".to_owned())?;
                options.preludes.push(value);
            }
            "--entry" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--entry requires a function name".to_owned())?;
                options.entry = Some(value);
            }
            "--time" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--time requires a number of seconds".to_owned())?;
                options.time = value
                    .parse::<f64>()
                    .map_err(|_| format!("invalid --time value: {value}"))?;
                if !options.time.is_finite() || options.time < 0.0 {
                    return Err("--time must be a finite non-negative number".to_owned());
                }
            }
            "--max-events" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--max-events requires a number".to_owned())?;
                options.max_events = value
                    .parse::<usize>()
                    .map_err(|_| format!("invalid --max-events value: {value}"))?;
            }
            "--check" => options.check = true,
            "--parse-only" => options.parse_only = true,
            "--strict-natives" => options.strict_natives = true,
            "--no-core" => options.no_core = true,
            "--lua-exe" => {
                let value = args
                    .next()
                    .ok_or_else(|| "--lua-exe requires a path".to_owned())?;
                options.lua_exe = Some(value);
            }
            "--quiet" => options.quiet = true,
            "--help" | "-h" => options.help = true,
            "--version" | "-V" => options.version = true,
            _ if arg.starts_with('-') => {
                return Err(format!("unknown option: {arg} (try --help)"));
            }
            _ => options.files.push(arg),
        }
    }
    if !options.help && !options.version {
        if options.files.is_empty() {
            return Err("missing <script.j> (try --help)".to_owned());
        }
        if options.files.len() > 1 {
            return Err(
                "only one main script is supported; use --prelude for extra files".to_owned(),
            );
        }
        if options.check && options.parse_only {
            return Err("--check and --parse-only cannot be used together".to_owned());
        }
    }
    Ok(options)
}

fn load_sources(options: &Options) -> Result<Vec<SourceFile>, String> {
    let mut sources = Vec::new();
    if options.preludes.is_empty() && !options.no_core && !options.help && !options.version {
        sources.push(SourceFile::new(
            "<common.j>",
            jass_vm::common::COMMON_PRELUDE,
        ));
        sources.push(SourceFile::new(
            "<host-extras>",
            jass_vm::common::HOST_EXTRAS,
        ));
    }
    for path in &options.preludes {
        let source = SourceFile::from_path(path)
            .map_err(|error| format!("cannot read prelude {path}: {error}"))?;
        sources.push(source);
    }
    for path in &options.files {
        let source = SourceFile::from_path(path)
            .map_err(|error| format!("cannot read script {path}: {error}"))?;
        sources.push(source);
    }
    Ok(sources)
}

fn validate_only(sources: &[SourceFile], parse_only: bool, quiet: bool) -> ExitCode {
    let mut scripts = Vec::with_capacity(sources.len());
    for source in sources {
        match ow3_jass::parse(&source.text) {
            Ok(script) => scripts.push(script),
            Err(error) => {
                eprintln!(
                    "{}:{}:{}: {}",
                    source.name, error.position.line, error.position.column, error.message
                );
                return ExitCode::from(1);
            }
        }
    }
    if parse_only {
        if !quiet {
            println!("parsed {} file(s) OK", sources.len());
        }
        return ExitCode::SUCCESS;
    }
    let refs: Vec<&ow3_jass::ast::Script> = scripts.iter().collect();
    match ow3_jass::check::check(&refs) {
        Ok(program) => {
            if !quiet {
                println!(
                    "checked {} file(s) OK: {} function(s), {} global(s)",
                    sources.len(),
                    program.functions.len(),
                    program.globals.len()
                );
            }
            ExitCode::SUCCESS
        }
        Err(diagnostics) => {
            for diagnostic in diagnostics {
                let file = sources
                    .get(diagnostic.script)
                    .map_or("<script>", |source| source.name.as_str());
                eprintln!(
                    "{}:{}:{}: {}",
                    file, diagnostic.position.line, diagnostic.position.column, diagnostic.message
                );
            }
            ExitCode::from(1)
        }
    }
}

fn main() -> ExitCode {
    let raw_args: Vec<String> = std::env::args().skip(1).collect();
    if raw_args.first().is_some_and(|arg| arg == "lua-check") {
        return lua_check_cli(&raw_args[1..]);
    }
    let options = match parse_args() {
        Ok(options) => options,
        Err(error) => {
            eprintln!("jass-vm: {error}");
            return ExitCode::from(2);
        }
    };
    if options.help {
        print!("{HELP}");
        return ExitCode::SUCCESS;
    }
    if options.version {
        println!("jass-vm {}", env!("CARGO_PKG_VERSION"));
        return ExitCode::SUCCESS;
    }
    if (options.check || options.parse_only)
        && options.preludes.is_empty()
        && options.files.len() == 1
        && options.files[0].to_ascii_lowercase().ends_with(".lua")
    {
        let mut args = options.files.clone();
        if let Some(lua_exe) = &options.lua_exe {
            args.push("--lua-exe".to_owned());
            args.push(lua_exe.clone());
        }
        if options.quiet {
            args.push("--quiet".to_owned());
        }
        return lua_check_cli(&args);
    }

    let sources = match load_sources(&options) {
        Ok(sources) => sources,
        Err(error) => {
            eprintln!("jass-vm: {error}");
            return ExitCode::from(2);
        }
    };
    if options.parse_only || options.check {
        return validate_only(&sources, options.parse_only, options.quiet);
    }

    let mut engine = match Engine::load(&sources, options.strict_natives) {
        Ok(engine) => engine,
        Err(error) => {
            eprintln!("{error}");
            return ExitCode::from(1);
        }
    };
    let main_exists = engine.vm().program().function("main").is_some();
    let entry_used = options
        .entry
        .clone()
        .or_else(|| main_exists.then(|| "main".to_owned()));
    let stats = match engine.run_entry(options.entry.as_deref(), options.time, options.max_events) {
        Ok(stats) => stats,
        Err(error) => {
            eprintln!("jass-vm: {error}");
            return ExitCode::from(1);
        }
    };

    for line in &stats.output {
        println!("{line}");
    }
    for error in &stats.runtime_errors {
        eprintln!("runtime error: {error}");
    }
    if !options.quiet {
        if let Some(entry) = &entry_used {
            println!(
                "OK: {entry} finished in {:.6}s simulated time ({} wake-ups, {} operations)",
                stats.time, stats.events, stats.operations
            );
        } else {
            println!("OK: loaded (no entry function called)");
        }
        if stats.pending_events {
            println!("note: pending timers/threads remain after the --time limit");
        }
        if stats.max_events_hit {
            println!("note: stopped after --max-events wake-ups");
        }
        if !stats.stub_calls.is_empty() {
            println!(
                "{} stubbed native(s) called (signatures declared by the script/prelude):",
                stats.stub_calls.len()
            );
            let mut stubs = stats.stub_calls.clone();
            stubs.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
            for (name, count) in stubs {
                println!("  {name} x{count}");
            }
        }
    }

    if !stats.runtime_errors.is_empty() || stats.max_events_hit {
        ExitCode::from(1)
    } else {
        ExitCode::SUCCESS
    }
}

fn lua_check_cli(args: &[String]) -> ExitCode {
    let mut quiet = false;
    let mut lua_exe = None;
    let mut paths = Vec::new();
    let mut iter = args.iter();
    while let Some(arg) = iter.next() {
        match arg.as_str() {
            "--quiet" => quiet = true,
            "--lua-exe" => {
                let Some(value) = iter.next() else {
                    eprintln!("jass-vm lua-check: --lua-exe requires a path");
                    return ExitCode::from(2);
                };
                lua_exe = Some(value.clone());
            }
            "--help" | "-h" => {
                println!(
                    "USAGE: jass-vm lua-check [--quiet] [--lua-exe <PATH>] <file-or-directory>..."
                );
                println!(
                    "Validate Lua 5.x syntax with the existing Lua runtime; directories are searched recursively for *.lua."
                );
                println!(
                    "Bundled runtime: jass-vm/vendor/lua/bin/lua53.exe; override with --lua-exe or JASS_VM_LUA."
                );
                return ExitCode::SUCCESS;
            }
            _ if arg.starts_with('-') => {
                eprintln!("jass-vm lua-check: unknown option {arg}");
                return ExitCode::from(2);
            }
            _ => paths.push(PathBuf::from(arg)),
        }
    }
    if paths.is_empty() {
        eprintln!("jass-vm lua-check: missing file or directory (try --help)");
        return ExitCode::from(2);
    }

    let mut files = BTreeSet::new();
    let mut io_errors = 0usize;
    for path in &paths {
        if let Err(error) = collect_lua_files(path, &mut files) {
            eprintln!("jass-vm lua-check: {error}");
            io_errors += 1;
        }
    }
    if files.is_empty() && io_errors == 0 {
        if !quiet {
            println!("checked 0 Lua file(s) OK");
        }
        return ExitCode::SUCCESS;
    }
    let Some(lua_exe) = find_lua_runtime(lua_exe.as_deref().map(Path::new)) else {
        eprintln!(
            "jass-vm lua-check: Lua 5.3 runtime not found (expected jass-vm/vendor/lua/bin/lua53.exe); pass --lua-exe <PATH> or set JASS_VM_LUA"
        );
        return ExitCode::from(2);
    };
    let file_list: Vec<PathBuf> = files.iter().cloned().collect();
    let result = match check_lua_files(&lua_exe, &file_list) {
        Ok(result) => result,
        Err(error) => {
            eprintln!("jass-vm lua-check: {error}");
            return ExitCode::from(2);
        }
    };
    if !result.diagnostics.is_empty() {
        eprint!("{}", result.diagnostics);
        if !result.diagnostics.ends_with('\n') {
            eprintln!();
        }
    }
    if !quiet {
        if result.failed == 0 && io_errors == 0 {
            println!(
                "checked {} Lua file(s) OK (Lua 5.3 runtime)",
                result.checked
            );
        } else {
            println!(
                "checked {} Lua file(s): {} error(s), {} I/O error(s) (Lua 5.3 runtime)",
                result.checked, result.failed, io_errors
            );
        }
    }
    if result.failed > 0 || io_errors > 0 {
        ExitCode::from(1)
    } else {
        ExitCode::SUCCESS
    }
}

fn collect_lua_files(path: &Path, out: &mut BTreeSet<PathBuf>) -> Result<(), String> {
    let metadata = std::fs::metadata(path)
        .map_err(|error| format!("cannot access {}: {error}", path.display()))?;
    if metadata.is_file() {
        out.insert(path.to_path_buf());
        return Ok(());
    }
    if !metadata.is_dir() {
        return Err(format!("not a file or directory: {}", path.display()));
    }
    let mut entries: Vec<_> = std::fs::read_dir(path)
        .map_err(|error| format!("cannot read directory {}: {error}", path.display()))?
        .collect::<Result<_, _>>()
        .map_err(|error| format!("cannot read directory {}: {error}", path.display()))?;
    entries.sort_by_key(|entry| entry.file_name());
    for entry in entries {
        let child = entry.path();
        let name = entry.file_name();
        let name = name.to_string_lossy();
        if name == ".git" || name == "target" || name == "node_modules" {
            continue;
        }
        let metadata = entry
            .metadata()
            .map_err(|error| format!("cannot access {}: {error}", child.display()))?;
        if metadata.is_dir() {
            collect_lua_files(&child, out)?;
        } else if child
            .extension()
            .is_some_and(|extension| extension.eq_ignore_ascii_case("lua"))
        {
            out.insert(child);
        }
    }
    Ok(())
}
