-- sim/report.lua — 控制台 / JSON / Markdown 报告
local U = require 'sim.util'
local Json = require 'sim.json'
local Leak = require 'sim.leak'

local Report = {}

local function table_pad(s, width)
    s = tostring(s)
    local w = 0
    for _, c in utf8.codes(s) do w = w + 1 end
    local pad = width - w
    if pad < 0 then pad = 0 end
    return s .. string.rep(' ', pad)
end

local function sorted_types(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return out
end

local function file_and_line(site)
    if not site then return '?' end
    return site
end

--- 句柄明细列表
local function format_handle_detail(rec, limit)
    local flags = {}
    if rec.collected then flags[#flags + 1] = 'Lua已回收' end
    local suffix = #flags > 0 and ('（' .. table.concat(flags, ', ') .. '）') or ''
    return string.format('  [%s] %#x  %s%s', rec.type, rec.id,
        rec.site and ('创建于 ' .. rec.site) or '创建位置未知', suffix)
end

--- 打印句柄统计表
local function handle_table(report, cfg)
    local lines = {}
    local types = {}
    for type_name in pairs(report.delta) do types[#types + 1] = type_name end
    table.sort(types)
    local shown = 0
    lines[#lines + 1] = string.format('  %-18s %6s %6s %6s  %s', '类型', '之前', '结束', '增量', '判定')
    for _, type_name in ipairs(types) do
        local d = report.delta[type_name]
        if d.delta ~= 0 or (Leak.TRANSIENT[type_name] and d.after > 0) then
            local verdict
            local cls = Leak.classify(type_name)
            if cls == 'transient' and d.delta > 0 then
                verdict = '泄漏'
            elseif cls == 'transient' and d.after > 0 then
                verdict = '基线前已有'
            elseif cls == 'persistent' and d.delta > 0 then
                verdict = '世界对象(增加)'
            elseif cls == 'owned' then
                verdict = '由所属对象管理'
            elseif d.delta < 0 then
                verdict = '减少'
            else
                verdict = ''
            end
            lines[#lines + 1] = string.format('  %-18s %6d %6d %+6d  %s',
                type_name, d.before, d.after, d.delta, verdict)
            shown = shown + 1
        end
    end
    if shown == 0 then
        lines[#lines + 1] = '  句柄数量无变化。'
    end
    return lines
end

--- 生成完整控制台报告文本
function Report.console(rt, load_ok)
    local cfg = rt.cfg
    local ctx = rt.ctx
    local report = rt.report
    local lines = {}
    local function add(s) lines[#lines + 1] = tostring(s) end

    local wall = os.clock() - rt.started_clock
    add('')
    add('===== 魔兽虚拟 Sim 运行报告 =====')
    add(('脚本: %s'):format(rt.script_path or '?'))
    add(('状态: %s'):format(load_ok and '已加载' or '加载失败'))
    add(('虚拟时间: %.2fs（warmup %.2fs + 运行 %.2fs）  实际耗时 %.2fs'):format(
        ctx.sched.now, cfg.warmup or 0, cfg.time or 0, wall))
    add(('调度: 事件 %d，线程 %d，等待 %d，native 调用 %d（实现 %d / 通用层 %d）'):format(
        ctx.sched.processed, ctx.sched.threads, ctx.sched.waits,
        ctx.api.calls, ctx.api.impl_calls, ctx.api.stub_calls))
    local implemented, total = ctx.api:coverage()
    if total and total > 0 then
        add(('native 覆盖: 已实现 %d / %d（%.0f%%）；未实现调用见 --stubs'):format(
            implemented, total, implemented / total * 100))
    end

    -------------------------------------------------------------------
    -- 错误
    -------------------------------------------------------------------
    local errors = ctx.errors.list
    add('')
    if #errors == 0 then
        add('错误: 无')
    else
        add(('错误 (%d 种, %d 次):'):format(#errors, ctx.errors.total))
        local shown = 0
        for _, rec in ipairs(errors) do
            if shown >= (cfg.report_limit or 30) then
                add(('  ... 其余 %d 种错误省略（--report-limit 调整）'):format(#errors - shown))
                break
            end
            add(ctx.errors:format(rec, cfg.verbose or shown < 3))
            if shown < #errors - 1 then add('') end
            shown = shown + 1
        end
    end
    if ctx.aborted then
        add('')
        add('运行中止: ' .. tostring(ctx.abort_reason))
    end

    -------------------------------------------------------------------
    -- 未实现 native
    -------------------------------------------------------------------
    local stub_list, stub_total = ctx.api:stub_list(cfg.stubs and cfg.stubs > 0 and cfg.stubs or 12, true)
    if stub_total > 0 then
        add('')
        add(('未实现的 native（%d 种，调用 %d 次）：'):format(stub_total, ctx.api.stub_calls))
        for i, rec in ipairs(stub_list) do
            add(('  %-34s %5d 次  首次: %s'):format(rec.module .. '.' .. rec.name, rec.count, rec.site or '?'))
            if i >= (cfg.stubs > 0 and cfg.stubs or 12) then
                if stub_total > i then
                    add(('  ... 其余 %d 种省略（--stubs N 查看）'):format(stub_total - i))
                end
                break
            end
        end
    end

    -------------------------------------------------------------------
    -- 自动占位对象（未实现 native 的返回类型是 unit/ability/item 等时自动生成）
    -------------------------------------------------------------------
    local synth_list, synth_total = ctx.api:synthetic_list(cfg.report_limit or 30, true)
    if synth_total > 0 then
        add('')
        add(('自动占位对象（%d 种，%d 个；由未实现 native 生成，默认不计入泄漏%s）：'):format(
            synth_total, report.synthetic_count or 0,
            cfg.count_synthetic and '，--count-synthetic 已把它们计入退出码' or ''))
        for i, stat in ipairs(synth_list) do
            add(('  %-34s -> %-10s 调用 %d 次，生成 %d 个%s'):format(
                stat.module .. '.' .. stat.name, stat.type, stat.calls, stat.created,
                stat.site and ('  首次: ' .. stat.site) or ''))
            if i >= (cfg.report_limit or 30) and synth_total > i then
                add(('  ... 其余 %d 种省略（--report-limit 调整）'):format(synth_total - i))
                break
            end
        end
        add('  提示: 这些对象只用于让脚本继续执行；补齐对应 native 后它们会消失（--stubs 查看清单）')
    end

    -------------------------------------------------------------------
    -- 句柄 / 泄漏
    -------------------------------------------------------------------
    if cfg.leak then
        add('')
        add(('句柄检查（窗口 %.2fs）:'):format(report.window))
        for _, line in ipairs(handle_table(report, cfg)) do add(line) end

        if report.leak_count > 0 then
            add('')
            add(('未销毁句柄明细 (%d):'):format(report.leak_count))
            local shown = 0
            for _, rec in ipairs(report.leaks) do
                if shown >= (cfg.report_limit or 30) then
                    add(('  ... 其余 %d 个省略'):format(report.leak_count - shown))
                    break
                end
                add(format_handle_detail(rec, cfg.report_limit))
                shown = shown + 1
            end
            if report.gc_leaks > 0 then
                add(('  其中 %d 个在 Lua 侧已经回收：典型的“创建后忘了 Destroy”泄漏'):format(report.gc_leaks))
            end
        end

        if report.world_count > 0 then
            add('')
            add(('世界对象新增 (%d, 默认不计为泄漏):'):format(report.world_count))
            local parts = {}
            for _, t in ipairs(sorted_types(report.world_by_type)) do
                parts[#parts + 1] = t .. '=' .. report.world_by_type[t]
            end
            add('  ' .. table.concat(parts, ' '))
            local shown = 0
            for _, rec in ipairs(report.world) do
                if shown >= math.min(cfg.report_limit or 30, 10) then
                    add(('  ... 其余 %d 个省略'):format(report.world_count - shown))
                    break
                end
                add(format_handle_detail(rec))
                shown = shown + 1
            end
        end

        -- 使用问题
        local usage = report.usage or {}
        local usage_lines = {}
        for kind, count in pairs(report.usage_counts or {}) do
            if type(kind) == 'string' and not kind:find('^uad:') then
                usage_lines[#usage_lines + 1] = { kind = kind, count = count }
            end
        end
        table.sort(usage_lines, function(a, b) return a.kind < b.kind end)
        if #usage_lines > 0 then
            add('')
            add('句柄使用问题:')
            for _, item in ipairs(usage_lines) do
                add(('  %s: %d 次'):format(item.kind, item.count))
                for i, rec in ipairs(usage[item.kind] or {}) do
                    if i > 5 then break end
                    add(('    [%s] %#x 销毁于 %s，使用于 %s'):format(
                        rec.type, rec.id, rec.destroyed_site or '?', rec.where or '?'))
                end
            end
        end

        -- Lua 侧已回收且 baseline 前就存在的句柄：已经无法再 Destroy，属于确定的泄漏
        if #report.preexisting > 0 then
            add('')
            add(('初始化阶段泄漏（Lua 侧已回收、无法再销毁，已计入结论）(%d):'):format(#report.preexisting))
            local shown = 0
            for _, rec in ipairs(report.preexisting) do
                if shown >= 5 then
                    add(('  ... 其余 %d 个省略'):format(#report.preexisting - shown))
                    break
                end
                add(format_handle_detail(rec))
                shown = shown + 1
            end
        end
    end

    -------------------------------------------------------------------
    -- 采样趋势
    -------------------------------------------------------------------
    if cfg.leak and #report.samples > 0 then
        add('')
        add('句柄采样（瞬时句柄总数）:')
        for i, sample in ipairs(report.samples) do
            if i > 20 then
                add(('  ... 其余 %d 个采样点省略'):format(#report.samples - 20))
                break
            end
            local parts = {}
            for _, t in ipairs(sorted_types(sample.counts)) do
                parts[#parts + 1] = t .. '=' .. sample.counts[t]
            end
            add(('  t=%6.2fs total=%5d  %s'):format(sample.time, sample.total, table.concat(parts, ' ')))
        end
        if #report.samples >= 2 then
            local first = report.samples[1]
            local last = report.samples[#report.samples]
            local delta = last.total - first.total
            local trend = delta > 0 and '持续增长，疑似泄漏' or (delta == 0 and '平稳' or '下降')
            add(('  趋势: %+d（%d -> %d）  %s'):format(delta, first.total, last.total, trend))
        end
    end

    -------------------------------------------------------------------
    -- Lua 堆
    -------------------------------------------------------------------
    if cfg.leak and report.heap_before and report.heap_after then
        add('')
        add(('Lua 堆: %.1f KB -> %.1f KB (%+.1f KB)'):format(
            report.heap_before, report.heap_after, report.heap_after - report.heap_before))
    end

    -------------------------------------------------------------------
    -- 初始化阶段泄漏提示
    -------------------------------------------------------------------
    if load_ok and cfg.leak and rt.init_snapshot and rt.after_load then
        local init_leaks = {}
        for _, rec in pairs(ctx.handle.recs) do
            if not rec.destroyed and not rec.synthetic
                and not rt.init_snapshot.ids[rec.id] and rt.after_load.ids[rec.id]
                and not (report.preexisting_ids and report.preexisting_ids[rec.id]) then
                if Leak.classify(rec.type) == 'transient' then
                    init_leaks[#init_leaks + 1] = rec
                end
            end
        end
        if #init_leaks > 0 then
            table.sort(init_leaks, function(a, b)
                if a.type ~= b.type then return a.type < b.type end
                return a.id < b.id
            end)
            add('')
            add(('脚本加载阶段创建且仍未销毁的句柄 (%d, 可能是常驻对象，也可能是初始化泄漏):'):format(#init_leaks))
            local shown = 0
            local count_by_type = {}
            for _, rec in ipairs(init_leaks) do
                count_by_type[rec.type] = (count_by_type[rec.type] or 0) + 1
            end
            local parts = {}
            for _, t in ipairs(sorted_types(count_by_type)) do
                parts[#parts + 1] = t .. '=' .. count_by_type[t]
            end
            add('  ' .. table.concat(parts, ' '))
            for _, rec in ipairs(init_leaks) do
                if shown >= math.min(cfg.report_limit or 30, 10) then
                    add(('  ... 其余 %d 个省略'):format(#init_leaks - shown))
                    break
                end
                add(format_handle_detail(rec))
                shown = shown + 1
            end
        end
    end

    -------------------------------------------------------------------
    -- 结论
    -------------------------------------------------------------------
    add('')
    local init_gc = report.init_gc_count or 0
    local synth_fail = cfg.count_synthetic and (report.synthetic_count or 0) > 0
    local leaked = report.leak_count > 0 or init_gc > 0 or synth_fail
    local got_error = #errors > 0
    if report.leak_count > 0 or init_gc > 0 then
        if report.leak_count > 0 then add(ctx.leak:summary(report)) end
        if init_gc > 0 then
            add(('结论: 发现 %d 个初始化阶段泄漏（Lua 已回收但未 Destroy）'):format(init_gc))
        end
    elseif (report.synthetic_count or 0) > 0 then
        add(('结论: 未发现句柄泄漏（另有 %d 个自动占位对象，默认不计入；--count-synthetic 可计入）'):format(
            report.synthetic_count))
    elseif cfg.leak then
        add('结论: 未发现句柄泄漏')
    end
    if synth_fail then
        add(('结论: %d 个自动占位对象被计入泄漏（--count-synthetic）'):format(report.synthetic_count))
    end
    if got_error then
        add(('结论: 发现 %d 种错误（共 %d 次）'):format(#errors, ctx.errors.total))
    end
    if not leaked and not got_error and load_ok then
        if not cfg.leak then add('结论: 运行正常（未做泄漏检查）') else add('结论: 运行正常') end
    end

    local exit_code = 0
    if not load_ok or got_error or ctx.aborted then
        exit_code = 1
    elseif leaked and cfg.strict then
        exit_code = 1
    end
    if exit_code == 0 then
        add('')
        add('退出码: 0')
    else
        add('')
        add('退出码: ' .. exit_code .. '（错误或泄漏导致；--no-strict 可忽略泄漏）')
    end

    return lines, exit_code
end

--- 生成 JSON 报告结构
function Report.to_table(rt, load_ok, exit_code)
    local ctx = rt.ctx
    local report = rt.report
    local errors = {}
    for _, rec in ipairs(ctx.errors.list) do
        errors[#errors + 1] = {
            kind = rec.kind,
            message = rec.message,
            location = rec.location,
            origin = rec.origin,
            time = rec.time,
            count = rec.count,
            traceback = rec.traceback,
        }
    end
    local leaks = {}
    for _, rec in ipairs(report.leaks) do
        leaks[#leaks + 1] = {
            type = rec.type, id = rec.id, site = rec.site,
            created = rec.created, collected = rec.collected,
        }
    end
    local world = {}
    for _, rec in ipairs(report.world) do
        world[#world + 1] = { type = rec.type, id = rec.id, site = rec.site, created = rec.created }
    end
    local stubs = {}
    for _, rec in ipairs(ctx.api:stub_list(nil, true)) do
        stubs[#stubs + 1] = {
            module = rec.module, name = rec.name, count = rec.count, site = rec.site,
        }
    end
    local synthetic = {}
    local synthetic_list, synthetic_total = ctx.api:synthetic_list(nil, true)
    for _, stat in ipairs(synthetic_list) do
        synthetic[#synthetic + 1] = {
            module = stat.module,
            name = stat.name,
            type = stat.type,
            calls = stat.calls,
            created = stat.created,
            site = stat.site,
            id = ctx.handle:id_of(stat.object),
        }
    end
    local coverage_impl, coverage_total = ctx.api:coverage()
    local samples = {}
    for _, s in ipairs(report.samples) do
        samples[#samples + 1] = { time = s.time, total = s.total, counts = s.counts }
    end
    local delta = {}
    for type_name, d in pairs(report.delta) do
        delta[type_name] = d
    end
    local usage = {}
    for kind, list in pairs(report.usage or {}) do
        if report.usage_counts[kind] and not tostring(kind):find('^uad:') then
            usage[kind] = { count = report.usage_counts[kind], records = list }
        end
    end
    return {
        sim = '魔兽虚拟 Sim',
        version = rt.version,
        script = rt.script_path,
        loaded = load_ok,
        exit_code = exit_code,
        virtual_time = ctx.sched.now,
        warmup = rt.cfg.warmup,
        run_time = rt.cfg.time,
        stats = {
            events = ctx.sched.processed,
            threads = ctx.sched.threads,
            waits = ctx.sched.waits,
            calls = ctx.api.calls,
            implemented_calls = ctx.api.impl_calls,
            stub_calls = ctx.api.stub_calls,
            constants = ctx.constant_count or 0,
            coverage = {

                implemented = coverage_impl or 0,
                total = coverage_total or 0,
            },
        },
        errors = { total = ctx.errors.total, unique = #ctx.errors.list, list = errors },
        stubs = stubs,
        synthetic = {
            enabled = true,
            counted = rt.cfg.count_synthetic or false,
            alive_count = report.synthetic_count or 0,
            native_count = synthetic_total or 0,
            by_type = report.synthetic_by_type,
            natives = synthetic,
        },
        leak = {
            enabled = rt.cfg.leak,
            window = report.window,
            count = report.leak_count,
            init_gc_count = report.init_gc_count or 0,
            gc_leaks = report.gc_leaks,
            delta = delta,
            list = leaks,
            world_count = report.world_count,
            world = world,
            preexisting = #report.preexisting,
            samples = samples,
            heap = { before = report.heap_before, after = report.heap_after },
            usage = usage,
        },
        aborted = ctx.aborted,
        abort_reason = ctx.abort_reason,
    }
end

local function md_escape(s)
    return (tostring(s or ''):gsub('|', '\\|'):gsub('\n', '<br>'))
end

--- 生成 Markdown 报告
function Report.markdown(rt, load_ok, exit_code)
    local ctx = rt.ctx
    local report = rt.report
    local lines = {}
    local function add(s) lines[#lines + 1] = tostring(s) end
    add('# 魔兽虚拟 Sim 运行报告')
    add('')
    add('| 项目 | 值 |')
    add('| --- | --- |')
    add('| 脚本 | `' .. md_escape(rt.script_path) .. '` |')
    add('| 状态 | ' .. (load_ok and '已加载' or '加载失败') .. ' |')
    add('| 虚拟时间 | ' .. string.format('%.2fs', ctx.sched.now) .. ' |')
    add('| 事件 / 线程 | ' .. ctx.sched.processed .. ' / ' .. ctx.sched.threads .. ' |')
    add('| native 调用 | ' .. ctx.api.calls .. '（实现 ' .. ctx.api.impl_calls .. '） |')
    add('| 退出码 | ' .. exit_code .. ' |')
    add('')

    add('## 错误')
    add('')
    if #ctx.errors.list == 0 then
        add('无')
    else
        add('| 类型 | 次数 | 位置 | 说明 |')
        add('| --- | --- | --- | --- |')
        for _, rec in ipairs(ctx.errors.list) do
            add(string.format('| %s | %d | %s | %s |',
                md_escape(rec.kind), rec.count,
                md_escape(rec.location or rec.origin or ''),
                md_escape(rec.message)))
        end
    end
    add('')

    add('## 句柄检查')
    add('')
    add('| 类型 | 之前 | 结束 | 增量 | 判定 |')
    add('| --- | --- | --- | --- | --- |')
    for _, type_name in ipairs(sorted_types(report.delta)) do
        local d = report.delta[type_name]
        local cls = Leak.classify(type_name)
        if d.delta ~= 0 or (cls == 'transient' and d.after > 0) then
            local verdict = cls == 'transient' and d.delta > 0 and '泄漏'
                or (cls == 'persistent' and d.delta > 0 and '世界对象' or '')
            add(string.format('| %s | %d | %d | %+d | %s |',
                type_name, d.before, d.after, d.delta, verdict))
        end
    end
    add('')
    if report.leak_count > 0 then
        add('### 未销毁句柄')
        add('')
        add('| 类型 | 句柄 | 创建位置 | Lua 已回收 |')
        add('| --- | --- | --- | --- |')
        for _, rec in ipairs(report.leaks) do
            add(string.format('| %s | %#x | %s | %s |', rec.type, rec.id,
                md_escape(rec.site or '?'), rec.collected and '是' or '否'))
        end
        add('')
    end
    local synthetic_list_md, synthetic_total_md = ctx.api:synthetic_list(nil, true)
    if synthetic_total_md > 0 then
        add('### 自动占位对象')
        add('')
        add(('未实现 native 按返回类型自动生成了 %d 个对象（默认不计入泄漏；`--count-synthetic` 可计入）。')
            :format(report.synthetic_count or 0))
        add('')
        add('| native | 返回类型 | 调用次数 | 生成对象数 | 首次调用位置 |')
        add('| --- | --- | ---: | ---: | --- |')
        for _, stat in ipairs(synthetic_list_md) do
            add(string.format('| `%s.%s` | %s | %d | %d | %s |',
                md_escape(stat.module), md_escape(stat.name), md_escape(stat.type),
                stat.calls, stat.created, md_escape(stat.site or '?')))
        end
        add('')
    end
    if #report.samples > 0 then
        add('## 采样趋势')
        add('')
        add('| 虚拟时间 | 瞬时句柄总数 |')
        add('| --- | --- |')
        for _, s in ipairs(report.samples) do
            add(string.format('| %.2fs | %d |', s.time, s.total))
        end
        add('')
    end
    add('## 结论')
    add('')
    add('```')
    add(ctx.leak:summary(report))
    add('```')
    return table.concat(lines, '\n')
end

--- 输出报告文件并返回退出码
function Report.output(rt, load_ok)
    local cfg = rt.cfg
    local lines, exit_code = Report.console(rt, load_ok)
    if not cfg.quiet then
        io.write(table.concat(lines, '\n'), '\n')
        io.flush()
    end
    if cfg.json and cfg.json ~= '' then
        local data = Report.to_table(rt, load_ok, exit_code)
        local text = Json.encode(data)
        local ok, err = U.writefile(cfg.json, text)
        if ok then
            io.write('JSON 报告已写入: ', cfg.json, '\n')
        else
            io.write('JSON 报告写入失败: ', tostring(err), '\n')
        end
    end
    if cfg.md and cfg.md ~= '' then
        local text = Report.markdown(rt, load_ok, exit_code)
        local ok, err = U.writefile(cfg.md, text)
        if ok then
            io.write('Markdown 报告已写入: ', cfg.md, '\n')
        else
            io.write('Markdown 报告写入失败: ', tostring(err), '\n')
        end
    end
    return exit_code
end

return Report
