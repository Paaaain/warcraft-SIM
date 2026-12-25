use xlsx_reader::{Value, read_xlsx_bytes};

fn fixture() -> Value {
    read_xlsx_bytes(include_bytes!("fixtures/features.xlsx")).expect("fixture parses")
}

fn find_cell<'a>(sheet: &'a Value, address: &str) -> &'a Value {
    sheet
        .get("cells")
        .and_then(|c| match c {
            Value::Array(items) => items
                .iter()
                .find(|cell| cell.get("address").and_then(Value::as_str) == Some(address)),
            _ => None,
        })
        .unwrap_or_else(|| panic!("cell {address} not found"))
}

#[test]
fn reads_tables_styles_formulas_and_features() {
    let wb = fixture();
    assert_eq!(wb.get("format").and_then(Value::as_str), Some("xlsx"));
    let tables = match wb.get("tables") {
        Some(Value::Array(t)) => t,
        _ => panic!("tables missing"),
    };
    assert_eq!(tables.len(), 1);
    let table = &tables[0];
    assert_eq!(table.get("name").and_then(Value::as_str), Some("超级表"));
    assert_eq!(table.get("ref").and_then(Value::as_str), Some("A1:H4"));
    assert_eq!(
        table.get("totals_row_count").map(|v| format!("{v:?}")),
        Some("Int(1)".into())
    );
    let cols = match table.get("columns") {
        Some(Value::Array(c)) => c,
        _ => panic!("table columns missing"),
    };
    assert_eq!(cols.len(), 8);
    assert_eq!(cols[0].get("name").and_then(Value::as_str), Some("名称"));
    assert!(table.get("auto_filter").is_some(), "table autoFilter");
    assert_eq!(
        table
            .get("style")
            .and_then(|s| s.get("name"))
            .and_then(Value::as_str),
        Some("TableStyleMedium2")
    );

    let sheets = match wb.get("sheets") {
        Some(Value::Array(s)) => s,
        _ => panic!("sheets missing"),
    };
    assert_eq!(sheets.len(), 2);
    let sheet = &sheets[0];
    assert_eq!(sheet.get("name").and_then(Value::as_str), Some("数据"));
    assert_eq!(sheet.get("state").and_then(Value::as_str), Some("visible"));
    assert_eq!(
        sheets[1].get("state").and_then(Value::as_str),
        Some("hidden")
    );

    // Rich strings / merged cells / comments / hyperlinks.
    assert!(
        sheet
            .get("merged_cells")
            .and_then(|v| match v {
                Value::Array(a) => Some(a.iter().any(|x| x.as_str() == Some("J1:K1"))),
                _ => None,
            })
            .unwrap_or(false)
    );
    let j3 = find_cell(sheet, "J3");
    assert_eq!(
        j3.get("value").and_then(Value::as_str),
        Some("富文本：粗体斜体红")
    );
    assert!(j3.get("rich_text").is_some());
    assert_eq!(
        j3.get("comment").and_then(Value::as_str),
        Some("这是批注：支持富文本")
    );
    let j7 = find_cell(sheet, "J7");
    assert_eq!(
        j7.get("hyperlink").and_then(Value::as_str),
        Some("https://example.com/xlsx?q=1")
    );

    // Dates, percentages, formulas.
    let j4 = find_cell(sheet, "J4");
    assert_eq!(j4.get("type").and_then(Value::as_str), Some("date"));
    assert_eq!(j4.get("date").and_then(Value::as_str), Some("2024-12-31"));
    let j5 = find_cell(sheet, "J5");
    assert_eq!(j5.get("formatted").and_then(Value::as_str), Some("25.6%"));
    let f3 = find_cell(sheet, "F3");
    assert_eq!(
        f3.get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("B3*C3")
    );
    let b8 = find_cell(sheet, "B8");
    assert_eq!(
        b8.get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("SUM(超级表[[#This Row],[数量]])")
    );
    assert!(b8.get("formula").is_some());
    assert_eq!(
        b8.get("value").and_then(|v| match v {
            Value::Num(n) => Some(*n),
            _ => None,
        }),
        Some(3.0)
    );

    // Sheet extras.
    let cf = sheet
        .get("conditional_formats")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert_eq!(cf.len(), 1);
    let dv = sheet
        .get("data_validations")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert_eq!(dv.len(), 1);
    assert_eq!(dv[0].get("type").and_then(Value::as_str), Some("decimal"));
    let views = sheet
        .get("views")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(views[0].get("pane").is_some());
    let drawings = sheet
        .get("drawings")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(
        drawings
            .iter()
            .any(|d| d.get("kind").and_then(Value::as_str) == Some("chart"))
    );
    assert!(
        drawings
            .iter()
            .any(|d| d.get("kind").and_then(Value::as_str) == Some("image"))
    );
    assert!(drawings.iter().any(|d| {
        d.get("chart")
            .and_then(|c| c.get("title"))
            .and_then(Value::as_str)
            == Some("示例图表")
    }));
    let media = wb
        .get("media")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(!media.is_empty());

    let names = wb
        .get("defined_names")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(
        names
            .iter()
            .any(|n| n.get("name").and_then(Value::as_str) == Some("测试区域"))
    );
    assert!(wb.get("styles").and_then(|s| s.get("cell_xfs")).is_some());
    let props = wb.get("properties");
    assert_eq!(
        props.and_then(|p| p.get("title")).and_then(Value::as_str),
        Some("XLSX feature fixture")
    );
}

