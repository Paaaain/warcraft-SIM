# xlsx_reader_lua53_x86

- `xlsx_reader.dll`：纯 C ABI、32 位 x86，Lua 5.3 x86 FFI 包（`xlsx_lua_compat()` = `lua53 x86`）
- `xlsx.lua`：FFI 加载器 + JSON 解码，`local xlsx = dofile('xlsx.lua')` 或 `require 'xlsx'`

```lua
local xlsx = require 'xlsx'
local wb, err = xlsx.read('book.xlsx')
print(xlsx.version(), xlsx.lua_compat(), wb.tables[1].name)
```

把本目录整个复制到你的项目；`xlsx.lua` 会加载同目录的 `xlsx_reader.dll`。
详见 [`../README.md`](../README.md)。
