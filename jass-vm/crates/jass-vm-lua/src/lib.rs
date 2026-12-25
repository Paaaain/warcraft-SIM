#![allow(unsafe_code)]
// The module is called by Lua's C loader with a valid lua_State, and keys in
// the small hand-written FFI layer are intentionally byte slices with NUL.
#![allow(clippy::manual_c_str_literals)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

//! Lua 5.3 C-module entry points for the Rust JASS virtual machine.
//!
//! Build for the 32-bit Windows Lua:
//! `cargo build --release -p jass-vm-lua --target i686-pc-windows-msvc`
//! and load the resulting `jass_vm.dll` with `require 'jass_vm'`.

mod bridge;
mod ffi;

use std::ffi::{CString, c_char, c_int, c_void};
use std::mem::size_of;
use std::ptr;

use bridge::{Bridge, CacheValue, HashtableEntry, HashtableMeta, HashtableValue};
use ffi::*;

const LUA_UPVALUE1: c_int = LUA_REGISTRYINDEX - 1;

unsafe fn get_bridge<'a>(state: *mut c_void) -> Option<&'a mut Bridge> {
    let storage = unsafe { lua_touserdata(state, 1) } as *mut *mut Bridge;
    if storage.is_null() {
        return None;
    }
    let pointer = unsafe { *storage };
    if pointer.is_null() {
        None
    } else {
        Some(unsafe { &mut *pointer })
    }
}

unsafe fn push_error(state: *mut c_void, message: &str) -> c_int {
    unsafe {
        lua_pushnil(state);
        push_str(state, message);
    }
    2
}

unsafe extern "C" fn lua_vm_gc(state: *mut c_void) -> c_int {
    let storage = unsafe { lua_touserdata(state, 1) } as *mut *mut Bridge;
    if !storage.is_null() {
        let pointer = unsafe { *storage };
        if !pointer.is_null() {
            unsafe {
                *storage = ptr::null_mut();
                drop(Box::from_raw(pointer));
            }
        }
    }
    0
}

unsafe extern "C" fn lua_new(state: *mut c_void) -> c_int {
    unsafe {
        lua_pushvalue(state, LUA_UPVALUE1);
        let module_copy = lua_gettop(state);
        let userdata = lua_newuserdata(state, size_of::<*mut Bridge>());
        let userdata_index = lua_gettop(state);
        let bridge = Box::into_raw(Box::new(Bridge::new(state)));
        *(userdata as *mut *mut Bridge) = bridge;

        lua_createtable(state, 0, 2);
        let meta_index = lua_gettop(state);
        lua_pushcclosure(state, Some(lua_vm_gc), 0);
        lua_setfield(state, meta_index, b"__gc\0".as_ptr().cast::<c_char>());
        lua_pushvalue(state, module_copy);
        lua_setfield(state, meta_index, b"__index\0".as_ptr().cast::<c_char>());
        lua_pushvalue(state, meta_index);
        lua_setmetatable(state, userdata_index);
        lua_settop(state, userdata_index);
        1
    }
}

