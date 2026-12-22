-- sim/natives/common_unit.lua — 单位 / 物品 / 可破坏物 / 英雄 / 技能 / 命令
--
-- 模拟范围（与真实魔兽的差异集中写在各区块注释里）：
--   * 单位状态由 ctx:create_unit 创建（见 sim/context.lua），本模块只读写它的字段，
--     不另造单位状态；物品、可破坏物在本模块里创建句柄状态（ctx 没有对应构造器）。
--   * 位置移动统一走 move_unit：改坐标后调用 ctx:check_regions 派发区域进入/离开事件。
--   * 死亡统一走 kill_unit / ctx:fire_unit_death：置 alive=false 并派发 UNIT_DEATH 事件。
--   * 没有对象编辑器数据（SLK/对象数据）：单位/物品/可破坏物的名称、血量、等级等
--     只能取 sim.register_unit_type 注册的元信息，未注册时用保守默认值或返回 0。
--   * 不模拟寻路、碰撞、攻击/护甲的数值公式；伤害直接扣血。
local H = require 'sim.check'

local R = {}

-- 世界边界（真实地图由地图尺寸决定，这里用 GetWorldBounds 的近似值）
local WORLD_MIN, WORLD_MAX = -16384.0, 16384.0

local function fourcc(text)
    text = tostring(text or '')
    if #text ~= 4 then return 0 end
    local a, b, c, d = text:byte(1, 4)
    return ((a * 256 + b) * 256 + c) * 256 + d
end

local function fourcc_string(value)
    if type(value) ~= 'number' then return tostring(value) end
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

local function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function wrap_facing(angle)
    return angle % 360.0
end

