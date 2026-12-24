-- sim/natives/common_meta_ext.lua — 地图 / 战役 / 玩家元数据扩展（66 个 jass.common native）
--
-- 本地没有地图 MPQ、战役菜单、真实 AI 或 UI，所以这里的 native 全部是“状态建模”：
-- 把可观测效果记到 ctx.game 下的独立字段，让脚本能读回、测试能断言，不访问文件系统，
-- 也不启动任何真实 AI / 渲染 / 网络逻辑。
--
-- 状态布局（全部懒初始化，不改 context.lua 的既有字段）：
--
--   ctx.game.meta = {
--     map_name, map_description, map_flags = { [flag] = boolean },
--     tutorial_cleared, disable_restart_mission, do_not_save_replay,
--     default_difficulty,                  -- nil 时回退 ctx.game.difficulty
--     num_players, num_teams,              -- nil 时回退 default_num_players / default_num_teams
--     default_num_players = 12,            -- 0..11 共 12 个非中立玩家槽位
--     default_num_teams = 3,               -- 12 个槽位按 context 的 team 值去重统计（i // 4 => 0..2）
--     cheats = { [cheatName] = true }, cheat_history = {...}, cheat_amounts = {...},
--     ai_difficulty = { [playerIndex] = aidifficulty },  -- GetAIDifficulty 的可选覆盖表
--     cached_heroes = { [playerIndex] = { time, count, heroes = {...} } },
--     ui = { occlusion, user_control, user_ui, interface_visible, interface_fade,
--            reserved_local_hero_buttons, forced_keys = {...}, force_ui_cancel_count,
--            last_forced_key, last_force_ui_cancel_at, interface_last },
--     save = { basic_filename = '', ops = {...} },
--     tournament = { finish_now_rule = 0, finish_now_player_index = nil },
--     crippled = { [playerIndex] = { flag, to_players = {...}, time } },
--     change_level = { map, do_score_screen, time, sequence }, change_levels = {...},
--     tax_rates = { [srcIndex][otherIndex][resource] = rate },
--     left_players = { [playerIndex] = { result, time, count } },
--     unit_owner_transfers = { { from, to, moved, time }, ... },
--   }
--   ctx.game.campaign = {
--     available = { [campaign] = boolean },
--     missions = { [campaign] = { [mission] = boolean } },
--     buttons = { [button] = boolean },
--     menu_race, menu_race_ex, force_select_screen, force_select_count, force_select_at,
--   }
--   ctx.game.start_locations = {
--     defined = { [index] = { x, y } },
--     prio_count = { [index] = n },
--     prio = { [index] = { [slot] = { other, prio } } },
--   }
--   ctx.game.ai = {
--     players = { [playerIndex] = { mode, script, paused, difficulty, started_at, commands } },
--     history = { { player, mode, script, time }, ... },
--     commands = { { player, command, data, time }, ... },
--   }
--
-- 额外覆盖（为读回一致性；在 66 个目标函数之外，只改本文件）：
--   * GetPlayerTaxRate：common_game.lua 里恒返回 0，这里改为读 SetPlayerTaxRate 写入的税率表，
--     让 SetPlayerTaxRate/GetPlayerTaxRate 往返一致（按 source -> other -> resource 方向存储）。
--   * SetPlayers / SetTeams：common_game.lua 里是空实现，这里让 GetPlayers / GetTeams 可改可读；
--     未设置时默认按 context 的 12 个非中立玩家槽位 / 4 个 team 值统计。
--
-- 与真实魔兽的差异（均为有意简化）：
--   * ChangeLevel / CopySaveGame / RemoveSaveDirectory / RenameSaveDirectory 不访问真实文件系统：
--     只记录请求并写日志；三个存档目录/复制操作返回 false（与 common_core 的 SaveGame 一致）。
--   * 开始位置没有真实地图数据：未 Define 时按与 bj.lua 相同的 4x4 网格回退
--     （x = -3072 + (i % 4) * 2048, y = -3072 + (i // 4) * 2048），保证 GetStartLocation* 稳定可复现。
--   * GetPlayers 默认 12（context 里 0..11 共 12 个非中立槽位），GetTeams 默认 3（team 0..2）；
--     不是按 --players 在线人数计算。真实值由地图的 SetPlayers/SetTeams 决定。
--   * GetStartLocPrioSlot 未设置时返回 -1（“无此槽位”）；GetStartLocPrio 未设置时返回 MAP_LOC_PRIO_NOT。
--   * StartMeleeAI / StartCampaignAI / PauseCompAI / CommandAI 只记录状态，不执行 AI 脚本；
--     GetAIDifficulty 默认按 ctx.game.difficulty 映射（EASY→NEWBIE，NORMAL/HARD→NORMAL，INSANE→INSANE），
--     可在 ctx.game.ai.players[pid].difficulty 里按玩家覆盖。
--   * Cheat 大小写不敏感；资源类（greedisgood/keysersoze/leafittome）累加并作用于本地玩家（Player(0)），
--     其余常见作弊按“再次输入即关闭”的开关语义切换；未知字符串只记录为一次请求，不改变状态。
--     IsNoDefeatCheat 读 strengthandhonor，IsNoVictoryCheat 读 itvexesme。
--   * RemovePlayer 只标记离开：online=false、has_left=true、slot_state=PLAYER_SLOT_STATE_LEFT、
--     把 gameResult 写进 PLAYER_STATE_GAME_RESULT，不销毁 player 句柄、不移除单位。
--     context.lua 初始化已使用 common.j 枚举（PLAYING=1）；这里按常量写 LEFT=2。
--   * IsPlayerAlly/IsPlayerEnemy 完全沿用 common_game.lua 的 is_ally 规则：自己/任一 alliance
--     标志为真/同 team 即同盟；非同盟即敌人（同一玩家不算敌人，与 ForceEnumEnemies 一致）。
--   * SetPlayerRacePreference 仍由 common_game.lua 写入 st.race；这里把 st.race 当作
--     RACE_PREF_* 位掩码做成员判断，RACE_PREF_USER_SELECTABLE 由 SetPlayerRaceSelectable 控制。
--   * 战役可用性 / 自定义按钮 / 菜单种族等只存状态，没有真实菜单；GetDefaultDifficulty 与
--     ctx.game.difficulty（当前游戏难度）是两套独立字段，互不同步。
--   * CachePlayerHeroData 仅保存英雄属性快照（不写存档，不移动单位）。
--   * 锦标赛 GetTournamentFinishNowRule/Player 无真实赛事宿主；默认 rule=0、玩家 nil，
--     可在 ctx.game.meta.tournament 里注入 finish_now_rule / finish_now_player_index 供脚本读取。

local H = require 'sim.check'

local R = {}

local START_LOC_STATE_ID = 0xFFFF0004
local META_STATE_ID = 0xFFFF0005
local CAMPAIGN_STATE_ID = 0xFFFF0006
local META_UI_STATE_ID = 0xFFFF0007
local META_MIGRATED_KEYS = {
    'map_name', 'map_description', 'tutorial_cleared', 'disable_restart_mission',
    'do_not_save_replay', 'do_not_save_replay_at', 'num_players', 'num_teams',
    'default_num_players', 'default_num_teams', 'default_difficulty',
}
local META_MIGRATED_SET = {}
for _, key in ipairs(META_MIGRATED_KEYS) do META_MIGRATED_SET[key] = true end
local META_PROXIES = setmetatable({}, { __mode = 'k' })
local UI_PROXIES = setmetatable({}, { __mode = 'k' })
local CAMPAIGN_PROXIES = setmetatable({}, { __mode = 'k' })
local UI_MIGRATED_KEYS = {
    'occlusion', 'user_control', 'user_ui', 'reserved_local_hero_buttons',
    'interface_visible', 'interface_fade', 'last_forced_key',
    'force_ui_cancel_count', 'last_force_ui_cancel_at',
}
local UI_MIGRATED_SET = {}
for _, key in ipairs(UI_MIGRATED_KEYS) do UI_MIGRATED_SET[key] = true end
local CAMPAIGN_MIGRATED_KEYS = {
    'menu_race', 'menu_race_ex', 'force_select_screen',
    'force_select_count', 'force_select_at',
}
local CAMPAIGN_MIGRATED_SET = {}
for _, key in ipairs(CAMPAIGN_MIGRATED_KEYS) do CAMPAIGN_MIGRATED_SET[key] = true end

local function make_ui_proxy(ctx, raw)
    local vm = ctx.handle.vm
    local id = META_UI_STATE_ID
    for _, key in ipairs(UI_MIGRATED_KEYS) do
        if vm:obj_get_field(id, key) == nil and raw[key] ~= nil then
            vm:obj_set_field(id, key, raw[key])
        end
    end
    if type(raw.forced_keys) == 'table' then
        local count = 0
        for i, entry in ipairs(raw.forced_keys) do
            local key = 'forced_key:' .. i .. ':key'
            if vm:obj_get_field(id, key) == nil then
                vm:obj_set_field(id, key, entry.key or '')
                vm:obj_set_field(id, 'forced_key:' .. i .. ':time', entry.time or 0.0)
            end
            count = i
        end
        if vm:obj_get_field(id, 'forced_keys_count') == nil and count > 0 then
            vm:obj_set_field(id, 'forced_keys_count', count)
        end
    end
    local forced_keys = setmetatable({}, {
        __len = function()
            local count = vm:obj_get_field(id, 'forced_keys_count')
            if type(count) == 'number' then return count end
            return 0
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            local key = vm:obj_get_field(id, 'forced_key:' .. index .. ':key')
            if key == nil then return nil end
            return {
                key = key,
                time = vm:obj_get_field(id, 'forced_key:' .. index .. ':time') or 0.0,
            }
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:obj_set_field(id, 'forced_key:' .. index .. ':key', nil)
                vm:obj_set_field(id, 'forced_key:' .. index .. ':time', nil)
                return
            end
            vm:obj_set_field(id, 'forced_key:' .. index .. ':key', value.key or '')
            vm:obj_set_field(id, 'forced_key:' .. index .. ':time', value.time or 0.0)
            local count = vm:obj_get_field(id, 'forced_keys_count')
            if type(count) ~= 'number' or count < index then
                vm:obj_set_field(id, 'forced_keys_count', index)
            end
        end,
    })
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'forced_keys' then return forced_keys end
            if key == 'interface_last' then
                if vm:obj_get_field(id, 'interface_last:exists') == true then
                    return {
                        visible = vm:obj_get_field(id, 'interface_last:visible') == true,
                        fade = vm:obj_get_field(id, 'interface_last:fade') or 0.0,
                        time = vm:obj_get_field(id, 'interface_last:time') or 0.0,
                    }
                end
                return raw.interface_last
            end
            if UI_MIGRATED_SET[key] then
                local value = vm:obj_get_field(id, key)
                if value ~= nil then return value end
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'interface_last' then
                if value == nil then
                    vm:obj_clear_prefix(id, 'interface_last:')
                    return
                end
                vm:obj_set_field(id, 'interface_last:exists', true)
                vm:obj_set_field(id, 'interface_last:visible', value.visible and true or false)
                vm:obj_set_field(id, 'interface_last:fade', value.fade or 0.0)
                vm:obj_set_field(id, 'interface_last:time', value.time or 0.0)
                return
            end
            if UI_MIGRATED_SET[key] then
                vm:obj_set_field(id, key, value)
                return
            end
            raw[key] = value
        end,
    })
    UI_PROXIES[proxy] = true
    return proxy
