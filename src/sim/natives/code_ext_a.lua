-- sim/natives/code_ext_a.lua — Blizzard.j（jass.code）补充实现 A（291 个）
--
-- 覆盖 logs/assign_code_a.txt 的 A 组 291 个缺失函数（AbortCinematicFadeBJ … MeleeStartingUnits）。
-- 设计原则与 bj.lua 一致：
--   * 能用 common 的优先转发（Blizzard.j 本身大量函数只是 common native 的薄包装）；
--   * 状态型对象（leaderboard / dialog / timerdialog / multiboard / fogmodifier /
--     image / ubersplat / weathereffect / sound）直接读写 common_ui.lua 建立的句柄状态，
--     不另造状态结构；
--   * bj_* 脚本全局与 bj.lua 一样直接放 _G（0 基数组、与真实 Blizzard.j 同名同义）；
--   * 不渲染、不播音：镜头 / 电影滤镜 / 界面只记录状态（与 common_* 的简化一致）。
--
-- 有意的简化与差异（逐条对应实现）：
--   * 镜头 / 电影：CinematicFade* 只设置 ctx.game.cine_filter 并按真实逻辑排计时器；
--     CinematicModeExBJ 改 fog / speed / mapflag / 随机种子等可观察状态，ShowInterface
--     等由 common 记录。AdjustCameraBoundsBJ 调 SetCameraBounds 之后会同步写
--     ctx.game.camera.bounds —— 因为 common_game.SetCameraBounds 目前是 no-op，
--     否则 GetCameraBound* 读不到调整结果。
--   * 界面 / 弹窗：CustomVictory* / CustomDefeat* / GameOverDialogBJ / MeleeDefeatDialogBJ
--     按真实流程创建 dialog / button / trigger 并注册动作；点击事件仍由测试用
--     ctx:fire_event('dialogevent', ...) 模拟（common_ui 的约定）。本地化字符串由
--     common.GetLocalizedString 原样返回 key；GetLocalizedHotkey 在 common 里返回字符串，
--     这里转成首字符的 ASCII 码（JASS 的 hotkey 是整数）。
--   * 声音 / 音乐：无音频输出，只改 common_ui 的 sound / music 状态与 bj_lastPlayed*。
--   * 电梯：ChangeElevatorWallBlocker 没有可枚举的 blocker 时按真实逻辑用
--     CreateDeadDestructable(bj_ELEVATOR_BLOCKER_CODE, ...) 新建，再走 Kill/RestoreLife。
--     NudgeObjectsInRect / NearbyElevatorExists 由 code_ext_b 提供（调用时解析）。
--   * Melee：结构计数不调用 common.GetPlayerStructureCount（当前恒返回 0），而是按
--     ctx:unit_type_info(type_id).structure（SLK isbldg）统计单位状态；关键建筑按 SLK
--     name（townhall / greathall / treeoflife / necropolis）统计（common.GetPlayerTypedUnitCount
--     对非 4CC 名称恒返回 0）。胜利 / 失败 / 暴露 / 残废计时器按 Blizzard.j 流程实现。
--     MeleeStartingUnits 只调用 B 组的 MeleeStartingUnits*（不真正创建兵）。
--   * 触发器队列：只实现 A 组的 InitQueuedTriggers / IsTriggerQueueEmptyBJ /
--     IsTriggerQueuedBJ 与全局初始化；入队 / 执行由 code_ext_b 的 QueuedTrigger* 完成。
--   * Load*HandleBJ：严格按 Blizzard.j 转发 common 的 LoadXxxHandle(table, missionKey, key)。
--     注意共享层现状：common_data 对复合句柄类型（textTag / timerDialog / multiboardItem /
--     defeatCondition / fogModifier / questItem）生成的 kind 是 camelCase，与句柄类型名
--     不一致，SaveXxxHandle 会报类型错误；TriggerAddAction 返回 true 而不是 triggeraction
--     句柄、TriggerRegister* 返回的也不是 event 句柄。这些属于 shared 既有问题，本模块不改。
--   * InitDNCSounds / InitNeutralBuildings / InitRescuableBehaviorBJ 等按真实流程创建
--     计时器 / 触发器并注册 B 组的动作回调（SetDNCSoundsDawn、StartStockUpdates 等）。
local H = require 'sim.check'

local R = {}

local function fourcc(text)
    text = tostring(text or '')
    if #text ~= 4 then return 0 end
    local a, b, c, d = text:byte(1, 4)
    return ((a * 256 + b) * 256 + c) * 256 + d
end

local function new_array(default, n)
    local t = {}
    for i = 0, n - 1 do t[i] = default end
    return t
end

