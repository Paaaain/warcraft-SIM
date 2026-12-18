-- sim/natives/ai.lua — common.ai 全部 243 个 native 的本地状态实现
--
-- 目标：jass.ai 覆盖率达到 100%，并让常见 AI 脚本的控制流外壳（CampaignAI / StandardAI、
-- 建造顺序、攻击波、船长、目标、睡眠与命令队列）有一致、可读回的状态。
-- 这不是完整的魔兽 AI 引擎：没有寻路、工人调度、真正的建造/训练队列与战斗指挥。
-- 复杂战略规划退化为确定性的单次状态变更（见对应函数上的注释）。
--
-- 状态布局（全部懒初始化、跟随 Runtime 的 ctx 隔离）：
--
--   ctx.ai = {
--     player = 0,                       -- GetAiPlayer() 的 0 基玩家下标（可用 ctx.cfg.ai_player 预设）
--     initialized, mode, campaign_ai, melee_ai,   -- InitAI / SetCampaignAI / SetMeleeAI
--     difficulty = NORMAL,              -- CampaignAI 的 EASY/NORMAL/HARD/INSANE
--     melee_difficulty = MELEE_NORMAL,  -- MeleeDifficulty()
--     sleep_seconds, initial_wave,      -- SetInitialWave / AddSleepSeconds / SuicideSleep
--     build_length, build_qty[], build_type[], build_item[], build_town[],  -- 0 基，同 common.ai
--     harass_length, harass_qty[], harass_max[], harass_units[],            -- 0 基，同 common.ai
--     assault_length/assault_qty/assault_max/assault_units,                 -- harass_* 的同表别名
--     defense_length, defense_qty[], defense_units[],                       -- 0 基，同 common.ai
--     captains = { [ATTACK_CAPTAIN]=..., [DEFENSE_CAPTAIN]=... },           -- 两队船长/攻击组
--     towns = { [0]={hall=true,mine=true,x=0,y=0,gold=0},
--               [1..3]={hall=false,mine=true,...} },                        -- 主城 + 3 个带矿扩张点
--     produce = { ['<id>:<town>'] = { qty, id, town, time } },               -- SetProduce 的目标数量
--     upgrade_levels = { [upgid]=n }, upgrade_orders = {...},
--     guard_posts = { {id,x,y,filled}, ... },
--     alliance_target, enemy_base, enemy_expansion, expansion_foe, mega_target,
--     enemy_base_started/enemy_base_pending/enemy_base_ready_at,
--     town_threatened, enemy_power, ignored_units = { [unitid]=n },
--     exp_seen, stage_x/stage_y, town_spot, expansion_peon, expansion_build,
--     orders = {...}, last_order, attack_move, attack_moves, last_suicide, suicide_history,
--     suicide_unit_orders, last_suicide_unit, last_form_group, last_melee_attack,
--     merges, conversions, unsummoned, loop_truncated, sleep_skipped,
--     commands = { {command=, data=, time=}, ... },  -- 与 ctx.game.ai.players[pid].commands 同表
--   }
--
-- 关键简化（也是与真实引擎的差异）：
--   * SetProduce 只记录“希望拥有的数量”，不凭空生成单位。GetUnitCount / GetTownUnitCount /
--     GetPlayerUnitTypeCount 按真实引擎语义把排队目标计入（GetUnitCountDone / TownCountDone 只统计
--     世界里已存在的存活单位）；单位真的创建出来之后 pending 自动回落。
--   * 城镇按坐标取最近者（0 号主城在原点，1..3 号扩张点带矿无大厅）。TownHasHall 先看
--     ctx.ai.towns，再回退到“最近城镇对齐的己方大厅建筑”。
--   * 船长：AddAssault 把需求累加到攻击船长 desired；AddDefenders 按单位类型幂等设定防御船长
--     desired；成员数从 AI 实际拥有的存活单位中预留（防御优先）。因此 CreateUnit 之后重新
--     AddAssault / 查询 CaptainIsFull 会自然变 true。Captain* 查询与命令默认作用于攻击船长；
--     CaptainInCombat(flag) 选择检查哪一队（不改变后续调用的默认攻击船长）。
--   * Sleep 只有在调度器线程（计时器/触发器/StartThread）里才真正让出等待；从 rt:run_source
--     顶层直接调用时不阻塞，只记入 sleep_skipped。BuildLoop / CampaignBasics / SleepForever /
--     SuicideUnits 等永久循环在顶层只执行一遍，在 StartThread 线程中按真实节奏 Sleep。
--   * CampaignAI / StandardAI 会按 common.ai 的流程启动 CampaignBasics 与 BuildLoop 线程
--     （StartThread 用 sched:spawn_now，立即执行到第一次 Sleep）。
--   * SingleMeleeAttack / CreepAttackEx / GetEnemyBase 等只做确定性的最小推演；可用
--     ctx.ai.enemy_base / expansion_foe / mega_target / town_threatened / enemy_power 等字段
--     直接注入目标或覆盖查询结果。
--   * 不修改其它模块、不读写文件系统、不调用通用层 stub。

local H = require 'sim.check'

local R = {}

