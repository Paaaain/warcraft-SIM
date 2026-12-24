-- sim/natives/bj.lua — Blizzard.j（jass.code）常用函数实现
--
-- 真实魔兽里 Blizzard.j 是地图脚本之上的一层 JASS 函数库，World Editor 生成的
-- GUI 触发器代码几乎全部走这里。本模块挑出其中最常用的函数，按“能跑、语义接近”
-- 的原则实现：
--   * 优先转发到 jass.common 里已经注册的底层实现（真实 Blizzard.j 也是这么做的）；
--   * common 还没实现时用 ctx 状态直接实现一份简化模拟（点/单位/物品/任务等）；
--   * 纯数据/数学函数按真实 Blizzard.j 的公式实现；
--   * 无法离线模拟的（UI、声音、镜头细节）用安全默认值并说明差异。
--
-- 差异说明写在对应函数注释里。全局 bj_ 变量（bj_lastCreatedUnit 等）直接读写
-- 脚本全局环境，保证和 JASS 脚本里直接引用 bj_xxx 的行为一致。
local H = require 'sim.check'

local R = {}

function R.install(ctx, api)
    local code = {}
    local C = api.modules['jass.common'] or {}
    local B = api.modules['jass.code'] or {}

    -----------------------------------------------------------------------
    -- 通用工具
    -----------------------------------------------------------------------
    --- jass.common 的实现查询（在调用时查，保证同一次运行里后注册的实现也能用上）
    local function common(name)
        return api:impl_of('jass.common', name)
    end

    --- 转发到 common 实现；没有实现时返回 nil（注意：多返回值原样透传）
    local function forward(name, ...)
        local fn = api:impl_of('jass.common', name)
        if not fn then return nil end
        return fn(ctx, ...)
    end

    -- bj_ 全局变量：真实 Blizzard.j 里是全局变量，本地直接落在脚本全局环境里
    local function bjget(name)
        return rawget(_G, name)
    end
    local function bjset(name, value)
        rawset(_G, name, value)
        return value
    end

    -- 常用常量（data/api_db.lua 里都有；这里再兜一层，防止模块表缺常量）
    local UNIT_STATE_LIFE = C.UNIT_STATE_LIFE or 0
    local UNIT_STATE_MAX_LIFE = C.UNIT_STATE_MAX_LIFE or 1
    local UNIT_STATE_MANA = C.UNIT_STATE_MANA or 2
    local UNIT_STATE_MAX_MANA = C.UNIT_STATE_MAX_MANA or 3
    local PS_RESOURCE_GOLD = C.PLAYER_STATE_RESOURCE_GOLD or 1
    local PS_RESOURCE_LUMBER = C.PLAYER_STATE_RESOURCE_LUMBER or 2
    local PS_GOLD_GATHERED = C.PLAYER_STATE_GOLD_GATHERED or 15
    local PS_LUMBER_GATHERED = C.PLAYER_STATE_LUMBER_GATHERED or 16
    local ALLIANCE_PASSIVE = C.ALLIANCE_PASSIVE or 0
    local ALLIANCE_HELP_REQUEST = C.ALLIANCE_HELP_REQUEST or 1
    local ALLIANCE_HELP_RESPONSE = C.ALLIANCE_HELP_RESPONSE or 2
    local ALLIANCE_SHARED_XP = C.ALLIANCE_SHARED_XP or 3
    local ALLIANCE_SHARED_SPELLS = C.ALLIANCE_SHARED_SPELLS or 4
    local ALLIANCE_SHARED_VISION = C.ALLIANCE_SHARED_VISION or 5
    local ALLIANCE_SHARED_CONTROL = C.ALLIANCE_SHARED_CONTROL or 6
    local ALLIANCE_SHARED_ADVANCED_CONTROL = C.ALLIANCE_SHARED_ADVANCED_CONTROL or 7
    local MAP_CONTROL_COMPUTER = C.MAP_CONTROL_COMPUTER or 1
    local EVENT_PLAYER_UNIT_SELECTED = C.EVENT_PLAYER_UNIT_SELECTED or 24
    local EVENT_PLAYER_UNIT_DESELECTED = C.EVENT_PLAYER_UNIT_DESELECTED or 25
    local EVENT_PLAYER_VICTORY = C.EVENT_PLAYER_VICTORY or 14
    local EVENT_PLAYER_DEFEAT = C.EVENT_PLAYER_DEFEAT or 13
    local EVENT_PLAYER_LEAVE = C.EVENT_PLAYER_LEAVE or 15
    local EVENT_PLAYER_ALLIANCE_CHANGED = C.EVENT_PLAYER_ALLIANCE_CHANGED or 12
    local EVENT_PLAYER_END_CINEMATIC = C.EVENT_PLAYER_END_CINEMATIC or 17
    local EVENT_GAME_SAVE = C.EVENT_GAME_SAVE or 259
    local EVENT_GAME_LOADED = C.EVENT_GAME_LOADED or 256
    local GAME_STATE_TIME_OF_DAY = C.GAME_STATE_TIME_OF_DAY or 2
    local BJ_MAX_INVENTORY = B.bj_MAX_INVENTORY or 6
    local BJ_POLLED_WAIT_INTERVAL = B.bj_POLLED_WAIT_INTERVAL or 0.1
    local BJ_POLLED_WAIT_SKIP_THRESHOLD = B.bj_POLLED_WAIT_SKIP_THRESHOLD or 2.0
    local BJ_TEXT_DELAY_QUEST = B.bj_TEXT_DELAY_QUEST or 20.0
    local DEG2RAD = B.bj_DEGTORAD or (math.pi / 180.0)
    local RAD2DEG = B.bj_RADTODEG or (180.0 / math.pi)

    -----------------------------------------------------------------------
    -- 点 / 矩形 / 单位组 / 玩家的基础访问
    -----------------------------------------------------------------------
    local function uloc(loc, where)
        return H.state(ctx, loc, 'location', where)
    end
    local function urect(rect, where)
        return H.state(ctx, rect, 'rect', where)
    end
    local function uunit(unit, where)
        return H.state(ctx, unit, 'unit', where)
    end
    local function uitem(item, where)
        return H.state(ctx, item, 'item', where)
    end

    local function new_loc(x, y)
        local fn = common 'Location'
        if fn then return fn(ctx, x, y) end
        return ctx.handle:create('location', { x = x + 0.0, y = y + 0.0, z = 0.0 })
    end
    local function rm_loc(loc)
        if loc == nil then return end
        local fn = common 'RemoveLocation'
        if fn then return fn(ctx, loc) end
        if ctx.handle:is_valid(loc) then ctx.handle:destroy(loc, 'RemoveLocation') end
    end
    local function new_rect(minx, miny, maxx, maxy)
        local fn = common 'Rect'
        if fn then return fn(ctx, minx, miny, maxx, maxy) end
        return ctx.handle:create('rect', {
            minx = minx + 0.0,
            miny = miny + 0.0,
            maxx = maxx + 0.0,
            maxy = maxy + 0.0,
        })
    end
    local function rm_rect(rect)
        if rect == nil then return end
        local fn = common 'RemoveRect'
        if fn then return fn(ctx, rect) end
        if ctx.handle:is_valid(rect) then ctx.handle:destroy(rect, 'RemoveRect') end
    end
    local function rm_group(group)
        if group == nil then return end
        local fn = common 'DestroyGroup'
        if fn then return fn(ctx, group) end
        if ctx.handle:is_valid(group) then ctx.handle:destroy(group, 'DestroyGroup') end
    end
    local function new_group()
        local fn = common 'CreateGroup'
        if fn then return fn(ctx) end
        return ctx.handle:create('group', { list = {}, set = {} })
    end

    --- 单位组的当前成员快照（用 common ForGroup，避免依赖内部结构）
    local function group_units(group, where)
        local out = {}
        if group == nil then return out end
        local fn = common 'ForGroup'
        if fn then
            local saved = ctx.enum_unit
            fn(ctx, group, function()
                local unit = ctx.enum_unit
                if unit and ctx.handle:is_valid(unit) then out[#out + 1] = unit end
            end)
            ctx.enum_unit = saved
            return out
        end
        local st = H.state(ctx, group, 'group', where)
        for _, unit in ipairs(st.list or {}) do
            if ctx.handle:is_valid(unit) then out[#out + 1] = unit end
        end
        return out
    end

    local function group_add(group, unit, where)
        local fn = common 'GroupAddUnit'
        if fn then return fn(ctx, group, unit) end
        local st = H.state(ctx, group, 'group', where)
        local id = ctx.handle:id_of(unit)
        if not st.set[id] then
            st.set[id] = true
            st.list[#st.list + 1] = unit
        end
    end
    local function group_remove(group, unit, where)
        local fn = common 'GroupRemoveUnit'
        if fn then return fn(ctx, group, unit) end
        local st = H.state(ctx, group, 'group', where)
        local id = ctx.handle:id_of(unit)
        if not st.set[id] then return end
        st.set[id] = nil
        for i, u in ipairs(st.list) do
            if ctx.handle:id_of(u) == id then
                table.remove(st.list, i)
                return
            end
        end
    end
    local function group_clear(group, where)
        local fn = common 'GroupClear'
        if fn then return fn(ctx, group) end
        local st = H.state(ctx, group, 'group', where)
        st.list, st.set = {}, {}
    end

    --- 玩家组（force）成员快照
    local function force_players(force, where)
        local out = {}
        if force == nil then return out end
        local fn = common 'ForForce'
        if fn then
            local saved = ctx.enum_player
            fn(ctx, force, function()
                local player = ctx.enum_player
                if player then out[#out + 1] = player end
            end)
            ctx.enum_player = saved
            return out
        end
        local st = H.state(ctx, force, 'force', where)
        for _, index in ipairs(st.list or {}) do out[#out + 1] = ctx:player(index) end
        return out
    end
    local function new_force()
        local fn = common 'CreateForce'
        if fn then return fn(ctx) end
        return ctx.handle:create('force', { list = {}, set = {} })
    end
    local function force_add(force, player, where)
        local fn = common 'ForceAddPlayer'
        if fn then return fn(ctx, force, player) end
        local st = H.state(ctx, force, 'force', where)
        local index = ctx:player_state(H.handle(ctx, player, 'player', where)).index
        if not st.set[index] then
            st.set[index] = true
            st.list[#st.list + 1] = index
        end
    end

    -----------------------------------------------------------------------
    -- 单位状态 / 位置的基础访问
    -----------------------------------------------------------------------
    local function unit_facing(unit, where)
        local fn = common 'GetUnitFacing'
        if fn then return fn(ctx, unit) end
        return uunit(unit, where).facing or 0.0
    end
    local function unit_alive(unit, where)
        local fn = common 'IsUnitAliveBJ'
        if fn then return fn(ctx, unit) end
        local st = uunit(unit, where)
        return st.alive ~= false and (st.hp or 0.0) > 0.0
    end

    local function set_unit_pos(unit, x, y, where)
        local fn = common 'SetUnitPosition'
        if fn then return fn(ctx, unit, x, y) end
        local st = uunit(unit, where)
        local ox, oy = st.x, st.y
        st.x, st.y = x + 0.0, y + 0.0
        ctx:check_regions(unit, ox, oy, st.x, st.y)
    end
    local function set_unit_pos_loc(unit, loc, where)
        local fn = common 'SetUnitPositionLoc'
        if fn then return fn(ctx, unit, loc) end
        local ls = uloc(loc, where)
        set_unit_pos(unit, ls.x, ls.y, where)
    end
    local function set_unit_facing(unit, angle, where)
        local fn = common 'SetUnitFacing'
        if fn then return fn(ctx, unit, angle) end
        uunit(unit, where).facing = angle + 0.0
    end

    local function unit_state_get(unit, which, where)
        if unit == nil then return 0.0 end
        local fn = common 'GetUnitState'
        if fn then return fn(ctx, unit, which) end
        local st = uunit(unit, where)
        which = H.integer(which, where)
        if which == UNIT_STATE_LIFE then return st.hp + 0.0 end
        if which == UNIT_STATE_MAX_LIFE then return st.max_hp + 0.0 end
        if which == UNIT_STATE_MANA then return st.mana + 0.0 end
        if which == UNIT_STATE_MAX_MANA then return st.max_mana + 0.0 end
        return 0.0
    end
    local function unit_state_set(unit, which, value, where)
        local fn = common 'SetUnitState'
        if fn then return fn(ctx, unit, which, value) end
        local st = uunit(unit, where)
        which = H.integer(which, where)
        value = value + 0.0
        if which == UNIT_STATE_LIFE then
            local max_life = st.max_hp or 100.0
            if value > max_life then value = max_life end
            if value < 0.0 then value = 0.0 end
            st.hp = value
            if value <= 0.0 and st.alive ~= false then
                -- 真实魔兽里血量归零会在下一帧死亡；本地直接结算死亡事件
                ctx:fire_unit_death(unit, nil, nil)
            end
        elseif which == UNIT_STATE_MAX_LIFE then
            st.max_hp = value
            if (st.hp or 0.0) > value then st.hp = value end
        elseif which == UNIT_STATE_MANA then
            local max_mana = st.max_mana or 0.0
            if value > max_mana then value = max_mana end
            if value < 0.0 then value = 0.0 end
            st.mana = value
        elseif which == UNIT_STATE_MAX_MANA then
            st.max_mana = value
            if (st.mana or 0.0) > value then st.mana = value end
        end
    end
    local function unit_state_percent(unit, which, which_max, where)
        if unit == nil then return 0.0 end
        local value = unit_state_get(unit, which, where)
        local max_value = unit_state_get(unit, which_max, where)
        if max_value == 0.0 then return 0.0 end
        return value / max_value * 100.0
    end

    -- 单位技能等级（真实魔兽里 buff 也用 GetUnitAbilityLevel 查询）
    local function ability_level(unit, abilcode, where)
        local fn = common 'GetUnitAbilityLevel'
        if fn then return fn(ctx, unit, abilcode) end
        local st = uunit(unit, where)
        st.abilities = st.abilities or {}
        return st.abilities[abilcode] or 0
    end
    local function ability_level_set(unit, abilcode, level, where)
        local fn = common 'SetUnitAbilityLevel'
        if fn then return fn(ctx, unit, abilcode, level) end
        local st = uunit(unit, where)
        st.abilities = st.abilities or {}
        level = H.integer(level, where)
        if level <= 0 then
            st.abilities[abilcode] = nil
            return 0
        end
        st.abilities[abilcode] = level
        return level
    end
    local function ability_level_inc(unit, abilcode, where)
        local fn = common 'IncUnitAbilityLevel'
        if fn then return fn(ctx, unit, abilcode) end
        return ability_level_set(unit, abilcode, ability_level(unit, abilcode, where) + 1, where)
    end
    local function ability_level_dec(unit, abilcode, where)
        local fn = common 'DecUnitAbilityLevel'
        if fn then return fn(ctx, unit, abilcode) end
        return ability_level_set(unit, abilcode, ability_level(unit, abilcode, where) - 1, where)
    end

    --- 创建单位：优先 common CreateUnitAtLoc，退化为 ctx:create_unit
    local function new_unit(owner, type_id, x, y, facing)
        local fn = common 'CreateUnitAtLoc'
        if fn then
            local loc = new_loc(x, y)
            local unit = fn(ctx, owner, type_id, loc, facing)
            rm_loc(loc)
            if unit then return unit end
        end
        return ctx:create_unit(owner, type_id, x, y, facing)
    end

    --- 创建物品：优先 common CreateItem，退化为本地 item 句柄
    local function new_item(item_id, x, y, where)
        local fn = common 'CreateItem'
        if fn then return fn(ctx, item_id, x, y) end
        return ctx.handle:create('item', {
            type_id = item_id,
            x = x + 0.0,
            y = y + 0.0,
            owner = nil,
            hp = 100.0,
            max_hp = 100.0,
            alive = true,
            visible = true,
            invulnerable = false,
            droppable = true,
            drop_on_death = true,
            hidden = false,
        })
    end
    local function item_x(item, where)
        local fn = common 'GetItemX'
        if fn then return fn(ctx, item) end
        return uitem(item, where).x or 0.0
    end
    local function item_y(item, where)
        local fn = common 'GetItemY'
        if fn then return fn(ctx, item) end
        return uitem(item, where).y or 0.0
    end
    local function item_type_id(item, where)
        local fn = common 'GetItemTypeId'
        if fn then return fn(ctx, item) end
        return uitem(item, where).type_id or 0
    end
    local function item_owned(item, where)
        local fn = common 'IsItemOwned'
        if fn then return fn(ctx, item) end
        return uitem(item, where).owner ~= nil
    end
    local function unit_item_in_slot(unit, slot0, where)
        local fn = common 'UnitItemInSlot'
        if fn then return fn(ctx, unit, slot0) end
        local st = uunit(unit, where)
        st.items = st.items or {}
        local item = st.items[slot0 + 1]
        if item ~= nil and not ctx.handle:is_valid(item) then return nil end
        return item
    end
    local function unit_add_item(unit, item, where)
        local fn = common 'UnitAddItem'
        if fn then return fn(ctx, unit, item) end
        local st = uunit(unit, where)
        st.items = st.items or {}
        for i = 1, BJ_MAX_INVENTORY do
            local slot_item = st.items[i]
            if slot_item == nil or not ctx.handle:is_valid(slot_item) then
                st.items[i] = item
                local st_item = uitem(item, where)
                st_item.owner = unit
                st_item.x, st_item.y = st.x, st.y
                return true
            end
        end
        return false
    end
    local function unit_remove_item(unit, item, where, slot0)
        local fn = common 'UnitRemoveItem'
        if fn then return fn(ctx, unit, item) end
        local st = uunit(unit, where)
        st.items = st.items or {}
        for i = 1, BJ_MAX_INVENTORY do
            if st.items[i] == item or (slot0 ~= nil and i == slot0 + 1) then
                st.items[i] = nil
                local st_item = uitem(item, where)
                st_item.owner = nil
                return item
            end
        end
        return nil
    end

    --- 当前事件数据（GetKillingUnit 等 common 还没实现时兜底）
    local function event_data()
        local ev = ctx.current_event
        return (ev and ev.data) or {}
    end

    --- 显示文本：优先 common DisplayTextToPlayer/DisplayTimedTextToPlayer
    local function display_text(player, message, duration)
        message = tostring(message or '')
        if player ~= nil and duration and duration > 0 then
            local timed = common 'DisplayTimedTextToPlayer'
            if timed then return timed(ctx, player, 0.0, 0.0, duration, message) end
        end
        if player ~= nil then
            local plain = common 'DisplayTextToPlayer'
            if plain then return plain(ctx, player, 0.0, 0.0, message) end
        end
        ctx:message('message', player, message)
    end

    local function set_last_created(name, value)
        bjset(name, value)
        return value
    end
    local function get_last_created(name)
        local value = bjget(name)
        if value ~= nil and ctx.handle:is_valid(value) then return value end
        return nil
    end

    --- 取（必要时重建）常驻 bj_ 对象：真实 Blizzard.j 在 InitBlizzard 里创建这些
    local function last_created_group()
        local group = bjget 'bj_lastCreatedGroup'
        if group == nil or not ctx.handle:is_valid(group) then
            group = new_group()
            bjset('bj_lastCreatedGroup', group)
        end
        return group
    end
    local function camera_of_game()
        local camera = ctx.game.camera
        if not camera then
            camera = {
                x = 0.0,
                y = 0.0,
                z = 0.0,
                bounds = { -16384.0, -16384.0, 16384.0, 16384.0 },
                fields = {},
            }
            ctx.game.camera = camera
        end
        camera.bounds = camera.bounds or { -16384.0, -16384.0, 16384.0, 16384.0 }
        return camera
    end
    local function camera_bounds_rect()
        local camera = camera_of_game()
        local b = camera.bounds
        return new_rect(b[1], b[2], b[3], b[4])
    end
    local function persistent_rect(name, factory)
        local rect = bjget(name)
        if rect ~= nil and ctx.handle:is_valid(rect) then return rect end
        rect = factory()
        bjset(name, rect)
        return rect
    end

    -----------------------------------------------------------------------
    -- InitBlizzard：真实 Blizzard.j 在这里建立常驻全局对象。
    -- 本模块在 install 时就模拟了这一步（早于脚本加载，句柄算作基线）。
    -----------------------------------------------------------------------
    local function init_blizzard_globals()
        local last_group = bjget 'bj_lastCreatedGroup'
        if last_group == nil or not ctx.handle:is_valid(last_group) then
            bjset('bj_lastCreatedGroup', new_group())
        end
        if bjget 'bj_FORCE_ALL_PLAYERS' == nil then
            local force = new_force()
            local add = common 'ForceAddPlayer'
            local fst = H.state(ctx, force, 'force', 'InitBlizzard')
            for i = 0, 15 do
                if add then
                    add(ctx, force, ctx:player(i))
                else
                    fst.set[i] = true
                    fst.list[#fst.list + 1] = i
                end
            end
            bjset('bj_FORCE_ALL_PLAYERS', force)
        end
        local initial_bounds = bjget 'bj_mapInitialCameraBounds'
        if initial_bounds == nil or not ctx.handle:is_valid(initial_bounds) then
            bjset('bj_mapInitialCameraBounds', camera_bounds_rect())
        end
        local initial_area = bjget 'bj_mapInitialPlayableArea'
        if initial_area == nil or not ctx.handle:is_valid(initial_area) then
            -- 本地没有地图边界数据，用初始镜头边界近似“可玩区域”
            local camera = camera_of_game()
            local b = camera.bounds
            bjset('bj_mapInitialPlayableArea', new_rect(b[1], b[2], b[3], b[4]))
        end
    end

    init_blizzard_globals()

    -----------------------------------------------------------------------
    -- 一、调试 / 显示 / 等待
    -----------------------------------------------------------------------
    -- BJDebugMsg：真实实现给 0..bj_MAX_PLAYERS-1 的每个玩家发 DisplayTimedTextToPlayer。
    -- 本地玩家都在本机，这里逐个记录成消息（--verbose 时可以看到）。
    code.BJDebugMsg = function(_, msg)
        local text = H.string(msg, 'BJDebugMsg')
        for i = 0, 11 do
            display_text(ctx:player(i), text, 60.0)
        end
    end

    -- PolledWait：真实 Blizzard.j 用计时器 + TriggerSleepAction(0.1) 轮询直到到点。
    -- 本模拟直接按 0.1s 步长等待（总时长精确），语义等价；只能在回调线程里调用。
    code.PolledWait = function(_, duration)
        duration = H.real(duration, 'PolledWait')
        if duration <= 0.0 then return end
        local sleep = common 'TriggerSleepAction'
        local started = ctx.sched.now
        local remaining = duration
        local guard = 0
        while remaining > 0.0 do
            guard = guard + 1
            if guard > 100000 then
                error('PolledWait: 等待没有推进虚拟时间（调度器异常）', 3)
            end
            local step
            if remaining > BJ_POLLED_WAIT_SKIP_THRESHOLD then
                step = 0.1 * remaining
            else
                step = BJ_POLLED_WAIT_INTERVAL
            end
            if step > remaining then step = remaining end
            if sleep then
                sleep(ctx, step)
            else
                -- common 还没实现 TriggerSleepAction 时直接用调度器的等待
                ctx.sched:wait(step)
            end
            remaining = duration - (ctx.sched.now - started)
        end
    end

    code.DoNothing = function() end
    code.CommentString = function() end

    -- DisplayTextToForce / DisplayTimedTextToForce 虽然也列在 jass.code 下，但按团队分工
    -- 由 common_ui.lua 负责（它先于本模块安装并注册到 jass.code）。这里不再重复注册，
    -- 避免覆盖它的实现；本模块内部显示文本统一走下面的 display_text（转发 DisplayTextToPlayer）。
    -- ClearTextMessages：本模拟没有界面，只记录一次“清屏”事件
    code.ClearTextMessagesBJ = function(_, to_force)
        for _, player in ipairs(force_players(to_force, 'ClearTextMessagesBJ')) do
            ctx:message('clear', player, '')
        end
    end

    -----------------------------------------------------------------------
    -- 二、数学 / 数值
    -----------------------------------------------------------------------
    code.RMinBJ = function(_, a, b) return math.min(H.real(a, 'RMinBJ'), H.real(b, 'RMinBJ')) end
    code.RMaxBJ = function(_, a, b) return math.max(H.real(a, 'RMaxBJ'), H.real(b, 'RMaxBJ')) end
    code.RAbsBJ = function(_, a) return math.abs(H.real(a, 'RAbsBJ')) end
    -- RSignBJ：真实实现对 >= 0 返回 1.0（0 也算正）
    code.RSignBJ = function(_, a)
        if H.real(a, 'RSignBJ') >= 0.0 then return 1.0 end
        return -1.0
    end
    code.IMinBJ = function(_, a, b) return math.min(H.integer(a, 'IMinBJ'), H.integer(b, 'IMinBJ')) end
    code.IMaxBJ = function(_, a, b) return math.max(H.integer(a, 'IMaxBJ'), H.integer(b, 'IMaxBJ')) end
    code.IAbsBJ = function(_, a) return math.abs(H.integer(a, 'IAbsBJ')) end
    code.ISignBJ = function(_, a)
        if H.integer(a, 'ISignBJ') >= 0 then return 1 end
        return -1
    end

    -- ModuloInteger / ModuloReal：真实实现是 dividend - (dividend/divisor 截断)*divisor，
    -- 结果落在 [0, divisor)；divisor 为 0 时返回 0（避免除零崩溃，和真实会崩不同）。
    code.ModuloInteger = function(_, dividend, divisor)
        local a = H.integer(dividend, 'ModuloInteger')
        local b = H.integer(divisor, 'ModuloInteger')
        if b == 0 then return 0 end
        local modulus = a - (a // b) * b
        if modulus < 0 then modulus = modulus + b end
        return modulus
    end
    code.ModuloReal = function(_, dividend, divisor)
        local a = H.real(dividend, 'ModuloReal')
        local b = H.real(divisor, 'ModuloReal')
        if b == 0.0 then return 0.0 end
        local quotient = a / b
        if quotient >= 0 then quotient = math.floor(quotient) else quotient = math.ceil(quotient) end
        local modulus = a - quotient * b
        if modulus < 0.0 then modulus = modulus + b end
        return modulus
    end

    -- 三角函数：BJ 版本用角度制（真实 Blizzard.j 乘 bj_DEGTORAD / bj_RADTODEG）
    code.SinBJ = function(_, degrees) return math.sin(H.real(degrees, 'SinBJ') * DEG2RAD) end
    code.CosBJ = function(_, degrees) return math.cos(H.real(degrees, 'CosBJ') * DEG2RAD) end
    code.TanBJ = function(_, degrees) return math.tan(H.real(degrees, 'TanBJ') * DEG2RAD) end
    code.AsinBJ = function(_, value) return math.asin(H.real(value, 'AsinBJ')) * RAD2DEG end
    code.AcosBJ = function(_, value) return math.acos(H.real(value, 'AcosBJ')) * RAD2DEG end
    code.AtanBJ = function(_, value) return math.atan(H.real(value, 'AtanBJ')) * RAD2DEG end
    code.Atan2BJ = function(_, y, x)
        return math.atan(H.real(y, 'Atan2BJ'), H.real(x, 'Atan2BJ')) * RAD2DEG
    end

    -- PercentToInt：百分比 -> [0, max] 的整数（真实实现是 R2I(percentage*max*0.01)）
    code.PercentToInt = function(_, percentage, max)
        local limit = H.integer(max, 'PercentToInt')
        local value = H.real(percentage, 'PercentToInt') * limit * 0.01
        local result
        if value >= 0 then result = math.floor(value) else result = math.ceil(value) end
        if result < 0 then result = 0 elseif result > limit then result = limit end
        return result
    end
    code.PercentTo255 = function(_, percentage)
        return code.PercentToInt(_, percentage, 255)
    end
    code.IntegerTertiaryOp = function(_, flag, value_a, value_b)
        if H.boolean(flag, 'IntegerTertiaryOp') then return H.integer(value_a, 'IntegerTertiaryOp') end
        return H.integer(value_b, 'IntegerTertiaryOp')
    end
    code.GetBooleanAnd = function(_, a, b)
        return H.boolean(a, 'GetBooleanAnd') and H.boolean(b, 'GetBooleanAnd')
    end
    code.GetBooleanOr = function(_, a, b)
        return H.boolean(a, 'GetBooleanOr') or H.boolean(b, 'GetBooleanOr')
    end
    code.GetRandomDirectionDeg = function() return ctx.rng:next_real_range(0.0, 360.0) end
    code.GetRandomPercentageBJ = function() return ctx.rng:next_real_range(0.0, 100.0) end
    code.GetFadeFromSeconds = function(_, seconds)
        local s = H.real(seconds, 'GetFadeFromSeconds')
        if s ~= 0.0 then return math.floor(128.0 / s) end
        return 10000
    end
    code.GetFadeFromSecondsAsReal = function(_, seconds)
        local s = H.real(seconds, 'GetFadeFromSecondsAsReal')
        if s ~= 0.0 then return 128.0 / s end
        return 10000.0
    end
    code.TextTagSize2Height = function(_, size) return H.real(size, 'TextTagSize2Height') * 0.023 / 10.0 end
    code.TextTagSpeed2Velocity = function(_, speed) return H.real(speed, 'TextTagSpeed2Velocity') * 0.071 / 128.0 end

    -----------------------------------------------------------------------
    -- 三、点 / 距离 / 矩形
    -----------------------------------------------------------------------
    code.AngleBetweenPoints = function(_, loc_a, loc_b)
        local fn = common 'AngleBetweenPoints'
        if fn then return fn(ctx, loc_a, loc_b) end
        local a, b = uloc(loc_a, 'AngleBetweenPoints'), uloc(loc_b, 'AngleBetweenPoints')
        return math.atan(b.y - a.y, b.x - a.x) * RAD2DEG
    end
    code.DistanceBetweenPoints = function(_, loc_a, loc_b)
        local fn = common 'DistanceBetweenPoints'
        if fn then return fn(ctx, loc_a, loc_b) end
        local a, b = uloc(loc_a, 'DistanceBetweenPoints'), uloc(loc_b, 'DistanceBetweenPoints')
        local dx, dy = b.x - a.x, b.y - a.y
        return math.sqrt(dx * dx + dy * dy)
    end
    code.OffsetLocation = function(_, loc, dx, dy)
        local st = uloc(loc, 'OffsetLocation')
        return new_loc(st.x + H.real(dx, 'OffsetLocation'), st.y + H.real(dy, 'OffsetLocation'))
    end
    code.PolarProjectionBJ = function(_, source, dist, angle)
        local st = uloc(source, 'PolarProjectionBJ')
        local distance = H.real(dist, 'PolarProjectionBJ')
        local radians = H.real(angle, 'PolarProjectionBJ') * DEG2RAD
        return new_loc(st.x + distance * math.cos(radians), st.y + distance * math.sin(radians))
    end
    code.GetRectCenter = function(_, rect)
        local fn = common 'GetRectCenter'
        if fn then return fn(ctx, rect) end
        local st = urect(rect, 'GetRectCenter')
        return new_loc((st.minx + st.maxx) / 2.0, (st.miny + st.maxy) / 2.0)
    end
    code.GetRectFromCircleBJ = function(_, center, radius)
        local st = uloc(center, 'GetRectFromCircleBJ')
        local r = H.real(radius, 'GetRectFromCircleBJ')
        return new_rect(st.x - r, st.y - r, st.x + r, st.y + r)
    end
    code.GetRectWidthBJ = function(_, rect)
        local st = urect(rect, 'GetRectWidthBJ')
        return st.maxx - st.minx
    end
    code.GetRectHeightBJ = function(_, rect)
        local st = urect(rect, 'GetRectHeightBJ')
        return st.maxy - st.miny
    end
    code.OffsetRectBJ = function(_, rect, dx, dy)
        local st = urect(rect, 'OffsetRectBJ')
        local ox, oy = H.real(dx, 'OffsetRectBJ'), H.real(dy, 'OffsetRectBJ')
        return new_rect(st.minx + ox, st.miny + oy, st.maxx + ox, st.maxy + oy)
    end
    code.RectFromCenterSizeBJ = function(_, center, width, height)
        local st = uloc(center, 'RectFromCenterSizeBJ')
        local w, h = H.real(width, 'RectFromCenterSizeBJ'), H.real(height, 'RectFromCenterSizeBJ')
        return new_rect(st.x - w * 0.5, st.y - h * 0.5, st.x + w * 0.5, st.y + h * 0.5)
    end
    code.RectContainsCoords = function(_, rect, x, y)
        local st = urect(rect, 'RectContainsCoords')
        local px, py = H.real(x, 'RectContainsCoords'), H.real(y, 'RectContainsCoords')
        return st.minx <= px and px <= st.maxx and st.miny <= py and py <= st.maxy
    end
    code.RectContainsLoc = function(_, rect, loc)
        local ls = uloc(loc, 'RectContainsLoc')
        return code.RectContainsCoords(_, rect, ls.x, ls.y)
    end
    code.RectContainsUnit = function(_, rect, unit)
        local st = uunit(unit, 'RectContainsUnit')
        return code.RectContainsCoords(_, rect, st.x, st.y)
    end
    code.RectContainsItem = function(_, item, rect)
        if item == nil then return false end
        if item_owned(item, 'RectContainsItem') then return false end
        return code.RectContainsCoords(_, rect, item_x(item, 'RectContainsItem'), item_y(item, 'RectContainsItem'))
    end
    code.GetRandomLocInRect = function(_, rect)
        local st = urect(rect, 'GetRandomLocInRect')
        return new_loc(ctx.rng:next_real_range(st.minx, st.maxx),
            ctx.rng:next_real_range(st.miny, st.maxy))
    end
    code.GetEntireMapRect = function()
        local fn = common 'GetWorldBounds'
        if fn then return fn(ctx) end
        return new_rect(-16384.0, -16384.0, 16384.0, 16384.0)
    end
    code.GetPlayableMapRect = function()
        return persistent_rect('bj_mapInitialPlayableArea', function()
            local camera = camera_of_game()
            local b = camera.bounds
            return new_rect(b[1], b[2], b[3], b[4])
        end)
    end
    code.GetCameraBoundsMapRect = function()
        return persistent_rect('bj_mapInitialCameraBounds', camera_bounds_rect)
    end
    code.GetCurrentCameraBoundsMapRectBJ = function()
        local camera = camera_of_game()
        local b = camera.bounds
        return new_rect(b[1], b[2], b[3], b[4])
    end
    code.CompareLocationsBJ = function(_, loc_a, loc_b)
        local a, b = uloc(loc_a, 'CompareLocationsBJ'), uloc(loc_b, 'CompareLocationsBJ')
        return a.x == b.x and a.y == b.y
    end
    code.CompareRectsBJ = function(_, rect_a, rect_b)
        local a, b = urect(rect_a, 'CompareRectsBJ'), urect(rect_b, 'CompareRectsBJ')
        return a.minx == b.minx and a.miny == b.miny and a.maxx == b.maxx and a.maxy == b.maxy
    end

    -- 出生点：真实数据来自地图的 start location（本地没有地图数据，用 4x4 网格近似）
    local function player_start_index(player, where)
        local fn = common 'GetPlayerStartLocation'
        if fn then return fn(ctx, player) end
        local proxy = H.handle(ctx, player, 'player', where)
        local st = ctx:player_state(proxy)
        return (st and st.start_location) or 0
    end
    local function start_location_xy(index)
        local i = H.integer(index, 'GetStartLocationX', 0)
        return -3072.0 + (i % 4) * 2048.0, -3072.0 + (i // 4) * 2048.0
    end
    code.GetPlayerStartLocationX = function(_, player)
        local index = player_start_index(player, 'GetPlayerStartLocationX')
        local fn = common 'GetStartLocationX'
        if fn then return fn(ctx, index) end
        return (start_location_xy(index))
    end
    code.GetPlayerStartLocationY = function(_, player)
        local index = player_start_index(player, 'GetPlayerStartLocationY')
        local fn = common 'GetStartLocationY'
        if fn then return fn(ctx, index) end
        local _, y = start_location_xy(index)
        return y
    end
    code.GetPlayerStartLocationLoc = function(_, player)
        local index = player_start_index(player, 'GetPlayerStartLocationLoc')
        local fn = common 'GetStartLocationLoc'
        if fn then return fn(ctx, index) end
        local x, y = start_location_xy(index)
        return new_loc(x, y)
    end
    code.GetConvertedPlayerId = function(_, player)
        local fn = common 'GetPlayerId'
        if fn then return fn(ctx, player) + 1 end
        local st = ctx:player_state(H.handle(ctx, player, 'player', 'GetConvertedPlayerId'))
        return (st and st.index or 0) + 1
    end
    code.ConvertedPlayer = function(_, converted_player_id)
        return ctx:player(H.integer(converted_player_id, 'ConvertedPlayer') - 1)
    end

    -----------------------------------------------------------------------
    -- 四、单位组包装
    -----------------------------------------------------------------------
    code.CountUnitsInGroup = function(_, group)
        local fn = common 'CountUnitsInGroup'
        if fn then return fn(ctx, group) end
        return #group_units(group, 'CountUnitsInGroup')
    end
    code.GroupAddGroup = function(_, source_group, dest_group)
        local units = group_units(source_group, 'GroupAddGroup')
        for _, unit in ipairs(units) do
            group_add(dest_group, unit, 'GroupAddGroup')
        end
    end
    code.GroupRemoveGroup = function(_, source_group, dest_group)
        local units = group_units(source_group, 'GroupRemoveGroup')
        for _, unit in ipairs(units) do
            group_remove(dest_group, unit, 'GroupRemoveGroup')
        end
    end
    code.GroupAddUnitSimple = function(_, unit, group)
        H.handle(ctx, unit, 'unit', 'GroupAddUnitSimple')
        group_add(group, unit, 'GroupAddUnitSimple')
    end
    code.GroupRemoveUnitSimple = function(_, unit, group)
        group_remove(group, unit, 'GroupRemoveUnitSimple')
    end
    code.GetUnitsInRectAll = function(_, rect)
        return code.GetUnitsInRectMatching(_, rect, nil)
    end
    code.GetUnitsInRectMatching = function(_, rect, filter)
        local group = new_group()
        local fn = common 'GroupEnumUnitsInRect'
        if fn then
            fn(ctx, group, rect, filter)
        else
            H.state(ctx, rect, 'rect', 'GetUnitsInRectMatching')
        end
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return group
    end
    code.GetUnitsInRectOfPlayer = function(_, rect, player)
        local owner = H.handle(ctx, player, 'player', 'GetUnitsInRectOfPlayer')
        local owner_id = ctx.handle:id_of(owner)
        local group = new_group()
        local all = code.GetUnitsInRectAll(_, rect)
        for _, unit in ipairs(group_units(all, 'GetUnitsInRectOfPlayer')) do
            local st = uunit(unit, 'GetUnitsInRectOfPlayer')
            if st.owner and ctx.handle:id_of(st.owner) == owner_id then
                group_add(group, unit, 'GetUnitsInRectOfPlayer')
            end
        end
        rm_group(all)
        return group
    end
    code.GetUnitsInRangeOfLocAll = function(_, radius, which_location)
        return code.GetUnitsInRangeOfLocMatching(_, radius, which_location, nil)
    end
    code.GetUnitsInRangeOfLocMatching = function(_, radius, which_location, filter)
        local group = new_group()
        local fn = common 'GroupEnumUnitsInRangeOfLoc'
        if fn then
            fn(ctx, group, which_location, radius, filter)
        else
            local ls = uloc(which_location, 'GetUnitsInRangeOfLocMatching')
            local r = H.real(radius, 'GetUnitsInRangeOfLocMatching')
            for unit, rec in ctx.handle:iter_alive 'unit' do
                local st = rec.state
                if st.alive ~= false then
                    local dx, dy = st.x - ls.x, st.y - ls.y
                    if dx * dx + dy * dy <= r * r then group_add(group, unit, 'GetUnitsInRangeOfLocMatching') end
                end
            end
        end
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return group
    end
    code.GetUnitsOfPlayerAll = function(_, player)
        return code.GetUnitsOfPlayerMatching(_, player, nil)
    end
    code.GetUnitsOfPlayerMatching = function(_, player, filter)
        local group = new_group()
        local fn = common 'GroupEnumUnitsOfPlayer'
        if fn then
            fn(ctx, group, player, filter)
        else
            H.handle(ctx, player, 'player', 'GetUnitsOfPlayerMatching')
        end
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return group
    end
    code.GetUnitsOfPlayerAndTypeId = function(_, player, unit_id)
        local group = new_group()
        local pid = ctx.handle:id_of(H.handle(ctx, player, 'player', 'GetUnitsOfPlayerAndTypeId'))
        local type_id = H.integer(unit_id, 'GetUnitsOfPlayerAndTypeId')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            local owner = st.owner
            if st.type_id == type_id and owner and ctx.handle:id_of(owner) == pid
                and st.alive ~= false then
                group_add(group, unit, 'GetUnitsOfPlayerAndTypeId')
            end
        end
        return group
    end
    code.GetUnitsOfTypeIdAll = function(_, unit_id)
        local group = new_group()
        local type_id = H.integer(unit_id, 'GetUnitsOfTypeIdAll')
        local fn = common 'GroupEnumUnitsOfType'
        if fn then
            fn(ctx, group, type_id, nil)
        else
            for unit, rec in ctx.handle:iter_alive 'unit' do
                if rec.state.type_id == type_id and rec.state.alive ~= false then
                    group_add(group, unit, 'GetUnitsOfTypeIdAll')
                end
            end
        end
        return group
    end
    code.GetUnitsSelectedAll = function(_, player)
        local group = new_group()
        forward 'SyncSelections'
        local fn = common 'GroupEnumUnitsSelected'
        if fn then fn(ctx, group, player, nil) end
        return group
    end
    code.GetRandomSubGroup = function(_, count, source_group)
        local want = H.integer(count, 'GetRandomSubGroup')
        local group = new_group()
        local units = group_units(source_group, 'GetRandomSubGroup')
        local total = #units
        if want <= 0 or total <= 0 then return group end
        if want > total then want = total end
        -- 真实 Blizzard.j 的 GetRandomSubGroupEnum：want/total 的概率逐单位抽取，
        -- 抽满 want 个就停止（结果数量恰好是 want 个或提前抽完）
        local remaining = want
        local chance = want / total
        for _, unit in ipairs(units) do
            if remaining <= 0 then break end
            if remaining >= total or ctx.rng:next_real_range(0.0, 1.0) < chance then
                group_add(group, unit, 'GetRandomSubGroup')
                remaining = remaining - 1
            end
            total = total - 1
        end
        return group
    end
    code.GroupPickRandomUnit = function(_, group)
        local units = group_units(group, 'GroupPickRandomUnit')
        if #units == 0 then return nil end
        return units[ctx.rng:next_int(1, #units)]
    end
    code.ForGroupBJ = function(_, group, callback)
        local fn = common 'ForGroup'
        if fn then return fn(ctx, group, callback) end
        local code_fn = H.code(ctx, callback, 'ForGroupBJ')
        if not code_fn then return end
        local saved = ctx.enum_unit
        for _, unit in ipairs(group_units(group, 'ForGroupBJ')) do
            ctx.enum_unit = unit
            code_fn()
        end
        ctx.enum_unit = saved
    end
    code.IsUnitGroupDeadBJ = function(_, group)
        for _, unit in ipairs(group_units(group, 'IsUnitGroupDeadBJ')) do
            if unit_alive(unit, 'IsUnitGroupDeadBJ') then return false end
        end
        return true
    end
    code.IsUnitGroupEmptyBJ = function(_, group)
        return #group_units(group, 'IsUnitGroupEmptyBJ') == 0
    end
    code.IsUnitGroupInRectBJ = function(_, group, rect)
        for _, unit in ipairs(group_units(group, 'IsUnitGroupInRectBJ')) do
            local st = uunit(unit, 'IsUnitGroupInRectBJ')
            if not code.RectContainsCoords(_, rect, st.x, st.y) then return false end
        end
        return true
    end
    code.CountLivingPlayerUnitsOfTypeId = function(_, unit_id, player)
        local group = code.GetUnitsOfPlayerAndTypeId(_, player, unit_id)
        local count = 0
        for _, unit in ipairs(group_units(group, 'CountLivingPlayerUnitsOfTypeId')) do
            if unit_alive(unit, 'CountLivingPlayerUnitsOfTypeId') then count = count + 1 end
        end
        rm_group(group)
        return count
    end
    code.SelectGroupBJ = function(_, group)
        forward 'ClearSelection'
        local select = common 'SelectUnit'
        if select then
            for _, unit in ipairs(group_units(group, 'SelectGroupBJ')) do
                select(ctx, unit, true)
            end
        end
    end
    code.SelectGroupForPlayerBJ = function(_, group, player)
        local local_player = common 'GetLocalPlayer'
        local p = local_player and local_player(ctx) or ctx:player(0)
        if ctx.handle:id_of(p) ~= ctx.handle:id_of(H.handle(ctx, player, 'player', 'SelectGroupForPlayerBJ')) then
            return
        end
        code.SelectGroupBJ(_, group)
    end

    -----------------------------------------------------------------------
    -- 五、单位创建 / 状态 / 技能
    -----------------------------------------------------------------------
    code.CreateNUnitsAtLoc = function(_, count, unit_id, which_player, loc, face)
        local n = H.integer(count, 'CreateNUnitsAtLoc')
        local type_id = H.integer(unit_id, 'CreateNUnitsAtLoc')
        local player = H.handle(ctx, which_player, 'player', 'CreateNUnitsAtLoc')
        local ls = uloc(loc, 'CreateNUnitsAtLoc')
        local facing = H.real(face, 'CreateNUnitsAtLoc', 270.0)
        local group = last_created_group()
        group_clear(group, 'CreateNUnitsAtLoc')
        for _ = 1, n do
            local unit = new_unit(player, type_id, ls.x, ls.y, facing)
            if unit then
                bjset('bj_lastCreatedUnit', unit)
                group_add(group, unit, 'CreateNUnitsAtLoc')
            end
        end
        return group
    end
    code.CreateNUnitsAtLocFacingLocBJ = function(_, count, unit_id, which_player, loc, look_at)
        local ls = uloc(loc, 'CreateNUnitsAtLocFacingLocBJ')
        local target = uloc(look_at, 'CreateNUnitsAtLocFacingLocBJ')
        local angle = math.atan(target.y - ls.y, target.x - ls.x) * RAD2DEG
        return code.CreateNUnitsAtLoc(_, count, unit_id, which_player, loc, angle)
    end
    -- 真实实现对 'ugol' 走 CreateBlightedGoldmine；本地没有金矿/荒芜机制，统一普通创建
    code.CreateUnitAtLocSaveLast = function(_, id, unitid, loc, face)
        local player = H.handle(ctx, id, 'player', 'CreateUnitAtLocSaveLast')
        local type_id = H.integer(unitid, 'CreateUnitAtLocSaveLast')
        local ls = uloc(loc, 'CreateUnitAtLocSaveLast')
        local unit = new_unit(player, type_id, ls.x, ls.y, H.real(face, 'CreateUnitAtLocSaveLast', 270.0))
        return set_last_created('bj_lastCreatedUnit', unit)
    end
    -- 限时生命：真实由引擎计时后杀死单位；本地用调度器在 duration 秒后结算死亡
    code.UnitApplyTimedLifeBJ = function(_, duration, buff_id, which_unit)
        local time = H.real(duration, 'UnitApplyTimedLifeBJ')
        local buff = H.integer(buff_id, 'UnitApplyTimedLifeBJ')
        local unit = H.handle(ctx, which_unit, 'unit', 'UnitApplyTimedLifeBJ')
        local fn = common 'UnitApplyTimedLife'
        if fn then return fn(ctx, unit, buff, time) end
        if time > 0.0 then
            ctx.sched:delay(time, function()
                if not ctx.handle:is_valid(unit) then return end
                local st = ctx:unit_state(unit)
                if st and st.alive ~= false then
                    ctx:fire_unit_death(unit, nil, nil)
                end
            end, 'UnitApplyTimedLifeBJ 到期')
        end
    end
    code.UnitAddAbilityBJ = function(_, ability_id, which_unit)
        local abil = H.integer(ability_id, 'UnitAddAbilityBJ')
        local fn = common 'UnitAddAbility'
        if fn then return fn(ctx, which_unit, abil) end
        local st = uunit(which_unit, 'UnitAddAbilityBJ')
        st.abilities = st.abilities or {}
        if (st.abilities[abil] or 0) < 1 then st.abilities[abil] = 1 end
        return true
    end
    code.UnitRemoveAbilityBJ = function(_, ability_id, which_unit)
        local abil = H.integer(ability_id, 'UnitRemoveAbilityBJ')
        local fn = common 'UnitRemoveAbility'
        if fn then return fn(ctx, which_unit, abil) end
        local st = uunit(which_unit, 'UnitRemoveAbilityBJ')
        st.abilities = st.abilities or {}
        st.abilities[abil] = nil
        return true
    end
    code.GetUnitAbilityLevelSwapped = function(_, abilcode, which_unit)
        return ability_level(which_unit, H.integer(abilcode, 'GetUnitAbilityLevelSwapped'),
            'GetUnitAbilityLevelSwapped')
    end
    code.SetUnitAbilityLevelSwapped = function(_, abilcode, which_unit, level)
        return ability_level_set(which_unit, H.integer(abilcode, 'SetUnitAbilityLevelSwapped'),
            H.integer(level, 'SetUnitAbilityLevelSwapped'), 'SetUnitAbilityLevelSwapped')
    end
    code.IncUnitAbilityLevelSwapped = function(_, abilcode, which_unit)
        return ability_level_inc(which_unit, H.integer(abilcode, 'IncUnitAbilityLevelSwapped'),
            'IncUnitAbilityLevelSwapped')
    end
    code.DecUnitAbilityLevelSwapped = function(_, abilcode, which_unit)
        return ability_level_dec(which_unit, H.integer(abilcode, 'DecUnitAbilityLevelSwapped'),
            'DecUnitAbilityLevelSwapped')
    end
    code.UnitMakeAbilityPermanentBJ = function(_, permanent, ability_id, which_unit)
        local abil = H.integer(ability_id, 'UnitMakeAbilityPermanentBJ')
        local flag = H.boolean(permanent, 'UnitMakeAbilityPermanentBJ')
        local fn = common 'UnitMakeAbilityPermanent'
        if fn then return fn(ctx, which_unit, flag, abil) end
        local st = uunit(which_unit, 'UnitMakeAbilityPermanentBJ')
        st.permanent_abilities = st.permanent_abilities or {}
        st.permanent_abilities[abil] = flag
        return true
    end
    -- UnitHasBuffBJ 真实实现就是 GetUnitAbilityLevel(unit, buffcode) > 0
    code.UnitHasBuffBJ = function(_, which_unit, buffcode)
        return ability_level(which_unit, H.integer(buffcode, 'UnitHasBuffBJ'), 'UnitHasBuffBJ') > 0
    end
    code.UnitRemoveBuffBJ = function(_, buffcode, which_unit)
        local abil = H.integer(buffcode, 'UnitRemoveBuffBJ')
        local fn = common 'UnitRemoveAbility'
        if fn then return fn(ctx, which_unit, abil) end
        local st = uunit(which_unit, 'UnitRemoveBuffBJ')
        st.buffs = st.buffs or {}
        for i = #st.buffs, 1, -1 do
            if st.buffs[i].code == abil then table.remove(st.buffs, i) end
        end
        return true
    end
    -- UnitRemoveBuffsBJ：真实按 正/负/全部/非持续 调用 UnitRemoveBuffs(Ex)；
    -- 本地 buff 表通常为空（没有引擎施法系统），所以清除操作是安全的空操作。
    code.UnitRemoveBuffsBJ = function(_, buff_type, which_unit)
        local t = H.integer(buff_type, 'UnitRemoveBuffsBJ')
        local fn = common 'UnitRemoveBuffs'
        if fn then
            if t == (B.bj_REMOVEBUFFS_POSITIVE or 0) then return fn(ctx, which_unit, true, false) end
            if t == (B.bj_REMOVEBUFFS_NEGATIVE or 1) then return fn(ctx, which_unit, false, true) end
            if t == (B.bj_REMOVEBUFFS_ALL or 2) then return fn(ctx, which_unit, true, true) end
            if t == (B.bj_REMOVEBUFFS_NONTLIFE or 3) then
                local ex = common 'UnitRemoveBuffsEx'
                if ex then return ex(ctx, which_unit, true, false, false, false, true, false, false) end
            end
            return
        end
        local st = uunit(which_unit, 'UnitRemoveBuffsBJ')
        st.buffs = st.buffs or {}
        local kept = {}
        for _, buff in ipairs(st.buffs) do
            local positive = (buff.polarity == 'positive') or buff.positive == true
            local remove
            if t == (B.bj_REMOVEBUFFS_POSITIVE or 0) then
                remove = positive
            elseif t == (B.bj_REMOVEBUFFS_NEGATIVE or 1) then
                remove = not positive
            elseif t == (B.bj_REMOVEBUFFS_ALL or 2) then
                remove = true
            elseif t == (B.bj_REMOVEBUFFS_NONTLIFE or 3) then
                remove = buff.timed_life == false
            end
            if not remove then kept[#kept + 1] = buff end
        end
        st.buffs = kept
    end

    code.SetUnitPositionLocFacingBJ = function(_, which_unit, loc, facing)
        set_unit_pos_loc(which_unit, loc, 'SetUnitPositionLocFacingBJ')
        set_unit_facing(which_unit, H.real(facing, 'SetUnitPositionLocFacingBJ'), 'SetUnitPositionLocFacingBJ')
    end
    code.SetUnitPositionLocFacingLocBJ = function(_, which_unit, loc, look_at)
        set_unit_pos_loc(which_unit, loc, 'SetUnitPositionLocFacingLocBJ')
        local a, b = uloc(loc, 'SetUnitPositionLocFacingLocBJ'), uloc(look_at, 'SetUnitPositionLocFacingLocBJ')
        local angle = math.atan(b.y - a.y, b.x - a.x) * RAD2DEG
        set_unit_facing(which_unit, angle, 'SetUnitPositionLocFacingLocBJ')
    end
    -- 朝向类：真实是 SetUnitFacingTimed（转身有过程）；本地立即转向
    code.SetUnitFacingToFaceLocTimed = function(_, which_unit, target, duration)
        local st = uunit(which_unit, 'SetUnitFacingToFaceLocTimed')
        local ts = uloc(target, 'SetUnitFacingToFaceLocTimed')
        local angle = math.atan(ts.y - st.y, ts.x - st.x) * RAD2DEG
        local fn = common 'SetUnitFacingTimed'
        if fn then return fn(ctx, which_unit, angle, duration) end
        set_unit_facing(which_unit, angle, 'SetUnitFacingToFaceLocTimed')
    end
    code.SetUnitFacingToFaceUnitTimed = function(_, which_unit, target_unit, duration)
        local ts = uunit(target_unit, 'SetUnitFacingToFaceUnitTimed')
        local st = uunit(which_unit, 'SetUnitFacingToFaceUnitTimed')
        local angle = math.atan(ts.y - st.y, ts.x - st.x) * RAD2DEG
        local fn = common 'SetUnitFacingTimed'
        if fn then return fn(ctx, which_unit, angle, duration) end
        set_unit_facing(which_unit, angle, 'SetUnitFacingToFaceUnitTimed')
    end

    code.SetUnitLifeBJ = function(_, which_unit, new_value)
        unit_state_set(which_unit, UNIT_STATE_LIFE, math.max(0.0, H.real(new_value, 'SetUnitLifeBJ')),
            'SetUnitLifeBJ')
    end
    code.SetUnitLifePercentBJ = function(_, which_unit, percent)
        local max_life = unit_state_get(which_unit, UNIT_STATE_MAX_LIFE, 'SetUnitLifePercentBJ')
        unit_state_set(which_unit, UNIT_STATE_LIFE,
            max_life * math.max(0.0, H.real(percent, 'SetUnitLifePercentBJ')) * 0.01, 'SetUnitLifePercentBJ')
    end
    code.GetUnitLifePercent = function(_, which_unit)
        return unit_state_percent(which_unit, UNIT_STATE_LIFE, UNIT_STATE_MAX_LIFE, 'GetUnitLifePercent')
    end
    code.SetUnitManaBJ = function(_, which_unit, new_value)
        unit_state_set(which_unit, UNIT_STATE_MANA, math.max(0.0, H.real(new_value, 'SetUnitManaBJ')),
            'SetUnitManaBJ')
    end
    code.SetUnitManaPercentBJ = function(_, which_unit, percent)
        local max_mana = unit_state_get(which_unit, UNIT_STATE_MAX_MANA, 'SetUnitManaPercentBJ')
        unit_state_set(which_unit, UNIT_STATE_MANA,
            max_mana * math.max(0.0, H.real(percent, 'SetUnitManaPercentBJ')) * 0.01, 'SetUnitManaPercentBJ')
    end
    code.GetUnitManaPercent = function(_, which_unit)
        return unit_state_percent(which_unit, UNIT_STATE_MANA, UNIT_STATE_MAX_MANA, 'GetUnitManaPercent')
    end
    code.GetUnitStateSwap = function(_, which_state, which_unit)
        return unit_state_get(which_unit, H.integer(which_state, 'GetUnitStateSwap'), 'GetUnitStateSwap')
    end
    code.GetUnitStatePercent = function(_, which_unit, which_state, which_max_state)
        return unit_state_percent(which_unit, H.integer(which_state, 'GetUnitStatePercent'),
            H.integer(which_max_state, 'GetUnitStatePercent'), 'GetUnitStatePercent')
    end

    code.SetUnitFlyHeightBJ = function(_, which_unit, new_height, rate)
        local fn = common 'SetUnitFlyHeight'
        if fn then return fn(ctx, which_unit, new_height, rate) end
        local st = uunit(which_unit, 'SetUnitFlyHeightBJ')
        st.fly_height = H.real(new_height, 'SetUnitFlyHeightBJ')
    end
    code.PauseUnitBJ = function(_, pause, which_unit)
        local flag = H.boolean(pause, 'PauseUnitBJ')
        local fn = common 'PauseUnit'
        if fn then return fn(ctx, which_unit, flag) end
        uunit(which_unit, 'PauseUnitBJ').paused = flag
    end
    code.IsUnitPausedBJ = function(_, which_unit)
        local fn = common 'IsUnitPaused'
        if fn then return fn(ctx, which_unit) end
        return uunit(which_unit, 'IsUnitPausedBJ').paused == true
    end
    code.SetUnitVertexColorBJ = function(_, which_unit, red, green, blue, transparency)
        local r = code.PercentTo255(_, red)
        local g = code.PercentTo255(_, green)
        local b = code.PercentTo255(_, blue)
        local a = code.PercentTo255(_, 100.0 - H.real(transparency, 'SetUnitVertexColorBJ'))
        local fn = common 'SetUnitVertexColor'
        if fn then return fn(ctx, which_unit, r, g, b, a) end
        uunit(which_unit, 'SetUnitVertexColorBJ').vertex_color = { r, g, b, a }
    end
    code.SetUnitScalePercent = function(_, which_unit, scale_x, scale_y, scale_z)
        local sx = H.real(scale_x, 'SetUnitScalePercent') * 0.01
        local sy = H.real(scale_y, 'SetUnitScalePercent') * 0.01
        local sz = H.real(scale_z, 'SetUnitScalePercent') * 0.01
        local fn = common 'SetUnitScale'
        if fn then return fn(ctx, which_unit, sx, sy, sz) end
        uunit(which_unit, 'SetUnitScalePercent').scale = { sx, sy, sz }
    end
    code.SetUnitTimeScalePercent = function(_, which_unit, percent_scale)
        local value = H.real(percent_scale, 'SetUnitTimeScalePercent') * 0.01
        local fn = common 'SetUnitTimeScale'
        if fn then return fn(ctx, which_unit, value) end
        uunit(which_unit, 'SetUnitTimeScalePercent').time_scale = value
    end
    code.SetUnitTurnSpeedBJ = function(_, which_unit, turn_speed)
        local fn = common 'SetUnitTurnSpeed'
        if fn then return fn(ctx, which_unit, turn_speed) end
        uunit(which_unit, 'SetUnitTurnSpeedBJ').turn_speed = H.real(turn_speed, 'SetUnitTurnSpeedBJ')
    end
    code.SetUnitPropWindowBJ = function(_, which_unit, prop_window)
        local angle = H.real(prop_window, 'SetUnitPropWindowBJ')
        if angle <= 0.0 then angle = 1.0 elseif angle >= 360.0 then angle = 359.0 end
        local radians = angle * DEG2RAD
        local fn = common 'SetUnitPropWindow'
        if fn then return fn(ctx, which_unit, radians) end
        uunit(which_unit, 'SetUnitPropWindowBJ').prop_window = radians
    end
    code.GetUnitPropWindowBJ = function(_, which_unit)
        local fn = common 'GetUnitPropWindow'
        if fn then return fn(ctx, which_unit) * RAD2DEG end
        return (uunit(which_unit, 'GetUnitPropWindowBJ').prop_window or 0.0) * RAD2DEG
    end
    code.GetUnitDefaultPropWindowBJ = function(_, which_unit)
        local fn = common 'GetUnitDefaultPropWindow'
        if fn then return fn(ctx, which_unit) end
        return uunit(which_unit, 'GetUnitDefaultPropWindowBJ').default_prop_window or 0.0
    end
    code.SetUnitAcquireRangeBJ = function(_, which_unit, acquire_range)
        local fn = common 'SetUnitAcquireRange'
        if fn then return fn(ctx, which_unit, acquire_range) end
        uunit(which_unit, 'SetUnitAcquireRangeBJ').acquisition_range =
            H.real(acquire_range, 'SetUnitAcquireRangeBJ')
    end
    code.SetUnitBlendTimeBJ = function(_, which_unit, blend_time)
        local fn = common 'SetUnitBlendTime'
        if fn then return fn(ctx, which_unit, blend_time) end
        uunit(which_unit, 'SetUnitBlendTimeBJ').blend_time = H.real(blend_time, 'SetUnitBlendTimeBJ')
    end

    code.ShowUnitHide = function(_, which_unit)
        local fn = common 'ShowUnit'
        if fn then return fn(ctx, which_unit, false) end
        uunit(which_unit, 'ShowUnitHide').hidden = true
    end
    code.ShowUnitShow = function(_, which_unit)
        local st = uunit(which_unit, 'ShowUnitShow')
        -- 真实实现：死亡的英雄不允许重新显示
        if st.hero and st.alive == false then return end
        local fn = common 'ShowUnit'
        if fn then return fn(ctx, which_unit, true) end
        st.hidden = false
    end
    code.IsUnitHiddenBJ = function(_, which_unit)
        local fn = common 'IsUnitHidden'
        if fn then return fn(ctx, which_unit) end
        return uunit(which_unit, 'IsUnitHiddenBJ').hidden == true
    end
    code.IsUnitAliveBJ = function(_, which_unit)
        return unit_alive(which_unit, 'IsUnitAliveBJ')
    end
    code.IsUnitDeadBJ = function(_, which_unit)
        if which_unit == nil then return true end
        return not unit_alive(which_unit, 'IsUnitDeadBJ')
    end
    code.IsUnitIllusionBJ = function(_, which_unit)
        local fn = common 'IsUnitIllusion'
        if fn then return fn(ctx, which_unit) end
        return uunit(which_unit, 'IsUnitIllusionBJ').illusion == true
    end
    code.IsUnitLoadedBJ = function(_, which_unit)
        local fn = common 'IsUnitLoaded'
        if fn then return fn(ctx, which_unit) end
        return uunit(which_unit, 'IsUnitLoadedBJ').loaded == true
    end
    code.IsUnitInTransportBJ = function(_, which_unit, which_transport)
        local fn = common 'IsUnitInTransport'
        if fn then return fn(ctx, which_unit, which_transport) end
        local st = uunit(which_unit, 'IsUnitInTransportBJ')
        return st.transport == which_transport and which_transport ~= nil
    end
    code.ResetUnitAnimation = function(_, which_unit)
        local fn = common 'SetUnitAnimation'
        if fn then return fn(ctx, which_unit, 'stand') end
        uunit(which_unit, 'ResetUnitAnimation').animation = 'stand'
    end
    code.QueueUnitAnimationBJ = function(_, which_unit, which_animation)
        local anim = H.string(which_animation, 'QueueUnitAnimationBJ')
        local fn = common 'QueueUnitAnimation'
        if fn then return fn(ctx, which_unit, anim) end
        uunit(which_unit, 'QueueUnitAnimationBJ').animation = anim
    end
    code.AddUnitAnimationPropertiesBJ = function(_, add, anim_properties, which_unit)
        local fn = common 'AddUnitAnimationProperties'
        if fn then return fn(ctx, which_unit, anim_properties, add) end
        uunit(which_unit, 'AddUnitAnimationPropertiesBJ').anim_properties = H.string(anim_properties,
            'AddUnitAnimationPropertiesBJ')
    end
    code.SetUnitExplodedBJ = function(_, which_unit, exploded)
        local flag = H.boolean(exploded, 'SetUnitExplodedBJ')
        local fn = common 'SetUnitExploded'
        if fn then return fn(ctx, which_unit, flag) end
        uunit(which_unit, 'SetUnitExplodedBJ').exploded = flag
    end
    code.ExplodeUnitBJ = function(_, which_unit)
        code.SetUnitExplodedBJ(_, which_unit, true)
        local fn = common 'KillUnit'
        if fn then return fn(ctx, which_unit) end
        local st = uunit(which_unit, 'ExplodeUnitBJ')
        if st.alive ~= false then ctx:fire_unit_death(which_unit, nil, nil) end
    end
    code.UnitSetUsesAltIconBJ = function(_, flag, which_unit)
        local fn = common 'UnitSetUsesAltIcon'
        if fn then return fn(ctx, which_unit, flag) end
        uunit(which_unit, 'UnitSetUsesAltIconBJ').uses_alt_icon = H.boolean(flag, 'UnitSetUsesAltIconBJ')
    end
    code.UnitSuspendDecayBJ = function(_, suspend, which_unit)
        local fn = common 'UnitSuspendDecay'
        if fn then return fn(ctx, which_unit, suspend) end
        uunit(which_unit, 'UnitSuspendDecayBJ').suspend_decay = H.boolean(suspend, 'UnitSuspendDecayBJ')
    end
    code.UnitDamageTargetBJ = function(_, which_unit, target, amount, which_attack, which_damage)
        local fn = common 'UnitDamageTarget'
        if fn then
            return fn(ctx, which_unit, target, amount, true, false, which_attack, which_damage,
                (C.WEAPON_TYPE_WHOKNOWS or 0))
        end
        local dst = uunit(target, 'UnitDamageTargetBJ')
        uunit(which_unit, 'UnitDamageTargetBJ')
        local life = unit_state_get(target, UNIT_STATE_LIFE, 'UnitDamageTargetBJ')
        unit_state_set(target, UNIT_STATE_LIFE, life - H.real(amount, 'UnitDamageTargetBJ'),
            'UnitDamageTargetBJ')
        return dst.alive ~= false
    end
    code.UnitDamagePointLoc = function(_, which_unit, delay, radius, loc, amount, which_attack, which_damage)
        local ls = uloc(loc, 'UnitDamagePointLoc')
        local fn = common 'UnitDamagePoint'
        if fn then
            return fn(ctx, which_unit, delay, radius, ls.x, ls.y, amount, true, false,
                which_attack, which_damage, (C.WEAPON_TYPE_WHOKNOWS or 0))
        end
        -- 简化：立即对半径内所有单位造成伤害（忽略 delay 与友军判定）
        local r = H.real(radius, 'UnitDamagePointLoc')
        local dmg = H.real(amount, 'UnitDamagePointLoc')
        uunit(which_unit, 'UnitDamagePointLoc')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if st.alive ~= false then
                local dx, dy = st.x - ls.x, st.y - ls.y
                if dx * dx + dy * dy <= r * r then
                    local life = unit_state_get(unit, UNIT_STATE_LIFE, 'UnitDamagePointLoc')
                    unit_state_set(unit, UNIT_STATE_LIFE, life - dmg, 'UnitDamagePointLoc')
                end
            end
        end
        return true
    end

    -----------------------------------------------------------------------
    -- 六、物品
    -----------------------------------------------------------------------
    code.CreateItemLoc = function(_, item_id, loc)
        local ls = uloc(loc, 'CreateItemLoc')
        local item = new_item(H.integer(item_id, 'CreateItemLoc'), ls.x, ls.y, 'CreateItemLoc')
        return set_last_created('bj_lastCreatedItem', item)
    end
    code.UnitAddItemByIdSwapped = function(_, item_id, which_hero)
        local st = uunit(which_hero, 'UnitAddItemByIdSwapped')
        local item = new_item(H.integer(item_id, 'UnitAddItemByIdSwapped'), st.x, st.y,
            'UnitAddItemByIdSwapped')
        unit_add_item(which_hero, item, 'UnitAddItemByIdSwapped')
        return set_last_created('bj_lastCreatedItem', item)
    end
    code.UnitAddItemSwapped = function(_, which_item, which_hero)
        return unit_add_item(which_hero, which_item, 'UnitAddItemSwapped') and true or false
    end
    code.UnitRemoveItemSwapped = function(_, which_item, which_hero)
        bjset('bj_lastRemovedItem', which_item)
        unit_remove_item(which_hero, which_item, 'UnitRemoveItemSwapped')
    end
    code.UnitRemoveItemFromSlotSwapped = function(_, item_slot, which_hero)
        local slot0 = H.integer(item_slot, 'UnitRemoveItemFromSlotSwapped') - 1
        local fn = common 'UnitRemoveItemFromSlot'
        local item
        if fn then
            item = fn(ctx, which_hero, slot0)
        else
            local item_in_slot = unit_item_in_slot(which_hero, slot0, 'UnitRemoveItemFromSlotSwapped')
            if item_in_slot ~= nil then
                item = unit_remove_item(which_hero, item_in_slot, 'UnitRemoveItemFromSlotSwapped', slot0)
            end
        end
        bjset('bj_lastRemovedItem', item)
        return item
    end
    code.UnitItemInSlotBJ = function(_, which_unit, item_slot)
        return unit_item_in_slot(which_unit, H.integer(item_slot, 'UnitItemInSlotBJ') - 1,
            'UnitItemInSlotBJ')
    end
    code.GetInventoryIndexOfItemTypeBJ = function(_, which_unit, item_id)
        local type_id = H.integer(item_id, 'GetInventoryIndexOfItemTypeBJ')
        uunit(which_unit, 'GetInventoryIndexOfItemTypeBJ')
        for index = 0, BJ_MAX_INVENTORY - 1 do
            local item = unit_item_in_slot(which_unit, index, 'GetInventoryIndexOfItemTypeBJ')
            if item ~= nil and item_type_id(item, 'GetInventoryIndexOfItemTypeBJ') == type_id then
                return index + 1
            end
        end
        return 0
    end
    code.GetItemOfTypeFromUnitBJ = function(_, which_unit, item_id)
        local index = code.GetInventoryIndexOfItemTypeBJ(_, which_unit, item_id)
        if index == 0 then return nil end
        return unit_item_in_slot(which_unit, index - 1, 'GetItemOfTypeFromUnitBJ')
    end
    code.UnitHasItemOfTypeBJ = function(_, which_unit, item_id)
        return code.GetInventoryIndexOfItemTypeBJ(_, which_unit, item_id) > 0
    end
    code.UnitInventoryCount = function(_, which_unit)
        uunit(which_unit, 'UnitInventoryCount')
        local count = 0
        for index = 0, BJ_MAX_INVENTORY - 1 do
            if unit_item_in_slot(which_unit, index, 'UnitInventoryCount') ~= nil then count = count + 1 end
        end
        return count
    end
    code.UnitInventorySizeBJ = function(_, which_unit)
        local fn = common 'UnitInventorySize'
        if fn then return fn(ctx, which_unit) end
        uunit(which_unit, 'UnitInventorySizeBJ')
        return BJ_MAX_INVENTORY
    end
    code.UnitDropItemPointLoc = function(_, which_unit, which_item, loc)
        local ls = uloc(loc, 'UnitDropItemPointLoc')
        local fn = common 'UnitDropItemPoint'
        if fn then return fn(ctx, which_unit, which_item, ls.x, ls.y) end
        unit_remove_item(which_unit, which_item, 'UnitDropItemPointLoc')
        local st = uitem(which_item, 'UnitDropItemPointLoc')
        st.x, st.y, st.owner = ls.x, ls.y, nil
        return true
    end
    code.UnitDropItemSlotBJ = function(_, which_unit, which_item, slot)
        local slot0 = H.integer(slot, 'UnitDropItemSlotBJ') - 1
        local fn = common 'UnitDropItemSlot'
        if fn then return fn(ctx, which_unit, which_item, slot0) end
        local st = uunit(which_unit, 'UnitDropItemSlotBJ')
        unit_remove_item(which_unit, which_item, 'UnitDropItemSlotBJ')
        local st_item = uitem(which_item, 'UnitDropItemSlotBJ')
        st_item.x, st_item.y, st_item.owner = st.x, st.y, nil
        return true
    end
    code.SetItemPositionLoc = function(_, which_item, loc)
        local ls = uloc(loc, 'SetItemPositionLoc')
        local fn = common 'SetItemPosition'
        if fn then return fn(ctx, which_item, ls.x, ls.y) end
        local st = uitem(which_item, 'SetItemPositionLoc')
        st.x, st.y, st.owner = ls.x, ls.y, nil
    end
    -- 使用物品：本地没有物品效果系统，转发到 common 的 UnitUseItemPoint / UnitUseItemTarget，
    -- 两者都不可用时按“使用失败”返回 false（避免脚本以为物品生效）。
    code.UnitUseItemPointLoc = function(_, which_unit, which_item, loc)
        local ls = uloc(loc, 'UnitUseItemPointLoc')
        local fn = common 'UnitUseItemPoint'
        if fn then return fn(ctx, which_unit, which_item, ls.x, ls.y) end
        uitem(which_item, 'UnitUseItemPointLoc')
        return false
    end
    code.UnitUseItemDestructable = function(_, which_unit, which_item, target)
        local fn = common 'UnitUseItemTarget'
        if fn then return fn(ctx, which_unit, which_item, target) end
        uitem(which_item, 'UnitUseItemDestructable')
        return false
    end
    code.GetItemLoc = function(_, which_item)
        return new_loc(item_x(which_item, 'GetItemLoc'), item_y(which_item, 'GetItemLoc'))
    end
    -- GetItemLifeBJ / SetItemLifeBJ 真实调 Get/SetWidgetLife，参数可以是 item 或 destructable
    code.GetItemLifeBJ = function(_, which_widget)
        local fn = common 'GetWidgetLife'
        if fn then return fn(ctx, which_widget) end
        H.any_handle(ctx, which_widget, 'GetItemLifeBJ')
        local rec = ctx.handle:rec_of(which_widget)
        return (rec and rec.state and (rec.state.hp or rec.state.life) or 0.0)
    end
    code.SetItemLifeBJ = function(_, which_widget, life)
        local value = H.real(life, 'SetItemLifeBJ')
        local fn = common 'SetWidgetLife'
        if fn then return fn(ctx, which_widget, value) end
        H.any_handle(ctx, which_widget, 'SetItemLifeBJ')
        local rec = ctx.handle:rec_of(which_widget)
        if rec and rec.state then
            if rec.state.hp ~= nil then rec.state.hp = value else rec.state.life = value end
        end
    end
    code.SetItemVisibleBJ = function(_, show, which_item)
        local flag = H.boolean(show, 'SetItemVisibleBJ')
        local fn = common 'SetItemVisible'
        if fn then return fn(ctx, which_item, flag) end
        uitem(which_item, 'SetItemVisibleBJ').visible = flag
    end
    code.IsItemHiddenBJ = function(_, which_item)
        local fn = common 'IsItemVisible'
        if fn then return not fn(ctx, which_item) end
        return uitem(which_item, 'IsItemHiddenBJ').visible == false
    end
    code.SetItemInvulnerableBJ = function(_, which_item, flag)
        local value = H.boolean(flag, 'SetItemInvulnerableBJ')
        local fn = common 'SetItemInvulnerable'
        if fn then return fn(ctx, which_item, value) end
        uitem(which_item, 'SetItemInvulnerableBJ').invulnerable = value
    end
    code.SetItemDroppableBJ = function(_, which_item, flag)
        local value = H.boolean(flag, 'SetItemDroppableBJ')
        local fn = common 'SetItemDroppable'
        if fn then return fn(ctx, which_item, value) end
        uitem(which_item, 'SetItemDroppableBJ').droppable = value
    end
    code.SetItemDropOnDeathBJ = function(_, which_item, flag)
        local value = H.boolean(flag, 'SetItemDropOnDeathBJ')
        local fn = common 'SetItemDropOnDeath'
        if fn then return fn(ctx, which_item, value) end
        uitem(which_item, 'SetItemDropOnDeathBJ').drop_on_death = value
    end
    code.SetItemPlayerBJ = function(_, which_item, which_player, change_color)
        local fn = common 'SetItemPlayer'
        if fn then return fn(ctx, which_item, which_player, change_color) end
        local st = uitem(which_item, 'SetItemPlayerBJ')
        st.owner = H.handle(ctx, which_player, 'player', 'SetItemPlayerBJ')
    end
    code.GetLastCreatedItem = function()
        return get_last_created 'bj_lastCreatedItem'
    end
    code.GetLastRemovedItem = function()
        return get_last_created 'bj_lastRemovedItem'
    end

    -----------------------------------------------------------------------
    -- 七、玩家 / 玩家组 / 联盟
    -----------------------------------------------------------------------
    local function player_index(player, where)
        return ctx:player_state(H.handle(ctx, player, 'player', where)).index
    end
    code.GetForceOfPlayer = function(_, which_player)
        local force = new_force()
        force_add(force, which_player, 'GetForceOfPlayer')
        return force
    end
    code.GetPlayersAll = function()
        local force = bjget 'bj_FORCE_ALL_PLAYERS'
        if force == nil or not ctx.handle:is_valid(force) then
            init_blizzard_globals()
            force = bjget 'bj_FORCE_ALL_PLAYERS'
        end
        return force
    end
    code.GetPlayersAllies = function(_, which_player)
        local force = new_force()
        forward('ForceEnumAllies', force, which_player, nil)
        return force
    end
    code.GetPlayersEnemies = function(_, which_player)
        local force = new_force()
        forward('ForceEnumEnemies', force, which_player, nil)
        return force
    end
    code.GetPlayersMatching = function(_, filter)
        local force = new_force()
        forward('ForceEnumPlayers', force, filter)
        if filter ~= nil then forward('DestroyBoolExpr', filter) end
        return force
    end
    code.ForceAddPlayerSimple = function(_, which_player, which_force)
        force_add(which_force, which_player, 'ForceAddPlayerSimple')
    end
    code.ForceRemovePlayerSimple = function(_, which_player, which_force)
        local fn = common 'ForceRemovePlayer'
        if fn then return fn(ctx, which_force, which_player) end
        local st = H.state(ctx, which_force, 'force', 'ForceRemovePlayerSimple')
        local index = player_index(which_player, 'ForceRemovePlayerSimple')
        if not st.set[index] then return end
        st.set[index] = nil
        for i, value in ipairs(st.list) do
            if value == index then
                table.remove(st.list, i)
                return
            end
        end
    end
    code.CountPlayersInForceBJ = function(_, force)
        return #force_players(force, 'CountPlayersInForceBJ')
    end
    -- PlayersAreCoAllied：双方互相开启 ALLIANCE_PASSIVE 才算同盟（真实实现）
    code.PlayersAreCoAllied = function(_, player_a, player_b)
        local a = H.handle(ctx, player_a, 'player', 'PlayersAreCoAllied')
        local b = H.handle(ctx, player_b, 'player', 'PlayersAreCoAllied')
        if ctx.handle:id_of(a) == ctx.handle:id_of(b) then return true end
        local get = common 'GetPlayerAlliance'
        if not get then return false end
        return get(ctx, a, b, ALLIANCE_PASSIVE) and get(ctx, b, a, ALLIANCE_PASSIVE)
    end
    code.SetPlayerAllianceBJ = function(_, source_player, which_alliance_setting, value, other_player)
        local src = H.handle(ctx, source_player, 'player', 'SetPlayerAllianceBJ')
        local other = H.handle(ctx, other_player, 'player', 'SetPlayerAllianceBJ')
        if ctx.handle:id_of(src) == ctx.handle:id_of(other) then return end
        local fn = common 'SetPlayerAlliance'
        if fn then
            return fn(ctx, src, other, H.integer(which_alliance_setting, 'SetPlayerAllianceBJ'),
                H.boolean(value, 'SetPlayerAllianceBJ'))
        end
    end
    local function set_alliance_flag(source_player, other_player, which, value)
        local fn = common 'SetPlayerAlliance'
        if fn then return fn(ctx, source_player, other_player, which, value) end
    end
    code.SetPlayerAllianceStateAllyBJ = function(_, source_player, other_player, flag)
        local src = H.handle(ctx, source_player, 'player', 'SetPlayerAllianceStateAllyBJ')
        local other = H.handle(ctx, other_player, 'player', 'SetPlayerAllianceStateAllyBJ')
        local value = H.boolean(flag, 'SetPlayerAllianceStateAllyBJ')
        set_alliance_flag(src, other, ALLIANCE_PASSIVE, value)
        set_alliance_flag(src, other, ALLIANCE_HELP_REQUEST, value)
        set_alliance_flag(src, other, ALLIANCE_HELP_RESPONSE, value)
        set_alliance_flag(src, other, ALLIANCE_SHARED_XP, value)
        set_alliance_flag(src, other, ALLIANCE_SHARED_SPELLS, value)
    end
    code.SetPlayerAllianceStateVisionBJ = function(_, source_player, other_player, flag)
        set_alliance_flag(H.handle(ctx, source_player, 'player', 'SetPlayerAllianceStateVisionBJ'),
            H.handle(ctx, other_player, 'player', 'SetPlayerAllianceStateVisionBJ'),
            ALLIANCE_SHARED_VISION, H.boolean(flag, 'SetPlayerAllianceStateVisionBJ'))
    end
    code.SetPlayerAllianceStateControlBJ = function(_, source_player, other_player, flag)
        set_alliance_flag(H.handle(ctx, source_player, 'player', 'SetPlayerAllianceStateControlBJ'),
            H.handle(ctx, other_player, 'player', 'SetPlayerAllianceStateControlBJ'),
            ALLIANCE_SHARED_CONTROL, H.boolean(flag, 'SetPlayerAllianceStateControlBJ'))
    end
    code.SetPlayerAllianceStateFullControlBJ = function(_, source_player, other_player, flag)
        set_alliance_flag(H.handle(ctx, source_player, 'player', 'SetPlayerAllianceStateFullControlBJ'),
            H.handle(ctx, other_player, 'player', 'SetPlayerAllianceStateFullControlBJ'),
            ALLIANCE_SHARED_ADVANCED_CONTROL, H.boolean(flag, 'SetPlayerAllianceStateFullControlBJ'))
    end
    -- 联盟状态表：真实 Blizzard.j 的 bj_ALLIANCE_* 组合
    local ALLIANCE_STATE_FLAGS = {}
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_UNALLIED or 0] = { false, false, false, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_UNALLIED_VISION or 1] = { false, true, false, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_ALLIED or 2] = { true, false, false, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_ALLIED_VISION or 3] = { true, true, false, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_ALLIED_UNITS or 4] = { true, true, true, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_ALLIED_ADVUNITS or 5] = { true, true, true, true }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_NEUTRAL or 6] = { false, false, false, false }
    ALLIANCE_STATE_FLAGS[B.bj_ALLIANCE_NEUTRAL_VISION or 7] = { false, true, false, false }
    local function apply_alliance_state(source_player, other_player, alliance_state)
        local src = H.handle(ctx, source_player, 'player', 'SetPlayerAllianceStateBJ')
        local other = H.handle(ctx, other_player, 'player', 'SetPlayerAllianceStateBJ')
        if ctx.handle:id_of(src) == ctx.handle:id_of(other) then return end
        local state = H.integer(alliance_state, 'SetPlayerAllianceStateBJ')
        local flags = ALLIANCE_STATE_FLAGS[state]
        if not flags then return end
        code.SetPlayerAllianceStateAllyBJ(_, src, other, flags[1])
        code.SetPlayerAllianceStateVisionBJ(_, src, other, flags[2])
        code.SetPlayerAllianceStateControlBJ(_, src, other, flags[3])
        code.SetPlayerAllianceStateFullControlBJ(_, src, other, flags[4])
        -- 中立关系额外开启 PASSIVE（真实 Blizzard.j 的行为）
        if state == (B.bj_ALLIANCE_NEUTRAL or 6) or state == (B.bj_ALLIANCE_NEUTRAL_VISION or 7) then
            set_alliance_flag(src, other, ALLIANCE_PASSIVE, true)
        end
    end
    code.SetPlayerAllianceStateBJ = function(_, source_player, other_player, alliance_state)
        apply_alliance_state(source_player, other_player, alliance_state)
    end
    -- 真实实现遍历全部 16 个玩家槽位（而不是 force 成员），这里保持一致
    code.SetForceAllianceStateBJ = function(_, source_force, target_force, alliance_state)
        H.any_handle(ctx, source_force, 'SetForceAllianceStateBJ')
        H.any_handle(ctx, target_force, 'SetForceAllianceStateBJ')
        for source_index = 0, 15 do
            for target_index = 0, 15 do
                apply_alliance_state(ctx:player(source_index), ctx:player(target_index), alliance_state)
            end
        end
    end
    code.ShareEverythingWithTeam = function(_, which_player)
        local src = H.handle(ctx, which_player, 'player', 'ShareEverythingWithTeam')
        for index = 0, 11 do
            local other = ctx:player(index)
            if ctx.handle:id_of(other) ~= ctx.handle:id_of(src)
                and code.PlayersAreCoAllied(_, src, other) then
                set_alliance_flag(src, other, ALLIANCE_SHARED_VISION, true)
                set_alliance_flag(src, other, ALLIANCE_SHARED_CONTROL, true)
                set_alliance_flag(other, src, ALLIANCE_SHARED_CONTROL, true)
                set_alliance_flag(src, other, ALLIANCE_SHARED_ADVANCED_CONTROL, true)
            end
        end
    end
    code.IsPlayerSlotState = function(_, which_player, which_state)
        local fn = common 'GetPlayerSlotState'
        if fn then
            return fn(ctx, which_player) == H.integer(which_state, 'IsPlayerSlotState')
        end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'IsPlayerSlotState'))
        return (st and st.slot_state or 0) == H.integer(which_state, 'IsPlayerSlotState')
    end

    -- 玩家状态：优先 common Get/SetPlayerState，退化到本地玩家状态字段
    local PLAYER_STATE_FIELDS = {
        [PS_RESOURCE_GOLD] = 'gold',
        [PS_RESOURCE_LUMBER] = 'lumber',
        [C.PLAYER_STATE_RESOURCE_HERO_TOKENS or 3] = 'hero_tokens',
        [C.PLAYER_STATE_RESOURCE_FOOD_CAP or 4] = 'food_cap',
        [C.PLAYER_STATE_RESOURCE_FOOD_USED or 5] = 'food_used',
        [C.PLAYER_STATE_FOOD_CAP_CEILING or 6] = 'food_cap_ceiling',
        [C.PLAYER_STATE_GIVES_BOUNTY or 7] = 'gives_bounty',
        [C.PLAYER_STATE_ALLIED_VICTORY or 8] = 'allied_victory',
        [C.PLAYER_STATE_PLACED or 9] = 'placed',
        [C.PLAYER_STATE_OBSERVER_ON_DEATH or 10] = 'observer_on_death',
        [C.PLAYER_STATE_OBSERVER or 11] = 'observer',
        [C.PLAYER_STATE_UNFOLLOWABLE or 12] = 'unfollowable',
        [C.PLAYER_STATE_GOLD_UPKEEP_RATE or 13] = 'gold_upkeep_rate',
        [C.PLAYER_STATE_LUMBER_UPKEEP_RATE or 14] = 'lumber_upkeep_rate',
        [PS_GOLD_GATHERED] = 'gold_gathered',
        [PS_LUMBER_GATHERED] = 'lumber_gathered',
    }
    local function get_player_state(which_player, which_state, where)
        local fn = common 'GetPlayerState'
        if fn then return fn(ctx, which_player, which_state) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', where))
        local field = PLAYER_STATE_FIELDS[which_state]
        if field then return st[field] or 0 end
        st.player_states = st.player_states or {}
        return st.player_states[which_state] or 0
    end
    local function set_player_state(which_player, which_state, value, where)
        local fn = common 'SetPlayerState'
        if fn then return fn(ctx, which_player, which_state, value) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', where))
        local field = PLAYER_STATE_FIELDS[which_state]
        if field then
            st[field] = value
            return
        end
        st.player_states = st.player_states or {}
        st.player_states[which_state] = value
    end
    local function adjust_player_state_simple(which_player, which_state, delta, where)
        set_player_state(which_player, which_state, get_player_state(which_player, which_state, where) + delta, where)
    end
    local function adjust_player_state(which_player, which_state, delta, where)
        -- 真实实现：增加金币/木材时会顺带更新“已采集”统计
        if delta > 0 then
            if which_state == PS_RESOURCE_GOLD then
                adjust_player_state_simple(which_player, PS_GOLD_GATHERED, delta, where)
            elseif which_state == PS_RESOURCE_LUMBER then
                adjust_player_state_simple(which_player, PS_LUMBER_GATHERED, delta, where)
            end
        end
        adjust_player_state_simple(which_player, which_state, delta, where)
    end
    code.AdjustPlayerStateSimpleBJ = function(_, which_player, which_player_state, delta)
        adjust_player_state_simple(which_player, H.integer(which_player_state, 'AdjustPlayerStateSimpleBJ'),
            H.integer(delta, 'AdjustPlayerStateSimpleBJ'), 'AdjustPlayerStateSimpleBJ')
    end
    code.AdjustPlayerStateBJ = function(_, delta, which_player, which_player_state)
        adjust_player_state(which_player, H.integer(which_player_state, 'AdjustPlayerStateBJ'),
            H.integer(delta, 'AdjustPlayerStateBJ'), 'AdjustPlayerStateBJ')
    end
    code.SetPlayerStateBJ = function(_, which_player, which_player_state, value)
        local state = H.integer(which_player_state, 'SetPlayerStateBJ')
        local old = get_player_state(which_player, state, 'SetPlayerStateBJ')
        adjust_player_state(which_player, state, H.integer(value, 'SetPlayerStateBJ') - old, 'SetPlayerStateBJ')
    end
    code.SetPlayerFlagBJ = function(_, which_player_flag, flag, which_player)
        set_player_state(which_player, H.integer(which_player_flag, 'SetPlayerFlagBJ'),
            H.boolean(flag, 'SetPlayerFlagBJ') and 1 or 0, 'SetPlayerFlagBJ')
    end
    code.IsPlayerFlagSetBJ = function(_, which_player_flag, which_player)
        return get_player_state(which_player, H.integer(which_player_flag, 'IsPlayerFlagSetBJ'),
            'IsPlayerFlagSetBJ') == 1
    end
    code.SetPlayerHandicapBJ = function(_, which_player, handicap_percent)
        local value = H.real(handicap_percent, 'SetPlayerHandicapBJ') * 0.01
        local fn = common 'SetPlayerHandicap'
        if fn then return fn(ctx, which_player, value) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'SetPlayerHandicapBJ'))
        st.handicap = value
    end
    code.GetPlayerHandicapBJ = function(_, which_player)
        local fn = common 'GetPlayerHandicap'
        if fn then return fn(ctx, which_player) * 100.0 end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'GetPlayerHandicapBJ'))
        return (st and st.handicap or 1.0) * 100.0
    end
    code.SetPlayerHandicapXPBJ = function(_, which_player, handicap_percent)
        local value = H.real(handicap_percent, 'SetPlayerHandicapXPBJ') * 0.01
        local fn = common 'SetPlayerHandicapXP'
        if fn then return fn(ctx, which_player, value) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'SetPlayerHandicapXPBJ'))
        st.handicap_xp = value
    end
    code.GetPlayerHandicapXPBJ = function(_, which_player)
        local fn = common 'GetPlayerHandicapXP'
        if fn then return fn(ctx, which_player) * 100.0 end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'GetPlayerHandicapXPBJ'))
        return (st and st.handicap_xp or 1.0) * 100.0
    end
    -- changeExisting 需要改已有单位颜色；本地单位为简单代理，忽略该细节
    code.SetPlayerColorBJ = function(_, which_player, color, change_existing)
        local fn = common 'SetPlayerColor'
        if fn then fn(ctx, which_player, color) end
    end
    code.GetPlayerTechCountSimple = function(_, techid, which_player)
        local fn = common 'GetPlayerTechCount'
        if fn then return fn(ctx, which_player, techid, true) end
        return 0
    end
    code.GetPlayerTechMaxAllowedSwap = function(_, techid, which_player)
        local fn = common 'GetPlayerTechMaxAllowed'
        if fn then return fn(ctx, which_player, techid) end
        return 0
    end
    code.SetPlayerTechMaxAllowedSwap = function(_, techid, maximum, which_player)
        local fn = common 'SetPlayerTechMaxAllowed'
        if fn then return fn(ctx, which_player, techid, maximum) end
    end
    code.SetPlayerTechResearchedSwap = function(_, techid, levels, which_player)
        local fn = common 'SetPlayerTechResearched'
        if fn then return fn(ctx, which_player, techid, levels) end
    end
    code.SetPlayerAbilityAvailableBJ = function(_, avail, abilid, which_player)
        local fn = common 'SetPlayerAbilityAvailable'
        if fn then return fn(ctx, which_player, abilid, avail) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'SetPlayerAbilityAvailableBJ'))
        st.ability_available = st.ability_available or {}
        st.ability_available[H.integer(abilid, 'SetPlayerAbilityAvailableBJ')] =
            H.boolean(avail, 'SetPlayerAbilityAvailableBJ')
    end
    code.SetPlayerUnitAvailableBJ = function(_, unit_id, allowed, which_player)
        local maximum = H.boolean(allowed, 'SetPlayerUnitAvailableBJ') and -1 or 0
        local fn = common 'SetPlayerTechMaxAllowed'
        if fn then return fn(ctx, which_player, H.integer(unit_id, 'SetPlayerUnitAvailableBJ'), maximum) end
    end
    code.SetPlayerOnScoreScreenBJ = function(_, flag, which_player)
        local fn = common 'SetPlayerOnScoreScreen'
        if fn then return fn(ctx, which_player, flag) end
        local st = ctx:player_state(H.handle(ctx, which_player, 'player', 'SetPlayerOnScoreScreenBJ'))
        st.on_score_screen = H.boolean(flag, 'SetPlayerOnScoreScreenBJ')
    end
    code.UnitShareVisionBJ = function(_, share, which_unit, which_player)
        local flag = H.boolean(share, 'UnitShareVisionBJ')
        local fn = common 'UnitShareVision'
        if fn then return fn(ctx, which_unit, which_player, flag) end
        local st = uunit(which_unit, 'UnitShareVisionBJ')
        st.shared_vision = st.shared_vision or {}
        st.shared_vision[ctx.handle:id_of(H.handle(ctx, which_player, 'player', 'UnitShareVisionBJ'))] = flag
    end

    -----------------------------------------------------------------------
    -- 八、任务 / 失败条件
    -----------------------------------------------------------------------
    local function quest_store(quest, common_name, field, value, where)
        local fn = common(common_name)
        if fn then return fn(ctx, quest, value) end
        local st = H.state(ctx, quest, 'quest', where)
        st[field] = value
    end
    local function quest_item_store(quest_item, common_name, field, value, where)
        local fn = common(common_name)
        if fn then return fn(ctx, quest_item, value) end
        local st = H.state(ctx, quest_item, 'questitem', where)
        st[field] = value
    end
    code.CreateQuestBJ = function(_, quest_type, title, description, icon_path)
        local kind = H.integer(quest_type, 'CreateQuestBJ')
        local quest_title = H.string(title, 'CreateQuestBJ')
        local quest_desc = H.string(description, 'CreateQuestBJ')
        local icon = H.string(icon_path, 'CreateQuestBJ')
        local required = kind == (B.bj_QUESTTYPE_REQ_DISCOVERED or 0)
            or kind == (B.bj_QUESTTYPE_REQ_UNDISCOVERED or 1)
        local discovered = kind == (B.bj_QUESTTYPE_REQ_DISCOVERED or 0)
            or kind == (B.bj_QUESTTYPE_OPT_DISCOVERED or 2)
        local quest
        local create = common 'CreateQuest'
        if create then
            quest = create(ctx)
        else
            quest = ctx.handle:create('quest', {
                title = '',
                description = '',
                icon_path = '',
                required = false,
                discovered = false,
                completed = false,
                failed = false,
                enabled = true,
                items = {},
            })
        end
        quest_store(quest, 'QuestSetTitle', 'title', quest_title, 'CreateQuestBJ')
        quest_store(quest, 'QuestSetDescription', 'description', quest_desc, 'CreateQuestBJ')
        quest_store(quest, 'QuestSetIconPath', 'icon_path', icon, 'CreateQuestBJ')
        quest_store(quest, 'QuestSetRequired', 'required', required, 'CreateQuestBJ')
        quest_store(quest, 'QuestSetDiscovered', 'discovered', discovered, 'CreateQuestBJ')
        quest_store(quest, 'QuestSetCompleted', 'completed', false, 'CreateQuestBJ')
        return set_last_created('bj_lastCreatedQuest', quest)
    end
    code.CreateQuestItemBJ = function(_, which_quest, description)
        local text = H.string(description, 'CreateQuestItemBJ')
        local create = common 'QuestCreateItem'
        local quest_item
        if create then
            quest_item = create(ctx, which_quest)
        else
            quest_item = ctx.handle:create('questitem', { description = '', completed = false })
            local st = H.state(ctx, which_quest, 'quest', 'CreateQuestItemBJ')
            st.items = st.items or {}
            st.items[#st.items + 1] = quest_item
        end
        quest_item_store(quest_item, 'QuestItemSetDescription', 'description', text, 'CreateQuestItemBJ')
        quest_item_store(quest_item, 'QuestItemSetCompleted', 'completed', false, 'CreateQuestItemBJ')
        return set_last_created('bj_lastCreatedQuestItem', quest_item)
    end
    code.QuestSetTitleBJ = function(_, which_quest, title)
        quest_store(which_quest, 'QuestSetTitle', 'title', H.string(title, 'QuestSetTitleBJ'), 'QuestSetTitleBJ')
    end
    code.QuestSetDescriptionBJ = function(_, which_quest, description)
        quest_store(which_quest, 'QuestSetDescription', 'description',
            H.string(description, 'QuestSetDescriptionBJ'), 'QuestSetDescriptionBJ')
    end
    code.QuestSetDiscoveredBJ = function(_, which_quest, discovered)
        quest_store(which_quest, 'QuestSetDiscovered', 'discovered',
            H.boolean(discovered, 'QuestSetDiscoveredBJ'), 'QuestSetDiscoveredBJ')
    end
    code.QuestSetCompletedBJ = function(_, which_quest, completed)
        quest_store(which_quest, 'QuestSetCompleted', 'completed',
            H.boolean(completed, 'QuestSetCompletedBJ'), 'QuestSetCompletedBJ')
    end
    code.QuestSetFailedBJ = function(_, which_quest, failed)
        quest_store(which_quest, 'QuestSetFailed', 'failed', H.boolean(failed, 'QuestSetFailedBJ'),
            'QuestSetFailedBJ')
    end
    code.QuestSetEnabledBJ = function(_, enabled, which_quest)
        quest_store(which_quest, 'QuestSetEnabled', 'enabled', H.boolean(enabled, 'QuestSetEnabledBJ'),
            'QuestSetEnabledBJ')
    end
    code.QuestItemSetDescriptionBJ = function(_, which_quest_item, description)
        quest_item_store(which_quest_item, 'QuestItemSetDescription', 'description',
            H.string(description, 'QuestItemSetDescriptionBJ'), 'QuestItemSetDescriptionBJ')
    end
    code.QuestItemSetCompletedBJ = function(_, which_quest_item, completed)
        quest_item_store(which_quest_item, 'QuestItemSetCompleted', 'completed',
            H.boolean(completed, 'QuestItemSetCompletedBJ'), 'QuestItemSetCompletedBJ')
    end
    -- QuestMessageBJ：真实实现发出提示音并闪烁任务按钮；本地没有 UI/声音，
    -- 只把文本记录为消息（kind 里带消息类型，方便测试断言）。
    code.QuestMessageBJ = function(_, force, message_type, message)
        local kind = H.integer(message_type, 'QuestMessageBJ')
        local text = H.string(message, 'QuestMessageBJ')
        for _, player in ipairs(force_players(force, 'QuestMessageBJ')) do
            ctx:message('quest', player, text, { message_type = kind })
        end
    end
    code.FlashQuestDialogButtonBJ = function()
        ctx:message('quest', nil, 'FlashQuestDialogButton')
    end
    code.DestroyQuestBJ = function(_, which_quest)
        local fn = common 'DestroyQuest'
        if fn then return fn(ctx, which_quest) end
        local st = H.state(ctx, which_quest, 'quest', 'DestroyQuestBJ')
        for _, quest_item in ipairs(st.items or {}) do
            if ctx.handle:is_valid(quest_item) then
                ctx.handle:destroy(quest_item, 'DestroyQuestBJ')
            end
        end
        ctx.handle:destroy(which_quest, 'DestroyQuestBJ')
    end
    code.CreateDefeatConditionBJ = function(_, description)
        local text = H.string(description, 'CreateDefeatConditionBJ')
        local create = common 'CreateDefeatCondition'
        local condition
        if create then
            condition = create(ctx)
        else
            condition = ctx.handle:create('defeatcondition', { description = '' })
        end
        local fn = common 'DefeatConditionSetDescription'
        if fn then
            fn(ctx, condition, text)
        else
            H.state(ctx, condition, 'defeatcondition', 'CreateDefeatConditionBJ').description = text
        end
        return set_last_created('bj_lastCreatedDefeatCondition', condition)
    end
    code.DefeatConditionSetDescriptionBJ = function(_, which_condition, description)
        local text = H.string(description, 'DefeatConditionSetDescriptionBJ')
        local fn = common 'DefeatConditionSetDescription'
        if fn then return fn(ctx, which_condition, text) end
        H.state(ctx, which_condition, 'defeatcondition', 'DefeatConditionSetDescriptionBJ').description = text
    end
    code.DestroyDefeatConditionBJ = function(_, which_condition)
        local fn = common 'DestroyDefeatCondition'
        if fn then return fn(ctx, which_condition) end
        H.state(ctx, which_condition, 'defeatcondition', 'DestroyDefeatConditionBJ')
        ctx.handle:destroy(which_condition, 'DestroyDefeatConditionBJ')
    end
    code.GetLastCreatedQuestBJ = function()
        return get_last_created 'bj_lastCreatedQuest'
    end
    code.GetLastCreatedQuestItemBJ = function()
        return get_last_created 'bj_lastCreatedQuestItem'
    end
    code.GetLastCreatedDefeatConditionBJ = function()
        return get_last_created 'bj_lastCreatedDefeatCondition'
    end

    -----------------------------------------------------------------------
    -- 九、触发器 / 计时器包装
    -----------------------------------------------------------------------
    code.TriggerRegisterTimerEventPeriodic = function(_, trig, timeout)
        local fn = common 'TriggerRegisterTimerEvent'
        if fn then return fn(ctx, trig, H.real(timeout, 'TriggerRegisterTimerEventPeriodic'), true) end
    end
    code.TriggerRegisterTimerEventSingle = function(_, trig, timeout)
        local fn = common 'TriggerRegisterTimerEvent'
        if fn then return fn(ctx, trig, H.real(timeout, 'TriggerRegisterTimerEventSingle'), false) end
    end
    code.TriggerRegisterTimerExpireEventBJ = function(_, trig, timer)
        local fn = common 'TriggerRegisterTimerExpireEvent'
        if fn then return fn(ctx, trig, timer) end
    end
    code.TriggerRegisterPlayerUnitEventSimple = function(_, trig, which_player, which_event)
        local fn = common 'TriggerRegisterPlayerUnitEvent'
        if fn then
            return fn(ctx, trig, which_player, H.integer(which_event, 'TriggerRegisterPlayerUnitEventSimple'), nil)
        end
    end
    code.TriggerRegisterAnyUnitEventBJ = function(_, trig, which_event)
        local fn = common 'TriggerRegisterPlayerUnitEvent'
        if not fn then return end
        H.state(ctx, trig, 'trigger', 'TriggerRegisterAnyUnitEventBJ')
        local event = H.integer(which_event, 'TriggerRegisterAnyUnitEventBJ')
        for index = 0, 15 do
            fn(ctx, trig, ctx:player(index), event, nil)
        end
    end
    code.TriggerRegisterPlayerSelectionEventBJ = function(_, trig, which_player, selected)
        local fn = common 'TriggerRegisterPlayerUnitEvent'
        if not fn then return end
        local event = H.boolean(selected, 'TriggerRegisterPlayerSelectionEventBJ')
            and EVENT_PLAYER_UNIT_SELECTED or EVENT_PLAYER_UNIT_DESELECTED
        return fn(ctx, trig, which_player, event, nil)
    end
    code.TriggerRegisterPlayerEventVictory = function(_, trig, which_player)
        local fn = common 'TriggerRegisterPlayerEvent'
        if fn then return fn(ctx, trig, which_player, EVENT_PLAYER_VICTORY) end
    end
    code.TriggerRegisterPlayerEventDefeat = function(_, trig, which_player)
        local fn = common 'TriggerRegisterPlayerEvent'
        if fn then return fn(ctx, trig, which_player, EVENT_PLAYER_DEFEAT) end
    end
    code.TriggerRegisterPlayerEventLeave = function(_, trig, which_player)
        local fn = common 'TriggerRegisterPlayerEvent'
        if fn then return fn(ctx, trig, which_player, EVENT_PLAYER_LEAVE) end
    end
    code.TriggerRegisterPlayerEventEndCinematic = function(_, trig, which_player)
        local fn = common 'TriggerRegisterPlayerEvent'
        if fn then return fn(ctx, trig, which_player, EVENT_PLAYER_END_CINEMATIC) end
    end
    code.TriggerRegisterPlayerEventAllianceChanged = function(_, trig, which_player)
        local fn = common 'TriggerRegisterPlayerEvent'
        if fn then return fn(ctx, trig, which_player, EVENT_PLAYER_ALLIANCE_CHANGED) end
    end
    code.TriggerRegisterEnterRegionSimple = function(_, trig, which_region)
        local fn = common 'TriggerRegisterEnterRegion'
        if fn then return fn(ctx, trig, which_region, nil) end
        H.state(ctx, which_region, 'region', 'TriggerRegisterEnterRegionSimple')
    end
    code.TriggerRegisterLeaveRegionSimple = function(_, trig, which_region)
        local fn = common 'TriggerRegisterLeaveRegion'
        if fn then return fn(ctx, trig, which_region, nil) end
        H.state(ctx, which_region, 'region', 'TriggerRegisterLeaveRegionSimple')
    end
    -- 矩形版本会临时创建 region（真实 Blizzard.j 同样创建且不回收，属于其已知泄漏）
    code.TriggerRegisterEnterRectSimple = function(_, trig, rect)
        H.state(ctx, rect, 'rect', 'TriggerRegisterEnterRectSimple')
        local create = common 'CreateRegion'
        local region = create and create(ctx) or ctx.handle:create('region', { rects = {}, cells = {} })
        forward('RegionAddRect', region, rect)
        local fn = common 'TriggerRegisterEnterRegion'
        if fn then return fn(ctx, trig, region, nil) end
    end
    code.TriggerRegisterLeaveRectSimple = function(_, trig, rect)
        H.state(ctx, rect, 'rect', 'TriggerRegisterLeaveRectSimple')
        local create = common 'CreateRegion'
        local region = create and create(ctx) or ctx.handle:create('region', { rects = {}, cells = {} })
        forward('RegionAddRect', region, rect)
        local fn = common 'TriggerRegisterLeaveRegion'
        if fn then return fn(ctx, trig, region, nil) end
    end
    code.TriggerRegisterUnitLifeEvent = function(_, trig, which_unit, opcode, limitval)
        local fn = common 'TriggerRegisterUnitStateEvent'
        if fn then
            return fn(ctx, trig, which_unit, UNIT_STATE_LIFE, H.integer(opcode, 'TriggerRegisterUnitLifeEvent'),
                H.real(limitval, 'TriggerRegisterUnitLifeEvent'))
        end
    end
    code.TriggerRegisterUnitManaEvent = function(_, trig, which_unit, opcode, limitval)
        local fn = common 'TriggerRegisterUnitStateEvent'
        if fn then
            return fn(ctx, trig, which_unit, UNIT_STATE_MANA, H.integer(opcode, 'TriggerRegisterUnitManaEvent'),
                H.real(limitval, 'TriggerRegisterUnitManaEvent'))
        end
    end
    code.TriggerRegisterGameSavedEventBJ = function(_, trig)
        local fn = common 'TriggerRegisterGameEvent'
        if fn then return fn(ctx, trig, EVENT_GAME_SAVE) end
    end
    code.TriggerRegisterGameLoadedEventBJ = function(_, trig)
        local fn = common 'TriggerRegisterGameEvent'
        if fn then return fn(ctx, trig, EVENT_GAME_LOADED) end
    end
    code.ConditionalTriggerExecute = function(_, trig)
        local evaluate = common 'TriggerEvaluate'
        if evaluate and evaluate(ctx, trig) then
            forward('TriggerExecute', trig)
        end
    end
    code.TriggerExecuteBJ = function(_, trig, check_conditions)
        if H.boolean(check_conditions, 'TriggerExecuteBJ') then
            local evaluate = common 'TriggerEvaluate'
            if evaluate and not evaluate(ctx, trig) then return false end
        end
        forward('TriggerExecute', trig)
        return true
    end
    code.CreateTimerBJ = function(_, periodic, timeout)
        local timer = forward 'CreateTimer'
        if not timer then
            timer = ctx.handle:create('timer', {
                timeout = 0.0, periodic = false, running = false, paused = false, generation = 0,
            })
        end
        bjset('bj_lastStartedTimer', timer)
        forward('TimerStart', timer, H.real(timeout, 'CreateTimerBJ'),
            H.boolean(periodic, 'CreateTimerBJ'), nil)
        return timer
    end
    code.StartTimerBJ = function(_, timer, periodic, timeout)
        bjset('bj_lastStartedTimer', timer)
        forward('TimerStart', timer, H.real(timeout, 'StartTimerBJ'), H.boolean(periodic, 'StartTimerBJ'), nil)
        return timer
    end
    code.DestroyTimerBJ = function(_, which_timer)
        local fn = common 'DestroyTimer'
        if fn then return fn(ctx, which_timer) end
        if ctx.handle:is_valid(which_timer) then ctx.handle:destroy(which_timer, 'DestroyTimerBJ') end
    end
    code.PauseTimerBJ = function(_, pause, which_timer)
        if H.boolean(pause, 'PauseTimerBJ') then
            forward('PauseTimer', which_timer)
        else
            forward('ResumeTimer', which_timer)
        end
    end
    code.GetLastCreatedTimerBJ = function()
        return get_last_created 'bj_lastStartedTimer'
    end

    -----------------------------------------------------------------------
    -- 十、特效 / 闪电 / 可破坏物
    -----------------------------------------------------------------------
    code.AddSpecialEffectLocBJ = function(_, where, model_name)
        local model = H.string(model_name, 'AddSpecialEffectLocBJ')
        local fn = common 'AddSpecialEffectLoc'
        local effect
        if fn then
            effect = fn(ctx, model, where)
        else
            local ls = uloc(where, 'AddSpecialEffectLocBJ')
            effect = ctx.handle:create('effect', {
                model = model, x = ls.x, y = ls.y, z = ls.z or 0.0, target = nil, attach = '',
            })
        end
        return set_last_created('bj_lastCreatedEffect', effect)
    end
    code.AddSpecialEffectTargetUnitBJ = function(_, attach_point_name, target_widget, model_name)
        local attach = H.string(attach_point_name, 'AddSpecialEffectTargetUnitBJ')
        local model = H.string(model_name, 'AddSpecialEffectTargetUnitBJ')
        H.any_handle(ctx, target_widget, 'AddSpecialEffectTargetUnitBJ')
        local fn = common 'AddSpecialEffectTarget'
        local effect
        if fn then
            effect = fn(ctx, model, target_widget, attach)
        else
            effect = ctx.handle:create('effect', {
                model = model, x = 0.0, y = 0.0, z = 0.0, target = target_widget, attach = attach,
            })
        end
        return set_last_created('bj_lastCreatedEffect', effect)
    end
    code.DestroyEffectBJ = function(_, which_effect)
        if which_effect == nil then return end
        local fn = common 'DestroyEffect'
        if fn then return fn(ctx, which_effect) end
        if ctx.handle:is_valid(which_effect) then
            ctx.handle:destroy(which_effect, 'DestroyEffectBJ')
        end
    end
    code.GetLastCreatedEffectBJ = function()
        return get_last_created 'bj_lastCreatedEffect'
    end

    code.AddLightningLoc = function(_, code_name, where_1, where_2)
        local name = H.string(code_name, 'AddLightningLoc')
        local a, b = uloc(where_1, 'AddLightningLoc'), uloc(where_2, 'AddLightningLoc')
        local fn = common 'AddLightningEx'
        local bolt
        if fn then
            bolt = fn(ctx, name, true, a.x, a.y, a.z or 0.0, b.x, b.y, b.z or 0.0)
        else
            bolt = ctx.handle:create('lightning', {
                code = name,
                x1 = a.x,
                y1 = a.y,
                z1 = a.z or 0.0,
                x2 = b.x,
                y2 = b.y,
                z2 = b.z or 0.0,
                r = 1.0,
                g = 1.0,
                b = 1.0,
                a = 1.0,
            })
        end
        return set_last_created('bj_lastCreatedLightning', bolt)
    end
    code.DestroyLightningBJ = function(_, which_bolt)
        local fn = common 'DestroyLightning'
        if fn then return fn(ctx, which_bolt) end
        if which_bolt ~= nil and ctx.handle:is_valid(which_bolt) then
            ctx.handle:destroy(which_bolt, 'DestroyLightningBJ')
        end
        return true
    end
    code.GetLastCreatedLightningBJ = function()
        return get_last_created 'bj_lastCreatedLightning'
    end

    code.CreateDestructableLoc = function(_, object_id, loc, facing, scale, variation)
        local ls = uloc(loc, 'CreateDestructableLoc')
        local objectid = H.integer(object_id, 'CreateDestructableLoc')
        local face = H.real(facing, 'CreateDestructableLoc', 0.0)
        local sc = H.real(scale, 'CreateDestructableLoc', 1.0)
        local var = H.integer(variation, 'CreateDestructableLoc', 0)
        local fn = common 'CreateDestructable'
        local dest
        if fn then
            dest = fn(ctx, objectid, ls.x, ls.y, face, sc, var)
        else
            dest = ctx.handle:create('destructable', {
                type_id = objectid,
                x = ls.x,
                y = ls.y,
                facing = face,
                scale = sc,
                variation = var,
                hp = 100.0,
                max_hp = 100.0,
                alive = true,
                invulnerable = false,
                visible = true,
                animation = 'stand',
            })
        end
        return set_last_created('bj_lastCreatedDestructable', dest)
    end
    code.CreateDeadDestructableLocBJ = function(_, object_id, loc, facing, scale, variation)
        local ls = uloc(loc, 'CreateDeadDestructableLocBJ')
        local objectid = H.integer(object_id, 'CreateDeadDestructableLocBJ')
        local face = H.real(facing, 'CreateDeadDestructableLocBJ', 0.0)
        local sc = H.real(scale, 'CreateDeadDestructableLocBJ', 1.0)
        local var = H.integer(variation, 'CreateDeadDestructableLocBJ', 0)
        local fn = common 'CreateDeadDestructable'
        local dest
        if fn then
            dest = fn(ctx, objectid, ls.x, ls.y, face, sc, var)
        else
            dest = ctx.handle:create('destructable', {
                type_id = objectid,
                x = ls.x,
                y = ls.y,
                facing = face,
                scale = sc,
                variation = var,
                hp = 0.0,
                max_hp = 100.0,
                alive = false,
                invulnerable = false,
                visible = true,
                animation = 'stand',
            })
        end
        return set_last_created('bj_lastCreatedDestructable', dest)
    end
    code.GetDestructableLoc = function(_, which_destructable)
        local rec = ctx.handle:rec_of(H.any_handle(ctx, which_destructable, 'GetDestructableLoc'))
        local st = rec.state
        local get_x = common 'GetDestructableX'
        local get_y = common 'GetDestructableY'
        local x = get_x and get_x(ctx, which_destructable) or st.x
        local y = get_y and get_y(ctx, which_destructable) or st.y
        return new_loc(x, y)
    end
    code.IsDestructableAliveBJ = function(_, which_destructable)
        local fn = common 'GetDestructableLife'
        if fn then return fn(ctx, which_destructable) > 0.0 end
        local rec = ctx.handle:rec_of(H.any_handle(ctx, which_destructable, 'IsDestructableAliveBJ'))
        local st = rec.state
        return st.alive ~= false and (st.hp or 0.0) > 0.0
    end
    code.IsDestructableDeadBJ = function(_, which_destructable)
        return not code.IsDestructableAliveBJ(_, which_destructable)
    end
    code.SetDestructableAnimationBJ = function(_, which_destructable, which_animation)
        local fn = common 'SetDestructableAnimation'
        if fn then return fn(ctx, which_destructable, which_animation) end
        local rec = ctx.handle:rec_of(H.any_handle(ctx, which_destructable, 'SetDestructableAnimationBJ'))
        rec.state.animation = H.string(which_animation, 'SetDestructableAnimationBJ')
    end
    code.GetLastCreatedDestructable = function()
        return get_last_created 'bj_lastCreatedDestructable'
    end

    -----------------------------------------------------------------------
    -- 十一、文字标签（texttag）
    -----------------------------------------------------------------------
    local function texttag_state(tag, where)
        return H.state(ctx, tag, 'texttag', where)
    end
    -- TextTag 系列：优先 common 实现；没有时写本地 texttag 句柄状态
    code.CreateTextTagLocBJ = function(_, s, loc, z_offset, size, red, green, blue, transparency)
        local text = H.string(s, 'CreateTextTagLocBJ')
        local ls = uloc(loc, 'CreateTextTagLocBJ')
        local tag = forward 'CreateTextTag'
        if not tag then
            tag = ctx.handle:create('texttag', {
                text = '',
                height = 0.0,
                x = ls.x,
                y = ls.y,
                z_offset = 0.0,
                color = { 255, 255, 255, 255 },
                velocity = { 0.0, 0.0 },
                lifespan = 0.0,
                fadepoint = 0.0,
                age = 0.0,
                permanent = false,
                suspended = false,
                visible = true,
                unit = nil,
            })
        end
        bjset('bj_lastCreatedTextTag', tag)
        code.SetTextTagTextBJ(_, tag, text, size)
        code.SetTextTagPosBJ(_, tag, loc, z_offset)
        code.SetTextTagColorBJ(_, tag, red, green, blue, transparency)
        return tag
    end
    code.CreateTextTagUnitBJ = function(_, s, which_unit, z_offset, size, red, green, blue, transparency)
        local text = H.string(s, 'CreateTextTagUnitBJ')
        local st = uunit(which_unit, 'CreateTextTagUnitBJ')
        local tag = forward 'CreateTextTag'
        if not tag then
            tag = ctx.handle:create('texttag', {
                text = '',
                height = 0.0,
                x = st.x,
                y = st.y,
                z_offset = 0.0,
                color = { 255, 255, 255, 255 },
                velocity = { 0.0, 0.0 },
                lifespan = 0.0,
                fadepoint = 0.0,
                age = 0.0,
                permanent = false,
                suspended = false,
                visible = true,
                unit = which_unit,
            })
        end
        bjset('bj_lastCreatedTextTag', tag)
        code.SetTextTagTextBJ(_, tag, text, size)
        code.SetTextTagPosUnitBJ(_, tag, which_unit, z_offset)
        code.SetTextTagColorBJ(_, tag, red, green, blue, transparency)
        return tag
    end
    code.SetTextTagTextBJ = function(_, tag, s, size)
        local text = H.string(s, 'SetTextTagTextBJ')
        local height = code.TextTagSize2Height(_, size)
        local fn = common 'SetTextTagText'
        if fn then return fn(ctx, tag, text, height) end
        local st = texttag_state(tag, 'SetTextTagTextBJ')
        st.text, st.height = text, height
    end
    code.SetTextTagPosBJ = function(_, tag, loc, z_offset)
        local ls = uloc(loc, 'SetTextTagPosBJ')
        local offset = H.real(z_offset, 'SetTextTagPosBJ')
        local fn = common 'SetTextTagPos'
        if fn then return fn(ctx, tag, ls.x, ls.y, offset) end
        local st = texttag_state(tag, 'SetTextTagPosBJ')
        st.x, st.y, st.z_offset = ls.x, ls.y, offset
    end
    code.SetTextTagPosUnitBJ = function(_, tag, which_unit, z_offset)
        local unit_state = uunit(which_unit, 'SetTextTagPosUnitBJ')
        local offset = H.real(z_offset, 'SetTextTagPosUnitBJ')
        local fn = common 'SetTextTagPosUnit'
        if fn then return fn(ctx, tag, which_unit, offset) end
        local st = texttag_state(tag, 'SetTextTagPosUnitBJ')
        st.unit = which_unit
        st.x, st.y, st.z_offset = unit_state.x, unit_state.y, offset
    end
    code.SetTextTagColorBJ = function(_, tag, red, green, blue, transparency)
        local r = code.PercentTo255(_, red)
        local g = code.PercentTo255(_, green)
        local b = code.PercentTo255(_, blue)
        local a = code.PercentTo255(_, 100.0 - H.real(transparency, 'SetTextTagColorBJ'))
        local fn = common 'SetTextTagColor'
        if fn then return fn(ctx, tag, r, g, b, a) end
        texttag_state(tag, 'SetTextTagColorBJ').color = { r, g, b, a }
    end
    code.SetTextTagVelocityBJ = function(_, tag, speed, angle)
        local velocity = code.TextTagSpeed2Velocity(_, speed)
        local radians = H.real(angle, 'SetTextTagVelocityBJ') * DEG2RAD
        local xvel = velocity * math.cos(radians)
        local yvel = velocity * math.sin(radians)
        local fn = common 'SetTextTagVelocity'
        if fn then return fn(ctx, tag, xvel, yvel) end
        texttag_state(tag, 'SetTextTagVelocityBJ').velocity = { xvel, yvel }
    end
    code.SetTextTagLifespanBJ = function(_, tag, lifespan)
        local value = H.real(lifespan, 'SetTextTagLifespanBJ')
        local fn = common 'SetTextTagLifespan'
        if fn then return fn(ctx, tag, value) end
        texttag_state(tag, 'SetTextTagLifespanBJ').lifespan = value
    end
    code.SetTextTagFadepointBJ = function(_, tag, fadepoint)
        local value = H.real(fadepoint, 'SetTextTagFadepointBJ')
        local fn = common 'SetTextTagFadepoint'
        if fn then return fn(ctx, tag, value) end
        texttag_state(tag, 'SetTextTagFadepointBJ').fadepoint = value
    end
    code.SetTextTagPermanentBJ = function(_, tag, flag)
        local value = H.boolean(flag, 'SetTextTagPermanentBJ')
        local fn = common 'SetTextTagPermanent'
        if fn then return fn(ctx, tag, value) end
        texttag_state(tag, 'SetTextTagPermanentBJ').permanent = value
    end
    code.SetTextTagSuspendedBJ = function(_, tag, flag)
        local value = H.boolean(flag, 'SetTextTagSuspendedBJ')
        local fn = common 'SetTextTagSuspended'
        if fn then return fn(ctx, tag, value) end
        texttag_state(tag, 'SetTextTagSuspendedBJ').suspended = value
    end
    code.DestroyTextTagBJ = function(_, tag)
        if tag == nil then return end
        local fn = common 'DestroyTextTag'
        if fn then return fn(ctx, tag) end
        if ctx.handle:is_valid(tag) then ctx.handle:destroy(tag, 'DestroyTextTagBJ') end
    end
    code.GetLastCreatedTextTag = function()
        return get_last_created 'bj_lastCreatedTextTag'
    end

    -----------------------------------------------------------------------
    -- 十二、杂项 / 字符串 / 循环索引 / 指令
    -----------------------------------------------------------------------
    code.InitBlizzard = function()
        init_blizzard_globals()
    end
    code.GetTimeOfDay = function()
        local fn = common 'GetTimeOfDay'
        if fn then return fn(ctx) end
        return ctx.game.time_of_day
    end
    code.SetTimeOfDay = function(_, what_time)
        local fn = common 'SetTimeOfDay'
        if fn then return fn(ctx, what_time) end
        ctx.game.time_of_day = H.real(what_time, 'SetTimeOfDay') % 24.0
    end
    code.GetHandleIdBJ = function(_, handle)
        local fn = common 'GetHandleId'
        if fn then return fn(ctx, handle) end
        local rec = ctx.handle:rec_of(handle)
        return rec and rec.id or 0
    end
    code.StringHashBJ = function(_, s)
        local fn = common 'StringHash'
        if fn then return fn(ctx, s) end
        local text = H.string(s, 'StringHashBJ')
        local hash = 0
        for i = 1, #text do
            hash = (hash * 31 + text:byte(i)) & 0xFFFFFFFF
        end
        if hash > 0x7FFFFFFF then hash = hash - 0x100000000 end
        return hash
    end
    -- 4CC 字符串 -> 整数（真实 JASS 里 'A000' 这种字面量就是整数）
    local function fourcc_of(text)
        text = tostring(text or '')
        if #text ~= 4 then return 0 end
        local a, b, c, d = text:byte(1, 4)
        local value = ((a * 256 + b) * 256 + c) * 256 + d
        if value > 0x7FFFFFFF then value = value - 0x100000000 end
        return value
    end
    -- 4CC 整数 -> 可打印字符串（不可打印时返回空串，和真实 UnitId2String 一致）
    local function fourcc_text(value)
        if type(value) ~= 'number' then return '' end
        local ok, packed = pcall(string.pack, '>i4', value)
        if not ok or #packed ~= 4 then return '' end
        for i = 1, 4 do
            local byte = packed:byte(i)
            if byte < 32 or byte > 126 then return '' end
        end
        return packed
    end
    code.String2UnitIdBJ = function(_, unit_id_string)
        local fn = common 'UnitId'
        if fn then return fn(ctx, unit_id_string) end
        return fourcc_of(H.string(unit_id_string, 'String2UnitIdBJ'))
    end
    code.UnitId2StringBJ = function(_, unit_id)
        local fn = common 'UnitId2String'
        if fn then
            local text = fn(ctx, unit_id)
            return text or ''
        end
        return fourcc_text(H.integer(unit_id, 'UnitId2StringBJ'))
    end
    code.String2OrderIdBJ = function(_, order_id_string)
        local fn = common 'OrderId'
        if fn then
            local order = fn(ctx, order_id_string)
            if order ~= nil and order ~= 0 then return order end
        end
        local text = H.string(order_id_string, 'String2OrderIdBJ')
        local order = fourcc_of(text)
        if order ~= 0 then return order end
        return fourcc_of(text)
    end
    code.OrderId2StringBJ = function(_, order_id)
        local fn = common 'OrderId2String'
        if fn then
            local text = fn(ctx, order_id)
            if text ~= nil and text ~= '' then return text end
        end
        local unit_fn = common 'UnitId2String'
        if unit_fn then
            local text = unit_fn(ctx, order_id)
            if text ~= nil and text ~= '' then return text end
        end
        return fourcc_text(H.integer(order_id, 'OrderId2StringBJ'))
    end
    code.UnitId2OrderIdBJ = function(_, unit_id)
        return H.integer(unit_id, 'UnitId2OrderIdBJ')
    end
    code.SubStringBJ = function(_, source, start, stop)
        local text = H.string(source, 'SubStringBJ')
        local first = H.integer(start, 'SubStringBJ')
        local last = H.integer(stop, 'SubStringBJ', #text)
        local fn = common 'SubString'
        if fn then return fn(ctx, text, first - 1, last) end
        if first < 1 then first = 1 end
        return text:sub(first, last)
    end
    code.StringIdentity = function(_, the_string)
        return H.string(the_string, 'StringIdentity')
    end
    -- 循环索引：真实 Blizzard.j 直接读写全局 bj_forLoopAIndex / bj_forLoopBIndex
    code.GetForLoopIndexA = function()
        return H.integer(bjget 'bj_forLoopAIndex', 'GetForLoopIndexA', 0)
    end
    code.GetForLoopIndexB = function()
        return H.integer(bjget 'bj_forLoopBIndex', 'GetForLoopIndexB', 0)
    end
    code.SetForLoopIndexA = function(_, new_index)
        bjset('bj_forLoopAIndex', H.integer(new_index, 'SetForLoopIndexA'))
    end
    code.SetForLoopIndexB = function(_, new_index)
        bjset('bj_forLoopBIndex', H.integer(new_index, 'SetForLoopIndexB'))
    end
    code.GetIssuedOrderIdBJ = function()
        local fn = common 'GetIssuedOrderId'
        if fn then return fn(ctx) end
        return event_data().order_id or 0
    end
    code.GetAttackedUnitBJ = function()
        local fn = common 'GetTriggerUnit'
        if fn then return fn(ctx) end
        local ev = ctx.current_event
        return ev and ev.unit or nil
    end
    code.GetKillingUnitBJ = function()
        local fn = common 'GetKillingUnit'
        if fn then return fn(ctx) end
        return event_data().killing_unit
    end
    code.GetDyingDestructable = function()
        local fn = common 'GetTriggerWidget'
        if fn then return fn(ctx) end
        local ev = ctx.current_event
        return ev and ev.widget or nil
    end
    code.GetLoadedUnitBJ = function()
        local fn = common 'GetLoadedUnit'
        if fn then return fn(ctx) end
        return event_data().loaded_unit
    end
    code.GetTransportUnitBJ = function()
        local fn = common 'GetTransportUnit'
        if fn then return fn(ctx) end
        return event_data().transport_unit
    end

    -----------------------------------------------------------------------
    -- 十三、指令（order）包装
    -----------------------------------------------------------------------
    local function record_order(which_unit, order, extra, where)
        local st = uunit(which_unit, where)
        st.orders = st.orders or {}
        st.orders[#st.orders + 1] = { order = order, time = ctx.sched.now, extra = extra }
    end
    code.IssueImmediateOrderBJ = function(_, which_unit, order)
        local fn = common 'IssueImmediateOrder'
        if fn then return fn(ctx, which_unit, order) end
        record_order(which_unit, H.string(order, 'IssueImmediateOrderBJ'), nil, 'IssueImmediateOrderBJ')
        return true
    end
    code.IssuePointOrderLocBJ = function(_, which_unit, order, which_location)
        local fn = common 'IssuePointOrderLoc'
        if fn then return fn(ctx, which_unit, order, which_location) end
        local ls = uloc(which_location, 'IssuePointOrderLocBJ')
        record_order(which_unit, H.string(order, 'IssuePointOrderLocBJ'), { x = ls.x, y = ls.y },
            'IssuePointOrderLocBJ')
        return true
    end
    code.IssueTargetOrderBJ = function(_, which_unit, order, target_widget)
        local fn = common 'IssueTargetOrder'
        if fn then return fn(ctx, which_unit, order, target_widget) end
        record_order(which_unit, H.string(order, 'IssueTargetOrderBJ'), { target = target_widget },
            'IssueTargetOrderBJ')
        return true
    end
    code.IssueTargetDestructableOrder = function(_, which_unit, order, target_widget)
        local fn = common 'IssueTargetOrder'
        if fn then return fn(ctx, which_unit, order, target_widget) end
        record_order(which_unit, H.string(order, 'IssueTargetDestructableOrder'),
            { target = target_widget }, 'IssueTargetDestructableOrder')
        return true
    end
    code.IssueTargetItemOrder = function(_, which_unit, order, target_widget)
        local fn = common 'IssueTargetOrder'
        if fn then return fn(ctx, which_unit, order, target_widget) end
        record_order(which_unit, H.string(order, 'IssueTargetItemOrder'), { target = target_widget },
            'IssueTargetItemOrder')
        return true
    end
    code.IssueBuildOrderByIdLocBJ = function(_, which_peon, unit_id, loc)
        local ls = uloc(loc, 'IssueBuildOrderByIdLocBJ')
        local type_id = H.integer(unit_id, 'IssueBuildOrderByIdLocBJ')
        local fn = common 'IssueBuildOrderById'
        if fn then return fn(ctx, which_peon, type_id, ls.x, ls.y) end
        record_order(which_peon, 'build', { unit_id = type_id, x = ls.x, y = ls.y },
            'IssueBuildOrderByIdLocBJ')
        return true
    end
    code.IssueTrainOrderByIdBJ = function(_, which_unit, unit_id)
        local id = H.integer(unit_id, 'IssueTrainOrderByIdBJ')
        local fn = common 'IssueImmediateOrderById'
        if fn then return fn(ctx, which_unit, id) end
        record_order(which_unit, 'train', { unit_id = id }, 'IssueTrainOrderByIdBJ')
        return true
    end
    code.IssueUpgradeOrderByIdBJ = function(_, which_unit, tech_id)
        local id = H.integer(tech_id, 'IssueUpgradeOrderByIdBJ')
        local fn = common 'IssueImmediateOrderById'
        if fn then return fn(ctx, which_unit, id) end
        record_order(which_unit, 'upgrade', { tech_id = id }, 'IssueUpgradeOrderByIdBJ')
        return true
    end
    -- 真实实现会在 loc 附近找金矿再下 'ugol' 目标指令；本地没有金矿实体，简化成查找最近单位
    code.IssueHauntOrderAtLocBJ = function(_, which_peon, loc)
        local ls = uloc(loc, 'IssueHauntOrderAtLocBJ')
        uunit(which_peon, 'IssueHauntOrderAtLocBJ')
        local nearest, best = nil, 256.0 * 256.0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            local dx, dy = st.x - ls.x, st.y - ls.y
            local distance = dx * dx + dy * dy
            if distance <= best then
                best, nearest = distance, unit
            end
        end
        if nearest == nil then return false end
        local fn = common 'IssueTargetOrderById'
        if fn then return fn(ctx, which_peon, fourcc_of 'ugol', nearest) end
        record_order(which_peon, 'ugol', { target = nearest }, 'IssueHauntOrderAtLocBJ')
        return true
    end
    local function group_order(which_group, kind, order, target, where)
        local units = group_units(which_group, where)
        local applied = false
        for _, unit in ipairs(units) do
            local fn
            if kind == 'immediate' then
                fn = common 'IssueImmediateOrder'
                if fn then fn(ctx, unit, order) else applied = true end
            elseif kind == 'point' then
                fn = common 'IssuePointOrderLoc'
                if fn then fn(ctx, unit, order, target) else applied = true end
            else
                fn = common 'IssueTargetOrder'
                if fn then fn(ctx, unit, order, target) else applied = true end
            end
            if fn then applied = true end
        end
        return applied
    end
    code.GroupImmediateOrderBJ = function(_, which_group, order)
        return group_order(which_group, 'immediate', H.string(order, 'GroupImmediateOrderBJ'), nil,
            'GroupImmediateOrderBJ')
    end
    code.GroupPointOrderLocBJ = function(_, which_group, order, which_location)
        return group_order(which_group, 'point', H.string(order, 'GroupPointOrderLocBJ'),
            which_location, 'GroupPointOrderLocBJ')
    end
    code.GroupTargetOrderBJ = function(_, which_group, order, target_widget)
        return group_order(which_group, 'target', H.string(order, 'GroupTargetOrderBJ'),
            target_widget, 'GroupTargetOrderBJ')
    end
    code.GroupTrainOrderByIdBJ = function(_, which_group, unit_id)
        local id = H.integer(unit_id, 'GroupTrainOrderByIdBJ')
        local units = group_units(which_group, 'GroupTrainOrderByIdBJ')
        local applied = false
        for _, unit in ipairs(units) do
            local fn = common 'IssueImmediateOrderById'
            if fn then
                fn(ctx, unit, id)
                applied = true
            else
                record_order(unit, 'train', { unit_id = id }, 'GroupTrainOrderByIdBJ')
                applied = true
            end
        end
        return applied
    end

    -----------------------------------------------------------------------
    -- 十四、游戏缓存 / 哈希表包装（GUI 存档系统常用）
    -----------------------------------------------------------------------
    code.InitGameCacheBJ = function(_, campaign_file)
        local fn = common 'InitGameCache'
        local cache
        if fn then
            cache = fn(ctx, campaign_file)
        else
            cache = ctx.handle:create('gamecache', {
                name = H.string(campaign_file, 'InitGameCacheBJ'), entries = {},
            })
        end
        return set_last_created('bj_lastCreatedGameCache', cache)
    end
    code.GetLastCreatedGameCacheBJ = function()
        return get_last_created 'bj_lastCreatedGameCache'
    end
    code.FlushGameCacheBJ = function(_, cache)
        local fn = common 'FlushGameCache'
        if fn then return fn(ctx, cache) end
        H.state(ctx, cache, 'gamecache', 'FlushGameCacheBJ').entries = {}
    end
    code.StoreIntegerBJ = function(_, value, key, mission_key, cache)
        local fn = common 'StoreInteger'
        if fn then return fn(ctx, cache, mission_key, key, H.integer(value, 'StoreIntegerBJ')) end
        H.state(ctx, cache, 'gamecache', 'StoreIntegerBJ').entries[
        H.string(mission_key, 'StoreIntegerBJ') .. '\0' .. H.string(key, 'StoreIntegerBJ')] = {
            kind = 'integer', value = H.integer(value, 'StoreIntegerBJ'),
        }
    end
    code.StoreRealBJ = function(_, value, key, mission_key, cache)
        local fn = common 'StoreReal'
        if fn then return fn(ctx, cache, mission_key, key, H.real(value, 'StoreRealBJ')) end
        H.state(ctx, cache, 'gamecache', 'StoreRealBJ').entries[
        H.string(mission_key, 'StoreRealBJ') .. '\0' .. H.string(key, 'StoreRealBJ')] = {
            kind = 'real', value = H.real(value, 'StoreRealBJ'),
        }
    end
    code.StoreBooleanBJ = function(_, value, key, mission_key, cache)
        local fn = common 'StoreBoolean'
        if fn then return fn(ctx, cache, mission_key, key, H.boolean(value, 'StoreBooleanBJ')) end
        H.state(ctx, cache, 'gamecache', 'StoreBooleanBJ').entries[
        H.string(mission_key, 'StoreBooleanBJ') .. '\0' .. H.string(key, 'StoreBooleanBJ')] = {
            kind = 'boolean', value = H.boolean(value, 'StoreBooleanBJ'),
        }
    end
    code.StoreStringBJ = function(_, value, key, mission_key, cache)
        local fn = common 'StoreString'
        if fn then return fn(ctx, cache, mission_key, key, H.string(value, 'StoreStringBJ')) end
        H.state(ctx, cache, 'gamecache', 'StoreStringBJ').entries[
        H.string(mission_key, 'StoreStringBJ') .. '\0' .. H.string(key, 'StoreStringBJ')] = {
            kind = 'string', value = H.string(value, 'StoreStringBJ'),
        }
    end
    local STORED_GETTERS = {
        Integer = { kind = 'integer', default = 0 },
        Real = { kind = 'real', default = 0.0 },
        Boolean = { kind = 'boolean', default = false },
        String = { kind = 'string', default = '' },
    }
    for suffix, info in pairs(STORED_GETTERS) do
        local common_name = 'GetStored' .. suffix
        local cache_name = 'GetStored' .. suffix .. 'BJ'
        code[cache_name] = function(_, key, mission_key, cache)
            local fn = common(common_name)
            if fn then return fn(ctx, cache, mission_key, key) end
            local st = H.state(ctx, cache, 'gamecache', cache_name)
            local k = H.string(mission_key, cache_name) .. '\0' .. H.string(key, cache_name)
            local entry = (st.entries or {})[k]
            if entry and entry.kind == info.kind then return entry.value end
            return info.default
        end
    end
    code.HaveStoredValue = function(_, key, value_type, mission_key, cache)
        local types = {
            [B.bj_GAMECACHE_BOOLEAN or 0] = 'Boolean',
            [B.bj_GAMECACHE_INTEGER or 1] = 'Integer',
            [B.bj_GAMECACHE_REAL or 2] = 'Real',
            [B.bj_GAMECACHE_STRING or 4] = 'String',
        }
        local suffix = types[H.integer(value_type, 'HaveStoredValue')]
        if not suffix then return false end
        local fn = common('HaveStored' .. suffix)
        if fn then return fn(ctx, cache, mission_key, key) end
        local st = H.state(ctx, cache, 'gamecache', 'HaveStoredValue')
        return (st.entries or {})[H.string(mission_key, 'HaveStoredValue') .. '\0'
        .. H.string(key, 'HaveStoredValue')] ~= nil
    end
    -- FlushStoredMission 在 common_data 里没有单独实现，这里按缓存条目格式直接清理
    code.FlushStoredMissionBJ = function(_, mission_key, cache)
        local fn = common 'FlushStoredMission'
        if fn then return fn(ctx, cache, mission_key) end
        local st = H.state(ctx, cache, 'gamecache', 'FlushStoredMissionBJ')
        local prefix = H.string(mission_key, 'FlushStoredMissionBJ') .. '\0'
        for k in pairs(st.entries or {}) do
            if type(k) == 'string' and k:sub(1, #prefix) == prefix then st.entries[k] = nil end
        end
    end
    code.SaveGameCacheBJ = function(_, cache)
        local fn = common 'SaveGameCache'
        if fn then return fn(ctx, cache) end
        return false
    end

    code.InitHashtableBJ = function()
        local fn = common 'InitHashtable'
        local table_handle
        if fn then
            table_handle = fn(ctx)
        else
            table_handle = ctx.handle:create('hashtable', { parents = {} })
        end
        return set_last_created('bj_lastCreatedHashtable', table_handle)
    end
    code.GetLastCreatedHashtableBJ = function()
        return get_last_created 'bj_lastCreatedHashtable'
    end
    code.SaveIntegerBJ = function(_, value, key, mission_key, table_handle)
        local fn = common 'SaveInteger'
        if fn then return fn(ctx, table_handle, mission_key, key, H.integer(value, 'SaveIntegerBJ')) end
    end
    code.SaveRealBJ = function(_, value, key, mission_key, table_handle)
        local fn = common 'SaveReal'
        if fn then return fn(ctx, table_handle, mission_key, key, H.real(value, 'SaveRealBJ')) end
    end
    code.SaveBooleanBJ = function(_, value, key, mission_key, table_handle)
        local fn = common 'SaveBoolean'
        if fn then return fn(ctx, table_handle, mission_key, key, H.boolean(value, 'SaveBooleanBJ')) end
    end
    -- 注意：common.j 里哈希表字符串的 native 名是 SaveStr / LoadStr（不是 SaveString），
    -- 这里两个名字都试一下（不同版本/平台的数据库命名不一致）。
    code.SaveStringBJ = function(_, value, key, mission_key, table_handle)
        local text = H.string(value, 'SaveStringBJ')
        local fn = common 'SaveStr' or common 'SaveString'
        if fn then return fn(ctx, table_handle, mission_key, key, text) end
    end
    code.LoadIntegerBJ = function(_, key, mission_key, table_handle)
        local fn = common 'LoadInteger'
        if fn then return fn(ctx, table_handle, mission_key, key) end
        return 0
    end
    code.LoadRealBJ = function(_, key, mission_key, table_handle)
        local fn = common 'LoadReal'
        if fn then return fn(ctx, table_handle, mission_key, key) end
        return 0.0
    end
    code.LoadBooleanBJ = function(_, key, mission_key, table_handle)
        local fn = common 'LoadBoolean'
        if fn then return fn(ctx, table_handle, mission_key, key) end
        return false
    end
    code.LoadStringBJ = function(_, key, mission_key, table_handle)
        local fn = common 'LoadStr' or common 'LoadString'
        if fn then return fn(ctx, table_handle, mission_key, key) end
        return ''
    end
    code.HaveSavedValue = function(_, key, value_type, mission_key, table_handle)
        local types = {
            [B.bj_HASHTABLE_BOOLEAN or 0] = 'Boolean',
            [B.bj_HASHTABLE_INTEGER or 1] = 'Integer',
            [B.bj_HASHTABLE_REAL or 2] = 'Real',
            [B.bj_HASHTABLE_STRING or 3] = 'String',
            [B.bj_HASHTABLE_HANDLE or 4] = 'Handle',
        }
        local suffix = types[H.integer(value_type, 'HaveSavedValue')]
        if not suffix then return false end
        local fn = common('HaveSaved' .. suffix)
        if fn then return fn(ctx, table_handle, mission_key, key) end
        return false
    end
    code.FlushChildHashtableBJ = function(_, mission_key, table_handle)
        local fn = common 'FlushChildHashtable'
        if fn then return fn(ctx, table_handle, mission_key) end
    end
    code.FlushParentHashtableBJ = function(_, table_handle)
        local fn = common 'FlushParentHashtable'
        if fn then return fn(ctx, table_handle) end
    end
    code.GetLastCreatedUnit = function()
        return get_last_created 'bj_lastCreatedUnit'
    end
    -- GetLastCreatedGroup：真实实现把 bj_lastCreatedGroup 复制一份返回（新组由脚本销毁）
    code.GetLastCreatedGroup = function()
        local source = last_created_group()
        local group = new_group()
        for _, unit in ipairs(group_units(source, 'GetLastCreatedGroup')) do
            group_add(group, unit, 'GetLastCreatedGroup')
        end
        return group
    end

    -----------------------------------------------------------------------
    -- 十五、Waygate（本地只记录状态，没有寻路传送）
    -----------------------------------------------------------------------
    local function waygate_state(waygate, where)
        local st = uunit(waygate, where)
        st.waygate = st.waygate or { active = true, x = 0.0, y = 0.0 }
        return st.waygate
    end
    code.WaygateActivateBJ = function(_, activate, waygate)
        local fn = common 'WaygateActivate'
        if fn then return fn(ctx, waygate, H.boolean(activate, 'WaygateActivateBJ')) end
        waygate_state(waygate, 'WaygateActivateBJ').active = H.boolean(activate, 'WaygateActivateBJ')
    end
    code.WaygateIsActiveBJ = function(_, waygate)
        local fn = common 'WaygateIsActive'
        if fn then return fn(ctx, waygate) end
        return waygate_state(waygate, 'WaygateIsActiveBJ').active == true
    end
    code.WaygateSetDestinationLocBJ = function(_, waygate, loc)
        local ls = uloc(loc, 'WaygateSetDestinationLocBJ')
        local fn = common 'WaygateSetDestination'
        if fn then return fn(ctx, waygate, ls.x, ls.y) end
        local st = waygate_state(waygate, 'WaygateSetDestinationLocBJ')
        st.x, st.y = ls.x, ls.y
    end
    code.WaygateGetDestinationLocBJ = function(_, waygate)
        local fn = common 'WaygateGetDestinationX'
        if fn then
            local x = fn(ctx, waygate)
            local get_y = common 'WaygateGetDestinationY'
            local y = get_y and get_y(ctx, waygate) or 0.0
            return new_loc(x, y)
        end
        local st = waygate_state(waygate, 'WaygateGetDestinationLocBJ')
        return new_loc(st.x, st.y)
    end

    api:impls_table('jass.code', code)
    return code
end

return R
