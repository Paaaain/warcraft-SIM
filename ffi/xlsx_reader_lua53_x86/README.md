# xlsx_reader_lua53_x86

- `xlsx_reader.dll`：纯 C ABI、32 位 x86，Lua 5.3 x86 FFI 包（`xlsx_lua_compat()` = `lua53 x86`）
- `xlsx.lua`：FFI 加载器 + JSON 解码，`local xlsx = dofile('xlsx.lua')` 或 `require 'xlsx'`

```lua
local xlsx = require 'xlsx'
local wb, err = xlsx.read('book.xlsx')
local f = assert(io.open('book.xlsx', 'rb'))
local data = f:read('a')
f:close()
local wb_mem, err2 = xlsx.read_bytes(data)     -- 二进制数据读取，不需要路径
print(xlsx.version(), xlsx.lua_compat(), wb.tables[1].name)
```

把本目录整个复制到你的项目；`xlsx.lua` 会加载同目录的 `xlsx_reader.dll`。
详见 [`../README.md`](../README.md)。
