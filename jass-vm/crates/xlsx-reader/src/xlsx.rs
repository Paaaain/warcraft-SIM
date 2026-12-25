use std::collections::HashMap;

use crate::json::Value;
use crate::xml::{self, Node};
use crate::zip::Archive;

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------

fn obj(entries: Vec<(&str, Value)>) -> Value {
    Value::obj(entries)
}

fn s(v: impl Into<String>) -> Value {
    Value::Str(v.into())
}

fn opt(v: Option<&str>) -> Value {
    v.map(s).unwrap_or(Value::Null)
}

fn attr<'a>(node: &'a Node, name: &str) -> Option<&'a str> {
    node.attr(name)
}

fn attr_i(node: &Node, name: &str) -> Value {
    node.attr_i64(name).map(Value::Int).unwrap_or(Value::Null)
}

fn attr_b(node: &Node, name: &str, default: bool) -> Value {
    Value::Bool(node.attr_bool(name, default))
}

fn attr_f(node: &Node, name: &str) -> Value {
    node.attr_f64(name).map(Value::Num).unwrap_or(Value::Null)
}

fn decode_part(archive: &Archive, name: &str) -> Result<Option<Node>, String> {
    let Some(bytes) = archive.read(name)? else {
        return Ok(None);
    };
    let text = xml::decode_xml_bytes(&bytes)?;
    Ok(Some(xml::parse(&text)?))
}

fn required_part(archive: &Archive, name: &str) -> Result<Node, String> {
    decode_part(archive, name)?.ok_or_else(|| format!("xlsx 缺少必要部件: {name}"))
}

fn rels_path_for(part: &str) -> String {
    if part.is_empty() {
        return "_rels/.rels".into();
    }
    let (dir, file) = match part.rfind('/') {
        Some(i) => (&part[..i], &part[i + 1..]),
        None => ("", part),
    };
    if dir.is_empty() {
        format!("_rels/{file}.rels")
    } else {
        format!("{dir}/_rels/{file}.rels")
    }
}

fn normalize_part(path: &str) -> String {
    let mut parts: Vec<&str> = Vec::new();
    let replaced = path.replace('\\', "/");
    for p in replaced.split('/') {
        match p {
            "" | "." => {}
            ".." => {
                parts.pop();
            }
            other => parts.push(other),
        }
    }
    parts.join("/")
}

fn resolve_target(base_part: &str, target: &str) -> String {
    if target.contains("://") || target.starts_with('#') {
        return target.to_string();
    }
    let t = target.replace('\\', "/");
    if t.starts_with('/') {
        return normalize_part(t.trim_start_matches('/'));
    }
    let base_dir = match base_part.rfind('/') {
        Some(i) => &base_part[..i],
        None => "",
    };
    if base_dir.is_empty() {
        normalize_part(&t)
    } else {
        normalize_part(&format!("{base_dir}/{t}"))
    }
}

#[derive(Clone, Debug)]
struct Rel {
    id: String,
    rel_type: String,
    target: String,
    mode: Option<String>,
}

fn parse_rels(archive: &Archive, part: &str) -> HashMap<String, Rel> {
    let mut out = HashMap::new();
    let rp = rels_path_for(part);
    let Ok(Some(root)) = decode_part(archive, &rp) else {
        return out;
    };
    for rel in root
        .children
        .iter()
        .filter(|n| n.local_name() == "Relationship")
    {
        let id = attr(rel, "Id").unwrap_or("").to_string();
        let rel_type = attr(rel, "Type").unwrap_or("").to_string();
        let target_raw = attr(rel, "Target").unwrap_or("");
        let mode = attr(rel, "TargetMode").map(|v| v.to_string());
        let target = if mode.as_deref() == Some("External") {
            target_raw.to_string()
        } else {
            resolve_target(part, target_raw)
        };
        if !id.is_empty() {
            out.insert(
                id.clone(),
                Rel {
                    id,
                    rel_type,
                    target,
                    mode,
                },
            );
        }
    }
    out
}

fn rel_by_type<'a>(rels: &'a HashMap<String, Rel>, suffix: &str) -> Option<&'a Rel> {
    rels.values().find(|r| r.rel_type.ends_with(suffix))
}

fn rel_obj(rel: &Rel) -> Value {
    obj(vec![
        ("id", s(&rel.id)),
        ("type", s(&rel.rel_type)),
        ("target", s(&rel.target)),
        (
            "mode",
            rel.mode.clone().map(Value::Str).unwrap_or(Value::Null),
        ),
    ])
}

fn rels_obj(rels: &HashMap<String, Rel>) -> Value {
    let mut list: Vec<&Rel> = rels.values().collect();
    list.sort_by(|a, b| a.id.cmp(&b.id));
    Value::Array(list.into_iter().map(rel_obj).collect())
}

// ---------------------------------------------------------------------------
// Cell references / ranges
// ---------------------------------------------------------------------------

fn parse_cell_ref(cell_ref: &str) -> Option<(u32, u32)> {
    let text = cell_ref.trim().replace('$', "");
    let mut col = 0u32;
    let mut i = 0usize;
    let bytes = text.as_bytes();
    while i < bytes.len() && bytes[i].is_ascii_alphabetic() {
        col = col * 26 + (bytes[i].to_ascii_uppercase() - b'A' + 1) as u32;
        i += 1;
    }
    if col == 0 || i == bytes.len() {
        return None;
    }
    let row = text[i..].parse::<u32>().ok()?;
    if row == 0 || col > 16384 || row > 1_048_576 {
        return None;
    }
    Some((row, col))
}

fn col_letters(mut col: u32) -> String {
    let mut chars = Vec::new();
    while col > 0 {
        let rem = (col - 1) % 26;
        chars.push((b'A' + rem as u8) as char);
        col = (col - 1) / 26;
    }
    chars.iter().rev().collect()
}

fn cell_address(row: u32, col: u32) -> String {
    format!("{}{}", col_letters(col), row)
}

fn parse_range(range: &str) -> Option<(u32, u32, u32, u32)> {
    let r = range.trim().split(' ').next().unwrap_or(range);
    let mut pieces = r.split(':');
    let a = parse_cell_ref(pieces.next()?)?;
    let b = match pieces.next() {
        Some(x) => parse_cell_ref(x)?,
        None => a,
    };
    Some((a.0.min(b.0), a.1.min(b.1), a.0.max(b.0), a.1.max(b.1)))
}

fn range_bounds(range: Option<&str>) -> Value {
    let Some(r) = range else {
        return obj(vec![
            ("min_row", Value::Int(0)),
            ("min_col", Value::Int(0)),
            ("max_row", Value::Int(0)),
            ("max_col", Value::Int(0)),
        ]);
    };
    match parse_range(r) {
        Some((r1, c1, r2, c2)) => obj(vec![
            ("min_row", Value::Int(r1 as i64)),
            ("min_col", Value::Int(c1 as i64)),
            ("max_row", Value::Int(r2 as i64)),
            ("max_col", Value::Int(c2 as i64)),
        ]),
        None => Value::Null,
    }
}

fn translate_shared_formula(formula: &str, drow: i64, dcol: i64) -> String {
    if drow == 0 && dcol == 0 {
        return formula.to_string();
    }
    let bytes = formula.as_bytes();
    let mut out = String::with_capacity(formula.len() + 8);
    let mut i = 0usize;
    let mut in_string = false;
    while i < bytes.len() {
        if bytes[i] == b'"' {
            in_string = !in_string;
            out.push('"');
            i += 1;
            continue;
        }
        if in_string {
            out.push(bytes[i] as char);
            i += 1;
            continue;
        }
        if bytes[i] == b'$' || bytes[i].is_ascii_alphabetic() {
            // Try a cell reference or a range part: [$]?COL[$]?ROW
            let start = i;
            let mut j = i;
            let abs_col = bytes.get(j) == Some(&b'$');
            if abs_col {
                j += 1;
            }
            let col_start = j;
            while j < bytes.len() && bytes[j].is_ascii_alphabetic() {
                j += 1;
            }
            let col_len = j - col_start;
            let abs_row = bytes.get(j) == Some(&b'$');
            if abs_row {
                j += 1;
            }
            let row_start = j;
            while j < bytes.len() && bytes[j].is_ascii_digit() {
                j += 1;
            }
            let row_len = j - row_start;
            let prev_is_ident =
                start > 0 && (bytes[start - 1].is_ascii_alphanumeric() || bytes[start - 1] == b'_');
            let next_is_ident =
                j < bytes.len() && (bytes[j].is_ascii_alphanumeric() || bytes[j] == b'_');
            if (1..=3).contains(&col_len) && row_len >= 1 && !prev_is_ident && !next_is_ident {
                let col_str = &formula[col_start..col_start + col_len];
                let row_str = &formula[row_start..row_start + row_len];
                let mut col = 0i64;
                for ch in col_str.bytes() {
                    col = col * 26 + (ch.to_ascii_uppercase() - b'A' + 1) as i64;
                }
                let row = row_str.parse::<i64>().unwrap_or(0);
                if (1..=16384).contains(&col) && (1..=1_048_576).contains(&row) {
                    let new_col = if abs_col { col } else { col + dcol };
                    let new_row = if abs_row { row } else { row + drow };
                    if (1..=16384).contains(&new_col) && (1..=1_048_576).contains(&new_row) {
                        if abs_col {
                            out.push('$');
                        }
                        out.push_str(&col_letters(new_col as u32));
                        if abs_row {
                            out.push('$');
                        }
                        out.push_str(&new_row.to_string());
                        i = j;
                        continue;
                    }
                }
            }
        }
        // Non-ASCII UTF-8 bytes need to be copied carefully by chars.
        if bytes[i].is_ascii() {
            out.push(bytes[i] as char);
            i += 1;
        } else {
            let ch = formula[i..].chars().next().unwrap_or('?');
            out.push(ch);
            i += ch.len_utf8();
        }
    }
    out
}

// ---------------------------------------------------------------------------
// Styles / number formats
// ---------------------------------------------------------------------------

const BUILTIN_FORMATS: &[(u32, &str)] = &[
    (0, "General"),
    (1, "0"),
    (2, "0.00"),
    (3, "#,##0"),
    (4, "#,##0.00"),
    (5, "$#,##0_);($#,##0)"),
    (6, "$#,##0_);[Red]($#,##0)"),
    (7, "$#,##0.00_);($#,##0.00)"),
    (8, "$#,##0.00_);[Red]($#,##0.00)"),
    (9, "0%"),
    (10, "0.00%"),
    (11, "0.00E+00"),
    (12, "# ?/?"),
    (13, "# ??/??"),
    (14, "mm-dd-yy"),
    (15, "d-mmm-yy"),
    (16, "d-mmm"),
    (17, "mmm-yy"),
    (18, "h:mm AM/PM"),
    (19, "h:mm:ss AM/PM"),
    (20, "h:mm"),
    (21, "h:mm:ss"),
    (22, "m/d/yy h:mm"),
    (37, "#,##0 ;(#,##0)"),
    (38, "#,##0 ;[Red](#,##0)"),
    (39, "#,##0.00;(#,##0.00)"),
    (40, "#,##0.00;[Red](#,##0.00)"),
    (45, "mm:ss"),
    (46, "[h]:mm:ss"),
    (47, "mmss.0"),
    (48, "##0.0E+0"),
    (49, "@"),
];

fn builtin_format(id: u32) -> Option<&'static str> {
    BUILTIN_FORMATS
        .iter()
        .find(|(i, _)| *i == id)
        .map(|(_, f)| *f)
}

fn is_date_format(format: &str) -> bool {
    let mut cleaned = String::new();
    let mut in_quote = false;
    let mut bracket = 0i32;
    for ch in format.chars() {
        if ch == '"' {
            in_quote = !in_quote;
            continue;
        }
        if in_quote {
            continue;
        }
        if ch == '[' {
            bracket += 1;
            continue;
        }
        if ch == ']' {
            bracket = (bracket - 1).max(0);
            continue;
        }
        if bracket == 0 {
            cleaned.push(ch.to_ascii_lowercase());
        }
    }
    // Strip escaped literals like \d and section color remnants.
    let cleaned: String = cleaned
        .split(';')
        .next()
        .unwrap_or("")
        .chars()
        .filter(|c| c.is_ascii_alphabetic() || *c == ':' || *c == '/' || *c == '-')
        .collect();
    let has_date = cleaned.contains('y') || cleaned.contains('d');
    let has_time = cleaned.contains('h') || cleaned.contains('s');
    let has_ampm = cleaned.contains("am/pm") || cleaned.contains("a/p");
    // A bare 'm' is month in date contexts and minute in time contexts.
    has_date || has_time || has_ampm
}

