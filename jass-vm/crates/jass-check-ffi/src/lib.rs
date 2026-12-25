#![allow(unsafe_code)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

//! Pure C ABI DLL around `jass_vm::check_with_common`, for editors, CI or
//! non-Rust tools. It parses and type-checks JASS against the embedded 1.27b
//! `common.j` plus an optional extension prelude; nothing is executed and no
//! native implementation / Lua runtime is needed.
//!
//! ```c
//! const char* jass_check_version(void);
//! const char* jass_check_lua_compat(void);
//! const char* jass_check_last_error(void);
//! char* jass_check_json(const char* extension_prelude_or_null, const char* script);
//! char* jass_check_json_len(const char* extension_prelude_or_null,
//!                           const char* script, size_t* out_len);
//! char* jass_check_file_json(const char* extension_prelude_or_null,
//!                            const char* script_path);
//! char* jass_check_file_json_len(const char* extension_prelude_or_null,
//!                                const char* script_path, size_t* out_len);
//! void jass_check_free(char* ptr);
//! ```
//! JSON result: `{ok, files, functions, globals, diagnostics:[{file,line,
//! column,message}]}`.

use std::ffi::{CStr, CString, c_char};
use std::sync::Mutex;

static LAST_ERROR: Mutex<Option<CString>> = Mutex::new(None);

fn set_error(message: &str) {
    if let Ok(mut guard) = LAST_ERROR.lock() {
        *guard = CString::new(message.replace('\0', " ")).ok();
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_version() -> *const c_char {
    c"0.1.0".as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_lua_compat() -> *const c_char {
    if cfg!(feature = "lua54") {
        c"lua54 x86".as_ptr()
    } else if cfg!(feature = "lua53") {
        c"lua53 x86".as_ptr()
    } else {
        c"lua53/lua54 x86".as_ptr()
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_last_error() -> *const c_char {
    match LAST_ERROR.lock() {
        Ok(guard) => guard
            .as_ref()
            .map(|s| s.as_ptr())
            .unwrap_or(std::ptr::null()),
        Err(_) => std::ptr::null(),
    }
}

fn json_escape(text: &str) -> String {
    let mut out = String::with_capacity(text.len() + 8);
    for ch in text.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

fn check_json(extension_prelude: &str, script: &str) -> String {
    match jass_vm::check_with_common(extension_prelude, script) {
        Ok(report) => format!(
            "{{\"ok\":true,\"files\":{},\"functions\":{},\"globals\":{},\"diagnostics\":[]}}",
            report.files, report.functions, report.globals
        ),
        Err(diagnostics) => {
            let items: Vec<String> = diagnostics
                .iter()
                .map(|d| {
                    format!(
                        "{{\"file\":\"{}\",\"line\":{},\"column\":{},\"message\":\"{}\"}}",
                        json_escape(&d.file),
                        d.line,
                        d.column,
                        json_escape(&d.message)
                    )
                })
                .collect();
            format!(
                "{{\"ok\":false,\"files\":0,\"functions\":0,\"globals\":0,\"diagnostics\":[{}]}}",
                items.join(",")
            )
        }
    }
}

fn cstr_arg<'a>(ptr: *const c_char, name: &str) -> Result<&'a str, String> {
    if ptr.is_null() {
        return Ok("");
    }
    let value = unsafe { CStr::from_ptr(ptr) };
    value
        .to_str()
        .map_err(|_| format!("{name} is not valid UTF-8"))
}

unsafe fn return_string(json: String, out_len: *mut usize) -> *mut c_char {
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
            set_error("check result contains NUL");
            std::ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_json_len(
    extension_prelude: *const c_char,
    script: *const c_char,
    out_len: *mut usize,
) -> *mut c_char {
    if !out_len.is_null() {
        unsafe { *out_len = 0 };
    }
    let prelude = match cstr_arg(extension_prelude, "extension_prelude") {
        Ok(v) => v,
        Err(err) => {
            set_error(&err);
            return std::ptr::null_mut();
        }
    };
    let script = match cstr_arg(script, "script") {
        Ok(v) => v,
        Err(err) => {
            set_error(&err);
            return std::ptr::null_mut();
        }
    };
    unsafe { return_string(check_json(prelude, script), out_len) }
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_json(
    extension_prelude: *const c_char,
    script: *const c_char,
) -> *mut c_char {
    jass_check_json_len(extension_prelude, script, std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_file_json_len(
    extension_prelude: *const c_char,
    script_path: *const c_char,
    out_len: *mut usize,
) -> *mut c_char {
    if !out_len.is_null() {
        unsafe { *out_len = 0 };
    }
    let prelude = match cstr_arg(extension_prelude, "extension_prelude") {
        Ok(v) => v,
        Err(err) => {
            set_error(&err);
            return std::ptr::null_mut();
        }
    };
    if script_path.is_null() {
        set_error("script_path is NULL");
        return std::ptr::null_mut();
    }
    let path = match unsafe { CStr::from_ptr(script_path) }.to_str() {
        Ok(v) => v,
        Err(_) => {
            set_error("script_path is not valid UTF-8");
            return std::ptr::null_mut();
        }
    };
    let script = match std::fs::read_to_string(path) {
        Ok(v) => v,
        Err(err) => {
            set_error(&format!("cannot read {path}: {err}"));
            return std::ptr::null_mut();
        }
    };
    unsafe { return_string(check_json(prelude, &script), out_len) }
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_file_json(
    extension_prelude: *const c_char,
    script_path: *const c_char,
) -> *mut c_char {
    jass_check_file_json_len(extension_prelude, script_path, std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn jass_check_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn valid_script_checks_ok() {
        let json = check_json(
            "",
            "function main takes nothing returns nothing\nendfunction\n",
        );
        assert!(json.starts_with("{\"ok\":true"), "{json}");
        assert!(json.contains("\"diagnostics\":[]"));
    }

    #[test]
    fn bad_script_reports_diagnostic() {
        let json = check_json(
            "",
            "function main takes nothing returns nothing\n    local integer x = nope\nendfunction\n",
        );
        assert!(json.starts_with("{\"ok\":false"), "{json}");
        assert!(json.contains("\"file\":\"war3map.j\""), "{json}");
        assert!(json.contains("\"message\":"), "{json}");
    }
}
