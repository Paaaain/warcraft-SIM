-- tests/test_handles.lua — 句柄注册表
local function define(h)
    h.test('句柄: 创建/类型/id/销毁', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local loc = ctx.handle:create('location', { x = 1.0, y = 2.0 })
        h.truthy(ctx.handle:is_valid(loc), '存活')
        h.eq(ctx.handle:type_of(loc), 'location')
        h.truthy(ctx.handle:id_of(loc) >= 0x100000, 'id 范围')
        h.eq(tostring(loc):sub(1, 9), 'location:')
        ctx.handle:destroy(loc, 'test')
        h.falsy(ctx.handle:is_valid(loc), '销毁后存活')
        h.eq(ctx.handle.counts.location, 0)
    end)

    h.test('句柄: 玩家句柄保持同一对象', function()
        local rt = h.runtime()
        h.eq(rt.ctx:player(0), rt.ctx:player(0), 'Player(0) 幂等')
        h.neq(rt.ctx:player(0), rt.ctx:player(1))
    end)

    h.test('句柄: 类型校验与错误信息', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local Check = require 'sim.check'
        local loc = ctx.handle:create('location', { x = 0, y = 0 })
        h.throws(function()
            ctx.handle:expect(loc, 'unit', 'GetUnitX')
        end, '参数类型错误')
        h.throws(function()
            Check.handle(ctx, nil, 'unit', 'GetUnitX')
        end, 'null')
        h.eq(Check.opt_handle(ctx, nil, 'unit', 'GetUnitX'), nil)
        ctx.handle:destroy(loc, 'test')
    end)

    h.test('句柄: 重复销毁与销毁后使用会记录', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local loc = ctx.handle:create('location', { x = 0, y = 0 })
        ctx.handle:destroy(loc, 'first')
        ctx.handle:destroy(loc, 'second')
        h.eq(ctx.handle.usage.double_destroy, 1, 'double_destroy 次数')
        h.throws(function()
            ctx.handle:expect(loc, 'location', 'GetLocationX')
        end, '已销毁')
        h.eq(ctx.handle.usage.use_after_destroy, 1, 'use_after_destroy 次数')
    end)

    h.test('句柄: Lua 回收但未销毁会被标记', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local before = ctx.leak:snapshot()
        do
            local tmp = ctx.handle:create('location', { x = 0, y = 0 })
            tmp = nil
        end
        collectgarbage('collect')
        collectgarbage('collect')
        local after = ctx.leak:snapshot()
        local rep = ctx.leak:build(before, after, {})
        h.eq(rep.leak_count, 1, '窗口内创建且仍存活 → 泄漏')
        h.truthy(rep.leaks[1].collected, 'Lua 已回收标记')
        h.truthy(ctx.handle.counts.location >= 1, '仍计入存活')
        local found = false
        for _, rec in pairs(ctx.handle.recs) do
            if rec.type == 'location' and rec.collected then found = true end
        end
        h.truthy(found, 'collected 标记')
    end)

    h.test('句柄: 报错带创建位置', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([[
            local loc = jass.Location(1, 2)
            jass.RemoveLocation(loc)
            return jass.GetLocationX(loc)
        ]], '=handle_uad')
        h.falsy(ok, '应失败')
        h.match(h.errors_text(rt), '已销毁')
    end)
end

return define