fn date_format_kind(format: &str) -> (bool, bool) {
    let mut cleaned = String::new();
    let mut in_quote = false;
    let mut bracket = 0i32;
    for ch in format.chars() {
        if ch == '"' {
            in_quote = !in_quote;
            continue;
        }
        if in_quote {
            continue;
        }
        if ch == '[' {
            bracket += 1;
            continue;
        }
        if ch == ']' {
            bracket = (bracket - 1).max(0);
            continue;
        }
        if bracket == 0 {
            cleaned.push(ch.to_ascii_lowercase());
        }
    }
    let cleaned: String = cleaned
        .split(';')
        .next()
        .unwrap_or("")
        .chars()
        .filter(|c| c.is_ascii_alphabetic() || *c == ':' || *c == '/' || *c == '-')
        .collect();
    let has_date = cleaned.contains('y') || cleaned.contains('d');
    let has_time = cleaned.contains('h')
        || cleaned.contains('s')
        || cleaned.contains("am/pm")
        || cleaned.contains("a/p");
    (has_date, has_time)
}

fn color_from_node(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for key in [
        "rgb",
        "theme",
        "tint",
        "indexed",
        "auto",
        "themeTint",
        "themeShade",
    ] {
        if let Some(v) = attr(node, key) {
            let val = if key == "rgb" {
                let up = v.to_ascii_uppercase();
                if up.len() == 6 { format!("FF{up}") } else { up }
            } else if key == "auto" {
                "1".to_string()
            } else {
                v.to_string()
            };
            o.push(key, s(val));
        }
    }
    o
}

fn fill_from_node(node: &Node) -> Value {
    let mut o = obj(vec![]);
    if let Some(p) = node.child("patternFill") {
        o.push(
            "pattern",
            obj(vec![
                ("pattern_type", opt(attr(p, "patternType"))),
                (
                    "fg_color",
                    p.child("fgColor")
                        .map(color_from_node)
                        .unwrap_or(Value::Null),
                ),
                (
                    "bg_color",
                    p.child("bgColor")
                        .map(color_from_node)
                        .unwrap_or(Value::Null),
                ),
            ]),
        );
    }
    if let Some(g) = node.child("gradientFill") {
        let mut gv = obj(vec![
            ("type", opt(attr(g, "type"))),
            ("degree", attr_f(g, "degree")),
            ("left", attr_f(g, "left")),
            ("right", attr_f(g, "right")),
            ("top", attr_f(g, "top")),
            ("bottom", attr_f(g, "bottom")),
        ]);
        let stops = g
            .child_children("stop")
            .map(|st| {
                obj(vec![
                    ("position", attr_f(st, "position")),
                    (
                        "color",
                        st.child("color")
                            .map(color_from_node)
                            .unwrap_or(Value::Null),
                    ),
                ])
            })
            .collect();
        gv.push("stops", Value::Array(stops));
        o.push("gradient", gv);
    }
    o
}

fn border_side(node: &Node) -> Value {
    let mut o = obj(vec![("style", opt(attr(node, "style")))]);
    if let Some(c) = node.child("color") {
        o.push("color", color_from_node(c));
    }
    o
}

fn border_from_node(node: &Node) -> Value {
    let mut o = obj(vec![
        ("diagonal_up", attr_b(node, "diagonalUp", false)),
        ("diagonal_down", attr_b(node, "diagonalDown", false)),
        ("outline", attr_b(node, "outline", true)),
    ]);
    for side in [
        "left",
        "right",
        "top",
        "bottom",
        "diagonal",
        "start",
        "end",
        "horizontal",
        "vertical",
    ] {
        if let Some(side_node) = node.child(side) {
            o.push(side, border_side(side_node));
        }
    }
    o
}

fn font_from_node(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for flag in [
        "b", "i", "strike", "condense", "extend", "outline", "shadow",
    ] {
        if let Some(c) = node.child(flag) {
            o.push(flag, Value::Bool(c.attr_bool("val", true)));
        }
    }
    if let Some(u) = node.child("u") {
        o.push("underline", s(attr(u, "val").unwrap_or("single")));
    }
    for (key, tag) in [
        ("name", "name"),
        ("size", "sz"),
        ("family", "family"),
        ("charset", "charset"),
        ("scheme", "scheme"),
        ("vert_align", "vertAlign"),
    ] {
        if let Some(c) = node.child(tag) {
            if let Some(v) = attr(c, "val") {
                o.push(
                    key,
                    if key == "size" || key == "family" || key == "charset" {
                        v.parse::<f64>().map(Value::Num).unwrap_or(s(v))
                    } else {
                        s(v)
                    },
                );
            }
        }
    }
    if let Some(c) = node.child("color") {
        o.push("color", color_from_node(c));
    }
    o
}

fn alignment_from_node(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for key in [
        "horizontal",
        "vertical",
        "textRotation",
        "wrapText",
        "shrinkToFit",
        "indent",
        "relativeIndent",
        "justifyLastLine",
        "readingOrder",
    ] {
        if let Some(v) = attr(node, key) {
            o.push(key, s(v));
        }
    }
    o
}

fn protection_from_node(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for (key, default) in [("locked", true), ("hidden", false)] {
        if attr(node, key).is_some() {
            o.push(key, attr_b(node, key, default));
        }
    }
    o
}

fn xf_from_node(node: &Node, num_fmts: &HashMap<u32, String>) -> Value {
    let num_fmt_id = node.attr_u32("numFmtId").unwrap_or(0);
    let format = num_fmts
        .get(&num_fmt_id)
        .cloned()
        .or_else(|| builtin_format(num_fmt_id).map(|v| v.to_string()))
        .unwrap_or_else(|| "General".into());
    let mut o = obj(vec![
        ("num_fmt_id", Value::Int(num_fmt_id as i64)),
        ("number_format", s(format)),
        ("font_id", Value::Int(node.attr_i64("fontId").unwrap_or(0))),
        ("fill_id", Value::Int(node.attr_i64("fillId").unwrap_or(0))),
        (
            "border_id",
            Value::Int(node.attr_i64("borderId").unwrap_or(0)),
        ),
        ("xf_id", Value::Int(node.attr_i64("xfId").unwrap_or(0))),
        ("quote_prefix", attr_b(node, "quotePrefix", false)),
        ("pivot_button", attr_b(node, "pivotButton", false)),
    ]);
    if let Some(a) = node.child("alignment") {
        o.push("alignment", alignment_from_node(a));
    }
    if let Some(p) = node.child("protection") {
        o.push("protection", protection_from_node(p));
    }
    for flag in [
        "applyNumberFormat",
        "applyFont",
        "applyFill",
        "applyBorder",
        "applyAlignment",
        "applyProtection",
    ] {
        if attr(node, flag).is_some() {
            o.push(flag, attr_b(node, flag, false));
        }
    }
    o
}

#[derive(Clone, Default)]
struct Styles {
    xfs: Vec<Value>,
    xf_formats: Vec<String>,
    xf_date: Vec<bool>,
}

fn parse_styles(node: Option<&Node>) -> Styles {
    let Some(root) = node else {
        return Styles::default();
    };
    let mut num_fmts: HashMap<u32, String> = HashMap::new();
    if let Some(nfs) = root.child("numFmts") {
        for nf in nfs.child_children("numFmt") {
            if let (Some(id), Some(code)) = (nf.attr_u32("numFmtId"), attr(nf, "formatCode")) {
                num_fmts.insert(id, code.to_string());
            }
        }
    }
    let fonts: Vec<Value> = root
        .child("fonts")
        .map(|n| n.child_children("font").map(font_from_node).collect())
        .unwrap_or_default();
    let fills: Vec<Value> = root
        .child("fills")
        .map(|n| n.child_children("fill").map(fill_from_node).collect())
        .unwrap_or_default();
    let borders: Vec<Value> = root
        .child("borders")
        .map(|n| n.child_children("border").map(border_from_node).collect())
        .unwrap_or_default();
    let cell_style_xfs: Vec<Value> = root
        .child("cellStyleXfs")
        .map(|n| {
            n.child_children("xf")
                .map(|x| xf_from_node(x, &num_fmts))
                .collect()
        })
        .unwrap_or_default();
    let mut xfs = Vec::new();
    let mut xf_formats = Vec::new();
    let mut xf_date = Vec::new();
    if let Some(xfs_node) = root.child("cellXfs") {
        for xf in xfs_node.child_children("xf") {
            let v = xf_from_node(xf, &num_fmts);
            let format = v
                .get("number_format")
                .and_then(|v| v.as_str())
                .unwrap_or("General")
                .to_string();
            xf_date.push(is_date_format(&format));
            xf_formats.push(format);
            xfs.push(v);
        }
    }
    let cell_styles: Vec<Value> = root
        .child("cellStyles")
        .map(|n| {
            n.child_children("cellStyle")
                .map(|st| {
                    obj(vec![
                        ("name", opt(attr(st, "name"))),
                        ("xf_id", Value::Int(st.attr_i64("xfId").unwrap_or(0))),
                        ("builtin_id", attr_i(st, "builtinId")),
                        ("hidden", attr_b(st, "hidden", false)),
                        ("custom_builtin", attr_b(st, "customBuiltin", false)),
                    ])
                })
                .collect()
        })
        .unwrap_or_default();
    let dxfs: Vec<Value> = root
        .child("dxfs")
        .map(|n| {
            n.child_children("dxf")
                .map(|d| {
                    let mut o = obj(vec![]);
                    if let Some(f) = d.child("font") {
                        o.push("font", font_from_node(f));
                    }
                    if let Some(fl) = d.child("fill") {
                        o.push("fill", fill_from_node(fl));
                    }
                    if let Some(b) = d.child("border") {
                        o.push("border", border_from_node(b));
                    }
                    if let Some(a) = d.child("alignment") {
                        o.push("alignment", alignment_from_node(a));
                    }
                    if let Some(p) = d.child("protection") {
                        o.push("protection", protection_from_node(p));
                    }
                    if let Some(nf) = d.child("numFmt") {
                        o.push("num_fmt_id", attr_i(nf, "numFmtId"));
                        o.push("number_format", opt(attr(nf, "formatCode")));
                    }
                    o
                })
                .collect()
        })
        .unwrap_or_default();
    let mut table_styles = obj(vec![]);
    if let Some(ts) = root.child("tableStyles") {
        table_styles.push("count", attr_i(ts, "count"));
        table_styles.push("default_table_style", opt(attr(ts, "defaultTableStyle")));
        table_styles.push("default_pivot_style", opt(attr(ts, "defaultPivotStyle")));
        let list: Vec<Value> = ts
            .child_children("tableStyle")
            .map(|e| {
                obj(vec![
                    ("name", opt(attr(e, "name"))),
                    ("pivot", attr_b(e, "pivot", false)),
                    ("table", attr_b(e, "table", true)),
                    ("count", attr_i(e, "count")),
                ])
            })
            .collect();
        table_styles.push("styles", Value::Array(list));
    }
    let mut colors = obj(vec![]);
    if let Some(c) = root.child("colors") {
        if let Some(ic) = c.child("indexedColors") {
            let list: Vec<Value> = ic
                .child_children("rgbColor")
                .map(|e| {
                    let v = attr(e, "rgb").unwrap_or("");
                    let up = v.to_ascii_uppercase();
                    s(if up.len() == 6 { format!("FF{up}") } else { up })
                })
                .collect();
            colors.push("indexed_colors", Value::Array(list));
        }
        if let Some(mru) = c.child("mruColors") {
            let list: Vec<Value> = mru.child_children("color").map(color_from_node).collect();
            colors.push("mru_colors", Value::Array(list));
        }
    }
    // Export the full style model once in workbook.styles. Add the resolved
    // number format to each xf entry.
    let mut exported_xfs = xfs.clone();
    for (i, xf) in exported_xfs.iter_mut().enumerate() {
        let format = xf_formats
            .get(i)
            .cloned()
            .unwrap_or_else(|| "General".into());
        xf.push("resolved_number_format", s(format));
        xf.push("is_date", Value::Bool(*xf_date.get(i).unwrap_or(&false)));
    }
    let mut exported = obj(vec![]);
    // Expose numFmts in id order.
    let mut nf_list: Vec<(u32, String)> = num_fmts.into_iter().collect();
    nf_list.sort_by_key(|(id, _)| *id);
    exported.push(
        "num_fmts",
        Value::Array(
            nf_list
                .into_iter()
                .map(|(id, code)| {
                    obj(vec![
                        ("num_fmt_id", Value::Int(id as i64)),
                        ("format_code", s(code)),
                    ])
                })
                .collect(),
        ),
    );
    exported.push("fonts", Value::Array(fonts));
    exported.push("fills", Value::Array(fills));
    exported.push("borders", Value::Array(borders));
    exported.push("cell_style_xfs", Value::Array(cell_style_xfs));
    exported.push("cell_xfs", Value::Array(exported_xfs));
    exported.push("cell_styles", Value::Array(cell_styles));
    exported.push("dxfs", Value::Array(dxfs));
    exported.push("table_styles", table_styles);
    exported.push("colors", colors);
    Styles {
        xfs: vec![exported],
        xf_formats,
        xf_date,
    }
}

