-- sim/src/sim/bignum.lua — 纯 Lua 大整数（小端字节串）+ SHA-1
local B    = {}

local BASE = 65536

local function trim(a)
    while #a > 0 and a[#a] == 0 do a[#a] = nil end
    return a
end

local function fromBytes(s)
    local a = {}
    for i = 1, #s, 2 do
        local lo = s:byte(i) or 0
        local hi = s:byte(i + 1) or 0
        a[#a + 1] = lo + hi * 256
    end
    return trim(a)
end

local function toBytes(a)
    local out = {}
    for i = 1, #a do
        local lo = a[i] % 256
        local hi = math.floor(a[i] / 256)
        if i == #a and hi == 0 then
            out[#out + 1] = string.char(lo)
        else
            out[#out + 1] = string.char(lo, hi)
        end
    end
    return table.concat(out)
end

local function cmp(a, b)
    if #a ~= #b then return #a < #b and -1 or 1 end
    for i = #a, 1, -1 do
        if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end
    end
    return 0
end

local function add(a, b)
    local out = {}
    local carry = 0
    for i = 1, math.max(#a, #b) do
        local v = (a[i] or 0) + (b[i] or 0) + carry
        out[i] = v % BASE
        carry = v >= BASE and 1 or 0
    end
    if carry > 0 then out[#out + 1] = carry end
    return trim(out)
end

local function sub(a, b)
    local out = {}
    local borrow = 0
    for i = 1, #a do
        local v = a[i] - (b[i] or 0) - borrow
        if v < 0 then
            v = v + BASE
            borrow = 1
        else
            borrow = 0
        end
        out[i] = v
    end
    return trim(out)
end

local function mul(a, b)
    if #a == 0 or #b == 0 then return {} end
    local out = {}
    for i = 1, #a + #b do out[i] = 0 end
    for i = 1, #a do
        local carry = 0
        local ai = a[i]
        for j = 1, #b do
            local v = out[i + j - 1] + ai * b[j] + carry
            out[i + j - 1] = v % BASE
            carry = math.floor(v / BASE)
        end
        local k = i + #b
        while carry > 0 do
            local v = out[k] + carry
            out[k] = v % BASE
            carry = math.floor(v / BASE)
            k = k + 1
        end
    end
    return trim(out)
end

local function bitlen(a)
    if #a == 0 then return 0 end
    local top = a[#a]
    local n = 0
    while top > 0 do
        top = top // 2
        n = n + 1
    end
    return (#a - 1) * 16 + n
end

local function getbit(a, i)
    local limb = a[i // 16 + 1]
    if not limb then return 0 end
    return (limb >> (i % 16)) & 1
end

local function setbit(a, i)
    local idx = i // 16 + 1
    while #a < idx do a[#a + 1] = 0 end
    a[idx] = a[idx]| (1 << (i % 16))
end

local function shl1(a)
    local out = {}
    local carry = 0
    for i = 1, #a do
        local v = a[i] * 2 + carry
        out[i] = v % BASE
        carry = v >= BASE and 1 or 0
    end
    if carry > 0 then out[#out + 1] = carry end
    return out
end

local function divmod(a, b)
    if #b == 0 then error('除以零', 2) end
    local q, r = {}, {}
    for i = bitlen(a) - 1, 0, -1 do
        r = shl1(r)
        if getbit(a, i) == 1 then
            if #r == 0 then r[1] = 1 else r[1] = r[1] + 1 end
        end
        if cmp(r, b) >= 0 then
            r = sub(r, b)
            setbit(q, i)
        end
    end
    return trim(q), trim(r)
end

-- ---------------------------------------------------------------------------
-- BigNum 对象
-- ---------------------------------------------------------------------------
local Big = {}
Big.__index = Big

Big.__len = function(self)
    return #toBytes(self.limbs)
end

Big.__tostring = function(self)
    return toBytes(self.limbs)
end

Big.__gc = function() end

function Big:powmod(exponent, modulus)
    local m = modulus.limbs or modulus
    if #m == 0 then error('模数为零', 2) end
    local base = self.limbs
    local result = { 1 }
    for i = bitlen(exponent.limbs) - 1, 0, -1 do
        local _, r = divmod(mul(result, result), m)
        result = r
        if getbit(exponent.limbs, i) == 1 then
            local _, r2 = divmod(mul(result, base), m)
            result = r2
        end
    end
    return setmetatable({ limbs = result }, Big)
end

local function wrap(limbs)
    return setmetatable({ limbs = limbs }, Big)
end

function B.new(binary)
    return wrap(fromBytes(tostring(binary or '')))
end

function B.hex(binary)
    local bytes = { tostring(binary or ''):byte(1, -1) }
    local out = {}
    for i = #bytes, 1, -1 do
        out[#out + 1] = string.format('%02X', bytes[i])
    end
    local s = table.concat(out)
    s = s:gsub('^0+', '')
    if s == '' then s = '0' end
    return s
end

function B.bin(hex)
    hex = tostring(hex or ''):gsub('^0[xX]', ''):gsub('%s', '')
    if #hex % 2 == 1 then hex = '0' .. hex end
    local bytes = {}
    for i = 1, #hex, 2 do
        bytes[#bytes + 1] = tonumber(hex:sub(i, i + 1), 16) or 0
    end
    local out = {}
    for i = #bytes, 1, -1 do
        out[#out + 1] = string.char(bytes[i])
    end
    return table.concat(out)
end

-- ---------------------------------------------------------------------------
-- SHA-1
-- ---------------------------------------------------------------------------
local function rotl(x, n)
    return ((x << n) | (x >> (32 - n))) & 0xFFFFFFFF
end

function B.sha1(msg)
    msg = tostring(msg or '')
    local h0, h1, h2, h3, h4 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
    local bitlen64 = #msg * 8
    msg = msg .. '\128'
    while #msg % 64 ~= 56 do msg = msg .. '\0' end
    msg = msg .. string.pack('>I8', bitlen64)

    local w = {}
    for chunk = 1, #msg, 64 do
        for i = 0, 15 do
            w[i] = string.unpack('>I4', msg, chunk + i * 4)
        end
        for i = 16, 79 do
            w[i] = rotl(w[i - 3] ~ w[i - 8] ~ w[i - 14] ~ w[i - 16], 1)
        end
        local a, b, c, d, e = h0, h1, h2, h3, h4
        for i = 0, 79 do
            local f, k
            if i < 20 then
                f = (b & c) | ((~b) & d)
                k = 0x5A827999
            elseif i < 40 then
                f = b ~ c ~ d
                k = 0x6ED9EBA1
            elseif i < 60 then
                f = (b & c) | (b & d) | (c & d)
                k = 0x8F1BBCDC
            else
                f = b ~ c ~ d
                k = 0xCA62C1D6
            end
            local temp = (rotl(a, 5) + f + e + k + w[i]) & 0xFFFFFFFF
            e = d
            d = c
            c = rotl(b, 30)
            b = a
            a = temp
        end
        h0 = (h0 + a) & 0xFFFFFFFF
        h1 = (h1 + b) & 0xFFFFFFFF
        h2 = (h2 + c) & 0xFFFFFFFF
        h3 = (h3 + d) & 0xFFFFFFFF
        h4 = (h4 + e) & 0xFFFFFFFF
    end

    return string.pack('>I4', h0) .. string.pack('>I4', h1)
        .. string.pack('>I4', h2) .. string.pack('>I4', h3) .. string.pack('>I4', h4)
end

B.BigNum = Big

return B
