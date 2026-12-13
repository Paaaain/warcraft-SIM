-- tests/test_integration.lua — 把各 native 模块的自测脚本当作集成用例跑一遍
--
-- tests/manual/*.lua 是各模块的“全量自测”：内部用 sim.leakcheck 检查了句柄清理，
-- 失败时会直接抛错。这里再套一层：加载 + 推进时间 + 断言无错误、无泄漏。
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'

    local function run_manual(name, seconds)
        local path = SIM_ROOT .. '/tests/manual/' .. name
        local f = io.open(path, 'rb')
        if not f then
            return -- 对应的 native 模块尚未完成，跳过
        end
        f:close()

        local rt = h.runtime({ leak = true })
        h.truthy(rt:boot(), 'boot')
        local before = rt.ctx.leak:snapshot()
        local ok = rt:load_script(path)
        h.truthy(ok, name .. ' 加载失败: ' .. table.concat((function()
            local list = {}
            for _, rec in ipairs(rt:errors()) do list[#list + 1] = rec.message end
            return list
        end)(), ' | '))
        rt:advance(seconds or 2)
        h.eq(#rt:errors(), 0, name .. ' 运行错误: ' .. table.concat((function()
            local list = {}
            for _, rec in ipairs(rt:errors()) do list[#list + 1] = rec.message end
            return list
        end)(), ' | '))
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, name .. ' 泄漏: ' .. (rep.leaks[1] and (rep.leaks[1].type .. ' @ ' .. tostring(rep.leaks[1].site)) or '?'))
    end

    h.test('集成: units 模块自测脚本', function() run_manual('units.lua', 2) end)
    h.test('集成: ui 模块自测脚本', function() run_manual('ui.lua', 2) end)
    h.test('集成: japi 模块自测脚本', function() run_manual('japi.lua', 3) end)
    h.test('集成: bj 模块自测脚本', function() run_manual('bj.lua', 3) end)
    h.test('集成: lpeglabel 模块自测脚本', function() run_manual('lpeglabel.lua', 0) end)
end

return define
