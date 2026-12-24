-- sim/natives/common_game.lua — 玩家 / 玩家组 / 联盟 / 镜头 / 视野 / 小地图 / 选择
local H = require 'sim.check'
local U = require 'sim.util'

local R = {}

local GAME_SETTINGS_ID = 0xFFFF0009
local CAMERA_STATE_ID = 0xFFFF000A
local CAMERA_PROXIES = setmetatable({}, { __mode = 'k' })
local CAMERA_SCALAR_DEFAULTS = {
    x = 0.0, y = 0.0, z = 0.0,
    distance = 1650.0, far_z = 5000.0, aoa = 304.0,
    fov = 70.0, roll = 0.0, rotation = 90.0,
    smoothing_factor = 0.0,
}
local CAMERA_BOUND_DEFAULTS = { -16384.0, -16384.0, 16384.0, 16384.0 }
local PLAYER_STATE_ID = 0xFFFF000B
local PLAYER_PROXIES = setmetatable({}, { __mode = 'k' })
local PLAYER_MIGRATED = {
    name = true, color = true, controller = true, slot_state = true,
    race = true, team = true, start_location = true, handicap = true,
    handicap_xp = true, selectable = true, on_score_screen = true,
    online = true, has_left = true, race_selectable = true,
    leaderboard = true,
}
local PLAYER_DEFAULTS = { selectable = true, handicap_xp = 1.0 }
local CAMERA_SETUP_STATE_ID = 0xFFFF000C
local PING_STATE_ID = 0xFFFF000D

-- Camera setup state lives in VM object fields keyed by setup handle id:
-- x/y, field:<id> values and an append-only fieldkey:<n> list for __pairs.
local function make_camera_setup_state(ctx, sid, raw)
    raw = raw or {}
    local vm = ctx.handle.vm
    local prefix = 'setup:' .. tostring(sid) .. ':'
    for _, key in ipairs({ 'x', 'y' }) do
        if vm:obj_get_field(CAMERA_SETUP_STATE_ID, prefix .. key) == nil then
            vm:obj_set_field(CAMERA_SETUP_STATE_ID, prefix .. key,
                raw[key] or 0.0)
        end
    end
    local count = vm:obj_get_field(CAMERA_SETUP_STATE_ID, prefix .. 'fieldcount')
    if type(count) ~= 'number' then count = 0 end
    if type(raw.fields) == 'table' then
        for field, value in pairs(raw.fields) do
            local key = prefix .. 'field:' .. tostring(field)
            if vm:obj_get_field(CAMERA_SETUP_STATE_ID, key) == nil then
                count = count + 1
                vm:obj_set_field(CAMERA_SETUP_STATE_ID,
                    prefix .. 'fieldkey:' .. count, field)
                vm:obj_set_field(CAMERA_SETUP_STATE_ID, key, value)
            end
        end
    end
    vm:obj_set_field(CAMERA_SETUP_STATE_ID, prefix .. 'fieldcount', count)
    local fields = setmetatable({}, {
        __index = function(_, field)
            return vm:obj_get_field(CAMERA_SETUP_STATE_ID,
                prefix .. 'field:' .. tostring(field))
        end,
        __newindex = function(_, field, value)
            local key = prefix .. 'field:' .. tostring(field)
            if value ~= nil and vm:obj_get_field(CAMERA_SETUP_STATE_ID, key) == nil then
                local n = vm:obj_get_field(CAMERA_SETUP_STATE_ID,
                    prefix .. 'fieldcount')
                if type(n) ~= 'number' then n = 0 end
                n = n + 1
                vm:obj_set_field(CAMERA_SETUP_STATE_ID,
                    prefix .. 'fieldkey:' .. n, field)
                vm:obj_set_field(CAMERA_SETUP_STATE_ID,
                    prefix .. 'fieldcount', n)
            end
            vm:obj_set_field(CAMERA_SETUP_STATE_ID, key, value)
        end,
        __pairs = function()
            local i = 0
            return function()
                while true do
                    i = i + 1
                    local field = vm:obj_get_field(CAMERA_SETUP_STATE_ID,
                        prefix .. 'fieldkey:' .. i)
                    if field == nil then return nil end
                    local value = vm:obj_get_field(CAMERA_SETUP_STATE_ID,
                        prefix .. 'field:' .. tostring(field))
                    if value ~= nil then return field, value end
                end
            end
        end,
    })
    return setmetatable({}, {
        __index = function(_, key)
            if key == 'fields' then return fields end
            if key == 'x' or key == 'y' then
                local value = vm:obj_get_field(CAMERA_SETUP_STATE_ID, prefix .. key)
                if value ~= nil then return value end
                return raw[key] or 0.0
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'fields' then
                if type(value) == 'table' then
                    for field, field_value in pairs(value) do
                        fields[field] = field_value
                    end
                end
                return
            end
            if key == 'x' or key == 'y' then
                vm:obj_set_field(CAMERA_SETUP_STATE_ID, prefix .. key, value)
                return
            end
            raw[key] = value
        end,
    })
end

