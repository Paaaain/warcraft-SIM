-- tests/test_common_meta_ext.lua — 地图 / 战役 / 玩家元数据 / 开始位置 / AI / 版本作弊 / UI 存档
--
-- 这些 native 在本地都是“状态建模”：断言既有通过 jass 全局函数读回的值，
-- 也有少量直接检查 ctx.game.meta / campaign / start_locations / ai 的建模字段。
local META_FUNCTIONS = {
    'CachePlayerHeroData', 'ChangeLevel', 'Cheat', 'CommandAI', 'CopySaveGame',
    'CreateDefeatCondition', 'CripplePlayer', 'DefeatConditionSetDescription',
    'DefineStartLocation', 'DefineStartLocationLoc', 'DestroyDefeatCondition',
    'DisableRestartMission', 'DoNotSaveReplay', 'EnableOcclusion', 'EnableUserControl',
    'EnableUserUI', 'ForceCampaignSelectScreen', 'ForceUICancel', 'ForceUIKey',
    'GetAIDifficulty', 'GetCustomCampaignButtonVisible', 'GetDefaultDifficulty',
    'GetPlayers', 'GetSaveBasicFilename', 'GetStartLocPrio', 'GetStartLocPrioSlot',
    'GetStartLocationLoc', 'GetStartLocationX', 'GetStartLocationY', 'GetTeams',
    'GetTournamentFinishNowPlayer', 'GetTournamentFinishNowRule', 'IsMapFlagSet',
    'IsNoDefeatCheat', 'IsNoVictoryCheat', 'IsPlayerAlly', 'IsPlayerEnemy',
    'IsPlayerObserver', 'IsPlayerRacePrefSet', 'IsUnitInForce', 'PauseCompAI',
    'RemovePlayer', 'RemoveSaveDirectory', 'RenameSaveDirectory',
    'SetCampaignAvailable', 'SetCampaignMenuRace', 'SetCampaignMenuRaceEx',
    'SetCustomCampaignButtonVisible', 'SetDefaultDifficulty', 'SetMapDescription',
    'SetMapFlag', 'SetMapName', 'SetMissionAvailable', 'SetPlayerRaceSelectable',
    'SetPlayerTaxRate', 'SetPlayerUnitsOwner', 'SetReservedLocalHeroButtons',
    'SetStartLocPrio', 'SetStartLocPrioCount', 'SetTutorialCleared', 'ShowInterface',
    'StartCampaignAI', 'StartMeleeAI', 'VersionCompatible', 'VersionGet', 'VersionSupported',
}

