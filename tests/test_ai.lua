-- tests/test_ai.lua — jass.ai（common.ai）243 个 native 的独立实现与状态行为
--
-- 每个用例用 h.runtime() 新建一个 Runtime（结束自动 dispose），通过 rt:run_source
-- 走脚本全局函数（jass.ai 的 native 已挂到全局，也可用 jass.CampaignAI 等）。
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'

    local function run(rt, src)
        local ok, err = rt:run_source(src)
        h.truthy(ok, 'run_source 失败: ' .. tostring(err))
        local t = rawget(_G, 'TEST')
        h.truthy(type(t) == 'table', '脚本应写入 TEST')
        return t
    end

    local function no_errors(rt, label)
        local list = rt.ctx.errors.list or {}
        if #list > 0 then
            local lines = {}
            for _, rec in ipairs(list) do lines[#lines + 1] = tostring(rec.message) end
            h.eq(#list, 0, (label or '运行') .. ' 不应记录运行期错误: ' .. table.concat(lines, ' | '))
        end
    end

    -------------------------------------------------------------------
    -- 覆盖守卫
    -------------------------------------------------------------------
    h.test('AI扩展: jass.ai 243 个缺失函数全部独立实现（不落通用层）', function()
        local rt = h.runtime()
        local f = assert(io.open(SIM_ROOT .. '/logs/missing_ai.txt', 'rb'))
        local names = {}
        for line in f:lines() do
            line = line:gsub('\r', '')
            if line ~= '' then names[#names + 1] = line end
        end
        f:close()
        h.eq(#names, 243, 'missing_ai.txt 行数')

        local absent = {}
        for _, name in ipairs(names) do
            if rt.api:impl_of('jass.ai', name) == nil then absent[#absent + 1] = name end
            h.eq(type(rt.api.modules['jass.ai'][name]), 'function', name .. ' 应为可调用包装')
        end
        h.eq(#absent, 0, '仍然缺失独立实现的 jass.ai 函数: ' .. table.concat(absent, ','))

        local implemented, total, per = rt.api:coverage()
        h.eq(per['jass.ai'].total, 243)
        h.eq(per['jass.ai'].implemented, 243)
        h.truthy(implemented > 0 and implemented <= total)

        -- 抽查几个查询/工具函数：调用后不应增加通用层 stub 计数
        local before = rt.api.stub_calls
        local ai = rt.api.modules['jass.ai']
        h.eq(ai.GetAiPlayer(), 0)
        h.eq(ai.GetGold(), 500)
        h.eq(ai.FoodUsed(), 0)
        h.eq(ai.Min(5, 2), 2)
        h.eq(ai.Max(5, 2), 5)
        h.eq(ai.GetUnitCount(0x68666F6F), 0)
        h.eq(rt.api.stub_calls, before, 'jass.ai 已实现函数不应落到通用层 stub')

        -- 脚本环境：全局函数名、require('jass.ai') 与 jass.ai 子表均可访问
        local ok = rt:run_source([[
            TEST = {
                via_global = GetAiPlayer() == 0,
                via_require = require('jass.ai').GetAiPlayer() == 0,
                via_subtable = jass.ai ~= nil and jass.ai.GetAiPlayer() == 0,
                via_jass = jass.GetAiPlayer() == 0,
            }
        ]])
        h.truthy(ok)
        local env = rawget(_G, 'TEST')
        h.truthy(env.via_global)
        h.truthy(env.via_require)
        h.truthy(env.via_subtable, 'jass.ai 子表应可用')
        h.truthy(env.via_jass)
    end)

    -------------------------------------------------------------------
    -- 默认状态 / 资源 / 成本
    -------------------------------------------------------------------
    h.test('AI扩展: 默认状态、资源人口与单位/升级成本查询', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            TEST.ai = GetAiPlayer()
            TEST.gold = GetGold()
            TEST.wood = GetWood()
            TEST.food_used = FoodUsed()
            TEST.food_cap = FoodCap()
            TEST.food_space = FoodSpace()
            TEST.melee = MeleeDifficulty()
            TEST.hero = GetHeroId()
            TEST.archmage = sim.ctx.api.modules['jass.ai'].ARCHMAGE
            TEST.hero_level = GetHeroLevelAI()
            TEST.hall0 = TownHasHall(0)
            TEST.mine0 = TownHasMine(0)
            TEST.hall1 = TownHasHall(1)
            TEST.mine1 = TownHasMine(1)
            TEST.mines = GetMinesOwned()
            TEST.gold_owned = GetGoldOwned()
            TEST.with_mine = TownWithMine()
            TEST.next_exp = GetNextExpansion()
            TEST.exp_x = GetExpansionX()
            TEST.exp_y = GetExpansionY()
            TEST.count = GetUnitCount(fourCC('hfoo'))
            TEST.done = GetUnitCountDone(fourCC('hfoo'))
            TEST.pcount = GetPlayerUnitTypeCount(Player(0), fourCC('hfoo'))
            TEST.building = GetBuilding(Player(0))
            TEST.foe_building = GetBuilding(Player(4))
            TEST.gold_cost = GetUnitGoldCost(fourCC('hfoo'))
            TEST.wood_cost = GetUnitWoodCost(fourCC('hfoo'))
            TEST.build_time = GetUnitBuildTime(fourCC('hfoo'))
            TEST.upg_gold = GetUpgradeGoldCost(fourCC('Rhme'))
            TEST.upg_wood = GetUpgradeWoodCost(fourCC('Rhme'))
            TEST.upg_level = GetUpgradeLevel(fourCC('Rhme'))
            TEST.min = Min(5, 3)
            TEST.max = Max(5, 3)
            TEST.same_min = Min(4, 4)
            TEST.enemy_power = GetEnemyPower()
            TEST.creeps = CreepsOnMap()
            TEST.minor = GetMinorCreep()
            TEST.major = GetMajorCreep()
            TEST.enemy_base = GetEnemyBase()
            TEST.alliance_target = GetAllianceTarget()
            TEST.exp_foe = GetExpansionFoe()
            TEST.mega = GetMegaTarget()
            TEST.debug = DoAiScriptDebug()
            TEST.messages = #sim.ctx.messages
        ]])

        h.eq(t.ai, 0, '默认 AI 玩家下标')
        h.eq(t.gold, 500)
        h.eq(t.wood, 500)
        h.eq(t.food_used, 0)
        h.eq(t.food_cap, 100)
        h.eq(t.food_space, 100)
        h.eq(t.melee, 2, 'MeleeDifficulty 默认 MELEE_NORMAL')
        h.eq(t.hero, t.archmage, 'GetHeroId 默认 ARCHMAGE')
        h.eq(t.hero_level, 0, '没有英雄时 GetHeroLevelAI 为 0')
        h.truthy(t.hall0, '主城默认有大厅')
        h.truthy(t.mine0, '主城默认有矿')
        h.falsy(t.hall1, '扩张点初始无大厅')
        h.truthy(t.mine1, '扩张点有矿')
        h.eq(t.mines, 1)
        h.eq(t.gold_owned, 0)
        h.eq(t.with_mine, 0)
        h.eq(t.next_exp, 1)
        h.eq(t.exp_x, 2048)
        h.eq(t.exp_y, 0)
        h.eq(t.count, 0)
        h.eq(t.done, 0)
        h.eq(t.pcount, 0)
        h.eq(t.building, nil)
        h.eq(t.foe_building, nil)
        h.eq(t.gold_cost, 135, '步兵造价读 SLK')
        h.eq(t.wood_cost, 0)
        h.eq(t.build_time, 20)
        h.eq(t.upg_gold, 100, 'Rhme 一级升级金币')
        h.eq(t.upg_wood, 50)
        h.eq(t.upg_level, 0)
        h.eq(t.min, 3)
        h.eq(t.max, 5)
        h.eq(t.same_min, 4)
        h.eq(t.enemy_power, 0)
        h.falsy(t.creeps)
        h.eq(t.minor, nil)
        h.eq(t.major, nil)
        h.eq(t.enemy_base, nil)
        h.eq(t.alliance_target, nil)
        h.eq(t.exp_foe, nil)
        h.eq(t.mega, nil)
        h.falsy(t.debug)
        h.eq(t.messages, 0)
        no_errors(rt, '默认查询')

        -- SetPlayerState 覆盖资源 / 人口读数，SetPlayerTechResearched 覆盖升级等级与下一级成本
        local t2 = run(rt, [[
            TEST = {}
            SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_GOLD, 1234)
            SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_LUMBER, 321)
            SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_FOOD_USED, 17)
            SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_FOOD_CAP, 42)
            TEST.gold = GetGold()
            TEST.wood = GetWood()
            TEST.used = FoodUsed()
            TEST.cap = FoodCap()
            TEST.space = FoodSpace()
            SetPlayerTechResearched(Player(0), fourCC('Rhme'), 2)
            TEST.level2 = GetUpgradeLevel(fourCC('Rhme'))
            TEST.next_gold = GetUpgradeGoldCost(fourCC('Rhme'))
            TEST.next_wood = GetUpgradeWoodCost(fourCC('Rhme'))
        ]])
        h.eq(t2.gold, 1234)
        h.eq(t2.wood, 321)
        h.eq(t2.used, 17)
        h.eq(t2.cap, 42)
        h.eq(t2.space, 25)
        h.eq(t2.level2, 2)
        h.eq(t2.next_gold, 250, '升级成本 = goldbase + goldmod * 当前等级')
        h.eq(t2.next_wood, 300)
        no_errors(rt, '资源/科技覆盖')
    end)

    -------------------------------------------------------------------
    -- 人口与同盟查询
    -------------------------------------------------------------------
    h.test('AI扩展: FoodAvail / 人口容量与 GetAllyCount', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local p = Player(0)
            CreateUnit(p, fourCC('hhou'), 0, 0, 0)
            CreateUnit(p, fourCC('hhou'), 200, 0, 0)
            TEST.farms = TownCount(fourCC('hhou'))
            TEST.avail_house = FoodAvail(fourCC('hhou'))
            TEST.avail_foot = FoodAvail(fourCC('hfoo'))
            TEST.ally0 = GetAllyCount(Player(0))
            SetPlayerAlliance(Player(0), Player(1), ALLIANCE_PASSIVE, true)
            SetPlayerAlliance(Player(1), Player(0), ALLIANCE_PASSIVE, true)
            TEST.ally_no_buildings = GetAllyCount(Player(0))
            CreateUnit(Player(1), fourCC('hbar'), 1000, 1000, 0)
            TEST.ally_with_building = GetAllyCount(Player(0))
            TEST.ally_self_building = GetAllyCount(Player(1))
        ]])
        h.eq(t.farms, 2)
        h.eq(t.avail_house, 24, '2 个农场：每个 6 食物，GetFoodMade 按 racial_farm 重复计')
        h.eq(t.avail_foot, 12)
        h.eq(t.ally0, 0)
        h.eq(t.ally_no_buildings, 0, '没有建筑的盟友不计入 GetAllyCount')
        h.eq(t.ally_with_building, 1)
        h.eq(t.ally_self_building, 1)
        no_errors(rt, '人口/同盟')
    end)

    h.test('AI扩展: 营地查询（CreepsOnMap / GetCreepCamp / CreepAttackEx）', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            TEST.before_creeps = CreepsOnMap()
            TEST.before_minor = GetMinorCreep()
            local creep = CreateUnit(Player(12), fourCC('hfoo'), 500, 500, 0)
            TEST.creep = creep
            TEST.creeps = CreepsOnMap()
            TEST.minor = GetMinorCreep() ~= nil
            TEST.camp = GetCreepCamp(0, 9, false) ~= nil
            TEST.camp_low = GetCreepCamp(0, 2, false) ~= nil
            TEST.camp_high = GetCreepCamp(10, 100, false) ~= nil
            TEST.major = GetMajorCreep()
            sim.ctx.ai.min_creeps = 0
            sim.ctx.ai.max_creeps = 100
            CreepAttackEx()
            TEST.creep_attack_ex = sim.ctx.ai.alliance_target == creep
            TEST.attack_kind = sim.ctx.ai.attack_move and sim.ctx.ai.attack_move.kind
        ]])
        h.falsy(t.before_creeps)
        h.eq(t.before_minor, nil)
        h.truthy(t.creeps)
        h.truthy(t.minor)
        h.truthy(t.camp)
        h.truthy(t.camp_low, 'hfoo 等级 2，落在 0..2')
        h.falsy(t.camp_high)
        h.eq(t.major, nil)
        h.truthy(t.creep_attack_ex, 'CreepAttackEx 应把 GetCreepCamp 返回的营地设为同盟目标')
        h.eq(t.attack_kind, 'unit', 'CreepAttackEx 最终会 AttackMoveKill 目标')
        no_errors(rt, '营地')
    end)

    -------------------------------------------------------------------
    -- 单位计数与攻击组
    -------------------------------------------------------------------
    h.test('AI扩展: 单位计数、TownCount 与 AddAssault/AddDefenders 预留', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local p = Player(0)
            local foo = fourCC('hfoo')
            local pea = fourCC('hpea')
            TEST.foo = foo
            TEST.u1 = CreateUnit(p, foo, 0, 0, 0)
            TEST.u2 = CreateUnit(p, foo, 100, 0, 0)
            TEST.u3 = CreateUnit(p, pea, 50, 0, 0)

            TEST.count = GetUnitCount(foo)
            TEST.done = GetUnitCountDone(foo)
            TEST.pcount = GetPlayerUnitTypeCount(p, foo)
            TEST.pcount_other = GetPlayerUnitTypeCount(Player(1), foo)
            TEST.town0 = GetTownUnitCount(foo, 0, false)
            TEST.town1 = GetTownUnitCount(foo, 1, false)
            TEST.tcount = TownCount(foo)
            TEST.tcount_done = TownCountDone(foo)
            TEST.ex_all = GetUnitCountEx(foo, false, -1)
            TEST.ex_town = GetUnitCountEx(foo, false, 0)
            TEST.town_ex = TownCountEx(foo, false, 0)

            TEST.empty_size = CaptainGroupSize()
            TEST.empty_full = CaptainIsFull()
            TEST.empty_empty = CaptainIsEmpty()

            TEST.add1 = AddAssault(2, foo)
            TEST.add2 = AddAssault(1, foo)
            TEST.size = CaptainGroupSize()
            TEST.full = CaptainIsFull()
            TEST.empty = CaptainIsEmpty()
            TEST.ready = CaptainReadiness()
            TEST.ready_hp = CaptainReadinessHP()

            TEST.def_try = AddDefenders(1, foo)   -- 攻击组先认领 2 个，防御不应偷走
            TEST.size_after_def = CaptainGroupSize()

            InitAssault()
            TEST.size_reset = CaptainGroupSize()
            TEST.def_after_reset = AddDefenders(1, foo)
            TEST.def_full = AddDefenders(2, foo)
            TEST.def_size = CaptainGroupSize()
            TEST.remove_injuries = RemoveInjuries()
        ]])
        h.eq(t.count, 2)
        h.eq(t.done, 2)
        h.eq(t.pcount, 2)
        h.eq(t.pcount_other, 0)
        h.eq(t.town0, 2)
        h.eq(t.town1, 0)
        h.eq(t.tcount, 2)
        h.eq(t.tcount_done, 2)
        h.eq(t.ex_all, 2)
        h.eq(t.ex_town, 2)
        h.eq(t.town_ex, 2)

        h.eq(t.empty_size, 0)
        h.truthy(t.empty_full, '空需求的新船长同时是 full（common.ai 0 单位编队路径）')
        h.truthy(t.empty_empty)

        h.truthy(t.add1, '有两个步兵时 AddAssault(2, 步兵) 应立即满足')
        h.falsy(t.add2, '追加 1 个需求后未满足')
        h.eq(t.size, 2)
        h.falsy(t.full)
        h.falsy(t.empty)
        h.eq(t.ready, 100)
        h.eq(t.ready_hp, 100)

        h.falsy(t.def_try, '攻击组已认领的单位不应被 AddDefenders 抢走')
        h.eq(t.size_after_def, 2)
        h.eq(t.size_reset, 0)
        h.truthy(t.def_after_reset)
        h.truthy(t.def_full)
        h.eq(t.def_size, 0, 'CaptainGroupSize 仍返回攻击船长（已被清空）')
        no_errors(rt, '单位计数/攻击组')
    end)

    h.test('AI扩展: 船长状态（CaptainAttack/GoHome/Readiness 等）', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            CreateCaptains()
            TEST.home0 = CaptainIsHome()
            TEST.at_goal0 = CaptainAtGoal()
            TEST.full0 = CaptainIsFull()
            TEST.empty0 = CaptainIsEmpty()
            TEST.ready0 = CaptainReadiness()
            TEST.ready_hp0 = CaptainReadinessHP()
            TEST.ready_ma0 = CaptainReadinessMa()
            TEST.combat0 = CaptainInCombat(true)
            TEST.def_combat0 = CaptainInCombat(false)

            SetCaptainHome(1, 100, 200)
            TEST.home1 = CaptainIsHome()
            TEST.home_x = sim.ctx.ai.captains[1].home_x
            TEST.home_y = sim.ctx.ai.captains[1].home_y

            CaptainAttack(500, 600)
            TEST.at_goal1 = CaptainAtGoal()
            TEST.home2 = CaptainIsHome()
            TEST.combat1 = CaptainInCombat(true)
            TEST.target_x = sim.ctx.ai.captains[1].target_x
            TEST.target_y = sim.ctx.ai.captains[1].target_y

            CaptainVsPlayer(Player(1))
            TEST.tp = sim.ctx.ai.captains[1].target_player
            TEST.tmode = sim.ctx.ai.captains[1].target_mode
            CaptainVsUnits(Player(2))
            TEST.tpu = sim.ctx.ai.captains[1].target_player_units
            TEST.tmode2 = sim.ctx.ai.captains[1].target_mode

            CaptainGoHome()
            TEST.home3 = CaptainIsHome()
            TEST.goal3 = CaptainAtGoal()
            TEST.retreat = CaptainRetreating()
            TEST.combat3 = CaptainInCombat(true)

            CaptainAttack(700, 800)
            TEST.retreat2 = CaptainRetreating()
            ClearCaptainTargets()
            TEST.at_goal2 = CaptainAtGoal()
            TEST.target_after_clear = sim.ctx.ai.captains[1].target_x
            TEST.tp_after_clear = sim.ctx.ai.captains[1].target_player

            TeleportCaptain(700, 800)
            TEST.cx = sim.ctx.ai.captains[1].x
            TEST.cy = sim.ctx.ai.captains[1].y
            TEST.home4 = CaptainIsHome()

            ShiftTownSpot(16, 32)
            ResetCaptainLocs()
            TEST.home5 = CaptainIsHome()
            TEST.reset_x = sim.ctx.ai.captains[1].home_x
            TEST.reset_y = sim.ctx.ai.captains[1].home_y

            -- 注入 readiness 覆盖值（留 nil 时由真实单位 HP/MP 计算）
            sim.ctx.ai.captains[1].readiness_hp = 41
            sim.ctx.ai.captains[1].readiness_ma = 63
            sim.ctx.ai.captains[1].readiness = 37
            TEST.override = CaptainReadiness()
            TEST.override_hp = CaptainReadinessHP()
            TEST.override_ma = CaptainReadinessMa()
            sim.ctx.ai.captains[1].readiness = nil
            TEST.override_pair = CaptainReadiness()
        ]])
        h.truthy(t.home0)
        h.falsy(t.at_goal0)
        h.truthy(t.full0)
        h.truthy(t.empty0)
        h.eq(t.ready0, 100)
        h.eq(t.ready_hp0, 100)
        h.eq(t.ready_ma0, 100)
        h.falsy(t.combat0)
        h.falsy(t.def_combat0)

        h.truthy(t.home1)
        h.eq(t.home_x, 100)
        h.eq(t.home_y, 200)

        h.truthy(t.at_goal1)
        h.falsy(t.home2)
        h.truthy(t.combat1)
        h.eq(t.target_x, 500)
        h.eq(t.target_y, 600)

        h.eq(t.tp, 1)
        h.eq(t.tmode, 'player')
        h.eq(t.tpu, 2)
        h.eq(t.tmode2, 'units')

        h.truthy(t.home3)
        h.falsy(t.goal3)
        h.truthy(t.retreat)
        h.falsy(t.combat3)
        h.falsy(t.retreat2, '再次 CaptainAttack 应清除撤退状态')
        h.falsy(t.at_goal2)
        h.eq(t.target_after_clear, nil)
        h.eq(t.tp_after_clear, nil)

        h.eq(t.cx, 700)
        h.eq(t.cy, 800)
        h.falsy(t.home4)
        h.truthy(t.home5)
        h.eq(t.reset_x, 16)
        h.eq(t.reset_y, 32)

        h.eq(t.override, 37)
        h.eq(t.override_hp, 41)
        h.eq(t.override_ma, 63)
        h.eq(t.override_pair, 41, '未设置 readiness 覆盖时取 HP/MP 覆盖的较小值')
        no_errors(rt, '船长状态')
    end)

    h.test('AI扩展: 船长 Readiness 按真实单位 HP 计算（受伤步兵）', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local p = Player(0)
            local foo = fourCC('hfoo')
            local u1 = CreateUnit(p, foo, 0, 0, 0)
            local u2 = CreateUnit(p, foo, 100, 0, 0)
            SetUnitState(u1, UNIT_STATE_LIFE, 210)
            AddAssault(2, foo)
            TEST.size = CaptainGroupSize()
            TEST.hp = CaptainReadinessHP()
            TEST.ma = CaptainReadinessMa()
            TEST.ready = CaptainReadiness()
        ]])
        h.eq(t.size, 2)
        h.eq(t.hp, 75, '(420 + 210) / 840 = 75%')
        h.eq(t.ma, 100, '没有法力上限的单位按 100% 计')
        h.eq(t.ready, 75)
        no_errors(rt, 'Readiness')
    end)

    -------------------------------------------------------------------
    -- 建造顺序 / 生产
    -------------------------------------------------------------------
    h.test('AI扩展: SetBuildUnitEx/SetBuildUpgr/SetBuildExpa 与 OneBuildLoop 记账', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local foo, pea = fourCC('hfoo'), fourCC('hpea')
            local hbar, htow, rhme = fourCC('hbar'), fourCC('htow'), fourCC('Rhme')
            InitBuildArray()
            SetBuildUnitEx(1, 2, 3, foo)
            SetBuildUnit(4, pea)
            SetBuildUpgr(2, rhme)
            SetBuildExpa(1, htow)
            BuildFactory(hbar)
            SetBuildNext(2, foo)
            TEST.len = sim.ctx.ai.build_length
            TEST.q = {}
            TEST.tp = {}
            TEST.u = {}
            for i = 0, 5 do
                TEST.q[i + 1] = sim.ctx.ai.build_qty[i]
                TEST.tp[i + 1] = sim.ctx.ai.build_type[i]
                TEST.u[i + 1] = sim.ctx.ai.build_item[i]
            end
            OneBuildLoop()
            TEST.total_gold = sim.ctx.ai.total_gold
            TEST.total_wood = sim.ctx.ai.total_wood
            TEST.foo_count = GetUnitCount(foo)
            TEST.foo_done = GetUnitCountDone(foo)
            TEST.pea_count = GetUnitCount(pea)
            TEST.pea_done = GetUnitCountDone(pea)
            TEST.bar_count = GetUnitCount(hbar)
            TEST.upg_level = GetUpgradeLevel(rhme)
            TEST.town1_hall = TownHasHall(1)
            TEST.halls_done = HallsCompleted(foo)
            TEST.build_len_after = sim.ctx.ai.build_length
        ]])
        h.eq(t.len, 6)
        h.eq(t.q[1], 2, '默认难度 NORMAL：SetBuildUnitEx 取 med=2')
        h.eq(t.q[2], 4)
        h.eq(t.q[3], 2)
        h.eq(t.q[4], 1)
        h.eq(t.q[5], 1, 'BuildFactory 在黄金 <= 1000 时追加 1 个')
        h.eq(t.q[6], 1, 'SetBuildNext(2) 在 0 个已完成时改为 1')
        h.eq(t.tp[1], 1)
        h.eq(t.tp[2], 1)
        h.eq(t.tp[3], 2, 'BUILD_UPGRADE')
        h.eq(t.tp[4], 3, 'BUILD_EXPAND')
        h.eq(t.tp[5], 1)
        h.eq(t.u[3], fourCC('Rhme'))
        h.eq(t.total_gold, 0, '先扣 2 个步兵(270)，再按 need 扣 4 个农民(300) 后截到 0')
        h.eq(t.total_wood, 500)
        h.eq(t.foo_count, 2, 'SetProduce 的待完成目标计入 GetUnitCount')
        h.eq(t.foo_done, 0)
        h.eq(t.pea_count, 3, '黄金只够 3 个农民，待完成数量为 3')
        h.eq(t.pea_done, 0)
        h.eq(t.bar_count, 0)
        h.eq(t.upg_level, 0, 'total_gold 归零后升级失败，但不阻断后续')
        h.falsy(t.town1_hall, '扩张因预算不足而中止')
        h.eq(t.build_len_after, 6, 'OneBuildLoop 不会改动建造顺序数组')
        no_errors(rt, '建造顺序')
    end)

    h.test('AI扩展: 资金充足时 OneBuildLoop 完成升级与扩张规划', function()
        local rt = h.runtime()
        local t2 = run(rt, [[
            TEST = {}
            local foo, pea = fourCC('hfoo'), fourCC('hpea')
            local htow, rhme = fourCC('htow'), fourCC('Rhme')
            SetPlayerState(Player(0), PLAYER_STATE_RESOURCE_GOLD, 5000)
            CreateUnit(Player(0), pea, 100, 0, 0)
            InitBuildArray()
            SetBuildUnitEx(1, 2, 3, foo)
            SetBuildUpgrEx(1, 2, 3, rhme)
            SetBuildExpa(1, htow)
            TEST.gold_before = GetGold()
            OneBuildLoop()
            TEST.gold_after = GetGold()
            TEST.total_gold = sim.ctx.ai.total_gold
            TEST.upg = GetUpgradeLevel(rhme)
            TEST.town1 = TownHasHall(1)
            TEST.exp_town = sim.ctx.ai.expansion_build and sim.ctx.ai.expansion_build.town
            TEST.next = GetNextExpansion()
            TEST.foo_count = GetUnitCount(foo)
            TEST.pea_done = GetUnitCountDone(pea)
        ]])
        h.eq(t2.gold_before, 5000)
        h.eq(t2.gold_after, 5000, 'OneBuildLoop 只做虚拟预算，不扣真实玩家黄金')
        h.eq(t2.total_gold, 4345, '5000 - 270(步兵) - 385(基地) = 4345；升级不扣虚拟预算')
        h.eq(t2.upg, 1)
        h.truthy(t2.town1)
        h.eq(t2.exp_town, 1)
        h.eq(t2.next, 2)
        h.eq(t2.foo_count, 2)
        h.eq(t2.pea_done, 1)
        no_errors(rt, '充足预算建造')
    end)

    h.test('AI扩展: StartUnit/SetProduce 的待生产目标与单位创建后的回落', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local foo, pea = fourCC('hfoo'), fourCC('hpea')
            TEST.a = StartUnit(4, pea, -1)
            TEST.b = StartUnit(2, foo, -1)
            TEST.c = StartUnit(1, foo, -1)
            TEST.pea_count = GetUnitCount(pea)
            TEST.foo_count = GetUnitCount(foo)
            TEST.pea_done = GetUnitCountDone(pea)
            local u1 = CreateUnit(Player(0), pea, 0, 0, 0)
            local u2 = CreateUnit(Player(0), pea, 20, 0, 0)
            TEST.pea_done2 = GetUnitCountDone(pea)
            TEST.pea_count2 = GetUnitCount(pea)
            TEST.sp = SetProduce(1, pea, -1)
            TEST.pea_count3 = GetUnitCount(pea)
            TEST.set_produce_bad = SetProduce(1, 0, -1)
        ]])
        h.truthy(t.a)
        h.truthy(t.b)
        h.truthy(t.c)
        h.eq(t.pea_count, 4)
        h.eq(t.foo_count, 2)
        h.eq(t.pea_done, 0)
        h.eq(t.pea_done2, 2)
        h.eq(t.pea_count2, 4, '创建 2 个农民后待完成目标余 2 个，总数仍为 4')
        h.truthy(t.sp)
        h.eq(t.pea_count3, 5, '再 SetProduce(1) 追加 1 个目标')
        h.falsy(t.set_produce_bad)
        no_errors(rt, 'SetProduce')
    end)

    -------------------------------------------------------------------
    -- 显示文本 / 调试日志 / 命令队列
    -------------------------------------------------------------------
    h.test('AI扩展: DisplayText* / Trace* 文本格式化与玩家目标', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            DisplayText(0, 'hello ai')
            DisplayTextI(0, 'unit %d ready', 7)
            DisplayTextII(1, 'two', 8, 9)
            DisplayTextIII(2, 'three %d %d %d', 1, 2, 3)
            Trace('trace on')
            sim.ctx.ai.trace_on = false
            Trace('trace off')
            TraceI('trace off %d', 1)
            sim.ctx.ai.trace_on = true
            TraceI('trace %d', 5)
            TraceII('trace2 %d %d', 6, 7)
            DebugS('dbg-msg')
            DebugFI('dbg-fi %d', 9)
            DebugUnitID('dbg-id', fourCC('hfoo'))
            sim.ctx.ai.debug = true
            TEST.debug = DoAiScriptDebug()
            TEST.msg_count = #sim.ctx.messages
            TEST.last_text = sim.ctx.messages[#sim.ctx.messages].text
            TEST.log_count = #sim.ctx.logs
        ]])
        h.truthy(t.debug)
        h.eq(t.msg_count, 7, 'Trace 关闭期间不产生消息')
        h.eq(t.last_text, 'trace2 6 7')

        local msgs = rt.ctx.messages
        h.eq(msgs[1].text, 'hello ai')
        h.eq(msgs[1].player_id, rt.ctx.handle:id_of(rt.ctx:player(0)))
        h.eq(msgs[2].text, 'unit 7 ready')
        h.eq(msgs[3].text, 'two 8 9')
        h.eq(msgs[3].player_id, rt.ctx.handle:id_of(rt.ctx:player(1)))
        h.eq(msgs[4].text, 'three 1 2 3')
        h.eq(msgs[5].text, 'trace on')
        h.eq(msgs[6].text, 'trace 5')
        h.eq(msgs[7].text, 'trace2 6 7')
        for i = 1, 7 do h.eq(msgs[i].kind, 'ai_display', '消息 kind #' .. i) end

        local found = { s = false, fi = false, id = false }
        for _, entry in ipairs(rt.ctx.logs) do
            local text = tostring(entry.text or '')
            if text:find('dbg-msg', 1, true) then found.s = true end
            if text:find('dbg-fi 9', 1, true) then found.fi = true end
            if text:find('dbg-id', 1, true) and text:find('hfoo', 1, true) then found.id = true end
        end
        h.truthy(found.s, 'DebugS 应写入 debug 日志')
        h.truthy(found.fi, 'DebugFI 应格式化数值')
        h.truthy(found.id, 'DebugUnitID 应同时记录数值与 4CC')
        no_errors(rt, '显示文本')
    end)

    h.test('AI扩展: CommandAI 命令队列与 WaitForSignal', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            TEST.empty = CommandsWaiting()
            CommandAI(Player(0), 11, 22)
            CommandAI(Player(0), 33, 44)
            TEST.waiting = CommandsWaiting()
            TEST.cmd = GetLastCommand()
            TEST.data = GetLastData()
            PopLastCommand()
            TEST.waiting2 = CommandsWaiting()
            TEST.cmd2 = GetLastCommand()
            TEST.data2 = GetLastData()
            TEST.sig = WaitForSignal()
            TEST.waiting3 = CommandsWaiting()
            TEST.sig_empty = WaitForSignal()
        ]])
        h.eq(t.empty, 0)
        h.eq(t.waiting, 2)
        h.eq(t.cmd, 33)
        h.eq(t.data, 44)
        h.eq(t.waiting2, 1)
        h.eq(t.cmd2, 11)
        h.eq(t.data2, 22)
        h.eq(t.sig, 11, 'WaitForSignal 返回并弹出 GetLastCommand')
        h.eq(t.waiting3, 0)
        h.eq(t.sig_empty, 0)
        no_errors(rt, '命令队列')
    end)

    -------------------------------------------------------------------
    -- 自杀 / 攻击指令
    -------------------------------------------------------------------
    h.test('AI扩展: 攻击波计划、PrepTime 与 SuicideOnPlayer 状态', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local foo = fourCC('hfoo')
            local p = Player(4)
            TEST.foe = CreateUnit(p, fourCC('htow'), 3000, 0, 0)
            SetAssaultGroup(2, 2, foo)
            SetAssaultGroup(0, 9, fourCC('hmtm'))   -- 没有投石车：qty=0 且 count=0，应被忽略
            TEST.len = sim.ctx.ai.harass_length
            TEST.h0q = sim.ctx.ai.harass_qty[0]
            TEST.h0u = sim.ctx.ai.harass_units[0]
            TEST.wave_prep = WavePrepare(foo)
            TEST.prep_time = PrepTime()
            TEST.prep = PrepSuicideOnPlayer(12)
            TEST.sleep_after_prep = sim.ctx.ai.sleep_seconds
            local merged = MergeUnits(1, foo, foo, foo)
            TEST.merges = #sim.ctx.ai.merges
            TEST.conv = ConvertUnits(1, foo)
            TEST.conversions = #sim.ctx.ai.conversions

            SuicideOnPlayer(5, p)
            TEST.kind = sim.ctx.ai.last_suicide.kind
            TEST.sp = sim.ctx.ai.last_suicide.player
            TEST.secs = sim.ctx.ai.last_suicide.seconds
            TEST.tp = sim.ctx.ai.captains[1].target_player
            TEST.tmode = sim.ctx.ai.captains[1].target_mode
            TEST.inc = CaptainInCombat(true)
            TEST.am = sim.ctx.ai.attack_move.kind
            TEST.sleep_after = sim.ctx.ai.sleep_seconds
            TEST.harass_after = sim.ctx.ai.harass_length

            SuicideOnUnits(3, p)
            TEST.kind2 = sim.ctx.ai.last_suicide.kind
            TEST.tpu = sim.ctx.ai.captains[1].target_player_units
            SuicideOnPoint(4, p, 111, 222)
            TEST.kind3 = sim.ctx.ai.last_suicide.kind
            TEST.x3 = sim.ctx.ai.captains[1].target_x
            TEST.y3 = sim.ctx.ai.captains[1].target_y
            TEST.hist = #sim.ctx.ai.suicide_history

            -- 自杀单位指令（只记录状态，不生成单位）
            SuicideUnit(2, foo)
            TEST.su_last = sim.ctx.ai.last_suicide_unit and sim.ctx.ai.last_suicide_unit.count
            SuicideUnitEx(1, foo, 4)
            TEST.su_ex = sim.ctx.ai.last_suicide_unit and sim.ctx.ai.last_suicide_unit.player
            SuicideUnitA(0)
            TEST.su_orders = #sim.ctx.ai.suicide_unit_orders
        ]])
        h.eq(t.len, 1, 'SetAssaultGroup(0,9, 无单位类型) 应被忽略')
        h.eq(t.h0q, 2)
        h.eq(t.h0u, 0x68666F6F)
        h.eq(t.wave_prep, 20)
        h.eq(t.prep_time, 40, '2 个步兵 * 20 秒 = 40（大于基准 30）')
        h.truthy(t.prep)
        h.eq(t.sleep_after_prep, 12)
        h.eq(t.merges, 1)
        h.truthy(t.conv)
        h.eq(t.conversions, 1)

        h.eq(t.kind, 'player')
        h.eq(t.sp, 4)
        h.eq(t.secs, 5)
        h.eq(t.tp, 4)
        h.eq(t.tmode, 'player')
        h.truthy(t.inc)
        h.eq(t.am, 'suicide_player')
        h.eq(t.sleep_after, 17, 'PrepSuicideOnPlayer(12) + SuicideOnPlayer(5)')
        h.eq(t.harass_after, 0, 'CommonSuicideOnPlayer 收尾时清空攻击波计划')
        h.eq(t.kind2, 'units')
        h.eq(t.tpu, 4)
        h.eq(t.kind3, 'point')
        h.eq(t.x3, 111)
        h.eq(t.y3, 222)
        h.eq(t.hist, 3)
        h.eq(t.su_last, 2)
        h.eq(t.su_ex, 4)
        h.eq(t.su_orders, 2)
        no_errors(rt, '自杀攻击')
    end)

    h.test('AI扩展: AttackMoveKill/AttackMoveXY/SuicidePlayer check_full 判定', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local foo = fourCC('hfoo')
            local enemy = Player(4)
            local hall = CreateUnit(enemy, fourCC('htow'), 3000, 0, 0)
            TEST.hall = hall
            InitAssault()
            AddAssault(1, foo)
            TEST.sp_early = SuicidePlayer(enemy, true)   -- 单位未到位 → false
            CreateUnit(Player(0), foo, 0, 0, 0)
            TEST.sp_ready = SuicidePlayer(enemy, true)   -- 1 个步兵到位 → true
            TEST.tp = sim.ctx.ai.captains[1].target_player
            AttackMoveKill(hall)
            TEST.am1 = sim.ctx.ai.attack_move.kind
            TEST.tu = sim.ctx.ai.captains[1].target_unit == hall
            AttackMoveXY(123, 456)
            TEST.am2 = sim.ctx.ai.attack_move.kind
            TEST.ax = sim.ctx.ai.attack_move.x
            TEST.ay = sim.ctx.ai.attack_move.y
            AttackMoveKill(nil)   -- 空目标安全 no-op
            TEST.am3 = sim.ctx.ai.attack_move.kind
            TEST.towered = IsTowered(hall)
        ]])
        h.falsy(t.sp_early, 'check_full=true 且单位未到位时返回 false')
        h.truthy(t.sp_ready)
        h.eq(t.tp, 4)
        h.eq(t.am1, 'unit')
        h.truthy(t.tu)
        h.eq(t.am2, 'point')
        h.eq(t.ax, 123)
        h.eq(t.ay, 456)
        h.eq(t.am3, 'point', 'nil 目标不覆盖上一次攻击指令')
        h.falsy(t.towered)
        no_errors(rt, '攻击指令')
    end)

    -------------------------------------------------------------------
    -- 目标 / 敌情
    -------------------------------------------------------------------
    h.test('AI扩展: 敌人基地发现、敌方扩张、塔与城镇威胁', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local enemy = Player(4)
            local main = CreateUnit(enemy, fourCC('htow'), 3000, 0, 0)
            TEST.main = main
            TEST.exp = CreateUnit(enemy, fourCC('htow'), 5000, 0, 0)
            TEST.tower = CreateUnit(enemy, fourCC('hgtw'), 3100, 0, 0)
            CreateUnit(enemy, fourCC('hbar'), 3200, 0, 0)
            TEST.towered_exp = IsTowered(TEST.exp)   -- 塔在 3100，离 5000 太远
            TEST.exp_before = GetEnemyExpansion() == TEST.exp
            TEST.ally_count = GetAllyCount(enemy)
            StartGetEnemyBase()
            TEST.waiting1 = WaitGetEnemyBase()
            TEST.base_preview = GetEnemyBase() ~= nil
            TEST.enemy_power = GetEnemyPower()
            TEST.threat0 = TownThreatened()
            TEST.ai_building = CreateUnit(Player(0), fourCC('hbar'), 2000, 0, 0)
            TEST.threat1 = TownThreatened()
            TEST.main_towered = IsTowered(TEST.main)
            CreateUnit(enemy, fourCC('hgtw'), 5100, 0, 0)
            TEST.towered_exp2 = IsTowered(TEST.exp)
        ]])
        h.falsy(t.towered_exp, '距离 1900 的塔不保护扩张')
        h.truthy(t.exp_before, 'GetEnemyExpansion 返回次近的敌方大厅')
        h.eq(t.ally_count, 0)
        h.truthy(t.waiting1, 'StartGetEnemyBase 后未满 1 秒时 Wait 为 true（搜索中）')
        h.truthy(t.base_preview, '候选基地在 Start 后即可读（本地宽容）')
        h.truthy(t.enemy_power > 0)
        h.falsy(t.threat0, 'AI 还没有建筑时 TownThreatened 为 false')
        h.truthy(t.threat1, '敌方大厅距 AI 兵营 1000，应判定城镇受威胁')
        h.truthy(t.main_towered, '敌方塔在 main 100 范围内，IsTowered(main) 为 true')
        h.truthy(t.towered_exp2, '把塔放到扩张 100 范围后 IsTowered 为 true')
        no_errors(rt, '敌人基地')

        -- 等待满 1 秒后 WaitGetEnemyBase 变 false
        rt.ctx.sched:advance(1.0)
        local t2 = run(rt, [[
            TEST = {}
            TEST.waiting_after = WaitGetEnemyBase()
            TEST.base = GetEnemyBase() ~= nil
        ]])
        h.falsy(t2.waiting_after)
        h.truthy(t2.base)
        no_errors(rt, '敌人基地等待')
    end)

    h.test('AI扩展: 联盟目标 / 禁止路径 / 泽佩林 / 集结目标', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local u = CreateUnit(Player(4), fourCC('hbar'), 3000, 0, 0)
            SetAllianceTarget(u)
            TEST.target = GetAllianceTarget() == u
            SetAllianceTarget(nil)
            TEST.cleared = GetAllianceTarget()
            TEST.stage_before = sim.ctx.ai.stage_x
            SetStagePoint(11.5, 22.5)
            TEST.stage_x = sim.ctx.ai.stage_x
            TEST.stage_y = sim.ctx.ai.stage_y
            sim.ctx.ai.ready_for_zeppelin = true
            GetZeppelin()
            TEST.get_zep = sim.ctx.ai.get_zeppelin
            PurchaseZeppelin()
            TEST.zeppelin = sim.ctx.ai.zeppelin_purchased
            SetZepNextWave()
            TEST.zep_next = sim.ctx.ai.zep_next_wave
            SetAmphibious()
            DisablePathing()
            TEST.amph = sim.ctx.ai.amphibious
            TEST.path = sim.ctx.ai.pathing_disabled
            AddGuardPost(0, 10, 20)
            AddGuardPost(1, 30, 40)
            TEST.guard_n = #sim.ctx.ai.guard_posts
            FillGuardPosts()
            TEST.guard_filled = sim.ctx.ai.guard_posts[1].filled
            ReturnGuardPosts()
            TEST.guard_returned = sim.ctx.ai.guard_posts_returned
        ]])
        h.truthy(t.target)
        h.eq(t.cleared, nil)
        h.eq(t.stage_x, 11.5)
        h.eq(t.stage_y, 22.5)
        h.truthy(t.get_zep)
        h.eq(t.zeppelin, 1)
        h.truthy(t.zep_next)
        h.truthy(t.amph)
        h.truthy(t.path)
        h.eq(t.guard_n, 2)
        h.truthy(t.guard_filled)
        h.eq(t.guard_returned, 2)
        no_errors(rt, '目标/杂项')
    end)

    -------------------------------------------------------------------
    -- CampaignAI / StandardAI / 选项
    -------------------------------------------------------------------
    h.test('AI扩展: CampaignAI 难度映射、默认开关与周期线程', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            sim.ctx.game.difficulty = 1   -- MAP_DIFFICULTY_NORMAL
            CampaignAI(fourCC('hhou'), function() end)
            TEST.mode = sim.ctx.ai.mode
            TEST.diff = sim.ctx.ai.difficulty
            TEST.initialized = sim.ctx.ai.initialized
            TEST.farm = sim.ctx.ai.racial_farm
            TEST.heroes_cb = type(sim.ctx.ai.hero_levels_callback)
            TEST.target_heroes = sim.ctx.ai.target_heroes
            TEST.units_flee = sim.ctx.ai.units_flee
            TEST.peons_repair = sim.ctx.ai.peons_repair
            TEST.heroes_flee = sim.ctx.ai.heroes_flee
            TEST.groups_flee = sim.ctx.ai.groups_flee
            TEST.slow = sim.ctx.ai.slow_chopping
            TEST.timed = sim.ctx.ai.group_timed_life
            TEST.new_heroes = sim.ctx.ai.new_heroes
            TEST.campaign_ai = sim.ctx.ai.campaign_ai
            TEST.pending = sim.ctx.sched:pending()
            TEST.gold = sim.ctx.ai.campaign_gold_peons
            TEST.wood = sim.ctx.ai.campaign_wood_peons
        ]])
        h.eq(t.mode, 'campaign')
        h.eq(t.diff, 2, 'MAP_DIFFICULTY_NORMAL → AI 的 NORMAL(2)')
        h.truthy(t.initialized)
        h.eq(t.farm, 0x68686F75)
        h.eq(t.heroes_cb, 'function')
        h.falsy(t.target_heroes)
        h.falsy(t.units_flee)
        h.falsy(t.peons_repair)
        h.falsy(t.heroes_flee)
        h.falsy(t.groups_flee)
        h.truthy(t.slow)
        h.falsy(t.timed)
        h.falsy(t.new_heroes)
        h.truthy(t.campaign_ai)
        h.eq(t.pending, 2, 'CampaignAI 启动 CampaignBasics 与 BuildLoop 两个线程')
        h.eq(t.gold, 5)
        h.eq(t.wood, 3)
        no_errors(rt, 'CampaignAI 初始化')

        rt.ctx.sched:advance(2.5)
        no_errors(rt, 'CampaignAI 线程推进')
        local a = rt.ctx.ai
        h.eq(a.harvest[0].gold, 5, 'CampaignBasicsA 按 campaign_gold_peons 采集')
        h.eq(a.harvest[0].wood, 3)
        h.eq(a.harvest[1].gold, 5)
        h.eq(a.harvest[2].wood, 3)
        h.truthy(#a.orders > 0, '线程应记录 FillGuardPosts/ReturnGuardPosts 等指令')
        h.eq(rt.ctx.sched.now, 2.5)

        -- 默认游戏难度 HARD(2) 的 CampaignAI 分支
        local t2 = run(rt, [[
            TEST = {}
            sim.ctx.game.difficulty = 2
            CampaignAI(fourCC('hhou'), nil)
            TEST.diff = sim.ctx.ai.difficulty
            TEST.peons_repair = sim.ctx.ai.peons_repair
            TEST.heroes_cb = type(sim.ctx.ai.hero_levels_callback)
        ]])
        h.eq(t2.diff, 3, 'MAP_DIFFICULTY_HARD → HARD(3)')
        h.truthy(t2.peons_repair)
        h.eq(t2.heroes_cb, 'function', 'heroes 为 nil 时不覆盖已有回调')
        no_errors(rt, 'CampaignAI HARD')
    end)

    h.test('AI扩展: StandardAI 开关、StartThread 线程与 MeleeDifficulty', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            sim.ctx.ai.melee_difficulty = 2   -- MELEE_NORMAL
            function std_attacks()
                sim.ctx.ai.thread_ran = true
                Sleep(1)
                sim.ctx.ai.thread_resumed = true
            end
            StandardAI(nil, nil, std_attacks)
            TEST.mode = sim.ctx.ai.mode
            TEST.initialized = sim.ctx.ai.initialized
            TEST.defend = sim.ctx.ai.defend_player
            TEST.groups = sim.ctx.ai.groups_flee
            TEST.buy = sim.ctx.ai.heroes_buy_items
            TEST.hflee = sim.ctx.ai.heroes_flee
            TEST.take = sim.ctx.ai.heroes_take_items
            TEST.injured = sim.ctx.ai.ignore_injured
            TEST.repair = sim.ctx.ai.peons_repair
            TEST.smart = sim.ctx.ai.smart_artillery
            TEST.target = sim.ctx.ai.target_heroes
            TEST.units = sim.ctx.ai.units_flee
            TEST.watch = sim.ctx.ai.watch_mega_targets
            TEST.ran = sim.ctx.ai.thread_ran
            TEST.resumed = sim.ctx.ai.thread_resumed
            TEST.captains = sim.ctx.ai.captains.created
            TEST.melee_ai = sim.ctx.ai.melee_ai
            TEST.campaign_ai = sim.ctx.ai.campaign_ai
            TEST.pending = sim.ctx.sched:pending()
        ]])
        h.eq(t.mode, 'melee')
        h.truthy(t.initialized)
        h.truthy(t.defend)
        h.truthy(t.groups)
        h.truthy(t.buy)
        h.truthy(t.hflee)
        h.truthy(t.take)
        h.truthy(t.injured)
        h.truthy(t.repair)
        h.truthy(t.smart)
        h.truthy(t.target)
        h.truthy(t.units)
        h.truthy(t.watch)
        h.truthy(t.ran, 'StartThread 应立即执行到第一次 Sleep')
        h.eq(t.resumed, nil)
        h.truthy(t.captains)
        h.truthy(t.melee_ai)
        h.falsy(t.campaign_ai)
        h.eq(t.pending, 1, 'Sleep(1) 留下一个待恢复线程事件')
        no_errors(rt, 'StandardAI')

        rt.ctx.sched:advance(1.2)
        h.truthy(rt.ctx.ai.thread_resumed, '推进虚拟时间后 StartThread 线程继续执行')
        no_errors(rt, 'StartThread 恢复')

        -- MELEE_NEWBIE：多个开关翻转
        local t2 = run(rt, [[
            TEST = {}
            sim.ctx.ai.melee_difficulty = 1
            StandardAI(nil, nil, nil)
            TEST.melee = MeleeDifficulty()
            TEST.groups = sim.ctx.ai.groups_flee
            TEST.buy = sim.ctx.ai.heroes_buy_items
            TEST.smart = sim.ctx.ai.smart_artillery
            TEST.target = sim.ctx.ai.target_heroes
            TEST.units = sim.ctx.ai.units_flee
            TEST.watch = sim.ctx.ai.watch_mega_targets
        ]])
        h.eq(t2.melee, 1)
        h.falsy(t2.groups)
        h.falsy(t2.buy)
        h.falsy(t2.smart)
        h.falsy(t2.target)
        h.falsy(t2.units)
        h.truthy(t2.watch)
        no_errors(rt, 'StandardAI NEWBIE')
    end)

    h.test('AI扩展: 选项开关、采集分配与 SetReplacements', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            SetTargetHeroes(true)
            SetPeonsRepair(true)
            SetRandomPaths(true)
            SetDefendPlayer(true)
            SetHeroesFlee(false)
            SetHeroesBuyItems(true)
            SetWatchMegaTargets(true)
            SetIgnoreInjured(true)
            SetHeroesTakeItems(true)
            SetUnitsFlee(false)
            SetGroupsFlee(false)
            SetSlowChopping(true)
            SetCaptainChanges(false)
            SetSmartArtillery(true)
            SetReplacementCount(3)
            GroupTimedLife(false)
            SetFormGroupTimeouts(false)
            DoCampaignFarms(false)
            SetWoodPeons(7)
            SetGoldPeons(4)
            SetHarvestLumber(false)
            SetInitialWave(11)
            AddSleepSeconds(4)
            SetZepNextWave()
            SetNewHeroes(true)

            TEST.th = sim.ctx.ai.target_heroes
            TEST.pr = sim.ctx.ai.peons_repair
            TEST.rp = sim.ctx.ai.random_paths
            TEST.dp = sim.ctx.ai.defend_player
            TEST.hf = sim.ctx.ai.heroes_flee
            TEST.hb = sim.ctx.ai.heroes_buy_items
            TEST.wm = sim.ctx.ai.watch_mega_targets
            TEST.ii = sim.ctx.ai.ignore_injured
            TEST.ht = sim.ctx.ai.heroes_take_items
            TEST.uf = sim.ctx.ai.units_flee
            TEST.gf = sim.ctx.ai.groups_flee
            TEST.sc = sim.ctx.ai.slow_chopping
            TEST.cc = sim.ctx.ai.captain_changes
            TEST.sa = sim.ctx.ai.smart_artillery
            TEST.repl = sim.ctx.ai.replacement_count
            TEST.gtl = sim.ctx.ai.group_timed_life
            TEST.fgt = sim.ctx.ai.form_group_timeouts
            TEST.dcf = sim.ctx.ai.do_campaign_farms
            TEST.peons = sim.ctx.ai.campaign_wood_peons .. '/' .. sim.ctx.ai.campaign_gold_peons
            TEST.hl = sim.ctx.ai.harvest_lumber
            TEST.sleep = sim.ctx.ai.sleep_seconds
            TEST.init_wave = sim.ctx.ai.initial_wave
            TEST.nh = sim.ctx.ai.new_heroes
            TEST.zep = sim.ctx.ai.zep_next_wave

            ClearHarvestAI()
            HarvestGold(0, 4)
            HarvestWood(0, 2)
            TEST.h0g = sim.ctx.ai.harvest[0].gold
            TEST.h0w = sim.ctx.ai.harvest[0].wood
            StopGathering()
            TEST.stopped = sim.ctx.ai.gathering_stopped
            TEST.harvest_after_stop = next(sim.ctx.ai.harvest)
            InitAI()
            TEST.sleep_reset = sim.ctx.ai.sleep_seconds
            TEST.initialized = sim.ctx.ai.initialized

            sim.ctx.ai.difficulty = 1
            SetReplacements(1, 2, 3)
            TEST.repl_easy = sim.ctx.ai.replacement_count
            sim.ctx.ai.difficulty = 2
            SetReplacements(1, 2, 3)
            TEST.repl_normal = sim.ctx.ai.replacement_count
            sim.ctx.ai.difficulty = 3
            SetReplacements(1, 2, 3)
            TEST.repl_hard = sim.ctx.ai.replacement_count
        ]])
        for _, key in ipairs { 'th', 'pr', 'rp', 'dp', 'hb', 'wm', 'ii', 'ht', 'sc', 'sa', 'nh', 'zep' } do
            -- 这些开关被设成了 true 或其反转
            h.truthy(t[key], key)
        end
        h.falsy(t.hf)
        h.falsy(t.uf)
        h.falsy(t.gf)
        h.falsy(t.cc)
        h.falsy(t.gtl)
        h.falsy(t.fgt)
        h.falsy(t.dcf)
        h.falsy(t.hl)
        h.eq(t.repl, 3)
        h.eq(t.peons, '0/4', 'SetHarvestLumber(false) 把木材农民设为 0')
        h.eq(t.sleep, 15)
        h.eq(t.init_wave, 11)
        h.eq(t.h0g, 4)
        h.eq(t.h0w, 2)
        h.truthy(t.stopped)
        h.eq(t.harvest_after_stop, nil)
        h.eq(t.sleep_reset, 0)
        h.truthy(t.initialized)
        h.eq(t.repl_easy, 1)
        h.eq(t.repl_normal, 2)
        h.eq(t.repl_hard, 3)
        no_errors(rt, '选项开关')
    end)

    -------------------------------------------------------------------
    -- 扩张 / 采集 / 反召唤
    -------------------------------------------------------------------
    h.test('AI扩展: 扩张规划 SetExpansion/StartExpansion/MeleeTownHall 与反召唤', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local p = Player(0)
            local htow, hbar, hhou = fourCC('htow'), fourCC('hbar'), fourCC('hhou')
            TEST.peon = CreateUnit(p, fourCC('hpea'), 100, 0, 0)
            TEST.exp_peon = GetExpansionPeon() ~= nil
            TEST.set_exp = SetExpansion(TEST.peon, htow)
            TEST.town1_hall = TownHasHall(1)
            TEST.exp_build_town = sim.ctx.ai.expansion_build and sim.ctx.ai.expansion_build.town
            TEST.next1 = GetNextExpansion()

            TEST.start_exp = StartExpansion(2, htow)
            TEST.town2_hall = TownHasHall(2)
            TEST.next2 = GetNextExpansion()
            TEST.exp_build_town2 = sim.ctx.ai.expansion_build and sim.ctx.ai.expansion_build.town

            MeleeTownHall(3, htow)
            TEST.mth_len = sim.ctx.ai.build_length
            TEST.mth_town = sim.ctx.ai.build_town[0]
            TEST.mth_unit = sim.ctx.ai.build_item[0]
            TEST.mth_qty = sim.ctx.ai.build_qty[0]

            GuardSecondary(1, 2, fourCC('hfoo'))
            TEST.gs_len = sim.ctx.ai.build_length
            TEST.gs_town = sim.ctx.ai.build_town[1]
            TEST.gs_qty = sim.ctx.ai.build_qty[1]

            InitBuildArray()
            BasicExpansion(true, htow)
            TEST.be_len = sim.ctx.ai.build_length
            TEST.be_type = sim.ctx.ai.build_type[0]
            TEST.be_qty = sim.ctx.ai.build_qty[0]

            -- 反召唤：GetBuilding 逐个清掉 AI 的建筑
            CreateUnit(p, hbar, 0, 0, 0)
            CreateUnit(p, hhou, 0, 0, 0)
            TEST.building_before = GetBuilding(p) ~= nil
            UnsummonAll()
            TEST.building_after = GetBuilding(p) ~= nil
            TEST.unsummoned = sim.ctx.ai.unsummoned
        ]])
        h.truthy(t.exp_peon)
        h.truthy(t.set_exp)
        h.truthy(t.town1_hall)
        h.eq(t.exp_build_town, 1)
        h.eq(t.next1, 2)
        h.truthy(t.start_exp)
        h.truthy(t.town2_hall)
        h.eq(t.next2, 3)
        h.eq(t.exp_build_town2, 2)
        h.eq(t.mth_len, 1)
        h.eq(t.mth_town, 3)
        h.eq(t.mth_unit, 0x68746F77)
        h.eq(t.mth_qty, 1)
        h.eq(t.gs_len, 2)
        h.eq(t.gs_town, 1)
        h.eq(t.gs_qty, 2)
        h.eq(t.be_len, 1)
        h.eq(t.be_type, 3)
        h.eq(t.be_qty, 1)
        h.truthy(t.building_before)
        h.falsy(t.building_after)
        h.eq(t.unsummoned, 2)
        no_errors(rt, '扩张/反召唤')
    end)

    -------------------------------------------------------------------
    -- 英雄 / 技能
    -------------------------------------------------------------------
    h.test('AI扩展: PickMeleeHero / SkillArrays / SetSkillArray / 英雄等级', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            local ai = sim.ctx.api.modules['jass.ai']
            local h = CreateUnit(Player(0), fourCC('Hamg'), 0, 0, 0)
            TEST.hero_level = GetHeroLevelAI()
            TEST.hero_id = GetHeroId()
            TEST.hamg = ai.ARCHMAGE
            TEST.hero_same = GetHeroId() == ai.ARCHMAGE

            local picked = PickMeleeHero(RACE_ORC)
            TEST.pick = picked
            TEST.pick_is_orc = picked == ai.BLADE_MASTER or picked == ai.FAR_SEER
                or picked == ai.TAUREN_CHIEF or picked == ai.SHADOW_HUNTER
            TEST.hero_id2 = sim.ctx.ai.hero_id2
            TEST.hero_id3 = sim.ctx.ai.hero_id3
            TEST.distinct = picked ~= sim.ctx.ai.hero_id2 and picked ~= sim.ctx.ai.hero_id3

            sim.ctx.ai.skill = { [1] = 101, [2] = 202, [3] = 303 }
            SetSkillArray(1, sim.ctx.ai.hero_id)
            sim.ctx.ai.hero_level = 3
            TEST.skill = SkillArrays()
            TEST.max_level = sim.ctx.ai.max_hero_level
            TEST.skills1_3 = sim.ctx.ai.skills1[3]

            SetSkillArray(2, sim.ctx.ai.hero_id)   -- 不匹配 hero_id2 → 不复制
            TEST.skills2_3 = sim.ctx.ai.skills2[3]

            local u2 = CreateUnit(Player(0), fourCC('Hpal'), 100, 0, 0)   -- 另一个英雄
            TEST.hero_level2 = GetHeroLevelAI()   -- 仍由 hero_level 覆盖值 3 决定
            sim.ctx.ai.hero_level = nil
            TEST.hero_level3 = GetHeroLevelAI()

            local cb = function() end
            sim.ctx.api.modules['jass.ai'].SetHeroLevels(cb)
            TEST.cb = sim.ctx.ai.hero_levels_callback == cb
            SetNewHeroes(true)
            TEST.new_heroes = sim.ctx.ai.new_heroes

            AwaitMeleeHeroes()
            TEST.two = sim.ctx.ai.two_heroes
            TEST.human_pick = PickMeleeHero(RACE_HUMAN)
            TEST.human_pick_ok = TEST.human_pick == ai.ARCHMAGE or TEST.human_pick == ai.MTN_KING
                or TEST.human_pick == ai.PALADIN or TEST.human_pick == ai.BLOOD_MAGE
        ]])
        h.truthy(t.hero_level > 0, '英雄单位的 level 可被 GetHeroLevelAI 读到')
        h.truthy(t.hero_same)
        h.eq(t.hero_id, 0x48616D67)   -- 'Hamg'
        h.truthy(t.pick_is_orc)
        h.truthy(t.distinct, 'PickMeleeHero 选出的三个英雄互不重复')
        h.eq(t.skill, 303)
        h.eq(t.max_level, 3)
        h.eq(t.skills1_3, 303)
        h.eq(t.skills2_3, nil, '索引 2 的 SetSkillArray 需要 hero_id2 匹配')
        h.eq(t.hero_level2, 3)
        h.truthy(t.hero_level3 > 0, '清掉覆盖值后按真实英雄单位等级读取')
        h.truthy(t.cb)
        h.truthy(t.new_heroes)
        h.truthy(t.human_pick_ok)
        no_errors(rt, '英雄技能')
    end)

    -------------------------------------------------------------------
    -- 顶层阻塞函数安全返回
    -------------------------------------------------------------------
    h.test('AI扩展: 顶层调用永久循环会安全返回，Sleep 不阻塞并记账', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            SleepForever()
            TEST.trunc_sf = sim.ctx.ai.loop_truncated
            BuildLoop()
            TEST.trunc_bl = sim.ctx.ai.loop_truncated
            CampaignBasics()
            TEST.trunc_cb = sim.ctx.ai.loop_truncated
            TEST.now_before = sim.ctx.sched.now
            SuicideUnits(0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
            TEST.now_after = sim.ctx.sched.now
            TEST.mass = sim.ctx.ai.mass_suicide
            TEST.skip = sim.ctx.ai.sleep_skipped
            TEST.after_skip = true
            Sleep(0.5)
            TEST.skip2 = sim.ctx.ai.sleep_skipped
            SuicideSleep(5)
            TEST.sleep = sim.ctx.ai.sleep_seconds
        ]])
        h.eq(t.trunc_sf, 'SleepForever')
        h.eq(t.trunc_bl, 'BuildLoop')
        h.eq(t.trunc_cb, 'CampaignBasics')
        h.eq(t.now_before, 0)
        h.eq(t.now_after, 0, '顶层阻塞调用不应推进虚拟时钟')
        h.truthy(t.mass)
        h.truthy(t.skip > 0)
        h.truthy(t.skip2 > t.skip)
        h.eq(t.sleep, -5, 'SuicideSleep 从 sleep_seconds 扣减')
        no_errors(rt, '顶层安全返回')
    end)

    h.test('AI扩展: 常用工具函数 Min/Max/PlayerEx 与空目标安全处理', function()
        local rt = h.runtime()
        local t = run(rt, [[
            TEST = {}
            TEST.min1 = Min(-3, 2)
            TEST.min2 = Min(7, 7)
            TEST.max1 = Max(-3, 2)
            TEST.max2 = Max(7, 7)
            TEST.pex1 = PlayerEx(1) == Player(0)
            TEST.pex12 = PlayerEx(12) == Player(11)
            TEST.unit_alive_nil = UnitAlive(nil)
            TEST.unit_invis_nil = UnitInvis(nil)
            TEST.unsummon_nil = Unsummon(nil)
            TEST.attack_nil = AttackMoveKill(nil)
            TEST.sleep_until_nil = SleepUntilTargetDead(nil)
            TEST.reform_nil = ReformUntilTargetDead(nil)
            TEST.clear_harvest = ClearHarvestAI()
            TEST.ignored = IgnoredUnits(fourCC('hfoo'))
            TEST.town_bad = TownHasHall(9)
            TEST.town_bad2 = TownHasMine(9)
            TEST.skill_no_hero = SkillArrays()
        ]])
        h.eq(t.min1, -3)
        h.eq(t.min2, 7)
        h.eq(t.max1, 2)
        h.eq(t.max2, 7)
        h.truthy(t.pex1)
        h.truthy(t.pex12)
        h.falsy(t.unit_alive_nil)
        h.falsy(t.unit_invis_nil)
        h.eq(t.unsummon_nil, nil)
        h.eq(t.attack_nil, nil)
        h.eq(t.sleep_until_nil, nil)
        h.eq(t.reform_nil, nil)
        h.eq(t.ignored, 0)
        h.falsy(t.town_bad)
        h.falsy(t.town_bad2)
        h.eq(t.skill_no_hero, 0)
        no_errors(rt, '工具函数')
    end)
end

return define