-- Player scalar state lives in VM object fields under a fixed state id; the
-- player-state table exposed through ctx.player_by_id / handle rec.state is a
-- proxy over a raw backing table for non-migrated fields (alliance, resources,
-- techs, scores, ...).
local function make_player_state_proxy(ctx, raw)
    raw = raw or {}
    local vm = ctx.handle.vm
    local pid = raw.index or 0
    local prefix = 'player:' .. tostring(pid) .. ':'
    for field, default in pairs(PLAYER_DEFAULTS) do
        if vm:obj_get_field(PLAYER_STATE_ID, prefix .. field) == nil then
            local value = raw[field]
            if value == nil then value = default end
            vm:obj_set_field(PLAYER_STATE_ID, prefix .. field, value)
        end
    end
    for field in pairs(PLAYER_MIGRATED) do
        if vm:obj_get_field(PLAYER_STATE_ID, prefix .. field) == nil
            and raw[field] ~= nil then
            vm:obj_set_field(PLAYER_STATE_ID, prefix .. field, raw[field])
        end
    end
    local function map_proxy(field_prefix, raw_map)
        local map = setmetatable({}, {
            __index = function(_, key)
                return vm:obj_get_field(PLAYER_STATE_ID,
                    prefix .. field_prefix .. tostring(key))
            end,
            __newindex = function(_, key, value)
                vm:obj_set_field(PLAYER_STATE_ID,
                    prefix .. field_prefix .. tostring(key), value)
            end,
        })
        if type(raw_map) == 'table' then
            for key, value in pairs(raw_map) do
                local vm_key = prefix .. field_prefix .. tostring(key)
                if vm:obj_get_field(PLAYER_STATE_ID, vm_key) == nil then
                    vm:obj_set_field(PLAYER_STATE_ID, vm_key, value)
                end
            end
        end
        return map
    end
    local player_state_map = map_proxy('state:', raw.player_state)
    local tech_researched = map_proxy('tech:', raw.tech_researched)
    local tech_count = map_proxy('techcount:', raw.tech_count)
    local tech_max = map_proxy('techmax:', raw.tech_max)
    local abilities = map_proxy('ability:', raw.abilities)
    local C = ctx.api and ctx.api.modules and ctx.api.modules['jass.common'] or {}
    local default_states = {
        { C.PLAYER_STATE_RESOURCE_GOLD, raw.gold or 500 },
        { C.PLAYER_STATE_RESOURCE_LUMBER, raw.lumber or 500 },
        { C.PLAYER_STATE_RESOURCE_FOOD_USED, raw.food_used or 0 },
        { C.PLAYER_STATE_RESOURCE_FOOD_CAP, raw.food_cap or 100 },
        { C.PLAYER_STATE_RESOURCE_FOOD_MADE, raw.food_made or 0 },
        { C.PLAYER_STATE_HERO_TOKENS, raw.hero_tokens or 1 },
        { C.PLAYER_STATE_GOLD_GATHERED, raw.gold_gathered or 0 },
        { C.PLAYER_STATE_LUMBER_GATHERED, raw.lumber_gathered or 0 },
    }
    for _, entry in ipairs(default_states) do
        if entry[1] ~= nil then
            local vm_key = prefix .. 'state:' .. tostring(entry[1])
            if vm:obj_get_field(PLAYER_STATE_ID, vm_key) == nil then
                vm:obj_set_field(PLAYER_STATE_ID, vm_key, entry[2])
            end
        end
    end
    local scores = setmetatable({}, {
        __index = function(_, which)
            return vm:obj_get_field(PLAYER_STATE_ID,
                prefix .. 'score:' .. tostring(which))
        end,
        __newindex = function(_, which, value)
            vm:obj_set_field(PLAYER_STATE_ID,
                prefix .. 'score:' .. tostring(which), value)
        end,
    })
    if type(raw.scores) == 'table' then
        for which, value in pairs(raw.scores) do
            local key = prefix .. 'score:' .. tostring(which)
            if vm:obj_get_field(PLAYER_STATE_ID, key) == nil then
                vm:obj_set_field(PLAYER_STATE_ID, key, value)
            end
        end
    end
    local alliance_rows = {}
    local function alliance_row(dst)
        local existing = alliance_rows[dst]
        if existing then return existing end
        local row_prefix = 'alliance:' .. tostring(pid) .. ':'
            .. tostring(dst) .. ':'
        local row = setmetatable({}, {
            __index = function(_, which)
                return vm:obj_get_field(PLAYER_STATE_ID,
                    row_prefix .. 'flag:' .. tostring(which))
            end,
            __newindex = function(_, which, value)
                local key = row_prefix .. 'flag:' .. tostring(which)
                if value ~= nil
                    and vm:obj_get_field(PLAYER_STATE_ID, key) == nil then
                    local n = vm:obj_get_field(PLAYER_STATE_ID,
                        row_prefix .. 'count')
                    if type(n) ~= 'number' then n = 0 end
                    n = n + 1
                    vm:obj_set_field(PLAYER_STATE_ID,
                        row_prefix .. 'key:' .. n, which)
                    vm:obj_set_field(PLAYER_STATE_ID,
                        row_prefix .. 'count', n)
                end
                vm:obj_set_field(PLAYER_STATE_ID, key, value)
            end,
            __pairs = function()
                local i = 0
                return function()
                    while true do
                        i = i + 1
                        local which = vm:obj_get_field(PLAYER_STATE_ID,
                            row_prefix .. 'key:' .. i)
                        if which == nil then return nil end
                        local value = vm:obj_get_field(PLAYER_STATE_ID,
                            row_prefix .. 'flag:' .. tostring(which))
                        if value ~= nil then return which, value end
                    end
                end
            end,
        })
        alliance_rows[dst] = row
        return row
    end
    if type(raw.alliance) == 'table' then
        for dst, entry in pairs(raw.alliance) do
            if type(entry) == 'table' then
                local row = alliance_row(dst)
                for which, flag in pairs(entry) do
                    row[which] = flag
                end
            end
        end
    end
    local alliance = setmetatable({}, {
        __index = function(_, dst) return alliance_row(dst) end,
        __newindex = function(_, dst, value)
            if type(value) == 'table' then
                local row = alliance_row(dst)
                for which, flag in pairs(value) do row[which] = flag end
            end
        end,
    })
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'scores' then return scores end
            if key == 'alliance' then return alliance end
            if key == 'player_state' then return player_state_map end
            if key == 'tech_researched' then return tech_researched end
            if key == 'tech_count' then return tech_count end
            if key == 'tech_max' then return tech_max end
            if key == 'abilities' then return abilities end
            if PLAYER_MIGRATED[key] then
                local value = vm:obj_get_field(PLAYER_STATE_ID, prefix .. key)
                if value ~= nil then return value end
                if raw[key] ~= nil then return raw[key] end
                return PLAYER_DEFAULTS[key]
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'scores' then
                if type(value) == 'table' then
                    for which, score in pairs(value) do scores[which] = score end
                end
                return
            end
            if key == 'alliance' then
                if type(value) == 'table' then
                    for dst, entry in pairs(value) do alliance[dst] = entry end
                end
                return
            end
            if key == 'player_state' then
                if type(value) == 'table' then
                    for which, state_value in pairs(value) do
                        player_state_map[which] = state_value
                    end
                end
                return
            end
            if key == 'tech_researched' or key == 'tech_count'
                or key == 'tech_max' or key == 'abilities' then
                local map = ({ tech_researched = tech_researched,
                    tech_count = tech_count, tech_max = tech_max,
                    abilities = abilities })[key]
                if type(value) == 'table' then
                    for which, field_value in pairs(value) do
                        map[which] = field_value
                    end
                end
                return
            end
            if PLAYER_MIGRATED[key] then
                vm:obj_set_field(PLAYER_STATE_ID, prefix .. key, value)
            else
                raw[key] = value
            end
        end,
    })
    PLAYER_PROXIES[proxy] = true
    return proxy
