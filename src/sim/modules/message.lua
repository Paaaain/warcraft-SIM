-- sim/modules/message.lua — jass.message 本地输入、坐标转换和命令模拟
--
-- 本地没有 Windows 消息循环和渲染窗口，因此维护可读写的输入状态：
--   * 鼠标屏幕坐标按消息接口约定为归一化坐标：x ∈ [0, 0.8]，y 自上而下 ∈ [0, 0.6]；
--     坐标转换使用 ctx.game.camera 中的目标位置、距离、视野和旋转角（角度制）；
--   * ctx.japi.input 中已有的 terrain_x/terrain_y 或 mouse_x/mouse_y 被外部修改时，
--     message.mouse() 会同步更新自己的鼠标位置并回写另一组坐标；
--   * 宿主/测试可通过 sim.message（即 ctx.message_state）的 set_* / dispatch_hook 驱动输入。
local U = require 'sim.util'

local M = {}
local Message = {}
Message.__index = Message

local MAX_HISTORY = 1024
local MOUSE_MAX_X, MOUSE_MAX_Y = 0.8, 0.6

local function num(value, default)
    local n = tonumber(value)
    if n == nil or n ~= n then return default end
    return n + 0.0
end

local function integer(value, default)
    local n = tonumber(value)
    if n == nil then return default end
    local i = math.tointeger(n)
    if i == nil then i = math.floor(n) end
    return i
end

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function first_number(...)
    for i = 1, select('#', ...) do
        local n = tonumber((select(i, ...)))
        if n ~= nil and n == n then return n + 0.0 end
    end
    return nil
end

