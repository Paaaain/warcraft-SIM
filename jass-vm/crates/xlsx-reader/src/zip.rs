//! Minimal ZIP reader + raw DEFLATE (RFC 1951) inflater.
//! XLSX files are ZIP archives; supporting stored and deflated entries (and
//! ZIP64 central-directory records) covers files produced by Excel, LibreOffice,
//! openpyxl, SheetJS and other common writers.

use std::collections::HashMap;

#[derive(Clone, Debug)]
struct Entry {
    name: String,
    method: u16,
    flags: u16,
    compressed_size: u64,
    uncompressed_size: u64,
    local_offset: u64,
}

pub struct Archive {
    data: Vec<u8>,
    entries: Vec<Entry>,
    by_name: HashMap<String, usize>,
    by_lower: HashMap<String, usize>,
}

impl Archive {
    pub fn open(data: Vec<u8>) -> Result<Self, String> {
        if data.starts_with(b"\xD0\xCF\x11\xE0") {
            return Err(
                "这是旧版 OLE .xls/.xlsb 容器，不是 OOXML .xlsx（仅支持 xlsx/xlsm）".into(),
            );
        }
        if data.len() < 22 {
            return Err("不是有效的 xlsx/zip：文件过短".into());
        }
        let eocd = find_eocd(&data).ok_or_else(|| {
            if data.starts_with(b"PK\x03\x04") || data.starts_with(b"PK\x05\x06") {
                "xlsx/zip 缺少目录结束记录（文件可能被截断）".to_string()
            } else if data.starts_with(b"\xD0\xCF\x11\xE0") {
                "这是旧版 OLE .xls/.xlsb 容器，不是 OOXML .xlsx（仅支持 xlsx/xlsm）".into()
            } else {
                "不是有效的 xlsx/zip（找不到 EOCD）".into()
            }
        })?;
        let mut total_entries = read_u16(&data, eocd + 10) as u64;
        let mut cd_offset = read_u32(&data, eocd + 16) as u64;
        let mut cd_size = read_u32(&data, eocd + 12) as u64;

        // ZIP64: locator sits immediately before the classic EOCD.
        if (eocd >= 20) && read_u32_slice(&data, eocd - 20) == 0x07064b50 {
            let z64_off = read_u64(&data, eocd - 12);
            if z64_off + 56 <= data.len() as u64 && read_u32(&data, z64_off as usize) == 0x06064b50
            {
                total_entries = read_u64(&data, z64_off as usize + 32);
                cd_size = read_u64(&data, z64_off as usize + 40);
                cd_offset = read_u64(&data, z64_off as usize + 48);
            }
        }
        if cd_offset + cd_size > data.len() as u64 {
            return Err("xlsx/zip 中央目录越界".into());
        }
        let mut entries = Vec::with_capacity(total_entries as usize);
        let mut pos = cd_offset as usize;
        for _ in 0..total_entries {
            if pos + 46 > data.len() || read_u32(&data, pos) != 0x02014b50 {
                return Err("xlsx/zip 中央目录条目损坏".into());
            }
            let flags = read_u16(&data, pos + 8);
            let method = read_u16(&data, pos + 10);
            let mut compressed_size = read_u32(&data, pos + 20) as u64;
            let mut uncompressed_size = read_u32(&data, pos + 24) as u64;
            let name_len = read_u16(&data, pos + 28) as usize;
            let extra_len = read_u16(&data, pos + 30) as usize;
            let comment_len = read_u16(&data, pos + 32) as usize;
            let mut local_offset = read_u32(&data, pos + 42) as u64;
            let name_start = pos + 46;
            let name_end = name_start + name_len;
            if name_end + extra_len + comment_len > data.len() {
                return Err("xlsx/zip 文件名/扩展字段越界".into());
            }
            let name = normalize_name(&decode_entry_name(&data[name_start..name_end], flags));
            let extra = &data[name_end..name_end + extra_len];
            if uncompressed_size == u32::MAX as u64
                || compressed_size == u32::MAX as u64
                || local_offset == u32::MAX as u64
            {
                parse_zip64_extra(
                    extra,
                    &mut uncompressed_size,
                    &mut compressed_size,
                    &mut local_offset,
                );
            }
            entries.push(Entry {
                name,
                method,
                flags,
                compressed_size,
                uncompressed_size,
                local_offset,
            });
            pos = name_end + extra_len + comment_len;
        }
        let mut by_name = HashMap::new();
        let mut by_lower = HashMap::new();
        for (i, e) in entries.iter().enumerate() {
            by_name.entry(e.name.clone()).or_insert(i);
            by_lower.entry(e.name.to_ascii_lowercase()).or_insert(i);
        }
        Ok(Self {
            data,
            entries,
            by_name,
            by_lower,
        })
    }

