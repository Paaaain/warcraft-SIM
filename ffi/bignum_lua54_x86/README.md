# bignum_lua54_x86

- `bignum.dll`：纯 C ABI、32 位 x86，Lua 5.4 x86 FFI 包（`bignum_lua_compat()` = `lua54 x86`）
- `bignum.lua`：FFI 包装器，兼容 `jass.bignum` 的公开 API

```lua
local bn = require 'bignum'
local a = bn.new(bn.bin('00000005'))
local e = bn.new(bn.bin('00000075'))
local m = bn.new(bn.bin('00000013'))
print(bn.hex(tostring(a:powmod(e, m))))  --> 01
print(bn.hex(bn.sha1('abc')))
```

提供 `hex / bin / new / sha1`，以及 `big:powmod(exp, mod)`、`tostring`、`#`。
二进制字节串一律小端；`hex`/`bin` 使用大端数值表示；`bin` 要求偶数长度，非法字符按 0（YDWE 语义）。

把本目录整个复制到你的项目；`bignum.lua` 会加载同目录的 `bignum.dll`。
详见 [`../README.md`](../README.md)。