local function define(h)
    -------------------------------------------------------------------
    -- 注册完整性
    -------------------------------------------------------------------
    h.test('元数据: 66 个 jass.common 函数全部注册实现', function()
        local rt = h.runtime()
        local missing = {}
        for _, name in ipairs(META_FUNCTIONS) do
            if not rt.api:impl_of('jass.common', name) then missing[#missing + 1] = name end
        end
        h.eq(#missing, 0, '未实现的函数: ' .. table.concat(missing, ', '))
    end)

    -------------------------------------------------------------------
    -- 地图 / 战役元数据
    -------------------------------------------------------------------
    h.test('元数据: 地图名称/描述/地图标志/教学/重开/录像', function()
        local rt = h.runtime({ map_name = '自定地图' })
        local ok = rt:run_source([[
            TEST = {}
            jass.IsMapFlagSet(MAP_LOCK_SPEED)   -- 触发 meta 懒初始化
            TEST.default_name = sim.ctx.game.meta.map_name
            TEST.default_flag = jass.IsMapFlagSet(MAP_LOCK_SPEED)
            jass.SetMapName('测试地图')
            TEST.mapname = MAPNAME
            TEST.safemapname = SAFEMAPNAME
            jass.SetMapDescription('一张测试地图')
            jass.SetMapFlag(MAP_LOCK_SPEED, true)
            jass.SetMapFlag(MAP_LOCK_ALLIANCE_CHANGES, false)
            TEST.flag_on = jass.IsMapFlagSet(MAP_LOCK_SPEED)
            TEST.flag_off = jass.IsMapFlagSet(MAP_LOCK_ALLIANCE_CHANGES)
            TEST.flag_unset = jass.IsMapFlagSet(MAP_FIXED_COLORS)
            jass.SetTutorialCleared(true)
            jass.DisableRestartMission(true)
            jass.DoNotSaveReplay()
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.default_name, '自定地图')
        h.falsy(t.default_flag, '默认地图标志')
        h.eq(t.mapname, '测试地图', 'SetMapName 同步 MAPNAME')
        h.eq(t.safemapname, (('测试地图'):gsub('[^%w_]', '_')), 'SetMapName 同步 SAFEMAPNAME')
        h.eq(t.flag_on, true)
        h.eq(t.flag_off, false)
        h.eq(t.flag_unset, false)
        local m = rt.ctx.game.meta
        h.eq(m.map_name, '测试地图')
        h.eq(m.map_description, '一张测试地图')
        h.truthy(m.tutorial_cleared)
        h.truthy(m.disable_restart_mission)
        h.truthy(m.do_not_save_replay)
        h.near(m.do_not_save_replay_at, 0.0)
    end)

    h.test('元数据: 战役可用性/任务/自定义按钮/菜单种族', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            TEST.button_default = jass.GetCustomCampaignButtonVisible(0)
            jass.SetCampaignAvailable(1, true)
            jass.SetCampaignAvailable(2, false)
            jass.SetMissionAvailable(1, 3, true)
            jass.SetMissionAvailable(1, 4, false)
            jass.SetCustomCampaignButtonVisible(3, true)
            jass.SetCustomCampaignButtonVisible(4, false)
            TEST.button_on = jass.GetCustomCampaignButtonVisible(3)
            TEST.button_off = jass.GetCustomCampaignButtonVisible(4)
            TEST.button_other = jass.GetCustomCampaignButtonVisible(9)
            jass.SetCampaignMenuRace(RACE_ORC)
            jass.SetCampaignMenuRaceEx(3)
            jass.ForceCampaignSelectScreen()
            jass.ForceCampaignSelectScreen()
            TEST.log_count = #sim.logs()
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.falsy(t.button_default, '自定义战役按钮默认不可见')
        h.truthy(t.button_on)
        h.falsy(t.button_off)
        h.falsy(t.button_other)
        local c = rt.ctx.game.campaign
        h.eq(c.available[1], true)
        h.eq(c.available[2], false)
        h.eq(c.missions[1][3], true)
        h.eq(c.missions[1][4], false)
        h.eq(c.menu_race, h.const(rt, 'RACE_ORC'))
        h.eq(c.menu_race_ex, 3)
        h.truthy(c.force_select_screen)
        h.eq(c.force_select_count, 2)
        h.eq(t.log_count, 2)
        h.near(c.force_select_at, 0.0)
    end)

    h.test('元数据: ChangeLevel 只记录请求并写日志，不真的换图', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            jass.ChangeLevel('Chapters/Human01.w3x', true)
            jass.ChangeLevel('Chapters/Human02.w3x', false)
            TEST.log = sim.logs()[#sim.logs()].text
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local m = rt.ctx.game.meta
        h.eq(m.change_level.map, 'Chapters/Human02.w3x')
        h.eq(m.change_level.do_score_screen, false)
        h.eq(m.change_level.sequence, 2)
        h.eq(#m.change_levels, 2)
        h.eq(m.change_levels[1].map, 'Chapters/Human01.w3x')
        h.eq(m.change_levels[1].do_score_screen, true)
        h.match(rawget(_G, 'TEST').log, 'ChangeLevel')
        h.match(rawget(_G, 'TEST').log, 'Human02')
        h.truthy(rt.ctx.game.map_load_requested == nil, '不调用真实换图')
    end)

    -------------------------------------------------------------------
    -- 开始位置 / 优先级
    -------------------------------------------------------------------
    h.test('开始位置: 未定义默认网格、Define/DefineLoc 与 location 生命周期', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            TEST.x0, TEST.y0 = jass.GetStartLocationX(0), jass.GetStartLocationY(0)
            TEST.x5, TEST.y5 = jass.GetStartLocationX(5), jass.GetStartLocationY(5)
            local loc = jass.GetStartLocationLoc(0)
            TEST.locx, TEST.locy = GetLocationX(loc), GetLocationY(loc)
            RemoveLocation(loc)
            jass.DefineStartLocation(2, 123.5, -456.25)
            TEST.x2, TEST.y2 = jass.GetStartLocationX(2), jass.GetStartLocationY(2)
            local l = Location(10.0, 20.0)
            jass.DefineStartLocationLoc(3, l)
            RemoveLocation(l)
            TEST.x3, TEST.y3 = jass.GetStartLocationX(3), jass.GetStartLocationY(3)
            TEST.bj_x3 = GetPlayerStartLocationX(Player(3))
            TEST.bj_y3 = GetPlayerStartLocationY(Player(3))
            local l3 = GetPlayerStartLocationLoc(Player(3))
            TEST.bj_locx, TEST.bj_locy = GetLocationX(l3), GetLocationY(l3)
            RemoveLocation(l3)
            TEST.inner_x = 0
            local rep = sim.leakcheck(function()
                local a = jass.GetStartLocationLoc(2)
                TEST.inner_x = GetLocationX(a)
                jass.RemoveLocation(a)
            end)
            TEST.leak = rep.leak_count
            TEST.synth = rep.synthetic_count
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.near(t.x0, -3072.0, 1e-6, '未定义起点 x(0)')
        h.near(t.y0, -3072.0, 1e-6, '未定义起点 y(0)')
        h.near(t.x5, -3072.0 + 1 * 2048.0, 1e-6, '未定义起点 x(5)')
        h.near(t.y5, -3072.0 + 1 * 2048.0, 1e-6, '未定义起点 y(5)')
        h.near(t.locx, -3072.0, 1e-6, 'GetStartLocationLoc x')
        h.near(t.locy, -3072.0, 1e-6, 'GetStartLocationLoc y')
        h.near(t.x2, 123.5, 1e-6, 'DefineStartLocation x')
        h.near(t.y2, -456.25, 1e-6, 'DefineStartLocation y')
        h.near(t.x3, 10.0, 1e-6, 'DefineStartLocationLoc x')
        h.near(t.y3, 20.0, 1e-6, 'DefineStartLocationLoc y')
        h.near(t.bj_x3, 10.0, 1e-6, 'GetPlayerStartLocationX 读 Defined 起点')
        h.near(t.bj_y3, 20.0, 1e-6, 'GetPlayerStartLocationY 读 Defined 起点')
        h.near(t.bj_locx, 10.0, 1e-6, 'GetPlayerStartLocationLoc x')
        h.near(t.bj_locy, 20.0, 1e-6, 'GetPlayerStartLocationLoc y')
        h.near(t.inner_x, 123.5, 1e-6, '新 location 句柄读到 Defined 起点')
        h.eq(t.leak, 0, 'GetStartLocationLoc 的 location 销毁后不应泄漏')
        h.eq(t.synth, 0, '不应走自动占位对象')
    end)

    h.test('开始位置: 优先级槽位往返、越界默认与自动扩展', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            TEST.default_prio = jass.GetStartLocPrio(0, 0)
            TEST.default_slot = jass.GetStartLocPrioSlot(0, 0)
            jass.SetStartLocPrioCount(0, 2)
            jass.SetStartLocPrio(0, 0, 1, MAP_LOC_PRIO_HIGH)
            jass.SetStartLocPrio(0, 1, 2, MAP_LOC_PRIO_LOW)
            TEST.slot0 = jass.GetStartLocPrioSlot(0, 0)
            TEST.prio0 = jass.GetStartLocPrio(0, 0)
            TEST.slot1 = jass.GetStartLocPrioSlot(0, 1)
            TEST.prio1 = jass.GetStartLocPrio(0, 1)
            TEST.slot_oob = jass.GetStartLocPrioSlot(0, 2)
            TEST.prio_oob = jass.GetStartLocPrio(0, 2)
            TEST.slot_neg = jass.GetStartLocPrioSlot(0, -1)
            TEST.prio_neg = jass.GetStartLocPrio(0, -1)
            jass.SetStartLocPrioCount(0, 1)
            TEST.slot_shrunk = jass.GetStartLocPrioSlot(0, 1)
            TEST.prio_shrunk = jass.GetStartLocPrio(0, 1)
            TEST.slot_kept = jass.GetStartLocPrioSlot(0, 0)
            -- 未先调用 SetStartLocPrioCount 时自动把槽位数扩到 slot + 1
            jass.SetStartLocPrio(4, 1, 7, MAP_LOC_PRIO_LOW)
            TEST.autoslot = jass.GetStartLocPrioSlot(4, 1)
            TEST.autoprio = jass.GetStartLocPrio(4, 1)
            TEST.autocount = sim.ctx.game.start_locations.prio_count[4]
            TEST.autoslot0 = jass.GetStartLocPrioSlot(4, 0)
            TEST.autoprio0 = jass.GetStartLocPrio(4, 0)
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.default_prio, h.const(rt, 'MAP_LOC_PRIO_NOT'), '默认优先级')
        h.eq(t.default_slot, -1, '默认槽位为 -1')
        h.eq(t.slot0, 1)
        h.eq(t.prio0, h.const(rt, 'MAP_LOC_PRIO_HIGH'))
        h.eq(t.slot1, 2)
        h.eq(t.prio1, h.const(rt, 'MAP_LOC_PRIO_LOW'))
        h.eq(t.slot_oob, -1)
        h.eq(t.prio_oob, h.const(rt, 'MAP_LOC_PRIO_NOT'))
        h.eq(t.slot_neg, -1)
        h.eq(t.prio_neg, h.const(rt, 'MAP_LOC_PRIO_NOT'))
        h.eq(t.slot_shrunk, -1, '缩小槽位数后越界项失效')
        h.eq(t.prio_shrunk, h.const(rt, 'MAP_LOC_PRIO_NOT'))
        h.eq(t.slot_kept, 1, '未越界槽位保留')
        h.eq(t.autoslot, 7)
        h.eq(t.autoprio, h.const(rt, 'MAP_LOC_PRIO_LOW'))
        h.eq(t.autocount, 2)
        h.eq(t.autoslot0, -1)
        h.eq(t.autoprio0, h.const(rt, 'MAP_LOC_PRIO_NOT'))
    end)

    -------------------------------------------------------------------
    -- DefeatCondition
    -------------------------------------------------------------------
    h.test('DefeatCondition: 创建/描述/销毁与 transient 泄漏分类', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local c = jass.CreateDefeatCondition()
            TEST.type = sim.ctx.handle:type_of(c)
            TEST.desc_default = sim.ctx.handle:rec_of(c).state.description
            jass.DefeatConditionSetDescription(c, '主城被摧毁')
            TEST.desc = sim.ctx.handle:rec_of(c).state.description
            TEST.valid_before = sim.ctx.handle:is_valid(c)
            jass.DestroyDefeatCondition(c)
            TEST.valid_after = sim.ctx.handle:is_valid(c)
            TEST.use_after_destroy = not pcall(function()
                jass.DefeatConditionSetDescription(c, 'x')
            end)

            local clean = sim.leakcheck(function()
                local d = jass.CreateDefeatCondition()
                jass.DefeatConditionSetDescription(d, 'ok')
                jass.DestroyDefeatCondition(d)
                TEST.inner_leak_after_destroy = sim.ctx.handle.counts.defeatcondition or 0
            end)
            TEST.clean_leak = clean.leak_count
            TEST.clean_synth = clean.synthetic_count
            local leaky = sim.leakcheck(function()
                TEST.leaked = jass.CreateDefeatCondition()
            end)
            TEST.leaky_leak = leaky.leak_count
            TEST.leaky_type = leaky.leaks[1] and leaky.leaks[1].type or ''
            TEST.leaky_synth = leaky.synthetic_count
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.type, 'defeatcondition')
        h.eq(t.desc_default, '')
        h.eq(t.desc, '主城被摧毁')
        h.truthy(t.valid_before)
        h.falsy(t.valid_after)
        h.truthy(t.use_after_destroy, '销毁后再用应报错')
        h.eq(t.clean_leak, 0, '创建后销毁不应泄漏')
        h.eq(t.clean_synth, 0, '不应走自动占位对象')
        h.eq(t.leaky_leak, 1, '未销毁的 defeatcondition 应计为泄漏')
        h.eq(t.leaky_type, 'defeatcondition')
        h.eq(t.leaky_synth, 0, '未销毁的也必须是真实 transient 句柄而非合成对象')
        h.eq(t.inner_leak_after_destroy, 0)
        -- 清理故意保留的句柄
        local ok2 = rt:run_source([[jass.DestroyDefeatCondition(TEST.leaked)]])
        h.truthy(ok2, '清理泄漏句柄: ' .. h.errors_text(rt))
        h.truthy(rt.ctx.handle:is_destroyed(t.leaked))
        h.eq(rt.ctx.handle.counts.defeatcondition or 0, 0, 'defeatcondition 计数归零')
    end)

    -------------------------------------------------------------------
    -- 玩家关系 / 观察者 / 种族偏好
    -------------------------------------------------------------------
    h.test('玩家: IsPlayerAlly/IsPlayerEnemy 与 alliance/team 及 ForceEnum 一致', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p0, p1, p4 = Player(0), Player(1), Player(4)
            TEST.self_ally = jass.IsPlayerAlly(p0, p0)
            TEST.self_enemy = jass.IsPlayerEnemy(p0, p0)
            TEST.same_team_ally = jass.IsPlayerAlly(p0, p1)
            TEST.same_team_enemy = jass.IsPlayerEnemy(p0, p1)
            TEST.diff_team_ally = jass.IsPlayerAlly(p0, p4)
            TEST.diff_team_enemy = jass.IsPlayerEnemy(p0, p4)
            jass.SetPlayerAlliance(p0, p4, ALLIANCE_PASSIVE, true)
            TEST.allied = jass.IsPlayerAlly(p0, p4)
            TEST.allied_enemy = jass.IsPlayerEnemy(p0, p4)
            jass.SetPlayerAlliance(p0, p4, ALLIANCE_PASSIVE, false)
            TEST.cleared_ally = jass.IsPlayerAlly(p0, p4)
            jass.SetPlayerTeam(p4, 0)
            TEST.team_ally = jass.IsPlayerAlly(p0, p4)
            jass.SetPlayerTeam(p4, 1)
            -- 与 ForceEnumAllies/ForceEnumEnemies（common_game 的 is_ally）逐玩家比对
            local fa, fe = CreateForce(), CreateForce()
            ForceEnumAllies(fa, p0, nil)
            ForceEnumEnemies(fe, p0, nil)
            TEST.consistent = true
            for i = 0, 15 do
                local p = Player(i)
                if jass.IsPlayerInForce(p, fa) ~= jass.IsPlayerAlly(p0, p)
                    or jass.IsPlayerInForce(p, fe) ~= jass.IsPlayerEnemy(p0, p) then
                    TEST.consistent = false
                    TEST.bad_index = i
                end
            end
            DestroyForce(fa)
            DestroyForce(fe)
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.truthy(t.self_ally)
        h.falsy(t.self_enemy)
        h.truthy(t.same_team_ally)
        h.falsy(t.same_team_enemy)
        h.falsy(t.diff_team_ally)
        h.truthy(t.diff_team_enemy)
        h.truthy(t.allied)
        h.falsy(t.allied_enemy)
        h.falsy(t.cleared_ally)
        h.truthy(t.team_ally)
        h.truthy(t.consistent, 'IsPlayerAlly/Enemy 与 ForceEnum 结果逐玩家一致')
        h.eq(t.bad_index, nil)
    end)

    h.test('玩家: observer 状态、种族偏好位掩码与种族可选性', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p = Player(0)
            TEST.observer_default = jass.IsPlayerObserver(p)
            jass.SetPlayerState(p, PLAYER_STATE_OBSERVER, 1)
            TEST.observer_on = jass.IsPlayerObserver(p)
            jass.SetPlayerState(p, PLAYER_STATE_OBSERVER, 0)
            TEST.observer_off = jass.IsPlayerObserver(p)
            jass.SetPlayerState(p, PLAYER_STATE_OBSERVER_ON_DEATH, 1)
            TEST.observer_death_on = jass.IsPlayerObserver(p)
            jass.SetPlayerState(p, PLAYER_STATE_OBSERVER_ON_DEATH, 0)

            TEST.human_default = jass.IsPlayerRacePrefSet(p, RACE_PREF_HUMAN)
            TEST.orc_default = jass.IsPlayerRacePrefSet(p, RACE_PREF_ORC)
            jass.SetPlayerRacePreference(p, RACE_PREF_ORC)
            TEST.orc_on = jass.IsPlayerRacePrefSet(p, RACE_PREF_ORC)
            TEST.human_off = jass.IsPlayerRacePrefSet(p, RACE_PREF_HUMAN)
            jass.SetPlayerRacePreference(p, RACE_PREF_HUMAN + RACE_PREF_ORC)
            TEST.mask_human = jass.IsPlayerRacePrefSet(p, RACE_PREF_HUMAN)
            TEST.mask_orc = jass.IsPlayerRacePrefSet(p, RACE_PREF_ORC)
            TEST.mask_undead = jass.IsPlayerRacePrefSet(p, RACE_PREF_UNDEAD)
            TEST.selectable_default = jass.IsPlayerRacePrefSet(p, RACE_PREF_USER_SELECTABLE)
            jass.SetPlayerRaceSelectable(p, false)
            TEST.selectable_off = jass.IsPlayerRacePrefSet(p, RACE_PREF_USER_SELECTABLE)
            jass.SetPlayerRaceSelectable(p, true)
            TEST.selectable_on = jass.IsPlayerRacePrefSet(p, RACE_PREF_USER_SELECTABLE)
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.falsy(t.observer_default)
        h.truthy(t.observer_on)
        h.falsy(t.observer_off)
        h.truthy(t.observer_death_on)
        h.truthy(t.human_default)
        h.falsy(t.orc_default)
        h.truthy(t.orc_on)
        h.falsy(t.human_off)
        h.truthy(t.mask_human)
        h.truthy(t.mask_orc)
        h.falsy(t.mask_undead)
        h.truthy(t.selectable_default)
        h.falsy(t.selectable_off)
        h.truthy(t.selectable_on)
    end)

    h.test('玩家: 税率方向/资源维度往返，GetPlayers/GetTeams 可设置', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p0, p1 = Player(0), Player(1)
            TEST.default_players = jass.GetPlayers()
            TEST.default_teams = jass.GetTeams()
            TEST.tax_default = jass.GetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_GOLD)
            jass.SetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_GOLD, 15)
            jass.SetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_LUMBER, 7)
            jass.SetPlayerTaxRate(p1, p0, PLAYER_STATE_RESOURCE_GOLD, 30)
            TEST.tax_gold = jass.GetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_GOLD)
            TEST.tax_lumber = jass.GetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_LUMBER)
            TEST.tax_reverse = jass.GetPlayerTaxRate(p1, p0, PLAYER_STATE_RESOURCE_GOLD)
            TEST.tax_other_resource = jass.GetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_FOOD_USED)
            jass.SetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_GOLD, 0)
            TEST.tax_zero = jass.GetPlayerTaxRate(p0, p1, PLAYER_STATE_RESOURCE_GOLD)
            jass.SetPlayers(6)
            jass.SetTeams(2)
            TEST.players = jass.GetPlayers()
            TEST.teams = jass.GetTeams()
            jass.SetPlayers(9)
            jass.SetTeams(3)
            TEST.players2 = jass.GetPlayers()
            TEST.teams2 = jass.GetTeams()
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.default_players, 12, '默认玩家数（12 个非中立槽位）')
        h.eq(t.default_teams, 3, '默认队伍数（context team 0..2）')
        h.eq(t.tax_default, 0)
        h.eq(t.tax_gold, 15)
        h.eq(t.tax_lumber, 7)
        h.eq(t.tax_reverse, 30)
        h.eq(t.tax_other_resource, 0)
        h.eq(t.tax_zero, 0)
        h.eq(t.players, 6)
        h.eq(t.teams, 2)
        h.eq(t.players2, 9)
        h.eq(t.teams2, 3)
    end)

    h.test('玩家: SetPlayerUnitsOwner 只改该玩家单位的所有者', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p0, p1 = Player(0), Player(1)
            local u0 = CreateUnit(p0, fourCC('hfoo'), 0, 0, 270)
            local u0b = CreateUnit(p0, fourCC('hfoo'), 10, 0, 270)
            local u1 = CreateUnit(p1, fourCC('hfoo'), 20, 0, 270)
            jass.SetPlayerUnitsOwner(p0, 2)
            TEST.u0_owner = jass.GetPlayerId(jass.GetOwningPlayer(u0))
            TEST.u0b_owner = jass.GetPlayerId(jass.GetOwningPlayer(u0b))
            TEST.u1_owner = jass.GetPlayerId(jass.GetOwningPlayer(u1))
            TEST.transfer = sim.ctx.game.meta.unit_owner_transfers[1]
            TEST.u0_id = GetHandleId(u0)
            RemoveUnit(u0)
            RemoveUnit(u0b)
            RemoveUnit(u1)
            TEST.unit_count = sim.ctx.handle.counts.unit or 0
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.u0_owner, 2, '玩家 0 的单位改归玩家 2')
        h.eq(t.u0b_owner, 2)
        h.eq(t.u1_owner, 1, '其他玩家单位不受影响')
        h.eq(t.transfer.from, 0)
        h.eq(t.transfer.to, 2)
        h.eq(t.transfer.moved, 2)
        h.eq(t.unit_count, 0)
    end)

    h.test('玩家: RemovePlayer 标记离开、写 gameResult、不销毁句柄', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p = Player(1)
            TEST.online_before = sim.ctx.player_by_id[1].online
            TEST.name = jass.GetPlayerName(p)
            jass.RemovePlayer(p, PLAYER_GAME_RESULT_DEFEAT)
            TEST.online_after = sim.ctx.player_by_id[1].online
            TEST.has_left = sim.ctx.player_by_id[1].has_left
            TEST.slot = jass.GetPlayerSlotState(p)
            TEST.result = jass.GetPlayerState(p, PLAYER_STATE_GAME_RESULT)
            TEST.valid = sim.ctx.handle:is_valid(p)
            TEST.name_after = jass.GetPlayerName(p)
            jass.RemovePlayer(p, PLAYER_GAME_RESULT_DEFEAT)
            TEST.left = sim.ctx.game.meta.left_players[1]
            TEST.ally_after = jass.IsPlayerAlly(Player(0), p)
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.truthy(t.online_before)
        h.eq(t.online_after, false)
        h.eq(t.has_left, true)
        h.eq(t.slot, h.const(rt, 'PLAYER_SLOT_STATE_LEFT'))
        h.eq(t.result, h.const(rt, 'PLAYER_GAME_RESULT_DEFEAT'))
        h.truthy(t.valid, 'RemovePlayer 后 player 句柄仍有效')
        h.eq(t.name, '玩家2')
        h.eq(t.name_after, '玩家2')
        h.eq(t.left.result, 1)
        h.eq(t.left.count, 2, '重复 RemovePlayer 幂等并计数')
        h.truthy(t.ally_after)
        h.eq(rt.ctx.handle.counts.player, 16, 'player 句柄数量不变')
    end)

    h.test('玩家: CripplePlayer 记录 force 列表与开关；IsUnitInForce 读 force', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p0, p1 = Player(0), Player(1)
            local f = CreateForce()
            ForceAddPlayer(f, p0)
            ForceAddPlayer(f, Player(2))
            jass.CripplePlayer(p1, f, true)
            TEST.cripple_on = sim.ctx.game.meta.crippled[1]
            TEST.cripple_state = sim.ctx.player_by_id[1].crippled
            jass.CripplePlayer(p1, f, false)
            TEST.cripple_off = sim.ctx.game.meta.crippled[1]
            TEST.cripple_state_off = sim.ctx.player_by_id[1].crippled

            local u0 = CreateUnit(p0, fourCC('hfoo'), 0, 0, 270)
            local u1 = CreateUnit(p1, fourCC('hfoo'), 10, 0, 270)
            TEST.in0 = jass.IsUnitInForce(u0, f)
            TEST.in1 = jass.IsUnitInForce(u1, f)
            ForceRemovePlayer(f, p0)
            TEST.after_remove = jass.IsUnitInForce(u0, f)
            DestroyForce(f)
            RemoveUnit(u0)
            RemoveUnit(u1)
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.truthy(t.cripple_on.flag)
        h.eq(#t.cripple_on.to_players, 2)
        h.eq(t.cripple_on.to_players[1], 0)
        h.eq(t.cripple_on.to_players[2], 2)
        h.truthy(t.cripple_state)
        h.falsy(t.cripple_off.flag)
        h.falsy(t.cripple_state_off)
        h.truthy(t.in0)
        h.falsy(t.in1)
        h.falsy(t.after_remove)
    end)

    -------------------------------------------------------------------
    -- AI 状态
    -------------------------------------------------------------------
    h.test('AI: Start/Pause/Command 状态与 GetAIDifficulty 映射/覆盖', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p = Player(1)
            TEST.default_diff = jass.GetAIDifficulty(p)
            jass.SetGameDifficulty(MAP_DIFFICULTY_EASY)
            TEST.easy_diff = jass.GetAIDifficulty(p)
            jass.SetGameDifficulty(MAP_DIFFICULTY_NORMAL)
            TEST.normal_diff = jass.GetAIDifficulty(p)
            jass.SetGameDifficulty(MAP_DIFFICULTY_HARD)
            TEST.hard_diff = jass.GetAIDifficulty(p)
            jass.SetGameDifficulty(MAP_DIFFICULTY_INSANE)
            TEST.insane_diff = jass.GetAIDifficulty(p)
            jass.SetGameDifficulty(MAP_DIFFICULTY_HARD)
            -- 没有 SetAIDifficulty native：可在 ctx.game.ai.players[pid].difficulty 里覆盖
            sim.ctx.game.ai = sim.ctx.game.ai or { players = {} }
            sim.ctx.game.ai.players = sim.ctx.game.ai.players or {}
            sim.ctx.game.ai.players[1] = { difficulty = AI_DIFFICULTY_INSANE }
            TEST.override_diff = jass.GetAIDifficulty(p)
            sim.ctx.game.ai.players[1].difficulty = nil

            jass.StartMeleeAI(p, 'Scripts\\HumanMelee.ai')
            TEST.melee_mode = sim.ctx.game.ai.players[1].mode
            TEST.melee_script = sim.ctx.game.ai.players[1].script
            jass.PauseCompAI(p, true)
            TEST.paused = sim.ctx.game.ai.players[1].paused
            jass.PauseCompAI(p, false)
            TEST.resumed = sim.ctx.game.ai.players[1].paused
            jass.CommandAI(p, 5, 42)
            jass.CommandAI(p, 6, 43)
            TEST.cmds = sim.ctx.game.ai.players[1].commands
            TEST.all_cmds = sim.ctx.game.ai.commands
            jass.StartCampaignAI(p, 'Scripts\\Human01.ai')
            TEST.campaign_mode = sim.ctx.game.ai.players[1].mode
            TEST.campaign_script = sim.ctx.game.ai.players[1].script
            TEST.history_count = #sim.ctx.game.ai.history
            TEST.last_log = sim.logs()[#sim.logs()].text
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        local newbie = h.const(rt, 'AI_DIFFICULTY_NEWBIE')
        local normal = h.const(rt, 'AI_DIFFICULTY_NORMAL')
        local insane = h.const(rt, 'AI_DIFFICULTY_INSANE')
        h.eq(t.default_diff, normal)
        h.eq(t.easy_diff, newbie)
        h.eq(t.normal_diff, normal)
        h.eq(t.hard_diff, normal)
        h.eq(t.insane_diff, insane)
        h.eq(t.override_diff, insane)
        h.eq(t.melee_mode, 'melee')
        h.eq(t.melee_script, 'Scripts\\HumanMelee.ai')
        h.eq(t.paused, true)
        h.eq(t.resumed, false)
        h.eq(#t.cmds, 2)
        h.eq(t.cmds[1].command, 5)
        h.eq(t.cmds[1].data, 42)
        h.eq(t.cmds[2].command, 6)
        h.eq(t.cmds[2].data, 43)
        h.eq(#t.all_cmds, 2)
        h.eq(t.all_cmds[2].player, 1)
        h.eq(t.campaign_mode, 'campaign')
        h.eq(t.campaign_script, 'Scripts\\Human01.ai')
        h.eq(t.history_count, 2)
        h.match(t.last_log, 'StartCampaignAI')
        h.eq(rt.ctx.game.ai.players[1].paused, false)
    end)

    -------------------------------------------------------------------
    -- 版本 / 作弊
    -------------------------------------------------------------------
    h.test('版本: 默认 1.27a → TFT，Compatible/Supported 判定稳定', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local TFT = h.const(rt, 'VERSION_FROZEN_THRONE')
        local ROC = h.const(rt, 'VERSION_REIGN_OF_CHAOS')
        h.eq(C.VersionGet(), TFT, 'War3 1.27a 应为冰封王座')
        h.eq(C.VersionCompatible(TFT), true)
        h.eq(C.VersionCompatible(ROC), true)
        h.eq(C.VersionSupported(TFT), true)
        h.eq(C.VersionSupported(ROC), true)
        h.eq(C.VersionCompatible(99), false, '未知未来版本不支持')
        h.throws(function() C.VersionCompatible('abc') end, 'VersionCompatible')
        -- 运行中改 WARVERSION 立刻生效（1.06 = 混乱之治）
        local ok = rt:run_source([[
            rawset(_G, 'WARVERSION', '1.06')
            TEST = { v = jass.VersionGet(), tft = jass.VersionCompatible(VERSION_FROZEN_THRONE) }
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        h.eq(rawget(_G, 'TEST').v, ROC)
        h.eq(rawget(_G, 'TEST').tft, false)
    end)

    h.test('版本: WARVERSION=1.05 时 VersionGet 为 RoC 且不支持 TFT', function()
        local rt = h.runtime({ war_version = '1.05' })
        local C = rt.api.modules['jass.common']
        local TFT = h.const(rt, 'VERSION_FROZEN_THRONE')
        local ROC = h.const(rt, 'VERSION_REIGN_OF_CHAOS')
        h.eq(C.VersionGet(), ROC)
        h.eq(C.VersionCompatible(TFT), false)
        h.eq(C.VersionCompatible(ROC), true)
        h.eq(C.VersionSupported(TFT), false)
        h.eq(C.VersionSupported(ROC), true)
    end)

    h.test('版本: 1.07 起视为 TFT；WARVERSION 文本别名同样识别', function()
        local rt = h.runtime({ war_version = '1.07' })
        local C = rt.api.modules['jass.common']
        h.eq(C.VersionGet(), h.const(rt, 'VERSION_FROZEN_THRONE'))
        local ok = rt:run_source([[
            TEST = {}
            rawset(_G, 'WARVERSION', 'Reign of Chaos')
            TEST.roc = jass.VersionGet()
            rawset(_G, 'WARVERSION', 'TFT')
            TEST.tft = jass.VersionGet()
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        h.eq(rawget(_G, 'TEST').roc, h.const(rt, 'VERSION_REIGN_OF_CHAOS'))
        h.eq(rawget(_G, 'TEST').tft, h.const(rt, 'VERSION_FROZEN_THRONE'))
    end)

    h.test('作弊: strengthandhonor/itvexesme 开关与常见作弊状态/资源效果', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            local p0 = Player(0)
            TEST.nodefeat_default = jass.IsNoDefeatCheat()
            TEST.novictory_default = jass.IsNoVictoryCheat()
            jass.Cheat('StrengthAndHonor')
            TEST.nodefeat_on = jass.IsNoDefeatCheat()
            jass.Cheat('strengthandhonor')
            TEST.nodefeat_off = jass.IsNoDefeatCheat()
            jass.Cheat('ItVexesMe')
            TEST.novictory_on = jass.IsNoVictoryCheat()
            jass.Cheat('itvexesme')
            TEST.novictory_off = jass.IsNoVictoryCheat()
            jass.Cheat('WhosYourDaddy')
            TEST.god_on = sim.ctx.game.meta.cheats.whosyourdaddy
            jass.Cheat('whosyourdaddy')
            TEST.god_off = sim.ctx.game.meta.cheats.whosyourdaddy
            jass.Cheat('IseeDeadPeople')
            TEST.reveal_on = sim.ctx.game.meta.cheats.iseedeadpeople
            TEST.map_revealed = sim.ctx.game.meta.cheats.iseedeadpeople ~= nil
            local gold0 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_GOLD)
            local lumber0 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_LUMBER)
            TEST.gold0, TEST.lumber0 = gold0, lumber0
            jass.Cheat('greedisgood 1000')
            TEST.gold1 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_GOLD)
            TEST.lumber1 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_LUMBER)
            jass.Cheat('keysersoze 200')
            TEST.gold2 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_GOLD)
            jass.Cheat('leafitome 300')
            TEST.lumber2 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_LUMBER)
            jass.Cheat('greedisgood')
            TEST.gold3 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_GOLD)
            TEST.lumber3 = jass.GetPlayerState(jass.GetLocalPlayer(), PLAYER_STATE_RESOURCE_LUMBER)
            TEST.amount_greed = sim.ctx.game.meta.cheat_amounts.greedisgood
            jass.Cheat('lightsout')
            TEST.tod = jass.GetTimeOfDay()
            jass.Cheat('not_a_real_cheat')
            TEST.unknown = sim.ctx.game.meta.cheats.not_a_real_cheat
            local hist = sim.ctx.game.meta.cheat_history
            TEST.hist_last = hist[#hist]
            TEST.hist_len = #hist
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.falsy(t.nodefeat_default)
        h.falsy(t.novictory_default)
        h.truthy(t.nodefeat_on)
        h.falsy(t.nodefeat_off, '重复输入 strengthandhonor 应关闭')
        h.truthy(t.novictory_on)
        h.falsy(t.novictory_off, '重复输入 itvexesme 应关闭')
        h.truthy(t.god_on)
        h.falsy(t.god_off, '重复输入 whosyourdaddy 应关闭')
        h.truthy(t.reveal_on)
        h.eq(t.gold0, 500)
        h.eq(t.lumber0, 500)
        h.eq(t.gold1, 1500, 'greedisgood 1000 加金')
        h.eq(t.lumber1, 1500, 'greedisgood 1000 加木')
        h.eq(t.gold2, 1700, 'keysersoze 200 只加金')
        h.eq(t.lumber2, 1800, 'leafitome 300 只加木')
        h.eq(t.gold3, 2200, 'greedisgood 默认 500 金')
        h.eq(t.lumber3, 2300, 'greedisgood 默认 500 木')
        h.eq(t.amount_greed, 1500, 'greedisgood 累计量 1000 + 500')
        h.near(t.tod, 0.0, 1e-6, 'lightsout 设为夜晚 0 点')
        h.eq(t.unknown, nil, '未知作弊只记录请求')
        h.falsy(t.hist_last.known, '未知作弊 known=false')
        h.eq(t.hist_last.cheat, 'not_a_real_cheat')
        h.eq(t.hist_len, 13, '作弊历史条数')
        h.eq(rt.ctx.game.meta.cheats.strengthandhonor, false)
    end)

    -------------------------------------------------------------------
    -- 界面 / 存档 / 英雄缓存
    -------------------------------------------------------------------
    h.test('界面: EnableOcclusion/UserControl/UserUI/ShowInterface/ForceUIKey/Cancel', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            jass.IsMapFlagSet(MAP_LOCK_SPEED)   -- 触发 meta 懒初始化
            local ui0 = sim.ctx.game.meta.ui
            TEST.occlusion_default = ui0.occlusion
            TEST.control_default = ui0.user_control
            TEST.userui_default = ui0.user_ui
            TEST.interface_default = ui0.interface_visible
            jass.EnableOcclusion(false)
            jass.EnableUserControl(false)
            jass.EnableUserUI(false)
            jass.ShowInterface(false, 0.5)
            jass.SetReservedLocalHeroButtons(2)
            jass.ForceUIKey('Q')
            jass.ForceUIKey('W')
            jass.ForceUICancel()
            jass.ForceUICancel()
            local ui = sim.ctx.game.meta.ui
            TEST.occlusion = ui.occlusion
            TEST.control = ui.user_control
            TEST.userui = ui.user_ui
            TEST.interface_visible = ui.interface_visible
            TEST.interface_fade = ui.interface_fade
            TEST.interface_last = ui.interface_last
            TEST.reserved = ui.reserved_local_hero_buttons
            TEST.keys = ui.forced_keys
            TEST.last_key = ui.last_forced_key
            TEST.cancel_count = ui.force_ui_cancel_count
            jass.ShowInterface(true, 0.0)
            jass.EnableOcclusion(true)
            jass.EnableUserControl(true)
            jass.EnableUserUI(true)
            TEST.visible_again = sim.ctx.game.meta.ui.interface_visible
            TEST.occlusion_again = sim.ctx.game.meta.ui.occlusion
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.truthy(t.occlusion_default)
        h.truthy(t.control_default)
        h.truthy(t.userui_default)
        h.truthy(t.interface_default)
        h.eq(t.occlusion, false)
        h.eq(t.control, false)
        h.eq(t.userui, false)
        h.eq(t.interface_visible, false)
        h.near(t.interface_fade, 0.5)
        h.eq(t.interface_last.visible, false)
        h.near(t.interface_last.fade, 0.5)
        h.eq(t.reserved, 2)
        h.eq(#t.keys, 2)
        h.eq(t.keys[1].key, 'Q')
        h.eq(t.keys[2].key, 'W')
        h.eq(t.last_key, 'W')
        h.eq(t.cancel_count, 2)
        h.truthy(t.visible_again)
        h.truthy(t.occlusion_again)
    end)

    h.test('存档与缓存: GetSaveBasicFilename/Copy/Remove/Rename 只记录，CachePlayerHeroData 存快照', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            TEST.filename_default = jass.GetSaveBasicFilename()
            sim.ctx.game.meta.save.basic_filename = 'slot1'
            TEST.filename_set = jass.GetSaveBasicFilename()
            TEST.copy_ok = jass.CopySaveGame('a.w3z', 'b.w3z')
            TEST.remove_ok = jass.RemoveSaveDirectory('olddir')
            TEST.rename_ok = jass.RenameSaveDirectory('olddir', 'newdir')
            local ops = sim.ctx.game.meta.save.ops
            TEST.ops = ops
            TEST.op_count = #ops
            TEST.log_count = #sim.logs()

            sim.register_unit_type(fourCC('Hpal'), { hero = true, hp = 500, max_hp = 500, name = '圣骑士' })
            local p0 = Player(0)
            local hero = sim.ctx:create_unit(p0, fourCC('Hpal'), 33, 44, 0)
            local hs = sim.ctx:unit_state(hero)
            hs.level = 5
            hs.exp = 123.0
            local foot = sim.ctx:create_unit(p0, fourCC('hfoo'), 0, 0, 0)
            jass.CachePlayerHeroData(p0)
            local cached = sim.ctx.game.meta.cached_heroes[0]
            TEST.cache_count = cached.count
            TEST.cache_level = cached.heroes[1] and cached.heroes[1].level or -1
            TEST.cache_exp = cached.heroes[1] and cached.heroes[1].exp or -1
            TEST.cache_type = cached.heroes[1] and cached.heroes[1].type_id or 0
            TEST.cache_x = cached.heroes[1] and cached.heroes[1].x or -1
            TEST.cache_has_proxy = cached.heroes[1] and cached.heroes[1].unit ~= nil
            RemoveUnit(hero)
            RemoveUnit(foot)
            TEST.units_after = sim.ctx.handle.counts.unit or 0
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.filename_default, '')
        h.eq(t.filename_set, 'slot1')
        h.eq(t.copy_ok, false, 'CopySaveGame 不访问文件系统')
        h.eq(t.remove_ok, false)
        h.eq(t.rename_ok, false)
        h.eq(t.op_count, 3)
        h.eq(t.ops[1].op, 'copy')
        h.eq(t.ops[1].source, 'a.w3z')
        h.eq(t.ops[1].dest, 'b.w3z')
        h.eq(t.ops[2].op, 'remove_dir')
        h.eq(t.ops[2].source, 'olddir')
        h.eq(t.ops[3].op, 'rename_dir')
        h.eq(t.ops[3].source, 'olddir')
        h.eq(t.ops[3].dest, 'newdir')
        h.eq(t.ops[1].ok, false)
        h.eq(t.log_count, 3, '三个存档操作各写一条日志')
        h.eq(t.cache_count, 1, '只缓存英雄单位，不缓存普通单位')
        h.eq(t.cache_level, 5)
        h.near(t.cache_exp, 123.0)
        h.eq(t.cache_type, 0x4870616C) -- 'Hpal'
        h.near(t.cache_x, 33.0)
        h.falsy(t.cache_has_proxy, '快照不持有 unit 代理')
        h.eq(t.units_after, 0)
        h.eq(#rt.ctx.game.meta.cached_heroes[0].heroes, 1)
    end)

    h.test('其他: DefaultDifficulty 独立于 GetGameDifficulty；锦标赛状态可注入', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            TEST = {}
            TEST.default_before = jass.GetDefaultDifficulty()
            TEST.game_before = jass.GetGameDifficulty()
            jass.SetDefaultDifficulty(MAP_DIFFICULTY_INSANE)
            TEST.default_after = jass.GetDefaultDifficulty()
            TEST.game_after = jass.GetGameDifficulty()
            jass.SetGameDifficulty(MAP_DIFFICULTY_EASY)
            TEST.default_after_game_change = jass.GetDefaultDifficulty()
            TEST.tournament_rule_default = jass.GetTournamentFinishNowRule()
            TEST.tournament_player_default = jass.GetTournamentFinishNowPlayer()
            sim.ctx.game.meta.tournament.finish_now_rule = 1
            sim.ctx.game.meta.tournament.finish_now_player_index = 2
            TEST.tournament_rule = jass.GetTournamentFinishNowRule()
            TEST.tournament_player = jass.GetTournamentFinishNowPlayer()
            TEST.tournament_player_id = jass.GetPlayerId(jass.GetTournamentFinishNowPlayer())
        ]])
        h.truthy(ok, 'run_source: ' .. h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        local hard = h.const(rt, 'MAP_DIFFICULTY_HARD')
        local insane = h.const(rt, 'MAP_DIFFICULTY_INSANE')
        local easy = h.const(rt, 'MAP_DIFFICULTY_EASY')
        h.eq(t.default_before, hard)
        h.eq(t.game_before, hard)
        h.eq(t.default_after, insane)
        h.eq(t.game_after, hard, 'SetDefaultDifficulty 不改变当前游戏难度')
        h.eq(t.default_after_game_change, insane, 'SetGameDifficulty 不改变默认难度')
        h.eq(t.game_after, hard)
        h.eq(rt.ctx.game.difficulty, easy)
        h.eq(t.tournament_rule_default, 0)
        h.eq(t.tournament_player_default, nil)
        h.eq(t.tournament_rule, 1)
        h.eq(t.tournament_player_id, 2)
    end)

    -------------------------------------------------------------------
    -- 参数校验
    -------------------------------------------------------------------
    h.test('参数校验: 非法句柄/类型给出明确错误', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        h.throws(function() C.SetMapFlag('bad', true) end, 'SetMapFlag', 'SetMapFlag 非整数')
        h.throws(function() C.SetMapName({}) end, 'SetMapName', 'SetMapName 非字符串')
        h.throws(function() C.DefineStartLocation(0, 'bad', 0) end, 'DefineStartLocation', 'x 非数字')
        h.throws(function() C.GetStartLocationX('bad') end, 'GetStartLocationX', '起点索引非整数')
        h.throws(function() C.DefineStartLocationLoc(0, 'nope') end, 'location', 'DefineStartLocationLoc 非 location')
        h.throws(function() C.DefeatConditionSetDescription(nil, 'x') end, 'defeatcondition', 'null defeatcondition')
        h.throws(function() C.DestroyDefeatCondition(0) end, 'defeatcondition', '0 defeatcondition')
        h.throws(function() C.DefeatConditionSetDescription(C.Player(0), 'x') end, 'defeatcondition',
            'player 不是 defeatcondition')
        h.throws(function() C.RemovePlayer(nil, 0) end, 'player', 'RemovePlayer null player')
        h.throws(function() C.IsPlayerAlly(nil, C.Player(0)) end, 'player', 'IsPlayerAlly null player')
        h.throws(function() C.SetPlayerRaceSelectable(C.Player(0), 'yes') end, 'SetPlayerRaceSelectable',
            'SetPlayerRaceSelectable 非布尔')
        h.throws(function() C.SetPlayerTaxRate(C.Player(0), C.Player(1), PLAYER_STATE_RESOURCE_GOLD, 'x') end,
            'SetPlayerTaxRate', '税率非整数')
        h.throws(function() C.SetStartLocPrio(0, 0, 1, 'bad') end, 'SetStartLocPrio', 'priority 非整数')
        h.throws(function() C.StartMeleeAI(C.Player(0), {}) end, 'StartMeleeAI', 'script 非字符串')
        h.throws(function() C.GetAIDifficulty(nil) end, 'player', 'GetAIDifficulty null player')
        local force = C.CreateForce()
        h.throws(function() C.IsUnitInForce(nil, force) end, 'unit', 'IsUnitInForce null unit')
        h.throws(function() C.CripplePlayer(C.Player(0), nil, true) end, 'force', 'CripplePlayer null force')
        C.DestroyForce(force)
        h.throws(function() C.VersionCompatible('abc') end, 'VersionCompatible', 'version 非整数')
        h.throws(function() C.SetPlayers('x') end, 'SetPlayers', 'SetPlayers 非整数')
        h.throws(function() C.Cheat({}) end, 'Cheat', 'cheat 非字符串')
        -- 参数错误不应留下任何合成占位对象
        h.eq(#rt.api:synthetic_list(), 0, '全部走真实实现，无自动占位对象')
    end)
end

return define
