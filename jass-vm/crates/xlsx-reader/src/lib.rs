//! Pure-Rust, dependency-free XLSX reader used by the `xlsx_reader.dll` Lua
//! module and by SIM's `libxl.excel` fallback.
//!
//! Supported read model includes:
//! - ZIP/DEFLATE containers (including ZIP64 directory records)
//! - shared strings / rich text / inline strings
//! - styles (number formats, fonts, fills, borders, alignment, protection, dxfs)
//! - dates and Excel 1900/1904 date systems
//! - formulas (normal/shared/array/dataTable) with cached values
//! - merged cells, hyperlinks, comments, data validations, conditional formats
//! - sheet views/freeze panes, column widths, row heights, sheet protection,
//!   page setup/margins/header-footer, breaks
//! - Excel Tables / ListObjects ("超级表") including columns, totals row,
//!   calculated columns, autoFilter, sortState and table style info
//! - drawings (pictures, charts, shapes), chart metadata, media inventory
//! - workbook/defined names, document properties, pivot/query/external parts
//!   inventory
//!
//! Encrypted xlsx and legacy binary .xls/.xlsb are rejected with a clear error.

mod json;
mod xlsx;
mod xml;
mod zip;

pub use json::Value;

pub const READER_VERSION: &str = "0.1.0";

/// Parse an xlsx byte buffer into a JSON-like value tree.
pub fn read_xlsx_bytes(bytes: &[u8]) -> Result<Value, String> {
    xlsx::parse_workbook(bytes)
}

/// Parse an xlsx byte buffer and serialize the result as UTF-8 JSON.
pub fn read_xlsx_bytes_json(bytes: &[u8]) -> Result<String, String> {
    read_xlsx_bytes(bytes).map(|value| value.to_json())
}

/// Parse an xlsx file on disk into a JSON-like value tree.
pub fn read_xlsx(path: &str) -> Result<Value, String> {
    let bytes = std::fs::read(path).map_err(|e| format!("无法读取 xlsx 文件 {path}: {e}"))?;
    let mut value = read_xlsx_bytes(&bytes)?;
    if let Value::Object(entries) = &mut value {
        entries.insert(0, ("path".to_string(), Value::Str(path.to_string())));
    }
    Ok(value)
}

pub fn read_xlsx_json(path: &str) -> Result<String, String> {
    read_xlsx(path).map(|value| value.to_json())
}
