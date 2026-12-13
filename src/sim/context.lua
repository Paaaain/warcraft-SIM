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

-----------------------------------------------------------------------------
-- 构造
-----------------------------------------------------------------------------
---@param opts table 运行配置（见 sim/cli.lua）
function Ctx.new(opts)
    opts = opts or {}
    local self = setmetatable({
        cfg = opts,
        simRoot = opts.sim_root or '.',
        db = nil, -- 由 runtime 注入
        rng = U.rng(opts.seed),
        players = {},          -- index -> 玩家句柄
        player_by_id = {},     -- index -> 状态
        unit_types = {},       -- 单位类型 id -> 元信息
        messages = {},         -- DisplayTextToPlayer / BJDebugMsg 等
        logs = {},             -- jass.log
        output = {},           -- print
        imports = {},          -- import 缓存：绝对路径 -> 模块
        event_index = {},      -- family -> eventid -> registration list
        region_index = {},     -- 区域 id -> registration list
        callback_stack = {},
        current_origin = nil,
        current_event = nil,
        aborted = false,
        abort_reason = nil,
        abort_reported = false,
        game = {
            difficulty = 2,
            time_of_day = 8.0,
            game_time = 0.0,
            random_seed = 0,
            speed = 2, -- 2 = MAP_SPEED_NORMAL
            paused = false,
        },
        stats = { events = 0, conditions = 0, actions = 0, native_calls = 0 },
    }, Ctx)
    self.handle = Handle.new(self)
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
        local state = {
            index = i,
            name = name,
            color = i,
            controller = (i < self.online_players) and 2 or 1, -- 2=用户 1=电脑
            slot_state = (i < self.online_players) and 2 or 1, -- 2=使用中 1=空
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
    end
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
    return self.handle:iter_alive('unit')
end

function Ctx:unit_count()
    return self.handle.counts.unit or 0
end

function Ctx:iter_units_of_player(player_proxy)
    local owner_id = self.handle:id_of(player_proxy)
    local iter = self.handle:iter_alive('unit')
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
    local g = self.game
    g.time_scale = g.time_scale or 1.0
    g.time_of_day_start = g.time_of_day_start or 8.0
    if not g.tod_suspended then
        g.time_of_day = (g.time_of_day_start + now * g.time_scale / day_length * 24.0) % 24.0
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
    if registration.filter then
        local filter_state = registration.filter
        if filter_state and type(filter_state.fn) == 'function' then
            local ok, pass = xpcall(filter_state.fn, function(e) return tostring(e) end)
            if not ok or not pass then return 0 end
        end
    end
    local ev = {
        family = registration.family,
        id = registration.event,
        trigger = trigger_proxy,
        unit = data.unit,
        player = data.player or (data.unit and self:owner_of(data.unit)),
        widget = data.widget or data.unit,
        data = data,
        origin = string.format('触发器#%#x 的事件响应', rec.id),
    }
    local pass = self:run_conditions(state, ev)
    if not pass then return 0 end
    self:start_trigger_actions(trigger_proxy, ev)
    self.stats.events = self.stats.events + 1
    return 1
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
    return unit
end

function Ctx:unit_state(unit)
    local rec = self.handle:rec_of(unit)
    if rec and rec.type == 'unit' then return rec.state end
    return nil
end

--- 单位位置变化时检查所有区域的进入/离开事件
function Ctx:check_regions(unit, old_x, old_y, new_x, new_y)
    for region, rec in self.handle:iter_alive('region') do
        local state = rec.state
        local inside_before = self:region_contains(state, old_x, old_y)
        local inside_after = self:region_contains(state, new_x, new_y)
        if not inside_before and inside_after then
            self:fire_event('enterregion', 'enter', { unit = unit, region = region })
        elseif inside_before and not inside_after then
            self:fire_event('leaveregion', 'leave', { unit = unit, region = region })
        end
    end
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
    self:fire_event('unitevent', 53, data) -- EVENT_UNIT_DEATH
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

