# xlsx-reader — Rust XLSX 读取器（无第三方依赖）

本 crate 为 SIM 的 `libxl.excel` 提供 **Rust 原生 `.xlsx/.xlsm` 解析**，编译为
`xlsx_reader.dll`（Lua 5.3 C 模块 + 小型 C ABI）。不依赖 zip/xml/serde 等外部 crate：
内置 ZIP/ZIP64 读取、raw DEFLATE 解压和 OOXML XML DOM 解析。

## 文件

| 文件 | 作用 |
| --- | --- |
| `src/zip.rs` | ZIP 中央目录/ZIP64 读取、stored/deflate 解压 |
| `src/xml.rs` | OOXML XML 解析（命名空间不敏感、实体/CDATA/注释） |
| `src/xlsx.rs` | 工作簿/工作表/样式/表格/绘图等模型组装 |
| `src/json.rs` | 输出值树 + JSON 序列化 |
| `../xlsx-reader-lua/src/lib.rs` | `luaopen_libxl_excel`、路径/二进制读取与 C ABI |
| `tests/parser.rs` | XlsxWriter + openpyxl 真实 xlsx 夹具测试 |

## 构建

```powershell
cd jass-vm
cargo build --offline --release -p xlsx-reader-lua --target i686-pc-windows-msvc
Copy-Item target\i686-pc-windows-msvc\release\xlsx_reader.dll ..\bin\xlsx_reader.dll -Force
```

产物为 32 位 DLL（与 `bin/lua53.exe` 匹配，通过 Windows `raw-dylib` 链接 `lua53`）。
`libxl_excel.lua` 会自动在 `bin/xlsx_reader.dll`、`bin/libxl_excel.dll` 等候选路径寻找它，
也可通过 `cfg.xlsx_reader_dll` 或全局 `XLSX_READER_DLL` 指定。

## Lua API

```lua
local excel = require 'libxl.excel'
local wb, err = excel:read('path/to/book.xlsx')      -- 等价 excel:load(path) / excel:read_xlsx(path)
local wb2, err2 = excel:load()                      -- 旧行为：excel_data.lua 快照（热更新）
local json = excel:read_json('path/to/book.xlsx')   -- 同一模型的 UTF-8 JSON

-- 直接解析内存中的 xlsx 字节，不需要文件路径
local f = assert(io.open('path/to/book.xlsx', 'rb'))
local data = f:read('a')
f:close()
local wb3, err3 = excel:read_bytes(data)            -- 等价 excel:load_bytes(data) / excel:read_xlsx_bytes(data)
local json3 = excel:read_json_bytes(data)
local ok, dll_path = excel:has_rust_reader()
```

`excel:read(source)` / `excel:read_json(source)` 在字符串以 ZIP 文件头 `PK` 开头时也会自动
走二进制模式；显式调用 `read_bytes` / `read_json_bytes` 更清晰，也不会与路径混淆。

`package.loadlib("bin/xlsx_reader.dll", "luaopen_libxl_excel")` 也可直接得到 DLL 模块：
`mod.read(path)`、`mod.read_json(path)`、`mod.read_bytes(data)`、
`mod.load_bytes(data)`、`mod.read_json_bytes(data)`、`mod.version()`。

### C ABI

```c
const char* xlsx_version(void);
char* xlsx_read_json(const char* path);  // NULL on error; free with xlsx_free
char* xlsx_read_json_len(const char* path, size_t* out_len);
char* xlsx_read_json_bytes(const uint8_t* data, size_t len); // 二进制 xlsx，无需路径
char* xlsx_read_json_bytes_len(const uint8_t* data, size_t len, size_t* out_len);
void xlsx_free(char* ptr);
const char* xlsx_last_error(void);
```

`xlsx_read_json_bytes*` 接收已在内存中的 `.xlsx/.xlsm` 字节（无需 NUL 结尾，可含任意二进制），
成功时返回 JSON（由 Rust 分配，用 `xlsx_free` 释放），失败时返回 NULL 并设置 `xlsx_last_error`。
返回的 JSON 与路径 API 相同，只是不含顶层 `path` 字段（工作表/部件自带的 `path` 仍是部件路径）。

## 返回模型（关键字段）

工作簿：

```text
format="xlsx", reader="xlsx-reader", reader_version, path (read_xlsx 文件 API)
date1904, workbook_path
sheets[]  tables[]  defined_names[]  shared_strings[]  styles  theme
properties  app_properties  workbook{properties,views,calculation,protection,...}
pivot_tables[]  pivot_caches[]  query_tables[]  connections[]  external_links[]
media[]  features{sheets,tables,comments,hyperlinks,merged_cells,
  conditional_formats,data_validations,drawings,formulas,media,pivot_tables,...}
parts[]  relationships[]
```

工作表 `sheets[i]`：

- `name / index / sheet_id / state / path`，`bounds{min_row,min_col,max_row,max_col}`，`dimension`
- `cells[]`：`address,row,col,type,value,raw,serial,date,formatted,style_index,number_format,
  formula{text,type,ref,shared_index},shared_string_index,rich_text[],comment,hyperlink`
  - `type`：`string | number | boolean | error | date | empty | formula`
  - 日期单元格：`value`/`date` 为按 number_format 分类的 ISO 日期（或日期时间/纯时间），
    `serial` 为 Excel 序列值；`raw` 保留原始 `<v>` 文本
  - 公式保存 `formula.text`（含共享公式平移展开）；缓存值保留在 `value`（无缓存值为 `null`）