unsafe extern "C" fn lua_set_native_hook(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.set_hook(state) {
        Ok(()) => {
            unsafe { lua_pushboolean(state, 1) };
            1
        }
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe fn read_string_argument(
    state: *mut c_void,
    index: c_int,
    what: &str,
) -> Result<String, String> {
    if unsafe { lua_type(state, index) } != LUA_TSTRING {
        return Err(format!("{what} must be a string"));
    }
    unsafe { get_string(state, index) }.ok_or_else(|| format!("{what} must be a string"))
}

unsafe extern "C" fn lua_load(state: *mut c_void) -> c_int {
    let top = unsafe { lua_gettop(state) };
    let (prelude, script) = match top {
        2 => (
            String::new(),
            match unsafe { read_string_argument(state, 2, "script") } {
                Ok(value) => value,
                Err(message) => return unsafe { push_error(state, &message) },
            },
        ),
        3 => {
            let prelude = if unsafe { lua_type(state, 2) } == LUA_TNIL {
                String::new()
            } else {
                match unsafe { read_string_argument(state, 2, "prelude") } {
                    Ok(value) => value,
                    Err(message) => return unsafe { push_error(state, &message) },
                }
            };
            let script = match unsafe { read_string_argument(state, 3, "script") } {
                Ok(value) => value,
                Err(message) => return unsafe { push_error(state, &message) },
            };
            (prelude, script)
        }
        _ => return unsafe { push_error(state, "load expects (script) or (prelude, script)") },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.load(&prelude, &script) {
        Ok(()) => {
            unsafe { lua_pushboolean(state, 1) };
            1
        }
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe fn push_call_result(
    state: *mut c_void,
    result: Result<Option<jass_vm::Value>, String>,
) -> c_int {
    match result {
        Ok(Some(value)) => {
            crate::bridge::push_value(state, &value);
            1
        }
        Ok(None) => {
            unsafe { lua_pushnil(state) };
            1
        }
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe extern "C" fn lua_call_name(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "function name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let result = bridge.call_name(state, &name);
    unsafe { push_call_result(state, result) }
}

unsafe extern "C" fn lua_call_index(state: *mut c_void) -> c_int {
    let Some(index) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "function index must be an integer") };
    };
    if index < 0 {
        return unsafe { push_error(state, "function index must be non-negative") };
    }
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let result = bridge.call_index(state, index as usize);
    unsafe { push_call_result(state, result) }
}

unsafe extern "C" fn lua_get_global(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "global name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.push_global(state, &name) {
        Ok(()) => 1,
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe extern "C" fn lua_set_global(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "global name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.set_global(state, &name) {
        Ok(()) => {
            unsafe { lua_pushboolean(state, 1) };
            1
        }
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe fn read_index(state: *mut c_void, argument: c_int) -> Result<i32, String> {
    let value = unsafe { get_integer(state, argument) }
        .or_else(|| unsafe { get_number(state, argument) }.map(|v| v as i64))
        .ok_or_else(|| "array index must be an integer".to_string())?;
    i32::try_from(value).map_err(|_| "array index out of range".to_string())
}

unsafe extern "C" fn lua_get_array(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "array name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let index = match unsafe { read_index(state, 3) } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.get_array(state, &name, index) {
        Ok(()) => 1,
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe extern "C" fn lua_set_array(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "array name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let index = match unsafe { read_index(state, 3) } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.set_array(state, &name, index) {
        Ok(()) => {
            unsafe { lua_pushboolean(state, 1) };
            1
        }
        Err(message) => unsafe { push_error(state, &message) },
    }
}

unsafe extern "C" fn lua_globals(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_createtable(state, bridge.globals.len() as c_int, 0);
        let outer = lua_gettop(state);
        for (index, global) in bridge.globals.iter().enumerate() {
            lua_createtable(state, 0, 7);
            let table = lua_gettop(state);
            set_table_string(state, table, b"name\0", &global.name);
            set_table_string(state, table, b"type\0", &global.type_name);
            set_table_bool(state, table, b"array\0", global.array);
            set_table_bool(state, table, b"constant\0", global.constant);
            set_table_integer(state, table, b"line\0", i64::from(global.line));
            set_table_integer(state, table, b"script\0", global.script as i64);
            lua_rawseti(state, outer, (index + 1) as i64);
        }
    }
    1
}

unsafe extern "C" fn lua_functions(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_createtable(state, bridge.functions.len() as c_int, 0);
        let outer = lua_gettop(state);
        for (index, function) in bridge.functions.iter().enumerate() {
            lua_createtable(state, 0, 3);
            let table = lua_gettop(state);
            set_table_string(state, table, b"name\0", &function.name);
            set_table_integer(state, table, b"script\0", function.script as i64);
            lua_rawseti(state, outer, (index + 1) as i64);
        }
    }
    1
}

unsafe extern "C" fn lua_stats(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_createtable(state, 0, 5);
        let table = lua_gettop(state);
        if let Some(engine) = &bridge.engine {
            let vm = engine.vm();
            set_table_integer(state, table, b"assignments\0", vm.assignments as i64);
            set_table_integer(state, table, b"calls\0", vm.statement_calls as i64);
            set_table_integer(state, table, b"operations\0", vm.operations as i64);
            set_table_integer(state, table, b"array_size\0", vm.array_size() as i64);
        }
    }
    1
}

unsafe extern "C" fn lua_warnings(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let warnings = bridge.shared.warnings.borrow().clone();
    unsafe {
        lua_createtable(state, warnings.len() as c_int, 0);
        let table = lua_gettop(state);
        for (index, warning) in warnings.iter().enumerate() {
            push_str(state, warning);
            lua_rawseti(state, table, (index + 1) as i64);
        }
    }
    1
}

unsafe extern "C" fn lua_function_index(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "function name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let index = bridge
        .engine
        .as_ref()
        .and_then(|engine| engine.vm().program().function_index(&name));
    match index {
        Some(index) => {
            unsafe { lua_pushinteger(state, index as i64) };
            1
        }
        None => {
            unsafe { lua_pushnil(state) };
            1
        }
    }
}

unsafe extern "C" fn lua_handle_alloc(state: *mut c_void) -> c_int {
    let kind = match unsafe { read_string_argument(state, 2, "handle type") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let (id, sequence) = bridge.handles.alloc(&kind);
    unsafe {
        lua_pushinteger(state, i64::from(id));
        lua_pushinteger(state, sequence as i64);
    }
    2
}

unsafe extern "C" fn lua_handle_release(state: *mut c_void) -> c_int {
    let Some(id) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "handle id must be an integer") };
    };
    let Ok(id) = u32::try_from(id) else {
        return unsafe { push_error(state, "handle id out of range") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let released = bridge.handles.release(id);
    unsafe { lua_pushboolean(state, i32::from(released)) };
    1
}

unsafe extern "C" fn lua_handle_count(state: *mut c_void) -> c_int {
    let kind = match unsafe { read_string_argument(state, 2, "handle type") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, bridge.handles.count(&kind) as i64) };
    1
}

unsafe extern "C" fn lua_handle_stats(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let stats = bridge.handles.stats();
    unsafe {
        lua_createtable(state, 0, 6);
        let table = lua_gettop(state);
        set_table_integer(state, table, b"created\0", stats.created as i64);
        set_table_integer(state, table, b"destroyed\0", stats.destroyed as i64);
        set_table_integer(state, table, b"alive\0", stats.alive as i64);
        set_table_integer(state, table, b"next_id\0", i64::from(stats.next_id));
        set_table_integer(state, table, b"max_id\0", i64::from(stats.max_id));
        lua_createtable(state, 0, stats.counts.len() as c_int);
        let counts = lua_gettop(state);
        for (kind, count) in &stats.counts {
            let Ok(key) = CString::new(kind.as_str()) else {
                continue;
            };
            lua_pushinteger(state, *count as i64);
            lua_setfield(state, counts, key.as_ptr());
        }
        lua_setfield(state, table, b"counts\0".as_ptr().cast::<c_char>());
    }
    1
}

unsafe extern "C" fn lua_check(state: *mut c_void) -> c_int {
    let prelude = if unsafe { lua_type(state, 2) } == LUA_TNIL {
        String::new()
    } else {
        match unsafe { read_string_argument(state, 2, "extension prelude") } {
            Ok(value) => value,
            Err(message) => return unsafe { push_error(state, &message) },
        }
    };
    let script = match unsafe { read_string_argument(state, 3, "JASS script") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    match jass_vm::check_with_common(&prelude, &script) {
        Ok(report) => {
            unsafe {
                lua_pushboolean(state, 1);
                lua_createtable(state, 0, 3);
                let table = lua_gettop(state);
                set_table_integer(state, table, b"files\0", report.files as i64);
                set_table_integer(state, table, b"functions\0", report.functions as i64);
                set_table_integer(state, table, b"globals\0", report.globals as i64);
            }
            2
        }
        Err(errors) => {
            unsafe {
                lua_pushboolean(state, 0);
                lua_createtable(state, errors.len() as c_int, 0);
                let table = lua_gettop(state);
                for (index, error) in errors.iter().enumerate() {
                    lua_createtable(state, 0, 4);
                    let entry = lua_gettop(state);
                    push_str(state, &error.file);
                    lua_setfield(state, entry, b"file\0".as_ptr().cast::<c_char>());
                    set_table_integer(state, entry, b"line\0", i64::from(error.line));
                    set_table_integer(state, entry, b"column\0", i64::from(error.column));
                    push_str(state, &error.message);
                    lua_setfield(state, entry, b"message\0".as_ptr().cast::<c_char>());
                    lua_rawseti(state, table, (index + 1) as i64);
                }
            }
            2
        }
    }
}

unsafe extern "C" fn lua_rng_seed(state: *mut c_void) -> c_int {
    let seed = if unsafe { lua_type(state, 2) } == LUA_TNIL {
        None
    } else {
        match unsafe { get_integer(state, 2) } {
            Some(value) => Some(value),
            None => return unsafe { push_error(state, "RNG seed must be an integer") },
        }
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.seed_rng(seed);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_rng_next_int(state: *mut c_void) -> c_int {
    let Some(low) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "low bound must be an integer") };
    };
    let Some(high) = (unsafe { get_integer(state, 3) }) else {
        return unsafe { push_error(state, "high bound must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, bridge.shared.next_random_int(low, high)) };
    1
}

unsafe extern "C" fn lua_rng_next_real(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.next_random_real()) };
    1
}

unsafe extern "C" fn lua_game_get_speed(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, i64::from(bridge.shared.game_speed())) };
    1
}

unsafe extern "C" fn lua_game_set_speed(state: *mut c_void) -> c_int {
    let Some(speed) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game speed must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_game_speed(speed);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_difficulty(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, i64::from(bridge.shared.game_difficulty())) };
    1
}

unsafe extern "C" fn lua_game_set_difficulty(state: *mut c_void) -> c_int {
    let Some(difficulty) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game difficulty must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_game_difficulty(difficulty);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_paused(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushboolean(state, i32::from(bridge.shared.game_paused())) };
    1
}

unsafe extern "C" fn lua_game_set_paused(state: *mut c_void) -> c_int {
    let paused = unsafe { lua_toboolean(state, 2) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_game_paused(paused);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_ended(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushboolean(state, i32::from(bridge.shared.game_ended())) };
    1
}

unsafe extern "C" fn lua_game_set_ended(state: *mut c_void) -> c_int {
    let ended = unsafe { lua_toboolean(state, 2) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_game_ended(ended);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_type_supported(state: *mut c_void) -> c_int {
    let Some(game_type) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game type must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.is_game_type_supported(game_type as i32)),
        )
    };
    1
}

unsafe extern "C" fn lua_game_type_set(state: *mut c_void) -> c_int {
    let Some(game_type) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game type must be an integer") };
    };
    let supported = unsafe { lua_toboolean(state, 3) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge
        .shared
        .set_game_type_supported(game_type as i32, supported);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_time_of_day(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.time_of_day()) };
    1
}

