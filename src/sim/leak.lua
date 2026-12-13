-- sim/leak.lua — 句柄泄漏分析
--
-- 判定规则：
--   transient 类型（点/单位组/计时器/触发器/特效……）结束时仍存活 => 泄漏；
--   persistent 类型（单位/物品/可破坏物/玩家/哈希表……）=> 世界对象，只统计增量；
--   owned 类型（事件/触发器条件/触发动作）由所属对象管理，不计泄漏；
--   另外报告：Lua 侧已 GC 回收但从未 Destroy 的句柄、重复销毁、销毁后使用、Lua 堆变化。
--   “自动占位对象”（未实现 native 按返回类型自动生成的句柄）单独归类，默认不计入泄漏。
local U = require 'sim.util'
local ObjectTypes = require 'sim.object_types'

local Leak = {}
Leak.__index = Leak

-- 分类表集中在 sim/object_types.lua；这里保留别名供 report/测试直接引用
Leak.TRANSIENT = ObjectTypes.TRANSIENT
Leak.PERSISTENT = ObjectTypes.PERSISTENT
Leak.OWNED = ObjectTypes.OWNED

function Leak.classify(type_name)
    return ObjectTypes.classify(type_name)
end

function Leak.new(ctx)
    return setmetatable({
        ctx = ctx,
        baseline = nil,
        sampling = false,
        interval = 0,
        next_sample = math.huge,
        samples = {},
        heap_marks = {},
    }, Leak)
end

--- 记录一次采样（只统计 transient 数量）
function Leak:maybe_sample(now)
    if not self.sampling then return end
    if now < self.next_sample then return end
    while self.next_sample <= now do
        self.next_sample = self.next_sample + self.interval
    end
    local snap = self.ctx.handle:snapshot()
    local counts = {}
    local total = 0
    for type_name, count in pairs(snap.types) do
        if Leak.classify(type_name) == 'transient' then
            counts[type_name] = (counts[type_name] or 0) + count
            total = total + count
        end
    end
    self.samples[#self.samples + 1] = {
        time = now,
        total = total,
        counts = counts,
    }
end

function Leak:start_sampling(interval)
    if not interval or interval <= 0 then return end
    self.sampling = true
    self.interval = interval
    self.next_sample = self.ctx.sched.now + interval
end

function Leak:heap_kb()
    collectgarbage('collect')
    collectgarbage('collect')
    return collectgarbage('count')
end

--- 生成快照（含存活 id 集合，用于精确判断“baseline 之后创建”的句柄）
--- 自动占位对象（rec.synthetic）单独统计，不进入普通类型计数。
function Leak:snapshot()
    local handle = self.ctx.handle
    local types = {}
    local synthetic_types = {}
    local ids = {}
    local total = 0
    local synthetic_total = 0
    for id, rec in pairs(handle.recs) do
        if not rec.destroyed then
            ids[id] = true
            if rec.synthetic then
                synthetic_types[rec.type] = (synthetic_types[rec.type] or 0) + 1
                synthetic_total = synthetic_total + 1
            else
                types[rec.type] = (types[rec.type] or 0) + 1
                total = total + 1
            end
        end
    end
    return {
        types = types,
        synthetic_types = synthetic_types,
        ids = ids,
        total = total,
        synthetic_total = synthetic_total,
        time = self.ctx.sched.now,
        heap = self:heap_kb(),
    }
end

--- 只检查一段代码前后的句柄增量（脚本内 sim.leakcheck 使用）
function Leak:watch(fn, opts)
    opts = opts or {}
    local before = self:snapshot()
    local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
    local after = self:snapshot()
    local rep = self:build(before, after, opts)
    if not ok then
        rep.error = err
        self.ctx.errors:capture('runtime', err, { origin = opts.origin })
    end
    return rep
end

