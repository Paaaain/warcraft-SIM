# XLSX Reader — Lua FFI 独立分发包（x86）

给**其他 Lua 项目**通过 `ffi` 模块加载的版本。与自己工程里的 `libxl.excel` /
`luaopen_libxl_excel` C 模块不同：这两个包是**纯 C ABI DLL**，不链接 `lua53.dll` /
`lua54.dll`，只用 `ffi.load` + `ffi.cdef` 调用。DLL 是 32 位 x86（`i686-pc-windows-msvc`）。

## 目录（单独列出）

| 目标运行时 | 目录 | DLL | Lua 包装 |
| --- | --- | --- | --- |
| Lua 5.3 x86 + ffi | `ffi/xlsx_reader_lua53_x86/` | `xlsx_reader.dll`（`xlsx_lua_compat()` = `lua53 x86`） | `xlsx.lua` |
| Lua 5.4 x86 + ffi | `ffi/xlsx_reader_lua54_x86/` | `xlsx_reader.dll`（`xlsx_lua_compat()` = `lua54 x86`） | `xlsx.lua` |

两个 DLL 是分别用各自 Cargo feature 编译的独立产物，DLL 里带有对应的
`xlsx_lua_compat` 标记；因为走 FFI 纯 C ABI，它们都适用于 x86 的 LuaJIT 风格
`ffi`（`ffi.load` / `ffi.cdef` / `ffi.string` / `ffi.new` / `ffi.copy`）环境。

## 用法

把目标目录中的 `xlsx_reader.dll` 与 `xlsx.lua` 放到你的项目里（保持同目录），然后：

```lua
local xlsx = require 'xlsx'          -- 或 dofile('.../xlsx.lua')
local wb, err = xlsx.read('book.xlsx')       -- 也支持 xlsx:read(path)
if not wb then error(err) end

print(xlsx.version(), xlsx.lua_compat())     -- 0.1.0, lua53 x86 / lua54 x86
print(wb.tables[1].name)                     -- 超级表
print(wb.sheets[1].cells[1].address, wb.sheets[1].cells[1].value)

local json = xlsx.read_json('book.xlsx')     -- 原始 JSON 字符串
```

如果 DLL 不在 `xlsx.lua` 同目录：

```lua
xlsx.use_dll('D:/tools/xlsx_reader.dll')     -- 或先设置 xlsx.dll_path
```

### 手动 FFI 调用（不使用 xlsx.lua）

```lua
local ffi = require 'ffi'
ffi.cdef [[
  const char* xlsx_version(void);
  const char* xlsx_lua_compat(void);
  const char* xlsx_last_error(void);
  char* xlsx_read_json(const char* path);
  char* xlsx_read_json_len(const char* path, size_t* out_len);
  void xlsx_free(char* ptr);
  uint32_t xlsx_abi_version(void);
]]
local lib = ffi.load('ffi/xlsx_reader_lua53_x86/xlsx_reader.dll')
local ptr = lib.xlsx_read_json('book.xlsx')
if ptr == nil then error(ffi.string(lib.xlsx_last_error())) end
local json = ffi.string(ptr)
lib.xlsx_free(ptr)
-- 再用你的 JSON 库解析，或用 xlsx.lua 的 _decode_json(json)
```

`xlsx.lua` 自带纯 Lua JSON 解码器，不依赖 SIM 的 `sim.json` 或第三方库。
JSON 数组里的 `null` 会保留为 `xlsx.json_null` 占位（用 `xlsx.is_null(v)` 判断），
对象里的 `null` 字段被省略（nil）。

## 返回的 `wb` 模型

与 `jass-vm/crates/xlsx-reader/README.md` 完全一致，重点：

- `wb.tables[]`：Excel 超级表/ListObject（`name/display_name/ref/bounds/
  header_row_count/totals_row_count/columns[]/auto_filter/sort_state/style/attributes`）
- `wb.sheets[]`：`cells[]`（地址/类型/值/日期/公式/富文本/批注/超链接）、`rows[]`、
  `merged_cells[]`、`comments[]`、`hyperlinks[]`、`data_validations[]`、
  `conditional_formats[]`、`views[]`、`tables[]`、`drawings[]`、`columns[]`…
- `wb.shared_strings / styles / theme / defined_names / properties / media /
  pivot_tables / pivot_caches / query_tables / connections / external_links / features`

完整字段与功能边界见 [`../jass-vm/crates/xlsx-reader/README.md`](../jass-vm/crates/xlsx-reader/README.md)。

## 验证

- `xlsx_reader.dll` 两个 x86 版本均通过 32 位 `LoadLibraryA` + `GetProcAddress` 冒烟测试
  （等价于 `ffi.load`），`xlsx_lua_compat()` 分别返回 `lua53 x86` / `lua54 x86`，
  `xlsx_read_json_len` 成功读取含超级表/图表/批注的夹具（JSON 长度 38032）。
- `xlsx.lua` 的 JSON 解码器在仓库自带 Lua 5.3 上对实际 DLL 输出解码通过（本机该
  `lua53.exe` 不带 ffi，故未在本机做真实 `ffi.load`；DLL 的 C ABI 已由 x86 动态加载验证）。
- 解析器/工作簿模型测试在 `jass-vm/crates/xlsx-reader/tests/parser.rs`（5 个用例）。

## 边界

- 只读；不计算公式；不渲染图表/图片；加密 xlsx、旧 OLE `.xls/.xlsb` 不支持。
- 图表/图片/透视表/查询表/外部链接仅元数据；图片二进制不嵌入返回表（记录 `media[]`
  路径与大小）。
- 路径按 UTF-8 传给 C ABI（Windows 下内部转宽字符）；请确保 Lua 里传入的路径是 UTF-8。