unsafe extern "C" fn lua_game_set_time_of_day(state: *mut c_void) -> c_int {
    let Some(value) = (unsafe { get_number(state, 2) }) else {
        return unsafe { push_error(state, "time of day must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_time_of_day(value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_time_scale(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.time_scale()) };
    1
}

unsafe extern "C" fn lua_game_set_time_scale(state: *mut c_void) -> c_int {
    let Some(value) = (unsafe { get_number(state, 2) }) else {
        return unsafe { push_error(state, "time scale must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_time_scale(value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_tod_suspended(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushboolean(state, i32::from(bridge.shared.tod_suspended())) };
    1
}

unsafe extern "C" fn lua_game_set_tod_suspended(state: *mut c_void) -> c_int {
    let suspended = unsafe { lua_toboolean(state, 2) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_tod_suspended(suspended);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_tod_start(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.time_of_day_start()) };
    1
}

unsafe extern "C" fn lua_game_set_tod_start(state: *mut c_void) -> c_int {
    let Some(value) = (unsafe { get_number(state, 2) }) else {
        return unsafe { push_error(state, "time of day start must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_time_of_day_start(value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_game_time(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.game_time()) };
    1
}

unsafe extern "C" fn lua_game_set_game_time(state: *mut c_void) -> c_int {
    let Some(value) = (unsafe { get_number(state, 2) }) else {
        return unsafe { push_error(state, "game time must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_game_time(value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_get_day_length(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.day_length()) };
    1
}

unsafe extern "C" fn lua_game_set_day_length(state: *mut c_void) -> c_int {
    let Some(value) = (unsafe { get_number(state, 2) }) else {
        return unsafe { push_error(state, "day length must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_day_length(value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_set_game_state_hook(state: *mut c_void) -> c_int {
    if unsafe { lua_type(state, 2) } != LUA_TTABLE {
        return unsafe { push_error(state, "game-state hook box must be a table") };
    }
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let old = bridge.shared.game_state_hook_ref.replace(-1);
    if old >= 0 {
        unsafe { luaL_unref(state, LUA_REGISTRYINDEX, old) };
    }
    unsafe { lua_pushvalue(state, 2) };
    let reference = unsafe { luaL_ref(state, LUA_REGISTRYINDEX) };
    bridge.shared.game_state_hook_ref.set(reference);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_set_player_state_hook(state: *mut c_void) -> c_int {
    if unsafe { lua_type(state, 2) } != LUA_TTABLE {
        return unsafe { push_error(state, "player-state hook box must be a table") };
    }
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let old = bridge.shared.player_state_hook_ref.replace(-1);
    if old >= 0 {
        unsafe { luaL_unref(state, LUA_REGISTRYINDEX, old) };
    }
    unsafe { lua_pushvalue(state, 2) };
    let reference = unsafe { luaL_ref(state, LUA_REGISTRYINDEX) };
    bridge.shared.player_state_hook_ref.set(reference);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_state_get_int(state: *mut c_void) -> c_int {
    let Some(game_state) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game state must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, bridge.shared.int_game_state(game_state as i32)) };
    1
}

unsafe extern "C" fn lua_game_state_set_int(state: *mut c_void) -> c_int {
    let (Some(game_state), Some(value)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "game state and value must be integers") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_int_game_state(game_state as i32, value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_game_state_get_float(state: *mut c_void) -> c_int {
    let Some(game_state) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game state must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushnumber(state, bridge.shared.float_game_state(game_state as i32)) };
    1
}

unsafe extern "C" fn lua_game_state_set_float(state: *mut c_void) -> c_int {
    let Some(game_state) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "game state must be an integer") };
    };
    let Some(value) = (unsafe { get_number(state, 3) }) else {
        return unsafe { push_error(state, "game state value must be a number") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_float_game_state(game_state as i32, value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_pool_add(state: *mut c_void) -> c_int {
    let (Some(handle), Some(type_id), Some(weight)) = (
        unsafe { get_integer(state, 2) },
        unsafe { get_integer(state, 3) },
        unsafe { get_number(state, 4) },
    ) else {
        return unsafe { push_error(state, "pool add expects handle, integer type, real weight") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge
        .shared
        .pool_add(handle as u32, type_id as i32, weight);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_pool_remove(state: *mut c_void) -> c_int {
    let (Some(handle), Some(type_id)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "pool remove expects handle and integer type") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.pool_remove(handle as u32, type_id as i32)),
        )
    };
    1
}

unsafe extern "C" fn lua_pool_clear(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "pool handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.pool_clear(handle as u32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_pool_pick(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "pool handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.shared.pool_pick(handle as u32) {
        Some(type_id) => unsafe { lua_pushinteger(state, i64::from(type_id)) },
        None => unsafe { lua_pushnil(state) },
    }
    1
}

unsafe extern "C" fn lua_group_add(state: *mut c_void) -> c_int {
    let (Some(handle), Some(unit_id)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group add expects handle and unit id") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.group_add(handle as u32, unit_id as u32)),
        )
    };
    1
}

unsafe extern "C" fn lua_group_remove(state: *mut c_void) -> c_int {
    let (Some(handle), Some(unit_id)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group remove expects handle and unit id") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.group_remove(handle as u32, unit_id as u32)),
        )
    };
    1
}

unsafe extern "C" fn lua_group_clear(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "group handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.group_clear(handle as u32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_group_contains(state: *mut c_void) -> c_int {
    let (Some(handle), Some(unit_id)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group contains expects handle and unit id") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.group_contains(handle as u32, unit_id as u32)),
        )
    };
    1
}

unsafe extern "C" fn lua_group_set_member(state: *mut c_void) -> c_int {
    let (Some(handle), Some(unit_id)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group set expects handle and unit id") };
    };
    let member = unsafe { lua_toboolean(state, 4) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge
        .shared
        .group_set_member(handle as u32, unit_id as u32, member);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_group_list_len(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "group handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, bridge.shared.group_list_len(handle as u32) as i64) };
    1
}

unsafe extern "C" fn lua_group_list_get(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group list get expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.shared.group_list_get(handle as u32, index as usize) {
        Some(unit_id) => unsafe { lua_pushinteger(state, i64::from(unit_id)) },
        None => unsafe { lua_pushnil(state) },
    }
    1
}

unsafe extern "C" fn lua_group_list_set(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index), Some(unit_id)) = (
        unsafe { get_integer(state, 2) },
        unsafe { get_integer(state, 3) },
        unsafe { get_integer(state, 4) },
    ) else {
        return unsafe { push_error(state, "group list set expects handle, index and unit id") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .group_list_set(handle as u32, index as usize, unit_id as u32),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_group_list_remove(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "group list remove expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .group_list_remove(handle as u32, index as usize),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_player_set_index(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "player_set_index expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.set_player_index(handle as u32, index as i32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_region_clear(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "region handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.region_clear(handle as u32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_region_list_len(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "region handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushinteger(state, bridge.shared.region_list_len(handle as u32) as i64) };
    1
}

unsafe extern "C" fn lua_region_list_get(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "region list get expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let Some(rect) = bridge.shared.region_list_get(handle as u32, index as usize) else {
        unsafe { lua_pushnil(state) };
        return 1;
    };
    unsafe {
        lua_pushnumber(state, rect.minx);
        lua_pushnumber(state, rect.miny);
        lua_pushnumber(state, rect.maxx);
        lua_pushnumber(state, rect.maxy);
    }
    4
}

unsafe extern "C" fn lua_region_list_set(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "region list set expects handle and index") };
    };
    let (Some(minx), Some(miny), Some(maxx), Some(maxy)) = (
        unsafe { get_number(state, 4) },
        unsafe { get_number(state, 5) },
        unsafe { get_number(state, 6) },
        unsafe { get_number(state, 7) },
    ) else {
        return unsafe { push_error(state, "region list set expects four real coordinates") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.region_list_set(
                handle as u32,
                index as usize,
                bridge_region_rect(minx, miny, maxx, maxy),
            )),
        )
    };
    1
}

fn bridge_region_rect(minx: f64, miny: f64, maxx: f64, maxy: f64) -> bridge::RegionRect {
    bridge::RegionRect {
        minx,
        miny,
        maxx,
        maxy,
    }
}

unsafe extern "C" fn lua_region_list_remove(state: *mut c_void) -> c_int {
    let (Some(handle), Some(index)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "region list remove expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .region_list_remove(handle as u32, index as usize),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_region_contains(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "region handle must be an integer") };
    };
    let (Some(x), Some(y)) = (unsafe { get_number(state, 3) }, unsafe {
        get_number(state, 4)
    }) else {
        return unsafe { push_error(state, "region contains expects real x and y") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.region_contains(handle as u32, x, y)),
        )
    };
    1
}

unsafe extern "C" fn lua_rect_get_field(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "rect get expects handle and field index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushnumber(
            state,
            bridge
                .shared
                .rect_get_field(handle as u32, field as usize)
                .unwrap_or(0.0),
        )
    };
    1
}

unsafe extern "C" fn lua_rect_set_field(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "rect set expects handle and field index") };
    };
    let Some(value) = (unsafe { get_number(state, 4) }) else {
        return unsafe { push_error(state, "rect set expects a real value") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .rect_set_field(handle as u32, field as usize, value),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_location_get_field(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "location get expects handle and field index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushnumber(
            state,
            bridge
                .shared
                .location_get_field(handle as u32, field as usize)
                .unwrap_or(0.0),
        )
    };
    1
}

unsafe extern "C" fn lua_location_set_field(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "location set expects handle and field index") };
    };
    let Some(value) = (unsafe { get_number(state, 4) }) else {
        return unsafe { push_error(state, "location set expects a real value") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .location_set_field(handle as u32, field as usize, value),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_location_set_fields(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "location handle must be an integer") };
    };
    let (Some(x), Some(y), Some(z)) = (
        unsafe { get_number(state, 3) },
        unsafe { get_number(state, 4) },
        unsafe { get_number(state, 5) },
    ) else {
        return unsafe { push_error(state, "location set fields expects three real values") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.location_set_fields(handle as u32, x, y, z);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_td_init(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "timerdialog handle must be an integer") };
    };
    let Some(timer) = (unsafe { get_integer(state, 3) }) else {
        return unsafe { push_error(state, "timer id must be an integer") };
    };
    let title = match unsafe { read_string_argument(state, 4, "timerdialog title") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge
        .shared
        .timerdialog_init(handle as u32, timer as u32, &title);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_td_get_timer(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "timerdialog handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushinteger(
            state,
            i64::from(bridge.shared.timerdialog_timer(handle as u32).unwrap_or(0)),
        )
    };
    1
}

unsafe extern "C" fn lua_td_set_timer(state: *mut c_void) -> c_int {
    let (Some(handle), Some(timer)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog set timer expects handle and timer id") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .set_timerdialog_timer(handle as u32, timer as u32),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_td_get_title(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "timerdialog handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let title = bridge
        .shared
        .timerdialog_title(handle as u32)
        .unwrap_or_default();
    unsafe { push_str(state, &title) };
    1
}

unsafe extern "C" fn lua_td_set_title(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "timerdialog handle must be an integer") };
    };
    let title = match unsafe { read_string_argument(state, 3, "timerdialog title") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.set_timerdialog_title(handle as u32, title)),
        )
    };
    1
}

unsafe extern "C" fn lua_td_get_color(state: *mut c_void) -> c_int {
    let (Some(handle), Some(which)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog get color expects handle and index") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let Some(color) = bridge
        .shared
        .timerdialog_color(handle as u32, which as usize)
    else {
        unsafe { lua_pushnil(state) };
        return 1;
    };
    unsafe {
        lua_pushinteger(state, i64::from(color[0]));
        lua_pushinteger(state, i64::from(color[1]));
        lua_pushinteger(state, i64::from(color[2]));
        lua_pushinteger(state, i64::from(color[3]));
    }
    4
}

unsafe extern "C" fn lua_td_set_color(state: *mut c_void) -> c_int {
    let (Some(handle), Some(which)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog set color expects handle and index") };
    };
    let (Some(red), Some(green), Some(blue), Some(alpha)) = (
        unsafe { get_integer(state, 4) },
        unsafe { get_integer(state, 5) },
        unsafe { get_integer(state, 6) },
        unsafe { get_integer(state, 7) },
    ) else {
        return unsafe { push_error(state, "timerdialog set color expects four integers") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.set_timerdialog_color(
                handle as u32,
                which as usize,
                [red as i32, green as i32, blue as i32, alpha as i32],
            )),
        )
    };
    1
}

unsafe extern "C" fn lua_td_get_number(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog get number expects handle and field") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushnumber(
            state,
            bridge
                .shared
                .timerdialog_number(handle as u32, field as usize)
                .unwrap_or(0.0),
        )
    };
    1
}