#[test]
fn reads_openpyxl_shared_strings_table_and_chart() {
    let wb =
        read_xlsx_bytes(include_bytes!("fixtures/openpyxl.xlsx")).expect("openpyxl fixture parses");
    let sheets = match wb.get("sheets") {
        Some(Value::Array(s)) => s,
        _ => panic!("sheets missing"),
    };
    assert_eq!(sheets.len(), 2);
    let sheet = &sheets[0];
    assert_eq!(sheet.get("name").and_then(Value::as_str), Some("Shared"));
    assert_eq!(
        sheets[1].get("state").and_then(Value::as_str),
        Some("hidden")
    );
    assert_eq!(
        find_cell(sheet, "A2").get("value").and_then(Value::as_str),
        Some("木剑")
    );
    assert_eq!(
        find_cell(sheet, "C2").get("date").and_then(Value::as_str),
        Some("2024-01-02T08:30:00")
    );
    assert_eq!(
        find_cell(sheet, "D2")
            .get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("B2*2")
    );
    assert_eq!(
        find_cell(sheet, "F2")
            .get("hyperlink")
            .and_then(Value::as_str),
        Some("https://example.org/x")
    );
    assert_eq!(
        find_cell(sheet, "E7")
            .get("comment")
            .and_then(Value::as_str),
        Some("openpyxl 批注")
    );
    let tables = match wb.get("tables") {
        Some(Value::Array(t)) => t,
        _ => panic!("tables missing"),
    };
    assert_eq!(tables.len(), 1);
    assert_eq!(
        tables[0].get("name").and_then(Value::as_str),
        Some("OpenTable")
    );
    assert_eq!(
        tables[0]
            .get("style")
            .and_then(|s| s.get("show_first_column"))
            .and_then(|v| match v {
                Value::Bool(b) => Some(*b),
                _ => None,
            }),
        Some(true)
    );
    assert_eq!(
        tables[0].get("header_row_count").and_then(|v| match v {
            Value::Int(n) => Some(*n),
            _ => None,
        }),
        Some(1)
    );
    assert_eq!(
        tables[0].get("totals_row_count").and_then(|v| match v {
            Value::Int(n) => Some(*n),
            _ => None,
        }),
        Some(0)
    );
    let drawings = sheet
        .get("drawings")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(
        drawings
            .iter()
            .any(|d| d.get("kind").and_then(Value::as_str) == Some("chart"))
    );
    assert!(
        sheet
            .get("merged_cells")
            .and_then(|v| match v {
                Value::Array(a) => Some(a.iter().any(|x| x.as_str() == Some("E1:F1"))),
                _ => None,
            })
            .unwrap_or(false)
    );
    let names = wb
        .get("defined_names")
        .and_then(|v| match v {
            Value::Array(a) => Some(a),
            _ => None,
        })
        .unwrap();
    assert!(
        names
            .iter()
            .any(|n| n.get("name").and_then(Value::as_str) == Some("结果区"))
    );
}

#[test]
fn rejects_non_xlsx_inputs_with_clear_errors() {
    let err = read_xlsx_bytes(b"not a zip file at all").unwrap_err();
    assert!(
        err.contains("xlsx/zip") || err.contains("xlsx"),
        "unexpected error: {err}"
    );
    let ole = [0xD0u8, 0xCF, 0x11, 0xE0, 0, 0, 0, 0];
    let err = read_xlsx_bytes(&ole).unwrap_err();
    assert!(
        err.contains("OLE") || err.contains("xls"),
        "unexpected error: {err}"
    );
}

#[test]
fn json_output_and_file_api_work() {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/features.xlsx");
    let json = xlsx_reader::read_xlsx_json(path).expect("json");
    assert!(json.starts_with('{'), "JSON should be an object");
    assert!(json.contains("\"format\":\"xlsx\""));
    assert!(json.contains("\"display_name\":\"超级表\""));
    let wb = xlsx_reader::read_xlsx(path).expect("file api");
    assert_eq!(wb.get("path").and_then(Value::as_str), Some(path));
}

#[test]
fn reads_inline_strings_and_translates_shared_formulas() {
    let wb =
        read_xlsx_bytes(include_bytes!("fixtures/shared_formula.xlsx")).expect("compat fixture");
    let sheet = match wb.get("sheets") {
        Some(Value::Array(s)) => &s[0],
        _ => panic!("no sheet"),
    };
    assert_eq!(
        find_cell(sheet, "A1").get("value").and_then(Value::as_str),
        Some("内联标题")
    );
    let c1 = find_cell(sheet, "C1");
    assert_eq!(
        c1.get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("B1*10")
    );
    let c2 = find_cell(sheet, "C2");
    assert_eq!(
        c2.get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("B2*10"),
        "shared formula relative refs should be translated"
    );
    let c3 = find_cell(sheet, "C3");
    assert_eq!(
        c3.get("formula")
            .and_then(|f| f.get("text"))
            .and_then(Value::as_str),
        Some("B3*10")
    );
    assert_eq!(
        c3.get("value").and_then(|v| match v {
            Value::Num(n) => Some(*n),
            _ => None,
        }),
        Some(40.0)
    );
}
