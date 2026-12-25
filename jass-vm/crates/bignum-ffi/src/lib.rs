#![allow(unsafe_code)]
#![allow(clippy::not_unsafe_ptr_arg_deref)]

//! Pure C ABI DLL for the SIM `jass.bignum` functionality:
//! unsigned little-endian big integers, modular exponentiation and SHA-1.
//!
//! No Lua runtime is linked; load with LuaJIT-style FFI (`ffi.load` + `ffi.cdef`)
//! or any C caller. Separate `lua53` / `lua54` feature-stamped builds live in
//! `ffi/bignum_lua53_x86/` and `ffi/bignum_lua54_x86/`.
//!
//! C ABI:
//! ```c
//! const char* bignum_version(void);
//! const char* bignum_lua_compat(void);
//! const char* bignum_last_error(void);
//! int bignum_sha1(const uint8_t* data, size_t len, uint8_t* out20);
//! int bignum_powmod(const uint8_t* base, size_t blen,
//!                   const uint8_t* exp, size_t elen,
//!                   const uint8_t* modulus, size_t mlen,
//!                   uint8_t* out, size_t out_cap); // returns bytes or -1
//! ```

use std::ffi::{CString, c_char, c_int};
use std::sync::Mutex;

static LAST_ERROR: Mutex<Option<CString>> = Mutex::new(None);