fn styles_without_export(node: Option<&Node>) -> (Styles, Value) {
    let Some(root) = node else {
        return (Styles::default(), obj(vec![]));
    };
    // Reuse parse_styles for the workbook model, then derive the compact lookup
    // structures separately (keeping one code path for parsing).
    let parsed = parse_styles(Some(root));
    let exported = parsed.xfs.first().cloned().unwrap_or_else(|| obj(vec![]));
    (parsed, exported)
}

// ---------------------------------------------------------------------------
// Shared strings / rich text
// ---------------------------------------------------------------------------

fn run_props(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for flag in [
        "b", "i", "strike", "condense", "extend", "outline", "shadow",
    ] {
        if let Some(c) = node.child(flag) {
            o.push(flag, Value::Bool(c.attr_bool("val", true)));
        }
    }
    if let Some(u) = node.child("u") {
        o.push("underline", s(attr(u, "val").unwrap_or("single")));
    }
    for (key, tag) in [
        ("name", "rFont"),
        ("size", "sz"),
        ("family", "family"),
        ("charset", "charset"),
        ("scheme", "scheme"),
        ("vert_align", "vertAlign"),
    ] {
        if let Some(c) = node.child(tag) {
            if let Some(v) = attr(c, "val") {
                o.push(
                    key,
                    if key == "size" || key == "family" || key == "charset" {
                        v.parse::<f64>().map(Value::Num).unwrap_or(s(v))
                    } else {
                        s(v)
                    },
                );
            }
        }
    }
    if let Some(c) = node.child("color") {
        o.push("color", color_from_node(c));
    }
    o
}

fn rich_text_from(node: &Node) -> (String, Vec<Value>) {
    let mut runs = Vec::new();
    for r in node.child_children("r") {
        let text = r.child_text("t").unwrap_or_default();
        let mut ro = obj(vec![("text", s(&text))]);
        if let Some(rpr) = r.child("rPr") {
            ro.push("properties", run_props(rpr));
        }
        runs.push(ro);
    }
    let mut text = String::new();
    if runs.is_empty() {
        for t in node.child_children("t") {
            text.push_str(&t.text_content());
        }
        if text.is_empty() {
            for t in node.descendants("t") {
                text.push_str(&t.text_content());
            }
        }
    } else {
        for r in &runs {
            if let Some(t) = r.get("text").and_then(|v| v.as_str()) {
                text.push_str(t);
            }
        }
    }
    (text, runs)
}

#[derive(Clone, Default)]
struct SharedString {
    text: String,
    runs: Vec<Value>,
}

fn parse_shared_strings(node: Option<&Node>) -> Vec<SharedString> {
    let Some(root) = node else {
        return Vec::new();
    };
    let mut out = Vec::new();
    for si in root.child_children("si") {
        let (text, runs) = rich_text_from(si);
        out.push(SharedString { text, runs });
    }
    out
}

// ---------------------------------------------------------------------------
// AutoFilter / sort / tables (ListObjects)
// ---------------------------------------------------------------------------

fn filter_condition(node: &Node) -> Value {
    obj(vec![
        ("operator", opt(attr(node, "operator"))),
        ("value", opt(attr(node, "val"))),
    ])
}

fn parse_filter_column(node: &Node) -> Value {
    let mut o = obj(vec![
        ("col_id", attr_i(node, "colId")),
        ("hidden_button", attr_b(node, "hiddenButton", false)),
        ("show_button", attr_b(node, "showButton", true)),
    ]);
    if let Some(f) = node.child("filters") {
        o.push(
            "filters",
            Value::Array(
                f.child_children("filter")
                    .map(|e| opt(attr(e, "val")))
                    .collect(),
            ),
        );
        o.push("blank", attr_b(f, "blank", false));
        if let Some(dt) = f.child("dateGroupItem") {
            o.push("date_group_item", date_group_obj(dt));
        }
    }
    if let Some(cf) = node.child("customFilters") {
        o.push(
            "custom_filters",
            Value::Array(
                cf.child_children("customFilter")
                    .map(filter_condition)
                    .collect(),
            ),
        );
        o.push("and", attr_b(cf, "and", false));
    }
    if let Some(df) = node.child("dynamicFilter") {
        let mut d = obj(vec![
            ("type", opt(attr(df, "type"))),
            ("value", opt(attr(df, "val"))),
            ("max_value", opt(attr(df, "maxVal"))),
        ]);
        if let Some(v) = df.child("value") {
            d.push("value_node", s(v.text_content()));
        }
        o.push("dynamic_filter", d);
    }
    if let Some(t) = node.child("top10") {
        o.push(
            "top10",
            obj(vec![
                ("top", attr_b(t, "top", true)),
                ("percent", attr_b(t, "percent", false)),
                ("val", attr_f(t, "val")),
                ("filter_val", attr_f(t, "filterVal")),
            ]),
        );
    }
    if let Some(c) = node.child("colorFilter") {
        o.push(
            "color_filter",
            obj(vec![
                ("dxf_id", attr_i(c, "dxfId")),
                ("cell_color", attr_b(c, "cellColor", true)),
                (
                    "color",
                    c.child("color").map(color_from_node).unwrap_or(Value::Null),
                ),
            ]),
        );
    }
    if let Some(ic) = node.child("iconFilter") {
        o.push(
            "icon_filter",
            obj(vec![
                ("icon_set", opt(attr(ic, "iconSet"))),
                ("icon_id", attr_i(ic, "iconId")),
            ]),
        );
    }
    if let Some(ext) = node.child("extLst") {
        o.push("extensions", s(ext.text_content()));
    }
    o
}

fn date_group_obj(node: &Node) -> Value {
    obj(vec![
        ("year", attr_i(node, "year")),
        ("month", attr_i(node, "month")),
        ("day", attr_i(node, "day")),
        ("hour", attr_i(node, "hour")),
        ("minute", attr_i(node, "minute")),
        ("second", attr_i(node, "second")),
        ("date_time_grouping", opt(attr(node, "dateTimeGrouping"))),
    ])
}

fn parse_auto_filter(node: &Node) -> Value {
    let mut o = obj(vec![("ref", opt(attr(node, "ref")))]);
    let cols: Vec<Value> = node
        .child_children("filterColumn")
        .map(parse_filter_column)
        .collect();
    o.push("columns", Value::Array(cols));
    if let Some(sp) = node.child("sortState") {
        o.push("sort_state", parse_sort_state(sp));
    }
    o
}

fn parse_sort_state(node: &Node) -> Value {
    let mut o = obj(vec![
        ("ref", opt(attr(node, "ref"))),
        ("case_sensitive", attr_b(node, "caseSensitive", false)),
        ("sort_method", opt(attr(node, "sortMethod"))),
        ("column_sort", attr_b(node, "columnSort", false)),
    ]);
    let conds: Vec<Value> = node
        .child_children("sortCondition")
        .map(|c| {
            obj(vec![
                ("ref", opt(attr(c, "ref"))),
                ("descending", attr_b(c, "descending", false)),
                ("custom_list", opt(attr(c, "customList"))),
                ("dxf_id", attr_i(c, "dxfId")),
                ("sort_by", opt(attr(c, "sortBy"))),
                ("icon_set", opt(attr(c, "iconSet"))),
                ("icon_id", attr_i(c, "iconId")),
            ])
        })
        .collect();
    o.push("conditions", Value::Array(conds));
    o
}

fn parse_table_columns(node: &Node) -> Vec<Value> {
    let mut out = Vec::new();
    for col in node.child_children("tableColumn") {
        let mut o = obj(vec![
            ("id", attr_i(col, "id")),
            ("name", opt(attr(col, "name"))),
            ("unique_name", opt(attr(col, "uniqueName"))),
            ("totals_row_function", opt(attr(col, "totalsRowFunction"))),
            ("totals_row_label", opt(attr(col, "totalsRowLabel"))),
            ("query_table_field_id", attr_i(col, "queryTableFieldId")),
            ("data_dxf_id", attr_i(col, "dataDxfId")),
            ("header_row_dxf_id", attr_i(col, "headerRowDxfId")),
            ("totals_row_dxf_id", attr_i(col, "totalsRowDxfId")),
            ("header_row_cell_style", attr_i(col, "headerRowCellStyle")),
            ("data_cell_style", attr_i(col, "dataCellStyle")),
            ("totals_row_cell_style", attr_i(col, "totalsRowCellStyle")),
        ]);
        if let Some(f) = col.child("calculatedColumnFormula") {
            o.push("calculated_column_formula", s(f.text_content()));
        }
        if let Some(f) = col.child("totalsRowFormula") {
            o.push("totals_row_formula", s(f.text_content()));
        }
        if let Some(x) = col.child("xmlColumnPr") {
            o.push(
                "xml_column_pr",
                obj(vec![
                    ("map_id", attr_i(x, "mapId")),
                    ("xpath", opt(attr(x, "xpath"))),
                    ("xml_data_type", opt(attr(x, "xmlDataType"))),
                    ("ext_lst", opt(attr(x, "extLst"))),
                ]),
            );
        }
        out.push(o);
    }
    out
}

fn parse_table_node(root: &Node, sheet_name: &str, path: &str) -> Value {
    let mut all_attrs = obj(vec![]);
    for (k, v) in &root.attrs {
        all_attrs.push(k, s(v));
    }
    let mut o = obj(vec![
        ("name", opt(attr(root, "name"))),
        ("display_name", opt(attr(root, "displayName"))),
        ("sheet", s(sheet_name)),
        ("path", s(path)),
        ("id", attr_i(root, "id")),
        ("ref", opt(attr(root, "ref"))),
        ("bounds", range_bounds(attr(root, "ref"))),
        (
            "header_row_count",
            Value::Int(root.attr_i64("headerRowCount").unwrap_or(1)),
        ),
        (
            "totals_row_count",
            Value::Int(root.attr_i64("totalsRowCount").unwrap_or(0)),
        ),
        ("header_row_shown", attr_b(root, "headerRowShown", true)),
        ("totals_row_shown", attr_b(root, "totalsRowShown", true)),
        ("comment", opt(attr(root, "comment"))),
        ("attributes", all_attrs),
    ]);
    let columns = root
        .child("tableColumns")
        .map(parse_table_columns)
        .unwrap_or_default();
    o.push("columns", Value::Array(columns));
    o.push(
        "column_names",
        Value::Array(
            root.child("tableColumns")
                .map(|tc| {
                    tc.child_children("tableColumn")
                        .map(|c| opt(attr(c, "name")))
                        .collect()
                })
                .unwrap_or_default(),
        ),
    );
    if let Some(af) = root.child("autoFilter") {
        o.push("auto_filter", parse_auto_filter(af));
    }
    if let Some(ss) = root.child("sortState") {
        o.push("sort_state", parse_sort_state(ss));
    }
    if let Some(st) = root.child("tableStyleInfo") {
        o.push(
            "style",
            obj(vec![
                ("name", opt(attr(st, "name"))),
                ("show_first_column", attr_b(st, "showFirstColumn", false)),
                ("show_last_column", attr_b(st, "showLastColumn", false)),
                ("show_row_stripes", attr_b(st, "showRowStripes", false)),
                (
                    "show_column_stripes",
                    attr_b(st, "showColumnStripes", false),
                ),
            ]),
        );
    }
    if let Some(ext) = root.child("extLst") {
        o.push(
            "extension_xml_present",
            Value::Bool(!ext.children.is_empty()),
        );
    }
    o
}

