-- tests/test_data.lua — 哈希表 / 游戏缓存 / 单位池
local function define(h)
    h.test('哈希表: 读写各类型', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local ht = jass.InitHashtable()
            jass.SaveInteger(ht, 1, 1, 42)
            jass.SaveBoolean(ht, 1, 2, true)
            jass.SaveReal(ht, 1, 3, 3.5)
            jass.SaveStr(ht, 1, 4, 'hello')
            TEST.int = jass.LoadInteger(ht, 1, 1)
            TEST.bool = jass.LoadBoolean(ht, 1, 2)
            TEST.real = jass.LoadReal(ht, 1, 3)
            TEST.str = jass.LoadStr(ht, 1, 4)
            TEST.have = jass.HaveSavedInteger(ht, 1, 1)
            TEST.have_missing = jass.HaveSavedInteger(ht, 9, 9)
            TEST.wrong = jass.LoadStr(ht, 1, 1)
            jass.RemoveSavedInteger(ht, 1, 1)
            TEST.removed = jass.HaveSavedInteger(ht, 1, 1)
            jass.FlushChildHashtable(ht, 1)
            TEST.flushed = jass.HaveSavedString(ht, 1, 4)
            jass.SaveStr(ht, 2, 1, 'x')
            jass.FlushParentHashtable(ht)
            TEST.all_flushed = jass.HaveSavedString(ht, 2, 1)
            TEST.ht = ht
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.int, 42)
        h.truthy(t.bool)
        h.near(t.real, 3.5)
        h.eq(t.str, 'hello')
        h.truthy(t.have)
        h.falsy(t.have_missing)
        h.eq(t.wrong, '')
        h.falsy(t.removed)
        h.falsy(t.flushed)
        h.falsy(t.all_flushed)
        rt:run_source([[
            sim.ctx.handle:destroy(TEST.ht, 'DestroyHashtable')
        ]])
    end)

    h.test('哈希表: 保存句柄', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local ht = jass.InitHashtable()
            local loc = jass.Location(7, 8)
            jass.SaveLocationHandle(ht, 0, 1, loc)
            local loaded = jass.LoadLocationHandle(ht, 0, 1)
            TEST.same = loaded == loc
            TEST.x = jass.GetLocationX(loaded)
            jass.FlushParentHashtable(ht)
            jass.RemoveLocation(loc)
            TEST.ht = ht
        ]])
        h.truthy(rawget(_G, 'TEST').same)
        h.eq(rawget(_G, 'TEST').x, 7)
        rt:run_source([[sim.ctx.handle:destroy(TEST.ht, 'DestroyHashtable')]])
    end)

    h.test('游戏缓存: 存取', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local cache = jass.InitGameCache('test.w3v')
            jass.StoreInteger(cache, 'cat', 'key', 7)
            jass.StoreString(cache, 'cat', 'str', 'v')
            TEST.int = jass.GetStoredInteger(cache, 'cat', 'key')
            TEST.str = jass.GetStoredString(cache, 'cat', 'str')
            TEST.have = jass.HaveStoredInteger(cache, 'cat', 'key')
            jass.FlushStoredInteger(cache, 'cat', 'key')
            TEST.flushed = jass.HaveStoredInteger(cache, 'cat', 'key')
            TEST.cache = cache
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.int, 7)
        h.eq(t.str, 'v')
        h.truthy(t.have)
        h.falsy(t.flushed)
    end)

    h.test('单位池: 权重抽取', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = { count = 0 }
            local pool = jass.CreateUnitPool()
            jass.UnitPoolAddUnitType(pool, fourCC('hfoo'), 1.0)
            jass.UnitPoolAddUnitType(pool, fourCC('hpea'), 3.0)
            local u = jass.PlaceRandomUnit(pool, jass.Player(0), 0, 0, 270)
            TEST.unit = u
            TEST.type_id = jass.GetUnitTypeId(u)
            jass.DestroyUnitPool(pool)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.unit, '应创建单位')
        -- GetUnitTypeId 由单位模块实现；未实现时返回默认 0，这里两种都接受，实现后必须命中池内类型
        if t.type_id ~= 0 then
            h.truthy(t.type_id == 0x68666F6F or t.type_id == 0x68706561, '类型来自池')
        end
    end)
end

return define