fn set_error(message: &str) {
    if let Ok(mut guard) = LAST_ERROR.lock() {
        *guard = CString::new(message.replace('\0', " ")).ok();
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn bignum_version() -> *const c_char {
    c"0.1.0".as_ptr()
}

#[unsafe(no_mangle)]
pub extern "C" fn bignum_lua_compat() -> *const c_char {
    if cfg!(feature = "lua54") {
        c"lua54 x86".as_ptr()
    } else if cfg!(feature = "lua53") {
        c"lua53 x86".as_ptr()
    } else {
        c"lua53/lua54 x86".as_ptr()
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn bignum_last_error() -> *const c_char {
    match LAST_ERROR.lock() {
        Ok(guard) => guard
            .as_ref()
            .map(|s| s.as_ptr())
            .unwrap_or(std::ptr::null()),
        Err(_) => std::ptr::null(),
    }
}

// ---------------------------------------------------------------------------
// SHA-1
// ---------------------------------------------------------------------------

pub fn sha1(data: &[u8]) -> [u8; 20] {
    let mut h: [u32; 5] = [0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0];
    let mut msg = data.to_vec();
    let bit_len = (data.len() as u64) * 8;
    msg.push(0x80);
    while msg.len() % 64 != 56 {
        msg.push(0);
    }
    msg.extend_from_slice(&bit_len.to_be_bytes());
    for chunk in msg.chunks_exact(64) {
        let mut w = [0u32; 80];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                chunk[i * 4],
                chunk[i * 4 + 1],
                chunk[i * 4 + 2],
                chunk[i * 4 + 3],
            ]);
        }
        for i in 16..80 {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }
        let (mut a, mut b, mut c, mut d, mut e) = (h[0], h[1], h[2], h[3], h[4]);
        for (i, wi) in w.iter().enumerate() {
            let (f, k) = match i {
                0..=19 => ((b & c) | ((!b) & d), 0x5A827999),
                20..=39 => (b ^ c ^ d, 0x6ED9EBA1),
                40..=59 => ((b & c) | (b & d) | (c & d), 0x8F1BBCDC),
                _ => (b ^ c ^ d, 0xCA62C1D6),
            };
            let temp = a
                .rotate_left(5)
                .wrapping_add(f)
                .wrapping_add(e)
                .wrapping_add(k)
                .wrapping_add(*wi);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = temp;
        }
        h[0] = h[0].wrapping_add(a);
        h[1] = h[1].wrapping_add(b);
        h[2] = h[2].wrapping_add(c);
        h[3] = h[3].wrapping_add(d);
        h[4] = h[4].wrapping_add(e);
    }
    let mut out = [0u8; 20];
    for (i, word) in h.iter().enumerate() {
        out[i * 4..i * 4 + 4].copy_from_slice(&word.to_be_bytes());
    }
    out
}

#[unsafe(no_mangle)]
pub extern "C" fn bignum_sha1(data: *const u8, len: usize, out: *mut u8) -> c_int {
    if out.is_null() || (len > 0 && data.is_null()) {
        set_error("bignum_sha1: null pointer");
        return -1;
    }
    let bytes = if len == 0 {
        &[][..]
    } else {
        unsafe { std::slice::from_raw_parts(data, len) }
    };
    let digest = sha1(bytes);
    unsafe { std::ptr::copy_nonoverlapping(digest.as_ptr(), out, 20) };
    0
}

// ---------------------------------------------------------------------------
// Unsigned little-endian big integers (base 2^32 limbs)
// ---------------------------------------------------------------------------

fn normalize(v: &mut Vec<u32>) {
    while v.last() == Some(&0) {
        v.pop();
    }
}

fn from_le(bytes: &[u8]) -> Vec<u32> {
    let mut out = Vec::with_capacity(bytes.len().div_ceil(4));
    for chunk in bytes.chunks(4) {
        let mut b = [0u8; 4];
        b[..chunk.len()].copy_from_slice(chunk);
        out.push(u32::from_le_bytes(b));
    }
    normalize(&mut out);
    out
}

fn to_le(v: &[u32]) -> Vec<u8> {
    let mut out = Vec::with_capacity(v.len() * 4);
    for (i, word) in v.iter().enumerate() {
        let b = word.to_le_bytes();
        if i + 1 == v.len() {
            let significant = 32 - word.leading_zeros() as usize;
            let n = significant.div_ceil(8);
            out.extend_from_slice(&b[..n]);
        } else {
            out.extend_from_slice(&b);
        }
    }
    out
}

fn cmp(a: &[u32], b: &[u32]) -> std::cmp::Ordering {
    if a.len() != b.len() {
        return a.len().cmp(&b.len());
    }
    for i in (0..a.len()).rev() {
        if a[i] != b[i] {
            return a[i].cmp(&b[i]);
        }
    }
    std::cmp::Ordering::Equal
}

fn sub(a: &[u32], b: &[u32]) -> Vec<u32> {
    // Requires a >= b.
    let mut out = Vec::with_capacity(a.len());
    let mut borrow = 0i64;
    for (i, &word) in a.iter().enumerate() {
        let ai = word as i64;
        let bi = *b.get(i).unwrap_or(&0) as i64;
        let mut d = ai - bi - borrow;
        if d < 0 {
            d += 1i64 << 32;
            borrow = 1;
        } else {
            borrow = 0;
        }
        out.push(d as u32);
    }
    normalize(&mut out);
    out
}

fn mul(a: &[u32], b: &[u32]) -> Vec<u32> {
    if a.is_empty() || b.is_empty() {
        return Vec::new();
    }
    let mut out = vec![0u32; a.len() + b.len()];
    for (i, &ai) in a.iter().enumerate() {
        let mut carry = 0u64;
        for (j, &bj) in b.iter().enumerate() {
            let idx = i + j;
            let cur = out[idx] as u64 + ai as u64 * bj as u64 + carry;
            out[idx] = cur as u32;
            carry = cur >> 32;
        }
        let mut idx = i + b.len();
        while carry != 0 {
            let cur = out[idx] as u64 + carry;
            out[idx] = cur as u32;
            carry = cur >> 32;
            idx += 1;
        }
    }
    normalize(&mut out);
    out
}

fn shl1(v: &mut Vec<u32>, bit: bool) {
    let mut carry = u32::from(bit);
    for word in v.iter_mut() {
        let next = *word >> 31;
        *word = (*word << 1) | carry;
        carry = next;
    }
    if carry != 0 {
        v.push(carry);
    }
}

fn mod_reduce(a: &[u32], m: &[u32]) -> Vec<u32> {
    // Bitwise long division. m is known non-empty here.
    let mut r: Vec<u32> = Vec::new();
    let bits = a.len() * 32;
    for i in (0..bits).rev() {
        let bit = ((a[i / 32] >> (i % 32)) & 1) == 1;
        shl1(&mut r, bit);
        if cmp(&r, m) != std::cmp::Ordering::Less {
            r = sub(&r, m);
        }
    }
    normalize(&mut r);
    r
}

fn powmod(base: &[u32], exp: &[u32], modulus: &[u32]) -> Result<Vec<u32>, String> {
    if modulus.is_empty() {
        return Err("bignum: modulus must be non-zero".into());
    }
    let mut one = vec![1u32];
    normalize(&mut one);
    if modulus.len() == 1 && modulus[0] == 1 {
        return Ok(Vec::new());
    }
    let base_mod = mod_reduce(base, modulus);
    let mut result = mod_reduce(&one, modulus);
    let bits = exp.len() * 32;
    for i in (0..bits).rev() {
        result = mod_reduce(&mul(&result, &result), modulus);
        if ((exp[i / 32] >> (i % 32)) & 1) == 1 {
            result = mod_reduce(&mul(&result, &base_mod), modulus);
        }
    }
    Ok(result)
}

#[unsafe(no_mangle)]
pub extern "C" fn bignum_powmod(
    base: *const u8,
    base_len: usize,
    exp: *const u8,
    exp_len: usize,
    modulus: *const u8,
    modulus_len: usize,
    out: *mut u8,
    out_cap: usize,
) -> c_int {
    if out.is_null()
        || (base_len > 0 && base.is_null())
        || (exp_len > 0 && exp.is_null())
        || (modulus_len > 0 && modulus.is_null())
    {
        set_error("bignum_powmod: null pointer");
        return -1;
    }
    let slice = |ptr: *const u8, len: usize| -> &[u8] {
        if len == 0 {
            &[]
        } else {
            unsafe { std::slice::from_raw_parts(ptr, len) }
        }
    };
    let b = from_le(slice(base, base_len));
    let e = from_le(slice(exp, exp_len));
    let m = from_le(slice(modulus, modulus_len));
    match powmod(&b, &e, &m) {
        Ok(result) => {
            let bytes = to_le(&result);
            if bytes.len() > out_cap {
                set_error(&format!(
                    "bignum_powmod: output buffer too small ({} > {})",
                    bytes.len(),
                    out_cap
                ));
                return -1;
            }
            if !bytes.is_empty() {
                unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr(), out, bytes.len()) };
            }
            bytes.len() as c_int
        }
        Err(err) => {
            set_error(&err);
            -1
        }
    }
}

