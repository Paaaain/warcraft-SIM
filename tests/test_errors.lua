-- tests/test_errors.lua — 错误收集 / 去重 / 未实现 native 统计
local function define(h)
    h.test('错误: 计时器回调错误会被捕获且去重', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0 }
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.1, true, function()
                TEST.n = TEST.n + 1
                local x = nil
                local _ = x.field
            end)
            TEST.timer = t
        ]])
        rt:advance(0.35)
        h.eq(#rt:errors(), 1, '错误去重为 1 条')
        h.eq(rt:errors()[1].count, 3, '重复 3 次')
        h.match(h.errors_text(rt), "index a nil value")
        h.eq(rawget(_G, 'TEST').n, 3, '错误不打断计时器')
        rt:run_source([[jass.DestroyTimer(TEST.timer)]])
    end)

    h.test('错误: 触发器动作出错会中止该线程', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { after = false }
            local trig = jass.CreateTrigger()
            jass.TriggerAddAction(trig, function()
                error('自定义错误')
                TEST.after = true
            end)
            jass.TriggerExecute(trig)
            TEST.trig = trig
        ]])
        rt:advance(0)
        h.falsy(rawget(_G, 'TEST').after, 'error 后代码不执行')
        h.eq(#rt:errors(), 1)
        h.match(h.errors_text(rt), '自定义错误')
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
    end)

    h.test('错误: null 句柄参数给出明确提示', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            return jass.GetLocationX(nil)
        ]], '=null_arg')
        h.falsy(ok)
        h.match(h.errors_text(rt), 'null')
    end)

    h.test('错误: 加载期语法错误', function()
        local rt = h.runtime()
        local ok = rt:run_source('this is not lua', '=bad_syntax')
        h.falsy(ok)
        h.eq(#rt:errors(), 1)
        h.eq(rt:errors()[1].kind, 'load')
    end)

    h.test('未实现 native 会记入 stub 报告', function()
        local rt = h.runtime()
        -- 从数据库里挑一个当前没有实现的函数，避免测试依赖具体实现进度。
        -- jass.common 已全覆盖时继续在 jass.code / jass.japi / jass.ai 中找。
        local target, target_module
        for _, module in ipairs({ 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }) do
            for name in pairs(rt.api.db.modules[module].functions) do
                if not rt.api:impl_of(module, name) then
                    target, target_module = name, module
                    break
                end
            end
            if target then break end
        end
        if not target then
            -- 四个模块都已 100% 覆盖：动态注册一个仅测试用的无实现声明，继续验证通用层 stub 统计。
            target, target_module = 'SimStubProbe', 'jass.japi'
            rt.api:register_japi('native SimStubProbe takes nothing returns integer')
        end
        h.truthy(target, '应存在未实现函数')
        local wrapper = rt.api.modules[target_module][target]
        h.truthy(wrapper, 'wrapper 应存在')
        wrapper()
        wrapper()
        local rec = rt.api.stub_stats[target_module .. '.' .. target]
        h.truthy(rec, '应记录 stub')
        h.eq(rec.count, 2)
        h.eq(#rt:errors(), 0, '通用层不抛错')
    end)

    h.test('错误: 错误上限会中止运行', function()
        local rt = h.runtime({ max_errors = 2 })
        rt:run_source([[
            local t1 = jass.CreateTimer()
            local t2 = jass.CreateTimer()
            jass.TimerStart(t1, 0.1, false, function() error('错误 A') end)
            jass.TimerStart(t2, 0.1, false, function() error('错误 B') end)
            TEST = { timers = { t1, t2 } }
        ]])
        rt:advance(1.0)
        h.truthy(rt.ctx.aborted, '达到上限后中止')
        h.eq(#rt:errors(), 2)
        rt:run_source([[
            for _, t in ipairs(TEST.timers) do jass.DestroyTimer(t) end
        ]])
    end)

    h.test('错误: 报告结构包含错误/泄漏/stub', function()
        local rt = h.runtime()
        rt:run_source([[
            local t = jass.CreateTimer()
            jass.TimerStart(t, 0.1, false, function() error('报告用错误') end)
            TEST = { timer = t }
        ]])
        rt:advance(0.2)
        rt.cfg.md = SIM_ROOT .. '/tests/tmp/report.md'
        rt.cfg.json = SIM_ROOT .. '/tests/tmp/report.json'
        rt.baseline = rt.ctx.leak:snapshot()
        rt.final = rt.ctx.leak:snapshot()
        rt.report = rt.ctx.leak:build(rt.baseline, rt.final, {})
        local Report = require 'sim.report'
        local lines, code = Report.console(rt, true)
        h.truthy(#lines > 5)
        h.eq(code, 1)
        local data = Report.to_table(rt, true, 1)
        h.truthy(data.errors.total >= 1)
        h.truthy(data.leak ~= nil)
        local md = Report.markdown(rt, true, 1)
        h.match(md, '# 魔兽虚拟 Sim 运行报告')
        rt:run_source([[jass.DestroyTimer(TEST.timer)]])
    end)
end

return define