local function distance_sq(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return dx * dx + dy * dy
end

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}
    local skipped = {}

    local function const(name, fallback)
        local value = C[name]
        if type(value) == 'number' then return value end
        return fallback
    end

    -------------------------------------------------------------------
    -- 常量表（从 jass.common 常量里反查名字，避免硬编码 magic number）
    -------------------------------------------------------------------
    local US, UT, IT = {}, {}, {} -- unitstate / unittype / itemtype
    for name, value in pairs(C) do
        if type(value) == 'number' then
            local key = tostring(name)
            local s = key:match '^UNIT_STATE_(.+)$'
            if s then US[s] = value end
            local t = key:match '^UNIT_TYPE_(.+)$'
            if t then UT[t] = value end
            local i = key:match '^ITEM_TYPE_(.+)$'
            if i then IT[i] = value end
        end
    end

    -- 已经被其它 native 模块实现的名字不覆盖（common_event / common_group / common_game
    -- 里已经实现了触发器和事件响应、单位组、选择/视野等一部分同名函数）。
    local function reg(name, fn)
        if api:impl_of('jass.common', name) then
            skipped[#skipped + 1] = name
            return false
        end
        common[name] = fn
        return true
    end

    -------------------------------------------------------------------
    -- 通用小工具
    -------------------------------------------------------------------
    local function traceback(e)
        return debug.traceback(tostring(e), 2)
    end

    local function player_st(player, where)
        local proxy = H.handle(ctx, player, 'player', where)
        local st = ctx:player_state(proxy)
        if not st then error(where .. ': 无效玩家句柄', 3) end
        return st, proxy
    end

    local function unit_st(unit, where)
        return H.state(ctx, unit, 'unit', where)
    end

    local function unit_state_of(unit)
        local rec = ctx.handle:rec_of(unit)
        if rec and not rec.destroyed and rec.type == 'unit' then return rec.state end
        return nil
    end

    local function item_state_of(item)
        local rec = ctx.handle:rec_of(item)
        if rec and not rec.destroyed and rec.type == 'item' then return rec.state end
        return nil
    end

    local function dest_state_of(d)
        local rec = ctx.handle:rec_of(d)
        if rec and not rec.destroyed and rec.type == 'destructable' then return rec.state end
        return nil
    end

    local function item_st(item, where)
        return H.state(ctx, item, 'item', where)
    end

    local function dest_st(d, where)
        return H.state(ctx, d, 'destructable', where)
    end

    local function new_location(x, y, z)
        return ctx.handle:create('location', { x = x + 0.0, y = y + 0.0, z = z or 0.0 })
    end

    -- widget = unit / item / destructable
    local function widget_state(widget, where)
        local proxy = H.handle(ctx, widget, 'widget', where)
        local rec = ctx.handle:rec_of(proxy)
        return rec.state, rec.type, proxy
    end

    -------------------------------------------------------------------
    -- 单位类型元信息
    -------------------------------------------------------------------
    local function unit_info(ust)
        return ctx:unit_type_info(ust.type_id)
    end

    -- 常见 unittype 常量对应到注册元信息里的布尔字段
    local UT_FIELD = {
        STRUCTURE       = 'structure',
        MECHANICAL      = 'mechanical',
        PEON            = 'peon',
        SAPPER          = 'sapper',
        ANCIENT         = 'ancient',
        TAUREN          = 'tauren',
        TOWNHALL        = 'townhall',
        SUMMONED        = 'summoned',
        UNDEAD          = 'undead',
        STUNNED         = 'stunned',
        SNARED          = 'snared',
        POISONED        = 'poisoned',
        POLYMORPHED     = 'polymorphed',
        ETHEREAL        = 'ethereal',
        MAGIC_IMMUNE    = 'magic_immune',
        RESISTANT       = 'resistant',
        GIANT           = 'giant',
        PLAGUED         = 'plagued',
        ATTACKS_FLYING  = 'attacks_flying',
        ATTACKS_GROUND  = 'attacks_ground',
        MELEE_ATTACKER  = 'melee_attacker',
        RANGED_ATTACKER = 'ranged_attacker',
    }
    local UT_FIELD_ID = {}
    for name, field in pairs(UT_FIELD) do
        if UT[name] then UT_FIELD_ID[UT[name]] = field end
    end

    local function unit_has_type(ust, type_id)
        if not ust then return false end
        local info = unit_info(ust)
        if ust.types and ust.types[type_id] then return true end
        if info.types and info.types[type_id] then return true end
        if type_id == UT.HERO then
            return ust.hero == true or info.hero == true
        elseif type_id == UT.DEAD then
            return ust.alive ~= true
        elseif type_id == UT.FLYING then
            return ust.flying == true or info.flying == true
        elseif type_id == UT.GROUND then
            return not (ust.flying == true or info.flying == true)
        elseif type_id == UT.SLEEPING then
            return ust.sleep == true
        end
        local field = UT_FIELD_ID[type_id]
        if field then
            return ust[field] == true or info[field] == true
        end
        return false
    end

    local function unit_type_has_type(type_id, wanted)
        local info = ctx:unit_type_info(type_id)
        if info.types and info.types[wanted] then return true end
        if wanted == UT.HERO then return info.hero == true end
        if wanted == UT.FLYING then return info.flying == true end
        if wanted == UT.GROUND then return not (info.flying == true) end
        local field = UT_FIELD_ID[wanted]
        if field then return info[field] == true end
        return false
    end

    -- 单位名 -> 单位类型 id（没有对象数据，只能查已注册的名字，或把 4 字符当 4CC）
    local function unit_type_id_by_name(name)
        name = tostring(name or '')
        if name == '' then return nil end
        if #name == 4 then return fourcc(name) end
        local lower = name:lower()
        for type_id, info in pairs(ctx.unit_types) do
            if type(info.name) == 'string' and info.name ~= ''
                and info.name:lower() == lower then
                return type_id
            end
        end
        return nil
    end

    -------------------------------------------------------------------
    -- 玩家关系（联盟/敌对）
    -------------------------------------------------------------------
    local function players_ally(a, b)
        if not a or not b then return false end
        if a.index == b.index then return true end
        local alliance = a.alliance and a.alliance[b.index]
        if alliance then
            for _, flag in pairs(alliance) do
                if flag then return true end
            end
        end
        return a.team ~= nil and a.team == b.team
    end

    -------------------------------------------------------------------
    -- 单位移动 / 死亡 / 伤害
    -------------------------------------------------------------------
    local function move_unit(unit, ust, nx, ny, clamp_world)
        if clamp_world then
            nx = clamp(nx, WORLD_MIN, WORLD_MAX)
            ny = clamp(ny, WORLD_MIN, WORLD_MAX)
        end
        local ox, oy = ust.x, ust.y
        ust.x, ust.y = nx, ny
        if ox ~= nx or oy ~= ny then
            ctx:check_regions(unit, ox, oy, nx, ny)
        end
    end

    local function kill_unit(unit, killer)
        local ust = ctx:unit_state(unit)
        if not ust or not ust.alive then return false end
        ust.selected = false
        ust.order_id = 0
        ust.order = nil
        ctx:fire_unit_death(unit, killer)
        return true
    end

    -- 对单位造成伤害：扣血 + 派发 EVENT_UNIT_DAMAGED + 血量归零时死亡
    -- 真实魔兽里伤害要经过攻击/护甲/伤害类型减免，这里直接扣血（差异见文件头）。
    local function apply_damage(source, target_unit, amount)
        local ust = ctx:unit_state(target_unit)
        if not ust or not ust.alive or ust.invulnerable then return false end
        amount = math.max(0.0, amount)
        ust.hp = ust.hp - amount
        ctx:fire_event('unitevent', const('EVENT_UNIT_DAMAGED', 52), {
            unit = target_unit,
            target = target_unit,
            source = source,
            killing_unit = source,
            damage = amount,
        })
        -- 伤害事件里脚本可能治疗或移除单位，这里重新取一次状态
        local after = ctx:unit_state(target_unit)
        if after and after.alive and after.hp <= 0.0 then
            kill_unit(target_unit, source)
        end
        return true
    end

    local function kill_destructable(d)
        local ds = dest_state_of(d)
        if not ds or not ds.alive then return false end
        ds.alive = false
        ds.life = 0.0
        ctx:fire_event('widgetevent', 'death', { widget = d })
        return true
    end

    local function damage_destructable(d, amount)
        local ds = dest_state_of(d)
        if not ds or not ds.alive or ds.invulnerable then return false end
        ds.life = ds.life - math.max(0.0, amount)
        if ds.life <= 0.0 then kill_destructable(d) end
        return true
    end

    -------------------------------------------------------------------
    -- 物品辅助
    -------------------------------------------------------------------
    local function item_slots_of(ust)
        local n = math.tointeger(ust.inventory_size or 6) or 6
        if n < 0 then n = 0 end
        if n > 12 then n = 12 end
        return n
    end

    -- 把物品从它当前所属单位的背包里摘下来（不移动到地面）
    local function item_take(item)
        local ist = item_state_of(item)
        if not ist then return end
        local owner = ist.owner
        if owner then
            local ost = ctx:unit_state(owner)
            if ost and ost.items then
                if ist.slot ~= nil and ost.items[ist.slot] == item then
                    ost.items[ist.slot] = nil
                else
                    for slot, held in pairs(ost.items) do
                        if held == item then
                            ost.items[slot] = nil
                            break
                        end
                    end
                end
            end
        end
        ist.owner = nil
        ist.slot = nil
    end

    local function item_owned_by(unit, item)
        local ist = item_state_of(item)
        if not ist or not ist.owner then return nil end
        if ctx.handle:id_of(ist.owner) ~= ctx.handle:id_of(unit) then return nil end
        return ist
    end

    local function item_find_free_slot(ust)
        ust.items = ust.items or {}
        for slot = 0, item_slots_of(ust) - 1 do
            if ust.items[slot] == nil then return slot end
        end
        return nil
    end

    -- 把物品放进单位背包；slot 为 nil 时找空位。成功返回 true
    local function item_give(unit, ust, item, slot)
        local ist = item_state_of(item)
        if not ist then return false end
        if not ust.alive then return false end
        ust.items = ust.items or {}
        if ist.owner and ctx.handle:id_of(ist.owner) == ctx.handle:id_of(unit) then
            if slot == nil or slot == ist.slot then return true end
            if slot < 0 or slot >= item_slots_of(ust) or ust.items[slot] ~= nil then
                return false
            end
            if ist.slot ~= nil then ust.items[ist.slot] = nil end
            ust.items[slot] = item
            ist.slot = slot
            return true
        end
        if slot ~= nil then
            if slot < 0 or slot >= item_slots_of(ust) or ust.items[slot] ~= nil then
                return false
            end
        else
            slot = item_find_free_slot(ust)
            if slot == nil then return false end
        end
        item_take(item)
        ust.items[slot] = item
        ist.owner = unit
        ist.slot = slot
        ist.player = nil
        return true
    end

    -- 把物品放到地面（会从原单位背包摘下）
    local function item_drop(item, x, y)
        local ist = item_state_of(item)
        if not ist then return false end
        item_take(item)
        ist.x, ist.y = x + 0.0, y + 0.0
        ist.player = nil
        return true
    end

    -------------------------------------------------------------------
    -- 命令（order）辅助
    -------------------------------------------------------------------
    local function order_string_id(order)
        return fourcc(order)
    end

    local function order_store(ust, kind, order_id, order_name, extra)
        ust.order_id = order_id
        local entry = { kind = kind, id = order_id, name = order_name, time = ctx.sched.now }
        if extra then
            for k, v in pairs(extra) do entry[k] = v end
        end
        ust.order = entry
    end

    -- 派发 ISSUED_*_ORDER 事件：GetTriggerUnit/GetIssuedOrderId/GetOrderedUnit/GetOrderPoint*
    -- 等事件响应函数从 current_event 里取值（其余响应函数在 common_event 里）。
    local function fire_order_event(unit, ust, kind, order_id, data)
        data = data or {}
        data.unit = unit
        data.order_id = order_id
        if ust.owner then data.player = ust.owner end
        local unit_event, player_event
        if kind == 'point' then
            unit_event = const('EVENT_UNIT_ISSUED_POINT_ORDER', 76)
            player_event = const('EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER', 39)
        elseif kind == 'target' then
            unit_event = const('EVENT_UNIT_ISSUED_TARGET_ORDER', 77)
            player_event = const('EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER', 40)
        else
            unit_event = const('EVENT_UNIT_ISSUED_ORDER', 75)
            player_event = const('EVENT_PLAYER_UNIT_ISSUED_ORDER', 38)
        end
        ctx:fire_event('unitevent', unit_event, data)
        if ust.owner then
            ctx:fire_event('playerunitevent', player_event, data)
        end
    end

    local function do_immediate_order(unit, ust, order_id, order_name)
        if not ust.alive or ust.paused then return false end
        order_store(ust, 'immediate', order_id, order_name)
        fire_order_event(unit, ust, 'immediate', order_id, { order_string = order_name })
        return true
    end

    local function do_point_order(unit, ust, order_id, order_name, x, y)
        if not ust.alive or ust.paused then return false end
        order_store(ust, 'point', order_id, order_name, { x = x, y = y })
        fire_order_event(unit, ust, 'point', order_id,
            { x = x, y = y, order_string = order_name })
        return true
    end

    local function do_target_order(unit, ust, order_id, order_name, target)
        if not ust.alive or ust.paused then return false end
        order_store(ust, 'target', order_id, order_name, { target = target })
        fire_order_event(unit, ust, 'target', order_id,
            { target = target, target_widget = target, order_string = order_name })
        return true
    end

    local function group_units(group, where)
        local gs = H.state(ctx, group, 'group', where)
        local list = {}
        for _, unit in ipairs(gs.list) do
            if ctx.handle:is_valid(unit) then list[#list + 1] = unit end
        end
        return list
    end

    -------------------------------------------------------------------
    -- 枚举（物品 / 可破坏物）——过滤回调同步执行，用 ctx.filter_* / ctx.enum_* 传值
    -------------------------------------------------------------------
    local function boolexpr_fn(value, where)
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

    local function filter_pass(fn, field, entity, where)
        if not fn then return true end
        local saved = ctx[field]
        ctx[field] = entity
        local ok, pass = xpcall(fn, traceback)
        ctx[field] = saved
        if not ok then
            ctx.errors:capture('runtime', pass, { origin = where .. ' 的过滤回调' })
            return false
        end
        return pass and true or false
    end

    local function run_enum_action(fn, field, entity, where)
        local saved = ctx[field]
        ctx[field] = entity
        local ok, err = xpcall(fn, traceback)
        ctx[field] = saved
        if not ok then
            ctx.errors:capture('runtime', err, { origin = where .. ' 的回调' })
            error(where .. ': 回调出错，已中止本次枚举', 0)
        end
    end

    -------------------------------------------------------------------
    -- 事件响应取值辅助
    -------------------------------------------------------------------
    local function ev_data()
        local e = ctx.current_event
        return (e and e.data) or {}
    end

    local function ev_unit()
        local e = ctx.current_event
        if e and e.unit then return e.unit end
        return ev_data().unit
    end

    -- =================================================================
    -- 单位创建 / 销毁
    -- =================================================================
    reg('CreateUnit', function(_, player, unit_id, x, y, facing)
        local ps, proxy = player_st(player, 'CreateUnit')
        return ctx:create_unit(proxy, H.integer(unit_id, 'CreateUnit'),
            H.real(x, 'CreateUnit'), H.real(y, 'CreateUnit'), H.real(facing, 'CreateUnit'))
    end)

    reg('CreateUnitAtLoc', function(_, player, unit_id, loc, facing)
        local _, proxy = player_st(player, 'CreateUnitAtLoc')
        local ls = H.state(ctx, loc, 'location', 'CreateUnitAtLoc')
        return ctx:create_unit(proxy, H.integer(unit_id, 'CreateUnitAtLoc'),
            ls.x, ls.y, H.real(facing, 'CreateUnitAtLoc'))
    end)

    reg('CreateUnitByName', function(_, player, unit_name, x, y, facing)
        local _, proxy = player_st(player, 'CreateUnitByName')
        local type_id = unit_type_id_by_name(H.string(unit_name, 'CreateUnitByName'))
        if not type_id then return nil end
        return ctx:create_unit(proxy, type_id,
            H.real(x, 'CreateUnitByName'), H.real(y, 'CreateUnitByName'),
            H.real(facing, 'CreateUnitByName'))
    end)

    reg('CreateUnitAtLocByName', function(_, player, unit_name, loc, facing)
        local _, proxy = player_st(player, 'CreateUnitAtLocByName')
        local ls = H.state(ctx, loc, 'location', 'CreateUnitAtLocByName')
        local type_id = unit_type_id_by_name(H.string(unit_name, 'CreateUnitAtLocByName'))
        if not type_id then return nil end
        return ctx:create_unit(proxy, type_id, ls.x, ls.y, H.real(facing, 'CreateUnitAtLocByName'))
    end)

    -- 尸体：创建后立即是死亡状态（真实魔兽里尸体会按腐化时间消失，这里不模拟腐化）
    reg('CreateCorpse', function(_, player, unit_id, x, y, facing)
        local _, proxy = player_st(player, 'CreateCorpse')
        local unit = ctx:create_unit(proxy, H.integer(unit_id, 'CreateCorpse'),
            H.real(x, 'CreateCorpse'), H.real(y, 'CreateCorpse'), H.real(facing, 'CreateCorpse'))
        local ust = unit_state_of(unit)
        if ust then
            ust.alive = false
            ust.hp = 0.0
            ust.corpse = true
        end
        return unit
    end)

    reg('CreateBlightedGoldmine', function(_, ...)
        -- common.j 标准签名是 (player, x, y, face)，固定创建 'ugol'（Haunted Gold Mine）。
        -- 旧实现误加了 unitId 参数；为兼容旧调用仍接受 5 参
        -- (player, unitId, x, y, face)，但标准 4 参路径必须与 common.j 一致。
        local args = table.pack(...)
        local player = args[1]
        local unit_id, x, y, facing
        if args.n >= 5 then
            unit_id = H.integer(args[2], 'CreateBlightedGoldmine')
            x = args[3]
            y = args[4]
            facing = args[5]
        else
            unit_id = fourcc('ugol')
            x = args[2]
            y = args[3]
            facing = args[4]
        end
        local _, proxy = player_st(player, 'CreateBlightedGoldmine')
        return ctx:create_unit(proxy, unit_id,
            H.real(x, 'CreateBlightedGoldmine'), H.real(y, 'CreateBlightedGoldmine'),
            H.real(facing, 'CreateBlightedGoldmine'))
    end)

    reg('RemoveUnit', function(_, unit)
        if unit == nil or unit == 0 then return end
        local rec = ctx.handle:rec_of(unit)
        if not rec or rec.destroyed then return end
        if rec.type ~= 'unit' then
            H.handle(ctx, unit, 'unit', 'RemoveUnit')
            return
        end
        local ust = rec.state
        -- 背包里的物品掉在单位脚下（真实魔兽里物品对象仍然存在，这里保持句柄有效）
        if ust and ust.items then
            for _, item in pairs(ust.items) do
                local ist = item_state_of(item)
                if ist then
                    ist.owner = nil
                    ist.slot = nil
                    ist.player = nil
                    ist.x, ist.y = ust.x, ust.y
                end
            end
            ust.items = {}
        end
        if ust then ust.selected = false end
        ctx.handle:destroy(unit, 'RemoveUnit')
    end)

    reg('RecycleGuardPosition', function(_, unit)
        unit_st(unit, 'RecycleGuardPosition')
    end)

    reg('RemoveGuardPosition', function(_, unit)
        unit_st(unit, 'RemoveGuardPosition')
    end)

    reg('RemoveAllGuardPositions', function(_, player)
        player_st(player, 'RemoveAllGuardPositions')
    end)

    -- =================================================================
    -- 单位位置 / 朝向
    -- =================================================================
    reg('GetUnitX', function(_, unit)
        return unit_st(unit, 'GetUnitX').x
    end)

    reg('GetUnitY', function(_, unit)
        return unit_st(unit, 'GetUnitY').y
    end)

    reg('GetUnitFacing', function(_, unit)
        return unit_st(unit, 'GetUnitFacing').facing
    end)

    reg('SetUnitX', function(_, unit, x)
        local ust = unit_st(unit, 'SetUnitX')
        move_unit(unit, ust, H.real(x, 'SetUnitX'), ust.y, false)
    end)

    reg('SetUnitY', function(_, unit, y)
        local ust = unit_st(unit, 'SetUnitY')
        move_unit(unit, ust, ust.x, H.real(y, 'SetUnitY'), false)
    end)

    reg('SetUnitPosition', function(_, unit, x, y)
        local ust = unit_st(unit, 'SetUnitPosition')
        move_unit(unit, ust, H.real(x, 'SetUnitPosition'), H.real(y, 'SetUnitPosition'), true)
    end)

    reg('SetUnitPositionLoc', function(_, unit, loc)
        local ust = unit_st(unit, 'SetUnitPositionLoc')
        local ls = H.state(ctx, loc, 'location', 'SetUnitPositionLoc')
        move_unit(unit, ust, ls.x, ls.y, true)
    end)

    reg('SetUnitFacing', function(_, unit, facing)
        local ust = unit_st(unit, 'SetUnitFacing')
        ust.facing = wrap_facing(H.real(facing, 'SetUnitFacing'))
    end)

    reg('SetUnitFacingTimed', function(_, unit, facing, duration)
        local ust = unit_st(unit, 'SetUnitFacingTimed')
        ust.facing = wrap_facing(H.real(facing, 'SetUnitFacingTimed'))
        -- 转身动画时长不模拟，立即转到目标朝向
        ust.facing_timed = H.real(duration, 'SetUnitFacingTimed')
    end)

    reg('KillUnit', function(_, unit)
        unit_st(unit, 'KillUnit')
        kill_unit(unit, nil) -- KillUnit 只让单位死亡，句柄仍然有效（要 RemoveUnit 才销毁）
    end)

    -- =================================================================
    -- 单位状态 / 基础属性
    -- =================================================================
    local function unit_state_value(ust, state_id)
        if state_id == US.LIFE then return ust.hp end
        if state_id == US.MAX_LIFE then return ust.max_hp end
        if state_id == US.MANA then return ust.mana end
        if state_id == US.MAX_MANA then return ust.max_mana end
        local extra = ust.unit_state and ust.unit_state[state_id]
        if extra ~= nil then return extra end
        return 0.0
    end

    local function unit_state_set(ust, state_id, value)
        if state_id == US.LIFE then
            ust.hp = clamp(value, 0.0, ust.max_hp)
        elseif state_id == US.MAX_LIFE then
            ust.max_hp = math.max(0.0, value)
            ust.max_life = ust.max_hp
            if ust.hp > ust.max_hp then ust.hp = ust.max_hp end
        elseif state_id == US.MANA then
            ust.mana = clamp(value, 0.0, ust.max_mana)
        elseif state_id == US.MAX_MANA then
            ust.max_mana = math.max(0.0, value)
            if ust.mana > ust.max_mana then ust.mana = ust.max_mana end
        else
            ust.unit_state = ust.unit_state or {}
            ust.unit_state[state_id] = value
        end
    end

    reg('GetUnitState', function(_, unit, which_state)
        local ust = unit_st(unit, 'GetUnitState')
        return unit_state_value(ust, H.integer(which_state, 'GetUnitState'))
    end)

    reg('SetUnitState', function(_, unit, which_state, value)
        local ust = unit_st(unit, 'SetUnitState')
        -- 差异：真实魔兽里把 LIFE 设成 0 不一定会立即死亡，这里也不触发死亡（用 KillUnit/伤害）
        unit_state_set(ust, H.integer(which_state, 'SetUnitState'), H.real(value, 'SetUnitState'))
    end)

    reg('GetUnitTypeId', function(_, unit)
        return unit_st(unit, 'GetUnitTypeId').type_id
    end)

    reg('GetUnitName', function(_, unit)
        local ust = unit_st(unit, 'GetUnitName')
        if type(ust.name) == 'string' and ust.name ~= '' then return ust.name end
        return fourcc_string(ust.type_id)
    end)

    reg('GetUnitLevel', function(_, unit)
        local ust = unit_st(unit, 'GetUnitLevel')
        return math.tointeger(ust.level or 1) or 1
    end)

    reg('GetUnitMoveSpeed', function(_, unit)
        local ust = unit_st(unit, 'GetUnitMoveSpeed')
        return ust.move_speed or unit_info(ust).move_speed or 270.0
    end)

    reg('SetUnitMoveSpeed', function(_, unit, speed)
        local ust = unit_st(unit, 'SetUnitMoveSpeed')
        ust.move_speed = math.max(0.0, H.real(speed, 'SetUnitMoveSpeed'))
    end)

    reg('GetUnitDefaultMoveSpeed', function(_, unit)
        return unit_info(unit_st(unit, 'GetUnitDefaultMoveSpeed')).move_speed or 270.0
    end)

    reg('GetUnitFlyHeight', function(_, unit)
        local ust = unit_st(unit, 'GetUnitFlyHeight')
        return ust.fly_height or 0.0
    end)

    reg('SetUnitFlyHeight', function(_, unit, height, rate)
        local ust = unit_st(unit, 'SetUnitFlyHeight')
        ust.fly_height = H.real(height, 'SetUnitFlyHeight')
        ust.fly_rate = H.real(rate, 'SetUnitFlyHeight') -- 真实魔兽按速率渐变，这里立即到位
    end)

    reg('GetUnitDefaultFlyHeight', function(_, unit)
        return unit_info(unit_st(unit, 'GetUnitDefaultFlyHeight')).fly_height or 0.0
    end)

    reg('GetUnitAcquireRange', function(_, unit)
        local ust = unit_st(unit, 'GetUnitAcquireRange')
        if ust.acquisition_range ~= nil then return ust.acquisition_range end
        return unit_info(ust).acquisition_range or 500.0
    end)

    reg('SetUnitAcquireRange', function(_, unit, range)
        unit_st(unit, 'SetUnitAcquireRange').acquisition_range = H.real(range, 'SetUnitAcquireRange')
    end)

    reg('GetUnitDefaultAcquireRange', function(_, unit)
        return unit_info(unit_st(unit, 'GetUnitDefaultAcquireRange')).acquisition_range or 500.0
    end)

    reg('GetUnitPropWindow', function(_, unit)
        local ust = unit_st(unit, 'GetUnitPropWindow')
        if ust.prop_window ~= nil then return ust.prop_window end
        return unit_info(ust).prop_window or 0.0
    end)

    reg('SetUnitPropWindow', function(_, unit, angle)
        unit_st(unit, 'SetUnitPropWindow').prop_window = H.real(angle, 'SetUnitPropWindow')
    end)

    reg('GetUnitDefaultPropWindow', function(_, unit)
        return unit_info(unit_st(unit, 'GetUnitDefaultPropWindow')).prop_window or 0.0
    end)

    reg('GetUnitTurnSpeed', function(_, unit)
        local ust = unit_st(unit, 'GetUnitTurnSpeed')
        if ust.turn_speed ~= nil then return ust.turn_speed end
        return unit_info(ust).turn_speed or 0.0
    end)

    reg('SetUnitTurnSpeed', function(_, unit, speed)
        unit_st(unit, 'SetUnitTurnSpeed').turn_speed = H.real(speed, 'SetUnitTurnSpeed')
    end)

    reg('GetUnitDefaultTurnSpeed', function(_, unit)
        return unit_info(unit_st(unit, 'GetUnitDefaultTurnSpeed')).turn_speed or 0.0
    end)

    reg('GetUnitUserData', function(_, unit)
        return math.tointeger(unit_st(unit, 'GetUnitUserData').user_data or 0) or 0
    end)

    reg('SetUnitUserData', function(_, unit, data)
        local st = unit_st(unit, 'SetUnitUserData')
        -- JASS 的 integer 在真实 Lua 引擎 handle_level=0 下可以携带句柄值；部分
        -- Lua-Frame/YDWE 地图会把单位句柄本身写进 user data。SIM 的句柄是 table 代理，
        -- 因此这里接受数字与句柄代理（存其整数句柄 id），避免兼容地图报参数类型错误。
        if type(data) == 'number' then
            st.user_data = H.integer(data, 'SetUnitUserData')
        elseif data == nil or data == 0 then
            st.user_data = 0
        else
            local rec = ctx.handle:rec_of(data)
            if rec then
                st.user_data = rec.id
            else
                local n = tonumber(data)
                st.user_data = n and (math.tointeger(n) or math.floor(n)) or 1
            end
        end
    end)

    reg('GetUnitCurrentOrder', function(_, unit)
        return math.tointeger(unit_st(unit, 'GetUnitCurrentOrder').order_id or 0) or 0
    end)

    reg('GetUnitRace', function(_, unit)
        local ust = unit_st(unit, 'GetUnitRace')
        return ust.race or unit_info(ust).race or const('RACE_OTHER', 7)
    end)

    reg('IsUnitRace', function(_, unit, race)
        local ust = unit_st(unit, 'IsUnitRace')
        local wanted = H.integer(race, 'IsUnitRace')
        return (ust.race or unit_info(ust).race or const('RACE_OTHER', 7)) == wanted
    end)

    reg('GetUnitPointValue', function(_, unit)
        local ust = unit_st(unit, 'GetUnitPointValue')
        if ust.point_value ~= nil then return math.tointeger(ust.point_value) or 0 end
        return math.tointeger(unit_info(ust).point_value or 0) or 0
    end)

    reg('GetUnitPointValueByType', function(_, unit_type)
        return math.tointeger(ctx:unit_type_info(H.integer(unit_type, 'GetUnitPointValueByType'))
            .point_value or 0) or 0
    end)

    reg('SetUnitPointValueByType', function(_, unit_type, value)
        ctx:unit_type_info(H.integer(unit_type, 'SetUnitPointValueByType')).point_value =
            H.integer(value, 'SetUnitPointValueByType')
    end)

    reg('GetUnitFoodMade', function(_, unit)
        return math.tointeger(unit_info(unit_st(unit, 'GetUnitFoodMade')).food_made or 0) or 0
    end)

    reg('GetUnitFoodUsed', function(_, unit)
        local info = unit_info(unit_st(unit, 'GetUnitFoodUsed'))
        return math.tointeger(info.food_used or info.food or 0) or 0
    end)

    reg('GetFoodMade', function(_, unit_id)
        return math.tointeger(ctx:unit_type_info(H.integer(unit_id, 'GetFoodMade')).food_made or 0) or 0
    end)

    reg('GetFoodUsed', function(_, unit_id)
        local info = ctx:unit_type_info(H.integer(unit_id, 'GetFoodUsed'))
        return math.tointeger(info.food_used or info.food or 0) or 0
    end)

    reg('SetUnitUseFood', function(_, unit, flag)
        unit_st(unit, 'SetUnitUseFood').use_food = H.boolean(flag, 'SetUnitUseFood')
    end)

    reg('GetUnitRallyPoint', function(_, unit)
        local ust = unit_st(unit, 'GetUnitRallyPoint')
        return new_location(ust.rally_x or ust.x, ust.rally_y or ust.y, 0.0)
    end)

    reg('GetUnitRallyUnit', function(_, unit)
        local ust = unit_st(unit, 'GetUnitRallyUnit')
        local target = ust.rally_unit
        if target and ctx.handle:is_valid(target) then return target end
        return nil
    end)

    reg('GetUnitRallyDestructable', function(_, unit)
        local ust = unit_st(unit, 'GetUnitRallyDestructable')
        local target = ust.rally_destructable
        if target and ctx.handle:is_valid(target) then return target end
        return nil
    end)

    reg('GetResourceAmount', function(_, unit)
        return math.tointeger(unit_st(unit, 'GetResourceAmount').resource_amount or 0) or 0
    end)

    reg('SetResourceAmount', function(_, unit, amount)
        unit_st(unit, 'SetResourceAmount').resource_amount = H.integer(amount, 'SetResourceAmount')
    end)

    reg('AddResourceAmount', function(_, unit, amount)
        local ust = unit_st(unit, 'AddResourceAmount')
        ust.resource_amount = (math.tointeger(ust.resource_amount or 0) or 0)
            + H.integer(amount, 'AddResourceAmount')
    end)

    -- =================================================================
    -- 外观 / 动画 / 显示
    -- =================================================================
    reg('SetUnitVertexColor', function(_, unit, red, green, blue, alpha)
        local ust = unit_st(unit, 'SetUnitVertexColor')
        ust.vertex_color = {
            H.integer(red, 'SetUnitVertexColor'),
            H.integer(green, 'SetUnitVertexColor'),
            H.integer(blue, 'SetUnitVertexColor'),
            H.integer(alpha, 'SetUnitVertexColor'),
        }
    end)

    reg('SetUnitColor', function(_, unit, color)
        unit_st(unit, 'SetUnitColor').color = H.integer(color, 'SetUnitColor')
    end)

    reg('SetUnitScale', function(_, unit, x, y, z)
        local ust = unit_st(unit, 'SetUnitScale')
        ust.scale = {
            x = H.real(x, 'SetUnitScale'),
            y = H.real(y, 'SetUnitScale'),
            z = H.real(z, 'SetUnitScale'),
        }
    end)

    reg('SetUnitTimeScale', function(_, unit, scale)
        unit_st(unit, 'SetUnitTimeScale').time_scale = H.real(scale, 'SetUnitTimeScale')
    end)

    reg('SetUnitBlendTime', function(_, unit, time)
        unit_st(unit, 'SetUnitBlendTime').blend_time = H.real(time, 'SetUnitBlendTime')
    end)

    reg('SetUnitAnimation', function(_, unit, animation)
        unit_st(unit, 'SetUnitAnimation').animation = H.string(animation, 'SetUnitAnimation')
    end)

    reg('SetUnitAnimationByIndex', function(_, unit, index)
        local ust = unit_st(unit, 'SetUnitAnimationByIndex')
        ust.animation_index = H.integer(index, 'SetUnitAnimationByIndex')
    end)

    reg('SetUnitAnimationWithRarity', function(_, unit, animation, rarity)
        local ust = unit_st(unit, 'SetUnitAnimationWithRarity')
        ust.animation = H.string(animation, 'SetUnitAnimationWithRarity')
        ust.animation_rarity = H.integer(rarity, 'SetUnitAnimationWithRarity')
    end)

    -- 真实魔兽里队列动画会在当前动画结束后播放；这里只记录队列，不驱动动画状态机
    reg('QueueUnitAnimation', function(_, unit, animation)
        local ust = unit_st(unit, 'QueueUnitAnimation')
        local name = H.string(animation, 'QueueUnitAnimation')
        ust.animation_queue = ust.animation_queue or {}
        ust.animation_queue[#ust.animation_queue + 1] = name
        if ust.animation == nil or ust.animation == '' then ust.animation = name end
    end)

    reg('AddUnitAnimationProperties', function(_, unit, properties, add)
        local ust = unit_st(unit, 'AddUnitAnimationProperties')
        local name = H.string(properties, 'AddUnitAnimationProperties')
        ust.animation_properties = ust.animation_properties or {}
        ust.animation_properties[name] = H.boolean(add, 'AddUnitAnimationProperties')
    end)

    reg('SetUnitLookAt', function(_, unit, bone, target, offset_x, offset_y, offset_z)
        local ust = unit_st(unit, 'SetUnitLookAt')
        ust.look_at = {
            bone = H.string(bone, 'SetUnitLookAt'),
            target = H.opt_handle(ctx, target, 'unit', 'SetUnitLookAt'),
            offset_x = H.real(offset_x, 'SetUnitLookAt'),
            offset_y = H.real(offset_y, 'SetUnitLookAt'),
            offset_z = H.real(offset_z, 'SetUnitLookAt'),
        }
    end)

    reg('ResetUnitLookAt', function(_, unit)
        unit_st(unit, 'ResetUnitLookAt').look_at = nil
    end)

    reg('SetUnitExploded', function(_, unit, exploded)
        unit_st(unit, 'SetUnitExploded').exploded = H.boolean(exploded, 'SetUnitExploded')
    end)

    reg('ShowUnit', function(_, unit, show)
        local ust = unit_st(unit, 'ShowUnit')
        ust.hidden = not H.boolean(show, 'ShowUnit')
        if ust.hidden then ust.selected = false end
    end)

    reg('IsUnitHidden', function(_, unit)
        return unit_st(unit, 'IsUnitHidden').hidden == true
    end)

    reg('UnitSetUsesAltIcon', function(_, unit, flag)
        unit_st(unit, 'UnitSetUsesAltIcon').uses_alt_icon = H.boolean(flag, 'UnitSetUsesAltIcon')
    end)

    reg('UnitIgnoreAlarm', function(_, unit, flag)
        local ust = unit_st(unit, 'UnitIgnoreAlarm')
        ust.ignore_alarm = H.boolean(flag, 'UnitIgnoreAlarm')
        return ust.ignore_alarm
    end)

    reg('UnitIgnoreAlarmToggled', function(_, unit)
        return unit_st(unit, 'UnitIgnoreAlarmToggled').ignore_alarm == true
    end)

    reg('UnitAddIndicator', function(_, unit, red, green, blue, alpha)
        local ust = unit_st(unit, 'UnitAddIndicator')
        ust.indicator = {
            red = H.integer(red, 'UnitAddIndicator'),
            green = H.integer(green, 'UnitAddIndicator'),
            blue = H.integer(blue, 'UnitAddIndicator'),
            alpha = H.integer(alpha, 'UnitAddIndicator'),
            time = ctx.sched.now,
        }
    end)

    reg('AddIndicator', function(_, widget, red, green, blue, alpha)
        local state = widget_state(widget, 'AddIndicator')
        state.indicator = {
            red = H.integer(red, 'AddIndicator'),
            green = H.integer(green, 'AddIndicator'),
            blue = H.integer(blue, 'AddIndicator'),
            alpha = H.integer(alpha, 'AddIndicator'),
            time = ctx.sched.now,
        }
    end)

    -- =================================================================
    -- 单位控制（暂停 / 无敌 / 睡眠 / 主人 / 变形开关）
    -- =================================================================
    reg('PauseUnit', function(_, unit, flag)
        unit_st(unit, 'PauseUnit').paused = H.boolean(flag, 'PauseUnit')
    end)

    reg('IsUnitPaused', function(_, unit)
        return unit_st(unit, 'IsUnitPaused').paused == true
    end)

    reg('SetUnitPathing', function(_, unit, flag)
        unit_st(unit, 'SetUnitPathing').pathing = H.boolean(flag, 'SetUnitPathing')
    end)

    reg('SetUnitInvulnerable', function(_, unit, flag)
        unit_st(unit, 'SetUnitInvulnerable').invulnerable = H.boolean(flag, 'SetUnitInvulnerable')
    end)

    reg('SetUnitOwner', function(_, unit, player, change_color)
        local ust = unit_st(unit, 'SetUnitOwner')
        local ps, proxy = player_st(player, 'SetUnitOwner')
        ust.owner = proxy
        if H.boolean(change_color, 'SetUnitOwner') then ust.color = ps.color end
    end)

    reg('GetOwningPlayer', function(_, unit)
        return unit_st(unit, 'GetOwningPlayer').owner
    end)

    reg('UnitAddSleep', function(_, unit, add)
        unit_st(unit, 'UnitAddSleep').sleep = H.boolean(add, 'UnitAddSleep')
    end)

    reg('UnitAddSleepPerm', function(_, unit, add)
        local ust = unit_st(unit, 'UnitAddSleepPerm')
        ust.sleep = H.boolean(add, 'UnitAddSleepPerm')
        ust.sleep_perm = ust.sleep
    end)

    reg('UnitWakeUp', function(_, unit)
        local ust = unit_st(unit, 'UnitWakeUp')
        ust.sleep = false
        ust.sleep_perm = false
    end)

    reg('UnitCanSleep', function(_, unit)
        unit_st(unit, 'UnitCanSleep')
        return true
    end)

    reg('UnitCanSleepPerm', function(_, unit)
        unit_st(unit, 'UnitCanSleepPerm')
        return true
    end)

    reg('UnitIsSleeping', function(_, unit)
        local ust = unit_st(unit, 'UnitIsSleeping')
        return ust.sleep == true and ust.alive ~= false
    end)

    reg('UnitSuspendDecay', function(_, unit, suspend)
        unit_st(unit, 'UnitSuspendDecay').suspend_decay = H.boolean(suspend, 'UnitSuspendDecay')
    end)

    reg('UnitPauseTimedLife', function(_, unit, flag)
        unit_st(unit, 'UnitPauseTimedLife').timed_life_paused =
            H.boolean(flag, 'UnitPauseTimedLife')
    end)

    reg('UnitSetConstructionProgress', function(_, unit, percent)
        unit_st(unit, 'UnitSetConstructionProgress').construction_progress =
            clamp(H.integer(percent, 'UnitSetConstructionProgress'), 0, 100)
    end)

    reg('UnitSetUpgradeProgress', function(_, unit, percent)
        unit_st(unit, 'UnitSetUpgradeProgress').upgrade_progress =
            clamp(H.integer(percent, 'UnitSetUpgradeProgress'), 0, 100)
    end)

    -- =================================================================
    -- 伤害
    -- =================================================================
    reg('UnitDamageTarget', function(_, source, target, amount, attack, ranged,
                                     attack_type, damage_type, weapon_type)
        local src = H.opt_handle(ctx, source, 'unit', 'UnitDamageTarget')
        local state, widget_type = widget_state(target, 'UnitDamageTarget')
        local value = H.real(amount, 'UnitDamageTarget')
        -- 攻击方式/攻击类型/伤害类型/武器类型都不参与数值计算（没有对象数据）
        if widget_type == 'unit' then
            return apply_damage(src, target, value)
        elseif widget_type == 'destructable' then
            return damage_destructable(target, value)
        end
        return false -- 物品不能被伤害
    end)

    reg('UnitDamagePoint', function(_, source, delay, radius, x, y, amount, attack, ranged,
                                    attack_type, damage_type, weapon_type)
        local src = H.opt_handle(ctx, source, 'unit', 'UnitDamagePoint')
        local wait = math.max(0.0, H.real(delay, 'UnitDamagePoint'))
        local r = math.max(0.0, H.real(radius, 'UnitDamagePoint'))
        local px, py = H.real(x, 'UnitDamagePoint'), H.real(y, 'UnitDamagePoint')
        local value = math.max(0.0, H.real(amount, 'UnitDamagePoint'))
        local function apply()
            if src then
                local rec = ctx.handle:rec_of(src)
                if not rec or rec.destroyed then src = nil end
            end
            for unit, rec in ctx.handle:iter_alive 'unit' do
                local ust = rec.state
                if ust.alive ~= false and unit ~= src then
                    if distance_sq(ust.x, ust.y, px, py) <= r * r then
                        apply_damage(src, unit, value)
                    end
                end
            end
        end
        if wait <= 0.0 then
            apply()
        else
            ctx.sched:delay(wait, apply, 'UnitDamagePoint 延迟伤害')
        end
        return true
    end)

    -- =================================================================
    -- 技能（ability）
    -- =================================================================
    reg('UnitAddAbility', function(_, unit, ability_id)
        local ust = unit_st(unit, 'UnitAddAbility')
        local id = H.integer(ability_id, 'UnitAddAbility')
        ust.abilities = ust.abilities or {}
        if ust.abilities[id] ~= nil then return false end
        ust.abilities[id] = 1
        return true
    end)

    reg('UnitRemoveAbility', function(_, unit, ability_id)
        local ust = unit_st(unit, 'UnitRemoveAbility')
        local id = H.integer(ability_id, 'UnitRemoveAbility')
        if not ust.abilities or ust.abilities[id] == nil then return false end
        ust.abilities[id] = nil
        if ust.ability_permanent then ust.ability_permanent[id] = nil end
        return true
    end)

    reg('UnitMakeAbilityPermanent', function(_, unit, permanent, ability_id)
        local ust = unit_st(unit, 'UnitMakeAbilityPermanent')
        local id = H.integer(ability_id, 'UnitMakeAbilityPermanent')
        if not ust.abilities or ust.abilities[id] == nil then return false end
        ust.ability_permanent = ust.ability_permanent or {}
        ust.ability_permanent[id] = H.boolean(permanent, 'UnitMakeAbilityPermanent')
        return true
    end)

    reg('GetUnitAbilityLevel', function(_, unit, ability_id)
        local ust = unit_st(unit, 'GetUnitAbilityLevel')
        local id = H.integer(ability_id, 'GetUnitAbilityLevel')
        return math.tointeger((ust.abilities and ust.abilities[id]) or 0) or 0
    end)

    reg('SetUnitAbilityLevel', function(_, unit, ability_id, level)
        local ust = unit_st(unit, 'SetUnitAbilityLevel')
        local id = H.integer(ability_id, 'SetUnitAbilityLevel')
        if not ust.abilities or ust.abilities[id] == nil then return 0 end
        local new_level = math.max(1, H.integer(level, 'SetUnitAbilityLevel'))
        ust.abilities[id] = new_level
        return new_level
    end)

    reg('IncUnitAbilityLevel', function(_, unit, ability_id)
        local ust = unit_st(unit, 'IncUnitAbilityLevel')
        local id = H.integer(ability_id, 'IncUnitAbilityLevel')
        local level = ust.abilities and ust.abilities[id]
        if level == nil then return 0 end
        level = level + 1
        ust.abilities[id] = level
        return level
    end)

    -- 真实魔兽里 1 级技能再降级会移除技能；这里保持同样语义
    reg('DecUnitAbilityLevel', function(_, unit, ability_id)
        local ust = unit_st(unit, 'DecUnitAbilityLevel')
        local id = H.integer(ability_id, 'DecUnitAbilityLevel')
        local level = ust.abilities and ust.abilities[id]
        if level == nil then return 0 end
        if level <= 1 then
            ust.abilities[id] = nil
            return 0
        end
        ust.abilities[id] = level - 1
        return level - 1
    end)

    reg('UnitResetCooldown', function(_, unit)
        unit_st(unit, 'UnitResetCooldown').cooldown_reset_at = ctx.sched.now
    end)

    reg('SelectHeroSkill', function(_, hero, ability_id)
        local ust = unit_st(hero, 'SelectHeroSkill')
        local id = H.integer(ability_id, 'SelectHeroSkill')
        local points = math.tointeger(ust.skill_points or 0) or 0
        local level = ust.abilities and ust.abilities[id]
        if points <= 0 or level == nil then return end
        ust.skill_points = points - 1
        ust.abilities[id] = level + 1
    end)

    -- =================================================================
    -- 单位类型（unittype）
    -- =================================================================
    reg('UnitAddType', function(_, unit, unit_type)
        local ust = unit_st(unit, 'UnitAddType')
        local id = H.integer(unit_type, 'UnitAddType')
        ust.types = ust.types or {}
        if ust.types[id] then return false end
        ust.types[id] = true
        return true
    end)

    reg('UnitRemoveType', function(_, unit, unit_type)
        local ust = unit_st(unit, 'UnitRemoveType')
        local id = H.integer(unit_type, 'UnitRemoveType')
        if not ust.types or not ust.types[id] then return false end
        ust.types[id] = nil
        return true
    end)

    reg('IsUnitType', function(_, unit, unit_type)
        local ust = unit_st(unit, 'IsUnitType')
        return unit_has_type(ust, H.integer(unit_type, 'IsUnitType'))
    end)

    reg('IsUnitIdType', function(_, unit_id, unit_type)
        return unit_type_has_type(H.integer(unit_id, 'IsUnitIdType'),
            H.integer(unit_type, 'IsUnitIdType'))
    end)

    reg('IsHeroUnitId', function(_, unit_id)
        return ctx:unit_type_info(H.integer(unit_id, 'IsHeroUnitId')).hero == true
    end)

    -- =================================================================
    -- Buff（只模拟计时生命 buff；其它 buff 需要对象数据，暂不产生）
    -- =================================================================
    local function buff_matches(buff, remove_positive, remove_negative, magic, physical,
                                timed_life, aura, auto_dispel)
        if buff.timed_life then return timed_life == true end
        if buff.positive then
            if not remove_positive then return false end
        elseif not remove_negative then
            return false
        end
        if buff.magic and not magic then return false end
        if buff.physical and not physical then return false end
        if buff.aura and not aura then return false end
        if buff.auto_dispel and not auto_dispel then return false end
        return true
    end

    local function count_buffs(ust, matching)
        local count = 0
        for _, buff in ipairs(ust.buffs or {}) do
            if matching(buff) then count = count + 1 end
        end
        return count
    end

    reg('UnitRemoveBuffs', function(_, unit, remove_positive, remove_negative)
        local ust = unit_st(unit, 'UnitRemoveBuffs')
        local positive = H.boolean(remove_positive, 'UnitRemoveBuffs')
        local negative = H.boolean(remove_negative, 'UnitRemoveBuffs')
        local kept = {}
        for _, buff in ipairs(ust.buffs or {}) do
            -- UnitRemoveBuffs 不驱散计时生命 buff（与真实行为一致）
            if buff.timed_life or not buff_matches(buff, positive, negative, true, true, false, true, true) then
                kept[#kept + 1] = buff
            end
        end
        ust.buffs = kept
    end)

    reg('UnitRemoveBuffsEx', function(_, unit, remove_positive, remove_negative, magic,
                                      physical, timed_life, aura, auto_dispel)
        local ust = unit_st(unit, 'UnitRemoveBuffsEx')
        local positive = H.boolean(remove_positive, 'UnitRemoveBuffsEx')
        local negative = H.boolean(remove_negative, 'UnitRemoveBuffsEx')
        local want_magic = H.boolean(magic, 'UnitRemoveBuffsEx')
        local want_physical = H.boolean(physical, 'UnitRemoveBuffsEx')
        local want_timed = H.boolean(timed_life, 'UnitRemoveBuffsEx')
        local want_aura = H.boolean(aura, 'UnitRemoveBuffsEx')
        local want_auto = H.boolean(auto_dispel, 'UnitRemoveBuffsEx')
        local kept = {}
        for _, buff in ipairs(ust.buffs or {}) do
            if not buff_matches(buff, positive, negative, want_magic, want_physical,
                    want_timed, want_aura, want_auto) then
                kept[#kept + 1] = buff
            end
        end
        ust.buffs = kept
    end)

    reg('UnitCountBuffsEx', function(_, unit, remove_positive, remove_negative, magic,
                                     physical, timed_life, aura, auto_dispel)
        local ust = unit_st(unit, 'UnitCountBuffsEx')
        local positive = H.boolean(remove_positive, 'UnitCountBuffsEx')
        local negative = H.boolean(remove_negative, 'UnitCountBuffsEx')
        local want_magic = H.boolean(magic, 'UnitCountBuffsEx')
        local want_physical = H.boolean(physical, 'UnitCountBuffsEx')
        local want_timed = H.boolean(timed_life, 'UnitCountBuffsEx')
        local want_aura = H.boolean(aura, 'UnitCountBuffsEx')
        local want_auto = H.boolean(auto_dispel, 'UnitCountBuffsEx')
        return count_buffs(ust, function(buff)
            return buff_matches(buff, positive, negative, want_magic, want_physical,
                want_timed, want_aura, want_auto)
        end)
    end)

    reg('UnitHasBuffsEx', function(_, unit, remove_positive, remove_negative, magic,
                                   physical, timed_life, aura, auto_dispel)
        local ust = unit_st(unit, 'UnitHasBuffsEx')
        local positive = H.boolean(remove_positive, 'UnitHasBuffsEx')
        local negative = H.boolean(remove_negative, 'UnitHasBuffsEx')
        local want_magic = H.boolean(magic, 'UnitHasBuffsEx')
        local want_physical = H.boolean(physical, 'UnitHasBuffsEx')
        local want_timed = H.boolean(timed_life, 'UnitHasBuffsEx')
        local want_aura = H.boolean(aura, 'UnitHasBuffsEx')
        local want_auto = H.boolean(auto_dispel, 'UnitHasBuffsEx')
        return count_buffs(ust, function(buff)
            return buff_matches(buff, positive, negative, want_magic, want_physical,
                want_timed, want_aura, want_auto)
        end) > 0
    end)

    -- 计时生命：到期后单位死亡。暂停时用 0.25s 轮询（真实魔兽里计时生命暂停会保留剩余时间，
    -- 这里用轮询近似，注释说明差异）。
    reg('UnitApplyTimedLife', function(_, unit, buff_id, duration)
        local ust = unit_st(unit, 'UnitApplyTimedLife')
        local id = H.integer(buff_id, 'UnitApplyTimedLife')
        local life = math.max(0.0, H.real(duration, 'UnitApplyTimedLife'))
        ust.buffs = ust.buffs or {}
        local token = (ctx.timed_life_seq or 0) + 1
        ctx.timed_life_seq = token
        ust.buffs[#ust.buffs + 1] = {
            id = id,
            token = token,
            positive = true,
            negative = false,
            magic = true,
            physical = false,
            timed_life = true,
            aura = false,
            auto_dispel = false,
            expire = ctx.sched.now + life,
        }
        local function expire()
            local rec = ctx.handle:rec_of(unit)
            if not rec or rec.destroyed then return end
            local state = rec.state
            if not state or not state.alive then return end
            if state.timed_life_paused then
                ctx.sched:delay(0.25, expire, 'UnitApplyTimedLife 等待解除暂停')
                return
            end
            for index, buff in ipairs(state.buffs or {}) do
                if buff.token == token then
                    table.remove(state.buffs, index)
                    kill_unit(unit, nil)
                    return
                end
            end
        end
        if life <= 0.0 then
            expire()
        else
            ctx.sched:delay(life, expire, 'UnitApplyTimedLife')
        end
    end)

    -- =================================================================
    -- 单位关系 / 范围 / 选择 / 救援
    -- =================================================================
    reg('IsUnit', function(_, a, b)
        local ra = ctx.handle:rec_of(a)
        local rb = ctx.handle:rec_of(b)
        if not ra or not rb then return false end
        if ra.destroyed or rb.destroyed then return false end
        return ra.id == rb.id
    end)

    reg('IsUnitAlly', function(_, unit, player)
        local ust = unit_st(unit, 'IsUnitAlly')
        local ps = player_st(player, 'IsUnitAlly')
        local owner = ust.owner and ctx:player_state(ust.owner)
        return players_ally(owner, ps)
    end)

    reg('IsUnitEnemy', function(_, unit, player)
        local ust = unit_st(unit, 'IsUnitEnemy')
        local ps = player_st(player, 'IsUnitEnemy')
        local owner = ust.owner and ctx:player_state(ust.owner)
        if not owner then return true end
        return not players_ally(owner, ps)
    end)

    reg('IsUnitOwnedByPlayer', function(_, unit, player)
        local ust = unit_st(unit, 'IsUnitOwnedByPlayer')
        local ps = player_st(player, 'IsUnitOwnedByPlayer')
        local owner = ust.owner and ctx:player_state(ust.owner)
        return owner ~= nil and owner.index == ps.index
    end)

    reg('IsUnitIllusion', function(_, unit)
        return unit_st(unit, 'IsUnitIllusion').illusion == true
    end)

    reg('IsUnitLoaded', function(_, unit)
        return unit_st(unit, 'IsUnitLoaded').loaded == true
    end)

    reg('IsUnitInTransport', function(_, unit, transport)
        unit_st(unit, 'IsUnitInTransport')
        H.opt_handle(ctx, transport, 'unit', 'IsUnitInTransport')
        return false -- 不模拟运输单位
    end)

    reg('IsUnitInvisible', function(_, unit, player)
        unit_st(unit, 'IsUnitInvisible')
        H.opt_handle(ctx, player, 'player', 'IsUnitInvisible')
        return false -- 不模拟隐形/反隐
    end)

    reg('IsUnitSelected', function(_, unit, player)
        local ust = unit_st(unit, 'IsUnitSelected')
        if not ust.selected then return false end
        if player == nil or player == 0 then return true end
        local ps = player_st(player, 'IsUnitSelected')
        if ust.selected_by ~= nil then return ust.selected_by == ps.index end
        local owner = ust.owner and ctx:player_state(ust.owner)
        return owner ~= nil and owner.index == ps.index
    end)

    reg('IsUnitInRange', function(_, unit, other, distance)
        local a = unit_st(unit, 'IsUnitInRange')
        local b = unit_st(other, 'IsUnitInRange')
        local d = H.real(distance, 'IsUnitInRange')
        if d < 0.0 then d = 0.0 end
        return distance_sq(a.x, a.y, b.x, b.y) <= d * d
    end)

    reg('IsUnitInRangeXY', function(_, unit, x, y, distance)
        local ust = unit_st(unit, 'IsUnitInRangeXY')
        local d = math.max(0.0, H.real(distance, 'IsUnitInRangeXY'))
        return distance_sq(ust.x, ust.y, H.real(x, 'IsUnitInRangeXY'),
            H.real(y, 'IsUnitInRangeXY')) <= d * d
    end)

    reg('IsUnitInRangeLoc', function(_, unit, loc, distance)
        local ust = unit_st(unit, 'IsUnitInRangeLoc')
        local ls = H.state(ctx, loc, 'location', 'IsUnitInRangeLoc')
        local d = math.max(0.0, H.real(distance, 'IsUnitInRangeLoc'))
        return distance_sq(ust.x, ust.y, ls.x, ls.y) <= d * d
    end)

    reg('SetUnitRescuable', function(_, unit, player, flag)
        local ust = unit_st(unit, 'SetUnitRescuable')
        local ps = player_st(player, 'SetUnitRescuable')
        ust.rescuable = ust.rescuable or {}
        ust.rescuable[ps.index] = H.boolean(flag, 'SetUnitRescuable')
    end)

    reg('SetUnitRescueRange', function(_, unit, range)
        unit_st(unit, 'SetUnitRescueRange').rescue_range = H.real(range, 'SetUnitRescueRange')
    end)

    reg('SetUnitCreepGuard', function(_, unit, flag)
        unit_st(unit, 'SetUnitCreepGuard').creep_guard = H.boolean(flag, 'SetUnitCreepGuard')
    end)

    -- =================================================================
    -- 英雄
    -- =================================================================
    reg('GetHeroLevel', function(_, hero)
        local ust = unit_st(hero, 'GetHeroLevel')
        return math.tointeger(ust.level or 1) or 1
    end)

    reg('GetHeroXP', function(_, hero)
        return math.tointeger(unit_st(hero, 'GetHeroXP').exp or 0) or 0
    end)

    reg('SetHeroXP', function(_, hero, xp, show_eye_candy)
        local ust = unit_st(hero, 'SetHeroXP')
        ust.exp = math.max(0, H.integer(xp, 'SetHeroXP'))
        ust.exp_show = H.boolean(show_eye_candy, 'SetHeroXP')
    end)

    -- 差异：真实魔兽按英雄经验表自动升级，这里只累加经验值（升级用 SetHeroLevel）
    reg('AddHeroXP', function(_, hero, xp, show_eye_candy)
        local ust = unit_st(hero, 'AddHeroXP')
        if ust.suspend_xp then return end
        ust.exp = math.max(0, math.tointeger(ust.exp or 0) or 0)
            + math.max(0, H.integer(xp, 'AddHeroXP'))
        ust.exp_show = H.boolean(show_eye_candy, 'AddHeroXP')
    end)

    reg('GetHeroStr', function(_, hero)
        local ust = unit_st(hero, 'GetHeroStr')
        return math.tointeger((ust.attributes and ust.attributes.str) or 0) or 0
    end)

    reg('GetHeroAgi', function(_, hero)
        local ust = unit_st(hero, 'GetHeroAgi')
        return math.tointeger((ust.attributes and ust.attributes.agi) or 0) or 0
    end)

    reg('GetHeroInt', function(_, hero)
        local ust = unit_st(hero, 'GetHeroInt')
        return math.tointeger((ust.attributes and ust.attributes.int) or 0) or 0
    end)

    reg('SetHeroStr', function(_, hero, value, permanent)
        local ust = unit_st(hero, 'SetHeroStr')
        ust.attributes = ust.attributes or {}
        ust.attributes.str = math.max(1, H.integer(value, 'SetHeroStr'))
        ust.attributes.str_permanent = H.boolean(permanent, 'SetHeroStr')
    end)

    reg('SetHeroAgi', function(_, hero, value, permanent)
        local ust = unit_st(hero, 'SetHeroAgi')
        ust.attributes = ust.attributes or {}
        ust.attributes.agi = math.max(1, H.integer(value, 'SetHeroAgi'))
        ust.attributes.agi_permanent = H.boolean(permanent, 'SetHeroAgi')
    end)

    reg('SetHeroInt', function(_, hero, value, permanent)
        local ust = unit_st(hero, 'SetHeroInt')
        ust.attributes = ust.attributes or {}
        ust.attributes.int = math.max(1, H.integer(value, 'SetHeroInt'))
        ust.attributes.int_permanent = H.boolean(permanent, 'SetHeroInt')
    end)

    reg('GetHeroSkillPoints', function(_, hero)
        return math.tointeger(unit_st(hero, 'GetHeroSkillPoints').skill_points or 0) or 0
    end)

    reg('UnitModifySkillPoints', function(_, hero, delta)
        local ust = unit_st(hero, 'UnitModifySkillPoints')
        ust.skill_points = math.max(0,
            (math.tointeger(ust.skill_points or 0) or 0) + H.integer(delta, 'UnitModifySkillPoints'))
        return true
    end)

    -- 差异：真实魔兽 SetHeroLevel 同时按等级成长属性/生命/魔法；这里只改等级
    reg('SetHeroLevel', function(_, hero, level, show_eye_candy)
        local ust = unit_st(hero, 'SetHeroLevel')
        if not (ust.hero == true or unit_info(ust).hero == true) then return end
        ust.level = math.max(1, H.integer(level, 'SetHeroLevel'))
        ust.level_show = H.boolean(show_eye_candy, 'SetHeroLevel')
    end)

    reg('UnitStripHeroLevel', function(_, hero, how_many)
        local ust = unit_st(hero, 'UnitStripHeroLevel')
        if not (ust.hero == true or unit_info(ust).hero == true) then return false end
        local levels = math.max(1, H.integer(how_many, 'UnitStripHeroLevel'))
        local current = math.tointeger(ust.level or 1) or 1
        local target = math.max(1, current - levels)
        if target == current then return false end
        ust.level = target
        return true
    end)

    reg('GetHeroProperName', function(_, hero)
        local ust = unit_st(hero, 'GetHeroProperName')
        if type(ust.proper_name) == 'string' and ust.proper_name ~= '' then
            return ust.proper_name
        end
        if ust.proper_names and ust.proper_names[1] then return ust.proper_names[1] end
        local info = unit_info(ust)
        if info.proper_names and info.proper_names[1] then return info.proper_names[1] end
        if type(ust.name) == 'string' and ust.name ~= '' then return ust.name end
        return fourcc_string(ust.type_id)
    end)

    reg('ReviveHero', function(_, hero, x, y, do_eye_candy)
        local ust = unit_st(hero, 'ReviveHero')
        if ust.alive then return false end
        if not (ust.hero == true or unit_info(ust).hero == true) then return false end
        ust.alive = true
        ust.hp = ust.max_hp
        ust.mana = ust.max_mana
        move_unit(hero, ust, H.real(x, 'ReviveHero'), H.real(y, 'ReviveHero'), true)
        ust.revive_eye_candy = H.boolean(do_eye_candy, 'ReviveHero')
        return true
    end)

    reg('ReviveHeroLoc', function(_, hero, loc, do_eye_candy)
        local ust = unit_st(hero, 'ReviveHeroLoc')
        local ls = H.state(ctx, loc, 'location', 'ReviveHeroLoc')
        if ust.alive then return false end
        if not (ust.hero == true or unit_info(ust).hero == true) then return false end
        ust.alive = true
        ust.hp = ust.max_hp
        ust.mana = ust.max_mana
        move_unit(hero, ust, ls.x, ls.y, true)
        ust.revive_eye_candy = H.boolean(do_eye_candy, 'ReviveHeroLoc')
        return true
    end)

    reg('SuspendHeroXP', function(_, hero, flag)
        unit_st(hero, 'SuspendHeroXP').suspend_xp = H.boolean(flag, 'SuspendHeroXP')
    end)

    reg('IsSuspendedXP', function(_, hero)
        return unit_st(hero, 'IsSuspendedXP').suspend_xp == true
    end)

    -- =================================================================
    -- Widget 通用
    -- =================================================================
    reg('GetWidgetLife', function(_, widget)
        local state, widget_type = widget_state(widget, 'GetWidgetLife')
        if widget_type == 'unit' then return state.hp or 0.0 end
        if widget_type == 'destructable' then return state.life or 0.0 end
        return 0.0 -- 物品没有生命值（真实魔兽同样返回 0）
    end)

    reg('SetWidgetLife', function(_, widget, life)
        local state, widget_type = widget_state(widget, 'SetWidgetLife')
        local value = H.real(life, 'SetWidgetLife')
        if widget_type == 'unit' then
            state.hp = clamp(value, 0.0, state.max_hp or 0.0)
        elseif widget_type == 'destructable' then
            state.life = clamp(value, 0.0, state.max_life or 0.0)
            if state.life <= 0.0 then state.alive = false end
        end
        -- 物品无生命值，忽略
    end)

    reg('GetWidgetX', function(_, widget)
        local state = widget_state(widget, 'GetWidgetX')
        return state.x or 0.0
    end)

    reg('GetWidgetY', function(_, widget)
        local state = widget_state(widget, 'GetWidgetY')
        return state.y or 0.0
    end)

    -- =================================================================
    -- 物品
    -- 说明：没有物品对象数据，CreateItem 的初始充能固定为 1、等级 0；GetItemType 默认返回
    -- ITEM_TYPE_UNKNOWN，需要精确类型时请由脚本自行记录（本模块不提供注册接口）。
    -- =================================================================
    local function new_item_state(item_id, x, y)
        return {
            type_id = item_id,
            x = x + 0.0,
            y = y + 0.0,
            z = 0.0,
            charges = 1,
            level = 0,
            user_data = 0,
            visible = true,
            invulnerable = false,
            droppable = true,
            pawnable = true,
            drop_on_death = true,
            drop_id = 0,
            powerup = false,
            sellable = false,
            item_type = IT.UNKNOWN or 7,
            owner = nil,
            slot = nil,
            player = nil,
        }
    end

    reg('CreateItem', function(_, item_id, x, y)
        local id = H.integer(item_id, 'CreateItem')
        return ctx.handle:create('item', new_item_state(id,
            H.real(x, 'CreateItem'), H.real(y, 'CreateItem')))
    end)

    reg('RemoveItem', function(_, item)
        if item == nil or item == 0 then return end
        local rec = ctx.handle:rec_of(item)
        if not rec or rec.destroyed then return end
        if rec.type ~= 'item' then
            H.handle(ctx, item, 'item', 'RemoveItem')
            return
        end
        item_take(item)
        ctx.handle:destroy(item, 'RemoveItem')
    end)

    reg('GetItemTypeId', function(_, item)
        return item_st(item, 'GetItemTypeId').type_id
    end)

    reg('GetItemType', function(_, item)
        local ist = item_st(item, 'GetItemType')
        return math.tointeger(ist.item_type or (IT.UNKNOWN or 7)) or (IT.UNKNOWN or 7)
    end)

    reg('GetItemName', function(_, item)
        return fourcc_string(item_st(item, 'GetItemName').type_id)
    end)

    reg('GetItemX', function(_, item)
        return item_st(item, 'GetItemX').x
    end)

    reg('GetItemY', function(_, item)
        return item_st(item, 'GetItemY').y
    end)

    reg('SetItemPosition', function(_, item, x, y)
        local ist = item_st(item, 'SetItemPosition')
        ist.x, ist.y = H.real(x, 'SetItemPosition'), H.real(y, 'SetItemPosition')
    end)

    reg('GetItemPlayer', function(_, item)
        local ist = item_st(item, 'GetItemPlayer')
        if ist.owner then
            local ust = ctx:unit_state(ist.owner)
            if ust and ust.owner then return ust.owner end
        end
        return ist.player
    end)

    reg('SetItemPlayer', function(_, item, player, change_color)
        local ist = item_st(item, 'SetItemPlayer')
        local _, proxy = player_st(player, 'SetItemPlayer')
        ist.player = proxy
        ist.change_color = H.boolean(change_color, 'SetItemPlayer')
    end)

    reg('GetItemCharges', function(_, item)
        return math.tointeger(item_st(item, 'GetItemCharges').charges or 0) or 0
    end)

    reg('SetItemCharges', function(_, item, charges)
        item_st(item, 'SetItemCharges').charges = H.integer(charges, 'SetItemCharges')
    end)

    reg('GetItemLevel', function(_, item)
        return math.tointeger(item_st(item, 'GetItemLevel').level or 0) or 0
    end)

    reg('GetItemUserData', function(_, item)
        return math.tointeger(item_st(item, 'GetItemUserData').user_data or 0) or 0
    end)

    reg('SetItemUserData', function(_, item, data)
        item_st(item, 'SetItemUserData').user_data = H.integer(data, 'SetItemUserData')
    end)

    reg('SetItemVisible', function(_, item, show)
        item_st(item, 'SetItemVisible').visible = H.boolean(show, 'SetItemVisible')
    end)

    reg('IsItemVisible', function(_, item)
        return item_st(item, 'IsItemVisible').visible ~= false
    end)

    reg('SetItemInvulnerable', function(_, item, flag)
        item_st(item, 'SetItemInvulnerable').invulnerable = H.boolean(flag, 'SetItemInvulnerable')
    end)

    reg('IsItemInvulnerable', function(_, item)
        return item_st(item, 'IsItemInvulnerable').invulnerable == true
    end)

    reg('SetItemDroppable', function(_, item, flag)
        item_st(item, 'SetItemDroppable').droppable = H.boolean(flag, 'SetItemDroppable')
    end)

    reg('SetItemPawnable', function(_, item, flag)
        item_st(item, 'SetItemPawnable').pawnable = H.boolean(flag, 'SetItemPawnable')
    end)

    reg('IsItemPawnable', function(_, item)
        return item_st(item, 'IsItemPawnable').pawnable ~= false
    end)

    reg('SetItemDropOnDeath', function(_, item, flag)
        item_st(item, 'SetItemDropOnDeath').drop_on_death = H.boolean(flag, 'SetItemDropOnDeath')
    end)

    reg('SetItemDropID', function(_, item, unit_id)
        item_st(item, 'SetItemDropID').drop_id = H.integer(unit_id, 'SetItemDropID')
    end)

    reg('IsItemOwned', function(_, item)
        return item_st(item, 'IsItemOwned').owner ~= nil
    end)

    reg('IsItemPowerup', function(_, item)
        return item_st(item, 'IsItemPowerup').powerup == true
    end)

    reg('IsItemSellable', function(_, item)
        return item_st(item, 'IsItemSellable').sellable == true
    end)

    -- 以下三个按物品类型 id 判断的接口缺少对象数据，保守返回 false
    reg('IsItemIdPowerup', function(_, item_id)
        H.integer(item_id, 'IsItemIdPowerup')
        return false
    end)

    reg('IsItemIdPawnable', function(_, item_id)
        H.integer(item_id, 'IsItemIdPawnable')
        return false
    end)

    reg('IsItemIdSellable', function(_, item_id)
        H.integer(item_id, 'IsItemIdSellable')
        return false
    end)

    reg('SetItemTypeSlots', function(_, unit, slots)
        unit_st(unit, 'SetItemTypeSlots').item_type_slots = H.integer(slots, 'SetItemTypeSlots')
    end)

    reg('SetUnitTypeSlots', function(_, unit, slots)
        unit_st(unit, 'SetUnitTypeSlots').unit_type_slots = H.integer(slots, 'SetUnitTypeSlots')
    end)

    reg('UnitInventorySize', function(_, unit)
        return item_slots_of(unit_st(unit, 'UnitInventorySize'))
    end)

    reg('UnitAddItem', function(_, unit, item)
        local ust = unit_st(unit, 'UnitAddItem')
        item_st(item, 'UnitAddItem')
        return item_give(unit, ust, item, nil)
    end)

    -- 背包满时物品留在单位脚下（真实魔兽行为），调用方仍需要 RemoveItem
    reg('UnitAddItemById', function(_, unit, item_id)
        local ust = unit_st(unit, 'UnitAddItemById')
        local state = new_item_state(H.integer(item_id, 'UnitAddItemById'), ust.x, ust.y)
        local item = ctx.handle:create('item', state)
        item_give(unit, ust, item, nil)
        return item
    end)

    -- 差异：真实魔兽放不进指定槽位时物品会掉在地上；这里销毁刚创建的物品并返回 false，
    -- 避免脚本拿不到句柄、留下看不见的无主物品。
    reg('UnitAddItemToSlotById', function(_, unit, item_id, slot)
        local ust = unit_st(unit, 'UnitAddItemToSlotById')
        local state = new_item_state(H.integer(item_id, 'UnitAddItemToSlotById'), ust.x, ust.y)
        local item = ctx.handle:create('item', state)
        if not item_give(unit, ust, item, H.integer(slot, 'UnitAddItemToSlotById')) then
            ctx.handle:destroy(item, 'UnitAddItemToSlotById')
            return false
        end
        return true
    end)

    reg('UnitHasItem', function(_, unit, item)
        unit_st(unit, 'UnitHasItem')
        local ist = item_owned_by(unit, item)
        return ist ~= nil
    end)

    reg('UnitItemInSlot', function(_, unit, slot)
        local ust = unit_st(unit, 'UnitItemInSlot')
        local index = H.integer(slot, 'UnitItemInSlot')
        if index < 0 or index >= item_slots_of(ust) then return nil end
        local item = ust.items and ust.items[index]
        if item and ctx.handle:is_valid(item) then return item end
        return nil
    end)

    reg('UnitRemoveItem', function(_, unit, item)
        local ust = unit_st(unit, 'UnitRemoveItem')
        if not item_owned_by(unit, item) then return end
        item_drop(item, ust.x, ust.y)
    end)

    reg('UnitRemoveItemFromSlot', function(_, unit, slot)
        local ust = unit_st(unit, 'UnitRemoveItemFromSlot')
        local index = H.integer(slot, 'UnitRemoveItemFromSlot')
        if index < 0 or index >= item_slots_of(ust) then return nil end
        local item = ust.items and ust.items[index]
        if not item or not ctx.handle:is_valid(item) then return nil end
        item_drop(item, ust.x, ust.y)
        return item
    end)

    reg('UnitDropItemPoint', function(_, unit, item, x, y)
        local ust = unit_st(unit, 'UnitDropItemPoint')
        item_st(item, 'UnitDropItemPoint')
        if not item_owned_by(unit, item) then return false end
        return item_drop(item, H.real(x, 'UnitDropItemPoint'), H.real(y, 'UnitDropItemPoint'))
    end)

    reg('UnitDropItemTarget', function(_, unit, item, target)
        local ust = unit_st(unit, 'UnitDropItemTarget')
        item_st(item, 'UnitDropItemTarget')
        local target_state, target_type, target_proxy = widget_state(target, 'UnitDropItemTarget')
        if not item_owned_by(unit, item) then return false end
        if target_type == 'unit' then
            local target_ust = ctx:unit_state(target_proxy)
            if target_ust and item_give(target_proxy, target_ust, item, nil) then
                return true
            end
            return item_drop(item, target_state.x, target_state.y)
        end
        return item_drop(item, target_state.x or ust.x, target_state.y or ust.y)
    end)

    -- 真实魔兽里 UnitDropItemSlot 是“丢弃到指定物品栏槽位/地面”的动画接口，语义比较模糊；
    -- 这里实现为“把物品移动到单位背包的指定空槽”，槽位非法时返回 false。
    reg('UnitDropItemSlot', function(_, unit, item, slot)
        local ust = unit_st(unit, 'UnitDropItemSlot')
        item_st(item, 'UnitDropItemSlot')
        if not item_owned_by(unit, item) then return false end
        return item_give(unit, ust, item, H.integer(slot, 'UnitDropItemSlot'))
    end)

    local function item_use(unit, item, where)
        local ust = unit_st(unit, where)
        item_st(item, where)
        local ist = item_owned_by(unit, item)
        if not ist then return false end
        if not ust.alive then return false end
        ist.last_use = ctx.sched.now
        ust.order = {
            kind = 'use_item',
            item = item,
            time = ctx.sched.now,
        }
        return true
    end

    reg('UnitUseItem', function(_, unit, item)
        return item_use(unit, item, 'UnitUseItem')
    end)

    reg('UnitUseItemPoint', function(_, unit, item, x, y)
        local ok = item_use(unit, item, 'UnitUseItemPoint')
        if ok then
            local ist = item_state_of(item)
            if ist then
                ist.last_use_x, ist.last_use_y = H.real(x, 'UnitUseItemPoint'),
                    H.real(y, 'UnitUseItemPoint')
            end
        end
        return ok
    end)

    reg('UnitUseItemTarget', function(_, unit, item, target)
        local ok = item_use(unit, item, 'UnitUseItemTarget')
        local proxy = H.handle(ctx, target, 'widget', 'UnitUseItemTarget')
        if ok then
            local ist = item_state_of(item)
            if ist then ist.last_use_target = proxy end
        end
        return ok
    end)

    reg('EnumItemsInRect', function(_, rect, filter, action)
        local rs = H.state(ctx, rect, 'rect', 'EnumItemsInRect')
        local fn = boolexpr_fn(filter, 'EnumItemsInRect')
        local act = H.code(ctx, action, 'EnumItemsInRect')
        local list = {}
        for item, rec in ctx.handle:iter_alive 'item' do
            local state = rec.state
            if state.x >= rs.minx and state.x <= rs.maxx
                and state.y >= rs.miny and state.y <= rs.maxy then
                list[#list + 1] = item
            end
        end
        for _, item in ipairs(list) do
            if filter_pass(fn, 'filter_item', item, 'EnumItemsInRect') then
                if act then run_enum_action(act, 'enum_item', item, 'EnumItemsInRect') end
            end
        end
    end)

    -- =================================================================
    -- 可破坏物
    -- =================================================================
    local function new_destructable_state(type_id, x, y, z, facing, scale, variation, dead)
        local life = dead and 0.0 or 100.0
        return {
            type_id = type_id,
            x = x + 0.0,
            y = y + 0.0,
            z = (z or 0.0) + 0.0,
            facing = wrap_facing(facing + 0.0),
            scale = (scale or 1.0) + 0.0,
            variation = variation or 0,
            life = life,
            max_life = 100.0,
            alive = not dead,
            invulnerable = false,
            visible = true,
            occluder_height = 0.0,
            animation = dead and 'death' or '',
            animation_speed = 1.0,
        }
    end

    local function create_destructable(type_id, x, y, z, facing, scale, variation, dead)
        return ctx.handle:create('destructable', new_destructable_state(type_id,
            x, y, z, facing, scale, variation, dead))
    end

    reg('CreateDestructable', function(_, object_id, x, y, facing, scale, variation)
        return create_destructable(H.integer(object_id, 'CreateDestructable'),
            H.real(x, 'CreateDestructable'), H.real(y, 'CreateDestructable'), 0.0,
            H.real(facing, 'CreateDestructable'), H.real(scale, 'CreateDestructable', 1.0),
            H.integer(variation, 'CreateDestructable'), false)
    end)

    reg('CreateDestructableZ', function(_, object_id, x, y, z, facing, scale, variation)
        return create_destructable(H.integer(object_id, 'CreateDestructableZ'),
            H.real(x, 'CreateDestructableZ'), H.real(y, 'CreateDestructableZ'),
            H.real(z, 'CreateDestructableZ'), H.real(facing, 'CreateDestructableZ'),
            H.real(scale, 'CreateDestructableZ', 1.0),
            H.integer(variation, 'CreateDestructableZ'), false)
    end)

    reg('CreateDeadDestructable', function(_, object_id, x, y, facing, scale, variation)
        return create_destructable(H.integer(object_id, 'CreateDeadDestructable'),
            H.real(x, 'CreateDeadDestructable'), H.real(y, 'CreateDeadDestructable'), 0.0,
            H.real(facing, 'CreateDeadDestructable'),
            H.real(scale, 'CreateDeadDestructable', 1.0),
            H.integer(variation, 'CreateDeadDestructable'), true)
    end)

    reg('CreateDeadDestructableZ', function(_, object_id, x, y, z, facing, scale, variation)
        return create_destructable(H.integer(object_id, 'CreateDeadDestructableZ'),
            H.real(x, 'CreateDeadDestructableZ'), H.real(y, 'CreateDeadDestructableZ'),
            H.real(z, 'CreateDeadDestructableZ'), H.real(facing, 'CreateDeadDestructableZ'),
            H.real(scale, 'CreateDeadDestructableZ', 1.0),
            H.integer(variation, 'CreateDeadDestructableZ'), true)
    end)

    reg('RemoveDestructable', function(_, d)
        if d == nil or d == 0 then return end
        local rec = ctx.handle:rec_of(d)
        if not rec or rec.destroyed then return end
        if rec.type ~= 'destructable' then
            H.handle(ctx, d, 'destructable', 'RemoveDestructable')
            return
        end
        ctx.handle:destroy(d, 'RemoveDestructable')
    end)

    reg('KillDestructable', function(_, d)
        dest_st(d, 'KillDestructable')
        kill_destructable(d)
    end)

    reg('GetDestructableTypeId', function(_, d)
        return dest_st(d, 'GetDestructableTypeId').type_id
    end)

    reg('GetDestructableName', function(_, d)
        return fourcc_string(dest_st(d, 'GetDestructableName').type_id)
    end)

    reg('GetDestructableLife', function(_, d)
        return dest_st(d, 'GetDestructableLife').life
    end)

    reg('SetDestructableLife', function(_, d, life)
        local ds = dest_st(d, 'SetDestructableLife')
        ds.life = clamp(H.real(life, 'SetDestructableLife'), 0.0, ds.max_life)
        ds.alive = ds.life > 0.0
    end)

    reg('GetDestructableMaxLife', function(_, d)
        return dest_st(d, 'GetDestructableMaxLife').max_life
    end)

    reg('SetDestructableMaxLife', function(_, d, max_life)
        local ds = dest_st(d, 'SetDestructableMaxLife')
        ds.max_life = math.max(0.0, H.real(max_life, 'SetDestructableMaxLife'))
        if ds.life > ds.max_life then ds.life = ds.max_life end
    end)

    reg('GetDestructableX', function(_, d)
        return dest_st(d, 'GetDestructableX').x
    end)

    reg('GetDestructableY', function(_, d)
        return dest_st(d, 'GetDestructableY').y
    end)

    reg('GetDestructableOccluderHeight', function(_, d)
        return dest_st(d, 'GetDestructableOccluderHeight').occluder_height or 0.0
    end)

    reg('SetDestructableOccluderHeight', function(_, d, height)
        dest_st(d, 'SetDestructableOccluderHeight').occluder_height =
            H.real(height, 'SetDestructableOccluderHeight')
    end)

    reg('IsDestructableInvulnerable', function(_, d)
        return dest_st(d, 'IsDestructableInvulnerable').invulnerable == true
    end)

    reg('SetDestructableInvulnerable', function(_, d, flag)
        dest_st(d, 'SetDestructableInvulnerable').invulnerable =
            H.boolean(flag, 'SetDestructableInvulnerable')
    end)

    reg('ShowDestructable', function(_, d, show)
        dest_st(d, 'ShowDestructable').visible = H.boolean(show, 'ShowDestructable')
    end)

    reg('SetDestructableAnimation', function(_, d, animation)
        dest_st(d, 'SetDestructableAnimation').animation =
            H.string(animation, 'SetDestructableAnimation')
    end)

    reg('QueueDestructableAnimation', function(_, d, animation)
        local ds = dest_st(d, 'QueueDestructableAnimation')
        local name = H.string(animation, 'QueueDestructableAnimation')
        ds.animation_queue = ds.animation_queue or {}
        ds.animation_queue[#ds.animation_queue + 1] = name
    end)

    reg('SetDestructableAnimationSpeed', function(_, d, speed)
        dest_st(d, 'SetDestructableAnimationSpeed').animation_speed =
            H.real(speed, 'SetDestructableAnimationSpeed')
    end)

    reg('DestructableRestoreLife', function(_, d, life, birth)
        local ds = dest_st(d, 'DestructableRestoreLife')
        ds.life = clamp(H.real(life, 'DestructableRestoreLife'), 0.0, ds.max_life)
        ds.alive = ds.life > 0.0
        if H.boolean(birth, 'DestructableRestoreLife') then
            ds.animation = 'birth'
        else
            ds.animation = ds.alive and 'stand' or 'death'
        end
    end)

    reg('EnumDestructablesInRect', function(_, rect, filter, action)
        local rs = H.state(ctx, rect, 'rect', 'EnumDestructablesInRect')
        local fn = boolexpr_fn(filter, 'EnumDestructablesInRect')
        local act = H.code(ctx, action, 'EnumDestructablesInRect')
        local list = {}
        for d, rec in ctx.handle:iter_alive 'destructable' do
            local state = rec.state
            if state.x >= rs.minx and state.x <= rs.maxx
                and state.y >= rs.miny and state.y <= rs.maxy then
                list[#list + 1] = d
            end
        end
        for _, d in ipairs(list) do
            if filter_pass(fn, 'filter_destructable', d, 'EnumDestructablesInRect') then
                if act then run_enum_action(act, 'enum_destructable', d, 'EnumDestructablesInRect') end
            end
        end
    end)

    -- =================================================================
    -- 命令（order）
    -- =================================================================
    reg('IssueImmediateOrder', function(_, unit, order)
        local ust = unit_st(unit, 'IssueImmediateOrder')
        local name = H.string(order, 'IssueImmediateOrder')
        return do_immediate_order(unit, ust, order_string_id(name), name)
    end)

    reg('IssueImmediateOrderById', function(_, unit, order_id)
        local ust = unit_st(unit, 'IssueImmediateOrderById')
        return do_immediate_order(unit, ust, H.integer(order_id, 'IssueImmediateOrderById'), nil)
    end)

    reg('IssuePointOrder', function(_, unit, order, x, y)
        local ust = unit_st(unit, 'IssuePointOrder')
        local name = H.string(order, 'IssuePointOrder')
        return do_point_order(unit, ust, order_string_id(name), name,
            H.real(x, 'IssuePointOrder'), H.real(y, 'IssuePointOrder'))
    end)

    reg('IssuePointOrderById', function(_, unit, order_id, x, y)
        local ust = unit_st(unit, 'IssuePointOrderById')
        return do_point_order(unit, ust, H.integer(order_id, 'IssuePointOrderById'), nil,
            H.real(x, 'IssuePointOrderById'), H.real(y, 'IssuePointOrderById'))
    end)

    reg('IssuePointOrderLoc', function(_, unit, order, loc)
        local ust = unit_st(unit, 'IssuePointOrderLoc')
        local ls = H.state(ctx, loc, 'location', 'IssuePointOrderLoc')
        local name = H.string(order, 'IssuePointOrderLoc')
        return do_point_order(unit, ust, order_string_id(name), name, ls.x, ls.y)
    end)

    reg('IssuePointOrderByIdLoc', function(_, unit, order_id, loc)
        local ust = unit_st(unit, 'IssuePointOrderByIdLoc')
        local ls = H.state(ctx, loc, 'location', 'IssuePointOrderByIdLoc')
        return do_point_order(unit, ust, H.integer(order_id, 'IssuePointOrderByIdLoc'), nil, ls.x, ls.y)
    end)

    reg('IssueTargetOrder', function(_, unit, order, target)
        local ust = unit_st(unit, 'IssueTargetOrder')
        local proxy = H.handle(ctx, target, 'widget', 'IssueTargetOrder')
        local name = H.string(order, 'IssueTargetOrder')
        return do_target_order(unit, ust, order_string_id(name), name, proxy)
    end)

    reg('IssueTargetOrderById', function(_, unit, order_id, target)
        local ust = unit_st(unit, 'IssueTargetOrderById')
        local proxy = H.handle(ctx, target, 'widget', 'IssueTargetOrderById')
        return do_target_order(unit, ust, H.integer(order_id, 'IssueTargetOrderById'), nil, proxy)
    end)

    reg('IssueInstantPointOrder', function(_, unit, order, x, y, instant_target)
        local ust = unit_st(unit, 'IssueInstantPointOrder')
        H.opt_handle(ctx, instant_target, 'widget', 'IssueInstantPointOrder')
        local name = H.string(order, 'IssueInstantPointOrder')
        return do_point_order(unit, ust, order_string_id(name), name,
            H.real(x, 'IssueInstantPointOrder'), H.real(y, 'IssueInstantPointOrder'))
    end)

    reg('IssueInstantPointOrderById', function(_, unit, order_id, x, y, instant_target)
        local ust = unit_st(unit, 'IssueInstantPointOrderById')
        H.opt_handle(ctx, instant_target, 'widget', 'IssueInstantPointOrderById')
        return do_point_order(unit, ust, H.integer(order_id, 'IssueInstantPointOrderById'), nil,
            H.real(x, 'IssueInstantPointOrderById'), H.real(y, 'IssueInstantPointOrderById'))
    end)

    reg('IssueInstantTargetOrder', function(_, unit, order, target, instant_target)
        local ust = unit_st(unit, 'IssueInstantTargetOrder')
        local proxy = H.handle(ctx, target, 'widget', 'IssueInstantTargetOrder')
        H.opt_handle(ctx, instant_target, 'widget', 'IssueInstantTargetOrder')
        local name = H.string(order, 'IssueInstantTargetOrder')
        return do_target_order(unit, ust, order_string_id(name), name, proxy)
    end)

    reg('IssueInstantTargetOrderById', function(_, unit, order_id, target, instant_target)
        local ust = unit_st(unit, 'IssueInstantTargetOrderById')
        local proxy = H.handle(ctx, target, 'widget', 'IssueInstantTargetOrderById')
        H.opt_handle(ctx, instant_target, 'widget', 'IssueInstantTargetOrderById')
        return do_target_order(unit, ust,
            H.integer(order_id, 'IssueInstantTargetOrderById'), nil, proxy)
    end)

    reg('IssueNeutralImmediateOrder', function(_, player, neutral, unit_to_build)
        player_st(player, 'IssueNeutralImmediateOrder')
        local ust = unit_st(neutral, 'IssueNeutralImmediateOrder')
        local name = H.string(unit_to_build, 'IssueNeutralImmediateOrder')
        return do_immediate_order(neutral, ust, fourcc(name), name)
    end)

    reg('IssueNeutralImmediateOrderById', function(_, player, neutral, unit_id)
        player_st(player, 'IssueNeutralImmediateOrderById')
        local ust = unit_st(neutral, 'IssueNeutralImmediateOrderById')
        return do_immediate_order(neutral, ust, H.integer(unit_id, 'IssueNeutralImmediateOrderById'), nil)
    end)

    reg('IssueNeutralPointOrder', function(_, player, neutral, unit_to_build, x, y)
        player_st(player, 'IssueNeutralPointOrder')
        local ust = unit_st(neutral, 'IssueNeutralPointOrder')
        local name = H.string(unit_to_build, 'IssueNeutralPointOrder')
        return do_point_order(neutral, ust, fourcc(name), name,
            H.real(x, 'IssueNeutralPointOrder'), H.real(y, 'IssueNeutralPointOrder'))
    end)

    reg('IssueNeutralPointOrderById', function(_, player, neutral, unit_id, x, y)
        player_st(player, 'IssueNeutralPointOrderById')
        local ust = unit_st(neutral, 'IssueNeutralPointOrderById')
        return do_point_order(neutral, ust, H.integer(unit_id, 'IssueNeutralPointOrderById'), nil,
            H.real(x, 'IssueNeutralPointOrderById'), H.real(y, 'IssueNeutralPointOrderById'))
    end)

    reg('IssueNeutralTargetOrder', function(_, player, neutral, unit_to_build, target)
        player_st(player, 'IssueNeutralTargetOrder')
        local ust = unit_st(neutral, 'IssueNeutralTargetOrder')
        local proxy = H.handle(ctx, target, 'widget', 'IssueNeutralTargetOrder')
        local name = H.string(unit_to_build, 'IssueNeutralTargetOrder')
        return do_target_order(neutral, ust, fourcc(name), name, proxy)
    end)

    reg('IssueNeutralTargetOrderById', function(_, player, neutral, unit_id, target)
        player_st(player, 'IssueNeutralTargetOrderById')
        local ust = unit_st(neutral, 'IssueNeutralTargetOrderById')
        local proxy = H.handle(ctx, target, 'widget', 'IssueNeutralTargetOrderById')
        return do_target_order(neutral, ust, H.integer(unit_id, 'IssueNeutralTargetOrderById'),
            nil, proxy)
    end)

    reg('IssueBuildOrder', function(_, peon, unit_to_build, x, y)
        local ust = unit_st(peon, 'IssueBuildOrder')
        local name = H.string(unit_to_build, 'IssueBuildOrder')
        -- 建造命令的 order id 是“要建造的单位类型 id”（与真实魔兽一致）
        return do_point_order(peon, ust, fourcc(name), 'build',
            H.real(x, 'IssueBuildOrder'), H.real(y, 'IssueBuildOrder'))
    end)

    reg('IssueBuildOrderById', function(_, peon, unit_id, x, y)
        local ust = unit_st(peon, 'IssueBuildOrderById')
        return do_point_order(peon, ust, H.integer(unit_id, 'IssueBuildOrderById'), 'build',
            H.real(x, 'IssueBuildOrderById'), H.real(y, 'IssueBuildOrderById'))
    end)

    -- 单位组命令：逐个对组内单位下发命令；任一成功即返回 true
    reg('GroupImmediateOrder', function(_, group, order)
        local name = H.string(order, 'GroupImmediateOrder')
        local order_id = order_string_id(name)
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupImmediateOrder')) do
            local ust = ctx:unit_state(unit)
            if ust and do_immediate_order(unit, ust, order_id, name) then any = true end
        end
        return any
    end)

    reg('GroupImmediateOrderById', function(_, group, order_id)
        local id = H.integer(order_id, 'GroupImmediateOrderById')
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupImmediateOrderById')) do
            local ust = ctx:unit_state(unit)
            if ust and do_immediate_order(unit, ust, id, nil) then any = true end
        end
        return any
    end)

    reg('GroupPointOrder', function(_, group, order, x, y)
        local name = H.string(order, 'GroupPointOrder')
        local order_id = order_string_id(name)
        local px, py = H.real(x, 'GroupPointOrder'), H.real(y, 'GroupPointOrder')
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupPointOrder')) do
            local ust = ctx:unit_state(unit)
            if ust and do_point_order(unit, ust, order_id, name, px, py) then any = true end
        end
        return any
    end)

    reg('GroupPointOrderById', function(_, group, order_id, x, y)
        local id = H.integer(order_id, 'GroupPointOrderById')
        local px, py = H.real(x, 'GroupPointOrderById'), H.real(y, 'GroupPointOrderById')
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupPointOrderById')) do
            local ust = ctx:unit_state(unit)
            if ust and do_point_order(unit, ust, id, nil, px, py) then any = true end
        end
        return any
    end)

    reg('GroupPointOrderLoc', function(_, group, order, loc)
        local ls = H.state(ctx, loc, 'location', 'GroupPointOrderLoc')
        local name = H.string(order, 'GroupPointOrderLoc')
        local order_id = order_string_id(name)
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupPointOrderLoc')) do
            local ust = ctx:unit_state(unit)
            if ust and do_point_order(unit, ust, order_id, name, ls.x, ls.y) then any = true end
        end
        return any
    end)

    reg('GroupPointOrderByIdLoc', function(_, group, order_id, loc)
        local ls = H.state(ctx, loc, 'location', 'GroupPointOrderByIdLoc')
        local id = H.integer(order_id, 'GroupPointOrderByIdLoc')
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupPointOrderByIdLoc')) do
            local ust = ctx:unit_state(unit)
            if ust and do_point_order(unit, ust, id, nil, ls.x, ls.y) then any = true end
        end
        return any
    end)

    reg('GroupTargetOrder', function(_, group, order, target)
        local proxy = H.handle(ctx, target, 'widget', 'GroupTargetOrder')
        local name = H.string(order, 'GroupTargetOrder')
        local order_id = order_string_id(name)
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupTargetOrder')) do
            local ust = ctx:unit_state(unit)
            if ust and do_target_order(unit, ust, order_id, name, proxy) then any = true end
        end
        return any
    end)

    reg('GroupTargetOrderById', function(_, group, order_id, target)
        local proxy = H.handle(ctx, target, 'widget', 'GroupTargetOrderById')
        local id = H.integer(order_id, 'GroupTargetOrderById')
        local any = false
        for _, unit in ipairs(group_units(group, 'GroupTargetOrderById')) do
            local ust = ctx:unit_state(unit)
            if ust and do_target_order(unit, ust, id, nil, proxy) then any = true end
        end
        return any
    end)

    -- =================================================================
    -- 命令 id 与事件响应
    -- =================================================================
    reg('OrderId', function(_, order_string)
        return fourcc(H.string(order_string, 'OrderId'))
    end)

    reg('UnitId', function(_, unit_string)
        return fourcc(H.string(unit_string, 'UnitId'))
    end)

    reg('AbilityId', function(_, ability_string)
        return fourcc(H.string(ability_string, 'AbilityId'))
    end)

    reg('GetOrderedUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetOrderPointLoc', function()
        local data = ev_data()
        return new_location(data.x or 0.0, data.y or 0.0, 0.0)
    end)

    reg('GetDyingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetKillingUnit', function()
        return ev_data().killing_unit
    end)

    reg('GetDecayingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetAttacker', function()
        local data = ev_data()
        return data.attacker or data.source
    end)

    reg('GetBuyingUnit', function()
        local data = ev_data()
        return data.buying_unit or data.unit or ev_unit()
    end)

    reg('GetSellingUnit', function()
        local data = ev_data()
        return data.selling_unit or data.unit or ev_unit()
    end)

    reg('GetSoldUnit', function()
        return ev_data().sold_unit
    end)

    reg('GetSoldItem', function()
        return ev_data().sold_item
    end)

    reg('GetManipulatedItem', function()
        return ev_data().item
    end)

    reg('GetManipulatingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetTriggerDestructable', function()
        local e = ctx.current_event
        local widget = (e and e.widget) or ev_data().widget
        if widget and ctx.handle:type_of(widget) == 'destructable' then return widget end
        return nil
    end)

    reg('GetSummoningUnit', function()
        local data = ev_data()
        return data.summoning_unit or data.source or data.unit
    end)

    reg('GetSummonedUnit', function()
        return ev_data().summoned_unit
    end)

    reg('GetTrainedUnit', function()
        return ev_data().trained_unit
    end)

    reg('GetTrainedUnitType', function()
        return math.tointeger(ev_data().trained_unit_type or 0) or 0
    end)

    reg('GetResearchingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetResearched', function()
        return math.tointeger(ev_data().researched or 0) or 0
    end)

    reg('GetDetectedUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetLoadedUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetTransportUnit', function()
        return ev_data().transport
    end)

    reg('GetCancelledStructure', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetConstructedStructure', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetConstructingStructure', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetChangingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetChangingUnitPrevOwner', function()
        return ev_data().prev_owner
    end)

    reg('GetLearningUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetLearnedSkill', function()
        return math.tointeger(ev_data().learned_skill or 0) or 0
    end)

    reg('GetLearnedSkillLevel', function()
        return math.tointeger(ev_data().learned_skill_level or 0) or 0
    end)

    reg('GetLevelingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetRevivingUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetRevivableUnit', function()
        return ev_data().unit or ev_unit()
    end)

    reg('GetRescuer', function()
        local data = ev_data()
        return data.rescuer or data.unit
    end)

    reg('GetWinningPlayer', function()
        return ev_data().player
    end)

    reg('GetTournamentScore', function(_, player)
        player_st(player, 'GetTournamentScore')
        return math.tointeger(ev_data().score or 0) or 0
    end)

    reg('GetEventPlayerState', function()
        return math.tointeger(ev_data().player_state or 0) or 0
    end)

    -- =================================================================
    -- 传送门（Waygate）
    -- =================================================================
    reg('WaygateSetDestination', function(_, waygate, x, y)
        local ust = unit_st(waygate, 'WaygateSetDestination')
        ust.waygate_x, ust.waygate_y = H.real(x, 'WaygateSetDestination'),
            H.real(y, 'WaygateSetDestination')
    end)

    reg('WaygateGetDestinationX', function(_, waygate)
        return unit_st(waygate, 'WaygateGetDestinationX').waygate_x or 0.0
    end)

    reg('WaygateGetDestinationY', function(_, waygate)
        return unit_st(waygate, 'WaygateGetDestinationY').waygate_y or 0.0
    end)

    reg('WaygateActivate', function(_, waygate, activate)
        unit_st(waygate, 'WaygateActivate').waygate_active = H.boolean(activate, 'WaygateActivate')
    end)

    reg('WaygateIsActive', function(_, waygate)
        return unit_st(waygate, 'WaygateIsActive').waygate_active == true
    end)

    -- =================================================================
    -- 注册
    -- =================================================================
    api:impls_table('jass.common', common)

    -- Blizzard.j（jass.code）里有同名包装时一并提供，已有实现不覆盖
    local code_db = api.db and api.db.modules and api.db.modules['jass.code']
    local code_count = 0
    if code_db then
        for name, fn in pairs(common) do
            if code_db.functions[name] and not api:impl_of('jass.code', name) then
                api:impl('jass.code', name, fn)
                code_count = code_count + 1
            end
        end
    end

    local total = 0
    for _ in pairs(common) do total = total + 1 end
    ctx.common_unit_skipped = skipped
    ctx.common_unit_registered = total
    ctx.common_unit_code_registered = code_count
    return common
end

return R
