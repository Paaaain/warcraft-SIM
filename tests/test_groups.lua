-- tests/test_groups.lua — 单位组 / force / 过滤器 / 区域
local function define(h)
    h.test('单位组: 添加/移除/计数/清空', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local p = sim.player(0)
            local u1 = sim.ctx:create_unit(p, fourCC('hfoo'), 0, 0, 270)
            local u2 = sim.ctx:create_unit(p, fourCC('hfoo'), 100, 0, 270)
            local g = jass.CreateGroup()
            jass.GroupAddUnit(g, u1)
            jass.GroupAddUnit(g, u2)
            jass.GroupAddUnit(g, u1)
            TEST.count = jass.CountUnitsInGroup(g)
            TEST.in_group = jass.IsUnitInGroup(u1, g)
            jass.GroupRemoveUnit(g, u1)
            TEST.count2 = jass.CountUnitsInGroup(g)
            TEST.first = jass.FirstOfGroup(g) == u2
            jass.GroupClear(g)
            TEST.count3 = jass.CountUnitsInGroup(g)
            TEST.u1, TEST.u2, TEST.g = u1, u2, g
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.count, 2)
        h.truthy(t.in_group)
        h.eq(t.count2, 1)
        h.truthy(t.first)
        h.eq(t.count3, 0)
        rt:run_source([[
            jass.DestroyGroup(TEST.g)
            sim.ctx.handle:destroy(TEST.u1)
            sim.ctx.handle:destroy(TEST.u2)
        ]])
    end)

    h.test('单位组: ForGroup 与 GetEnumUnit', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { sum = 0 }
            local p = sim.player(0)
            local g = jass.CreateGroup()
            local us = {}
            for i = 1, 3 do
                us[i] = sim.ctx:create_unit(p, fourCC('hfoo'), i * 10, 0, 270)
                jass.GroupAddUnit(g, us[i])
            end
            jass.ForGroup(g, function()
                TEST.sum = TEST.sum + 1
                TEST.last = GetEnumUnit()
            end)
            TEST.us, TEST.g = us, g
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.sum, 3)
        h.truthy(t.last)
        rt:run_source([[
            jass.DestroyGroup(TEST.g)
            for _, u in ipairs(TEST.us) do sim.ctx.handle:destroy(u) end
        ]])
    end)

    h.test('单位组: 范围枚举 + 过滤回调', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { count = 0, filtered = 0 }
            local p = sim.player(0)
            local near = sim.ctx:create_unit(p, fourCC('hfoo'), 50, 0, 270)
            local far = sim.ctx:create_unit(p, fourCC('hfoo'), 5000, 0, 270)
            local g = jass.CreateGroup()
            jass.GroupEnumUnitsInRange(g, 0, 0, 200, nil)
            TEST.count = jass.CountUnitsInGroup(g)
            local g2 = jass.CreateGroup()
            jass.GroupEnumUnitsInRange(g2, 0, 0, 200, jass.Filter(function()
                return GetFilterUnit() == near
            end))
            TEST.filtered = jass.CountUnitsInGroup(g2)
            TEST.near, TEST.far, TEST.g, TEST.g2 = near, far, g, g2
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.count, 1)
        h.eq(t.filtered, 1)
        rt:run_source([[
            jass.DestroyGroup(TEST.g)
            jass.DestroyGroup(TEST.g2)
            sim.ctx.handle:destroy(TEST.near)
            sim.ctx.handle:destroy(TEST.far)
        ]])
    end)

    h.test('force: 添加/移除/ForForce/枚举玩家', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { n = 0, players = {}, allies = 0, enemies = 0 }
            local f = jass.CreateForce()
            jass.ForceAddPlayer(f, jass.Player(0))
            jass.ForceAddPlayer(f, jass.Player(1))
            jass.ForceAddPlayer(f, jass.Player(1))
            jass.ForForce(f, function()
                TEST.n = TEST.n + 1
                TEST.players[TEST.n] = jass.GetPlayerId(GetEnumPlayer())
            end)
            TEST.in_force = jass.IsPlayerInForce(jass.Player(0), f)
            jass.ForceRemovePlayer(f, jass.Player(1))
            TEST.after_remove = jass.IsPlayerInForce(jass.Player(1), f)
            local fa = jass.CreateForce()
            jass.ForceEnumAllies(fa, jass.Player(0), nil)
            TEST.allies = 0
            jass.ForForce(fa, function() TEST.allies = TEST.allies + 1 end)
            TEST.f, TEST.fa = f, fa
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.n, 2)
        h.truthy(t.in_force)
        h.falsy(t.after_remove)
        h.truthy(t.allies >= 1)
        rt:run_source([[
            jass.DestroyForce(TEST.f)
            jass.DestroyForce(TEST.fa)
        ]])
    end)
end

return define