// ---------------------------------------------------------------------------
// Dates & basic number formatting
// ---------------------------------------------------------------------------

fn civil_from_days(days: i64) -> (i64, u32, u32) {
    // Howard Hinnant's civil_from_days, epoch 1970-01-01.
    let z = days + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = y + if m <= 2 { 1 } else { 0 };
    (y, m as u32, d as u32)
}

fn serial_date_parts(serial: f64, date1904: bool) -> (i64, u32, u32, u32, u32, u32) {
    let mut whole = serial.floor() as i64;
    let mut frac = serial - serial.floor();
    if frac < 0.0 {
        frac += 1.0;
        whole -= 1;
    }
    let mut total_secs = (frac * 86_400.0).round() as i64;
    if total_secs >= 86_400 {
        total_secs -= 86_400;
        whole += 1;
    }
    let (y, m, d) = if date1904 {
        civil_from_days(whole - 24_107) // 1904-01-01 is 24107 days before 1970-01-01
    } else if whole == 60 {
        (1900, 2, 29)
    } else if whole == 0 {
        civil_from_days(-25_569)
    } else if whole < 60 {
        civil_from_days(whole - 25_568)
    } else {
        civil_from_days(whole - 25_569)
    };
    (
        y,
        m,
        d,
        (total_secs / 3600) as u32,
        ((total_secs % 3600) / 60) as u32,
        (total_secs % 60) as u32,
    )
}

fn date_iso(serial: f64, date1904: bool, with_time: bool) -> String {
    let (y, m, d, hh, mm, ss) = serial_date_parts(serial, date1904);
    if with_time {
        format!("{y:04}-{m:02}-{d:02}T{hh:02}:{mm:02}:{ss:02}")
    } else {
        format!("{y:04}-{m:02}-{d:02}")
    }
}

fn format_number(value: f64, format: &str) -> String {
    let fmt = format.trim();
    if fmt.is_empty() || fmt.eq_ignore_ascii_case("general") {
        if value.fract() == 0.0 && value.abs() < 1e15 {
            return format!("{value:.0}");
        }
        return format!("{value:.15}")
            .trim_end_matches('0')
            .trim_end_matches('.')
            .to_string();
    }
    let first = fmt.split(';').next().unwrap_or(fmt);
    let lower = first.to_ascii_lowercase();
    if lower.contains("0.00e") || lower.contains("0.0e") || lower.contains("e+") {
        let decimals = lower
            .split("e")
            .next()
            .unwrap_or("")
            .split('.')
            .nth(1)
            .map(|d| d.chars().filter(|c| *c == '0').count())
            .unwrap_or(2);
        return format!("{value:.decimals$e}");
    }
    let is_percent = first.contains('%');
    let v = if is_percent { value * 100.0 } else { value };
    let decimals = first
        .split('.')
        .nth(1)
        .map(|d| {
            d.chars()
                .take_while(|c| *c == '0' || *c == '#' || *c == '?')
                .filter(|c| *c == '0')
                .count()
        })
        .unwrap_or(0);
    let thousands = first.contains("#,##") || first.contains("0,000");
    let plain = first.replace('"', "");
    let currency = plain
        .chars()
        .find(|c| matches!(c, '$' | '€' | '£' | '¥' | '￥'))
        .map(|c| c.to_string())
        .unwrap_or_default();
    let mut body = if thousands {
        format_number_group(v, decimals)
    } else {
        format!("{v:.decimals$}")
    };
    if decimals == 0 {
        body = format!("{v:.0}");
    }
    format!("{currency}{body}{}", if is_percent { "%" } else { "" })
}

fn format_number_group(value: f64, decimals: usize) -> String {
    let neg = value < 0.0;
    let abs = value.abs();
    let text = format!("{abs:.decimals$}");
    let (int_part, frac_part) = text
        .split_once('.')
        .map(|(a, b)| (a, Some(b)))
        .unwrap_or((&text, None));
    let mut grouped = String::new();
    for (i, ch) in int_part.chars().enumerate() {
        if i > 0 && (int_part.len() - i) % 3 == 0 {
            grouped.push(',');
        }
        grouped.push(ch);
    }
    let mut out = String::new();
    if neg {
        out.push('-');
    }
    out.push_str(&grouped);
    if let Some(f) = frac_part {
        out.push('.');
        out.push_str(f);
    }
    out
}

// ---------------------------------------------------------------------------
// Sheet extras: comments, conditional formatting, validations, views, ...
// ---------------------------------------------------------------------------

fn parse_comments(
    archive: &Archive,
    rels: &HashMap<String, Rel>,
) -> (HashMap<String, String>, Vec<Value>) {
    let mut by_ref = HashMap::new();
    let mut list = Vec::new();
    let Some(rel) = rel_by_type(rels, "/comments") else {
        return (by_ref, list);
    };
    let Ok(Some(root)) = decode_part(archive, &rel.target) else {
        return (by_ref, list);
    };
    let authors: Vec<String> = root
        .child("authors")
        .map(|a| {
            a.child_children("author")
                .map(|x| x.text_content())
                .collect()
        })
        .unwrap_or_default();
    if let Some(cl) = root.child("commentList") {
        for c in cl.child_children("comment") {
            let cell_ref = attr(c, "ref").unwrap_or("").to_string();
            let author_id = c.attr_i64("authorId").unwrap_or(-1);
            let text = c
                .child("text")
                .map(|t| rich_text_from(t).0)
                .unwrap_or_default();
            let mut o = obj(vec![
                ("ref", s(&cell_ref)),
                ("author_id", Value::Int(author_id)),
                (
                    "author",
                    authors
                        .get(author_id.max(0) as usize)
                        .cloned()
                        .map(Value::Str)
                        .unwrap_or(Value::Null),
                ),
                ("text", s(&text)),
            ]);
            if let Some(cv) = c.child("commentPr") {
                let mut p = obj(vec![]);
                for (k, v) in &cv.attrs {
                    p.push(k, s(v));
                }
                o.push("properties", p);
            }
            if !cell_ref.is_empty() {
                by_ref.insert(cell_ref, text);
            }
            list.push(o);
        }
    }
    (by_ref, list)
}

fn parse_conditional_formats(root: &Node) -> Vec<Value> {
    let mut out = Vec::new();
    for cf in root.child_children("conditionalFormatting") {
        let mut o = obj(vec![
            ("sqref", opt(attr(cf, "sqref"))),
            ("pivot", attr_b(cf, "pivot", false)),
        ]);
        let rules: Vec<Value> = cf
            .child_children("cfRule")
            .map(|r| {
                let mut ro = obj(vec![
                    ("type", opt(attr(r, "type"))),
                    ("dxf_id", attr_i(r, "dxfId")),
                    ("priority", attr_i(r, "priority")),
                    ("stop_if_true", attr_b(r, "stopIfTrue", false)),
                    ("above_average", attr_b(r, "aboveAverage", true)),
                    ("percent", attr_b(r, "percent", false)),
                    ("bottom", attr_b(r, "bottom", false)),
                    ("operator", opt(attr(r, "operator"))),
                    ("text", opt(attr(r, "text"))),
                    ("time_period", opt(attr(r, "timePeriod"))),
                    ("rank", attr_i(r, "rank")),
                    ("std_dev", attr_f(r, "stdDev")),
                    ("equal_average", attr_b(r, "equalAverage", false)),
                ]);
                let formulas: Vec<Value> = r
                    .child_children("formula")
                    .map(|f| s(f.text_content()))
                    .collect();
                if !formulas.is_empty() {
                    ro.push("formulas", Value::Array(formulas));
                }
                if let Some(ext) = r.child("extLst") {
                    ro.push("extensions_present", Value::Bool(!ext.children.is_empty()));
                }
                ro
            })
            .collect();
        o.push("rules", Value::Array(rules));
        out.push(o);
    }
    out
}

fn parse_data_validations(root: &Node) -> Vec<Value> {
    let mut out = Vec::new();
    for dvs in root.child_children("dataValidations") {
        for dv in dvs.child_children("dataValidation") {
            let mut o = obj(vec![
                ("type", opt(attr(dv, "type"))),
                ("operator", opt(attr(dv, "operator"))),
                ("sqref", opt(attr(dv, "sqref"))),
                ("allow_blank", attr_b(dv, "allowBlank", false)),
                ("show_drop_down", attr_b(dv, "showDropDown", false)),
                ("show_input_message", attr_b(dv, "showInputMessage", false)),
                ("show_error_message", attr_b(dv, "showErrorMessage", false)),
                ("error_style", opt(attr(dv, "errorStyle"))),
                ("error_title", opt(attr(dv, "errorTitle"))),
                ("error", opt(attr(dv, "error"))),
                ("prompt_title", opt(attr(dv, "promptTitle"))),
                ("prompt", opt(attr(dv, "prompt"))),
                ("ime_mode", opt(attr(dv, "imeMode"))),
            ]);
            if let Some(f) = dv.child("formula1") {
                o.push("formula1", s(f.text_content()));
            }
            if let Some(f) = dv.child("formula2") {
                o.push("formula2", s(f.text_content()));
            }
            out.push(o);
        }
    }
    out
}

fn parse_sheet_views(root: &Node) -> Vec<Value> {
    let mut out = Vec::new();
    let Some(views) = root.child("sheetViews") else {
        return out;
    };
    for v in views.child_children("sheetView") {
        let mut o = obj(vec![]);
        for (k, val) in &v.attrs {
            o.push(k, s(val));
        }
        if let Some(p) = v.child("pane") {
            let mut po = obj(vec![]);
            for (k, val) in &p.attrs {
                po.push(k, s(val));
            }
            o.push("pane", po);
        }
        let selections: Vec<Value> = v
            .child_children("selection")
            .map(|sel| {
                let mut so = obj(vec![]);
                for (k, val) in &sel.attrs {
                    so.push(k, s(val));
                }
                so
            })
            .collect();
        if !selections.is_empty() {
            o.push("selections", Value::Array(selections));
        }
        if let Some(pv) = v.child("pivotSelection") {
            let mut po = obj(vec![]);
            for (k, val) in &pv.attrs {
                po.push(k, s(val));
            }
            o.push("pivot_selection", po);
        }
        out.push(o);
    }
    out
}

fn parse_breaks(root: &Node) -> Value {
    let mut o = obj(vec![]);
    if let Some(rb) = root.child("rowBreaks") {
        o.push(
            "row",
            Value::Array(
                rb.child_children("brk")
                    .map(|b| {
                        obj(vec![
                            ("id", attr_i(b, "id")),
                            ("min", attr_i(b, "min")),
                            ("max", attr_i(b, "max")),
                            ("man", attr_b(b, "man", false)),
                        ])
                    })
                    .collect(),
            ),
        );
        o.push("row_manual_break_count", attr_i(rb, "manualBreakCount"));
    }
    if let Some(cb) = root.child("colBreaks") {
        o.push(
            "col",
            Value::Array(
                cb.child_children("brk")
                    .map(|b| {
                        obj(vec![
                            ("id", attr_i(b, "id")),
                            ("min", attr_i(b, "min")),
                            ("max", attr_i(b, "max")),
                            ("man", attr_b(b, "man", false)),
                        ])
                    })
                    .collect(),
            ),
        );
        o.push("col_manual_break_count", attr_i(cb, "manualBreakCount"));
    }
    o
}

fn parse_page_margins(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for key in ["left", "right", "top", "bottom", "header", "footer"] {
        o.push(key, attr_f(node, key));
    }
    o
}

fn attrs_object(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for (k, v) in &node.attrs {
        o.push(k, s(v));
    }
    o
}

