-- sim/natives/common_core.lua — common.j 基础函数：VM 纯函数转发 + SIM 状态桥接
local H = require 'sim.check'
local JassVM = require 'sim.jass_vm'

local R = {}

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}
    local vm = JassVM.get(ctx)

    -- common.j 的 75 个纯函数（Convert*、字符串/数值转换、三角/平方根/Pow、
    -- rawcode 互转等）由 Rust VM 的 common.rs 实现；这里不再保留第二份实现，
    -- Lua 侧直接调用同一个 VM native。common.j 的 pure 清单由 VM 自己给出，
    -- 避免 SIM 再次维护一份函数名单。
    local function vm_forward(name)
        return function(_, ...)
            local target = vm
            if not target then
                local err
                target, err = JassVM.get(ctx)
                if not target then error(err or 'JASS VM unavailable', 2) end
            end
            if not target:is_loaded() then
                local ok, load_err = target:load('', '')
                if not ok then error(load_err, 2) end
            end
            local result, call_err = target:call_name(name, ...)
            if call_err then error(call_err, 2) end
            return result
        end
    end

    if vm then
        local ok, names = pcall(function() return vm:pure_natives() end)
        if ok and type(names) == 'table' then
            for _, name in ipairs(names) do
                -- GetHandleId 需要 SIM 的句柄对象适配（不是纯 int），留下面处理。
                if name ~= 'GetHandleId' then
                    common[name] = vm_forward(name)
                end
            end
        end
    end

    -- common.j 声明了、但 VM pure 层尚未覆盖的纯函数。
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
    -- SIM 状态桥接（VM 未实现的纯函数留在 SIM）
    -------------------------------------------------------------------
    common.GetLocalizedHotkey = function(_, s) return H.string(s, 'GetLocalizedHotkey') end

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
        local value = H.integer(seed, 'SetRandomSeed')
        ctx.rng:seed(value)
        ctx.game.random_seed = value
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
        return ctx.handle.vm:game_type_supported(H.integer(t, 'IsGameTypeSupported'))
    end
    common.SetGameTypeSupported = function(_, t, supported)
        ctx.handle.vm:game_type_set(
            H.integer(t, 'SetGameTypeSupported'),
            H.boolean(supported, 'SetGameTypeSupported'))
    end
    common.PauseGame = function(_, flag) ctx.game.paused = H.boolean(flag, 'PauseGame') end
    common.GetIntegerGameState = function(_, state)
        return ctx.handle.vm:game_state_get_int(H.integer(state, 'GetIntegerGameState'))
    end
    common.SetIntegerGameState = function(_, state, value)
        local id = H.integer(state, 'SetIntegerGameState')
        local new_value = H.integer(value, 'SetIntegerGameState')
        local old_value = ctx.handle.vm:game_state_get_int(id)
        ctx.handle.vm:game_state_set_int(id, new_value)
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
        return ctx.handle.vm:game_state_get_float(state)
    end
    common.SetFloatGameState = function(_, state, value)
        local id = H.integer(state, 'SetFloatGameState')
        local new_value = H.real(value, 'SetFloatGameState')
        -- FGameState TIME_OF_DAY 复用 SetTimeOfDay 的时钟推进/事件挂钩
        if C.GAME_STATE_TIME_OF_DAY ~= nil and id == C.GAME_STATE_TIME_OF_DAY then
            common.SetTimeOfDay(_, new_value)
            return
        end
        local old_value = ctx.handle.vm:game_state_get_float(id)
        ctx.handle.vm:game_state_set_float(id, new_value)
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
