-- sim/src/sim/leak.lua — 泄漏快照 / 差异 / 报告

local L = {}
L.__index = L

function L.new(handle, opts)
    local self  = setmetatable({}, L)
    self.handle = handle
    self.opts   = opts or {}
    self.ignore = {}
    for _, t in ipairs(self.opts.ignore or {}) do self.ignore[t] = true end
    return self
end

function L:snapshot()
    return self.handle:snapshot()
end

-- 在 before/after 之间运行 fn，返回报告
function L:watch(fn, opts)
    opts = opts or {}
    local before = self:snapshot()
    local memBefore = collectgarbage 'count'
    local ok, err = pcall(fn)
    -- 主动回收一次，让“Lua 已回收但句柄未销毁”的泄漏能被观察到
    collectgarbage 'collect'
    collectgarbage 'collect'
    local after = self:snapshot()
    local memAfter = collectgarbage 'count'
    local rep = self:build(before, after, opts)
    rep.mem = {
        before_kb = memBefore,
        after_kb = memAfter,
        delta_kb = memAfter - memBefore,
    }
    rep.error = (not ok) and tostring(err) or nil
    if not ok then error(err, 0) end
    return rep
end

function L:build(before, after, opts)
    opts = opts or {}
    local h = self.handle
    local diff = h:diff(before, after)
    local rep = {
        at = after.at,
        window = after.at - before.at,
        types = {},
        leaks = {},
        persistent = {},
        gcLeaks = {},
        issues = {
            use_after_destroy = h.issues.use_after_destroy,
            double_destroy = h.issues.double_destroy,
            ref_underflow = h.issues.ref_underflow,
        },
        summary = { leakCount = 0, leakedTypes = 0, persistentDelta = 0, gcLeakCount = 0, issueCount = 0 },
    }

    local seen = {}

    local ignore = {}
    for t in pairs(self.ignore) do ignore[t] = true end
    for _, t in ipairs(opts.ignore or {}) do ignore[t] = true end

    for _, row in ipairs(diff.types) do
        if not ignore[row.type] then
            row.kind = h:isTransient(row.type) and 'transient' or 'persistent'
            rep.types[#rep.types + 1] = row
            if row.kind == 'transient' and row.delta > 0 then
                rep.summary.leakedTypes = rep.summary.leakedTypes + 1
                rep.summary.leakCount = rep.summary.leakCount + row.delta
            elseif row.kind == 'persistent' and row.delta > 0 then
                rep.summary.persistentDelta = rep.summary.persistentDelta + row.delta
            end
        end
    end

    for _, rec in ipairs(diff.newIds) do
        if rec.alive and not ignore[rec.type] then
            local entry = {
                id = rec.id,
                type = rec.type,
                ctor = rec.ctor,
                trace = rec.trace,
                created = rec.created,
                tag = rec.tag,
                gc = rec.gcAt == true,
            }
            if h:isTransient(rec.type) then
                rep.leaks[#rep.leaks + 1] = entry
            else
                rep.persistent[#rep.persistent + 1] = entry
            end
            seen[rec.id] = true
        end
    end

    -- 基线之前就已泄漏（Lua 已回收但句柄从未销毁）的瞬时句柄
    for _, rec in ipairs(h:collectGcLeaks()) do
        if not ignore[rec.type] and h:isTransient(rec.type) and not seen[rec.id] then
            rep.gcLeaks[#rep.gcLeaks + 1] = {
                id = rec.id,
                type = rec.type,
                ctor = rec.ctor,
                trace = rec.trace,
                created = rec.created,
                gc = true,
            }
            rep.summary.gcLeakCount = rep.summary.gcLeakCount + 1
        end
    end

    for _, k in ipairs { 'use_after_destroy', 'double_destroy', 'ref_underflow' } do
        rep.summary.issueCount = rep.summary.issueCount + rep.issues[k].count
    end

    table.sort(rep.leaks, function(a, b)
        if a.type ~= b.type then return a.type < b.type end
        return a.id < b.id
    end)

    return rep
end

function L:print(rep, maxDetail)
    maxDetail = maxDetail or 12
    local out = {}
    local function w(s) out[#out + 1] = s end

    w ''
    w(('===== 句柄检查报告 (t=%.2fs, 窗口 %.2fs) ====='):format(rep.at or 0, rep.window or 0))
    if #rep.types == 0 then
        w '句柄数量无变化。'
    else
        w(('%-16s %8s %8s %8s  %s'):format('类型', '之前', '结束', '增量', '判定'))
        for _, row in ipairs(rep.types) do
            local verdict = ''
            if row.kind == 'transient' then
                verdict = row.delta > 0 and '泄漏' or (row.delta < 0 and '减少' or '')
            else
                verdict = row.delta > 0 and '世界对象(增加)' or '世界对象(减少)'
            end
            w(('%-16s %8d %8d %+8d  %s'):format(row.type, row.before, row.after, row.delta, verdict))
        end
    end

    if #rep.leaks > 0 then
        w ''
        w(('未销毁句柄明细 (%d):'):format(#rep.leaks))
        for i = 1, math.min(#rep.leaks, maxDetail) do
            local e = rep.leaks[i]
            w(('  [%s]%s 0x%06X  %s  创建于 %s'):format(
                e.type, e.gc and ' (Lua已回收)' or '', e.id, e.ctor or '?', e.trace or '?'))
        end
        if #rep.leaks > maxDetail then
            w(('  ... 还有 %d 个（用 --json/--md 导出完整列表）'):format(#rep.leaks - maxDetail))
        end
    end

    if #rep.gcLeaks > 0 then
        w ''
        w(('基线之前就已泄漏的句柄 (%d，仅供参考):'):format(#rep.gcLeaks))
        for i = 1, math.min(#rep.gcLeaks, maxDetail) do
            local e = rep.gcLeaks[i]
            w(('  [%s] 0x%06X  %s  创建于 %s'):format(e.type, e.id, e.ctor or '?', e.trace or '?'))
        end
    end

    if #rep.persistent > 0 then
        w ''
        w(('世界对象新增 (%d, 默认不计为泄漏):'):format(#rep.persistent))
        local counts = {}
        for _, e in ipairs(rep.persistent) do counts[e.type] = (counts[e.type] or 0) + 1 end
        local names = {}
        for t in pairs(counts) do names[#names + 1] = t end
        table.sort(names)
        local parts = {}
        for _, t in ipairs(names) do parts[#parts + 1] = ('%s=%d'):format(t, counts[t]) end
        w('  ' .. table.concat(parts, '  '))
    end

    local iss = rep.issues
    if rep.summary.issueCount > 0 then
        w ''
        w '句柄使用问题:'
        for _, k in ipairs { 'use_after_destroy', 'double_destroy', 'ref_underflow' } do
            local bucket = iss[k]
            if bucket and bucket.count > 0 then
                w(('  %s: %d'):format(k, bucket.count))
                for _, s in ipairs(bucket.samples) do
                    w(('    0x%06X %s  于 %s'):format(s.id or 0, s.type or '?', s.trace or '?'))
                end
            end
        end
    end

    w ''
    if rep.mem then
        w(('Lua 堆: %.1f KB -> %.1f KB (%+.1f KB)'):format(
            rep.mem.before_kb, rep.mem.after_kb, rep.mem.delta_kb))
    end
    if rep.summary.leakCount > 0 or rep.summary.gcLeakCount > 0 then
        w(('结论: 发现 %d 个未销毁句柄, %d 个 GC 泄漏'):format(
            rep.summary.leakCount, rep.summary.gcLeakCount))
    else
        w '结论: 未发现句柄泄漏'
    end
    w ''

    local text = table.concat(out, '\n')
    io.write(text, '\n')
    return text
end

-- 极简 JSON 序列化
local function jsonEscape(s)
    return (tostring(s):gsub('[%c"\\]', function(c)
        local map = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
        return map[c] or string.format('\\u%04X', c:byte())
    end))
end

local function json(v)
    local t = type(v)
    if t == 'nil' then return 'null' end
    if t == 'boolean' then return tostring(v) end
    if t == 'number' then
        if math.type(v) == 'integer' then return string.format('%d', v) end
        return string.format('%.17g', v)
    end
    if t == 'string' then return '"' .. jsonEscape(v) .. '"' end
    if t == 'table' then
        local isArray, n = true, 0
        for k in pairs(v) do
            n = n + 1
            if math.type(k) ~= 'integer' then
                isArray = false
                break
            end
        end
        if isArray and n == #v then
            local parts = {}
            for i = 1, #v do parts[i] = json(v[i]) end
            return '[' .. table.concat(parts, ',') .. ']'
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local parts = {}
        for _, k in ipairs(keys) do
            parts[#parts + 1] = '"' .. jsonEscape(k) .. '":' .. json(v[k])
        end
        return '{' .. table.concat(parts, ',') .. '}'
    end
    return 'null'
end

function L.toJSON(rep)
    return json(rep) .. '\n'
end

function L.toMarkdown(rep)
    local out = {}
    local function w(s) out[#out + 1] = s end
    w(('# 句柄检查报告'))
    w ''
    w(('- 虚拟时间: `%.2f s`（窗口 `%.2f s`）'):format(rep.at or 0, rep.window or 0))
    w(('- 未销毁句柄: **%d**'):format(rep.summary.leakCount))
    w(('- GC 泄漏: **%d**'):format(rep.summary.gcLeakCount))
    w(('- 使用问题: %d'):format(rep.summary.issueCount))
    w ''
    if #rep.types > 0 then
        w '| 类型 | 之前 | 结束 | 增量 | 判定 |'
        w '|---|---:|---:|---:|---|'
        for _, row in ipairs(rep.types) do
            local verdict = row.kind == 'transient'
                and (row.delta > 0 and '泄漏' or '')
                or '世界对象'
            w(('| %s | %d | %d | %+d | %s |'):format(row.type, row.before, row.after, row.delta, verdict))
        end
        w ''
    end
    if #rep.leaks > 0 then
        w '## 未销毁句柄'
        w ''
        w '| id | 类型 | 创建者 | 创建位置 |'
        w '|---|---|---|---|'
        for _, e in ipairs(rep.leaks) do
            w(('| 0x%06X | %s | `%s` | `%s` |'):format(e.id, e.type, e.ctor or '?', e.trace or '?'))
        end
        w ''
    end
    if #rep.gcLeaks > 0 then
        w '## GC 泄漏（Lua 已回收，句柄未销毁）'
        w ''
        for _, e in ipairs(rep.gcLeaks) do
            w(('- `%s` 0x%06X  %s  创建于 `%s`'):format(e.type, e.id, e.ctor or '?', e.trace or '?'))
        end
        w ''
    end
    return table.concat(out, '\n') .. '\n'
end

-- 断言：有泄漏则抛错
function L.assertNoLeak(rep, opts)
    opts = opts or {}
    local problems = {}
    if rep.summary.leakCount > 0 then
        problems[#problems + 1] = ('未销毁句柄 %d 个'):format(rep.summary.leakCount)
    end
    if opts.include_pre and rep.summary.gcLeakCount > 0 then
        problems[#problems + 1] = ('基线前泄漏 %d 个'):format(rep.summary.gcLeakCount)
    end
    if opts.include_issues and rep.summary.issueCount > 0 then
        problems[#problems + 1] = ('句柄使用问题 %d 个'):format(rep.summary.issueCount)
    end
    if #problems > 0 then
        local detail = {}
        for _, e in ipairs(rep.leaks) do
            detail[#detail + 1] = ('  [%s] 0x%06X 创建于 %s'):format(e.type, e.id, e.trace or '?')
        end
        error('句柄泄漏断言失败: ' .. table.concat(problems, ', ') ..
            (#detail > 0 and ('\n' .. table.concat(detail, '\n')) or ''), 2)
    end
    return true
end

return L
