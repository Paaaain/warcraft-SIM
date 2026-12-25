#![allow(unsafe_code)]

//! x86 LoadLibrary smoke test for jass_check.dll.
//! cargo run --offline --release -p jass-check-ffi --example jass_check_smoke \
//!   --target i686-pc-windows-msvc --no-default-features --features lua53 -- \
//!   ffi/jass_check_lua53_x86/jass_check.dll path/to/war3map.j

use std::ffi::{CStr, CString, c_char, c_void};

#[link(name = "kernel32")]
unsafe extern "system" {
    fn LoadLibraryA(name: *const c_char) -> *mut c_void;
    fn GetProcAddress(module: *mut c_void, name: *const c_char) -> *mut c_void;
    fn FreeLibrary(module: *mut c_void) -> i32;
}

fn symbol<T>(module: *mut c_void, name: &str) -> T {
    let cname = CString::new(name).unwrap();
    let ptr = unsafe { GetProcAddress(module, cname.as_ptr()) };
    assert!(!ptr.is_null(), "missing export {name}");
    unsafe { std::mem::transmute_copy(&ptr) }
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 3 {
        eprintln!("usage: smoke <jass_check.dll> <war3map.j>");
        std::process::exit(2);
    }
    let dll = CString::new(args[1].as_str()).unwrap();
    let module = unsafe { LoadLibraryA(dll.as_ptr()) };
    assert!(!module.is_null(), "LoadLibraryA failed");
    let version: extern "C" fn() -> *const c_char = symbol(module, "jass_check_version");
    let compat: extern "C" fn() -> *const c_char = symbol(module, "jass_check_lua_compat");
    let check: extern "C" fn(*const c_char, *const c_char, *mut usize) -> *mut c_char =
        symbol(module, "jass_check_file_json_len");
    let free: extern "C" fn(*mut c_char) = symbol(module, "jass_check_free");
    let err: extern "C" fn() -> *const c_char = symbol(module, "jass_check_last_error");
    unsafe {
        println!(
            "version={} compat={}",
            CStr::from_ptr(version()).to_string_lossy(),
            CStr::from_ptr(compat()).to_string_lossy()
        );
        let path = CString::new(args[2].as_str()).unwrap();
        let mut len = 0usize;
        let ptr = check(std::ptr::null(), path.as_ptr(), &mut len);
        assert!(
            !ptr.is_null(),
            "check failed: {}",
            CStr::from_ptr(err()).to_string_lossy()
        );
        let text = String::from_utf8_lossy(std::slice::from_raw_parts(ptr.cast::<u8>(), len));
        println!("json_len={len} {text}");
        free(ptr);
        FreeLibrary(module);
    }
}
