-- tests/test_game.lua — 玩家 / 联盟 / 镜头 / 迷雾
local function define(h)
    h.test('玩家: 名称/颜色/队伍/状态', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local p = jass.Player(2)
            TEST.name = jass.GetPlayerName(p)
            TEST.id = jass.GetPlayerId(p)
            jass.SetPlayerName(p, '测试玩家')
            TEST.name2 = jass.GetPlayerName(p)
            jass.SetPlayerColor(p, jass.ConvertPlayerColor(5))
            TEST.color = jass.GetPlayerColor(p)
            jass.SetPlayerTeam(p, 3)
            TEST.team = jass.GetPlayerTeam(p)
            jass.SetPlayerState(p, PLAYER_STATE_RESOURCE_GOLD, 1234)
            TEST.gold = jass.GetPlayerState(p, PLAYER_STATE_RESOURCE_GOLD)
            TEST.lumber = jass.GetPlayerState(p, PLAYER_STATE_RESOURCE_LUMBER)
            TEST.slot = jass.GetPlayerSlotState(p)
            TEST.localplayer = jass.GetLocalPlayer()
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.id, 2)
        h.eq(t.name2, '测试玩家')
        h.eq(t.color, 5)
        h.eq(t.team, 3)
        h.eq(t.gold, 1234)
        h.eq(t.lumber, 500)
        h.truthy(t.localplayer)
    end)

    h.test('玩家: 联盟状态', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local a, b = jass.Player(0), jass.Player(1)
            jass.SetPlayerAlliance(a, b, ALLIANCE_PASSIVE, true)
            TEST.alliance = jass.GetPlayerAlliance(a, b, ALLIANCE_PASSIVE)
            TEST.reverse = jass.GetPlayerAlliance(b, a, ALLIANCE_PASSIVE)
        ]])
        h.truthy(rawget(_G, 'TEST').alliance)
        h.falsy(rawget(_G, 'TEST').reverse)
    end)

    h.test('玩家: 控制器/槽位默认值是 common.j 枚举值，不是内部编号', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local function player(index) return rt.ctx:player(index) end
        -- 默认 4 个在线用户：0..3 USER；4..11 为电脑；12..15 为中立
        h.eq(C.GetPlayerController(player(0)), C.MAP_CONTROL_USER, '在线玩家 controller')
        h.eq(C.GetPlayerSlotState(player(0)), C.PLAYER_SLOT_STATE_PLAYING, '在线玩家 slot_state')
        h.eq(C.GetPlayerController(player(4)), C.MAP_CONTROL_COMPUTER, '电脑玩家 controller')
        h.eq(C.GetPlayerSlotState(player(4)), C.PLAYER_SLOT_STATE_PLAYING, '电脑玩家 slot_state')
        h.eq(C.GetPlayerController(player(12)), C.MAP_CONTROL_NEUTRAL, '中立玩家 controller')
        -- 离开要能和初始 PLAYING 区分开（LEFT=2）
        rt:run_source([[jass.RemovePlayer(jass.Player(0), PLAYER_GAME_RESULT_DEFEAT)]])
        h.eq(C.GetPlayerSlotState(player(0)), C.PLAYER_SLOT_STATE_LEFT, '离开后 slot_state')
        h.eq(C.GetPlayerController(player(0)), C.MAP_CONTROL_USER, '离开不改变 controller')
    end)

    h.test('玩家: 单位数量统计', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local p = sim.player(0)
            sim.ctx:create_unit(p, fourCC('hfoo'), 0, 0, 270)
            sim.ctx:create_unit(p, fourCC('hfoo'), 50, 0, 270)
            sim.ctx:create_unit(sim.player(1), fourCC('hfoo'), 100, 0, 270)
            TEST.count = jass.GetPlayerUnitCount(p, true)
            TEST.typed = jass.GetPlayerTypedUnitCount(p, 'hfoo', true, true)
            TEST.other = jass.GetPlayerUnitCount(sim.player(1), true)
        ]])
        h.eq(rawget(_G, 'TEST').count, 2)
        h.eq(rawget(_G, 'TEST').typed, 2)
        h.eq(rawget(_G, 'TEST').other, 1)
    end)

    h.test('玩家: 科技计数', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local p = jass.Player(0)
            local tech = fourCC('Rhme')
            jass.SetPlayerTechResearched(p, tech, 2)
            TEST.researched = jass.GetPlayerTechResearched(p, tech, true)
            TEST.count = jass.GetPlayerTechCount(p, tech, true)
            jass.AddPlayerTechResearched(p, tech, 1)
            TEST.count2 = jass.GetPlayerTechCount(p, tech, true)
            jass.SetPlayerTechMaxAllowed(p, tech, 5)
            TEST.max = jass.GetPlayerTechMaxAllowed(p, tech)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.researched)
        h.eq(t.max, 5)
        h.truthy(t.count2 >= 2)
    end)

    h.test('镜头: 位置与字段', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            jass.SetCameraPosition(100, 200)
            jass.PanCameraToTimed(300, 400, 1.0)
            TEST.x = jass.GetCameraTargetPositionX()
            TEST.y = jass.GetCameraTargetPositionY()
            jass.SetCameraField(CAMERA_FIELD_FARZ, 6000, 0)
            TEST.farz = jass.GetCameraField(CAMERA_FIELD_FARZ)
            local setup = jass.CreateCameraSetup()
            jass.CameraSetupSetDestPosition(setup, 10, 20, 0)
            TEST.setup_x = jass.CameraSetupGetDestPositionX(setup)
            jass.CameraSetupApply(setup, 0)
            TEST.after_apply = jass.GetCameraTargetPositionX()
            TEST.setup = setup
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.x, 300)
        h.eq(t.y, 400)
        h.eq(t.farz, 6000)
        h.eq(t.setup_x, 10)
        h.eq(t.after_apply, 10)
        rt:run_source([[jass.RemoveCameraSetup(TEST.setup)]])
    end)

    h.test('视野/迷雾/选择接口不崩溃', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            jass.FogEnable(true)
            jass.FogMaskEnable(true)
            TEST.fog = jass.IsFogEnabled()
            TEST.mask = jass.IsFogMaskEnabled()
            local unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            jass.SelectUnit(unit, true)
            TEST.selected = jass.GetSelectedUnit() == unit
            jass.ClearSelection()
            TEST.after_clear = jass.GetSelectedUnit()
            TEST.unit = unit
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.fog)
        h.truthy(t.mask)
        h.truthy(t.selected)
        h.eq(t.after_clear, nil)
        rt:run_source([[sim.ctx.handle:destroy(TEST.unit)]])
    end)
end

return define