// Unit tests also exercise the pure Rust algorithms on the host target.
#[cfg(test)]
mod tests {
    use super::*;

    fn hex(bytes: &[u8]) -> String {
        bytes.iter().map(|b| format!("{b:02X}")).collect()
    }

    fn hex_be(bytes: &[u8]) -> String {
        bytes.iter().rev().map(|b| format!("{b:02X}")).collect()
    }

    #[test]
    fn sha1_known_vectors() {
        assert_eq!(
            hex(&sha1(b"abc")),
            "A9993E364706816ABA3E25717850C26C9CD0D89D"
        );
        assert_eq!(hex(&sha1(b"")), "DA39A3EE5E6B4B0D3255BFEF95601890AFD80709");
        assert_eq!(sha1(b"message digest").len(), 20);
    }

    fn big(hex: &str) -> Vec<u8> {
        // decode big-endian hex to little-endian bytes
        let mut clean: String = hex.chars().filter(|c| !c.is_whitespace()).collect();
        if clean.len() % 2 == 1 {
            clean.insert(0, '0');
        }
        let mut v = Vec::new();
        let mut i = clean.len();
        while i >= 2 {
            v.push(u8::from_str_radix(&clean[i - 2..i], 16).unwrap());
            i -= 2;
        }
        v
    }

    #[test]
    fn powmod_matches_sim_vectors() {
        let r = powmod(
            &from_le(&big("02")),
            &from_le(&big("03")),
            &from_le(&big("0D")),
        )
        .unwrap();
        assert_eq!(hex_be(&to_le(&r)), "08");
        let r = powmod(
            &from_le(&big("05")),
            &from_le(&big("75")),
            &from_le(&big("13")),
        )
        .unwrap();
        assert_eq!(hex_be(&to_le(&r)), "01");
        let r = powmod(
            &from_le(&big(
                "936F675CC81E74EF5E8E25D940ED904759531985D5D9DC9F81818E811892F902B",
            )),
            &from_le(&big("11E20B8F6B0D549B6F03675A1600A35A")),
            &from_le(&big(
                "D23F0824128B2F330C5C7FD0A6A3A4506513270E269E0D37F2A74DE452E6B439",
            )),
        )
        .unwrap();
        assert_eq!(
            hex_be(&to_le(&r)),
            "148B9714C22AAEDCFD4181B738B820A27F2591B3BAC74DD7E5BE158CCE1A1922"
        );
    }
}