    pub fn names(&self) -> Vec<String> {
        self.entries.iter().map(|e| e.name.clone()).collect()
    }

    pub fn has(&self, name: &str) -> bool {
        self.find(name).is_some()
    }

    fn find(&self, name: &str) -> Option<&Entry> {
        let n = normalize_name(name);
        self.by_name
            .get(&n)
            .or_else(|| self.by_lower.get(&n.to_ascii_lowercase()))
            .map(|i| &self.entries[*i])
    }

    pub fn read(&self, name: &str) -> Result<Option<Vec<u8>>, String> {
        let Some(entry) = self.find(name) else {
            return Ok(None);
        };
        if entry.flags & 0x0001 != 0 {
            return Err("xlsx 条目已加密（不支持加密工作簿）".into());
        }
        let off = entry.local_offset as usize;
        if off + 30 > self.data.len() || read_u32(&self.data, off) != 0x04034b50 {
            return Err(format!("xlsx/zip 本地文件头损坏: {}", entry.name));
        }
        let name_len = read_u16(&self.data, off + 26) as usize;
        let extra_len = read_u16(&self.data, off + 28) as usize;
        let start = off + 30 + name_len + extra_len;
        let end = start + entry.compressed_size as usize;
        if end > self.data.len() {
            return Err(format!("xlsx/zip 数据越界: {}", entry.name));
        }
        let compressed = &self.data[start..end];
        let out = match entry.method {
            0 => compressed.to_vec(),
            8 => inflate_raw(compressed, entry.uncompressed_size as usize)?,
            other => return Err(format!("xlsx/zip 不支持的压缩方法 {other}: {}", entry.name)),
        };
        Ok(Some(out))
    }
}

fn normalize_name(name: &str) -> String {
    let mut s = name.replace('\\', "/");
    while let Some(rest) = s.strip_prefix('/') {
        s = rest.to_string();
    }
    s
}

fn decode_entry_name(bytes: &[u8], flags: u16) -> String {
    if flags & 0x0800 != 0 {
        String::from_utf8_lossy(bytes).into_owned()
    } else {
        // CP437-ish fallback; names in xlsx are normally UTF-8 flagged.
        let mut out = String::new();
        for b in bytes {
            out.push(match *b {
                0x80..=0x9f => char::from_u32(*b as u32).unwrap_or('?'),
                _ => *b as char,
            });
        }
        out
    }
}

fn parse_zip64_extra(extra: &[u8], uncomp: &mut u64, comp: &mut u64, offset: &mut u64) {
    let mut p = 0;
    while p + 4 <= extra.len() {
        let id = u16::from_le_bytes([extra[p], extra[p + 1]]);
        let len = u16::from_le_bytes([extra[p + 2], extra[p + 3]]) as usize;
        p += 4;
        if p + len > extra.len() {
            break;
        }
        if id == 0x0001 {
            let mut q = p;
            let take = |q: &mut usize| -> u64 {
                if *q + 8 <= p + len {
                    let v = u64::from_le_bytes(extra[*q..*q + 8].try_into().unwrap());
                    *q += 8;
                    v
                } else {
                    0
                }
            };
            if *uncomp == u32::MAX as u64 {
                *uncomp = take(&mut q);
            }
            if *comp == u32::MAX as u64 {
                *comp = take(&mut q);
            }
            if *offset == u32::MAX as u64 {
                *offset = take(&mut q);
            }
        }
        p += len;
    }
}

fn find_eocd(data: &[u8]) -> Option<usize> {
    let start = data.len().saturating_sub(65_557);
    (start..=data.len().saturating_sub(22))
        .rev()
        .find(|&i| read_u32(data, i) == 0x06054b50)
}

