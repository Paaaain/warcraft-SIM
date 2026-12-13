-- sim/compat.lua — 兼容模式（--compat 5.1）：为 LuaJIT / Lua 5.1 地图脚本补充常用设施
--
-- 魔兽 Lua 平台有 Lua 5.3 的、也有 LuaJIT(5.1) 的；本地默认按 5.3 运行。
-- 打开 --compat 后会额外提供 unpack / bit / setfenv / getfenv / loadstring 等 5.1 接口，
-- 让老的 LuaJIT 地图脚本也能在 5.3 解释器上启动（行为差异见 README 的“兼容模式”）。
local M = {}

local function u32(n) return n & 0xFFFFFFFF end
local function i32(n)
    n = n & 0xFFFFFFFF
    if n > 0x7FFFFFFF then n = n - 0x100000000 end
    return n
end

local function make_bit()
    local bit = {}
    function bit.tobit(x) return i32(math.tointeger(x) or math.floor(x)) end

    function bit.tohex(x, n)
        n = n or 8
        if n < 0 then return string.format('%08x', u32(x)):sub(1, -n) end
        return string.format('%08x', u32(x)):sub(1, math.min(n, 8))
    end

    function bit.bnot(x) return i32(~u32(x)) end

    function bit.band(a, b, ...)
        local r = u32(a) & u32(b)
        local args = { ... }
        for _, v in ipairs(args) do r = r & u32(v) end
        return i32(r)
    end

    function bit.bor(a, b, ...)
        local r = u32(a) | u32(b)
        local args = { ... }
        for _, v in ipairs(args) do r = r | u32(v) end
        return i32(r)
    end

    function bit.bxor(a, b, ...)
        local r = u32(a) ~ u32(b)
        local args = { ... }
        for _, v in ipairs(args) do r = r ~ u32(v) end
        return i32(r)
    end

    local function check(n) return math.tointeger(n) % 32 end
    function bit.lshift(x, n) return i32(u32(x) << check(n)) end

    function bit.rshift(x, n) return i32(u32(x) >> check(n)) end

    function bit.arshift(x, n)
        n = check(n)
        local v = i32(x)
        if v >= 0 then return i32(u32(v) >> n) end
        return i32((u32(v) >> n) | (0xFFFFFFFF << (32 - n)) & 0xFFFFFFFF)
    end

    function bit.rol(x, n)
        n = check(n)
        local v = u32(x)
        if n == 0 then return i32(v) end
        return i32((v << n) | (v >> (32 - n)))
    end

    function bit.ror(x, n)
        n = check(n)
        local v = u32(x)
        if n == 0 then return i32(v) end
        return i32((v >> n) | (v << (32 - n)))
    end

    function bit.bswap(x)
        local v = u32(x)
        local b1 = (v >> 24) & 0xFF
        local b2 = (v >> 16) & 0xFF
        local b3 = (v >> 8) & 0xFF
        local b4 = v & 0xFF
        return i32((b4 << 24) | (b3 << 16) | (b2 << 8) | b1)
    end

    return bit
end

local function make_module_function()
    return function(name, ...)
        local env = _G
        local mod = env[name]
        if type(mod) ~= 'table' then
            mod = {}
            env[name] = mod
        end
        if mod._NAME == nil then mod._NAME = name end
        if mod._M == nil then mod._M = mod end
        local old = env
        -- 5.1 的 module() 会修改当前函数的全局环境；在 5.3 里没有 setfenv，
        -- 这里退化为“模块表已创建，require 时能拿到”，不改变后续代码的全局环境。
        return mod
    end
end

--- 安装兼容层到 _G；返回被添加的全局名列表
function M.install(ctx, set_global)
    local added = {}
    local function add(name, value)
        if rawget(_G, name) == nil then
            set_global(name, value)
            added[#added + 1] = name
        end
    end

    add('unpack', table.unpack)
    add('loadstring', load)
    add('bit', make_bit())
    add('module', make_module_function())
    add('table', table)
    -- 5.1 常用别名
    if type(rawget(_G, 'math')) == 'table' then
        local mathlib = rawget(_G, 'math')
        if mathlib.pow == nil then mathlib.pow = function(a, b) return a ^ b end end
        if mathlib.atan2 == nil then mathlib.atan2 = function(y, x) return math.atan(y, x) end end
        if mathlib.modf == nil then mathlib.modf = function(x) return math.modf(x) end end
        if mathlib.ldexp == nil then mathlib.ldexp = function(x, e) return x * 2.0 ^ e end end
        if mathlib.frexp == nil then
            mathlib.frexp = function(x)
                if x == 0 then return 0, 0 end
                local e = math.floor(math.log(math.abs(x), 2)) + 1
                return x / 2.0 ^ e, e
            end
        end
    end
    if type(rawget(_G, 'table')) == 'table' then
        local tb = rawget(_G, 'table')
        if tb.getn == nil then tb.getn = function(t) return #t end end
        if tb.setn == nil then tb.setn = function() end end
        if tb.unpack == nil then tb.unpack = table.unpack end
        if tb.pack == nil then tb.pack = table.pack end
    end
    if type(rawget(_G, 'string')) == 'table' then
        local str = rawget(_G, 'string')
        if str.gfind == nil then str.gfind = string.gmatch end
    end

    -- setfenv/getfenv：5.3 没有真函数环境。提供无害降级：
    -- setfenv(f, env) 对函数无效果并返回原函数；getfenv(f) 返回 _G。
    add('setfenv', function(f, env) return f end)
    add('getfenv', function(f) return _G end)

    -- 脚本参数
    if rawget(_G, 'arg') == nil then
        local args = { [0] = ctx.cfg.script or '' }
        for i, v in ipairs(ctx.cfg.script_args or {}) do args[i] = v end
        set_global('arg', args)
    end
    return added
end

return M
