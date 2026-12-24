-- sim/context.lua — 虚拟环境上下文：世界状态、事件分发、输出与错误上下文
--
-- 说明：所有 native 实现通过 ctx 访问世界状态。ctx 自己不实现 native，
-- 只提供各模块共用的基础设施：
--   * 玩家/单位/游戏状态容器
--   * 事件索引与触发器执行（条件同步求值，动作在独立线程里执行）
--   * 消息/日志/print 捕获
--   * 时间变化回调（泄漏采样）
local U = require 'sim.util'
local Handle = require 'sim.handle'
local Sched = require 'sim.sched'
local Errors = require 'sim.errors'
local Leak = require 'sim.leak'
local API = require 'sim.api'

local Ctx = {}
Ctx.__index = Ctx

local MAX_OUTPUT = 20000

-- RNG 状态由 JASS VM（DLL bridge）持有；Lua 侧只保留同接口适配器。
-- 这样 common.GetRandomInt/GetRandomReal 与 JASS 调用共享同一序列，
-- 同时 AI/BJ/战斗等 Lua 代码继续使用 ctx.rng:next_int/next_real_range。
local function make_vm_rng(vm)
    local rng = {}
    function rng:seed(seed) return vm:rng_seed(seed) end
    function rng:next_int(min, max) return vm:rng_next_int(min, max) end
    function rng:next_real() return vm:rng_next_real() end
    function rng:next_real_range(min, max)
        return min + (max - min) * vm:rng_next_real()
    end
    return rng
end

-- 游戏速度/难度状态由 JASS VM（DLL bridge）持有；Lua 的 ctx.game 通过
-- 元表代理这两个字段，其他 ctx.game 字段仍是普通 Lua 表字段。
local function make_game_proxy(game, vm)
    local fields = {
        speed = { get = 'game_get_speed', set = 'game_set_speed' },
        difficulty = { get = 'game_get_difficulty', set = 'game_set_difficulty' },
        paused = { get = 'game_get_paused', set = 'game_set_paused' },
        ended = { get = 'game_get_ended', set = 'game_set_ended' },
        time_of_day = { get = 'game_get_time_of_day', set = 'game_set_time_of_day' },
        time_scale = { get = 'game_get_time_scale', set = 'game_set_time_scale' },
        tod_suspended = { get = 'game_get_tod_suspended', set = 'game_set_tod_suspended' },
        time_of_day_start = { get = 'game_get_tod_start', set = 'game_set_tod_start' },
        game_time = { get = 'game_get_game_time', set = 'game_set_game_time' },
    }
    return setmetatable(game, {
        __index = function(t, key)
            local field = fields[key]
            if field then return vm[field.get](vm) end
            return rawget(t, key)
        end,
        __newindex = function(t, key, value)
            local field = fields[key]
            if field then
                vm[field.set](vm, value)
                return
            end
            rawset(t, key, value)
        end,
    })
end

-----------------------------------------------------------------------------
-- 构造
-----------------------------------------------------------------------------
---@param opts table 运行配置（见 sim/cli.lua）
function Ctx.new(opts)
    opts = opts or {}
    local self = setmetatable({
        cfg = opts,
        simRoot = opts.sim_root or '.',
        db = nil,          -- 由 runtime 注入
        players = {},      -- index -> 玩家句柄
        player_by_id = {}, -- index -> 状态
        unit_types = {},   -- 单位类型 id -> 元信息
        messages = {},     -- DisplayTextToPlayer / BJDebugMsg 等
        logs = {},         -- jass.log
        output = {},       -- print
        imports = {},      -- import 缓存：绝对路径 -> 模块
        event_index = {},  -- family -> eventid -> registration list
        region_index = {}, -- 区域 id -> registration list
        range_index = {},  -- TriggerRegisterUnitInRange 的登记列表（按注册顺序）
        callback_stack = {},
        current_origin = nil,
        current_event = nil,
        aborted = false,
        abort_reason = nil,
        abort_reported = false,
        game = {
            random_seed = 0,
        },
        stats = { events = 0, conditions = 0, actions = 0, native_calls = 0 },
    }, Ctx)
    self.handle = Handle.new(self)
    self.game_state_hook = function(state, old_value, new_value)
        self:check_game_state_event(state, old_value, new_value)
    end
    -- The bridge roots only this weak box; ctx owns the callback strongly.
    -- This avoids keeping the whole VM/runtime alive through the Lua registry.
    self.handle.vm:set_game_state_hook(setmetatable(
        { self.game_state_hook }, { __mode = 'v' }))
    self.player_state_hook = function(pid, state, old_value, new_value)
        self:check_player_state_event(self:player(pid), state, old_value, new_value)
    end
    if self.handle.vm.set_player_state_hook then
        self.handle.vm:set_player_state_hook(setmetatable(
            { self.player_state_hook }, { __mode = 'v' }))
    end
    self.handle.vm:game_set_day_length(self.cfg.day_length or 480.0)
    self.rng = make_vm_rng(self.handle.vm)
    self.rng:seed(opts.seed)
    self.game = make_game_proxy(self.game, self.handle.vm)
    self.sched = Sched.new(self)
    self.errors = Errors.new(self)
    self.leak = Leak.new(self)
    return self