local function push_limited(list, value)
    list[#list + 1] = value
    if #list > MAX_HISTORY then table.remove(list, 1) end
end

--- 从 meta 注解中读取 message.keyboard 的键码常量（包括 ['0']..['9']）。
local function load_keyboard_constants(root)
    local keys = {}
    local data = U.readfile(U.joinpath(root or '.', 'data/meta/jass/message.lua'))
    if not data then return keys end
    local cur = nil
    for line in data:gmatch '[^\r\n]+' do
        local cls = line:match '^%-%-%-@class%s+([%w_%.]+)'
        if cls then cur = cls end
        local raw_name, rest = line:match '^%-%-%-@field%s+(%S+)%s+(.+)$'
        local value = rest and (rest:match '^@%s*(%-?%d+)' or rest:match '^(%-?%d+)%s*$')
        if raw_name and value and cur == 'message.keyboard' then
            local name = raw_name:match("^%['(.-)'%]$")
                or raw_name:match('^%["(.-)"%]$')
                or raw_name
            keys[name] = tonumber(value)
        end
    end
    return keys
end

local function camera_of(ctx)
    local cam = ctx.game.camera
    if type(cam) ~= 'table' then
        cam = {}
        ctx.game.camera = cam
    end
    local defaults = {
        x = 0.0, y = 0.0, z = 0.0,
        distance = 1650.0, far_z = 5000.0,
        aoa = 304.0, fov = 70.0, roll = 0.0, rotation = 90.0,
    }
    for key, value in pairs(defaults) do
        if cam[key] == nil then cam[key] = value end
    end
    return cam
end

local function projection_of(ctx)
    local cam = camera_of(ctx)
    local distance = num(cam.distance, 1650.0)
    if distance <= 0 then distance = 1650.0 end
    local fov = clamp(num(cam.fov, 70.0), 1.0, 179.0)
    local half_width = distance * math.tan(math.rad(fov * 0.5))
    local half_height = half_width * 0.75 -- 归一化视野的宽高比 0.8 : 0.6
    local theta = math.rad(num(cam.rotation, 90.0))
    local rx, ry = math.cos(theta), math.sin(theta)
    local ux, uy = -ry, rx
    return cam, distance, half_width, half_height, rx, ry, ux, uy
end

function M.new(ctx, api)
    local message = {}
    local state = setmetatable({
        ctx = ctx,
        api = api,
        public = message,
        buttons = {},
        selector = { ability = 0, order = 0, state = 0 },
        window_infos = nil,
        history = {},
        events = {},
        lists = {},
        mouse_screen_x = 0.4,
        mouse_screen_y = 0.3,
        _seen = {},
    }, Message)

    message.keyboard = load_keyboard_constants(ctx.simRoot)
    message.order_enable_debug = false
    message.hook = nil
    message.order_hook = nil

    local public_functions = {
        'mouse', 'screen_to_world', 'world_to_screen', 'button', 'common_selector',
        'selection', 'load_window_infos', 'unit_overhead', 'order_immediate',
        'order_point', 'order_target', 'origin_load',
        'create_list', 'list_add', 'list_remove', 'list_enum_range',
        'list_clear', 'list_size', 'list_contains',
    }
    for _, name in ipairs(public_functions) do
        message[name] = function(...) return Message[name](state, ...) end
    end

    ctx.message_state = state
    state:_remember_input()
    return message
end

--- 当前相机的投影参数换算：把归一化屏幕坐标转换为相机目标平面上的世界坐标。
function Message:screen_to_world(x, y)
    local sx = num(x, 0.4)
    local sy = num(y, 0.3)
    local cam, _, half_width, half_height, rx, ry, ux, uy = projection_of(self.ctx)
    local horizontal = (sx - 0.4) / 0.4 * half_width
    local vertical = (0.3 - sy) / 0.3 * half_height
    return cam.x + rx * horizontal + ux * vertical,
        cam.y + ry * horizontal + uy * vertical
end

--- 世界坐标投影为 message 约定的归一化屏幕坐标，并返回近大远小的缩放值。
function Message:world_to_screen(x, y, z)
    local wx, wy, wz = num(x, 0.0), num(y, 0.0), num(z, 0.0)
    local cam, distance, half_width, half_height, rx, ry, ux, uy = projection_of(self.ctx)
    local dx, dy = wx - cam.x, wy - cam.y
    local horizontal = dx * rx + dy * ry
    local vertical = dx * ux + dy * uy
    local height = wz - num(cam.z, 0.0)
    local depth = distance - height
    if depth < distance * 0.01 then depth = distance * 0.01 end
    local scale = distance / depth
    local sx = 0.4 + 0.4 * horizontal / half_width
    local sy = 0.3 - 0.3 * ((vertical + height) / half_height) * scale
    return sx, sy, scale
end

function Message:_input()
    local japi = self.ctx.japi
    return japi and japi.input or nil
end

function Message:_dimensions(input)
    local width = num(input and input.client_w, 0.0)
    local height = num(input and input.client_h, 0.0)
    if width <= 0 then width = num(input and input.window_w, 1920.0) end
    if height <= 0 then height = num(input and input.window_h, 1080.0) end
    if width <= 0 then width = 1920.0 end
    if height <= 0 then height = 1080.0 end
    return width, height
end

function Message:_remember_input()
    local input = self:_input()
    if not input then return end
    self._seen = {
        mouse_x = num(input.mouse_x, 0.0),
        mouse_y = num(input.mouse_y, 0.0),
        terrain_x = num(input.terrain_x, 0.0),
        terrain_y = num(input.terrain_y, 0.0),
    }
end

--- 把当前归一化鼠标位置同步到 japi 输入状态（像素坐标 + 世界坐标）。
function Message:_publish_mouse()
    local input = self:_input()
    local wx, wy = self:screen_to_world(self.mouse_screen_x, self.mouse_screen_y)
    if input then
        local width, height = self:_dimensions(input)
        input.mouse_x = math.floor(self.mouse_screen_x / MOUSE_MAX_X * width + 0.5)
        input.mouse_y = math.floor(self.mouse_screen_y / MOUSE_MAX_Y * height + 0.5)
        input.terrain_x, input.terrain_y = wx, wy
        if input.terrain_z == nil then input.terrain_z = 0.0 end
        self:_remember_input()
    end
    return wx, wy
end

--- 如果宿主修改了 ctx.japi.input，则把外部输入同步回消息模块的鼠标位置。
function Message:_sync_mouse_input()
    local input = self:_input()
    if not input then return end
    local seen = self._seen
    local mx, my = num(input.mouse_x, 0.0), num(input.mouse_y, 0.0)
    local tx, ty = num(input.terrain_x, 0.0), num(input.terrain_y, 0.0)
    local mouse_changed = mx ~= seen.mouse_x or my ~= seen.mouse_y
    local terrain_changed = tx ~= seen.terrain_x or ty ~= seen.terrain_y
    if terrain_changed then
        -- 同一帧里两者都改时，世界坐标更明确，以它为准。
        -- 宿主可注入视野外的世界坐标；保留它而不夹到可见矩形，保证 mouse() 原样读回。
        local sx, sy = self:world_to_screen(tx, ty, 0.0)
        self.mouse_screen_x = sx
        self.mouse_screen_y = sy
    elseif mouse_changed then
        local width, height = self:_dimensions(input)
        self.mouse_screen_x = clamp(MOUSE_MAX_X * mx / width, 0.0, MOUSE_MAX_X)
        self.mouse_screen_y = clamp(MOUSE_MAX_Y * my / height, 0.0, MOUSE_MAX_Y)
    end
    if terrain_changed or mouse_changed then self:_publish_mouse() end
end

--- 设置归一化屏幕坐标下的鼠标位置，返回其对应的世界坐标。
function Message:set_mouse(x, y)
    self.mouse_screen_x = clamp(num(x, 0.4), 0.0, MOUSE_MAX_X)
    self.mouse_screen_y = clamp(num(y, 0.3), 0.0, MOUSE_MAX_Y)
    return self:_publish_mouse()
end

--- 使用客户端像素坐标设置鼠标位置。
function Message:set_mouse_pixel(x, y)
    local input = self:_input()
    local width, height = self:_dimensions(input)
    local sx = clamp(MOUSE_MAX_X * num(x, 0.0) / width, 0.0, MOUSE_MAX_X)
    local sy = clamp(MOUSE_MAX_Y * num(y, 0.0) / height, 0.0, MOUSE_MAX_Y)
    return self:set_mouse(sx, sy)
end

--- 返回鼠标当前所指的世界坐标。
function Message:mouse()
    self:_sync_mouse_input()
    local wx, wy = self:screen_to_world(self.mouse_screen_x, self.mouse_screen_y)
    local input = self:_input()
    if input then
        input.terrain_x, input.terrain_y = wx, wy
        self._seen.terrain_x, self._seen.terrain_y = wx, wy
    end
    return wx, wy
end

local function button_index(x, y)
    local xi, yi = math.tointeger(tonumber(x)), math.tointeger(tonumber(y))
    if not xi or not yi or xi < 0 or xi > 3 or yi < 0 or yi > 2 then return nil end
    return yi * 4 + xi + 1
end

--- 注入命令按钮内容：abilityID、orderID、flag；也接受 { ability=..., order=..., flag=... }。
function Message:set_button(x, y, ability, order, flag)
    local index = button_index(x, y)
    if not index then return false end
    if type(ability) == 'table' then
        local info = ability
        ability = info.ability or info.ability_id or info.abilityId or info[1]
        order = info.order or info.order_id or info.orderId or info[2]
        flag = info.flag or info.flags or info[3]
    end
    self.buttons[index] = {
        ability = integer(ability, 0),
        order = integer(order, 0),
        flag = integer(flag, 0),
    }
    return true
end

function Message:clear_buttons()
    self.buttons = {}
end

function Message:button(x, y)
    local index = button_index(x, y)
    local info = index and self.buttons[index]
    if not info then return 0, 0, 0 end
    return info.ability, info.order, info.flag
end

function Message:set_common_selector(ability, order, state)
    self.selector = {
        ability = integer(ability, 0),
        order = integer(order, 0),
        state = integer(state, 0),
    }
    return self
end

function Message:common_selector()
    local selector = self.selector
    return selector.ability or 0, selector.order or 0, selector.state or 0
end

--- 本地玩家当前选中单位（优先 japi 本地选择状态，回退到 SelectUnit 标记）。
function Message:selection()
    local handle = self.ctx.handle
    local japi = self.ctx.japi
    if japi then
        if type(japi.local_selected_units) == 'table' then
            for _, unit in ipairs(japi.local_selected_units) do
                if handle:is_valid(unit) then return unit end
            end
            return nil
        end
        for unit, rec in handle:iter_alive 'unit' do
            if rec.state.selected == true then return unit end
        end
        local chosen = japi.input and japi.input.select_unit
        if chosen ~= nil and handle:is_valid(chosen) then
            local rec = handle:rec_of(chosen)
            if rec and rec.type == 'unit' then return handle:wrap(rec) end
        end
        return nil
    end
    for unit, rec in handle:iter_alive 'unit' do
        if rec.state.selected then return unit end
    end
    return nil
end

--- 显式指定 load_window_infos 返回的窗口元信息；nil 表示恢复按存活 frame 推导。
function Message:set_window_infos(infos)
    if infos == nil then
        self.window_infos = nil
        return self
    end
    if type(infos) ~= 'table' then
        error('jass.message: window infos must be a table or nil', 2)
    end
    local copy = {}
    for i, info in ipairs(infos) do
        if type(info) == 'string' then
            copy[i] = { title = info }
        elseif type(info) == 'table' then
            copy[i] = { title = tostring(info.title or ''), class = info.class }
        end
    end
    self.window_infos = copy
    return self
end

function Message:load_window_infos()
    local out = {}
    if self.window_infos ~= nil then
        for i, info in ipairs(self.window_infos) do
            out[i] = { title = info.title, class = info.class }
        end
        return out
    end
    local frames = {}
    for frame, rec in self.ctx.handle:iter_alive 'frame' do
        local st = rec.state
        if type(st) == 'table' then
            local title = st.text
            if type(title) ~= 'string' or title == '' then title = st.name end
            if type(title) ~= 'string' or title == '' then title = st.kind or 'FRAME' end
            frames[#frames + 1] = { id = rec.id, title = title, class = st.kind or 'FRAME' }
        end
    end
    table.sort(frames, function(a, b) return a.id < b.id end)
    for i, info in ipairs(frames) do
        out[i] = { title = info.title, class = info.class }
    end
    return out
end

function Message:set_unit_overhead(unit, height)
    local rec = self.ctx.handle:rec_of(unit)
    if not rec or rec.destroyed or rec.type ~= 'unit' or type(rec.state) ~= 'table' then return false end
    rec.state.overhead_height = tonumber(height)
    return true
end

--- 单位头顶附着点相对地面的高度：显式/物编高度或模型高度估算 + 当前飞行高度。
function Message:unit_overhead(handle)
    local rec = self.ctx.handle:rec_of(handle)
    if not rec or rec.type ~= 'unit' or rec.destroyed or type(rec.state) ~= 'table' then
        return 0.0
    end
    local st = rec.state
    local info = self.ctx:unit_type_info(st.type_id)
    local base = first_number(st.overhead_height, st.overheadHeight, st.overhead,
        info.overhead_height, info.overheadHeight, info.overhead)
    if base == nil then
        local slk = self.ctx.slk and self.ctx.slk.unit and self.ctx.slk.unit[st.type_id]
        local scale = first_number(info.modelScale, info.model_scale, st.modelScale)
        if scale == nil and type(slk) == 'table' then
            scale = first_number(slk.modelScale, slk.model_scale)
        end
        if scale == nil and type(st.scale) == 'table' then scale = first_number(st.scale.z) end
        if scale == nil or scale <= 0 then scale = 1.0 end
        base = 64.0 * scale
    end
    return base + num(st.fly_height, 0.0)
end

local function event_is_mouse(kind)
    return kind == 'mouse_down' or kind == 'mouse_up'
end

local function event_is_key(kind)
    return kind == 'key_down' or kind == 'key_up'
end

function Message:_call_user_hook(fn, arg, label)
    local ok, result = xpcall(fn, function(err)
        return debug.traceback(tostring(err), 2)
    end, arg)
    if not ok then
        self.ctx.errors:capture('runtime', result, { origin = label })
        return false, nil
    end
    return true, result
end

--- 派发一次本地异步输入事件给 message.hook。
--- hook 返回 nil/false 表示屏蔽事件；其他返回值表示放行，可修改事件字段（如改键）。
---@return boolean allowed
---@return table event 回调处理后的同一事件表
function Message:dispatch_hook(event)
    if type(event) == 'string' then event = { type = event } end
    if type(event) ~= 'table' or type(event.type) ~= 'string' then
        error('jass.message: dispatch_hook expects an event table with string type', 2)
    end
    local kind = event.type
    if event_is_key(kind) then
        event.code = integer(event.code, 0)
        event.state = integer(event.state, 0)
    elseif event_is_mouse(kind) then
        event.code = integer(event.code, 0)
        if event.x == nil or event.y == nil then
            local wx, wy = self:mouse()
            if event.x == nil then event.x = wx end
            if event.y == nil then event.y = wy end
        end
        event.x, event.y = num(event.x, 0.0), num(event.y, 0.0)
    elseif kind == 'mouse_ability' or kind == 'mouse_item' then
        event.code = integer(event.code, 0)
        event.ability = integer(event.ability, 0)
        event.order = integer(event.order, 0)
    elseif kind == 'select_unit' and event.unit == nil then
        event.unit = self:selection()
    end

    local hook = self.public.hook
    local allowed = true
    if type(hook) == 'function' then
        local ok, result = self:_call_user_hook(hook, event, 'jass.message.hook')
        allowed = ok and result ~= nil and result ~= false
    end

    if allowed then
        if event_is_key(kind) then
            local code = integer(event.code, 0)
            local state = integer(event.state, 0)
            event.code, event.state = code, state
            local input = self:_input()
            if input then
                input.key_down = input.key_down or {}
                input.key_down[code] = (kind == 'key_down')
                input.trigger_key = code
            end
        elseif event_is_mouse(kind) then
            local x, y = num(event.x, 0.0), num(event.y, 0.0)
            event.x, event.y = x, y
            local sx, sy = self:world_to_screen(x, y, 0.0)
            self.mouse_screen_x = sx
            self.mouse_screen_y = sy
            self:_publish_mouse()
        elseif kind == 'mouse_ability' or kind == 'mouse_item' then
            event.code = integer(event.code, 0)
            event.ability = integer(event.ability, 0)
            event.order = integer(event.order, 0)
        end
    end
    push_limited(self.events, { event = event, allowed = allowed, time = self.ctx.sched.now })
    return allowed, event
end

Message.emit_hook = Message.dispatch_hook
Message.post_event = Message.dispatch_hook
Message.simulate_event = Message.dispatch_hook

function Message:_log_order(record)
    if not self.public.order_enable_debug then return end
    local parts = {
        '[jass.message]', record.kind, 'order=' .. tostring(record.order),
        'state=' .. tostring(record.state), 'flags=' .. tostring(record.flags),
    }
    if record.x ~= nil then parts[#parts + 1] = 'x=' .. tostring(record.x) end
    if record.y ~= nil then parts[#parts + 1] = 'y=' .. tostring(record.y) end
    if record.widget ~= nil then
        parts[#parts + 1] = 'widget=' .. tostring(self.ctx.handle:id_of(record.widget))
    end
    parts[#parts + 1] = 'allowed=' .. tostring(record.allowed)
    parts[#parts + 1] = 'applied=' .. tostring(record.applied)
    if record.reason then parts[#parts + 1] = 'reason=' .. tostring(record.reason) end
    self.ctx:log('debug', table.concat(parts, ' '))
end

function Message:_apply_local_order(record)
    local common = self.api and self.api.modules['jass.common']
    if not common then return true end
    local fn, args
    if record.kind == 'order_immediate' then
        fn = common.IssueImmediateOrderById
        args = { record.unit, record.order }
    elseif record.kind == 'order_point' then
        fn = common.IssuePointOrderById
        args = { record.unit, record.order, record.x, record.y }
    elseif record.kind == 'order_target' then
        -- 地面/空目标没有可交给 common.IssueTargetOrderById 的对象，只记录本地命令。
        if record.widget == nil or record.widget == 0 then return true end
        fn = common.IssueTargetOrderById
        args = { record.unit, record.order, record.widget }
    else
        return true
    end
    if type(fn) ~= 'function' then return true end
    local ok, result = pcall(fn, table.unpack(args))
    if not ok then return false, tostring(result) end
    if not result then return false, 'unit rejected order' end
    return true
end

function Message:_publish_order(kind, order, state, flags, x, y, widget)
    local unit = self:selection()
    local record = {
        kind = kind,
        order = integer(order, 0),
        state = integer(state, 0),
        flags = integer(flags, 0),
        unit = unit,
        time = self.ctx.sched.now,
        allowed = true,
        applied = false,
    }
    if not unit then
        record.allowed = false
        record.reason = 'no_selection'
        push_limited(self.history, record)
        self:_log_order(record)
        return false
    end

    local event
    if kind == 'order_immediate' then
        event = { kind, record.order, record.state, record.flags }
    elseif kind == 'order_point' then
        record.x, record.y = num(x, 0.0), num(y, 0.0)
        event = { kind, record.order, record.state, record.x, record.y, record.flags }
    else
        record.x, record.y = num(x, 0.0), num(y, 0.0)
        if type(widget) == 'number' and widget ~= 0 then
            local wrec = self.ctx.handle.recs[widget]
            if wrec then widget = self.ctx.handle:wrap(wrec) end
        elseif widget == nil then
            widget = 0
        end
        record.widget = widget
        event = { kind, record.order, record.state, record.x, record.y, widget, record.flags }
    end

    local hook = self.public.order_hook
    if type(hook) == 'function' then
        local ok, result = self:_call_user_hook(hook, event, 'jass.message.order_hook')
        if not ok or result == nil or result == false then
            record.allowed = false
            record.reason = ok and 'blocked_by_order_hook' or 'order_hook_error'
        end
    end

    if record.allowed then
        -- 允许回调修改事件中的 order/state/flags/坐标/目标句柄。
        record.order = integer(event[2], record.order)
        record.state = integer(event[3], record.state)
        if kind == 'order_immediate' then
            record.flags = integer(event[4], record.flags)
        elseif kind == 'order_point' then
            record.x, record.y = num(event[4], record.x), num(event[5], record.y)
            record.flags = integer(event[6], record.flags)
        else
            record.x, record.y = num(event[4], record.x), num(event[5], record.y)
            record.widget = event[6]
            record.flags = integer(event[7], record.flags)
        end
        local applied, reason = self:_apply_local_order(record)
        record.applied = applied == true
        if not record.applied then record.reason = reason end
        if record.applied then
            self.selector.ability = 0
            self.selector.order = record.order
            self.selector.state = 1
        end
    end
    push_limited(self.history, record)
    self:_log_order(record)
    return record.allowed and record.applied
end

--- 发布本地无目标命令；没有选中单位或 order_hook 返回 nil/false 时返回 false。
function Message:order_immediate(order, state, flags)
    return self:_publish_order('order_immediate', order, state, flags)
end

--- 发布本地点目标命令。
function Message:order_point(order, state, x, y, flags)
    return self:_publish_order('order_point', order, state, flags, x, y)
end

--- 发布本地物体目标命令；widget 为 nil/0 时记录为地面目标命令。
function Message:order_target(order, state, x, y, widget, flags)
    return self:_publish_order('order_target', order, state, flags, x, y, widget)
end

function Message:origin_load(path)
    local storm = self.api and self.api.modules['jass.storm']
    if storm then return storm.load(path) end
    return nil
end

--- @class message.list
--- 本地句柄列表（部分 Lua-Frame/YDWE 扩展使用）：create_list 返回不透明 token，
--- 由 list_add/list_remove/list_enum_range 维护。离线无真实引擎列表，仅做有序集合。
function Message:create_list()
    local token = {
        __message_list = true,
        items = {},
    }
    self.lists[#self.lists + 1] = token
    return token
end

local function valid_list(list)
    return type(list) == 'table' and list.__message_list == true and type(list.items) == 'table'
end

function Message:list_add(list, value)
    if not valid_list(list) or value == nil then return false end
    local items = list.items
    for i = 1, #items do
        if items[i] == value then return true end
    end
    items[#items + 1] = value
    return true
end

function Message:list_remove(list, value)
    if not valid_list(list) then return false end
    local items = list.items
    for i = #items, 1, -1 do
        if items[i] == value then
            table.remove(items, i)
            return true
        end
    end
    return false
end

function Message:list_contains(list, value)
    if not valid_list(list) then return false end
    for i = 1, #list.items do
        if list.items[i] == value then return true end
    end
    return false
end

function Message:list_size(list)
    if not valid_list(list) then return 0 end
    return #list.items
end

function Message:list_clear(list)
    if not valid_list(list) then return false end
    list.items = {}
    return true
end

local function value_xy(ctx, value)
    local rec = ctx.handle:rec_of(value)
    if rec then
        local st = rec.state
        if type(st) == 'table' then
            local x, y = tonumber(st.x), tonumber(st.y)
            if x and y then return x, y end
            local px, py = st.x, st.y
            if type(px) == 'table' then
                local x2, y2 = tonumber(px.x or px[1]), tonumber(px.y or px[2])
                if x2 and y2 then return x2, y2 end
            end
        end
    end
    if type(value) == 'table' then
        local x, y = tonumber(value.x or value[1]), tonumber(value.y or value[2])
        if x and y then return x, y end
        if type(value.get_point) == 'function' then
            local ok, point = pcall(value.get_point, value)
            if ok and type(point) == 'table' then
                local px, py = tonumber(point.x or point[1]), tonumber(point.y or point[2])
                if px and py then return px, py end
            end
        end
    end
    return nil, nil
end

function Message:list_enum_range(list, x, y, radius)
    local out = {}
    if not valid_list(list) then return out end
    local cx, cy = tonumber(x), tonumber(y)
    local r = tonumber(radius)
    if not cx or not cy or not r then return out end
    if r < 0 then r = 0 end
    local r2 = r * r
    for i = 1, #list.items do
        local value = list.items[i]
        local vx, vy = value_xy(self.ctx, value)
        if vx and vy then
            local dx, dy = vx - cx, vy - cy
            if dx * dx + dy * dy <= r2 then out[#out + 1] = value end
        end
    end
    return out
end

M.load_keyboard_constants = load_keyboard_constants

return M
