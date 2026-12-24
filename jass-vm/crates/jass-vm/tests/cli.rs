use std::process::Command;

fn binary() -> &'static str {
    env!("CARGO_BIN_EXE_jass-vm")
}

#[test]
fn cli_runs_bundled_examples_and_reports_exit_codes() {
    let output = Command::new(binary())
        .current_dir(concat!(env!("CARGO_MANIFEST_DIR"), "/../.."))
        .args(["examples/hello.j", "--time", "1"])
        .output()
        .expect("run hello");
    assert!(output.status.success(), "{output:?}");
    let stdout = String::from_utf8_lossy(&output.stdout);
    for expected in [
        "Hello from JASS",
        "fib(10) = 55",
        "1 / 3 = 0.333",
        "upper = MIXEDCASE",
        "after sleep",
        "timer fired",
    ] {
        assert!(stdout.contains(expected), "{stdout}");
    }

    let output = Command::new(binary())
        .current_dir(concat!(env!("CARGO_MANIFEST_DIR"), "/../.."))
        .args(["examples/triggers.j", "--time", "1"])
        .output()
        .expect("run triggers");
    assert!(output.status.success(), "{output:?}");
    let stdout = String::from_utf8_lossy(&output.stdout);
    assert!(stdout.contains("condition"), "{stdout}");
    assert!(stdout.contains("trigger action"), "{stdout}");
}

#[test]
fn cli_validation_and_strict_natives() {
    let dir = std::env::temp_dir().join("jass-vm-cli-test");
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).expect("temp dir");
    let good = dir.join("good.j");
    std::fs::write(
        &good,
        "native Nope takes nothing returns nothing\nfunction main takes nothing returns nothing\n    call Nope()\nendfunction\n",
    )
    .expect("write");

    let output = Command::new(binary())
        .args(["--no-core", "--parse-only", good.to_str().unwrap()])
        .output()
        .expect("parse");
    assert!(output.status.success(), "{output:?}");

    let output = Command::new(binary())
        .args(["--no-core", "--check", good.to_str().unwrap()])
        .output()
        .expect("check");
    assert!(output.status.success(), "{output:?}");
    assert!(String::from_utf8_lossy(&output.stdout).contains("checked 1 file(s) OK"));

    let output = Command::new(binary())
        .args(["--no-core", "--strict-natives", good.to_str().unwrap()])
        .output()
        .expect("strict");
    assert!(!output.status.success());
    assert!(String::from_utf8_lossy(&output.stderr).contains("has no implementation"));

    let output = Command::new(binary())
        .args(["--no-core", good.to_str().unwrap()])
        .output()
        .expect("stub run");
    assert!(output.status.success(), "{output:?}");
    let stdout = String::from_utf8_lossy(&output.stdout);
    assert!(stdout.contains("Nope x1"), "{stdout}");

    let bad = dir.join("bad.j");
    std::fs::write(&bad, "function main takes nothing returns nothing\n").expect("write");
    let output = Command::new(binary())
        .args(["--no-core", "--parse-only", bad.to_str().unwrap()])
        .output()
        .expect("bad parse");
    assert_eq!(output.status.code(), Some(1));
    assert!(String::from_utf8_lossy(&output.stderr).contains("bad.j"));

    let _ = std::fs::remove_dir_all(&dir);
}

#[test]
fn cli_checks_lua_syntax_and_detects_errors() {
    let dir = std::env::temp_dir().join("jass-vm-lua-cli-test");
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(dir.join("nested")).expect("temp dir");
    let good = dir.join("good.lua");
    std::fs::write(
        &good,
        "local function add(a, b)\n  return a + b\nend\nprint(add(1, 2))\n",
    )
    .expect("write good");
    std::fs::write(
        dir.join("nested").join("ok.lua"),
        "local t = { a = 1, [\"b\"] = 2 }\nfor k, v in pairs(t) do print(k, v) end\n",
    )
    .expect("write nested");

    let output = Command::new(binary())
        .args(["lua-check", dir.to_str().unwrap()])
        .output()
        .expect("lua-check dir");
    assert!(output.status.success(), "{output:?}");
    assert!(String::from_utf8_lossy(&output.stdout).contains("checked 2 Lua file(s) OK"));

    let output = Command::new(binary())
        .args(["--check", good.to_str().unwrap()])
        .output()
        .expect("--check lua auto-detect");
    assert!(output.status.success(), "{output:?}");
    assert!(String::from_utf8_lossy(&output.stdout).contains("1 Lua file(s) OK"));

    let bad = dir.join("bad.lua");
    // An unresolved goto is rejected by Lua's compiler; this also confirms
    // the check really uses the bundled Lua runtime, not a regex/parser.
    std::fs::write(&bad, "goto missing\n").expect("write bad");
    let output = Command::new(binary())
        .args(["lua-check", dir.to_str().unwrap()])
        .output()
        .expect("lua-check error");
    assert_eq!(output.status.code(), Some(1));
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("bad.lua:"), "{stderr}");
    assert!(stderr.contains("no visible label 'missing'"), "{stderr}");

    let _ = std::fs::remove_dir_all(&dir);
}

#[test]
fn cli_default_check_uses_builtin_common_j() {
    let dir = std::env::temp_dir().join("jass-vm-cli-common-default-test");
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).expect("temp dir");
    let good = dir.join("common_good.j");
    std::fs::write(
        &good,
        "function main takes nothing returns nothing\n    call Print(I2S(StringLength(\"abc\")))\nendfunction\n",
    )
    .expect("write good");
    let output = Command::new(binary())
        .args(["--check", good.to_str().unwrap()])
        .output()
        .expect("check common script");
    assert!(output.status.success(), "{output:?}");
    let stdout = String::from_utf8_lossy(&output.stdout);
    assert!(stdout.contains("checked 3 file(s) OK"), "{stdout}");

    let bad = dir.join("common_bad.j");
    std::fs::write(
        &bad,
        "function main takes nothing returns nothing\n    call NoSuchCommonFunction()\nendfunction\n",
    )
    .expect("write bad");
    let output = Command::new(binary())
        .args(["--check", bad.to_str().unwrap()])
        .output()
        .expect("check bad common script");
    assert_eq!(output.status.code(), Some(1));
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(
        stderr.contains("unknown function 'NoSuchCommonFunction'"),
        "{stderr}"
    );
    let _ = std::fs::remove_dir_all(&dir);
}
