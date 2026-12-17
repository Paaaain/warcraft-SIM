-- tests/test_common_data_ext.lua — 存档句柄 / 任务清理 / RestoreUnit
local function define(h)
    h.test('存档辅助: HaveSavedHandle / RemoveSavedHandle 只针对句柄条目', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local ht = jass.InitHashtable()
            local loc = jass.Location(3, 4)
            jass.SaveLocationHandle(ht, 7, 1, loc)
            jass.SaveInteger(ht, 7, 2, 99)
            TEST.have_loc = jass.HaveSavedHandle(ht, 7, 1)
            TEST.have_int = jass.HaveSavedHandle(ht, 7, 2)
            TEST.have_missing = jass.HaveSavedHandle(ht, 7, 3)
            TEST.loc = loc
            TEST.ht = ht
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.have_loc, '保存 location 后 HaveSavedHandle 应为真')
        h.falsy(t.have_int, 'SaveInteger 不应算句柄')
        h.falsy(t.have_missing)

        rt:run_source([[
            jass.RemoveSavedHandle(TEST.ht, 7, 2) -- 标量条目不受影响
            jass.RemoveSavedHandle(TEST.ht, 7, 1)
            TEST.have_loc2 = jass.HaveSavedHandle(TEST.ht, 7, 1)
            TEST.int_still = jass.LoadInteger(TEST.ht, 7, 2)
            TEST.unit_after = jass.LoadLocationHandle(TEST.ht, 7, 1)
            jass.RemoveLocation(TEST.loc)
            sim.ctx.handle:destroy(TEST.ht, 'DestroyHashtable')
        ]])
        h.falsy(t.have_loc2)
        h.eq(t.int_still, 99)
        h.eq(t.unit_after, nil)
    end)

    h.test('存档辅助: FlushStoredMission 按任务清理，不影响同前缀任务', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local c = jass.InitGameCache('missions.w3v')
            local u = jass.CreateUnit(jass.Player(0), fourCC('hfoo'), 0, 0, 0)
            jass.StoreInteger(c, 'cat', 'n', 1)
            jass.StoreString(c, 'cat', 's', 'a')
            jass.StoreUnit(c, 'cat', 'u', u)
            jass.StoreInteger(c, 'catalog', 'n', 2)
            TEST.before = jass.HaveStoredInteger(c, 'cat', 'n')
            jass.FlushStoredMission(c, 'cat')
            TEST.int_gone = jass.HaveStoredInteger(c, 'cat', 'n')
            TEST.str_gone = jass.HaveStoredString(c, 'cat', 's')
            TEST.unit_gone = jass.HaveStoredUnit(c, 'cat', 'u')
            TEST.other = jass.GetStoredInteger(c, 'catalog', 'n')
            TEST.cache = c
            TEST.unit = u
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.before)
        h.falsy(t.int_gone)
        h.falsy(t.str_gone)
        h.falsy(t.unit_gone)
        h.eq(t.other, 2)
        rt:run_source([[
            jass.RemoveUnit(TEST.unit)
        ]])
    end)

    h.test('存档辅助: RestoreUnit 创建新单位并恢复类型/生命/拥有者/位置', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local c = jass.InitGameCache('restore.w3v')
            local u = jass.CreateUnit(jass.Player(0), fourCC('hfoo'), 10, 20, 270)
            jass.SetUnitState(u, UNIT_STATE_LIFE, 42)
            jass.SetUnitState(u, UNIT_STATE_MAX_MANA, 100)
            jass.SetUnitState(u, UNIT_STATE_MANA, 7)
            jass.StoreUnit(c, 'heroes', 'grunt', u)
            local restored = jass.RestoreUnit(c, 'heroes', 'grunt', jass.Player(1), 100, 200, 90)
            TEST.same = restored == u
            TEST.type_id = jass.GetUnitTypeId(restored)
            TEST.owner = jass.GetPlayerId(jass.GetOwningPlayer(restored))
            TEST.x = jass.GetUnitX(restored)
            TEST.y = jass.GetUnitY(restored)
            TEST.facing = jass.GetUnitFacing(restored)
            TEST.life = jass.GetUnitState(restored, UNIT_STATE_LIFE)
            TEST.mana = jass.GetUnitState(restored, UNIT_STATE_MANA)
            TEST.cache = c
            TEST.old_unit = u
            TEST.new_unit = restored
        ]])
        local t = rawget(_G, 'TEST')
        h.falsy(t.same, 'RestoreUnit 应返回新单位而非同一个句柄')
        h.eq(t.type_id, 0x68666F6F)
        h.eq(t.owner, 1)
        h.near(t.x, 100.0)
        h.near(t.y, 200.0)
        h.near(t.facing, 90.0)
        h.near(t.life, 42.0)
        h.near(t.mana, 7.0)
        rt:run_source([[
            jass.RemoveUnit(TEST.old_unit)
            jass.RemoveUnit(TEST.new_unit)
        ]])
    end)

    h.test('存档辅助: RestoreUnit 找不到存档单位时返回 nil 并记录警告', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local c = jass.InitGameCache('missing.w3v')
            TEST.result = jass.RestoreUnit(c, 'm', 'nope', jass.Player(0), 0, 0, 0)
            TEST.cache = c
        ]])
        h.eq(rawget(_G, 'TEST').result, nil)
        local found = false
        for _, entry in ipairs(rt.ctx.logs) do
            local text = tostring(entry.text or entry.message or entry[2] or '')
            if text:find('RestoreUnit', 1, true) then found = true end
        end
        h.truthy(found, '应记录 RestoreUnit 警告日志')
    end)

    h.test('存档辅助: 参数校验与 string() 注解残留', function()
        local rt = h.runtime()
        local common = rt.api.modules['jass.common']
        h.eq(common.string(), '')
        h.throws(function()
            common.HaveSavedHandle(nil, 0, 0)
        end, '参数类型错误')
        h.throws(function()
            common.RemoveSavedHandle(nil, 0, 0)
        end, '参数类型错误')
        local source = [[
            TEST = {}
            local c = jass.InitGameCache('bad.w3v')
            local u = jass.CreateUnit(jass.Player(0), fourCC('hfoo'), 0, 0, 0)
            jass.StoreUnit(c, 'm', 'k', u)
            jass.FlushStoredMission(c, 'm')
            TEST.still_there = jass.HaveStoredUnit(c, 'm', 'k')
            TEST.unit = u
        ]]
        rt:run_source(source)
        h.falsy(rawget(_G, 'TEST').still_there)
        rt:run_source([[jass.RemoveUnit(TEST.unit)]])
    end)
end

return define