- `rows[]`：`{row, cells[], values[], min_col}`（只展开实际存在的行；单元格过宽时省略 `values`）
- `row_meta[]`、`columns[]`（宽度/隐藏/样式/outline）、`merged_cells[]`
- `views[]`（sheetView/pane/freeze/selections）、`hyperlinks[]`、`comments[]`
- `conditional_formats[]`、`data_validations[]`
- `tables[]` / `table_names[]`，`drawings[]`、`legacy_drawings[]`、`background`
- `extras{auto_filter,protection,protected_ranges,print_options,page_margins,page_setup,
  header_footer,breaks,properties}`、`relationships[]`、`attributes`

### Excel 超级表（ListObject / `tableParts`）

`workbook.tables[]` 与 `sheet.tables[]` 中每张表包含：

- `name/display_name/sheet/sheet_index/path/id/ref/bounds`
- `header_row_count`（默认 1）、`totals_row_count`（默认 0）、`header_row_shown/totals_row_shown`
- `columns[]`：`id,name,unique_name,totals_row_function,totals_row_label,
  calculated_column_formula,totals_row_formula,xml_column_pr,...`
- `column_names[]`
- `auto_filter{ref,columns[{col_id,filters/custom_filters/dynamic_filter/top10/color_filter/icon_filter,...}]}`
- `sort_state{ref,case_sensitive,sort_method,conditions[]}`
- `style{name,show_first_column,show_last_column,show_row_stripes,show_column_stripes}`
- `attributes`：原始 `table` 节点全部属性，避免遗漏新属性

表内结构化引用公式（如 `=SUM(超级表[[#This Row],[数量]])`、`=SUBTOTAL(109,超级表[数量])`）
作为公式文本完整保留。

## 覆盖的 OOXML 读取功能

- ZIP：stored/deflate、data descriptor（从中央目录读取）、ZIP64 目录/extra、UTF-8 名称
- 共享字符串 / inlineStr / 富文本（runs + rPr 字体属性）/ phonetic 容错
- 样式：numFmts（内置 + 自定义）、fonts、fills（pattern/gradient）、borders、cellStyleXfs、
  cellXfs、cellStyles、dxfs、tableStyles、colors/indexedColors/mruColors
- 日期：1900（含 1900-02-29 伪日期处理）与 1904 日期系统；按格式区分日期/日期时间/纯时间
- 数值格式化（General/百分比/千分位/货币/E 科学计数/小数位）
- 公式：普通、共享（主公式 + 相对 A1 平移）、数组、dataTable 属性、缓存值
- 工作表：dimension、rows/cols 尺寸/隐藏/样式/outline、冻结窗格、selection、合并单元格、
  超链接（外部/内部）、批注（作者/文本/评论属性）、数据验证、条件格式、自动筛选、
  排序、保护/保护区域、打印选项/页边距/页面设置/页眉页脚/分页符、背景图、sheetPr/
  outlinePr/pageSetUpPr、scenarios
- 表格：见上（超级表全部主要属性 + 列公式 + 自动筛选/排序/样式）
- 绘图：twoCell/oneCell/absolute anchors、图片（关系 → media 大小）、形状（名称/文本）、
  连接线、组合、graphicFrame；图表类型/标题/图例/系列引用/缓存点
- 数据透视表：pivotTableDefinition 字段/行列页数据字段/位置；pivotCacheDefinition 字段、
  sharedItems、记录数；透视表缓存/查询表/连接/外部链接的库存与元数据
- 主题：配色方案、主/次字体、格式方案计数
- 文档属性：core.xml / app.xml 字段、workbook 属性/视图/计算属性/保护
- `parts[]` 列出全部 zip 部件，未专门建模的部件信息不丢失

## 明确边界

- 只读，不写入 xlsx；不计算公式（保留公式文本与文件中的缓存值）。
- 不支持加密/带密码的 xlsx；不读取旧版 OLE `.xls/.xlsb`（返回明确错误）。
- 图表仅提取类型/标题/系列引用与缓存点，不渲染；图片只记录关系、媒体路径和大小，不把
  二进制媒体嵌入 Lua 表（可按 `media[].path` 自行从 zip 取出）。
- 外部链接/查询连接/透视表缓存仅做结构与元数据提取，不解析远程数据源或执行查询。
- 公式共享平移为轻量 A1 扫描（不处理字符串外复杂命名、3D 引用、整列引用平移等全部
  边界；单元格仍保留原始公式类型/引用信息）。
- Excel 动态数组、LAMBDA/新函数等新公式语法保留文本；不执行。
- 样式主题色仅保留 `rgb/theme/tint/indexed` 原始引用，不强制解析成最终 ARGB。

## 测试

```powershell
cd jass-vm
cargo test --offline -p xlsx-reader
```

夹具 `tests/fixtures/features.xlsx`（XlsxWriter）与 `openpyxl.xlsx`（openpyxl）覆盖：
超级表/Total row/表内公式、autoFilter、表格样式、共享字符串/富文本、日期/百分比/货币、
合并单元格、批注、超链接、数据验证、条件格式、冻结窗格、隐藏工作表、定义名称、
图表/图片、文档属性。