fn read_u16(data: &[u8], off: usize) -> u16 {
    u16::from_le_bytes([data[off], data[off + 1]])
}
fn read_u32_slice(data: &[u8], off: usize) -> u32 {
    u32::from_le_bytes(data[off..off + 4].try_into().unwrap())
}
fn read_u32(data: &[u8], off: usize) -> u32 {
    read_u32_slice(data, off)
}
fn read_u64(data: &[u8], off: usize) -> u64 {
    u64::from_le_bytes(data[off..off + 8].try_into().unwrap())
}

// ---------------------------------------------------------------------------
// Raw DEFLATE (RFC 1951)
// ---------------------------------------------------------------------------

struct BitReader<'a> {
    data: &'a [u8],
    pos: usize,
    bit: u32,
    value: u32,
}

impl<'a> BitReader<'a> {
    fn new(data: &'a [u8]) -> Self {
        Self {
            data,
            pos: 0,
            bit: 0,
            value: 0,
        }
    }

    fn need(&mut self, n: u32) -> Result<(), String> {
        while self.bit < n {
            if self.pos >= self.data.len() {
                return Err("deflate 数据提前结束".into());
            }
            self.value |= (self.data[self.pos] as u32) << self.bit;
            self.pos += 1;
            self.bit += 8;
        }
        Ok(())
    }

    fn bits(&mut self, n: u32) -> Result<u32, String> {
        if n == 0 {
            return Ok(0);
        }
        self.need(n)?;
        let v = self.value & ((1u32 << n) - 1);
        self.value >>= n;
        self.bit -= n;
        Ok(v)
    }

    fn align(&mut self) {
        let drop = self.bit & 7;
        self.value >>= drop;
        self.bit -= drop;
        // Any whole bytes still buffered belong to the byte boundary too.
        while self.bit >= 8 {
            self.bit -= 8;
            self.pos = self.pos.saturating_sub(1);
        }
        self.value = 0;
        self.bit = 0;
    }
}

#[derive(Clone, Copy)]
struct HuffCode {
    code: u32,
    len: u8,
    sym: u16,
}

fn build_huffman(lengths: &[u8]) -> Result<Vec<HuffCode>, String> {
    let max_bits = lengths.iter().copied().max().unwrap_or(0) as usize;
    if max_bits == 0 {
        return Ok(Vec::new());
    }
    if max_bits > 15 {
        return Err("deflate 霍夫曼码长非法".into());
    }
    let mut bl_count = vec![0u32; max_bits + 1];
    for &l in lengths {
        if l > 0 {
            bl_count[l as usize] += 1;
        }
    }
    let mut next_code = vec![0u32; max_bits + 1];
    let mut code = 0u32;
    for bits in 1..=max_bits {
        code = (code + bl_count[bits - 1]) << 1;
        next_code[bits] = code;
    }
    let mut out = Vec::new();
    for (sym, &len) in lengths.iter().enumerate() {
        if len > 0 {
            let l = len as usize;
            out.push(HuffCode {
                code: next_code[l],
                len,
                sym: sym as u16,
            });
            next_code[l] += 1;
        }
    }
    Ok(out)
}

fn decode_symbol(br: &mut BitReader, table: &[HuffCode]) -> Result<u16, String> {
    let mut code = 0u32;
    for len in 1..=15u8 {
        code = (code << 1) | br.bits(1)?;
        // Canonical code is transmitted MSB-first; our bit reader is LSB-first.
        for item in table {
            if item.len == len && item.code == code {
                return Ok(item.sym);
            }
        }
        if table.iter().all(|c| c.len < len) {
            break;
        }
    }
    Err("deflate 无法解码霍夫曼符号".into())
}

const LEN_BASE: [u16; 29] = [
    3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131,
    163, 195, 227, 258,
];
const LEN_EXTRA: [u8; 29] = [
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0,
];
const DIST_BASE: [u16; 30] = [
    1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537,
    2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
];
const DIST_EXTRA: [u8; 30] = [
    0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13,
    13,
];
const CL_ORDER: [usize; 19] = [
    16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15,
];

