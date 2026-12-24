use std::cell::RefCell;
use std::rc::Rc;

use jass_vm::{Engine, LoadError, RunStats, SourceFile, Value, run_sources};

const CORE: &str = include_str!("../../../prelude/core.j");

fn run(script: &str, time: f64, max_events: usize) -> RunStats {
    let sources = [
        SourceFile::new("<core>", CORE),
        SourceFile::new("test.j", script),
    ];
    run_sources(&sources, None, time, max_events, false).expect("load and run")
}

#[test]
fn language_control_flow_recursion_arrays_and_literals() {
    let stats = run(
        r#"
globals
    constant integer BASE = 10
    integer array values
endglobals
function sum_to takes integer n returns integer
    local integer i = 0
    local integer total = 0
    loop
        exitwhen i > n
        set total = total + i
        set i = i + 1
    endloop
    return total
endfunction
function fact takes integer n returns integer
    if n <= 1 then
        return 1
    else
        return n * fact(n - 1)
    endif
endfunction
function main takes nothing returns nothing
    set values[3] = sum_to(5)
    call Print(I2S(BASE + values[3] + fact(5)))
    call Print(I2S(values[100]))
    call Print(I2S(0x10 + $10 + 017 + 'a'))
    call Print(R2S(fact(5) / 2.0))
    call Print(I2S(10 - 4 - 3))
    call Print(I2S(100 / 10 / 5))
    call Print(StringCase("AbC", false))
    call Print(SubString("abcdef", 1, 4))
    call Print(I2S(17 % 5))
    call Print(I2S(-7 % 3))
endfunction
"#,
        0.0,
        1000,
    );
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert_eq!(
        stats.output,
        vec![
            "145", "0", "144", "60.000", "3", "2", "abc", "bcd", "2", "-1"
        ]
    );
}

#[test]
fn classic_jass_precedence_and_short_circuit() {
    let stats = run(
        r#"
function T takes string s returns boolean
    call Print(s)
    return true
endfunction
function F takes string s returns boolean
    call Print(s)
    return false
endfunction
function main takes nothing returns nothing
    if T("a") and F("b") or T("c") then
        call Print("yes")
    else
        call Print("no")
    endif
    if true or false and false then
        call Print("or-tighter-is-true")
    else
        call Print("or-tighter-is-false")
    endif
endfunction
"#,
        0.0,
        1000,
    );
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    // Classic JASS: `or` binds tighter than `and`, both short-circuit.
    assert_eq!(
        stats.output,
        vec!["a", "b", "c", "yes", "or-tighter-is-false"]
    );
}

#[test]
fn conversions_strings_and_deterministic_math() {
    let stats = run(
        r#"
function main takes nothing returns nothing
    call Print(I2S(S2I("  +42abc")))
    call Print(I2S(S2I("99999999999")))
    call Print(R2S(S2R("0.1")))
    call Print(R2S(I2R(7)))
    call Print(I2S(R2I(-2.9)))
    call Print(I2S(StringLength("héllo")))
    call Print(SubString("abcdef", 4, 2))
    call Print(SubString("abcdef", 2, 100))
    call Print(SubString("abcdef", 10, 20))
    call Print(StringCase("aBc1_x", true))
    call Print(R2S(Sin(0.0)))
    call Print(R2S(Cos(0.0)))
    call Print(R2S(SquareRoot(9.0)))
    call Print(R2S(Pow(2.0, 3.0)))
    call Print(R2SW(1.25, 0, 2))
    call SetRandomSeed(12345)
    if GetRandomInt(3, 7) >= 3 and GetRandomInt(3, 7) <= 7 then
        call Print("random-ok")
    else
        call Print("random-bad")
    endif
endfunction
"#,
        0.0,
        1000,
    );
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert_eq!(
        stats.output,
        vec![
            "42",
            "2147483647",
            "0.100",
            "7.000",
            "-2",
            "6",
            "ef",
            "cdef",
            "",
            "ABC1_X",
            "0.000",
            "1.000",
            "3.000",
            "8.000",
            "1.25",
            "random-ok"
        ]
    );
}

