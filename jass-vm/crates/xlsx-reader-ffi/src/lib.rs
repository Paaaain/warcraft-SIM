#![allow(unsafe_code)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

//! Pure C ABI DLL for loading through Lua FFI (`ffi.load` + `ffi.cdef`).
//!
//! Deliberately **does not link lua53/lua54**: it only uses the C ABI, so the
//! same DLL works with LuaJIT-style FFI modules in Lua 5.3/5.4 x86 projects.
//! Separate builds are stamped with the `lua53` / `lua54` Cargo feature (see
//! `xlsx_lua_compat`) and packaged under `ffi/xlsx_reader_lua53_x86/` and
//! `ffi/xlsx_reader_lua54_x86/`.
//!
//! C ABI:
//! ```c
//! const char* xlsx_version(void);
//! const char* xlsx_reader_version(void);
//! const char* xlsx_lua_compat(void);
//! char*       xlsx_read_json(const char* utf8_path);
//! char*       xlsx_read_json_len(const char* utf8_path, size_t* out_len);
//! char*       xlsx_read_json_bytes(const uint8_t* data, size_t len);
//! char*       xlsx_read_json_bytes_len(const uint8_t* data, size_t len,
//!                                      size_t* out_len);
//! void        xlsx_free(char* ptr);
//! const char* xlsx_last_error(void);
//! ```

use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::Mutex;

static LAST_ERROR: Mutex<Option<CString>> = Mutex::new(None);

fn set_last_error(message: &str) {
    if let Ok(mut guard) = LAST_ERROR.lock() {
        *guard = CString::new(message.replace('\0', " ")).ok();
    }
}

fn json_to_c_string(json: String, out_len: *mut usize) -> *mut c_char {
    match CString::new(json) {
        Ok(cstr) => {
            let len = cstr.as_bytes().len();
            let ptr = cstr.into_raw();
            if !out_len.is_null() {
                unsafe { *out_len = len };
            }
            ptr
        }
        Err(_) => {
            set_last_error("xlsx_read_json: JSON output contains NUL");
            std::ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_version() -> *const c_char {
    c"0.1.0".as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_reader_version() -> *const c_char {
    c"xlsx-reader 0.1.0".as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn xlsx_lua_compat() -> *const c_char {
    if cfg!(feature = "lua54") {
        c"lua54 x86".as_ptr()
    } else if cfg!(feature = "lua53") {
        c"lua53 x86".as_ptr()
    } else {
        c"lua53/lua54 x86".as_ptr()
    }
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

/// Read an xlsx and return a NUL-terminated UTF-8 JSON string allocated by
/// Rust. Caller must release it with `xlsx_free`. Returns NULL on error (use
/// `xlsx_last_error` for details).
#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json(path: *const c_char) -> *mut c_char {
    xlsx_read_json_len(path, std::ptr::null_mut())
}

/// Same as `xlsx_read_json`, but writes the byte length (excluding NUL) into
/// `out_len` when non-NULL. Useful for FFI languages where `ffi.string(ptr,
/// len)` is preferred over NUL-terminated strings.
#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json_len(path: *const c_char, out_len: *mut usize) -> *mut c_char {
    if !out_len.is_null() {
        unsafe { *out_len = 0 };
    }
    if path.is_null() {
        set_last_error("xlsx_read_json: path is NULL");
        return std::ptr::null_mut();
    }
    let path = unsafe { CStr::from_ptr(path) };
    let Ok(path) = path.to_str() else {
        set_last_error("xlsx_read_json: path is not valid UTF-8");
        return std::ptr::null_mut();
    };
    match xlsx_reader::read_xlsx_json(path) {
        Ok(json) => json_to_c_string(json, out_len),
        Err(err) => {
            set_last_error(&err);
            std::ptr::null_mut()
        }
    }
}

/// Parse xlsx bytes already loaded in memory. This is the path-free equivalent
/// of `xlsx_read_json`; `data` need not be NUL-terminated and may contain
/// arbitrary binary bytes. Returns a Rust-allocated NUL-terminated UTF-8 JSON
/// string (release with `xlsx_free`), or NULL on error.
#[unsafe(no_mangle)]
pub extern "C" fn xlsx_read_json_bytes(data: *const u8, len: usize) -> *mut c_char {
    xlsx_read_json_bytes_len(data, len, std::ptr::null_mut())
}

/// Binary-data variant of `xlsx_read_json_len`. Writes the JSON byte length
/// (excluding the trailing NUL) into `out_len` when non-NULL.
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
        set_last_error("xlsx_read_json_bytes: data is NULL");
        return std::ptr::null_mut();
    }
    let bytes = if len == 0 {
        &[][..]
    } else {
        unsafe { std::slice::from_raw_parts(data, len) }
    };
    match xlsx_reader::read_xlsx_bytes_json(bytes) {
        Ok(json) => json_to_c_string(json, out_len),
        Err(err) => {
            set_last_error(&err);
            std::ptr::null_mut()
        }
    }
}

/// Release a string returned by `xlsx_read_json*`.
#[unsafe(no_mangle)]
pub extern "C" fn xlsx_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

/// Optional helper for FFI users that want to keep a C callback/alive pointer
/// check simple; not required.
#[unsafe(no_mangle)]
pub extern "C" fn xlsx_abi_version() -> u32 {
    1
}

// Keep c_void referenced for documentation examples without warnings on older
// toolchains where it is unused in signatures.
#[allow(dead_code)]
fn _abi_marker(_: *mut c_void) {}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_json_from_memory_bytes() {
        let bytes = include_bytes!("../../xlsx-reader/tests/fixtures/features.xlsx");
        let mut len = 0usize;
        let ptr = xlsx_read_json_bytes_len(bytes.as_ptr(), bytes.len(), &mut len);
        assert!(!ptr.is_null());
        let text = unsafe { CStr::from_ptr(ptr).to_string_lossy().into_owned() };
        assert_eq!(text.len(), len);
        assert!(text.contains("\"format\":\"xlsx\""));
        assert!(text.contains("\"display_name\":\"超级表\""));
        xlsx_free(ptr);
    }

    #[test]
    fn byte_api_reports_null_and_invalid_data() {
        let ptr = xlsx_read_json_bytes(std::ptr::null(), 4);
        assert!(ptr.is_null());
        let mut len = 99usize;
        let ptr = xlsx_read_json_bytes_len(b"not an xlsx".as_ptr(), 11, &mut len);
        assert!(ptr.is_null());
        assert_eq!(len, 0);
        let msg = unsafe { CStr::from_ptr(xlsx_last_error()) }.to_string_lossy();
        assert!(msg.contains("xlsx"));
    }
}