end

local function make_campaign_proxy(ctx, raw)
    local vm = ctx.handle.vm
    local id = CAMPAIGN_STATE_ID
    for _, key in ipairs(CAMPAIGN_MIGRATED_KEYS) do
        if vm:obj_get_field(id, key) == nil and raw[key] ~= nil then
            vm:obj_set_field(id, key, raw[key])
        end
    end
    if type(raw.available) == 'table' then
        for n, value in pairs(raw.available) do
            local key = 'available:' .. tostring(n)
            if vm:obj_get_field(id, key) == nil then
                vm:obj_set_field(id, key, value and true or false)
            end
        end
    end
    if type(raw.buttons) == 'table' then
        for n, value in pairs(raw.buttons) do
            local key = 'button:' .. tostring(n)
            if vm:obj_get_field(id, key) == nil then
                vm:obj_set_field(id, key, value and true or false)
            end
        end
    end
    if type(raw.missions) == 'table' then
        for campaign_index, missions in pairs(raw.missions) do
            if type(missions) == 'table' then
                for mission_index, value in pairs(missions) do
                    local key = 'mission:' .. tostring(campaign_index) .. ':'
                        .. tostring(mission_index)
                    if vm:obj_get_field(id, key) == nil then
                        vm:obj_set_field(id, key, value and true or false)
                    end
                end
            end
        end
    end
    local available = setmetatable({}, {
        __index = function(_, n)
            return vm:obj_get_field(id, 'available:' .. tostring(n)) == true
        end,
        __newindex = function(_, n, value)
            vm:obj_set_field(id, 'available:' .. tostring(n), value and true or false)
        end,
    })
    local buttons = setmetatable({}, {
        __index = function(_, n)
            return vm:obj_get_field(id, 'button:' .. tostring(n)) == true
        end,
        __newindex = function(_, n, value)
            vm:obj_set_field(id, 'button:' .. tostring(n), value and true or false)
        end,
    })
    local mission_rows = {}
    local missions = setmetatable({}, {
        __index = function(_, campaign_index)
            local existing = mission_rows[campaign_index]
            if existing then return existing end
            local row = setmetatable({}, {
                __index = function(_, mission_index)
                    return vm:obj_get_field(id, 'mission:' .. tostring(campaign_index)
                        .. ':' .. tostring(mission_index)) == true
                end,
                __newindex = function(_, mission_index, value)
                    vm:obj_set_field(id, 'mission:' .. tostring(campaign_index)
                        .. ':' .. tostring(mission_index), value and true or false)
                end,
            })
            mission_rows[campaign_index] = row
            return row
        end,
    })
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'available' then return available end
            if key == 'buttons' then return buttons end
            if key == 'missions' then return missions end
            if CAMPAIGN_MIGRATED_SET[key] then
                local value = vm:obj_get_field(id, key)
                if value ~= nil then return value end
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'available' then
                for n, flag in pairs(value or {}) do
                    vm:obj_set_field(id, 'available:' .. tostring(n), flag and true or false)
                end
                return
            end
            if key == 'buttons' then
                for n, flag in pairs(value or {}) do
                    vm:obj_set_field(id, 'button:' .. tostring(n), flag and true or false)
                end
                return
            end
            if key == 'missions' then
                for campaign_index, row in pairs(value or {}) do
                    for mission_index, flag in pairs(row) do
                        vm:obj_set_field(id, 'mission:' .. tostring(campaign_index)
                            .. ':' .. tostring(mission_index), flag and true or false)
                    end
                end
                return
            end
            if CAMPAIGN_MIGRATED_SET[key] then
                vm:obj_set_field(id, key, value)
                return
            end
            raw[key] = value
        end,
    })
    CAMPAIGN_PROXIES[proxy] = true
    return proxy
