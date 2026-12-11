-- sim/src/sim/handle.lua — 句柄注册表 / 引用计数 / 泄漏跟踪
--
-- 设计要点：
--   * 对象句柄是带隐藏字段 `__rec` 的 table，拥有 __gc 终结器，
--     因此「Lua 已回收但从未销毁」可以被捕获（真实的句柄泄漏形态）。
--   * 值句柄（frame / texture 等，声明为 integer）直接以整数 id 表示，
--     由注册表跟踪，靠 Destroy* 释放（真实运行时同样是整数）。
--   * 每个句柄都记录创建位置，泄漏报告可直接指出创建位置。
local U = require 'sim.util'

local H = {}
H.__index = H

-- 需要脚本显式销毁的对象类型（增量即为泄漏）
local TRANSIENT = {
    group              = true,
    force              = true,
    location           = true,
    rect               = true,
    region             = true,
    boolexpr           = true,
    conditionfunc      = true,
    filterfunc         = true,
    trigger            = true,
    triggercondition   = true,
    triggeraction      = true,
    timer              = true,
    timerdialog        = true,
    dialog             = true,
    button             = true,
    quest              = true,
    questitem          = true,
    defeatcondition    = true,
    leaderboard        = true,
    multiboard         = true,
    multiboarditem     = true,
    texttag            = true,
    effect             = true,
    lightning          = true,
    image              = true,
    ubersplat          = true,
    sound              = true,
    fogmodifier        = true,
    weathereffect      = true,
    terraindeformation = true,
    trackable          = true,
    unitpool           = true,
    itempool           = true,
    -- japi / UI
    frame              = true,
    texture            = true,
    fontstring         = true,
    sprite             = true,
    region2d           = true,
    commandbutton      = true,
    video              = true,
    model              = true,
}

-- 世界对象：结束仍存活是正常的，仅作为提示
-- （hashtable / gamecache 通常全局只建一次，且引擎不等价于“销毁”，按世界对象处理）
local PERSISTENT = {
    unit = true,
    item = true,
    destructable = true,
    player = true,
    ability = true,
    buff = true,
    event = true,
    hashtable = true,
    gamecache = true,
}

H.TRANSIENT = TRANSIENT
H.PERSISTENT = PERSISTENT

function H.create(cfg)
    local self = setmetatable({}, H)
    self.cfg = cfg or {}
    self.nextId = 0x100000
    self.records = {}                               -- id -> rec
    self.order = {}                                 -- 创建顺序（id 列表，便于报告）
    self.alive = {}                                 -- id -> true
    self.byType = {}                                -- type -> 存活计数
    self.maxId = 0x100000
    self.objOf = setmetatable({}, { __mode = 'v' }) -- id -> 对象句柄（弱引用，允许 GC）
    self.issues = {
        use_after_destroy = { count = 0, samples = {} },
        double_destroy = { count = 0, samples = {} },
        ref_underflow = { count = 0, samples = {} },
    }
    self.gcLeaks = {} -- 被 GC 但未销毁
    self.traceEnabled = true
    self.nowFn = function() return 0 end
    return self
end

function H:setClock(fn) self.nowFn = fn end

function H:isObject(type)
    return TRANSIENT[type] == true or PERSISTENT[type] == true
end

function H:isTransient(type)
    return TRANSIENT[type] == true
end

function H:isPersistent(type)
    return PERSISTENT[type] == true
end

local OBJ_MT = {}
OBJ_MT.__index = function(t, k)
    if k == '__rec' then return rawget(t, '__rec') end
    return nil
end
OBJ_MT.__tostring = function(t)
    local rec = rawget(t, '__rec')
    if not rec then return 'handle<collected>' end
    return ('%s:0x%06X'):format(rec.type, rec.id)
end
OBJ_MT.__eq = function(a, b)
    local ra, rb = rawget(a, '__rec'), rawget(b, '__rec')
    if not ra or not rb then return false end
    return ra.id == rb.id
end
local function handleNumber(v)
    if type(v) == 'number' then return v end
    local rec = type(v) == 'table' and rawget(v, '__rec')
    return rec and rec.id or 0
end
OBJ_MT.__lt = function(a, b) return handleNumber(a) < handleNumber(b) end
OBJ_MT.__le = function(a, b) return handleNumber(a) <= handleNumber(b) end
OBJ_MT.__gc = function(t)
    local rec = rawget(t, '__rec')
    if rec and rec.alive and not rec.leakIgnore then
        rec.gcAt = true
    end
end