end

-- PingMinimap* history list: { x, y, duration, time } entries in VM fields.
local function make_ping_list(ctx, raw)
    raw = raw or {}
    local vm = ctx.handle.vm
    local function entry(index)
        local prefix = 'ping:' .. index .. ':'
        local x = vm:obj_get_field(PING_STATE_ID, prefix .. 'x')
        if x == nil then return nil end
        return {
            x = x,
            y = vm:obj_get_field(PING_STATE_ID, prefix .. 'y') or 0.0,
            duration = vm:obj_get_field(PING_STATE_ID, prefix .. 'duration') or 0.0,
            time = vm:obj_get_field(PING_STATE_ID, prefix .. 'time') or 0.0,
        }
    end
    local list = setmetatable({}, {
        __len = function()
            local count = vm:obj_get_field(PING_STATE_ID, 'pings.count')
            if type(count) ~= 'number' then return 0 end
            return count
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            return entry(index)
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' or type(value) ~= 'table' then return end
            local prefix = 'ping:' .. index .. ':'
            vm:obj_set_field(PING_STATE_ID, prefix .. 'x', value.x or 0.0)
            vm:obj_set_field(PING_STATE_ID, prefix .. 'y', value.y or 0.0)
            vm:obj_set_field(PING_STATE_ID, prefix .. 'duration',
                value.duration or 0.0)
            vm:obj_set_field(PING_STATE_ID, prefix .. 'time', value.time or 0.0)
            local count = vm:obj_get_field(PING_STATE_ID, 'pings.count')
            if type(count) ~= 'number' or count < index then
                vm:obj_set_field(PING_STATE_ID, 'pings.count', index)
            end
        end,
    })
    if type(raw) == 'table' then
        for index, value in ipairs(raw) do list[index] = value end
    end
    return list
end

-- Camera scalar fields, camera fields map and bounds array live in VM object
-- fields under a fixed state id; the camera table is a proxy over a raw backing
-- table so code that injects extra camera keys (stopped/rotate/cinematic_model)
-- keeps working.
local function make_camera_proxy(ctx, raw)
    raw = raw or {}
    local vm = ctx.handle.vm
    local id = CAMERA_STATE_ID
    for key, default in pairs(CAMERA_SCALAR_DEFAULTS) do
        if vm:obj_get_field(id, key) == nil then
            local value = raw[key]
            if value == nil then value = default end
            vm:obj_set_field(id, key, value)
        end
    end
    if type(raw.bounds) == 'table' then
        for i = 1, 4 do
            if vm:obj_get_field(id, 'bounds:' .. i) == nil
                and raw.bounds[i] ~= nil then
                vm:obj_set_field(id, 'bounds:' .. i, raw.bounds[i])
            end
        end
    end
    if type(raw.fields) == 'table' then
        for field, value in pairs(raw.fields) do
            local key = 'field:' .. tostring(field)
            if vm:obj_get_field(id, key) == nil then
                vm:obj_set_field(id, key, value)
            end
        end
    end
    local bounds = setmetatable({}, {
        __index = function(_, index)
            local value = vm:obj_get_field(id, 'bounds:' .. tostring(index))
            if value ~= nil then return value end
            return CAMERA_BOUND_DEFAULTS[index]
        end,
        __newindex = function(_, index, value)
            vm:obj_set_field(id, 'bounds:' .. tostring(index), value)
        end,
        __len = function() return 4 end,
    })
    local fields = setmetatable({}, {
        __index = function(_, field)
            return vm:obj_get_field(id, 'field:' .. tostring(field))
        end,
        __newindex = function(_, field, value)
            vm:obj_set_field(id, 'field:' .. tostring(field), value)
        end,
    })
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'bounds' then return bounds end
            if key == 'fields' then return fields end
            local default = CAMERA_SCALAR_DEFAULTS[key]
            if default ~= nil then
                local value = vm:obj_get_field(id, key)
                if value ~= nil then return value end
                return default
            end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            if key == 'bounds' then
                if type(value) == 'table' then
                    for i = 1, 4 do
                        vm:obj_set_field(id, 'bounds:' .. i, value[i])
                    end
                end
                return
            end
            if key == 'fields' then
                if type(value) == 'table' then
                    for field, field_value in pairs(value) do
                        vm:obj_set_field(id, 'field:' .. tostring(field), field_value)
                    end
                end
                return
            end
            if CAMERA_SCALAR_DEFAULTS[key] ~= nil then
                vm:obj_set_field(id, key, value)
                return
            end
            raw[key] = value
        end,
    })
    CAMERA_PROXIES[proxy] = true
    return proxy
end

local function fourcc(s)
    s = tostring(s or '')
    if #s ~= 4 then return 0 end
    local a, b, c, d = s:byte(1, 4)
    return ((a * 256 + b) * 256 + c) * 256 + d
end