end

--- 初始化玩家（真实游戏 16 个玩家槽位始终存在）
function Ctx:init_players(count)
    self.online_players = count or self.cfg.players or 4
    for i = 0, 15 do
        local name
        if i < 12 then
            name = '玩家' .. (i + 1)
            if i >= self.online_players then name = '电脑' .. (i + 1) end
        elseif i == 12 then
            name = '中立敌对'
        elseif i == 13 then
            name = '中立受害者'
        elseif i == 14 then
            name = '中立特殊'
        else
            name = '中立被动'
        end
        -- common.j 枚举值：MAP_CONTROL_USER=0 / COMPUTER=1 / NEUTRAL=3；
        -- PLAYER_SLOT_STATE_EMPTY=0 / PLAYING=1 / LEFT=2。
        -- 0..11 是非中立玩家槽位：--players 指定的前 N 个是用户，其余为电脑（同样处于 PLAYING）；
        -- 12..15 是四个中立玩家（同样属于在世界中活动的玩家，只是 controller=NEUTRAL）。
        local controller = 1
        local slot_state = 1
        if i < 12 then
            controller = (i < self.online_players) and 0 or 1
        else
            controller = 3
        end
        local state = {
            index = i,
            name = name,
            color = i,
            controller = controller,
            slot_state = slot_state,
            race = 1,
            team = (i < 12) and (i // 4) or 0,
            online = i < self.online_players,
            handicap = 100,
            gold = 500,
            lumber = 500,
            food_used = 0,
            food_cap = 100,
            start_location = i,
            alliance = {},
            object_limits = {},
            tech_level = 1,
            has_left = false,
        }
        self.player_by_id[i] = state
        self.players[i] = self.handle:create('player', state)
        self.handle.vm:player_set_index(self.handle:id_of(self.players[i]), i)
    end
    self.players_initialized = true
    if self.after_init_players then self.after_init_players() end
end

function Ctx:now()
    return self.sched.now
end

function Ctx:player(index)
    index = math.tointeger(index) or 0
    if index < 0 then index = 0 end
    if index > 15 then index = 15 end
    local p = self.players[index]
    if p then return p end
    -- 兜底：玩家槽位被销毁（正常不会发生）
    local state = self.player_by_id[index] or { index = index, name = '玩家' .. index }
    self.player_by_id[index] = state
    self.players[index] = self.handle:create('player', state)
    self.handle.vm:player_set_index(self.handle:id_of(self.players[index]), index)
    return self.players[index]
end

function Ctx:player_state(player_proxy)
    local rec = self.handle:rec_of(player_proxy)
    if rec and rec.type == 'player' then return rec.state end
    return nil
end

function Ctx:owner_of(unit_proxy)
    local rec = self.handle:rec_of(unit_proxy)
    if rec and rec.type == 'unit' then return rec.state.owner end
    return nil
end

-----------------------------------------------------------------------------
-- 单位类型元信息
-----------------------------------------------------------------------------
function Ctx:register_unit_type(type_id, meta)
    local base = {
        hp = 100.0,
        max_hp = 100.0,
        mana = 0.0,
        max_mana = 0.0,
        hero = false,
        level = 1,
        name = '',
        armor = 0.0,
        attack = 10.0,
        move_speed = 270.0,
    }
    local info = self.unit_types[type_id]
    if not info then
        info = {}
        self.unit_types[type_id] = info
    end
    for k, v in pairs(base) do if info[k] == nil then info[k] = v end end
    for k, v in pairs(meta or {}) do info[k] = v end
    return info
end

function Ctx:unit_type_info(type_id)
    local info = self.unit_types[type_id]
    if not info then
        info = self:register_unit_type(type_id, {})
    end
    return info
end

-----------------------------------------------------------------------------
-- 单位遍历
-----------------------------------------------------------------------------
function Ctx:iter_units()
    return self.handle:iter_alive 'unit'
end

function Ctx:unit_count()
    return self.handle.counts.unit or 0
end

function Ctx:iter_units_of_player(player_proxy)
    local owner_id = self.handle:id_of(player_proxy)
    local iter = self.handle:iter_alive 'unit'
    return function()
        while true do
            local unit, rec = iter()
            if not unit then return nil end
            local owner = rec.state.owner
            if owner and self.handle:id_of(owner) == owner_id then
                return unit, rec
            end
        end
    end
end

-----------------------------------------------------------------------------
-- 输出捕获
-----------------------------------------------------------------------------
local function bump(list, item)
    if #list < MAX_OUTPUT then
        list[#list + 1] = item
    end
end

function Ctx:emit(text, level)
    text = tostring(text)
    if self.cfg.verbose then
        local prefix = level and ('[' .. level .. '] ') or ''
        io.write(prefix, text, '\n')
        io.flush()
    end
    bump(self.output, { time = self.sched.now, text = text, level = level })
end

--- print() 的实现
function Ctx:print(...)
    local n = select('#', ...)
    local parts = {}
    for i = 1, n do
        local v = select(i, ...)
        parts[i] = (type(v) == 'string') and v or U.fmt(v)
    end
    local text = table.concat(parts, '\t')
    bump(self.output, { time = self.sched.now, text = text, level = 'print' })
    if self.cfg.verbose or self.cfg.show_print then
        io.write('[print] ', text, '\n')
        io.flush()
    end
end

function Ctx:message(kind, player, text, extra)
    text = tostring(text)
    local entry = {
        time = self.sched.now,
        kind = kind or 'message',
        player = player,
        player_id = self.handle:id_of(player),
        text = text,
        extra = extra,
    }
    bump(self.messages, entry)
    if self.cfg.verbose then
        local who = ''
        if player then
            local st = self:player_state(player)
            if st then who = '<' .. st.name .. '> ' end
        end
        io.write(string.format('[%s %.2fs] %s%s\n', kind or 'msg', self.sched.now, who, text))
        io.flush()
    end
    return entry
end

function Ctx:log(level, text)
    text = tostring(text)
    bump(self.logs, { time = self.sched.now, level = level or 'info', text = text })
    if self.cfg.verbose then
        io.write(string.format('[log.%s %.2fs] %s\n', level or 'info', self.sched.now, text))
        io.flush()
    end
end

-----------------------------------------------------------------------------
-- 回调上下文
-----------------------------------------------------------------------------
function Ctx:enter_callback(info)
    self.callback_stack[#self.callback_stack + 1] = info
    self.current_origin = info.origin
    if info.event then self.current_event = info.event end
    self.callback_depth = #self.callback_stack
end

function Ctx:leave_callback()
    local info = self.callback_stack[#self.callback_stack]
    if info then self.callback_stack[#self.callback_stack] = nil end
    local parent = self.callback_stack[#self.callback_stack]
    self.current_origin = parent and parent.origin or nil
    self.current_event = parent and parent.event or nil
    self.callback_depth = #self.callback_stack
end

function Ctx:current_site()
    return U.callsite(3, self.simRoot)
end

function Ctx:trace(levels)
    return U.short_stack(levels or 6, 2, self.simRoot)
end

-----------------------------------------------------------------------------
-- 中止
-----------------------------------------------------------------------------
function Ctx:abort_runaway(reason)
    if self.aborted then return end
    self.aborted = true
    self.abort_reason = reason
    self.errors:capture('runaway', reason, { origin = '调度器' })
    if self.cfg.verbose then
        io.write('[abort] ' .. reason .. '\n')
    end
end

function Ctx:abort_after_errors(reason)
    if self.aborted then return end
    self.aborted = true
    self.abort_reason = reason
end

-----------------------------------------------------------------------------
-- 时间变化：更新游戏时间、采样
-----------------------------------------------------------------------------
function Ctx:on_time_changed(now)
    self.game.game_time = now
    local day_length = self.cfg.day_length or 480.0
    self.handle.vm:game_set_day_length(day_length)
    local g = self.game
    local old_tod = g.time_of_day
    g.time_scale = g.time_scale or 1.0
    g.time_of_day_start = g.time_of_day_start or 8.0
    if not g.tod_suspended then
        g.time_of_day = (g.time_of_day_start + now * g.time_scale / day_length * 24.0) % 24.0
    end
    -- 时间推进引起 TIME_OF_DAY 变化时评估游戏状态事件（边沿触发，避免每 tick 重复）
    if g.time_of_day ~= old_tod then
        local C = self.api and self.api.modules and self.api.modules['jass.common']
        local state_id = C and C.GAME_STATE_TIME_OF_DAY
        if state_id ~= nil then
            self:check_game_state_event(state_id, old_tod, g.time_of_day)
        end
    end
    if self.leak and self.leak.sampling then
        self.leak:maybe_sample(now)
    end
end

-----------------------------------------------------------------------------
-- 事件系统
-----------------------------------------------------------------------------
local function event_family_index(self, family)
    local index = self.event_index[family]
    if not index then
        index = {}
        self.event_index[family] = index
    end
    return index
end

--- 注册事件（由 TriggerRegister* native 调用）
---@param trigger table 触发器句柄代理
---@param family string unitevent|playerunitevent|playerevent|gameevent|widgetevent|dialogevent|enterregion|leaveregion
---@param event_id integer|string
---@param extra table|nil {unit=, player=, region=, filter=}
function Ctx:register_event(trigger, family, event_id, extra)
    extra = extra or {}
    local registration = {
        trigger = trigger,
        trigger_id = self.handle:id_of(trigger),
        family = family,
        event = event_id,
        unit = extra.unit,
        unit_id = extra.unit and self.handle:id_of(extra.unit),
        player = extra.player,
        player_id = extra.player and self.handle:id_of(extra.player),
        region = extra.region,
        filter = extra.filter,
        active = true,
    }
    if family == 'enterregion' or family == 'leaveregion' then
        local rid = self.handle:id_of(registration.region)
        local list = self.region_index[rid]
        if not list then
            list = {}
            self.region_index[rid] = list
        end
        list[#list + 1] = registration
    else
        local index = event_family_index(self, family)
        local list = index[event_id]
        if not list then
            list = {}
            index[event_id] = list
        end
        list[#list + 1] = registration
    end
    local rec = self.handle:rec_of(trigger)
    if rec and rec.state then
        rec.state.registrations[#rec.state.registrations + 1] = registration
    end
    return registration
end

--- 触发器销毁时移除登记
function Ctx:unregister_trigger(trigger)
    local rec = self.handle:rec_of(trigger)
    if not rec or not rec.state then return end
    for _, registration in ipairs(rec.state.registrations) do
        registration.active = false
    end
    rec.state.registrations = {}
end

local function registration_matches(self, registration, data)
    if not registration.active then return false end
    if registration.chat ~= nil then
        local chat = data.chat or ''
        if registration.exact then
            if chat ~= registration.chat then return false end
        else
            if not chat:find(registration.chat, 1, true) then return false end
        end
        data.matched = registration.chat
    end
    local family = registration.family
    if family == 'unitevent' or family == 'enterregion' or family == 'leaveregion' then
        if registration.unit_id and data.unit and self.handle:id_of(data.unit) ~= registration.unit_id then
            return false
        end
        return true
    elseif family == 'playerunitevent' then
        if registration.player_id and data.player and self.handle:id_of(data.player) ~= registration.player_id then
            return false
        end
        return true
    elseif family == 'playerevent' or family == 'dialogevent' then
        if registration.player_id and data.player and self.handle:id_of(data.player) ~= registration.player_id then
            return false
        end
        return true
    elseif family == 'gameevent' then
        return true
    elseif family == 'widgetevent' then
        if registration.unit_id and data.widget and self.handle:id_of(data.widget) ~= registration.unit_id then
            return false
        end
        return true
    end
    return true
end

--- 执行触发器的所有条件（同步）
function Ctx:run_conditions(trigger_state, ev)
    local conditions = trigger_state.conditions
    if #conditions == 0 then return true end
    local saved_event = self.current_event
    local saved_origin = self.current_origin
    self.current_event = ev
    self.current_origin = ev.origin
    local result = true
    for _, condition in ipairs(conditions) do
        self.stats.conditions = self.stats.conditions + 1
        local fn = condition.fn
        local handle = condition.handle
        -- 挂在触发器上的 boolexpr 句柄如果已经被 DestroyBoolExpr 销毁，
        -- 不能继续执行添加条件时缓存的旧闭包：记录 use_after_destroy 并报运行期错误。
        if handle ~= nil and type(handle) ~= 'function' then
            local hrec = self.handle:rec_of(handle)
            if hrec and hrec.destroyed then
                self.handle:record_use_after_destroy(hrec, 'TriggerEvaluate')
                self.errors:capture('runtime',
                    '条件求值: 使用的 boolexpr 已销毁，触发器条件无法执行',
                    { origin = ev.origin .. ' 的条件' })
                result = false
                break
            end
            if hrec and hrec.state and type(hrec.state.fn) == 'function' then
                fn = hrec.state.fn
            end
        end
        if type(fn) == 'function' then
            local ok, value = xpcall(fn, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            if not ok then
                self.errors:capture('runtime', value, {
                    origin = ev.origin .. ' 的条件',
                })
                result = false
                break
            end
            if not value then
                result = false
                break
            end
        end
    end
    self.current_event = saved_event
    self.current_origin = saved_origin
    return result
end

--- 在独立线程中执行触发器动作（同步执行到第一次等待）
function Ctx:start_trigger_actions(trigger_proxy, ev)
    local rec = self.handle:rec_of(trigger_proxy)
    if not rec or rec.destroyed then return end
    local state = rec.state
    local actions = {}
    for i, action in ipairs(state.actions) do actions[i] = action end
    local origin = string.format('触发器#%#x', rec.id)
    self.sched:spawn_now(function()
        for _, action in ipairs(actions) do
            local fn = action.fn
            if type(fn) == 'function' then
                self.stats.actions = self.stats.actions + 1
                fn()
            end
        end
    end, origin, ev)
end

--- 派发一个事件到所有登记的触发器
---@param data table {unit=, player=, widget=, damage=, ...}
function Ctx:fire_event(family, event_id, data)
    data = data or {}
    if family == 'enterregion' or family == 'leaveregion' then
        local rid = data.region and self.handle:id_of(data.region)
        local list = rid and self.region_index[rid]
        if not list then return 0 end
        local fired = 0
        for _, registration in ipairs(list) do
            if registration.active and registration.family == family then
                fired = fired + self:fire_registration(registration, data)
            end
        end
        return fired
    end

    local index = self.event_index[family]
    local list = index and index[event_id]
    if not list or #list == 0 then return 0 end
    local fired = 0
    for _, registration in ipairs(list) do
        if registration_matches(self, registration, data) then
            fired = fired + self:fire_registration(registration, data)
        end
    end
    self.stats.events = self.stats.events + 1
    return fired
end

function Ctx:fire_registration(registration, data)
    local trigger_proxy = registration.trigger
    local rec = self.handle:rec_of(trigger_proxy)
    if not rec or rec.destroyed then
        registration.active = false
        return 0
    end
    local state = rec.state
    if not state.enabled then return 0 end
    local ev = {
        family = registration.family,
        -- trigger_event_id 用于把内部索引键（如 playerstate 枚举值）映射成
        -- GetTriggerEventId() 应返回的 EVENT_*_LIMIT 常量
        id = registration.trigger_event_id or registration.event,
        trigger = trigger_proxy,
        unit = data.unit,
        player = data.player or (data.unit and self:owner_of(data.unit)),
        widget = data.widget or data.unit,
        data = data,
        origin = string.format('触发器#%#x 的事件响应', rec.id),
    }
    if registration.filter then
        local filter_state = registration.filter
        if filter_state and type(filter_state.fn) == 'function' then
            -- 过滤回调运行在事件上下文里：GetTriggerUnit / GetFilterUnit 都指向事件单位，
            -- 嵌套触发时会保存并恢复外层上下文与过滤单位。
            local saved_event, saved_origin = self.current_event, self.current_origin
            local saved_filter_unit = self.filter_unit
            self.current_event = ev
            self.current_origin = ev.origin
            if data.unit then self.filter_unit = data.unit end
            local ok, pass = xpcall(filter_state.fn, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            self.current_event, self.current_origin = saved_event, saved_origin
            self.filter_unit = saved_filter_unit
            if not ok then
                self.errors:capture('runtime', pass, { origin = ev.origin .. ' 的过滤回调' })
                return 0
            end
            if not pass then return 0 end
        end
    end
    local pass = self:run_conditions(state, ev)
    if not pass then return 0 end
    self:start_trigger_actions(trigger_proxy, ev)
    self.stats.events = self.stats.events + 1
    return 1
end

-----------------------------------------------------------------------------
-- 状态事件 / 全局变量事件 / 单位进入范围事件
--
-- 这些事件不是由 fire_event 的 (family, eventid) 索引直接派发，而是由
-- SetPlayerState / SetTimeOfDay / Sched:advance / 单位移动等位置主动调用下面的
-- check_* 方法；登记本身仍走 register_event，因此 DestroyTrigger 能统一失效。
-----------------------------------------------------------------------------

--- limitop 比较。比较函数由 common_event_ext 安装时注入（context 不硬编码操作符数值）。
function Ctx:limit_holds(op, value, limit, where)
    local compare = self.limit_compare
    if type(compare) ~= 'function' then
        error((where or '状态事件') .. ': limitop 比较器未安装（common_event_ext 未加载？）', 0)
    end
    return compare(op, value, limit, where or '状态事件')
end

--- SetPlayerState 之后：真实引擎把每次状态写入都作为事件源，新值满足 limitop 即触发。
--- 不要求“由假变真”，因此可以用 GREATER_THAN_OR_EQUAL 0 之类恒真比较当“状态变化”事件。
function Ctx:check_player_state_event(player, state_id, old_value, new_value)
    local index = self.event_index['playerstateevent']
    local list = index and index[state_id]
    if not list or #list == 0 then return 0 end
    local pid = self.handle:id_of(player)
    local fired = 0
    for _, registration in ipairs(list) do
        if registration.active and (not registration.player_id or registration.player_id == pid) then
            if self:limit_holds(registration.op, new_value, registration.limit,
                'TriggerRegisterPlayerStateEvent') then
                fired = fired + self:fire_registration(registration, {
                    player = player,
                    player_state = state_id,
                    old_value = old_value,
                    new_value = new_value,
                    state_value = new_value,
                })
            end
        end
    end
    return fired
end

--- 游戏状态变化（时间推进 / SetTimeOfDay / SetFloatGameState / SetIntegerGameState 后调用）。
--- 采用边沿触发：比较结果由假变真才触发，避免 TIME_OF_DAY 每 tick 重复触发。
function Ctx:check_game_state_event(state_id, old_value, new_value)
    local index = self.event_index['gamestateevent']
    local list = index and index[state_id]
    if not list or #list == 0 then return 0 end
    local fired = 0
    for _, registration in ipairs(list) do
        if registration.active then
            local was = self:limit_holds(registration.op, old_value, registration.limit,
                'TriggerRegisterGameStateEvent')
            local now = self:limit_holds(registration.op, new_value, registration.limit,
                'TriggerRegisterGameStateEvent')
            if now and not was then
                fired = fired + self:fire_registration(registration, {
                    game_state = state_id,
                    old_value = old_value,
                    new_value = new_value,
                    state_value = new_value,
                })
            end
        end
    end
    return fired
end

--- 全局变量事件：轮询 _G 中同名全局变量。只有值发生变化且新数值满足 limitop 才触发；
--- 真实引擎是每次对全局变量赋值时即时评估，这里由 Sched:advance 在事件派发后和推进结束时检查。
function Ctx:check_variable_events()
    local index = self.event_index['variableevent']
    if not index then return 0 end
    local names = {}
    for name in pairs(index) do names[#names + 1] = name end
    table.sort(names)
    local fired = 0
    for _, name in ipairs(names) do
        local list = index[name]
        local value = rawget(_G, name)
        local numeric = (type(value) == 'number') and value or nil
        for _, registration in ipairs(list) do
            if registration.active and value ~= registration.last_value then
                local previous = registration.last_value
                registration.last_value = value
                if numeric and self:limit_holds(registration.op, numeric, registration.limit,
                    'TriggerRegisterVariableEvent') then
                    fired = fired + self:fire_registration(registration, {
                        variable = name,
                        variable_name = name,
                        old_value = previous,
                        new_value = numeric,
                        value = numeric,
                    })
                end
            end
        end
    end
    return fired
end

--- 登记“单位进入某单位范围”事件（TriggerRegisterUnitInRange）。
--- 注册时已在范围内的存活单位会被标记为 inside，不立即触发；之后需要先离开再进入。
--- 过滤回调允许为 nil；返回的 registration 会挂到触发器 registrations 上，DestroyTrigger 时失效。
function Ctx:register_unit_in_range(trigger, target, range, filter)
    local target_rec = self.handle:rec_of(target)
    local target_state = target_rec and target_rec.state or {}
    local registration = {
        trigger = trigger,
        trigger_id = self.handle:id_of(trigger),
        family = 'unitinrange',
        event = 'unitinrange',
        trigger_event_id = 0, -- 真实引擎没有公开的 EVENT_UNIT_IN_RANGE 常量；GetTriggerEventId 返回 0
        unit = target,
        unit_id = self.handle:id_of(target),
        target = target,
        target_id = self.handle:id_of(target),
        range = range,
        op = nil,
        limit = nil,
        filter = filter,
        active = true,
        inside = {},
    }
    self.range_index[#self.range_index + 1] = registration
    local rec = self.handle:rec_of(trigger)
    if rec and rec.state then
        rec.state.registrations[#rec.state.registrations + 1] = registration
    end
    -- 注册时快照：已经在范围内的单位视为“原本就在里面”，不立即触发
    local r2 = range * range
    for unit, urec in self.handle:iter_alive 'unit' do
        if urec.id ~= registration.target_id and urec.state.alive ~= false then
            local dx = urec.state.x - target_state.x
            local dy = urec.state.y - target_state.y
            if dx * dx + dy * dy <= r2 then
                registration.inside[urec.id] = true
            end
        end
    end
    return registration
end

--- 单位位置变化（或创建）时检查所有“进入范围”登记。
--- 两种情况都会处理：移动者进入别人的范围；范围中心单位移动导致别的单位进入/离开。
function Ctx:check_unit_in_range(unit, old_x, old_y, new_x, new_y)
    local count = #self.range_index
    if count == 0 then return end
    local urec = self.handle:rec_of(unit)
    if not urec or urec.destroyed then return end
    local uid = urec.id
    local ust = urec.state
    if ust.alive == false then return end -- 死亡单位不触发（复活后走正常移动再判断）
    for i = 1, count do
        local registration = self.range_index[i]
        if registration.active then
            local trec = self.handle:rec_of(registration.target)
            if not trec or trec.destroyed then
                registration.active = false
            else
                local tst = trec.state
                local range = registration.range
                local r2 = range * range
                -- A) 当前单位作为“进入者”：只比较它自己的 inside 状态
                if trec.id ~= uid and tst.alive ~= false then
                    local dx, dy = new_x - tst.x, new_y - tst.y
                    local now_inside = (dx * dx + dy * dy) <= r2
                    local was_inside = registration.inside[uid] == true
                    if now_inside and not was_inside then
                        registration.inside[uid] = true
                        self:fire_registration(registration, {
                            unit = unit,
                            player = ust.owner,
                            range_unit = registration.target,
                        })
                    elseif was_inside and not now_inside then
                        registration.inside[uid] = nil
                    end
                end
                -- B) 当前单位作为“范围中心”：中心移动时重新评估所有存活单位
                if trec.id == uid then
                    for other, orec in self.handle:iter_alive 'unit' do
                        if orec.id ~= uid and orec.state.alive ~= false then
                            local dx = orec.state.x - new_x
                            local dy = orec.state.y - new_y
                            local now_inside = (dx * dx + dy * dy) <= r2
                            local was_inside = registration.inside[orec.id] == true
                            if now_inside and not was_inside then
                                registration.inside[orec.id] = true
                                self:fire_registration(registration, {
                                    unit = other,
                                    player = orec.state.owner,
                                    range_unit = registration.target,
                                })
                            elseif was_inside and not now_inside then
                                registration.inside[orec.id] = nil
                            end
                        end
                    end
                end
            end
        end
    end
end

--- 触发器条件求值（TriggerEvaluate）
function Ctx:evaluate_trigger(trigger_proxy)
    local rec = self.handle:rec_of(trigger_proxy)
    if not rec or rec.destroyed then return false end
    local ev = {
        trigger = trigger_proxy,
        origin = string.format('触发器#%#x 的条件求值', rec.id),
    }
    return self:run_conditions(rec.state, ev)
end

--- 触发器动作执行（TriggerExecute，等待允许）
function Ctx:execute_trigger(trigger_proxy)
    local rec = self.handle:rec_of(trigger_proxy)
    if not rec or rec.destroyed then return end
    local ev = {
        trigger = trigger_proxy,
        origin = string.format('触发器#%#x 的动作', rec.id),
    }
    self:start_trigger_actions(trigger_proxy, ev)
end

--- 重新注册索引（区域修改后调用）
function Ctx:rebuild_region_index(region_proxy)
    local rid = self.handle:id_of(region_proxy)
    local list = self.region_index[rid]
    if not list then return end
    local kept = {}
    for _, registration in ipairs(list) do
        if registration.active then kept[#kept + 1] = registration end
    end
    self.region_index[rid] = kept
end

-----------------------------------------------------------------------------
-- 句柄销毁回调
-----------------------------------------------------------------------------
function Ctx:on_destroy(rec)
    if rec.type == 'trigger' then
        if rec.state and rec.state.registrations then
            self:unregister_trigger(self.handle:wrap(rec))
        end
    elseif rec.type == 'unit' then
        -- 目标单位被移除（RemoveUnit）后，围绕它的“进入范围”登记失效；
        -- 其他单位作为进入者被移除时，清掉它在各登记里的 inside 记录。
        for _, registration in ipairs(self.range_index) do
            if registration.active then
                if registration.target_id == rec.id then
                    registration.active = false
                end
                registration.inside[rec.id] = nil
            end
        end
    end
end

-----------------------------------------------------------------------------
-- 单位创建 / 区域事件 / 事件触发辅助（供各 native 模块共用）
-----------------------------------------------------------------------------
function Ctx:create_unit(owner, type_id, x, y, facing)
    type_id = math.tointeger(type_id) or 0
    local info = self:unit_type_info(type_id)
    local state = {
        type_id = type_id,
        owner = owner,
        x = (tonumber(x) or 0.0) + 0.0,
        y = (tonumber(y) or 0.0) + 0.0,
        z = 0.0,
        facing = (tonumber(facing) or 270.0) + 0.0,
        hp = info.hp,
        max_hp = info.max_hp,
        mana = info.mana,
        max_mana = info.max_mana,
        hero = info.hero,
        level = info.level,
        name = info.name,
        alive = true,
        flying = false,
        paused = false,
        invulnerable = false,
        selected = false,
        abilities = {},
        items = {},
        buffs = {},
        orders = {},
        attributes = { str = 0, agi = 0, int = 0 },
        types = {},
        move_speed = info.move_speed,
        acquisition_range = 500.0,
        armor = info.armor,
        damage = info.attack,
        defense = 0.0,
        exp = 0.0,
        proper_names = {},
        sleep = false,
        hidden = false,
        vertex_color = { 255, 255, 255, 255 },
        time_scale = 1.0,
        animation = '',
        max_life = info.max_hp,
        life_regen = 0.0,
        mana_regen = 0.0,
        unit_state = {},
    }
    local unit = self.handle:create('unit', state)
    -- 区域进入事件由移动接口触发；创建单位时同步检查一次
    -- 单位进入范围事件：新建单位若落在某个注册范围内，视为“进入”并触发一次
    if #self.range_index > 0 then
        self:check_unit_in_range(unit, state.x, state.y, state.x, state.y)
    end
    return unit
end

function Ctx:unit_state(unit)
    local rec = self.handle:rec_of(unit)
    if rec and rec.type == 'unit' then
        if self.ensure_unit_stock then
            self.ensure_unit_stock(rec.state, rec.id)
        end
        return rec.state
    end
    return nil
end

--- 单位位置变化时检查所有区域的进入/离开事件
function Ctx:check_regions(unit, old_x, old_y, new_x, new_y)
    for region, rec in self.handle:iter_alive 'region' do
        local state = rec.state
        local inside_before = self:region_contains(state, old_x, old_y)
        local inside_after = self:region_contains(state, new_x, new_y)
        if not inside_before and inside_after then
            self:fire_event('enterregion', 'enter', { unit = unit, region = region })
        elseif inside_before and not inside_after then
            self:fire_event('leaveregion', 'leave', { unit = unit, region = region })
        end
    end
    -- TriggerRegisterUnitInRange 的进入检测与区域进入/离开共用同一个移动钩子
    self:check_unit_in_range(unit, old_x, old_y, new_x, new_y)
end

function Ctx:region_contains(region_state, x, y)
    for _, rect in ipairs(region_state.rects or {}) do
        if x >= rect.minx and x <= rect.maxx and y >= rect.miny and y <= rect.maxy then
            return true
        end
    end
    return false
end

--- 触发单位死亡事件
function Ctx:fire_unit_death(unit, killer, source)
    local state = self:unit_state(unit)
    if not state or not state.alive then return end
    state.alive = false
    state.hp = 0.0
    local owner = state.owner
    local data = { unit = unit, player = owner, source = source, killing_unit = killer }
    self:fire_event('unitevent', 53, data)           -- EVENT_UNIT_DEATH
    if owner then
        self:fire_event('playerunitevent', 20, data) -- EVENT_PLAYER_UNIT_DEATH
    end
    self:fire_event('widgetevent', 'death', { widget = unit, unit = unit, player = owner })
end

--- 玩家聊天（方便测试与脚本模拟）
function Ctx:send_chat(player_index, text)
    local player = self:player(player_index)
    self:fire_event('playerevent', 16, { player = player, chat = text }) -- EVENT_PLAYER_CHAT
end

return Ctx
