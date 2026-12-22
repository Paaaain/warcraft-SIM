-- sim/natives/code_ext_b.lua — Blizzard.j（jass.code）补充实现 B（291 个）
--
-- 覆盖 logs/assign_code_b.txt 的 291 个缺失函数（MeleeStartingUnitsForPlayer … WidgetDropItem）。
-- 设计原则与 bj.lua 一致：
--   * 能用 jass.common 的优先转发（Blizzard.j 本身大量函数只是 common native 的薄包装）；
--   * Multiboard* / 镜头 / 声音 / 音乐 / TimerDialog / TerrainDeformation / Stock / Queue 等
--     状态型对象直接读写 common_* 已建立的句柄/全局状态，不另造一套数据结构；
--   * bj_* 全局按 Blizzard.j 语义直接读写脚本全局环境（_G），0 基玩家索引数组，
--     与 bj.lua / code_ext_a.lua 共用同一套 bj_meleeDefeated / bj_queuedExec* 等变量；
--   * 与 A 组 helper（MeleeFindNearestMine / MeleeCheckForLosersAndVictors / GetTransmissionDuration
--     等）通过 api:impl_of('jass.code', name) 在调用时解析：A 组实现存在就调用，不存在时使用
--     本模块内的等价简化实现（保证单独安装 B 组也能运行）。
--
-- 有意的简化与差异（逐条对应实现）：
--   * Melee 初始化：按真实 Blizzard.j 的种族布局创建初始建筑/农民/英雄（坐标与单位 id 一致），
--     但没有寻路/金矿采集 AI；随机英雄按 Blizzard 的 1..4 抽取并创建单位（优先经 A 组
--     MeleeRandomHeroLoc，bj_meleeGrantHeroItems 为真时由 A 组流程发初始物品）。
--     胜负判定优先委托 A 组 MeleeCheckForLosersAndVictors / MeleeCheckForCrippledPlayers；
--     A 组缺失时只做安全的本地近似（记录 defeated 标记并调用 RemovePlayerPreserveUnitsBJ）。
--   * 镜头：转发 common_game 的镜头状态；common.SetCameraBounds / SetCameraQuickPosition /
--     SetCameraRotateMode / SetCameraTargetController / SetCameraOrientController /
--     SetCinematicCamera / StopCamera 是 no-op，本模块额外把可观察参数记到
--     ctx.game.camera（bounds / quick_x / rotate / target_controller / orient_controller /
--     cinematic_model / stopped），供读回与测试断言。
--   * 声音 / 音乐：无音频输出，转发 common_ui 的 sound / music 状态；PlaySound 句柄由
--     KillSoundWhenDone 延后释放，bj_lastPlayedSound / bj_lastPlayedMusic 与真实一致。
--     环境音（bj_dayAmbientSound / bj_nightAmbientSound / bj_dawnSound / bj_duskSound）懒创建。
--   * 界面 / 对话框：MeleeVictoryDialogBJ 按真实流程创建 dialog / trigger 并注册事件；
--     RemovePlayerPreserveUnitsBJ 的 defeat / neutral 分支优先调用 A 组的 MeleeDefeatDialogBJ /
--     GameOverDialogBJ，缺失时用简化文字消息代替。
--   * 电影：SetCinematicSceneBJ 记录 ctx.game.cinematic_scene（common.SetCinematicScene 无状态）；
--     TryInitCinematicBehaviorBJ / TryInitRescuableTriggersBJ 创建常驻触发器并登记动作。
--   * 地形：TerrainDeformation* 转发 common_world_ext 的 TerrainDeform*，句柄生命周期由 common
--     管理；TerrainDeformRipple/Wave 的参数合法性检查与 Blizzard.j 一致。
--   * Stock：common 的 CreateItem 不读物品对象数据（GetItemType 恒 UNKNOWN、GetItemLevel 恒 0、
--     IsItemIdSellable 恒 false）。UpdateStockAvailability / UpdateEachStockBuildingEnum 额外用
--     ctx.slk.item 的 class / Level / sellable 字段兜底，并把推导结果写回 item state，
--     使 GetItemType / GetItemLevel 之后也能读到一致的值；不修改共享文件。
--   * 存档 / 哈希表：Save*HandleBJ 转发 common 的 Save*Handle；若转发失败（旧版 common_data.lua
--     对 TextTag / TimerDialog / MultiboardItem / DefeatCondition / FogModifier / QuestItem 等
--     复合句柄生成的 kind 是 camelCase，与句柄类型名不一致），则按 common_data 相同结构直接写入
--     hashtable state 兜底并仍返回 true。共享层已修正 kind 大小写后，正常走转发分支，兜底保留。
--   * 金矿：ReplaceUnitBJ(..,'ugol',..) 与 MeleeStartingUnitsUndead 的腐化金矿通过本地适配函数
--     create_blighted_goldmine 调用 common.CreateBlightedGoldmine（同时兼容标准 4 参签名与旧版
--     多带 unitId 的 5 参实现），保证得到 'ugol'（Haunted Gold Mine）。
--   * 队列：bj_queuedExecTriggers / bj_queuedExecUseConds 是 0..total-1 的 Lua 表；
--     QueuedTrigger* 与 TriggerExecuteBJ / PostTriggerExecuteBJ 完全按 Blizzard.j 流程。
--   * TriggerRegister*：转发 common_event / common_event_ext；common 返回的不是 event 句柄，
--     与 Blizzard.j 声明有差异（共享层现状，这里原样透传）。
--   * SetUnitRally* 用 IssuePointOrderLoc / IssueTargetOrder 记录 'setrally' 指令。
--   * PauseAllUnitsBJ 会枚举所有玩家单位并 PauseUnit，同时对电脑玩家调用 PauseCompAI。
--   * 不实现 UI 渲染 / 真实音频 / 真实存档目录操作（RemoveSaveDirectoryBJ 等转发 common
--     的元数据记录；SaveAndChangeLevelBJ / SaveAndLoadGameBJ 只记录请求）。
local H = require 'sim.check'

local R = {}

local function fourcc(text)
    text = tostring(text or '')
    if #text ~= 4 then return 0 end
    local a, b, c, d = text:byte(1, 4)
    return ((a * 256 + b) * 256 + c) * 256 + d
end

local function clamp(value, lo, hi)
    if value < lo then return lo end
    if value > hi then return hi end
    return value
end