local function player_state(ctx, player, where)
    local st = ctx:player_state(H.handle(ctx, player, 'player', where))
    if not st then error(where .. ': 无效玩家', 3) end
    return st
end

local function new_force()
    return { list = {}, set = {} }
end

-- Force membership lives in the VM as player handle ids. Lua keeps the legacy
-- player-index view through transparent list/set proxies.
local function make_force_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local list_proxy = setmetatable({}, {
        __len = function()
            return vm:group_list_len(handle_id)
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            return vm:group_list_get(handle_id, index)
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:group_list_remove(handle_id, index)
                return
            end
            if type(value) == 'number' then
                vm:group_list_set(handle_id, index, value)
            end
        end,
    })
    local set_proxy = setmetatable({}, {
        __index = function(_, index)
            return vm:group_contains(handle_id, index)
        end,
        __newindex = function(_, index, value)
            vm:group_set(handle_id, index, value and true or false)
        end,
    })
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'list' then return list_proxy end
            if key == 'set' then return set_proxy end
            return rawget(t, key)
        end,
        __newindex = function(t, key, value)
            if key == 'list' or key == 'set' then
                vm:group_clear(handle_id)
                return
            end
            rawset(t, key, value)
        end,
    })
end

local function boolexpr_fn(ctx, value, where)
    if value == nil then return nil end
    if type(value) == 'function' then return value end
    local rec = ctx.handle:rec_of(value)
    if rec then
        if rec.destroyed then
            ctx.handle:record_use_after_destroy(rec, where)
            error(where .. ': boolexpr 已销毁', 3)
        end
        return rec.state and rec.state.fn
    end
    H.fail(where, 'boolexpr', type(value))
end

