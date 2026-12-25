#![allow(unsafe_code)]

//! x86 LoadLibrary smoke test for bignum.dll.
//! cargo run --offline --release -p bignum-ffi --example bignum_smoke \
//!   --target i686-pc-windows-msvc --no-default-features --features lua53 -- \
//!   ffi/bignum_lua53_x86/bignum.dll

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

fn from_hex_be(hex: &str) -> Vec<u8> {
    let mut clean = hex.trim().to_string();
    if clean.len() % 2 == 1 {
        clean.insert(0, '0');
    }
    let bytes: Vec<u8> = (0..clean.len() / 2)
        .map(|i| u8::from_str_radix(&clean[i * 2..i * 2 + 2], 16).unwrap())
        .collect();
    bytes.into_iter().rev().collect()
}

fn to_hex_be(bytes: &[u8]) -> String {
    bytes.iter().rev().map(|b| format!("{b:02X}")).collect()
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let dll_path = if args.len() > 1 {
        args[1].clone()
    } else {
        "ffi/bignum_lua53_x86/bignum.dll".to_string()
    };
    let dll = CString::new(dll_path).unwrap();
    let module = unsafe { LoadLibraryA(dll.as_ptr()) };
    assert!(!module.is_null(), "LoadLibraryA failed");
    let version: extern "C" fn() -> *const c_char = symbol(module, "bignum_version");
    let compat: extern "C" fn() -> *const c_char = symbol(module, "bignum_lua_compat");
    let sha1: extern "C" fn(*const u8, usize, *mut u8) -> i32 = symbol(module, "bignum_sha1");
    let powmod: extern "C" fn(
        *const u8,
        usize,
        *const u8,
        usize,
        *const u8,
        usize,
        *mut u8,
        usize,
    ) -> i32 = symbol(module, "bignum_powmod");
    unsafe {
        println!(
            "version={} compat={}",
            CStr::from_ptr(version()).to_string_lossy(),
            CStr::from_ptr(compat()).to_string_lossy()
        );
        let mut digest = [0u8; 20];
        assert_eq!(sha1(b"abc".as_ptr(), 3, digest.as_mut_ptr()), 0);
        let got: String = digest.iter().map(|b| format!("{b:02X}")).collect();
        assert_eq!(got, "A9993E364706816ABA3E25717850C26C9CD0D89D");
        let base = from_hex_be("936F675CC81E74EF5E8E25D940ED904759531985D5D9DC9F81818E811892F902B");
        let exp = from_hex_be("11E20B8F6B0D549B6F03675A1600A35A");
        let modulus =
            from_hex_be("D23F0824128B2F330C5C7FD0A6A3A4506513270E269E0D37F2A74DE452E6B439");
        let mut out = [0u8; 128];
        let n = powmod(
            base.as_ptr(),
            base.len(),
            exp.as_ptr(),
            exp.len(),
            modulus.as_ptr(),
            modulus.len(),
            out.as_mut_ptr(),
            out.len(),
        );
        assert!(n > 0);
        let result = to_hex_be(&out[..n as usize]);
        assert_eq!(
            result,
            "148B9714C22AAEDCFD4181B738B820A27F2591B3BAC74DD7E5BE158CCE1A1922"
        );
        println!("sha1+powmod ok, result_len={n}");
        FreeLibrary(module);
    }
}