fn cell_value_for_type(
    cell_type: Option<&str>,
    raw_text: Option<&str>,
    shared: &[SharedString],
    shared_index_out: &mut Option<i64>,
) -> (String, Value, Option<String>) {
    // Returns (type, value, formatted/date display).
    match cell_type {
        Some("s") => {
            let idx = raw_text.and_then(|v| v.trim().parse::<usize>().ok());
            *shared_index_out = idx.map(|i| i as i64);
            let text = idx
                .and_then(|i| shared.get(i))
                .map(|s| s.text.clone())
                .unwrap_or_default();
            ("string".into(), Value::Str(text.clone()), Some(text))
        }
        Some("inlineStr") => ("string".into(), Value::Null, None),
        Some("str") => {
            let text = raw_text.unwrap_or("").to_string();
            ("string".into(), Value::Str(text.clone()), Some(text))
        }
        Some("b") => {
            let b = matches!(raw_text, Some("1") | Some("true") | Some("TRUE"));
            (
                "boolean".into(),
                Value::Bool(b),
                Some(if b { "TRUE" } else { "FALSE" }.into()),
            )
        }
        Some("e") => {
            let text = raw_text.unwrap_or("").to_string();
            ("error".into(), Value::Str(text.clone()), Some(text))
        }
        Some("d") => {
            let text = raw_text.unwrap_or("").to_string();
            ("date".into(), Value::Str(text.clone()), Some(text))
        }
        _ => {
            if let Some(text) = raw_text {
                if let Ok(number) = text.trim().parse::<f64>() {
                    ("number".into(), Value::Num(number), Some(text.to_string()))
                } else {
                    (
                        "string".into(),
                        Value::Str(text.to_string()),
                        Some(text.to_string()),
                    )
                }
            } else {
                ("empty".into(), Value::Null, None)
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Drawings / charts / media
// ---------------------------------------------------------------------------

fn parse_chart(archive: &Archive, target: &str) -> Value {
    let Ok(Some(root)) = decode_part(archive, target) else {
        return obj(vec![("path", s(target)), ("error", s("无法解析图表 XML"))]);
    };
    let chart = root.child("chart").unwrap_or(&root);
    let mut o = obj(vec![("path", s(target))]);
    let chart_types: Vec<String> = chart
        .children
        .iter()
        .filter_map(|c| {
            let n = c.local_name();
            if n.ends_with("Chart") && n != "chart" {
                Some(n.to_string())
            } else {
                None
            }
        })
        .collect();
    o.push(
        "types",
        Value::Array(chart_types.iter().cloned().map(Value::Str).collect()),
    );
    if let Some(t) = chart.child("title") {
        let texts: Vec<String> = t
            .descendants("t")
            .into_iter()
            .map(|n| n.text_content())
            .filter(|x| !x.is_empty())
            .collect();
        if !texts.is_empty() {
            o.push("title", s(texts.join("")));
        }
    }
    for (key, tag) in [
        ("auto_title_deleted", "autoTitleDeleted"),
        ("show_blanks_as", "showBlanksAs"),
        ("plot_visible_only", "plotVisOnly"),
        ("disp_blanks_as", "dispBlanksAs"),
    ] {
        if let Some(n) = chart.child(tag) {
            let v = attr(n, "val").unwrap_or("1");
            o.push(
                key,
                if v == "1" || v.eq_ignore_ascii_case("true") {
                    Value::Bool(true)
                } else if v == "0" || v.eq_ignore_ascii_case("false") {
                    Value::Bool(false)
                } else {
                    s(v)
                },
            );
        }
    }
    if let Some(legend) = chart.child("legend") {
        let mut lo = attrs_object(legend);
        if let Some(pos) = legend.child("legendPos") {
            lo.push("position", opt(attr(pos, "val")));
        }
        o.push("legend", lo);
    }
    let mut series = Vec::new();
    fn collect_series<'a>(node: &'a Node, out: &mut Vec<&'a Node>) {
        for c in &node.children {
            if c.local_name() == "ser" {
                out.push(c);
            }
            collect_series(c, out);
        }
    }
    let mut ser_nodes = Vec::new();
    collect_series(chart, &mut ser_nodes);
    for (idx, ser) in ser_nodes.iter().enumerate() {
        let mut so = obj(vec![("index", Value::Int(idx as i64))]);
        if let Some(i) = ser.child("idx") {
            so.push("idx", opt(attr(i, "val")));
        }
        if let Some(i) = ser.child("order") {
            so.push("order", opt(attr(i, "val")));
        }
        // Series name: <tx><strRef><f>...</f><strCache>...</strCache></strRef></tx> or <v>
        if let Some(tx) = ser.child("tx") {
            let refs: Vec<String> = tx
                .descendants("f")
                .into_iter()
                .map(|n| n.text_content())
                .collect();
            let cached: Vec<String> = tx
                .descendants("v")
                .into_iter()
                .map(|n| n.text_content())
                .collect();
            if !refs.is_empty() {
                so.push("name_ref", s(refs.join(",")));
            }
            if !cached.is_empty() {
                so.push("name", s(cached.join("")));
            }
        }
        for (key, tag) in [
            ("category", "cat"),
            ("values", "val"),
            ("x_values", "xVal"),
            ("y_values", "yVal"),
            ("bubble_size", "bubbleSize"),
        ] {
            if let Some(n) = ser.child(tag) {
                let refs: Vec<String> = n
                    .descendants("f")
                    .into_iter()
                    .map(|x| x.text_content())
                    .collect();
                let mut vo = obj(vec![]);
                if !refs.is_empty() {
                    vo.push(
                        "refs",
                        Value::Array(refs.into_iter().map(Value::Str).collect()),
                    );
                }
                let pts: Vec<Value> = n
                    .descendants("pt")
                    .into_iter()
                    .map(|p| {
                        obj(vec![
                            (
                                "idx",
                                p.attr_i64("idx").map(Value::Int).unwrap_or(Value::Null),
                            ),
                            (
                                "value",
                                p.child("v")
                                    .map(|v| s(v.text_content()))
                                    .unwrap_or(Value::Null),
                            ),
                        ])
                    })
                    .collect();
                if !pts.is_empty() {
                    vo.push("points", Value::Array(pts));
                }
                so.push(key, vo);
            }
        }
        if let Some(smooth) = ser.child("smooth") {
            so.push("smooth", opt(attr(smooth, "val")));
        }
        series.push(so);
    }
    o.push("series", Value::Array(series));
    o
}

fn drawing_anchor(node: &Node) -> Value {
    let mut o = obj(vec![]);
    for (key, tag) in [("from", "from"), ("to", "to")] {
        if let Some(a) = node.child(tag) {
            o.push(
                key,
                obj(vec![
                    ("col", attr_i(a, "col")),
                    ("col_off", attr_i(a, "colOff")),
                    ("row", attr_i(a, "row")),
                    ("row_off", attr_i(a, "rowOff")),
                ]),
            );
        }
    }
    if let Some(ext) = node.child("ext") {
        o.push(
            "extent",
            obj(vec![("cx", attr_i(ext, "cx")), ("cy", attr_i(ext, "cy"))]),
        );
    }
    if let Some(pos) = node.child("pos") {
        o.push(
            "position",
            obj(vec![("x", attr_i(pos, "x")), ("y", attr_i(pos, "y"))]),
        );
    }
    if let Some(ed) = node.child("editAs") {
        o.push("edit_as", s(ed.text_content()));
    }
    if let Some(ed) = attr(node, "editAs") {
        o.push("edit_as", s(ed));
    }
    o
}

fn parse_drawing(archive: &Archive, target: &str) -> Vec<Value> {
    let Ok(Some(root)) = decode_part(archive, target) else {
        return Vec::new();
    };
    let rels = parse_rels(archive, target);
    let mut out = Vec::new();
    fn walk_anchor(
        anchor_node: &Node,
        kind: &str,
        rels: &HashMap<String, Rel>,
        archive: &Archive,
        target: &str,
        out: &mut Vec<Value>,
    ) {
        let anchor = drawing_anchor(anchor_node);
        for child in &anchor_node.children {
            let lname = child.local_name();
            let mut o = obj(vec![("anchor_kind", s(kind)), ("anchor", anchor.clone())]);
            match lname {
                "pic" => {
                    o.push("kind", s("image"));
                    if let Some(cnv) = child.child("nvPicPr").and_then(|n| n.child("cNvPr")) {
                        o.push("name", opt(attr(cnv, "name")));
                        o.push("description", opt(attr(cnv, "descr")));
                        o.push("title", opt(attr(cnv, "title")));
                        o.push("hidden", attr_b(cnv, "hidden", false));
                    }
                    if let Some(blip) = child.child("blipFill").and_then(|b| b.child("blip")) {
                        let rid = attr(blip, "r:embed").or_else(|| attr(blip, "embed"));
                        if let Some(rel) = rid.and_then(|id| rels.get(id)) {
                            o.push("relationship_id", s(&rel.id));
                            o.push("media", s(&rel.target));
                            if let Ok(Some(bytes)) = archive.read(&rel.target) {
                                o.push("media_size", Value::Int(bytes.len() as i64));
                            }
                        }
                    }
                }
                "graphicFrame" => {
                    if let Some(cnv) = child
                        .child("nvGraphicFramePr")
                        .and_then(|n| n.child("cNvPr"))
                    {
                        o.push("name", opt(attr(cnv, "name")));
                        o.push("description", opt(attr(cnv, "descr")));
                    }
                    let mut found = false;
                    if let Some(gd) = child.child("graphic").and_then(|g| g.child("graphicData")) {
                        o.push("uri", opt(attr(gd, "uri")));
                        for gc in &gd.children {
                            match gc.local_name() {
                                "chart" => {
                                    let rid = attr(gc, "r:id").or_else(|| attr(gc, "id"));
                                    if let Some(rel) = rid.and_then(|id| rels.get(id)) {
                                        o.push("kind", s("chart"));
                                        o.push("relationship_id", s(&rel.id));
                                        o.push("chart_target", s(&rel.target));
                                        o.push("chart", parse_chart(archive, &rel.target));
                                        found = true;
                                    }
                                }
                                "tbl" => {
                                    o.push("kind", s("table"));
                                    found = true;
                                }
                                _ => {}
                            }
                        }
                    }
                    if !found {
                        o.push("kind", s("graphic_frame"));
                    }
                }
                "sp" => {
                    o.push("kind", s("shape"));
                    let cnv = child.child("nvSpPr").and_then(|n| n.child("cNvPr"));
                    if let Some(cnv) = cnv {
                        o.push("name", opt(attr(cnv, "name")));
                        o.push("description", opt(attr(cnv, "descr")));
                    }
                    let text: Vec<String> = child
                        .descendants("t")
                        .into_iter()
                        .map(|t| t.text_content())
                        .filter(|x| !x.is_empty())
                        .collect();
                    if !text.is_empty() {
                        o.push("text", s(text.join("")));
                    }
                }
                "cxnSp" => {
                    o.push("kind", s("connector"));
                    if let Some(cnv) = child.child("nvCxnSpPr").and_then(|n| n.child("cNvPr")) {
                        o.push("name", opt(attr(cnv, "name")));
                    }
                }
                "grpSp" => {
                    o.push("kind", s("group"));
                    let inner: Vec<Value> = child
                        .children
                        .iter()
                        .filter(|c| {
                            matches!(
                                c.local_name(),
                                "pic" | "graphicFrame" | "sp" | "cxnSp" | "grpSp"
                            )
                        })
                        .flat_map(|c| {
                            let mut v = Vec::new();
                            // Reuse the same child handling by wrapping in a fake anchor node.
                            let fake = Node {
                                name: "twoCellAnchor".into(),
                                attrs: vec![],
                                text: String::new(),
                                children: vec![c.clone()],
                            };
                            walk_anchor(&fake, "group", rels, archive, target, &mut v);
                            v
                        })
                        .collect();
                    if !inner.is_empty() {
                        o.push("children", Value::Array(inner));
                    }
                }
                _ => continue,
            }
            o.push("drawing_path", s(target));
            out.push(o);
        }
    }
    for anchor in root.children.iter() {
        match anchor.local_name() {
            "twoCellAnchor" => walk_anchor(anchor, "twoCell", &rels, archive, target, &mut out),
            "oneCellAnchor" => walk_anchor(anchor, "oneCell", &rels, archive, target, &mut out),
            "absoluteAnchor" => walk_anchor(anchor, "absolute", &rels, archive, target, &mut out),
            _ => {}
        }
    }
    out
}

// ---------------------------------------------------------------------------
// Worksheet
// ---------------------------------------------------------------------------

fn parse_worksheet(
    archive: &Archive,
    sheet_path: &str,
    sheet_name: &str,
    shared: &[SharedString],
    styles: &Styles,
    date1904: bool,
) -> Result<(Value, Vec<Value>), String> {
    let root = required_part(archive, sheet_path)?;
    let rels = parse_rels(archive, sheet_path);
    let (comments_by_ref, comments) = parse_comments(archive, &rels);
    let mut cells = Vec::new();
    let mut cell_index: HashMap<String, usize> = HashMap::new();
    let mut rows = Vec::new();
    let mut row_meta = Vec::new();
    let mut min_col = u32::MAX;
    let mut max_col = 0u32;
    let mut min_row = u32::MAX;
    let mut max_row = 0u32;
    let mut shared_formulas: HashMap<i64, (String, u32, u32)> = HashMap::new();
    let mut last_row = 0u32;

    if let Some(sheet_data) = root.child("sheetData") {
        for row_node in sheet_data.child_children("row") {
            let row_num = row_node.attr_u32("r").unwrap_or(last_row + 1);
            last_row = row_num;
            let mut row_cells: Vec<Value> = Vec::new();
            let mut row_values: Vec<(u32, Value)> = Vec::new();
            let mut last_col = 0u32;
            let mut row_min_col = u32::MAX;
            let mut row_max_col = 0u32;
            let row_style = row_node.attr_u32("s");
            for c in row_node.child_children("c") {
                let address = match attr(c, "r") {
                    Some(r) => r.to_string(),
                    None => cell_address(row_num, last_col + 1),
                };
                let (cell_row, cell_col) =
                    parse_cell_ref(&address).unwrap_or((row_num, last_col + 1));
                last_col = cell_col;
                let style_index = c.attr_u32("s");
                let format = style_index
                    .and_then(|idx| styles.xf_formats.get(idx as usize).cloned())
                    .unwrap_or_else(|| "General".into());
                let is_date = style_index
                    .and_then(|idx| styles.xf_date.get(idx as usize).copied())
                    .unwrap_or(false);
                let cell_type = attr(c, "t");
                let raw_value = c.child("v").map(|v| v.text_content());
                let mut shared_index: Option<i64> = None;
                let (mut ctype, mut value, mut formatted) =
                    cell_value_for_type(cell_type, raw_value.as_deref(), shared, &mut shared_index);

                // Formula extraction (normal / shared / array / dataTable).
                let mut formula: Option<String> = None;
                let mut formula_type: Option<String> = None;
                let mut formula_ref: Option<String> = None;
                let mut shared_formula_index: Option<i64> = None;
                if let Some(f) = c.child("f") {
                    formula_type = attr(f, "t").map(|x| x.to_string());
                    formula_ref = attr(f, "ref").map(|x| x.to_string());
                    shared_formula_index = f.attr_i64("si");
                    let text = f.text_content();
                    if formula_type.as_deref() == Some("shared") {
                        if text.is_empty() {
                            if let Some(si) = shared_formula_index {
                                if let Some((master, mr, mc)) = shared_formulas.get(&si) {
                                    formula = Some(translate_shared_formula(
                                        master,
                                        cell_row as i64 - *mr as i64,
                                        cell_col as i64 - *mc as i64,
                                    ));
                                }
                            }
                        } else {
                            if let Some(si) = shared_formula_index {
                                shared_formulas.insert(si, (text.clone(), cell_row, cell_col));
                            }
                            formula = Some(text);
                        }
                    } else if !text.is_empty() {
                        formula = Some(text);
                    }
                }

                // Inline strings can exist with t="inlineStr" (and occasionally with others).
                let mut inline_runs: Option<Vec<Value>> = None;
                if let Some(is_node) = c.child("is") {
                    let (text, runs) = rich_text_from(is_node);
                    ctype = "string".into();
                    value = Value::Str(text.clone());
                    formatted = Some(text);
                    if !runs.is_empty() {
                        inline_runs = Some(runs);
                    }
                }
                if inline_runs.is_none() {
                    if let Some(idx) = shared_index {
                        if let Some(sh) = shared.get(idx.max(0) as usize) {
                            if !sh.runs.is_empty() {
                                inline_runs = Some(sh.runs.clone());
                            }
                        }
                    }
                }

                let has_formula = formula.is_some();
                if ctype == "number" && has_formula && raw_value.is_none() {
                    ctype = "formula".into();
                }
                // Numeric cells styled as dates/times: expose ISO date plus raw serial.
                let mut serial: Option<f64> = None;
                if ctype == "number" || ctype == "formula" {
                    if let Value::Num(n) = &value {
                        serial = Some(*n);
                        if is_date && ctype == "number" {
                            let (has_date, has_time) = date_format_kind(&format);
                            let iso = if has_date && has_time {
                                date_iso(*n, date1904, true)
                            } else if has_date {
                                date_iso(*n, date1904, false)
                            } else if has_time {
                                let (_, _, _, hh, mm, ss) = serial_date_parts(*n, date1904);
                                format!("{hh:02}:{mm:02}:{ss:02}")
                            } else {
                                date_iso(*n, date1904, true)
                            };
                            ctype = "date".into();
                            value = Value::Str(iso.clone());
                            formatted = Some(iso);
                        } else if raw_value.is_none() {
                            // Formula without cached value; keep null value.
                            value = Value::Null;
                        } else {
                            formatted = Some(format_number(*n, &format));
                        }
                    }
                }
                if let Some(text) = &formatted {
                    if ctype == "string" && value.as_str().is_none() {
                        value = Value::Str(text.clone());
                    }
                }

                let mut o = obj(vec![
                    ("address", s(&address)),
                    ("row", Value::Int(cell_row as i64)),
                    ("col", Value::Int(cell_col as i64)),
                    ("type", s(ctype.clone())),
                    ("value", value.clone()),
                ]);
                if let Some(raw) = &raw_value {
                    o.push("raw", s(raw.clone()));
                }
                if let Some(serial) = serial {
                    o.push("serial", Value::Num(serial));
                    if ctype == "date" {
                        o.push("date", value.clone());
                    }
                }
                if let Some(fmt) = &formatted {
                    o.push("formatted", s(fmt.clone()));
                }
                if let Some(idx) = style_index {
                    o.push("style_index", Value::Int(idx as i64));
                    o.push("number_format", s(&format));
                }
                if let Some(formula) = &formula {
                    let mut fo = obj(vec![("text", s(formula))]);
                    if let Some(t) = &formula_type {
                        fo.push("type", s(t.clone()));
                    }
                    if let Some(r) = &formula_ref {
                        fo.push("ref", s(r.clone()));
                    }
                    if let Some(si) = shared_formula_index {
                        fo.push("shared_index", Value::Int(si));
                    }
                    o.push("formula", fo);
                }
                if let Some(idx) = shared_index {
                    o.push("shared_string_index", Value::Int(idx));
                }
                if let Some(runs) = inline_runs {
                    o.push("rich_text", Value::Array(runs));
                }
                if let Some(comment) = comments_by_ref.get(&address) {
                    o.push("comment", s(comment.clone()));
                }

                cell_index.insert(address.clone(), cells.len());
                switch_bounds(
                    &mut min_col,
                    &mut max_col,
                    &mut min_row,
                    &mut max_row,
                    cell_row,
                    cell_col,
                );
                row_min_col = row_min_col.min(cell_col);
                row_max_col = row_max_col.max(cell_col);
                row_values.push((cell_col, value.clone()));
                row_cells.push(o.clone());
                cells.push(o);
            }
            let mut ro = obj(vec![
                ("row", Value::Int(row_num as i64)),
                ("cells", Value::Array(row_cells)),
            ]);
            if !row_values.is_empty() {
                let width = (row_max_col - row_min_col + 1) as usize;
                if width <= 4096 {
                    let mut dense = vec![Value::Null; width];
                    for (col, value) in &row_values {
                        dense[(*col - row_min_col) as usize] = value.clone();
                    }
                    ro.push("min_col", Value::Int(row_min_col as i64));
                    ro.push("values", Value::Array(dense));
                }
            }
            rows.push(ro);
            row_meta.push(obj(vec![
                ("row", Value::Int(row_num as i64)),
                ("height", attr_f(row_node, "ht")),
                ("hidden", attr_b(row_node, "hidden", false)),
                ("outline_level", attr_i(row_node, "outlineLevel")),
                ("collapsed", attr_b(row_node, "collapsed", false)),
                ("custom_height", attr_b(row_node, "customHeight", false)),
                ("custom_format", attr_b(row_node, "customFormat", false)),
                (
                    "style_index",
                    row_style
                        .map(|v| Value::Int(v as i64))
                        .unwrap_or(Value::Null),
                ),
                ("spans", opt(attr(row_node, "spans"))),
            ]));
        }
    }

    // Extras.
    let merged: Vec<Value> = root
        .child("mergeCells")
        .map(|m| {
            m.child_children("mergeCell")
                .map(|c| opt(attr(c, "ref")))
                .collect()
        })
        .unwrap_or_default();
    let mut hyperlinks = Vec::new();
    for h in root
        .child("hyperlinks")
        .map(|x| x.child_children("hyperlink").collect::<Vec<_>>())
        .unwrap_or_default()
    {
        let rid = attr(h, "r:id").or_else(|| attr(h, "id"));
        let rel = rid.and_then(|id| rels.get(id));
        let target = rel.map(|r| r.target.clone());
        let mut ho = obj(vec![
            ("ref", opt(attr(h, "ref"))),
            ("relationship_id", opt(rid)),
            ("location", opt(attr(h, "location"))),
            ("display", opt(attr(h, "display"))),
            ("tooltip", opt(attr(h, "tooltip"))),
            (
                "target",
                target.clone().map(Value::Str).unwrap_or(Value::Null),
            ),
            (
                "external",
                Value::Bool(rel.and_then(|r| r.mode.clone()).as_deref() == Some("External")),
            ),
        ]);
        if let Some(cell_ref) = attr(h, "ref") {
            if let Some(idx) = cell_index.get(cell_ref) {
                let dest = target
                    .clone()
                    .or_else(|| attr(h, "location").map(|v| v.to_string()))
                    .unwrap_or_default();
                cells[*idx].push("hyperlink", s(dest.clone()));
                ho.push("cell_value", s(dest));
            }
        }
        hyperlinks.push(ho);
    }

    let cf = parse_conditional_formats(&root);
    let validations = parse_data_validations(&root);
    let views = parse_sheet_views(&root);

    // Tables (ListObjects) referenced by this worksheet.
    let mut tables = Vec::new();
    if let Some(tp) = root.child("tableParts") {
        for part in tp.child_children("tablePart") {
            let rid = attr(part, "r:id").or_else(|| attr(part, "id"));
            if let Some(rel) = rid.and_then(|id| rels.get(id)) {
                if let Some(troot) = decode_part(archive, &rel.target)? {
                    let tnode = troot.local_name();
                    let table = if tnode == "table" {
                        parse_table_node(&troot, sheet_name, &rel.target)
                    } else if let Some(t) = troot.child("table") {
                        parse_table_node(t, sheet_name, &rel.target)
                    } else {
                        parse_table_node(&troot, sheet_name, &rel.target)
                    };
                    tables.push(table);
                }
            }
        }
    }

    // Drawings and chart metadata.
    let mut drawings = Vec::new();
    if let Some(d) = root.child("drawing") {
        if let Some(rid) = attr(d, "r:id").or_else(|| attr(d, "id")) {
            if let Some(rel) = rels.get(rid) {
                drawings = parse_drawing(archive, &rel.target);
            }
        }
    }
    let mut legacy_drawings = Vec::new();
    for tag in ["legacyDrawing", "legacyDrawingHF", "drawingHF"] {
        for n in root.child_children(tag) {
            if let Some(rid) = attr(n, "r:id").or_else(|| attr(n, "id")) {
                legacy_drawings.push(obj(vec![
                    ("kind", s(tag)),
                    ("relationship_id", opt(Some(rid))),
                    (
                        "target",
                        rels.get(rid).map(|r| s(&r.target)).unwrap_or(Value::Null),
                    ),
                ]));
            }
        }
    }
    let mut extras = obj(vec![]);
    if let Some(af) = root.child("autoFilter") {
        extras.push("auto_filter", parse_auto_filter(af));
    }
    if let Some(p) = root.child("sheetProtection") {
        extras.push("protection", attrs_object(p));
    }
    if let Some(pr) = root.child("protectedRanges") {
        extras.push(
            "protected_ranges",
            Value::Array(
                pr.child_children("protectedRange")
                    .map(attrs_object)
                    .collect(),
            ),
        );
    }
    if let Some(po) = root.child("printOptions") {
        extras.push("print_options", attrs_object(po));
    }
    if let Some(pm) = root.child("pageMargins") {
        extras.push("page_margins", parse_page_margins(pm));
    }
    if let Some(ps) = root.child("pageSetup") {
        extras.push("page_setup", attrs_object(ps));
    }
    if let Some(hf) = root.child("headerFooter") {
        let mut h = obj(vec![]);
        for (k, v) in &hf.attrs {
            h.push(k, s(v));
        }
        for tag in [
            "oddHeader",
            "oddFooter",
            "evenHeader",
            "evenFooter",
            "firstHeader",
            "firstFooter",
        ] {
            if let Some(n) = hf.child(tag) {
                h.push(tag, s(n.text_content()));
            }
        }
        extras.push("header_footer", h);
    }
    extras.push("breaks", parse_breaks(&root));
    if let Some(pr) = root.child("sheetPr") {
        let mut o = obj(vec![]);
        for (k, v) in &pr.attrs {
            o.push(k, s(v));
        }
        if let Some(tc) = pr.child("tabColor") {
            o.push("tab_color", color_from_node(tc));
        }
        if let Some(psp) = pr.child("pageSetUpPr") {
            o.push("page_setup_pr", attrs_object(psp));
        }
        if let Some(op) = pr.child("outlinePr") {
            o.push("outline_pr", attrs_object(op));
        }
        extras.push("properties", o);
    }

    let mut sheet = obj(vec![
        ("path", s(sheet_path)),
        ("rows", Value::Array(rows)),
        ("cells", Value::Array(cells)),
        ("row_meta", Value::Array(row_meta)),
        ("merged_cells", Value::Array(merged)),
        ("hyperlinks", Value::Array(hyperlinks)),
        ("comments", Value::Array(comments)),
        ("conditional_formats", Value::Array(cf)),
        ("data_validations", Value::Array(validations)),
        ("views", Value::Array(views)),
        ("tables", Value::Array(tables.clone())),
        (
            "table_names",
            Value::Array(
                tables
                    .iter()
                    .filter_map(|t| t.get("name").cloned())
                    .collect(),
            ),
        ),
        ("drawings", Value::Array(drawings)),
        ("legacy_drawings", Value::Array(legacy_drawings)),
        ("extras", extras),
        ("relationships", rels_obj(&rels)),
    ]);
    let bounds = if min_row != u32::MAX {
        obj(vec![
            ("min_row", Value::Int(min_row as i64)),
            ("min_col", Value::Int(min_col as i64)),
            ("max_row", Value::Int(max_row as i64)),
            ("max_col", Value::Int(max_col as i64)),
        ])
    } else {
        range_bounds(root.child("dimension").and_then(|d| attr(d, "ref")))
    };
    sheet.push("bounds", bounds);
    sheet.push(
        "dimension",
        opt(attr(&root, "dimension")
            .or_else(|| root.child("dimension").and_then(|d| attr(d, "ref")))),
    );
    if let Some(cols) = root.child("cols") {
        let list: Vec<Value> = cols
            .child_children("col")
            .map(|c| {
                obj(vec![
                    ("min", attr_i(c, "min")),
                    ("max", attr_i(c, "max")),
                    ("width", attr_f(c, "width")),
                    ("hidden", attr_b(c, "hidden", false)),
                    ("custom_width", attr_b(c, "customWidth", false)),
                    ("style_index", attr_i(c, "style")),
                    ("best_fit", attr_b(c, "bestFit", false)),
                    ("collapsed", attr_b(c, "collapsed", false)),
                    ("outline_level", attr_i(c, "outlineLevel")),
                    ("phonetic", attr_b(c, "phonetic", false)),
                ])
            })
            .collect();
        sheet.push("columns", Value::Array(list));
    }
    if let Some(p) = root.child("picture") {
        if let Some(rid) = attr(p, "r:id").or_else(|| attr(p, "id")) {
            sheet.push(
                "background",
                rels.get(rid)
                    .map(|r| {
                        obj(vec![
                            ("relationship_id", s(&r.id)),
                            ("target", s(&r.target)),
                        ])
                    })
                    .unwrap_or(Value::Null),
            );
        }
    }
    if let Some(sf) = root.child("sheetFormatPr") {
        sheet.push("format_properties", attrs_object(sf));
    }
    if let Some(sc) = root.child("scenarios") {
        sheet.push("scenarios", attrs_object(sc));
    }
    sheet.push("attributes", attrs_object(&root));
    Ok((sheet, tables))
}

fn switch_bounds(
    min_col: &mut u32,
    max_col: &mut u32,
    min_row: &mut u32,
    max_row: &mut u32,
    row: u32,
    col: u32,
) {
    *min_col = (*min_col).min(col);
    *max_col = (*max_col).max(col);
    *min_row = (*min_row).min(row);
    *max_row = (*max_row).max(row);
}

// ---------------------------------------------------------------------------
// Theme / document properties / extra OOXML parts
// ---------------------------------------------------------------------------

fn parse_theme(root: &Node) -> Value {
    let mut o = obj(vec![]);
    if let Some(scheme) = root.descendants("clrScheme").first() {
        let mut colors = obj(vec![]);
        for n in &scheme.children {
            let name = match n.local_name() {
                "dk1" => "dk1",
                "lt1" => "lt1",
                "dk2" => "dk2",
                "lt2" => "lt2",
                "accent1" => "accent1",
                "accent2" => "accent2",
                "accent3" => "accent3",
                "accent4" => "accent4",
                "accent5" => "accent5",
                "accent6" => "accent6",
                "hlink" => "hlink",
                "folHlink" => "folHlink",
                _ => continue,
            };
            let mut value = Value::Null;
            for c in &n.children {
                if let Some(v) = attr(c, "lastClr").or_else(|| attr(c, "val")) {
                    value = s(format!("#{v}"));
                }
            }
            colors.push(name, value);
        }
        o.push("colors", colors);
    }
    let mut fonts = obj(vec![]);
    for f in root.descendants("fontScheme") {
        for key in ["majorFont", "minorFont"] {
            if let Some(font) = f.child(key) {
                let mut fo = obj(vec![]);
                if let Some(latin) = font.child("latin") {
                    fo.push("latin", s(attr(latin, "typeface").unwrap_or("")));
                }
                if let Some(ea) = font.child("ea") {
                    fo.push("east_asian", s(attr(ea, "typeface").unwrap_or("")));
                }
                if let Some(cs) = font.child("cs") {
                    fo.push("complex_script", s(attr(cs, "typeface").unwrap_or("")));
                }
                let mut extra_fonts = obj(vec![]);
                for ff in font.child_children("font") {
                    if let Some(script) = attr(ff, "script") {
                        extra_fonts.push(script, s(attr(ff, "typeface").unwrap_or("")));
                    }
                }
                fo.push("script_fonts", extra_fonts);
                fonts.push(key, fo);
            }
        }
    }
    o.push("fonts", fonts);
    let mut fmt = obj(vec![]);
    for fs in root.descendants("fmtScheme") {
        for (key, tag) in [
            ("fills", "fillStyleLst"),
            ("lines", "lnStyleLst"),
            ("effects", "effectStyleLst"),
            ("background_fills", "bgFillStyleLst"),
        ] {
            if let Some(list) = fs.child(tag) {
                fmt.push(key, Value::Int(list.children.len() as i64));
            }
        }
    }
    o.push("format_scheme", fmt);
    if let Some(n) = root.descendants("theme").first() {
        o.push("name", opt(attr(n, "name")));
    }
    o
}

fn parse_simple_props(root: &Node) -> Value {
    let mut o = obj(vec![]);
    for c in &root.children {
        let v = c.text_content();
        if !v.is_empty() {
            o.push(c.local_name(), s(v));
        }
    }
    o
}

fn parse_pivot_table(root: &Node) -> Value {
    let mut o = attrs_object(root);
    if let Some(loc) = root.child("location") {
        o.push("location", attrs_object(loc));
    }
    let mut fields = Vec::new();
    for n in root
        .child_children("pivotFields")
        .flat_map(|p| p.child_children("pivotField"))
    {
        let mut fo = obj(vec![
            ("name", opt(attr(n, "name"))),
            ("axis", opt(attr(n, "axis"))),
            ("data_field", attr_b(n, "dataField", false)),
            ("show_all", attr_b(n, "showAll", false)),
            ("compact", attr_b(n, "compact", false)),
            ("default_subtotal", attr_b(n, "defaultSubtotal", true)),
        ]);
        for (tag, key) in [("items", "items"), ("autoSortScope", "auto_sort_scope")] {
            if let Some(x) = n.child(tag) {
                fo.push(key, Value::Int(x.children.len() as i64));
            }
        }
        fields.push(fo);
    }
    o.push("fields", Value::Array(fields));
    o.push(
        "row_fields",
        Value::Array(
            root.child("rowFields")
                .map(|r| r.child_children("field").map(|f| attr_i(f, "x")).collect())
                .unwrap_or_default(),
        ),
    );
    o.push(
        "column_fields",
        Value::Array(
            root.child("colFields")
                .map(|r| r.child_children("field").map(|f| attr_i(f, "x")).collect())
                .unwrap_or_default(),
        ),
    );
    o.push(
        "page_fields",
        Value::Array(
            root.child("pageFields")
                .map(|r| r.child_children("pageField").map(attrs_object).collect())
                .unwrap_or_default(),
        ),
    );
    o.push(
        "data_fields",
        Value::Array(
            root.child("dataFields")
                .map(|r| r.child_children("dataField").map(attrs_object).collect())
                .unwrap_or_default(),
        ),
    );
    o
}

fn parse_pivot_cache(archive: &Archive, root: &Node, path: &str) -> Value {
    let mut o = obj(vec![("path", s(path))]);
    for (k, v) in &root.attrs {
        o.push(k, s(v));
    }
    let mut fields = Vec::new();
    for cf in root
        .child_children("cacheFields")
        .flat_map(|x| x.child_children("cacheField"))
    {
        let mut fo = attrs_object(cf);
        let shared_items: Vec<Value> = cf
            .child("sharedItems")
            .map(|si| {
                si.children
                    .iter()
                    .filter_map(|x| {
                        if let Some(v) = attr(x, "v") {
                            Some(s(v))
                        } else if x.local_name() == "m" {
                            Some(Value::Null)
                        } else {
                            None
                        }
                    })
                    .collect()
            })
            .unwrap_or_default();
        fo.push("shared_items_count", Value::Int(shared_items.len() as i64));
        fo.push("shared_items", Value::Array(shared_items));
        fields.push(fo);
    }
    o.push("fields", Value::Array(fields));
    let records_path = path.replace("pivotCacheDefinition", "pivotCacheRecords");
    if records_path != path {
        if let Ok(Some(rec)) = decode_part(archive, &records_path) {
            o.push("record_count", attr_i(&rec, "count"));
        }
    }
    o
}

// ---------------------------------------------------------------------------
// Workbook
// ---------------------------------------------------------------------------

pub fn parse_workbook(data: &[u8]) -> Result<Value, String> {
    let archive = Archive::open(data.to_vec())?;
    let root_rels = parse_rels(&archive, "");
    let workbook_path = rel_by_type(&root_rels, "/officeDocument")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "xl/workbook.xml".into());
    let root = required_part(&archive, &workbook_path)?;
    let rels = parse_rels(&archive, &workbook_path);

    let shared_path = rel_by_type(&rels, "/sharedStrings")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "xl/sharedStrings.xml".into());
    let styles_path = rel_by_type(&rels, "/styles")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "xl/styles.xml".into());
    let theme_path = rel_by_type(&rels, "/theme")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "xl/theme/theme1.xml".into());

    let shared_node = decode_part(&archive, &shared_path)?;
    let shared = parse_shared_strings(shared_node.as_ref());
    let styles_node = decode_part(&archive, &styles_path)?;
    let (styles, styles_export) = styles_without_export(styles_node.as_ref());
    let theme = decode_part(&archive, &theme_path)?
        .map(|n| parse_theme(&n))
        .unwrap_or(Value::Null);

    let workbook_pr = root.child("workbookPr");
    let date1904 = workbook_pr.is_some_and(|n| n.attr_bool("date1904", false));

    let mut sheets = Vec::new();
    let mut all_tables: Vec<Value> = Vec::new();
    let mut table_paths = std::collections::HashSet::new();
    let sheet_nodes: Vec<&Node> = root
        .child("sheets")
        .map(|x| x.child_children("sheet").collect())
        .unwrap_or_default();
    for (index, sn) in sheet_nodes.iter().enumerate() {
        let name = attr(sn, "name").unwrap_or("Sheet").to_string();
        let rid = attr(sn, "r:id").or_else(|| attr(sn, "id")).unwrap_or("");
        let rel = rels.get(rid);
        let path = rel.map(|r| r.target.clone()).unwrap_or_default();
        let (mut sheet, mut tables) = if path.is_empty() || !archive.has(&path) {
            let mut o = obj(vec![
                ("path", s(&path)),
                ("rows", Value::Array(vec![])),
                ("cells", Value::Array(vec![])),
                ("error", s("找不到工作表关系/部件")),
            ]);
            o.push("tables", Value::Array(vec![]));
            (o, Vec::new())
        } else {
            parse_worksheet(&archive, &path, &name, &shared, &styles, date1904)?
        };
        sheet.push("name", s(&name));
        sheet.push("index", Value::Int(index as i64));
        sheet.push("sheet_id", attr_i(sn, "sheetId"));
        sheet.push("state", opt(attr(sn, "state").or(Some("visible"))));
        sheet.push("relationship_id", opt(Some(rid)));
        if let Some(rel) = rel {
            sheet.push("relationship", rel_obj(rel));
        }
        // Add header/footer, names etc into sheet metadata where useful.
        for table in tables.iter_mut() {
            table.push("sheet", s(&name));
            table.push("sheet_index", Value::Int(index as i64));
            if let Some(p) = table.get("path").and_then(|v| v.as_str()) {
                table_paths.insert(p.to_string());
            }
        }
        all_tables.extend(tables);
        sheets.push(sheet);
    }
    // Any unlinked table parts are still exposed in workbook.tables.
    for name in archive.names() {
        let lower = name.to_ascii_lowercase();
        if lower.starts_with("xl/tables/")
            && lower.ends_with(".xml")
            && !table_paths.contains(&name)
        {
            if let Ok(Some(troot)) = decode_part(&archive, &name) {
                if let Some(t) = troot.child("table").or(Some(&troot)) {
                    let mut table = parse_table_node(t, "", &name);
                    table.push("sheet", Value::Null);
                    table.push("sheet_index", Value::Int(-1));
                    all_tables.push(table);
                    table_paths.insert(name);
                }
            }
        }
    }

    let shared_values: Vec<Value> = shared
        .iter()
        .map(|sh| {
            let mut o = obj(vec![("text", s(&sh.text))]);
            if !sh.runs.is_empty() {
                o.push("runs", Value::Array(sh.runs.clone()));
            }
            o
        })
        .collect();

    let mut defined_names = Vec::new();
    if let Some(dn) = root.child("definedNames") {
        for n in dn.child_children("definedName") {
            let mut o = obj(vec![
                ("name", opt(attr(n, "name"))),
                ("value", s(n.text_content())),
                ("local_sheet_id", attr_i(n, "localSheetId")),
                ("hidden", attr_b(n, "hidden", false)),
                ("comment", opt(attr(n, "comment"))),
                ("function", attr_b(n, "function", false)),
                ("vb_procedure", attr_b(n, "vbProcedure", false)),
                ("xlm", attr_b(n, "xlm", false)),
            ]);
            if let Some(desc) = attr(n, "description") {
                o.push("description", s(desc));
            }
            defined_names.push(o);
        }
    }

    let core_path = rel_by_type(&root_rels, "/core-properties")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "docProps/core.xml".into());
    let app_path = rel_by_type(&root_rels, "/extended-properties")
        .map(|r| r.target.clone())
        .unwrap_or_else(|| "docProps/app.xml".into());
    let props = decode_part(&archive, &core_path)?
        .map(|n| parse_simple_props(&n))
        .unwrap_or(Value::Null);
    let app_props = decode_part(&archive, &app_path)?
        .map(|n| parse_simple_props(&n))
        .unwrap_or(Value::Null);

    let mut pivot_tables = Vec::new();
    let mut pivot_caches = Vec::new();
    let mut query_tables = Vec::new();
    let mut external_links = Vec::new();
    let mut media = Vec::new();
    let mut parts = Vec::new();
    for name in archive.names() {
        parts.push(s(&name));
        let lower = name.to_ascii_lowercase();
        if lower.starts_with("xl/pivottables/") && lower.ends_with(".xml") {
            if let Ok(Some(n)) = decode_part(&archive, &name) {
                if let Some(pt) = n.child("pivotTableDefinition").or(Some(&n)) {
                    let mut v = parse_pivot_table(pt);
                    v.push("path", s(&name));
                    pivot_tables.push(v);
                }
            }
        } else if lower.contains("pivotcachedefinition") && lower.ends_with(".xml") {
            if let Ok(Some(n)) = decode_part(&archive, &name) {
                pivot_caches.push(parse_pivot_cache(&archive, &n, &name));
            }
        } else if lower.starts_with("xl/querytables/") && lower.ends_with(".xml") {
            if let Ok(Some(n)) = decode_part(&archive, &name) {
                if let Some(qt) = n.child("queryTable") {
                    let mut v = attrs_object(qt);
                    v.push("path", s(&name));
                    if let Some(qtrel) = qt
                        .child("queryTableRefresh")
                        .and_then(|r| r.child("queryTableFields"))
                    {
                        v.push("fields_count", Value::Int(qtrel.children.len() as i64));
                    }
                    query_tables.push(v);
                }
            }
        } else if lower.starts_with("xl/externallinks/") && lower.ends_with(".xml") {
            if let Ok(Some(n)) = decode_part(&archive, &name) {
                let mut v = obj(vec![("path", s(&name))]);
                let book = n.descendants("externalBook").first().map(|b| {
                    b.child("sheetNames")
                        .map(|s| {
                            Value::Array(
                                s.child_children("sheetName")
                                    .map(|x| opt(attr(x, "val")))
                                    .collect::<Vec<_>>(),
                            )
                        })
                        .unwrap_or(Value::Null)
                });
                v.push("sheet_names", book.unwrap_or(Value::Null));
                external_links.push(v);
            }
        } else if lower.starts_with("xl/media/") {
            let size = archive
                .read(&name)
                .ok()
                .flatten()
                .map(|b| b.len() as i64)
                .unwrap_or(0);
            media.push(obj(vec![("path", s(&name)), ("size", Value::Int(size))]));
        }
    }

    let mut connections = Vec::new();
    if let Ok(Some(n)) = decode_part(&archive, "xl/connections.xml") {
        for c in n.child_children("connection") {
            connections.push(attrs_object(c));
        }
    }

    let mut wb_meta = obj(vec![]);
    if let Some(fp) = attr(&root, "fileVersion").or(None) {
        wb_meta.push("file_version_attr", s(fp));
    }
    if let Some(fv) = root.child("fileVersion") {
        wb_meta.push("file_version", attrs_object(fv));
    }
    if let Some(wp) = workbook_pr {
        wb_meta.push("properties", attrs_object(wp));
    }
    if let Some(wv) = root.child("workbookViews") {
        wb_meta.push(
            "views",
            Value::Array(
                wv.child_children("workbookView")
                    .map(attrs_object)
                    .collect(),
            ),
        );
    }
    if let Some(cp) = root.child("calcPr") {
        wb_meta.push("calculation", attrs_object(cp));
    }
    if let Some(wp) = root.child("workbookProtection") {
        wb_meta.push("protection", attrs_object(wp));
    }
    if let Some(ext) = root.child("externalReferences") {
        wb_meta.push(
            "external_references",
            Value::Array(
                ext.child_children("externalReference")
                    .map(|r| {
                        obj(vec![(
                            "relationship_id",
                            opt(attr(r, "r:id").or_else(|| attr(r, "id"))),
                        )])
                    })
                    .collect(),
            ),
        );
    }
    if let Some(pc) = root.child("pivotCaches") {
        wb_meta.push(
            "pivot_caches",
            Value::Array(
                pc.child_children("pivotCache")
                    .map(|p| {
                        obj(vec![
                            ("cache_id", attr_i(p, "cacheId")),
                            (
                                "relationship_id",
                                opt(attr(p, "r:id").or_else(|| attr(p, "id"))),
                            ),
                        ])
                    })
                    .collect(),
            ),
        );
    }
    wb_meta.push("attributes", attrs_object(&root));

    // Summaries for quick consumption.
    let mut feature_counts = obj(vec![]);
    let count_field = |sheets: &Vec<Value>, key: &str| -> i64 {
        sheets
            .iter()
            .map(|sh| match sh.get(key) {
                Some(Value::Array(a)) => a.len() as i64,
                _ => 0,
            })
            .sum()
    };
    let formula_count: i64 = sheets
        .iter()
        .map(|sh| match sh.get("cells") {
            Some(Value::Array(cells)) => {
                cells.iter().filter(|c| c.get("formula").is_some()).count() as i64
            }
            _ => 0,
        })
        .sum();
    let drawing_kind_count = |kind: &str| -> i64 {
        sheets
            .iter()
            .map(|sh| match sh.get("drawings") {
                Some(Value::Array(drawings)) => drawings
                    .iter()
                    .filter(|d| d.get("kind").and_then(Value::as_str) == Some(kind))
                    .count() as i64,
                _ => 0,
            })
            .sum()
    };
    for (key, value) in [
        ("sheets", sheets.len() as i64),
        ("tables", all_tables.len() as i64),
        ("comments", count_field(&sheets, "comments")),
        ("hyperlinks", count_field(&sheets, "hyperlinks")),
        ("merged_cells", count_field(&sheets, "merged_cells")),
        (
            "conditional_formats",
            count_field(&sheets, "conditional_formats"),
        ),
        ("data_validations", count_field(&sheets, "data_validations")),
        ("drawings", count_field(&sheets, "drawings")),
        ("charts", drawing_kind_count("chart")),
        ("images", drawing_kind_count("image")),
        ("formulas", formula_count),
        ("media", media.len() as i64),
        ("pivot_tables", pivot_tables.len() as i64),
        ("pivot_caches", pivot_caches.len() as i64),
        ("query_tables", query_tables.len() as i64),
        ("defined_names", defined_names.len() as i64),
    ] {
        feature_counts.push(key, Value::Int(value));
    }

    let result = obj(vec![
        ("format", s("xlsx")),
        ("reader", s("xlsx-reader")),
        ("reader_version", s(crate::READER_VERSION)),
        ("workbook_path", s(&workbook_path)),
        ("date1904", Value::Bool(date1904)),
        ("sheets", Value::Array(sheets)),
        ("tables", Value::Array(all_tables)),
        ("shared_strings", Value::Array(shared_values)),
        ("styles", styles_export),
        ("theme", theme),
        ("defined_names", Value::Array(defined_names)),
        ("properties", props),
        ("app_properties", app_props),
        ("workbook", wb_meta),
        ("pivot_tables", Value::Array(pivot_tables)),
        ("pivot_caches", Value::Array(pivot_caches)),
        ("query_tables", Value::Array(query_tables)),
        ("connections", Value::Array(connections)),
        ("external_links", Value::Array(external_links)),
        ("media", Value::Array(media)),
        ("features", feature_counts),
        ("parts", Value::Array(parts)),
        ("relationships", rels_obj(&rels)),
    ]);
    Ok(result)
}
