# SIM Lua FFI 独立分发包（x86）

给**其他 Lua 项目**通过 `ffi` 模块加载的版本。与自己工程里的 `libxl.excel` /
`luaopen_libxl_excel` C 模块不同：这些包是**纯 C ABI DLL**，不链接 `lua53.dll` /
`lua54.dll`，只用 `ffi.load` + `ffi.cdef` 调用。DLL 是 32 位 x86（`i686-pc-windows-msvc`）。

## 目录（单独列出）

| 目标运行时 | 目录 | DLL | Lua 包装 |
| --- | --- | --- | --- |
| Lua 5.3 x86 + ffi | `ffi/xlsx_reader_lua53_x86/` | `xlsx_reader.dll`（`xlsx_lua_compat()` = `lua53 x86`） | `xlsx.lua` |
| Lua 5.4 x86 + ffi | `ffi/xlsx_reader_lua54_x86/` | `xlsx_reader.dll`（`xlsx_lua_compat()` = `lua54 x86`） | `xlsx.lua` |
| Lua 5.3 x86 + ffi | `ffi/bignum_lua53_x86/` | `bignum.dll`（`bignum_lua_compat()` = `lua53 x86`） | `bignum.lua` |
| Lua 5.4 x86 + ffi | `ffi/bignum_lua54_x86/` | `bignum.dll`（`bignum_lua_compat()` = `lua54 x86`） | `bignum.lua` |
| Lua 5.3 x86 + ffi | `ffi/jass_check_lua53_x86/` | `jass_check.dll`（`jass_check_lua_compat()` = `lua53 x86`） | `jass_check.lua` |
| Lua 5.4 x86 + ffi | `ffi/jass_check_lua54_x86/` | `jass_check.dll`（`jass_check_lua_compat()` = `lua54 x86`） | `jass_check.lua` |

每个 DLL 是分别用各自 Cargo feature 编译的独立产物，DLL 里带有对应的
`*_lua_compat` 标记；因为走 FFI 纯 C ABI，它们都适用于 x86 的 LuaJIT 风格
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

-- 已有 xlsx 二进制数据（如来自内存/网络/其他库）时无需路径
local f = assert(io.open('book.xlsx', 'rb'))
local data = f:read('a')
f:close()
local wb2, err2 = xlsx.read_bytes(data)      -- 等价 xlsx.load_bytes(data) / xlsx.read_xlsx_bytes(data)
local json2 = xlsx.read_json_bytes(data)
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
  char* xlsx_read_json_bytes(const uint8_t* data, size_t len);
  char* xlsx_read_json_bytes_len(const uint8_t* data, size_t len, size_t* out_len);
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

`xlsx.read_bytes(data)` / `xlsx.read_json_bytes(data)` 接受任意二进制 xlsx 字节串（无需
NUL 结尾、无需文件路径）；失败时返回 `nil, err`。底层 `xlsx_read_json_bytes_len` 成功返回
JSON（`xlsx_free` 释放），失败返回 NULL 并写入 `xlsx_last_error`；结果不含顶层 `path` 字段。
`xlsx.read(source)` / `xlsx.read_json(source)` 在字符串以 ZIP 头 `PK` 开头时也会自动按二进制
数据读取；显式 `read_bytes` / `read_json_bytes` 更适合处理未知来源的数据。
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

## bignum（大整数模幂 + SHA-1）

对应 SIM 的 `jass.bignum`，两个版本位于 `ffi/bignum_lua53_x86/`、`ffi/bignum_lua54_x86/`：

```lua
local bn = require 'bignum'
local a = bn.new(bn.bin('00000005'))
local e = bn.new(bn.bin('00000075'))
local m = bn.new(bn.bin('00000013'))
print(bn.hex(tostring(a:powmod(e, m))))  --> 01
print(bn.hex(bn.sha1('abc')))            --> A9993E364706816ABA3E25717850C26C9CD0D89D
```