end

-- Map metadata VM fields live under a fixed state id; the meta table is a
-- proxy over a raw backing table so all non-migrated nested state (ui/save/
-- campaign/etc) keeps working unchanged while migrated fields are VM-backed.
local function make_meta_proxy(ctx, raw)
    local vm = ctx.handle.vm
    local id = META_STATE_ID
    if type(raw.ui) == 'table' and not UI_PROXIES[raw.ui] then
        raw.ui = make_ui_proxy(ctx, raw.ui)
    end
    for _, key in ipairs(META_MIGRATED_KEYS) do
        if vm:obj_get_field(id, key) == nil and raw[key] ~= nil then
            vm:obj_set_field(id, key, raw[key])
        end
    end
    if type(raw.map_flags) == 'table' then
        for flag, value in pairs(raw.map_flags) do
            local key = 'map_flag:' .. tostring(flag)
            if vm:obj_get_field(id, key) == nil then
                vm:obj_set_field(id, key, value and true or false)
            end
        end
    end
    local map_flags = setmetatable({}, {
        __index = function(_, flag)
            return vm:obj_get_field(id, 'map_flag:' .. tostring(flag)) == true
        end,
        __newindex = function(_, flag, value)
            vm:obj_set_field(id, 'map_flag:' .. tostring(flag), value and true or false)
        end,
    })
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'map_flags' then return map_flags end
            if META_MIGRATED_SET[key] then
                local value = vm:obj_get_field(id, key)
                if value ~= nil then return value end
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'map_flags' then
                if value == nil then
                    vm:obj_clear_prefix(id, 'map_flag:')
                    return
                end
                for flag, flag_value in pairs(value) do
                    vm:obj_set_field(id, 'map_flag:' .. tostring(flag),
                        flag_value and true or false)
                end
                return
            end
            if META_MIGRATED_SET[key] then
                vm:obj_set_field(id, key, value)
                return
            end
            raw[key] = value
        end,
    })
    META_PROXIES[proxy] = true
    return proxy
end

-- Start locations live in VM object fields under a fixed state id; the SIM
-- ctx.game.start_locations table is a live proxy for direct reads/writes.
local function make_start_locations_proxy(ctx)
    local vm = ctx.handle.vm
    local id = START_LOC_STATE_ID
    local defined = setmetatable({}, {
        __index = function(_, index)
            local prefix = 'defined:' .. tostring(index) .. ':'
            local x = vm:obj_get_field(id, prefix .. 'x')
            if x == nil then return nil end
            return { x = x, y = vm:obj_get_field(id, prefix .. 'y') or 0.0 }
        end,
        __newindex = function(_, index, value)
            local prefix = 'defined:' .. tostring(index) .. ':'
            if value == nil then
                vm:obj_set_field(id, prefix .. 'x', nil)
                vm:obj_set_field(id, prefix .. 'y', nil)
                return
            end
            vm:obj_set_field(id, prefix .. 'x', value.x)
            vm:obj_set_field(id, prefix .. 'y', value.y)
        end,
    })
    local prio_count = setmetatable({}, {
        __index = function(_, index)
            return vm:obj_get_field(id, 'prio_count:' .. tostring(index))
        end,
        __newindex = function(_, index, value)
            vm:obj_set_field(id, 'prio_count:' .. tostring(index), value)
        end,
    })
    local prio_rows = {}
    local prio = setmetatable({}, {
        __index = function(_, index)
            local existing = prio_rows[index]
            if existing then return existing end
            local row = setmetatable({}, {
                __index = function(_, slot)
                    local prefix = 'prio:' .. tostring(index) .. ':' .. tostring(slot) .. ':'
                    local other = vm:obj_get_field(id, prefix .. 'other')
                    if other == nil then return nil end
                    return {
                        other = other,
                        prio = vm:obj_get_field(id, prefix .. 'prio') or 2,
                    }
                end,
                __newindex = function(_, slot, value)
                    local prefix = 'prio:' .. tostring(index) .. ':' .. tostring(slot) .. ':'
                    if value == nil then
                        vm:obj_set_field(id, prefix .. 'other', nil)
                        vm:obj_set_field(id, prefix .. 'prio', nil)
                        return
                    end
                    vm:obj_set_field(id, prefix .. 'other', value.other)
                    vm:obj_set_field(id, prefix .. 'prio', value.prio)
                end,
            })
            prio_rows[index] = row
            return row
        end,
    })
    return { defined = defined, prio_count = prio_count, prio = prio }