#[test]
fn timers_sleeps_periodic_events_and_trigger_callbacks() {
    let stats = run(
        r#"
globals
    integer ticks = 0
endglobals
function tick takes nothing returns nothing
    call Print("tick " + I2S(ticks))
    set ticks = ticks + 1
endfunction
function check takes nothing returns boolean
    call Print("condition")
    return true
endfunction
function action_a takes nothing returns nothing
    call Print("action-a")
endfunction
function action_b takes nothing returns nothing
    call Print("action-b")
endfunction
function sleeper takes nothing returns nothing
    call Print("sleeper-start")
    call TriggerSleepAction(0.05)
    call Print("sleeper-wake")
endfunction
function main takes nothing returns nothing
    local trigger t = CreateTrigger()
    call Print("main")
    call TimerStart(CreateTimer(), 0.05, false, function sleeper)
    call TimerStart(CreateTimer(), 0.1, true, function tick)
    call TriggerAddCondition(t, Condition(function check))
    call TriggerAddAction(t, function action_a)
    call TriggerAddAction(t, function action_b)
    call TriggerExecute(t)
    call TriggerRegisterTimerEvent(t, 0.15, false)
endfunction
"#,
        0.25,
        1000,
    );
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert_eq!(
        stats.output,
        vec![
            "main",
            "action-a",
            "action-b",
            "sleeper-start",
            "sleeper-wake",
            "tick 0",
            "condition",
            "action-a",
            "action-b",
            "tick 1"
        ]
    );
    assert!(
        stats.time >= 0.2 && stats.time <= 0.25,
        "time {}",
        stats.time
    );
    assert_eq!(stats.events, 5);
}

#[test]
fn execute_func_and_sleeping_trigger_actions() {
    let stats = run(
        r#"
function helper takes nothing returns nothing
    call Print("helper")
endfunction
function action takes nothing returns nothing
    call Print("action-1")
    call TriggerSleepAction(0.1)
    call Print("action-2")
endfunction
function main takes nothing returns nothing
    local trigger t = CreateTrigger()
    call ExecuteFunc("helper")
    call Print("after-execute")
    call TriggerAddAction(t, function action)
    call TriggerExecute(t)
    call Print("after-trigger")
endfunction
"#,
        0.2,
        1000,
    );
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert_eq!(
        stats.output,
        vec![
            "helper",
            "after-execute",
            "action-1",
            "after-trigger",
            "action-2"
        ]
    );
}

#[test]
fn runtime_errors_adapter_errors_and_load_failures() {
    let stats = run(
        r#"
function main takes nothing returns nothing
    call Print(I2S(1 / 0))
endfunction
"#,
        0.0,
        100,
    );
    assert!(
        stats
            .runtime_errors
            .iter()
            .any(|message| message.contains("division by zero")),
        "{:?}",
        stats.runtime_errors
    );

    let stats = run(
        r#"
function main takes nothing returns nothing
    local integer i = 0
    loop
        set i = i + 1
    endloop
endfunction
"#,
        0.0,
        100,
    );
    assert!(
        stats
            .runtime_errors
            .iter()
            .any(|message| message.contains("operation limit")),
        "{:?}",
        stats.runtime_errors
    );

    let source = SourceFile::new(
        "missing-native.j",
        "native Missing takes nothing returns nothing\nfunction main takes nothing returns nothing\n    call Missing()\nendfunction\n",
    );
    match Engine::load(std::slice::from_ref(&source), true) {
        Err(LoadError::Load(message)) => {
            assert!(message.contains("has no implementation"), "{message}")
        }
        other => panic!("expected missing native, got {:?}", other.map(|_| ())),
    }
    let stats = run_sources(&[source], None, 0.0, 100, false).expect("non-strict load");
    assert_eq!(stats.stub_calls, vec![("Missing".to_owned(), 1)]);

    let parse_error = Engine::load(
        &[SourceFile::new(
            "broken.j",
            "function main takes nothing returns nothing\n",
        )],
        false,
    )
    .unwrap_err();
    assert!(matches!(parse_error, LoadError::Parse { ref file, .. } if file == "broken.j"));

    let check_error = Engine::load(
        &[SourceFile::new(
            "bad-types.j",
            "globals\n integer x = true\nendglobals\nfunction main takes nothing returns nothing\nendfunction\n",
        )],
        false,
    )
    .unwrap_err();
    assert!(matches!(check_error, LoadError::Check { .. }));
}

