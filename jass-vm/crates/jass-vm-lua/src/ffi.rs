#![allow(unsafe_code)]

//! Minimal hand-written Lua 5.3 C API bindings.
//!
//! The crate is loaded by the existing 32-bit `lua53.dll`, so declarations
//! link to that DLL with Windows `raw-dylib` (no import library needed).
//! Lua numbers/integers are doubles/64-bit `lua_Integer` even on 32-bit Lua
//! 5.3, matching the bundled runtime.

use std::ffi::{c_char, c_double, c_int, c_void};

pub const LUA_REGISTRYINDEX: c_int = -1001000;

pub const LUA_TNIL: c_int = 0;
pub const LUA_TBOOLEAN: c_int = 1;
pub const LUA_TNUMBER: c_int = 3;
pub const LUA_TSTRING: c_int = 4;
pub const LUA_TTABLE: c_int = 5;
pub const LUA_TFUNCTION: c_int = 6;

pub type LuaCFunction = Option<unsafe extern "C" fn(*mut c_void) -> c_int>;

#[link(name = "lua53", kind = "raw-dylib")]
unsafe extern "C" {
    pub fn lua_gettop(state: *mut c_void) -> c_int;
    pub fn lua_settop(state: *mut c_void, index: c_int);
    pub fn lua_pushvalue(state: *mut c_void, index: c_int);
    pub fn lua_type(state: *mut c_void, index: c_int) -> c_int;
    pub fn lua_tolstring(state: *mut c_void, index: c_int, len: *mut usize) -> *const c_char;
    pub fn lua_tonumberx(state: *mut c_void, index: c_int, isnum: *mut c_int) -> c_double;
    pub fn lua_tointegerx(state: *mut c_void, index: c_int, isnum: *mut c_int) -> i64;
    pub fn lua_toboolean(state: *mut c_void, index: c_int) -> c_int;
    pub fn lua_touserdata(state: *mut c_void, index: c_int) -> *mut c_void;

    pub fn lua_pushnil(state: *mut c_void);
    pub fn lua_pushnumber(state: *mut c_void, value: c_double);
    pub fn lua_pushinteger(state: *mut c_void, value: i64);
    pub fn lua_pushboolean(state: *mut c_void, value: c_int);
    pub fn lua_pushlstring(state: *mut c_void, bytes: *const c_char, len: usize);
    pub fn lua_pushcclosure(state: *mut c_void, function: LuaCFunction, upvalues: c_int);
    pub fn lua_createtable(state: *mut c_void, narr: c_int, nrec: c_int);
    pub fn lua_setfield(state: *mut c_void, index: c_int, key: *const c_char);
    pub fn lua_rawgeti(state: *mut c_void, index: c_int, key: i64);
    pub fn lua_rawseti(state: *mut c_void, index: c_int, key: i64);
    pub fn lua_pcallk(
        state: *mut c_void,
        nargs: c_int,
        nresults: c_int,
        error_function: c_int,
        context: isize,
        continuation: *mut c_void,
    ) -> c_int;
    pub fn lua_checkstack(state: *mut c_void, extra: c_int) -> c_int;
    pub fn luaL_ref(state: *mut c_void, table: c_int) -> c_int;
    pub fn luaL_unref(state: *mut c_void, table: c_int, reference: c_int);
    pub fn lua_newuserdata(state: *mut c_void, size: usize) -> *mut c_void;
    pub fn lua_setmetatable(state: *mut c_void, index: c_int) -> c_int;
}

pub unsafe fn push_bytes(state: *mut c_void, bytes: &[u8]) {
    unsafe {
        lua_pushlstring(state, bytes.as_ptr().cast::<c_char>(), bytes.len());
    }
}

pub unsafe fn push_str(state: *mut c_void, value: &str) {
    unsafe { push_bytes(state, value.as_bytes()) };
}

pub unsafe fn get_string(state: *mut c_void, index: c_int) -> Option<String> {
    if unsafe { lua_type(state, index) } != LUA_TSTRING {
        return None;
    }
    let mut len = 0usize;
    let ptr = unsafe { lua_tolstring(state, index, &mut len) };
    if ptr.is_null() {
        return None;
    }
    let bytes = unsafe { std::slice::from_raw_parts(ptr.cast::<u8>(), len) };
    Some(String::from_utf8_lossy(bytes).into_owned())
}

pub unsafe fn get_number(state: *mut c_void, index: c_int) -> Option<f64> {
    let mut is_number = 0;
    let value = unsafe { lua_tonumberx(state, index, &mut is_number) };
    (is_number != 0).then_some(value)
}

pub unsafe fn get_integer(state: *mut c_void, index: c_int) -> Option<i64> {
    let mut is_number = 0;
    let value = unsafe { lua_tointegerx(state, index, &mut is_number) };
    (is_number != 0).then_some(value)
}

pub unsafe fn set_table_string(state: *mut c_void, table_index: c_int, key: &[u8], value: &str) {
    unsafe {
        push_str(state, value);
        lua_setfield(state, table_index, key.as_ptr().cast::<c_char>());
    }
}

pub unsafe fn set_table_bool(state: *mut c_void, table_index: c_int, key: &[u8], value: bool) {
    unsafe {
        lua_pushboolean(state, i32::from(value));
        lua_setfield(state, table_index, key.as_ptr().cast::<c_char>());
    }
}

pub unsafe fn set_table_integer(state: *mut c_void, table_index: c_int, key: &[u8], value: i64) {
    unsafe {
        lua_pushinteger(state, value);
        lua_setfield(state, table_index, key.as_ptr().cast::<c_char>());
    }
}