function R.install(ctx, api)
    local code = {}
    local C = api.modules['jass.common'] or {}
    local B = api.modules['jass.code'] or {}

    -----------------------------------------------------------------------
    -- 通用 helper
    -----------------------------------------------------------------------
    local function common(name)
        return api:impl_of('jass.common', name)
    end
    local function code_impl(name)
        return api:impl_of('jass.code', name)
    end
    local function forward(name, ...)
        local fn = api:impl_of('jass.common', name)
        if not fn then return nil end
        return fn(ctx, ...)
    end
    local function bjget(name)
        return rawget(_G, name)
    end
    local function bjset(name, value)
        rawset(_G, name, value)
        return value
    end
    --- 取 Blizzard.j 常量：优先 api_db 的 jass.code 常量表，再退回全局
    local function bjconst(name, default)
        local v = B[name]
        if v == nil then v = rawget(_G, name) end
        if v == nil then v = default end
        return v
    end
    --- 调用 A 组 helper：存在则返回 true, 返回值...；不存在返回 false
    local function call_a(name, ...)
        local fn = api:impl_of('jass.code', name)
        if not fn then return false end
        return true, fn(ctx, ...)
    end

    -- 常用 Blizzard.j / common.j 常量（api_db 缺失时给标准值兜底）
    local MAX_PLAYER_SLOTS = bjconst('bj_MAX_PLAYER_SLOTS', 16)
    local MAX_PLAYERS = bjconst('bj_MAX_PLAYERS', 12)
    local MAX_ITEM_LEVEL = bjconst('bj_MAX_ITEM_LEVEL', 10)
    local UNIT_FACING = bjconst('bj_UNIT_FACING', 270.0)
    local CELL_WIDTH = bjconst('bj_CELLWIDTH', 128.0)
    local MELEE_MINE_RADIUS = bjconst('bj_MELEE_MINE_SEARCH_RADIUS', 2000.0)
    local MELEE_HERO_TOKENS = bjconst('bj_MELEE_STARTING_HERO_TOKENS', 1)
    local MELEE_STARTING_TOD = bjconst('bj_MELEE_STARTING_TOD', 8.0)
    local MODIFYMETHOD_ADD = bjconst('bj_MODIFYMETHOD_ADD', 0)
    local MODIFYMETHOD_SUB = bjconst('bj_MODIFYMETHOD_SUB', 1)
    local MODIFYMETHOD_SET = bjconst('bj_MODIFYMETHOD_SET', 2)
    local HEROSTAT_STR = bjconst('bj_HEROSTAT_STR', 0)
    local HEROSTAT_AGI = bjconst('bj_HEROSTAT_AGI', 1)
    local HEROSTAT_INT = bjconst('bj_HEROSTAT_INT', 2)
    local GATE_CLOSE = bjconst('bj_GATEOPERATION_CLOSE', 0)
    local GATE_OPEN = bjconst('bj_GATEOPERATION_OPEN', 1)
    local GATE_DESTROY = bjconst('bj_GATEOPERATION_DESTROY', 2)
    local MAX_QUEUED_TRIGGERS = bjconst('bj_MAX_QUEUED_TRIGGERS', 100)
    local QUEUED_TRIGGER_TIMEOUT = bjconst('bj_QUEUED_TRIGGER_TIMEOUT', 180.0)
    local MAX_DEST_IN_REGION_EVENTS = bjconst('bj_MAX_DEST_IN_REGION_EVENTS', 64)
    local TOD_DAWN = bjconst('bj_TOD_DAWN', 6.0)
    local TOD_DUSK = bjconst('bj_TOD_DUSK', 18.0)
    local STOCK_MAX_ITERATIONS = bjconst('bj_STOCK_MAX_ITERATIONS', 20)
    local STOCK_RESTOCK_INTERVAL = bjconst('bj_STOCK_RESTOCK_INTERVAL', 30.0)
    local GAME_STARTED_THRESHOLD = bjconst('bj_GAME_STARTED_THRESHOLD', 0.01)
    local NOTHING_SOUND_DURATION = bjconst('bj_NOTHING_SOUND_DURATION', 5.0)
    local RESCUE_PING_TIME = bjconst('bj_RESCUE_PING_TIME', 2.0)
    local SMARTPAN_SNAP = bjconst('bj_SMARTPAN_TRESHOLD_SNAP', 3500.0)
    local SMARTPAN_PAN = bjconst('bj_SMARTPAN_TRESHOLD_PAN', 500.0)

    local UNIT_STATE_LIFE = C.UNIT_STATE_LIFE or 0
    local UNIT_STATE_MAX_LIFE = C.UNIT_STATE_MAX_LIFE or 1
    local UNIT_STATE_MANA = C.UNIT_STATE_MANA or 2
    local UNIT_STATE_MAX_MANA = C.UNIT_STATE_MAX_MANA or 3
    local PS_HERO_TOKENS = C.PLAYER_STATE_RESOURCE_HERO_TOKENS or 3
    local MAP_CONTROL_USER = C.MAP_CONTROL_USER or 0
    local MAP_CONTROL_COMPUTER = C.MAP_CONTROL_COMPUTER or 1
    local MAP_RANDOM_HERO = C.MAP_RANDOM_HERO or 131072
    local MAP_OBSERVERS_ON_DEATH = C.MAP_OBSERVERS_ON_DEATH or 32
    local MAP_LOCK_SPEED = C.MAP_LOCK_SPEED or 16384
    local RESULT_VICTORY = C.PLAYER_GAME_RESULT_VICTORY or 0
    local RESULT_DEFEAT = C.PLAYER_GAME_RESULT_DEFEAT or 1
    local RESULT_TIE = C.PLAYER_GAME_RESULT_TIE or 2
    local RESULT_NEUTRAL = C.PLAYER_GAME_RESULT_NEUTRAL or 3
    local SLOT_PLAYING = C.PLAYER_SLOT_STATE_PLAYING or 1
    local SLOT_LEFT = C.PLAYER_SLOT_STATE_LEFT or 2
    local RACE_HUMAN = C.RACE_HUMAN or 1
    local RACE_ORC = C.RACE_ORC or 2
    local RACE_UNDEAD = C.RACE_UNDEAD or 3
    local RACE_NIGHTELF = C.RACE_NIGHTELF or 4
    local UNIT_TYPE_HERO = C.UNIT_TYPE_HERO or 0
    local UNIT_TYPE_STRUCTURE = C.UNIT_TYPE_STRUCTURE or 2
    local GAME_STATE_TOD = C.GAME_STATE_TIME_OF_DAY or 2
    local GAME_STATE_DISCONNECTED = C.GAME_STATE_DISCONNECTED or 1
    local AI_DIFFICULTY_NEWBIE = C.AI_DIFFICULTY_NEWBIE or 0
    local ALLIANCE_PASSIVE = C.ALLIANCE_PASSIVE or 0
    local ALLIANCE_SHARED_VISION = C.ALLIANCE_SHARED_VISION or 5
    local ALLIANCE_SHARED_CONTROL = C.ALLIANCE_SHARED_CONTROL or 6
    local ALLIANCE_SHARED_ADVANCED_CONTROL = C.ALLIANCE_SHARED_ADVANCED_CONTROL or 7
    local ITEM_PERMANENT = C.ITEM_TYPE_PERMANENT or 0
    local ITEM_CHARGED = C.ITEM_TYPE_CHARGED or 1
    local ITEM_ARTIFACT = C.ITEM_TYPE_ARTIFACT or 3
    local ITEM_PURCHASABLE = C.ITEM_TYPE_PURCHASABLE or 4
    local ITEM_CAMPAIGN = C.ITEM_TYPE_CAMPAIGN or 5
    local ITEM_MISCELLANEOUS = C.ITEM_TYPE_MISCELLANEOUS or 6
    local ITEM_POWERUP = C.ITEM_TYPE_POWERUP or 2
    local ITEM_TOME = C.ITEM_TYPE_TOME or 2
    local ITEM_UNKNOWN = C.ITEM_TYPE_UNKNOWN or 7
    local TIP_SET = bjconst('bj_TIMETYPE_SET', 1)
    local TIP_SUB = bjconst('bj_TIMETYPE_SUB', 2)
    local TIP_ADD = bjconst('bj_TIMETYPE_ADD', 0)

    -----------------------------------------------------------------------
    -- 数值 / 颜色 / 句柄小工具
    -----------------------------------------------------------------------
    local function pct255(p)
        local fn = code_impl 'PercentTo255'
        if fn then return fn(ctx, p) end
        local v = H.real(p, 'PercentTo255') * 255 * 0.01
        local i = v >= 0 and math.floor(v) or math.ceil(v)
        if i < 0 then i = 0 elseif i > 255 then i = 255 end
        return i
    end
    local function pct127(p)
        local fn = code_impl 'PercentToInt'
        if fn then return fn(ctx, p, 127) end
        local v = H.real(p, 'PercentToInt') * 127 * 0.01
        local i = v >= 0 and math.floor(v) or math.ceil(v)
        if i < 0 then i = 0 elseif i > 127 then i = 127 end
        return i
    end
    local function r2i(value)
        -- JASS R2I：四舍五入到最近整数（0.5 远离 0）
        local x = H.real(value, 'R2I')
        if x >= 0 then return math.floor(x + 0.5) end
        return -math.floor(-x + 0.5)
    end
    local function valid(value)
        return value ~= nil and value ~= 0 and ctx.handle:is_valid(value)
    end
    local function new_loc(x, y)
        local fn = common 'Location'
        if fn then return fn(ctx, x, y) end
        return ctx.handle:create('location', { x = x + 0.0, y = y + 0.0, z = 0.0 })
    end
    local function drop_loc(loc)
        if loc == nil then return end
        local rec = ctx.handle:rec_of(loc)
        if rec and not rec.destroyed and rec.type == 'location' then
            local fn = common 'RemoveLocation'
            if fn then fn(ctx, loc) else ctx.handle:destroy(loc, 'RemoveLocation') end
        end
    end
    local function loc_xy(loc, where)
        local st = H.state(ctx, loc, 'location', where)
        return st.x, st.y
    end
    local function rect_bounds(rect, where)
        local st = H.state(ctx, rect, 'rect', where)
        return st.minx, st.miny, st.maxx, st.maxy
    end
    local function unit_xy(unit, where)
        local st = H.state(ctx, unit, 'unit', where)
        return st.x, st.y
    end
    local function player_id(player, where)
        local fn = common 'GetPlayerId'
        if fn then return fn(ctx, player) end
        return ctx:player_state(H.handle(ctx, player, 'player', where)).index
    end
    local function local_player()
        local fn = common 'GetLocalPlayer'
        if fn then return fn(ctx) end
        return ctx:player(0)
    end
    local function same_player(a, b)
        if a == nil or b == nil then return false end
        if a == b then return true end
        local ra, rb = ctx.handle:rec_of(a), ctx.handle:rec_of(b)
        return ra ~= nil and rb ~= nil and ra.id == rb.id
    end
    local function is_local_player(player)
        return same_player(player, local_player())
    end
    local function index_table(name)
        local t = bjget(name)
        if type(t) ~= 'table' then t = {}; bjset(name, t) end
        return t
    end
    local function get_or_create_timer(name)
        local timer = bjget(name)
        if timer ~= nil and ctx.handle:is_valid(timer) then return timer end
        local create = common 'CreateTimer'
        if create then timer = create(ctx)
        else timer = ctx.handle:create('timer', { timeout = 0.0, periodic = false, running = false, paused = false }) end
        bjset(name, timer)
        return timer
    end
    local function rand_int(lo, hi)
        local fn = common 'GetRandomInt'
        if fn then return H.integer(fn(ctx, lo, hi), 'GetRandomInt') end
        return ctx.rng:next_int(lo, hi)
    end
    local function rand_real(lo, hi)
        local fn = common 'GetRandomReal'
        if fn then return H.real(fn(ctx, lo, hi), 'GetRandomReal') end
        return ctx.rng:next_real_range(lo, hi)
    end
    local function create_unit_at(player, unit_id, loc, facing, where)
        local fn = common 'CreateUnitAtLoc'
        if fn then return fn(ctx, player, unit_id, loc, facing or UNIT_FACING) end
        local x, y = loc_xy(loc, where)
        local create = common 'CreateUnit'
        if create then return create(ctx, player, unit_id, x, y, facing or UNIT_FACING) end
        return ctx:create_unit(player, unit_id, x, y, facing or UNIT_FACING)
    end
    local function create_unit_xy(player, unit_id, x, y, facing, where)
        local fn = common 'CreateUnit'
        if fn then return fn(ctx, player, unit_id, x, y, facing or UNIT_FACING) end
        return ctx:create_unit(player, unit_id, x, y, facing or UNIT_FACING)
    end
    local function new_group()
        local fn = common 'CreateGroup'
        if fn then return fn(ctx) end
        return ctx.handle:create('group', { list = {}, set = {} })
    end
    local function destroy_group(group)
        if group == nil then return end
        local fn = common 'DestroyGroup'
        if fn then fn(ctx, group)
        elseif ctx.handle:is_valid(group) then ctx.handle:destroy(group, 'DestroyGroup') end
    end
    local function group_add(group, unit, where)
        local fn = common 'GroupAddUnit'
        if fn then return fn(ctx, group, unit) end
        local st = H.state(ctx, group, 'group', where or 'GroupAddUnit')
        local id = ctx.handle:id_of(unit)
        if not st.set[id] then st.set[id] = true; st.list[#st.list + 1] = unit end
    end
    local function enum_unit(where)
        local fn = common 'GetEnumUnit'
        if fn then return fn(ctx) end
        return ctx.enum_unit
    end
    local function enum_player(where)
        local fn = common 'GetEnumPlayer'
        if fn then return fn(ctx) end
        return ctx.enum_player
    end
    local function enum_item()
        local fn = common 'GetEnumItem'
        if fn then return fn(ctx) end
        return ctx.enum_item
    end
    local function enum_destructable()
        local fn = common 'GetEnumDestructable'
        if fn then return fn(ctx) end
        return ctx.enum_destructable
    end
    local function get_time_of_day()
        local fn = code_impl 'GetTimeOfDay'
        if fn then return fn(ctx) end
        return forward('GetFloatGameState', GAME_STATE_TOD) or 0.0
    end

    -----------------------------------------------------------------------
    -- stock 相关 helper（SLK 物品数据兜底）
    -----------------------------------------------------------------------
    local ITEM_CLASS_TYPE = {
        permanent = ITEM_PERMANENT, charged = ITEM_CHARGED, artifact = ITEM_ARTIFACT,
        purchasable = ITEM_PURCHASABLE, campaign = ITEM_CAMPAIGN,
        miscellaneous = ITEM_MISCELLANEOUS, powerup = ITEM_POWERUP, tome = ITEM_TOME,
    }
    local function slk_item_record(item_id)
        local slk = ctx.slk
        if slk and type(slk.item) == 'table' then
            local rec = slk.item[item_id]
            if type(rec) == 'table' and not rec.__auto then return rec end
        end
        return nil
    end
    local function slk_item_class_type(rec)
        if not rec then return nil end
        return ITEM_CLASS_TYPE[tostring(rec.class or ''):lower()]
    end
    --- 返回 item 的 (itemtype, level)；common 的 GetItemType/GetItemLevel 对 CreateItem
    --- 恒返回 UNKNOWN/0，这里用 SLK 的 class/Level 兜底并写回 item state。
    local function item_type_and_level(item, where)
        local ist = H.state(ctx, item, 'item', where)
        local itype = forward('GetItemType', item) or ITEM_UNKNOWN
        local ilevel = forward('GetItemLevel', item) or 0
        local rec = slk_item_record(forward('GetItemTypeId', item) or ist.type_id or 0)
        if rec then
            local mapped = slk_item_class_type(rec)
            local lvl = tonumber(rec.Level or rec.oldLevel or 0) or 0
            lvl = math.tointeger(lvl) or math.floor(lvl)
            if itype == ITEM_UNKNOWN and mapped ~= nil then
                itype = mapped
                ist.item_type = mapped
            end
            if ilevel == 0 and lvl > 0 then
                ilevel = lvl
                ist.level = lvl
            end
        end
        return itype, ilevel
    end
    local function item_id_is_sellable(item_id)
        local fn = common 'IsItemIdSellable'
        if fn then
            local ok, res = pcall(fn, ctx, item_id)
            if ok and res then return true end
        end
        local rec = slk_item_record(item_id)
        if rec then
            return rec.sellable == true or rec.sellable == 1 or rec.sellable == '1'
        end
        return false
    end
    local function marketplace_type_id()
        local slk = ctx.slk
        if slk and type(slk.unit) == 'table' then
            for id, rec in pairs(slk.unit) do
                if type(rec) == 'table' and not rec.__auto then
                    local internal_name = tostring(rec._name or ''):lower()
                    local display_name = tostring(rec.name or ''):lower()
                    if internal_name == 'marketplace' or display_name == 'marketplace' then
                        return math.tointeger(id) or id
                    end
                end
            end
        end
        return nil
    end

    -----------------------------------------------------------------------
    -- Melee helper
    -----------------------------------------------------------------------
    local function melee_get_ally_count(player)
        local defeated = index_table('bj_meleeDefeated')
        local pid = player_id(player, 'MeleeGetAllyCount')
        local count = 0
        for index = 0, MAX_PLAYERS - 1 do
            if index ~= pid and not defeated[index] then
                local other = ctx:player(index)
                local allied = code_impl 'PlayersAreCoAllied'
                local is_ally
                if allied then
                    is_ally = allied(ctx, player, other)
                else
                    local get = common 'GetPlayerAlliance'
                    is_ally = get ~= nil and get(ctx, player, other, ALLIANCE_PASSIVE)
                        and get(ctx, other, player, ALLIANCE_PASSIVE)
                end
                if is_ally then count = count + 1 end
            end
        end
        return count
    end

    local function melee_do_defeat(player)
        local impl = code_impl 'MeleeDoDefeat'
        if impl then return impl(ctx, player) end
        index_table('bj_meleeDefeated')[player_id(player, 'MeleeDoDefeat')] = true
        return code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_DEFEAT, false)
    end

    local function melee_do_leave(player)
        local impl = code_impl 'MeleeDoLeave'
        if impl then return impl(ctx, player) end
        if (forward('GetIntegerGameState', GAME_STATE_DISCONNECTED) or 0) ~= 0 then
            local dialog = code_impl 'GameOverDialogBJ'
            if dialog then return dialog(ctx, player, true) end
            forward('DisplayTimedTextFromPlayer', player, 0, 0, 60,
                forward('GetLocalizedString', 'PLAYER_LEFT_GAME') or 'PLAYER_LEFT_GAME')
            return
        end
        index_table('bj_meleeDefeated')[player_id(player, 'MeleeDoLeave')] = true
        return code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_DEFEAT, true)
    end

    --- RuleA 的三种结局处理（等价于 A 组的 MeleeDoDrawEnum / MeleeDoDefeatEnum / MeleeDoVictoryEnum）
    local function melee_apply_draw(player)
        forward('CachePlayerHeroData', player)
        code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_TIE, false)
    end
    local function melee_apply_defeat(player)
        forward('CachePlayerHeroData', player)
        local passive = code_impl 'MakeUnitsPassiveForTeam'
        if passive then passive(ctx, player) end
        local d = code_impl 'MeleeDoDefeat'
        if d then
            d(ctx, player)
        else
            index_table('bj_meleeDefeated')[player_id(player, 'MeleeDoDefeat')] = true
            code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_DEFEAT, false)
        end
    end
    local function melee_apply_victory(player)
        local pid = player_id(player, 'MeleeDoVictory')
        local victoried = index_table('bj_meleeVictoried')
        if victoried[pid] then return end
        victoried[pid] = true
        forward('CachePlayerHeroData', player)
        code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_VICTORY, false)
    end

    local function melee_remove_observers()
        local impl = code_impl 'MeleeRemoveObservers'
        if impl then return impl(ctx) end
        for index = 0, MAX_PLAYERS - 1 do
            local player = ctx:player(index)
            if forward('IsPlayerObserver', player) then
                code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_NEUTRAL, false)
            end
        end
    end

    local function melee_find_nearest_mine(start_loc, where)
        local impl = code_impl 'MeleeFindNearestMine'
        if impl then
            local mine = impl(ctx, start_loc, MELEE_MINE_RADIUS)
            if mine ~= nil then return mine end
        end
        local sx, sy = loc_xy(start_loc, where)
        local best, best_d2
        local gold_mine = fourcc('ngol')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if st and st.alive ~= false and st.type_id == gold_mine then
                local dx, dy = st.x - sx, st.y - sy
                local d2 = dx * dx + dy * dy
                if d2 <= MELEE_MINE_RADIUS * MELEE_MINE_RADIUS
                    and (best_d2 == nil or d2 < best_d2) then
                    best, best_d2 = unit, d2
                end
            end
        end
        return best
    end

    local function melee_projected_loc(source, target, distance, delta_angle)
        local impl = code_impl 'MeleeGetProjectedLoc'
        if impl then return impl(ctx, source, target, distance, delta_angle) end
        local sx, sy = loc_xy(source, 'MeleeGetProjectedLoc')
        local tx, ty = loc_xy(target, 'MeleeGetProjectedLoc')
        local direction = math.atan(ty - sy, tx - sx) + H.real(delta_angle, 'MeleeGetProjectedLoc')
        local dist = H.real(distance, 'MeleeGetProjectedLoc')
        return new_loc(sx + dist * math.cos(direction), sy + dist * math.sin(direction))
    end

    local function melee_loc_within_rect(source, rect)
        local impl = code_impl 'MeleeGetLocWithinRect'
        if impl then return impl(ctx, source, rect) end
        local x, y = loc_xy(source, 'MeleeGetLocWithinRect')
        local minx, miny, maxx, maxy = rect_bounds(rect, 'MeleeGetLocWithinRect')
        return new_loc(clamp(x, minx, maxx), clamp(y, miny, maxy))
    end

    local function melee_random_hero(player, ids, loc)
        local impl = code_impl 'MeleeRandomHeroLoc'
        if impl then
            return impl(ctx, player, ids[1], ids[2], ids[3], ids[4], loc)
        end
        local version = forward('VersionGet')
        local roll = rand_int(1, version == (C.VERSION_REIGN_OF_CHAOS or 0) and 3 or 4)
        local pick = ids[roll] or ids[1]
        return create_unit_at(player, pick, loc, UNIT_FACING, 'MeleeRandomHeroLoc')
    end

    local function melee_spawn_peasants(player, unit_id, cx, cy, offsets, spacing)
        for _, off in ipairs(offsets) do
            create_unit_xy(player, unit_id, cx + off[1] * spacing, cy + off[2] * spacing,
                UNIT_FACING, 'MeleeStartingUnits')
        end
    end

    --- 创建被腐化的金矿（'ugol'）。common.j 的标准签名是 (player, x, y, facing)；共享层旧版
    --- 曾多带一个 unitId 参数。这里按被调函数实际声明的固定参数个数适配两种签名，
    --- 固定得到被腐化金矿 'ugol'（Haunted Gold Mine）。
    local function create_blighted_goldmine(player, x, y, facing)
        local fn = common 'CreateBlightedGoldmine'
        if not fn then
            return ctx:create_unit(player, fourcc('ugol'), x, y, facing)
        end
        local info = debug.getinfo(fn, 'u')
        if info and info.nparams and info.nparams >= 6 then
            return fn(ctx, player, fourcc('ugol'), x, y, facing)
        end
        return fn(ctx, player, x, y, facing)
    end

    local function blight_gold_mine(mine, player, where)
        -- 本地实现（与 Blizzard.j 的 BlightGoldMineForPlayerBJ 相同流程），不依赖 A 组实现。
        if forward('GetUnitTypeId', mine) ~= fourcc('ngol') then return nil end
        local x, y = unit_xy(mine, where)
        local gold = forward('GetResourceAmount', mine) or 0
        forward('RemoveUnit', mine)
        local new_mine = create_blighted_goldmine(player, x, y, UNIT_FACING)
        if new_mine ~= nil then forward('SetResourceAmount', new_mine, gold) end
        return new_mine
    end

    -----------------------------------------------------------------------
    -- 一、Melee 初始化（1-19）
    -----------------------------------------------------------------------
    code.MeleeStartingVisibility = function()
        forward('SetFloatGameState', GAME_STATE_TOD, MELEE_STARTING_TOD)
    end

    code.MeleeTrainedUnitIsHeroBJFilter = function()
        local unit = forward('GetFilterUnit')
        if unit == nil then unit = ctx.filter_unit end
        if unit == nil then return false end
        return forward('IsUnitType', unit, UNIT_TYPE_HERO) == true
    end

    code.MeleeWasUserPlayer = function(_, whichPlayer)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeWasUserPlayer')
        if forward('GetPlayerController', player) ~= MAP_CONTROL_USER then return false end
        local slot = forward('GetPlayerSlotState', player)
        return slot == SLOT_PLAYING or slot == SLOT_LEFT
    end

    --- 通用起手：城镇大厅 + 5 农民（近矿 / 无矿两套 Blizzard 坐标）
    local function melee_start_town(player, start_loc, hall_id, worker_id, hero_ids,
                                    doHeroes, doCamera, where, near_mine_extra)
        local sx, sy = loc_xy(start_loc, where)
        local use_random_hero = forward('IsMapFlagSet', MAP_RANDOM_HERO) == true
        local spacing = 64.0
        local mine = melee_find_nearest_mine(start_loc, where)
        local peonX, peonY, hero_loc, town_hall
        if mine ~= nil then
            town_hall = create_unit_at(player, hall_id, start_loc, UNIT_FACING, where)
            local mine_loc = forward('GetUnitLoc', mine)
            local near_loc = melee_projected_loc(mine_loc, start_loc, 320.0, 0.0)
            peonX, peonY = loc_xy(near_loc, where)
            drop_loc(near_loc)
            melee_spawn_peasants(player, worker_id, peonX, peonY, {
                { 0.00, 1.00 }, { 1.00, 0.15 }, { -1.00, 0.15 },
                { 0.60, -1.00 }, { -0.60, -1.00 },
            }, spacing)
            -- 注意：Blizzard.j 的 MeleeGetProjectedLoc 直接把 deltaAngle 当弧度相加，
            -- 调用处传的是字面量 45（即 45 弧度），这里保持同样的数值行为。
            hero_loc = melee_projected_loc(mine_loc, start_loc, 384.0, 45.0)
            drop_loc(mine_loc)
        else
            town_hall = create_unit_at(player, hall_id, start_loc, UNIT_FACING, where)
            peonX, peonY = sx, sy - 224.0
            melee_spawn_peasants(player, worker_id, peonX, peonY, {
                { 2.00, 0.00 }, { 1.00, 0.00 }, { 0.00, 0.00 },
                { -1.00, 0.00 }, { -2.00, 0.00 },
            }, spacing)
            hero_loc = new_loc(peonX, peonY - 2.0 * spacing)
        end
        if near_mine_extra then near_mine_extra(player, mine, start_loc, peonX, peonY, hero_loc) end
        if doHeroes then
            if use_random_hero then
                local hero = melee_random_hero(player, hero_ids, hero_loc)
                if near_mine_extra and near_mine_extra.after_hero then
                    near_mine_extra.after_hero(player, hero)
                end
            else
                forward('SetPlayerState', player, PS_HERO_TOKENS, MELEE_HERO_TOKENS)
            end
        end
        if doCamera then
            code.SetCameraPositionForPlayer(nil, player, peonX, peonY)
            code.SetCameraQuickPositionForPlayer(nil, player, peonX, peonY)
        end
        drop_loc(hero_loc)
        return town_hall
    end

    code.MeleeStartingUnitsHuman = function(_, whichPlayer, startLoc, doHeroes, doCamera, doPreload)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeStartingUnitsHuman')
        H.handle(ctx, startLoc, 'location', 'MeleeStartingUnitsHuman')
        if H.boolean(doPreload, 'MeleeStartingUnitsHuman') then
            forward('Preloader', 'scripts\\HumanMelee.pld')
        end
        local town_hall = melee_start_town(player, startLoc, fourcc('htow'), fourcc('hpea'),
            { fourcc('Hamg'), fourcc('Hmkg'), fourcc('Hpal'), fourcc('Hblm') },
            H.boolean(doHeroes, 'MeleeStartingUnitsHuman'),
            H.boolean(doCamera, 'MeleeStartingUnitsHuman'), 'MeleeStartingUnitsHuman')
        if town_hall ~= nil then
            local add = code_impl 'UnitAddAbilityBJ'
            if add then add(ctx, fourcc('Amic'), town_hall) end
            local perm = code_impl 'UnitMakeAbilityPermanentBJ'
            if perm then perm(ctx, true, fourcc('Amic'), town_hall) end
        end
    end

    code.MeleeStartingUnitsOrc = function(_, whichPlayer, startLoc, doHeroes, doCamera, doPreload)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeStartingUnitsOrc')
        H.handle(ctx, startLoc, 'location', 'MeleeStartingUnitsOrc')
        if H.boolean(doPreload, 'MeleeStartingUnitsOrc') then
            forward('Preloader', 'scripts\\OrcMelee.pld')
        end
        melee_start_town(player, startLoc, fourcc('ogre'), fourcc('opeo'),
            { fourcc('Obla'), fourcc('Ofar'), fourcc('Otch'), fourcc('Oshd') },
            H.boolean(doHeroes, 'MeleeStartingUnitsOrc'),
            H.boolean(doCamera, 'MeleeStartingUnitsOrc'), 'MeleeStartingUnitsOrc')
    end

    code.MeleeStartingUnitsNightElf = function(_, whichPlayer, startLoc, doHeroes, doCamera, doPreload)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeStartingUnitsNightElf')
        H.handle(ctx, startLoc, 'location', 'MeleeStartingUnitsNightElf')
        if H.boolean(doPreload, 'MeleeStartingUnitsNightElf') then
            forward('Preloader', 'scripts\\NightElfMelee.pld')
        end
        local sx, sy = loc_xy(startLoc, 'MeleeStartingUnitsNightElf')
        local use_random_hero = forward('IsMapFlagSet', MAP_RANDOM_HERO) == true
        local spacing = 64.0
        local min_tree_dist = 3.50 * CELL_WIDTH
        local min_wisp_dist = 1.75 * CELL_WIDTH
        local mine = melee_find_nearest_mine(startLoc, 'MeleeStartingUnitsNightElf')
        local peonX, peonY, hero_loc
        if mine ~= nil then
            local mine_loc = forward('GetUnitLoc', mine)
            local mine_x, mine_y = loc_xy(mine_loc, 'MeleeStartingUnitsNightElf')
            local near_mine = melee_projected_loc(mine_loc, startLoc, 650.0, 0.0)
            local circle = forward('Rect', mine_x - min_tree_dist, mine_y - min_tree_dist,
                mine_x + min_tree_dist, mine_y + min_tree_dist)
            local clipped = melee_loc_within_rect(near_mine, circle)
            drop_loc(near_mine); drop_loc(circle)
            local tree = create_unit_at(player, fourcc('etol'), clipped, UNIT_FACING,
                'MeleeStartingUnitsNightElf')
            forward('IssueTargetOrder', tree, 'entangleinstant', mine)
            drop_loc(clipped)
            local wisp_loc = melee_projected_loc(mine_loc, startLoc, 320.0, 0.0)
            local wisp_circle = forward('Rect', mine_x - min_wisp_dist, mine_y - min_wisp_dist,
                mine_x + min_wisp_dist, mine_y + min_wisp_dist)
            local wisp_clipped = melee_loc_within_rect(wisp_loc, wisp_circle)
            drop_loc(wisp_loc); drop_loc(wisp_circle)
            peonX, peonY = loc_xy(wisp_clipped, 'MeleeStartingUnitsNightElf')
            melee_spawn_peasants(player, fourcc('ewsp'), peonX, peonY, {
                { 0.00, 1.00 }, { 1.00, 0.15 }, { -1.00, 0.15 },
                { 0.58, -1.00 }, { -0.58, -1.00 },
            }, spacing)
            drop_loc(wisp_clipped)
            hero_loc = melee_projected_loc(mine_loc, startLoc, 384.0, 45.0)
            drop_loc(mine_loc)
        else
            create_unit_at(player, fourcc('etol'), startLoc, UNIT_FACING, 'MeleeStartingUnitsNightElf')
            peonX, peonY = sx, sy - 224.0
            melee_spawn_peasants(player, fourcc('ewsp'), peonX, peonY, {
                { -2.00, 0.00 }, { -1.00, 0.00 }, { 0.00, 0.00 },
                { 1.00, 0.00 }, { 2.00, 0.00 },
            }, spacing)
            hero_loc = new_loc(peonX, peonY - 2.0 * spacing)
        end
        if H.boolean(doHeroes, 'MeleeStartingUnitsNightElf') then
            if use_random_hero then
                melee_random_hero(player, { fourcc('Edem'), fourcc('Ekee'), fourcc('Emoo'), fourcc('Ewar') }, hero_loc)
            else
                forward('SetPlayerState', player, PS_HERO_TOKENS, MELEE_HERO_TOKENS)
            end
        end
        if H.boolean(doCamera, 'MeleeStartingUnitsNightElf') then
            code.SetCameraPositionForPlayer(nil, player, peonX, peonY)
            code.SetCameraQuickPositionForPlayer(nil, player, peonX, peonY)
        end
        drop_loc(hero_loc)
    end

    code.MeleeStartingUnitsUndead = function(_, whichPlayer, startLoc, doHeroes, doCamera, doPreload)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeStartingUnitsUndead')
        H.handle(ctx, startLoc, 'location', 'MeleeStartingUnitsUndead')
        if H.boolean(doPreload, 'MeleeStartingUnitsUndead') then
            forward('Preloader', 'scripts\\UndeadMelee.pld')
        end
        local sx, sy = loc_xy(startLoc, 'MeleeStartingUnitsUndead')
        local use_random_hero = forward('IsMapFlagSet', MAP_RANDOM_HERO) == true
        local spacing = 64.0
        local mine = melee_find_nearest_mine(startLoc, 'MeleeStartingUnitsUndead')
        local peonX, peonY, hero_loc
        if mine ~= nil then
            create_unit_at(player, fourcc('unpl'), startLoc, UNIT_FACING, 'MeleeStartingUnitsUndead')
            local new_mine = blight_gold_mine(mine, player, 'MeleeStartingUnitsUndead')
            if new_mine ~= nil then mine = new_mine end
            local mine_loc = forward('GetUnitLoc', mine)
            local near_town = melee_projected_loc(startLoc, mine_loc, 288.0, 0.0)
            local ghoulX, ghoulY = loc_xy(near_town, 'MeleeStartingUnitsUndead')
            local ghoul = create_unit_xy(player, fourcc('ugho'), ghoulX, ghoulY, UNIT_FACING,
                'MeleeStartingUnitsUndead')
            index_table('bj_ghoul')[player_id(player, 'MeleeStartingUnitsUndead')] = ghoul
            drop_loc(near_town)
            local near_mine = melee_projected_loc(mine_loc, startLoc, 320.0, 0.0)
            peonX, peonY = loc_xy(near_mine, 'MeleeStartingUnitsUndead')
            melee_spawn_peasants(player, fourcc('uaco'), peonX, peonY, {
                { 0.00, 0.50 }, { 0.65, -0.50 }, { -0.65, -0.50 },
            }, spacing)
            forward('SetBlightLoc', player, near_mine, 768.0, true)
            drop_loc(near_mine)
            hero_loc = melee_projected_loc(mine_loc, startLoc, 384.0, 45.0)
            drop_loc(mine_loc)
        else
            create_unit_at(player, fourcc('unpl'), startLoc, UNIT_FACING, 'MeleeStartingUnitsUndead')
            peonX, peonY = sx, sy - 224.0
            for i, off in ipairs({ { -1.50, 0.00 }, { -0.50, 0.00 }, { 0.50, 0.00 } }) do
                create_unit_xy(player, fourcc('uaco'), peonX + off[1] * spacing,
                    peonY + off[2] * spacing, UNIT_FACING, 'MeleeStartingUnitsUndead')
            end
            create_unit_xy(player, fourcc('ugho'), peonX + 1.50 * spacing, peonY, UNIT_FACING,
                'MeleeStartingUnitsUndead')
            forward('SetBlightLoc', player, startLoc, 768.0, true)
            hero_loc = new_loc(peonX, peonY - 2.0 * spacing)
        end
        if H.boolean(doHeroes, 'MeleeStartingUnitsUndead') then
            if use_random_hero then
                melee_random_hero(player, { fourcc('Udea'), fourcc('Udre'), fourcc('Ulic'), fourcc('Ucrl') }, hero_loc)
            else
                forward('SetPlayerState', player, PS_HERO_TOKENS, MELEE_HERO_TOKENS)
            end
        end
        if H.boolean(doCamera, 'MeleeStartingUnitsUndead') then
            code.SetCameraPositionForPlayer(nil, player, peonX, peonY)
            code.SetCameraQuickPositionForPlayer(nil, player, peonX, peonY)
        end
        drop_loc(hero_loc)
    end

    code.MeleeStartingUnitsUnknownRace = function(_, whichPlayer, startLoc, doHeroes, doCamera, doPreload)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeStartingUnitsUnknownRace')
        local sx, sy = loc_xy(startLoc, 'MeleeStartingUnitsUnknownRace')
        if H.boolean(doPreload, 'MeleeStartingUnitsUnknownRace') then
            -- Blizzard.j 此处分支为空；保留 doPreload 参数校验语义
        end
        for _ = 1, 12 do
            create_unit_xy(player, fourcc('nshe'),
                sx + rand_real(-256.0, 256.0), sy + rand_real(-256.0, 256.0),
                rand_real(0.0, 360.0), 'MeleeStartingUnitsUnknownRace')
        end
        if H.boolean(doHeroes, 'MeleeStartingUnitsUnknownRace') then
            forward('SetPlayerState', player, PS_HERO_TOKENS, MELEE_HERO_TOKENS)
        end
        if H.boolean(doCamera, 'MeleeStartingUnitsUnknownRace') then
            code.SetCameraPositionLocForPlayer(nil, player, startLoc)
            code.SetCameraQuickPositionLocForPlayer(nil, player, startLoc)
        end
    end

    code.MeleeStartingUnitsForPlayer = function(_, whichRace, whichPlayer, loc, doHeroes)
        local race = H.integer(whichRace, 'MeleeStartingUnitsForPlayer')
        if race == RACE_HUMAN then
            code.MeleeStartingUnitsHuman(nil, whichPlayer, loc, doHeroes, false, false)
        elseif race == RACE_ORC then
            code.MeleeStartingUnitsOrc(nil, whichPlayer, loc, doHeroes, false, false)
        elseif race == RACE_UNDEAD then
            code.MeleeStartingUnitsUndead(nil, whichPlayer, loc, doHeroes, false, false)
        elseif race == RACE_NIGHTELF then
            code.MeleeStartingUnitsNightElf(nil, whichPlayer, loc, doHeroes, false, false)
        end
    end

    code.MeleeVictoryDialogBJ = function(_, whichPlayer, leftGame)
        local player = H.handle(ctx, whichPlayer, 'player', 'MeleeVictoryDialogBJ')
        local left = H.boolean(leftGame, 'MeleeVictoryDialogBJ')
        local key = left and 'PLAYER_LEFT_GAME' or 'PLAYER_VICTORIOUS'
        local format_string = forward('GetLocalizedString', key) or key
        forward('DisplayTimedTextFromPlayer', player, 0.0, 0.0, 60.0, format_string)
        local dialog_create = common 'DialogCreate'
        local trigger_create = common 'CreateTrigger'
        if dialog_create and trigger_create then
            local dialog = dialog_create(ctx)
            local msg_key = 'GAMEOVER_VICTORY_MSG'
            forward('DialogSetMessage', dialog, forward('GetLocalizedString', msg_key) or msg_key)
            local continue_key = 'GAMEOVER_CONTINUE_GAME'
            local hotkey = forward('GetLocalizedString', continue_key) or continue_key
            local btn_key = 'GAMEOVER_CONTINUE_GAME'
            local hk = tostring(forward('GetLocalizedHotkey', btn_key) or '')
            local hk_num = tonumber(hk) or (hk ~= '' and hk:byte(1) or 0)
            forward('DialogAddButton', dialog, hotkey, hk_num)
            local trig = trigger_create(ctx)
            local quit_key = 'GAMEOVER_QUIT_GAME'
            local quit_hk = tostring(forward('GetLocalizedHotkey', quit_key) or '')
            local quit_hk_num = tonumber(quit_hk) or (quit_hk ~= '' and quit_hk:byte(1) or 0)
            local quit_btn = forward('DialogAddQuitButton', dialog, true,
                forward('GetLocalizedString', quit_key) or quit_key, quit_hk_num)
            if quit_btn ~= nil then
                forward('TriggerRegisterDialogButtonEvent', trig, quit_btn)
            end
            forward('DialogDisplay', player, dialog, true)
        else
            -- common 缺少对话框实现时的安全退化：至少留下可观察消息
            ctx:message('dialog', player, format_string, { kind = 'victory', left_game = left })
        end
        code.StartSoundForPlayerBJ(nil, player, bjget('bj_victoryDialogSound'))
    end

    --- RuleA：锦标赛按分数/同盟判定胜负（Blizzard.j 的 5 步流程）
    code.MeleeTournamentFinishNowRuleA = function(_, multiplier)
        local mult = H.integer(multiplier, 'MeleeTournamentFinishNowRuleA')
        local player_score = {}
        for index = 0, MAX_PLAYERS - 1 do
            local p = ctx:player(index)
            if code.MeleeWasUserPlayer(nil, p) then
                local score = forward('GetTournamentScore', p) or 0
                if score <= 0 then score = 1 end
                player_score[index] = score
            else
                player_score[index] = 0
            end
        end
        local teams = {}
        for index = 0, MAX_PLAYERS - 1 do
            if player_score[index] ~= 0 then
                local first = ctx:player(index)
                local team = { score = 0, players = {} }
                local allied_fn = code_impl 'PlayersAreCoAllied'
                for index2 = index, MAX_PLAYERS - 1 do
                    if player_score[index2] ~= 0 then
                        local second = ctx:player(index2)
                        local allied
                        if allied_fn then
                            allied = allied_fn(ctx, first, second)
                        else
                            allied = index2 == index
                        end
                        if allied then
                            team.score = team.score + player_score[index2]
                            team.players[#team.players + 1] = second
                            player_score[index2] = 0
                        end
                    end
                end
                teams[#teams + 1] = team
            end
        end
        bjset('bj_meleeGameOver', true)
        if #teams == 0 then return end
        local best_index, best_score = 1, -1
        for i, team in ipairs(teams) do
            if team.score > best_score then
                best_index, best_score = i, team.score
            end
        end
        local draw = false
        for i, team in ipairs(teams) do
            if i ~= best_index and best_score < mult * team.score then
                draw = true
            end
        end
        if draw then
            for _, team in ipairs(teams) do
                for _, p in ipairs(team.players) do melee_apply_draw(p) end
            end
        else
            for i, team in ipairs(teams) do
                if i == best_index then
                    for _, p in ipairs(team.players) do melee_apply_victory(p) end
                else
                    for _, p in ipairs(team.players) do melee_apply_defeat(p) end
                end
            end
        end
    end

    code.MeleeTriggerTournamentFinishNow = function()
        local rule = forward('GetTournamentFinishNowRule') or 0
        if bjget('bj_meleeGameOver') == true then return end
        if rule == 1 then
            code.MeleeTournamentFinishNowRuleA(nil, 1)
        else
            code.MeleeTournamentFinishNowRuleA(nil, 3)
        end
        melee_remove_observers()
    end

    code.MeleeTriggerTournamentFinishSoon = function()
        local remaining = forward('GetTournamentFinishSoonTimeRemaining') or 0.0
        if not bjget('bj_finishSoonAllExposed') then
            bjset('bj_finishSoonAllExposed', true)
            local crippled = index_table('bj_playerIsCrippled')
            local timers = index_table('bj_crippledTimer')
            local windows = index_table('bj_crippledTimerWindows')
            for index = 0, MAX_PLAYERS - 1 do
                if crippled[index] then
                    crippled[index] = false
                    if timers[index] ~= nil and ctx.handle:is_valid(timers[index]) then
                        forward('PauseTimer', timers[index])
                    end
                    if is_local_player(ctx:player(index)) and windows[index] ~= nil
                        and ctx.handle:is_valid(windows[index]) then
                        forward('TimerDialogDisplay', windows[index], false)
                    end
                end
            end
            local expose = code_impl 'MeleeExposeAllPlayers'
            if expose then expose(ctx) end
        end
        local dialog = bjget('bj_finishSoonTimerDialog')
        if dialog ~= nil and ctx.handle:is_valid(dialog) then
            forward('TimerDialogDisplay', dialog, true)
            forward('TimerDialogSetRealTimeRemaining', dialog, remaining)
        end
    end

    code.MeleeTriggerActionConstructCancel = function()
        local unit = forward('GetCancelledStructure')
        if unit ~= nil then call_a('MeleeCheckLostUnit', unit) end
    end

    code.MeleeTriggerActionUnitDeath = function()
        local unit = forward('GetDyingUnit')
        if unit ~= nil and forward('IsUnitType', unit, UNIT_TYPE_STRUCTURE) then
            call_a('MeleeCheckLostUnit', unit)
        end
    end

    code.MeleeTriggerActionUnitConstructionStart = function()
        local unit = forward('GetConstructingStructure')
        if unit ~= nil then call_a('MeleeCheckAddedUnit', unit) end
    end

    code.MeleeTriggerActionPlayerDefeated = function()
        local player = forward('GetTriggerPlayer')
        if player == nil then return end
        forward('CachePlayerHeroData', player)
        if melee_get_ally_count(player) > 0 then
            local share = code_impl 'ShareEverythingWithTeam'
            if share then share(ctx, player) end
            if not index_table('bj_meleeDefeated')[player_id(player, 'MeleeTriggerActionPlayerDefeated')] then
                melee_do_defeat(player)
            end
        else
            call_a('MakeUnitsPassiveForTeam', player)
            if not index_table('bj_meleeDefeated')[player_id(player, 'MeleeTriggerActionPlayerDefeated')] then
                melee_do_defeat(player)
            end
        end
        call_a('MeleeCheckForLosersAndVictors')
    end

    code.MeleeTriggerActionPlayerLeft = function()
        local player = forward('GetTriggerPlayer')
        if player == nil then return end
        if forward('IsPlayerObserver', player) then
            code.RemovePlayerPreserveUnitsBJ(nil, player, RESULT_NEUTRAL, false)
            return
        end
        forward('CachePlayerHeroData', player)
        if melee_get_ally_count(player) > 0 then
            local share = code_impl 'ShareEverythingWithTeam'
            if share then share(ctx, player) end
            melee_do_leave(player)
        else
            call_a('MakeUnitsPassiveForTeam', player)
            melee_do_leave(player)
        end
        call_a('MeleeCheckForLosersAndVictors')
    end

    code.MeleeTriggerActionAllianceChange = function()
        call_a('MeleeCheckForLosersAndVictors')
        call_a('MeleeCheckForCrippledPlayers')
    end

    -----------------------------------------------------------------------
    -- 二、英雄属性 / 技能点 / 门 / 闪电（20-23, 184-185, 238）
    -----------------------------------------------------------------------
    local function get_hero_stat(which_stat, hero, where)
        local stat = H.integer(which_stat, where)
        if stat == HEROSTAT_STR then return forward('GetHeroStr', hero, false) or 0 end
        if stat == HEROSTAT_AGI then return forward('GetHeroAgi', hero, false) or 0 end
        if stat == HEROSTAT_INT then return forward('GetHeroInt', hero, false) or 0 end
        return 0
    end

    code.ModifyHeroStat = function(_, whichStat, whichHero, modifyMethod, value)
        local hero = H.handle(ctx, whichHero, 'unit', 'ModifyHeroStat')
        local method = H.integer(modifyMethod, 'ModifyHeroStat')
        local delta = H.integer(value, 'ModifyHeroStat')
        if method == MODIFYMETHOD_ADD then
            code.SetHeroStat(nil, hero, H.integer(whichStat, 'ModifyHeroStat'),
                get_hero_stat(whichStat, hero, 'ModifyHeroStat') + delta)
        elseif method == MODIFYMETHOD_SUB then
            code.SetHeroStat(nil, hero, H.integer(whichStat, 'ModifyHeroStat'),
                get_hero_stat(whichStat, hero, 'ModifyHeroStat') - delta)
        elseif method == MODIFYMETHOD_SET then
            code.SetHeroStat(nil, hero, H.integer(whichStat, 'ModifyHeroStat'), delta)
        end
    end

    code.SetHeroStat = function(_, whichHero, whichStat, value)
        local hero = H.handle(ctx, whichHero, 'unit', 'SetHeroStat')
        local v = H.integer(value, 'SetHeroStat')
        if v <= 0 then return end
        local stat = H.integer(whichStat, 'SetHeroStat')
        if stat == HEROSTAT_STR then
            forward('SetHeroStr', hero, v, true)
        elseif stat == HEROSTAT_AGI then
            forward('SetHeroAgi', hero, v, true)
        elseif stat == HEROSTAT_INT then
            forward('SetHeroInt', hero, v, true)
        end
    end

    code.ModifyHeroSkillPoints = function(_, whichHero, modifyMethod, value)
        local hero = H.handle(ctx, whichHero, 'unit', 'ModifyHeroSkillPoints')
        local method = H.integer(modifyMethod, 'ModifyHeroSkillPoints')
        local v = H.integer(value, 'ModifyHeroSkillPoints')
        if method == MODIFYMETHOD_ADD then
            return forward('UnitModifySkillPoints', hero, v) == true
        elseif method == MODIFYMETHOD_SUB then
            return forward('UnitModifySkillPoints', hero, -v) == true
        elseif method == MODIFYMETHOD_SET then
            local current = forward('GetHeroSkillPoints', hero) or 0
            return forward('UnitModifySkillPoints', hero, v - current) == true
        end
        return false
    end

    code.SetHeroLevelBJ = function(_, whichHero, newLevel, showEyeCandy)
        local hero = H.handle(ctx, whichHero, 'unit', 'SetHeroLevelBJ')
        local level = H.integer(newLevel, 'SetHeroLevelBJ')
        local old = forward('GetHeroLevel', hero) or 0
        if level > old then
            forward('SetHeroLevel', hero, level, H.boolean(showEyeCandy, 'SetHeroLevelBJ'))
        elseif level < old then
            forward('UnitStripHeroLevel', hero, old - level)
        end
    end

    code.SuspendHeroXPBJ = function(_, flag, whichHero)
        local hero = H.handle(ctx, whichHero, 'unit', 'SuspendHeroXPBJ')
        forward('SuspendHeroXP', hero, not H.boolean(flag, 'SuspendHeroXPBJ'))
    end

    code.ModifyGateBJ = function(_, gateOperation, d)
        local dest = H.handle(ctx, d, 'destructable', 'ModifyGateBJ')
        local op = H.integer(gateOperation, 'ModifyGateBJ')
        local life = forward('GetDestructableLife', dest) or 0.0
        if op == GATE_CLOSE then
            if life <= 0.0 then
                forward('DestructableRestoreLife', dest, forward('GetDestructableMaxLife', dest) or 0.0, true)
            end
            forward('SetDestructableAnimation', dest, 'stand')
        elseif op == GATE_OPEN then
            if life > 0.0 then forward('KillDestructable', dest) end
            forward('SetDestructableAnimation', dest, 'death alternate')
        elseif op == GATE_DESTROY then
            if life > 0.0 then forward('KillDestructable', dest) end
            forward('SetDestructableAnimation', dest, 'death')
        end
    end

    code.MoveLightningLoc = function(_, whichBolt, where1, where2)
        local bolt = H.handle(ctx, whichBolt, 'lightning', 'MoveLightningLoc')
        local x1, y1 = loc_xy(where1, 'MoveLightningLoc')
        local x2, y2 = loc_xy(where2, 'MoveLightningLoc')
        local z1 = forward('GetLocationZ', where1) or 0.0
        local z2 = forward('GetLocationZ', where2) or 0.0
        return forward('MoveLightningEx', bolt, true, x1, y1, z1, x2, y2, z2) == true
    end

    -----------------------------------------------------------------------
    -- 三、Multiboard 批量包装（24-32）
    -----------------------------------------------------------------------
    local function for_each_multiboard_cell(mb, col, row, where, fn)
        local get_rows = common 'MultiboardGetRowCount'
        local get_cols = common 'MultiboardGetColumnCount'
        local get_item = common 'MultiboardGetItem'
        local release = common 'MultiboardReleaseItem'
        if not (get_rows and get_cols and get_item) then return end
        local num_rows = get_rows(ctx, mb)
        local num_cols = get_cols(ctx, mb)
        local target_col = H.integer(col, where)
        local target_row = H.integer(row, where)
        for cur_row = 1, num_rows do
            if target_row == 0 or target_row == cur_row then
                for cur_col = 1, num_cols do
                    if target_col == 0 or target_col == cur_col then
                        local item = get_item(ctx, mb, cur_row - 1, cur_col - 1)
                        if item ~= nil then
                            fn(item, cur_row, cur_col)
                            if release then release(ctx, item) end
                        end
                    end
                end
            end
        end
    end

    code.MultiboardAllowDisplayBJ = function(_, flag)
        forward('MultiboardSuppressDisplay', not H.boolean(flag, 'MultiboardAllowDisplayBJ'))
    end

    code.MultiboardDisplayBJ = function(_, show, mb)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardDisplayBJ')
        forward('MultiboardDisplay', board, H.boolean(show, 'MultiboardDisplayBJ'))
    end

    code.MultiboardMinimizeBJ = function(_, minimize, mb)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardMinimizeBJ')
        forward('MultiboardMinimize', board, H.boolean(minimize, 'MultiboardMinimizeBJ'))
    end

    code.MultiboardSetTitleTextColorBJ = function(_, mb, red, green, blue, transparency)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetTitleTextColorBJ')
        forward('MultiboardSetTitleTextColor', board, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'MultiboardSetTitleTextColorBJ')))
    end

    code.MultiboardSetItemStyleBJ = function(_, mb, col, row, showValue, showIcon)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetItemStyleBJ')
        local sv = H.boolean(showValue, 'MultiboardSetItemStyleBJ')
        local si = H.boolean(showIcon, 'MultiboardSetItemStyleBJ')
        for_each_multiboard_cell(board, col, row, 'MultiboardSetItemStyleBJ', function(item)
            forward('MultiboardSetItemStyle', item, sv, si)
        end)
    end

    code.MultiboardSetItemValueBJ = function(_, mb, col, row, val)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetItemValueBJ')
        local text = H.string(val, 'MultiboardSetItemValueBJ')
        for_each_multiboard_cell(board, col, row, 'MultiboardSetItemValueBJ', function(item)
            forward('MultiboardSetItemValue', item, text)
        end)
    end

    code.MultiboardSetItemColorBJ = function(_, mb, col, row, red, green, blue, transparency)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetItemColorBJ')
        local r, g, b = pct255(red), pct255(green), pct255(blue)
        local a = pct255(100.0 - H.real(transparency, 'MultiboardSetItemColorBJ'))
        for_each_multiboard_cell(board, col, row, 'MultiboardSetItemColorBJ', function(item)
            forward('MultiboardSetItemValueColor', item, r, g, b, a)
        end)
    end

    code.MultiboardSetItemWidthBJ = function(_, mb, col, row, width)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetItemWidthBJ')
        local w = H.real(width, 'MultiboardSetItemWidthBJ') / 100.0
        for_each_multiboard_cell(board, col, row, 'MultiboardSetItemWidthBJ', function(item)
            forward('MultiboardSetItemWidth', item, w)
        end)
    end

    code.MultiboardSetItemIconBJ = function(_, mb, col, row, iconFileName)
        local board = H.handle(ctx, mb, 'multiboard', 'MultiboardSetItemIconBJ')
        local icon = H.string(iconFileName, 'MultiboardSetItemIconBJ')
        for_each_multiboard_cell(board, col, row, 'MultiboardSetItemIconBJ', function(item)
            forward('MultiboardSetItemIcon', item, icon)
        end)
    end

    -----------------------------------------------------------------------
    -- 四、电梯 / Nudge（33-37）
    -----------------------------------------------------------------------
    code.NearbyElevatorExistsEnum = function()
        local d = enum_destructable()
        if d == nil then return end
        local d_type = forward('GetDestructableTypeId', d)
        if d_type == bjconst('bj_ELEVATOR_CODE01', 1146384998)
            or d_type == bjconst('bj_ELEVATOR_CODE02', 1146385016) then
            bjset('bj_elevatorNeighbor', d)
        end
    end

    code.NearbyElevatorExists = function(_, x, y)
        local px, py = H.real(x, 'NearbyElevatorExists'), H.real(y, 'NearbyElevatorExists')
        local threshold = 32.0
        local rect = forward('Rect', px - threshold, py - threshold, px + threshold, py + threshold)
        bjset('bj_elevatorNeighbor', nil)
        if rect ~= nil then
            forward('EnumDestructablesInRect', rect, nil, code.NearbyElevatorExistsEnum)
            forward('RemoveRect', rect)
        end
        return bjget('bj_elevatorNeighbor') ~= nil
    end

    code.NudgeUnitsInRectEnum = function()
        local unit = enum_unit()
        if unit == nil then return end
        local x, y = unit_xy(unit, 'NudgeUnitsInRectEnum')
        forward('SetUnitPosition', unit, x, y)
    end

    code.NudgeItemsInRectEnum = function()
        local item = enum_item()
        if item == nil then return end
        local x = forward('GetItemX', item) or 0.0
        local y = forward('GetItemY', item) or 0.0
        forward('SetItemPosition', item, x, y)
    end

    code.NudgeObjectsInRect = function(_, nudgeArea)
        local rect = H.handle(ctx, nudgeArea, 'rect', 'NudgeObjectsInRect')
        local group = new_group()
        forward('GroupEnumUnitsInRect', group, rect, nil)
        forward('ForGroup', group, code.NudgeUnitsInRectEnum)
        destroy_group(group)
        forward('EnumItemsInRect', rect, nil, code.NudgeItemsInRectEnum)
    end

    -----------------------------------------------------------------------
    -- 五、镜头 / 玩家槽位 / 暂停 / 补货 / 近战 AI（38-49）
    -----------------------------------------------------------------------
    local function camera_state()
        local cam = ctx.game.camera
        if not cam then
            cam = {
                x = 0.0, y = 0.0, z = 0.0, distance = 1650.0, far_z = 5000.0,
                aoa = 304.0, fov = 70.0, roll = 0.0, rotation = 90.0,
                fields = {}, bounds = { -16384.0, -16384.0, 16384.0, 16384.0 },
            }
            ctx.game.camera = cam
        end
        cam.fields = cam.fields or {}
        cam.bounds = cam.bounds or { -16384.0, -16384.0, 16384.0, 16384.0 }
        return cam
    end

    code.OneOnOneInitPlayerSlots = function()
        forward('SetTeams', 2)
        forward('SetPlayers', 2)
        code.TeamInitPlayerSlots(nil, 2)
    end

    code.PanCameraToForPlayer = function(_, whichPlayer, x, y)
        local player = H.handle(ctx, whichPlayer, 'player', 'PanCameraToForPlayer')
        if is_local_player(player) then
            forward('PanCameraTo', H.real(x, 'PanCameraToForPlayer'), H.real(y, 'PanCameraToForPlayer'))
        end
    end

    code.PanCameraToLocForPlayer = function(_, whichPlayer, loc)
        local player = H.handle(ctx, whichPlayer, 'player', 'PanCameraToLocForPlayer')
        if is_local_player(player) then
            local x, y = loc_xy(loc, 'PanCameraToLocForPlayer')
            forward('PanCameraTo', x, y)
        end
    end

    code.PanCameraToTimedForPlayer = function(_, whichPlayer, x, y, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'PanCameraToTimedForPlayer')
        if is_local_player(player) then
            forward('PanCameraToTimed', H.real(x, 'PanCameraToTimedForPlayer'),
                H.real(y, 'PanCameraToTimedForPlayer'), H.real(duration, 'PanCameraToTimedForPlayer'))
        end
    end

    code.PanCameraToTimedLocForPlayer = function(_, whichPlayer, loc, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'PanCameraToTimedLocForPlayer')
        if is_local_player(player) then
            local x, y = loc_xy(loc, 'PanCameraToTimedLocForPlayer')
            forward('PanCameraToTimed', x, y, H.real(duration, 'PanCameraToTimedLocForPlayer'))
        end
    end

    code.PanCameraToTimedLocWithZForPlayer = function(_, whichPlayer, loc, zOffset, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'PanCameraToTimedLocWithZForPlayer')
        if is_local_player(player) then
            local x, y = loc_xy(loc, 'PanCameraToTimedLocWithZForPlayer')
            forward('PanCameraToTimedWithZ', x, y, H.real(zOffset, 'PanCameraToTimedLocWithZForPlayer'),
                H.real(duration, 'PanCameraToTimedLocWithZForPlayer'))
        end
    end

    code.PauseAllUnitsBJEnum = function()
        local unit = enum_unit()
        if unit == nil then return end
        forward('PauseUnit', unit, bjget('bj_pauseAllUnitsFlag') == true)
    end

    code.PauseAllUnitsBJ = function(_, pause)
        local flag = H.boolean(pause, 'PauseAllUnitsBJ')
        bjset('bj_pauseAllUnitsFlag', flag)
        local group = new_group()
        for index = 0, MAX_PLAYER_SLOTS - 1 do
            local player = ctx:player(index)
            if forward('GetPlayerController', player) == MAP_CONTROL_COMPUTER then
                forward('PauseCompAI', player, flag)
            end
            forward('GroupEnumUnitsOfPlayer', group, player, nil)
            forward('ForGroup', group, code.PauseAllUnitsBJEnum)
            forward('GroupClear', group)
        end
        destroy_group(group)
    end

    code.PauseGameOff = function()
        forward('PauseGame', false)
    end

    code.PauseGameOn = function()
        forward('PauseGame', true)
    end

    code.PerformStockUpdates = function()
        local allowed_permanent = index_table('bj_stockAllowedPermanent')
        local allowed_charged = index_table('bj_stockAllowedCharged')
        local allowed_artifact = index_table('bj_stockAllowedArtifact')
        local picked_type, picked_level
        local combinations = 0
        for level = 1, MAX_ITEM_LEVEL do
            if allowed_permanent[level] then
                combinations = combinations + 1
                if rand_int(1, combinations) == 1 then
                    picked_type, picked_level = ITEM_PERMANENT, level
                end
            end
            if allowed_charged[level] then
                combinations = combinations + 1
                if rand_int(1, combinations) == 1 then
                    picked_type, picked_level = ITEM_CHARGED, level
                end
            end
            if allowed_artifact[level] then
                combinations = combinations + 1
                if rand_int(1, combinations) == 1 then
                    picked_type, picked_level = ITEM_ARTIFACT, level
                end
            end
        end
        if combinations == 0 then return end
        code.UpdateEachStockBuilding(nil, picked_type, picked_level)
    end

    code.PickMeleeAI = function(_, num, s1, s2, s3)
        local player = H.handle(ctx, num, 'player', 'PickMeleeAI')
        local script1 = H.string(s1, 'PickMeleeAI')
        if forward('GetAIDifficulty', player) == AI_DIFFICULTY_NEWBIE then
            forward('StartMeleeAI', player, script1)
            return
        end
        local pick
        if s2 == nil then
            pick = 1
        elseif s3 == nil then
            pick = rand_int(1, 2)
        else
            pick = rand_int(1, 3)
        end
        local chosen
        if pick == 1 then chosen = s1
        elseif pick == 2 then chosen = s2
        else chosen = s3 end
        forward('StartMeleeAI', player, H.string(chosen, 'PickMeleeAI'))
    end

    -----------------------------------------------------------------------
    -- 六、小地图 Ping（50-55）
    -----------------------------------------------------------------------
    code.PingMinimapForForce = function(_, whichForce, x, y, duration)
        local force = H.handle(ctx, whichForce, 'force', 'PingMinimapForForce')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('PingMinimap', H.real(x, 'PingMinimapForForce'), H.real(y, 'PingMinimapForForce'),
                H.real(duration, 'PingMinimapForForce'))
        end
    end

    code.PingMinimapForForceEx = function(_, whichForce, x, y, duration, style, red, green, blue)
        local force = H.handle(ctx, whichForce, 'force', 'PingMinimapForForceEx')
        local px, py = H.real(x, 'PingMinimapForForceEx'), H.real(y, 'PingMinimapForForceEx')
        local dur = H.real(duration, 'PingMinimapForForceEx')
        local st = H.integer(style, 'PingMinimapForForceEx')
        local r, g, b = pct255(red), pct255(green), pct255(blue)
        if forward('IsPlayerInForce', local_player(), force) then
            if r == 255 and g == 0 and b == 0 then r = 254 end
            local simple = bjconst('bj_MINIMAPPINGSTYLE_SIMPLE', 0)
            local flashy = bjconst('bj_MINIMAPPINGSTYLE_FLASHY', 1)
            local attack = bjconst('bj_MINIMAPPINGSTYLE_ATTACK', 2)
            if st == simple then
                forward('PingMinimapEx', px, py, dur, r, g, b, false)
            elseif st == flashy then
                forward('PingMinimapEx', px, py, dur, r, g, b, true)
            elseif st == attack then
                forward('PingMinimapEx', px, py, dur, 255, 0, 0, false)
            end
        end
    end

    code.PingMinimapForPlayer = function(_, whichPlayer, x, y, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'PingMinimapForPlayer')
        if is_local_player(player) then
            forward('PingMinimap', H.real(x, 'PingMinimapForPlayer'), H.real(y, 'PingMinimapForPlayer'),
                H.real(duration, 'PingMinimapForPlayer'))
        end
    end

    code.PingMinimapLocForForce = function(_, whichForce, loc, duration)
        local x, y = loc_xy(loc, 'PingMinimapLocForForce')
        code.PingMinimapForForce(nil, whichForce, x, y, duration)
    end

    code.PingMinimapLocForForceEx = function(_, whichForce, loc, duration, style, red, green, blue)
        local x, y = loc_xy(loc, 'PingMinimapLocForForceEx')
        code.PingMinimapForForceEx(nil, whichForce, x, y, duration, style, red, green, blue)
    end

    code.PingMinimapLocForPlayer = function(_, whichPlayer, loc, duration)
        local x, y = loc_xy(loc, 'PingMinimapLocForPlayer')
        code.PingMinimapForPlayer(nil, whichPlayer, x, y, duration)
    end

    -----------------------------------------------------------------------
    -- 七、声音 / 音乐（56-64, 94, 98, 102, 153-154, 169-177, 189-190, 192-193,
    --               201-209, 214, 232, 235-236, 285-287）
    -----------------------------------------------------------------------
    code.PlaySound = function(_, soundName)
        local name = H.string(soundName, 'PlaySound')
        local sound = forward('CreateSound', name, false, false, true, 12700, 12700, '')
        if sound ~= nil then
            forward('StartSound', sound)
            forward('KillSoundWhenDone', sound)
        end
    end

    code.PlaySoundBJ = function(_, soundHandle)
        bjset('bj_lastPlayedSound', soundHandle)
        if soundHandle ~= nil and ctx.handle:is_valid(soundHandle) then
            forward('StartSound', soundHandle)
        end
    end

    code.SetSoundPositionLocBJ = function(_, soundHandle, loc, z)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundPositionLocBJ')
        local x, y = loc_xy(loc, 'SetSoundPositionLocBJ')
        forward('SetSoundPosition', sound, x, y, H.real(z, 'SetSoundPositionLocBJ'))
    end

    code.SetSoundVolumeBJ = function(_, soundHandle, volumePercent)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundVolumeBJ')
        forward('SetSoundVolume', sound, pct127(volumePercent))
    end

    code.PlaySoundAtPointBJ = function(_, soundHandle, volumePercent, loc, z)
        local sound = H.handle(ctx, soundHandle, 'sound', 'PlaySoundAtPointBJ')
        code.SetSoundPositionLocBJ(nil, sound, loc, z)
        code.SetSoundVolumeBJ(nil, sound, volumePercent)
        code.PlaySoundBJ(nil, sound)
    end

    code.PlaySoundOnUnitBJ = function(_, soundHandle, volumePercent, whichUnit)
        local sound = H.handle(ctx, soundHandle, 'sound', 'PlaySoundOnUnitBJ')
        local unit = H.handle(ctx, whichUnit, 'unit', 'PlaySoundOnUnitBJ')
        local used
        if code_impl 'AttachSoundToUnitBJ' then
            used = call_a('AttachSoundToUnitBJ', sound, unit)
        end
        if not used then forward('AttachSoundToUnit', sound, unit) end
        code.SetSoundVolumeBJ(nil, sound, volumePercent)
        code.PlaySoundBJ(nil, sound)
    end

    code.PlaySoundFromOffsetBJ = function(_, soundHandle, volumePercent, startingOffset)
        local sound = H.handle(ctx, soundHandle, 'sound', 'PlaySoundFromOffsetBJ')
        code.SetSoundVolumeBJ(nil, sound, volumePercent)
        code.PlaySoundBJ(nil, sound)
        code.SetSoundOffsetBJ(nil, startingOffset, sound)
    end

    code.PlayMusicBJ = function(_, musicFileName)
        local name = H.string(musicFileName, 'PlayMusicBJ')
        bjset('bj_lastPlayedMusic', name)
        forward('PlayMusic', name)
    end

    code.PlayMusicExBJ = function(_, musicFileName, startingOffset, fadeInTime)
        local name = H.string(musicFileName, 'PlayMusicExBJ')
        bjset('bj_lastPlayedMusic', name)
        forward('PlayMusicEx', name, r2i(H.real(startingOffset, 'PlayMusicExBJ') * 1000.0),
            r2i(H.real(fadeInTime, 'PlayMusicExBJ') * 1000.0))
    end

    code.PlayThematicMusicBJ = function(_, musicName)
        forward('PlayThematicMusic', H.string(musicName, 'PlayThematicMusicBJ'))
    end

    code.PlayThematicMusicExBJ = function(_, musicName, startingOffset)
        forward('PlayThematicMusicEx', H.string(musicName, 'PlayThematicMusicExBJ'),
            r2i(H.real(startingOffset, 'PlayThematicMusicExBJ') * 1000.0))
    end

    code.ResumeMusicBJ = function()
        forward('ResumeMusic')
    end

    code.StopMusicBJ = function(_, fadeOut)
        forward('StopMusic', H.boolean(fadeOut, 'StopMusicBJ'))
    end

    code.SetMusicOffsetBJ = function(_, newOffset)
        forward('SetMusicPlayPosition', r2i(H.real(newOffset, 'SetMusicOffsetBJ') * 1000.0))
    end

    code.SetThematicMusicOffsetBJ = function(_, newOffset)
        forward('SetThematicMusicPlayPosition', r2i(H.real(newOffset, 'SetThematicMusicOffsetBJ') * 1000.0))
    end

    code.SetMusicVolumeBJ = function(_, volumePercent)
        forward('SetMusicVolume', pct127(volumePercent))
    end

    code.SetMapMusicIndexedBJ = function(_, musicName, index)
        forward('SetMapMusic', H.string(musicName, 'SetMapMusicIndexedBJ'), false,
            H.integer(index, 'SetMapMusicIndexedBJ'))
    end

    code.SetMapMusicRandomBJ = function(_, musicName)
        forward('SetMapMusic', H.string(musicName, 'SetMapMusicRandomBJ'), true, 0)
    end

    code.StopSoundBJ = function(_, soundHandle, fadeOut)
        local sound = H.handle(ctx, soundHandle, 'sound', 'StopSoundBJ')
        forward('StopSound', sound, false, H.boolean(fadeOut, 'StopSoundBJ'))
    end

    code.SetSoundOffsetBJ = function(_, newOffset, soundHandle)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundOffsetBJ')
        forward('SetSoundPlayPosition', sound, r2i(H.real(newOffset, 'SetSoundOffsetBJ') * 1000.0))
    end

    code.SetSoundDistanceCutoffBJ = function(_, soundHandle, cutoff)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundDistanceCutoffBJ')
        forward('SetSoundDistanceCutoff', sound, H.real(cutoff, 'SetSoundDistanceCutoffBJ'))
    end

    code.SetSoundPitchBJ = function(_, soundHandle, pitch)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundPitchBJ')
        forward('SetSoundPitch', sound, H.real(pitch, 'SetSoundPitchBJ'))
    end

    code.SetSoundConeAnglesBJ = function(_, soundHandle, inside, outside, outsideVolumePercent)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetSoundConeAnglesBJ')
        forward('SetSoundConeAngles', sound, H.real(inside, 'SetSoundConeAnglesBJ'),
            H.real(outside, 'SetSoundConeAnglesBJ'), pct127(outsideVolumePercent))
    end

    code.SetStackedSoundBJ = function(_, add, soundHandle, r)
        local sound = H.handle(ctx, soundHandle, 'sound', 'SetStackedSoundBJ')
        local minx, miny, maxx, maxy = rect_bounds(r, 'SetStackedSoundBJ')
        local width, height = maxx - minx, maxy - miny
        forward('SetSoundPosition', sound, (minx + maxx) * 0.5, (miny + maxy) * 0.5, 0.0)
        if H.boolean(add, 'SetStackedSoundBJ') then
            forward('RegisterStackedSound', sound, true, width, height)
        else
            forward('UnregisterStackedSound', sound, true, width, height)
        end
    end

    code.WaitForSoundBJ = function(_, soundHandle, offset)
        local sound = H.opt_handle(ctx, soundHandle, 'sound', 'WaitForSoundBJ')
        forward('TriggerWaitForSound', sound, H.real(offset, 'WaitForSoundBJ'))
    end

    code.SetAmbientDaySound = function(_, inLabel)
        local label = H.string(inLabel, 'SetAmbientDaySound')
        local old = bjget('bj_dayAmbientSound')
        if old ~= nil and ctx.handle:is_valid(old) then
            forward('StopSound', old, true, true)
        end
        local sound = forward('CreateMIDISound', label, 20, 20)
        bjset('bj_dayAmbientSound', sound)
        local tod = get_time_of_day()
        if sound ~= nil and tod >= TOD_DAWN and tod < TOD_DUSK then
            forward('StartSound', sound)
        end
    end

    code.SetAmbientNightSound = function(_, inLabel)
        local label = H.string(inLabel, 'SetAmbientNightSound')
        local old = bjget('bj_nightAmbientSound')
        if old ~= nil and ctx.handle:is_valid(old) then
            forward('StopSound', old, true, true)
        end
        local sound = forward('CreateMIDISound', label, 20, 20)
        bjset('bj_nightAmbientSound', sound)
        local tod = get_time_of_day()
        if sound ~= nil and (tod < TOD_DAWN or tod >= TOD_DUSK) then
            forward('StartSound', sound)
        end
    end

    code.SetDNCSoundsDawn = function()
        if bjget('bj_useDawnDuskSounds') == true then
            local sound = bjget('bj_dawnSound')
            if sound ~= nil and ctx.handle:is_valid(sound) then forward('StartSound', sound) end
        end
    end

    code.SetDNCSoundsDusk = function()
        if bjget('bj_useDawnDuskSounds') == true then
            local sound = bjget('bj_duskSound')
            if sound ~= nil and ctx.handle:is_valid(sound) then forward('StartSound', sound) end
        end
    end

    code.SetDNCSoundsDay = function()
        local tod = get_time_of_day()
        if tod >= TOD_DAWN and tod < TOD_DUSK and not bjget('bj_dncIsDaytime') then
            bjset('bj_dncIsDaytime', true)
            local night = bjget('bj_nightAmbientSound')
            local day = bjget('bj_dayAmbientSound')
            if night ~= nil and ctx.handle:is_valid(night) then forward('StopSound', night, false, true) end
            if day ~= nil and ctx.handle:is_valid(day) then forward('StartSound', day) end
        end
    end

    code.SetDNCSoundsNight = function()
        local tod = get_time_of_day()
        if (tod < TOD_DAWN or tod >= TOD_DUSK) and bjget('bj_dncIsDaytime') then
            bjset('bj_dncIsDaytime', false)
            local night = bjget('bj_nightAmbientSound')
            local day = bjget('bj_dayAmbientSound')
            if day ~= nil and ctx.handle:is_valid(day) then forward('StopSound', day, false, true) end
            if night ~= nil and ctx.handle:is_valid(night) then forward('StartSound', night) end
        end
    end

    code.StartSoundForPlayerBJ = function(_, whichPlayer, soundHandle)
        local player = H.handle(ctx, whichPlayer, 'player', 'StartSoundForPlayerBJ')
        if is_local_player(player) and soundHandle ~= nil and ctx.handle:is_valid(soundHandle) then
            forward('StartSound', soundHandle)
        end
    end

    code.VolumeGroupSetVolumeBJ = function(_, vgroup, percent)
        forward('VolumeGroupSetVolume', H.integer(vgroup, 'VolumeGroupSetVolumeBJ'),
            H.real(percent, 'VolumeGroupSetVolumeBJ') * 0.01)
    end

    code.VolumeGroupSetVolumeForPlayerBJ = function(_, whichPlayer, vgroup, scale)
        local player = H.handle(ctx, whichPlayer, 'player', 'VolumeGroupSetVolumeForPlayerBJ')
        if is_local_player(player) then
            forward('VolumeGroupSetVolume', H.integer(vgroup, 'VolumeGroupSetVolumeForPlayerBJ'),
                H.real(scale, 'VolumeGroupSetVolumeForPlayerBJ'))
        end
    end

    code.VolumeGroupResetImmediateBJ = function()
        forward('VolumeGroupReset')
    end

    local VOLUME_GROUP_KEYS = {
        'UNITMOVEMENT', 'UNITSOUNDS', 'COMBAT', 'SPELLS', 'UI', 'MUSIC', 'AMBIENTSOUNDS', 'FIRE',
    }
    local function apply_volume_groups(prefix, where)
        for _, key in ipairs(VOLUME_GROUP_KEYS) do
            local vgroup = C['SOUND_VOLUMEGROUP_' .. key]
            if vgroup ~= nil then
                forward('VolumeGroupSetVolume', vgroup, bjconst('bj_' .. prefix .. '_VOLUME_' .. key, 1.0))
            end
        end
    end

    local function delayed_volume_call(timer_name, callback, where)
        if bjget('bj_gameStarted') == true then
            callback()
        else
            local timer = get_or_create_timer(timer_name)
            forward('TimerStart', timer, GAME_STARTED_THRESHOLD, false, callback)
        end
    end

    code.SetCineModeVolumeGroupsImmediateBJ = function()
        apply_volume_groups('CINEMODE', 'SetCineModeVolumeGroupsImmediateBJ')
    end

    code.SetCineModeVolumeGroupsBJ = function()
        delayed_volume_call('bj_volumeGroupsTimer', function()
            code.SetCineModeVolumeGroupsImmediateBJ()
        end, 'SetCineModeVolumeGroupsBJ')
    end

    code.SetSpeechVolumeGroupsImmediateBJ = function()
        apply_volume_groups('SPEECH', 'SetSpeechVolumeGroupsImmediateBJ')
    end

    code.SetSpeechVolumeGroupsBJ = function()
        delayed_volume_call('bj_volumeGroupsTimer', function()
            code.SetSpeechVolumeGroupsImmediateBJ()
        end, 'SetSpeechVolumeGroupsBJ')
    end

    code.VolumeGroupResetBJ = function()
        delayed_volume_call('bj_volumeGroupsTimer', function()
            code.VolumeGroupResetImmediateBJ()
        end, 'VolumeGroupResetBJ')
    end

    code.PlayerGetLeaderboardBJ = function(_, whichPlayer)
        local player = H.handle(ctx, whichPlayer, 'player', 'PlayerGetLeaderboardBJ')
        return forward('PlayerGetLeaderboard', player)
    end

    -----------------------------------------------------------------------
    -- 八、队列触发器（66-77）
    -----------------------------------------------------------------------
    local function queued_total()
        return math.tointeger(bjget('bj_queuedExecTotal')) or 0
    end
    local function set_queued_total(value)
        bjset('bj_queuedExecTotal', value)
    end
    local function queued_triggers()
        return index_table('bj_queuedExecTriggers')
    end
    local function queued_conds()
        return index_table('bj_queuedExecUseConds')
    end
    local function pause_queued_timeout()
        local timer = bjget('bj_queuedExecTimeoutTimer')
        if timer ~= nil and ctx.handle:is_valid(timer) then forward('PauseTimer', timer) end
    end

    code.PostTriggerExecuteBJ = function(_, trig, checkConditions)
        local trigger = H.handle(ctx, trig, 'trigger', 'PostTriggerExecuteBJ')
        if H.boolean(checkConditions, 'PostTriggerExecuteBJ') then
            if not forward('TriggerEvaluate', trigger) then return false end
        end
        forward('TriggerRegisterTimerEvent', trigger, 0.0, false)
        return true
    end

    code.QueuedTriggerCheck = function()
        local s = 'TrigQueue Check '
        local triggers = queued_triggers()
        for i = 0, queued_total() - 1 do
            s = s .. 'q[' .. tostring(i) .. ']='
            if triggers[i] == nil then s = s .. 'null ' else s = s .. 'x ' end
        end
        s = s .. '(' .. tostring(queued_total()) .. ' total)'
        forward('DisplayTimedTextToPlayer', local_player(), 0.0, 0.0, 600.0, s)
    end

    code.QueuedTriggerGetIndex = function(_, trig)
        local triggers = queued_triggers()
        for index = 0, queued_total() - 1 do
            local entry = triggers[index]
            if entry ~= nil and (entry == trig
                or (ctx.handle:rec_of(entry) and ctx.handle:rec_of(trig)
                    and ctx.handle:id_of(entry) == ctx.handle:id_of(trig))) then
                return index
            end
        end
        return -1
    end

    code.QueuedTriggerRemoveByIndex = function(_, trigIndex)
        local index = H.integer(trigIndex, 'QueuedTriggerRemoveByIndex')
        local total = queued_total()
        if index < 0 or index >= total then return false end
        local triggers = queued_triggers()
        local conds = queued_conds()
        total = total - 1
        set_queued_total(total)
        for i = index, total - 1 do
            triggers[i] = triggers[i + 1]
            conds[i] = conds[i + 1]
        end
        triggers[total] = nil
        conds[total] = nil
        return true
    end

    code.QueuedTriggerAttemptExec = function()
        local triggers = queued_triggers()
        local conds = queued_conds()
        while queued_total() > 0 do
            local trig = triggers[0]
            local executed = false
            if trig ~= nil then
                local exec_bj = code_impl 'TriggerExecuteBJ'
                if exec_bj then
                    executed = exec_bj(ctx, trig, conds[0] == true) == true
                else
                    executed = true
                    if conds[0] == true and not forward('TriggerEvaluate', trig) then
                        executed = false
                    end
                    if executed then forward('TriggerExecute', trig) end
                end
            end
            if executed then
                local timer = get_or_create_timer('bj_queuedExecTimeoutTimer')
                forward('TimerStart', timer, QUEUED_TRIGGER_TIMEOUT, false, nil)
                return true
            end
            code.QueuedTriggerRemoveByIndex(nil, 0)
            triggers = queued_triggers()
            conds = queued_conds()
        end
        return false
    end

    code.QueuedTriggerAddBJ = function(_, trig, checkConditions)
        local trigger = H.handle(ctx, trig, 'trigger', 'QueuedTriggerAddBJ')
        local total = queued_total()
        if total >= MAX_QUEUED_TRIGGERS then return false end
        queued_triggers()[total] = trigger
        queued_conds()[total] = H.boolean(checkConditions, 'QueuedTriggerAddBJ')
        set_queued_total(total + 1)
        if total + 1 == 1 then
            code.QueuedTriggerAttemptExec()
        end
        return true
    end

    code.QueuedTriggerRemoveBJ = function(_, trig)
        local index = code.QueuedTriggerGetIndex(nil, trig)
        if index == -1 then return end
        code.QueuedTriggerRemoveByIndex(nil, index)
        if index == 0 then
            pause_queued_timeout()
            code.QueuedTriggerAttemptExec()
        end
    end

    code.QueuedTriggerDoneBJ = function()
        if queued_total() <= 0 then return end
        code.QueuedTriggerRemoveByIndex(nil, 0)
        pause_queued_timeout()
        code.QueuedTriggerAttemptExec()
    end

    code.QueuedTriggerClearBJ = function()
        pause_queued_timeout()
        set_queued_total(0)
    end

    code.QueuedTriggerClearInactiveBJ = function()
        set_queued_total(math.min(queued_total(), 1))
    end

    code.QueuedTriggerCountBJ = function()
        return queued_total()
    end

    -----------------------------------------------------------------------
    -- 九、随机（Destructable / Item / 概率表）与科技上限（78-88）
    -----------------------------------------------------------------------
    code.RandomDestructableInRectBJEnum = function()
        local considered = (bjget('bj_destRandomConsidered') or 0) + 1
        bjset('bj_destRandomConsidered', considered)
        if rand_int(1, considered) == 1 then
            bjset('bj_destRandomCurrentPick', enum_destructable())
        end
    end

    code.RandomDestructableInRectBJ = function(_, r, filter)
        local rect = H.handle(ctx, r, 'rect', 'RandomDestructableInRectBJ')
        bjset('bj_destRandomConsidered', 0)
        bjset('bj_destRandomCurrentPick', nil)
        forward('EnumDestructablesInRect', rect, filter, code.RandomDestructableInRectBJEnum)
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return bjget('bj_destRandomCurrentPick')
    end

    code.RandomDestructableInRectSimpleBJ = function(_, r)
        return code.RandomDestructableInRectBJ(nil, r, nil)
    end

    code.RandomItemInRectBJEnum = function()
        local considered = (bjget('bj_itemRandomConsidered') or 0) + 1
        bjset('bj_itemRandomConsidered', considered)
        if rand_int(1, considered) == 1 then
            bjset('bj_itemRandomCurrentPick', enum_item())
        end
    end

    code.RandomItemInRectBJ = function(_, r, filter)
        local rect = H.handle(ctx, r, 'rect', 'RandomItemInRectBJ')
        bjset('bj_itemRandomConsidered', 0)
        bjset('bj_itemRandomCurrentPick', nil)
        forward('EnumItemsInRect', rect, filter, code.RandomItemInRectBJEnum)
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return bjget('bj_itemRandomCurrentPick')
    end

    code.RandomItemInRectSimpleBJ = function(_, r)
        return code.RandomItemInRectBJ(nil, r, nil)
    end

    code.RandomDistReset = function()
        bjset('bj_randDistCount', 0)
    end

    code.RandomDistAddItem = function(_, inID, inChance)
        local id = H.integer(inID, 'RandomDistAddItem')
        local chance = H.integer(inChance, 'RandomDistAddItem')
        local index = math.tointeger(bjget('bj_randDistCount')) or 0
        index_table('bj_randDistID')[index] = id
        index_table('bj_randDistChance')[index] = chance
        bjset('bj_randDistCount', index + 1)
    end

    code.RandomDistChoose = function()
        local count = math.tointeger(bjget('bj_randDistCount')) or 0
        if count == 0 then return -1 end
        local ids = index_table('bj_randDistID')
        local chances = index_table('bj_randDistChance')
        local sum = 0
        for index = 0, count - 1 do
            sum = sum + (chances[index] or 0)
        end
        if sum <= 0 then return -1 end
        local roll = rand_int(1, sum)
        local acc = 0
        for index = 0, count - 1 do
            acc = acc + (chances[index] or 0)
            if roll <= acc then return ids[index] or -1 end
        end
        return ids[count - 1] or -1
    end

    code.ReducePlayerTechMaxAllowed = function(_, whichPlayer, techId, limit)
        local player = H.handle(ctx, whichPlayer, 'player', 'ReducePlayerTechMaxAllowed')
        local tech = H.integer(techId, 'ReducePlayerTechMaxAllowed')
        local lim = H.integer(limit, 'ReducePlayerTechMaxAllowed')
        local old_max = forward('GetPlayerTechMaxAllowed', player, tech) or 0
        if old_max < 0 or old_max > lim then
            forward('SetPlayerTechMaxAllowed', player, tech, lim)
        end
    end

    code.RegisterDestDeathInRegionEnum = function()
        local count = (math.tointeger(bjget('bj_destInRegionDiesCount')) or 0) + 1
        bjset('bj_destInRegionDiesCount', count)
        if count <= MAX_DEST_IN_REGION_EVENTS then
            local trig = bjget('bj_destInRegionDiesTrig')
            local d = enum_destructable()
            if trig ~= nil and d ~= nil then
                forward('TriggerRegisterDeathEvent', trig, d)
            end
        end
    end

    -----------------------------------------------------------------------
    -- 十、Remove / Replace / Rescue / 地形 / 单位恢复（89-103, 106-107, 113）
    -----------------------------------------------------------------------
    code.RemoveItemFromStockBJ = function(_, itemId, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'RemoveItemFromStockBJ')
        forward('RemoveItemFromStock', unit, H.integer(itemId, 'RemoveItemFromStockBJ'))
    end

    code.RemoveUnitFromStockBJ = function(_, unitId, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'RemoveUnitFromStockBJ')
        forward('RemoveUnitFromStock', unit, H.integer(unitId, 'RemoveUnitFromStockBJ'))
    end

    code.QueueDestructableAnimationBJ = function(_, d, whichAnimation)
        local dest = H.handle(ctx, d, 'destructable', 'QueueDestructableAnimationBJ')
        forward('QueueDestructableAnimation', dest, H.string(whichAnimation, 'QueueDestructableAnimationBJ'))
    end

    local function allow_victory_defeat(result)
        local impl = code_impl 'AllowVictoryDefeat'
        if impl then return impl(ctx, result) ~= false end
        local no_victory = forward('IsNoVictoryCheat') == true
        local no_defeat = forward('IsNoDefeatCheat') == true
        if result == RESULT_VICTORY then return not no_victory end
        if result == RESULT_DEFEAT then return not no_defeat end
        if result == RESULT_NEUTRAL then return not no_victory and not no_defeat end
        return true
    end

    local function fallback_melee_dialog(player, left_game, kind)
        local key
        if left_game then key = 'PLAYER_LEFT_GAME'
        elseif kind == 'defeat' then key = 'PLAYER_DEFEATED'
        elseif kind == 'victory' then key = 'PLAYER_VICTORIOUS'
        else key = 'GAMEOVER_GAME_OVER' end
        local text = forward('GetLocalizedString', key) or key
        forward('DisplayTimedTextFromPlayer', player, 0.0, 0.0, 60.0, text)
        ctx.game.last_melee_dialog = {
            kind = kind, player = player, left_game = left_game, text = text,
        }
        ctx:message('dialog', player, text, { melee_dialog = kind, left_game = left_game })
    end

    code.RemovePlayerPreserveUnitsBJ = function(_, whichPlayer, gameResult, leftGame)
        local player = H.handle(ctx, whichPlayer, 'player', 'RemovePlayerPreserveUnitsBJ')
        local result = H.integer(gameResult, 'RemovePlayerPreserveUnitsBJ')
        local left = H.boolean(leftGame, 'RemovePlayerPreserveUnitsBJ')
        if not allow_victory_defeat(result) then return end
        forward('RemovePlayer', player, result)
        if result == RESULT_VICTORY then
            code.MeleeVictoryDialogBJ(nil, player, left)
        elseif result == RESULT_DEFEAT then
            local dialog = code_impl 'MeleeDefeatDialogBJ'
            if dialog then dialog(ctx, player, left)
            else fallback_melee_dialog(player, left, 'defeat') end
        else
            local dialog = code_impl 'GameOverDialogBJ'
            if dialog then dialog(ctx, player, left)
            else fallback_melee_dialog(player, left, 'gameover') end
        end
    end

    code.RemovePurchasedItem = function()
        local seller = forward('GetSellingUnit')
        local sold = forward('GetSoldItem')
        if seller == nil or sold == nil then return end
        local item_id = forward('GetItemTypeId', sold)
        if item_id ~= nil then forward('RemoveItemFromStock', seller, item_id) end
    end

    code.RemoveSaveDirectoryBJ = function(_, sourceDirName)
        return forward('RemoveSaveDirectory', H.string(sourceDirName, 'RemoveSaveDirectoryBJ')) == true
    end

    code.RenameSaveDirectoryBJ = function(_, sourceDirName, destDirName)
        return forward('RenameSaveDirectory', H.string(sourceDirName, 'RenameSaveDirectoryBJ'),
            H.string(destDirName, 'RenameSaveDirectoryBJ')) == true
    end

    code.RemoveWeatherEffectBJ = function(_, whichWeatherEffect)
        local effect = H.handle(ctx, whichWeatherEffect, 'weathereffect', 'RemoveWeatherEffectBJ')
        forward('RemoveWeatherEffect', effect)
    end

    code.ResetTerrainFogBJ = function()
        forward('ResetTerrainFog')
    end

    code.ReplaceUnitBJ = function(_, whichUnit, newUnitId, unitStateMethod)
        local old = H.handle(ctx, whichUnit, 'unit', 'ReplaceUnitBJ')
        local new_id = H.integer(newUnitId, 'ReplaceUnitBJ')
        local method = H.integer(unitStateMethod, 'ReplaceUnitBJ')
        local was_hidden = forward('IsUnitHidden', old) == true
        forward('ShowUnit', old, false)
        local owner = forward('GetOwningPlayer', old)
        local x = forward('GetUnitX', old) or 0.0
        local y = forward('GetUnitY', old) or 0.0
        local facing = forward('GetUnitFacing', old) or UNIT_FACING
        local new_unit
        if new_id == fourcc('ugol') then
            new_unit = create_blighted_goldmine(owner, x, y, facing)
        else
            new_unit = forward('CreateUnit', owner, new_id, x, y, facing)
        end
        if new_unit == nil then
            bjset('bj_lastReplacedUnit', nil)
            return nil
        end
        if method == bjconst('bj_UNIT_STATE_METHOD_RELATIVE', 1) then
            local old_max_life = forward('GetUnitState', old, UNIT_STATE_MAX_LIFE) or 0.0
            if old_max_life > 0.0 then
                local old_life = forward('GetUnitState', old, UNIT_STATE_LIFE) or 0.0
                local ratio = old_life / old_max_life
                local new_max = forward('GetUnitState', new_unit, UNIT_STATE_MAX_LIFE) or 0.0
                forward('SetUnitState', new_unit, UNIT_STATE_LIFE, ratio * new_max)
            end
            local old_max_mana = forward('GetUnitState', old, UNIT_STATE_MAX_MANA) or 0.0
            local new_max_mana = forward('GetUnitState', new_unit, UNIT_STATE_MAX_MANA) or 0.0
            if old_max_mana > 0.0 and new_max_mana > 0.0 then
                local old_mana = forward('GetUnitState', old, UNIT_STATE_MANA) or 0.0
                local ratio = old_mana / old_max_mana
                forward('SetUnitState', new_unit, UNIT_STATE_MANA, ratio * new_max_mana)
            end
        elseif method == bjconst('bj_UNIT_STATE_METHOD_ABSOLUTE', 0) then
            forward('SetUnitState', new_unit, UNIT_STATE_LIFE,
                forward('GetUnitState', old, UNIT_STATE_LIFE) or 0.0)
            local new_max_mana = forward('GetUnitState', new_unit, UNIT_STATE_MAX_MANA) or 0.0
            if new_max_mana > 0.0 then
                forward('SetUnitState', new_unit, UNIT_STATE_MANA,
                    forward('GetUnitState', old, UNIT_STATE_MANA) or 0.0)
            end
        elseif method == bjconst('bj_UNIT_STATE_METHOD_MAXIMUM', 3) then
            forward('SetUnitState', new_unit, UNIT_STATE_LIFE,
                forward('GetUnitState', new_unit, UNIT_STATE_MAX_LIFE) or 0.0)
            forward('SetUnitState', new_unit, UNIT_STATE_MANA,
                forward('GetUnitState', new_unit, UNIT_STATE_MAX_MANA) or 0.0)
        end
        forward('SetResourceAmount', new_unit, forward('GetResourceAmount', old) or 0)
        if forward('IsUnitType', old, UNIT_TYPE_HERO) and forward('IsUnitType', new_unit, UNIT_TYPE_HERO) then
            forward('SetHeroXP', new_unit, forward('GetHeroXP', old) or 0, false)
            local max_inventory = bjconst('bj_MAX_INVENTORY', 6)
            for index = 0, max_inventory - 1 do
                local item = forward('UnitItemInSlot', old, index)
                if item ~= nil then
                    forward('UnitRemoveItem', old, item)
                    forward('UnitAddItem', new_unit, item)
                end
            end
        end
        if was_hidden then forward('KillUnit', old) end
        forward('RemoveUnit', old)
        bjset('bj_lastReplacedUnit', new_unit)
        return new_unit
    end

    code.RescueUnitBJ = function(_, whichUnit, rescuer, changeColor)
        local unit = H.handle(ctx, whichUnit, 'unit', 'RescueUnitBJ')
        local player = H.handle(ctx, rescuer, 'player', 'RescueUnitBJ')
        local dead
        local is_dead = code_impl 'IsUnitDeadBJ'
        if is_dead then
            dead = is_dead(ctx, unit)
        else
            local alive = forward('IsUnitAliveBJ', unit)
            dead = alive == false
        end
        local owner = forward('GetOwningPlayer', unit)
        if dead or same_player(owner, player) then return end
        local sound = bjget('bj_rescueSound')
        if sound ~= nil and ctx.handle:is_valid(sound) then forward('StartSound', sound) end
        forward('SetUnitOwner', unit, player, H.boolean(changeColor, 'RescueUnitBJ'))
        forward('UnitAddIndicator', unit, 0, 255, 0, 255)
        code.PingMinimapForPlayer(nil, player, forward('GetUnitX', unit) or 0.0,
            forward('GetUnitY', unit) or 0.0, RESCUE_PING_TIME)
    end

    code.RestoreUnitLocFacingAngleBJ = function(_, key, missionKey, cache, forWhichPlayer, loc, facing)
        local k = H.string(key, 'RestoreUnitLocFacingAngleBJ')
        local mk = H.string(missionKey, 'RestoreUnitLocFacingAngleBJ')
        local c = H.handle(ctx, cache, 'gamecache', 'RestoreUnitLocFacingAngleBJ')
        local player = H.handle(ctx, forWhichPlayer, 'player', 'RestoreUnitLocFacingAngleBJ')
        local x, y = loc_xy(loc, 'RestoreUnitLocFacingAngleBJ')
        local unit = forward('RestoreUnit', c, mk, k, player, x, y,
            H.real(facing, 'RestoreUnitLocFacingAngleBJ'))
        bjset('bj_lastLoadedUnit', unit)
        return unit
    end

    code.RestoreUnitLocFacingPointBJ = function(_, key, missionKey, cache, forWhichPlayer, loc, lookAt)
        local angle = forward('AngleBetweenPoints', loc, lookAt)
        if angle == nil then
            local x1, y1 = loc_xy(loc, 'RestoreUnitLocFacingPointBJ')
            local x2, y2 = loc_xy(lookAt, 'RestoreUnitLocFacingPointBJ')
            angle = math.deg(math.atan(y2 - y1, x2 - x1))
        end
        return code.RestoreUnitLocFacingAngleBJ(nil, key, missionKey, cache, forWhichPlayer, loc, angle)
    end

    code.SaveAndChangeLevelBJ = function(_, saveFileName, newLevel, doScoreScreen)
        local save_name = H.string(saveFileName, 'SaveAndChangeLevelBJ')
        local level = H.string(newLevel, 'SaveAndChangeLevelBJ')
        forward('SaveGame', save_name)
        forward('ChangeLevel', level, H.boolean(doScoreScreen, 'SaveAndChangeLevelBJ'))
    end

    code.SaveAndLoadGameBJ = function(_, saveFileName, loadFileName, doScoreScreen)
        local save_name = H.string(saveFileName, 'SaveAndLoadGameBJ')
        local load_name = H.string(loadFileName, 'SaveAndLoadGameBJ')
        forward('SaveGame', save_name)
        forward('LoadGame', load_name, H.boolean(doScoreScreen, 'SaveAndLoadGameBJ'))
    end

    code.SaveDyingWidget = function()
        bjset('bj_lastDyingWidget', forward('GetTriggerWidget'))
    end

    -----------------------------------------------------------------------
    -- 十一、Save*HandleBJ（104-145，39 个哈希表句柄保存包装）
    -----------------------------------------------------------------------
    local SAVE_HANDLE_TYPES = {
        'Ability', 'Agent', 'BooleanExpr', 'Button', 'DefeatCondition', 'Destructable',
        'Dialog', 'Effect', 'FogModifier', 'FogState', 'Force', 'Group', 'Hashtable',
        'Image', 'Item', 'ItemPool', 'Leaderboard', 'Lightning', 'Location', 'Multiboard',
        'MultiboardItem', 'Player', 'Quest', 'QuestItem', 'Rect', 'Region', 'Sound',
        'TextTag', 'TimerDialog', 'Timer', 'Trackable', 'TriggerAction', 'TriggerCondition',
        'TriggerEvent', 'Trigger', 'Ubersplat', 'Unit', 'UnitPool', 'Widget',
    }
    -- 与 common_data.lua 的 kind_of_suffix 对应（显式映射 + lower_first 规则）
    local SAVE_HANDLE_KIND = {
        Ability = 'ability', Agent = 'agent', BooleanExpr = 'boolexpr', Button = 'button',
        DefeatCondition = 'defeatCondition', Destructable = 'destructable', Dialog = 'dialog',
        Effect = 'effect', FogModifier = 'fogModifier', FogState = 'fogstate', Force = 'force',
        Group = 'group', Hashtable = 'hashtable', Image = 'image', Item = 'item',
        ItemPool = 'itempool', Leaderboard = 'leaderboard', Lightning = 'lightning',
        Location = 'location', Multiboard = 'multiboard', MultiboardItem = 'multiboardItem',
        Player = 'player', Quest = 'quest', QuestItem = 'questItem', Rect = 'rect',
        Region = 'region', Sound = 'sound', TextTag = 'textTag', TimerDialog = 'timerDialog',
        Timer = 'timer', Trackable = 'trackable', TriggerAction = 'triggeraction',
        TriggerCondition = 'triggercondition', TriggerEvent = 'event', Trigger = 'trigger',
        Ubersplat = 'ubersplat', Unit = 'unit', UnitPool = 'unitpool', Widget = 'widget',
    }
    local function save_handle_bj(type_name, where)
        local common_name = 'Save' .. type_name .. 'Handle'
        return function(_, value, key, missionKey, tableHandle)
            local key_i = H.integer(key, where)
            local mission_i = H.integer(missionKey, where)
            local st, hashtable = H.state(ctx, tableHandle, 'hashtable', where)
            local fn = common(common_name)
            if fn then
                local ok, result = pcall(fn, ctx, hashtable, mission_i, key_i, value)
                if ok then
                    if result == nil then return true end
                    return result
                end
            end
            -- 共享层 common_data 的复合句柄 kind 大小写与句柄类型名不一致时会校验失败。
            -- 这里按同样的存储结构直接写 hashtable state（kind 沿用 common_data 的命名），
            -- 这样对应的 LoadXxxHandle / HaveSavedHandle 仍能读到。
            local v = value
            if v == 0 then v = nil end
            if v ~= nil then H.any_handle(ctx, v, where) end
            st.parents = st.parents or {}
            local bucket = st.parents[mission_i]
            if not bucket then bucket = {}; st.parents[mission_i] = bucket end
            local kind = SAVE_HANDLE_KIND[type_name]
                or (type_name:sub(1, 1):lower() .. type_name:sub(2))
            bucket[key_i] = { kind = kind, value = v }
            return true
        end
    end
    for _, type_name in ipairs(SAVE_HANDLE_TYPES) do
        code['Save' .. type_name .. 'HandleBJ'] = save_handle_bj(type_name,
            'Save' .. type_name .. 'HandleBJ')
    end

    -----------------------------------------------------------------------
    -- 十二、选中单位（146-152）
    -----------------------------------------------------------------------
    code.SelectGroupBJEnum = function()
        local unit = enum_unit()
        if unit ~= nil then forward('SelectUnit', unit, true) end
    end

    code.SelectUnitAdd = function(_, whichUnit)
        forward('SelectUnit', H.handle(ctx, whichUnit, 'unit', 'SelectUnitAdd'), true)
    end

    code.SelectUnitRemove = function(_, whichUnit)
        forward('SelectUnit', H.handle(ctx, whichUnit, 'unit', 'SelectUnitRemove'), false)
    end

    code.SelectUnitSingle = function(_, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SelectUnitSingle')
        forward('ClearSelection')
        forward('SelectUnit', unit, true)
    end

    code.SelectUnitAddForPlayer = function(_, whichUnit, whichPlayer)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SelectUnitAddForPlayer')
        local player = H.handle(ctx, whichPlayer, 'player', 'SelectUnitAddForPlayer')
        if is_local_player(player) then forward('SelectUnit', unit, true) end
    end

    code.SelectUnitForPlayerSingle = function(_, whichUnit, whichPlayer)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SelectUnitForPlayerSingle')
        local player = H.handle(ctx, whichPlayer, 'player', 'SelectUnitForPlayerSingle')
        if is_local_player(player) then
            forward('ClearSelection')
            forward('SelectUnit', unit, true)
        end
    end

    code.SelectUnitRemoveForPlayer = function(_, whichUnit, whichPlayer)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SelectUnitRemoveForPlayer')
        local player = H.handle(ctx, whichPlayer, 'player', 'SelectUnitRemoveForPlayer')
        if is_local_player(player) then forward('SelectUnit', unit, false) end
    end

    -----------------------------------------------------------------------
    -- 十三、镜头包装（99, 103, 157-166, 172, 231, 234）
    -----------------------------------------------------------------------
    local DEG2RAD = bjconst('bj_DEGTORAD', math.pi / 180.0)

    local function set_camera_bounds_rect(rect, where)
        local minx, miny, maxx, maxy = rect_bounds(rect, where)
        forward('SetCameraBounds', minx, miny, minx, maxy, maxx, maxy, maxx, miny)
        camera_state().bounds = { minx, miny, maxx, maxy }
    end

    code.ResetToGameCameraForPlayer = function(_, whichPlayer, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'ResetToGameCameraForPlayer')
        local dur = H.real(duration, 'ResetToGameCameraForPlayer')
        if is_local_player(player) then
            forward('ResetToGameCamera', dur)
            camera_state().stopped = false
        end
    end

    code.RotateCameraAroundLocBJ = function(_, degrees, loc, whichPlayer, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'RotateCameraAroundLocBJ')
        local deg = H.real(degrees, 'RotateCameraAroundLocBJ')
        local dur = H.real(duration, 'RotateCameraAroundLocBJ')
        if is_local_player(player) then
            local x, y = loc_xy(loc, 'RotateCameraAroundLocBJ')
            local radians = deg * DEG2RAD
            forward('SetCameraRotateMode', x, y, radians, dur)
            camera_state().rotate = { x = x, y = y, degrees = deg, radians = radians, duration = dur }
        end
    end

    code.SetCameraFieldForPlayer = function(_, whichPlayer, whichField, value, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraFieldForPlayer')
        local field = H.integer(whichField, 'SetCameraFieldForPlayer')
        local v = H.real(value, 'SetCameraFieldForPlayer')
        local dur = H.real(duration, 'SetCameraFieldForPlayer')
        if is_local_player(player) then
            forward('SetCameraField', field, v, dur)
        end
    end

    code.SetCameraPositionForPlayer = function(_, whichPlayer, x, y)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraPositionForPlayer')
        local px, py = H.real(x, 'SetCameraPositionForPlayer'), H.real(y, 'SetCameraPositionForPlayer')
        if is_local_player(player) then forward('SetCameraPosition', px, py) end
    end

    code.SetCameraPositionLocForPlayer = function(_, whichPlayer, loc)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraPositionLocForPlayer')
        local x, y = loc_xy(loc, 'SetCameraPositionLocForPlayer')
        if is_local_player(player) then forward('SetCameraPosition', x, y) end
    end

    code.SetCameraQuickPositionForPlayer = function(_, whichPlayer, x, y)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraQuickPositionForPlayer')
        local px, py = H.real(x, 'SetCameraQuickPositionForPlayer'), H.real(y, 'SetCameraQuickPositionForPlayer')
        if is_local_player(player) then
            forward('SetCameraQuickPosition', px, py)
            -- common.SetCameraQuickPosition 目前是 no-op，这里记录参数便于读回
            local cam = camera_state()
            cam.quick_x, cam.quick_y = px, py
        end
    end

    code.SetCameraQuickPositionLoc = function(_, loc)
        local x, y = loc_xy(loc, 'SetCameraQuickPositionLoc')
        forward('SetCameraQuickPosition', x, y)
        local cam = camera_state()
        cam.quick_x, cam.quick_y = x, y
    end

    code.SetCameraQuickPositionLocForPlayer = function(_, whichPlayer, loc)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraQuickPositionLocForPlayer')
        local x, y = loc_xy(loc, 'SetCameraQuickPositionLocForPlayer')
        if is_local_player(player) then
            forward('SetCameraQuickPosition', x, y)
            local cam = camera_state()
            cam.quick_x, cam.quick_y = x, y
        end
    end

    code.SetCameraTargetControllerNoZForPlayer = function(_, whichPlayer, whichUnit, xoffset, yoffset, inheritOrientation)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraTargetControllerNoZForPlayer')
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetCameraTargetControllerNoZForPlayer')
        local ox = H.real(xoffset, 'SetCameraTargetControllerNoZForPlayer')
        local oy = H.real(yoffset, 'SetCameraTargetControllerNoZForPlayer')
        local inherit = H.boolean(inheritOrientation, 'SetCameraTargetControllerNoZForPlayer')
        if is_local_player(player) then
            forward('SetCameraTargetController', unit, ox, oy, inherit)
            camera_state().target_controller = {
                unit = unit, xoffset = ox, yoffset = oy, inherit_orientation = inherit,
            }
            camera_state().orient_controller = nil
        end
    end

    code.SetCameraOrientControllerForPlayerBJ = function(_, whichPlayer, whichUnit, xoffset, yoffset)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraOrientControllerForPlayerBJ')
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetCameraOrientControllerForPlayerBJ')
        local ox = H.real(xoffset, 'SetCameraOrientControllerForPlayerBJ')
        local oy = H.real(yoffset, 'SetCameraOrientControllerForPlayerBJ')
        if is_local_player(player) then
            forward('SetCameraOrientController', unit, ox, oy)
            camera_state().orient_controller = { unit = unit, xoffset = ox, yoffset = oy }
            camera_state().target_controller = nil
        end
    end

    code.SetCameraBoundsToRect = function(_, r)
        local rect = H.handle(ctx, r, 'rect', 'SetCameraBoundsToRect')
        set_camera_bounds_rect(rect, 'SetCameraBoundsToRect')
    end

    code.SetCameraBoundsToRectForPlayerBJ = function(_, whichPlayer, r)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCameraBoundsToRectForPlayerBJ')
        local rect = H.handle(ctx, r, 'rect', 'SetCameraBoundsToRectForPlayerBJ')
        if is_local_player(player) then
            set_camera_bounds_rect(rect, 'SetCameraBoundsToRectForPlayerBJ')
        end
    end

    code.SetCinematicCameraForPlayer = function(_, whichPlayer, cameraModelFile)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetCinematicCameraForPlayer')
        local model = H.string(cameraModelFile, 'SetCinematicCameraForPlayer')
        if is_local_player(player) then
            forward('SetCinematicCamera', model)
            camera_state().cinematic_model = model
        end
    end

    code.SmartCameraPanBJ = function(_, whichPlayer, loc, duration)
        local player = H.handle(ctx, whichPlayer, 'player', 'SmartCameraPanBJ')
        if not is_local_player(player) then return end
        local x, y = loc_xy(loc, 'SmartCameraPanBJ')
        local cam = camera_state()
        local dx, dy = x - (cam.x or 0.0), y - (cam.y or 0.0)
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist >= SMARTPAN_SNAP then
            forward('PanCameraToTimed', x, y, 0.0)
        elseif dist >= SMARTPAN_PAN then
            forward('PanCameraToTimed', x, y, H.real(duration, 'SmartCameraPanBJ'))
        end
    end

    code.StopCameraForPlayerBJ = function(_, whichPlayer)
        local player = H.handle(ctx, whichPlayer, 'player', 'StopCameraForPlayerBJ')
        if is_local_player(player) then
            forward('StopCamera')
            camera_state().stopped = true
        end
    end

    -----------------------------------------------------------------------
    -- 十四、战役 / 电影可用性 / 玩家元数据（167-168, 171, 191, 194-200, 223-224）
    -----------------------------------------------------------------------
    code.SetCampaignMenuRaceBJ = function(_, campaignNumber)
        local n = H.integer(campaignNumber, 'SetCampaignMenuRaceBJ')
        local index = {
            T = bjconst('bj_CAMPAIGN_INDEX_T', 0),
            H = bjconst('bj_CAMPAIGN_INDEX_H', 1),
            U = bjconst('bj_CAMPAIGN_INDEX_U', 2),
            O = bjconst('bj_CAMPAIGN_INDEX_O', 3),
            N = bjconst('bj_CAMPAIGN_INDEX_N', 4),
            XN = bjconst('bj_CAMPAIGN_INDEX_XN', 5),
            XH = bjconst('bj_CAMPAIGN_INDEX_XH', 6),
            XU = bjconst('bj_CAMPAIGN_INDEX_XU', 7),
            XO = bjconst('bj_CAMPAIGN_INDEX_XO', 8),
        }
        local offset = {
            XN = bjconst('bj_CAMPAIGN_OFFSET_XN', 0),
            XH = bjconst('bj_CAMPAIGN_OFFSET_XH', 1),
            XU = bjconst('bj_CAMPAIGN_OFFSET_XU', 2),
            XO = bjconst('bj_CAMPAIGN_OFFSET_XO', 3),
        }
        if n == index.T then
            forward('SetCampaignMenuRace', C.RACE_OTHER or 5)
        elseif n == index.H then
            forward('SetCampaignMenuRace', RACE_HUMAN)
        elseif n == index.U then
            forward('SetCampaignMenuRace', RACE_UNDEAD)
        elseif n == index.O then
            forward('SetCampaignMenuRace', RACE_ORC)
        elseif n == index.N then
            forward('SetCampaignMenuRace', RACE_NIGHTELF)
        elseif n == index.XN then
            forward('SetCampaignMenuRaceEx', offset.XN)
        elseif n == index.XH then
            forward('SetCampaignMenuRaceEx', offset.XH)
        elseif n == index.XU then
            forward('SetCampaignMenuRaceEx', offset.XU)
        elseif n == index.XO then
            forward('SetCampaignMenuRaceEx', offset.XO)
        end
    end

    code.SetCampaignAvailableBJ = function(_, available, campaignNumber)
        local avail = H.boolean(available, 'SetCampaignAvailableBJ')
        local n = H.integer(campaignNumber, 'SetCampaignAvailableBJ')
        local index = {
            H = bjconst('bj_CAMPAIGN_INDEX_H', 1),
            XN = bjconst('bj_CAMPAIGN_INDEX_XN', 5),
            XH = bjconst('bj_CAMPAIGN_INDEX_XH', 6),
            XU = bjconst('bj_CAMPAIGN_INDEX_XU', 7),
            XO = bjconst('bj_CAMPAIGN_INDEX_XO', 8),
        }
        if n == index.H then forward('SetTutorialCleared', true) end
        local offset
        if n == index.XN then offset = bjconst('bj_CAMPAIGN_OFFSET_XN', 0)
        elseif n == index.XH then offset = bjconst('bj_CAMPAIGN_OFFSET_XH', 1)
        elseif n == index.XU then offset = bjconst('bj_CAMPAIGN_OFFSET_XU', 2)
        elseif n == index.XO then offset = bjconst('bj_CAMPAIGN_OFFSET_XO', 3)
        else offset = n end
        forward('SetCampaignAvailable', offset, avail)
        code.SetCampaignMenuRaceBJ(nil, n)
        forward('ForceCampaignSelectScreen')
    end

    code.SetCinematicAvailableBJ = function(_, available, cinematicIndex)
        local avail = H.boolean(available, 'SetCinematicAvailableBJ')
        local n = H.integer(cinematicIndex, 'SetCinematicAvailableBJ')
        local IDX = {
            T = bjconst('bj_CAMPAIGN_INDEX_T', 0),
            H = bjconst('bj_CAMPAIGN_INDEX_H', 1),
            U = bjconst('bj_CAMPAIGN_INDEX_U', 2),
            O = bjconst('bj_CAMPAIGN_INDEX_O', 3),
            N = bjconst('bj_CAMPAIGN_INDEX_N', 4),
            XN = bjconst('bj_CAMPAIGN_OFFSET_XN', 0),
            XU = bjconst('bj_CAMPAIGN_OFFSET_XU', 2),
        }
        local CI = {
            TOP = bjconst('bj_CINEMATICINDEX_TOP', 0),
            HOP = bjconst('bj_CINEMATICINDEX_HOP', 1),
            HED = bjconst('bj_CINEMATICINDEX_HED', 2),
            OOP = bjconst('bj_CINEMATICINDEX_OOP', 3),
            OED = bjconst('bj_CINEMATICINDEX_OED', 4),
            UOP = bjconst('bj_CINEMATICINDEX_UOP', 5),
            UED = bjconst('bj_CINEMATICINDEX_UED', 6),
            NOP = bjconst('bj_CINEMATICINDEX_NOP', 7),
            NED = bjconst('bj_CINEMATICINDEX_NED', 8),
            XOP = bjconst('bj_CINEMATICINDEX_XOP', 9),
            XED = bjconst('bj_CINEMATICINDEX_XED', 10),
        }
        if n == CI.TOP then
            forward('SetOpCinematicAvailable', IDX.T, avail); forward('PlayCinematic', 'TutorialOp')
        elseif n == CI.HOP then
            forward('SetOpCinematicAvailable', IDX.H, avail); forward('PlayCinematic', 'HumanOp')
        elseif n == CI.HED then
            forward('SetEdCinematicAvailable', IDX.H, avail); forward('PlayCinematic', 'HumanEd')
        elseif n == CI.OOP then
            forward('SetOpCinematicAvailable', IDX.O, avail); forward('PlayCinematic', 'OrcOp')
        elseif n == CI.OED then
            forward('SetEdCinematicAvailable', IDX.O, avail); forward('PlayCinematic', 'OrcEd')
        elseif n == CI.UOP then
            -- Blizzard.j 原文此处用 SetEdCinematicAvailable（历史笔误），保持一致
            forward('SetEdCinematicAvailable', IDX.U, avail); forward('PlayCinematic', 'UndeadOp')
        elseif n == CI.UED then
            forward('SetEdCinematicAvailable', IDX.U, avail); forward('PlayCinematic', 'UndeadEd')
        elseif n == CI.NOP then
            forward('SetEdCinematicAvailable', IDX.N, avail); forward('PlayCinematic', 'NightElfOp')
        elseif n == CI.NED then
            forward('SetEdCinematicAvailable', IDX.N, avail); forward('PlayCinematic', 'NightElfEd')
        elseif n == CI.XOP then
            forward('SetOpCinematicAvailable', IDX.XN, avail); forward('PlayCinematic', 'IntroX')
        elseif n == CI.XED then
            forward('SetEdCinematicAvailable', IDX.XU, avail); forward('PlayCinematic', 'OutroX')
        end
    end

    code.SetMissionAvailableBJ = function(_, available, missionIndex)
        local avail = H.boolean(available, 'SetMissionAvailableBJ')
        local index = H.integer(missionIndex, 'SetMissionAvailableBJ')
        local campaign = math.floor(index / 1000)
        local mission = index - campaign * 1000
        forward('SetMissionAvailable', campaign, mission, avail)
    end

    code.SetNextLevelBJ = function(_, nextLevel)
        local name = H.string(nextLevel, 'SetNextLevelBJ')
        if name == '' then
            bjset('bj_changeLevelMapName', nil)
        else
            bjset('bj_changeLevelMapName', name)
        end
    end

    code.SetPlayerMaxHeroesAllowed = function(_, maximum, whichPlayer)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetPlayerMaxHeroesAllowed')
        forward('SetPlayerTechMaxAllowed', player, fourcc('HERO'), H.integer(maximum, 'SetPlayerMaxHeroesAllowed'))
    end

    code.SetPlayerTaxRateBJ = function(_, rate, whichResource, sourcePlayer, otherPlayer)
        local source = H.handle(ctx, sourcePlayer, 'player', 'SetPlayerTaxRateBJ')
        local other = H.handle(ctx, otherPlayer, 'player', 'SetPlayerTaxRateBJ')
        forward('SetPlayerTaxRate', source, other, H.integer(whichResource, 'SetPlayerTaxRateBJ'),
            H.integer(rate, 'SetPlayerTaxRateBJ'))
    end

    code.SetPlayerColorBJEnum = function()
        local unit = enum_unit()
        if unit ~= nil then
            forward('SetUnitColor', unit, bjget('bj_setPlayerTargetColor'))
        end
    end

    code.SetRescueUnitColorChangeBJ = function(_, changeColor)
        bjset('bj_rescueChangeColorUnit', H.boolean(changeColor, 'SetRescueUnitColorChangeBJ'))
    end

    code.SetRescueBuildingColorChangeBJ = function(_, changeColor)
        bjset('bj_rescueChangeColorBldg', H.boolean(changeColor, 'SetRescueBuildingColorChangeBJ'))
    end

    code.ShareEverythingWithTeamAI = function(_, whichPlayer)
        local source = H.handle(ctx, whichPlayer, 'player', 'ShareEverythingWithTeamAI')
        local allied_fn = code_impl 'PlayersAreCoAllied'
        for index = 0, MAX_PLAYERS - 1 do
            local other = ctx:player(index)
            if not same_player(source, other)
                and (allied_fn and allied_fn(ctx, source, other))
                and forward('GetPlayerController', other) == MAP_CONTROL_COMPUTER then
                forward('SetPlayerAlliance', source, other, ALLIANCE_SHARED_VISION, true)
                forward('SetPlayerAlliance', source, other, ALLIANCE_SHARED_CONTROL, true)
                forward('SetPlayerAlliance', source, other, ALLIANCE_SHARED_ADVANCED_CONTROL, true)
            end
        end
    end

    code.ShowCustomCampaignButton = function(_, show, whichButton)
        forward('SetCustomCampaignButtonVisible', H.integer(whichButton, 'ShowCustomCampaignButton') - 1,
            H.boolean(show, 'ShowCustomCampaignButton'))
    end

    -----------------------------------------------------------------------
    -- 十五、地形 / 水面 / 枯化 / doodad / 可破坏物 / 图像 / 闪电 / 飘字（155-156,
    --     178-183, 186-188, 210-213, 222, 229, 240-244, 282）
    -----------------------------------------------------------------------
    code.SetBlightRectBJ = function(_, addBlight, whichPlayer, r)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetBlightRectBJ')
        local rect = H.handle(ctx, r, 'rect', 'SetBlightRectBJ')
        forward('SetBlightRect', player, rect, H.boolean(addBlight, 'SetBlightRectBJ'))
    end

    code.SetBlightRadiusLocBJ = function(_, addBlight, whichPlayer, loc, radius)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetBlightRadiusLocBJ')
        forward('SetBlightLoc', player, loc, H.real(radius, 'SetBlightRadiusLocBJ'),
            H.boolean(addBlight, 'SetBlightRadiusLocBJ'))
    end

    code.SetTerrainFogExBJ = function(_, style, zstart, zend, density, red, green, blue)
        forward('SetTerrainFogEx', H.integer(style, 'SetTerrainFogExBJ'),
            H.real(zstart, 'SetTerrainFogExBJ'), H.real(zend, 'SetTerrainFogExBJ'),
            H.real(density, 'SetTerrainFogExBJ'), H.real(red, 'SetTerrainFogExBJ') * 0.01,
            H.real(green, 'SetTerrainFogExBJ') * 0.01, H.real(blue, 'SetTerrainFogExBJ') * 0.01)
    end

    code.SetTerrainPathableBJ = function(_, where, t, flag)
        local x, y = loc_xy(where, 'SetTerrainPathableBJ')
        forward('SetTerrainPathable', x, y, H.integer(t, 'SetTerrainPathableBJ'),
            H.boolean(flag, 'SetTerrainPathableBJ'))
    end

    code.SetTerrainTypeBJ = function(_, where, terrainType, variation, area, shape)
        local x, y = loc_xy(where, 'SetTerrainTypeBJ')
        forward('SetTerrainType', x, y, H.integer(terrainType, 'SetTerrainTypeBJ'),
            H.integer(variation, 'SetTerrainTypeBJ'), H.integer(area, 'SetTerrainTypeBJ'),
            H.integer(shape, 'SetTerrainTypeBJ'))
    end

    code.SetWaterBaseColorBJ = function(_, red, green, blue, transparency)
        forward('SetWaterBaseColor', pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'SetWaterBaseColorBJ')))
    end

    code.SetTimeOfDayScalePercentBJ = function(_, scalePercent)
        forward('SetTimeOfDayScale', H.real(scalePercent, 'SetTimeOfDayScalePercentBJ') * 0.01)
    end

    code.UseTimeOfDayBJ = function(_, flag)
        forward('SuspendTimeOfDay', not H.boolean(flag, 'UseTimeOfDayBJ'))
    end

    code.SetDoodadAnimationBJ = function(_, animName, doodadID, radius, center)
        local x, y = loc_xy(center, 'SetDoodadAnimationBJ')
        forward('SetDoodadAnimation', x, y, H.real(radius, 'SetDoodadAnimationBJ'),
            H.integer(doodadID, 'SetDoodadAnimationBJ'), false,
            H.string(animName, 'SetDoodadAnimationBJ'), false)
    end

    code.SetDoodadAnimationRectBJ = function(_, animName, doodadID, r)
        local rect = H.handle(ctx, r, 'rect', 'SetDoodadAnimationRectBJ')
        forward('SetDoodadAnimationRect', rect, H.integer(doodadID, 'SetDoodadAnimationRectBJ'),
            H.string(animName, 'SetDoodadAnimationRectBJ'), false)
    end

    code.SetDestAnimationSpeedPercent = function(_, d, percentScale)
        local dest = H.handle(ctx, d, 'destructable', 'SetDestAnimationSpeedPercent')
        forward('SetDestructableAnimationSpeed', dest,
            H.real(percentScale, 'SetDestAnimationSpeedPercent') * 0.01)
    end

    code.SetDestructableInvulnerableBJ = function(_, d, flag)
        local dest = H.handle(ctx, d, 'destructable', 'SetDestructableInvulnerableBJ')
        forward('SetDestructableInvulnerable', dest, H.boolean(flag, 'SetDestructableInvulnerableBJ'))
    end

    code.SetDestructableLifePercentBJ = function(_, d, percent)
        local dest = H.handle(ctx, d, 'destructable', 'SetDestructableLifePercentBJ')
        local max_life = forward('GetDestructableMaxLife', dest) or 0.0
        forward('SetDestructableLife', dest, max_life * H.real(percent, 'SetDestructableLifePercentBJ') * 0.01)
    end

    code.SetDestructableMaxLifeBJ = function(_, d, max)
        local dest = H.handle(ctx, d, 'destructable', 'SetDestructableMaxLifeBJ')
        forward('SetDestructableMaxLife', dest, H.real(max, 'SetDestructableMaxLifeBJ'))
    end

    code.ShowDestructableBJ = function(_, flag, d)
        local dest = H.handle(ctx, d, 'destructable', 'ShowDestructableBJ')
        forward('ShowDestructable', dest, H.boolean(flag, 'ShowDestructableBJ'))
    end

    code.SetImageColorBJ = function(_, whichImage, red, green, blue, alpha)
        local image = H.handle(ctx, whichImage, 'image', 'SetImageColorBJ')
        forward('SetImageColor', image, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(alpha, 'SetImageColorBJ')))
    end

    code.SetImagePositionBJ = function(_, whichImage, where, zOffset)
        local image = H.handle(ctx, whichImage, 'image', 'SetImagePositionBJ')
        local x, y = loc_xy(where, 'SetImagePositionBJ')
        forward('SetImagePosition', image, x, y, H.real(zOffset, 'SetImagePositionBJ'))
    end

    code.ShowImageBJ = function(_, flag, whichImage)
        local image = H.handle(ctx, whichImage, 'image', 'ShowImageBJ')
        forward('ShowImage', image, H.boolean(flag, 'ShowImageBJ'))
    end

    code.SetLightningColorBJ = function(_, whichBolt, r, g, b, a)
        local bolt = H.handle(ctx, whichBolt, 'lightning', 'SetLightningColorBJ')
        return forward('SetLightningColor', bolt, H.real(r, 'SetLightningColorBJ'),
            H.real(g, 'SetLightningColorBJ'), H.real(b, 'SetLightningColorBJ'),
            H.real(a, 'SetLightningColorBJ')) == true
    end

    code.ShowUbersplatBJ = function(_, flag, whichSplat)
        local splat = H.handle(ctx, whichSplat, 'ubersplat', 'ShowUbersplatBJ')
        forward('ShowUbersplat', splat, H.boolean(flag, 'ShowUbersplatBJ'))
    end

    code.SetTextTagAgeBJ = function(_, tt, age)
        local tag = H.handle(ctx, tt, 'texttag', 'SetTextTagAgeBJ')
        forward('SetTextTagAge', tag, H.real(age, 'SetTextTagAgeBJ'))
    end

    code.ShowTextTagForceBJ = function(_, show, tt, whichForce)
        local tag = H.handle(ctx, tt, 'texttag', 'ShowTextTagForceBJ')
        local force = H.handle(ctx, whichForce, 'force', 'ShowTextTagForceBJ')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('SetTextTagVisibility', tag, H.boolean(show, 'ShowTextTagForceBJ'))
        end
    end

    code.TerrainDeformationCraterBJ = function(_, duration, permanent, where, radius, depth)
        local x, y = loc_xy(where, 'TerrainDeformationCraterBJ')
        local deform = forward('TerrainDeformCrater', x, y, H.real(radius, 'TerrainDeformationCraterBJ'),
            H.real(depth, 'TerrainDeformationCraterBJ'),
            r2i(H.real(duration, 'TerrainDeformationCraterBJ') * 1000.0),
            H.boolean(permanent, 'TerrainDeformationCraterBJ'))
        bjset('bj_lastCreatedTerrainDeformation', deform)
        return deform
    end

    code.TerrainDeformationRippleBJ = function(_, duration, limitNeg, where, startRadius, endRadius,
                                               depth, wavePeriod, waveWidth)
        local dur = H.real(duration, 'TerrainDeformationRippleBJ')
        local start_r = H.real(startRadius, 'TerrainDeformationRippleBJ')
        local end_r = H.real(endRadius, 'TerrainDeformationRippleBJ')
        local period = H.real(wavePeriod, 'TerrainDeformationRippleBJ')
        local width = H.real(waveWidth, 'TerrainDeformationRippleBJ')
        if end_r <= 0.0 or width <= 0.0 or period <= 0.0 then return nil end
        local time_wave = 2.0 * dur / period
        local space_wave = 2.0 * end_r / width
        local radius_ratio = start_r / end_r
        local x, y = loc_xy(where, 'TerrainDeformationRippleBJ')
        local deform = forward('TerrainDeformRipple', x, y, end_r, H.real(depth, 'TerrainDeformationRippleBJ'),
            r2i(dur * 1000.0), 1, space_wave, time_wave, radius_ratio,
            H.boolean(limitNeg, 'TerrainDeformationRippleBJ'))
        bjset('bj_lastCreatedTerrainDeformation', deform)
        return deform
    end

    code.TerrainDeformationWaveBJ = function(_, duration, source, target, radius, depth, trailDelay)
        local dur = H.real(duration, 'TerrainDeformationWaveBJ')
        local sx, sy = loc_xy(source, 'TerrainDeformationWaveBJ')
        local tx, ty = loc_xy(target, 'TerrainDeformationWaveBJ')
        local dx, dy = tx - sx, ty - sy
        local distance = math.sqrt(dx * dx + dy * dy)
        if distance == 0.0 or dur <= 0.0 then return nil end
        local dir_x, dir_y = dx / distance, dy / distance
        local speed = distance / dur
        local deform = forward('TerrainDeformWave', sx, sy, dir_x, dir_y, distance, speed,
            H.real(radius, 'TerrainDeformationWaveBJ'), H.real(depth, 'TerrainDeformationWaveBJ'),
            r2i(H.real(trailDelay, 'TerrainDeformationWaveBJ') * 1000.0), 1)
        bjset('bj_lastCreatedTerrainDeformation', deform)
        return deform
    end

    code.TerrainDeformationRandomBJ = function(_, duration, where, radius, minDelta, maxDelta, updateInterval)
        local x, y = loc_xy(where, 'TerrainDeformationRandomBJ')
        local deform = forward('TerrainDeformRandom', x, y, H.real(radius, 'TerrainDeformationRandomBJ'),
            H.real(minDelta, 'TerrainDeformationRandomBJ'), H.real(maxDelta, 'TerrainDeformationRandomBJ'),
            r2i(H.real(duration, 'TerrainDeformationRandomBJ') * 1000.0),
            r2i(H.real(updateInterval, 'TerrainDeformationRandomBJ') * 1000.0))
        bjset('bj_lastCreatedTerrainDeformation', deform)
        return deform
    end

    code.TerrainDeformationStopBJ = function(_, deformation, duration)
        local deform = H.handle(ctx, deformation, 'terraindeformation', 'TerrainDeformationStopBJ')
        forward('TerrainDeformStop', deform, r2i(H.real(duration, 'TerrainDeformationStopBJ') * 1000.0))
    end

    -----------------------------------------------------------------------
    -- 十六、玩家槽位 / 队伍初始化（197, 239）
    -----------------------------------------------------------------------
    local function check_init_player_slot_availability()
        if bjget('bj_slotControlReady') == true then return end
        local used = index_table('bj_slotControlUsed')
        local control = index_table('bj_slotControl')
        for index = 0, MAX_PLAYERS - 1 do
            used[index] = false
            control[index] = MAP_CONTROL_USER
        end
        bjset('bj_slotControlReady', true)
    end

    code.SetPlayerSlotAvailable = function(_, whichPlayer, control)
        local player = H.handle(ctx, whichPlayer, 'player', 'SetPlayerSlotAvailable')
        local index = player_id(player, 'SetPlayerSlotAvailable')
        local ctl = H.integer(control, 'SetPlayerSlotAvailable')
        local init = code_impl 'CheckInitPlayerSlotAvailability'
        if init then init(ctx) else check_init_player_slot_availability() end
        index_table('bj_slotControlUsed')[index] = true
        index_table('bj_slotControl')[index] = ctl
    end

    code.TeamInitPlayerSlots = function(_, teamCount)
        local count = H.integer(teamCount, 'TeamInitPlayerSlots')
        forward('SetTeams', count)
        local init = code_impl 'CheckInitPlayerSlotAvailability'
        if init then init(ctx) else check_init_player_slot_availability() end
        local used = index_table('bj_slotControlUsed')
        local team = 0
        for index = 0, MAX_PLAYERS - 1 do
            if used[index] then
                forward('SetPlayerTeam', ctx:player(index), team)
                team = team + 1
                if team >= count then team = 0 end
            end
        end
    end

    -----------------------------------------------------------------------
    -- 十七、TimerDialog 包装（245-250）
    -----------------------------------------------------------------------
    code.TimerDialogDisplayBJ = function(_, show, td)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogDisplayBJ')
        forward('TimerDialogDisplay', dialog, H.boolean(show, 'TimerDialogDisplayBJ'))
    end

    code.TimerDialogDisplayForPlayerBJ = function(_, show, td, whichPlayer)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogDisplayForPlayerBJ')
        local player = H.handle(ctx, whichPlayer, 'player', 'TimerDialogDisplayForPlayerBJ')
        if is_local_player(player) then
            forward('TimerDialogDisplay', dialog, H.boolean(show, 'TimerDialogDisplayForPlayerBJ'))
        end
    end

    code.TimerDialogSetTitleBJ = function(_, td, title)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogSetTitleBJ')
        forward('TimerDialogSetTitle', dialog, H.string(title, 'TimerDialogSetTitleBJ'))
    end

    code.TimerDialogSetTitleColorBJ = function(_, td, red, green, blue, transparency)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogSetTitleColorBJ')
        forward('TimerDialogSetTitleColor', dialog, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'TimerDialogSetTitleColorBJ')))
    end

    code.TimerDialogSetTimeColorBJ = function(_, td, red, green, blue, transparency)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogSetTimeColorBJ')
        forward('TimerDialogSetTimeColor', dialog, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'TimerDialogSetTimeColorBJ')))
    end

    code.TimerDialogSetSpeedBJ = function(_, td, speedMultFactor)
        local dialog = H.handle(ctx, td, 'timerdialog', 'TimerDialogSetSpeedBJ')
        forward('TimerDialogSetSpeed', dialog, H.real(speedMultFactor, 'TimerDialogSetSpeedBJ'))
    end

    -----------------------------------------------------------------------
    -- 十八、Unit 扩展包装（216-219, 264-277, 289-291）
    -----------------------------------------------------------------------
    code.SetUnitRallyPoint = function(_, whichUnit, targPos)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetUnitRallyPoint')
        local target = H.handle(ctx, targPos, 'location', 'SetUnitRallyPoint')
        local issue = code_impl 'IssuePointOrderLocBJ'
        if issue then
            issue(ctx, unit, 'setrally', target)
        else
            forward('IssuePointOrderLoc', unit, 'setrally', target)
        end
    end

    code.SetUnitRallyUnit = function(_, whichUnit, targUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetUnitRallyUnit')
        local target = H.handle(ctx, targUnit, 'unit', 'SetUnitRallyUnit')
        forward('IssueTargetOrder', unit, 'setrally', target)
    end

    code.SetUnitRallyDestructable = function(_, whichUnit, targDest)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetUnitRallyDestructable')
        local target = H.handle(ctx, targDest, 'destructable', 'SetUnitRallyDestructable')
        forward('IssueTargetOrder', unit, 'setrally', target)
    end

    code.SetUnitUseFoodBJ = function(_, enable, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'SetUnitUseFoodBJ')
        forward('SetUnitUseFood', unit, H.boolean(enable, 'SetUnitUseFoodBJ'))
    end

    code.UnitAddIndicatorBJ = function(_, whichUnit, red, green, blue, transparency)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitAddIndicatorBJ')
        forward('UnitAddIndicator', unit, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'UnitAddIndicatorBJ')))
    end

    code.UnitAddTypeBJ = function(_, whichType, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitAddTypeBJ')
        return forward('UnitAddType', unit, H.integer(whichType, 'UnitAddTypeBJ')) == true
    end

    code.UnitRemoveTypeBJ = function(_, whichType, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitRemoveTypeBJ')
        return forward('UnitRemoveType', unit, H.integer(whichType, 'UnitRemoveTypeBJ')) == true
    end

    code.UnitCanSleepBJ = function(_, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitCanSleepBJ')
        return forward('UnitCanSleep', unit) == true
    end

    code.UnitSetCanSleepBJ = function(_, whichUnit, canSleep)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitSetCanSleepBJ')
        forward('UnitAddSleep', unit, H.boolean(canSleep, 'UnitSetCanSleepBJ'))
    end

    code.UnitWakeUpBJ = function(_, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitWakeUpBJ')
        forward('UnitWakeUp', unit)
    end

    code.UnitIsSleepingBJ = function(_, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitIsSleepingBJ')
        return forward('UnitIsSleeping', unit) == true
    end

    code.UnitGenerateAlarms = function(_, whichUnit, generate)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitGenerateAlarms')
        return forward('UnitIgnoreAlarm', unit, not H.boolean(generate, 'UnitGenerateAlarms')) == true
    end

    code.UnitPauseTimedLifeBJ = function(_, flag, whichUnit)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitPauseTimedLifeBJ')
        forward('UnitPauseTimedLife', unit, H.boolean(flag, 'UnitPauseTimedLifeBJ'))
    end

    local function buff_filter_flags(polarity, resist, where)
        local pol = H.integer(polarity, where)
        local res = H.integer(resist, where)
        local pos = pol == bjconst('bj_BUFF_POLARITY_EITHER', 2)
            or pol == bjconst('bj_BUFF_POLARITY_POSITIVE', 0)
        local neg = pol == bjconst('bj_BUFF_POLARITY_EITHER', 2)
            or pol == bjconst('bj_BUFF_POLARITY_NEGATIVE', 1)
        local magic = res == bjconst('bj_BUFF_RESIST_BOTH', 3)
            or res == bjconst('bj_BUFF_RESIST_MAGIC', 0)
        local physical = res == bjconst('bj_BUFF_RESIST_BOTH', 3)
            or res == bjconst('bj_BUFF_RESIST_PHYSICAL', 1)
        return pos, neg, magic, physical
    end

    code.UnitRemoveBuffsExBJ = function(_, polarity, resist, whichUnit, bTLife, bAura)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitRemoveBuffsExBJ')
        local pos, neg, magic, physical = buff_filter_flags(polarity, resist, 'UnitRemoveBuffsExBJ')
        forward('UnitRemoveBuffsEx', unit, pos, neg, magic, physical,
            H.boolean(bTLife, 'UnitRemoveBuffsExBJ'), H.boolean(bAura, 'UnitRemoveBuffsExBJ'), false)
    end

    code.UnitCountBuffsExBJ = function(_, polarity, resist, whichUnit, bTLife, bAura)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitCountBuffsExBJ')
        local pos, neg, magic, physical = buff_filter_flags(polarity, resist, 'UnitCountBuffsExBJ')
        return forward('UnitCountBuffsEx', unit, pos, neg, magic, physical,
            H.boolean(bTLife, 'UnitCountBuffsExBJ'), H.boolean(bAura, 'UnitCountBuffsExBJ'), false) or 0
    end

    code.UnitDropItemPointBJ = function(_, whichUnit, whichItem, x, y)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitDropItemPointBJ')
        local item = H.handle(ctx, whichItem, 'item', 'UnitDropItemPointBJ')
        return forward('UnitDropItemPoint', unit, item, H.real(x, 'UnitDropItemPointBJ'),
            H.real(y, 'UnitDropItemPointBJ')) == true
    end

    code.UnitDropItemTargetBJ = function(_, whichUnit, whichItem, target)
        local unit = H.handle(ctx, whichUnit, 'unit', 'UnitDropItemTargetBJ')
        local item = H.handle(ctx, whichItem, 'item', 'UnitDropItemTargetBJ')
        return forward('UnitDropItemTarget', unit, item, target) == true
    end

    code.WakePlayerUnitsEnum = function()
        local unit = enum_unit()
        if unit ~= nil then forward('UnitWakeUp', unit) end
    end

    code.WakePlayerUnits = function(_, whichPlayer)
        local player = H.handle(ctx, whichPlayer, 'player', 'WakePlayerUnits')
        local group = new_group()
        forward('GroupEnumUnitsOfPlayer', group, player, nil)
        forward('ForGroup', group, code.WakePlayerUnitsEnum)
        destroy_group(group)
    end

    -----------------------------------------------------------------------
    -- 十九、玩家控制 / 界面显隐 / 单位存储 / 速度锁（220-221, 227-228, 237, 278）
    -----------------------------------------------------------------------
    code.SetUserControlForceOn = function(_, whichForce)
        local force = H.handle(ctx, whichForce, 'force', 'SetUserControlForceOn')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('EnableUserControl', true)
        end
    end

    code.SetUserControlForceOff = function(_, whichForce)
        local force = H.handle(ctx, whichForce, 'force', 'SetUserControlForceOff')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('EnableUserControl', false)
        end
    end

    code.ShowInterfaceForceOn = function(_, whichForce, fadeDuration)
        local force = H.handle(ctx, whichForce, 'force', 'ShowInterfaceForceOn')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('ShowInterface', true, H.real(fadeDuration, 'ShowInterfaceForceOn'))
        end
    end

    code.ShowInterfaceForceOff = function(_, whichForce, fadeDuration)
        local force = H.handle(ctx, whichForce, 'force', 'ShowInterfaceForceOff')
        if forward('IsPlayerInForce', local_player(), force) then
            forward('ShowInterface', false, H.real(fadeDuration, 'ShowInterfaceForceOff'))
        end
    end

    code.StoreUnitBJ = function(_, whichUnit, key, missionKey, cache)
        local unit = H.handle(ctx, whichUnit, 'unit', 'StoreUnitBJ')
        local k = H.string(key, 'StoreUnitBJ')
        local mk = H.string(missionKey, 'StoreUnitBJ')
        local c = H.handle(ctx, cache, 'gamecache', 'StoreUnitBJ')
        local result = forward('StoreUnit', c, mk, k, unit)
        if result == nil then return true end
        return result ~= false
    end

    code.UnlockGameSpeedBJ = function()
        forward('SetMapFlag', MAP_LOCK_SPEED, false)
    end

    -----------------------------------------------------------------------
    -- 二十、Stock（48, 233, 279-281）
    -----------------------------------------------------------------------
    code.UpdateStockAvailability = function(_, whichItem)
        local item = H.handle(ctx, whichItem, 'item', 'UpdateStockAvailability')
        local itype, ilevel = item_type_and_level(item, 'UpdateStockAvailability')
        if itype == ITEM_PERMANENT then
            index_table('bj_stockAllowedPermanent')[ilevel] = true
        elseif itype == ITEM_CHARGED then
            index_table('bj_stockAllowedCharged')[ilevel] = true
        elseif itype == ITEM_ARTIFACT then
            index_table('bj_stockAllowedArtifact')[ilevel] = true
        end
    end

    code.UpdateEachStockBuildingEnum = function()
        local iteration = 0
        local picked_type = bjget('bj_stockPickedItemType') or ITEM_PERMANENT
        local picked_level = bjget('bj_stockPickedItemLevel') or 0
        while true do
            local picked = forward('ChooseRandomItemEx', picked_type, picked_level) or 0
            if item_id_is_sellable(picked) then
                local unit = enum_unit()
                if unit ~= nil then
                    forward('AddItemToStock', unit, picked, 1, 1)
                end
                return
            end
            iteration = iteration + 1
            if iteration > STOCK_MAX_ITERATIONS then return end
        end
    end

    code.UpdateEachStockBuilding = function(_, iType, iLevel)
        local itype = H.integer(iType, 'UpdateEachStockBuilding')
        local ilevel = H.integer(iLevel, 'UpdateEachStockBuilding')
        bjset('bj_stockPickedItemType', itype)
        bjset('bj_stockPickedItemLevel', ilevel)
        local group = new_group()
        local type_id = marketplace_type_id()
        if type_id ~= nil then
            forward('GroupEnumUnitsOfType', group, type_id, nil)
        else
            for unit, rec in ctx.handle:iter_alive 'unit' do
                local st = rec.state
                if st and type(st.name) == 'string' and st.name:lower() == 'marketplace' then
                    group_add(group, unit, 'UpdateEachStockBuilding')
                end
            end
        end
        forward('ForGroup', group, code.UpdateEachStockBuildingEnum)
        destroy_group(group)
    end

    code.StartStockUpdates = function()
        code.PerformStockUpdates()
        local timer = get_or_create_timer('bj_stockUpdateTimer')
        forward('TimerStart', timer, STOCK_RESTOCK_INTERVAL, true, function()
            code.PerformStockUpdates()
        end)
    end

    code.UnitDropItem = function(_, inUnit, inItemID)
        local unit = H.handle(ctx, inUnit, 'unit', 'UnitDropItem')
        local item_id = H.integer(inItemID, 'UnitDropItem')
        if item_id == -1 then return nil end
        local ux, uy = unit_xy(unit, 'UnitDropItem')
        local x = rand_real(ux - 32.0, ux + 32.0)
        local y = rand_real(uy - 32.0, uy + 32.0)
        local item = forward('CreateItem', item_id, x, y)
        if item == nil then return nil end
        forward('SetItemDropID', item, forward('GetUnitTypeId', unit) or 0)
        code.UpdateStockAvailability(nil, item)
        return item
    end

    code.WidgetDropItem = function(_, inWidget, inItemID)
        local widget = H.any_handle(ctx, inWidget, 'WidgetDropItem')
        local item_id = H.integer(inItemID, 'WidgetDropItem')
        if item_id == -1 then return nil end
        local wx = forward('GetWidgetX', widget) or 0.0
        local wy = forward('GetWidgetY', widget) or 0.0
        return forward('CreateItem', item_id, rand_real(wx - 32.0, wx + 32.0),
            rand_real(wy - 32.0, wy + 32.0))
    end

    -----------------------------------------------------------------------
    -- 二十一、过场电影 / 单位传话（173, 251-253, 262-263, 288）
    -----------------------------------------------------------------------
    code.SetCinematicSceneBJ = function(_, soundHandle, portraitUnitId, color, speakerTitle,
                                        text, sceneDuration, voiceoverDuration)
        local sound = H.opt_handle(ctx, soundHandle, 'sound', 'SetCinematicSceneBJ')
        local portrait = H.integer(portraitUnitId, 'SetCinematicSceneBJ')
        local col = H.integer(color, 'SetCinematicSceneBJ')
        local title = H.string(speakerTitle, 'SetCinematicSceneBJ')
        local message = H.string(text, 'SetCinematicSceneBJ')
        local duration = H.real(sceneDuration, 'SetCinematicSceneBJ')
        local voice = H.real(voiceoverDuration, 'SetCinematicSceneBJ')
        bjset('bj_cineSceneLastSound', sound)
        code.PlaySoundBJ(nil, sound)
        forward('SetCinematicScene', portrait, col, title, message, duration, voice)
        ctx.game.cinematic_scene = {
            sound = sound,
            portrait_unit_id = portrait,
            color = col,
            speaker_title = title,
            text = message,
            scene_duration = duration,
            voiceover_duration = voice,
        }
    end

    code.TryInitCinematicBehaviorBJ = function()
        if bjget('bj_cineSceneBeingSkipped') ~= nil then return end
        local trig = forward('CreateTrigger')
        if trig == nil then return end
        bjset('bj_cineSceneBeingSkipped', trig)
        local end_cinematic = C.EVENT_PLAYER_END_CINEMATIC or 17
        for index = 0, MAX_PLAYERS - 1 do
            forward('TriggerRegisterPlayerEvent', trig, ctx:player(index), end_cinematic)
        end
        forward('TriggerAddAction', trig, function()
            local ok = call_a('CancelCineSceneBJ')
            if not ok then
                bjset('bj_cineSceneLastSound', nil)
                ctx.game.cinematic_scene = nil
            end
        end)
    end

    code.TryInitRescuableTriggersBJ = function()
        if bjget('bj_rescueUnitBehavior') ~= nil then return end
        local trig = forward('CreateTrigger')
        if trig == nil then return end
        bjset('bj_rescueUnitBehavior', trig)
        local rescued = C.EVENT_PLAYER_UNIT_RESCUED or 19
        for index = 0, MAX_PLAYER_SLOTS - 1 do
            forward('TriggerRegisterPlayerUnitEvent', trig, ctx:player(index), rescued, nil)
        end
        forward('TriggerAddAction', trig, function()
            code.TriggerActionUnitRescuedBJ()
        end)
    end

    code.TriggerActionUnitRescuedBJ = function()
        local unit = forward('GetTriggerUnit')
        if unit == nil then return end
        local rescuer = forward('GetRescuer')
        if rescuer == nil then return end
        local owner = forward('GetOwningPlayer', rescuer)
        if owner == nil then return end
        if forward('IsUnitType', unit, UNIT_TYPE_STRUCTURE) then
            code.RescueUnitBJ(nil, unit, owner, bjget('bj_rescueChangeColorBldg') ~= false)
        else
            code.RescueUnitBJ(nil, unit, owner, bjget('bj_rescueChangeColorUnit') ~= false)
        end
    end

    local function local_sound_duration_bj(sound)
        if sound == nil then return NOTHING_SOUND_DURATION end
        return (forward('GetSoundDuration', sound) or 0) * 0.001
    end

    local function local_transmission_duration(sound, time_type, time_val)
        local duration
        if time_type == TIP_ADD then
            duration = local_sound_duration_bj(sound) + time_val
        elseif time_type == TIP_SET then
            duration = time_val
        elseif time_type == TIP_SUB then
            duration = local_sound_duration_bj(sound) - time_val
        else
            duration = local_sound_duration_bj(sound)
        end
        if duration < 0.0 then duration = 0.0 end
        return duration
    end

    local function local_do_transmission_basics_xybj(unit_id, color, x, y, sound, unit_name, message, duration)
        local hang = bjconst('bj_TRANSMISSION_PORT_HANGTIME', 3.0)
        code.SetCinematicSceneBJ(nil, sound, unit_id, color, unit_name, message, duration + hang, duration)
        if unit_id ~= 0 then
            forward('PingMinimap', x, y, bjconst('bj_TRANSMISSION_PING_TIME', 1.0))
        end
    end

    code.WaitTransmissionDuration = function(_, soundHandle, timeType, timeVal)
        local sound = H.opt_handle(ctx, soundHandle, 'sound', 'WaitTransmissionDuration')
        local ttype = H.integer(timeType, 'WaitTransmissionDuration')
        local tval = H.real(timeVal, 'WaitTransmissionDuration')
        if ttype == TIP_SET then
            forward('TriggerSleepAction', tval)
        elseif sound == nil then
            forward('TriggerSleepAction', NOTHING_SOUND_DURATION)
        elseif ttype == TIP_SUB then
            code.WaitForSoundBJ(nil, sound, tval)
        elseif ttype == TIP_ADD then
            code.WaitForSoundBJ(nil, sound, 0.0)
            forward('TriggerSleepAction', tval)
        end
    end

    code.TransmissionFromUnitWithNameBJ = function(_, toForce, whichUnit, unitName, soundHandle,
                                                   message, timeType, timeVal, wait)
        code.TryInitCinematicBehaviorBJ()
        local force = H.handle(ctx, toForce, 'force', 'TransmissionFromUnitWithNameBJ')
        local unit = H.opt_handle(ctx, whichUnit, 'unit', 'TransmissionFromUnitWithNameBJ')
        local name = H.string(unitName, 'TransmissionFromUnitWithNameBJ')
        local sound = H.opt_handle(ctx, soundHandle, 'sound', 'TransmissionFromUnitWithNameBJ')
        local msg = H.string(message, 'TransmissionFromUnitWithNameBJ')
        local ttype = H.integer(timeType, 'TransmissionFromUnitWithNameBJ')
        local tval = math.max(0.0, H.real(timeVal, 'TransmissionFromUnitWithNameBJ'))
        local should_wait = H.boolean(wait, 'TransmissionFromUnitWithNameBJ')
        local ok, duration = call_a('GetTransmissionDuration', sound, ttype, tval)
        if not ok then duration = local_transmission_duration(sound, ttype, tval) end
        duration = H.real(duration or 0.0, 'TransmissionFromUnitWithNameBJ')
        bjset('bj_lastTransmissionDuration', duration)
        bjset('bj_lastPlayedSound', sound)
        if forward('IsPlayerInForce', local_player(), force) then
            if unit == nil then
                local called = call_a('DoTransmissionBasicsXYBJ', 0, C.PLAYER_COLOR_RED or 0,
                    0.0, 0.0, sound, name, msg, duration)
                if not called then
                    local_do_transmission_basics_xybj(0, C.PLAYER_COLOR_RED or 0, 0.0, 0.0,
                        sound, name, msg, duration)
                end
            else
                local unit_type = forward('GetUnitTypeId', unit) or 0
                local owner = forward('GetOwningPlayer', unit)
                local color = (owner and forward('GetPlayerColor', owner)) or 0
                local ux, uy = unit_xy(unit, 'TransmissionFromUnitWithNameBJ')
                local called = call_a('DoTransmissionBasicsXYBJ', unit_type, color, ux, uy,
                    sound, name, msg, duration)
                if not called then
                    local_do_transmission_basics_xybj(unit_type, color, ux, uy, sound, name, msg, duration)
                end
                if not forward('IsUnitHidden', unit) then
                    forward('UnitAddIndicator', unit,
                        bjconst('bj_TRANSMISSION_IND_RED', 255),
                        bjconst('bj_TRANSMISSION_IND_BLUE', 255),
                        bjconst('bj_TRANSMISSION_IND_GREEN', 255),
                        bjconst('bj_TRANSMISSION_IND_ALPHA', 255))
                end
            end
        end
        if should_wait and duration > 0.0 then
            code.WaitTransmissionDuration(nil, sound, ttype, tval)
        end
    end

    code.TransmissionFromUnitTypeWithNameBJ = function(_, toForce, fromPlayer, unitId, unitName,
                                                       loc, soundHandle, message, timeType, timeVal, wait)
        code.TryInitCinematicBehaviorBJ()
        local force = H.handle(ctx, toForce, 'force', 'TransmissionFromUnitTypeWithNameBJ')
        local from = H.handle(ctx, fromPlayer, 'player', 'TransmissionFromUnitTypeWithNameBJ')
        local uid = H.integer(unitId, 'TransmissionFromUnitTypeWithNameBJ')
        local name = H.string(unitName, 'TransmissionFromUnitTypeWithNameBJ')
        local x, y = loc_xy(loc, 'TransmissionFromUnitTypeWithNameBJ')
        local sound = H.opt_handle(ctx, soundHandle, 'sound', 'TransmissionFromUnitTypeWithNameBJ')
        local msg = H.string(message, 'TransmissionFromUnitTypeWithNameBJ')
        local ttype = H.integer(timeType, 'TransmissionFromUnitTypeWithNameBJ')
        local tval = math.max(0.0, H.real(timeVal, 'TransmissionFromUnitTypeWithNameBJ'))
        local should_wait = H.boolean(wait, 'TransmissionFromUnitTypeWithNameBJ')
        local ok, duration = call_a('GetTransmissionDuration', sound, ttype, tval)
        if not ok then duration = local_transmission_duration(sound, ttype, tval) end
        duration = H.real(duration or 0.0, 'TransmissionFromUnitTypeWithNameBJ')
        bjset('bj_lastTransmissionDuration', duration)
        bjset('bj_lastPlayedSound', sound)
        if forward('IsPlayerInForce', local_player(), force) then
            local color = forward('GetPlayerColor', from) or 0
            local called = call_a('DoTransmissionBasicsXYBJ', uid, color, x, y,
                sound, name, msg, duration)
            if not called then
                local_do_transmission_basics_xybj(uid, color, x, y, sound, name, msg, duration)
            end
        end
        if should_wait and duration > 0.0 then
            code.WaitTransmissionDuration(nil, sound, ttype, tval)
        end
    end

    -----------------------------------------------------------------------
    -- 二十二、TriggerRegister 包装（254-261）
    -----------------------------------------------------------------------
    code.TriggerRegisterPlayerKeyEventBJ = function(_, trig, whichPlayer, keType, keKey)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterPlayerKeyEventBJ')
        local player = H.handle(ctx, whichPlayer, 'player', 'TriggerRegisterPlayerKeyEventBJ')
        local ktype = H.integer(keType, 'TriggerRegisterPlayerKeyEventBJ')
        local kkey = H.integer(keKey, 'TriggerRegisterPlayerKeyEventBJ')
        local event_id
        if ktype == bjconst('bj_KEYEVENTTYPE_DEPRESS', 0) then
            if kkey == bjconst('bj_KEYEVENTKEY_LEFT', 0) then event_id = C.EVENT_PLAYER_ARROW_LEFT_DOWN or 261
            elseif kkey == bjconst('bj_KEYEVENTKEY_RIGHT', 1) then event_id = C.EVENT_PLAYER_ARROW_RIGHT_DOWN or 263
            elseif kkey == bjconst('bj_KEYEVENTKEY_DOWN', 2) then event_id = C.EVENT_PLAYER_ARROW_DOWN_DOWN or 265
            elseif kkey == bjconst('bj_KEYEVENTKEY_UP', 3) then event_id = C.EVENT_PLAYER_ARROW_UP_DOWN or 267
            end
        elseif ktype == bjconst('bj_KEYEVENTTYPE_RELEASE', 1) then
            if kkey == bjconst('bj_KEYEVENTKEY_LEFT', 0) then event_id = C.EVENT_PLAYER_ARROW_LEFT_UP or 262
            elseif kkey == bjconst('bj_KEYEVENTKEY_RIGHT', 1) then event_id = C.EVENT_PLAYER_ARROW_RIGHT_UP or 264
            elseif kkey == bjconst('bj_KEYEVENTKEY_DOWN', 2) then event_id = C.EVENT_PLAYER_ARROW_DOWN_UP or 266
            elseif kkey == bjconst('bj_KEYEVENTKEY_UP', 3) then event_id = C.EVENT_PLAYER_ARROW_UP_UP or 268
            end
        end
        if event_id == nil then return nil end
        return forward('TriggerRegisterPlayerEvent', trigger, player, event_id)
    end

    code.TriggerRegisterGameStateEventTimeOfDay = function(_, trig, limitop, limitval)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterGameStateEventTimeOfDay')
        return forward('TriggerRegisterGameStateEvent', trigger, GAME_STATE_TOD,
            H.integer(limitop, 'TriggerRegisterGameStateEventTimeOfDay'),
            H.real(limitval, 'TriggerRegisterGameStateEventTimeOfDay'))
    end

    code.TriggerRegisterDistanceBetweenUnits = function(_, trig, whichUnit, condition, range)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterDistanceBetweenUnits')
        local unit = H.handle(ctx, whichUnit, 'unit', 'TriggerRegisterDistanceBetweenUnits')
        return forward('TriggerRegisterUnitInRange', trigger, unit,
            H.real(range, 'TriggerRegisterDistanceBetweenUnits'), condition)
    end

    code.TriggerRegisterUnitInRangeSimple = function(_, trig, range, whichUnit)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterUnitInRangeSimple')
        local unit = H.handle(ctx, whichUnit, 'unit', 'TriggerRegisterUnitInRangeSimple')
        return forward('TriggerRegisterUnitInRange', trigger, unit,
            H.real(range, 'TriggerRegisterUnitInRangeSimple'), nil)
    end

    code.TriggerRegisterDialogEventBJ = function(_, trig, whichDialog)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterDialogEventBJ')
        local dialog = H.handle(ctx, whichDialog, 'dialog', 'TriggerRegisterDialogEventBJ')
        return forward('TriggerRegisterDialogEvent', trigger, dialog)
    end

    code.TriggerRegisterShowSkillEventBJ = function(_, trig)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterShowSkillEventBJ')
        return forward('TriggerRegisterGameEvent', trigger, C.EVENT_GAME_SHOW_SKILL or 9)
    end

    code.TriggerRegisterBuildSubmenuEventBJ = function(_, trig)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterBuildSubmenuEventBJ')
        return forward('TriggerRegisterGameEvent', trigger, C.EVENT_GAME_BUILD_SUBMENU or 10)
    end

    code.TriggerRegisterDestDeathInRegionEvent = function(_, trig, r)
        local trigger = H.handle(ctx, trig, 'trigger', 'TriggerRegisterDestDeathInRegionEvent')
        local rect = H.handle(ctx, r, 'rect', 'TriggerRegisterDestDeathInRegionEvent')
        bjset('bj_destInRegionDiesTrig', trigger)
        bjset('bj_destInRegionDiesCount', 0)
        forward('EnumDestructablesInRect', rect, nil, code.RegisterDestDeathInRegionEnum)
    end

    api:impls_table('jass.code', code)
    return code
end

return R