#[test]
fn custom_natives_can_be_registered_and_override_builtins() {
    let script = SourceFile::new(
        "custom.j",
        r#"
native AddMul takes integer a, integer b, integer c returns integer
function main takes nothing returns nothing
    call Print(I2S(AddMul(2, 3, 4)))
endfunction
"#,
    );
    let sources = [SourceFile::new("<core>", CORE), script];
    let mut engine = Engine::load_with_natives(&sources, true, |_host, natives| {
        natives.register(
            "native AddMul takes integer a, integer b, integer c returns integer",
            Rc::new(|_vm, args| {
                let (Value::Integer(a), Value::Integer(b), Value::Integer(c)) =
                    (&args[0], &args[1], &args[2])
                else {
                    unreachable!()
                };
                Ok(Some(Value::Integer(a + b * c)))
            }),
        );
    })
    .expect("custom native satisfies strict load");
    let stats = engine.run_entry(None, 0.0, 100).expect("run custom native");
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert_eq!(stats.output, vec!["14"]);
    assert!(stats.stub_calls.is_empty());

    // A custom registration may also replace a built-in host implementation.
    let captured = Rc::new(RefCell::new(Vec::new()));
    let sink = captured.clone();
    let script = SourceFile::new(
        "override.j",
        "function main takes nothing returns nothing\n call Print(\"overridden\")\nendfunction\n",
    );
    let sources = [SourceFile::new("<core>", CORE), script];
    let mut engine = Engine::load_with_natives(&sources, true, move |_host, natives| {
        natives.register(
            "native Print takes string s returns nothing",
            Rc::new(move |_vm, args| {
                if let Value::String(Some(text)) = &args[0] {
                    sink.borrow_mut().push(text.to_string());
                }
                Ok(None)
            }),
        );
    })
    .expect("override Print");
    let stats = engine.run_entry(None, 0.0, 100).expect("run override");
    assert!(
        stats.runtime_errors.is_empty(),
        "{:?}",
        stats.runtime_errors
    );
    assert!(
        stats.output.is_empty(),
        "default host output should be replaced"
    );
    assert_eq!(*captured.borrow(), vec!["overridden".to_owned()]);
}

#[test]
fn embedder_globals_callbacks_stats_and_block_comments() {
    let script = SourceFile::new(
        "embed.j",
        r#"
/* block comments are accepted for the SIM's JASS subset */
globals
    integer total = 1
    integer array values
endglobals

function Add takes integer n returns integer
    local integer unused = 99 // local initialisers are not `set` statements
    set total = total + n
    set values[1] = total
    set unused = unused + 1
    return total
endfunction

function main takes nothing returns nothing
    call Add(2)
    call Add(3)
endfunction
"#,
    );
    let sources = [SourceFile::new("<core>", CORE), script];
    let mut engine = Engine::load(&sources, false).expect("load");

    // Embedders can call functions by name or checked index with arguments.
    let index = engine
        .vm()
        .program()
        .function_index("Add")
        .expect("Add index");
    assert_eq!(
        engine.call_index(index, vec![Value::Integer(2)]).unwrap(),
        Some(Value::Integer(3))
    );
    assert_eq!(
        engine.call_name("Add", vec![Value::Integer(3)]).unwrap(),
        Some(Value::Integer(6))
    );
    assert_eq!(engine.global("total"), Some(&Value::Integer(6)));
    assert_eq!(engine.get_array("values", 1).unwrap(), Value::Integer(6));
    assert_eq!(engine.get_array("values", 2).unwrap(), Value::Integer(0));

    // Host writes and arrays round-trip through the checked global type.
    engine.set_global("total", Value::Integer(10)).unwrap();
    engine.set_array("values", 2, Value::Integer(20)).unwrap();
    assert_eq!(engine.global("total"), Some(&Value::Integer(10)));
    assert_eq!(engine.get_array("values", 2).unwrap(), Value::Integer(20));

    // Stats count only executed set/call statements, not local initialisers.
    assert_eq!(engine.vm().assignments, 6);
    assert_eq!(engine.vm().statement_calls, 0);
    engine.call_name("main", vec![]).unwrap();
    assert_eq!(engine.vm().assignments, 12);
    assert_eq!(engine.vm().statement_calls, 2);
    assert_eq!(engine.global("total"), Some(&Value::Integer(15)));
}