local function call_player_filter(ctx, fn, player, where)
    if not fn then return true end
    local saved = ctx.filter_player
    ctx.filter_player = player
    local ok, pass = xpcall(fn, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    ctx.filter_player = saved
    if not ok then
        ctx.errors:capture('runtime', pass, { origin = where .. ' 的过滤回调' })
        return false
    end
    return pass and true or false
end

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}
    ctx.game.pings = make_ping_list(ctx, ctx.game.pings)

    -- 玩家标量状态代理：包裹初始化的 16 个玩家状态表，并同步 handle rec.state。
    -- init_players 在 native 安装之后才运行，因此通过 after_init_players 钩子延后包裹。
    local function wrap_player_states()
        for i = 0, 15 do
            local raw = ctx.player_by_id[i]
            if raw and not PLAYER_PROXIES[raw] then
                local proxy = make_player_state_proxy(ctx, raw)
                ctx.player_by_id[i] = proxy
                local p = ctx.players[i]
                if p then
                    local rec = ctx.handle:rec_of(p)
                    if rec then rec.state = proxy end
                end
            end
        end
    end
    ctx.after_init_players = wrap_player_states
    wrap_player_states()

    -------------------------------------------------------------------
    -- 玩家基础
    -------------------------------------------------------------------
    common.Player = function(_, index)
        return ctx:player(H.integer(index, 'Player'))
    end
    common.GetPlayerId = function(_, player)
        return player_state(ctx, player, 'GetPlayerId').index
    end
    common.GetLocalPlayer = function()
        return ctx:player(0)
    end
    common.GetPlayerName = function(_, player)
        return player_state(ctx, player, 'GetPlayerName').name
    end
    common.SetPlayerName = function(_, player, name)
        player_state(ctx, player, 'SetPlayerName').name = H.string(name, 'SetPlayerName')
    end
    common.GetPlayerColor = function(_, player)
        return player_state(ctx, player, 'GetPlayerColor').color
    end
    common.SetPlayerColor = function(_, player, color)
        player_state(ctx, player, 'SetPlayerColor').color = H.integer(color, 'SetPlayerColor')
    end
    common.GetPlayerController = function(_, player)
        return player_state(ctx, player, 'GetPlayerController').controller
    end
    common.SetPlayerController = function(_, player, control)
        player_state(ctx, player, 'SetPlayerController').controller = H.integer(control, 'SetPlayerController')
    end
    common.GetPlayerSlotState = function(_, player)
        return player_state(ctx, player, 'GetPlayerSlotState').slot_state
    end
    common.GetPlayerRace = function(_, player)
        return player_state(ctx, player, 'GetPlayerRace').race
    end
    common.SetPlayerRacePreference = function(_, player, race_pref)
        player_state(ctx, player, 'SetPlayerRacePreference').race = H.integer(race_pref, 'SetPlayerRacePreference')
    end
    common.GetPlayerSelectable = function(_, player)
        return player_state(ctx, player, 'GetPlayerSelectable').selectable ~= false
    end
    common.SetPlayerSelectable = function(_, player, flag)
        player_state(ctx, player, 'SetPlayerSelectable').selectable = H.boolean(flag, 'SetPlayerSelectable')
    end
    common.GetPlayerTeam = function(_, player)
        return player_state(ctx, player, 'GetPlayerTeam').team
    end
    common.SetPlayerTeam = function(_, player, team)
        player_state(ctx, player, 'SetPlayerTeam').team = H.integer(team, 'SetPlayerTeam')
    end
    common.GetPlayerStartLocation = function(_, player)
        return player_state(ctx, player, 'GetPlayerStartLocation').start_location or 0
    end
    common.SetPlayerStartLocation = function(_, player, index)
        player_state(ctx, player, 'SetPlayerStartLocation').start_location = H.integer(index, 'SetPlayerStartLocation')
    end
    common.ForcePlayerStartLocation = function(_, player, index)
        player_state(ctx, player, 'ForcePlayerStartLocation').start_location = H.integer(index, 'ForcePlayerStartLocation')
    end
    common.GetPlayerHandicap = function(_, player)
        return player_state(ctx, player, 'GetPlayerHandicap').handicap + 0.0
    end
    common.SetPlayerHandicap = function(_, player, value)
        player_state(ctx, player, 'SetPlayerHandicap').handicap = H.real(value, 'SetPlayerHandicap')
    end
    common.GetPlayerHandicapXP = function(_, player)
        return player_state(ctx, player, 'GetPlayerHandicapXP').handicap_xp or 1.0
    end
    common.SetPlayerHandicapXP = function(_, player, value)
        player_state(ctx, player, 'SetPlayerHandicapXP').handicap_xp = H.real(value, 'SetPlayerHandicapXP')
    end
    common.GetPlayerTaxRate = function(_, source, other, which)
        return 0
    end
    common.GetPlayerScore = function(_, player, which)
        local st = player_state(ctx, player, 'GetPlayerScore')
        st.scores = st.scores or {}
        return st.scores[H.integer(which, 'GetPlayerScore')] or 0
    end
    common.SetPlayerOnScoreScreen = function(_, player, flag)
        player_state(ctx, player, 'SetPlayerOnScoreScreen').on_score_screen =
            H.boolean(flag, 'SetPlayerOnScoreScreen')
    end

    -- 玩家单位/建筑数量
    local function count_units(owner, predicate)
        local n = 0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local s = rec.state
            if s.owner and ctx.handle:id_of(s.owner) == ctx.handle:id_of(owner) and (not predicate or predicate(s)) then
                n = n + 1
            end
        end
        return n
    end
    common.GetPlayerUnitCount = function(_, player, include_incomplete)
        local st = player_state(ctx, player, 'GetPlayerUnitCount')
        return count_units(player, function(s) return not s.hero end)
    end
    common.GetPlayerStructureCount = function(_, player, include_incomplete)
        return 0
    end
    common.GetPlayerTypedUnitCount = function(_, player, unit_name, include_incomplete, include_upgrades)
        local target = fourcc(H.string(unit_name, 'GetPlayerTypedUnitCount'))
        return count_units(player, function(s)
            return s.type_id == target
        end)
    end

    -- 玩家资源 / 状态
    local PS = {}
    for name, value in pairs(C) do
        local ps_name = tostring(name):match '^PLAYER_STATE_(.+)$'
        if ps_name and type(value) == 'number' then PS[ps_name] = value end
    end
    local function state_slot(st, state_id)
        st.player_state = st.player_state or {}
        return state_id
    end
    -- 读取玩家状态当前值（SetPlayerState 也用它在写入前取旧值，保证事件数据完整）
    local function player_state_value(st, player_proxy, id)
        if st.player_state and st.player_state[id] ~= nil then return st.player_state[id] end
        -- 常见资源默认值
        if id == PS.RESOURCE_GOLD then return st.gold or 500 end
        if id == PS.RESOURCE_LUMBER then return st.lumber or 500 end
        if id == PS.RESOURCE_FOOD_USED then return st.food_used or 0 end
        if id == PS.RESOURCE_FOOD_CAP then return st.food_cap or 100 end
        if id == PS.RESOURCE_FOOD_MADE then return st.food_made or 0 end
        if id == PS.RESOURCE_HERO_TOKENS then return st.hero_tokens or 1 end
        if id == PS.GOLD_GATHERED then return st.gold_gathered or 0 end
        if id == PS.LUMBER_GATHERED then return st.lumber_gathered or 0 end
        if id == PS.UNIT_COUNT then return count_units(player_proxy) end
        if id == PS.HERO_COUNT then
            return count_units(player_proxy, function(s) return s.hero end)
        end
        return 0
    end
    common.GetPlayerState = function(_, player, which)
        local st = player_state(ctx, player, 'GetPlayerState')
        return player_state_value(st, player, H.integer(which, 'GetPlayerState'))
    end
    common.SetPlayerState = function(_, player, which, value)
        local player_proxy = H.handle(ctx, player, 'player', 'SetPlayerState')
        local st = ctx:player_state(player_proxy)
        if not st then error('SetPlayerState: 无效玩家', 3) end
        local id = H.integer(which, 'SetPlayerState')
        local new_value = H.integer(value, 'SetPlayerState')
        local old_value = player_state_value(st, player_proxy, id)
        st.player_state = st.player_state or {}
        st.player_state[id] = new_value
        -- 事件挂钩：TriggerRegisterPlayerStateEvent 在每次状态写入后按 limitop 比较新值
        ctx:check_player_state_event(player_proxy, id, old_value, new_value)
    end

    -- 科技
    common.GetPlayerTechCount = function(_, player, tech_id, specific)
        local st = player_state(ctx, player, 'GetPlayerTechCount')
        local id = H.integer(tech_id, 'GetPlayerTechCount')
        if st.tech_researched and st.tech_researched[id] then return st.tech_researched[id] end
        st.tech_count = st.tech_count or {}
        return st.tech_count[id] or 0
    end
    common.GetPlayerTechMaxAllowed = function(_, player, tech_id)
        local st = player_state(ctx, player, 'GetPlayerTechMaxAllowed')
        st.tech_max = st.tech_max or {}
        return st.tech_max[H.integer(tech_id, 'GetPlayerTechMaxAllowed')] or -1
    end
    common.SetPlayerTechMaxAllowed = function(_, player, tech_id, maximum)
        local st = player_state(ctx, player, 'SetPlayerTechMaxAllowed')
        st.tech_max = st.tech_max or {}
        st.tech_max[H.integer(tech_id, 'SetPlayerTechMaxAllowed')] = H.integer(maximum, 'SetPlayerTechMaxAllowed')
    end
    common.GetPlayerTechResearched = function(_, player, tech_id, specific)
        local st = player_state(ctx, player, 'GetPlayerTechResearched')
        st.tech_researched = st.tech_researched or {}
        return (st.tech_researched[H.integer(tech_id, 'GetPlayerTechResearched')] or 0) > 0
    end
    common.SetPlayerTechResearched = function(_, player, tech_id, level)
        local st = player_state(ctx, player, 'SetPlayerTechResearched')
        st.tech_researched = st.tech_researched or {}
        st.tech_researched[H.integer(tech_id, 'SetPlayerTechResearched')] = H.integer(level, 'SetPlayerTechResearched')
    end
    common.AddPlayerTechResearched = function(_, player, tech_id, levels)
        local st = player_state(ctx, player, 'AddPlayerTechResearched')
        st.tech_researched = st.tech_researched or {}
        local id = H.integer(tech_id, 'AddPlayerTechResearched')
        st.tech_researched[id] = (st.tech_researched[id] or 0) + H.integer(levels, 'AddPlayerTechResearched')
    end
    common.SetPlayerAbilityAvailable = function(_, player, abil_id, avail)
        local st = player_state(ctx, player, 'SetPlayerAbilityAvailable')
        st.abilities = st.abilities or {}
        st.abilities[H.integer(abil_id, 'SetPlayerAbilityAvailable')] = H.boolean(avail, 'SetPlayerAbilityAvailable')
    end
    common.SetPlayers = function(_, count) end
    common.SetTeams = function(_, count) end

    -------------------------------------------------------------------
    -- 玩家组（force）
    -------------------------------------------------------------------
    local function force_state(ctx, force, where)
        return H.state(ctx, force, 'force', where)
    end
    common.CreateForce = function()
        local force = ctx.handle:create('force', {})
        local rec = ctx.handle:rec_of(force)
        rec.state = make_force_state(ctx, rec.id)
        return force
    end
    common.DestroyForce = function(_, force)
        local st = force_state(ctx, force, 'DestroyForce')
        st.list, st.set = {}, {}
        ctx.handle:destroy(force, 'DestroyForce')
    end
    common.ForceAddPlayer = function(_, force, player)
        local st = force_state(ctx, force, 'ForceAddPlayer')
        local pid = ctx:player_state(H.handle(ctx, player, 'player', 'ForceAddPlayer')).index
        if st.set[pid] then return end
        st.set[pid] = true
        st.list[#st.list + 1] = pid
    end
    common.ForceRemovePlayer = function(_, force, player)
        local st = force_state(ctx, force, 'ForceRemovePlayer')
        local pid = ctx:player_state(H.handle(ctx, player, 'player', 'ForceRemovePlayer')).index
        if not st.set[pid] then return end
        st.set[pid] = nil
        for i, index in ipairs(st.list) do
            if index == pid then
                table.remove(st.list, i)
                return
            end
        end
    end
    common.ForceClear = function(_, force)
        local st = force_state(ctx, force, 'ForceClear')
        st.list, st.set = {}, {}
    end
    common.IsPlayerInForce = function(_, player, force)
        local st = force_state(ctx, force, 'IsPlayerInForce')
        local pid = ctx:player_state(H.handle(ctx, player, 'player', 'IsPlayerInForce')).index
        return st.set[pid] == true
    end
    common.ForForce = function(_, force, callback)
        local st = force_state(ctx, force, 'ForForce')
        local fn = H.code(ctx, callback, 'ForForce')
        if not fn then return end
        local saved = ctx.enum_player
        local list = {}
        for i, index in ipairs(st.list) do list[i] = index end
        for _, index in ipairs(list) do
            ctx.enum_player = ctx:player(index)
            local ok, err = xpcall(fn, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            if not ok then
                ctx.enum_player = saved
                ctx.errors:capture('runtime', err, { origin = 'ForForce 的回调' })
                error('ForForce: 回调出错，已中止本次枚举', 0)
            end
        end
        ctx.enum_player = saved
    end
    local function enum_force(force, where, filter, predicate, count_limit)
        local st = force_state(ctx, force, where)
        st.list, st.set = {}, {}
        local fn = boolexpr_fn(ctx, filter, where)
        local count = 0
        for index = 0, 15 do
            local player = ctx:player(index)
            local ps = ctx:player_state(player)
            if predicate(ps) and call_player_filter(ctx, fn, player, where) then
                st.set[index] = true
                st.list[#st.list + 1] = index
                count = count + 1
                if count_limit and count_limit > 0 and count >= count_limit then break end
            end
        end
    end
    common.ForceEnumPlayers = function(_, force, filter)
        enum_force(force, 'ForceEnumPlayers', filter, function() return true end)
    end
    common.ForceEnumPlayersCounted = function(_, force, filter, count)
        enum_force(force, 'ForceEnumPlayersCounted', filter, function() return true end,
            H.integer(count, 'ForceEnumPlayersCounted'))
    end
    local function is_ally(a, b)
        if a.index == b.index then return true end
        local alliance = a.alliance and a.alliance[b.index]
        if alliance then
            for _, flag in pairs(alliance) do
                if flag then return true end
            end
        end
        return a.team ~= nil and a.team == b.team
    end
    common.ForceEnumAllies = function(_, force, player, filter)
        local target = player_state(ctx, player, 'ForceEnumAllies')
        enum_force(force, 'ForceEnumAllies', filter, function(ps) return is_ally(target, ps) end)
    end
    common.ForceEnumEnemies = function(_, force, player, filter)
        local target = player_state(ctx, player, 'ForceEnumEnemies')
        enum_force(force, 'ForceEnumEnemies', filter, function(ps) return not is_ally(target, ps) end)
    end

    -------------------------------------------------------------------
    -- 联盟
    -------------------------------------------------------------------
    common.SetPlayerAlliance = function(_, source, other, which, value)
        local src = player_state(ctx, source, 'SetPlayerAlliance')
        local oth = player_state(ctx, other, 'SetPlayerAlliance')
        src.alliance = src.alliance or {}
        src.alliance[oth.index] = src.alliance[oth.index] or {}
        src.alliance[oth.index][H.integer(which, 'SetPlayerAlliance')] = H.boolean(value, 'SetPlayerAlliance')
    end
    common.GetPlayerAlliance = function(_, source, other, which)
        local src = player_state(ctx, source, 'GetPlayerAlliance')
        local oth = player_state(ctx, other, 'GetPlayerAlliance')
        local entry = src.alliance and src.alliance[oth.index]
        if entry then
            local v = entry[H.integer(which, 'GetPlayerAlliance')]
            if v ~= nil then return v end
        end
        return false
    end
    common.UnitShareVision = function(_, unit, player, share)
        H.state(ctx, unit, 'unit', 'UnitShareVision')
        H.handle(ctx, player, 'player', 'UnitShareVision')
    end
    common.IsUnitVisible = function(_, unit, player)
        H.state(ctx, unit, 'unit', 'IsUnitVisible')
        return true
    end
    common.IsVisibleToPlayer = function(_, x, y, player)
        H.handle(ctx, player, 'player', 'IsVisibleToPlayer')
        return true
    end
    common.IsLocationVisibleToPlayer = function(_, loc, player)
        H.state(ctx, loc, 'location', 'IsLocationVisibleToPlayer')
        return true
    end
    common.IsLocationFoggedToPlayer = function(_, loc, player)
        H.state(ctx, loc, 'location', 'IsLocationFoggedToPlayer')
        return false
    end
    common.IsLocationMaskedToPlayer = function(_, loc, player)
        H.state(ctx, loc, 'location', 'IsLocationMaskedToPlayer')
        return false
    end
    common.IsUnitFogged = function(_, unit, player) return false end
    common.IsUnitMasked = function(_, unit, player) return false end
    common.IsUnitDetected = function(_, unit, player) return true end
    common.IsFoggedToPlayer = function(_, x, y, player) return false end
    common.IsMaskedToPlayer = function(_, x, y, player) return false end

    -------------------------------------------------------------------
    -- 战争迷雾 / 小地图 / 选择
    -------------------------------------------------------------------
    common.FogEnable = function(_, flag)
        local value = H.boolean(flag, 'FogEnable')
        ctx.game.fog_enabled = value
        ctx.handle.vm:obj_set_field(GAME_SETTINGS_ID, 'fog_enabled', value)
    end
    common.IsFogEnabled = function()
        local value = ctx.handle.vm:obj_get_field(GAME_SETTINGS_ID, 'fog_enabled')
        if value ~= nil then return value end
        return ctx.game.fog_enabled ~= false
    end
    common.FogMaskEnable = function(_, flag)
        local value = H.boolean(flag, 'FogMaskEnable')
        ctx.game.fog_mask_enabled = value
        ctx.handle.vm:obj_set_field(GAME_SETTINGS_ID, 'fog_mask_enabled', value)
    end
    common.IsFogMaskEnabled = function()
        local value = ctx.handle.vm:obj_get_field(GAME_SETTINGS_ID, 'fog_mask_enabled')
        if value ~= nil then return value end
        return ctx.game.fog_mask_enabled ~= false
    end
    common.EnableWorldFogBoundary = function(_, flag) end
    common.SetAltMinimapIcon = function(_, path) end
    common.EnableMinimapFilterButtons = function(_, a, b) end
    common.PingMinimap = function(_, x, y, duration)
        ctx.game.pings = ctx.game.pings or {}
        ctx.game.pings[#ctx.game.pings + 1] = { x = x, y = y, duration = duration, time = ctx.sched.now }
    end
    common.PingMinimapEx = function(_, x, y, duration, r, g, b, extra)
        common.PingMinimap(_, H.real(x, 'PingMinimapEx'), H.real(y, 'PingMinimapEx'),
            H.real(duration, 'PingMinimapEx'))
    end
    common.ClearSelection = function()
        for _, rec in pairs(ctx.handle.recs) do
            if rec.type == 'unit' and not rec.destroyed and rec.state then rec.state.selected = false end
        end
    end
    common.SelectUnit = function(_, unit, flag)
        local st = H.state(ctx, unit, 'unit', 'SelectUnit')
        st.selected = H.boolean(flag, 'SelectUnit')
    end
    common.GetSelectedUnit = function()
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.selected then return unit end
        end
        return nil
    end
    common.SyncSelections = function() end
    common.EnableSelect = function() end
    common.EnablePreSelect = function() end
    common.EnableDragSelect = function() end

    -------------------------------------------------------------------
    -- 镜头
    -------------------------------------------------------------------
    local function camera()
        local cam = ctx.game.camera
        if not cam then
            cam = make_camera_proxy(ctx, {})
            ctx.game.camera = cam
        elseif not CAMERA_PROXIES[cam] then
            cam = make_camera_proxy(ctx, cam)
            ctx.game.camera = cam
        end
        return cam
    end
    local CF = {}
    for name, value in pairs(C) do
        local cf = tostring(name):match '^CAMERA_FIELD_(.+)$'
        if cf and type(value) == 'number' then CF[cf] = value end
    end
    common.GetCameraField = function(_, field)
        local id = H.integer(field, 'GetCameraField')
        camera().fields[id] = camera().fields[id] or 0.0
        return camera().fields[id]
    end
    common.SetCameraField = function(_, field, value, duration)
        camera().fields[H.integer(field, 'SetCameraField')] = H.real(value, 'SetCameraField')
    end
    common.AdjustCameraField = function(_, field, offset, duration)
        local id = H.integer(field, 'AdjustCameraField')
        camera().fields[id] = (camera().fields[id] or 0.0) + H.real(offset, 'AdjustCameraField')
    end
    common.CreateCameraSetup = function()
        local setup = ctx.handle:create('camerasetup', { fields = {}, x = 0.0, y = 0.0 })
        local rec = ctx.handle:rec_of(setup)
        rec.state = make_camera_setup_state(ctx, rec.id, rec.state)
        return setup
    end
    common.CameraSetupSetField = function(_, setup, field, value, duration)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupSetField')
        st.fields[H.integer(field, 'CameraSetupSetField')] = H.real(value, 'CameraSetupSetField')
    end
    common.CameraSetupGetField = function(_, setup, field)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupGetField')
        return st.fields[H.integer(field, 'CameraSetupGetField')] or 0.0
    end
    common.CameraSetupSetDestPosition = function(_, setup, x, y, duration)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupSetDestPosition')
        st.x, st.y = H.real(x, 'CameraSetupSetDestPosition'), H.real(y, 'CameraSetupSetDestPosition')
    end
    common.CameraSetupGetDestPositionX = function(_, setup)
        return H.state(ctx, setup, 'camerasetup', 'CameraSetupGetDestPositionX').x
    end
    common.CameraSetupGetDestPositionY = function(_, setup)
        return H.state(ctx, setup, 'camerasetup', 'CameraSetupGetDestPositionY').y
    end
    common.CameraSetupGetDestPositionLoc = function(_, setup)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupGetDestPositionLoc')
        return ctx.handle:create('location', { x = st.x, y = st.y, z = 0.0 })
    end
    common.CameraSetupApply = function(_, setup, duration)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupApply')
        camera().x, camera().y = st.x, st.y
    end
    common.CameraSetupApplyWithZ = function(_, setup, duration)
        local st = H.state(ctx, setup, 'camerasetup', 'CameraSetupApplyWithZ')
        camera().x, camera().y = st.x, st.y
    end
    common.CameraSetupApplyForceDuration = function(_, setup, duration)
        common.CameraSetupApply(_, setup, duration)
    end
    common.CameraSetupApplyForceDurationWithZ = function(_, setup, z, duration)
        common.CameraSetupApply(_, setup, duration)
    end
    common.SetCameraPosition = function(_, x, y)
        camera().x, camera().y = H.real(x, 'SetCameraPosition'), H.real(y, 'SetCameraPosition')
    end
    common.PanCameraTo = function(_, x, y)
        common.SetCameraPosition(_, x, y)
    end
    common.PanCameraToTimed = function(_, x, y, duration)
        common.SetCameraPosition(_, x, y)
    end
    common.PanCameraToWithZ = function(_, x, y, z)
        common.SetCameraPosition(_, x, y)
        camera().z = H.real(z, 'PanCameraToWithZ')
    end
    common.PanCameraToTimedWithZ = function(_, x, y, z, duration)
        common.PanCameraToWithZ(_, x, y, z)
    end
    common.SetCameraQuickPosition = function(_, x, y) end
    common.ResetToGameCamera = function(_, duration)
        camera().x, camera().y, camera().z = 0.0, 0.0, 0.0
    end
    common.StopCamera = function() end
    common.SetCameraBounds = function(_, x1, y1, x2, y2, x3, y3, x4, y4)
        local xs = {
            H.real(x1, 'SetCameraBounds'), H.real(x2, 'SetCameraBounds'),
            H.real(x3, 'SetCameraBounds'), H.real(x4, 'SetCameraBounds'),
        }
        local ys = {
            H.real(y1, 'SetCameraBounds'), H.real(y2, 'SetCameraBounds'),
            H.real(y3, 'SetCameraBounds'), H.real(y4, 'SetCameraBounds'),
        }
        local minx, maxx = xs[1], xs[1]
        local miny, maxy = ys[1], ys[1]
        for i = 2, 4 do
            if xs[i] < minx then minx = xs[i] end
            if xs[i] > maxx then maxx = xs[i] end
            if ys[i] < miny then miny = ys[i] end
            if ys[i] > maxy then maxy = ys[i] end
        end
        camera().bounds = { minx, miny, maxx, maxy }
    end
    common.SetCameraRotateMode = function(_, x, y, radians, duration) end
    common.CameraSetSmoothingFactor = function(_, factor)
        camera().smoothing_factor = H.real(factor, 'CameraSetSmoothingFactor')
    end
    common.SetCameraTargetController = function(_, unit, x, y, inherit) end
    common.SetCameraOrientController = function(_, unit, x, y) end
    common.SetCinematicCamera = function(_, path) end
    common.GetCameraTargetPositionX = function() return camera().x end
    common.GetCameraTargetPositionY = function() return camera().y end
    common.GetCameraTargetPositionZ = function() return camera().z end
    common.GetCameraTargetPositionLoc = function()
        return ctx.handle:create('location', { x = camera().x, y = camera().y, z = camera().z })
    end
    common.GetCameraEyePositionX = function() return camera().x end
    common.GetCameraEyePositionY = function() return camera().y end
    common.GetCameraEyePositionZ = function() return camera().z + (camera().far_z or 0.0) end
    common.GetCameraEyePositionLoc = function()
        return ctx.handle:create('location', {
            x = camera().x, y = camera().y, z = camera().z + (camera().far_z or 0.0),
        })
    end
    common.GetCameraMargin = function(_, which) return 0.0 end
    common.GetCameraBoundMinX = function() return camera().bounds[1] end
    common.GetCameraBoundMinY = function() return camera().bounds[2] end
    common.GetCameraBoundMaxX = function() return camera().bounds[3] end
    common.GetCameraBoundMaxY = function() return camera().bounds[4] end

    -------------------------------------------------------------------
    -- 电影 / 界面
    -------------------------------------------------------------------
    common.CinematicMode = function(_, flag)
        ctx.game.cinematic = H.boolean(flag, 'CinematicMode')
    end
    common.SetCinematicScene = function(_, portrait, color, text, time) end
    common.EndCinematicScene = function() end
    common.SetIntroShotText = function(_, text) end
    common.PlayCinematic = function(_, path) end
    common.PlayModelCinematic = function(_, path) end
    common.SetOpCinematicAvailable = function(_, campaign, available) end
    common.SetEdCinematicAvailable = function(_, campaign, available) end

    -- 预初始化镜头代理，兼容 JASS-first bridge 写 VM 后直接读取 ctx.game.camera.*。
    camera()
    api:impls_table('jass.common', common)
    -- 顺便注册给 jass.code（Blizzard.j 里也有同名包装）
    for name, fn in pairs(common) do
        local code = api.db.modules['jass.code'] and api.db.modules['jass.code'].functions[name]
        if code and not api:impl_of('jass.code', name) then
            api:impl('jass.code', name, fn)
        end
    end
    return common
end

return R
