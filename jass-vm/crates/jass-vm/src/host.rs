//! Native host for the JASS VM.
//!
//! The language VM (`ow3-jass`) knows nothing about Warcraft III. This module
//! supplies a deterministic, embeddable host:
//!   * pure JASS natives: conversions, strings, deterministic math, random;
//!   * text output (`Print`, `DisplayTextToPlayer`) captured in memory;
//!   * timers, triggers, conditions/actions and cooperative threads;
//!   * `ExecuteFunc`, `TriggerSleepAction` and timer/trigger scheduling.
//!
//! Gameplay natives (units, items, abilities, terrain, ...) are intentionally
//! not reimplemented here; when `stub_missing` is enabled they return typed
//! defaults, and callers may register their own host natives with
//! [`ow3_jass::vm::Natives`].
//!
//! Scheduling uses ordinary `f64` seconds. Arithmetic inside JASS is the
//! engine-accurate soft-float/integer implementation from `ow3-math`; timer
//! queue details are a host policy, not part of the language VM.

use std::cell::{RefCell, RefMut};
use std::collections::HashMap;
use std::rc::Rc;

use ow3_jass::semantics::Value;
use ow3_jass::vm::{NativeFn, Natives, Outcome, RuntimeError, Thread, Vm};

const MIN_TIMEOUT: f64 = 0.0001;

fn clamp_timeout(value: f64) -> f64 {
    if !value.is_finite() || value < MIN_TIMEOUT {
        MIN_TIMEOUT
    } else {
        value
    }
}

