-- sim/handle.lua — 句柄注册表
--
-- 真实魔兽里句柄是内存对象（开启 jass.runtime.handle_level=2 时在 Lua 侧是 userdata）。
-- 本地虚拟机用 table 代理对象表示句柄，并登记在注册表里：
--   * 记录类型 / 创建时间 / 创建调用栈，泄漏报告据此定位“谁创建了没销毁”；
--   * 对象被 Lua GC 回收（代理的 __gc）但从未 Destroy 时标记 collected，可检测典型泄漏；
--   * Destroy 之后继续使用会记录 use_after_destroy；重复 Destroy 记录 double_destroy。
--
-- 代理对象本身很轻：{ __rec = rec }，状态存放在 recs[id].state，不阻止 __gc。
local U = require 'sim.util'

local Handle = {}
Handle.__index = Handle

-----------------------------------------------------------------------------
-- 代理元表
-----------------------------------------------------------------------------
local proxy_mt = {
    __tostring = function(self)
        local rec = rawget(self, '__rec')
        if not rec then return 'handle<invalid>' end
        return string.format('%s:%#x', rec.type, rec.id)
    end,
    __gc = function(self)
        local rec = rawget(self, '__rec')
        if not rec then return end
        if not rec.destroyed then
            rec.collected = true
            local ctx = rec.ctx
            if ctx and ctx.sched then rec.collected_at = ctx.sched.now end
        end
    end,
    __metatable = false,
}

function Handle.new(ctx)
    local self = setmetatable({
        ctx = ctx,
        recs = {},                                    -- id -> rec（强引用，保存状态）
        proxies = setmetatable({}, { __mode = 'v' }), -- id -> 代理（弱引用，允许 GC）
        next_id = 0x100000,
        created_total = 0,
        destroyed_total = 0,
        counts = {}, -- type -> 存活数量
        usage = {},  -- 使用问题："double_destroy" / "use_after_destroy"
        usage_records = {},
        trace_handles = true,
    }, Handle)
    return self
end

function Handle:is_a(child_type, parent_type)
    if not parent_type or parent_type == '' or parent_type == 'handle' or parent_type == 'agent' then
        return true
    end
    if child_type == parent_type then return true end
    local db = self.ctx and self.ctx.db
    local types = db and db.types or {}
    local seen = {}
    local t = child_type
    while t and not seen[t] do
        seen[t] = true
        local info = types[t]
        t = info and info.super
        if t == parent_type then return true end
        if not t then break end
    end
    -- 常见兼容：widget/agent 家族
    if parent_type == 'widget' then
        return child_type == 'unit' or child_type == 'item' or child_type == 'destructable'
    end
    return false
end

function Handle:wrap(rec)
    local proxy = self.proxies[rec.id]
    if proxy then return proxy end
    proxy = setmetatable({ __rec = rec }, proxy_mt)
    self.proxies[rec.id] = proxy
    return proxy
end

--- 创建一个句柄对象
---@param type_name string
---@param state table?
---@param meta table?  额外元信息（例如 timer 的周期、trigger 的名字）
function Handle:create(type_name, state, meta)
    local ctx = self.ctx
    local id = self.next_id
    self.next_id = self.next_id + 1
    local rec = {
        id = id,
        type = type_name,
        state = state or {},
        meta = meta,
        created = ctx.sched and ctx.sched.now or 0,
        seq = self.created_total,
        destroyed = false,
        collected = false,
        refcount = 0, -- 显式引用计数（jass.debug.handle_ref / handle_unref），不影响泄漏判定
        ctx = ctx,
    }
    if self.trace_handles then
        rec.stack = U.short_stack(8, 2, ctx.simRoot)
        rec.site = U.callsite(2, ctx.simRoot)
    end
    self.recs[id] = rec
    self.created_total = self.created_total + 1
    self.counts[type_name] = (self.counts[type_name] or 0) + 1
    return self:wrap(rec)
end

--- 从代理/整数 id 找到 rec
function Handle:rec_of(value)
    if value == nil then return nil end
    if type(value) == 'table' then
        return rawget(value, '__rec')
    end
    if type(value) == 'number' then
        return self.recs[value]
    end
    return nil
end

function Handle:type_of(value)
    local rec = self:rec_of(value)
    return rec and rec.type
end

function Handle:id_of(value)
    local rec = self:rec_of(value)
    return rec and rec.id or 0
end

--- 增加句柄的显式引用计数；返回新计数，无效句柄返回 nil。
--- 该计数用于模拟 handle_ref 对底层句柄的保护，不改变生命周期登记；
--- 因此仍需正常 Destroy 句柄，泄漏报告仍以是否销毁为准。
function Handle:ref(value)
    local rec = self:rec_of(value)
    if not rec then return nil end
    rec.refcount = (rec.refcount or 0) + 1
    return rec.refcount
end

--- 减少句柄的显式引用计数；不会减到负数，返回新计数，无效句柄返回 nil。
function Handle:unref(value)
    local rec = self:rec_of(value)
    if not rec then return nil end
    local count = rec.refcount or 0
    if count > 0 then
        count = count - 1
        rec.refcount = count
    end
    return count
end

--- 读取显式引用计数；无效句柄返回 nil。
function Handle:ref_count(value)
    local rec = self:rec_of(value)
    return rec and (rec.refcount or 0) or nil
end

--- 当前已经分配过的最大句柄 ID（SIM 不回收、不复用 ID）。
function Handle:max_id()
    return self.next_id - 1
end

--- 当前未销毁的句柄数量。
function Handle:alive_count()
    return self.created_total - self.destroyed_total