function H:new(type, ctor, opts)
    opts = opts or {}
    local id = self.nextId
    self.nextId = self.nextId + 1
    self.maxId = math.max(self.maxId, id)

    local rec = {
        id = id,
        type = type,
        ctor = ctor,
        kind = 'object',
        refs = opts.refs or 0,
        alive = true,
        created = self.nowFn(),
        trace = (self.traceEnabled and opts.trace ~= false) and U.trace(2) or nil,
        tag = opts.tag,
    }
    self.records[id] = rec
    self.order[#self.order + 1] = id
    self.alive[id] = true
    self.byType[type] = (self.byType[type] or 0) + 1

    local obj = setmetatable({}, OBJ_MT)
    rawset(obj, '__rec', rec)
    rec.obj = nil
    self.objOf[id] = obj
    if self.onCreate then self.onCreate(rec, obj) end
    return obj
end

function H:newValue(type, ctor, opts)
    opts = opts or {}
    local id = self.nextId
    self.nextId = self.nextId + 1
    self.maxId = math.max(self.maxId, id)

    local rec = {
        id = id,
        type = type,
        ctor = ctor,
        kind = 'value',
        refs = 0,
        alive = true,
        created = self.nowFn(),
        trace = (self.traceEnabled and opts.trace ~= false) and U.trace(2) or nil,
        tag = opts.tag,
    }
    self.records[id] = rec
    self.order[#self.order + 1] = id
    self.alive[id] = true
    self.byType[type] = (self.byType[type] or 0) + 1
    if self.onCreate then self.onCreate(rec, id) end
    return id
end

-- 句柄/整数 -> 记录
function H:rec(v)
    if type(v) == 'number' then
        return self.records[v]
    end
    if type(v) == 'table' then
        return rawget(v, '__rec')
    end
    return nil
end

function H:id(v)
    local rec = self:rec(v)
    return rec and rec.id or (type(v) == 'number' and v or nil)
end

function H:typeOf(v)
    local rec = self:rec(v)
    return rec and rec.type or nil
end

function H:isAlive(v)
    local rec = self:rec(v)
    return rec ~= nil and rec.alive == true
end

function H:_sample(bucket, rec, what)
    bucket.count = bucket.count + 1
    if #bucket.samples < 5 then
        bucket.samples[#bucket.samples + 1] = {
            what = what,
            id = rec and rec.id,
            type = rec and rec.type,
            trace = rec and rec.trace,
        }
    end
end

-- 校验一个传入 native 的句柄；返回记录（已销毁时记录问题并按策略报错）
function H:check(v, where)
    local rec = self:rec(v)
    if rec == nil then return nil end
    if not rec.alive then
        self:_sample(self.issues.use_after_destroy, rec, where)
        if self.cfg.strict_use_after_destroy then
            error(('%s: 使用了已销毁的句柄 %s (创建于 %s)'):format(
                where or '?', tostring(rec.type), rec.trace or '?'), 3)
        end
    end
    return rec
end

function H:destroy(v, opts)
    opts = opts or {}
    local rec = self:rec(v)
    if rec == nil then return false end
    if not rec.alive then
        self:_sample(self.issues.double_destroy, rec, opts.reason or 'destroy')
        return false
    end
    if rec.refs > 0 and opts.force ~= true then
        -- 仍有 Lua 侧引用：真实运行时会被引用计数拦住，这里记录但不阻止
        rec.destroyedWithRefs = rec.refs
    end
    rec.alive = false
    rec.destroyedAt = self.nowFn()
    rec.destroyedBy = opts.reason
    self.alive[rec.id] = nil
    self.byType[rec.type] = (self.byType[rec.type] or 1) - 1
    self.objOf[rec.id] = nil
    return true
end

function H:ref(v)
    local rec = self:rec(v)
    if rec then rec.refs = rec.refs + 1 end
    return rec
end

function H:unref(v)
    local rec = self:rec(v)
    if not rec then return end
    rec.refs = rec.refs - 1
    if rec.refs < 0 then
        rec.refs = 0
        self:_sample(self.issues.ref_underflow, rec, 'unref')
    end
end

function H:count(type)
    if type then return self.byType[type] or 0 end
    local n = 0
    for _ in pairs(self.alive) do n = n + 1 end
    return n
end

function H:maxID()
    return self.maxId
end

-- 为同一个 id 取回对象句柄（弱引用；没有就重建包装）
function H:object(id)
    local rec = self.records[id]
    if not rec or not rec.alive then return nil end
    local obj = self.objOf[id]
    if obj then return obj end
    obj = setmetatable({}, OBJ_MT)
    rawset(obj, '__rec', rec)
    self.objOf[id] = obj
    return obj
end

function H:handle(id, type)
    if type ~= nil then
        local rec = self.records[id]
        if rec and rec.type == type then return self:object(id) end
        if rec and rec.kind == 'value' then return id end
        return self:object(id) or id
    end
    local rec = self.records[id]
    if rec and rec.kind == 'value' then return id end
    return self:object(id) or id
end

function H:snapshot()
    local snap = { counts = {}, ids = {}, at = self.nowFn() }
    for id in pairs(self.alive) do
        local rec = self.records[id]
        if not rec.leakIgnore then
            snap.ids[id] = rec.type
            snap.counts[rec.type] = (snap.counts[rec.type] or 0) + 1
        end
    end
    return snap
end

-- 差异：返回 {types={ {type,before,after,delta} }, newIds={ {rec} }, totals}
function H:diff(before, after)
    local types = {}
    local names = {}
    for t in pairs(before.counts) do names[t] = true end
    for t in pairs(after.counts) do names[t] = true end
    for t in pairs(names) do
        local b, a = before.counts[t] or 0, after.counts[t] or 0
        if a ~= b then
            types[#types + 1] = { type = t, before = b, after = a, delta = a - b }
        end
    end
    table.sort(types, function(x, y)
        if x.delta ~= y.delta then return x.delta > y.delta end
        return x.type < y.type
    end)

    local newIds = {}
    for id in pairs(after.ids) do
        if not before.ids[id] then
            newIds[#newIds + 1] = self.records[id]
        end
    end
    table.sort(newIds, function(x, y) return x.id < y.id end)

    return { types = types, newIds = newIds, at = after.at }
end

-- GC 泄漏（Lua 已回收，但句柄从未销毁）
function H:collectGcLeaks()
    local out = {}
    for _, id in ipairs(self.order) do
        local rec = self.records[id]
        if rec.gcAt and rec.alive and not rec.leakIgnore then
            out[#out + 1] = rec
        end
    end
    return out
end

return H