unsafe extern "C" fn lua_td_set_number(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog set number expects handle and field") };
    };
    let Some(value) = (unsafe { get_number(state, 4) }) else {
        return unsafe { push_error(state, "timerdialog set number expects a real value") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .set_timerdialog_number(handle as u32, field as usize, value),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_td_get_bool(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog get bool expects handle and field") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .timerdialog_bool(handle as u32, field as usize)
                    .unwrap_or(false),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_td_set_bool(state: *mut c_void) -> c_int {
    let (Some(handle), Some(field)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "timerdialog set bool expects handle and field") };
    };
    let value = unsafe { lua_toboolean(state, 4) } != 0;
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(
                bridge
                    .shared
                    .set_timerdialog_bool(handle as u32, field as usize, value),
            ),
        )
    };
    1
}

unsafe extern "C" fn lua_obj_set_field(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "object handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "object field key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match unsafe { lua_type(state, 4) } {
        LUA_TNIL => {
            bridge.shared.clear_object_field(handle as u32, &key);
        }
        LUA_TBOOLEAN => {
            bridge.shared.set_object_bool(
                handle as u32,
                &key,
                unsafe { lua_toboolean(state, 4) } != 0,
            );
        }
        LUA_TSTRING => {
            let value = unsafe { get_string(state, 4) }.unwrap_or_default();
            bridge.shared.set_object_str(handle as u32, &key, &value);
        }
        LUA_TNUMBER => {
            if let Some(value) = unsafe { get_integer(state, 4) } {
                bridge.shared.set_object_int(handle as u32, &key, value);
            } else if let Some(value) = unsafe { get_number(state, 4) } {
                bridge.shared.set_object_real(handle as u32, &key, value);
            } else {
                bridge.shared.set_object_int(handle as u32, &key, 0);
            }
        }
        _ => return unsafe { push_error(state, "object field value must be scalar") },
    }
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_obj_get_field(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "object handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "object field key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.shared.object_field(handle as u32, &key) {
        Some(bridge::FieldValue::Bool(value)) => unsafe {
            lua_pushboolean(state, i32::from(value))
        },
        Some(bridge::FieldValue::Int(value)) => unsafe { lua_pushinteger(state, value) },
        Some(bridge::FieldValue::Real(value)) => unsafe { lua_pushnumber(state, value) },
        Some(bridge::FieldValue::Str(value)) => unsafe { push_str(state, &value) },
        None => unsafe { lua_pushnil(state) },
    }
    1
}

unsafe extern "C" fn lua_obj_clear_prefix(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "object handle must be an integer") };
    };
    let prefix = match unsafe { read_string_argument(state, 3, "object field prefix") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.clear_object_prefix(handle as u32, &prefix);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe fn push_lb_color(state: *mut c_void, color: bridge::LbColor) {
    unsafe {
        lua_createtable(state, 0, 4);
        let table = lua_gettop(state);
        set_table_integer(state, table, b"r\0", i64::from(color.r));
        set_table_integer(state, table, b"g\0", i64::from(color.g));
        set_table_integer(state, table, b"b\0", i64::from(color.b));
        set_table_integer(state, table, b"a\0", i64::from(color.a));
    }
}

unsafe extern "C" fn lua_lb_op(state: *mut c_void) -> c_int {
    let op = match unsafe { read_string_argument(state, 2, "leaderboard operation") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(handle) = (unsafe { get_integer(state, 3) }) else {
        return unsafe { push_error(state, "leaderboard handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let shared = &bridge.shared;
    let handle = handle as u32;
    let color_at = |start: c_int| bridge::LbColor {
        r: unsafe { get_integer(state, start) }.unwrap_or(0) as i32,
        g: unsafe { get_integer(state, start + 1) }.unwrap_or(0) as i32,
        b: unsafe { get_integer(state, start + 2) }.unwrap_or(0) as i32,
        a: unsafe { get_integer(state, start + 3) }.unwrap_or(0) as i32,
    };
    match op.as_str() {
        "init" => shared.leaderboard_init(handle),
        "add" => {
            let label = unsafe { get_string(state, 4) }.unwrap_or_default();
            let value = unsafe { get_integer(state, 5) }.unwrap_or(0);
            let player_id = unsafe { get_integer(state, 6) }
                .map(|id| if id < 0 { None } else { Some(id as i32) })
                .unwrap_or(None);
            shared.leaderboard_add(handle, label, value, player_id);
        }
        "remove" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            shared.leaderboard_remove(handle, index);
        }
        "remove_player" => {
            let pid = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            shared.leaderboard_remove_player(handle, pid as i32);
        }
        "clear" => shared.leaderboard_clear(handle),
        "sort" => {
            let key = unsafe { get_integer(state, 4) }.unwrap_or(0) as u8;
            let ascending = unsafe { lua_toboolean(state, 5) } != 0;
            shared.leaderboard_sort(handle, key, ascending);
        }
        "set_item_label" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            let label = unsafe { get_string(state, 5) }.unwrap_or_default();
            shared.leaderboard_set_item_label(handle, index, label);
        }
        "set_item_label_color" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            shared.leaderboard_set_item_label_color(handle, index, color_at(5));
        }
        "set_item_value" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            let value = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.leaderboard_set_item_value(handle, index, value);
        }
        "set_item_value_color" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            shared.leaderboard_set_item_value_color(handle, index, color_at(5));
        }
        "set_item_style" => {
            let index = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            let style = bridge::LbItemStyle {
                label: unsafe { lua_toboolean(state, 5) } != 0,
                value: unsafe { lua_toboolean(state, 6) } != 0,
                icon: unsafe { lua_toboolean(state, 7) } != 0,
            };
            shared.leaderboard_set_item_style(handle, index, style);
        }
        "set_label" => {
            let label = unsafe { get_string(state, 4) }.unwrap_or_default();
            shared.leaderboard_set_label(handle, label);
        }
        "set_label_color" => shared.leaderboard_set_label_color(handle, color_at(4)),
        "set_value_color" => shared.leaderboard_set_value_color(handle, color_at(4)),
        "set_style" => {
            let style = bridge::LbLabelStyle {
                label: unsafe { lua_toboolean(state, 4) } != 0,
                names: unsafe { lua_toboolean(state, 5) } != 0,
                values: unsafe { lua_toboolean(state, 6) } != 0,
                icons: unsafe { lua_toboolean(state, 7) } != 0,
            };
            shared.leaderboard_set_style(handle, style);
        }
        "display" => {
            let shown = unsafe { lua_toboolean(state, 4) } != 0;
            shared.leaderboard_display(handle, shown);
        }
        "set_size" => {
            let size = unsafe { get_integer(state, 4) }.unwrap_or(0);
            shared.leaderboard_set_size(handle, size);
        }
        "is_displayed" => {
            unsafe { lua_pushboolean(state, i32::from(shared.leaderboard_shown(handle))) };
            return 1;
        }
        "item_count" => {
            unsafe { lua_pushinteger(state, shared.leaderboard_item_count(handle)) };
            return 1;
        }
        "get_label" => {
            unsafe { push_str(state, &shared.leaderboard_label(handle)) };
            return 1;
        }
        "player_index" => {
            let pid = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            unsafe { lua_pushinteger(state, shared.leaderboard_player_index(handle, pid as i32)) };
            return 1;
        }
        "has_player" => {
            let pid = unsafe { get_integer(state, 4) }.unwrap_or(-1);
            unsafe {
                lua_pushboolean(
                    state,
                    i32::from(shared.leaderboard_has_player(handle, pid as i32)),
                )
            };
            return 1;
        }
        _ => return unsafe { push_error(state, &format!("unknown leaderboard op: {op}")) },
    }
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_lb_snapshot(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "leaderboard handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let handle = handle as u32;
    if bridge.shared.leaderboard_snapshot(handle).is_none() {
        bridge.shared.leaderboard_init(handle);
    }
    let Some(snapshot) = bridge.shared.leaderboard_snapshot(handle) else {
        unsafe { lua_pushnil(state) };
        return 1;
    };
    unsafe {
        lua_createtable(state, 0, 7);
        let table = lua_gettop(state);
        set_table_string(state, table, b"label\0", &snapshot.label);
        set_table_bool(state, table, b"shown\0", snapshot.shown);
        set_table_integer(state, table, b"size\0", snapshot.size);
        push_lb_color(state, snapshot.label_color);
        lua_setfield(state, table, b"label_color\0".as_ptr().cast::<c_char>());
        push_lb_color(state, snapshot.value_color);
        lua_setfield(state, table, b"value_color\0".as_ptr().cast::<c_char>());
        lua_createtable(state, 0, 4);
        let style = lua_gettop(state);
        set_table_bool(state, style, b"label\0", snapshot.style.label);
        set_table_bool(state, style, b"names\0", snapshot.style.names);
        set_table_bool(state, style, b"values\0", snapshot.style.values);
        set_table_bool(state, style, b"icons\0", snapshot.style.icons);
        lua_setfield(state, table, b"style\0".as_ptr().cast::<c_char>());
        lua_createtable(state, snapshot.items.len() as c_int, 0);
        let items = lua_gettop(state);
        for (index, item) in snapshot.items.iter().enumerate() {
            lua_createtable(state, 0, 8);
            let entry = lua_gettop(state);
            set_table_string(state, entry, b"label\0", &item.label);
            set_table_integer(state, entry, b"value\0", item.value);
            if let Some(player_id) = item.player_id {
                set_table_integer(state, entry, b"player_id\0", i64::from(player_id));
            }
            push_lb_color(state, item.label_color);
            lua_setfield(state, entry, b"label_color\0".as_ptr().cast::<c_char>());
            push_lb_color(state, item.value_color);
            lua_setfield(state, entry, b"value_color\0".as_ptr().cast::<c_char>());
            lua_createtable(state, 0, 3);
            let item_style = lua_gettop(state);
            set_table_bool(state, item_style, b"label\0", item.style.label);
            set_table_bool(state, item_style, b"value\0", item.style.value);
            set_table_bool(state, item_style, b"icon\0", item.style.icon);
            lua_setfield(state, entry, b"style\0".as_ptr().cast::<c_char>());
            lua_rawseti(state, items, (index + 1) as i64);
        }
        lua_setfield(state, table, b"items\0".as_ptr().cast::<c_char>());
    }
    1
}

unsafe fn set_table_number(state: *mut c_void, table: c_int, key: &[u8], value: f64) {
    unsafe {
        lua_pushnumber(state, value);
        lua_setfield(state, table, key.as_ptr().cast::<c_char>());
    }
}

unsafe extern "C" fn lua_mb_op(state: *mut c_void) -> c_int {
    let op = match unsafe { read_string_argument(state, 2, "multiboard operation") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(handle) = (unsafe { get_integer(state, 3) }) else {
        return unsafe { push_error(state, "multiboard handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let shared = &bridge.shared;
    let handle = handle as u32;
    let color_at = |start: c_int| bridge::LbColor {
        r: unsafe { get_integer(state, start) }.unwrap_or(0) as i32,
        g: unsafe { get_integer(state, start + 1) }.unwrap_or(0) as i32,
        b: unsafe { get_integer(state, start + 2) }.unwrap_or(0) as i32,
        a: unsafe { get_integer(state, start + 3) }.unwrap_or(0) as i32,
    };
    match op.as_str() {
        "init" => shared.multiboard_init(handle),
        "set_title" => {
            shared
                .multiboard_set_title(handle, unsafe { get_string(state, 4) }.unwrap_or_default());
        }
        "set_title_color" => {
            shared.multiboard_set_title_color(handle, color_at(4));
        }
        "set_rows" => {
            shared.multiboard_set_rows(handle, unsafe { get_integer(state, 4) }.unwrap_or(0));
        }
        "set_cols" => {
            shared.multiboard_set_cols(handle, unsafe { get_integer(state, 4) }.unwrap_or(0));
        }
        "display" => {
            shared.multiboard_display(handle, unsafe { lua_toboolean(state, 4) } != 0);
        }
        "minimize" => {
            shared.multiboard_minimize(handle, unsafe { lua_toboolean(state, 4) } != 0);
        }
        "clear" => shared.multiboard_clear(handle),
        "clear_cells" => shared.multiboard_clear_cells(handle),
        "set_cell_value" => {
            let row = unsafe { get_integer(state, 4) }.unwrap_or(0);
            let col = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.multiboard_set_cell_value(
                handle,
                row,
                col,
                unsafe { get_string(state, 6) }.unwrap_or_default(),
            );
        }
        "set_cell_icon" => {
            let row = unsafe { get_integer(state, 4) }.unwrap_or(0);
            let col = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.multiboard_set_cell_icon(
                handle,
                row,
                col,
                unsafe { get_string(state, 6) }.unwrap_or_default(),
            );
        }
        "set_cell_width" => {
            let row = unsafe { get_integer(state, 4) }.unwrap_or(0);
            let col = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.multiboard_set_cell_width(
                handle,
                row,
                col,
                unsafe { get_number(state, 6) }.unwrap_or(0.0),
            );
        }
        "set_cell_style" => {
            let row = unsafe { get_integer(state, 4) }.unwrap_or(0);
            let col = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.multiboard_set_cell_style(
                handle,
                row,
                col,
                unsafe { lua_toboolean(state, 6) } != 0,
                unsafe { lua_toboolean(state, 7) } != 0,
            );
        }
        "set_cell_value_color" => {
            let row = unsafe { get_integer(state, 4) }.unwrap_or(0);
            let col = unsafe { get_integer(state, 5) }.unwrap_or(0);
            shared.multiboard_set_cell_value_color(handle, row, col, color_at(6));
        }
        "set_items_value" => {
            shared.multiboard_set_items_value(
                handle,
                unsafe { get_string(state, 4) }.unwrap_or_default(),
            );
        }
        "set_items_icon" => {
            shared.multiboard_set_items_icon(
                handle,
                unsafe { get_string(state, 4) }.unwrap_or_default(),
            );
        }
        "set_items_width" => {
            shared
                .multiboard_set_items_width(handle, unsafe { get_number(state, 4) }.unwrap_or(0.0));
        }
        "set_items_style" => {
            shared.multiboard_set_items_style(
                handle,
                unsafe { lua_toboolean(state, 4) } != 0,
                unsafe { lua_toboolean(state, 5) } != 0,
            );
        }
        "set_items_value_color" => {
            shared.multiboard_set_items_value_color(handle, color_at(4));
        }
        _ => return unsafe { push_error(state, &format!("unknown multiboard op: {op}")) },
    }
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_mb_snapshot(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "multiboard handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let handle = handle as u32;
    if bridge.shared.multiboard_snapshot(handle).is_none() {
        bridge.shared.multiboard_init(handle);
    }
    let Some(snapshot) = bridge.shared.multiboard_snapshot(handle) else {
        unsafe { lua_pushnil(state) };
        return 1;
    };
    unsafe {
        lua_createtable(state, 0, 6);
        let table = lua_gettop(state);
        set_table_string(state, table, b"title\0", &snapshot.title);
        set_table_integer(state, table, b"rows\0", snapshot.rows);
        set_table_integer(state, table, b"cols\0", snapshot.cols);
        set_table_bool(state, table, b"shown\0", snapshot.shown);
        set_table_bool(state, table, b"minimized\0", snapshot.minimized);
        push_lb_color(state, snapshot.title_color);
        lua_setfield(state, table, b"title_color\0".as_ptr().cast::<c_char>());
    }
    1
}

unsafe extern "C" fn lua_mb_get_cell(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "multiboard handle must be an integer") };
    };
    let Some(row) = (unsafe { get_integer(state, 3) }) else {
        return unsafe { push_error(state, "multiboard row must be an integer") };
    };
    let Some(col) = (unsafe { get_integer(state, 4) }) else {
        return unsafe { push_error(state, "multiboard column must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let cell = bridge.shared.multiboard_cell(handle as u32, row, col);
    unsafe {
        lua_createtable(state, 0, 6);
        let table = lua_gettop(state);
        set_table_string(state, table, b"value\0", &cell.value);
        set_table_string(state, table, b"icon\0", &cell.icon);
        set_table_number(state, table, b"width\0", cell.width);
        set_table_bool(state, table, b"show_value\0", cell.show_value);
        set_table_bool(state, table, b"show_icon\0", cell.show_icon);
        push_lb_color(state, cell.value_color);
        lua_setfield(state, table, b"value_color\0".as_ptr().cast::<c_char>());
    }
    1
}

unsafe extern "C" fn lua_cache_set(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "cache key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let kind = match unsafe { read_string_argument(state, 4, "cache kind") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let value = match kind.as_str() {
        "integer" => match unsafe { get_integer(state, 5) } {
            Some(value) => CacheValue::Int(value),
            None => return unsafe { push_error(state, "cache integer value required") },
        },
        "real" => match unsafe { get_number(state, 5) } {
            Some(value) => CacheValue::Real(value),
            None => return unsafe { push_error(state, "cache real value required") },
        },
        "boolean" => CacheValue::Bool(unsafe { lua_toboolean(state, 5) } != 0),
        "string" => CacheValue::Str(unsafe { get_string(state, 5) }.unwrap_or_default()),
        "unit" => CacheValue::Handle(unsafe { get_integer(state, 5) }.unwrap_or(0) as u32),
        _ => return unsafe { push_error(state, "unknown cache value kind") },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.cache_store(handle as u32, key, &kind, value);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_cache_get(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "cache key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let kind = match unsafe { read_string_argument(state, 4, "cache kind") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    match bridge.shared.cache_get(handle as u32, &key, &kind) {
        Some(CacheValue::Int(value)) => unsafe { lua_pushinteger(state, value) },
        Some(CacheValue::Real(value)) => unsafe { lua_pushnumber(state, value) },
        Some(CacheValue::Bool(value)) => unsafe { lua_pushboolean(state, i32::from(value)) },
        Some(CacheValue::Str(value)) => unsafe { push_str(state, &value) },
        Some(CacheValue::Handle(id)) => unsafe { lua_pushinteger(state, i64::from(id)) },
        None => unsafe { lua_pushnil(state) },
    }
    1
}

unsafe extern "C" fn lua_cache_has(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "cache key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let kind = match unsafe { read_string_argument(state, 4, "cache kind") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.cache_has(handle as u32, &key, &kind)),
        )
    };
    1
}

unsafe extern "C" fn lua_cache_remove(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let key = match unsafe { read_string_argument(state, 3, "cache key") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let kind = match unsafe { read_string_argument(state, 4, "cache kind") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.cache_remove(handle as u32, &key, &kind)),
        )
    };
    1
}

unsafe extern "C" fn lua_cache_flush(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.cache_flush(handle as u32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_cache_flush_prefix(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "cache handle must be an integer") };
    };
    let prefix = match unsafe { read_string_argument(state, 3, "cache key prefix") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.cache_flush_prefix(handle as u32, &prefix);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_hashtable_set(state: *mut c_void) -> c_int {
    let (Some(handle), Some(parent), Some(child)) = (
        unsafe { get_integer(state, 2) },
        unsafe { get_integer(state, 3) },
        unsafe { get_integer(state, 4) },
    ) else {
        return unsafe { push_error(state, "hashtable handle/parent/child must be integers") };
    };
    let kind = match unsafe { read_string_argument(state, 5, "hashtable entry kind") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let value = match kind.as_str() {
        "integer" => match unsafe { get_integer(state, 6) } {
            Some(value) => HashtableValue::Int(value),
            None => return unsafe { push_error(state, "hashtable integer value required") },
        },
        "real" => match unsafe { get_number(state, 6) } {
            Some(value) => HashtableValue::Real(value),
            None => return unsafe { push_error(state, "hashtable real value required") },
        },
        "boolean" => HashtableValue::Bool(unsafe { lua_toboolean(state, 6) } != 0),
        "string" => HashtableValue::Str(unsafe { get_string(state, 6) }.unwrap_or_default()),
        _ => {
            let id = if unsafe { lua_type(state, 6) } == LUA_TNIL {
                0
            } else {
                match unsafe { get_integer(state, 6) } {
                    Some(value) => value,
                    None => {
                        return unsafe {
                            push_error(state, "hashtable handle value must be an id")
                        };
                    }
                }
            };
            HashtableValue::Handle(id as u32)
        }
    };
    let handle_type = match unsafe { lua_type(state, 7) } {
        LUA_TNIL => None,
        LUA_TNUMBER => unsafe { get_integer(state, 7) }.map(HashtableMeta::Int),
        LUA_TSTRING => unsafe { get_string(state, 7) }.map(HashtableMeta::Str),
        _ => None,
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.hashtable_set(
        handle as u32,
        parent as i32,
        child as i32,
        HashtableEntry {
            kind,
            value,
            handle_type,
        },
    );
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_hashtable_get(state: *mut c_void) -> c_int {
    let (Some(handle), Some(parent), Some(child)) = (
        unsafe { get_integer(state, 2) },
        unsafe { get_integer(state, 3) },
        unsafe { get_integer(state, 4) },
    ) else {
        return unsafe { push_error(state, "hashtable handle/parent/child must be integers") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let Some(entry) = bridge
        .shared
        .hashtable_get(handle as u32, parent as i32, child as i32)
    else {
        unsafe { lua_pushnil(state) };
        return 1;
    };
    unsafe {
        push_str(state, &entry.kind);
        match entry.value {
            HashtableValue::Int(value) => lua_pushinteger(state, value),
            HashtableValue::Real(value) => lua_pushnumber(state, value),
            HashtableValue::Bool(value) => lua_pushboolean(state, i32::from(value)),
            HashtableValue::Str(value) => push_str(state, &value),
            HashtableValue::Handle(id) => lua_pushinteger(state, i64::from(id)),
        }
        match entry.handle_type {
            Some(HashtableMeta::Int(value)) => lua_pushinteger(state, value),
            Some(HashtableMeta::Str(value)) => push_str(state, &value),
            None => lua_pushnil(state),
        }
    }
    3
}

unsafe extern "C" fn lua_hashtable_remove(state: *mut c_void) -> c_int {
    let (Some(handle), Some(parent), Some(child)) = (
        unsafe { get_integer(state, 2) },
        unsafe { get_integer(state, 3) },
        unsafe { get_integer(state, 4) },
    ) else {
        return unsafe { push_error(state, "hashtable handle/parent/child must be integers") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe {
        lua_pushboolean(
            state,
            i32::from(bridge.shared.hashtable_remove(
                handle as u32,
                parent as i32,
                child as i32,
                None,
            )),
        )
    };
    1
}

unsafe extern "C" fn lua_hashtable_flush(state: *mut c_void) -> c_int {
    let Some(handle) = (unsafe { get_integer(state, 2) }) else {
        return unsafe { push_error(state, "hashtable handle must be an integer") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge.shared.hashtable_flush(handle as u32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_hashtable_flush_child(state: *mut c_void) -> c_int {
    let (Some(handle), Some(parent)) = (unsafe { get_integer(state, 2) }, unsafe {
        get_integer(state, 3)
    }) else {
        return unsafe { push_error(state, "hashtable handle/parent must be integers") };
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    bridge
        .shared
        .hashtable_flush_child(handle as u32, parent as i32);
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_register_native(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "native name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let kind = unsafe { lua_type(state, 3) };
    if kind != LUA_TFUNCTION && kind != LUA_TNIL {
        return unsafe { push_error(state, "native callback must be a function or nil") };
    }
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let old = bridge.shared.native_refs.borrow_mut().remove(&name);
    if let Some(old_ref) = old {
        unsafe { luaL_unref(state, LUA_REGISTRYINDEX, old_ref) };
    }
    if kind != LUA_TNIL {
        unsafe { lua_pushvalue(state, 3) };
        let reference = unsafe { luaL_ref(state, LUA_REGISTRYINDEX) };
        bridge
            .shared
            .native_refs
            .borrow_mut()
            .insert(name, reference);
    }
    unsafe { lua_pushboolean(state, 1) };
    1
}

unsafe extern "C" fn lua_unregister_native(state: *mut c_void) -> c_int {
    let name = match unsafe { read_string_argument(state, 2, "native name") } {
        Ok(value) => value,
        Err(message) => return unsafe { push_error(state, &message) },
    };
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let old = bridge.shared.native_refs.borrow_mut().remove(&name);
    let removed = old.is_some();
    if let Some(old_ref) = old {
        unsafe { luaL_unref(state, LUA_REGISTRYINDEX, old_ref) };
    }
    unsafe { lua_pushboolean(state, i32::from(removed)) };
    1
}

unsafe extern "C" fn lua_registered_natives(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    let mut names: Vec<String> = bridge.shared.native_refs.borrow().keys().cloned().collect();
    names.sort();
    unsafe {
        lua_createtable(state, names.len() as c_int, 0);
        let table = lua_gettop(state);
        for (index, name) in names.iter().enumerate() {
            push_str(state, name);
            lua_rawseti(state, table, (index + 1) as i64);
        }
    }
    1
}

unsafe extern "C" fn lua_is_loaded(state: *mut c_void) -> c_int {
    let Some(bridge) = (unsafe { get_bridge(state) }) else {
        return unsafe { push_error(state, "invalid JASS VM") };
    };
    unsafe { lua_pushboolean(state, i32::from(bridge.is_loaded())) };
    1
}

unsafe extern "C" fn lua_pure_natives(state: *mut c_void) -> c_int {
    let names = jass_vm::common::pure_native_names();
    unsafe {
        lua_createtable(state, names.len() as c_int, 0);
        let table = lua_gettop(state);
        for (index, name) in names.iter().enumerate() {
            push_str(state, name);
            lua_rawseti(state, table, (index + 1) as i64);
        }
    }
    1
}

unsafe fn set_module_function(
    state: *mut c_void,
    module: c_int,
    name: &str,
    function: unsafe extern "C" fn(*mut c_void) -> c_int,
) {
    unsafe {
        lua_pushcclosure(state, Some(function), 0);
        let key = format!("{name}\0");
        lua_setfield(state, module, key.as_ptr().cast::<c_char>());
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn luaopen_jass_vm(state: *mut c_void) -> c_int {
    unsafe {
        let base = lua_gettop(state);
        lua_createtable(state, 0, 16);
        let module = lua_gettop(state);

        lua_pushvalue(state, module);
        lua_pushcclosure(state, Some(lua_new), 1);
        lua_setfield(state, module, b"new\0".as_ptr().cast::<c_char>());

        set_module_function(state, module, "set_native_hook", lua_set_native_hook);
        set_module_function(state, module, "register_native", lua_register_native);
        set_module_function(state, module, "unregister_native", lua_unregister_native);
        set_module_function(state, module, "registered_natives", lua_registered_natives);
        set_module_function(state, module, "is_loaded", lua_is_loaded);
        set_module_function(state, module, "pure_natives", lua_pure_natives);
        set_module_function(state, module, "load", lua_load);
        set_module_function(state, module, "call_name", lua_call_name);
        set_module_function(state, module, "call_index", lua_call_index);
        set_module_function(state, module, "get_global", lua_get_global);
        set_module_function(state, module, "set_global", lua_set_global);
        set_module_function(state, module, "get_array", lua_get_array);
        set_module_function(state, module, "set_array", lua_set_array);
        set_module_function(state, module, "globals", lua_globals);
        set_module_function(state, module, "functions", lua_functions);
        set_module_function(state, module, "stats", lua_stats);
        set_module_function(state, module, "warnings", lua_warnings);
        set_module_function(state, module, "function_index", lua_function_index);
        set_module_function(state, module, "check", lua_check);
        set_module_function(state, module, "rng_seed", lua_rng_seed);
        set_module_function(state, module, "rng_next_int", lua_rng_next_int);
        set_module_function(state, module, "rng_next_real", lua_rng_next_real);
        set_module_function(state, module, "game_get_speed", lua_game_get_speed);
        set_module_function(state, module, "game_set_speed", lua_game_set_speed);
        set_module_function(
            state,
            module,
            "game_get_difficulty",
            lua_game_get_difficulty,
        );
        set_module_function(
            state,
            module,
            "game_set_difficulty",
            lua_game_set_difficulty,
        );
        set_module_function(state, module, "game_get_paused", lua_game_get_paused);
        set_module_function(state, module, "game_set_paused", lua_game_set_paused);
        set_module_function(state, module, "game_get_ended", lua_game_get_ended);
        set_module_function(state, module, "game_set_ended", lua_game_set_ended);
        set_module_function(
            state,
            module,
            "game_type_supported",
            lua_game_type_supported,
        );
        set_module_function(state, module, "game_type_set", lua_game_type_set);
        set_module_function(
            state,
            module,
            "game_get_time_of_day",
            lua_game_get_time_of_day,
        );
        set_module_function(
            state,
            module,
            "game_set_time_of_day",
            lua_game_set_time_of_day,
        );
        set_module_function(
            state,
            module,
            "game_get_time_scale",
            lua_game_get_time_scale,
        );
        set_module_function(
            state,
            module,
            "game_set_time_scale",
            lua_game_set_time_scale,
        );
        set_module_function(
            state,
            module,
            "game_get_tod_suspended",
            lua_game_get_tod_suspended,
        );
        set_module_function(
            state,
            module,
            "game_set_tod_suspended",
            lua_game_set_tod_suspended,
        );
        set_module_function(state, module, "game_get_tod_start", lua_game_get_tod_start);
        set_module_function(state, module, "game_set_tod_start", lua_game_set_tod_start);
        set_module_function(state, module, "game_get_game_time", lua_game_get_game_time);
        set_module_function(state, module, "game_set_game_time", lua_game_set_game_time);
        set_module_function(
            state,
            module,
            "game_get_day_length",
            lua_game_get_day_length,
        );
        set_module_function(
            state,
            module,
            "game_set_day_length",
            lua_game_set_day_length,
        );
        set_module_function(
            state,
            module,
            "set_game_state_hook",
            lua_set_game_state_hook,
        );
        set_module_function(
            state,
            module,
            "set_player_state_hook",
            lua_set_player_state_hook,
        );
        set_module_function(state, module, "game_state_get_int", lua_game_state_get_int);
        set_module_function(state, module, "game_state_set_int", lua_game_state_set_int);
        set_module_function(
            state,
            module,
            "game_state_get_float",
            lua_game_state_get_float,
        );
        set_module_function(
            state,
            module,
            "game_state_set_float",
            lua_game_state_set_float,
        );
        set_module_function(state, module, "pool_add", lua_pool_add);
        set_module_function(state, module, "pool_remove", lua_pool_remove);
        set_module_function(state, module, "pool_clear", lua_pool_clear);
        set_module_function(state, module, "pool_pick", lua_pool_pick);
        set_module_function(state, module, "group_add", lua_group_add);
        set_module_function(state, module, "group_remove", lua_group_remove);
        set_module_function(state, module, "group_clear", lua_group_clear);
        set_module_function(state, module, "group_contains", lua_group_contains);
        set_module_function(state, module, "group_set", lua_group_set_member);
        set_module_function(state, module, "group_list_len", lua_group_list_len);
        set_module_function(state, module, "group_list_get", lua_group_list_get);
        set_module_function(state, module, "group_list_set", lua_group_list_set);
        set_module_function(state, module, "group_list_remove", lua_group_list_remove);
        set_module_function(state, module, "player_set_index", lua_player_set_index);
        set_module_function(state, module, "region_clear", lua_region_clear);
        set_module_function(state, module, "region_list_len", lua_region_list_len);
        set_module_function(state, module, "region_list_get", lua_region_list_get);
        set_module_function(state, module, "region_list_set", lua_region_list_set);
        set_module_function(state, module, "region_list_remove", lua_region_list_remove);
        set_module_function(state, module, "region_contains", lua_region_contains);
        set_module_function(state, module, "rect_get_field", lua_rect_get_field);
        set_module_function(state, module, "rect_set_field", lua_rect_set_field);
        set_module_function(state, module, "location_get_field", lua_location_get_field);
        set_module_function(state, module, "location_set_field", lua_location_set_field);
        set_module_function(
            state,
            module,
            "location_set_fields",
            lua_location_set_fields,
        );
        set_module_function(state, module, "td_init", lua_td_init);
        set_module_function(state, module, "td_get_timer", lua_td_get_timer);
        set_module_function(state, module, "td_set_timer", lua_td_set_timer);
        set_module_function(state, module, "td_get_title", lua_td_get_title);
        set_module_function(state, module, "td_set_title", lua_td_set_title);
        set_module_function(state, module, "td_get_color", lua_td_get_color);
        set_module_function(state, module, "td_set_color", lua_td_set_color);
        set_module_function(state, module, "td_get_number", lua_td_get_number);
        set_module_function(state, module, "td_set_number", lua_td_set_number);
        set_module_function(state, module, "td_get_bool", lua_td_get_bool);
        set_module_function(state, module, "td_set_bool", lua_td_set_bool);
        set_module_function(state, module, "obj_set_field", lua_obj_set_field);
        set_module_function(state, module, "obj_get_field", lua_obj_get_field);
        set_module_function(state, module, "obj_clear_prefix", lua_obj_clear_prefix);
        set_module_function(state, module, "lb_op", lua_lb_op);
        set_module_function(state, module, "lb_snapshot", lua_lb_snapshot);
        set_module_function(state, module, "mb_op", lua_mb_op);
        set_module_function(state, module, "mb_snapshot", lua_mb_snapshot);
        set_module_function(state, module, "mb_get_cell", lua_mb_get_cell);
        set_module_function(state, module, "cache_set", lua_cache_set);
        set_module_function(state, module, "cache_get", lua_cache_get);
        set_module_function(state, module, "cache_has", lua_cache_has);
        set_module_function(state, module, "cache_remove", lua_cache_remove);
        set_module_function(state, module, "cache_flush", lua_cache_flush);
        set_module_function(state, module, "cache_flush_prefix", lua_cache_flush_prefix);
        set_module_function(state, module, "hashtable_set", lua_hashtable_set);
        set_module_function(state, module, "hashtable_get", lua_hashtable_get);
        set_module_function(state, module, "hashtable_remove", lua_hashtable_remove);
        set_module_function(state, module, "hashtable_flush", lua_hashtable_flush);
        set_module_function(
            state,
            module,
            "hashtable_flush_child",
            lua_hashtable_flush_child,
        );
        set_module_function(state, module, "handle_alloc", lua_handle_alloc);
        set_module_function(state, module, "handle_release", lua_handle_release);
        set_module_function(state, module, "handle_count", lua_handle_count);
        set_module_function(state, module, "handle_stats", lua_handle_stats);

        lua_settop(state, module);
        let _ = base;
        1
    }
}
