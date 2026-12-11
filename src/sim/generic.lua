-- sim/src/sim/generic.lua — 类型驱动的通用实现
--
-- 保证「任何声明过的函数都可以调用」，行为规则：
--   1. `Convert*(n)`            -> 原样返回 n（JASS 的枚举 handle 本质就是整数）
--   2. `Destroy*(h)` / `Release*(h)` -> 释放句柄
--   3. `SetXxx(obj, v)`         -> 记入属性表，`GetXxx(obj)` 原样取回
--   4. 其它                     -> 按声明返回类型给默认值（对象类型分配真实句柄）
--   5. jass.code 的 `*BJ` 在同名 native 存在且参数个数一致时自动委托
local G = {}
G.__index = G

function G.new(ctx)
    local self = setmetatable({}, G)
    self.ctx = ctx
    self.cache = {}
    return self
end

local function isObjectType(ctx, t)
    return ctx.handle:isObject(t)
end

function G:defaultValue(typeName, ctor, opts)
    local ctx = self.ctx
    if typeName == nil then return nil end
    if typeName:sub(-2) == '[]' then return {} end
    local t = typeName:gsub('|nil$', '')
    local first = t:match '^([^|]+)' or t
    if first == 'number' or first == 'integer' then return 0 end
    if first == 'real' or first == 'float' then return 0.0 end
    if first == 'boolean' then return false end
    if first == 'string' then return '' end
    if first == 'any' or first == 'unknown' or first == 'nil' then return nil end
    if first == 'code' or first:match '^fun' or first == 'function' then return nil end
    if isObjectType(ctx, first) then
        if opts and opts.no_alloc then return nil end
        local H = ctx.handle
        if ctx:isValueHandleType(first) then
            return H:newValue(first, ctor)
        end
        return H:new(first, ctor)
    end
    -- 枚举句柄（race/pathingtype/eventid ...）在运行时就是整数
    return 0
end

-- jass.code -> jass.common 的自动委托
function G:delegateBJ(name, sig)
    local ctx = self.ctx
    if #sig.params == 0 then return nil end
    local base = name
    if base:sub(-2) == 'BJ' then
        base = base:sub(1, -3)
    else
        return nil
    end
    local commonSig = ctx.sigOf['jass.common'][base]
    if not commonSig then return nil end
    local nBJ, nCommon = #sig.params, #commonSig.params
    if nBJ ~= nCommon then
        -- 允许 native 有更多可选参数（例如 *Loc 变体）
        if not (nCommon > nBJ and nCommon - nBJ <= 1) then return nil end
    end
    return function(...)
        return ctx.api['jass.common'][base](...)
    end
end

function G:make(module, name, sig)
    local ctx = self.ctx
    local self_ = self

    -- Destroy*/Release* 直接释放句柄
    if name:match '^Destroy' or name:match '^Release' then
        local first = sig.params[1]
        local firstType = first and first[2] or nil
        if firstType and (isObjectType(ctx, firstType) or firstType == 'handle' or firstType == 'integer') then
            return function(h)
                ctx.stub.record(module, name)
                if ctx.handle:rec(h) then return ctx.handle:destroy(h, { reason = module .. '.' .. name }) end
                return nil
            end
        end
    end

    -- Convert* 恒等
    if name:match '^Convert' and #sig.params == 1 then
        return function(v) return v end
    end

    -- 属性记忆：Set*/Get* 用同一个键（去掉 Dz 命名空间与框架前缀，
    -- 让 DzFrameSetText 与 DzFrameGetText 之类能对齐）
    local PROP_PREFIXES = { 'Frame', 'Unit', 'Item', 'Widget', 'Simple' }
    local function propAccess(name)
        local n = name:gsub('^Dz', '')
        if n:match '^Frame[SG]et' then n = n:sub(6) end
        local verb, rest = n:match '^(Set)(.+)$'
        if not verb then verb, rest = n:match '^(Get)(.+)$' end
        if not verb then return nil end
        local changed = true
        while changed do
            changed = false
            for _, prefix in ipairs(PROP_PREFIXES) do
                if rest:sub(1, #prefix) == prefix then
                    rest = rest:sub(#prefix + 1)
                    changed = true
                end
            end
        end
        if rest == '' then return nil end
        return verb:lower(), rest
    end

    local propMode, propKey = propAccess(name)

    -- BJ 自动委托
    local delegate = nil
    if module == 'jass.code' then
        delegate = self:delegateBJ(name, sig)
    elseif module == 'jass.ai' then
        delegate = nil
    end

    return function(...)
        ctx.stub.record(module, name)
        if delegate then return delegate(...) end

        local p1 = ...
        local rec = ctx.handle:rec(p1)

        if propMode == 'set' and propKey and rec and #sig.params >= 2 then
            local args = table.pack(select(2, ...))
            ctx:setProp(rec.id, propKey, args)
            local rt = sig.returns[1]
            if rt then return self_:defaultValue(rt, module .. '.' .. name) end
            return nil
        end

        if propMode == 'get' and propKey then
            if rec then
                local v = ctx:getProp(rec.id, propKey)
                if v ~= nil then return table.unpack(v, 1, v.n or #v) end
            end
            if #sig.returns == 0 then return nil end
            -- Getter 返回对象时不做无谓分配（避免制造假泄漏）
            local rt = sig.returns[1]
            if rt and isObjectType(ctx, rt:gsub('|nil$', '')) then return nil end
            return self_:defaultValue(rt, module .. '.' .. name, { no_alloc = true })
        end

        -- 创建型接口：按名字推断值句柄类型
        if name:match '^Create' and #sig.returns > 0 then
            local rt = sig.returns[1]
            if rt == 'integer' then
                local t = ctx:valueTypeForCtor(name)
                if t then
                    return ctx.handle:newValue(t, module .. '.' .. name)
                end
                return 0
            end
        end

        if #sig.returns == 0 then return nil end
        local values = {}
        for i, rt in ipairs(sig.returns) do
            values[i] = self_:defaultValue(rt, module .. '.' .. name)
        end
        return table.unpack(values, 1, #sig.returns)
    end
end

return G