function R.install(ctx, api)
    local C = api.modules['jass.common'] or {}
    local A = api.modules['jass.ai'] or {}

    -------------------------------------------------------------------
    -- 常量（api_db 中均有；这里带兜底，防止裁剪）
    -------------------------------------------------------------------
    local EASY = A.EASY or 1
    local NORMAL = A.NORMAL or 2
    local HARD = A.HARD or 3
    local INSANE = A.INSANE or 4
    local MELEE_NEWBIE = A.MELEE_NEWBIE or 1
    local MELEE_NORMAL = A.MELEE_NORMAL or 2
    local MELEE_INSANE = A.MELEE_INSANE or 3
    local ATTACK_CAPTAIN = A.ATTACK_CAPTAIN or 1
    local DEFENSE_CAPTAIN = A.DEFENSE_CAPTAIN or 2
    local BOTH_CAPTAINS = A.BOTH_CAPTAINS or 3
    local BUILD_UNIT = A.BUILD_UNIT or 1
    local BUILD_UPGRADE = A.BUILD_UPGRADE or 2
    local BUILD_EXPAND = A.BUILD_EXPAND or 3

    local PS_GOLD = C.PLAYER_STATE_RESOURCE_GOLD or 1
    local PS_LUMBER = C.PLAYER_STATE_RESOURCE_LUMBER or 2
    local PS_FOOD_USED = C.PLAYER_STATE_RESOURCE_FOOD_USED or 5
    local PS_FOOD_CAP = C.PLAYER_STATE_RESOURCE_FOOD_CAP or 4
    local ALLIANCE_PASSIVE = C.ALLIANCE_PASSIVE or 0
    local NEUTRAL_AGGRESSIVE = C.PLAYER_NEUTRAL_AGGRESSIVE or 12
    local RACE_HUMAN = C.RACE_HUMAN or 1
    local RACE_ORC = C.RACE_ORC or 2
    local RACE_UNDEAD = C.RACE_UNDEAD or 3
    local RACE_NIGHTELF = C.RACE_NIGHTELF or 4

    local TOWN_SITES = {
        [0] = { x = 0, y = 0 },
        [1] = { x = 2048, y = 0 },
        [2] = { x = 0, y = 2048 },
        [3] = { x = -2048, y = 0 },
    }
    local TOWER_RADIUS_SQ = 1024 * 1024
    local THREAT_RADIUS_SQ = 1024 * 1024
    local HISTORY_LIMIT = 256

    -- 前向声明：下面互相引用的局部函数（避免落成全局名污染 _G）
    local get_town_unit_count
    local is_ally_index
    local set_expansion_impl

    -- 大厅类建筑（用于 GetEnemyBase / GetEnemyExpansion / TownHasHall 回退判断）
    local HALL_IDS = {}
    for _, name in ipairs {
        'TOWN_HALL', 'KEEP', 'CASTLE',
        'GREAT_HALL', 'STRONGHOLD', 'FORTRESS',
        'NECROPOLIS_1', 'NECROPOLIS_2', 'NECROPOLIS_3',
        'TREE_LIFE', 'TREE_AGES', 'TREE_ETERNITY',
    } do
        if type(A[name]) == 'number' then HALL_IDS[A[name]] = true end
    end

    -- 工人类型（用于 GetExpansionPeon / 回退判断）；另外会看 SLK 的采集技能标记
    local WORKER_IDS = {}
    for _, name in ipairs {
        'PEASANT', 'PEON', 'ACOLYTE', 'WISP', 'BLOOD_PEASANT', 'CHAOS_PEON',
    } do
        if type(A[name]) == 'number' then WORKER_IDS[A[name]] = true end
    end

    -------------------------------------------------------------------
    -- 基础小工具
    -------------------------------------------------------------------
    local function clamp_index(value)
        local n = tonumber(value)
        if not n then return 0 end
        n = math.floor(n)
        if n < 0 then n = 0 end
        if n > 15 then n = 15 end
        return n
    end

    local function in_thread()
        return ctx.sched ~= nil and ctx.sched.current_co ~= nil
    end

    local function as_int(value, default)
        local n = tonumber(value)
        if n == nil then return default or 0 end
        return math.tointeger(n) or math.floor(n)
    end

    local function player_st(a)
        local states = ctx.player_by_id
        if not states then return nil end
        return states[clamp_index(a.player or 0)]
    end

    local function player_state_of(player, where)
        local proxy = H.handle(ctx, player, 'player', where)
        local st = ctx:player_state(proxy)
        if not st then error(where .. ': 无效玩家句柄', 3) end
        return st
    end

    local function player_proxy_of(index)
        return ctx:player(clamp_index(index))
    end

    local function player_state_field(st, state_id, field, default)
        if not st then return default end
        if st.player_state and st.player_state[state_id] ~= nil then
            return st.player_state[state_id]
        end
        local v = st[field]
        if v == nil then return default end
        return v
    end

    local function slk_unit_rec(type_id)
        local slk = ctx.slk
        local tbl = slk and slk.unit
        if not tbl then return nil end
        local rec = rawget(tbl, type_id)
        if rec and not rec.__auto then return rec end
        return nil
    end

    local function slk_upgrade_rec(type_id)
        local slk = ctx.slk
        local tbl = slk and slk.upgrade
        if not tbl then return nil end
        local rec = rawget(tbl, type_id)
        if rec and not rec.__auto then return rec end
        return nil
    end

    local function unit_info(type_id)
        local info = ctx.unit_types and ctx.unit_types[type_id]
        if info then return info end
        local ok, got = pcall(ctx.unit_type_info, ctx, type_id)
        if ok and type(got) == 'table' then return got end
        return {}
    end

    local function is_building_type(type_id)
        return unit_info(type_id).building == true
    end

    local function is_hall_type(type_id)
        if HALL_IDS[type_id] then return true end
        -- 自定大厅（地图物编）：是建筑且名字/能力里带 town hall 特征的情况不易判断，
        -- 这里只认 common.ai 的固定大厅 rawcode，其它建筑在 GetEnemyBase 里作为回退候选。
        return false
    end

    local function is_worker_type(type_id)
        if WORKER_IDS[type_id] then return true end
        local rec = slk_unit_rec(type_id)
        local abil = rec and rec.abilList
        if type(abil) == 'string' and (abil:find('Ahar', 1, true) or abil:find('Ahrl', 1, true)) then
            return true
        end
        return false
    end

    -------------------------------------------------------------------
    -- state 构造函数
    -------------------------------------------------------------------
    local function new_roster(kind)
        return {
            kind = kind,
            requests = {},             -- 攻击组：AddAssault 的追加请求 { qty, id }
            desired = {},              -- [unitid] = 期望数量
            desired_total = 0,
            members = {},              -- [unitid] = 已预留的存活单位数
            member_total = 0,
            home_x = 0.0, home_y = 0.0,
            x = 0.0, y = 0.0,
            at_home = true,
            at_goal = false,
            retreating = false,
            in_combat = false,
            target_x = nil, target_y = nil,
            target_player = nil,       -- player state index
            target_player_units = nil, -- player state index
            target_unit = nil,
            target_mode = 'home',
            -- 留 nil 时按真实单位 HP/MP 计算，可注入 0..100 的整数覆盖查询
            readiness = nil, readiness_hp = nil, readiness_ma = nil,
        }
    end

    local function new_captains()
        return {
            created = false,
            created_at = nil,
            active = ATTACK_CAPTAIN,
            last_combat_query = nil,
            -- [unitid] = 先认领该类型单位的船长；先到先得，后续 AddAssault/AddDefenders 不互相偷人
            claims = {},
            [ATTACK_CAPTAIN] = new_roster('attack'),
            [DEFENSE_CAPTAIN] = new_roster('defense'),
        }
    end

    local function new_towns()
        local towns = {}
        for idx = 0, 3 do
            towns[idx] = {
                hall = (idx == 0),
                hall_type = (idx == 0) and A.TOWN_HALL or nil,
                mine = true,
                gold = 0,
                x = TOWN_SITES[idx].x,
                y = TOWN_SITES[idx].y,
            }
        end
        return towns
    end

    local function default_state()
        local build_qty, build_type, build_item, build_town = {}, {}, {}, {}
        local harass_qty, harass_max, harass_units = {}, {}, {}
        local defense_qty, defense_units = {}, {}
        return {
            __ai_state = false,
            -- 身份 / 模式
            player = clamp_index((ctx.cfg and ctx.cfg.ai_player) or 0),
            initialized = false,
            mode = nil,
            campaign_ai = false,
            melee_ai = false,
            difficulty = NORMAL,
            melee_difficulty = MELEE_NORMAL,
            debug = false,
            trace_on = true,
            -- common.ai 全局变量（同名镜像，便于读回）
            racial_farm = A.racial_farm or A.HOUSE or 0,
            hero_id = A.hero_id or A.ARCHMAGE or 0,
            hero_id2 = A.hero_id2 or A.MTN_KING or 0,
            hero_id3 = A.hero_id3 or A.PALADIN or 0,
            hero_level = nil,       -- 可选的 GetHeroLevelAI 覆盖值
            max_hero_level = 0,
            two_heroes = false,
            take_exp = false,
            allow_air_creeps = false,
            min_creeps = -1,
            max_creeps = -1,
            get_zeppelin = false,
            ready_for_zeppelin = true,
            zep_next_wave = false,
            allow_signal_abort = false,
            gold_buffer = 0,
            total_gold = 0,
            total_wood = 0,
            campaign_gold_peons = 5,
            campaign_wood_peons = 3,
            campaign_basics_speed = 5,
            harvest_town1 = true,
            harvest_town2 = true,
            harvest_town3 = true,
            do_campaign_farms = true,
            build_campaign_attackers = true,
            form_group_timeouts = true,
            harvest_lumber = true,
            -- 选项开关（Set* 写，读回 ctx.ai.<name>）
            target_heroes = false,
            peons_repair = false,
            random_paths = false,
            defend_player = false,
            heroes_flee = true,
            heroes_buy_items = false,
            watch_mega_targets = false,
            ignore_injured = false,
            heroes_take_items = false,
            units_flee = true,
            groups_flee = true,
            slow_chopping = false,
            captain_changes = true,
            smart_artillery = false,
            group_timed_life = true,
            new_heroes = false,
            replacement_count = 0,
            amphibious = false,
            pathing_disabled = false,
            gathering_stopped = false,
            -- 时间 / 睡眠
            sleep_seconds = 0,
            initial_wave = nil,
            sleep_skipped = 0,
            -- 0 基计划数组（与 common.ai 全局一致）
            build_length = 0,
            build_qty = build_qty,
            build_type = build_type,
            build_item = build_item,
            build_town = build_town,
            harass_length = 0,
            harass_qty = harass_qty,
            harass_max = harass_max,
            harass_units = harass_units,
            assault_length = 0,
            assault_qty = harass_qty,
            assault_max = harass_max,
            assault_units = harass_units,
            defense_length = 0,
            defense_qty = defense_qty,
            defense_units = defense_units,
            -- 技能数组（SetSkillArray / SkillArrays）
            skill = {},
            skills1 = {},
            skills2 = {},
            skills3 = {},
            hero_levels_callback = nil,
            -- 船长 / 城镇
            captains = new_captains(),
            towns = new_towns(),
            town_spot = nil,
            next_expansion = nil,
            expansion_x = nil,
            expansion_y = nil,
            expansion_peon = nil,
            expansion_build = nil,
            -- 目标 / 营地
            alliance_target = nil,
            enemy_base = nil,
            enemy_base_started = false,
            enemy_base_pending = false,
            enemy_base_ready_at = 0,
            enemy_expansion = nil,
            expansion_foe = nil,
            mega_target = nil,
            enemy_power = nil,
            town_threatened = nil,
            ignored_units = {},
            exp_seen = 0,
            stage_x = nil,
            stage_y = nil,
            zep_wave = nil,
            zeppelin_purchased = 0,
            -- 生产 / 升级 / 守卫
            produce = {},
            upgrade_levels = {},
            upgrade_orders = {},
            guard_posts = {},
            -- 采集状态
            harvest = {},
            -- 记录（测试/报告可读）
            orders = {},
            last_order = nil,
            attack_move = nil,
            attack_moves = {},
            last_suicide = nil,
            suicide_history = {},
            last_suicide_unit = nil,
            suicide_unit_orders = {},
            last_form_group = nil,
            last_melee_attack = nil,
            last_target_sleep = nil,
            merges = {},
            conversions = {},
            unsummoned = 0,
            loop_truncated = nil,
            -- 命令队列：由 state() 与 ctx.game.ai.players[player].commands 对齐
            commands = nil,
        }
    end

    local function sync_assault_alias(a)
        a.assault_length = a.harass_length or 0
        a.assault_qty = a.harass_qty
        a.assault_max = a.harass_max
        a.assault_units = a.harass_units
    end

    local function ensure_captains(a)
        if type(a.captains) ~= 'table' then a.captains = new_captains() end
        local cp = a.captains
        if type(cp[ATTACK_CAPTAIN]) ~= 'table' then cp[ATTACK_CAPTAIN] = new_roster('attack') end
        if type(cp[DEFENSE_CAPTAIN]) ~= 'table' then cp[DEFENSE_CAPTAIN] = new_roster('defense') end
        for _, which in ipairs { ATTACK_CAPTAIN, DEFENSE_CAPTAIN } do
            local roster = cp[which]
            local defaults = new_roster(which == ATTACK_CAPTAIN and 'attack' or 'defense')
            for k, v in pairs(defaults) do
                if roster[k] == nil then roster[k] = v end
            end
            roster.requests = roster.requests or {}
            roster.desired = roster.desired or {}
            roster.members = roster.members or {}
        end
        if cp.active == nil then cp.active = ATTACK_CAPTAIN end
        if type(cp.claims) ~= 'table' then cp.claims = {} end
    end

    local function attach_command_queue(a)
        local g = ctx.game
        if type(g.ai) ~= 'table' then
            g.ai = { players = {}, history = {}, commands = {} }
        end
        local ga = g.ai
        if type(ga.players) ~= 'table' then ga.players = {} end
        if type(ga.history) ~= 'table' then ga.history = {} end
        if type(ga.commands) ~= 'table' then ga.commands = {} end
        local pid = clamp_index(a.player or 0)
        local rec = ga.players[pid]
        if type(rec) ~= 'table' then
            rec = { paused = false, commands = {} }
            ga.players[pid] = rec
        end
        if type(rec.commands) ~= 'table' then rec.commands = {} end
        a.commands = rec.commands
    end

    local function state()
        local a = ctx.ai
        if type(a) == 'table' and a.__ai_state == true then
            return a
        end
        local d = default_state()
        if type(a) ~= 'table' then
            a = d
            ctx.ai = a
        else
            for k, v in pairs(d) do
                if a[k] == nil then a[k] = v end
            end
            -- 用户可能预置了 assault_* 而没给 harass_*：统一到同一张表
            if type(a.harass_qty) ~= 'table' then
                a.harass_qty = type(a.assault_qty) == 'table' and a.assault_qty or {}
            end
            if type(a.harass_max) ~= 'table' then
                a.harass_max = type(a.assault_max) == 'table' and a.assault_max or {}
            end
            if type(a.harass_units) ~= 'table' then
                a.harass_units = type(a.assault_units) == 'table' and a.assault_units or {}
            end
            a.__ai_state = true
        end
        a.assault_qty = a.harass_qty
        a.assault_max = a.harass_max
        a.assault_units = a.harass_units
        a.assault_length = a.harass_length or 0
        ensure_captains(a)
        if type(a.towns) ~= 'table' then a.towns = new_towns() end
        if type(a.produce) ~= 'table' then a.produce = {} end
        if type(a.upgrade_levels) ~= 'table' then a.upgrade_levels = {} end
        if type(a.ignored_units) ~= 'table' then a.ignored_units = {} end
        if type(a.guard_posts) ~= 'table' then a.guard_posts = {} end
        if type(a.orders) ~= 'table' then a.orders = {} end
        if type(a.attack_moves) ~= 'table' then a.attack_moves = {} end
        if type(a.suicide_history) ~= 'table' then a.suicide_history = {} end
        if type(a.suicide_unit_orders) ~= 'table' then a.suicide_unit_orders = {} end
        if type(a.merges) ~= 'table' then a.merges = {} end
        if type(a.conversions) ~= 'table' then a.conversions = {} end
        if type(a.upgrade_orders) ~= 'table' then a.upgrade_orders = {} end
        if type(a.harvest) ~= 'table' then a.harvest = {} end
        if type(a.skill) ~= 'table' then a.skill = {} end
        if type(a.skills1) ~= 'table' then a.skills1 = {} end
        if type(a.skills2) ~= 'table' then a.skills2 = {} end
        if type(a.skills3) ~= 'table' then a.skills3 = {} end
        attach_command_queue(a)
        return a
    end

    local function ai_index(a)
        return clamp_index(a.player or 0)
    end

    local function fourcc_label(value)
        local ok, text = pcall(H.fourcc_str, value)
        if ok and text then return text end
        return tostring(value)
    end

    -------------------------------------------------------------------
    -- 单位 / 玩家状态查询
    -------------------------------------------------------------------
    local function unit_rec(unit)
        if unit == nil or unit == 0 then return nil end
        local rec = ctx.handle:rec_of(unit)
        if not rec or rec.destroyed or rec.type ~= 'unit' then return nil end
        return rec
    end

    local function alive_unit_or_nil(unit)
        local rec = unit_rec(unit)
        if rec and rec.state and rec.state.alive ~= false then return unit end
        return nil
    end

    local function owner_index_of(ust)
        local owner = ust and ust.owner
        if not owner then return nil end
        local rec = ctx.handle:rec_of(owner)
        if rec and rec.state then return rec.state.index end
        return nil
    end

    local function count_units_for_player(pidx, type_id)
        local n = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx then
                if type_id == nil or ust.type_id == type_id then n = n + 1 end
            end
        end
        return n
    end

    local function count_buildings_for_player(pidx)
        local n = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx and is_building_type(ust.type_id) then
                n = n + 1
            end
        end
        return n
    end

    local function nearest_town(a, x, y)
        local best, bestd = 0, math.huge
        local towns = a.towns or {}
        for idx = 0, 3 do
            local t = towns[idx]
            if t then
                local tx, ty = tonumber(t.x) or 0, tonumber(t.y) or 0
                local dx, dy = (tonumber(x) or 0) - tx, (tonumber(y) or 0) - ty
                local d = dx * dx + dy * dy
                if d < bestd then best, bestd = idx, d end
            end
        end
        return best
    end

    local function completed_total(a, type_id)
        local pidx = ai_index(a)
        local n = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and ust.type_id == type_id and owner_index_of(ust) == pidx then
                n = n + 1
            end
        end
        return n
    end

    local function completed_in_town(a, type_id, townid)
        local pidx = ai_index(a)
        local n = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and ust.type_id == type_id and owner_index_of(ust) == pidx
                and nearest_town(a, ust.x, ust.y) == townid then
                n = n + 1
            end
        end
        return n
    end

    local function pending_total_for(a, type_id)
        local pending = 0
        for _, order in pairs(a.produce or {}) do
            if order.id == type_id then
                local done
                if order.town == -1 then
                    done = completed_total(a, type_id)
                else
                    done = completed_in_town(a, type_id, order.town)
                end
                local missing = (order.qty or 0) - done
                -- SetProduce 的目标按“追加产量”累加（common.ai 的 StartUnit 传的是本次
                -- 还能负担的新增数量）；多个目标相加，单位造出来后各自的余量自然回落。
                if missing > 0 then pending = pending + missing end
            end
        end
        return pending
    end

    local function pending_in_town(a, type_id, townid)
        local pending = 0
        for _, order in pairs(a.produce or {}) do
            if order.id == type_id and (order.town == townid or (order.town == -1 and townid == 0)) then
                local done
                if order.town == -1 then
                    done = completed_total(a, type_id)
                else
                    done = completed_in_town(a, type_id, order.town)
                end
                local missing = (order.qty or 0) - done
                if missing > 0 then pending = pending + missing end
            end
        end
        return pending
    end

    local function get_unit_count(a, type_id)
        return completed_total(a, type_id) + pending_total_for(a, type_id)
    end

    local function get_unit_count_done(a, type_id)
        return completed_total(a, type_id)
    end

    local function get_unit_count_ex(a, type_id, only_done, townid)
        if townid == nil then townid = -1 end
        if townid == -1 then
            if only_done then return get_unit_count_done(a, type_id) end
            return get_unit_count(a, type_id)
        end
        return get_town_unit_count(a, type_id, townid, only_done)
    end

    get_town_unit_count = function(a, type_id, townid, only_done)
        local t = a.towns and a.towns[townid]
        if not t then return 0 end
        local done = completed_in_town(a, type_id, townid)
        if only_done then return done end
        return done + pending_in_town(a, type_id, townid)
    end

    -- 升级形态 / 变形单位的等价类（与 common.ai 的 TownCountEx 完全一致）。
    local function town_count_ex(a, type_id, only_done, townid)
        local have = get_unit_count_ex(a, type_id, only_done, townid)
        local function add(id2, done_flag)
            if id2 == nil then return 0 end
            return get_unit_count_ex(a, id2, done_flag, townid)
        end
        if type_id == A.TOWN_HALL then
            return have + add(A.KEEP, false) + add(A.CASTLE, false)
        elseif type_id == A.KEEP then
            return have + add(A.CASTLE, false)
        elseif type_id == A.WATCH_TOWER then
            return have + add(A.GUARD_TOWER, false) + add(A.CANNON_TOWER, false) + add(A.ARCANE_TOWER, false)
        elseif type_id == A.PEASANT then
            return have + add(A.MILITIA, false)
        elseif type_id == A.GREAT_HALL then
            return have + add(A.STRONGHOLD, false) + add(A.FORTRESS, false)
        elseif type_id == A.STRONGHOLD then
            return have + add(A.FORTRESS, false)
        elseif type_id == A.HEAD_HUNTER then
            return have + add(A.BERSERKER, false)
        elseif type_id == A.SPIRIT_WALKER then
            return have + add(A.SPIRIT_WALKER_M, false)
        elseif type_id == A.SPIRIT_WALKER_M then
            return have + add(A.SPIRIT_WALKER, only_done)
        elseif type_id == A.NECROPOLIS_1 then
            return have + add(A.NECROPOLIS_2, false) + add(A.NECROPOLIS_3, false)
        elseif type_id == A.NECROPOLIS_2 then
            return have + add(A.NECROPOLIS_3, false)
        elseif type_id == A.ZIGGURAT_1 then
            return have + add(A.ZIGGURAT_2, false) + add(A.ZIGGURAT_FROST, false)
        elseif type_id == A.GARGOYLE then
            return have + add(A.GARGOYLE_MORPH, false)
        elseif type_id == A.TREE_LIFE then
            return have + add(A.TREE_AGES, false) + add(A.TREE_ETERNITY, false)
        elseif type_id == A.TREE_AGES then
            return have + add(A.TREE_ETERNITY, false)
        elseif type_id == A.DRUID_TALON then
            return have + add(A.DRUID_TALON_M, false)
        elseif type_id == A.DRUID_TALON_M then
            return have + add(A.DRUID_TALON, only_done)
        elseif type_id == A.DRUID_CLAW then
            return have + add(A.DRUID_CLAW_M, false)
        elseif type_id == A.DRUID_CLAW_M then
            return have + add(A.DRUID_CLAW, only_done)
        elseif type_id == A.ILLIDAN then
            return have + add(A.ILLIDAN_DEMON, false)
        end
        return have
    end

    local function town_count(a, type_id)
        return town_count_ex(a, type_id, false, -1)
    end

    local function town_count_done(a, type_id)
        return town_count_ex(a, type_id, true, -1)
    end

    local function town_count_town(a, type_id, townid)
        return town_count_ex(a, type_id, false, townid)
    end

    local function get_ignored(a, type_id)
        local v = a.ignored_units and a.ignored_units[type_id]
        return as_int(v, 0)
    end

    -------------------------------------------------------------------
    -- 资源 / 成本 / 科技
    -------------------------------------------------------------------
    local function ai_gold(a)
        return as_int(player_state_field(player_st(a), PS_GOLD, 'gold', 500), 500)
    end

    local function ai_wood(a)
        return as_int(player_state_field(player_st(a), PS_LUMBER, 'lumber', 500), 500)
    end

    local function food_used_value(a)
        return as_int(player_state_field(player_st(a), PS_FOOD_USED, 'food_used', 0), 0)
    end

    local function food_cap_value(a)
        return as_int(player_state_field(player_st(a), PS_FOOD_CAP, 'food_cap', 100), 100)
    end

    local function get_food_made(type_id)
        return as_int(unit_info(type_id).food_made or 0, 0)
    end

    local function unit_gold_cost(type_id)
        local info = unit_info(type_id)
        if info.gold_cost ~= nil then return as_int(info.gold_cost, 0) end
        local rec = slk_unit_rec(type_id)
        return rec and as_int(rec.goldcost, 0) or 0
    end

    local function unit_wood_cost(type_id)
        local info = unit_info(type_id)
        if info.lumber_cost ~= nil then return as_int(info.lumber_cost, 0) end
        local rec = slk_unit_rec(type_id)
        return rec and as_int(rec.lumbercost, 0) or 0
    end

    local function unit_build_time(type_id)
        local rec = slk_unit_rec(type_id)
        if rec then
            local v = tonumber(rec.bldtm)
            if v then return math.floor(v) end
            v = tonumber(rec.reptm)
            if v then return math.floor(v) end
        end
        return 0
    end

    local function upgrade_level(a, type_id)
        local lvl = as_int(a.upgrade_levels and a.upgrade_levels[type_id], 0)
        local st = player_st(a)
        if st then
            if st.tech_researched and st.tech_researched[type_id] ~= nil then
                lvl = math.max(lvl, as_int(st.tech_researched[type_id], 0))
            end
            if st.tech_count and st.tech_count[type_id] ~= nil then
                lvl = math.max(lvl, as_int(st.tech_count[type_id], 0))
            end
        end
        return lvl
    end

    local function upgrade_cost_field(a, type_id, base_field, mod_field)
        local rec = slk_upgrade_rec(type_id)
        if not rec then return 0 end
        local level = upgrade_level(a, type_id)
        local base = tonumber(rec[base_field]) or 0
        local mod = tonumber(rec[mod_field]) or 0
        return math.floor(base + mod * level)
    end

    local function upgrade_gold_cost(a, type_id)
        return upgrade_cost_field(a, type_id, 'goldbase', 'goldmod')
    end

    local function upgrade_wood_cost(a, type_id)
        return upgrade_cost_field(a, type_id, 'lumberbase', 'lumbermod')
    end

    local function upgrade_max_level(type_id)
        local rec = slk_upgrade_rec(type_id)
        if not rec then return nil end
        return tonumber(rec.maxlevel)
    end

    local function set_upgrade_impl(a, type_id)
        local lvl = upgrade_level(a, type_id)
        local maxlevel = upgrade_max_level(type_id)
        if maxlevel and lvl >= maxlevel then return false end
        local new_level = lvl + 1
        a.upgrade_levels = a.upgrade_levels or {}
        a.upgrade_levels[type_id] = new_level
        local st = player_st(a)
        if st then
            st.tech_researched = st.tech_researched or {}
            st.tech_researched[type_id] = new_level
            st.tech_count = st.tech_count or {}
            st.tech_count[type_id] = new_level
        end
        a.upgrade_orders = a.upgrade_orders or {}
        local n = #a.upgrade_orders + 1
        a.upgrade_orders[n] = { id = type_id, level = new_level, time = ctx:now() }
        if n > HISTORY_LIMIT then table.remove(a.upgrade_orders, 1) end
        return true
    end

    local function budget_gold(a)
        if a.in_build_pass then return as_int(a.total_gold, 0) end
        return ai_gold(a) - as_int(a.gold_buffer, 0)
    end

    local function budget_wood(a)
        if a.in_build_pass then return as_int(a.total_wood, 0) end
        return ai_wood(a)
    end

    -------------------------------------------------------------------
    -- 城镇 / 扩张
    -------------------------------------------------------------------
    local function town_center(a, idx)
        local t = a.towns and a.towns[idx]
        if t then return tonumber(t.x) or 0, tonumber(t.y) or 0 end
        local site = TOWN_SITES[idx]
        if site then return site.x, site.y end
        return 0, 0
    end

    local function town_has_hall(a, idx)
        local t = a.towns and a.towns[idx]
        if not t then return false end
        if t.hall then return true end
        -- 回退：AI 在该城镇点附近有大厅建筑也算（例如直接 CreateUnit 出来的基地）
        local pidx = ai_index(a)
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx and is_hall_type(ust.type_id) then
                if nearest_town(a, ust.x, ust.y) == idx then return true end
            end
        end
        return false
    end

    local function town_has_mine(a, idx)
        local t = a.towns and a.towns[idx]
        return t ~= nil and t.mine == true
    end

    local function next_expansion(a)
        if a.next_expansion ~= nil then return as_int(a.next_expansion, -1) end
        for idx = 1, 3 do
            local t = a.towns and a.towns[idx]
            if t and t.mine ~= false and not t.hall then return idx end
        end
        return -1
    end

    local function expansion_x(a)
        if a.expansion_x ~= nil then return as_int(a.expansion_x, -1) end
        local town = next_expansion(a)
        if town == -1 then return -1 end
        local x = town_center(a, town)
        return math.floor(tonumber(x) or 0)
    end

    local function expansion_y(a)
        if a.expansion_y ~= nil then return as_int(a.expansion_y, -1) end
        local town = next_expansion(a)
        if town == -1 then return -1 end
        local _, y = town_center(a, town)
        return math.floor(tonumber(y) or 0)
    end

    local function find_expansion_foe(a)
        local ex, ey = expansion_x(a), expansion_y(a)
        if ex == nil or ex < 0 then return nil end
        local ai = ai_index(a)
        local best, bestd = nil, nil
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false then
                local oi = owner_index_of(ust)
                if oi and (oi == NEUTRAL_AGGRESSIVE
                    or (oi < 12 and oi ~= ai and not is_ally_index(ai, oi))) then
                    local dx, dy = (tonumber(ust.x) or 0) - ex, (tonumber(ust.y) or 0) - ey
                    local d = dx * dx + dy * dy
                    if d <= 1200 * 1200 and (not bestd or d < bestd) then
                        best, bestd = unit, d
                    end
                end
            end
        end
        return best
    end

    local function find_enemy_halls(a)
        local ai = ai_index(a)
        local cx, cy = town_center(a, 0)
        local list = {}
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and is_hall_type(ust.type_id) then
                local oi = owner_index_of(ust)
                if oi and oi < 12 and oi ~= ai and not is_ally_index(ai, oi) then
                    local dx, dy = (tonumber(ust.x) or 0) - cx, (tonumber(ust.y) or 0) - cy
                    list[#list + 1] = {
                        unit = unit,
                        d = dx * dx + dy * dy,
                        id = ctx.handle:id_of(unit),
                    }
                end
            end
        end
        table.sort(list, function(x, y)
            if x.d ~= y.d then return x.d < y.d end
            return x.id < y.id
        end)
        return list
    end

    local function find_enemy_base(a)
        local ai = ai_index(a)
        local cx, cy = town_center(a, 0)
        local best_hall, best_hd = nil, nil
        local best_bld, best_bd = nil, nil
        local best_any, best_ad = nil, nil
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false then
                local oi = owner_index_of(ust)
                if oi and oi < 12 and oi ~= ai and not is_ally_index(ai, oi) then
                    local dx, dy = (tonumber(ust.x) or 0) - cx, (tonumber(ust.y) or 0) - cy
                    local d = dx * dx + dy * dy
                    if is_hall_type(ust.type_id) then
                        if not best_hd or d < best_hd then best_hall, best_hd = unit, d end
                    elseif is_building_type(ust.type_id) then
                        if not best_bd or d < best_bd then best_bld, best_bd = unit, d end
                    elseif not best_ad or d < best_ad then
                        best_any, best_ad = unit, d
                    end
                end
            end
        end
        return best_hall or best_bld or best_any
    end

    -------------------------------------------------------------------
    -- 联盟判断（与 common_game / common_meta_ext 的 is_ally 规则一致）
    -------------------------------------------------------------------
    is_ally_index = function(a_idx, b_idx)
        if a_idx == b_idx then return true end
        local sa = ctx.player_by_id and ctx.player_by_id[a_idx]
        local sb = ctx.player_by_id and ctx.player_by_id[b_idx]
        if not sa or not sb then return false end
        local alliance = sa.alliance and sa.alliance[b_idx]
        if alliance then
            for _, flag in pairs(alliance) do
                if flag then return true end
            end
        end
        return sa.team ~= nil and sa.team == sb.team
    end

    -------------------------------------------------------------------
    -- 船长 / 攻击组
    -------------------------------------------------------------------
    local function attack_captain(a)
        ensure_captains(a)
        return a.captains[ATTACK_CAPTAIN]
    end

    local function defense_captain(a)
        ensure_captains(a)
        return a.captains[DEFENSE_CAPTAIN]
    end

    local function reconcile_roster_totals(roster)
        local total = 0
        for _, v in pairs(roster.desired or {}) do total = total + math.max(0, as_int(v, 0)) end
        roster.desired_total = total
        local members = 0
        for _, v in pairs(roster.members or {}) do members = members + math.max(0, as_int(v, 0)) end
        roster.member_total = members
    end

    local function refresh_rosters(a)
        ensure_captains(a)
        local avail = {}
        local pidx = ai_index(a)
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx then
                avail[ust.type_id] = (avail[ust.type_id] or 0) + 1
            end
        end
        local attack = a.captains[ATTACK_CAPTAIN]
        local defense = a.captains[DEFENSE_CAPTAIN]
        local claims = a.captains.claims or {}
        a.captains.claims = claims
        local types = {}
        for id in pairs(attack.desired or {}) do types[id] = true end
        for id in pairs(defense.desired or {}) do types[id] = true end
        local atk_members, atk_total = {}, 0
        local def_members, def_total = {}, 0
        for id in pairs(types) do
            local a_want = math.max(0, as_int(attack.desired[id], 0))
            local d_want = math.max(0, as_int(defense.desired[id], 0))
            local owner = claims[id]
            if a_want == 0 and d_want == 0 then
                claims[id] = nil
            else
                if owner == ATTACK_CAPTAIN and a_want == 0 then owner = DEFENSE_CAPTAIN end
                if owner == DEFENSE_CAPTAIN and d_want == 0 then owner = ATTACK_CAPTAIN end
                if owner == nil then
                    if d_want == 0 then owner = ATTACK_CAPTAIN
                    elseif a_want == 0 then owner = DEFENSE_CAPTAIN
                    else owner = DEFENSE_CAPTAIN end
                end
                claims[id] = owner
                local have = avail[id] or 0
                local a_n, d_n
                -- 先认领的一方保留已有成员；另一方只能拿剩余单位（不互偷）
                if owner == ATTACK_CAPTAIN then
                    a_n = math.min(have, a_want)
                    d_n = math.min(have - a_n, d_want)
                else
                    d_n = math.min(have, d_want)
                    a_n = math.min(have - d_n, a_want)
                end
                atk_members[id] = a_n
                atk_total = atk_total + a_n
                def_members[id] = d_n
                def_total = def_total + d_n
            end
        end
        attack.members = atk_members
        attack.member_total = atk_total
        defense.members = def_members
        defense.member_total = def_total
        reconcile_roster_totals(defense)
        reconcile_roster_totals(attack)
    end

    local function reset_attack_roster(a, keep_status)
        ensure_captains(a)
        local r = a.captains[ATTACK_CAPTAIN]
        r.requests = {}
        r.desired = {}
        r.desired_total = 0
        r.members = {}
        r.member_total = 0
        if not keep_status then
            r.at_goal = false
            r.in_combat = false
            r.retreating = false
            r.target_x, r.target_y = nil, nil
            r.target_player, r.target_player_units, r.target_unit = nil, nil, nil
            r.target_mode = r.at_home and 'home' or 'idle'
        end
        refresh_rosters(a)
    end

    local function add_assault_impl(a, qty, type_id)
        local r = attack_captain(a)
        if qty > 0 then
            a.captains.claims = a.captains.claims or {}
            if a.captains.claims[type_id] == nil then
                a.captains.claims[type_id] = ATTACK_CAPTAIN
            end
            r.desired[type_id] = (r.desired[type_id] or 0) + qty
            r.requests[#r.requests + 1] = { qty = qty, id = type_id }
        end
        refresh_rosters(a)
        return (r.members[type_id] or 0) >= (r.desired[type_id] or 0)
    end

    local function add_defenders_impl(a, qty, type_id)
        local r = defense_captain(a)
        a.captains.claims = a.captains.claims or {}
        if a.captains.claims[type_id] == nil then
            a.captains.claims[type_id] = DEFENSE_CAPTAIN
        end
        r.desired[type_id] = math.max(0, qty)
        refresh_rosters(a)
        return (r.members[type_id] or 0) >= math.max(0, qty)
    end

    local function push_order(a, order)
        order.time = order.time or ctx:now()
        a.last_order = order
        a.orders = a.orders or {}
        local n = #a.orders + 1
        a.orders[n] = order
        if n > HISTORY_LIMIT then table.remove(a.orders, 1) end
        return order
    end

    local function set_attack_move(a, move)
        move.time = move.time or ctx:now()
        a.attack_move = move
        a.attack_moves = a.attack_moves or {}
        local n = #a.attack_moves + 1
        a.attack_moves[n] = move
        if n > 64 then table.remove(a.attack_moves, 1) end
        push_order(a, move)
    end

    local function clear_roster_target(r, keep_home)
        r.target_x, r.target_y = nil, nil
        r.target_player, r.target_player_units, r.target_unit = nil, nil, nil
        r.at_goal = false
        r.in_combat = false
        r.target_mode = (keep_home and r.at_home) and 'home' or 'idle'
    end

    local function roster_readiness(a, r, stat)
        refresh_rosters(a)
        local override_key = (stat == 'hp' and 'readiness_hp') or (stat == 'ma' and 'readiness_ma') or 'readiness'
        local override = r[override_key]
        if override ~= nil then
            local v = math.floor(tonumber(override) or 0)
            if v < 0 then v = 0 elseif v > 100 then v = 100 end
            return v
        end
        if stat == 'both' and (r.readiness_hp ~= nil or r.readiness_ma ~= nil) then
            return math.min(roster_readiness(a, r, 'hp'), roster_readiness(a, r, 'ma'))
        end
        if r.member_total == 0 then return 100 end
        local hp, max_hp, mana, max_mana = 0, 0, 0, 0
        local used = {}
        local pidx = ai_index(a)
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx then
                local id = ust.type_id
                local want = r.members[id] or 0
                local have = used[id] or 0
                if have < want then
                    used[id] = have + 1
                    hp = hp + (tonumber(ust.hp) or 0)
                    max_hp = max_hp + (tonumber(ust.max_hp) or 0)
                    mana = mana + (tonumber(ust.mana) or 0)
                    max_mana = max_mana + (tonumber(ust.max_mana) or 0)
                end
            end
        end
        local hp_pct = 100
        if max_hp > 0 then hp_pct = math.floor(hp / max_hp * 100) end
        local ma_pct = 100
        if max_mana > 0 then ma_pct = math.floor(mana / max_mana * 100) end
        if hp_pct < 0 then hp_pct = 0 elseif hp_pct > 100 then hp_pct = 100 end
        if ma_pct < 0 then ma_pct = 0 elseif ma_pct > 100 then ma_pct = 100 end
        if stat == 'hp' then return hp_pct end
        if stat == 'ma' then return ma_pct end
        return math.min(hp_pct, ma_pct)
    end

    local function town_spot_coords(a)
        if type(a.town_spot) == 'table' then
            return tonumber(a.town_spot.x) or 0, tonumber(a.town_spot.y) or 0
        end
        return town_center(a, 0)
    end

    -------------------------------------------------------------------
    -- 生产目标（SetProduce）与预算内 StartUnit / StartUpgrade / StartExpansion
    -------------------------------------------------------------------
    local function set_produce_impl(a, qty, type_id, town)
        if type_id == nil or type_id == 0 then return false end
        if qty < 0 then qty = 0 end
        a.produce = a.produce or {}
        local key = tostring(type_id) .. ':' .. tostring(town)
        local old = a.produce[key]
        local done
        if town == -1 then
            done = completed_total(a, type_id)
        else
            done = completed_in_town(a, type_id, town)
        end
        local old_pending = 0
        if old then old_pending = math.max(0, (old.qty or 0) - done) end
        a.produce[key] = {
            qty = done + old_pending + qty, id = type_id, town = town, time = ctx:now(),
        }
        return true
    end

    local function start_unit_impl(a, ask_qty, type_id, town)
        local have
        if town == -1 then
            have = town_count(a, type_id)
        else
            have = town_count_town(a, type_id, town)
        end
        if have >= ask_qty then return true end
        local need = ask_qty - have
        local gold_cost = unit_gold_cost(type_id)
        local wood_cost = unit_wood_cost(type_id)
        local gold_now, wood_now = budget_gold(a), budget_wood(a)
        local afford_gold = need
        if gold_cost ~= 0 then afford_gold = math.floor(gold_now / gold_cost) end
        local afford = math.min(need, afford_gold)
        local afford_wood = need
        if wood_cost ~= 0 then afford_wood = math.floor(wood_now / wood_cost) end
        if afford_wood < afford then afford = afford_wood end
        if afford < 1 then return false end
        if a.in_build_pass then
            a.total_gold = math.max(0, (a.total_gold or 0) - gold_cost * need)
            a.total_wood = math.max(0, (a.total_wood or 0) - wood_cost * need)
        end
        return set_produce_impl(a, afford, type_id, town)
    end

    local function start_upgrade_impl(a, level, type_id)
        if upgrade_level(a, type_id) >= level then return true end
        local gold_cost = upgrade_gold_cost(a, type_id)
        local wood_cost = upgrade_wood_cost(a, type_id)
        if budget_gold(a) < gold_cost then return false end
        if budget_wood(a) < wood_cost then return false end
        return set_upgrade_impl(a, type_id)
    end

    local function start_expansion_impl(a, qty, hall)
        if town_count(a, hall) >= qty then return true end
        local town = next_expansion(a)
        if town == -1 then return true end
        a.take_exp = true
        local gold_cost = unit_gold_cost(hall)
        if gold_cost > budget_gold(a) then return false end
        if a.in_build_pass then
            a.total_gold = math.max(0, (a.total_gold or 0) - gold_cost)
        end
        if find_expansion_foe(a) ~= nil then return true end
        local peon = alive_unit_or_nil(a.expansion_peon)
        if not peon then
            local pidx = ai_index(a)
            for unit, rec in ctx.handle:iter_alive 'unit' do
                local ust = rec.state
                if ust and ust.alive ~= false and owner_index_of(ust) == pidx and is_worker_type(ust.type_id) then
                    peon = unit
                    break
                end
            end
        end
        if peon then return set_expansion_impl(a, peon, hall) end
        return true
    end

    set_expansion_impl = function(a, peon, hall)
        local town = next_expansion(a)
        if town == -1 then return false end
        local t = a.towns and a.towns[town]
        if type(t) ~= 'table' then
            t = { mine = true, x = TOWN_SITES[town] and TOWN_SITES[town].x or 0, y = TOWN_SITES[town] and TOWN_SITES[town].y or 0 }
            a.towns[town] = t
        end
        t.hall = true
        t.hall_type = hall
        t.mine = t.mine ~= false
        t.owner = ai_index(a)
        a.expansion_peon = peon
        a.expansion_build = { peon = peon, hall = hall, town = town, time = ctx:now() }
        return true
    end

    -------------------------------------------------------------------
    -- 其它共用小工具
    -------------------------------------------------------------------
    local function get_hero_id(a)
        return as_int(a.hero_id, 0)
    end

    local function hero_level(a)
        if a.hero_level ~= nil then return as_int(a.hero_level, 0) end
        local pidx = ai_index(a)
        local best = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx then
                local info = unit_info(ust.type_id)
                if ust.hero == true or info.hero == true then
                    local lvl = as_int(ust.level or info.level or 1, 1)
                    if lvl > best then best = lvl end
                end
            end
        end
        return best
    end

    local function is_unit_invisible(ust)
        if not ust then return false end
        if ust.invisible == true or ust.invis == true or ust.permanent_invisible == true then return true end
        local bag = ust.japi
        if type(bag) == 'table' and bag.permanent_invisible == true then return true end
        return false
    end

    local function as_code(value, where)
        if value == nil or value == 0 then return nil end
        if type(value) == 'function' then return value end
        if type(value) == 'string' then
            local f = rawget(_G, value)
            if type(f) == 'function' then return f end
            error(where .. ': 找不到名为 ' .. string.format('%q', value) .. ' 的全局函数', 3)
        end
        return H.code(ctx, value, where)
    end

    local function format_ai_text(fmt, values)
        if #values == 0 then return fmt end
        local has_spec = fmt:find('%%[%-%+%#0-9%.]*[a-zA-Z]') ~= nil
        if has_spec then
            local ok, out = pcall(string.format, fmt, table.unpack(values))
            if ok then return out end
        end
        local used = 0
        local result = fmt:gsub('%%[%-%+%#0-9%.]*[a-zA-Z]', function(spec)
            if spec == '%%' then return '%%' end
            used = used + 1
            if values[used] ~= nil then return tostring(values[used]) end
            return spec
        end)
        for i = used + 1, #values do
            result = result .. ' ' .. tostring(values[i])
        end
        return result
    end

    local function ai_display(player_index, text, native)
        local idx = clamp_index(player_index)
        local player = ctx:player(idx)
        ctx:message('ai_display', player, text, { player_index = idx, native = native })
    end

    local function display_text_impl(player_index, text, values, native)
        local formatted = format_ai_text(text, values or {})
        ai_display(player_index, formatted, native)
    end

    local function trace_text(values, native)
        local a = state()
        if a.trace_on == false then return end
        display_text_impl(a.player or 0, values[1], { table.unpack(values, 2, values.n or #values) }, native)
    end

    local function push_limited(list, item, limit)
        list[#list + 1] = item
        if #list > (limit or HISTORY_LIMIT) then table.remove(list, 1) end
    end

    local function current_command_queue(a)
        if type(a.commands) ~= 'table' then attach_command_queue(a) end
        return a.commands
    end

    local function difficulty_choice(a, easy_value, normal_value, hard_value)
        if a.difficulty == EASY then return easy_value end
        if a.difficulty == NORMAL then return normal_value end
        return hard_value
    end

    -------------------------------------------------------------------
    -- F: 243 个 jass.ai native（不接收 ctx；闭包捕获本次 runtime 的 ctx）
    -------------------------------------------------------------------
    local F = {}

    -------------------------------------------------------------------
    -- 调试 / 显示 / Trace
    -------------------------------------------------------------------
    F.DebugS = function(str)
        local text = H.string(str, 'DebugS')
        ctx:log('debug', '[DebugS] ' .. text)
    end

    F.DebugFI = function(str, val)
        local text = H.string(str, 'DebugFI')
        local v = H.integer(val, 'DebugFI')
        ctx:log('debug', '[DebugFI] ' .. format_ai_text(text, { v }))
    end

    F.DebugUnitID = function(str, val)
        local text = H.string(str, 'DebugUnitID')
        local v = H.integer(val, 'DebugUnitID')
        ctx:log('debug', '[DebugUnitID] ' .. format_ai_text(text, { v }) .. ' (' .. fourcc_label(v) .. ')')
    end

    F.DisplayText = function(p, str)
        display_text_impl(H.integer(p, 'DisplayText'), H.string(str, 'DisplayText'), {}, 'DisplayText')
    end

    F.DisplayTextI = function(p, str, val)
        display_text_impl(H.integer(p, 'DisplayTextI'), H.string(str, 'DisplayTextI'),
            { H.integer(val, 'DisplayTextI') }, 'DisplayTextI')
    end

    F.DisplayTextII = function(p, str, v1, v2)
        display_text_impl(H.integer(p, 'DisplayTextII'), H.string(str, 'DisplayTextII'),
            { H.integer(v1, 'DisplayTextII'), H.integer(v2, 'DisplayTextII') }, 'DisplayTextII')
    end

    F.DisplayTextIII = function(p, str, v1, v2, v3)
        display_text_impl(H.integer(p, 'DisplayTextIII'), H.string(str, 'DisplayTextIII'),
            { H.integer(v1, 'DisplayTextIII'), H.integer(v2, 'DisplayTextIII'), H.integer(v3, 'DisplayTextIII') },
            'DisplayTextIII')
    end

    F.DoAiScriptDebug = function()
        local a = state()
        return a.debug == true
    end

    F.Trace = function(message)
        local a = state()
        if a.trace_on == false then return end
        display_text_impl(a.player or 0, H.string(message, 'Trace'), {}, 'Trace')
    end

    F.TraceI = function(message, val)
        local a = state()
        if a.trace_on == false then return end
        display_text_impl(a.player or 0, H.string(message, 'TraceI'), { H.integer(val, 'TraceI') }, 'TraceI')
    end

    F.TraceII = function(message, v1, v2)
        local a = state()
        if a.trace_on == false then return end
        display_text_impl(a.player or 0, H.string(message, 'TraceII'),
            { H.integer(v1, 'TraceII'), H.integer(v2, 'TraceII') }, 'TraceII')
    end

    F.TraceIII = function(message, v1, v2, v3)
        local a = state()
        if a.trace_on == false then return end
        display_text_impl(a.player or 0, H.string(message, 'TraceIII'),
            { H.integer(v1, 'TraceIII'), H.integer(v2, 'TraceIII'), H.integer(v3, 'TraceIII') }, 'TraceIII')
    end

    -------------------------------------------------------------------
    -- 身份 / 初始化 / 难度
    -------------------------------------------------------------------
    F.GetAiPlayer = function()
        return ai_index(state())
    end

    F.GetHeroId = function()
        return get_hero_id(state())
    end

    F.GetHeroLevelAI = function()
        return hero_level(state())
    end

    F.PlayerEx = function(slot)
        return ctx:player(H.integer(slot, 'PlayerEx') - 1)
    end

    F.MeleeDifficulty = function()
        return as_int(state().melee_difficulty, MELEE_NORMAL)
    end

    F.InitAI = function()
        local a = state()
        a.sleep_seconds = 0
        a.initialized = true
        F.StopGathering()
    end

    F.SetCampaignAI = function()
        local a = state()
        a.mode = 'campaign'
        a.campaign_ai = true
        a.melee_ai = false
    end

    F.SetMeleeAI = function()
        local a = state()
        a.mode = 'melee'
        a.melee_ai = true
        a.campaign_ai = false
    end

    F.InitBuildArray = function()
        local a = state()
        a.build_qty, a.build_type, a.build_item, a.build_town = {}, {}, {}, {}
        a.build_length = 0
    end

    F.InitAssaultGroup = function()
        local a = state()
        a.harass_qty, a.harass_max, a.harass_units = {}, {}, {}
        a.harass_length = 0
        sync_assault_alias(a)
    end

    F.InitDefenseGroup = function()
        local a = state()
        a.defense_qty, a.defense_units = {}, {}
        a.defense_length = 0
    end

    F.InitMeleeGroup = function()
        F.InitAssaultGroup()
        F.RemoveInjuries()
        F.RemoveSiege()
    end

    F.PrepFullSuicide = function()
        local a = state()
        F.InitAssaultGroup()
        F.InitDefenseGroup()
        a.campaign_gold_peons = 0
        a.campaign_wood_peons = 0
    end

    F.SetReplacements = function(easy, med, hard)
        local e = H.integer(easy, 'SetReplacements')
        local m = H.integer(med, 'SetReplacements')
        local h = H.integer(hard, 'SetReplacements')
        F.SetReplacementCount(difficulty_choice(state(), e, m, h))
    end

    F.SetReplacementCount = function(qty)
        state().replacement_count = H.integer(qty, 'SetReplacementCount')
    end

    -------------------------------------------------------------------
    -- 单位 / 升级成本
    -------------------------------------------------------------------
    F.GetUnitGoldCost = function(unitid)
        return unit_gold_cost(H.integer(unitid, 'GetUnitGoldCost'))
    end

    F.GetUnitWoodCost = function(unitid)
        return unit_wood_cost(H.integer(unitid, 'GetUnitWoodCost'))
    end

    F.GetUnitBuildTime = function(unitid)
        return unit_build_time(H.integer(unitid, 'GetUnitBuildTime'))
    end

    F.GetUpgradeLevel = function(id)
        return upgrade_level(state(), H.integer(id, 'GetUpgradeLevel'))
    end

    F.GetUpgradeGoldCost = function(id)
        return upgrade_gold_cost(state(), H.integer(id, 'GetUpgradeGoldCost'))
    end

    F.GetUpgradeWoodCost = function(id)
        return upgrade_wood_cost(state(), H.integer(id, 'GetUpgradeWoodCost'))
    end

    -------------------------------------------------------------------
    -- 单位 / 城镇计数
    -------------------------------------------------------------------
    F.GetUnitCount = function(unitid)
        return get_unit_count(state(), H.integer(unitid, 'GetUnitCount'))
    end

    F.GetUnitCountDone = function(unitid)
        return get_unit_count_done(state(), H.integer(unitid, 'GetUnitCountDone'))
    end

    F.GetPlayerUnitTypeCount = function(p, unitid)
        local a = state()
        local st = player_state_of(p, 'GetPlayerUnitTypeCount')
        local id = H.integer(unitid, 'GetPlayerUnitTypeCount')
        local n = count_units_for_player(st.index, id)
        if st.index == ai_index(a) then n = n + pending_total_for(a, id) end
        return n
    end

    F.GetTownUnitCount = function(id, tn, dn)
        local a = state()
        return get_town_unit_count(a, H.integer(id, 'GetTownUnitCount'),
            H.integer(tn, 'GetTownUnitCount'), H.boolean(dn, 'GetTownUnitCount'))
    end

    F.GetUnitCountEx = function(unitid, only_done, townid)
        local a = state()
        return get_unit_count_ex(a, H.integer(unitid, 'GetUnitCountEx'),
            H.boolean(only_done, 'GetUnitCountEx'), H.integer(townid, 'GetUnitCountEx'))
    end

    F.TownCountEx = function(unitid, only_done, townid)
        local a = state()
        return town_count_ex(a, H.integer(unitid, 'TownCountEx'),
            H.boolean(only_done, 'TownCountEx'), H.integer(townid, 'TownCountEx'))
    end

    F.TownCount = function(base)
        return town_count(state(), H.integer(base, 'TownCount'))
    end

    F.TownCountDone = function(base)
        return town_count_done(state(), H.integer(base, 'TownCountDone'))
    end

    F.TownCountTown = function(base, townid)
        local a = state()
        return town_count_town(a, H.integer(base, 'TownCountTown'), H.integer(townid, 'TownCountTown'))
    end

    F.IgnoredUnits = function(unitid)
        return get_ignored(state(), H.integer(unitid, 'IgnoredUnits'))
    end

    F.GetMinesOwned = function()
        local a = state()
        local n = 0
        for idx = 0, 3 do
            local t = a.towns and a.towns[idx]
            if t and t.hall and t.mine then n = n + 1 end
        end
        return n
    end

    F.GetGoldOwned = function()
        local a = state()
        local total = 0
        for idx = 0, 3 do
            local t = a.towns and a.towns[idx]
            if t and t.hall and t.mine then total = total + as_int(t.gold, 0) end
        end
        return total
    end

    F.TownWithMine = function()
        local a = state()
        for idx = 0, 3 do
            local t = a.towns and a.towns[idx]
            if t and t.mine and t.hall then return idx end
        end
        for idx = 0, 3 do
            local t = a.towns and a.towns[idx]
            if t and t.mine then return idx end
        end
        return -1
    end

    F.TownHasMine = function(townid)
        return town_has_mine(state(), H.integer(townid, 'TownHasMine'))
    end

    F.TownHasHall = function(townid)
        return town_has_hall(state(), H.integer(townid, 'TownHasHall'))
    end

    F.HallsCompleted = function(unitid)
        local a = state()
        local id = H.integer(unitid, 'HallsCompleted')
        return get_unit_count(a, id) == get_unit_count_done(a, id)
    end

    F.GetNextExpansion = function()
        return next_expansion(state())
    end

    F.GetExpansionX = function()
        return expansion_x(state())
    end

    F.GetExpansionY = function()
        return expansion_y(state())
    end

    F.GetExpansionPeon = function()
        local a = state()
        local peon = alive_unit_or_nil(a.expansion_peon)
        if peon then return peon end
        a.expansion_peon = nil
        local pidx = ai_index(a)
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx and is_worker_type(ust.type_id) then
                return unit
            end
        end
        return nil
    end

    F.GetExpansionFoe = function()
        local a = state()
        local explicit = alive_unit_or_nil(a.expansion_foe)
        if explicit then return explicit end
        a.expansion_foe = nil
        return find_expansion_foe(a)
    end

    F.GetEnemyExpansion = function()
        local a = state()
        local explicit = alive_unit_or_nil(a.enemy_expansion)
        if explicit then return explicit end
        a.enemy_expansion = nil
        local halls = find_enemy_halls(a)
        -- 最近的大厅算主基地，次近的才算敌人的扩张
        return halls[2] and halls[2].unit or nil
    end

    F.GetEnemyBase = function()
        local a = state()
        local base = alive_unit_or_nil(a.enemy_base)
        if base then return base end
        a.enemy_base = nil
        return nil
    end

    F.StartGetEnemyBase = function()
        local a = state()
        a.enemy_base = find_enemy_base(a)
        a.enemy_base_started = true
        a.enemy_base_pending = true
        a.enemy_base_ready_at = ctx:now() + 1.0
    end

    F.WaitGetEnemyBase = function()
        local a = state()
        if not a.enemy_base_started then return false end
        if not a.enemy_base_pending then return false end
        if ctx:now() + 1e-9 >= (a.enemy_base_ready_at or 0) then
            a.enemy_base_pending = false
            return false
        end
        return true
    end

    F.GetMegaTarget = function()
        local a = state()
        return alive_unit_or_nil(a.mega_target)
    end

    F.GetAllianceTarget = function()
        local a = state()
        local target = alive_unit_or_nil(a.alliance_target)
        if not target then a.alliance_target = nil end
        return target
    end

    F.SetAllianceTarget = function(id)
        local a = state()
        a.alliance_target = H.opt_handle(ctx, id, 'unit', 'SetAllianceTarget')
    end

    F.GetBuilding = function(p)
        local st = player_state_of(p, 'GetBuilding')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == st.index
                and is_building_type(ust.type_id) then
                return unit
            end
        end
        return nil
    end

    F.GetEnemyPower = function()
        local a = state()
        if a.enemy_power ~= nil then return as_int(a.enemy_power, 0) end
        local ai = ai_index(a)
        local power = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false then
                local oi = owner_index_of(ust)
                if oi and oi < 12 and oi ~= ai and not is_ally_index(ai, oi) then
                    local info = unit_info(ust.type_id)
                    power = power + math.max(1, as_int(info.level or 1, 1))
                end
            end
        end
        return power
    end

    F.GetCreepCamp = function(minv, maxv, flyers_ok)
        local a = state()
        local low = H.integer(minv, 'GetCreepCamp')
        local high = H.integer(maxv, 'GetCreepCamp')
        local allow_air = H.boolean(flyers_ok, 'GetCreepCamp')
        local cx, cy = town_center(a, 0)
        local best, bestd = nil, nil
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == NEUTRAL_AGGRESSIVE
                and not is_building_type(ust.type_id) then
                local info = unit_info(ust.type_id)
                local level = as_int(info.level or 1, 1)
                local ok = true
                if low >= 0 and level < low then ok = false end
                if high >= 0 and level > high then ok = false end
                local raw_rec = slk_unit_rec(ust.type_id)
                local is_flyer = ust.flying == true or info.movetp == 'fly'
                    or (raw_rec ~= nil and raw_rec.movetp == 'fly')
                if not allow_air and is_flyer then ok = false end
                if ok then
                    local dx, dy = (tonumber(ust.x) or 0) - cx, (tonumber(ust.y) or 0) - cy
                    local d = dx * dx + dy * dy
                    if not bestd or d < bestd then best, bestd = unit, d end
                end
            end
        end
        return best
    end

    F.GetMinorCreep = function()
        return F.GetCreepCamp(0, 9, false)
    end

    F.GetMajorCreep = function()
        return F.GetCreepCamp(10, 100, state().allow_air_creeps == true)
    end

    F.CreepsOnMap = function()
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == NEUTRAL_AGGRESSIVE
                and not is_building_type(ust.type_id) then
                return true
            end
        end
        return false
    end

    F.GetAllyCount = function(whichPlayer)
        local st = player_state_of(whichPlayer, 'GetAllyCount')
        local self_idx = st.index
        local count = 0
        for i = 0, 11 do
            if i ~= self_idx then
                local other = ctx.player_by_id and ctx.player_by_id[i]
                if other then
                    local there = other.alliance and other.alliance[self_idx]
                    local back = st.alliance and st.alliance[i]
                    local there_ok = there and there[ALLIANCE_PASSIVE] == true
                    local back_ok = back and back[ALLIANCE_PASSIVE] == true
                    if there_ok and back_ok and count_buildings_for_player(i) > 0 then
                        count = count + 1
                    end
                end
            end
        end
        return count
    end

    F.IsTowered = function(target)
        local rec = unit_rec(target)
        if not rec then return false end
        local ust = rec.state
        local owner_idx = owner_index_of(ust)
        if not owner_idx then return false end
        for _, r2 in ctx.handle:iter_alive 'unit' do
            local s = r2.state
            if s and s.alive ~= false and s ~= ust and owner_index_of(s) == owner_idx
                and is_building_type(s.type_id) then
                local info = unit_info(s.type_id)
                local attacks = info.has_attack == true
                    or ((info.weapons_on or 0) ~= 0 and (info.attack_max or 0) > 0)
                if attacks then
                    local dx, dy = (tonumber(s.x) or 0) - (tonumber(ust.x) or 0),
                        (tonumber(s.y) or 0) - (tonumber(ust.y) or 0)
                    if dx * dx + dy * dy <= TOWER_RADIUS_SQ then return true end
                end
            end
        end
        return false
    end

    F.TownThreatened = function()
        local a = state()
        if a.town_threatened ~= nil then return a.town_threatened == true end
        local ai = ai_index(a)
        local buildings = {}
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == ai and is_building_type(ust.type_id) then
                buildings[#buildings + 1] = ust
            end
        end
        if #buildings == 0 then return false end
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false then
                local oi = owner_index_of(ust)
                local hostile = oi == NEUTRAL_AGGRESSIVE
                    or (oi and oi < 12 and oi ~= ai and not is_ally_index(ai, oi))
                if hostile then
                    for _, b in ipairs(buildings) do
                        local dx, dy = (tonumber(ust.x) or 0) - (tonumber(b.x) or 0),
                            (tonumber(ust.y) or 0) - (tonumber(b.y) or 0)
                        if dx * dx + dy * dy <= THREAT_RADIUS_SQ then return true end
                    end
                end
            end
        end
        return false
    end

    F.UnitAlive = function(id)
        local rec = unit_rec(id)
        if not rec then return false end
        return rec.state.alive ~= false
    end

    F.UnitInvis = function(id)
        local rec = unit_rec(id)
        if not rec then return false end
        return is_unit_invisible(rec.state)
    end

    F.GetGold = function()
        return ai_gold(state())
    end

    F.GetWood = function()
        return ai_wood(state())
    end

    F.FoodUsed = function()
        return food_used_value(state())
    end

    F.FoodCap = function()
        return food_cap_value(state())
    end

    F.FoodSpace = function()
        local a = state()
        return food_cap_value(a) - food_used_value(a)
    end

    F.FoodAvail = function(base)
        local a = state()
        local farm = H.integer(base, 'FoodAvail')
        local racial = as_int(a.racial_farm, 0)
        return get_food_made(racial) * town_count(a, racial) + get_food_made(farm) * town_count(a, farm)
    end

    -------------------------------------------------------------------
    -- 选项开关
    -------------------------------------------------------------------
    F.SetTargetHeroes = function(value) state().target_heroes = H.boolean(value, 'SetTargetHeroes') end
    F.SetPeonsRepair = function(value) state().peons_repair = H.boolean(value, 'SetPeonsRepair') end
    F.SetRandomPaths = function(value) state().random_paths = H.boolean(value, 'SetRandomPaths') end
    F.SetDefendPlayer = function(value) state().defend_player = H.boolean(value, 'SetDefendPlayer') end
    F.SetHeroesFlee = function(value) state().heroes_flee = H.boolean(value, 'SetHeroesFlee') end
    F.SetHeroesBuyItems = function(value) state().heroes_buy_items = H.boolean(value, 'SetHeroesBuyItems') end
    F.SetWatchMegaTargets = function(value) state().watch_mega_targets = H.boolean(value, 'SetWatchMegaTargets') end
    F.SetIgnoreInjured = function(value) state().ignore_injured = H.boolean(value, 'SetIgnoreInjured') end
    F.SetHeroesTakeItems = function(value) state().heroes_take_items = H.boolean(value, 'SetHeroesTakeItems') end
    F.SetUnitsFlee = function(value) state().units_flee = H.boolean(value, 'SetUnitsFlee') end
    F.SetGroupsFlee = function(value) state().groups_flee = H.boolean(value, 'SetGroupsFlee') end
    F.SetSlowChopping = function(value) state().slow_chopping = H.boolean(value, 'SetSlowChopping') end
    F.SetCaptainChanges = function(value) state().captain_changes = H.boolean(value, 'SetCaptainChanges') end
    F.SetSmartArtillery = function(value) state().smart_artillery = H.boolean(value, 'SetSmartArtillery') end
    F.GroupTimedLife = function(value) state().group_timed_life = H.boolean(value, 'GroupTimedLife') end
    F.SetFormGroupTimeouts = function(value) state().form_group_timeouts = H.boolean(value, 'SetFormGroupTimeouts') end
    F.DoCampaignFarms = function(value) state().do_campaign_farms = H.boolean(value, 'DoCampaignFarms') end
    F.SetNewHeroes = function(value) state().new_heroes = H.boolean(value, 'SetNewHeroes') end

    F.SetHeroLevels = function(func)
        local a = state()
        a.hero_levels_callback = as_code(func, 'SetHeroLevels')
    end

    F.SetWoodPeons = function(count)
        state().campaign_wood_peons = H.integer(count, 'SetWoodPeons')
    end

    F.SetGoldPeons = function(count)
        state().campaign_gold_peons = H.integer(count, 'SetGoldPeons')
    end

    F.SetHarvestLumber = function(harvest)
        local a = state()
        local flag = H.boolean(harvest, 'SetHarvestLumber')
        a.harvest_lumber = flag
        a.campaign_wood_peons = flag and 3 or 0
    end

    F.SetStagePoint = function(x, y)
        local a = state()
        a.stage_x = H.real(x, 'SetStagePoint')
        a.stage_y = H.real(y, 'SetStagePoint')
    end

    F.SetZepNextWave = function()
        state().zep_next_wave = true
    end

    F.SetInitialWave = function(seconds)
        local a = state()
        local secs = H.integer(seconds, 'SetInitialWave')
        a.sleep_seconds = secs
        a.initial_wave = secs
    end

    F.AddSleepSeconds = function(seconds)
        local a = state()
        a.sleep_seconds = (as_int(a.sleep_seconds, 0)) + H.integer(seconds, 'AddSleepSeconds')
    end

    F.SetAmphibious = function()
        state().amphibious = true
    end

    F.DisablePathing = function()
        state().pathing_disabled = true
    end

    -------------------------------------------------------------------
    -- 建造顺序（build_* 数组）
    -------------------------------------------------------------------
    local function set_build_all_impl(a, t, qty, unitid, town)
        if qty > 0 then
            local i = as_int(a.build_length, 0)
            a.build_qty[i] = qty
            a.build_type[i] = t
            a.build_item[i] = unitid
            a.build_town[i] = town
            a.build_length = i + 1
        end
    end

    F.SetBuildAll = function(t, qty, unitid, town)
        local a = state()
        set_build_all_impl(a, H.integer(t, 'SetBuildAll'), H.integer(qty, 'SetBuildAll'),
            H.integer(unitid, 'SetBuildAll'), H.integer(town, 'SetBuildAll'))
    end

    F.SetBuildUnit = function(qty, unitid)
        local a = state()
        set_build_all_impl(a, BUILD_UNIT, H.integer(qty, 'SetBuildUnit'),
            H.integer(unitid, 'SetBuildUnit'), -1)
    end

    F.SetBuildNext = function(qty, unitid)
        local a = state()
        local want = H.integer(qty, 'SetBuildNext')
        local id = H.integer(unitid, 'SetBuildNext')
        if get_unit_count(a, id) >= want then return end
        set_build_all_impl(a, BUILD_UNIT, get_unit_count_done(a, id) + 1, id, -1)
    end

    F.SetBuildUnitEx = function(easy, med, hard, unitid)
        local a = state()
        local e = H.integer(easy, 'SetBuildUnitEx')
        local m = H.integer(med, 'SetBuildUnitEx')
        local h = H.integer(hard, 'SetBuildUnitEx')
        set_build_all_impl(a, BUILD_UNIT, difficulty_choice(a, e, m, h),
            H.integer(unitid, 'SetBuildUnitEx'), -1)
    end

    F.SecondaryTown = function(town, qty, unitid)
        local a = state()
        set_build_all_impl(a, BUILD_UNIT, H.integer(qty, 'SecondaryTown'),
            H.integer(unitid, 'SecondaryTown'), H.integer(town, 'SecondaryTown'))
    end

    F.SecTown = function(town, qty, unitid)
        local a = state()
        set_build_all_impl(a, BUILD_UNIT, H.integer(qty, 'SecTown'),
            H.integer(unitid, 'SecTown'), H.integer(town, 'SecTown'))
    end

    F.SetBuildUpgr = function(qty, unitid)
        local a = state()
        local q = H.integer(qty, 'SetBuildUpgr')
        if a.melee_difficulty ~= MELEE_NEWBIE or q == 1 then
            set_build_all_impl(a, BUILD_UPGRADE, q, H.integer(unitid, 'SetBuildUpgr'), -1)
        end
    end

    F.SetBuildUpgrEx = function(easy, med, hard, unitid)
        local a = state()
        local e = H.integer(easy, 'SetBuildUpgrEx')
        local m = H.integer(med, 'SetBuildUpgrEx')
        local h = H.integer(hard, 'SetBuildUpgrEx')
        set_build_all_impl(a, BUILD_UPGRADE, difficulty_choice(a, e, m, h),
            H.integer(unitid, 'SetBuildUpgrEx'), -1)
    end

    F.SetBuildExpa = function(qty, unitid)
        local a = state()
        set_build_all_impl(a, BUILD_EXPAND, H.integer(qty, 'SetBuildExpa'),
            H.integer(unitid, 'SetBuildExpa'), -1)
    end

    F.BuildFactory = function(unitid)
        local a = state()
        local id = H.integer(unitid, 'BuildFactory')
        if ai_gold(a) > 1000 and ai_wood(a) > 500 then
            F.SetBuildUnit(2, id)
        else
            F.SetBuildUnit(1, id)
        end
    end

    F.BuildAttackers = function()
        local a = state()
        local length = as_int(a.harass_length, 0)
        for i = 0, length - 1 do
            local id = a.harass_units[i] or 0
            local desire = (a.harass_qty[i] or 0) + get_ignored(a, id)
            local count = town_count(a, id)
            if count ~= desire then
                if not F.StartUnit(desire, id, -1) then return end
            end
        end
    end

    F.BuildDefenders = function()
        local a = state()
        local length = as_int(a.defense_length, 0)
        for i = 0, length - 1 do
            local id = a.defense_units[i] or 0
            local qty = a.defense_qty[i] or 0
            F.Conversions(qty, id)
            F.AddDefenders(qty, id)
        end
    end

    F.BuildLoop = function()
        local a = state()
        F.OneBuildLoop()
        F.StaggerSleep(1, 2)
        if not in_thread() then
            a.loop_truncated = 'BuildLoop'
            return
        end
        while not ctx.aborted do
            F.OneBuildLoop()
            F.Sleep(2)
        end
    end

    F.StartBuildLoop = function()
        F.StartThread(F.BuildLoop)
    end

    F.OneBuildLoop = function()
        local a = state()
        a.total_gold = ai_gold(a) - as_int(a.gold_buffer, 0)
        a.total_wood = ai_wood(a)
        a.in_build_pass = true
        local ok, err = pcall(function()
            local length = as_int(a.build_length, 0)
            for i = 0, length - 1 do
                local qty = a.build_qty[i] or 0
                local id = a.build_item[i] or 0
                local tp = a.build_type[i]
                if tp == BUILD_UNIT then
                    if not start_unit_impl(a, qty, id, a.build_town[i] or -1) then
                        return
                    end
                elseif tp == BUILD_UPGRADE then
                    start_upgrade_impl(a, qty, id)
                else
                    if not start_expansion_impl(a, qty, id) then
                        return
                    end
                end
            end
        end)
        a.in_build_pass = false
        if not ok then error(err, 0) end
    end

    F.StartUnit = function(ask_qty, unitid, town)
        local a = state()
        return start_unit_impl(a, H.integer(ask_qty, 'StartUnit'), H.integer(unitid, 'StartUnit'),
            H.integer(town, 'StartUnit', -1))
    end

    F.SetProduce = function(qty, id, town)
        local a = state()
        return set_produce_impl(a, H.integer(qty, 'SetProduce'), H.integer(id, 'SetProduce'),
            H.integer(town, 'SetProduce', -1))
    end

    F.SetUpgrade = function(id)
        local a = state()
        return set_upgrade_impl(a, H.integer(id, 'SetUpgrade'))
    end

    F.StartUpgrade = function(level, upgid)
        local a = state()
        return start_upgrade_impl(a, H.integer(level, 'StartUpgrade'), H.integer(upgid, 'StartUpgrade'))
    end

    F.StartExpansion = function(qty, hall)
        local a = state()
        return start_expansion_impl(a, H.integer(qty, 'StartExpansion'), H.integer(hall, 'StartExpansion'))
    end

    F.SetExpansion = function(peon, id)
        local a = state()
        local proxy = H.opt_handle(ctx, peon, 'unit', 'SetExpansion')
        if not proxy then return false end
        local rec = unit_rec(proxy)
        if not rec or rec.state.alive == false then return false end
        return set_expansion_impl(a, proxy, H.integer(id, 'SetExpansion'))
    end

    F.BasicExpansion = function(build_it, unitid)
        local a = state()
        local flag = H.boolean(build_it, 'BasicExpansion')
        local id = H.integer(unitid, 'BasicExpansion')
        if flag and F.HallsCompleted(id) then
            F.SetBuildExpa(town_count(a, id) + 1, id)
        end
    end

    F.UpgradeAll = function(baseid, newid)
        local a = state()
        F.SetBuildUnit(town_count_done(a, H.integer(baseid, 'UpgradeAll')), H.integer(newid, 'UpgradeAll'))
    end

    F.GuardSecondary = function(townid, qty, unitid)
        local tid = H.integer(townid, 'GuardSecondary')
        if F.TownHasHall(tid) and F.TownHasMine(tid) then
            F.SecondaryTown(tid, H.integer(qty, 'GuardSecondary'), H.integer(unitid, 'GuardSecondary'))
        end
    end

    F.MeleeTownHall = function(townid, unitid)
        local tid = H.integer(townid, 'MeleeTownHall')
        if F.TownHasMine(tid) and not F.TownHasHall(tid) then
            F.SecondaryTown(tid, 1, H.integer(unitid, 'MeleeTownHall'))
        end
    end

    F.FoodPool = function(food, weak, id1, use1, strong, id2, use2)
        local a = state()
        local amount = H.integer(food, 'FoodPool')
        local is_weak = H.boolean(weak, 'FoodPool')
        local first = H.integer(id1, 'FoodPool')
        local u1 = H.integer(use1, 'FoodPool')
        local is_strong = H.boolean(strong, 'FoodPool')
        local second = H.integer(id2, 'FoodPool')
        local u2 = H.integer(use2, 'FoodPool')
        if is_strong then
            local use = u2 ~= 0 and u2 or 1
            F.SetBuildUnit((amount - u1 * town_count(a, first)) // use, second)
        elseif is_weak then
            local use = u1 ~= 0 and u1 or 1
            F.SetBuildUnit((amount - u2 * town_count(a, second)) // use, first)
        end
    end

    F.WaitForUnits = function(unitid, qty)
        local a = state()
        local id = H.integer(unitid, 'WaitForUnits')
        local want = H.integer(qty, 'WaitForUnits')
        local function done() return town_count_done(a, id) == want end
        if not in_thread() then return end
        local guard = 0
        while not done() and guard < 300 and not ctx.aborted do
            guard = guard + 1
            F.Sleep(2)
        end
    end

    F.WaitForTown = function(towns, townid)
        local a = state()
        local want = H.integer(towns, 'WaitForTown')
        local id = H.integer(townid, 'WaitForTown')
        if not in_thread() then return end
        local i = 0
        while i < 12 and not ctx.aborted do
            F.Sleep(10)
            if town_count(a, id) >= want then break end
            i = i + 1
        end
    end

    F.WaitForSignal = function()
        local a = state()
        local queue = current_command_queue(a)
        if not in_thread() then
            if #queue == 0 then return 0 end
            local entry = table.remove(queue)
            return as_int(entry and entry.command, 0)
        end
        while #queue == 0 and not ctx.aborted do
            F.Sleep(2)
        end
        local entry = table.remove(queue)
        return as_int(entry and entry.command, 0)
    end

    F.Sleep = function(seconds)
        local secs = H.real(seconds, 'Sleep')
        if secs < 0 then secs = 0 end
        local a = state()
        if in_thread() then
            ctx.sched:wait(secs)
        else
            a.sleep_skipped = (a.sleep_skipped or 0) + secs
        end
    end

    F.StartThread = function(func)
        local fn = as_code(func, 'StartThread')
        if not fn then return end
        ctx.sched:spawn_now(fn, 'StartThread')
    end

    F.StartTownBuilder = function(func)
        F.StartThread(func)
    end

    F.StaggerSleep = function(base, spread)
        local b = H.real(base, 'StaggerSleep')
        local s = H.real(spread, 'StaggerSleep')
        local players = 12
        local fn = api:impl_of('jass.common', 'GetPlayers')
        if fn then
            local ok, n = pcall(fn, ctx)
            if ok and type(n) == 'number' and n > 0 then players = n end
        end
        F.Sleep(b + s * ai_index(state()) / players)
    end

    F.SleepForever = function()
        local a = state()
        if not in_thread() then
            a.loop_truncated = 'SleepForever'
            return
        end
        while not ctx.aborted do
            F.Sleep(100)
        end
    end

    F.PlayGame = function()
        F.StartBuildLoop()
        F.SleepForever()
    end

    F.SuicideSleep = function(seconds)
        local a = state()
        local secs = H.integer(seconds, 'SuicideSleep')
        a.sleep_seconds = as_int(a.sleep_seconds, 0) - secs
        if secs <= 0 then return end
        if not in_thread() then
            a.sleep_skipped = (a.sleep_skipped or 0) + secs
            return
        end
        while secs > 0 and not ctx.aborted do
            if a.allow_signal_abort and F.CommandsWaiting() ~= 0 then break end
            local chunk = secs >= 5 and 5 or secs
            F.Sleep(chunk)
            secs = secs - chunk
        end
    end

    -------------------------------------------------------------------
    -- 攻击波计划（harass_* / defense_* 数组）
    -------------------------------------------------------------------
    F.SetAssaultGroup = function(qty, max, unitid)
        local a = state()
        local q = H.integer(qty, 'SetAssaultGroup')
        local m = H.integer(max, 'SetAssaultGroup')
        local id = H.integer(unitid, 'SetAssaultGroup')
        F.Conversions(m, id)
        if q <= 0 and town_count_done(a, id) == 0 then return end
        local i = as_int(a.harass_length, 0)
        a.harass_qty[i] = q
        a.harass_max[i] = m
        a.harass_units[i] = id
        a.harass_length = i + 1
        sync_assault_alias(a)
    end

    F.Interleave3 = function(e1, m1, h1, u1, e2, m2, h2, u2, e3, m3, h3, u3)
        local a = state()
        local q1 = difficulty_choice(a, H.integer(e1, 'Interleave3'), H.integer(m1, 'Interleave3'), H.integer(h1, 'Interleave3'))
        local q2 = difficulty_choice(a, H.integer(e2, 'Interleave3'), H.integer(m2, 'Interleave3'), H.integer(h2, 'Interleave3'))
        local q3 = difficulty_choice(a, H.integer(e3, 'Interleave3'), H.integer(m3, 'Interleave3'), H.integer(h3, 'Interleave3'))
        local id1, id2, id3 = H.integer(u1, 'Interleave3'), H.integer(u2, 'Interleave3'), H.integer(u3, 'Interleave3')
        local i1, i2, i3 = 1, 1, 1
        local guard = 0
        while (q1 > 0 or q2 > 0 or q3 > 0) and guard < 10000 do
            guard = guard + 1
            if q1 > 0 then F.SetAssaultGroup(i1, i1, id1); q1 = q1 - 1; i1 = i1 + 1 end
            if q2 > 0 then F.SetAssaultGroup(i2, i2, id2); q2 = q2 - 1; i2 = i2 + 1 end
            if q3 > 0 then F.SetAssaultGroup(i3, i3, id3); q3 = q3 - 1; i3 = i3 + 1 end
        end
    end

    F.SetMeleeGroup = function(unitid)
        local a = state()
        local id = H.integer(unitid, 'SetMeleeGroup')
        if id == get_hero_id(a) then
            F.SetAssaultGroup(1, 9, id)
        else
            F.SetAssaultGroup((town_count_done(a, id) * 3) // 4, 20, id)
        end
    end

    F.CampaignDefender = function(level, qty, unitid)
        local a = state()
        local lvl = H.integer(level, 'CampaignDefender')
        local q = H.integer(qty, 'CampaignDefender')
        local id = H.integer(unitid, 'CampaignDefender')
        if q > 0 and a.difficulty >= lvl then
            local i = as_int(a.defense_length, 0)
            a.defense_qty[i] = q
            a.defense_units[i] = id
            a.defense_length = i + 1
            F.Conversions(q, id)
            F.SetBuildUnit(q, id)
        end
    end

    F.CampaignDefenderEx = function(easy, med, hard, unitid)
        local a = state()
        local e = H.integer(easy, 'CampaignDefenderEx')
        local m = H.integer(med, 'CampaignDefenderEx')
        local h = H.integer(hard, 'CampaignDefenderEx')
        local id = H.integer(unitid, 'CampaignDefenderEx')
        if a.difficulty == EASY then
            F.CampaignDefender(EASY, e, id)
        elseif a.difficulty == NORMAL then
            F.CampaignDefender(NORMAL, m, id)
        else
            F.CampaignDefender(HARD, h, id)
        end
    end

    F.CampaignAttacker = function(level, qty, unitid)
        local a = state()
        local lvl = H.integer(level, 'CampaignAttacker')
        local q = H.integer(qty, 'CampaignAttacker')
        local id = H.integer(unitid, 'CampaignAttacker')
        if q > 0 and a.difficulty >= lvl then
            F.SetAssaultGroup(q, q, id)
        end
    end

    F.CampaignAttackerEx = function(easy, med, hard, unitid)
        local a = state()
        local e = H.integer(easy, 'CampaignAttackerEx')
        local m = H.integer(med, 'CampaignAttackerEx')
        local h = H.integer(hard, 'CampaignAttackerEx')
        local id = H.integer(unitid, 'CampaignAttackerEx')
        if a.difficulty == EASY then
            F.CampaignAttacker(EASY, e, id)
        elseif a.difficulty == NORMAL then
            F.CampaignAttacker(NORMAL, m, id)
        else
            F.CampaignAttacker(HARD, h, id)
        end
    end

    F.InitAssault = function()
        local a = state()
        reset_attack_roster(a)
    end

    F.AddAssault = function(qty, id)
        local a = state()
        return add_assault_impl(a, H.integer(qty, 'AddAssault'), H.integer(id, 'AddAssault'))
    end

    F.AddDefenders = function(qty, id)
        local a = state()
        return add_defenders_impl(a, H.integer(qty, 'AddDefenders'), H.integer(id, 'AddDefenders'))
    end

    F.WavePrepare = function(unitid)
        return unit_build_time(H.integer(unitid, 'WavePrepare'))
    end

    F.PrepTime = function()
        local a = state()
        local largest = 30
        for i = 0, as_int(a.harass_length, 0) - 1 do
            local id = a.harass_units[i] or 0
            local missing = (a.harass_qty[i] or 0) + get_ignored(a, id) - town_count(a, id)
            local prep = unit_build_time(id) * missing
            if prep > largest then largest = prep end
        end
        return largest
    end

    F.PrepSuicideOnPlayer = function(seconds)
        local a = state()
        local secs = H.integer(seconds, 'PrepSuicideOnPlayer')
        local wave_prep = F.PrepTime()
        a.sleep_seconds = as_int(a.sleep_seconds, 0) + secs
        if as_int(a.sleep_seconds, 0) - wave_prep > 0 then
            a.prep_wait = as_int(a.sleep_seconds, 0) - wave_prep
        end
        a.last_prep = { seconds = secs, prep_time = wave_prep, time = ctx:now() }
        return as_int(a.harass_length, 0) >= 1
    end

    F.FormGroup = function(seconds, testReady)
        local a = state()
        local secs = H.integer(seconds, 'FormGroup')
        local ready = H.boolean(testReady, 'FormGroup')
        -- 与 common.ai 一致：每次组队先清空攻击组，再按 harass_* 计划重建需求。
        reset_attack_roster(a)
        for i = 0, as_int(a.harass_length, 0) - 1 do
            local id = a.harass_units[i] or 0
            local qty = a.harass_qty[i] or 0
            local max = a.harass_max[i] or 0
            local count = town_count_done(a, id)
            F.Conversions(max, id)
            local desire
            if count >= max then
                desire = max
            elseif count < qty then
                desire = qty
            else
                desire = count
            end
            if desire > 0 then add_assault_impl(a, desire, id) end
        end
        refresh_rosters(a)
        local cap = attack_captain(a)
        local ready_percent = ready and 50 or 0
        a.last_form_group = {
            seconds = secs,
            test_ready = ready,
            time = ctx:now(),
            group_size = cap.member_total,
            full = cap.member_total >= cap.desired_total,
            readiness = roster_readiness(a, cap, 'both'),
            ready_percent = ready_percent,
            -- 简化：不在 native 内循环等待到组满/超时，由脚本的后续 Sleep 控制节奏。
        }
    end

    F.SleepUntilAtGoal = function()
        local a = state()
        if not in_thread() then return end
        local guard = 0
        while guard < 128 and not ctx.aborted do
            local cap = attack_captain(a)
            refresh_rosters(a)
            if cap.retreating or cap.at_goal or cap.at_home or cap.member_total == 0 then break end
            guard = guard + 1
            F.Sleep(3)
        end
    end

    F.SleepInCombat = function()
        local a = state()
        if not in_thread() then return end
        local rounds = 0
        while rounds < 8 and not ctx.aborted do
            rounds = rounds + 1
            local cap = attack_captain(a)
            local inner = 0
            while cap.in_combat and cap.member_total > 0 and inner < 32 and not ctx.aborted do
                inner = inner + 1
                F.Sleep(1)
                refresh_rosters(a)
                cap = attack_captain(a)
            end
            if not cap.in_combat then break end
        end
    end

    F.CommonSleepUntilTargetDead = function(target, reform)
        local a = state()
        local rec = unit_rec(target)
        if not rec then return end
        local do_reform = H.boolean(reform, 'CommonSleepUntilTargetDead')
        a.last_target_sleep = { target = target, reform = do_reform, time = ctx:now() }
        local function stop()
            local cap = attack_captain(a)
            refresh_rosters(a)
            if cap.retreating then return true end
            if roster_readiness(a, cap, 'hp') <= 40 then return true end
            local r = unit_rec(target)
            if not r or r.state.alive == false then return true end
            if is_unit_invisible(r.state) then return true end
            return false
        end
        if not in_thread() then
            if not stop() and not F.TownThreatened() then F.AttackMoveKill(target) end
            return
        end
        local guard = 0
        while guard < 64 and not ctx.aborted and not stop() do
            guard = guard + 1
            if not F.TownThreatened() then F.AttackMoveKill(target) end
            F.Sleep(3)
            if do_reform and as_int(a.sleep_seconds, 0) < -40 then
                local cap = attack_captain(a)
                if cap.in_combat then
                    a.sleep_seconds = as_int(a.sleep_seconds, 0) + 5
                else
                    a.sleep_seconds = 0
                    F.FormGroup(1, false)
                end
            end
        end
    end

    F.SleepUntilTargetDead = function(target)
        F.CommonSleepUntilTargetDead(target, false)
    end

    F.ReformUntilTargetDead = function(target)
        F.CommonSleepUntilTargetDead(target, true)
    end

    F.AttackMoveKillA = function(target)
        if target == nil or target == 0 then
            F.SuicideSleep(3)
            return
        end
        F.AttackMoveKill(target)
        F.ReformUntilTargetDead(target)
        F.SleepInCombat()
    end

    F.AttackMoveKill = function(target)
        local a = state()
        local rec = unit_rec(target)
        if not rec or rec.state.alive == false then return end
        local ust = rec.state
        local cap = attack_captain(a)
        refresh_rosters(a)
        cap.target_unit = target
        cap.target_x, cap.target_y = tonumber(ust.x) or 0, tonumber(ust.y) or 0
        cap.target_player, cap.target_player_units = nil, nil
        cap.target_mode = 'unit'
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        set_attack_move(a, {
            kind = 'unit', target = target,
            x = cap.target_x, y = cap.target_y,
        })
    end

    F.AttackMoveXY = function(x, y)
        local a = state()
        local px = H.real(x, 'AttackMoveXY')
        local py = H.real(y, 'AttackMoveXY')
        local cap = attack_captain(a)
        refresh_rosters(a)
        cap.target_x, cap.target_y = px, py
        cap.target_player, cap.target_player_units, cap.target_unit = nil, nil, nil
        cap.target_mode = 'point'
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        set_attack_move(a, { kind = 'point', x = px, y = py })
    end

    F.AttackMoveXYA = function(x, y)
        local a = state()
        local px = H.real(x, 'AttackMoveXYA')
        local py = H.real(y, 'AttackMoveXYA')
        if a.zep_next_wave then
            F.LoadZepWave(px, py)
            a.zep_next_wave = false
        end
        F.AttackMoveXY(px, py)
        F.SleepUntilAtGoal()
        F.SleepInCombat()
    end

    F.LoadZepWave = function(x, y)
        local a = state()
        a.zep_wave = { x = H.real(x, 'LoadZepWave'), y = H.real(y, 'LoadZepWave'), time = ctx:now() }
    end

    F.MinorCreepAttack = function()
        local target = F.GetMinorCreep()
        F.SetAllianceTarget(target)
        F.FormGroup(3, true)
        F.AttackMoveKillA(target)
    end

    F.MajorCreepAttack = function()
        local target = F.GetMajorCreep()
        F.SetAllianceTarget(target)
        F.FormGroup(3, true)
        F.AttackMoveKillA(target)
    end

    F.CreepAttackEx = function()
        local a = state()
        local target = F.GetCreepCamp(as_int(a.min_creeps, -1), as_int(a.max_creeps, -1),
            a.allow_air_creeps == true)
        F.SetAllianceTarget(target)
        F.FormGroup(3, true)
        F.AttackMoveKillA(target)
    end

    F.AnyPlayerAttack = function()
        local a = state()
        local hall = F.GetEnemyExpansion()
        if hall == nil then
            F.StartGetEnemyBase()
            local guard = 0
            while F.WaitGetEnemyBase() and guard < 8 and not ctx.aborted do
                guard = guard + 1
                if not in_thread() then break end
                F.Sleep(1)
            end
            hall = F.GetEnemyBase()
        end
        if hall == nil then return end
        F.SetAllianceTarget(hall)
        F.FormGroup(3, true)
        F.AttackMoveKillA(hall)
    end

    F.ExpansionAttack = function()
        local a = state()
        local creep = F.GetExpansionFoe()
        F.FormGroup(3, true)
        if creep == nil then
            local x = F.GetExpansionX()
            if x ~= -1 then
                F.AttackMoveXYA(x, F.GetExpansionY())
            end
        else
            F.AttackMoveKillA(creep)
        end
    end

    F.AddSiege = function()
        for _, name in ipairs { 'SHADE', 'MEAT_WAGON', 'MORTAR', 'TANK', 'BALLISTA', 'CATAPULT' } do
            local id = A[name]
            if type(id) == 'number' then F.SetAssaultGroup(0, 9, id) end
        end
    end

    F.SingleMeleeAttack = function(needs_exp, has_siege, major_ok, air_units)
        local a = state()
        local ne = H.boolean(needs_exp, 'SingleMeleeAttack')
        local hs = H.boolean(has_siege, 'SingleMeleeAttack')
        local mo = H.boolean(major_ok, 'SingleMeleeAttack')
        local au = H.boolean(air_units, 'SingleMeleeAttack')
        a.last_melee_attack = { needs_exp = ne, has_siege = hs, major_ok = mo, air_units = au, time = ctx:now() }
        if F.TownThreatened() then
            F.Sleep(2)
            return
        end
        if a.get_zeppelin and ai_gold(a) > 300 and ai_wood(a) > 100 then
            F.PurchaseZeppelin()
            a.get_zeppelin = false
            a.ready_for_zeppelin = false
            return
        end
        a.ready_for_zeppelin = true
        local allies = F.GetAllyCount(player_proxy_of(ai_index(a))) > 0
        if allies and a.melee_difficulty ~= MELEE_NEWBIE then
            local common = F.GetAllianceTarget()
            if common ~= nil then
                if F.GetMegaTarget() ~= nil then F.AddSiege() end
                F.FormGroup(3, true)
                F.AttackMoveKillA(common)
                a.alliance_target = nil
                return
            end
        end
        if ne then
            local creep = F.GetExpansionFoe()
            if creep ~= nil then
                F.SetAllianceTarget(creep)
                F.FormGroup(3, true)
                F.AttackMoveKillA(creep)
                F.Sleep(20)
                a.take_exp = false
                return
            end
        end
        if a.melee_difficulty ~= MELEE_NEWBIE then
            local mega = F.GetMegaTarget()
            if mega ~= nil then
                F.AddSiege()
                F.FormGroup(3, true)
                F.AttackMoveKillA(mega)
                return
            end
        end
        local hall = F.GetEnemyExpansion()
        local daytime = tonumber(ctx.game and ctx.game.time_of_day) or 8.0
        local can_siege = hs and (au or (daytime >= 4 and daytime <= 12))
        if hall ~= nil and (can_siege or not F.IsTowered(hall)) then
            local minimum
            if a.melee_difficulty == MELEE_NEWBIE then
                minimum = 3
            elseif allies and a.melee_difficulty == MELEE_NORMAL then
                minimum = 1
            else
                minimum = 0
            end
            if as_int(a.exp_seen, 0) >= minimum then
                a.exp_seen = 0
                F.AddSiege()
                F.SetAllianceTarget(hall)
                F.FormGroup(3, true)
                F.AttackMoveKillA(hall)
                return
            end
            a.exp_seen = as_int(a.exp_seen, 0) + 1
        end
        if can_siege then
            F.AddSiege()
            F.AnyPlayerAttack()
            return
        end
        if as_int(a.min_creeps, -1) ~= -1 then
            F.CreepAttackEx()
            return
        end
        if mo then
            F.MajorCreepAttack()
        else
            F.MinorCreepAttack()
        end
    end

    F.GetZeppelin = function()
        local a = state()
        if a.ready_for_zeppelin ~= false then a.get_zeppelin = true end
    end

    F.PurchaseZeppelin = function()
        local a = state()
        a.zeppelin_purchased = as_int(a.zeppelin_purchased, 0) + 1
        a.zeppelin = { time = ctx:now() }
    end

    -------------------------------------------------------------------
    -- 武器 / 目标 / 敌情
    -------------------------------------------------------------------
    -------------------------------------------------------------------
    -- 船长（Captain*）与守卫
    -------------------------------------------------------------------
    F.CreateCaptains = function()
        local a = state()
        local created = new_captains()
        created.created = true
        created.created_at = ctx:now()
        local sx, sy = town_spot_coords(a)
        for _, which in ipairs { ATTACK_CAPTAIN, DEFENSE_CAPTAIN } do
            local r = created[which]
            r.home_x, r.home_y = sx, sy
            r.x, r.y = sx, sy
            r.at_home = true
        end
        a.captains = created
    end

    F.SetCaptainHome = function(which, x, y)
        local a = state()
        ensure_captains(a)
        local w = H.integer(which, 'SetCaptainHome')
        local px = H.real(x, 'SetCaptainHome')
        local py = H.real(y, 'SetCaptainHome')
        for _, idx in ipairs { ATTACK_CAPTAIN, DEFENSE_CAPTAIN } do
            if w == BOTH_CAPTAINS or w == idx then
                local r = a.captains[idx]
                r.home_x, r.home_y = px, py
                r.x, r.y = px, py
                r.at_home = true
                r.at_goal = false
                r.retreating = false
                r.in_combat = false
                clear_roster_target(r, true)
                r.target_mode = 'home'
            end
        end
    end

    F.ResetCaptainLocs = function()
        local a = state()
        ensure_captains(a)
        local sx, sy = town_spot_coords(a)
        for _, idx in ipairs { ATTACK_CAPTAIN, DEFENSE_CAPTAIN } do
            local r = a.captains[idx]
            r.home_x, r.home_y = sx, sy
            r.x, r.y = sx, sy
            r.at_home = true
            r.retreating = false
            r.in_combat = false
            clear_roster_target(r, true)
            r.target_mode = 'home'
        end
    end

    F.ShiftTownSpot = function(x, y)
        local a = state()
        a.town_spot = { x = H.real(x, 'ShiftTownSpot'), y = H.real(y, 'ShiftTownSpot') }
    end

    F.TeleportCaptain = function(x, y)
        local a = state()
        local cap = attack_captain(a)
        local px = H.real(x, 'TeleportCaptain')
        local py = H.real(y, 'TeleportCaptain')
        cap.x, cap.y = px, py
        cap.at_home = false
        push_order(a, { kind = 'teleport_captain', x = px, y = py })
    end

    F.ClearCaptainTargets = function()
        local a = state()
        ensure_captains(a)
        for _, idx in ipairs { ATTACK_CAPTAIN, DEFENSE_CAPTAIN } do
            clear_roster_target(a.captains[idx], true)
        end
    end

    local function captain_order_target(kind, ...)
        local a = state()
        local cap = attack_captain(a)
        refresh_rosters(a)
        local args = { ... }
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        if kind == 'point' then
            cap.target_x, cap.target_y = args[1], args[2]
            cap.target_player, cap.target_player_units, cap.target_unit = nil, nil, nil
            cap.target_mode = 'point'
            push_order(a, { kind = 'captain_attack', x = args[1], y = args[2] })
        elseif kind == 'units' then
            cap.target_player_units = args[1]
            cap.target_player, cap.target_unit = nil, nil
            cap.target_mode = 'units'
            push_order(a, { kind = 'captain_vs_units', player = args[1] })
        elseif kind == 'player' then
            cap.target_player = args[1]
            cap.target_player_units, cap.target_unit = nil, nil
            cap.target_mode = 'player'
            push_order(a, { kind = 'captain_vs_player', player = args[1] })
        end
    end

    F.CaptainAttack = function(x, y)
        captain_order_target('point', H.real(x, 'CaptainAttack'), H.real(y, 'CaptainAttack'))
    end

    F.CaptainVsUnits = function(id)
        local st = player_state_of(id, 'CaptainVsUnits')
        captain_order_target('units', st.index)
    end

    F.CaptainVsPlayer = function(id)
        local st = player_state_of(id, 'CaptainVsPlayer')
        captain_order_target('player', st.index)
    end

    F.CaptainGoHome = function()
        local a = state()
        local cap = attack_captain(a)
        cap.x, cap.y = cap.home_x, cap.home_y
        cap.at_home = true
        cap.at_goal = false
        cap.retreating = true
        cap.in_combat = false
        clear_roster_target(cap, true)
        cap.target_mode = 'home'
        push_order(a, { kind = 'captain_go_home' })
    end

    F.CaptainIsHome = function()
        return attack_captain(state()).at_home == true
    end

    F.CaptainIsFull = function()
        local a = state()
        refresh_rosters(a)
        local cap = attack_captain(a)
        return cap.member_total >= cap.desired_total
    end

    F.CaptainIsEmpty = function()
        local a = state()
        refresh_rosters(a)
        return attack_captain(a).member_total == 0
    end

    F.CaptainGroupSize = function()
        local a = state()
        refresh_rosters(a)
        return attack_captain(a).member_total
    end

    F.CaptainReadiness = function()
        return roster_readiness(state(), attack_captain(state()), 'both')
    end

    F.CaptainReadinessHP = function()
        return roster_readiness(state(), attack_captain(state()), 'hp')
    end

    F.CaptainReadinessMa = function()
        return roster_readiness(state(), attack_captain(state()), 'ma')
    end

    F.CaptainRetreating = function()
        return attack_captain(state()).retreating == true
    end

    F.CaptainAtGoal = function()
        return attack_captain(state()).at_goal == true
    end

    F.CaptainInCombat = function(attack_captain)
        local a = state()
        ensure_captains(a)
        refresh_rosters(a)
        local flag = H.boolean(attack_captain, 'CaptainInCombat')
        local which = flag and ATTACK_CAPTAIN or DEFENSE_CAPTAIN
        a.captains.last_combat_query = which
        return a.captains[which].in_combat == true
    end

    F.AddGuardPost = function(id, x, y)
        local a = state()
        a.guard_posts[#a.guard_posts + 1] = {
            id = H.integer(id, 'AddGuardPost'),
            x = H.real(x, 'AddGuardPost'),
            y = H.real(y, 'AddGuardPost'),
            filled = false,
        }
    end

    F.FillGuardPosts = function()
        local a = state()
        local n = 0
        for _, post in ipairs(a.guard_posts) do
            post.filled = true
            n = n + 1
        end
        a.guard_posts_filled = n
        a.guard_posts_action = 'fill'
        push_order(a, { kind = 'fill_guard_posts', count = n })
    end

    F.ReturnGuardPosts = function()
        local a = state()
        local n = 0
        for _, post in ipairs(a.guard_posts) do
            post.filled = true
            n = n + 1
        end
        a.guard_posts_returned = as_int(a.guard_posts_returned, 0) + n
        a.guard_posts_action = 'return'
        push_order(a, { kind = 'return_guard_posts', count = n })
    end

    -------------------------------------------------------------------
    -- 自杀式攻击 / 攻击指令
    -------------------------------------------------------------------
    local function common_suicide_order(a, standard, bldgs, seconds, st, x, y)
        a.sleep_seconds = as_int(a.sleep_seconds, 0) + seconds
        refresh_rosters(a)
        local cap = attack_captain(a)
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        local kind
        if standard then
            kind = bldgs and 'player' or 'units'
            cap.target_player = st.index
            cap.target_player_units = (not bldgs) and st.index or nil
            cap.target_unit = nil
            cap.target_x, cap.target_y = nil, nil
            cap.target_mode = kind
        else
            kind = 'point'
            cap.target_x, cap.target_y = x, y
            cap.target_player, cap.target_player_units, cap.target_unit = nil, nil, nil
            cap.target_mode = 'point'
        end
        local order = {
            kind = kind, seconds = seconds, player = st.index,
            x = x, y = y, at = ctx:now() + seconds,
        }
        a.last_suicide = order
        push_limited(a.suicide_history, order, 64)
        set_attack_move(a, {
            kind = 'suicide_' .. kind, player = st.index, x = x, y = y, seconds = seconds,
        })
        -- common.ai 的 CommonSuicideOnPlayer 在收尾时清空当前攻击波计划
        a.harass_length = 0
        sync_assault_alias(a)
        return order
    end

    F.SuicidePlayer = function(id, check_full)
        local a = state()
        local st = player_state_of(id, 'SuicidePlayer')
        local check = H.boolean(check_full, 'SuicidePlayer')
        refresh_rosters(a)
        local cap = attack_captain(a)
        if check and cap.member_total < cap.desired_total then
            a.last_suicide_blocked = { player = st.index, time = ctx:now() }
            return false
        end
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        cap.target_player = st.index
        cap.target_player_units = nil
        cap.target_unit = nil
        cap.target_mode = 'player'
        local move = { kind = 'suicide_player', player = st.index, check_full = check }
        set_attack_move(a, move)
        a.last_suicide = { kind = 'player', player = st.index, seconds = 0, check_full = check, time = ctx:now() }
        push_limited(a.suicide_history, a.last_suicide, 64)
        return true
    end

    F.SuicidePlayerUnits = function(id, check_full)
        local a = state()
        local st = player_state_of(id, 'SuicidePlayerUnits')
        local check = H.boolean(check_full, 'SuicidePlayerUnits')
        refresh_rosters(a)
        local cap = attack_captain(a)
        if check and cap.member_total < cap.desired_total then
            a.last_suicide_blocked = { player = st.index, time = ctx:now() }
            return false
        end
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        cap.target_player = st.index
        cap.target_player_units = st.index
        cap.target_unit = nil
        cap.target_mode = 'units'
        local move = { kind = 'suicide_units', player = st.index, check_full = check }
        set_attack_move(a, move)
        a.last_suicide = { kind = 'units', player = st.index, seconds = 0, check_full = check, time = ctx:now() }
        push_limited(a.suicide_history, a.last_suicide, 64)
        return true
    end

    F.CommonSuicideOnPlayer = function(standard, bldgs, seconds, p, x, y)
        local a = state()
        local std = H.boolean(standard, 'CommonSuicideOnPlayer')
        local with_bldgs = H.boolean(bldgs, 'CommonSuicideOnPlayer')
        local secs = H.integer(seconds, 'CommonSuicideOnPlayer')
        local st = player_state_of(p, 'CommonSuicideOnPlayer')
        local px = H.real(x, 'CommonSuicideOnPlayer')
        local py = H.real(y, 'CommonSuicideOnPlayer')
        if secs < 0 then secs = 0 end
        common_suicide_order(a, std, with_bldgs, secs, st, px, py)
    end

    F.SuicideOnPlayer = function(seconds, p)
        local a = state()
        local secs = H.integer(seconds, 'SuicideOnPlayer')
        local st = player_state_of(p, 'SuicideOnPlayer')
        if secs < 0 then secs = 0 end
        common_suicide_order(a, true, true, secs, st, 0, 0)
    end

    F.SuicideOnUnits = function(seconds, p)
        local a = state()
        local secs = H.integer(seconds, 'SuicideOnUnits')
        local st = player_state_of(p, 'SuicideOnUnits')
        if secs < 0 then secs = 0 end
        common_suicide_order(a, true, false, secs, st, 0, 0)
    end

    F.SuicideOnPoint = function(seconds, p, x, y)
        local a = state()
        local secs = H.integer(seconds, 'SuicideOnPoint')
        local st = player_state_of(p, 'SuicideOnPoint')
        local px = H.real(x, 'SuicideOnPoint')
        local py = H.real(y, 'SuicideOnPoint')
        if secs < 0 then secs = 0 end
        common_suicide_order(a, false, false, secs, st, px, py)
    end

    F.SuicideOnPlayerEx = function(easy, med, hard, p)
        local a = state()
        local secs = difficulty_choice(a, H.integer(easy, 'SuicideOnPlayerEx'),
            H.integer(med, 'SuicideOnPlayerEx'), H.integer(hard, 'SuicideOnPlayerEx'))
        F.SuicideOnPlayer(secs, p)
    end

    F.SuicideOnUnitsEx = function(easy, med, hard, p)
        local a = state()
        local secs = difficulty_choice(a, H.integer(easy, 'SuicideOnUnitsEx'),
            H.integer(med, 'SuicideOnUnitsEx'), H.integer(hard, 'SuicideOnUnitsEx'))
        F.SuicideOnUnits(secs, p)
    end

    F.SuicideOnPointEx = function(easy, med, hard, p, x, y)
        local a = state()
        local secs = difficulty_choice(a, H.integer(easy, 'SuicideOnPointEx'),
            H.integer(med, 'SuicideOnPointEx'), H.integer(hard, 'SuicideOnPointEx'))
        F.SuicideOnPoint(secs, p, x, y)
    end

    F.SuicideUntilSignal = function(seconds, p)
        local a = state()
        local secs = H.integer(seconds, 'SuicideUntilSignal')
        local st = player_state_of(p, 'SuicideUntilSignal')
        a.suicide_until_signal = { seconds = secs, player = st.index, time = ctx:now() }
        if secs < 0 then secs = 0 end
        common_suicide_order(a, true, true, secs, st, 0, 0)
    end

    F.ForeverSuicideOnPlayer = function(seconds, p)
        local a = state()
        local secs = H.integer(seconds, 'ForeverSuicideOnPlayer')
        local st = player_state_of(p, 'ForeverSuicideOnPlayer')
        a.forever_suicide = { seconds = secs, player = st.index, time = ctx:now() }
        if secs < 0 then secs = 0 end
        common_suicide_order(a, true, true, secs, st, 0, 0)
    end

    F.SuicideOnPlayerWave = function()
        local a = state()
        a.suicide_wave = { time = ctx:now() }
        push_order(a, { kind = 'suicide_on_player_wave' })
    end

    F.SuicideOnce = function(easy, med, hard, unitid)
        local a = state()
        local qty = difficulty_choice(a, H.integer(easy, 'SuicideOnce'),
            H.integer(med, 'SuicideOnce'), H.integer(hard, 'SuicideOnce'))
        F.SuicideUnit(qty, H.integer(unitid, 'SuicideOnce'))
    end

    F.SuicideUnit = function(count, unitid)
        local a = state()
        local c = H.integer(count, 'SuicideUnit')
        local id = H.integer(unitid, 'SuicideUnit')
        local order = { count = c, unitid = id, player = ai_index(a), time = ctx:now() }
        a.last_suicide_unit = order
        push_limited(a.suicide_unit_orders, order, 64)
        local cap = attack_captain(a)
        refresh_rosters(a)
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        cap.target_mode = 'unit_suicide'
        push_order(a, { kind = 'suicide_unit', count = c, unitid = id })
    end

    F.SuicideUnitEx = function(ct, uid, pid)
        local a = state()
        local c = H.integer(ct, 'SuicideUnitEx')
        local id = H.integer(uid, 'SuicideUnitEx')
        local p = H.integer(pid, 'SuicideUnitEx')
        local order = { count = c, unitid = id, player = p, time = ctx:now() }
        a.last_suicide_unit = order
        push_limited(a.suicide_unit_orders, order, 64)
        local cap = attack_captain(a)
        refresh_rosters(a)
        cap.at_home = false
        cap.at_goal = true
        cap.retreating = false
        cap.in_combat = true
        cap.target_mode = 'unit_suicide'
        push_order(a, { kind = 'suicide_unit_ex', count = c, unitid = id, player = p })
    end

    F.SuicideUnitA = function(unitid)
        local id = H.integer(unitid, 'SuicideUnitA')
        if id ~= 0 then F.SuicideUnit(1, id) end
        F.Sleep(0.1)
    end

    F.SuicideUnitB = function(unitid, playerid)
        local id = H.integer(unitid, 'SuicideUnitB')
        local p = H.integer(playerid, 'SuicideUnitB')
        if id ~= 0 then F.SuicideUnitEx(1, id, p) end
        F.Sleep(0.1)
    end

    F.SuicideUnits = function(u1, u2, u3, u4, u5, u6, u7, u8, u9, uA)
        local a = state()
        a.mass_suicide = true
        -- 简化：真实 common.ai 这里是无限刷兵循环，本地只执行一波（避免测试被永久循环卡住）。
        local ids = { u1, u2, u3, u4, u5, u6, u7, u8, u9, uA }
        for i = 1, 10 do
            local id = H.integer(ids[i], 'SuicideUnits')
            if id ~= 0 then F.SuicideUnitA(id) end
        end
    end

    F.SuicideUnitsEx = function(playerid, u1, u2, u3, u4, u5, u6, u7, u8, u9, uA)
        local a = state()
        local p = H.integer(playerid, 'SuicideUnitsEx')
        a.mass_suicide = true
        local ids = { u1, u2, u3, u4, u5, u6, u7, u8, u9, uA }
        for i = 1, 10 do
            local id = H.integer(ids[i], 'SuicideUnitsEx')
            if id ~= 0 then F.SuicideUnitB(id, p) end
        end
    end

    -------------------------------------------------------------------
    -- 采集 / 守卫 / 传送 / 换单位
    -------------------------------------------------------------------
    F.ClearHarvestAI = function()
        local a = state()
        a.harvest = {}
        a.gathering_stopped = false
    end

    F.HarvestGold = function(town, peons)
        local a = state()
        local idx = H.integer(town, 'HarvestGold')
        local n = H.integer(peons, 'HarvestGold')
        a.harvest[idx] = a.harvest[idx] or {}
        a.harvest[idx].gold = n
    end

    F.HarvestWood = function(town, peons)
        local a = state()
        local idx = H.integer(town, 'HarvestWood')
        local n = H.integer(peons, 'HarvestWood')
        a.harvest[idx] = a.harvest[idx] or {}
        a.harvest[idx].wood = n
    end

    F.StopGathering = function()
        local a = state()
        a.gathering_stopped = true
        a.harvest = {}
        a.last_stop_gathering = ctx:now()
    end

    F.MergeUnits = function(qty, a_id, b_id, make_id)
        local a = state()
        local q = H.integer(qty, 'MergeUnits')
        local first = H.integer(a_id, 'MergeUnits')
        local second = H.integer(b_id, 'MergeUnits')
        local made = H.integer(make_id, 'MergeUnits')
        local order = { qty = q, a = first, b = second, make = made, time = ctx:now() }
        push_limited(a.merges, order, 64)
        return completed_total(a, first) >= q and completed_total(a, second) >= q
    end

    F.ConvertUnits = function(qty, id)
        local a = state()
        local q = H.integer(qty, 'ConvertUnits')
        local type_id = H.integer(id, 'ConvertUnits')
        push_limited(a.conversions, { kind = 'convert_units', qty = q, id = type_id, time = ctx:now() }, 64)
        return true
    end

    F.ConvertNeeds = function(unitid)
        local id = H.integer(unitid, 'ConvertNeeds')
        if F.GetUnitCount(id) < 1 then F.StartUnit(1, id, -1) end
    end

    F.Conversions = function(desire, unitid)
        local a = state()
        local want = H.integer(desire, 'Conversions')
        local id = H.integer(unitid, 'Conversions')
        if get_unit_count(a, id) >= want then return end
        if A.HIPPO_RIDER ~= nil and id == A.HIPPO_RIDER then
            F.ConvertNeeds(A.ARCHER)
            F.ConvertNeeds(A.HIPPO)
            F.MergeUnits(want, A.ARCHER, A.HIPPO, A.HIPPO_RIDER)
        elseif A.BLK_SPHINX ~= nil and id == A.BLK_SPHINX then
            F.ConvertNeeds(A.OBS_STATUE)
            F.ConvertUnits(want, A.OBS_STATUE)
        end
    end

    F.Unsummon = function(unitid)
        local a = state()
        if unitid == nil or unitid == 0 then return end
        local rec = unit_rec(unitid)
        if not rec then
            H.handle(ctx, unitid, 'unit', 'Unsummon') -- 类型错误照常报出
            return
        end
        a.unsummoned = as_int(a.unsummoned, 0) + 1
        -- 复用 common 的 RemoveUnit 清理（物品掉落/选中状态/销毁句柄）
        local remove = api:impl_of('jass.common', 'RemoveUnit')
        if remove then
            remove(ctx, unitid)
        else
            ctx.handle:destroy(unitid, 'Unsummon')
        end
    end

    F.UnsummonAll = function()
        local a = state()
        local guard = 0
        while guard < 512 and not ctx.aborted do
            guard = guard + 1
            local building = F.GetBuilding(player_proxy_of(ai_index(a)))
            if building == nil then break end
            F.Unsummon(building)
            if in_thread() then F.Sleep(2) end
        end
    end

    -------------------------------------------------------------------
    -- 命令队列
    -------------------------------------------------------------------
    F.CommandsWaiting = function()
        local a = state()
        return #current_command_queue(a)
    end

    F.GetLastCommand = function()
        local a = state()
        local queue = current_command_queue(a)
        local entry = queue[#queue]
        return as_int(entry and entry.command, 0)
    end

    F.GetLastData = function()
        local a = state()
        local queue = current_command_queue(a)
        local entry = queue[#queue]
        return as_int(entry and entry.data, 0)
    end

    F.PopLastCommand = function()
        local a = state()
        local queue = current_command_queue(a)
        if #queue > 0 then table.remove(queue) end
    end

    -------------------------------------------------------------------
    -- 技能数组 / 英雄
    -------------------------------------------------------------------
    F.SkillArrays = function()
        local a = state()
        local level = hero_level(a)
        if level > as_int(a.max_hero_level, 0) then a.max_hero_level = level end
        local id = get_hero_id(a)
        local skills
        if id == a.hero_id then
            skills = a.skills1
        elseif id == a.hero_id2 then
            skills = a.skills2
        else
            skills = a.skills3
        end
        local value = skills and skills[level]
        return as_int(value, 0)
    end

    F.SetSkillArray = function(index, id)
        local a = state()
        local idx = H.integer(index, 'SetSkillArray')
        local hero = H.integer(id, 'SetSkillArray')
        local src = a.skill
        if type(src) ~= 'table' or next(src) == nil then
            local g = rawget(_G, 'skill')
            if type(g) == 'table' then src = g end
        end
        if type(src) ~= 'table' then src = {} end
        local dst
        if idx == 1 then
            if a.hero_id ~= hero then return end
            dst = a.skills1
        elseif idx == 2 then
            if a.hero_id2 ~= hero then return end
            dst = a.skills2
        else
            if a.hero_id3 ~= hero then return end
            dst = a.skills3
        end
        for i = 1, 10 do
            dst[i] = as_int(src[i], 0)
        end
    end

    F.AwaitMeleeHeroes = function()
        local a = state()
        local function done()
            local h1 = completed_total(a, a.hero_id or 0)
            local h2 = completed_total(a, a.hero_id2 or 0)
            if h2 > 0 then a.two_heroes = true end
            return h1 > 0 and (a.take_exp == true or (not a.two_heroes) or h2 > 0)
        end
        if not in_thread() then
            done()
            return
        end
        local guard = 0
        while guard < 300 and not done() and not ctx.aborted do
            guard = guard + 1
            F.Sleep(1)
        end
    end

    F.PickMeleeHero = function(raceid)
        local a = state()
        local race = H.integer(raceid, 'PickMeleeHero')
        local function pick(...)
            local out = {}
            for _, v in ipairs { ... } do
                if type(v) == 'number' then out[#out + 1] = v end
            end
            return out
        end
        local list
        if race == RACE_HUMAN then
            list = pick(A.ARCHMAGE, A.MTN_KING, A.PALADIN, A.BLOOD_MAGE)
        elseif race == RACE_ORC then
            list = pick(A.BLADE_MASTER, A.FAR_SEER, A.TAUREN_CHIEF, A.SHADOW_HUNTER)
        elseif race == RACE_NIGHTELF then
            list = pick(A.DEMON_HUNTER, A.KEEPER, A.MOON_BABE, A.WARDEN)
        elseif race == RACE_UNDEAD then
            list = pick(A.DEATH_KNIGHT, A.DREAD_LORD, A.LICH, A.CRYPT_LORD)
        else
            a.hero_id = 0
            return 0
        end
        local last = #list
        if last == 0 then
            a.hero_id = 0
            return 0
        end
        local first = ctx.rng:next_int(1, last)
        local second = last > 1 and ctx.rng:next_int(1, last - 1) or 1
        local third = last > 2 and ctx.rng:next_int(1, last - 2) or 1
        a.hero_id = list[first]
        list[first] = list[last]
        a.hero_id2 = list[second]
        list[second] = list[last > 1 and last - 1 or 1]
        a.hero_id3 = list[third]
        return a.hero_id
    end

    -------------------------------------------------------------------
    -- CampaignBasics / CampaignAI / StandardAI
    -------------------------------------------------------------------
    F.CampaignBasicsA = function()
        local a = state()
        local food_each = get_food_made(as_int(a.racial_farm, 0))
        F.ClearHarvestAI()
        local on_wood = 0
        if not F.CaptainInCombat(false) then on_wood = as_int(a.campaign_wood_peons, 0) end
        local gold_peons = as_int(a.campaign_gold_peons, 0)
        F.HarvestGold(0, gold_peons)
        F.HarvestWood(0, on_wood)
        if a.harvest_town1 then
            F.HarvestGold(1, gold_peons)
            F.HarvestWood(1, on_wood)
        end
        if a.harvest_town2 then
            F.HarvestGold(2, gold_peons)
            F.HarvestWood(2, on_wood)
        end
        if a.harvest_town3 then
            F.HarvestGold(3, gold_peons)
            F.HarvestWood(3, on_wood)
        end
        local farm = as_int(a.racial_farm, 0)
        local farms = town_count(a, farm)
        if a.do_campaign_farms and food_used_value(a) + food_each - 1 > food_each * (farms + 1) then
            F.StartUnit(farms + 1, farm, -1)
        end
        if a.build_campaign_attackers then F.BuildAttackers() end
        if not F.CaptainInCombat(false) then F.BuildDefenders() end
        F.FillGuardPosts()
        F.ReturnGuardPosts()
    end

    F.CampaignBasics = function()
        local a = state()
        F.Sleep(1)
        F.CampaignBasicsA()
        F.StaggerSleep(1, 5)
        if not in_thread() then
            a.loop_truncated = 'CampaignBasics'
            return
        end
        while not ctx.aborted do
            F.CampaignBasicsA()
            F.Sleep(as_int(a.campaign_basics_speed, 5))
        end
    end

    F.CampaignAI = function(farms, heroes)
        local a = state()
        local gd = 2
        local get_diff = api:impl_of('jass.common', 'GetGameDifficulty')
        if get_diff then
            local ok, value = pcall(get_diff, ctx)
            if ok and type(value) == 'number' then gd = math.floor(value) end
        end
        if gd == 0 then
            a.difficulty = EASY
            F.SetTargetHeroes(false)
            F.SetUnitsFlee(false)
        elseif gd == 1 then
            a.difficulty = NORMAL
            F.SetTargetHeroes(false)
            F.SetUnitsFlee(false)
        elseif gd == 2 then
            a.difficulty = HARD
            F.SetPeonsRepair(true)
        else
            a.difficulty = INSANE
        end
        F.InitAI()
        F.InitBuildArray()
        F.InitAssaultGroup()
        F.CreateCaptains()
        F.SetNewHeroes(false)
        local hero_code = as_code(heroes, 'CampaignAI')
        if hero_code ~= nil then F.SetHeroLevels(hero_code) end
        F.SetHeroesFlee(false)
        F.SetGroupsFlee(false)
        F.SetSlowChopping(true)
        F.GroupTimedLife(false)
        F.SetCampaignAI()
        F.Sleep(0.1)
        if farms ~= nil then a.racial_farm = H.integer(farms, 'CampaignAI') end
        F.StartThread(F.CampaignBasics)
        F.StartBuildLoop()
    end

    F.StandardAI = function(heroes, peons, attacks)
        local a = state()
        local hero_code = as_code(heroes, 'StandardAI')
        local peon_code = as_code(peons, 'StandardAI')
        local attack_code = as_code(attacks, 'StandardAI')
        local is_newbie = F.MeleeDifficulty() == MELEE_NEWBIE
        F.InitAI()
        F.SetMeleeAI()
        F.SetDefendPlayer(true)
        F.SetGroupsFlee(not is_newbie)
        F.SetHeroesBuyItems(not is_newbie)
        F.SetHeroesFlee(true)
        F.SetHeroesTakeItems(true)
        F.SetIgnoreInjured(true)
        F.SetPeonsRepair(true)
        F.SetSmartArtillery(not is_newbie)
        F.SetTargetHeroes(not is_newbie)
        F.SetUnitsFlee(not is_newbie)
        F.SetWatchMegaTargets(true)
        F.CreateCaptains()
        F.SetHeroLevels(hero_code)
        F.Sleep(0.1)
        F.StartThread(peon_code)
        F.StartThread(attack_code)
    end

    -------------------------------------------------------------------
    -- 杂项：Min / Max / 移除伤兵与攻城单位
    -------------------------------------------------------------------
    F.Min = function(A1, B1)
        local x = H.integer(A1, 'Min')
        local y = H.integer(B1, 'Min')
        if x < y then return x end
        return y
    end

    F.Max = function(A1, B1)
        local x = H.integer(A1, 'Max')
        local y = H.integer(B1, 'Max')
        if x > y then return x end
        return y
    end

    F.RemoveInjuries = function()
        local a = state()
        local pidx = ai_index(a)
        local injured = 0
        for _, rec in ctx.handle:iter_alive 'unit' do
            local ust = rec.state
            if ust and ust.alive ~= false and owner_index_of(ust) == pidx then
                local hp = tonumber(ust.hp) or 0
                local max_hp = tonumber(ust.max_hp) or 0
                if max_hp > 0 and hp < max_hp then injured = injured + 1 end
            end
        end
        -- 简化：攻击组按单位类型计数，不逐单位剔除伤兵；记录受伤数量并刷新预留。
        a.injuries_removed = injured
        a.last_remove_injuries = ctx:now()
        refresh_rosters(a)
    end

    F.RemoveSiege = function()
        local a = state()
        local r = attack_captain(a)
        local kept = {}
        for _, req in ipairs(r.requests or {}) do
            local rec = slk_unit_rec(req.id)
            local siege = rec ~= nil and (rec.atkType1 == 'siege' or rec.atkType2 == 'siege')
            if not siege then kept[#kept + 1] = req end
        end
        r.requests = kept
        r.desired = {}
        for _, req in ipairs(kept) do
            r.desired[req.id] = (r.desired[req.id] or 0) + math.max(0, req.qty or 0)
        end
        a.last_remove_siege = ctx:now()
        refresh_rosters(a)
    end

    -------------------------------------------------------------------
    -- 注册（243 个名字；缺一个会在 boot 时直接报错，避免隐藏的通用层兜底）
    -------------------------------------------------------------------
    local impls = {}
    local count = 0
    for name, fn in pairs(F) do
        if type(fn) == 'function' then
            count = count + 1
            impls[name] = function(_, ...) return fn(...) end
        end
    end
    assert(count == 243, string.format('jass.ai: 期望 243 个实现，实际 %d', count))
    api:impls_table('jass.ai', impls)

    -- 提前挂上默认 ctx.ai，让测试/脚本在第一次调用 native 前也能读到初始状态。
    -- （__ai_state 仍为 false，第一次 state() 时再补齐命令队列等运行时绑定。）
    if ctx.ai == nil then ctx.ai = default_state() end

    -- 让 `jass.ai.<fn>` 在脚本里也可用：globals.lua 的 jass 代理依次在 common/code/japi/ai
    -- 模块表里查键；给本模块表加一个指向自身的 `ai` 字段后，`jass.ai.CampaignAI` 即可命中。
    -- （`require 'jass.ai'` 与全局函数名本来就能用；此处不改变任何 native 的注册位置。）
    A.ai = A
end

return R
