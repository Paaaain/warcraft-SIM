-- tests/test_common_world_ext.lua — 世界 / 地形 / 环境 / 库存 / 预加载扩展（72 个 jass.common native）
local function define(h)
    -- 任务要求的 72 个函数（一个不漏；也防止以后误删实现）
    local TARGETS = {
        -- 库存
        'AddItemToAllStock', 'AddItemToStock', 'AddUnitToAllStock', 'AddUnitToStock',
        'RemoveItemFromAllStock', 'RemoveItemFromStock', 'RemoveUnitFromAllStock',
        'RemoveUnitFromStock', 'SetAllItemTypeSlots', 'SetAllUnitTypeSlots',
        -- 镜头噪声
        'CameraSetSourceNoise', 'CameraSetSourceNoiseEx', 'CameraSetTargetNoise',
        'CameraSetTargetNoiseEx',
        -- 随机选择
        'ChooseRandomCreep', 'ChooseRandomItem', 'ChooseRandomItemEx',
        'ChooseRandomNPBuilding',
        -- 物编查询
        'GetAbilityEffect', 'GetAbilityEffectById', 'GetAbilitySound',
        'GetAbilitySoundById',
        -- 过滤 / 密度
        'GetAllyColorFilterState', 'SetAllyColorFilterState', 'GetCreepCampFilterState',
        'SetCreepCampFilterState', 'GetCreatureDensity', 'SetCreatureDensity',
        'GetResourceDensity', 'SetResourceDensity',
        -- 枯化
        'IsPointBlighted', 'SetBlight', 'SetBlightLoc', 'SetBlightPoint', 'SetBlightRect',
        -- 地形
        'GetTerrainCliffLevel', 'GetTerrainType', 'GetTerrainVariance',
        'IsTerrainPathable', 'SetTerrainPathable', 'SetTerrainType',
        -- 玩家迷雾状态
        'SetFogStateRadius', 'SetFogStateRadiusLoc', 'SetFogStateRect',
        -- 地形雾 / 单位雾
        'ResetTerrainFog', 'SetTerrainFog', 'SetTerrainFogEx', 'SetUnitFog',
        -- 天空 / 昼夜 / 入场 / 水体
        'SetDayNightModels', 'SetIntroShotModel', 'SetSkyModel',
        'SetWaterBaseColor', 'SetWaterDeforms',
        -- doodad
        'SetDoodadAnimation', 'SetDoodadAnimationRect',
        -- 地形变形
        'TerrainDeformCrater', 'TerrainDeformRandom', 'TerrainDeformRipple',
        'TerrainDeformStop', 'TerrainDeformStopAll', 'TerrainDeformWave',
        -- 音量组
        'VolumeGroupReset', 'VolumeGroupSetVolume',
        -- Preload
        'Preload', 'PreloadEnd', 'PreloadEndEx', 'PreloadGenClear', 'PreloadGenEnd',
        'PreloadGenStart', 'PreloadRefresh', 'PreloadStart', 'Preloader',
    }

    local function fourcc(text)
        local a, b, c, d = text:byte(1, 4)
        local v = ((a * 256 + b) * 256 + c) * 256 + d
        if v > 0x7FFFFFFF then v = v - 0x100000000 end
        return v
    end

    local function run(rt, code)
        local ok, err = rt:run_source(code)
        if not ok then error(tostring(err), 2) end
    end

    -----------------------------------------------------------------------
    -- 注册
    -----------------------------------------------------------------------
    h.test('世界扩展: 72 个 native 全部真实注册（不经通用层）', function()
        h.eq(#TARGETS, 72, '目标 native 数量')
        local rt = h.runtime()
        local seen = {}
        for _, name in ipairs(TARGETS) do
            h.truthy(rt.api:impl_of('jass.common', name), '应已实现: ' .. name)
            h.truthy(type(rt.api.modules['jass.common'][name]) == 'function',
                'jass.common 包装应存在: ' .. name)
            h.falsy(seen[name], '名单不应重复: ' .. name)
            seen[name] = true
        end

        local called = {
            'GetAllyColorFilterState', 'GetCreepCampFilterState', 'GetCreatureDensity',
            'GetResourceDensity', 'ResetTerrainFog', 'VolumeGroupReset', 'PreloadStart',
            'PreloadEndEx', 'PreloadGenClear', 'PreloadGenStart', 'PreloadGenEnd',
            'PreloadRefresh',
        }
        run(rt, [[
            jass.GetAllyColorFilterState()
            jass.GetCreepCampFilterState()
            jass.GetCreatureDensity()
            jass.GetResourceDensity()
            jass.ResetTerrainFog()
            jass.VolumeGroupReset()
            jass.PreloadStart()
            jass.PreloadEndEx()
            jass.PreloadGenClear()
            jass.PreloadGenStart()
            jass.PreloadGenEnd('reg.txt')
            jass.PreloadRefresh()
        ]])
        for _, name in ipairs(called) do
            h.eq(rt.api.stub_stats['jass.common.' .. name], nil, name .. ' 不应落到 stub 统计')
        end
        h.eq(rt.api.stub_calls, 0, '整段调用不应走通用层')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 地形 / 路径 / 悬崖
    -----------------------------------------------------------------------
    h.test('世界扩展: 地形类型与变化（SetTerrainType/GetTerrainType/GetTerrainVariance）', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            TEST.default_type = jass.GetTerrainType(200, 200)
            TEST.default_var = jass.GetTerrainVariance(200, 200)
            jass.SetTerrainType(200, 200, fourCC('Ldrt'), 3, 0, 0)
            TEST.type1 = jass.GetTerrainType(200, 200)
            TEST.var1 = jass.GetTerrainVariance(200, 200)
            TEST.same_tile = jass.GetTerrainType(240, 240)
            TEST.far = jass.GetTerrainType(600, 600)

            -- 方形 area=1：周围 3x3 图块（图块 10,10 为中心）
            jass.SetTerrainType(1300, 1300, fourCC('Lrok'), 2, 1, 1)
            TEST.sq_center = jass.GetTerrainType(1300, 1300)
            TEST.sq_neighbor = jass.GetTerrainType(1300 + 128, 1300 + 128)
            TEST.sq_outside = jass.GetTerrainType(1300 + 3 * 128, 1300)
            TEST.sq_var = jass.GetTerrainVariance(1300 + 128, 1300)

            -- 圆形 area=1：对角图块不在圆内（图块 23,23 为中心）
            jass.SetTerrainType(3000, 3000, fourCC('Ldrt'), 1, 1, 0)
            TEST.ci_center = jass.GetTerrainType(3000, 3000)
            TEST.ci_side = jass.GetTerrainType(3000 + 128, 3000)
            TEST.ci_diag = jass.GetTerrainType(3000 + 128, 3000 + 128)
            TEST.ldrt = fourCC('Ldrt')
            TEST.lrok = fourCC('Lrok')
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.default_type, 0, '没有 W3E 数据时地形类型默认 0')
        h.eq(t.default_var, 0)
        h.eq(t.type1, t.ldrt)
        h.eq(t.var1, 3)
        h.eq(t.same_tile, t.ldrt, '同一图块内一致')
        h.eq(t.far, 0, '未覆盖的图块保持默认')
        h.eq(t.sq_center, t.lrok)
        h.eq(t.sq_neighbor, t.lrok, '方形 area=1 覆盖相邻对角图块')
        h.eq(t.sq_var, 2)
        h.eq(t.sq_outside, 0, '方形区域外不受影响')
        h.eq(t.ci_center, t.ldrt)
        h.eq(t.ci_side, t.ldrt)
        h.eq(t.ci_diag, 0, '圆形 area=1 不覆盖对角图块')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('世界扩展: GetTerrainCliffLevel 默认为 0 且可读回注入的悬崖层', function()
        local rt = h.runtime()
        local common = rt.api.modules['jass.common']
        h.eq(common.GetTerrainCliffLevel(200, 200), 0, '无地图数据时悬崖层默认 0')
        local terrain = rt.ctx.game.world.terrain
        h.truthy(terrain and terrain.cliffs, '应建立 world.terrain.cliffs')
        terrain.cliffs['1:1'] = 2
        h.eq(common.GetTerrainCliffLevel(200, 200), 2, '同图块读回注入值')
        h.eq(common.GetTerrainCliffLevel(600, 600), 0, '其它图块仍为默认 0')
    end)

    h.test('世界扩展: 可通行按图块与 pathingtype 独立保存（SetTerrainPathable/IsTerrainPathable）', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            TEST.walk_default = jass.IsTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY)
            jass.SetTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY, false)
            TEST.walk_here = jass.IsTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY)
            TEST.walk_same_tile = jass.IsTerrainPathable(250, 250, PATHING_TYPE_WALKABILITY)
            TEST.walk_next_tile = jass.IsTerrainPathable(200 + 128, 200, PATHING_TYPE_WALKABILITY)
            TEST.fly_here = jass.IsTerrainPathable(200, 200, PATHING_TYPE_FLYABILITY)
            jass.SetTerrainPathable(200, 200, PATHING_TYPE_FLYABILITY, false)
            TEST.fly_off = jass.IsTerrainPathable(200, 200, PATHING_TYPE_FLYABILITY)
            TEST.walk_still_off = jass.IsTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY)
            jass.SetTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY, true)
            TEST.walk_restored = jass.IsTerrainPathable(200, 200, PATHING_TYPE_WALKABILITY)
            TEST.fly_still_off = jass.IsTerrainPathable(200, 200, PATHING_TYPE_FLYABILITY)
            TEST.walk_other_tile = jass.IsTerrainPathable(600, 600, PATHING_TYPE_WALKABILITY)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.walk_default, '没有寻路数据时默认全部可通行')
        h.falsy(t.walk_here)
        h.falsy(t.walk_same_tile, '同一 128 图块内一致')
        h.truthy(t.walk_next_tile, '相邻图块不受影响')
        h.truthy(t.fly_here, '不同 pathingtype 互不影响')
        h.falsy(t.fly_off)
        h.falsy(t.walk_still_off)
        h.truthy(t.walk_restored)
        h.falsy(t.fly_still_off)
        h.truthy(t.walk_other_tile)
        local pathing = rt.ctx.game.world.pathing
        local walk_type = h.const(rt, 'PATHING_TYPE_WALKABILITY')
        h.eq(pathing['1:1'][walk_type], true, 'world.pathing 保存最终值')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 枯化
    -----------------------------------------------------------------------
    h.test('世界扩展: 枯化点/圆/点句柄/矩形 添加与移除（IsPointBlighted 往返）', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            local p = jass.Player(0)
            local function has(x, y) return jass.IsPointBlighted(x, y) end
            jass.SetBlightPoint(p, 200, 200, true)
            TEST.point_on = has(200, 200)
            TEST.point_same_tile = has(230, 230)
            TEST.point_far = has(600, 600)
            jass.SetBlightPoint(p, 200, 200, false)
            TEST.point_off = has(200, 200)

            jass.SetBlight(p, 1000, 1000, 200, true)
            TEST.circle_on = has(1000, 1000)
            TEST.circle_edge = has(1100, 1000)
            TEST.circle_far = has(1500, 1000)
            jass.SetBlight(p, 1000, 1000, 200, false)
            TEST.circle_off = has(1000, 1000)

            local loc = jass.Location(3000, 3000)
            jass.SetBlightLoc(p, loc, 0, true)
            TEST.loc_on = has(3000, 3000)
            jass.SetBlightLoc(p, loc, 0, false)
            TEST.loc_off = has(3000, 3000)
            jass.RemoveLocation(loc)

            local r = jass.Rect(4000, 4000, 4400, 4200)
            jass.SetBlightRect(p, r, true)
            TEST.rect_in = has(4100, 4100)
            TEST.rect_out = has(4600, 4100)
            jass.SetBlightRect(p, r, false)
            TEST.rect_off = has(4100, 4100)
            jass.RemoveRect(r)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.point_on)
        h.truthy(t.point_same_tile, '同图块枯化')
        h.falsy(t.point_far)
        h.falsy(t.point_off)
        h.truthy(t.circle_on)
        h.truthy(t.circle_edge)
        h.falsy(t.circle_far)
        h.falsy(t.circle_off)
        h.truthy(t.loc_on)
        h.falsy(t.loc_off)
        h.truthy(t.rect_in)
        h.falsy(t.rect_out)
        h.falsy(t.rect_off)

        local blight = rt.ctx.game.world.blight
        h.eq(next(blight.cells), nil, '全部移除后不应残留枯化格')
        h.eq(#blight.ops, 8, '8 次 SetBlight* 调用都应记录')
        h.eq(blight.ops[3].kind, 'circle')
        h.eq(blight.ops[3].player, 0)
        h.eq(blight.ops[3].add, true)
        h.near(blight.ops[3].radius, 200)
        h.eq(blight.ops[6].kind, 'loc')
        h.near(blight.ops[6].x, 3000)
        h.eq(blight.ops[7].kind, 'rect')
        h.eq(blight.ops[7].add, true)
        h.near(blight.ops[7].maxy, 4200)
        h.eq(blight.ops[8].add, false)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 地形变形（terraindeformation 生命周期）
    -----------------------------------------------------------------------
    h.test('世界扩展: TerrainDeformCrater 按 duration(毫秒) 自动销毁且不泄漏', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local before = ctx.leak:snapshot()
        run(rt, [[
            TEST = {}
            TEST.crater = jass.TerrainDeformCrater(100, 200, 300, 50, 200, false)
        ]])
        local crater = rawget(_G, 'TEST').crater
        h.truthy(ctx.handle:is_valid(crater), '应返回存活的 terraindeformation 句柄')
        local rec = ctx.handle:rec_of(crater)
        h.eq(rec.type, 'terraindeformation')
        h.falsy(rec.synthetic, '不应是自动占位对象')
        local st = rec.state
        h.eq(st.kind, 'crater')
        h.near(st.x, 100)
        h.near(st.y, 200)
        h.near(st.radius, 300)
        h.near(st.depth, 50)
        h.eq(st.duration_ms, 200, 'duration 按 common.j 语义以毫秒存储')
        h.eq(st.permanent, false)
        h.near(st.expires_at, 0.2, 1e-9, '200ms -> 0.2 虚拟秒')

        rt:advance(0.1)
        h.truthy(ctx.handle:is_valid(crater), '0.1s 时仍在生命周期内')
        rt:advance(0.15)
        h.falsy(ctx.handle:is_valid(crater), '0.2s 后应自动销毁')
        h.eq(ctx.handle.counts.terraindeformation, 0, '无残留 terraindeformation 句柄')

        local rep = ctx.leak:build(before, ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '自动销毁后不应算作 transient 泄漏')
        h.eq(#ctx.errors.list, 0)
    end)

    h.test('世界扩展: TerrainDeformRipple/Wave/Random 生命周期与 TerrainDeformStop', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local before = ctx.leak:snapshot()
        run(rt, [[
            TEST = {}
            TEST.ripple = jass.TerrainDeformRipple(0, 0, 200, 40, 0, 3, 10, 0.5, 0.2, true)
            TEST.wave = jass.TerrainDeformWave(0, 0, 1, 0, 256, 256, 100, 20, 200, 2)
            TEST.random = jass.TerrainDeformRandom(0, 0, 128, -10, 10, 400, 100)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(ctx.handle:is_valid(t.ripple))
        h.truthy(ctx.handle:is_valid(t.wave))
        h.truthy(ctx.handle:is_valid(t.random))

        local rst = ctx.handle:rec_of(t.ripple).state
        h.eq(rst.kind, 'ripple')
        h.eq(rst.duration_ms, 0)
        h.eq(rst.permanent, false)
        h.eq(rst.expires_at, nil, 'duration=0 且非永久：不自动过期，需 Stop/StopAll')
        h.eq(rst.count, 3)
        h.near(rst.space_waves, 10)
        h.near(rst.time_waves, 0.5)
        h.near(rst.radius_start_pct, 0.2)
        h.eq(rst.limit_neg, true)

        local wst = ctx.handle:rec_of(t.wave).state
        h.eq(wst.kind, 'wave')
        h.near(wst.lifetime_ms, 1200, 1e-6, 'Wave 寿命 = distance/speed*1000 + trailTime')
        h.eq(wst.trail_time, 200)
        h.eq(wst.count, 2)
        h.near(wst.dir_x, 1)
        h.near(wst.distance, 256)

        local nst = ctx.handle:rec_of(t.random).state
        h.eq(nst.kind, 'random')
        h.eq(nst.duration_ms, 400)
        h.eq(nst.update_interval, 100)
        h.near(nst.min_delta, -10)
        h.near(nst.max_delta, 10)

        rt:advance(0.3)
        h.truthy(ctx.handle:is_valid(t.random), '0.3s 时 random 仍存活')
        h.truthy(ctx.handle:is_valid(t.ripple))
        h.truthy(ctx.handle:is_valid(t.wave))

        rt:advance(0.15)
        h.falsy(ctx.handle:is_valid(t.random), '400ms 后 random 自动销毁')
        h.truthy(ctx.handle:is_valid(t.ripple))
        h.truthy(ctx.handle:is_valid(t.wave), '1.2s 前 wave 仍存活')

        run(rt, [[ jass.TerrainDeformStop(TEST.ripple, 300) ]])
        h.truthy(ctx.handle:is_valid(t.ripple), '淡出期间句柄仍有效')
        h.eq(rst.stopping, true)
        h.eq(rst.active, false)
        h.eq(rst.stop_duration_ms, 300)

        rt:advance(0.2)
        h.truthy(ctx.handle:is_valid(t.ripple), 'Stop 后 0.2s 仍在淡出')
        rt:advance(0.15)
        h.falsy(ctx.handle:is_valid(t.ripple), 'Stop duration=300ms 后销毁')
        h.truthy(ctx.handle:is_valid(t.wave), 'wave 尚未到期')
        rt:advance(0.5)
        h.falsy(ctx.handle:is_valid(t.wave), '1.2s 后 wave 自动销毁')

        -- duration<=0 的 TerrainDeformStop 立即销毁
        run(rt, [[
            TEST.instant = jass.TerrainDeformRipple(0, 0, 10, 1, 0, 1, 1, 1, 0.5, false)
            jass.TerrainDeformStop(TEST.instant, 0)
        ]])
        h.falsy(ctx.handle:is_valid(t.instant), 'Stop(duration=0) 立即销毁')

        local rep = ctx.leak:build(before, ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '全部到期/Stop 后不应泄漏')
        h.eq(ctx.handle.counts.terraindeformation, 0)
        h.eq(#ctx.errors.list, 0)
    end)

    h.test('世界扩展: TerrainDeformStopAll 清理全部活动变形（含永久）并保持无泄漏', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        local before = ctx.leak:snapshot()
        run(rt, [[
            TEST = {}
            TEST.a = jass.TerrainDeformCrater(0, 0, 10, 5, 0, true)
            TEST.b = jass.TerrainDeformRipple(0, 0, 10, 5, 0, 1, 1, 1, 0.5, false)
            TEST.c = jass.TerrainDeformRandom(0, 0, 10, -1, 1, 5000, 100)
            TEST.d = jass.TerrainDeformWave(0, 0, 1, 0, 0, 0, 10, 5, 0, 1)
            TEST.e = jass.TerrainDeformCrater(0, 0, 10, 5, 100, true)
        ]])
        local t = rawget(_G, 'TEST')
        for _, key in ipairs({ 'a', 'b', 'c', 'd', 'e' }) do
            h.truthy(ctx.handle:is_valid(t[key]), key .. ' 应存活')
        end
        h.eq(ctx.handle:rec_of(t.a).state.permanent, true, 'Crater permanent=true 应记录')
        h.eq(ctx.handle:rec_of(t.a).state.expires_at, nil, '永久变形不自动过期')
        h.eq(ctx.handle:rec_of(t.d).state.expires_at, nil, 'Wave 寿命=0 时不自动过期')

        rt:advance(0.3)
        h.truthy(ctx.handle:is_valid(t.e), 'permanent=true 时即使 duration=100ms 也不自动销毁')
        h.eq(ctx.handle:rec_of(t.e).state.expires_at, nil)

        run(rt, [[ jass.TerrainDeformStopAll() ]])
        for _, key in ipairs({ 'a', 'b', 'c', 'd', 'e' }) do
            h.falsy(ctx.handle:is_valid(t[key]), key .. ' 应被 StopAll 销毁')
        end
        h.eq(ctx.handle.counts.terraindeformation, 0, 'StopAll 后无存活 terraindeformation')
        run(rt, [[ jass.TerrainDeformStopAll() ]]) -- 空集合上再调用应安全
        rt:advance(6) -- 越过 random 原本的 5s 到期时间，已销毁句柄的旧回调不应报错
        h.eq(#ctx.errors.list, 0)
        local rep = ctx.leak:build(before, ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0)
    end)

    -----------------------------------------------------------------------
    -- 库存
    -----------------------------------------------------------------------
    h.test('世界扩展: 单位库存/全局库存的 Add/Remove 与 SetAll*TypeSlots', function()
        local rt = h.runtime()
        local ctx = rt.ctx
        run(rt, [[
            TEST = {}
            TEST.unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 100, 100, 270)
            TEST.i1 = fourCC('I001')
            TEST.i2 = fourCC('I002')
            TEST.u1 = fourCC('hpea')
            TEST.u2 = fourCC('hrif')
            jass.AddItemToStock(TEST.unit, TEST.i1, 2, 5)
            jass.AddUnitToStock(TEST.unit, TEST.u1, 1, 3)
        ]])
        local t = rawget(_G, 'TEST')
        local ust = ctx:unit_state(t.unit)
        h.truthy(ust.stock, '单位库存应挂在 ctx:unit_state(unit).stock')
        h.eq(ust.stock.items[t.i1].current, 2)
        h.eq(ust.stock.items[t.i1].max, 5)
        h.eq(ust.stock.units[t.u1].current, 1)
        h.eq(ust.stock.units[t.u1].max, 3)

        local ws = ctx.game.world.stock
        h.truthy(ws, '全局库存在 ctx.game.world.stock')
        h.eq(ws.items[t.i1], nil, '单位级库存不应写入全局表')
        h.eq(ws.units[t.u1], nil)
        h.eq(ws.by_unit[ctx.handle:id_of(t.unit)], ust.stock, 'by_unit 应指向同一份单位库存表')
        h.eq(ws.item_type_slots, 11, '默认商品槽位 11')
        h.eq(ws.unit_type_slots, 11, '默认可售单位槽位 11')

        run(rt, [[
            jass.AddItemToAllStock(TEST.i2, 4, 6)
            jass.AddUnitToAllStock(TEST.u2, 1, 2)
        ]])
        h.eq(ws.items[t.i2].current, 4)
        h.eq(ws.items[t.i2].max, 6)
        h.eq(ws.units[t.u2].current, 1)
        h.eq(ws.units[t.u2].max, 2)
        h.eq(ust.stock.items[t.i2].current, 4, 'AllStock 同步到已存在的单位')
        h.eq(ust.stock.items[t.i2].max, 6)
        h.eq(ust.stock.units[t.u2].max, 2, 'AllStock 同步到已存在的单位')

        run(rt, [[
            jass.RemoveItemFromStock(TEST.unit, TEST.i1)
            jass.RemoveUnitFromStock(TEST.unit, TEST.u1)
        ]])
        h.eq(ust.stock.items[t.i1], nil)
        h.eq(ust.stock.units[t.u1], nil)

        run(rt, [[
            jass.RemoveItemFromAllStock(TEST.i2)
            jass.RemoveUnitFromAllStock(TEST.u2)
        ]])
        h.eq(ws.items[t.i2], nil)
        h.eq(ws.units[t.u2], nil)
        h.eq(ust.stock.items[t.i2], nil, 'AllStock 移除应同步到单位库存')
        h.eq(ust.stock.units[t.u2], nil)

        run(rt, [[
            jass.SetAllItemTypeSlots(7)
            jass.SetAllUnitTypeSlots(9)
        ]])
        h.eq(ws.item_type_slots, 7)
        h.eq(ws.unit_type_slots, 9)

        run(rt, [[ jass.RemoveUnit(TEST.unit) ]])
        h.falsy(ctx.handle:is_valid(t.unit))
        h.eq(#ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 过滤 / 密度 / 音量组
    -----------------------------------------------------------------------
    h.test('世界扩展: 过滤状态与地图密度默认值和 Set-Get 一致', function()
        local rt = h.runtime()
        local common = rt.api.modules['jass.common']
        local medium = h.const(rt, 'MAP_DENSITY_MEDIUM')
        h.eq(common.GetAllyColorFilterState(), 0, '盟友颜色过滤默认 0')
        h.eq(common.GetCreepCampFilterState(), true, '野怪营地过滤默认开启')
        h.eq(common.GetCreatureDensity(), medium, '默认生物密度 MEDIUM')
        h.eq(common.GetResourceDensity(), medium, '默认资源密度 MEDIUM')

        run(rt, [[
            jass.SetAllyColorFilterState(2)
            jass.SetCreepCampFilterState(false)
            jass.SetCreatureDensity(MAP_DENSITY_HEAVY)
            jass.SetResourceDensity(MAP_DENSITY_LIGHT)
        ]])
        h.eq(common.GetAllyColorFilterState(), 2)
        h.eq(common.GetCreepCampFilterState(), false)
        h.eq(common.GetCreatureDensity(), h.const(rt, 'MAP_DENSITY_HEAVY'))
        h.eq(common.GetResourceDensity(), h.const(rt, 'MAP_DENSITY_LIGHT'))
        local filters = rt.ctx.game.world.filters
        h.eq(filters.ally_color_state, 2)
        h.eq(filters.creep_camp_filter, false)
        h.eq(rt.ctx.game.world.densities.creature, h.const(rt, 'MAP_DENSITY_HEAVY'))
        h.eq(rt.ctx.game.world.densities.resource, h.const(rt, 'MAP_DENSITY_LIGHT'))
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('世界扩展: 音量组 Set/Reset 与默认值', function()
        local rt = h.runtime()
        local music = h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')
        local ui = h.const(rt, 'SOUND_VOLUMEGROUP_UI')
        local combat = h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')

        run(rt, [[ jass.VolumeGroupReset() ]])
        local vols = rt.ctx.game.world.volume
        h.truthy(vols, 'VolumeGroupReset 应建立 world.volume')
        h.near(vols[music], 1.0, 1e-9, '默认 1.0')
        h.near(vols[ui], 1.0, 1e-9)
        h.near(vols[combat], 1.0, 1e-9)

        run(rt, [[
            jass.VolumeGroupSetVolume(SOUND_VOLUMEGROUP_MUSIC, 0.25)
            jass.VolumeGroupSetVolume(SOUND_VOLUMEGROUP_UI, 0.5)
        ]])
        vols = rt.ctx.game.world.volume
        h.near(vols[music], 0.25)
        h.near(vols[ui], 0.5)
        h.near(vols[combat], 1.0, 1e-9, '未设置的组保持 1.0')

        run(rt, [[ jass.VolumeGroupReset() ]])
        vols = rt.ctx.game.world.volume
        h.near(vols[music], 1.0, 1e-9, 'Reset 恢复默认')
        h.near(vols[ui], 1.0, 1e-9)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 环境：天空/昼夜/入场/水/雾/doodad/镜头噪声
    -----------------------------------------------------------------------
    h.test('世界扩展: 天空/昼夜模型/入场模型/水色/水体变形', function()
        local rt = h.runtime()
        run(rt, [[ jass.SetSkyModel('sky_test.mdl') ]])
        local env = rt.ctx.game.world.environment
        h.truthy(env, '应建立 world.environment')
        h.eq(env.sky_model, 'sky_test.mdl')
        h.eq(env.day_night_terrain, '')
        h.eq(env.day_night_unit, '')
        h.eq(env.intro_shot_model, '')
        h.eq(env.water_deforms, false, 'SetWaterDeforms 默认 false')
        h.eq(env.water_color.red, 255, '水色默认全 255')
        h.eq(env.water_color.green, 255)
        h.eq(env.water_color.blue, 255)
        h.eq(env.water_color.alpha, 255)

        run(rt, [[
            jass.SetDayNightModels('day_terrain.mdl', 'day_unit.mdl')
            jass.SetIntroShotModel('intro.mdl')
            jass.SetWaterBaseColor(300, -1, 0, 128)
            jass.SetWaterDeforms(true)
        ]])
        h.eq(env.day_night_terrain, 'day_terrain.mdl')
        h.eq(env.day_night_unit, 'day_unit.mdl')
        h.eq(env.intro_shot_model, 'intro.mdl')
        h.eq(env.water_color.red, 44, '300 mod 256 = 44')
        h.eq(env.water_color.green, 255, '-1 mod 256 = 255')
        h.eq(env.water_color.blue, 0)
        h.eq(env.water_color.alpha, 128)
        h.eq(env.water_deforms, true)

        run(rt, [[
            jass.SetWaterDeforms(false)
            jass.SetWaterBaseColor(255, 255, 255, 255)
            jass.SetSkyModel('')
        ]])
        h.eq(env.water_deforms, false)
        h.eq(env.water_color.red, 255)
        h.eq(env.sky_model, '')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('世界扩展: 地形雾/单位雾与 ResetTerrainFog', function()
        local rt = h.runtime()
        run(rt, [[
            jass.SetTerrainFogEx(1, 100, 1000, 0.5, 0.1, 0.2, 0.3)
            jass.SetTerrainFog(1, 2, 3, 4, 5)
            jass.SetUnitFog(6, 7, 8, 9, 10)
        ]])
        local f = rt.ctx.game.world.fog
        h.truthy(f, '应建立 world.fog')
        h.eq(f.terrain.style, 1)
        h.near(f.terrain.zstart, 100)
        h.near(f.terrain.zend, 1000)
        h.near(f.terrain.density, 0.5)
        h.near(f.terrain.red, 0.1)
        h.near(f.terrain.green, 0.2)
        h.near(f.terrain.blue, 0.3)
        h.eq(f.legacy.a, 1)
        h.eq(f.legacy.b, 2)
        h.eq(f.legacy.c, 3)
        h.eq(f.legacy.d, 4)
        h.eq(f.legacy.e, 5)
        h.eq(f.unit.a, 6)
        h.eq(f.unit.b, 7)
        h.eq(f.unit.c, 8)
        h.eq(f.unit.d, 9)
        h.eq(f.unit.e, 10)

        run(rt, [[ jass.ResetTerrainFog() ]])
        f = rt.ctx.game.world.fog
        h.eq(f.terrain.style, 0, 'ResetTerrainFog 复位 style')
        h.near(f.terrain.zstart, 0)
        h.near(f.terrain.zend, 0)
        h.near(f.terrain.density, 0)
        h.near(f.terrain.red, 0)
        h.near(f.terrain.green, 0)
        h.near(f.terrain.blue, 0)
        h.eq(f.legacy, nil, 'ResetTerrainFog 清掉 legacy')
        h.truthy(f.unit, 'ResetTerrainFog 不影响 SetUnitFog')
        h.eq(f.unit.a, 6)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('世界扩展: SetDoodadAnimation / SetDoodadAnimationRect 记录请求', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            TEST.did1 = fourCC('D000')
            TEST.did2 = fourCC('D001')
            jass.SetDoodadAnimation(100, 200, 300, TEST.did1, true, 'death', true)
            local r = jass.Rect(10, 20, 30, 40)
            jass.SetDoodadAnimationRect(r, TEST.did2, 'stand', false)
            jass.RemoveRect(r)
        ]])
        local list = rt.ctx.game.world.doodad_animations
        h.truthy(list, '应建立 world.doodad_animations')
        h.eq(#list, 2)
        local a = list[1]
        h.eq(a.mode, 'radius')
        h.near(a.x, 100)
        h.near(a.y, 200)
        h.near(a.radius, 300)
        h.eq(a.doodad_id, fourcc('D000'))
        h.eq(a.nearest_only, true)
        h.eq(a.anim_name, 'death')
        h.eq(a.anim_random, true)
        local b = list[2]
        h.eq(b.mode, 'rect')
        h.near(b.minx, 10)
        h.near(b.miny, 20)
        h.near(b.maxx, 30)
        h.near(b.maxy, 40)
        h.eq(b.doodad_id, fourcc('D001'))
        h.eq(b.anim_name, 'stand')
        h.eq(b.anim_random, false)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    h.test('世界扩展: 镜头噪声 SetSource/Target 与 Ex 的 verticalOnly', function()
        local rt = h.runtime()
        run(rt, [[
            jass.CameraSetSourceNoise(4, 8)
            jass.CameraSetTargetNoise(5, 9)
        ]])
        local n = rt.ctx.game.world.camera_noise
        h.truthy(n, '应建立 world.camera_noise')
        h.near(n.source.magnitude, 4)
        h.near(n.source.velocity, 8)
        h.eq(n.source.vertical_only, false)
        h.near(n.target.magnitude, 5)
        h.near(n.target.velocity, 9)
        h.eq(n.target.vertical_only, false)

        run(rt, [[
            jass.CameraSetSourceNoiseEx(1.5, 2.5, true)
            jass.CameraSetTargetNoiseEx(3.5, 4.5, true)
        ]])
        h.near(n.source.magnitude, 1.5)
        h.near(n.source.velocity, 2.5)
        h.eq(n.source.vertical_only, true)
        h.near(n.target.magnitude, 3.5)
        h.near(n.target.velocity, 4.5)
        h.eq(n.target.vertical_only, true)

        run(rt, [[ jass.CameraSetSourceNoise(0, 0) ]])
        h.near(n.source.magnitude, 0)
        h.eq(n.source.vertical_only, false, '非 Ex 版本复位 vertical_only')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 玩家雾状态
    -----------------------------------------------------------------------
    h.test('世界扩展: SetFogStateRadius/Rect/Loc 写入对应玩家雾格', function()
        local rt = h.runtime()
        run(rt, [[
            local p = jass.Player(1)
            jass.SetFogStateRadius(p, FOG_OF_WAR_VISIBLE, 1000, 1000, 200, true)
            local loc = jass.Location(5000, 5000)
            jass.SetFogStateRadiusLoc(p, FOG_OF_WAR_MASKED, loc, 0, false)
            jass.RemoveLocation(loc)
            local r = jass.Rect(2000, 2000, 2300, 2300)
            jass.SetFogStateRect(p, FOG_OF_WAR_FOGGED, r, false)
            jass.RemoveRect(r)
        ]])
        local world = rt.ctx.game.world
        local visible = h.const(rt, 'FOG_OF_WAR_VISIBLE')
        local masked = h.const(rt, 'FOG_OF_WAR_MASKED')
        local fogged = h.const(rt, 'FOG_OF_WAR_FOGGED')
        local cells = world.fog_states[1]
        h.truthy(cells, '应写入 world.fog_states[player_index]')
        h.eq(cells['7:7'], visible, '圆心所在图块 7:7')
        h.eq(cells['9:7'], visible, '圆内边缘图块 9:7')
        h.eq(cells['10:7'], nil, '圆外图块不写入')
        h.eq(cells['39:39'], masked, 'SetFogStateRadiusLoc 使用 location 坐标')
        h.eq(cells['15:15'], fogged)
        h.eq(cells['17:17'], fogged)
        h.eq(cells['18:15'], nil)
        h.eq(world.fog_states[0], nil, '其它玩家雾格不受影响')

        local ops = world.fog_state_ops
        h.eq(#ops, 3)
        h.eq(ops[1].kind, 'radius')
        h.eq(ops[1].player, 1)
        h.eq(ops[1].state, visible)
        h.eq(ops[1].shared, true)
        h.near(ops[1].radius, 200)
        h.eq(ops[2].kind, 'radius_loc')
        h.eq(ops[2].state, masked)
        h.eq(ops[2].shared, false)
        h.eq(ops[3].kind, 'rect')
        h.eq(ops[3].state, fogged)
        h.near(ops[3].minx, 2000)
        h.near(ops[3].maxy, 2300)
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- Preload
    -----------------------------------------------------------------------
    h.test('世界扩展: Preload 系列只记录状态、不访问文件、不泄漏', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        run(rt, [[
            jass.PreloadStart()
            jass.Preload('a.mdx')
            jass.Preload('b.mdx')
            jass.PreloadEnd(1.5)
        ]])
        local p = rt.ctx.game.world.preload
        h.truthy(p, '应建立 world.preload')
        h.eq(p.counts.start, 1)
        h.eq(p.counts.preload, 2)
        h.eq(p.counts['end'], 1)
        h.eq(#p.buffer, 0, 'PreloadEnd 清空 buffer')
        h.near(p.last_timeout, 1.5)
        h.eq(#p.history, 2)
        h.eq(p.history[1].filename, 'a.mdx')
        h.eq(p.history[2].filename, 'b.mdx')
        h.truthy(p.started_at ~= nil, 'PreloadStart 记录定时起点')

        run(rt, [[
            jass.PreloadGenStart()
            jass.Preload('gen1.mdx')
            jass.PreloadGenClear()
        ]])
        h.eq(#p.buffer, 0, 'PreloadGenClear 清空 buffer')
        h.eq(p.counts.gen_start, 1)
        h.eq(p.counts.gen_clear, 1)

        run(rt, [[ jass.Preload('gen2.mdx') ]])
        rt:advance(0.25)
        run(rt, [[ jass.PreloadGenEnd('out.txt') ]])
        local gen = p.generated[#p.generated]
        h.truthy(gen, 'PreloadGenEnd 应生成记录')
        h.eq(gen.filename, 'out.txt')
        h.eq(gen.count, 1)
        h.eq(gen.lines[1], 'gen2.mdx')
        h.near(gen.duration, 0.25, 1e-6, 'duration 为距生成起点的虚拟秒数')
        h.eq(#p.buffer, 1, 'PreloadGenEnd 不清空 buffer')
        h.eq(p.generated_by_name['out.txt'], gen)
        h.eq(p.counts.gen_end, 1)

        run(rt, [[
            jass.PreloadGenClear()
            jass.PreloadRefresh()
            jass.PreloadEndEx()
            jass.Preloader('out.txt')
        ]])
        h.eq(#p.buffer, 0)
        h.eq(p.counts.refresh, 1)
        h.eq(p.counts.end_ex, 1)
        h.eq(p.counts.preloader, 1)
        h.eq(p.preloaders[#p.preloaders].filename, 'out.txt')
        h.eq(gen.preloaded, 1, 'Preloader 给同名生成记录累计执行次数')

        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, 'Preload 不产生句柄泄漏')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 随机选择
    -----------------------------------------------------------------------
    h.test('世界扩展: ChooseRandom* 使用类型池/ctx.rng、-1 任意等级、空池返回 0', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            local w = sim.ctx.game.world or {}
            sim.ctx.game.world = w
            w.random = {
                creeps = {
                    [1] = { fourCC('hfoo'), fourCC('hpea') },
                    [2] = { fourCC('hpea') },
                    [-1] = { fourCC('hfoo') },
                },
                items = {
                    [1] = { fourCC('I001') },
                    [2] = { { id = fourCC('I005'), type = ITEM_TYPE_PERMANENT } },
                },
                items_by_type = {
                    [ITEM_TYPE_PERMANENT] = { [1] = { fourCC('I002') } },
                    [ITEM_TYPE_POWERUP] = { [1] = { fourCC('I003'), fourCC('I004') } },
                },
                npc_buildings = { fourCC('ngme'), fourCC('ntav') },
            }
            TEST.c1 = jass.ChooseRandomCreep(1)
            TEST.c2 = jass.ChooseRandomCreep(2)
            TEST.c_any = jass.ChooseRandomCreep(-1)
            TEST.c_empty = jass.ChooseRandomCreep(9)
            TEST.i1 = jass.ChooseRandomItem(1)
            TEST.i2 = jass.ChooseRandomItem(2)
            TEST.i_any = jass.ChooseRandomItem(-1)
            TEST.i_empty = jass.ChooseRandomItem(9)
            TEST.ie = jass.ChooseRandomItemEx(ITEM_TYPE_POWERUP, 1)
            TEST.ie_record = jass.ChooseRandomItemEx(ITEM_TYPE_PERMANENT, 2)
            TEST.ie_absent = jass.ChooseRandomItemEx(ITEM_TYPE_PERMANENT, 3)
            TEST.b = jass.ChooseRandomNPBuilding()
            -- 没有 items 池时，ChooseRandomItem 回退到 items_by_type 汇总
            w.random.items = nil
            TEST.i_fallback = jass.ChooseRandomItem(1)
            TEST.hfoo = fourCC('hfoo')
            TEST.hpea = fourCC('hpea')
            TEST.i001 = fourCC('I001')
            TEST.i002 = fourCC('I002')
            TEST.i003 = fourCC('I003')
            TEST.i004 = fourCC('I004')
            TEST.i005 = fourCC('I005')
            TEST.ngme = fourCC('ngme')
            TEST.ntav = fourCC('ntav')
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.c1 == t.hfoo or t.c1 == t.hpea, '1 级池内抽取')
        h.eq(t.c2, t.hpea, '2 级池唯一候选')
        h.truthy(t.c_any == t.hfoo or t.c_any == t.hpea, '-1 汇总所有等级的池')
        h.eq(t.c_empty, 0, '没有该等级时返回 0')
        h.eq(t.i1, t.i001)
        h.eq(t.i2, t.i005, '条目记录 {id=,type=,level=} 也能作为候选')
        h.truthy(t.i_any == t.i001 or t.i_any == t.i005, '-1 汇总所有等级的物品池')
        h.eq(t.i_empty, 0)
        h.truthy(t.ie == t.i003 or t.ie == t.i004, '按 itemtype 过滤')
        h.eq(t.ie_record, t.i005, 'Ex 回退到带 type 的物品记录')
        h.eq(t.ie_absent, 0)
        h.truthy(t.i_fallback == t.i002 or t.i_fallback == t.i003 or t.i_fallback == t.i004,
            '没有 items 池时回退到 items_by_type')
        h.truthy(t.b == t.ngme or t.b == t.ntav)
        h.eq(#rt.ctx.errors.list, 0)

        -- 同一随机种子得到同一结果（基于 ctx.rng）
        local function pick_with_seed(seed)
            local r2 = h.runtime({ seed = seed })
            run(r2, [[
                TEST = {}
                sim.ctx.game.world = sim.ctx.game.world or {}
                sim.ctx.game.world.random = {
                    creeps = { [1] = { fourCC('hfoo'), fourCC('hpea'), fourCC('hrif') } },
                }
                TEST.c = jass.ChooseRandomCreep(1)
            ]])
            return rawget(_G, 'TEST').c
        end
        h.eq(pick_with_seed(2024), pick_with_seed(2024), '同种子下 RNG 可复现')

        -- 回退到已注册单位类型（creep=true / npc_building=true）
        local r3 = h.runtime()
        run(r3, [[
            TEST = {}
            sim.register_unit_type(fourCC('hcr1'), { creep = true, level = 3 })
            sim.register_unit_type(fourCC('hcr2'), { creep = true, level = 3 })
            sim.register_unit_type(fourCC('nb1x'), { npc_building = true })
            TEST.cr = jass.ChooseRandomCreep(3)
            TEST.cr_other = jass.ChooseRandomCreep(1)
            TEST.nb = jass.ChooseRandomNPBuilding()
        ]])
        local t3 = rawget(_G, 'TEST')
        h.truthy(t3.cr == fourcc('hcr1') or t3.cr == fourcc('hcr2'), '回退到已注册 creep 类型')
        h.eq(t3.cr_other, 0)
        h.eq(t3.nb, fourcc('nb1x'), '回退到已注册 npc_building 类型')

        -- 空数据安全返回 0
        local r4 = h.runtime()
        run(r4, [[
            TEST = {}
            TEST.c = jass.ChooseRandomCreep(1)
            TEST.i = jass.ChooseRandomItem(1)
            TEST.e = jass.ChooseRandomItemEx(ITEM_TYPE_PERMANENT, 1)
            TEST.b = jass.ChooseRandomNPBuilding()
        ]])
        local t4 = rawget(_G, 'TEST')
        h.eq(t4.c, 0)
        h.eq(t4.i, 0)
        h.eq(t4.e, 0)
        h.eq(t4.b, 0)
    end)

    -----------------------------------------------------------------------
    -- 物编查询
    -----------------------------------------------------------------------
    h.test('世界扩展: GetAbilityEffect/Sound 默认空串，可注入 4CC 表（字符串/整数键互通）', function()
        local rt = h.runtime()
        run(rt, [[
            TEST = {}
            TEST.e0 = jass.GetAbilityEffect('AHbz', EFFECT_TYPE_CASTER, 0)
            TEST.eid0 = jass.GetAbilityEffectById(fourCC('AHbz'), EFFECT_TYPE_CASTER, 0)
            TEST.s0 = jass.GetAbilitySound('AHbz', SOUND_TYPE_EFFECT)
            TEST.sid0 = jass.GetAbilitySoundById(fourCC('AHbz'), SOUND_TYPE_EFFECT)
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.e0, '', '没有物编数据时返回空串')
        h.eq(t.eid0, '')
        h.eq(t.s0, '')
        h.eq(t.sid0, '')

        local caster = h.const(rt, 'EFFECT_TYPE_CASTER')
        local target = h.const(rt, 'EFFECT_TYPE_TARGET')
        local snd_effect = h.const(rt, 'SOUND_TYPE_EFFECT')
        local snd_loop = h.const(rt, 'SOUND_TYPE_EFFECT_LOOPED')
        local world = rt.ctx.game.world
        world.ability_effects = {
            ['AHbz'] = { [caster] = { [0] = 'caster.mdl' } },
            [fourcc('A000')] = { [target] = { [1] = 'target.mdl' } },
        }
        world.ability_sounds = {
            ['AHbz'] = { [snd_effect] = 'effect.wav' },
            [fourcc('A000')] = { [snd_loop] = 'loop.wav' },
        }
        run(rt, [[
            TEST.e1 = jass.GetAbilityEffect('AHbz', EFFECT_TYPE_CASTER, 0)
            TEST.e1_id = jass.GetAbilityEffectById(fourCC('AHbz'), EFFECT_TYPE_CASTER, 0)
            TEST.e2 = jass.GetAbilityEffect('A000', EFFECT_TYPE_TARGET, 1)
            TEST.e2_id = jass.GetAbilityEffectById(fourCC('A000'), EFFECT_TYPE_TARGET, 1)
            TEST.e_absent = jass.GetAbilityEffect('AHbz', EFFECT_TYPE_TARGET, 0)
            TEST.e_index = jass.GetAbilityEffect('AHbz', EFFECT_TYPE_CASTER, 9)
            TEST.s1 = jass.GetAbilitySound('AHbz', SOUND_TYPE_EFFECT)
            TEST.s1_id = jass.GetAbilitySoundById(fourCC('AHbz'), SOUND_TYPE_EFFECT)
            TEST.s2 = jass.GetAbilitySound('A000', SOUND_TYPE_EFFECT_LOOPED)
            TEST.s_absent = jass.GetAbilitySound('A000', SOUND_TYPE_EFFECT)
        ]])
        local t2 = rawget(_G, 'TEST')
        h.eq(t2.e1, 'caster.mdl')
        h.eq(t2.e1_id, 'caster.mdl', '字符串注入键应能被 ById 找到')
        h.eq(t2.e2, 'target.mdl', '整数注入键应能被字符串参数找到')
        h.eq(t2.e2_id, 'target.mdl')
        h.eq(t2.e_absent, '')
        h.eq(t2.e_index, '')
        h.eq(t2.s1, 'effect.wav')
        h.eq(t2.s1_id, 'effect.wav')
        h.eq(t2.s2, 'loop.wav')
        h.eq(t2.s_absent, '')
        h.eq(#rt.ctx.errors.list, 0)
    end)

    -----------------------------------------------------------------------
    -- 参数校验
    -----------------------------------------------------------------------
    h.test('世界扩展: 参数类型校验（句柄/数值/字符串/布尔）与已销毁句柄', function()
        local rt = h.runtime()
        local common = rt.api.modules['jass.common']
        local player = rt.ctx:player(0)

        h.throws(function() common.AddItemToStock(nil, 1, 1, 1) end, 'AddItemToStock')
        h.throws(function() common.AddItemToStock(player, 1, 1, 1) end, 'AddItemToStock')
        h.throws(function() common.AddItemToStock({}, 1, 1, 1) end, 'AddItemToStock')
        h.throws(function() common.AddItemToAllStock('bad', 1, 1) end, 'AddItemToAllStock')
        h.throws(function() common.RemoveUnitFromStock(player, 1) end, 'RemoveUnitFromStock')
        h.throws(function() common.SetAllItemTypeSlots({}) end, 'SetAllItemTypeSlots')
        h.throws(function() common.SetAllUnitTypeSlots('x') end, 'SetAllUnitTypeSlots')

        h.throws(function() common.SetBlight(nil, 0, 0, 0, true) end, 'SetBlight')
        h.throws(function() common.SetBlight(player, 'bad', 0, 0, true) end, 'SetBlight')
        h.throws(function() common.SetBlightLoc(player, nil, 10, true) end, 'SetBlightLoc')
        h.throws(function() common.SetBlightRect(player, nil, true) end, 'SetBlightRect')
        h.throws(function() common.IsPointBlighted({}, 0) end, 'IsPointBlighted')
        h.throws(function() common.SetTerrainPathable(0, 0, {}, true) end, 'SetTerrainPathable')
        h.throws(function() common.IsTerrainPathable({}, 0, 0) end, 'IsTerrainPathable')
        h.throws(function() common.SetTerrainType(0, 0, 0, 0, 0, {}) end, 'SetTerrainType')
        h.throws(function() common.GetTerrainType({}, 0) end, 'GetTerrainType')
        h.throws(function() common.GetTerrainVariance(0, {}) end, 'GetTerrainVariance')

        h.throws(function() common.TerrainDeformCrater(0, 0, 0, 0, 'bad', false) end,
            'TerrainDeformCrater')
        h.throws(function() common.TerrainDeformRipple(0, 0, 0, 0, 0, 1, 1, 1, 0.5, 'x') end,
            'TerrainDeformRipple')
        h.throws(function() common.TerrainDeformRandom(0, 0, 0, 0, 0, {}, 0) end,
            'TerrainDeformRandom')
        h.throws(function() common.TerrainDeformWave(0, 0, 0, 0, 0, 0, 0, 0, {}, 1) end,
            'TerrainDeformWave')
        h.throws(function() common.TerrainDeformStop(nil, 0) end, 'TerrainDeformStop')

        h.throws(function() common.SetDoodadAnimation(0, 0, 0, 0, true, {}, false) end,
            'SetDoodadAnimation')
        h.throws(function() common.SetDoodadAnimationRect(nil, 0, 'x', false) end,
            'SetDoodadAnimationRect')
        h.throws(function() common.SetFogStateRect(player, 4, nil, false) end, 'SetFogStateRect')
        h.throws(function() common.SetFogStateRadius(player, 4, 0, 0, 0, 'x') end,
            'SetFogStateRadius')

        h.throws(function() common.SetTerrainFogEx('x', 0, 0, 0, 0, 0, 0) end, 'SetTerrainFogEx')
        h.throws(function() common.SetTerrainFog(0, 0, 0, 0, {}) end, 'SetTerrainFog')
        h.throws(function() common.SetUnitFog(0, 0, 0, 0, {}) end, 'SetUnitFog')
        h.throws(function() common.SetSkyModel({}) end, 'SetSkyModel')
        h.throws(function() common.SetDayNightModels({}, 'x') end, 'SetDayNightModels')
        h.throws(function() common.SetIntroShotModel({}) end, 'SetIntroShotModel')
        h.throws(function() common.SetWaterBaseColor({}, 0, 0, 0) end, 'SetWaterBaseColor')
        h.throws(function() common.SetWaterDeforms('x') end, 'SetWaterDeforms')

        h.throws(function() common.CameraSetSourceNoiseEx(0, 0, 'x') end, 'CameraSetSourceNoiseEx')
        h.throws(function() common.CameraSetTargetNoiseEx(0, 0, 'x') end, 'CameraSetTargetNoiseEx')
        h.throws(function() common.SetCreepCampFilterState(5) end, 'SetCreepCampFilterState')
        h.throws(function() common.SetCreatureDensity({}) end, 'SetCreatureDensity')
        h.throws(function() common.SetResourceDensity({}) end, 'SetResourceDensity')
        h.throws(function() common.VolumeGroupSetVolume({}, 1) end, 'VolumeGroupSetVolume')

        h.throws(function() common.Preload({}) end, 'Preload')
        h.throws(function() common.PreloadEnd({}) end, 'PreloadEnd')
        h.throws(function() common.Preloader({}) end, 'Preloader')
        h.throws(function() common.ChooseRandomCreep({}) end, 'ChooseRandomCreep')
        h.throws(function() common.ChooseRandomItemEx('x', 1) end, 'ChooseRandomItemEx')
        h.throws(function() common.GetAbilityEffectById('bad', 0, 0) end, 'GetAbilityEffectById')
        h.throws(function() common.GetAbilitySound({}, 0) end, 'GetAbilitySound')

        -- 已销毁的句柄应报错（不要把 use_after_destroy 静默吞掉）
        local loc = common.Location(0, 0)
        common.RemoveLocation(loc)
        h.throws(function() common.SetBlightLoc(player, loc, 10, true) end, 'SetBlightLoc')
        local rect = common.Rect(0, 0, 10, 10)
        common.RemoveRect(rect)
        h.throws(function() common.SetFogStateRect(player, 4, rect, false) end, 'SetFogStateRect')
    end)

    -----------------------------------------------------------------------
    -- 汇总冒烟：常见调用组合 0 错误 / 0 stub / 0 泄漏
    -----------------------------------------------------------------------
    h.test('世界扩展: 代表性整段脚本 0 错误、0 stub、0 泄漏', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        run(rt, [[
            jass.SetBlight(jass.Player(0), 0, 0, 100, true)
            jass.SetTerrainType(0, 0, fourCC('Ldrt'), 0, 1, 1)
            jass.SetTerrainPathable(0, 0, PATHING_TYPE_WALKABILITY, false)
            jass.SetCreatureDensity(MAP_DENSITY_HEAVY)
            jass.SetResourceDensity(MAP_DENSITY_LIGHT)
            jass.SetCreepCampFilterState(false)
            jass.SetAllyColorFilterState(1)
            jass.VolumeGroupSetVolume(SOUND_VOLUMEGROUP_MUSIC, 0.5)
            jass.SetFogStateRadius(jass.Player(0), FOG_OF_WAR_VISIBLE, 0, 0, 100, true)
            jass.SetDoodadAnimation(0, 0, 100, fourCC('D000'), false, 'stand', false)
            jass.SetTerrainFogEx(0, 0, 1000, 0.5, 1, 1, 1)
            jass.SetWaterBaseColor(255, 255, 255, 255)
            jass.SetWaterDeforms(true)
            jass.SetSkyModel('sky.mdl')
            jass.SetDayNightModels('t.mdl', 'u.mdl')
            jass.SetIntroShotModel('i.mdl')
            jass.CameraSetSourceNoise(1, 2)
            jass.CameraSetTargetNoiseEx(3, 4, true)
            local r = jass.Rect(0, 0, 10, 10)
            jass.SetFogStateRect(jass.Player(1), FOG_OF_WAR_FOGGED, r, false)
            jass.RemoveRect(r)
            jass.PreloadGenStart()
            jass.Preload('x.mdx')
            jass.PreloadGenEnd('out.txt')
            jass.PreloadStart()
            jass.PreloadEnd(1.0)
        ]])
        h.eq(rt.api.stub_calls, 0, '整段脚本不应落到通用层')
        h.eq(#rt.ctx.errors.list, 0)
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '这些接口不应创建未清理的句柄')
    end)
end

return define