pub fn inflate_raw(data: &[u8], hint: usize) -> Result<Vec<u8>, String> {
    let mut br = BitReader::new(data);
    let mut out = Vec::with_capacity(hint.min(64 * 1024 * 1024));
    loop {
        let last = br.bits(1)? == 1;
        let typ = br.bits(2)?;
        match typ {
            0 => {
                br.align();
                if br.pos + 4 > br.data.len() {
                    return Err("deflate 存储块缺失长度".into());
                }
                let len = u16::from_le_bytes([br.data[br.pos], br.data[br.pos + 1]]) as usize;
                let nlen = u16::from_le_bytes([br.data[br.pos + 2], br.data[br.pos + 3]]) as usize;
                if len != (!nlen & 0xffff) {
                    return Err("deflate 存储块长度校验失败".into());
                }
                br.pos += 4;
                if br.pos + len > br.data.len() {
                    return Err("deflate 存储块越界".into());
                }
                out.extend_from_slice(&br.data[br.pos..br.pos + len]);
                br.pos += len;
            }
            1 | 2 => {
                let (lit, dist) = if typ == 1 {
                    let mut ll = vec![0u8; 288];
                    for (i, l) in ll.iter_mut().enumerate() {
                        *l = if i < 144 {
                            8
                        } else if i < 256 {
                            9
                        } else if i < 280 {
                            7
                        } else {
                            8
                        };
                    }
                    (build_huffman(&ll)?, build_huffman(&[5u8; 32])?)
                } else {
                    let hlit = br.bits(5)? as usize + 257;
                    let hdist = br.bits(5)? as usize + 1;
                    let hclen = br.bits(4)? as usize + 4;
                    if hlit > 286 || hdist > 30 {
                        return Err("deflate 动态块码表过大".into());
                    }
                    let mut cl_lengths = [0u8; 19];
                    for i in 0..hclen {
                        cl_lengths[CL_ORDER[i]] = br.bits(3)? as u8;
                    }
                    let cl_table = build_huffman(&cl_lengths)?;
                    let mut lengths = Vec::with_capacity(hlit + hdist);
                    while lengths.len() < hlit + hdist {
                        let sym = decode_symbol(&mut br, &cl_table)?;
                        match sym {
                            0..=15 => lengths.push(sym as u8),
                            16 => {
                                let prev = *lengths
                                    .last()
                                    .ok_or_else(|| "deflate repeat 无前值".to_string())?;
                                let n = br.bits(2)? as usize + 3;
                                lengths.extend(std::iter::repeat_n(prev, n));
                            }
                            17 => {
                                let n = br.bits(3)? as usize + 3;
                                lengths.extend(std::iter::repeat_n(0u8, n));
                            }
                            18 => {
                                let n = br.bits(7)? as usize + 11;
                                lengths.extend(std::iter::repeat_n(0u8, n));
                            }
                            _ => return Err("deflate 码长符号非法".into()),
                        }
                    }
                    if lengths.len() != hlit + hdist {
                        return Err("deflate 码长数量不符".into());
                    }
                    (
                        build_huffman(&lengths[..hlit])?,
                        build_huffman(&lengths[hlit..])?,
                    )
                };
                loop {
                    let sym = decode_symbol(&mut br, &lit)?;
                    match sym {
                        0..=255 => out.push(sym as u8),
                        256 => break,
                        257..=285 => {
                            let idx = (sym - 257) as usize;
                            let len =
                                LEN_BASE[idx] as usize + br.bits(LEN_EXTRA[idx] as u32)? as usize;
                            let dcode = decode_symbol(&mut br, &dist)? as usize;
                            if dcode >= DIST_BASE.len() {
                                return Err("deflate 距离符号非法".into());
                            }
                            let distance = DIST_BASE[dcode] as usize
                                + br.bits(DIST_EXTRA[dcode] as u32)? as usize;
                            if distance == 0 || distance > out.len() {
                                return Err("deflate 回溯距离越界".into());
                            }
                            for _ in 0..len {
                                let b = out[out.len() - distance];
                                out.push(b);
                            }
                        }
                        _ => return Err("deflate 字面量符号非法".into()),
                    }
                }
            }
            _ => return Err("deflate 块类型非法".into()),
        }
        if last {
            break;
        }
    }
    Ok(out)
}