function R.install(ctx, api)
    local code = {}
    local C = api.modules['jass.common'] or {}
    local B = api.modules['jass.code'] or {}

    -----------------------------------------------------------------------
    -- 通用工具
    -----------------------------------------------------------------------
    local function bjget(name)
        return rawget(_G, name)
    end
    local function bjset(name, value)
        rawset(_G, name, value)
        return value
    end

    --- 有效（未销毁）句柄才返回，否则 nil（真实 JASS 的 null 在 Lua 里就是 nil）
    local function valid(value)
        return value ~= nil and value ~= 0 and ctx.handle:is_valid(value)
    end
    local function get_last(name)
        local value = bjget(name)
        if valid(value) then return value end
        return nil
    end
    local function set_last(name, value)
        bjset(name, value)
        return value
    end

    --- 百分比（0..100，实数）→ 0..255 整数（真实 Blizzard.j 的 PercentTo255）
    local function pct255(v)
        return B.PercentTo255(v)
    end

    local function player_state(player, where)
        local proxy = H.handle(ctx, player, 'player', where)
        local st = ctx:player_state(proxy)
        if not st then error(where .. ': 无效玩家', 3) end
        return st, proxy
    end

    local function is_local_player(player)
        local lp = C.GetLocalPlayer()
        return lp ~= nil and player ~= nil and ctx.handle:id_of(lp) == ctx.handle:id_of(player)
    end

    local function new_force()
        return C.CreateForce()
    end
    --- 读取 force 的玩家索引列表（common_game 的 force 状态：0 基 list）
    local function force_indices(force, where)
        local st = H.state(ctx, force, 'force', where or 'force')
        local out = {}
        for i, index in ipairs(st.list or {}) do out[i] = index end
        return out
    end

    local function new_loc(x, y)
        return C.Location(x, y)
    end
    local function loc_xy(loc, where)
        local st = H.state(ctx, loc, 'location', where)
        return st.x, st.y
    end

    --- 单位组快照：不复用 common 内部结构，而是通过 ForGroup 枚举
    local function group_units(group)
        local out = {}
        if not valid(group) then return out end
        C.ForGroup(group, function()
            local u = C.GetEnumUnit()
            if u ~= nil then out[#out + 1] = u end
        end)
        return out
    end

    local function is_single_player()
        -- bj_isSinglePlayer 由 InitBlizzardGlobals 设置；若脚本没调 InitBlizzardGlobals，
        -- 第一次用到时按同样逻辑懒计算（每个 runtime 只算一次，之后尊重脚本写入）。
        local g = ctx.game
        if not g._code_a_single_player_ready then
            g._code_a_single_player_ready = true
            local count = 0
            for i = 0, B.bj_MAX_PLAYERS - 1 do
                local p = C.Player(i)
                if C.GetPlayerController(p) == C.MAP_CONTROL_USER
                    and C.GetPlayerSlotState(p) == C.PLAYER_SLOT_STATE_PLAYING then
                    count = count + 1
                end
            end
            bjset('bj_isSinglePlayer', count == 1)
        end
        return bjget('bj_isSinglePlayer') == true
    end

    --- 本地化热键：common.GetLocalizedHotkey 目前返回原字符串，DialogAddButton 需要整数
    local function localized_hotkey(key)
        local hk = C.GetLocalizedHotkey(key)
        local n = tonumber(hk)
        if n then return math.tointeger(n) or 0 end
        if type(hk) == 'string' and #hk > 0 then return hk:byte(1) end
        return 0
    end

    -----------------------------------------------------------------------
    -- 结构 / 建筑统计（Melee 用）
    --
    -- 注意：common_game.GetPlayerStructureCount 目前恒返回 0，
    -- common_game.GetPlayerTypedUnitCount 对 "townhall" 之类非 4CC 名字也恒返回 0。
    -- 为了让 Melee 的胜负/残废判定有意义，这里按单位状态的 type_info 统计：
    --   * 建筑：type_info.structure == true（SLK isbldg=1）或 state.structure / types；
    --   * 关键建筑：type_info.name 为 townhall / greathall / treeoflife / necropolis。
    -----------------------------------------------------------------------
    local KEY_STRUCTURE_NAMES = {
        townhall = true, greathall = true, treeoflife = true, necropolis = true,
    }

    local function unit_is_structure(unit)
        local rec = ctx.handle:rec_of(unit)
        if not rec or rec.destroyed or rec.type ~= 'unit' then return false end
        local st = rec.state
        local info = ctx:unit_type_info(st.type_id)
        if st.structure == true or info.structure == true or info.building == true then
            return true
        end
        if st.types and C.UNIT_TYPE_STRUCTURE and st.types[C.UNIT_TYPE_STRUCTURE] then return true end
        if info.types and C.UNIT_TYPE_STRUCTURE and info.types[C.UNIT_TYPE_STRUCTURE] then return true end
        return false
    end

    local function player_structure_count(player_proxy)
        local id = ctx.handle:id_of(player_proxy)
        local n = 0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if st.alive ~= false and st.owner and ctx.handle:id_of(st.owner) == id
                and unit_is_structure(unit) then
                n = n + 1
            end
        end
        return n
    end

    local function player_key_structure_count(player_proxy)
        local id = ctx.handle:id_of(player_proxy)
        local n = 0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if st.alive ~= false and st.owner and ctx.handle:id_of(st.owner) == id then
                local info = ctx:unit_type_info(st.type_id)
                local display_name = tostring(info.name or ''):lower()
                local internal_name = tostring(info.internal_name or ''):lower()
                if KEY_STRUCTURE_NAMES[internal_name] or KEY_STRUCTURE_NAMES[display_name] then
                    n = n + 1
                end
            end
        end
        return n
    end

    -----------------------------------------------------------------------
    -- 顶层 bj_* 全局初始化
    --
    -- true Blizzard.j 的 globals 块在脚本启动时初始化；api_db 里只有一部分以常量形式
    -- 存在（bj_useDawnDuskSounds 等），且 install_constants 不会覆盖已有非 nil 值，
    -- 所以这里在每次 boot（install）时把 A 模块用到的全局显式重置，避免多个 Runtime
    -- 互相污染。数组一律 0 基。
    -----------------------------------------------------------------------
    local MAXP = B.bj_MAX_PLAYERS or 12
    local MAXS = B.bj_MAX_PLAYER_SLOTS or 16
    local MAX_Q = B.bj_MAX_QUEUED_TRIGGERS or 100
    local MAX_ITEM_LEVEL = B.bj_MAX_ITEM_LEVEL or 10

    local function init_globals()
        bjset('bj_meleeDefeated', new_array(false, MAXP))
        bjset('bj_meleeVictoried', new_array(false, MAXP))
        bjset('bj_playerIsCrippled', new_array(false, MAXP))
        bjset('bj_playerIsExposed', new_array(false, MAXP))
        bjset('bj_crippledTimer', {})
        bjset('bj_crippledTimerWindows', {})
        bjset('bj_meleeTwinkedHeroes', new_array(0, MAXS))
        bjset('bj_ghoul', new_array(nil, MAXP))
        bjset('bj_slotControlUsed', new_array(false, MAXP))
        bjset('bj_slotControl', new_array(C.MAP_CONTROL_USER or 0, MAXP))
        bjset('bj_queuedExecTriggers', new_array(nil, MAX_Q))
        bjset('bj_queuedExecUseConds', new_array(false, MAX_Q))
        bjset('bj_stockAllowedPermanent', new_array(false, MAX_ITEM_LEVEL + 1))
        bjset('bj_stockAllowedCharged', new_array(false, MAX_ITEM_LEVEL + 1))
        bjset('bj_stockAllowedArtifact', new_array(false, MAX_ITEM_LEVEL + 1))
        bjset('bj_randDistID', {})
        bjset('bj_randDistChance', {})

        -- 常驻对象（真实 globals 块里在加载时 CreateGroup / CreateTimer）
        if not valid(bjget 'bj_suspendDecayFleshGroup') then
            bjset('bj_suspendDecayFleshGroup', C.CreateGroup())
        end
        if not valid(bjget 'bj_suspendDecayBoneGroup') then
            bjset('bj_suspendDecayBoneGroup', C.CreateGroup())
        end
        if not valid(bjget 'bj_delayedSuspendDecayTimer') then
            bjset('bj_delayedSuspendDecayTimer', C.CreateTimer())
        end
        if not valid(bjget 'bj_volumeGroupsTimer') then
            bjset('bj_volumeGroupsTimer', C.CreateTimer())
        end
        if not valid(bjget 'bj_queuedExecTimeoutTimer') then
            bjset('bj_queuedExecTimeoutTimer', C.CreateTimer())
        end

        -- force presets：bj_FORCE_PLAYER[i] 只含 Player(i)；bj_FORCE_ALL_PLAYERS 为全部槽位
        local forces = {}
        for i = 0, MAXS - 1 do
            forces[i] = ctx.handle:create('force', { list = { i }, set = { [i] = true } })
        end
        bjset('bj_FORCE_PLAYER', forces)
        if not valid(bjget 'bj_FORCE_ALL_PLAYERS') then
            local all = new_force()
            for i = 0, MAXS - 1 do
                local st = H.state(ctx, all, 'force', 'init_globals')
                if not st.set[i] then
                    st.set[i] = true
                    st.list[#st.list + 1] = i
                end
            end
            bjset('bj_FORCE_ALL_PLAYERS', all)
        end

        -- 标量默认值（与 Blizzard.j globals 块一致）
        bjset('bj_slotControlReady', false)
        bjset('bj_gameStarted', false)
        bjset('bj_gameStartedTimer', nil)
        bjset('bj_useDawnDuskSounds', true)
        bjset('bj_meleeGameOver', false)
        bjset('bj_meleeGrantHeroItems', false)
        bjset('bj_finishSoonAllExposed', false)
        bjset('bj_finishSoonTimerDialog', nil)
        bjset('bj_meleeNearestMine', nil)
        bjset('bj_meleeNearestMineDist', -1.0)
        bjset('bj_meleeNearestMineToLoc', nil)
        bjset('bj_cineModeAlreadyIn', false)
        bjset('bj_cineModePriorSpeed', C.MAP_SPEED_NORMAL or 2)
        bjset('bj_cineModePriorFogSetting', false)
        bjset('bj_cineModePriorMaskSetting', false)
        bjset('bj_cineModePriorDawnDusk', false)
        bjset('bj_cineModeSavedSeed', 0)
        bjset('bj_cineFadeFinishTimer', nil)
        bjset('bj_cineFadeContinueTimer', nil)
        bjset('bj_cineFadeContinueRed', 0.0)
        bjset('bj_cineFadeContinueGreen', 0.0)
        bjset('bj_cineFadeContinueBlue', 0.0)
        bjset('bj_cineFadeContinueTrans', 0.0)
        bjset('bj_cineFadeContinueDuration', 0.0)
        bjset('bj_cineFadeContinueTex', '')
        bjset('bj_cineSceneLastSound', nil)
        bjset('bj_queuedExecTotal', 0)
        bjset('bj_queuedExecTimeout', nil)
        bjset('bj_groupCountUnits', 0)
        bjset('bj_forceCountPlayers', 0)
        bjset('bj_groupEnumTypeId', 0)
        bjset('bj_groupEnumOwningPlayer', nil)
        bjset('bj_groupAddGroupDest', nil)
        bjset('bj_groupRemoveGroupDest', nil)
        bjset('bj_groupRandomConsidered', 0)
        bjset('bj_groupRandomCurrentPick', nil)
        bjset('bj_groupLastCreatedDest', nil)
        bjset('bj_randomSubGroupGroup', nil)
        bjset('bj_randomSubGroupWant', 0)
        bjset('bj_randomSubGroupTotal', 0)
        bjset('bj_randomSubGroupChance', 0.0)
        bjset('bj_elevatorWallBlocker', nil)
        bjset('bj_elevatorNeighbor', nil)
        bjset('bj_forceRandomConsidered', 0)
        bjset('bj_forceRandomCurrentPick', nil)
        bjset('bj_makeUnitRescuableUnit', nil)
        bjset('bj_makeUnitRescuableFlag', true)
        bjset('bj_enumDestructableCenter', nil)
        bjset('bj_enumDestructableRadius', 0.0)
        bjset('bj_isUnitGroupDeadResult', true)
        bjset('bj_isUnitGroupEmptyResult', true)
        bjset('bj_isUnitGroupInRectResult', true)
        bjset('bj_isUnitGroupInRectRect', nil)
        bjset('bj_changeLevelShowScores', false)
        bjset('bj_changeLevelMapName', nil)
        bjset('bj_livingPlayerUnitsTypeId', 0)
        bjset('bj_lastHauntedGoldMine', nil)
        bjset('bj_lastReplacedUnit', nil)
        bjset('bj_lastLoadedUnit', nil)
        bjset('bj_lastTransmissionDuration', 0.0)
        bjset('bj_lastCreatedButton', nil)
        bjset('bj_lastCreatedFogModifier', nil)
        bjset('bj_lastCreatedImage', nil)
        bjset('bj_lastCreatedLeaderboard', nil)
        bjset('bj_lastCreatedMultiboard', nil)
        bjset('bj_lastCreatedTimerDialog', nil)
        bjset('bj_lastCreatedUbersplat', nil)
        bjset('bj_lastCreatedWeatherEffect', nil)
        bjset('bj_lastCreatedUnit', nil)
        bjset('bj_lastPlayedSound', nil)
        bjset('bj_lastPlayedMusic', '')
        bjset('bj_lastCreatedTerrainDeformation', nil)
        bjset('bj_lastCreatedItem', nil)
        bjset('bj_lastCreatedEffect', nil)
        bjset('bj_lastCreatedDestructable', nil)
        bjset('bj_lastCreatedLightning', nil)
        bjset('bj_lastCreatedTextTag', nil)
        bjset('bj_lastCreatedQuest', nil)
        bjset('bj_lastCreatedQuestItem', nil)
        bjset('bj_lastCreatedDefeatCondition', nil)
        bjset('bj_lastCreatedGameCache', nil)
        bjset('bj_lastCreatedHashtable', nil)
        bjset('bj_lastStartedTimer', nil)
        -- 版本相关：1.27 默认 TFT → bj_MELEE_MAX_TWINKED_HEROES = V1
        bjset('bj_MELEE_MAX_TWINKED_HEROES', B.bj_MELEE_MAX_TWINKED_HEROES_V1 or 1)
        -- filter 句柄先清空，由 InitBlizzardGlobals / ensure_filters 按需创建
        bjset('filterIssueHauntOrderAtLocBJ', nil)
        bjset('filterEnumDestructablesInCircleBJ', nil)
        bjset('filterGetUnitsInRectOfPlayer', nil)
        bjset('filterGetUnitsOfTypeIdAll', nil)
        bjset('filterGetUnitsOfPlayerAndTypeId', nil)
        bjset('filterMeleeTrainedUnitIsHeroBJ', nil)
        bjset('filterLivingPlayerUnitsOfTypeId', nil)
        -- 对话 / 胜利失败相关的声音也由 InitBlizzardGlobals 创建；这里清空旧 runtime 句柄
        bjset('bj_rescueSound', nil)
        bjset('bj_questDiscoveredSound', nil)
        bjset('bj_questUpdatedSound', nil)
        bjset('bj_questCompletedSound', nil)
        bjset('bj_questFailedSound', nil)
        bjset('bj_questHintSound', nil)
        bjset('bj_questSecretSound', nil)
        bjset('bj_questItemAcquiredSound', nil)
        bjset('bj_questWarningSound', nil)
        bjset('bj_victoryDialogSound', nil)
        bjset('bj_defeatDialogSound', nil)
        bjset('bj_dawnSound', nil)
        bjset('bj_duskSound', nil)
        bjset('bj_dncSoundsDawn', nil)
        bjset('bj_dncSoundsDusk', nil)
        bjset('bj_dncSoundsDay', nil)
        bjset('bj_dncSoundsNight', nil)
        bjset('bj_stockItemPurchased', nil)
        bjset('bj_stockUpdateTimer', nil)
        bjset('bj_delayedSuspendDecayTrig', nil)
        bjset('bj_rescueUnitBehavior', nil)
    end

    init_globals()

    -----------------------------------------------------------------------
    -- filter / boolexpr 懒创建（InitBlizzardGlobals 也会调用）
    -----------------------------------------------------------------------
    local filters_ready = false
    local function ensure_filters()
        if filters_ready then return end
        filters_ready = true
        bjset('filterIssueHauntOrderAtLocBJ',
            C.Filter(function() return code.IssueHauntOrderAtLocBJFilter(ctx) end))
        bjset('filterEnumDestructablesInCircleBJ',
            C.Filter(function() return code.EnumDestructablesInCircleBJFilter(ctx) end))
        bjset('filterGetUnitsInRectOfPlayer',
            C.Filter(function() return code.GetUnitsInRectOfPlayerFilter(ctx) end))
        bjset('filterGetUnitsOfTypeIdAll',
            C.Filter(function() return code.GetUnitsOfTypeIdAllFilter(ctx) end))
        bjset('filterGetUnitsOfPlayerAndTypeId',
            C.Filter(function() return code.GetUnitsOfPlayerAndTypeIdFilter(ctx) end))
        bjset('filterLivingPlayerUnitsOfTypeId',
            C.Filter(function() return code.LivingPlayerUnitsOfTypeIdFilter(ctx) end))
        if not valid(bjget 'filterMeleeTrainedUnitIsHeroBJ') then
            bjset('filterMeleeTrainedUnitIsHeroBJ',
                C.Filter(function()
                    local fn = api:impl_of('jass.code', 'MeleeTrainedUnitIsHeroBJFilter')
                    if fn then return fn(ctx) end
                    return false
                end))
        end
    end

    -----------------------------------------------------------------------
    -- 一、镜头
    -----------------------------------------------------------------------
    local function camera_state()
        local cam = ctx.game.camera
        if not cam then
            cam = {
                x = 0.0, y = 0.0, z = 0.0,
                distance = 1650.0, far_z = 5000.0, aoa = 304.0, fov = 70.0,
                roll = 0.0, rotation = 90.0, fields = {},
                bounds = { -16384.0, -16384.0, 16384.0, 16384.0 },
            }
            ctx.game.camera = cam
        end
        cam.fields = cam.fields or {}
        cam.bounds = cam.bounds or { -16384.0, -16384.0, 16384.0, 16384.0 }
        return cam
    end

    code.AdjustCameraBoundsBJ = function(_, adjust_method, dx_west, dx_east, dy_north, dy_south)
        local method = H.integer(adjust_method, 'AdjustCameraBoundsBJ')
        local scale
        if method == B.bj_CAMERABOUNDS_ADJUST_ADD then
            scale = 1.0
        elseif method == B.bj_CAMERABOUNDS_ADJUST_SUB then
            scale = -1.0
        else
            return
        end
        local minx = C.GetCameraBoundMinX()
        local maxx = C.GetCameraBoundMaxX()
        local miny = C.GetCameraBoundMinY()
        local maxy = C.GetCameraBoundMaxY()
        local w = H.real(dx_west, 'AdjustCameraBoundsBJ')
        local e = H.real(dx_east, 'AdjustCameraBoundsBJ')
        local n = H.real(dy_north, 'AdjustCameraBoundsBJ')
        local s = H.real(dy_south, 'AdjustCameraBoundsBJ')
        minx = minx - scale * w
        maxx = maxx + scale * e
        miny = miny - scale * s
        maxy = maxy + scale * n
        if maxx < minx then
            minx = (minx + maxx) * 0.5
            maxx = minx
        end
        if maxy < miny then
            miny = (miny + maxy) * 0.5
            maxy = miny
        end
        C.SetCameraBounds(minx, miny, minx, maxy, maxx, maxy, maxx, miny)
        -- common_game.SetCameraBounds 目前为 no-op：同步记录边界，保证 GetCameraBound* 一致
        local cam = camera_state()
        cam.bounds[1], cam.bounds[2], cam.bounds[3], cam.bounds[4] = minx, miny, maxx, maxy
    end

    code.AdjustCameraBoundsForPlayerBJ = function(_, adjust_method, which_player,
                                                   dx_west, dx_east, dy_north, dy_south)
        if is_local_player(which_player) then
            code.AdjustCameraBoundsBJ(ctx, adjust_method, dx_west, dx_east, dy_north, dy_south)
        end
    end

    code.CameraSetSourceNoiseForPlayer = function(_, which_player, magnitude, velocity)
        if is_local_player(which_player) then
            C.CameraSetSourceNoise(magnitude, velocity)
        end
    end

    code.CameraSetTargetNoiseForPlayer = function(_, which_player, magnitude, velocity)
        if is_local_player(which_player) then
            C.CameraSetTargetNoise(magnitude, velocity)
        end
    end

    code.CameraClearNoiseForPlayer = function(_, which_player)
        if is_local_player(which_player) then
            C.CameraSetSourceNoise(0.0, 0.0)
            C.CameraSetTargetNoise(0.0, 0.0)
        end
    end

    -- CameraSetEQNoiseForPlayer：地震噪声，richter 夹在 [2, 5] 之间换算成 10^richter
    code.CameraSetEQNoiseForPlayer = function(_, which_player, magnitude)
        local mag = H.real(magnitude, 'CameraSetEQNoiseForPlayer')
        local richter = mag
        if richter > 5.0 then richter = 5.0 end
        if richter < 2.0 then richter = 2.0 end
        if is_local_player(which_player) then
            local velocity = mag * (10.0 ^ richter)
            C.CameraSetTargetNoiseEx(mag * 2.0, velocity, true)
            C.CameraSetSourceNoiseEx(mag * 2.0, velocity, true)
        end
    end

    code.CameraSetSmoothingFactorBJ = function(_, factor)
        local f = H.real(factor, 'CameraSetSmoothingFactorBJ')
        C.CameraSetSmoothingFactor(f)
        camera_state().smoothing_factor = f
    end

    code.CameraResetSmoothingFactorBJ = function()
        C.CameraSetSmoothingFactor(0.0)
        camera_state().smoothing_factor = 0.0
    end

    code.CameraSetupApplyForPlayer = function(_, do_pan, which_setup, which_player, duration)
        if is_local_player(which_player) then
            C.CameraSetupApplyForceDuration(which_setup, H.boolean(do_pan, 'CameraSetupApplyForPlayer'),
                H.real(duration, 'CameraSetupApplyForPlayer'))
            -- common 的 CameraSetupApply 只搬目标位置；这里把字段也补上，语义更接近真实
            local st = H.state(ctx, which_setup, 'camerasetup', 'CameraSetupApplyForPlayer')
            local cam = camera_state()
            for field, value in pairs(st.fields or {}) do cam.fields[field] = value end
            if cam.fields[C.CAMERA_FIELD_TARGET_DISTANCE] == nil and st.fields then end
        end
    end

    code.CameraSetupGetFieldSwap = function(_, which_field, which_setup)
        return C.CameraSetupGetField(which_setup, which_field)
    end

    -- GetCurrentCameraSetup：把当前镜头字段快照到一个新的 camerasetup
    code.GetCurrentCameraSetup = function()
        local setup = C.CreateCameraSetup()
        local duration = 0.0
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_TARGET_DISTANCE,
            C.GetCameraField(C.CAMERA_FIELD_TARGET_DISTANCE), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_FARZ,
            C.GetCameraField(C.CAMERA_FIELD_FARZ), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_ZOFFSET,
            C.GetCameraField(C.CAMERA_FIELD_ZOFFSET), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_ANGLE_OF_ATTACK,
            (B.bj_RADTODEG or 57.2957795) * C.GetCameraField(C.CAMERA_FIELD_ANGLE_OF_ATTACK), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_FIELD_OF_VIEW,
            (B.bj_RADTODEG or 57.2957795) * C.GetCameraField(C.CAMERA_FIELD_FIELD_OF_VIEW), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_ROLL,
            (B.bj_RADTODEG or 57.2957795) * C.GetCameraField(C.CAMERA_FIELD_ROLL), duration)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_ROTATION,
            (B.bj_RADTODEG or 57.2957795) * C.GetCameraField(C.CAMERA_FIELD_ROTATION), duration)
        C.CameraSetupSetDestPosition(setup, C.GetCameraTargetPositionX(),
            C.GetCameraTargetPositionY(), duration)
        return setup
    end

    -----------------------------------------------------------------------
    -- 二、电影滤镜 / 电影模式
    -----------------------------------------------------------------------
    code.AbortCinematicFadeBJ = function()
        local cont = bjget 'bj_cineFadeContinueTimer'
        if valid(cont) then C.DestroyTimer(cont) end
        bjset('bj_cineFadeContinueTimer', nil)
        local fin = bjget 'bj_cineFadeFinishTimer'
        if valid(fin) then C.DestroyTimer(fin) end
        bjset('bj_cineFadeFinishTimer', nil)
    end

    code.CinematicFadeCommonBJ = function(_, red, green, blue, duration, tex, start_trans, end_trans)
        local r = H.real(red, 'CinematicFadeCommonBJ')
        local g = H.real(green, 'CinematicFadeCommonBJ')
        local b = H.real(blue, 'CinematicFadeCommonBJ')
        local dur = H.real(duration, 'CinematicFadeCommonBJ')
        local texture = H.string(tex, 'CinematicFadeCommonBJ')
        local start_t = H.real(start_trans, 'CinematicFadeCommonBJ')
        local end_t = H.real(end_trans, 'CinematicFadeCommonBJ')
        if dur == 0.0 then start_t = end_t end
        C.EnableUserUI(false)
        C.SetCineFilterTexture(texture)
        C.SetCineFilterBlendMode(C.BLEND_MODE_BLEND or 2)
        C.SetCineFilterTexMapFlags(C.TEXMAP_FLAG_NONE or 0)
        C.SetCineFilterStartUV(0.0, 0.0, 1.0, 1.0)
        C.SetCineFilterEndUV(0.0, 0.0, 1.0, 1.0)
        C.SetCineFilterStartColor(pct255(r), pct255(g), pct255(b), pct255(100.0 - start_t))
        C.SetCineFilterEndColor(pct255(r), pct255(g), pct255(b), pct255(100.0 - end_t))
        C.SetCineFilterDuration(dur)
        C.DisplayCineFilter(true)
    end

    code.FinishCinematicFadeAfterBJ = function(_, duration)
        local timer = C.CreateTimer()
        bjset('bj_cineFadeFinishTimer', timer)
        C.TimerStart(timer, H.real(duration, 'FinishCinematicFadeAfterBJ'), false,
            function() code.FinishCinematicFadeBJ(ctx) end)
    end

    code.FinishCinematicFadeBJ = function()
        local timer = bjget 'bj_cineFadeFinishTimer'
        if valid(timer) then C.DestroyTimer(timer) end
        bjset('bj_cineFadeFinishTimer', nil)
        C.DisplayCineFilter(false)
        C.EnableUserUI(true)
    end

    code.ContinueCinematicFadeAfterBJ = function(_, duration, red, green, blue, trans, tex)
        bjset('bj_cineFadeContinueRed', H.real(red, 'ContinueCinematicFadeAfterBJ'))
        bjset('bj_cineFadeContinueGreen', H.real(green, 'ContinueCinematicFadeAfterBJ'))
        bjset('bj_cineFadeContinueBlue', H.real(blue, 'ContinueCinematicFadeAfterBJ'))
        bjset('bj_cineFadeContinueTrans', H.real(trans, 'ContinueCinematicFadeAfterBJ'))
        bjset('bj_cineFadeContinueDuration', H.real(duration, 'ContinueCinematicFadeAfterBJ'))
        bjset('bj_cineFadeContinueTex', H.string(tex, 'ContinueCinematicFadeAfterBJ'))
        local timer = C.CreateTimer()
        bjset('bj_cineFadeContinueTimer', timer)
        C.TimerStart(timer, bjget 'bj_cineFadeContinueDuration', false,
            function() code.ContinueCinematicFadeBJ(ctx) end)
    end

    code.ContinueCinematicFadeBJ = function()
        local timer = bjget 'bj_cineFadeContinueTimer'
        if valid(timer) then C.DestroyTimer(timer) end
        bjset('bj_cineFadeContinueTimer', nil)
        code.CinematicFadeCommonBJ(ctx,
            bjget 'bj_cineFadeContinueRed' or 0.0,
            bjget 'bj_cineFadeContinueGreen' or 0.0,
            bjget 'bj_cineFadeContinueBlue' or 0.0,
            bjget 'bj_cineFadeContinueDuration' or 0.0,
            bjget 'bj_cineFadeContinueTex' or '',
            bjget 'bj_cineFadeContinueTrans' or 0.0,
            100.0)
    end

    code.CinematicFadeBJ = function(_, fadetype, duration, tex, red, green, blue, trans)
        local ftype = H.integer(fadetype, 'CinematicFadeBJ')
        local dur = H.real(duration, 'CinematicFadeBJ')
        local texture = H.string(tex, 'CinematicFadeBJ')
        local r = H.real(red, 'CinematicFadeBJ')
        local g = H.real(green, 'CinematicFadeBJ')
        local b = H.real(blue, 'CinematicFadeBJ')
        local t = H.real(trans, 'CinematicFadeBJ')
        if ftype == B.bj_CINEFADETYPE_FADEOUT then
            code.AbortCinematicFadeBJ(ctx)
            code.CinematicFadeCommonBJ(ctx, r, g, b, dur, texture, 100.0, t)
        elseif ftype == B.bj_CINEFADETYPE_FADEIN then
            code.AbortCinematicFadeBJ(ctx)
            code.CinematicFadeCommonBJ(ctx, r, g, b, dur, texture, t, 100.0)
            code.FinishCinematicFadeAfterBJ(ctx, dur)
        elseif ftype == B.bj_CINEFADETYPE_FADEOUTIN then
            if dur > 0.0 then
                code.AbortCinematicFadeBJ(ctx)
                code.CinematicFadeCommonBJ(ctx, r, g, b, dur * 0.5, texture, 100.0, t)
                code.ContinueCinematicFadeAfterBJ(ctx, dur * 0.5, r, g, b, t, texture)
                code.FinishCinematicFadeAfterBJ(ctx, dur)
            end
        end
    end

    code.CinematicFilterGenericBJ = function(_, duration, bmode, tex,
                                              red0, green0, blue0, trans0,
                                              red1, green1, blue1, trans1)
        local dur = H.real(duration, 'CinematicFilterGenericBJ')
        local mode = H.integer(bmode, 'CinematicFilterGenericBJ')
        local texture = H.string(tex, 'CinematicFilterGenericBJ')
        local r0, g0, b0, t0 = H.real(red0, 'CinematicFilterGenericBJ'), H.real(green0, 'CinematicFilterGenericBJ'),
            H.real(blue0, 'CinematicFilterGenericBJ'), H.real(trans0, 'CinematicFilterGenericBJ')
        local r1, g1, b1, t1 = H.real(red1, 'CinematicFilterGenericBJ'), H.real(green1, 'CinematicFilterGenericBJ'),
            H.real(blue1, 'CinematicFilterGenericBJ'), H.real(trans1, 'CinematicFilterGenericBJ')
        code.AbortCinematicFadeBJ(ctx)
        C.SetCineFilterTexture(texture)
        C.SetCineFilterBlendMode(mode)
        C.SetCineFilterTexMapFlags(C.TEXMAP_FLAG_NONE or 0)
        C.SetCineFilterStartUV(0.0, 0.0, 1.0, 1.0)
        C.SetCineFilterEndUV(0.0, 0.0, 1.0, 1.0)
        C.SetCineFilterStartColor(pct255(r0), pct255(g0), pct255(b0), pct255(100.0 - t0))
        C.SetCineFilterEndColor(pct255(r1), pct255(g1), pct255(b1), pct255(100.0 - t1))
        C.SetCineFilterDuration(dur)
        C.DisplayCineFilter(true)
    end

    code.DisplayCineFilterBJ = function(_, flag)
        C.DisplayCineFilter(H.boolean(flag, 'DisplayCineFilterBJ'))
    end

    code.EnableDawnDusk = function(_, flag)
        bjset('bj_useDawnDuskSounds', H.boolean(flag, 'EnableDawnDusk'))
    end

    code.IsDawnDuskEnabled = function()
        return bjget 'bj_useDawnDuskSounds' == true
    end

    code.CinematicModeBJ = function(_, cine_mode, for_force)
        code.CinematicModeExBJ(ctx, cine_mode, for_force, B.bj_CINEMODE_INTERFACEFADE or 0.5)
    end

    code.CinematicModeExBJ = function(_, cine_mode, for_force, interface_fade_time)
        local mode = H.boolean(cine_mode, 'CinematicModeExBJ')
        local fade = H.real(interface_fade_time, 'CinematicModeExBJ')
        if not bjget 'bj_gameStarted' then fade = 0.0 end
        local in_force = C.IsPlayerInForce(C.GetLocalPlayer(), for_force)
        if mode then
            if not bjget 'bj_cineModeAlreadyIn' then
                bjset('bj_cineModeAlreadyIn', true)
                bjset('bj_cineModePriorSpeed', C.GetGameSpeed())
                bjset('bj_cineModePriorFogSetting', C.IsFogEnabled())
                bjset('bj_cineModePriorMaskSetting', C.IsFogMaskEnabled())
                bjset('bj_cineModePriorDawnDusk', code.IsDawnDuskEnabled(ctx))
                bjset('bj_cineModeSavedSeed', C.GetRandomInt(0, 1000000))
            end
            if in_force then
                C.ClearTextMessages()
                C.ShowInterface(false, fade)
                C.EnableUserControl(false)
                C.EnableOcclusion(false)
                B.SetCineModeVolumeGroupsBJ()
            end
            C.SetGameSpeed(B.bj_CINEMODE_GAMESPEED or 2)
            C.SetMapFlag(C.MAP_LOCK_SPEED or 16384, true)
            C.FogMaskEnable(false)
            C.FogEnable(false)
            C.EnableWorldFogBoundary(false)
            code.EnableDawnDusk(ctx, false)
            C.SetRandomSeed(0)
        else
            bjset('bj_cineModeAlreadyIn', false)
            if in_force then
                C.ShowInterface(true, fade)
                C.EnableUserControl(true)
                C.EnableOcclusion(true)
                C.VolumeGroupReset()
                C.EndThematicMusic()
                code.CameraResetSmoothingFactorBJ(ctx)
            end
            C.SetMapFlag(C.MAP_LOCK_SPEED or 16384, false)
            C.SetGameSpeed(bjget 'bj_cineModePriorSpeed' or C.MAP_SPEED_NORMAL or 2)
            C.FogMaskEnable(bjget 'bj_cineModePriorMaskSetting' == true)
            C.FogEnable(bjget 'bj_cineModePriorFogSetting' == true)
            C.EnableWorldFogBoundary(true)
            code.EnableDawnDusk(ctx, bjget 'bj_cineModePriorDawnDusk' == true)
            C.SetRandomSeed(bjget 'bj_cineModeSavedSeed' or 0)
        end
    end

    code.EnableOcclusionBJ = function(_, enable, f)
        if C.IsPlayerInForce(C.GetLocalPlayer(), f) then
            C.EnableOcclusion(H.boolean(enable, 'EnableOcclusionBJ'))
        end
    end

    code.EnableWorldFogBoundaryBJ = function(_, enable, f)
        if C.IsPlayerInForce(C.GetLocalPlayer(), f) then
            C.EnableWorldFogBoundary(H.boolean(enable, 'EnableWorldFogBoundaryBJ'))
        end
    end

    code.FogEnableOff = function() C.FogEnable(false) end
    code.FogEnableOn = function() C.FogEnable(true) end
    code.FogMaskEnableOff = function() C.FogMaskEnable(false) end
    code.FogMaskEnableOn = function() C.FogMaskEnable(true) end

    code.ForceCinematicSubtitlesBJ = function(_, flag)
        C.ForceCinematicSubtitles(H.boolean(flag, 'ForceCinematicSubtitlesBJ'))
    end

    code.ClearMapMusicBJ = function() C.ClearMapMusic() end
    code.EndThematicMusicBJ = function() C.EndThematicMusic() end

    -----------------------------------------------------------------------
    -- 三、声音 / 音乐 / 传话
    -----------------------------------------------------------------------
    code.AttachSoundToUnitBJ = function(_, sound_handle, which_unit)
        C.AttachSoundToUnit(sound_handle, which_unit)
    end

    code.KillSoundWhenDoneBJ = function(_, sound_handle)
        C.KillSoundWhenDone(sound_handle)
    end

    code.GetLastPlayedSound = function()
        return get_last 'bj_lastPlayedSound'
    end

    code.GetLastPlayedMusic = function()
        local value = bjget 'bj_lastPlayedMusic'
        if value == nil then return '' end
        return value
    end

    code.GetSoundDurationBJ = function(_, sound_handle)
        if sound_handle == nil or sound_handle == 0 then
            return B.bj_NOTHING_SOUND_DURATION or 5.0
        end
        return C.GetSoundDuration(sound_handle) * 0.001
    end

    code.GetSoundFileDurationBJ = function(_, music_file_name)
        return C.GetSoundFileDuration(music_file_name) * 0.001
    end

    code.GetSoundIsPlayingBJ = function(_, sound_handle)
        return C.GetSoundIsLoading(sound_handle) or C.GetSoundIsPlaying(sound_handle)
    end

    code.GetTransmissionDuration = function(_, sound_handle, time_type, time_val)
        local tt = H.integer(time_type, 'GetTransmissionDuration')
        local tv = H.real(time_val, 'GetTransmissionDuration')
        local duration
        if tt == B.bj_TIMETYPE_ADD then
            duration = code.GetSoundDurationBJ(ctx, sound_handle) + tv
        elseif tt == B.bj_TIMETYPE_SET then
            duration = tv
        elseif tt == B.bj_TIMETYPE_SUB then
            duration = code.GetSoundDurationBJ(ctx, sound_handle) - tv
        else
            duration = code.GetSoundDurationBJ(ctx, sound_handle)
        end
        if duration < 0.0 then duration = 0.0 end
        return duration
    end

    code.GetLastTransmissionDurationBJ = function()
        return bjget 'bj_lastTransmissionDuration' or 0.0
    end

    code.DoTransmissionBasicsXYBJ = function(_, unit_id, color, x, y, sound_handle,
                                              unit_name, message, duration)
        local uid = H.integer(unit_id, 'DoTransmissionBasicsXYBJ')
        local dur = H.real(duration, 'DoTransmissionBasicsXYBJ')
        local fn = api:impl_of('jass.code', 'SetCinematicSceneBJ')
        if fn then
            fn(ctx, sound_handle, uid, color, unit_name, message,
                dur + (B.bj_TRANSMISSION_PORT_HANGTIME or 1.5), dur)
        end
        if uid ~= 0 then
            C.PingMinimap(H.real(x, 'DoTransmissionBasicsXYBJ'), H.real(y, 'DoTransmissionBasicsXYBJ'),
                B.bj_TRANSMISSION_PING_TIME or 1.0)
        end
    end

    code.CancelCineSceneBJ = function()
        local sound = bjget 'bj_cineSceneLastSound'
        local stop = api:impl_of('jass.code', 'StopSoundBJ')
        if stop and valid(sound) then stop(ctx, sound, true) end
        C.EndCinematicScene()
    end

    -----------------------------------------------------------------------
    -- 四、对话框 / 胜利失败 / 游戏结束
    -----------------------------------------------------------------------
    -- 给 dialog 添加一个按钮，并按 Blizzard.j 的方式把「按钮事件 -> 触发器 -> 动作」接好。
    -- 点击模拟沿用 common_ui 的约定：
    --   ctx:fire_event('dialogevent', ctx.handle:id_of(dialog),
    --                  { button = btn, dialog = dialog, player = player })
    local function add_dialog_action(dialog, label, hotkey, action, quit, score_screen)
        local button
        if quit then
            button = C.DialogAddQuitButton(dialog, score_screen == true, label, hotkey)
        else
            button = C.DialogAddButton(dialog, label, hotkey)
        end
        local trig = C.CreateTrigger()
        C.TriggerRegisterDialogButtonEvent(trig, button)
        if action then
            C.TriggerAddAction(trig, function() action() end)
        end
        return button
    end

    local function start_dialog_sound(which_player, global_name)
        local sound = bjget(global_name)
        if valid(sound) then
            B.StartSoundForPlayerBJ(which_player, sound)
        end
    end

    local function volume_group_ui(which_player)
        B.VolumeGroupSetVolumeForPlayerBJ(which_player, C.SOUND_VOLUMEGROUP_UI or 4, 1.0)
    end

    code.AllowVictoryDefeat = function(_, game_result)
        local result = H.integer(game_result, 'AllowVictoryDefeat')
        if result == C.PLAYER_GAME_RESULT_VICTORY then
            return not C.IsNoVictoryCheat()
        end
        if result == C.PLAYER_GAME_RESULT_DEFEAT then
            return not C.IsNoDefeatCheat()
        end
        if result == C.PLAYER_GAME_RESULT_NEUTRAL then
            return (not C.IsNoVictoryCheat()) and (not C.IsNoDefeatCheat())
        end
        return true
    end

    code.DialogAddButtonBJ = function(_, which_dialog, button_text)
        local button = C.DialogAddButton(which_dialog, H.string(button_text, 'DialogAddButtonBJ'), 0)
        bjset('bj_lastCreatedButton', button)
        return button
    end

    code.DialogAddButtonWithHotkeyBJ = function(_, which_dialog, button_text, hotkey)
        local button = C.DialogAddButton(which_dialog, H.string(button_text, 'DialogAddButtonWithHotkeyBJ'),
            H.integer(hotkey, 'DialogAddButtonWithHotkeyBJ'))
        bjset('bj_lastCreatedButton', button)
        return button
    end

    code.DialogClearBJ = function(_, which_dialog)
        C.DialogClear(which_dialog)
    end

    code.DialogDisplayBJ = function(_, flag, which_dialog, which_player)
        C.DialogDisplay(which_player, which_dialog, H.boolean(flag, 'DialogDisplayBJ'))
    end

    code.DialogSetMessageBJ = function(_, which_dialog, message)
        C.DialogSetMessage(which_dialog, H.string(message, 'DialogSetMessageBJ'))
    end

    code.GetLastCreatedButtonBJ = function()
        return get_last 'bj_lastCreatedButton'
    end

    code.GetClickedButtonBJ = function()
        return C.GetClickedButton()
    end

    code.GetClickedDialogBJ = function()
        return C.GetClickedDialog()
    end

    code.CustomDefeatBJ = function(_, which_player, message)
        local player = H.handle(ctx, which_player, 'player', 'CustomDefeatBJ')
        if code.AllowVictoryDefeat(ctx, C.PLAYER_GAME_RESULT_DEFEAT) then
            C.RemovePlayer(player, C.PLAYER_GAME_RESULT_DEFEAT)
            if not is_single_player() then
                C.DisplayTimedTextFromPlayer(player, 0.0, 0.0, 60.0,
                    C.GetLocalizedString('PLAYER_DEFEATED'))
            end
            if C.GetPlayerController(player) == C.MAP_CONTROL_USER then
                code.CustomDefeatDialogBJ(ctx, player, message)
            end
        end
    end

    code.CustomDefeatDialogBJ = function(_, which_player, message)
        local player = H.handle(ctx, which_player, 'player', 'CustomDefeatDialogBJ')
        local text = H.string(message, 'CustomDefeatDialogBJ')
        local d = C.DialogCreate()
        C.DialogSetMessage(d, text)

        if is_single_player() then
            add_dialog_action(d, C.GetLocalizedString('GAMEOVER_RESTART'),
                localized_hotkey('GAMEOVER_RESTART'),
                function() code.CustomDefeatRestartBJ(ctx) end, false)
            if C.GetGameDifficulty() ~= C.MAP_DIFFICULTY_EASY then
                add_dialog_action(d, C.GetLocalizedString('GAMEOVER_REDUCE_DIFFICULTY'),
                    localized_hotkey('GAMEOVER_REDUCE_DIFFICULTY'),
                    function() code.CustomDefeatReduceDifficultyBJ(ctx) end, false)
            end
            add_dialog_action(d, C.GetLocalizedString('GAMEOVER_LOAD'),
                localized_hotkey('GAMEOVER_LOAD'),
                function() code.CustomDefeatLoadBJ(ctx) end, false)
        end
        add_dialog_action(d, C.GetLocalizedString('GAMEOVER_QUIT_MISSION'),
            localized_hotkey('GAMEOVER_QUIT_MISSION'),
            function() code.CustomDefeatQuitBJ(ctx) end, false)

        if is_local_player(player) then
            C.EnableUserControl(true)
            if is_single_player() then C.PauseGame(true) end
            C.EnableUserUI(false)
        end

        C.DialogDisplay(player, d, true)
        volume_group_ui(player)
        start_dialog_sound(player, 'bj_defeatDialogSound')
    end

    code.CustomDefeatRestartBJ = function()
        C.PauseGame(false)
        C.RestartGame(true)
    end

    code.CustomDefeatLoadBJ = function()
        C.PauseGame(false)
        C.DisplayLoadDialog()
    end

    code.CustomDefeatQuitBJ = function()
        if is_single_player() then C.PauseGame(false) end
        C.SetGameDifficulty(C.GetDefaultDifficulty())
        C.EndGame(true)
    end

    code.CustomDefeatReduceDifficultyBJ = function()
        local diff = C.GetGameDifficulty()
        C.PauseGame(false)
        if diff == C.MAP_DIFFICULTY_EASY then
            -- 已经是最低难度
        elseif diff == C.MAP_DIFFICULTY_NORMAL then
            C.SetGameDifficulty(C.MAP_DIFFICULTY_EASY)
        elseif diff == C.MAP_DIFFICULTY_HARD then
            C.SetGameDifficulty(C.MAP_DIFFICULTY_NORMAL)
        end
        C.RestartGame(true)
    end

    code.CustomVictoryBJ = function(_, which_player, show_dialog, show_scores)
        local player = H.handle(ctx, which_player, 'player', 'CustomVictoryBJ')
        if code.AllowVictoryDefeat(ctx, C.PLAYER_GAME_RESULT_VICTORY) then
            C.RemovePlayer(player, C.PLAYER_GAME_RESULT_VICTORY)
            if not is_single_player() then
                C.DisplayTimedTextFromPlayer(player, 0.0, 0.0, 60.0,
                    C.GetLocalizedString('PLAYER_VICTORIOUS'))
            end
            if C.GetPlayerController(player) == C.MAP_CONTROL_USER then
                bjset('bj_changeLevelShowScores', H.boolean(show_scores, 'CustomVictoryBJ'))
                if H.boolean(show_dialog, 'CustomVictoryBJ') then
                    code.CustomVictoryDialogBJ(ctx, player)
                else
                    code.CustomVictorySkipBJ(ctx, player)
                end
            end
        end
    end

    code.CustomVictoryDialogBJ = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'CustomVictoryDialogBJ')
        local d = C.DialogCreate()
        C.DialogSetMessage(d, C.GetLocalizedString('GAMEOVER_VICTORY_MSG'))

        add_dialog_action(d, C.GetLocalizedString('GAMEOVER_CONTINUE'),
            localized_hotkey('GAMEOVER_CONTINUE'),
            function() code.CustomVictoryOkBJ(ctx) end, false)
        add_dialog_action(d, C.GetLocalizedString('GAMEOVER_QUIT_MISSION'),
            localized_hotkey('GAMEOVER_QUIT_MISSION'),
            function() code.CustomVictoryQuitBJ(ctx) end, false)

        if is_local_player(player) then
            C.EnableUserControl(true)
            if is_single_player() then C.PauseGame(true) end
            C.EnableUserUI(false)
        end

        C.DialogDisplay(player, d, true)
        volume_group_ui(player)
        start_dialog_sound(player, 'bj_victoryDialogSound')
    end

    code.CustomVictoryOkBJ = function()
        if is_single_player() then
            C.PauseGame(false)
            C.SetGameDifficulty(C.GetDefaultDifficulty())
        end
        local map = bjget 'bj_changeLevelMapName'
        local show_scores = bjget 'bj_changeLevelShowScores' == true
        if map == nil or map == '' then
            C.EndGame(show_scores)
        else
            C.ChangeLevel(map, show_scores)
        end
    end

    code.CustomVictoryQuitBJ = function()
        if is_single_player() then
            C.PauseGame(false)
            C.SetGameDifficulty(C.GetDefaultDifficulty())
        end
        C.EndGame(bjget 'bj_changeLevelShowScores' == true)
    end

    code.CustomVictorySkipBJ = function(_, which_player)
        if is_local_player(which_player) then
            if is_single_player() then
                C.SetGameDifficulty(C.GetDefaultDifficulty())
            end
            local map = bjget 'bj_changeLevelMapName'
            local show_scores = bjget 'bj_changeLevelShowScores' == true
            if map == nil or map == '' then
                C.EndGame(show_scores)
            else
                C.ChangeLevel(map, show_scores)
            end
        end
    end

    code.GameOverDialogBJ = function(_, which_player, left_game)
        local player = H.handle(ctx, which_player, 'player', 'GameOverDialogBJ')
        C.DisplayTimedTextFromPlayer(player, 0.0, 0.0, 60.0,
            C.GetLocalizedString('PLAYER_LEFT_GAME'))
        local message
        if C.GetIntegerGameState(C.GAME_STATE_DISCONNECTED or 1) ~= 0 then
            message = C.GetLocalizedString('GAMEOVER_DISCONNECTED')
        else
            message = C.GetLocalizedString('GAMEOVER_GAME_OVER')
        end
        local d = C.DialogCreate()
        C.DialogSetMessage(d, message)
        add_dialog_action(d, C.GetLocalizedString('GAMEOVER_OK'),
            localized_hotkey('GAMEOVER_OK'), nil, true, true)
        C.DialogDisplay(player, d, true)
        start_dialog_sound(player, 'bj_defeatDialogSound')
    end

    code.MeleeDefeatDialogBJ = function(_, which_player, left_game)
        local player = H.handle(ctx, which_player, 'player', 'MeleeDefeatDialogBJ')
        local format_string
        if H.boolean(left_game, 'MeleeDefeatDialogBJ') then
            format_string = C.GetLocalizedString('PLAYER_LEFT_GAME')
        else
            format_string = C.GetLocalizedString('PLAYER_DEFEATED')
        end
        C.DisplayTimedTextFromPlayer(player, 0.0, 0.0, 60.0, format_string)
        local d = C.DialogCreate()
        C.DialogSetMessage(d, C.GetLocalizedString('GAMEOVER_DEFEAT_MSG'))
        if not bjget 'bj_meleeGameOver' and C.IsMapFlagSet(C.MAP_OBSERVERS_ON_DEATH or 32) then
            C.DialogAddButton(d, C.GetLocalizedString('GAMEOVER_CONTINUE_OBSERVING'),
                localized_hotkey('GAMEOVER_CONTINUE_OBSERVING'))
        end
        add_dialog_action(d, C.GetLocalizedString('GAMEOVER_QUIT_GAME'),
            localized_hotkey('GAMEOVER_QUIT_GAME'), nil, true, true)
        C.DialogDisplay(player, d, true)
        start_dialog_sound(player, 'bj_defeatDialogSound')
    end

    code.EndGameBJ = function()
        C.EndGame(true)
    end

    -----------------------------------------------------------------------
    -- 五、排行榜（leaderboard，状态在 common_ui.lua）
    -----------------------------------------------------------------------
    code.LeaderboardAddItemBJ = function(_, which_player, lb, label, value)
        if C.LeaderboardHasPlayerItem(lb, which_player) then
            C.LeaderboardRemovePlayerItem(lb, which_player)
        end
        C.LeaderboardAddItem(lb, label, value, which_player)
        code.LeaderboardResizeBJ(ctx, lb)
    end

    code.LeaderboardDisplayBJ = function(_, show, lb)
        C.LeaderboardDisplay(lb, H.boolean(show, 'LeaderboardDisplayBJ'))
    end

    code.LeaderboardGetIndexedPlayerBJ = function(_, position, lb)
        local pos = H.integer(position, 'LeaderboardGetIndexedPlayerBJ')
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.LeaderboardGetPlayerIndex(lb, index_player) == pos - 1 then
                return index_player
            end
        end
        return C.Player(C.PLAYER_NEUTRAL_PASSIVE or 15)
    end

    code.LeaderboardGetItemCountBJ = function(_, lb)
        return C.LeaderboardGetItemCount(lb)
    end

    code.LeaderboardGetPlayerIndexBJ = function(_, which_player, lb)
        return C.LeaderboardGetPlayerIndex(lb, which_player) + 1
    end

    code.LeaderboardHasPlayerItemBJ = function(_, lb, which_player)
        return C.LeaderboardHasPlayerItem(lb, which_player)
    end

    code.LeaderboardRemovePlayerItemBJ = function(_, which_player, lb)
        C.LeaderboardRemovePlayerItem(lb, which_player)
        code.LeaderboardResizeBJ(ctx, lb)
    end

    -- LeaderboardResizeBJ：真实实现里 label 为空时 size 要减 1（首行显示 title）
    code.LeaderboardResizeBJ = function(_, lb)
        local size = C.LeaderboardGetItemCount(lb)
        if C.LeaderboardGetLabelText(lb) == '' then size = size - 1 end
        C.LeaderboardSetSizeByItemCount(lb, size)
    end

    code.LeaderboardSetLabelBJ = function(_, lb, label)
        C.LeaderboardSetLabel(lb, H.string(label, 'LeaderboardSetLabelBJ'))
        code.LeaderboardResizeBJ(ctx, lb)
    end

    code.LeaderboardSetLabelColorBJ = function(_, lb, red, green, blue, transparency)
        C.LeaderboardSetLabelColor(lb, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'LeaderboardSetLabelColorBJ')))
    end

    code.LeaderboardSetPlayerItemLabelBJ = function(_, which_player, lb, val)
        C.LeaderboardSetItemLabel(lb, C.LeaderboardGetPlayerIndex(lb, which_player), val)
    end

    code.LeaderboardSetPlayerItemLabelColorBJ = function(_, which_player, lb, red, green, blue, transparency)
        C.LeaderboardSetItemLabelColor(lb, C.LeaderboardGetPlayerIndex(lb, which_player),
            pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'LeaderboardSetPlayerItemLabelColorBJ')))
    end

    code.LeaderboardSetPlayerItemStyleBJ = function(_, which_player, lb, show_label, show_value, show_icon)
        C.LeaderboardSetItemStyle(lb, C.LeaderboardGetPlayerIndex(lb, which_player),
            H.boolean(show_label, 'LeaderboardSetPlayerItemStyleBJ'),
            H.boolean(show_value, 'LeaderboardSetPlayerItemStyleBJ'),
            H.boolean(show_icon, 'LeaderboardSetPlayerItemStyleBJ'))
    end

    code.LeaderboardSetPlayerItemValueBJ = function(_, which_player, lb, val)
        C.LeaderboardSetItemValue(lb, C.LeaderboardGetPlayerIndex(lb, which_player), val)
    end

    code.LeaderboardSetPlayerItemValueColorBJ = function(_, which_player, lb, red, green, blue, transparency)
        C.LeaderboardSetItemValueColor(lb, C.LeaderboardGetPlayerIndex(lb, which_player),
            pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'LeaderboardSetPlayerItemValueColorBJ')))
    end

    code.LeaderboardSetStyleBJ = function(_, lb, show_label, show_names, show_values, show_icons)
        C.LeaderboardSetStyle(lb, H.boolean(show_label, 'LeaderboardSetStyleBJ'),
            H.boolean(show_names, 'LeaderboardSetStyleBJ'),
            H.boolean(show_values, 'LeaderboardSetStyleBJ'),
            H.boolean(show_icons, 'LeaderboardSetStyleBJ'))
    end

    code.LeaderboardSetValueColorBJ = function(_, lb, red, green, blue, transparency)
        C.LeaderboardSetValueColor(lb, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'LeaderboardSetValueColorBJ')))
    end

    code.LeaderboardSortItemsBJ = function(_, lb, sort_type, ascending)
        local st = H.integer(sort_type, 'LeaderboardSortItemsBJ')
        local asc = H.boolean(ascending, 'LeaderboardSortItemsBJ')
        if st == B.bj_SORTTYPE_SORTBYVALUE then
            C.LeaderboardSortItemsByValue(lb, asc)
        elseif st == B.bj_SORTTYPE_SORTBYPLAYER then
            C.LeaderboardSortItemsByPlayer(lb, asc)
        elseif st == B.bj_SORTTYPE_SORTBYLABEL then
            C.LeaderboardSortItemsByLabel(lb, asc)
        end
    end

    code.LeaderboardSortItemsByLabelBJ = function(_, lb, ascending)
        C.LeaderboardSortItemsByLabel(lb, H.boolean(ascending, 'LeaderboardSortItemsByLabelBJ'))
    end

    code.LeaderboardSortItemsByPlayerBJ = function(_, lb, ascending)
        C.LeaderboardSortItemsByPlayer(lb, H.boolean(ascending, 'LeaderboardSortItemsByPlayerBJ'))
    end

    code.ForceSetLeaderboardBJ = function(_, lb, to_force)
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.IsPlayerInForce(index_player, to_force) then
                C.PlayerSetLeaderboard(index_player, lb)
            end
        end
    end

    code.CreateLeaderboardBJ = function(_, to_force, label)
        local lb = C.CreateLeaderboard()
        bjset('bj_lastCreatedLeaderboard', lb)
        C.LeaderboardSetLabel(lb, H.string(label, 'CreateLeaderboardBJ'))
        code.ForceSetLeaderboardBJ(ctx, lb, to_force)
        C.LeaderboardDisplay(lb, true)
        return lb
    end

    code.DestroyLeaderboardBJ = function(_, lb)
        C.DestroyLeaderboard(lb)
    end

    code.GetLastCreatedLeaderboard = function()
        return get_last 'bj_lastCreatedLeaderboard'
    end

    -----------------------------------------------------------------------
    -- 六、多面板 / 计时器窗口
    -----------------------------------------------------------------------
    code.CreateMultiboardBJ = function(_, cols, rows, title)
        local mb = C.CreateMultiboard()
        bjset('bj_lastCreatedMultiboard', mb)
        C.MultiboardSetRowCount(mb, H.integer(rows, 'CreateMultiboardBJ'))
        C.MultiboardSetColumnCount(mb, H.integer(cols, 'CreateMultiboardBJ'))
        C.MultiboardSetTitleText(mb, H.string(title, 'CreateMultiboardBJ'))
        C.MultiboardDisplay(mb, true)
        return mb
    end

    code.DestroyMultiboardBJ = function(_, mb)
        C.DestroyMultiboard(mb)
    end

    code.GetLastCreatedMultiboard = function()
        return get_last 'bj_lastCreatedMultiboard'
    end

    code.CreateTimerDialogBJ = function(_, t, title)
        local td = C.CreateTimerDialog(t)
        bjset('bj_lastCreatedTimerDialog', td)
        C.TimerDialogSetTitle(td, H.string(title, 'CreateTimerDialogBJ'))
        C.TimerDialogDisplay(td, true)
        return td
    end

    code.DestroyTimerDialogBJ = function(_, td)
        C.DestroyTimerDialog(td)
    end

    code.GetLastCreatedTimerDialogBJ = function()
        return get_last 'bj_lastCreatedTimerDialog'
    end

    -----------------------------------------------------------------------
    -- 七、雾 / 贴图 / 地面纹理 / 天气
    -----------------------------------------------------------------------
    code.CreateFogModifierRectSimple = function(_, which_player, which_fog_state, r, after_units)
        local fog = C.CreateFogModifierRect(which_player, which_fog_state, r, true,
            H.boolean(after_units, 'CreateFogModifierRectSimple'))
        bjset('bj_lastCreatedFogModifier', fog)
        return fog
    end

    code.CreateFogModifierRectBJ = function(_, enabled, which_player, which_fog_state, r)
        local fog = C.CreateFogModifierRect(which_player, which_fog_state, r, true, false)
        bjset('bj_lastCreatedFogModifier', fog)
        if H.boolean(enabled, 'CreateFogModifierRectBJ') then C.FogModifierStart(fog) end
        return fog
    end

    code.CreateFogModifierRadiusLocSimple = function(_, which_player, which_fog_state, center,
                                                      radius, after_units)
        local fog = C.CreateFogModifierRadiusLoc(which_player, which_fog_state, center, radius, true,
            H.boolean(after_units, 'CreateFogModifierRadiusLocSimple'))
        bjset('bj_lastCreatedFogModifier', fog)
        return fog
    end

    code.CreateFogModifierRadiusLocBJ = function(_, enabled, which_player, which_fog_state, center, radius)
        local fog = C.CreateFogModifierRadiusLoc(which_player, which_fog_state, center, radius, true, false)
        bjset('bj_lastCreatedFogModifier', fog)
        if H.boolean(enabled, 'CreateFogModifierRadiusLocBJ') then C.FogModifierStart(fog) end
        return fog
    end

    code.GetLastCreatedFogModifier = function()
        return get_last 'bj_lastCreatedFogModifier'
    end

    code.CreateImageBJ = function(_, file, size, where, z_offset, image_type)
        local x, y = loc_xy(where, 'CreateImageBJ')
        local s = H.real(size, 'CreateImageBJ')
        local image = C.CreateImage(H.string(file, 'CreateImageBJ'), s, s, s, x, y,
            H.real(z_offset, 'CreateImageBJ'), 0.0, 0.0, 0.0,
            H.integer(image_type, 'CreateImageBJ'))
        bjset('bj_lastCreatedImage', image)
        return image
    end

    code.GetLastCreatedImage = function()
        return get_last 'bj_lastCreatedImage'
    end

    code.CreateUbersplatBJ = function(_, where, name, red, green, blue, alpha,
                                       force_paused, no_birth_time)
        local x, y = loc_xy(where, 'CreateUbersplatBJ')
        local splat = C.CreateUbersplat(x, y, H.string(name, 'CreateUbersplatBJ'),
            pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(alpha, 'CreateUbersplatBJ')),
            H.boolean(force_paused, 'CreateUbersplatBJ'),
            H.boolean(no_birth_time, 'CreateUbersplatBJ'))
        bjset('bj_lastCreatedUbersplat', splat)
        return splat
    end

    code.GetLastCreatedUbersplat = function()
        return get_last 'bj_lastCreatedUbersplat'
    end

    code.AddWeatherEffectSaveLast = function(_, where, effect_id)
        local effect = C.AddWeatherEffect(where, H.integer(effect_id, 'AddWeatherEffectSaveLast'))
        bjset('bj_lastCreatedWeatherEffect', effect)
        return effect
    end

    code.GetLastCreatedWeatherEffect = function()
        return get_last 'bj_lastCreatedWeatherEffect'
    end

    code.GetLastCreatedTerrainDeformation = function()
        return get_last 'bj_lastCreatedTerrainDeformation'
    end

    code.GetLastHauntedGoldMine = function()
        return get_last 'bj_lastHauntedGoldMine'
    end

    code.GetLastReplacedUnitBJ = function()
        return get_last 'bj_lastReplacedUnit'
    end

    code.GetLastRestoredUnitBJ = function()
        return get_last 'bj_lastLoadedUnit'
    end

    -----------------------------------------------------------------------
    -- 八、Load*HandleBJ —— 按 Blizzard.j 原样转发（参数顺序 key, missionKey, table）
    --    common_data 里 LoadXxxHandle 的实际签名是 (table, parentKey, childKey)。
    -----------------------------------------------------------------------
    local LOAD_HANDLE_SUFFIXES = {
        'Ability', 'BooleanExpr', 'Button', 'DefeatCondition', 'Destructable', 'Dialog',
        'Effect', 'FogModifier', 'FogState', 'Force', 'Group', 'Hashtable', 'Image',
        'Item', 'ItemPool', 'Leaderboard', 'Lightning', 'Location', 'Multiboard',
        'MultiboardItem', 'Player', 'Quest', 'QuestItem', 'Rect', 'Region', 'Sound',
        'TextTag', 'TimerDialog', 'Timer', 'Trackable', 'TriggerAction',
        'TriggerCondition', 'TriggerEvent', 'Trigger', 'Ubersplat', 'Unit', 'UnitPool',
        'Widget',
    }
    for _, suffix in ipairs(LOAD_HANDLE_SUFFIXES) do
        local bj_name = 'Load' .. suffix .. 'HandleBJ'
        local common_name = 'Load' .. suffix .. 'Handle'
        code[bj_name] = function(_, key, mission_key, table_handle)
            local k = H.integer(key, bj_name)
            local mk = H.integer(mission_key, bj_name)
            local fn = api:impl_of('jass.common', common_name)
            if not fn then return nil end
            return fn(ctx, table_handle, mk, k)
        end
    end

    code.LoadGameBJ = function(_, load_file_name, do_score_screen)
        C.LoadGame(H.string(load_file_name, 'LoadGameBJ'), H.boolean(do_score_screen, 'LoadGameBJ'))
    end

    code.CopySaveGameBJ = function(_, source_save_name, dest_save_name)
        return C.CopySaveGame(H.string(source_save_name, 'CopySaveGameBJ'),
            H.string(dest_save_name, 'CopySaveGameBJ'))
    end

    -----------------------------------------------------------------------
    -- 九、单位 / 物品 / 英雄 / 地形 / 其它薄包装
    -----------------------------------------------------------------------
    code.AddHeroXPSwapped = function(_, xp_to_add, which_hero, show_eye_candy)
        C.AddHeroXP(which_hero, H.integer(xp_to_add, 'AddHeroXPSwapped'),
            H.boolean(show_eye_candy, 'AddHeroXPSwapped'))
    end

    code.AddItemToStockBJ = function(_, item_id, which_unit, current_stock, stock_max)
        C.AddItemToStock(which_unit, item_id, current_stock, stock_max)
    end

    code.AddUnitToStockBJ = function(_, unit_id, which_unit, current_stock, stock_max)
        C.AddUnitToStock(which_unit, unit_id, current_stock, stock_max)
    end

    code.AddResourceAmountBJ = function(_, delta, which_unit)
        C.AddResourceAmount(which_unit, delta)
    end

    -- 真实 1.27 里这两个函数被注释掉；语义等同 AddSpecialEffectTargetUnitBJ
    code.AddSpecialEffectTargetDestructableBJ = function(_, attach_point_name, target_widget, model_name)
        return B.AddSpecialEffectTargetUnitBJ(attach_point_name, target_widget, model_name)
    end

    code.AddSpecialEffectTargetItemBJ = function(_, attach_point_name, target_widget, model_name)
        return B.AddSpecialEffectTargetUnitBJ(attach_point_name, target_widget, model_name)
    end

    code.CheckItemStatus = function(_, which_item, status)
        local s = H.integer(status, 'CheckItemStatus')
        if s == B.bj_ITEM_STATUS_HIDDEN then return not C.IsItemVisible(which_item)
        elseif s == B.bj_ITEM_STATUS_OWNED then return C.IsItemOwned(which_item)
        elseif s == B.bj_ITEM_STATUS_INVULNERABLE then return C.IsItemInvulnerable(which_item)
        elseif s == B.bj_ITEM_STATUS_POWERUP then return C.IsItemPowerup(which_item)
        elseif s == B.bj_ITEM_STATUS_SELLABLE then return C.IsItemSellable(which_item)
        elseif s == B.bj_ITEM_STATUS_PAWNABLE then return C.IsItemPawnable(which_item)
        end
        return false
    end

    code.CheckItemcodeStatus = function(_, item_id, status)
        local s = H.integer(status, 'CheckItemcodeStatus')
        local id = H.integer(item_id, 'CheckItemcodeStatus')
        if s == B.bj_ITEMCODE_STATUS_POWERUP then return C.IsItemIdPowerup(id)
        elseif s == B.bj_ITEMCODE_STATUS_SELLABLE then return C.IsItemIdSellable(id)
        elseif s == B.bj_ITEMCODE_STATUS_PAWNABLE then return C.IsItemIdPawnable(id)
        end
        return false
    end

    code.ChooseRandomCreepBJ = function(_, level)
        return C.ChooseRandomCreep(H.integer(level, 'ChooseRandomCreepBJ'))
    end

    code.ChooseRandomItemBJ = function(_, level)
        return C.ChooseRandomItem(H.integer(level, 'ChooseRandomItemBJ'))
    end

    code.ChooseRandomItemExBJ = function(_, level, which_type)
        return C.ChooseRandomItemEx(which_type, H.integer(level, 'ChooseRandomItemExBJ'))
    end

    code.ChooseRandomNPBuildingBJ = function()
        return C.ChooseRandomNPBuilding()
    end

    code.DoesUnitGenerateAlarms = function(_, which_unit)
        return not C.UnitIgnoreAlarmToggled(which_unit)
    end

    code.EnableCreepSleepBJ = function(_, enable)
        local flag = H.boolean(enable, 'EnableCreepSleepBJ')
        local aggressive = C.Player(C.PLAYER_NEUTRAL_AGGRESSIVE or 12)
        C.SetPlayerState(aggressive, C.PLAYER_STATE_NO_CREEP_SLEEP or 25,
            B.IntegerTertiaryOp(flag, 0, 1))
        if not flag then
            B.WakePlayerUnits(aggressive)
        end
    end

    code.GetAbilityEffectBJ = function(_, abilcode, t, index)
        return C.GetAbilityEffectById(abilcode, t, index)
    end

    code.GetAbilityName = function(_, abilcode)
        return C.GetObjectName(abilcode)
    end

    code.GetAbilitySoundBJ = function(_, abilcode, t)
        return C.GetAbilitySoundById(abilcode, t)
    end

    code.GetHeroStatBJ = function(_, which_stat, which_hero, include_bonuses)
        local stat = H.integer(which_stat, 'GetHeroStatBJ')
        local bonuses = H.boolean(include_bonuses, 'GetHeroStatBJ')
        if stat == B.bj_HEROSTAT_STR then return C.GetHeroStr(which_hero, bonuses)
        elseif stat == B.bj_HEROSTAT_AGI then return C.GetHeroAgi(which_hero, bonuses)
        elseif stat == B.bj_HEROSTAT_INT then return C.GetHeroInt(which_hero, bonuses)
        end
        return 0
    end

    code.GetLearnedSkillBJ = function()
        return C.GetLearnedSkill()
    end

    code.GetLightningColorABJ = function(_, which_bolt) return C.GetLightningColorA(which_bolt) end
    code.GetLightningColorBBJ = function(_, which_bolt) return C.GetLightningColorB(which_bolt) end
    code.GetLightningColorGBJ = function(_, which_bolt) return C.GetLightningColorG(which_bolt) end
    code.GetLightningColorRBJ = function(_, which_bolt) return C.GetLightningColorR(which_bolt) end

    code.GetPlayerTaxRateBJ = function(_, which_resource, source_player, other_player)
        return C.GetPlayerTaxRate(source_player, other_player, which_resource)
    end

    code.GetPlayersByMapControl = function(_, which_control)
        local control = H.integer(which_control, 'GetPlayersByMapControl')
        local f = C.CreateForce()
        for index = 0, MAXS - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerController(index_player) == control then
                C.ForceAddPlayer(f, index_player)
            end
        end
        return f
    end

    code.GetTerrainCliffLevelBJ = function(_, where)
        local x, y = loc_xy(where, 'GetTerrainCliffLevelBJ')
        return C.GetTerrainCliffLevel(x, y)
    end

    code.GetTerrainTypeBJ = function(_, where)
        local x, y = loc_xy(where, 'GetTerrainTypeBJ')
        return C.GetTerrainType(x, y)
    end

    code.GetTerrainVarianceBJ = function(_, where)
        local x, y = loc_xy(where, 'GetTerrainVarianceBJ')
        return C.GetTerrainVariance(x, y)
    end

    code.GetTimeOfDayScalePercentBJ = function()
        return C.GetTimeOfDayScale() * 100.0
    end

    code.IsCustomCampaignButtonVisibile = function(_, which_button)
        return C.GetCustomCampaignButtonVisible(H.integer(which_button, 'IsCustomCampaignButtonVisibile') - 1)
    end

    code.IsDestructableInvulnerableBJ = function(_, d)
        return C.IsDestructableInvulnerable(d)
    end

    code.IsPointBlightedBJ = function(_, where)
        local x, y = loc_xy(where, 'IsPointBlightedBJ')
        return C.IsPointBlighted(x, y)
    end

    code.IsTerrainPathableBJ = function(_, where, t)
        local x, y = loc_xy(where, 'IsTerrainPathableBJ')
        return C.IsTerrainPathable(x, y, t)
    end

    code.GroupTargetDestructableOrder = function(_, which_group, order, target_widget)
        return C.GroupTargetOrder(which_group, order, target_widget)
    end

    code.GroupTargetItemOrder = function(_, which_group, order, target_widget)
        return C.GroupTargetOrder(which_group, order, target_widget)
    end

    code.ItemAddIndicatorBJ = function(_, which_item, red, green, blue, transparency)
        C.AddIndicator(which_item, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'ItemAddIndicatorBJ')))
    end

    code.DestructableAddIndicatorBJ = function(_, which_destructable, red, green, blue, transparency)
        C.AddIndicator(which_destructable, pct255(red), pct255(green), pct255(blue),
            pct255(100.0 - H.real(transparency, 'DestructableAddIndicatorBJ')))
    end

    code.LockGameSpeedBJ = function()
        C.SetMapFlag(C.MAP_LOCK_SPEED or 16384, true)
    end

    code.LockGuardPosition = function(_, targ)
        C.SetUnitCreepGuard(targ, true)
    end

    code.ClearSelectionForPlayer = function(_, which_player)
        if is_local_player(which_player) then C.ClearSelection() end
    end

    code.ForceUIKeyBJ = function(_, which_player, key)
        if is_local_player(which_player) then
            C.ForceUIKey(H.string(key, 'ForceUIKeyBJ'))
        end
    end

    code.ForceUICancelBJ = function(_, which_player)
        if is_local_player(which_player) then C.ForceUICancel() end
    end

    code.EnumDestructablesInRectAll = function(_, r, action_func)
        C.EnumDestructablesInRect(r, nil, action_func)
    end

    code.EnumItemsInRectBJ = function(_, r, action_func)
        C.EnumItemsInRect(r, nil, action_func)
    end

    code.EnumUnitsSelected = function(_, which_player, enum_filter, enum_action)
        local g = C.CreateGroup()
        C.SyncSelections()
        C.GroupEnumUnitsSelected(g, which_player, enum_filter)
        if enum_filter ~= nil and ctx.handle:rec_of(enum_filter) ~= nil then
            C.DestroyBoolExpr(enum_filter)
        end
        C.ForGroup(g, enum_action)
        C.DestroyGroup(g)
    end

    -- common.j 的 CreateBlightedGoldmine 签名是 (player, x, y, face)，创建 'ugol'（Haunted Gold Mine）。
    -- 兼容旧的 5 参实现探测；标准 4 参实现直接按标准签名调用。
    local function create_blighted_goldmine(which_player, x, y, facing)
        local fn = api:impl_of('jass.common', 'CreateBlightedGoldmine')
        if not fn then
            return ctx:create_unit(which_player, fourcc('ugol'), x, y, facing)
        end
        local info = debug.getinfo(fn, 'u')
        if info and info.nparams and info.nparams >= 6 then
            return fn(ctx, which_player, fourcc('ugol'), x, y, facing)
        end
        return fn(ctx, which_player, x, y, facing)
    end

    code.BlightGoldMineForPlayerBJ = function(_, gold_mine, which_player)
        if C.GetUnitTypeId(gold_mine) ~= fourcc('ngol') then return nil end
        local mine_x = C.GetUnitX(gold_mine)
        local mine_y = C.GetUnitY(gold_mine)
        local mine_gold = C.GetResourceAmount(gold_mine)
        C.RemoveUnit(gold_mine)
        local new_mine = create_blighted_goldmine(which_player, mine_x, mine_y,
            B.bj_UNIT_FACING or 270.0)
        C.SetResourceAmount(new_mine, mine_gold)
        return new_mine
    end

    code.BlightGoldMineForPlayer = function(_, gold_mine, which_player)
        local mine = code.BlightGoldMineForPlayerBJ(ctx, gold_mine, which_player)
        bjset('bj_lastHauntedGoldMine', mine)
        return mine
    end

    code.CreateCorpseLocBJ = function(_, unitid, which_player, loc)
        local x, y = loc_xy(loc, 'CreateCorpseLocBJ')
        local unit = C.CreateCorpse(which_player, H.integer(unitid, 'CreateCorpseLocBJ'),
            x, y, C.GetRandomReal(0.0, 360.0))
        bjset('bj_lastCreatedUnit', unit)
        return unit
    end

    code.CreatePermanentCorpseLocBJ = function(_, style, unitid, which_player, loc, facing)
        local x, y = loc_xy(loc, 'CreatePermanentCorpseLocBJ')
        local unit = C.CreateCorpse(which_player, H.integer(unitid, 'CreatePermanentCorpseLocBJ'),
            x, y, H.real(facing, 'CreatePermanentCorpseLocBJ'))
        bjset('bj_lastCreatedUnit', unit)
        C.SetUnitBlendTime(unit, 0.0)
        local flesh = bjget 'bj_suspendDecayFleshGroup'
        local bone = bjget 'bj_suspendDecayBoneGroup'
        if not valid(flesh) then
            flesh = C.CreateGroup()
            bjset('bj_suspendDecayFleshGroup', flesh)
        end
        if not valid(bone) then
            bone = C.CreateGroup()
            bjset('bj_suspendDecayBoneGroup', bone)
        end
        if H.integer(style, 'CreatePermanentCorpseLocBJ') == B.bj_CORPSETYPE_FLESH then
            C.SetUnitAnimation(unit, 'decay flesh')
            C.GroupAddUnit(flesh, unit)
        else
            C.SetUnitAnimation(unit, 'decay bone')
            C.GroupAddUnit(bone, unit)
        end
        local timer = bjget 'bj_delayedSuspendDecayTimer'
        if not valid(timer) then
            timer = C.CreateTimer()
            bjset('bj_delayedSuspendDecayTimer', timer)
        end
        C.TimerStart(timer, 0.05, false, nil)
        return unit
    end

    -----------------------------------------------------------------------
    -- 十、电梯（destructable elevator）
    -----------------------------------------------------------------------
    code.GetElevatorHeight = function(_, d)
        local raw = C.GetDestructableOccluderHeight(d) / (B.bj_CLIFFHEIGHT or 128.0)
        local height = 1 + (raw >= 0 and math.floor(raw) or math.ceil(raw))
        if height < 1 or height > 3 then height = 1 end
        return height
    end

    code.ChangeElevatorHeight = function(_, d, new_height)
        local height = H.integer(new_height, 'ChangeElevatorHeight')
        if height < 1 then height = 1 end
        if height > 3 then height = 3 end
        local old_height = code.GetElevatorHeight(ctx, d)
        C.SetDestructableOccluderHeight(d, (B.bj_CLIFFHEIGHT or 128.0) * (height - 1))
        if height == 1 then
            if old_height == 2 then
                C.SetDestructableAnimation(d, 'birth')
                C.QueueDestructableAnimation(d, 'stand')
            elseif old_height == 3 then
                C.SetDestructableAnimation(d, 'birth third')
                C.QueueDestructableAnimation(d, 'stand')
            else
                C.SetDestructableAnimation(d, 'stand')
            end
        elseif height == 2 then
            if old_height == 1 then
                C.SetDestructableAnimation(d, 'death')
                C.QueueDestructableAnimation(d, 'stand second')
            elseif old_height == 3 then
                C.SetDestructableAnimation(d, 'birth second')
                C.QueueDestructableAnimation(d, 'stand second')
            else
                C.SetDestructableAnimation(d, 'stand second')
            end
        elseif height == 3 then
            if old_height == 1 then
                C.SetDestructableAnimation(d, 'death third')
                C.QueueDestructableAnimation(d, 'stand third')
            elseif old_height == 2 then
                C.SetDestructableAnimation(d, 'death second')
                C.QueueDestructableAnimation(d, 'stand third')
            else
                C.SetDestructableAnimation(d, 'stand third')
            end
        end
    end

    code.FindElevatorWallBlockerEnum = function()
        bjset('bj_elevatorWallBlocker', C.GetEnumDestructable())
    end

    code.ChangeElevatorWallBlocker = function(_, x, y, facing, open)
        local px = H.real(x, 'ChangeElevatorWallBlocker')
        local py = H.real(y, 'ChangeElevatorWallBlocker')
        local face = H.real(facing, 'ChangeElevatorWallBlocker')
        local is_open = H.boolean(open, 'ChangeElevatorWallBlocker')
        local find_threshold = 32.0
        local cell = B.bj_CELLWIDTH or 128.0
        local nudge_length = 4.25 * cell
        local nudge_width = 1.25 * cell
        local r = C.Rect(px - find_threshold, py - find_threshold,
            px + find_threshold, py + find_threshold)
        bjset('bj_elevatorWallBlocker', nil)
        C.EnumDestructablesInRect(r, nil, function() code.FindElevatorWallBlockerEnum(ctx) end)
        C.RemoveRect(r)
        local blocker = bjget 'bj_elevatorWallBlocker'
        local blocker_code = B.bj_ELEVATOR_BLOCKER_CODE or fourcc('D000')
        if blocker == nil then
            blocker = C.CreateDeadDestructable(blocker_code, px, py, face, 1.0, 0)
        elseif C.GetDestructableTypeId(blocker) ~= blocker_code then
            return
        end
        if is_open then
            if C.GetDestructableLife(blocker) > 0.0 then C.KillDestructable(blocker) end
        else
            if C.GetDestructableLife(blocker) <= 0.0 then
                C.DestructableRestoreLife(blocker, C.GetDestructableMaxLife(blocker), false)
            end
            if face == 0.0 then
                r = C.Rect(px - nudge_width / 2.0, py - nudge_length / 2.0,
                    px + nudge_width / 2.0, py + nudge_length / 2.0)
                B.NudgeObjectsInRect(r)
                C.RemoveRect(r)
            elseif face == 90.0 then
                r = C.Rect(px - nudge_length / 2.0, py - nudge_width / 2.0,
                    px + nudge_length / 2.0, py + nudge_width / 2.0)
                B.NudgeObjectsInRect(r)
                C.RemoveRect(r)
            end
        end
    end

    code.ChangeElevatorWalls = function(_, open, walls, d)
        local is_open = H.boolean(open, 'ChangeElevatorWalls')
        local wall_type = H.integer(walls, 'ChangeElevatorWalls')
        local x = C.GetDestructableX(d)
        local y = C.GetDestructableY(d)
        local dist_to_blocker = 192.0
        local dist_to_neighbor = 256.0
        local ALL = B.bj_ELEVATOR_WALL_TYPE_ALL or 0
        if wall_type == ALL or wall_type == B.bj_ELEVATOR_WALL_TYPE_EAST then
            if not B.NearbyElevatorExists(x + dist_to_neighbor, y) then
                code.ChangeElevatorWallBlocker(ctx, x + dist_to_blocker, y, 0.0, is_open)
            end
        end
        if wall_type == ALL or wall_type == B.bj_ELEVATOR_WALL_TYPE_NORTH then
            if not B.NearbyElevatorExists(x, y + dist_to_neighbor) then
                code.ChangeElevatorWallBlocker(ctx, x, y + dist_to_blocker, 90.0, is_open)
            end
        end
        if wall_type == ALL or wall_type == B.bj_ELEVATOR_WALL_TYPE_SOUTH then
            if not B.NearbyElevatorExists(x, y - dist_to_neighbor) then
                code.ChangeElevatorWallBlocker(ctx, x, y - dist_to_blocker, 90.0, is_open)
            end
        end
        if wall_type == ALL or wall_type == B.bj_ELEVATOR_WALL_TYPE_WEST then
            if not B.NearbyElevatorExists(x - dist_to_neighbor, y) then
                code.ChangeElevatorWallBlocker(ctx, x - dist_to_blocker, y, 0.0, is_open)
            end
        end
    end

    -----------------------------------------------------------------------
    -- 十一、枚举回调 / 过滤器（JASS 的 code / boolexpr 回调）
    -----------------------------------------------------------------------
    code.EnumDestructablesInCircleBJFilter = function()
        local d = C.GetFilterDestructable()
        if d == nil then return false end
        local dx = C.GetDestructableX(d)
        local dy = C.GetDestructableY(d)
        local center = bjget 'bj_enumDestructableCenter'
        local radius = bjget 'bj_enumDestructableRadius' or 0.0
        if center == nil then return false end
        local cx, cy = loc_xy(center, 'EnumDestructablesInCircleBJFilter')
        local ddx, ddy = dx - cx, dy - cy
        return ddx * ddx + ddy * ddy <= radius * radius
    end

    code.IssueHauntOrderAtLocBJFilter = function()
        return C.GetUnitTypeId(C.GetFilterUnit()) == fourcc('ngol')
    end

    code.GetUnitsInRectOfPlayerFilter = function()
        local unit = C.GetFilterUnit()
        local owner = C.GetOwningPlayer(unit)
        local wanted = bjget 'bj_groupEnumOwningPlayer'
        return owner ~= nil and wanted ~= nil
            and ctx.handle:id_of(owner) == ctx.handle:id_of(wanted)
    end

    code.GetUnitsOfPlayerAndTypeIdFilter = function()
        return C.GetUnitTypeId(C.GetFilterUnit()) == bjget 'bj_groupEnumTypeId'
    end

    code.GetUnitsOfTypeIdAllFilter = function()
        return C.GetUnitTypeId(C.GetFilterUnit()) == bjget 'bj_groupEnumTypeId'
    end

    code.LivingPlayerUnitsOfTypeIdFilter = function()
        local unit = C.GetFilterUnit()
        return B.IsUnitAliveBJ(unit) and C.GetUnitTypeId(unit) == bjget 'bj_livingPlayerUnitsTypeId'
    end

    code.EnumDestructablesInCircleBJ = function(_, radius, loc, action_func)
        local r = H.real(radius, 'EnumDestructablesInCircleBJ')
        if r >= 0.0 then
            ensure_filters()
            bjset('bj_enumDestructableCenter', loc)
            bjset('bj_enumDestructableRadius', r)
            local rect = B.GetRectFromCircleBJ(loc, r)
            C.EnumDestructablesInRect(rect, bjget 'filterEnumDestructablesInCircleBJ', action_func)
            C.RemoveRect(rect)
        end
    end

    code.CountUnitsInGroupEnum = function()
        bjset('bj_groupCountUnits', (bjget 'bj_groupCountUnits' or 0) + 1)
    end

    code.CountPlayersInForceEnum = function()
        bjset('bj_forceCountPlayers', (bjget 'bj_forceCountPlayers' or 0) + 1)
    end

    code.GroupAddGroupEnum = function()
        local dest = bjget 'bj_groupAddGroupDest'
        local unit = C.GetEnumUnit()
        if dest ~= nil and unit ~= nil then C.GroupAddUnit(dest, unit) end
    end

    code.GroupRemoveGroupEnum = function()
        local dest = bjget 'bj_groupRemoveGroupDest'
        local unit = C.GetEnumUnit()
        if dest ~= nil and unit ~= nil then C.GroupRemoveUnit(dest, unit) end
    end

    code.GroupPickRandomUnitEnum = function()
        local considered = (bjget 'bj_groupRandomConsidered' or 0) + 1
        bjset('bj_groupRandomConsidered', considered)
        if C.GetRandomInt(1, considered) == 1 then
            bjset('bj_groupRandomCurrentPick', C.GetEnumUnit())
        end
    end

    code.ForcePickRandomPlayerEnum = function()
        local considered = (bjget 'bj_forceRandomConsidered' or 0) + 1
        bjset('bj_forceRandomConsidered', considered)
        if C.GetRandomInt(1, considered) == 1 then
            bjset('bj_forceRandomCurrentPick', C.GetEnumPlayer())
        end
    end

    code.GetRandomSubGroupEnum = function()
        local want = bjget 'bj_randomSubGroupWant' or 0
        if want > 0 then
            local total = bjget 'bj_randomSubGroupTotal' or 0
            local chance = bjget 'bj_randomSubGroupChance' or 0.0
            if want >= total or C.GetRandomReal(0.0, 1.0) < chance then
                local dest = bjget 'bj_randomSubGroupGroup'
                local unit = C.GetEnumUnit()
                if dest ~= nil and unit ~= nil then C.GroupAddUnit(dest, unit) end
                bjset('bj_randomSubGroupWant', want - 1)
            end
        end
        bjset('bj_randomSubGroupTotal', (bjget 'bj_randomSubGroupTotal' or 0) - 1)
    end

    code.GetLastCreatedGroupEnum = function()
        local unit = C.GetEnumUnit()
        local dest = bjget 'bj_groupLastCreatedDest'
        if not valid(dest) then dest = bjget 'bj_lastCreatedGroup' end
        if unit ~= nil and valid(dest) then C.GroupAddUnit(dest, unit) end
    end

    code.IsUnitGroupDeadBJEnum = function()
        if not B.IsUnitDeadBJ(C.GetEnumUnit()) then
            bjset('bj_isUnitGroupDeadResult', false)
        end
    end

    code.IsUnitGroupEmptyBJEnum = function()
        bjset('bj_isUnitGroupEmptyResult', false)
    end

    code.IsUnitGroupInRectBJEnum = function()
        local r = bjget 'bj_isUnitGroupInRectRect'
        if r == nil or not B.RectContainsUnit(r, C.GetEnumUnit()) then
            bjset('bj_isUnitGroupInRectResult', false)
        end
    end

    code.MakeUnitRescuableToForceBJ = function(_, which_unit, is_rescuable, which_force)
        bjset('bj_makeUnitRescuableUnit', which_unit)
        bjset('bj_makeUnitRescuableFlag', H.boolean(is_rescuable, 'MakeUnitRescuableToForceBJ'))
        C.ForForce(which_force, function() code.MakeUnitRescuableToForceBJEnum(ctx) end)
    end

    code.MakeUnitRescuableToForceBJEnum = function()
        B.TryInitRescuableTriggersBJ()
        C.SetUnitRescuable(bjget 'bj_makeUnitRescuableUnit', C.GetEnumPlayer(),
            bjget 'bj_makeUnitRescuableFlag' == true)
    end

    code.MakeUnitsPassiveForPlayer = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MakeUnitsPassiveForPlayer')
        local g = C.CreateGroup()
        C.CachePlayerHeroData(player)
        C.GroupEnumUnitsOfPlayer(g, player, nil)
        C.ForGroup(g, function() code.MakeUnitsPassiveForPlayerEnum(ctx) end)
        C.DestroyGroup(g)
    end

    code.MakeUnitsPassiveForPlayerEnum = function()
        C.SetUnitOwner(C.GetEnumUnit(), C.Player(B.bj_PLAYER_NEUTRAL_VICTIM or 13), false)
    end

    code.MakeUnitsPassiveForTeam = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MakeUnitsPassiveForTeam')
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if B.PlayersAreCoAllied(player, index_player) then
                code.MakeUnitsPassiveForPlayer(ctx, index_player)
            end
        end
    end

    code.ForcePickRandomPlayer = function(_, which_force)
        bjset('bj_forceRandomConsidered', 0)
        bjset('bj_forceRandomCurrentPick', nil)
        C.ForForce(which_force, function() code.ForcePickRandomPlayerEnum(ctx) end)
        return bjget 'bj_forceRandomCurrentPick'
    end

    -----------------------------------------------------------------------
    -- 十二、初始化函数（Blizzard.j 的 Init* / DelayedSuspendDecay*）
    -----------------------------------------------------------------------
    code.CheckInitPlayerSlotAvailability = function()
        if not bjget 'bj_slotControlReady' then
            local used = bjget 'bj_slotControlUsed'
            local control = bjget 'bj_slotControl'
            if type(used) ~= 'table' then used = {}; bjset('bj_slotControlUsed', used) end
            if type(control) ~= 'table' then control = {}; bjset('bj_slotControl', control) end
            for index = 0, MAXP - 1 do
                used[index] = false
                control[index] = C.MAP_CONTROL_USER or 0
            end
            bjset('bj_slotControlReady', true)
        end
    end

    code.ConfigureNeutralVictim = function()
        local neutral = C.Player(B.bj_PLAYER_NEUTRAL_VICTIM or 13)
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            C.SetPlayerAlliance(neutral, index_player, C.ALLIANCE_PASSIVE or 0, true)
            C.SetPlayerAlliance(index_player, neutral, C.ALLIANCE_PASSIVE or 0, false)
        end
        local aggressive = C.Player(C.PLAYER_NEUTRAL_AGGRESSIVE or 12)
        C.SetPlayerAlliance(neutral, aggressive, C.ALLIANCE_PASSIVE or 0, true)
        C.SetPlayerAlliance(aggressive, neutral, C.ALLIANCE_PASSIVE or 0, true)
        C.SetPlayerState(neutral, C.PLAYER_STATE_GIVES_BOUNTY or 7, 0)
    end

    code.DelayedSuspendDecayStopAnimEnum = function()
        local unit = C.GetEnumUnit()
        if C.GetUnitState(unit, C.UNIT_STATE_LIFE or 0) <= 0.0 then
            C.SetUnitTimeScale(unit, 0.0001)
        end
    end

    code.DelayedSuspendDecayBoneEnum = function()
        local unit = C.GetEnumUnit()
        if C.GetUnitState(unit, C.UNIT_STATE_LIFE or 0) <= 0.0 then
            C.UnitSuspendDecay(unit, true)
            C.SetUnitTimeScale(unit, 0.0001)
        end
    end

    code.DelayedSuspendDecayFleshEnum = function()
        local unit = C.GetEnumUnit()
        if C.GetUnitState(unit, C.UNIT_STATE_LIFE or 0) <= 0.0 then
            C.UnitSuspendDecay(unit, true)
            C.SetUnitTimeScale(unit, 10.0)
            C.SetUnitAnimation(unit, 'decay flesh')
        end
    end

    code.DelayedSuspendDecayCreate = function()
        local trig = C.CreateTrigger()
        bjset('bj_delayedSuspendDecayTrig', trig)
        local timer = bjget 'bj_delayedSuspendDecayTimer'
        if not valid(timer) then
            timer = C.CreateTimer()
            bjset('bj_delayedSuspendDecayTimer', timer)
        end
        C.TriggerRegisterTimerExpireEvent(trig, timer)
        C.TriggerAddAction(trig, function() code.DelayedSuspendDecay(ctx) end)
    end

    code.DelayedSuspendDecay = function()
        local bone_group = bjget 'bj_suspendDecayBoneGroup'
        local flesh_group = bjget 'bj_suspendDecayFleshGroup'
        if not valid(bone_group) then bone_group = C.CreateGroup() end
        if not valid(flesh_group) then flesh_group = C.CreateGroup() end
        -- 把全局组换新，允许嵌套调用（真实 Blizzard.j 的做法）
        bjset('bj_suspendDecayBoneGroup', C.CreateGroup())
        bjset('bj_suspendDecayFleshGroup', C.CreateGroup())

        C.ForGroup(flesh_group, function() code.DelayedSuspendDecayStopAnimEnum(ctx) end)
        C.ForGroup(bone_group, function() code.DelayedSuspendDecayStopAnimEnum(ctx) end)

        local sleep = api:impl_of('jass.common', 'TriggerSleepAction')
        local function do_sleep(seconds)
            -- 只有在线程（触发器动作 / 计时器回调）里才真的等待；直接调用时跳过
            if sleep and ctx.sched and ctx.sched.current_co then sleep(ctx, seconds) end
        end
        do_sleep(B.bj_CORPSE_MAX_DEATH_TIME or 88.0)
        C.ForGroup(flesh_group, function() code.DelayedSuspendDecayFleshEnum(ctx) end)
        C.ForGroup(bone_group, function() code.DelayedSuspendDecayBoneEnum(ctx) end)
        do_sleep(0.05)
        C.ForGroup(flesh_group, function() code.DelayedSuspendDecayStopAnimEnum(ctx) end)
        C.DestroyGroup(bone_group)
        C.DestroyGroup(flesh_group)
    end

    code.DetectGameStarted = function()
        local timer = C.CreateTimer()
        bjset('bj_gameStartedTimer', timer)
        C.TimerStart(timer, B.bj_GAME_STARTED_THRESHOLD or 0.01, false,
            function() code.MarkGameStarted(ctx) end)
    end

    code.MarkGameStarted = function()
        bjset('bj_gameStarted', true)
        local timer = bjget 'bj_gameStartedTimer'
        if valid(timer) then C.DestroyTimer(timer) end
        bjset('bj_gameStartedTimer', nil)
    end

    code.FFAInitPlayerSlots = function()
        B.TeamInitPlayerSlots(MAXS)
    end

    code.MeleeInitPlayerSlots = function()
        B.TeamInitPlayerSlots(MAXP)
    end

    code.InitGenericPlayerSlots = function()
        local gtype = C.GetGameTypeSelected()
        if gtype == C.GAME_TYPE_MELEE then
            code.MeleeInitPlayerSlots(ctx)
        elseif gtype == C.GAME_TYPE_FFA then
            code.FFAInitPlayerSlots(ctx)
        elseif gtype == C.GAME_TYPE_USE_MAP_SETTINGS then
            -- 由地图脚本自己处理
        elseif gtype == C.GAME_TYPE_ONE_ON_ONE then
            B.OneOnOneInitPlayerSlots()
        elseif gtype == C.GAME_TYPE_TWO_TEAM_PLAY then
            B.TeamInitPlayerSlots(2)
        elseif gtype == C.GAME_TYPE_THREE_TEAM_PLAY then
            B.TeamInitPlayerSlots(3)
        elseif gtype == C.GAME_TYPE_FOUR_TEAM_PLAY then
            B.TeamInitPlayerSlots(4)
        end
    end

    code.InitMapRects = function()
        local minx = C.GetCameraBoundMinX() - C.GetCameraMargin(C.CAMERA_MARGIN_LEFT or 0)
        local miny = C.GetCameraBoundMinY() - C.GetCameraMargin(C.CAMERA_MARGIN_BOTTOM or 3)
        local maxx = C.GetCameraBoundMaxX() + C.GetCameraMargin(C.CAMERA_MARGIN_RIGHT or 1)
        local maxy = C.GetCameraBoundMaxY() + C.GetCameraMargin(C.CAMERA_MARGIN_TOP or 2)
        bjset('bj_mapInitialPlayableArea', C.Rect(minx, miny, maxx, maxy))
        bjset('bj_mapInitialCameraBounds', B.GetCurrentCameraBoundsMapRectBJ())
    end

    code.InitNeutralBuildings = function()
        local permanent, charged, artifact = {}, {}, {}
        for level = 0, MAX_ITEM_LEVEL do
            permanent[level] = false
            charged[level] = false
            artifact[level] = false
        end
        bjset('bj_stockAllowedPermanent', permanent)
        bjset('bj_stockAllowedCharged', charged)
        bjset('bj_stockAllowedArtifact', artifact)
        C.SetAllItemTypeSlots(B.bj_MAX_STOCK_ITEM_SLOTS or 11)
        C.SetAllUnitTypeSlots(B.bj_MAX_STOCK_UNIT_SLOTS or 11)
        local timer = C.CreateTimer()
        bjset('bj_stockUpdateTimer', timer)
        C.TimerStart(timer, B.bj_STOCK_RESTOCK_INITIAL_DELAY or 120.0, false,
            function() B.StartStockUpdates() end)
        local trig = C.CreateTrigger()
        bjset('bj_stockItemPurchased', trig)
        C.TriggerRegisterPlayerUnitEvent(trig, C.Player(C.PLAYER_NEUTRAL_PASSIVE or 15),
            C.EVENT_PLAYER_UNIT_SELL_ITEM or 271, nil)
        C.TriggerAddAction(trig, function() B.RemovePurchasedItem() end)
    end

    code.InitQueuedTriggers = function()
        local trig = C.CreateTrigger()
        bjset('bj_queuedExecTimeout', trig)
        local timer = bjget 'bj_queuedExecTimeoutTimer'
        if not valid(timer) then
            timer = C.CreateTimer()
            bjset('bj_queuedExecTimeoutTimer', timer)
        end
        C.TriggerRegisterTimerExpireEvent(trig, timer)
        C.TriggerAddAction(trig, function() B.QueuedTriggerDoneBJ() end)
    end

    code.InitRescuableBehaviorBJ = function()
        for index = 0, MAXP - 1 do
            if C.GetPlayerController(C.Player(index)) == (C.MAP_CONTROL_RESCUABLE or 2) then
                B.TryInitRescuableTriggersBJ()
                return
            end
        end
    end

    code.InitSummonableCaps = function()
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if not C.GetPlayerTechResearched(index_player, fourcc('Rhrt'), true) then
                C.SetPlayerTechMaxAllowed(index_player, fourcc('hrtt'), 0)
            end
            if not C.GetPlayerTechResearched(index_player, fourcc('Robk'), true) then
                C.SetPlayerTechMaxAllowed(index_player, fourcc('otbk'), 0)
            end
            C.SetPlayerTechMaxAllowed(index_player, fourcc('uske'), B.bj_MAX_SKELETONS or 25)
        end
    end

    code.IsTriggerQueueEmptyBJ = function()
        return (bjget 'bj_queuedExecTotal' or 0) <= 0
    end

    code.IsTriggerQueuedBJ = function(_, trig)
        H.handle(ctx, trig, 'trigger', 'IsTriggerQueuedBJ')
        local index = B.QueuedTriggerGetIndex(trig)
        return index ~= -1
    end

    code.InitBlizzardGlobals = function()
        ensure_filters()

        -- force presets
        local forces = {}
        for index = 0, MAXS - 1 do
            forces[index] = ctx.handle:create('force', { list = { index }, set = { [index] = true } })
        end
        bjset('bj_FORCE_PLAYER', forces)
        local all = C.CreateForce()
        for index = 0, MAXS - 1 do
            C.ForceAddPlayer(all, C.Player(index))
        end
        bjset('bj_FORCE_ALL_PLAYERS', all)

        -- Cinematic Mode history
        bjset('bj_cineModePriorSpeed', C.GetGameSpeed())
        bjset('bj_cineModePriorFogSetting', C.IsFogEnabled())
        bjset('bj_cineModePriorMaskSetting', C.IsFogMaskEnabled())

        -- Trigger Queue
        local triggers, use_conds = {}, {}
        for index = 0, MAX_Q - 1 do
            triggers[index] = nil
            use_conds[index] = false
        end
        bjset('bj_queuedExecTriggers', triggers)
        bjset('bj_queuedExecUseConds', use_conds)

        -- 单机判定：controller=USER 且 slot=PLAYING 的玩家数恰好为 1
        local user_controlled = 0
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerController(index_player) == C.MAP_CONTROL_USER
                and C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                user_controlled = user_controlled + 1
            end
        end
        bjset('bj_isSinglePlayer', user_controlled == 1)
        ctx.game._code_a_single_player_ready = true

        -- 常驻声音（CreateSoundFromLabel 在本地只建句柄状态）
        local function sound(label)
            return C.CreateSoundFromLabel(label, false, false, false, 10000, 10000)
        end
        bjset('bj_rescueSound', sound 'Rescue')
        bjset('bj_questDiscoveredSound', sound 'QuestNew')
        bjset('bj_questUpdatedSound', sound 'QuestUpdate')
        bjset('bj_questCompletedSound', sound 'QuestCompleted')
        bjset('bj_questFailedSound', sound 'QuestFailed')
        bjset('bj_questHintSound', sound 'Hint')
        bjset('bj_questSecretSound', sound 'SecretFound')
        bjset('bj_questItemAcquiredSound', sound 'ItemReward')
        bjset('bj_questWarningSound', sound 'Warning')
        bjset('bj_victoryDialogSound', sound 'QuestCompleted')
        bjset('bj_defeatDialogSound', sound 'QuestFailed')

        -- 死后延迟挂起腐烂的触发器
        code.DelayedSuspendDecayCreate(ctx)

        -- 版本相关数据
        local v = C.VersionGet()
        if v == (C.VERSION_REIGN_OF_CHAOS or 0) then
            bjset('bj_MELEE_MAX_TWINKED_HEROES', B.bj_MELEE_MAX_TWINKED_HEROES_V0 or 3)
        else
            bjset('bj_MELEE_MAX_TWINKED_HEROES', B.bj_MELEE_MAX_TWINKED_HEROES_V1 or 1)
        end
    end

    code.InitDNCSounds = function()
        bjset('bj_dawnSound', C.CreateSoundFromLabel('RoosterSound', false, false, false, 10000, 10000))
        bjset('bj_duskSound', C.CreateSoundFromLabel('WolfSound', false, false, false, 10000, 10000))
        local tod = C.GAME_STATE_TIME_OF_DAY or 2
        local dawn = B.bj_TOD_DAWN or 6.0
        local dusk = B.bj_TOD_DUSK or 18.0
        local equal = C.EQUAL or 2
        local ge = C.GREATER_THAN_OR_EQUAL or 3
        local lt = C.LESS_THAN or 0

        local trig = C.CreateTrigger()
        bjset('bj_dncSoundsDawn', trig)
        C.TriggerRegisterGameStateEvent(trig, tod, equal, dawn)
        C.TriggerAddAction(trig, function() B.SetDNCSoundsDawn() end)

        trig = C.CreateTrigger()
        bjset('bj_dncSoundsDusk', trig)
        C.TriggerRegisterGameStateEvent(trig, tod, equal, dusk)
        C.TriggerAddAction(trig, function() B.SetDNCSoundsDusk() end)

        trig = C.CreateTrigger()
        bjset('bj_dncSoundsDay', trig)
        C.TriggerRegisterGameStateEvent(trig, tod, ge, dawn)
        C.TriggerRegisterGameStateEvent(trig, tod, lt, dusk)
        C.TriggerAddAction(trig, function() B.SetDNCSoundsDay() end)

        trig = C.CreateTrigger()
        bjset('bj_dncSoundsNight', trig)
        C.TriggerRegisterGameStateEvent(trig, tod, lt, dawn)
        C.TriggerRegisterGameStateEvent(trig, tod, ge, dusk)
        C.TriggerAddAction(trig, function() B.SetDNCSoundsNight() end)
    end

    -----------------------------------------------------------------------
    -- 十三、Melee（近战/对战模式的胜负、残废、初始资源/英雄/单位）
    -----------------------------------------------------------------------
    local function table_global(name)
        local t = bjget(name)
        if type(t) ~= 'table' then
            t = {}
            bjset(name, t)
        end
        return t
    end

    local function ensure_crippled_slot(index, player_proxy)
        local timers = table_global 'bj_crippledTimer'
        local windows = table_global 'bj_crippledTimerWindows'
        local timer = timers[index]
        if not valid(timer) then
            timer = C.CreateTimer()
            timers[index] = timer
        end
        local window = windows[index]
        if not valid(window) then
            window = C.CreateTimerDialog(timer)
            C.TimerDialogSetTitle(window, code.MeleeGetCrippledTimerMessage(ctx, player_proxy))
            windows[index] = window
        end
        return timer, window
    end

    code.MeleeGetAllyStructureCount = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MeleeGetAllyStructureCount')
        local building_count = 0
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if B.PlayersAreCoAllied(player, index_player) then
                building_count = building_count + player_structure_count(index_player)
            end
        end
        return building_count
    end

    code.MeleeGetAllyKeyStructureCount = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MeleeGetAllyKeyStructureCount')
        local key_structs = 0
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if B.PlayersAreCoAllied(player, index_player) then
                key_structs = key_structs + player_key_structure_count(index_player)
            end
        end
        return key_structs
    end

    code.MeleeGetAllyCount = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MeleeGetAllyCount')
        local player_count = 0
        local defeated = bjget('bj_meleeDefeated') or {}
        local player_id = ctx.handle:id_of(player)
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if B.PlayersAreCoAllied(player, index_player)
                and not defeated[player_index]
                and player_id ~= ctx.handle:id_of(index_player) then
                player_count = player_count + 1
            end
        end
        return player_count
    end

    code.MeleePlayerIsOpponent = function(_, player_index, opponent_index)
        local pi = H.integer(player_index, 'MeleePlayerIsOpponent')
        local oi = H.integer(opponent_index, 'MeleePlayerIsOpponent')
        local the_player = C.Player(pi)
        local the_opponent = C.Player(oi)
        if pi == oi then return false end
        if C.GetPlayerSlotState(the_opponent) ~= C.PLAYER_SLOT_STATE_PLAYING then return false end
        local defeated = bjget('bj_meleeDefeated') or {}
        if defeated[oi] then return false end
        if C.GetPlayerAlliance(the_player, the_opponent, C.ALLIANCE_PASSIVE or 0) then
            if C.GetPlayerAlliance(the_opponent, the_player, C.ALLIANCE_PASSIVE or 0) then
                if C.GetPlayerState(the_player, C.PLAYER_STATE_ALLIED_VICTORY or 8) == 1 then
                    if C.GetPlayerState(the_opponent, C.PLAYER_STATE_ALLIED_VICTORY or 8) == 1 then
                        return false
                    end
                end
            end
        end
        return true
    end

    code.MeleePlayerIsCrippled = function(_, which_player)
        local ally_structures = code.MeleeGetAllyStructureCount(ctx, which_player)
        local ally_key_structures = code.MeleeGetAllyKeyStructureCount(ctx, which_player)
        return (ally_structures > 0) and (ally_key_structures <= 0)
    end

    code.MeleeCheckForVictors = function()
        local opponentless_players = C.CreateForce()
        local game_over = false
        local defeated = bjget('bj_meleeDefeated') or {}
        for player_index = 0, MAXP - 1 do
            if not defeated[player_index] then
                for opponent_index = 0, MAXP - 1 do
                    if code.MeleePlayerIsOpponent(ctx, player_index, opponent_index) then
                        return C.CreateForce()
                    end
                end
                C.ForceAddPlayer(opponentless_players, C.Player(player_index))
                game_over = true
            end
        end
        bjset('bj_meleeGameOver', game_over)
        return opponentless_players
    end

    code.MeleeDoDefeat = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MeleeDoDefeat')
        local defeated = table_global 'bj_meleeDefeated'
        defeated[C.GetPlayerId(player)] = true
        B.RemovePlayerPreserveUnitsBJ(player, C.PLAYER_GAME_RESULT_DEFEAT, false)
    end

    code.MeleeDoDefeatEnum = function()
        local the_player = C.GetEnumPlayer()
        C.CachePlayerHeroData(the_player)
        code.MakeUnitsPassiveForTeam(ctx, the_player)
        code.MeleeDoDefeat(ctx, the_player)
    end

    code.MeleeDoDrawEnum = function()
        local the_player = C.GetEnumPlayer()
        C.CachePlayerHeroData(the_player)
        B.RemovePlayerPreserveUnitsBJ(the_player, C.PLAYER_GAME_RESULT_TIE or 2, false)
    end

    code.MeleeDoLeave = function(_, which_player)
        local player = H.handle(ctx, which_player, 'player', 'MeleeDoLeave')
        if C.GetIntegerGameState(C.GAME_STATE_DISCONNECTED or 1) ~= 0 then
            code.GameOverDialogBJ(ctx, player, true)
        else
            local defeated = table_global 'bj_meleeDefeated'
            defeated[C.GetPlayerId(player)] = true
            B.RemovePlayerPreserveUnitsBJ(player, C.PLAYER_GAME_RESULT_DEFEAT, true)
        end
    end

    code.MeleeDoVictoryEnum = function()
        local the_player = C.GetEnumPlayer()
        local player_index = C.GetPlayerId(the_player)
        local victoried = table_global 'bj_meleeVictoried'
        if not victoried[player_index] then
            victoried[player_index] = true
            C.CachePlayerHeroData(the_player)
            B.RemovePlayerPreserveUnitsBJ(the_player, C.PLAYER_GAME_RESULT_VICTORY, false)
        end
    end

    code.MeleeCheckForLosersAndVictors = function()
        if bjget 'bj_meleeGameOver' then return end
        if C.GetIntegerGameState(C.GAME_STATE_DISCONNECTED or 1) ~= 0 then
            bjset('bj_meleeGameOver', true)
            return
        end
        local defeated_players = C.CreateForce()
        local defeated = table_global 'bj_meleeDefeated'
        local victoried = table_global 'bj_meleeVictoried'
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if not defeated[player_index] and not victoried[player_index] then
                if code.MeleeGetAllyStructureCount(ctx, index_player) <= 0 then
                    C.ForceAddPlayer(defeated_players, index_player)
                    defeated[player_index] = true
                end
            end
        end
        local victorious_players = code.MeleeCheckForVictors(ctx)
        C.ForForce(defeated_players, function() code.MeleeDoDefeatEnum(ctx) end)
        C.ForForce(victorious_players, function() code.MeleeDoVictoryEnum(ctx) end)
        if bjget 'bj_meleeGameOver' then
            code.MeleeRemoveObservers(ctx)
        end
    end

    code.MeleeRemoveObservers = function()
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if C.IsPlayerObserver(index_player) then
                B.RemovePlayerPreserveUnitsBJ(index_player, C.PLAYER_GAME_RESULT_NEUTRAL or 3, false)
            end
        end
    end

    code.MeleeExposePlayer = function(_, which_player, expose)
        local player = H.handle(ctx, which_player, 'player', 'MeleeExposePlayer')
        local to_expose_to = C.CreateForce()
        C.CripplePlayer(player, to_expose_to, false)
        local exposed = table_global 'bj_playerIsExposed'
        exposed[C.GetPlayerId(player)] = H.boolean(expose, 'MeleeExposePlayer')
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if not B.PlayersAreCoAllied(player, index_player) then
                C.ForceAddPlayer(to_expose_to, index_player)
            end
        end
        C.CripplePlayer(player, to_expose_to, H.boolean(expose, 'MeleeExposePlayer'))
        C.DestroyForce(to_expose_to)
    end

    code.MeleeExposeAllPlayers = function()
        local to_expose_to = C.CreateForce()
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            C.ForceClear(to_expose_to)
            C.CripplePlayer(index_player, to_expose_to, false)
            for other_index = 0, MAXP - 1 do
                local other_player = C.Player(other_index)
                if player_index ~= other_index
                    and not B.PlayersAreCoAllied(index_player, other_player) then
                    C.ForceAddPlayer(to_expose_to, other_player)
                end
            end
            C.CripplePlayer(index_player, to_expose_to, true)
        end
        C.DestroyForce(to_expose_to)
    end

    code.MeleeGetCrippledRevealedMessage = function(_, which_player)
        return C.GetLocalizedString('CRIPPLE_REVEALING_PREFIX')
            .. C.GetPlayerName(which_player)
            .. C.GetLocalizedString('CRIPPLE_REVEALING_POSTFIX')
    end

    local CRIPPLE_WARNING_KEYS = {
        [C.RACE_HUMAN or 1] = 'CRIPPLE_WARNING_HUMAN',
        [C.RACE_ORC or 2] = 'CRIPPLE_WARNING_ORC',
        [C.RACE_NIGHTELF or 4] = 'CRIPPLE_WARNING_NIGHTELF',
        [C.RACE_UNDEAD or 3] = 'CRIPPLE_WARNING_UNDEAD',
    }
    local CRIPPLE_TIMER_KEYS = {
        [C.RACE_HUMAN or 1] = 'CRIPPLE_TIMER_HUMAN',
        [C.RACE_ORC or 2] = 'CRIPPLE_TIMER_ORC',
        [C.RACE_NIGHTELF or 4] = 'CRIPPLE_TIMER_NIGHTELF',
        [C.RACE_UNDEAD or 3] = 'CRIPPLE_TIMER_UNDEAD',
    }

    code.MeleeGetCrippledWarningMessage = function(_, which_player)
        local race = C.GetPlayerRace(which_player)
        local key = CRIPPLE_WARNING_KEYS[race]
        if key then return C.GetLocalizedString(key) end
        return ''
    end

    code.MeleeGetCrippledTimerMessage = function(_, which_player)
        local race = C.GetPlayerRace(which_player)
        local key = CRIPPLE_TIMER_KEYS[race]
        if key then return C.GetLocalizedString(key) end
        return ''
    end

    code.MeleeCheckForCrippledPlayers = function()
        if bjget 'bj_finishSoonAllExposed' then return end
        local crippled = table_global 'bj_playerIsCrippled'
        local exposed = table_global 'bj_playerIsExposed'
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            local is_now_crippled = code.MeleePlayerIsCrippled(ctx, index_player)
            if not crippled[player_index] and is_now_crippled then
                crippled[player_index] = true
                local timer, window = ensure_crippled_slot(player_index, index_player)
                C.TimerStart(timer, B.bj_MELEE_CRIPPLE_TIMEOUT or 120.0, false,
                    function() code.MeleeCrippledPlayerTimeout(ctx) end)
                if is_local_player(index_player) then
                    C.TimerDialogDisplay(window, true)
                    C.DisplayTimedTextToPlayer(index_player, 0.0, 0.0,
                        B.bj_MELEE_CRIPPLE_MSG_DURATION or 20.0,
                        code.MeleeGetCrippledWarningMessage(ctx, index_player))
                end
            elseif crippled[player_index] and not is_now_crippled then
                crippled[player_index] = false
                local timer, window = ensure_crippled_slot(player_index, index_player)
                C.PauseTimer(timer)
                if is_local_player(index_player) then
                    C.TimerDialogDisplay(window, false)
                    if code.MeleeGetAllyStructureCount(ctx, index_player) > 0 then
                        local message
                        if exposed[player_index] then
                            message = C.GetLocalizedString('CRIPPLE_UNREVEALED')
                        else
                            message = C.GetLocalizedString('CRIPPLE_UNCRIPPLED')
                        end
                        C.DisplayTimedTextToPlayer(index_player, 0.0, 0.0,
                            B.bj_MELEE_CRIPPLE_MSG_DURATION or 20.0, message)
                    end
                end
                code.MeleeExposePlayer(ctx, index_player, false)
            end
        end
    end

    code.MeleeCrippledPlayerTimeout = function()
        local expired_timer = C.GetExpiredTimer()
        local timers = bjget 'bj_crippledTimer'
        if type(timers) ~= 'table' then return end
        local player_index = MAXP
        for index = 0, MAXP - 1 do
            if timers[index] ~= nil and timers[index] == expired_timer then
                player_index = index
                break
            end
        end
        if player_index == MAXP then return end
        local exposed_player = C.Player(player_index)
        local _, window = ensure_crippled_slot(player_index, exposed_player)
        if is_local_player(exposed_player) then
            C.TimerDialogDisplay(window, false)
        end
        C.DisplayTimedTextToPlayer(C.GetLocalPlayer(), 0.0, 0.0,
            B.bj_MELEE_CRIPPLE_MSG_DURATION or 20.0,
            code.MeleeGetCrippledRevealedMessage(ctx, exposed_player))
        code.MeleeExposePlayer(ctx, exposed_player, true)
    end

    code.MeleeCheckAddedUnit = function(_, added_unit)
        local added_unit_owner = C.GetOwningPlayer(added_unit)
        local player_index = C.GetPlayerId(added_unit_owner)
        local crippled = bjget 'bj_playerIsCrippled'
        if type(crippled) == 'table' and crippled[player_index] then
            code.MeleeCheckForCrippledPlayers(ctx)
        end
    end

    code.MeleeCheckLostUnit = function(_, lost_unit)
        local lost_unit_owner = C.GetOwningPlayer(lost_unit)
        if player_structure_count(lost_unit_owner) <= 0 then
            code.MeleeCheckForLosersAndVictors(ctx)
        end
        code.MeleeCheckForCrippledPlayers(ctx)
    end

    code.MeleeClearExcessUnit = function()
        local the_unit = C.GetEnumUnit()
        local owner = C.GetPlayerId(C.GetOwningPlayer(the_unit))
        if owner == (C.PLAYER_NEUTRAL_AGGRESSIVE or 12) then
            C.RemoveUnit(the_unit)
        elseif owner == (C.PLAYER_NEUTRAL_PASSIVE or 15) then
            if not C.IsUnitType(the_unit, C.UNIT_TYPE_STRUCTURE or 2) then
                C.RemoveUnit(the_unit)
            end
        end
    end

    code.MeleeClearNearbyUnits = function(_, x, y, range)
        local nearby_units = C.CreateGroup()
        C.GroupEnumUnitsInRange(nearby_units, H.real(x, 'MeleeClearNearbyUnits'),
            H.real(y, 'MeleeClearNearbyUnits'), H.real(range, 'MeleeClearNearbyUnits'), nil)
        C.ForGroup(nearby_units, function() code.MeleeClearExcessUnit(ctx) end)
        C.DestroyGroup(nearby_units)
    end

    code.MeleeClearExcessUnits = function()
        for player_index = 0, MAXP - 1 do
            local index_player = C.Player(player_index)
            if C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                local start = C.GetPlayerStartLocation(index_player)
                code.MeleeClearNearbyUnits(ctx, C.GetStartLocationX(start), C.GetStartLocationY(start),
                    B.bj_MELEE_CLEAR_UNITS_RADIUS or 1500.0)
            end
        end
    end

    code.MeleeEnumFindNearestMine = function()
        local enum_unit = C.GetEnumUnit()
        if C.GetUnitTypeId(enum_unit) == fourcc('ngol') then
            local unit_loc = C.GetUnitLoc(enum_unit)
            local dist = B.DistanceBetweenPoints(unit_loc, bjget 'bj_meleeNearestMineToLoc')
            C.RemoveLocation(unit_loc)
            local best = bjget 'bj_meleeNearestMineDist'
            if best == nil or best < 0.0 or dist < best then
                bjset('bj_meleeNearestMine', enum_unit)
                bjset('bj_meleeNearestMineDist', dist)
            end
        end
    end

    code.MeleeFindNearestMine = function(_, src, range)
        bjset('bj_meleeNearestMine', nil)
        bjset('bj_meleeNearestMineDist', -1.0)
        bjset('bj_meleeNearestMineToLoc', src)
        local nearby_mines = C.CreateGroup()
        C.GroupEnumUnitsInRangeOfLoc(nearby_mines, src, H.real(range, 'MeleeFindNearestMine'), nil)
        C.ForGroup(nearby_mines, function() code.MeleeEnumFindNearestMine(ctx) end)
        C.DestroyGroup(nearby_mines)
        return bjget 'bj_meleeNearestMine'
    end

    code.MeleeGetNearestValueWithin = function(_, val, min_val, max_val)
        local v = H.real(val, 'MeleeGetNearestValueWithin')
        local lo = H.real(min_val, 'MeleeGetNearestValueWithin')
        local hi = H.real(max_val, 'MeleeGetNearestValueWithin')
        if v < lo then return lo end
        if v > hi then return hi end
        return v
    end

    code.MeleeGetLocWithinRect = function(_, src, r)
        local x = code.MeleeGetNearestValueWithin(ctx, C.GetLocationX(src),
            C.GetRectMinX(r), C.GetRectMaxX(r))
        local y = code.MeleeGetNearestValueWithin(ctx, C.GetLocationY(src),
            C.GetRectMinY(r), C.GetRectMaxY(r))
        return C.Location(x, y)
    end

    code.MeleeGetProjectedLoc = function(_, src, targ, distance, delta_angle)
        local src_x = C.GetLocationX(src)
        local src_y = C.GetLocationY(src)
        local direction = math.atan(C.GetLocationY(targ) - src_y, C.GetLocationX(targ) - src_x)
            + H.real(delta_angle, 'MeleeGetProjectedLoc')
        local dist = H.real(distance, 'MeleeGetProjectedLoc')
        return C.Location(src_x + dist * math.cos(direction), src_y + dist * math.sin(direction))
    end

    code.MeleeGrantItemsToHero = function(_, which_unit)
        local owner = C.GetPlayerId(C.GetOwningPlayer(which_unit))
        local twinked = table_global 'bj_meleeTwinkedHeroes'
        local max_heroes = bjget 'bj_MELEE_MAX_TWINKED_HEROES' or 0
        if (twinked[owner] or 0) < max_heroes then
            C.UnitAddItemById(which_unit, fourcc('stwp'))
            twinked[owner] = (twinked[owner] or 0) + 1
        end
    end

    code.MeleeGrantItemsToHiredHero = function()
        code.MeleeGrantItemsToHero(ctx, C.GetSoldUnit())
    end

    code.MeleeGrantItemsToTrainedHero = function()
        code.MeleeGrantItemsToHero(ctx, C.GetTrainedUnit())
    end

    code.MeleeGrantHeroItems = function()
        local twinked = table_global 'bj_meleeTwinkedHeroes'
        for index = 0, MAXS - 1 do twinked[index] = 0 end
        ensure_filters()
        for index = 0, MAXP - 1 do
            local trig = C.CreateTrigger()
            C.TriggerRegisterPlayerUnitEvent(trig, C.Player(index),
                C.EVENT_PLAYER_UNIT_TRAIN_FINISH or 34, bjget 'filterMeleeTrainedUnitIsHeroBJ')
            C.TriggerAddAction(trig, function() code.MeleeGrantItemsToTrainedHero(ctx) end)
        end
        local trig = C.CreateTrigger()
        C.TriggerRegisterPlayerUnitEvent(trig, C.Player(C.PLAYER_NEUTRAL_PASSIVE or 15),
            C.EVENT_PLAYER_UNIT_SELL or 269, bjget 'filterMeleeTrainedUnitIsHeroBJ')
        C.TriggerAddAction(trig, function() code.MeleeGrantItemsToHiredHero(ctx) end)
        bjset('bj_meleeGrantHeroItems', true)
    end

    code.MeleeInitVictoryDefeat = function()
        bjset('bj_finishSoonTimerDialog', C.CreateTimerDialog(nil))
        local trig = C.CreateTrigger()
        C.TriggerRegisterGameEvent(trig, C.EVENT_GAME_TOURNAMENT_FINISH_SOON or 257)
        C.TriggerAddAction(trig, function() B.MeleeTriggerTournamentFinishSoon() end)
        trig = C.CreateTrigger()
        C.TriggerRegisterGameEvent(trig, C.EVENT_GAME_TOURNAMENT_FINISH_NOW or 258)
        C.TriggerAddAction(trig, function() B.MeleeTriggerTournamentFinishNow() end)

        local defeated = table_global 'bj_meleeDefeated'
        local victoried = table_global 'bj_meleeVictoried'
        local crippled = table_global 'bj_playerIsCrippled'
        local exposed = table_global 'bj_playerIsExposed'
        local timers = table_global 'bj_crippledTimer'
        local windows = table_global 'bj_crippledTimerWindows'

        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                defeated[index] = false
                victoried[index] = false
                crippled[index] = false
                exposed[index] = false
                local timer = C.CreateTimer()
                timers[index] = timer
                local window = C.CreateTimerDialog(timer)
                windows[index] = window
                C.TimerDialogSetTitle(window, code.MeleeGetCrippledTimerMessage(ctx, index_player))

                local t = C.CreateTrigger()
                C.TriggerRegisterPlayerUnitEvent(t, index_player,
                    C.EVENT_PLAYER_UNIT_CONSTRUCT_CANCEL or 27, nil)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionConstructCancel() end)

                t = C.CreateTrigger()
                C.TriggerRegisterPlayerUnitEvent(t, index_player,
                    C.EVENT_PLAYER_UNIT_DEATH or 20, nil)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionUnitDeath() end)

                t = C.CreateTrigger()
                C.TriggerRegisterPlayerUnitEvent(t, index_player,
                    C.EVENT_PLAYER_UNIT_CONSTRUCT_START or 26, nil)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionUnitConstructionStart() end)

                t = C.CreateTrigger()
                C.TriggerRegisterPlayerEvent(t, index_player, C.EVENT_PLAYER_DEFEAT or 13)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionPlayerDefeated() end)

                t = C.CreateTrigger()
                C.TriggerRegisterPlayerEvent(t, index_player, C.EVENT_PLAYER_LEAVE or 15)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionPlayerLeft() end)

                t = C.CreateTrigger()
                C.TriggerRegisterPlayerAllianceChange(t, index_player, C.ALLIANCE_PASSIVE or 0)
                C.TriggerRegisterPlayerStateEvent(t, index_player, C.PLAYER_STATE_ALLIED_VICTORY or 8,
                    C.EQUAL or 2, 1.0)
                C.TriggerAddAction(t, function() B.MeleeTriggerActionAllianceChange() end)
            else
                defeated[index] = true
                victoried[index] = false
                if C.IsPlayerObserver(index_player) then
                    local t = C.CreateTrigger()
                    C.TriggerRegisterPlayerEvent(t, index_player, C.EVENT_PLAYER_LEAVE or 15)
                    C.TriggerAddAction(t, function() B.MeleeTriggerActionPlayerLeft() end)
                end
            end
        end
        -- 开局 2 秒后检查一次胜负/残废（给地图加载留时间）
        C.TimerStart(C.CreateTimer(), 2.0, false,
            function() B.MeleeTriggerActionAllianceChange() end)
    end

    code.MeleeRandomHeroLoc = function(_, p, id1, id2, id3, id4, loc)
        local roll
        if C.VersionGet() == (C.VERSION_REIGN_OF_CHAOS or 0) then
            roll = C.GetRandomInt(1, 3)
        else
            roll = C.GetRandomInt(1, 4)
        end
        local pick
        if roll == 1 then pick = id1
        elseif roll == 2 then pick = id2
        elseif roll == 3 then pick = id3
        elseif roll == 4 then pick = id4
        else pick = id1 end
        local hero = C.CreateUnitAtLoc(p, pick, loc, B.bj_UNIT_FACING or 270.0)
        if bjget 'bj_meleeGrantHeroItems' then
            code.MeleeGrantItemsToHero(ctx, hero)
        end
        return hero
    end

    code.MeleeStartingAI = function()
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                local race = C.GetPlayerRace(index_player)
                if C.GetPlayerController(index_player) == C.MAP_CONTROL_COMPUTER then
                    if race == (C.RACE_HUMAN or 1) then
                        B.PickMeleeAI(index_player, 'human.ai', nil, nil)
                    elseif race == (C.RACE_ORC or 2) then
                        B.PickMeleeAI(index_player, 'orc.ai', nil, nil)
                    elseif race == (C.RACE_UNDEAD or 3) then
                        B.PickMeleeAI(index_player, 'undead.ai', nil, nil)
                        local ghoul = bjget 'bj_ghoul'
                        if type(ghoul) == 'table' and valid(ghoul[index]) then
                            C.RecycleGuardPosition(ghoul[index])
                        end
                    elseif race == (C.RACE_NIGHTELF or 4) then
                        B.PickMeleeAI(index_player, 'elf.ai', nil, nil)
                    end
                    B.ShareEverythingWithTeamAI(index_player)
                end
            end
        end
    end

    code.MeleeStartingHeroLimit = function()
        local limit = B.bj_MELEE_HERO_LIMIT or 3
        local per_type = B.bj_MELEE_HERO_TYPE_LIMIT or 1
        local hero_ids = {
            'Hamg', 'Hmkg', 'Hpal', 'Hblm',
            'Obla', 'Ofar', 'Otch', 'Oshd',
            'Edem', 'Ekee', 'Emoo', 'Ewar',
            'Udea', 'Udre', 'Ulic', 'Ucrl',
            'Npbm', 'Nbrn', 'Nngs', 'Nplh', 'Nbst', 'Nalc', 'Ntin', 'Nfir',
        }
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            B.SetPlayerMaxHeroesAllowed(limit, index_player)
            for _, code_text in ipairs(hero_ids) do
                B.ReducePlayerTechMaxAllowed(index_player, fourcc(code_text), per_type)
            end
        end
    end

    code.MeleeStartingResources = function()
        local starting_gold, starting_lumber
        if C.VersionGet() == (C.VERSION_REIGN_OF_CHAOS or 0) then
            starting_gold = B.bj_MELEE_STARTING_GOLD_V0 or 620
            starting_lumber = B.bj_MELEE_STARTING_LUMBER_V0 or 0
        else
            starting_gold = B.bj_MELEE_STARTING_GOLD_V1 or 500
            starting_lumber = B.bj_MELEE_STARTING_LUMBER_V1 or 150
        end
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                C.SetPlayerState(index_player, C.PLAYER_STATE_RESOURCE_GOLD or 1, starting_gold)
                C.SetPlayerState(index_player, C.PLAYER_STATE_RESOURCE_LUMBER or 2, starting_lumber)
            end
        end
    end

    code.MeleeStartingUnits = function()
        C.Preloader('scripts\\SharedMelee.pld')
        for index = 0, MAXP - 1 do
            local index_player = C.Player(index)
            if C.GetPlayerSlotState(index_player) == C.PLAYER_SLOT_STATE_PLAYING then
                local start_loc = C.GetStartLocationLoc(C.GetPlayerStartLocation(index_player))
                local race = C.GetPlayerRace(index_player)
                if race == (C.RACE_HUMAN or 1) then
                    B.MeleeStartingUnitsHuman(index_player, start_loc, true, true, true)
                elseif race == (C.RACE_ORC or 2) then
                    B.MeleeStartingUnitsOrc(index_player, start_loc, true, true, true)
                elseif race == (C.RACE_UNDEAD or 3) then
                    B.MeleeStartingUnitsUndead(index_player, start_loc, true, true, true)
                elseif race == (C.RACE_NIGHTELF or 4) then
                    B.MeleeStartingUnitsNightElf(index_player, start_loc, true, true, true)
                else
                    B.MeleeStartingUnitsUnknownRace(index_player, start_loc, true, true, true)
                end
            end
        end
    end

    -----------------------------------------------------------------------
    -- 注册（A 组 291 个独立实现）
    -----------------------------------------------------------------------
    api:impls_table('jass.code', code)

    local names = {}
    for name in pairs(code) do names[#names + 1] = name end
    table.sort(names)
    R.names = names
    return code
end

return R