提供 `hex(binary)`、`bin(hex)`、`new(binary)`、`sha1(data)`，以及
`big:powmod(exponent, modulus)`、`tostring`、`#`；语义与 `jass.bignum` 一致
（二进制小端，十六进制大端；`bin` 要求偶数长度，非法字符按 0，无 `__eq`）。C ABI：
`bignum_version`、`bignum_lua_compat`、`bignum_last_error`、
`bignum_sha1(data,len,out20)`、`bignum_powmod(base,blen,exp,elen,mod,mlen,out,out_cap)`。

## jass_check（JASS 解析/类型检查）

复用 Rust VM 的 `check_with_common`，把 JASS 诊断能力做成纯 C ABI DLL，位于
`ffi/jass_check_lua53_x86/`、`ffi/jass_check_lua54_x86/`：

```lua
local jc = require 'jass_check'
local r, err = jc.check(script_text, extension_prelude)  -- prelude 可省略/为 nil
if not r then error(err) end
if r.ok then
    print(r.files, r.functions, r.globals)
else
    for _, d in ipairs(r.diagnostics) do
        print(d.file, d.line, d.column, d.message)
    end
end
local r2 = jc.check_file('war3map.j', extension_prelude)
```

内嵌 1.27b `common.j`，可选扩展 prelude（如 `jass.code`/`jass.japi`/`jass.ai` 声明）；
**不执行脚本、不需要 native 实现或 Lua hook**。结果表
`{ok, files, functions, globals, diagnostics[]}`；诊断时返回 `ok=false` 而非 nil。
C ABI：`jass_check_json` / `jass_check_json_len` / `jass_check_file_json` /
`jass_check_file_json_len` / `jass_check_free` / `jass_check_version` /
`jass_check_lua_compat` / `jass_check_last_error`。

## 验证

- `xlsx_reader.dll` 两个 x86 版本均通过 32 位 `LoadLibraryA` + `GetProcAddress` 冒烟测试
  （等价于 `ffi.load`），`xlsx_lua_compat()` 分别返回 `lua53 x86` / `lua54 x86`，
  `xlsx_read_json_len` 成功读取含超级表/图表/批注的夹具（JSON 长度 38032）。
- `xlsx.lua` 的 JSON 解码器在仓库自带 Lua 5.3 上对实际 DLL 输出解码通过（本机该
  `lua53.exe` 不带 ffi，故未在本机做真实 `ffi.load`；DLL 的 C ABI 已由 x86 动态加载验证）。
- 解析器/工作簿模型测试在 `jass-vm/crates/xlsx-reader/tests/parser.rs`（5 个用例）。
- `bignum.dll` 两个版本通过 x86 `LoadLibraryA`+`GetProcAddress` 冒烟：SHA-1 已知向量与
  `powmod` 大数向量通过；`bignum.lua` 的 hex/bin/new 及严格偶数长度/非法字符按 0/无 `__eq`
  语义在 Lua 5.3 与 YDWE Lua 5.4 + luaffi 上验证。
- `jass_check.dll` 两个版本通过 x86 动态加载：合法脚本 `ok=true`，非法脚本返回诊断
  `war3map.j:2:23 unknown variable 'nope'`；`jass_check.lua` 的 JSON 解码验证通过。
- **已在 YDWE 自带 Lua 5.4 + luaffi x86 运行时实测**：从 actboy168/YDWE 的
  `Build/lua/luabuild/` 取 `lua.exe` + `lua54.dll` + `ffi.dll`（`ffi.os=Windows`、
  `ffi.arch=x86`），三个 Lua 5.4 包（`xlsx_reader` / `bignum` / `jass_check`）均通过真实
  `ffi.load` + `ffi.cdef` 调用：xlsx 读出超级表、bignum SHA-1/大数模幂正确、
  jass_check 返回合法/非法脚本结果。`luaffi` 与 LuaJIT 风格 `ffi` 的 `load/cdef/new/
  string/copy/cast` 兼容。

## 边界

- 只读；不计算公式；不渲染图表/图片；加密 xlsx、旧 OLE `.xls/.xlsb` 不支持。
- 图表/图片/透视表/查询表/外部链接仅元数据；图片二进制不嵌入返回表（记录 `media[]`
  路径与大小）。
- 路径按 UTF-8 传给 C ABI（Windows 下内部转宽字符）；请确保 Lua 里传入的路径是 UTF-8。
