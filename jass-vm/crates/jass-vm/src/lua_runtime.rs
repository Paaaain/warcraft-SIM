//! Lua syntax checking through the existing Lua 5.3 runtime.
//!
//! The JASS VM is written in Rust, but Lua syntax is checked by the actual Lua
//! 5.3 runtime shipped with this project (`jass-vm/vendor/lua/bin/lua53.exe`),
//! not by a re-implemented Lua parser. Rust gathers files, passes their paths
//! to one Lua process, and lets Lua's own `loadfile` compile each chunk.

use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

const CHECK_SCRIPT: &str = r#"
local bad, count = 0, 0
for path in io.lines() do
    count = count + 1
    local chunk, err = loadfile(path)
    if not chunk then
        io.stderr:write(tostring(err), "\n")
        bad = bad + 1
    end
end
io.stdout:write(count, " ", bad, "\n")
os.exit(bad == 0 and 0 or 1)
"#;

#[derive(Clone, Debug, Default)]
pub struct LuaCheckResult {
    /// Number of files Lua attempted to compile.
    pub checked: usize,
    /// Number of files Lua rejected.
    pub failed: usize,
    /// Lua's diagnostics (`file:line: message`), unmodified.
    pub diagnostics: String,
}

/// Locate the bundled existing Lua runtime, or an explicit/environment override.
///
/// Search order:
///   1. explicit `--lua-exe`;
///   2. `JASS_VM_LUA` environment variable;
///   3. `jass-vm/vendor/lua/bin/lua53.exe` relative to this crate or executable.
pub fn find_lua_runtime(explicit: Option<&Path>) -> Option<PathBuf> {
    if let Some(path) = explicit {
        return path.is_file().then(|| path.to_path_buf());
    }
    if let Some(path) = std::env::var_os("JASS_VM_LUA") {
        let path = PathBuf::from(path);
        if path.is_file() {
            return Some(path);
        }
    }
    let compiled = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../vendor/lua/bin/lua53.exe");
    if compiled.is_file() {
        return Some(compiled);
    }
    let relative = [
        "vendor/lua/bin/lua53.exe",
        "jass-vm/vendor/lua/bin/lua53.exe",
        "bin/lua53.exe",
        "lua53.exe",
        "vendor/lua/bin/lua.exe",
    ];
    let mut roots = Vec::new();
    if let Ok(exe) = std::env::current_exe() {
        roots.extend(exe.ancestors().map(Path::to_path_buf));
    }
    if let Ok(cwd) = std::env::current_dir() {
        roots.push(cwd.clone());
        roots.extend(cwd.ancestors().map(Path::to_path_buf));
    }
    for root in roots {
        for rel in relative {
            let candidate = root.join(rel);
            if candidate.is_file() {
                return Some(candidate);
            }
        }
    }
    None
}

/// Compile every given Lua file with the existing Lua runtime's `loadfile`.
///
/// File paths are sent over stdin (one per line) so long lists do not hit the
/// Windows command-line limit. Lua's stdout summary and stderr diagnostics are
/// interpreted here; a non-zero Lua exit due to syntax errors is a normal
/// result, while being unable to start Lua is an `Err`.
pub fn check_lua_files(lua_exe: &Path, files: &[PathBuf]) -> Result<LuaCheckResult, String> {
    if files.is_empty() {
        return Ok(LuaCheckResult::default());
    }
    let mut child = Command::new(lua_exe)
        .arg("-e")
        .arg(CHECK_SCRIPT)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|error| format!("cannot start Lua runtime {}: {error}", lua_exe.display()))?;
    {
        let mut stdin = child
            .stdin
            .take()
            .ok_or_else(|| "Lua runtime stdin was not available".to_owned())?;
        for file in files {
            let line = format!("{}\n", file.to_string_lossy().replace('\n', "\u{fffd}"));
            stdin
                .write_all(line.as_bytes())
                .map_err(|error| format!("cannot send paths to Lua runtime: {error}"))?;
        }
    }
    let output = child
        .wait_with_output()
        .map_err(|error| format!("cannot wait for Lua runtime: {error}"))?;
    let stdout = String::from_utf8_lossy(&output.stdout);
    let diagnostics = String::from_utf8_lossy(&output.stderr).into_owned();
    let mut parts = stdout.split_whitespace();
    let checked = parts
        .next()
        .and_then(|value| value.parse::<usize>().ok())
        .unwrap_or(files.len());
    let failed = parts
        .next()
        .and_then(|value| value.parse::<usize>().ok())
        .unwrap_or_else(|| if output.status.success() { 0 } else { 1 });
    if !output.status.success() && failed == 0 {
        return Err(format!(
            "Lua 5.3 runtime exited with {}: {}",
            output.status,
            diagnostics.trim()
        ));
    }
    Ok(LuaCheckResult {
        checked,
        failed,
        diagnostics,
    })
}
