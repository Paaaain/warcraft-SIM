#![allow(unsafe_code)]

//! x86 smoke test for the pure C ABI DLL: dynamically loads it with
//! LoadLibraryA/GetProcAddress (the same operations performed by ffi.load),
//! calls xlsx_read_json_len and xlsx_read_json_bytes_len, prints lengths +
//! a prefix, frees the strings.
//!
//! cargo run --offline --release -p xlsx-reader-ffi --example smoke \
//!   --target i686-pc-windows-msvc --no-default-features --features lua53 -- \
//!   ffi/xlsx_reader_lua53_x86/xlsx_reader.dll path/to/book.xlsx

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
        eprintln!("usage: smoke <xlsx_reader.dll> <book.xlsx>");
        std::process::exit(2);
    }
    let dll = CString::new(args[1].as_str()).unwrap();
    let module = unsafe { LoadLibraryA(dll.as_ptr()) };
    assert!(!module.is_null(), "LoadLibraryA failed for {}", args[1]);

    let version: extern "C" fn() -> *const c_char = symbol(module, "xlsx_version");
    let compat: extern "C" fn() -> *const c_char = symbol(module, "xlsx_lua_compat");
    let abi: extern "C" fn() -> u32 = symbol(module, "xlsx_abi_version");
    let read: extern "C" fn(*const c_char, *mut usize) -> *mut c_char =
        symbol(module, "xlsx_read_json_len");
    let read_bytes: extern "C" fn(*const u8, usize, *mut usize) -> *mut c_char =
        symbol(module, "xlsx_read_json_bytes_len");
    let last_error: extern "C" fn() -> *const c_char = symbol(module, "xlsx_last_error");
    let free: extern "C" fn(*mut c_char) = symbol(module, "xlsx_free");

    unsafe {
        println!(
            "version={} compat={} abi={}",
            CStr::from_ptr(version()).to_string_lossy(),
            CStr::from_ptr(compat()).to_string_lossy(),
            abi()
        );
        let path = CString::new(args[2].as_str()).unwrap();
        let mut len = 0usize;
        let ptr = read(path.as_ptr(), &mut len);
        assert!(
            !ptr.is_null(),
            "xlsx_read_json_len failed: {}",
            CStr::from_ptr(last_error()).to_string_lossy()
        );
        let bytes = std::slice::from_raw_parts(ptr.cast::<u8>(), len);
        let text = String::from_utf8_lossy(bytes);
        println!("json_len={len} prefix={}", &text[..text.len().min(80)]);
        assert!(text.contains("\"format\":\"xlsx\""));
        free(ptr);

        let bytes = std::fs::read(args[2].as_str()).expect("read fixture bytes");
        let mut bytes_len = 0usize;
        let ptr = read_bytes(bytes.as_ptr(), bytes.len(), &mut bytes_len);
        assert!(
            !ptr.is_null(),
            "xlsx_read_json_bytes_len failed: {}",
            CStr::from_ptr(last_error()).to_string_lossy()
        );
        let out = std::slice::from_raw_parts(ptr.cast::<u8>(), bytes_len);
        let text = String::from_utf8_lossy(out);
        println!(
            "bytes_json_len={bytes_len} prefix={}",
            &text[..text.len().min(80)]
        );
        assert!(text.contains("\"format\":\"xlsx\""));
        assert!(text.contains("\"display_name\":\"超级表\""));
        free(ptr);
        FreeLibrary(module);
    }
}
