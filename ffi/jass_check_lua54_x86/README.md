# jass_check_lua54_x86

- `jass_check.dll`：纯 C ABI、32 位 x86，Lua 5.4 x86 FFI 包（`jass_check_lua_compat()` = `lua54 x86`）
- `jass_check.lua`：FFI 包装器（含内置 JSON 解码）

解析/类型检查 JASS，使用内嵌的 1.27b `common.j` 与可选扩展声明（prelude），
**不执行脚本、不需要 native 实现或 Lua hook**。

```lua
local jc = require 'jass_check'
local r, err = jc.check(script_text, extension_prelude)  -- 也支持 jc:check(...)
if not r then error(err) end
if r.ok then
    print('ok', r.files, r.functions, r.globals)
else
    for _, d in ipairs(r.diagnostics) do
        print(d.file, d.line, d.column, d.message)
    end
end

local r2 = jc.check_file('path/to/war3map.j', extension_prelude)
local json = jc.check_json(script_text, extension_prelude) -- 原始 JSON
```

检查失败（诊断非空）仍返回 `r.ok == false` 的结果表；只有文件读取/FFI 错误才返回
`nil, err`。扩展预声明示例：`jass.code` / `jass.japi` / `jass.ai` 片段。
把本目录整个复制到你的项目；`jass_check.lua` 会加载同目录的 `jass_check.dll`。
详见 [`../README.md`](../README.md)。
