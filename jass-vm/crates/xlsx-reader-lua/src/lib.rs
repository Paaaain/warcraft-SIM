#![allow(unsafe_code)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

//! Lua 5.3 C-module DLL for the pure-Rust `xlsx-reader`.
//!
//! Lua entry point: `luaopen_libxl_excel` (`package.loadlib("xlsx_reader.dll",
//! "luaopen_libxl_excel")`). The module also exports a small plain C ABI for
//! non-Lua consumers:
//! - `xlsx_version() -> const char*`
//! - `xlsx_read_json(path) -> char*` (NULL on error; free with `xlsx_free`)
//! - `xlsx_read_json_bytes(data, len) -> char*` (binary xlsx bytes, no path)
//! - `xlsx_read_json_bytes_len(data, len, out_len) -> char*`
//! - `xlsx_free(char*)`
//! - `xlsx_last_error() -> const char*`

use std::ffi::{CStr, CString, c_char, c_int, c_void};
use std::sync::Mutex;

use xlsx_reader::Value;

mod ffi {
    use std::ffi::{CString, c_char, c_double, c_int, c_void};

    pub const LUA_TSTRING: c_int = 4;

    #[link(name = "lua53", kind = "raw-dylib")]
    unsafe extern "C" {
        pub fn lua_gettop(state: *mut c_void) -> c_int;
        pub fn lua_type(state: *mut c_void, index: c_int) -> c_int;
        pub fn lua_tolstring(state: *mut c_void, index: c_int, len: *mut usize) -> *const c_char;
        pub fn lua_pushnil(state: *mut c_void);
        pub fn lua_pushnumber(state: *mut c_void, value: c_double);
        pub fn lua_pushinteger(state: *mut c_void, value: i64);
        pub fn lua_pushboolean(state: *mut c_void, value: c_int);
        pub fn lua_pushlstring(state: *mut c_void, bytes: *const c_char, len: usize);
        pub fn lua_pushcclosure(
            state: *mut c_void,
            function: Option<unsafe extern "C" fn(*mut c_void) -> c_int>,
            upvalues: c_int,
        );
        pub fn lua_createtable(state: *mut c_void, narr: c_int, nrec: c_int);
        pub fn lua_setfield(state: *mut c_void, index: c_int, key: *const c_char);
        pub fn lua_rawseti(state: *mut c_void, index: c_int, key: i64);
    }

    /// Raw, binary-safe access to a Lua string (paths are UTF-8, xlsx data may
    /// contain arbitrary bytes).
    pub unsafe fn get_bytes(state: *mut c_void, index: c_int) -> Option<Vec<u8>> {
        if unsafe { lua_type(state, index) } != LUA_TSTRING {
            return None;
        }
        let mut len = 0usize;
        let ptr = unsafe { lua_tolstring(state, index, &mut len) };
        if ptr.is_null() {
            return None;
        }
        Some(unsafe { std::slice::from_raw_parts(ptr.cast::<u8>(), len) }.to_vec())
    }

    pub unsafe fn push_str(state: *mut c_void, value: &str) {
        unsafe { lua_pushlstring(state, value.as_ptr().cast::<c_char>(), value.len()) };
    }

    pub unsafe fn set_fn(
        state: *mut c_void,
        table: c_int,
        name: &str,
        function: unsafe extern "C" fn(*mut c_void) -> c_int,
    ) {
        unsafe {
            lua_pushcclosure(state, Some(function), 0);
            let key = CString::new(name).unwrap();
            lua_setfield(state, table, key.as_ptr());
        }
    }
}

use ffi::*;

fn push_value(state: *mut c_void, value: &Value) {
    unsafe {
        match value {
            Value::Null => lua_pushnil(state),
            Value::Bool(v) => {
                lua_pushboolean(state, i32::from(*v));
            }
            Value::Int(v) => {
                lua_pushinteger(state, *v);
            }
            Value::Num(v) => {
                lua_pushnumber(state, *v);
            }
            Value::Str(v) => push_str(state, v),
            Value::Array(items) => {
                lua_createtable(state, items.len() as c_int, 0);
                let table = lua_gettop(state);
                for (i, item) in items.iter().enumerate() {
                    push_value(state, item);
                    lua_rawseti(state, table, (i + 1) as i64);
                }
            }
            Value::Object(entries) => {
                lua_createtable(state, 0, entries.len() as c_int);
                let table = lua_gettop(state);
                for (key, item) in entries {
                    push_value(state, item);
                    let key =
                        CString::new(key.as_str()).unwrap_or_else(|_| CString::new("").unwrap());
                    lua_setfield(state, table, key.as_ptr());
                }
            }
        }
    }
}

unsafe extern "C" fn lua_read(state: *mut c_void) -> c_int {
    let Some(bytes) = (unsafe { get_bytes(state, 1) }) else {
        unsafe {
            lua_pushnil(state);
            push_str(state, "read(source): 需要文件路径或二进制 xlsx 字符串");
        }
        return 2;
    };
    let result = if looks_like_xlsx(&bytes) {
        xlsx_reader::read_xlsx_bytes(&bytes)
    } else {
        let path = String::from_utf8_lossy(&bytes);
        xlsx_reader::read_xlsx(&path)
    };
    match result {
        Ok(value) => {
            push_value(state, &value);
            1
        }
        Err(err) => {
            unsafe {
                lua_pushnil(state);
                push_str(state, &err);
            }
            2
        }
    }
}