#[test]
fn pure_common_natives_are_built_into_vm() {
    let prelude = r#"
type unitstate extends handle
native I2S takes integer i returns string
native R2S takes real r returns string
native StringLength takes string s returns integer
native SubString takes string source, integer start, integer stop returns string
native StringCase takes string source, boolean upper returns string
native StringHash takes string s returns integer
native UnitId2String takes integer unitId returns string
native ConvertUnitState takes integer i returns unitstate
native GetHandleId takes handle h returns integer
native Sin takes real radians returns real
native SquareRoot takes real x returns real
"#;
    let script = r#"
function text takes nothing returns string
    return I2S(-7) + "|" + R2S(2.5) + "|" + R2S(2.0) + "|" + I2S(StringLength("abcdef")) + "|" + SubString("abcdef", 1, 4) + "|" + StringCase("AbC", false) + "|" + I2S(StringHash("abc")) + "|" + UnitId2String('hfoo')
endfunction
function handle_id takes nothing returns integer
    return GetHandleId(ConvertUnitState(7))
endfunction
function math takes nothing returns real
    return Sin(0.0) + SquareRoot(9.0)
endfunction
"#;
    let sources = [
        SourceFile::new("<common>", prelude),
        SourceFile::new("<test>", script),
    ];
    // No Lua hook is installed here: these functions can only work if the VM
    // itself provides the common.j implementations.
    let mut engine = Engine::load_with_natives(&sources, false, |_host, natives| {
        jass_vm::common::register_pure_natives(natives);
    })
    .expect("load pure common");
    assert_eq!(
        engine.call_name("text", vec![]).unwrap(),
        Some(Value::string("-7|2.500|2.000|6|bcd|abc|96354|hfoo"))
    );
    assert_eq!(
        engine.call_name("handle_id", vec![]).unwrap(),
        Some(Value::Integer(7))
    );
    let Some(Value::Real(bits)) = engine.call_name("math", vec![]).unwrap() else {
        panic!("math should return a real");
    };
    assert!((f32::from_bits(bits) - 3.0).abs() < 0.001);
}

#[test]
fn built_in_common_prelude_supplies_types_natives_and_constants() {
    let prelude = jass_vm::common::COMMON_PRELUDE;
    assert!(prelude.contains("type unit extends widget"));
    assert!(prelude.contains("native I2S takes integer p0 returns string"));
    assert!(
        prelude.contains("constant playerstate PLAYER_STATE_RESOURCE_GOLD = ConvertPlayerState(1)")
    );
    let script = r#"
function text takes nothing returns string
    return I2S(42) + "|" + SubString("abcdef", 1, 4)
endfunction
function gold takes nothing returns integer
    return GetHandleId(PLAYER_STATE_RESOURCE_GOLD)
endfunction
"#;
    let sources = [
        SourceFile::new("<common>", prelude),
        SourceFile::new("<test>", script),
    ];
    // The user supplied no prelude at all: types, native declarations and
    // enum constants all come from the VM's embedded common.j.
    let mut engine = Engine::load_with_natives(&sources, false, |_host, natives| {
        jass_vm::common::register_pure_natives(natives);
    })
    .expect("load built-in common prelude");
    assert_eq!(
        engine.call_name("text", vec![]).unwrap(),
        Some(Value::string("42|bcd"))
    );
    assert_eq!(
        engine.call_name("gold", vec![]).unwrap(),
        Some(Value::Integer(1))
    );
}

#[test]
fn check_only_validates_against_common_and_reports_code_errors() {
    let report = jass_vm::check_with_common(
        "",
        "function ok takes nothing returns string\n    return I2S(42)\nendfunction\n",
    )
    .expect("common.j-only script should check");
    assert_eq!(report.files, 2);
    assert!(report.functions >= 1);
    assert_eq!(report.globals, 426);

    let unknown = jass_vm::check_with_common(
        "",
        "function bad takes nothing returns nothing\n    call NoSuchFunction()\nendfunction\n",
    )
    .expect_err("unknown function must fail the static check");
    assert_eq!(unknown[0].file, "war3map.j");
    assert_eq!(unknown[0].line, 2);
    assert!(
        unknown[0]
            .message
            .contains("unknown function 'NoSuchFunction'")
    );

    let wrong_type = jass_vm::check_with_common(
        "",
        "function bad takes nothing returns nothing\n    call I2S(\"text\")\nendfunction\n",
    )
    .expect_err("wrong argument type must fail the static check");
    assert_eq!(wrong_type[0].file, "war3map.j");
    assert!(wrong_type[0].message.contains("argument"));
    assert!(wrong_type[0].message.contains("integer"));

    let syntax = jass_vm::check_with_common("", "function bad takes nothing returns nothing\n")
        .expect_err("syntax error must fail the static check");
    assert_eq!(syntax[0].file, "war3map.j");
    assert!(syntax[0].line >= 1);
}

#[test]
fn core_engine_loads_common_j_and_pure_functions_without_lua() {
    let script = r#"
function text takes nothing returns string
    return I2S(StringLength("héllo")) + "|" + R2S(S2R("0.1")) + "|" + I2S(S2I("  +42abc")) + "|" + SubString("abcdef", 4, 2) + "|" + I2S(StringHash("abc"))
endfunction
"#;
    let sources = [SourceFile::new("test.j", script)];
    let mut engine =
        Engine::load_with_common(&sources, false).expect("engine should embed common.j");
    assert_eq!(
        engine.call_name("text", vec![]).unwrap(),
        Some(Value::string("6|0.100|42|ef|96354"))
    );
}
