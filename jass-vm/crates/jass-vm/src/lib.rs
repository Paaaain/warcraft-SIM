//! A complete, source-level JASS virtual machine and embeddable host.
//!
//! Layer overview:
//!   * `ow3-jass` (vendored from openwar3, MIT OR Apache-2.0) provides the
//!     lexer, parser, type checker, bytecode compiler and execution engine;
//!   * `ow3-math` provides Warcraft III's deterministic real arithmetic;
//!   * this crate adds a practical host: native library, output capture,
//!     timers, triggers, cooperative threads and a command-line runner.
//!
//! The language implementation targets classic JASS as executed by Warcraft
//! III 1.27b: integers are 32-bit, reals use the engine's soft-float rules,
//! operator precedence and error/operation limits follow `ow3-jass`'s
//! specification. Gameplay natives are host-provided and are not simulated
//! by the language VM unless the host registers them.

pub mod common;
pub mod handles;
pub mod host;
pub mod lua_runtime;
pub mod rng;

use std::fmt;

use ow3_jass::ast::Script;
use ow3_jass::check;
use ow3_jass::parse;
pub use ow3_jass::semantics::Value;
pub use ow3_jass::vm::{NativeFn, Natives, RuntimeError, Vm};

pub use handles::{FIRST_HANDLE_ID, HandleAllocator, HandleStats};
pub use host::Host;
pub use lua_runtime::{LuaCheckResult, check_lua_files, find_lua_runtime};
pub use rng::Rng;

/// One JASS source file with a display name used in diagnostics.
#[derive(Clone, Debug)]
pub struct SourceFile {
    pub name: String,
    pub text: String,
}

impl SourceFile {
    pub fn new(name: impl Into<String>, text: impl Into<String>) -> Self {
        Self {
            name: name.into(),
            text: text.into(),
        }
    }

    pub fn from_path(path: impl AsRef<std::path::Path>) -> std::io::Result<Self> {
        let path = path.as_ref();
        let text = std::fs::read_to_string(path)?;
        Ok(Self::new(path.display().to_string(), text))
    }
}

/// One source-located JASS validation error (syntax or type/name check).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CheckDiagnostic {
    pub file: String,
    pub line: u32,
    pub column: u32,
    pub message: String,
}

impl fmt::Display for CheckDiagnostic {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "{}:{}:{}: {}",
            self.file, self.line, self.column, self.message
        )
    }
}

/// Successful check-only statistics. Nothing is executed by a check.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct CheckReport {
    pub files: usize,
    pub functions: usize,
    pub globals: usize,
}

/// Parse and type-check JASS sources without compiling or executing them.
///
/// Unlike `Engine::load`, this does not synthesise unknown functions and does
/// not need native implementations: undeclared functions/natives, wrong
/// argument counts/types, duplicate names and invalid returns are reported.
pub fn validate_sources(sources: &[SourceFile]) -> Result<CheckReport, Vec<CheckDiagnostic>> {
    let mut scripts = Vec::with_capacity(sources.len());
    for source in sources {
        match ow3_jass::parse(&source.text) {
            Ok(script) => scripts.push(script),
            Err(error) => {
                return Err(vec![CheckDiagnostic {
                    file: source.name.clone(),
                    line: error.position.line,
                    column: error.position.column,
                    message: error.message,
                }]);
            }
        }
    }
    let refs: Vec<&ow3_jass::ast::Script> = scripts.iter().collect();
    match check::check(&refs) {
        Ok(program) => Ok(CheckReport {
            files: sources.len(),
            functions: program.functions.len(),
            globals: program.globals.len(),
        }),
        Err(diagnostics) => Err(diagnostics
            .into_iter()
            .map(|diagnostic| CheckDiagnostic {
                file: sources
                    .get(diagnostic.script)
                    .map(|source| source.name.clone())
                    .unwrap_or_else(|| "<script>".to_owned()),
                line: diagnostic.position.line,
                column: diagnostic.position.column,
                message: diagnostic.message,
            })
            .collect()),
    }
}

/// Validate a map script against the VM-built common.j plus non-common API
/// declarations supplied by the caller. No native implementation or Lua hook
/// is needed and nothing is executed.
pub fn check_with_common(
    extension_prelude: &str,
    script: &str,
) -> Result<CheckReport, Vec<CheckDiagnostic>> {
    let mut sources = vec![SourceFile::new("common.j", common::COMMON_PRELUDE)];
    if !extension_prelude.trim().is_empty() {
        sources.push(SourceFile::new("extensions.j", extension_prelude));
    }
    sources.push(SourceFile::new("war3map.j", script));
    validate_sources(&sources)
}

