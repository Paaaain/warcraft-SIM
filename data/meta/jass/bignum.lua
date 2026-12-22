---@meta jass.bignum

---@class jbignum_t
---@operator len: integer
local BigNum = {}

--- 计算模幂，返回新的大整数；原值不变。指数、模数必须是 jbignum_t，模数不能为 0。
---@param exponent jbignum_t 指数
---@param modulus jbignum_t  模数
---@return jbignum_t
function BigNum:powmod(exponent, modulus) end

--- 返回二进制表示的字节数（`#value`）。
---@return integer
function BigNum:__len() end

--- 返回规范化后最少字节数的小端序二进制字节串（`tostring(value)`），零值为空串。
---@return string
function BigNum:__tostring() end

--- 由 Lua 垃圾回收器调用，不应手动调用。
---@private
function BigNum:__gc() end

---@class jass.bignum
local bignum = {}

--- 将小端序二进制字节串转换为大端序的大写十六进制字符串。
---@param  binary string
---@return string hex
function bignum.hex(binary) end

--- 从小端序二进制字节串创建大整数。
---@param binary string
---@return jbignum_t
function bignum.new(binary) end

--- 对整个输入计算 SHA-1，返回 20 字节的原始摘要，而非十六进制字符串。
---@param data string
---@return string digest
function bignum.sha1(data) end

--- 将大端序十六进制字符串转换为小端序二进制字节串。
---@param  hex    string 偶数个十六进制字符（大小写均可，不含 `0x` 前缀）
---@return string binary
function bignum.bin(hex) end

return bignum