local function sorted_type_list(set)
    local out = {}
    for type_name in pairs(set) do out[#out + 1] = type_name end
    table.sort(out)
    return out
end

--- 根据前后快照生成泄漏报告
function Leak:build(before, after, opts)
    opts = opts or {}
    local handle = self.ctx.handle
    local ignore = {}
    for _, name in ipairs(opts.ignore or {}) do ignore[name] = true end

    local report = {
        before = before,
        after = after,
        delta = {},
        leaks = {},
        leak_by_type = {},
        world = {},
        world_by_type = {},
        preexisting = {},       -- baseline 前就“Lua 已回收但未销毁”的句柄（单独提示）
        synthetic = {},         -- 未实现 native 自动生成的占位对象（默认不计泄漏）
        synthetic_by_type = {},
        synthetic_count = 0,
        other = {},
        usage = handle.usage_records,
        usage_counts = handle.usage,
        samples = self.samples,
        heap_before = before.heap,
        heap_after = after.heap,
        leak_count = 0,
        world_count = 0,
        time = self.ctx.sched.now,
        window = self.ctx.sched.now - before.time,
    }

    -- 类型维度增量
    local all_types = {}
    for type_name in pairs(before.types) do all_types[type_name] = true end
    for type_name in pairs(after.types) do all_types[type_name] = true end
    for type_name in pairs(all_types) do
        local b = before.types[type_name] or 0
        local a = after.types[type_name] or 0
        report.delta[type_name] = { before = b, after = a, delta = a - b }
    end

    -- 明细：baseline 之后创建、仍未销毁
    for _, rec in pairs(handle.recs) do
        if not rec.destroyed then
            if rec.synthetic then
                -- 自动占位对象：单独归类，不参与泄漏/世界对象判定
                report.synthetic[#report.synthetic + 1] = rec
                report.synthetic_count = report.synthetic_count + 1
                report.synthetic_by_type[rec.type] = (report.synthetic_by_type[rec.type] or 0) + 1
            elseif not before.ids[rec.id] and not ignore[rec.type] then
                local cls = Leak.classify(rec.type)
                if cls == 'transient' or cls == 'other' then
                    report.leaks[#report.leaks + 1] = rec
                    report.leak_count = report.leak_count + 1
                    report.leak_by_type[rec.type] = (report.leak_by_type[rec.type] or 0) + 1
                elseif cls == 'persistent' then
                    report.world[#report.world + 1] = rec
                    report.world_count = report.world_count + 1
                    report.world_by_type[rec.type] = (report.world_by_type[rec.type] or 0) + 1
                end
            elseif not before.ids[rec.id] then
                -- 被 --ignore 忽略的类型
            end
            if rec.collected and before.ids[rec.id] and not rec.synthetic then
                local cls = Leak.classify(rec.type)
                if cls == 'transient' or cls == 'other' then
                    report.preexisting[#report.preexisting + 1] = rec
                    report.init_gc_count = (report.init_gc_count or 0) + 1
                end
            end
        end
    end

    table.sort(report.leaks, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        return a.id < b.id
    end)
    table.sort(report.world, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        return a.id < b.id
    end)
    table.sort(report.preexisting, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        return a.id < b.id
    end)
    table.sort(report.synthetic, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        return a.id < b.id
    end)
    report.preexisting_ids = {}
    for _, rec in ipairs(report.preexisting) do
        report.preexisting_ids[rec.id] = true
    end

    -- Lua 侧已回收但没 Destroy 的（含窗口内创建）单独统计
    report.gc_leaks = 0
    for _, rec in ipairs(report.leaks) do
        if rec.collected then report.gc_leaks = report.gc_leaks + 1 end
    end

    report.ok = report.leak_count == 0 and (report.init_gc_count or 0) == 0
    return report
end

--- 生成人类可读的泄漏摘要
function Leak:summary(report)
    local lines = {}
    local leak_types = sorted_type_list(report.leak_by_type)
    if #leak_types == 0 then
        lines[#lines + 1] = '结论: 未发现句柄泄漏'
    else
        local parts = {}
        for _, t in ipairs(leak_types) do
            parts[#parts + 1] = string.format('%s×%d', t, report.leak_by_type[t])
        end
        lines[#lines + 1] = string.format('结论: 发现 %d 个未销毁句柄 (%s)',
            report.leak_count, table.concat(parts, ', '))
        if report.gc_leaks > 0 then
            lines[#lines + 1] = string.format('其中 %d 个在 Lua 侧已回收（典型“创建后忘了销毁”泄漏）', report.gc_leaks)
        end
    end
    if report.world_count > 0 then
        local parts = {}
        for _, t in ipairs(sorted_type_list(report.world_by_type)) do
            parts[#parts + 1] = string.format('%s×%d', t, report.world_by_type[t])
        end
        lines[#lines + 1] = '世界对象新增: ' .. table.concat(parts, ', ') .. '（默认不算泄漏）'
    end
    if (report.synthetic_count or 0) > 0 then
        lines[#lines + 1] = string.format(
            '自动占位对象: %d 个（未实现 native 生成，默认不计入泄漏）', report.synthetic_count)
    end
    return table.concat(lines, '\n')
end

--- 脚本内断言：有泄漏时抛错
function Leak:assert_no_leak(report, opts)
    opts = opts or {}
    if not report then return true end
    local count = report.leak_count or 0
    if opts.include_pre then
        count = count + #(report.preexisting or {})
    end
    if count > 0 then
        local detail = {}
        for i, rec in ipairs(report.leaks or {}) do
            if i > (opts.limit or 10) then break end
            detail[#detail + 1] = string.format('  %s:%#x %s%s', rec.type, rec.id,
                rec.site or '?', rec.collected and '（Lua 已回收）' or '')
        end
        if #report.preexisting > 0 and opts.include_pre then
            for i, rec in ipairs(report.preexisting) do
                if i > 10 then break end
                detail[#detail + 1] = string.format('  [baseline前] %s:%#x %s', rec.type, rec.id, rec.site or '?')
            end
        end
        error('句柄泄漏: ' .. tostring(count) .. ' 个未销毁句柄\n' ..
            table.concat(detail, '\n') .. '\n' .. self:summary(report), 2)
    end
    return true
end

return Leak


