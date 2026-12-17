-- sim/natives/common_core.lua — common.j 基础函数：转换、字符串、数学、随机、游戏时间
local H = require 'sim.check'
local U = require 'sim.util'

local R = {}

local function fourcc_string(value)
    if type(value) ~= 'number' then return U.fmt(value) end
    local ok, s = pcall(string.pack, '>i4', value)
    if ok and #s == 4 then
        local printable = true
        for i = 1, 4 do
            local b = s:byte(i)
            if b < 32 or b > 126 then
                printable = false
                break
            end
        end
        if printable then return s end
    end
    return ''
end

R.fourcc_string = fourcc_string

--- 注册全部 Convert*：这些函数只是把整数包装成对应句柄类型，本地统一返回整数
local CONVERT_NAMES = {
    'ConvertAIDifficulty', 'ConvertAllianceType', 'ConvertAttackType', 'ConvertBlendMode',
    'ConvertCameraField', 'ConvertDamageType', 'ConvertDialogEvent', 'ConvertEffectType',
    'ConvertFGameState', 'ConvertFogState', 'ConvertGameDifficulty', 'ConvertGameEvent',
    'ConvertGameSpeed', 'ConvertGameType', 'ConvertIGameState', 'ConvertItemType',
    'ConvertLimitOp', 'ConvertMapControl', 'ConvertMapDensity', 'ConvertMapFlag',
    'ConvertMapSetting', 'ConvertMapVisibility', 'ConvertPathingType', 'ConvertPlacement',
    'ConvertPlayerColor', 'ConvertPlayerEvent', 'ConvertPlayerGameResult',
    'ConvertPlayerScore', 'ConvertPlayerSlotState', 'ConvertPlayerState',
    'ConvertPlayerUnitEvent', 'ConvertRace', 'ConvertRacePref', 'ConvertRarityControl',
    'ConvertSoundType', 'ConvertStartLocPrio', 'ConvertTexMapFlags', 'ConvertUnitEvent',
    'ConvertUnitState', 'ConvertUnitType', 'ConvertVersion', 'ConvertVolumeGroup',
    'ConvertWeaponType', 'ConvertWidgetEvent',
}

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}

    for _, name in ipairs(CONVERT_NAMES) do
        common[name] = function(_, i)
            return H.integer(i, name, 0)
        end
    end

    -------------------------------------------------------------------
    -- 数学（角度制）
    -------------------------------------------------------------------
    local rad = math.rad
    local deg = math.deg
    common.Deg2Rad = function(_, d) return rad(H.real(d, 'Deg2Rad')) end
    common.Rad2Deg = function(_, r) return deg(H.real(r, 'Rad2Deg')) end
    common.Sin = function(_, d) return math.sin(rad(H.real(d, 'Sin'))) end
    common.Cos = function(_, d) return math.cos(rad(H.real(d, 'Cos'))) end
    common.Tan = function(_, d) return math.tan(rad(H.real(d, 'Tan'))) end
    common.Asin = function(_, r) return deg(math.asin(H.real(r, 'Asin'))) end
    common.Acos = function(_, r) return deg(math.acos(H.real(r, 'Acos'))) end
    common.Atan = function(_, r) return deg(math.atan(H.real(r, 'Atan'))) end
    common.Atan2 = function(_, y, x) return deg(math.atan(H.real(y, 'Atan2'), H.real(x, 'Atan2'))) end
    common.SquareRoot = function(_, r)
        local v = H.real(r, 'SquareRoot')
        if v < 0 then return 0.0 end
        return math.sqrt(v)
    end
    common.Pow = function(_, a, b) return H.real(a, 'Pow') ^ H.real(b, 'Pow') end
    common.RAbs = function(_, r) return math.abs(H.real(r, 'RAbs')) end
    common.RSign = function(_, r)
        local v = H.real(r, 'RSign')
        if v > 0 then return 1.0 elseif v < 0 then return -1.0 else return 0.0 end
    end
    common.RMin = function(_, a, b) return math.min(H.real(a, 'RMin'), H.real(b, 'RMin')) end
    common.RMax = function(_, a, b) return math.max(H.real(a, 'RMax'), H.real(b, 'RMax')) end
    common.IMin = function(_, a, b) return math.min(H.integer(a, 'IMin'), H.integer(b, 'IMin')) end
    common.IMax = function(_, a, b) return math.max(H.integer(a, 'IMax'), H.integer(b, 'IMax')) end
    common.IMod = function(_, a, b)
        return H.integer(a, 'IMod') % H.integer(b, 'IMod')
    end
    common.ModuloInteger = function(_, a, b)
        local d = H.integer(b, 'ModuloInteger')
        if d == 0 then return 0 end
        return H.integer(a, 'ModuloInteger') % d
    end
    common.ModuloReal = function(_, a, b)
        local d = H.real(b, 'ModuloReal')
        if d == 0 then return 0.0 end
        return H.real(a, 'ModuloReal') % d
    end

    -------------------------------------------------------------------
    -- 数值转换
    -------------------------------------------------------------------
    common.I2R = function(_, i) return H.integer(i, 'I2R') + 0.0 end
    common.R2I = function(_, r)
        local v = H.real(r, 'R2I')
        if v >= 0 then return math.floor(v) end
        return math.ceil(v)
    end
    common.I2S = function(_, i) return tostring(H.integer(i, 'I2S')) end
    common.S2I = function(_, s)
        local v = tonumber(H.string(s, 'S2I'))
        return v and math.floor(v) or 0
    end
    common.R2S = function(_, r)
        local v = H.real(r, 'R2S')
        if v == math.floor(v) and math.abs(v) < 1e15 then
            return string.format('%d.000', math.tointeger(v) or math.floor(v))
        end
        return string.format('%.3f', v)
    end
    common.S2R = function(_, s)
        return tonumber(H.string(s, 'S2R')) or 0.0
    end
    common.R2SW = function(_, r, width, precision)
        width = H.integer(width, 'R2SW', 0)
        precision = H.integer(precision, 'R2SW', 0)
        return string.format('%.' .. precision .. 'f', H.real(r, 'R2SW'))
    end
    common.I2B = function(_, i) return H.integer(i, 'I2B') ~= 0 end
    common.B2I = function(_, b) return H.boolean(b, 'B2I') and 1 or 0 end

    -------------------------------------------------------------------
    -- 字符串
    -------------------------------------------------------------------
    common.StringLength = function(_, s) return #H.string(s, 'StringLength') end
    common.SubString = function(_, s, start, finish)
        s = H.string(s, 'SubString')
        start = H.integer(start, 'SubString', 0)
        finish = H.integer(finish, 'SubString', #s)
        if start < 0 then start = 0 end
        return s:sub(start + 1, finish)
    end
    common.StringCase = function(_, s, upper)
        s = H.string(s, 'StringCase')
        if H.boolean(upper, 'StringCase') then return s:upper() end
        return s:lower()
    end
    common.StringHash = function(_, s)
        s = H.string(s, 'StringHash')
        local h = 0
        for i = 1, #s do
            h = (h * 31 + s:byte(i)) & 0xFFFFFFFF
        end
        if h > 0x7FFFFFFF then h = h - 0x100000000 end
        return h
    end
    common.GetLocalizedString = function(_, s) return H.string(s, 'GetLocalizedString') end
    common.GetLocalizedHotkey = function(_, s) return H.string(s, 'GetLocalizedHotkey') end
    common.GetObjectName = function(_, type_id)
        return fourcc_string(type_id)
    end
    common.UnitId2String = function(_, id) return fourcc_string(id) end
    common.AbilityId2String = function(_, id) return fourcc_string(id) end
    common.OrderId2String = function(_, id) return fourcc_string(id) end

    -------------------------------------------------------------------
    -- 随机
    -------------------------------------------------------------------
    common.GetRandomInt = function(_, low, high)
        return ctx.rng:next_int(H.integer(low, 'GetRandomInt'), H.integer(high, 'GetRandomInt'))
    end
    common.GetRandomReal = function(_, low, high)
        return ctx.rng:next_real_range(H.real(low, 'GetRandomReal'), H.real(high, 'GetRandomReal'))
    end
    common.SetRandomSeed = function(_, seed)
        ctx.rng = U.rng(H.integer(seed, 'SetRandomSeed'))
        ctx.game.random_seed = H.integer(seed, 'SetRandomSeed')
    end

    -------------------------------------------------------------------
    -- 句柄 / 对象
    -------------------------------------------------------------------
    common.GetHandleId = function(_, h)
        if h == nil then return 0 end
        local id = ctx.handle:id_of(h)
        if id == 0 and type(h) == 'number' then return h end
        return id
    end
    common.GetObjectName = function(_, type_id) return fourcc_string(type_id) end

    -------------------------------------------------------------------
    -- 游戏时间 / 状态
    -------------------------------------------------------------------
    common.GetTimeOfDay = function() return ctx.game.time_of_day end
    common.SetTimeOfDay = function(_, value)
        local v = H.real(value, 'SetTimeOfDay')
        local g = ctx.game
        local old = g.time_of_day
        local day_length = ctx.cfg.day_length or 480.0
        g.time_of_day_start = (v - ctx.sched.now * (g.time_scale or 1.0) / day_length * 24.0) % 24.0
        g.time_of_day = v % 24.0
        -- 游戏状态事件：TIME_OF_DAY 边沿触发（比较结果由假变真才算“进入”该状态）
        if g.time_of_day ~= old and C.GAME_STATE_TIME_OF_DAY ~= nil then
            ctx:check_game_state_event(C.GAME_STATE_TIME_OF_DAY, old, g.time_of_day)
        end
    end
    common.GetTimeOfDayScale = function() return ctx.game.time_scale or 1.0 end
    common.SetTimeOfDayScale = function(_, scale)
        local v = H.real(scale, 'SetTimeOfDayScale')
        local g = ctx.game
        local current = g.time_of_day
        g.time_scale = v
        local day_length = ctx.cfg.day_length or 480.0
        g.time_of_day_start = (current - ctx.sched.now * v / day_length * 24.0) % 24.0
    end
    common.SuspendTimeOfDay = function(_, suspend)
        ctx.game.tod_suspended = H.boolean(suspend, 'SuspendTimeOfDay')
    end
    common.GetGameTime = function() return ctx.sched.now end
    common.GetGameDifficulty = function() return ctx.game.difficulty end
    common.SetGameDifficulty = function(_, d) ctx.game.difficulty = H.integer(d, 'SetGameDifficulty') end
    common.GetGameSpeed = function() return ctx.game.speed end
    common.SetGameSpeed = function(_, speed) ctx.game.speed = H.integer(speed, 'SetGameSpeed') end
    common.GetGamePlacement = function() return 0 end
    common.SetGamePlacement = function() end
    common.GetGameTypeSelected = function() return 0 end
    common.IsGameTypeSupported = function(_, t)
        return ctx.game.supported_types and ctx.game.supported_types[H.integer(t, 'IsGameTypeSupported')] or false
    end
    common.SetGameTypeSupported = function(_, t, supported)
        ctx.game.supported_types = ctx.game.supported_types or {}
        ctx.game.supported_types[H.integer(t, 'SetGameTypeSupported')] = H.boolean(supported, 'SetGameTypeSupported')
    end
    common.PauseGame = function(_, flag) ctx.game.paused = H.boolean(flag, 'PauseGame') end
    common.GetIntegerGameState = function(_, state)
        state = H.integer(state, 'GetIntegerGameState')
        return (ctx.game.int_state and ctx.game.int_state[state]) or 0
    end
    common.SetIntegerGameState = function(_, state, value)
        local id = H.integer(state, 'SetIntegerGameState')
        local new_value = H.integer(value, 'SetIntegerGameState')
        ctx.game.int_state = ctx.game.int_state or {}
        local old_value = ctx.game.int_state[id] or 0
        ctx.game.int_state[id] = new_value
        -- IGameState 事件（DIVINE_INTERVENTION / DISCONNECTED）：边沿触发
        if new_value ~= old_value then
            ctx:check_game_state_event(id, old_value, new_value)
        end
    end
    common.GetFloatGameState = function(_, state)
        state = H.integer(state, 'GetFloatGameState')
        -- GAME_STATE_TIME_OF_DAY 是 FGameState，直接返回真实昼夜时钟
        if C.GAME_STATE_TIME_OF_DAY ~= nil and state == C.GAME_STATE_TIME_OF_DAY then
            return ctx.game.time_of_day
        end
        return (ctx.game.float_state and ctx.game.float_state[state]) or 0.0
    end
    common.SetFloatGameState = function(_, state, value)
        local id = H.integer(state, 'SetFloatGameState')
        local new_value = H.real(value, 'SetFloatGameState')
        -- FGameState TIME_OF_DAY 复用 SetTimeOfDay 的时钟推进/事件挂钩
        if C.GAME_STATE_TIME_OF_DAY ~= nil and id == C.GAME_STATE_TIME_OF_DAY then
            common.SetTimeOfDay(_, new_value)
            return
        end
        ctx.game.float_state = ctx.game.float_state or {}
        local old_value = ctx.game.float_state[id] or 0.0
        ctx.game.float_state[id] = new_value
        if new_value ~= old_value then
            ctx:check_game_state_event(id, old_value, new_value)
        end
    end
    common.GetTournamentFinishSoonTimeRemaining = function() return 0.0 end

    -------------------------------------------------------------------
    -- 存档（本地不支持真实存档，返回 false 并记录）
    -------------------------------------------------------------------
    common.SaveGame = function(_, name)
        ctx:log('warn', '[save] 本地虚拟机不支持 SaveGame: ' .. tostring(name))
        return false
    end
    common.SaveGameExists = function(_, name) return false end
    common.LoadGame = function(_, name) return false end
    common.SaveGameCache = function(_, cache) return false end
    common.LoadGameCachesFromDisk = function() return false end
    common.ReloadGameCachesFromDisk = function() end
    common.RestartGame = function() ctx:log('warn', '[game] RestartGame 被调用（本地不会真的重开）') end
    common.ReloadGame = function() end
    common.EndGame = function(_, players, show)
        ctx.game.ended = true
        ctx:message('game', nil, 'EndGame 被调用（本地虚拟机只记录，不结束进程）')
    end

    api:impls_table('jass.common', common)
    return common
end

return R