end

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}

    -- 常量兜底（api_db 中均存在；兜底仅防数据库裁剪）
    local MAP_LOC_PRIO_NOT = C.MAP_LOC_PRIO_NOT or 2
    local RACE_PREF_USER_SELECTABLE = C.RACE_PREF_USER_SELECTABLE or 64
    local PLAYER_STATE_OBSERVER = C.PLAYER_STATE_OBSERVER or 11
    local PLAYER_STATE_OBSERVER_ON_DEATH = C.PLAYER_STATE_OBSERVER_ON_DEATH or 10
    local PLAYER_STATE_GAME_RESULT = C.PLAYER_STATE_GAME_RESULT or 0
    local PLAYER_STATE_RESOURCE_GOLD = C.PLAYER_STATE_RESOURCE_GOLD or 1
    local PLAYER_STATE_RESOURCE_LUMBER = C.PLAYER_STATE_RESOURCE_LUMBER or 2
    local PLAYER_SLOT_STATE_LEFT = C.PLAYER_SLOT_STATE_LEFT or 2
    local AI_DIFFICULTY_NEWBIE = C.AI_DIFFICULTY_NEWBIE or 0
    local AI_DIFFICULTY_NORMAL = C.AI_DIFFICULTY_NORMAL or 1
    local AI_DIFFICULTY_INSANE = C.AI_DIFFICULTY_INSANE or 2
    local VERSION_REIGN_OF_CHAOS = C.VERSION_REIGN_OF_CHAOS or 0
    local VERSION_FROZEN_THRONE = C.VERSION_FROZEN_THRONE or 1
    local RACE_HUMAN = C.RACE_HUMAN or 1

    -- common_game.lua 里 SetPlayers/SetTeams 是空实现；先保存旧实现，覆盖时仍调用它以免丢失未来挂钩
    local prev_set_players = api:impl_of('jass.common', 'SetPlayers')
    local prev_set_teams = api:impl_of('jass.common', 'SetTeams')

    -------------------------------------------------------------------
    -- 通用校验 / 状态懒初始化
    -------------------------------------------------------------------
    local function player_st(player, where)
        local proxy = H.handle(ctx, player, 'player', where)
        local st = ctx:player_state(proxy)
        if not st then error(where .. ': 无效玩家', 3) end
        return st, proxy
    end

    local function new_meta()
        -- 默认队伍数：按 context 的 12 个非中立槽位的 team 值去重（i // 4，默认 0..2 => 3）
        local teams, team_count = {}, 0
        for i = 0, 11 do
            local st = ctx.player_by_id and ctx.player_by_id[i]
            -- At install time player states may not be materialized yet; fall back to
            -- the context default team layout (i // 4, i.e. three teams for 12 slots).
            local team = st and st.team or (i // 4)
            if not teams[team] then
                teams[team] = true
                team_count = team_count + 1
            end
        end
        return {
            map_name = rawget(_G, 'MAPNAME') or (ctx.cfg and ctx.cfg.map_name) or 'SimMap',
            map_description = '',
            map_flags = {},
            tutorial_cleared = false,
            disable_restart_mission = false,
            do_not_save_replay = false,
            do_not_save_replay_at = nil,
            default_difficulty = nil,
            num_players = nil,
            num_teams = nil,
            default_num_players = 12,
            default_num_teams = team_count,
            cheats = {},
            cheat_history = {},
            cheat_amounts = {},
            cached_heroes = {},
            ui = {
                occlusion = true,
                user_control = true,
                user_ui = true,
                interface_visible = true,
                interface_fade = 0.0,
                reserved_local_hero_buttons = 0,
                forced_keys = {},
                force_ui_cancel_count = 0,
                last_forced_key = nil,
                last_force_ui_cancel_at = nil,
                interface_last = nil,
            },
            save = { basic_filename = '', ops = {} },
            tournament = { finish_now_rule = 0, finish_now_player_index = nil },
            crippled = {},
            change_level = nil,
            change_levels = {},
            change_level_serial = 0,
            tax_rates = {},
            left_players = {},
            unit_owner_transfers = {},
        }
    end

    local function meta()
        local m = ctx.game.meta
        if not m then
            m = new_meta()
        end
        if not META_PROXIES[m] then
            m = make_meta_proxy(ctx, m)
            ctx.game.meta = m
        end
        if m.map_flags == nil or m.ui == nil or m.cheats == nil or m.tournament == nil then
            -- 兼容脚本/测试预先写入 ctx.game.meta 的部分字段：把缺省项补齐
            local base = new_meta()
            for key, value in pairs(base) do
                if m[key] == nil then m[key] = value end
            end
            for _, key in ipairs { 'ui', 'save', 'tournament' } do
                if type(m[key]) == 'table' then
                    for k, v in pairs(base[key]) do
                        if m[key][k] == nil then m[key][k] = v end
                    end
                end
            end
        end
        return m
    end

    local function ui_state()
        local m = meta()
        local u = m.ui
        if not u then
            u = {
                occlusion = true,
                user_control = true,
                user_ui = true,
                interface_visible = true,
                interface_fade = 0.0,
                reserved_local_hero_buttons = 0,
                forced_keys = {},
                force_ui_cancel_count = 0,
            }
            m.ui = u
        end
        if not UI_PROXIES[u] then
            u = make_ui_proxy(ctx, u)
            m.ui = u
        end
        return u
    end

    local function save_state()
        local m = meta()
        if not m.save then m.save = { basic_filename = '', ops = {} } end
        return m.save
    end

    local function campaign()
        local c = ctx.game.campaign
        if not c then
            c = {
                available = {},
                missions = {},
                buttons = {},
                menu_race = RACE_HUMAN,
                menu_race_ex = 0,
                force_select_screen = false,
                force_select_count = 0,
                force_select_at = nil,
            }
            ctx.game.campaign = c
        else
            c.available = c.available or {}
            c.missions = c.missions or {}
            c.buttons = c.buttons or {}
            if c.menu_race == nil then c.menu_race = RACE_HUMAN end
            if c.menu_race_ex == nil then c.menu_race_ex = 0 end
        end
        if not CAMPAIGN_PROXIES[c] then
            c = make_campaign_proxy(ctx, c)
            ctx.game.campaign = c
        end
        return c
    end

    local function start_locations()
        local s = ctx.game.start_locations
        if not s then
            s = make_start_locations_proxy(ctx)
            ctx.game.start_locations = s
        end
        return s
    end

    -- 未定义起点时的确定性回退：与 bj.lua 的 GetPlayerStartLocationX/Y 回退网格一致。
    -- 真实魔兽会读取地图里的出生点（MPQ 数据），本地没有，只能用可复现的 4x4 网格。
    local function default_start_xy(index)
        if index >= 0 and index < 16 then
            return -3072.0 + (index % 4) * 2048.0, -3072.0 + (index // 4) * 2048.0
        end
        return 0.0, 0.0
    end

    local function start_xy(index)
        local s = start_locations()
        local entry = s.defined[index]
        if entry then return entry.x, entry.y end
        return default_start_xy(index)
    end

    local function ai_state()
        local a = ctx.game.ai
        if not a then
            a = { players = {}, history = {}, commands = {} }
            ctx.game.ai = a
        end
        -- 脚本/测试可能只注入 ctx.game.ai.players[pid].difficulty，这里补全其余子表
        a.players = a.players or {}
        a.history = a.history or {}
        a.commands = a.commands or {}
        return a
    end

    local function ai_player(pid)
        local a = ai_state()
        local rec = a.players[pid]
        if not rec then
            rec = { mode = nil, script = '', paused = false, difficulty = nil, started_at = nil, commands = {} }
            a.players[pid] = rec
        end
        rec.commands = rec.commands or {}
        return rec
    end

    -------------------------------------------------------------------
    -- 玩家关系 / 观察者 / 种族偏好 / 玩家数量 / 税率
    -------------------------------------------------------------------
    local function is_ally_state(a, b)
        -- 与 common_game.lua 的 is_ally 完全一致（ForceEnumAllies/Enemies 也用同一套规则）
        if a.index == b.index then return true end
        local alliance = a.alliance and a.alliance[b.index]
        if alliance then
            for _, flag in pairs(alliance) do
                if flag then return true end
            end
        end
        return a.team ~= nil and a.team == b.team
    end

    common.IsPlayerAlly = function(_, player, other_player)
        local a = player_st(player, 'IsPlayerAlly')
        local b = player_st(other_player, 'IsPlayerAlly')
        return is_ally_state(a, b)
    end

    common.IsPlayerEnemy = function(_, player, other_player)
        local a = player_st(player, 'IsPlayerEnemy')
        local b = player_st(other_player, 'IsPlayerEnemy')
        -- 与 common_game.ForceEnumEnemies 一致：非同盟即敌人（同一玩家不算敌人）
        return not is_ally_state(a, b)
    end

    common.IsPlayerObserver = function(_, player)
        local st = player_st(player, 'IsPlayerObserver')
        local ps = st.player_state or {}
        if (ps[PLAYER_STATE_OBSERVER] or 0) ~= 0 then return true end
        if (ps[PLAYER_STATE_OBSERVER_ON_DEATH] or 0) ~= 0 then return true end
        -- 兼容直接写 player 状态字段的脚本（bj.lua 的 GetPlayerState 回退字段名）
        if st.observer == true or st.observer_on_death == true then return true end
        return false
    end

    local function race_pref_set(st, pref)
        if pref == RACE_PREF_USER_SELECTABLE then
            -- 默认允许在酒馆/选人界面选种族；SetPlayerRaceSelectable(false) 关闭
            if st.race_selectable == false then return false end
            return true
        end
        local mask = st.race or 0
        if type(mask) ~= 'number' then mask = 0 end
        -- RACE_PREF_* 可组合成位掩码（open-realm 行为说明）；按成员关系判断而非相等
        return (mask & pref) ~= 0
    end

    common.IsPlayerRacePrefSet = function(_, player, pref)
        local st = player_st(player, 'IsPlayerRacePrefSet')
        return race_pref_set(st, H.integer(pref, 'IsPlayerRacePrefSet'))
    end

    common.SetPlayerRaceSelectable = function(_, player, value)
        local st = player_st(player, 'SetPlayerRaceSelectable')
        st.race_selectable = H.boolean(value, 'SetPlayerRaceSelectable')
    end

    common.GetPlayers = function()
        local m = meta()
        if m.num_players ~= nil then return m.num_players end
        return m.default_num_players
    end

    -- 额外覆盖：common_game.lua 的 SetPlayers 是空实现；这里让 GetPlayers 可读回。
    common.SetPlayers = function(_, count)
        local n = H.integer(count, 'SetPlayers')
        if n < 0 then n = 0 end
        if prev_set_players then prev_set_players(ctx, count) end
        meta().num_players = n
    end

    common.GetTeams = function()
        local m = meta()
        if m.num_teams ~= nil then return m.num_teams end
        return m.default_num_teams
    end

    -- 额外覆盖：与 SetPlayers 同理。
    common.SetTeams = function(_, count)
        local n = H.integer(count, 'SetTeams')
        if n < 0 then n = 0 end
        if prev_set_teams then prev_set_teams(ctx, count) end
        meta().num_teams = n
    end

    -- SetPlayerTaxRate 的读回（覆盖 common_game.lua 里恒返回 0 的 GetPlayerTaxRate）。
    -- 按 (source, other, whichResource) 方向存储；rate 不做 0..100 裁剪，写入什么读回什么。
    common.GetPlayerTaxRate = function(_, source_player, other_player, which_resource)
        local src = player_st(source_player, 'GetPlayerTaxRate')
        local oth = player_st(other_player, 'GetPlayerTaxRate')
        local res = H.integer(which_resource, 'GetPlayerTaxRate')
        local value = ctx.handle.vm:obj_get_field(META_STATE_ID,
            'tax:' .. src.index .. ':' .. oth.index .. ':' .. res)
        if value == nil then return 0 end
        return value
    end

    common.SetPlayerTaxRate = function(_, source_player, other_player, which_resource, rate)
        local src = player_st(source_player, 'SetPlayerTaxRate')
        local oth = player_st(other_player, 'SetPlayerTaxRate')
        local res = H.integer(which_resource, 'SetPlayerTaxRate')
        local value = H.integer(rate, 'SetPlayerTaxRate')
        ctx.handle.vm:obj_set_field(META_STATE_ID,
            'tax:' .. src.index .. ':' .. oth.index .. ':' .. res, value)
    end

    common.SetPlayerUnitsOwner = function(_, player, new_owner)
        local st, proxy = player_st(player, 'SetPlayerUnitsOwner')
        local target_index = H.integer(new_owner, 'SetPlayerUnitsOwner')
        local from_id = ctx.handle:id_of(proxy)
        local target = ctx:player(target_index)
        local moved = 0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local us = rec.state
            if us.owner and ctx.handle:id_of(us.owner) == from_id then
                us.owner = target
                moved = moved + 1
            end
        end
        local m = meta()
        m.unit_owner_transfers[#m.unit_owner_transfers + 1] = {
            from = st.index, to = target_index, moved = moved, time = ctx:now(),
        }
    end

    common.RemovePlayer = function(_, player, game_result)
        local st = player_st(player, 'RemovePlayer')
        local result = H.integer(game_result, 'RemovePlayer')
        -- 只标记离开，不销毁 player 句柄（真实引擎里 player 句柄同样长期有效）
        st.online = false
        st.has_left = true
        st.slot_state = PLAYER_SLOT_STATE_LEFT
        st.leave_result = result
        st.player_state = st.player_state or {}
        st.player_state[PLAYER_STATE_GAME_RESULT] = result
        local m = meta()
        local prev = m.left_players[st.index]
        m.left_players[st.index] = {
            result = result,
            time = ctx:now(),
            count = (prev and prev.count or 0) + 1,
        }
        local ai = ctx.game.ai and ctx.game.ai.players and ctx.game.ai.players[st.index]
        if ai then ai.paused = true end
    end

    common.CripplePlayer = function(_, player, to_players, flag)
        local st = player_st(player, 'CripplePlayer')
        local fst = H.state(ctx, to_players, 'force', 'CripplePlayer')
        local on = H.boolean(flag, 'CripplePlayer')
        local list = {}
        for i, index in ipairs(fst.list or {}) do list[i] = index end
        meta().crippled[st.index] = { flag = on, to_players = list, time = ctx:now() }
        st.crippled = on
    end

    common.IsUnitInForce = function(_, unit, force)
        local ust = H.state(ctx, unit, 'unit', 'IsUnitInForce')
        local fst = H.state(ctx, force, 'force', 'IsUnitInForce')
        local owner = ust.owner
        if not owner then return false end
        local owner_st = ctx:player_state(owner)
        if not owner_st then return false end
        return fst.set ~= nil and fst.set[owner_st.index] == true
    end

    -------------------------------------------------------------------
    -- AI 状态（不运行真实 AI，只记录模式 / 脚本 / 暂停 / 命令队列 / 难度）
    -------------------------------------------------------------------
    local function start_ai(mode, player, script, where)
        local st = player_st(player, where)
        local text = H.string(script, where)
        local rec = ai_player(st.index)
        rec.mode = mode
        rec.script = text
        rec.started_at = ctx:now()
        rec.paused = false
        local a = ai_state()
        a.history[#a.history + 1] = {
            player = st.index, mode = mode, script = text, time = ctx:now(),
        }
        ctx:log('info', string.format('%s: 玩家 %d 使用脚本 %q（本地只记录 AI 状态，不运行真实 AI）',
            where, st.index, text))
    end

    common.StartMeleeAI = function(_, player, script)
        start_ai('melee', player, script, 'StartMeleeAI')
    end

    common.StartCampaignAI = function(_, player, script)
        start_ai('campaign', player, script, 'StartCampaignAI')
    end

    common.PauseCompAI = function(_, player, pause)
        local st = player_st(player, 'PauseCompAI')
        local rec = ai_player(st.index)
        rec.paused = H.boolean(pause, 'PauseCompAI')
    end

    common.CommandAI = function(_, player, command, data)
        local st = player_st(player, 'CommandAI')
        local cmd = H.integer(command, 'CommandAI')
        local arg = H.integer(data, 'CommandAI')
        local rec = ai_player(st.index)
        local entry = { command = cmd, data = arg, time = ctx:now() }
        rec.commands[#rec.commands + 1] = entry
        local a = ai_state()
        a.commands[#a.commands + 1] = {
            player = st.index, command = cmd, data = arg, time = entry.time,
        }
    end

    -- MAP_DIFFICULTY_* -> AI_DIFFICULTY_*：EASY→NEWBIE，NORMAL/HARD→NORMAL，INSANE→INSANE。
    -- 默认 ctx.game.difficulty = 2(HARD) 因此默认得到 AI_DIFFICULTY_NORMAL，与常规对局一致。
    local function ai_difficulty_from_game()
        local d = ctx.game.difficulty
        if d ~= nil and d <= 0 then return AI_DIFFICULTY_NEWBIE end
        if d ~= nil and d >= 3 then return AI_DIFFICULTY_INSANE end
        return AI_DIFFICULTY_NORMAL
    end

    common.GetAIDifficulty = function(_, player)
        local st = player_st(player, 'GetAIDifficulty')
        local rec = ctx.game.ai and ctx.game.ai.players and ctx.game.ai.players[st.index]
        if rec and rec.difficulty ~= nil then
            -- 允许测试/脚本通过 ctx.game.ai.players[pid].difficulty 覆盖（没有对应 native setter）
            return rec.difficulty
        end
        local m = meta()
        m.ai_difficulty = m.ai_difficulty or {}
        if m.ai_difficulty[st.index] ~= nil then return m.ai_difficulty[st.index] end
        return ai_difficulty_from_game()
    end

    -------------------------------------------------------------------
    -- 版本 / 作弊
    -------------------------------------------------------------------
    -- WARVERSION（默认 1.27a）→ version 枚举：1.00–1.06 为 RoC，1.07 起为 TFT。
    local function parse_version_text(text)
        local lower = tostring(text or ''):lower()
        if lower:find('reign', 1, true) or lower:find('chaos', 1, true) or lower == 'roc' then
            return VERSION_REIGN_OF_CHAOS
        end
        if lower:find('frozen', 1, true) or lower:find('tft', 1, true) then
            return VERSION_FROZEN_THRONE
        end
        local major, minor = lower:match('(%d+)%.(%d+)')
        if major then
            major, minor = tonumber(major), tonumber(minor)
            if major > 1 then return VERSION_FROZEN_THRONE end
            if major == 1 then
                if minor >= 7 then return VERSION_FROZEN_THRONE end
                return VERSION_REIGN_OF_CHAOS
            end
        end
        local single = tonumber(lower:match('^%s*(%d+)%s*$'))
        if single then
            if single >= 2 then return VERSION_FROZEN_THRONE end
            return VERSION_REIGN_OF_CHAOS
        end
        -- 空串 / 无法识别的写法：按现代默认（TFT）处理
        return VERSION_FROZEN_THRONE
    end

    local function current_version()
        local text = rawget(_G, 'WARVERSION')
        if text == nil or text == '' then
            text = ctx.cfg and ctx.cfg.war_version or '1.27a'
        end
        return parse_version_text(text)
    end

    common.VersionGet = function()
        return current_version()
    end

    -- VersionCompatible / VersionSupported：运行中的版本是否支持参数指定的版本
    -- （TFT 同时支持 RoC 与 TFT；RoC 只支持 RoC）。零售引擎两者语义接近，这里给出一致、
    -- 稳定、单调的判定：whichVersion <= 当前版本。
    local function version_supported(which_version, where)
        local v = H.integer(which_version, where)
        if v < 0 then return false end
        return v <= current_version()
    end

    common.VersionCompatible = function(_, which_version)
        return version_supported(which_version, 'VersionCompatible')
    end

    common.VersionSupported = function(_, which_version)
        return version_supported(which_version, 'VersionSupported')
    end

    -- 本地玩家（与 GetLocalPlayer 一致，恒为 Player(0)）的资源增减
    local function add_local_resource(state_id, delta)
        local get = api:impl_of('jass.common', 'GetPlayerState')
        local set = api:impl_of('jass.common', 'SetPlayerState')
        local player = ctx:player(0)
        if get and set then
            local current = tonumber(get(ctx, player, state_id)) or 0
            set(ctx, player, state_id, current + delta)
            return
        end
        local st = ctx:player_state(player)
        if st then
            st.player_state = st.player_state or {}
            st.player_state[state_id] = (st.player_state[state_id] or 0) + delta
        end
    end

    local CHEAT_ALIASES = {
        leafitome = 'leafittome',
        leafittome = 'leafittome',
    }
    local RESOURCE_CHEATS = {
        greedisgood = true, -- 金 + 木
        keysersoze = true,  -- 金
        leafittome = true,  -- 木
    }
    -- 非资源类常见作弊按“再次输入即关闭”的开关语义切换（资源类除外）。
    local TOGGLE_CHEATS = {
        iseedeadpeople = true,
        whosyourdaddy = true,
        strengthandhonor = true,
        itvexesme = true,
        thereisnospoon = true,
        whoisjohngalt = true,
        warpten = true,
        iocainepowder = true,
        pointbreak = true,
        sharpandshiny = true,
        synergetic = true,
        thedudeabides = true,
        tenthleveltaurenchieftain = true,
        unstoppable = true,
    }

    local function parse_cheat(cheat_str, where)
        local raw = H.string(cheat_str, where)
        local word, rest = raw:match('^%s*(%S+)%s*(.-)%s*$')
        if not word then return nil, nil, raw end
        local key = word:lower()
        key = CHEAT_ALIASES[key] or key
        local amount = tonumber((rest or ''):match('^([+-]?%d+)'))
        return key, amount, raw
    end

    local function set_time_of_day_cheat(hour)
        local set_tod = api:impl_of('jass.common', 'SetTimeOfDay')
        if set_tod then set_tod(ctx, hour) end
    end

    common.Cheat = function(_, cheat_str)
        local key, amount, raw = parse_cheat(cheat_str, 'Cheat')
        if not key then return end
        local m = meta()
        local known = RESOURCE_CHEATS[key] or TOGGLE_CHEATS[key] or key == 'allyourbasearebelongtous'
            or key == 'somebodysetusupthebomb' or key == 'daylightssacrifice'
            or key == 'riseandshine' or key == 'lightsout'
        m.cheat_history[#m.cheat_history + 1] = {
            cheat = key, raw = raw, arg = amount, known = known and true or false, time = ctx:now(),
        }
        if key == 'greedisgood' or key == 'keysersoze' or key == 'leafittome' then
            local delta = amount or 500
            if key ~= 'leafittome' then add_local_resource(PLAYER_STATE_RESOURCE_GOLD, delta) end
            if key ~= 'keysersoze' then add_local_resource(PLAYER_STATE_RESOURCE_LUMBER, delta) end
            m.cheats[key] = true
            m.cheat_amounts[key] = (m.cheat_amounts[key] or 0) + delta
        elseif key == 'daylightssacrifice' or key == 'riseandshine' or key == 'lightsout' then
            -- 时间类作弊是一次性的：设置时间后保留开关标记（重复输入也不再切换时间）
            if key == 'daylightssacrifice' then set_time_of_day_cheat(12.0)
            elseif key == 'riseandshine' then set_time_of_day_cheat(6.0)
            else set_time_of_day_cheat(0.0) end
            m.cheats[key] = true
        elseif key == 'allyourbasearebelongtous' or key == 'somebodysetusupthebomb' then
            -- 立即胜利/失败的请求只记录标记，不真的结束对局
            m.cheats[key] = true
        elseif TOGGLE_CHEATS[key] then
            m.cheats[key] = not m.cheats[key]
        else
            -- 未知字符串只记录为一次请求，不改变 cheats 状态
        end
        ctx:log('info', string.format('Cheat: %s（本地只记录作弊状态，不执行真实作弊效果）', raw))
    end

    common.IsNoDefeatCheat = function()
        return meta().cheats.strengthandhonor == true
    end

    common.IsNoVictoryCheat = function()
        return meta().cheats.itvexesme == true
    end

    -------------------------------------------------------------------
    -- 地图 / 战役元数据
    -------------------------------------------------------------------
    common.SetMapName = function(_, name)
        local text = H.string(name, 'SetMapName')
        meta().map_name = text
        -- 同步脚本可见的地图名全局（与 globals.lua 的初始化方式一致）；dispose 时由 globals 还原
        rawset(_G, 'MAPNAME', text)
        rawset(_G, 'SAFEMAPNAME', (text:gsub('[^%w_]', '_')))
    end

    common.SetMapDescription = function(_, description)
        meta().map_description = H.string(description, 'SetMapDescription')
    end

    common.SetMapFlag = function(_, which_flag, value)
        local id = H.integer(which_flag, 'SetMapFlag')
        meta().map_flags[id] = H.boolean(value, 'SetMapFlag')
    end

    common.IsMapFlagSet = function(_, which_flag)
        return meta().map_flags[H.integer(which_flag, 'IsMapFlagSet')] == true
    end

    common.SetTutorialCleared = function(_, cleared)
        meta().tutorial_cleared = H.boolean(cleared, 'SetTutorialCleared')
    end

    common.DisableRestartMission = function(_, flag)
        meta().disable_restart_mission = H.boolean(flag, 'DisableRestartMission')
    end

    common.DoNotSaveReplay = function()
        local m = meta()
        m.do_not_save_replay = true
        m.do_not_save_replay_at = ctx:now()
    end

    common.ChangeLevel = function(_, new_level, do_score_screen)
        local level = H.string(new_level, 'ChangeLevel')
        local score = H.boolean(do_score_screen, 'ChangeLevel')
        local m = meta()
        m.change_level_serial = (m.change_level_serial or 0) + 1
        local entry = {
            map = level,
            do_score_screen = score,
            time = ctx:now(),
            sequence = m.change_level_serial,
        }
        m.change_level = entry
        m.change_levels[#m.change_levels + 1] = entry
        ctx:log('info', string.format(
            '[ChangeLevel] 请求切换地图 %q（doScoreScreen=%s）；本地不会真的换图', level, tostring(score)))
    end

    common.SetCampaignAvailable = function(_, campaign_number, available)
        local n = H.integer(campaign_number, 'SetCampaignAvailable')
        campaign().available[n] = H.boolean(available, 'SetCampaignAvailable')
    end

    common.SetMissionAvailable = function(_, campaign_number, mission_number, available)
        local c = H.integer(campaign_number, 'SetMissionAvailable')
        local mn = H.integer(mission_number, 'SetMissionAvailable')
        local state = campaign()
        state.missions[c] = state.missions[c] or {}
        state.missions[c][mn] = H.boolean(available, 'SetMissionAvailable')
    end

    common.SetCustomCampaignButtonVisible = function(_, which_button, visible)
        local n = H.integer(which_button, 'SetCustomCampaignButtonVisible')
        campaign().buttons[n] = H.boolean(visible, 'SetCustomCampaignButtonVisible')
    end

    common.GetCustomCampaignButtonVisible = function(_, which_button)
        local n = H.integer(which_button, 'GetCustomCampaignButtonVisible')
        return campaign().buttons[n] == true
    end

    common.SetCampaignMenuRace = function(_, race)
        campaign().menu_race = H.integer(race, 'SetCampaignMenuRace')
    end

    common.SetCampaignMenuRaceEx = function(_, campaign_index)
        campaign().menu_race_ex = H.integer(campaign_index, 'SetCampaignMenuRaceEx')
    end

    common.ForceCampaignSelectScreen = function()
        local c = campaign()
        c.force_select_screen = true
        c.force_select_count = (c.force_select_count or 0) + 1
        c.force_select_at = ctx:now()
        ctx:log('info', '[campaign] ForceCampaignSelectScreen（本地没有战役菜单，只记录状态）')
    end

    common.GetDefaultDifficulty = function()
        local m = meta()
        if m.default_difficulty ~= nil then return m.default_difficulty end
        return ctx.game.difficulty or 1
    end

    -- 与 ctx.game.difficulty（GetGameDifficulty 的当前难度）并存且互不同步：
    -- 真实引擎里 DefaultDifficulty 是地图默认值，GameDifficulty 是当前对局难度。
    common.SetDefaultDifficulty = function(_, difficulty)
        meta().default_difficulty = H.integer(difficulty, 'SetDefaultDifficulty')
    end

    -------------------------------------------------------------------
    -- 开始位置 / 出生点优先级
    -------------------------------------------------------------------
    common.DefineStartLocation = function(_, which_start_loc, x, y)
        local index = H.integer(which_start_loc, 'DefineStartLocation')
        local px = H.real(x, 'DefineStartLocation')
        local py = H.real(y, 'DefineStartLocation')
        start_locations().defined[index] = { x = px, y = py }
    end

    common.DefineStartLocationLoc = function(_, which_start_loc, which_location)
        local index = H.integer(which_start_loc, 'DefineStartLocationLoc')
        local loc = H.state(ctx, which_location, 'location', 'DefineStartLocationLoc')
        local px = H.real(loc.x, 'DefineStartLocationLoc')
        local py = H.real(loc.y, 'DefineStartLocationLoc')
        start_locations().defined[index] = { x = px, y = py }
    end

    common.GetStartLocationX = function(_, which_start_location)
        local index = H.integer(which_start_location, 'GetStartLocationX')
        local x = start_xy(index)
        return x
    end

    common.GetStartLocationY = function(_, which_start_location)
        local index = H.integer(which_start_location, 'GetStartLocationY')
        local _, y = start_xy(index)
        return y
    end

    common.GetStartLocationLoc = function(_, which_start_location)
        local index = H.integer(which_start_location, 'GetStartLocationLoc')
        local x, y = start_xy(index)
        -- 每次返回新的 location 句柄，调用方负责 RemoveLocation（与真实引擎一致，不缓存）
        return ctx.handle:create('location', { x = x, y = y, z = 0.0 })
    end

    common.SetStartLocPrioCount = function(_, which_start_loc, prio_slot_count)
        local index = H.integer(which_start_loc, 'SetStartLocPrioCount')
        local n = H.integer(prio_slot_count, 'SetStartLocPrioCount')
        if n < 0 then n = 0 end
        local s = start_locations()
        local old_count = s.prio_count[index] or 0
        -- 缩小槽位数时丢弃越界项，GetStartLocPrio* 对越界槽位一律给默认值
        for slot = n, old_count - 1 do
            local slots = s.prio[index]
            slots[slot] = nil
        end
        s.prio_count[index] = n
    end

    common.SetStartLocPrio = function(_, which_start_loc, prio_slot_index, other_start_loc_index, priority)
        local index = H.integer(which_start_loc, 'SetStartLocPrio')
        local slot = H.integer(prio_slot_index, 'SetStartLocPrio')
        local other = H.integer(other_start_loc_index, 'SetStartLocPrio')
        local prio = H.integer(priority, 'SetStartLocPrio')
        local s = start_locations()
        s.prio[index] = s.prio[index] or {}
        s.prio[index][slot] = { other = other, prio = prio }
        -- 容错：未先调用 SetStartLocPrioCount 时，把槽位数自动扩展到能覆盖该槽位
        if slot >= 0 and (s.prio_count[index] or 0) <= slot then
            s.prio_count[index] = slot + 1
        end
    end

    common.GetStartLocPrioSlot = function(_, which_start_loc, prio_slot_index)
        local index = H.integer(which_start_loc, 'GetStartLocPrioSlot')
        local slot = H.integer(prio_slot_index, 'GetStartLocPrioSlot')
        local s = start_locations()
        local count = s.prio_count[index] or 0
        if slot < 0 or slot >= count then return -1 end
        local entry = s.prio[index] and s.prio[index][slot]
        if not entry then return -1 end
        return entry.other
    end

    common.GetStartLocPrio = function(_, which_start_loc, prio_slot_index)
        local index = H.integer(which_start_loc, 'GetStartLocPrio')
        local slot = H.integer(prio_slot_index, 'GetStartLocPrio')
        local s = start_locations()
        local count = s.prio_count[index] or 0
        if slot < 0 or slot >= count then return MAP_LOC_PRIO_NOT end
        local entry = s.prio[index] and s.prio[index][slot]
        if not entry then return MAP_LOC_PRIO_NOT end
        return entry.prio
    end

    -------------------------------------------------------------------
    -- DefeatCondition（transient 句柄，由脚本 DestroyDefeatCondition 销毁）
    -------------------------------------------------------------------
    common.CreateDefeatCondition = function()
        local condition = ctx.handle:create('defeatcondition', { created_at = ctx:now() })
        local rec = ctx.handle:rec_of(condition)
        local vm = ctx.handle.vm
        vm:obj_set_field(rec.id, 'description', '')
        setmetatable(rec.state, {
            __index = function(t, key)
                if key == 'description' then return vm:obj_get_field(rec.id, 'description') end
                return rawget(t, key)
            end,
            __newindex = function(t, key, value)
                if key == 'description' then
                    vm:obj_set_field(rec.id, 'description', value)
                    return
                end
                rawset(t, key, value)
            end,
        })
        return condition
    end

    common.DefeatConditionSetDescription = function(_, which_condition, description)
        local st = H.state(ctx, which_condition, 'defeatcondition', 'DefeatConditionSetDescription')
        st.description = H.string(description, 'DefeatConditionSetDescription')
    end

    common.DestroyDefeatCondition = function(_, which_condition)
        H.state(ctx, which_condition, 'defeatcondition', 'DestroyDefeatCondition')
        ctx.handle:destroy(which_condition, 'DestroyDefeatCondition')
    end

    -------------------------------------------------------------------
    -- 界面 / 输入 / 英雄数据缓存
    -------------------------------------------------------------------
    common.EnableOcclusion = function(_, flag)
        ui_state().occlusion = H.boolean(flag, 'EnableOcclusion')
    end

    common.EnableUserControl = function(_, flag)
        ui_state().user_control = H.boolean(flag, 'EnableUserControl')
    end

    common.EnableUserUI = function(_, flag)
        ui_state().user_ui = H.boolean(flag, 'EnableUserUI')
    end

    common.ShowInterface = function(_, flag, fade_duration)
        local u = ui_state()
        u.interface_visible = H.boolean(flag, 'ShowInterface')
        u.interface_fade = H.real(fade_duration, 'ShowInterface')
        u.interface_last = {
            visible = u.interface_visible,
            fade = u.interface_fade,
            time = ctx:now(),
        }
    end

    common.SetReservedLocalHeroButtons = function(_, reserved)
        ui_state().reserved_local_hero_buttons = H.integer(reserved, 'SetReservedLocalHeroButtons')
    end

    common.ForceUIKey = function(_, key)
        local text = H.string(key, 'ForceUIKey')
        local u = ui_state()
        u.forced_keys[#u.forced_keys + 1] = { key = text, time = ctx:now() }
        u.last_forced_key = text
    end

    common.ForceUICancel = function()
        local u = ui_state()
        u.force_ui_cancel_count = (u.force_ui_cancel_count or 0) + 1
        u.last_force_ui_cancel_at = ctx:now()
    end

    common.CachePlayerHeroData = function(_, player)
        local st, proxy = player_st(player, 'CachePlayerHeroData')
        local owner_id = ctx.handle:id_of(proxy)
        local heroes = {}
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local us = rec.state
            if us.hero and us.owner and ctx.handle:id_of(us.owner) == owner_id then
                heroes[#heroes + 1] = {
                    handle_id = ctx.handle:id_of(unit),
                    type_id = us.type_id,
                    level = us.level,
                    exp = us.exp,
                    active = us.alive ~= false,
                    x = us.x,
                    y = us.y,
                    hp = us.hp,
                    max_hp = us.max_hp,
                    mana = us.mana,
                    max_mana = us.max_mana,
                    name = us.name,
                }
            end
        end
        local m = meta()
        m.cached_heroes[st.index] = { time = ctx:now(), count = #heroes, heroes = heroes }
        ctx:log('info', string.format(
            'CachePlayerHeroData: 玩家 %d 缓存了 %d 个英雄的数据（本地只保存快照，不写存档）',
            st.index, #heroes))
    end

    -------------------------------------------------------------------
    -- 存档 / 目录（不访问真实文件系统，只记录请求；与 common_core.SaveGame 一致返回 false）
    -------------------------------------------------------------------
    local function record_save_op(op, source, dest)
        local s = save_state()
        local entry = {
            op = op,
            source = source,
            dest = dest,
            time = ctx:now(),
            ok = false,
        }
        s.ops[#s.ops + 1] = entry
        ctx:log('warn', string.format(
            '[save] %s 本地不访问真实存档目录，只记录请求：%q%s', op, tostring(source),
            dest and (' -> ' .. string.format('%q', dest)) or ''))
        return false
    end

    common.GetSaveBasicFilename = function()
        local value = save_state().basic_filename
        if value == nil then return '' end
        return value
    end

    common.CopySaveGame = function(_, source_save_name, dest_save_name)
        local src = H.string(source_save_name, 'CopySaveGame')
        local dst = H.string(dest_save_name, 'CopySaveGame')
        return record_save_op('copy', src, dst)
    end

    common.RemoveSaveDirectory = function(_, source_dir_name)
        local src = H.string(source_dir_name, 'RemoveSaveDirectory')
        return record_save_op('remove_dir', src, nil)
    end

    common.RenameSaveDirectory = function(_, source_dir_name, dest_dir_name)
        local src = H.string(source_dir_name, 'RenameSaveDirectory')
        local dst = H.string(dest_dir_name, 'RenameSaveDirectory')
        return record_save_op('rename_dir', src, dst)
    end

    -------------------------------------------------------------------
    -- 锦标赛（无赛事宿主：默认 rule=0 / player=nil，可从 ctx.game.meta.tournament 注入）
    -------------------------------------------------------------------
    common.GetTournamentFinishNowRule = function()
        local t = meta().tournament
        return t.finish_now_rule or 0
    end

    common.GetTournamentFinishNowPlayer = function()
        local t = meta().tournament
        if t.finish_now_player_index == nil then return nil end
        return ctx:player(t.finish_now_player_index)
    end

    -- 预初始化，使 JASS-first 的 bridge 写到 VM 后，直接读取 ctx.game.start_locations 也可见。
    if not ctx.game.start_locations then
        ctx.game.start_locations = make_start_locations_proxy(ctx)
    end
    if not ctx.game.meta then
        ctx.game.meta = make_meta_proxy(ctx, new_meta())
    end
    if not ctx.game.campaign then
        campaign()
    end
    api:impls_table('jass.common', common)
    return common
end

return R