fn sleep_seconds(bits: u32) -> f64 {
    let seconds = f32::from_bits(bits) as f64;
    if seconds.is_finite() && seconds > 0.0 {
        seconds
    } else {
        0.0
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum HandleKind {
    Player,
    Timer,
    Trigger,
    Event,
    TriggerAction,
    TriggerCondition,
    BoolExpr,
    Other,
}

#[derive(Debug)]
struct TimerState {
    timeout: f64,
    periodic: bool,
    handler: Option<usize>,
    next_fire: Option<f64>,
    started_at: Option<f64>,
    base_elapsed: f64,
    paused_remaining: Option<f64>,
    generation: u64,
}

#[derive(Debug, Default)]
struct TriggerState {
    actions: Vec<usize>,
    conditions: Vec<u32>,
    enabled: bool,
}

#[derive(Debug)]
struct TriggerTimerEvent {
    trigger: u32,
    timeout: f64,
    periodic: bool,
    next_fire: f64,
    generation: u64,
}

pub(crate) enum Task {
    Thread {
        thread: Thread,
        context: Option<u32>,
    },
    Trigger {
        actions: Vec<usize>,
        next: usize,
        thread: Thread,
        context: Option<u32>,
    },
}

pub(crate) enum Wakeup {
    Task {
        at: f64,
        seq: u64,
        task: Task,
    },
    Timer {
        at: f64,
        seq: u64,
        timer: u32,
        generation: u64,
    },
    TriggerTimer {
        at: f64,
        seq: u64,
        id: u64,
        generation: u64,
    },
}

impl Wakeup {
    fn at(&self) -> f64 {
        match self {
            Wakeup::Task { at, .. }
            | Wakeup::Timer { at, .. }
            | Wakeup::TriggerTimer { at, .. } => *at,
        }
    }

    fn seq(&self) -> u64 {
        match self {
            Wakeup::Task { seq, .. }
            | Wakeup::Timer { seq, .. }
            | Wakeup::TriggerTimer { seq, .. } => *seq,
        }
    }
}

pub(crate) struct HostState {
    next_handle: u32,
    handles: HashMap<u32, HandleKind>,
    player_handles: Vec<u32>,
    timers: HashMap<u32, TimerState>,
    triggers: HashMap<u32, TriggerState>,
    boolexprs: HashMap<u32, usize>,
    bool_cache: HashMap<usize, u32>,
    trigger_timers: HashMap<u64, TriggerTimerEvent>,
    wakeups: Vec<Wakeup>,
    next_seq: u64,
    now: f64,
    rng_state: u32,
    outputs: Vec<String>,
    errors: Vec<String>,
    current_trigger: Option<u32>,
}

impl HostState {
    fn new() -> HostState {
        let mut state = HostState {
            next_handle: 1,
            handles: HashMap::new(),
            player_handles: Vec::new(),
            timers: HashMap::new(),
            triggers: HashMap::new(),
            boolexprs: HashMap::new(),
            bool_cache: HashMap::new(),
            trigger_timers: HashMap::new(),
            wakeups: Vec::new(),
            next_seq: 0,
            now: 0.0,
            rng_state: 0x9e37_79b9,
            outputs: Vec::new(),
            errors: Vec::new(),
            current_trigger: None,
        };
        for _ in 0..16 {
            let id = state.alloc_handle(HandleKind::Player);
            state.player_handles.push(id);
        }
        state
    }

    fn alloc_handle(&mut self, kind: HandleKind) -> u32 {
        let id = self.next_handle;
        self.next_handle = self.next_handle.wrapping_add(1).max(1);
        self.handles.insert(id, kind);
        id
    }

    fn alloc_seq(&mut self) -> u64 {
        let seq = self.next_seq;
        self.next_seq += 1;
        seq
    }

    fn player_id(&self, index: i32) -> Option<u32> {
        if (0..self.player_handles.len() as i32).contains(&index) {
            Some(self.player_handles[index as usize])
        } else {
            None
        }
    }

    fn player_index(&self, handle: u32) -> Option<i32> {
        self.player_handles
            .iter()
            .position(|&id| id == handle)
            .map(|i| i as i32)
    }

    fn push_wakeup(&mut self, mut wakeup: Wakeup) {
        let seq = self.alloc_seq();
        match &mut wakeup {
            Wakeup::Task { seq: s, .. }
            | Wakeup::Timer { seq: s, .. }
            | Wakeup::TriggerTimer { seq: s, .. } => *s = seq,
        }
        self.wakeups.push(wakeup);
    }

    fn wakeup_is_live(&self, wakeup: &Wakeup) -> bool {
        match wakeup {
            Wakeup::Task { .. } => true,
            Wakeup::Timer {
                timer, generation, ..
            } => self
                .timers
                .get(timer)
                .is_some_and(|t| t.generation == *generation && t.next_fire.is_some()),
            Wakeup::TriggerTimer { id, generation, .. } => self
                .trigger_timers
                .get(id)
                .is_some_and(|e| e.generation == *generation),
        }
    }

    fn next_wakeup(&mut self) -> Option<f64> {
        self.prune_wakeups();
        self.wakeups
            .iter()
            .min_by(|a, b| a.at().total_cmp(&b.at()).then(a.seq().cmp(&b.seq())))
            .map(Wakeup::at)
    }

    fn pop_due(&mut self, now: f64) -> Option<Wakeup> {
        self.prune_wakeups();
        let mut best: Option<usize> = None;
        for (i, wakeup) in self.wakeups.iter().enumerate() {
            if wakeup.at() <= now + 1e-12
                && best.is_none_or(|b| {
                    wakeup
                        .at()
                        .total_cmp(&self.wakeups[b].at())
                        .then(wakeup.seq().cmp(&self.wakeups[b].seq()))
                        .is_lt()
                })
            {
                best = Some(i);
            }
        }
        best.map(|i| self.wakeups.swap_remove(i))
    }

    fn prune_wakeups(&mut self) {
        let live: Vec<bool> = self
            .wakeups
            .iter()
            .map(|wakeup| self.wakeup_is_live(wakeup))
            .collect();
        let mut index = 0;
        self.wakeups.retain(|_| {
            let keep = live[index];
            index += 1;
            keep
        });
    }
}

/// Cloneable handle to the host state shared with native closures.
#[derive(Clone)]
pub struct Host {
    pub(crate) inner: Rc<RefCell<HostState>>,
}

impl Default for Host {
    fn default() -> Self {
        Self::new()
    }
}

fn int_arg(args: &[Value], index: usize) -> i32 {
    match args.get(index) {
        Some(Value::Integer(value)) => *value,
        _ => 0,
    }
}

fn real_arg(args: &[Value], index: usize) -> u32 {
    match args.get(index) {
        Some(Value::Real(bits)) => *bits,
        Some(Value::Integer(value)) => ow3_math::i2r(*value),
        _ => 0,
    }
}

fn bool_arg(args: &[Value], index: usize) -> bool {
    matches!(args.get(index), Some(Value::Boolean(true)))
}

fn str_arg(args: &[Value], index: usize) -> Option<&str> {
    match args.get(index) {
        Some(Value::String(text)) => text.as_deref(),
        _ => None,
    }
}

fn handle_arg(args: &[Value], index: usize) -> Option<u32> {
    match args.get(index) {
        Some(Value::Handle(handle)) => *handle,
        _ => None,
    }
}

fn code_arg(args: &[Value], index: usize) -> Option<usize> {
    match args.get(index) {
        Some(Value::Code(function)) => *function,
        _ => None,
    }
}

fn string_value(text: &str) -> Option<Value> {
    Some(Value::string(text))
}

fn s2i(text: &str) -> i32 {
    let text = text.trim_start_matches(' ');
    let (negative, digits) = match text.as_bytes().first() {
        Some(b'-') => (true, &text[1..]),
        Some(b'+') => (false, &text[1..]),
        _ => (false, text),
    };
    let mut value: i64 = 0;
    for byte in digits.bytes().take_while(u8::is_ascii_digit) {
        value = (value * 10 + i64::from(byte - b'0')).min(i64::from(i32::MAX) + 1);
    }
    let value = if negative { -value } else { value };
    value.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32
}

impl Host {
    pub fn new() -> Host {
        Host {
            inner: Rc::new(RefCell::new(HostState::new())),
        }
    }

    fn borrow(&self) -> std::cell::Ref<'_, HostState> {
        self.inner.borrow()
    }

    fn borrow_mut(&self) -> RefMut<'_, HostState> {
        self.inner.borrow_mut()
    }

    pub fn now(&self) -> f64 {
        self.borrow().now
    }

    pub fn set_now(&self, now: f64) {
        self.borrow_mut().now = now;
    }

    pub fn outputs(&self) -> Vec<String> {
        self.borrow().outputs.clone()
    }

    pub fn take_outputs(&self) -> Vec<String> {
        std::mem::take(&mut self.borrow_mut().outputs)
    }

    pub fn errors(&self) -> Vec<String> {
        self.borrow().errors.clone()
    }

    fn push_error(&self, error: impl ToString) {
        self.borrow_mut().errors.push(error.to_string());
    }

    fn with_context<T>(&self, context: Option<u32>, f: impl FnOnce() -> T) -> T {
        let previous = {
            let mut state = self.borrow_mut();
            std::mem::replace(&mut state.current_trigger, context)
        };
        let result = f();
        self.borrow_mut().current_trigger = previous;
        result
    }

    fn current_trigger(&self) -> Option<u32> {
        self.borrow().current_trigger
    }

    fn schedule_task(&self, task: Task, at: f64) {
        self.borrow_mut()
            .push_wakeup(Wakeup::Task { at, seq: 0, task });
    }

    fn start_function(&self, vm: &mut Vm, function: usize, context: Option<u32>, may_sleep: bool) {
        let result = self.with_context(context, || vm.start_thread(function, Vec::new()));
        match result {
            Ok((Outcome::Sleep(bits), thread)) => {
                if may_sleep {
                    let at = self.now() + sleep_seconds(bits);
                    self.schedule_task(Task::Thread { thread, context }, at);
                }
            }
            Ok(_) => {}
            Err(error) => self.push_error(error),
        }
    }

    pub(crate) fn start_entry(&self, vm: &mut Vm, function: usize) {
        let result = self.with_context(None, || vm.start_thread(function, Vec::new()));
        match result {
            Ok((Outcome::Sleep(bits), thread)) => {
                let at = self.now() + sleep_seconds(bits);
                self.schedule_task(
                    Task::Thread {
                        thread,
                        context: None,
                    },
                    at,
                );
            }
            Ok(_) => {}
            Err(error) => self.push_error(error),
        }
    }

    fn run_actions(&self, vm: &mut Vm, actions: Vec<usize>, mut next: usize, context: Option<u32>) {
        while let Some(&action) = actions.get(next) {
            next += 1;
            let result = self.with_context(context, || vm.start_thread(action, Vec::new()));
            match result {
                Ok((Outcome::Sleep(bits), thread)) => {
                    let at = self.now() + sleep_seconds(bits);
                    self.schedule_task(
                        Task::Trigger {
                            actions,
                            next,
                            thread,
                            context,
                        },
                        at,
                    );
                    return;
                }
                Ok(_) => {}
                Err(error) => self.push_error(error),
            }
        }
    }

    fn test_function(&self, vm: &mut Vm, function: usize, context: Option<u32>) -> bool {
        match self.with_context(context, || vm.start_thread(function, Vec::new())) {
            Ok((Outcome::Finished(Some(Value::Boolean(true))), _)) => true,
            Ok((Outcome::Sleep(_), _)) => false,
            Ok(_) => false,
            Err(error) => {
                self.push_error(error);
                false
            }
        }
    }

    fn evaluate_trigger(&self, vm: &mut Vm, trigger: u32, context: Option<u32>) -> bool {
        let conditions = {
            let state = self.borrow();
            let Some(trigger_state) = state.triggers.get(&trigger) else {
                return false;
            };
            trigger_state.conditions.clone()
        };
        let mut ok = true;
        for condition in conditions {
            let function = self.borrow().boolexprs.get(&condition).copied();
            let result = function.is_some_and(|function| self.test_function(vm, function, context));
            ok &= result;
        }
        ok
    }

    fn execute_trigger(&self, vm: &mut Vm, trigger: u32, context: Option<u32>) {
        let actions = {
            let state = self.borrow();
            match state.triggers.get(&trigger) {
                Some(trigger_state) => trigger_state.actions.clone(),
                None => return,
            }
        };
        self.run_actions(vm, actions, 0, context.or(Some(trigger)));
    }

    fn fire_trigger_event(&self, vm: &mut Vm, trigger: u32) {
        let (enabled, exists) = {
            let state = self.borrow();
            match state.triggers.get(&trigger) {
                Some(trigger_state) => (trigger_state.enabled, true),
                None => (false, false),
            }
        };
        if !exists || !enabled {
            return;
        }
        let context = Some(trigger);
        if self.evaluate_trigger(vm, trigger, context) {
            self.execute_trigger(vm, trigger, context);
        }
    }

    fn fire_timer(&self, vm: &mut Vm, timer: u32, generation: u64) {
        let (handler, periodic, timeout, fire_time) = {
            let mut state = self.borrow_mut();
            let Some(timer_state) = state.timers.get_mut(&timer) else {
                return;
            };
            if timer_state.generation != generation {
                return;
            }
            let Some(next_fire) = timer_state.next_fire else {
                return;
            };
            let handler = timer_state.handler;
            let periodic = timer_state.periodic;
            let timeout = timer_state.timeout;
            timer_state.base_elapsed += timer_state
                .started_at
                .map(|start| (next_fire - start).max(0.0))
                .unwrap_or(0.0);
            timer_state.started_at = Some(next_fire);
            if periodic {
                let next = next_fire + timeout;
                timer_state.next_fire = Some(next);
                state.push_wakeup(Wakeup::Timer {
                    at: next,
                    seq: 0,
                    timer,
                    generation,
                });
            } else {
                timer_state.next_fire = None;
                timer_state.started_at = None;
            }
            (handler, periodic, timeout, next_fire)
        };
        let _ = (periodic, timeout, fire_time);
        if let Some(function) = handler {
            self.start_function(vm, function, None, true);
        }
    }

    fn fire_trigger_timer(&self, vm: &mut Vm, id: u64, generation: u64) {
        let (trigger, periodic, timeout, next_fire) = {
            let mut state = self.borrow_mut();
            let Some(event) = state.trigger_timers.get_mut(&id) else {
                return;
            };
            if event.generation != generation {
                return;
            }
            let trigger = event.trigger;
            let periodic = event.periodic;
            let timeout = event.timeout;
            let next_fire = event.next_fire;
            if periodic {
                event.next_fire = next_fire + timeout;
            }
            (trigger, periodic, timeout, next_fire)
        };
        if periodic {
            let next = next_fire + timeout;
            let mut state = self.borrow_mut();
            state.push_wakeup(Wakeup::TriggerTimer {
                at: next,
                seq: 0,
                id,
                generation,
            });
        } else {
            self.borrow_mut().trigger_timers.remove(&id);
        }
        let _ = (periodic, timeout, next_fire);
        self.fire_trigger_event(vm, trigger);
    }

    pub(crate) fn resume_wakeup(&self, vm: &mut Vm, wakeup: Wakeup) {
        match wakeup {
            Wakeup::Timer {
                timer, generation, ..
            } => self.fire_timer(vm, timer, generation),
            Wakeup::TriggerTimer { id, generation, .. } => {
                self.fire_trigger_timer(vm, id, generation)
            }
            Wakeup::Task { task, .. } => match task {
                Task::Thread {
                    mut thread,
                    context,
                } => match self.with_context(context, || vm.resume(&mut thread)) {
                    Ok(Outcome::Sleep(bits)) => {
                        let at = self.now() + sleep_seconds(bits);
                        self.schedule_task(Task::Thread { thread, context }, at);
                    }
                    Ok(Outcome::Finished(_)) => {}
                    Err(error) => self.push_error(error),
                },
                Task::Trigger {
                    actions,
                    next,
                    mut thread,
                    context,
                } => match self.with_context(context, || vm.resume(&mut thread)) {
                    Ok(Outcome::Sleep(bits)) => {
                        let at = self.now() + sleep_seconds(bits);
                        self.schedule_task(
                            Task::Trigger {
                                actions,
                                next,
                                thread,
                                context,
                            },
                            at,
                        );
                    }
                    Ok(Outcome::Finished(_)) => {
                        self.run_actions(vm, actions, next, context);
                    }
                    Err(error) => {
                        self.push_error(error);
                        self.run_actions(vm, actions, next, context);
                    }
                },
            },
        }
    }

    pub(crate) fn next_wakeup_time(&self) -> Option<f64> {
        self.borrow_mut().next_wakeup()
    }

    pub(crate) fn pop_due(&self, now: f64) -> Option<Wakeup> {
        self.borrow_mut().pop_due(now)
    }

    /// Build the native registry for this host.
    ///
    /// `strict` leaves every declared native without an implementation as a
    /// load error. Otherwise undeclared gameplay natives return typed
    /// defaults and are counted by the VM as stubs.
    pub fn build_natives(&self, strict: bool) -> Natives {
        let mut natives = if strict {
            Natives::default()
        } else {
            Natives::default().stub_missing()
        };

        macro_rules! reg {
            ($host:ident, $decl:literal, |$vm:ident, $args:ident| $body:block) => {{
                let $host = self.clone();
                natives.register(
                    $decl,
                    Rc::new(
                        move |$vm: &mut Vm,
                              $args: &[Value]|
                              -> Result<Option<Value>, RuntimeError> {
                            let _ = &$host;
                            $body
                        },
                    ) as NativeFn,
                );
            }};
        }

        // --- text output ---------------------------------------------------
        reg!(
            host,
            "native Print takes string s returns nothing",
            |_vm, args| {
                if let Some(text) = str_arg(args, 0) {
                    host.borrow_mut().outputs.push(text.to_owned());
                }
                Ok(None)
            }
        );
        for declaration in [
            "native DisplayTimedTextToPlayer takes player toPlayer, real x, real y, real duration, string message returns nothing",
            "native DisplayTextToPlayer takes player toPlayer, real x, real y, string message returns nothing",
        ] {
            let host = self.clone();
            natives.register(
                declaration,
                Rc::new(
                    move |_vm: &mut Vm, args: &[Value]| -> Result<Option<Value>, RuntimeError> {
                        let local_player = { host.borrow().player_id(0) };
                        if handle_arg(args, 0) == local_player {
                            let message = args
                                .last()
                                .and_then(|value| match value {
                                    Value::String(text) => text.as_deref(),
                                    _ => None,
                                })
                                .unwrap_or("");
                            host.borrow_mut().outputs.push(message.to_owned());
                        }
                        Ok(None)
                    },
                ),
            );
        }

        // --- conversions and strings --------------------------------------
        reg!(
            host,
            "native I2S takes integer i returns string",
            |_vm, args| { Ok(string_value(&int_arg(args, 0).to_string())) }
        );
        reg!(
            host,
            "native I2R takes integer i returns real",
            |_vm, args| { Ok(Some(Value::Real(ow3_math::i2r(int_arg(args, 0))))) }
        );
        reg!(
            host,
            "native R2I takes real r returns integer",
            |_vm, args| { Ok(Some(Value::Integer(ow3_math::r2i(real_arg(args, 0))))) }
        );
        reg!(
            host,
            "native S2R takes string s returns real",
            |_vm, args| {
                Ok(Some(Value::Real(ow3_math::s2r(
                    str_arg(args, 0).unwrap_or(""),
                ))))
            }
        );
        reg!(
            host,
            "native S2I takes string s returns integer",
            |_vm, args| { Ok(Some(Value::Integer(s2i(str_arg(args, 0).unwrap_or(""))))) }
        );
        reg!(
            host,
            "native R2S takes real r returns string",
            |_vm, args| { Ok(string_value(&ow3_math::r2sw(real_arg(args, 0), 0, 3))) }
        );
        reg!(
            host,
            "native R2SW takes real r, integer width, integer precision returns string",
            |_vm, args| {
                Ok(string_value(&ow3_math::r2sw(
                    real_arg(args, 0),
                    int_arg(args, 1),
                    int_arg(args, 2),
                )))
            }
        );
        reg!(
            host,
            "native StringLength takes string s returns integer",
            |_vm, args| {
                Ok(Some(Value::Integer(
                    str_arg(args, 0).map_or(0, str::len) as i32
                )))
            }
        );
        reg!(
            host,
            "native SubString takes string source, integer start, integer end returns string",
            |_vm, args| {
                let bytes = str_arg(args, 0).unwrap_or("").as_bytes();
                let n = bytes.len();
                let start = int_arg(args, 1).max(0) as usize;
                if start >= n {
                    return Ok(string_value(""));
                }
                let end = int_arg(args, 2);
                let end = if end < start as i32 {
                    n
                } else {
                    (end as usize).min(n)
                };
                Ok(string_value(&String::from_utf8_lossy(&bytes[start..end])))
            }
        );
        reg!(
            host,
            "native StringCase takes string source, boolean upper returns string",
            |_vm, args| {
                let Some(source) = str_arg(args, 0) else {
                    return Ok(Some(Value::String(None)));
                };
                let out = if bool_arg(args, 1) {
                    source.to_ascii_uppercase()
                } else {
                    source.to_ascii_lowercase()
                };
                Ok(string_value(&out))
            }
        );
        reg!(
            host,
            "native StringHash takes string s returns integer",
            |_vm, args| {
                let text = str_arg(args, 0).unwrap_or("");
                // Host approximation: a deterministic FNV-1a hash, signed 32-bit.
                let mut hash: u32 = 0x811c_9dc5;
                for byte in text.bytes() {
                    hash ^= u32::from(byte);
                    hash = hash.wrapping_mul(0x0100_0193);
                }
                Ok(Some(Value::Integer(hash as i32)))
            }
        );

        // --- math ----------------------------------------------------------
        macro_rules! math1 {
            ($decl:literal, $func:path) => {
                reg!(host, $decl, |_vm, args| {
                    Ok(Some(Value::Real($func(real_arg(args, 0)))))
                });
            };
        }
        math1!(
            "native Sin takes real radians returns real",
            ow3_math::natives::sin
        );
        math1!(
            "native Cos takes real radians returns real",
            ow3_math::natives::cos
        );
        math1!(
            "native Tan takes real radians returns real",
            ow3_math::natives::tan
        );
        math1!(
            "native Asin takes real y returns real",
            ow3_math::natives::asin
        );
        math1!(
            "native Acos takes real x returns real",
            ow3_math::natives::acos
        );
        math1!(
            "native Atan takes real x returns real",
            ow3_math::natives::atan
        );
        reg!(
            host,
            "native Atan2 takes real y, real x returns real",
            |_vm, args| {
                Ok(Some(Value::Real(ow3_math::natives::atan2(
                    real_arg(args, 0),
                    real_arg(args, 1),
                ))))
            }
        );
        math1!(
            "native SquareRoot takes real x returns real",
            ow3_math::natives::square_root
        );
        reg!(
            host,
            "native Pow takes real x, real power returns real",
            |_vm, args| {
                Ok(Some(Value::Real(ow3_math::natives::pow(
                    real_arg(args, 0),
                    real_arg(args, 1),
                ))))
            }
        );
        math1!(
            "native Deg2Rad takes real degrees returns real",
            ow3_math::natives::deg2rad
        );
        math1!(
            "native Rad2Deg takes real radians returns real",
            ow3_math::natives::rad2deg
        );

        // --- random + time -------------------------------------------------
        reg!(
            host,
            "native SetRandomSeed takes integer seed returns nothing",
            |_vm, args| {
                let seed = int_arg(args, 0) as u32;
                host.borrow_mut().rng_state = if seed == 0 { 0x6d2b_79f5 } else { seed };
                Ok(None)
            }
        );
        reg!(
            host,
            "native GetRandomInt takes integer lowBound, integer highBound returns integer",
            |_vm, args| {
                let (low, high) = (int_arg(args, 0) as i64, int_arg(args, 1) as i64);
                let (low, high) = if low <= high {
                    (low, high)
                } else {
                    (high, low)
                };
                let value = next_random(&host);
                let span = (high - low + 1) as u64;
                let result = low + (u64::from(value) % span) as i64;
                Ok(Some(Value::Integer(result as i32)))
            }
        );
        reg!(
            host,
            "native GetRandomReal takes real lowBound, real highBound returns real",
            |_vm, args| {
                let mut low = f32::from_bits(real_arg(args, 0));
                let mut high = f32::from_bits(real_arg(args, 1));
                if low > high {
                    std::mem::swap(&mut low, &mut high);
                }
                let unit = next_random(&host) as f64 / f64::from(u32::MAX);
                let value = low + (high - low) * unit as f32;
                Ok(Some(Value::Real(value.to_bits())))
            }
        );
        reg!(
            host,
            "native GetGameTime takes nothing returns real",
            |_vm, _args| { Ok(Some(Value::real(host.now() as f32))) }
        );

        // --- handles and players -------------------------------------------
        reg!(
            host,
            "native GetHandleId takes handle h returns integer",
            |_vm, args| {
                Ok(Some(Value::Integer(
                    handle_arg(args, 0).map_or(0, |h| h as i32),
                )))
            }
        );
        reg!(
            host,
            "constant native Player takes integer number returns player",
            |_vm, args| {
                let id = { host.borrow().player_id(int_arg(args, 0)) };
                Ok(Some(Value::Handle(id)))
            }
        );
        reg!(
            host,
            "constant native GetLocalPlayer takes nothing returns player",
            |_vm, _args| {
                let id = { host.borrow().player_id(0) };
                Ok(Some(Value::Handle(id)))
            }
        );
        reg!(
            host,
            "constant native GetPlayerId takes player whichPlayer returns integer",
            |_vm, args| {
                let index = handle_arg(args, 0).and_then(|h| host.borrow().player_index(h));
                Ok(Some(Value::Integer(index.unwrap_or(-1))))
            }
        );
        reg!(
            host,
            "native GetPlayerName takes player whichPlayer returns string",
            |_vm, args| {
                let index = handle_arg(args, 0)
                    .and_then(|h| host.borrow().player_index(h))
                    .unwrap_or(-1);
                Ok(string_value(&format!("Player {index}")))
            }
        );

        // --- timers --------------------------------------------------------
        reg!(
            host,
            "native CreateTimer takes nothing returns timer",
            |_vm, _args| {
                let id = host.borrow_mut().alloc_handle(HandleKind::Timer);
                host.borrow_mut().timers.insert(
                    id,
                    TimerState {
                        timeout: 0.0,
                        periodic: false,
                        handler: None,
                        next_fire: None,
                        started_at: None,
                        base_elapsed: 0.0,
                        paused_remaining: None,
                        generation: 0,
                    },
                );
                Ok(Some(Value::Handle(Some(id))))
            }
        );
        reg!(
            host,
            "native DestroyTimer takes timer whichTimer returns nothing",
            |_vm, args| {
                if let Some(id) = handle_arg(args, 0) {
                    let mut state = host.borrow_mut();
                    if let Some(timer) = state.timers.get_mut(&id) {
                        timer.generation = timer.generation.wrapping_add(1);
                        timer.next_fire = None;
                        timer.started_at = None;
                        timer.handler = None;
                    }
                }
                Ok(None)
            }
        );
        reg!(
            host,
            "native TimerStart takes timer whichTimer, real timeout, boolean periodic, code handlerFunc returns nothing",
            |_vm, args| {
                let Some(id) = handle_arg(args, 0) else {
                    return Ok(None);
                };
                let timeout = clamp_timeout(f32::from_bits(real_arg(args, 1)) as f64);
                let periodic = bool_arg(args, 2);
                let handler = code_arg(args, 3);
                let mut state = host.borrow_mut();
                let now = state.now;
                let generation = state
                    .timers
                    .get(&id)
                    .map_or(1, |timer| timer.generation.wrapping_add(1));
                state.timers.insert(
                    id,
                    TimerState {
                        timeout,
                        periodic,
                        handler,
                        next_fire: Some(now + timeout),
                        started_at: Some(now),
                        base_elapsed: 0.0,
                        paused_remaining: None,
                        generation,
                    },
                );
                state.push_wakeup(Wakeup::Timer {
                    at: now + timeout,
                    seq: 0,
                    timer: id,
                    generation,
                });
                Ok(None)
            }
        );
        reg!(
            host,
            "native TimerGetRemaining takes timer whichTimer returns real",
            |_vm, args| {
                let remaining = {
                    let state = host.borrow();
                    let now = state.now;
                    state
                        .timers
                        .get(&handle_arg(args, 0).unwrap_or(0))
                        .map_or(0.0, |timer| {
                            timer
                                .next_fire
                                .map_or(timer.paused_remaining.unwrap_or(0.0), |next| {
                                    (next - now).max(0.0)
                                })
                        })
                };
                Ok(Some(Value::real(remaining as f32)))
            }
        );
        reg!(
            host,
            "native TimerGetElapsed takes timer whichTimer returns real",
            |_vm, args| {
                let elapsed = {
                    let state = host.borrow();
                    let now = state.now;
                    state
                        .timers
                        .get(&handle_arg(args, 0).unwrap_or(0))
                        .map_or(0.0, |timer| {
                            timer.base_elapsed
                                + timer.started_at.map_or(0.0, |start| (now - start).max(0.0))
                        })
                };
                Ok(Some(Value::real(elapsed as f32)))
            }
        );
        reg!(
            host,
            "native TimerGetTimeout takes timer whichTimer returns real",
            |_vm, args| {
                let timeout = {
                    let state = host.borrow();
                    state
                        .timers
                        .get(&handle_arg(args, 0).unwrap_or(0))
                        .map_or(0.0, |timer| timer.timeout)
                };
                Ok(Some(Value::real(timeout as f32)))
            }
        );
        reg!(
            host,
            "native PauseTimer takes timer whichTimer returns nothing",
            |_vm, args| {
                let Some(id) = handle_arg(args, 0) else {
                    return Ok(None);
                };
                let mut state = host.borrow_mut();
                let now = state.now;
                if let Some(timer) = state.timers.get_mut(&id) {
                    if let Some(next_fire) = timer.next_fire.take() {
                        timer.base_elapsed += timer
                            .started_at
                            .take()
                            .map_or(0.0, |start| (now - start).max(0.0));
                        timer.paused_remaining = Some((next_fire - now).max(0.0));
                        timer.generation = timer.generation.wrapping_add(1);
                    }
                }
                Ok(None)
            }
        );
        reg!(
            host,
            "native ResumeTimer takes timer whichTimer returns nothing",
            |_vm, args| {
                let Some(id) = handle_arg(args, 0) else {
                    return Ok(None);
                };
                let mut state = host.borrow_mut();
                let now = state.now;
                if let Some(timer) = state.timers.get_mut(&id) {
                    if let Some(remaining) = timer.paused_remaining.take() {
                        timer.started_at = Some(now);
                        timer.next_fire = Some(now + remaining);
                        timer.generation = timer.generation.wrapping_add(1);
                        let generation = timer.generation;
                        state.push_wakeup(Wakeup::Timer {
                            at: now + remaining,
                            seq: 0,
                            timer: id,
                            generation,
                        });
                    }
                }
                Ok(None)
            }
        );
        reg!(
            host,
            "native TriggerSleepAction takes real timeout returns nothing",
            |vm, args| {
                vm.sleep(real_arg(args, 0));
                Ok(None)
            }
        );

        // --- triggers and callbacks ---------------------------------------
        reg!(
            host,
            "native CreateTrigger takes nothing returns trigger",
            |_vm, _args| {
                let id = host.borrow_mut().alloc_handle(HandleKind::Trigger);
                host.borrow_mut().triggers.insert(
                    id,
                    TriggerState {
                        enabled: true,
                        ..TriggerState::default()
                    },
                );
                Ok(Some(Value::Handle(Some(id))))
            }
        );
        reg!(
            host,
            "native DestroyTrigger takes trigger whichTrigger returns nothing",
            |_vm, args| {
                if let Some(id) = handle_arg(args, 0) {
                    host.borrow_mut().triggers.remove(&id);
                }
                Ok(None)
            }
        );
        for (declaration, enabled) in [
            (
                "native EnableTrigger takes trigger whichTrigger returns nothing",
                true,
            ),
            (
                "native DisableTrigger takes trigger whichTrigger returns nothing",
                false,
            ),
        ] {
            let host = self.clone();
            natives.register(
                declaration,
                Rc::new(
                    move |_vm: &mut Vm, args: &[Value]| -> Result<Option<Value>, RuntimeError> {
                        if let Some(id) = handle_arg(args, 0) {
                            if let Some(trigger) = host.borrow_mut().triggers.get_mut(&id) {
                                trigger.enabled = enabled;
                            }
                        }
                        Ok(None)
                    },
                ),
            );
        }
        reg!(
            host,
            "native IsTriggerEnabled takes trigger whichTrigger returns boolean",
            |_vm, args| {
                let enabled = handle_arg(args, 0).is_some_and(|id| {
                    host.borrow()
                        .triggers
                        .get(&id)
                        .is_some_and(|trigger| trigger.enabled)
                });
                Ok(Some(Value::Boolean(enabled)))
            }
        );
        reg!(
            host,
            "native TriggerAddAction takes trigger whichTrigger, code actionFunc returns triggeraction",
            |_vm, args| {
                let trigger = handle_arg(args, 0);
                let action = code_arg(args, 1);
                if let (Some(trigger), Some(action)) = (trigger, action) {
                    if let Some(state) = host.borrow_mut().triggers.get_mut(&trigger) {
                        state.actions.push(action);
                    }
                }
                let id = host.borrow_mut().alloc_handle(HandleKind::TriggerAction);
                Ok(Some(Value::Handle(Some(id))))
            }
        );
        reg!(
            host,
            "native TriggerAddCondition takes trigger whichTrigger, boolexpr condition returns triggercondition",
            |_vm, args| {
                if let (Some(trigger), Some(condition)) = (handle_arg(args, 0), handle_arg(args, 1))
                {
                    let exists = host.borrow().boolexprs.contains_key(&condition);
                    if exists {
                        if let Some(state) = host.borrow_mut().triggers.get_mut(&trigger) {
                            state.conditions.push(condition);
                        }
                    }
                }
                let id = host.borrow_mut().alloc_handle(HandleKind::TriggerCondition);
                Ok(Some(Value::Handle(Some(id))))
            }
        );
        for declaration in [
            "native Condition takes code func returns conditionfunc",
            "native Filter takes code func returns filterfunc",
        ] {
            let host = self.clone();
            natives.register(
                declaration,
                Rc::new(
                    move |_vm: &mut Vm, args: &[Value]| -> Result<Option<Value>, RuntimeError> {
                        let Some(function) = code_arg(args, 0) else {
                            return Ok(Some(Value::Handle(None)));
                        };
                        let mut state = host.borrow_mut();
                        if let Some(&existing) = state.bool_cache.get(&function) {
                            return Ok(Some(Value::Handle(Some(existing))));
                        }
                        let id = state.alloc_handle(HandleKind::BoolExpr);
                        state.boolexprs.insert(id, function);
                        state.bool_cache.insert(function, id);
                        Ok(Some(Value::Handle(Some(id))))
                    },
                ),
            );
        }
        reg!(
            host,
            "native TriggerRegisterTimerEvent takes trigger whichTrigger, real timeout, boolean periodic returns event",
            |_vm, args| {
                let Some(trigger) = handle_arg(args, 0) else {
                    return Ok(Some(Value::Handle(None)));
                };
                let timeout = clamp_timeout(f32::from_bits(real_arg(args, 1)) as f64);
                let periodic = bool_arg(args, 2);
                let mut state = host.borrow_mut();
                let now = state.now;
                let id = state.alloc_seq();
                state.trigger_timers.insert(
                    id,
                    TriggerTimerEvent {
                        trigger,
                        timeout,
                        periodic,
                        next_fire: now + timeout,
                        generation: 0,
                    },
                );
                state.push_wakeup(Wakeup::TriggerTimer {
                    at: now + timeout,
                    seq: 0,
                    id,
                    generation: 0,
                });
                let event_handle = state.alloc_handle(HandleKind::Event);
                Ok(Some(Value::Handle(Some(event_handle))))
            }
        );
        reg!(
            host,
            "native TriggerExecute takes trigger whichTrigger returns nothing",
            |vm, args| {
                if let Some(trigger) = handle_arg(args, 0) {
                    host.execute_trigger(vm, trigger, Some(trigger));
                }
                Ok(None)
            }
        );
        reg!(
            host,
            "native TriggerEvaluate takes trigger whichTrigger returns boolean",
            |vm, args| {
                let result = handle_arg(args, 0)
                    .is_some_and(|trigger| host.evaluate_trigger(vm, trigger, Some(trigger)));
                Ok(Some(Value::Boolean(result)))
            }
        );
        reg!(
            host,
            "constant native GetTriggeringTrigger takes nothing returns trigger",
            |_vm, _args| {
                let trigger = host.current_trigger();
                Ok(Some(Value::Handle(trigger)))
            }
        );
        reg!(
            host,
            "constant native GetTriggerEventId takes nothing returns eventid",
            |_vm, _args| { Ok(Some(Value::Handle(None))) }
        );
        reg!(
            host,
            "native ExecuteFunc takes string funcName returns nothing",
            |vm, args| {
                let function = str_arg(args, 0).unwrap_or("");
                let info = vm
                    .program()
                    .function(function)
                    .map(|info| (!info.native && info.parameters.is_empty(), !info.native));
                match info {
                    Some((true, _)) => {
                        let index = vm
                            .program()
                            .function_index(function)
                            .expect("checked function exists");
                        let context = host.current_trigger();
                        host.start_function(vm, index, context, true);
                    }
                    Some((false, true)) => {
                        return Err(vm.fail("ExecuteFunc of a function with parameters"));
                    }
                    _ => {}
                }
                Ok(None)
            }
        );

        // Pure common.j helpers belong to the VM itself, not only to the Lua
        // bridge. They override the older host approximations above so that
        // Rust embedders and the CLI get the same Warcraft semantics.
        crate::common::register_pure_natives(&mut natives);

        natives
    }
}

fn next_random(host: &Host) -> u32 {
    let mut state = host.borrow_mut();
    let mut x = state.rng_state;
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    if x == 0 {
        x = 0x6d2b_79f5;
    }
    state.rng_state = x;
    x
}