end

function Handle:is_valid(value)
    local rec = self:rec_of(value)
    return rec ~= nil and not rec.destroyed
end

function Handle:is_destroyed(value)
    local rec = self:rec_of(value)
    return rec ~= nil and rec.destroyed
end

--- 获取句柄状态；已销毁则报错（供 native 使用）
function Handle:state(value, where)
    local rec = self:rec_of(value)
    if not rec then
        error(string.format('%s: 无效句柄 (%s)', where or 'native', tostring(value)), 3)
    end
    if rec.destroyed then
        self:record_use_after_destroy(rec, where)
        error(string.format('%s: 使用已销毁的句柄 %s:%#x%s', where or 'native',
            rec.type, rec.id, rec.site and ('（创建于 ' .. rec.site .. '）') or ''), 3)
    end
    return rec.state, rec
end

function Handle:record_usage(kind, rec, detail)
    self.usage[kind] = (self.usage[kind] or 0) + 1
    local list = self.usage_records[kind]
    if not list then
        list = {}
        self.usage_records[kind] = list
    end
    if #list < 100 then
        list[#list + 1] = {
            type = rec.type,
            id = rec.id,
            site = rec.site,
            detail = detail,
            destroyed_site = rec.destroyed_site,
            time = self.ctx.sched and self.ctx.sched.now or 0,
            where = U.callsite(3, self.ctx.simRoot),
        }
    end
end

function Handle:record_use_after_destroy(rec, where)
    local key = 'uad:' .. rec.id
    if self.usage[key] then return end
    self.usage[key] = true
    self:record_usage('use_after_destroy', rec, where)
end

--- 销毁句柄（幂等：重复销毁只记录，不报错）
---@return boolean destroyed 是否真的完成了销毁
function Handle:destroy(value, where)
    local rec = self:rec_of(value)
    if not rec then
        return false
    end
    if rec.destroyed then
        self:record_usage('double_destroy', rec, where)
        return false
    end
    rec.destroyed = true
    rec.destroyed_at = self.ctx.sched and self.ctx.sched.now or 0
    rec.destroyed_site = U.short_stack(6, 2, self.ctx.simRoot)
    rec.state_backup = rec.state
    rec.state = nil
    self.counts[rec.type] = math.max(0, (self.counts[rec.type] or 1) - 1)
    self.destroyed_total = self.destroyed_total + 1
    self.proxies[rec.id] = nil
    if self.ctx.on_destroy then self.ctx:on_destroy(rec) end
    return true
end

--- 兼容旧脚本：Destroy 之后仍保留 rec，可查询 id/type
function Handle:get_rec(value)
    return self:rec_of(value)
end

--- 校验参数是否为期望类型的句柄对象；nil/0 视为 null handle 返回 nil
function Handle:expect(value, expected, where)
    if value == nil or value == 0 then return nil end
    local tv = type(value)
    local rec
    if tv == 'table' then
        rec = rawget(value, '__rec')
    elseif tv == 'number' then
        rec = self.recs[value]
        if not rec then
            error(string.format('%s: 参数应为 %s 句柄，实际是数字 %s', where or 'native', expected, tostring(value)), 3)
        end
        return self:wrap(rec)
    else
        error(string.format('%s: 参数应为 %s 句柄，实际是 %s (%s)',
            where or 'native', expected, tv, U.fmt(value)), 3)
    end
    if not rec then
        error(string.format('%s: 参数应为 %s 句柄，实际是 table（不是句柄对象）', where or 'native', expected), 3)
    end
    if not self:is_a(rec.type, expected) then
        error(string.format('%s: 参数类型错误，期望 %s，实际 %s:%#x', where or 'native',
            expected, rec.type, rec.id), 3)
    end
    if rec.destroyed then
        self:record_use_after_destroy(rec, where)
        error(string.format('%s: 使用已销毁的句柄 %s:%#x%s', where or 'native', rec.type, rec.id,
            rec.site and ('（创建于 ' .. rec.site .. '）') or ''), 3)
    end
    return value
end

--- 遍历某类型所有存活句柄（按 id 升序，保证可复现）
function Handle:iter_alive(type_name)
    local ids = {}
    for id, rec in pairs(self.recs) do
        if not rec.destroyed and (type_name == nil or rec.type == type_name) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    local i = 0
    return function()
        while true do
            i = i + 1
            local id = ids[i]
            if not id then return nil end
            local rec = self.recs[id]
            if rec and not rec.destroyed then
                return self:wrap(rec), rec
            end
        end
    end
end

--- 统计信息快照
function Handle:snapshot()
    local types = {}
    for _, rec in pairs(self.recs) do
        if not rec.destroyed then
            types[rec.type] = (types[rec.type] or 0) + 1
        end
    end
    return {
        types = types,
        total = U.count(types) > 0 and (function()
            local n = 0
            for _, c in pairs(types) do n = n + c end
            return n
        end)() or 0,
        time = self.ctx.sched and self.ctx.sched.now or 0,
    }
end

--- 找出未销毁的句柄明细
---@param opts table|nil { ignore = {type=true}, after = time }
function Handle:alive_list(opts)
    opts = opts or {}
    local ignore = opts.ignore or {}
    local list = {}
    for id, rec in pairs(self.recs) do
        if not rec.destroyed and not ignore[rec.type] then
            list[#list + 1] = rec
        end
    end
    table.sort(list, function(a, b)
        local ca, cb = self.counts[a.type] or 0, self.counts[b.type] or 0
        if ca ~= cb then return ca > cb end
        return a.id < b.id
    end)
    return list
end

return Handle