/// Result of a run, including captured output and errors from detached
/// threads (timer/trigger callbacks).
#[derive(Clone, Debug, Default)]
pub struct RunStats {
    pub time: f64,
    pub operations: u64,
    pub events: usize,
    pub runtime_errors: Vec<String>,
    pub stub_calls: Vec<(String, u64)>,
    pub output: Vec<String>,
    /// True if another timer/thread wake-up remains after the run deadline.
    pub pending_events: bool,
    /// True if `max_events` stopped the scheduler.
    pub max_events_hit: bool,
}

/// Details of a load failure, with file names where available.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum LoadError {
    Parse {
        file: String,
        line: u32,
        column: u32,
        message: String,
    },
    Check {
        entries: Vec<String>,
    },
    Load(String),
}

impl fmt::Display for LoadError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            LoadError::Parse {
                file,
                line,
                column,
                message,
            } => write!(f, "{file}:{line}:{column}: {message}"),
            LoadError::Check { entries } => {
                for (i, entry) in entries.iter().enumerate() {
                    if i > 0 {
                        writeln!(f)?;
                    }
                    write!(f, "{entry}")?;
                }
                Ok(())
            }
            LoadError::Load(message) => write!(f, "{message}"),
        }
    }
}

impl std::error::Error for LoadError {}

/// A loaded JASS program together with its host.
pub struct Engine {
    vm: Vm,
    host: Host,
}

impl fmt::Debug for Engine {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Engine").finish_non_exhaustive()
    }
}

impl Engine {
    /// Parse, type-check, compile and initialise a set of scripts.
    ///
    /// Scripts are checked in order, so pass preludes (`common.j`,
    /// `Blizzard.j`) before the map script. Global initialisers run during
    /// this call, matching the game.
    ///
    /// With `strict_natives = false`, declared natives without an
    /// implementation are filled with typed default stubs; the VM records
    /// their calls and reports them in [`RunStats::stub_calls`].
    pub fn load(sources: &[SourceFile], strict_natives: bool) -> Result<Engine, LoadError> {
        Engine::load_with_natives(sources, strict_natives, |_, _| {})
    }

    /// Load scripts with the VM-built common.j prelude automatically prepended.
    ///
    /// Pass only non-common extension declarations (Blizzard.j, JAPI, AI) and
    /// the map script. Like `load`, this uses the host's pure common.j
    /// implementations; no SIM or Lua hook is required.
    pub fn load_with_common(
        sources: &[SourceFile],
        strict_natives: bool,
    ) -> Result<Engine, LoadError> {
        let mut all = Vec::with_capacity(sources.len() + 1);
        all.push(SourceFile::new("<common.j>", common::COMMON_PRELUDE));
        all.extend_from_slice(sources);
        Engine::load(&all, strict_natives)
    }

    /// Load scripts with custom native registrations.
    ///
    /// The callback runs after the default host natives have been installed
    /// and before the VM binds native declarations, so it can add new
    /// natives or replace existing implementations:
    ///
    /// ```no_run
    /// use std::rc::Rc;
    /// use jass_vm::{Engine, SourceFile, Value};
    ///
    /// let sources = [
    ///     SourceFile::new(
    ///         "test.j",
    ///         "native MyAdd takes integer a, integer b returns integer\\nfunction main takes nothing returns nothing\\n call Print(I2S(MyAdd(2, 3)))\\nendfunction",
    ///     ),
    /// ];
    /// let mut engine = Engine::load_with_natives(&sources, true, |_host, natives| {
    ///     natives.register(
    ///         "native MyAdd takes integer a, integer b returns integer",
    ///         Rc::new(|_vm, args| {
    ///             let (Value::Integer(a), Value::Integer(b)) = (&args[0], &args[1]) else {
    ///                 unreachable!()
    ///             };
    ///             Ok(Some(Value::Integer(a + b)))
    ///         }),
    ///     );
    /// });
    /// # let _ = &mut engine;
    /// ```
    pub fn load_with_natives<F>(
        sources: &[SourceFile],
        strict_natives: bool,
        configure: F,
    ) -> Result<Engine, LoadError>
    where
        F: FnOnce(&Host, &mut Natives),
    {
        let mut scripts: Vec<Script> = Vec::with_capacity(sources.len());
        for source in sources {
            match parse(&source.text) {
                Ok(script) => scripts.push(script),
                Err(error) => {
                    return Err(LoadError::Parse {
                        file: source.name.clone(),
                        line: error.position.line,
                        column: error.position.column,
                        message: error.message,
                    });
                }
            }
        }
        let refs: Vec<&Script> = scripts.iter().collect();
        let program = match check::check(&refs) {
            Ok(program) => program,
            Err(diagnostics) => {
                let entries = diagnostics
                    .into_iter()
                    .map(|diagnostic| {
                        let file = sources
                            .get(diagnostic.script)
                            .map_or("<script>", |source| source.name.as_str());
                        format!(
                            "{file}:{}:{}: {}",
                            diagnostic.position.line,
                            diagnostic.position.column,
                            diagnostic.message
                        )
                    })
                    .collect();
                return Err(LoadError::Check { entries });
            }
        };
        let host = Host::new();
        let mut natives = host.build_natives(strict_natives);
        configure(&host, &mut natives);
        let vm = Vm::load(&program, &refs, &natives).map_err(|error| LoadError::Load(error.0))?;
        Ok(Engine { vm, host })
    }

