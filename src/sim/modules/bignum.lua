-- sim/modules/bignum.lua — 纯 Lua 无符号大整数（小端二进制）、模幂与 SHA-1
local M = {}

local BASE = 1 << 24
local MASK = BASE - 1

local function trim(digits)
    local n = #digits
    while n > 0 and digits[n] == 0 do
        digits[n] = nil
        n = n - 1
    end
    return digits
end

local function copy(digits)
    local out = {}
    for i = 1, #digits do out[i] = digits[i] end
    return out
end

local function from_bytes(data)
    local digits = {}
    for i = 1, #data, 3 do
        local b1 = data:byte(i) or 0
        local b2 = data:byte(i + 1) or 0
        local b3 = data:byte(i + 2) or 0
        digits[#digits + 1] = b1 | (b2 << 8) | (b3 << 16)
    end
    return trim(digits)
end

local function to_bytes(digits)
    local out = {}
    local n = #digits
    for i = 1, n do
        local value = digits[i]
        if i < n then
            out[#out + 1] = string.char(value & 0xFF, (value >> 8) & 0xFF, (value >> 16) & 0xFF)
        else
            while value > 0 do
                out[#out + 1] = string.char(value & 0xFF)
                value = value >> 8
            end
        end
    end
    return table.concat(out)
end

local function bit_length(digits)
    local n = #digits
    if n == 0 then return 0 end
    local top = digits[n]
    local bits = 0
    while top > 0 do
        bits = bits + 1
        top = top >> 1
    end
    return (n - 1) * 24 + bits
end

local function get_bit(digits, bit)
    local digit = digits[(bit // 24) + 1] or 0
    return (digit >> (bit % 24)) & 1
end

local function compare(a, b)
    local na, nb = #a, #b
    if na ~= nb then return na < nb and -1 or 1 end
    for i = na, 1, -1 do
        if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end
    end
    return 0
end

local function add(a, b)
    local out, carry = {}, 0
    local n = #a > #b and #a or #b
    for i = 1, n do
        local value = (a[i] or 0) + (b[i] or 0) + carry
        if value >= BASE then value = value - BASE; carry = 1 else carry = 0 end
        out[i] = value
    end
    if carry ~= 0 then out[n + 1] = carry end
    return trim(out)
end

local function sub(a, b)
    local out, borrow = {}, 0
    for i = 1, #a do
        local value = a[i] - (b[i] or 0) - borrow
        if value < 0 then value = value + BASE; borrow = 1 else borrow = 0 end
        out[i] = value
    end
    assert(borrow == 0, 'bignum internal subtraction underflow')
    return trim(out)
end

local function mul_small(a, factor)
    if factor == 0 or #a == 0 then return {} end
    local out, carry = {}, 0
    for i = 1, #a do
        local value = a[i] * factor + carry
        out[i] = value & MASK
        carry = value >> 24
    end
    if carry ~= 0 then out[#out + 1] = carry end
    return trim(out)
end

local function div_small(a, divisor)
    local q = {}
    local rem = 0
    for i = #a, 1, -1 do
        local value = rem * BASE + a[i]
        q[i] = value // divisor
        rem = value % divisor
    end
    return trim(q), rem
end

local function mul(a, b)
    if #a == 0 or #b == 0 then return {} end
    local out = {}
    for i = 1, #a do
        local av = a[i]
        if av ~= 0 then
            local carry = 0
            for j = 1, #b do
                local index = i + j - 1
                local value = (out[index] or 0) + av * b[j] + carry
                out[index] = value & MASK
                carry = value >> 24
            end
            local index = i + #b
            while carry > 0 do
                local value = (out[index] or 0) + carry
                out[index] = value & MASK
                carry = value >> 24
                index = index + 1
            end
        end
    end
    return trim(out)
end

--- 无符号大整数除法（Knuth Algorithm D）；返回商和余数的 digit 数组。
local function divmod(a, b)
    if #b == 0 then error('jass.bignum: division by zero') end
    local cmp = compare(a, b)
    if cmp < 0 then return {}, copy(a) end
    if #b == 1 then
        local q, rem = div_small(a, b[1])
        return q, rem == 0 and {} or { rem }
    end

    local n = #b
    local p = #a
    local m = p - n
    local d = BASE // (b[n] + 1)
    local vn = mul_small(b, d)
    local un = mul_small(a, d)
    while #un < p + 1 do un[#un + 1] = 0 end
    local q = {}

    for j = m, 0, -1 do
        local top = un[j + n + 1] * BASE + un[j + n]
        local qhat = top // vn[n]
        local rhat = top % vn[n]
        while qhat >= BASE or qhat * vn[n - 1] > rhat * BASE + un[j + n - 1] do
            qhat = qhat - 1
            rhat = rhat + vn[n]
            if rhat >= BASE then break end
        end

        local borrow = 0
        for i = 1, n do
            local product = qhat * vn[i] + borrow
            local low = product & MASK
            borrow = product >> 24
            local value = un[j + i] - low
            if value < 0 then value = value + BASE; borrow = borrow + 1 end
            un[j + i] = value
        end
        local value = un[j + n + 1] - borrow
        if value < 0 then
            -- 估计的商位偏大一位，加回一次除数。
            un[j + n + 1] = value + BASE
            qhat = qhat - 1
            local carry = 0
            for i = 1, n do
                local sum = un[j + i] + vn[i] + carry
                if sum >= BASE then sum = sum - BASE; carry = 1 else carry = 0 end
                un[j + i] = sum
            end
            un[j + n + 1] = (un[j + n + 1] + carry) % BASE
        else
            un[j + n + 1] = value
        end
        q[j + 1] = qhat
    end

    local remainder = {}
    for i = 1, n do remainder[i] = un[i] end
    remainder = trim(remainder)
    local normalized, leftover = div_small(remainder, d)
    assert(leftover == 0, 'bignum internal normalization error')
    return trim(q), normalized
end

local function mod_digits(a, modulus)
    local _, remainder = divmod(a, modulus)
    return remainder
end

local function powmod_digits(base, exponent, modulus)
    if #modulus == 0 then error('jass.bignum: modulus must be non-zero') end
    if #modulus == 1 and modulus[1] == 1 then return {} end
    local result = { 1 }
    local bits = bit_length(exponent)
    if bits == 0 then return result end
    local current = mod_digits(base, modulus)
    for bit = 0, bits - 1 do
        if get_bit(exponent, bit) == 1 then
            result = mod_digits(mul(result, current), modulus)
        end
        if bit + 1 < bits then
            current = mod_digits(mul(current, current), modulus)
        end
    end
    return result
end

local Big = {}
Big.__index = Big

local function validate(value, label)
    if type(value) ~= 'table' or getmetatable(value) ~= Big then
        error('jass.bignum: ' .. (label or 'value') .. ' must be a jbignum_t', 3)
    end
    return value.digits
end

function Big:powmod(exponent, modulus)
    local exp_digits = validate(exponent, 'exponent')
    local mod_digits_value = validate(modulus, 'modulus')
    return setmetatable({ digits = powmod_digits(self.digits, exp_digits, mod_digits_value) }, Big)
end

function Big.__tostring(self)
    return to_bytes(self.digits)
end

function Big.__len(self)
    local bits = bit_length(self.digits)
    return (bits + 7) // 8
end

function Big.__gc(self)
    self.digits = nil
end

local function new_big(digits)
    return setmetatable({ digits = digits }, Big)
end

local function sha1(data)
    local function u32(n) return n & 0xFFFFFFFF end
    local function rol(x, n) return ((x << n) | (x >> (32 - n))) & 0xFFFFFFFF end
    local function process(chunk, h1, h2, h3, h4, h5)
        local w = {}
        for i = 1, 16 do
            local a, b, c, d = chunk:byte((i - 1) * 4 + 1, i * 4)
            w[i] = (a << 24) | (b << 16) | (c << 8) | d
        end
        for i = 17, 80 do
            w[i] = rol(w[i - 3] ~ w[i - 8] ~ w[i - 14] ~ w[i - 16], 1)
        end
        local a, b, c, d, e = h1, h2, h3, h4, h5
        for i = 1, 80 do
            local f, k
            if i <= 20 then
                f = (b & c) | ((~b) & d); k = 0x5A827999
            elseif i <= 40 then
                f = b ~ c ~ d; k = 0x6ED9EBA1
            elseif i <= 60 then
                f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC
            else
                f = b ~ c ~ d; k = 0xCA62C1D6
            end
            local temp = u32(rol(a, 5) + f + e + k + w[i])
            e, d, c, b, a = d, c, rol(b, 30), a, temp
        end
        return a, b, c, d, e
    end
    local length = #data
    local bits = length * 8
    data = data .. '\128'
    while #data % 64 ~= 56 do data = data .. '\0' end
    local high = (bits // 0x100000000) & 0xFFFFFFFF
    local low = bits & 0xFFFFFFFF
    data = data .. string.pack('>I4I4', high, low)
    local h1, h2, h3, h4, h5 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
    for i = 1, #data, 64 do
        local a, b, c, d, e = process(data:sub(i, i + 63), h1, h2, h3, h4, h5)
        h1 = u32(h1 + a); h2 = u32(h2 + b); h3 = u32(h3 + c)
        h4 = u32(h4 + d); h5 = u32(h5 + e)
    end
    return string.pack('>I4I4I4I4I4', h1, h2, h3, h4, h5)
end

local bignum = {}

--- 二进制字节串（小端）转为大写十六进制字符串（大端数值表示）。
function bignum.hex(binary)
    local data = tostring(binary or '')
    local out = {}
    for i = #data, 1, -1 do out[#out + 1] = string.format('%02X', data:byte(i)) end
    return table.concat(out)
end

--- 大端十六进制字符串转为小端二进制字节串。
-- YDWE 语义：要求偶数长度（assert），逐字符按十六进制表取值；非法字符按 0 处理。
function bignum.bin(hex)
    local text = tostring(hex or '')
    if #text % 2 ~= 0 then
        error('jass.bignum.bin: hexadecimal string must have even length', 2)
    end
    local function nibble(ch)
        local byte = ch:byte()
        if byte >= 48 and byte <= 57 then return byte - 48 end
        if byte >= 65 and byte <= 70 then return byte - 55 end
        if byte >= 97 and byte <= 102 then return byte - 87 end
        return 0
    end
    local count = #text // 2
    local out = {}
    for i = 1, count do
        local hi = nibble(text:sub(i * 2 - 1, i * 2 - 1))
        local lo = nibble(text:sub(i * 2, i * 2))
        out[count - i + 1] = string.char((hi << 4) | lo)
    end
    return table.concat(out)
end

--- 从小端二进制字节串构造大整数；保留规范化的最小字节长度。
function bignum.new(binary)
    local data = binary == nil and '' or tostring(binary)
    return new_big(from_bytes(data))
end

function bignum.sha1(data)
    return sha1(data == nil and '' or tostring(data))
end

-- 供内部测试验证基础算法，不放进公开 jass.bignum 表。
M._ops = {
    from_bytes = from_bytes,
    to_bytes = to_bytes,
    add = add,
    sub = sub,
    mul = mul,
    divmod = divmod,
    compare = compare,
    bit_length = bit_length,
}
M.new = function() return bignum end
M._new_big = new_big
M._sha1 = sha1

return M