unsafe extern "C" fn lua_read_json(state: *mut c_void) -> c_int {
    let Some(bytes) = (unsafe { get_bytes(state, 1) }) else {
        unsafe {
            lua_pushnil(state);
            push_str(state, "read_json(source): 需要文件路径或二进制 xlsx 字符串");
        }
        return 2;
    };
    let result = if looks_like_xlsx(&bytes) {
        xlsx_reader::read_xlsx_bytes_json(&bytes)
    } else {
        let path = String::from_utf8_lossy(&bytes);
        xlsx_reader::read_xlsx_json(&path)
    };
    match result {
        Ok(json) => {
            unsafe { push_str(state, &json) };
            1
        }
        Err(err) => {
            unsafe {
                lua_pushnil(state);
                push_str(state, &err);
            }
            2
        }
    }
}

fn looks_like_xlsx(bytes: &[u8]) -> bool {
    bytes.starts_with(b"PK\x03\x04") || bytes.starts_with(b"PK\x05\x06")
}

unsafe extern "C" fn lua_read_bytes(state: *mut c_void) -> c_int {
    let Some(bytes) = (unsafe { get_bytes(state, 1) }) else {
        unsafe {
            lua_pushnil(state);
            push_str(
                state,
                "read_bytes(data): data 必须是字符串（二进制 xlsx 字节）",
            );
        }
        return 2;
    };
    match xlsx_reader::read_xlsx_bytes(&bytes) {
        Ok(value) => {
            push_value(state, &value);
            1
        }
        Err(err) => {
            unsafe {
                lua_pushnil(state);
                push_str(state, &err);
            }
            2
        }
    }
}

unsafe extern "C" fn lua_read_json_bytes(state: *mut c_void) -> c_int {
    let Some(bytes) = (unsafe { get_bytes(state, 1) }) else {
        unsafe {
            lua_pushnil(state);
            push_str(
                state,
                "read_json_bytes(data): data 必须是字符串（二进制 xlsx 字节）",
            );
        }
        return 2;
    };
    match xlsx_reader::read_xlsx_bytes_json(&bytes) {
        Ok(json) => {
            unsafe { push_str(state, &json) };
            1
        }
        Err(err) => {
            unsafe {
                lua_pushnil(state);
                push_str(state, &err);
            }
            2
        }
    }
}

unsafe extern "C" fn lua_version(state: *mut c_void) -> c_int {
    unsafe { push_str(state, xlsx_reader::READER_VERSION) };
    1
}

#[unsafe(no_mangle)]
pub extern "C" fn luaopen_libxl_excel(state: *mut c_void) -> c_int {
    unsafe {
        lua_createtable(state, 0, 12);
        let module = lua_gettop(state);
        set_fn(state, module, "read", lua_read);
        set_fn(state, module, "load", lua_read);
        set_fn(state, module, "read_json", lua_read_json);
        set_fn(state, module, "read_bytes", lua_read_bytes);
        set_fn(state, module, "load_bytes", lua_read_bytes);
        set_fn(state, module, "read_json_bytes", lua_read_json_bytes);
        set_fn(state, module, "version", lua_version);
        push_str(state, xlsx_reader::READER_VERSION);
        lua_setfield(state, module, c"version_string".as_ptr());
        lua_pushboolean(state, 1);
        lua_setfield(state, module, c"is_rust_xlsx_reader".as_ptr());
    }
    1
}

static LAST_ERROR: Mutex<Option<CString>> = Mutex::new(None);

fn set_last_error(message: &str) {
    if let Ok(mut guard) = LAST_ERROR.lock() {
        *guard = CString::new(message.replace('\0', " ")).ok();
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_version() -> *const c_char {
    c"0.1.0".as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_last_error() -> *const c_char {
    match LAST_ERROR.lock() {
        Ok(guard) => guard
            .as_ref()
            .map(|s| s.as_ptr())
            .unwrap_or(std::ptr::null()),
        Err(_) => std::ptr::null(),
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json(path: *const c_char) -> *mut c_char {
    if path.is_null() {
        set_last_error("xlsx_read_json: path is null");
        return std::ptr::null_mut();
    }
    let path = unsafe { CStr::from_ptr(path) };
    let Ok(path) = path.to_str() else {
        set_last_error("xlsx_read_json: path is not valid UTF-8");
        return std::ptr::null_mut();
    };
    match xlsx_reader::read_xlsx_json(path) {
        Ok(json) => match CString::new(json) {
            Ok(cstr) => cstr.into_raw(),
            Err(_) => {
                set_last_error("xlsx_read_json: JSON contains NUL");
                std::ptr::null_mut()
            }
        },
        Err(err) => {
            set_last_error(&err);
            std::ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json_bytes(data: *const u8, len: usize) -> *mut c_char {
    xlsx_read_json_bytes_len(data, len, std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json_bytes_len(
    data: *const u8,
    len: usize,
    out_len: *mut usize,
) -> *mut c_char {
    if !out_len.is_null() {
        unsafe { *out_len = 0 };
    }
    if len > 0 && data.is_null() {
        set_last_error("xlsx_read_json_bytes: data is null");
        return std::ptr::null_mut();
    }
    let bytes = if len == 0 {
        &[][..]
    } else {
        unsafe { std::slice::from_raw_parts(data, len) }
    };
    match xlsx_reader::read_xlsx_bytes_json(bytes) {
        Ok(json) => match CString::new(json) {
            Ok(cstr) => {
                let size = cstr.as_bytes().len();
                let ptr = cstr.into_raw();
                if !out_len.is_null() {
                    unsafe { *out_len = size };
                }
                ptr
            }
            Err(_) => {
                set_last_error("xlsx_read_json_bytes: JSON contains NUL");
                std::ptr::null_mut()
            }
        },
        Err(err) => {
            set_last_error(&err);
            std::ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}