    pub fn host(&self) -> &Host {
        &self.host
    }

    pub fn vm(&self) -> &Vm {
        &self.vm
    }

    pub fn global(&self, name: &str) -> Option<&Value> {
        self.vm.global(name)
    }

    pub fn output(&self) -> Vec<String> {
        self.host.outputs()
    }

    /// Run a JASS function by name in a fresh thread and return its raw
    /// result. A `TriggerSleepAction` ends the call (the VM does not drive
    /// its scheduler from this method).
    pub fn call_name(&mut self, name: &str, args: Vec<Value>) -> Result<Option<Value>, String> {
        self.vm
            .call_by_name(name, args)
            .map_err(|error| error.to_string())
    }

    /// Run a JASS function by its checked program index in a fresh thread.
    pub fn call_index(&mut self, index: usize, args: Vec<Value>) -> Result<Option<Value>, String> {
        match self
            .vm
            .start_thread(index, args)
            .map_err(|error| error.to_string())?
        {
            (ow3_jass::vm::Outcome::Finished(value), _) => Ok(value),
            (ow3_jass::vm::Outcome::Sleep(_), _) => Ok(None),
        }
    }

    /// Set a scalar global from a Rust host value.
    pub fn set_global(&mut self, name: &str, value: Value) -> Result<(), String> {
        self.vm.set_global(name, value)
    }

    pub fn get_array(&self, name: &str, index: i32) -> Result<Value, String> {
        self.vm.get_global_array(name, index)
    }

    pub fn set_array(&mut self, name: &str, index: i32, value: Value) -> Result<(), String> {
        self.vm.set_global_array(name, index, value)
    }

    pub fn array_size(&self) -> usize {
        self.vm.array_size()
    }

    /// Run the selected entry function (`main` by default when it exists),
    /// then process timer/trigger/sleep wake-ups up to `max_time` seconds
    /// from the current virtual time.
    ///
    /// If no explicit entry is given and no `main` function exists, global
    /// initialisation alone is considered the run; scheduled wake-ups are
    /// still processed for `max_time`.
    pub fn run_entry(
        &mut self,
        entry: Option<&str>,
        max_time: f64,
        max_events: usize,
    ) -> Result<RunStats, String> {
        let name = entry.unwrap_or("main");
        let info = self.vm.program().function(name);
        match (entry, info) {
            (Some(_), None) => {
                return Err(format!("entry function '{name}' not found"));
            }
            (_, Some(info)) => {
                if info.native {
                    return Err(format!("entry function '{name}' is a native"));
                }
                if !info.parameters.is_empty() {
                    return Err(format!(
                        "entry function '{name}' takes parameters; the CLI runner only calls niladic functions"
                    ));
                }
                let index = self
                    .vm
                    .program()
                    .function_index(name)
                    .expect("function lookup succeeded");
                self.host.start_entry(&mut self.vm, index);
            }
            (None, None) => {}
        }

        let deadline = self.host.now() + max_time.max(0.0);
        let mut events = 0usize;
        let mut max_events_hit = false;
        while let Some(next) = self.host.next_wakeup_time() {
            if next > deadline + 1e-9 {
                break;
            }
            if events >= max_events {
                max_events_hit = true;
                break;
            }
            let Some(wakeup) = self.host.pop_due(next) else {
                break;
            };
            self.host.set_now(next);
            self.host.resume_wakeup(&mut self.vm, wakeup);
            events += 1;
        }
        let pending_events = self.host.next_wakeup_time().is_some();
        let stub_calls = self
            .vm
            .stub_calls()
            .map(|(name, count)| (name.to_owned(), count))
            .collect();
        Ok(RunStats {
            time: self.host.now(),
            operations: self.vm.operations,
            events,
            runtime_errors: self.host.errors(),
            stub_calls,
            output: self.host.outputs(),
            pending_events,
            max_events_hit,
        })
    }
}

/// Convenience wrapper used by tests and embedders: load and run.
pub fn run_sources(
    sources: &[SourceFile],
    entry: Option<&str>,
    max_time: f64,
    max_events: usize,
    strict_natives: bool,
) -> Result<RunStats, String> {
    let mut engine = Engine::load(sources, strict_natives).map_err(|error| error.to_string())?;
    engine.run_entry(entry, max_time, max_events)
}
