-- sim/src/sim/lpeg_sim.lua — lpeglabel 的纯 Lua 子集实现
--
-- 支持：P/S/R/C/Ct/Cc/Cp/Cg/Cb/B、模式运算符（* + -n # - /），match/version。
-- 不支持：语法（grammar）、Carg/Cmt/Cs/Cf 等高级捕获 —— 调用时给出明确错误。
local L = {}

local PMT = {}
local function isPattern(v)
    return type(v) == 'table' and getmetatable(v) == PMT
end

local function pattern(node)
    return setmetatable({ node = node }, PMT)
end

local function unsupported(name)
    error(('lpeglabel(sim): 暂不支持 %s'):format(name), 0)
end

-- ---------------------------------------------------------------------------
-- 匹配引擎
-- ---------------------------------------------------------------------------
local run

local function runRep(node, s, pos, caps)
    local count = 0
    local minN = node.min or 0
    local maxN = node.max
    local last = pos
    while maxN == nil or count < maxN do
        local nextPos = run(node.p, s, last, caps)
        if not nextPos or nextPos == last then break end
        last = nextPos
        count = count + 1
    end
    if count < minN then return nil end
    return last
end

run = function(node, s, pos, caps)
    local t = node.t
    if t == 'lit' then
        if node.s == '' then return pos end
        if s:sub(pos, pos + #node.s - 1) == node.s then return pos + #node.s end
        return nil
    elseif t == 'set' then
        local ch = s:sub(pos, pos)
        if ch ~= '' and node.set[ch] then return pos + 1 end
        return nil
    elseif t == 'nchars' then
        if pos + node.n - 1 <= #s then return pos + node.n end
        return nil
    elseif t == 'any' then
        if pos <= #s then return pos + 1 end
        return nil
    elseif t == 'true' then
        return pos
    elseif t == 'seq' then
        local p = run(node.a, s, pos, caps)
        if not p then return nil end
        return run(node.b, s, p, caps)
    elseif t == 'choice' then
        local snapshot = #caps
        local p = run(node.a, s, pos, caps)
        if p then return p end
        for i = #caps, snapshot + 1, -1 do caps[i] = nil end
        return run(node.b, s, pos, caps)
    elseif t == 'rep' then
        return runRep(node, s, pos, caps)
    elseif t == 'and' then
        if run(node.p, s, pos, {}) then return pos end
        return nil
    elseif t == 'not' then
        if run(node.p, s, pos, {}) then return nil end
        return pos
    elseif t == 'sub' then
        local p = run(node.a, s, pos, caps)
        if not p then return nil end
        local q = run(node.b, s, pos, {})
        if q == p then return nil end
        return p
    elseif t == 'cap' then
        local p = run(node.p, s, pos, caps)
        if not p then return nil end
        caps[#caps + 1] = s:sub(pos, p - 1)
        return p
    elseif t == 'ct' then
        local sub = {}
        local p = run(node.p, s, pos, sub)
        if not p then return nil end
        caps[#caps + 1] = sub
        return p
    elseif t == 'cc' then
        for _, v in ipairs(node.vals) do caps[#caps + 1] = v end
        return pos
    elseif t == 'cp' then
        caps[#caps + 1] = pos
        return pos
    elseif t == 'cg' then
        local sub = {}
        local p = run(node.p, s, pos, sub)
        if not p then return nil end
        caps[node.name] = sub[1]
        return p
    elseif t == 'cb' then
        caps[#caps + 1] = caps[node.name]
        return pos
    elseif t == 'b' then
        local p = run(node.p, s, pos, caps)
        if not p then return nil end
        caps[#caps + 1] = s:sub(pos, p - 1)
        return p
    elseif t == 'div' then
        local sub = {}
        local p = run(node.p, s, pos, sub)
        if not p then return nil end
        local x = node.x
        if type(x) == 'function' then
            local r = x(table.unpack(sub, 1, #sub))
            caps[#caps + 1] = r
        elseif type(x) == 'table' then
            caps[#caps + 1] = x[sub[1]]
        elseif type(x) == 'string' then
            caps[#caps + 1] = x
        else
            caps[#caps + 1] = x
        end
        return p
    elseif t == 'v' then
        local rule = node.grammar and node.grammar[node.name]
        if not rule then return nil end
        return run(rule, s, pos, caps)
    end
    error('lpeglabel(sim): 未知模式节点 ' .. tostring(t), 0)
end

-- ---------------------------------------------------------------------------
-- 构造函数
-- ---------------------------------------------------------------------------
local function coerce(v)
    if isPattern(v) then return v end
    local tv = type(v)
    if tv == 'string' then return pattern { t = 'lit', s = v } end
    if tv == 'number' then
        if v == 0 then return pattern { t = 'true' } end
        return pattern { t = 'nchars', n = v }
    end
    if tv == 'boolean' then
        if v then return pattern { t = 'true' } end
        return pattern { t = 'not', p = pattern { t = 'true' } }
    end
    if tv == 'table' then
        local set = {}
        for _, item in ipairs(v) do set[tostring(item)] = true end
        return pattern { t = 'set', set = set }
    end
    unsupported('模式类型 ' .. tv)
end

local function nodeOf(v)
    return coerce(v).node
end

local function toSet(chars)
    local set = {}
    for i = 1, #chars do set[chars:sub(i, i)] = true end
    return set
end

function L.P(v) return coerce(v) end

function L.S(chars)
    return pattern { t = 'set', set = toSet(tostring(chars)) }
end

function L.R(a, b)
    a, b = tostring(a), tostring(b)
    local set = {}
    for code = a:byte(1), b:byte(1) do set[string.char(code)] = true end
    return pattern { t = 'set', set = set }
end

function L.C(p) return pattern { t = 'cap', p = nodeOf(p) } end

function L.Ct(p) return pattern { t = 'ct', p = nodeOf(p) } end

function L.Cp() return pattern { t = 'cp' } end

function L.Cc(...) return pattern { t = 'cc', vals = { ... } } end

function L.Cg(p, name) return pattern { t = 'cg', p = nodeOf(p), name = name } end

function L.Cb(name) return pattern { t = 'cb', name = name } end

function L.B(p) return pattern { t = 'b', p = nodeOf(p) } end

function L.V(name) return pattern { t = 'v', name = name } end

function L.Cs(p) unsupported 'Cs' end

function L.Cf(p) unsupported 'Cf' end

function L.Cmt(p, f) unsupported 'Cmt' end

function L.Carg(n) unsupported 'Carg' end

function L.Pattern() return PMT end

PMT.__index = {}
PMT.__mul = function(a, b) return pattern { t = 'seq', a = nodeOf(a), b = nodeOf(b) } end
PMT.__add = function(a, b) return pattern { t = 'choice', a = nodeOf(a), b = nodeOf(b) } end
PMT.__pow = function(a, n)
    local count = math.tointeger(n)
    if not count then unsupported '非整数重复次数' end
    -- LPeg 语义: p^n = 至少 n 次; p^0 = 零或多次; p^-n = 至多 n 次
    if count > 0 then
        return pattern { t = 'rep', p = nodeOf(a), min = count }
    elseif count == 0 then
        return pattern { t = 'rep', p = nodeOf(a), min = 0 }
    end
    return pattern { t = 'rep', p = nodeOf(a), min = 0, max = -count }
end
PMT.__len = function(a) return pattern { t = 'and', p = nodeOf(a) } end
PMT.__unm = function(a) return pattern { t = 'not', p = nodeOf(a) } end
PMT.__sub = function(a, b) return pattern { t = 'sub', a = nodeOf(a), b = nodeOf(b) } end
PMT.__div = function(a, x) return pattern { t = 'div', p = nodeOf(a), x = x } end
PMT.__concat = function(a, b) return pattern { t = 'seq', a = nodeOf(a), b = nodeOf(b) } end
PMT.__tostring = function() return 'lpeglabel.pattern(sim)' end

function L.match(p, s, init)
    local pat = coerce(p)
    local pos = math.tointeger(init) or 1
    local caps = {}
    local endPos = run(pat.node, tostring(s), pos, caps)
    if not endPos then return nil end
    if #caps == 0 then return endPos end
    return table.unpack(caps, 1, #caps)
end

function L.T(label)
    -- 标签捕获（lpeglabel 的 throw 语义），这里退化为常量捕获
    return pattern { t = 'cc', vals = { label } }
end

function L.type(v)
    if isPattern(v) then return 'pattern' end
    return type(v)
end

function L.version()
    return 'lpeglabel-sim 1.0 (subset)'
end

function L.locale(t) return t end

function L.setmaxstack(n) return n or 0 end

return L
