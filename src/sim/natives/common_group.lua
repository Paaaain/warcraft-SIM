-- sim/natives/common_group.lua — 单位组 / 点 / 矩形 / 区域 / 可点击物 / 枚举
local H = require 'sim.check'
local U = require 'sim.util'

local R = {}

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

local function call_filter(ctx, fn, unit, where)
    if not fn then return true end
    local saved = ctx.filter_unit
    ctx.filter_unit = unit
    local ok, pass = xpcall(fn, function(e)
        return debug.traceback(tostring(e), 2)
    end)
    ctx.filter_unit = saved
    if not ok then
        ctx.errors:capture('runtime', pass, { origin = where .. ' 的过滤回调' })
        return false
    end
    return pass and true or false
end

local function group_state(ctx, group, where)
    return H.state(ctx, group, 'group', where)
end

local function group_add(state, unit, unit_id)
    if state.set[unit_id] then return end
    state.set[unit_id] = true
    state.list[#state.list + 1] = unit
end

local function group_remove(state, unit_id)
    if not state.set[unit_id] then return end
    state.set[unit_id] = nil
    for i, u in ipairs(state.list) do
        if ctx and false then end
        if u == nil then
            table.remove(state.list, i)
            return
        end
    end
end

-- Group membership lives in the VM. `state.list` / `state.set` remain
-- transparent proxies so common_group/bj/code_ext/JAPI keep their existing
-- read/write patterns; assigning `{}` to either clears the VM membership.
local function make_group_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local list_proxy = setmetatable({}, {
        __len = function()
            return vm:group_list_len(handle_id)
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            local unit_id = vm:group_list_get(handle_id, index)
            if unit_id == nil then return nil end
            local rec = ctx.handle:rec_of(unit_id)
            return rec and ctx.handle:wrap(rec) or nil
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:group_list_remove(handle_id, index)
                return
            end
            local unit_id = ctx.handle:id_of(value)
            if unit_id and unit_id ~= 0 then
                vm:group_list_set(handle_id, index, unit_id)
            end
        end,
    })
    local set_proxy = setmetatable({}, {
        __index = function(_, unit_id)
            return vm:group_contains(handle_id, unit_id)
        end,
        __newindex = function(_, unit_id, value)
            vm:group_set(handle_id, unit_id, value and true or false)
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

-- Region rects live in the VM as ordered snapshots; state.rects stays a
-- compatible list proxy (ipairs / table.remove / append) for context hit tests
-- and the existing common_group/bj/code_ext code.
local function make_region_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local rects_proxy = setmetatable({}, {
        __len = function()
            return vm:region_list_len(handle_id)
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            local minx, miny, maxx, maxy = vm:region_list_get(handle_id, index)
            if minx == nil then return nil end
            return { minx = minx, miny = miny, maxx = maxx, maxy = maxy }
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:region_list_remove(handle_id, index)
                return
            end
            if type(value) ~= 'table' then return end
            vm:region_list_set(handle_id, index,
                value.minx, value.miny, value.maxx, value.maxy)
        end,
    })
    return setmetatable({ cells = {} }, {
        __index = function(t, key)
            if key == 'rects' then return rects_proxy end
            return rawget(t, key)
        end,
        __newindex = function(t, key, value)
            if key == 'rects' then
                vm:region_clear(handle_id)
                return
            end
            rawset(t, key, value)
        end,
    })
end

-- Rect coordinates live in the VM; the old state.minx/miny/maxx/maxy view is a
-- property proxy so common_group/bj/code_ext/context code keeps working.
local function make_rect_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local fields = { minx = 0, miny = 1, maxx = 2, maxy = 3 }
    return setmetatable({}, {
        __index = function(t, key)
            local index = fields[key]
            if index ~= nil then return vm:rect_get_field(handle_id, index) end
            return rawget(t, key)
        end,
        __newindex = function(t, key, value)
            local index = fields[key]
            if index ~= nil then
                vm:rect_set_field(handle_id, index, value)
                return
            end
            rawset(t, key, value)
        end,
    })
end

function R.install(ctx, api)
    local common = {}

    -------------------------------------------------------------------
    -- 单位组
    -------------------------------------------------------------------
    common.CreateGroup = function()
        local group = ctx.handle:create('group', {})
        local rec = ctx.handle:rec_of(group)
        rec.state = make_group_state(ctx, rec.id)
        return group
    end
    common.DestroyGroup = function(_, group)
        local state = group_state(ctx, group, 'DestroyGroup')
        state.list = {}
        state.set = {}
        ctx.handle:destroy(group, 'DestroyGroup')
    end
    common.GroupAddUnit = function(_, group, unit)
        local state = group_state(ctx, group, 'GroupAddUnit')
        H.state(ctx, unit, 'unit', 'GroupAddUnit')
        group_add(state, unit, ctx.handle:id_of(unit))
    end
    common.GroupRemoveUnit = function(_, group, unit)
        local state = group_state(ctx, group, 'GroupRemoveUnit')
        local unit_id = ctx.handle:id_of(unit)
        if not state.set[unit_id] then return end
        state.set[unit_id] = nil
        for i, u in ipairs(state.list) do
            if ctx.handle:id_of(u) == unit_id then
                table.remove(state.list, i)
                return
            end
        end
    end
    common.GroupClear = function(_, group)
        local state = group_state(ctx, group, 'GroupClear')
        state.list = {}
        state.set = {}
    end
    common.IsUnitInGroup = function(_, unit, group)
        local state = group_state(ctx, group, 'IsUnitInGroup')
        return state.set[ctx.handle:id_of(unit)] == true
    end
    common.CountUnitsInGroup = function(_, group)
        return #group_state(ctx, group, 'CountUnitsInGroup').list
    end
    common.FirstOfGroup = function(_, group)
        local state = group_state(ctx, group, 'FirstOfGroup')
        for i = #state.list, 1, -1 do
            local u = state.list[i]
            if not ctx.handle:is_valid(u) then
                table.remove(state.list, i)
            end
        end
        return state.list[1]
    end
    common.ForGroup = function(_, group, callback)
        local state = group_state(ctx, group, 'ForGroup')
        local fn = H.code(ctx, callback, 'ForGroup')
        if not fn then return end
        local saved = ctx.enum_unit
        local units = {}
        for i, u in ipairs(state.list) do
            if ctx.handle:is_valid(u) then units[#units + 1] = u end
        end
        for _, u in ipairs(units) do
            ctx.enum_unit = u
            local ok, err = xpcall(fn, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            if not ok then
                ctx.enum_unit = saved
                ctx.errors:capture('runtime', err, { origin = 'ForGroup 的回调' })
                error('ForGroup: 回调出错，已中止本次枚举', 0)
            end
        end
        ctx.enum_unit = saved
    end

    local function enum_group(group, where, callback)
        local state = group_state(ctx, group, where)
        state.list = {}
        state.set = {}
        local fn = boolexpr_fn(ctx, callback, where)
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.alive ~= false then
                if call_filter(ctx, fn, unit, where) then
                    group_add(state, unit, rec.id)
                end
            end
        end
    end

    local function enum_group_filtered(group, where, callback, predicate)
        local state = group_state(ctx, group, where)
        state.list = {}
        state.set = {}
        local fn = boolexpr_fn(ctx, callback, where)
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.alive ~= false and (not predicate or predicate(rec.state)) then
                if call_filter(ctx, fn, unit, where) then
                    group_add(state, unit, rec.id)
                end
            end
        end
    end

    common.GroupEnumUnitsInRange = function(_, group, x, y, radius, filter)
        x, y, radius = H.real(x, 'GroupEnumUnitsInRange'), H.real(y, 'GroupEnumUnitsInRange'),
            H.real(radius, 'GroupEnumUnitsInRange')
        enum_group_filtered(group, 'GroupEnumUnitsInRange', filter, function(s)
            local dx, dy = s.x - x, s.y - y
            return dx * dx + dy * dy <= radius * radius
        end)
    end
    common.GroupEnumUnitsInRangeOfLoc = function(_, group, loc, radius, filter)
        local ls = H.state(ctx, loc, 'location', 'GroupEnumUnitsInRangeOfLoc')
        common.GroupEnumUnitsInRange(_, group, ls.x, ls.y, radius, filter)
    end
    common.GroupEnumUnitsInRangeCounted = function(_, group, x, y, radius, filter, count)
        local limit = H.integer(count, 'GroupEnumUnitsInRangeCounted')
        local state = group_state(ctx, group, 'GroupEnumUnitsInRangeCounted')
        state.list, state.set = {}, {}
        local fn = boolexpr_fn(ctx, filter, 'GroupEnumUnitsInRangeCounted')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local s = rec.state
            local dx, dy = s.x - H.real(x, 'x'), s.y - H.real(y, 'y')
            if dx * dx + dy * dy <= H.real(radius, 'radius') ^ 2 and call_filter(ctx, fn, unit, 'GroupEnumUnitsInRangeCounted') then
                group_add(state, unit, rec.id)
                if #state.list >= limit then break end
            end
        end
    end
    common.GroupEnumUnitsInRangeOfLocCounted = function(_, group, loc, radius, filter, count)
        local ls = H.state(ctx, loc, 'location', 'GroupEnumUnitsInRangeOfLocCounted')
        common.GroupEnumUnitsInRangeCounted(_, group, ls.x, ls.y, radius, filter, count)
    end
    common.GroupEnumUnitsInRect = function(_, group, rect, filter)
        local rs = H.state(ctx, rect, 'rect', 'GroupEnumUnitsInRect')
        enum_group_filtered(group, 'GroupEnumUnitsInRect', filter, function(s)
            return s.x >= rs.minx and s.x <= rs.maxx and s.y >= rs.miny and s.y <= rs.maxy
        end)
    end
    common.GroupEnumUnitsInRectCounted = function(_, group, rect, filter, count)
        local rs = H.state(ctx, rect, 'rect', 'GroupEnumUnitsInRectCounted')
        local limit = H.integer(count, 'GroupEnumUnitsInRectCounted')
        local state = group_state(ctx, group, 'GroupEnumUnitsInRectCounted')
        state.list, state.set = {}, {}
        local fn = boolexpr_fn(ctx, filter, 'GroupEnumUnitsInRectCounted')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local s = rec.state
            if s.x >= rs.minx and s.x <= rs.maxx and s.y >= rs.miny and s.y <= rs.maxy
                and call_filter(ctx, fn, unit, 'GroupEnumUnitsInRectCounted') then
                group_add(state, unit, rec.id)
                if #state.list >= limit then break end
            end
        end
    end
    common.GroupEnumUnitsOfPlayer = function(_, group, player, filter)
        local owner_id = ctx.handle:id_of(H.handle(ctx, player, 'player', 'GroupEnumUnitsOfPlayer'))
        enum_group_filtered(group, 'GroupEnumUnitsOfPlayer', filter, function(s)
            return s.owner and ctx.handle:id_of(s.owner) == owner_id
        end)
    end
    common.GroupEnumUnitsOfType = function(_, group, type_id, filter)
        local tid = H.integer(type_id, 'GroupEnumUnitsOfType')
        enum_group_filtered(group, 'GroupEnumUnitsOfType', filter, function(s)
            return s.type_id == tid
        end)
    end
    common.GroupEnumUnitsOfTypeCounted = function(_, group, type_id, filter, count)
        local tid = H.integer(type_id, 'GroupEnumUnitsOfTypeCounted')
        local limit = H.integer(count, 'GroupEnumUnitsOfTypeCounted')
        local state = group_state(ctx, group, 'GroupEnumUnitsOfTypeCounted')
        state.list, state.set = {}, {}
        local fn = boolexpr_fn(ctx, filter, 'GroupEnumUnitsOfTypeCounted')
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.type_id == tid and call_filter(ctx, fn, unit, 'GroupEnumUnitsOfTypeCounted') then
                group_add(state, unit, rec.id)
                if #state.list >= limit then break end
            end
        end
    end
    common.GroupEnumUnitsSelected = function(_, group, player, filter)
        enum_group_filtered(group, 'GroupEnumUnitsSelected', filter, function(s)
            return s.selected == true
        end)
    end
    common.GetEnumUnit = function() return ctx.enum_unit end
    common.GetFilterUnit = function() return ctx.filter_unit or ctx.enum_unit end
    common.GetFilterPlayer = function() return ctx.filter_player end
    common.GetFilterDestructable = function() return ctx.filter_destructable end
    common.GetFilterItem = function() return ctx.filter_item end
    common.GetEnumPlayer = function() return ctx.enum_player end
    common.GetEnumDestructable = function() return ctx.enum_destructable end
    common.GetEnumItem = function() return ctx.enum_item end

    -------------------------------------------------------------------
    -- 点（location）
    -------------------------------------------------------------------
    local function new_location(x, y, z)
        return ctx.handle:create('location', { x = x + 0.0, y = y + 0.0, z = z or 0.0 })
    end
    common.Location = function(_, x, y)
        return new_location(H.real(x, 'Location'), H.real(y, 'Location'))
    end
    common.CreateLocation = common.Location
    common.GetLocationX = function(_, loc)
        return H.state(ctx, loc, 'location', 'GetLocationX').x
    end
    common.GetLocationY = function(_, loc)
        return H.state(ctx, loc, 'location', 'GetLocationY').y
    end
    common.GetLocationZ = function(_, loc)
        return H.state(ctx, loc, 'location', 'GetLocationZ').z
    end
    common.SetLocation = function(_, loc, x, y)
        local s = H.state(ctx, loc, 'location', 'SetLocation')
        s.x, s.y = H.real(x, 'SetLocation'), H.real(y, 'SetLocation')
    end
    common.MoveLocation = function(_, loc, x, y)
        common.SetLocation(_, loc, x, y)
    end
    common.RemoveLocation = function(_, loc)
        if loc == nil then return end
        if ctx.handle:is_valid(loc) then ctx.handle:destroy(loc, 'RemoveLocation') end
    end
    common.GetUnitLoc = function(_, unit)
        local s = H.state(ctx, unit, 'unit', 'GetUnitLoc')
        return new_location(s.x, s.y, s.z)
    end
    common.DistanceBetweenPoints = function(_, a, b)
        local sa = H.state(ctx, a, 'location', 'DistanceBetweenPoints')
        local sb = H.state(ctx, b, 'location', 'DistanceBetweenPoints')
        local dx, dy = sa.x - sb.x, sa.y - sb.y
        return math.sqrt(dx * dx + dy * dy)
    end
    common.AngleBetweenPoints = function(_, a, b)
        local sa = H.state(ctx, a, 'location', 'AngleBetweenPoints')
        local sb = H.state(ctx, b, 'location', 'AngleBetweenPoints')
        return math.deg(math.atan(sb.y - sa.y, sb.x - sa.x))
    end

    -------------------------------------------------------------------
    -- 矩形（rect）
    -------------------------------------------------------------------
    local function new_rect(minx, miny, maxx, maxy)
        local rect = ctx.handle:create('rect', {})
        local rec = ctx.handle:rec_of(rect)
        rec.state = make_rect_state(ctx, rec.id)
        rec.state.minx = minx + 0.0
        rec.state.miny = miny + 0.0
        rec.state.maxx = maxx + 0.0
        rec.state.maxy = maxy + 0.0
        return rect
    end
    common.Rect = function(_, minx, miny, maxx, maxy)
        return new_rect(H.real(minx, 'Rect'), H.real(miny, 'Rect'), H.real(maxx, 'Rect'), H.real(maxy, 'Rect'))
    end
    common.RectFromLoc = function(_, min_loc, max_loc)
        local a = H.state(ctx, min_loc, 'location', 'RectFromLoc')
        local b = H.state(ctx, max_loc, 'location', 'RectFromLoc')
        return new_rect(a.x, a.y, b.x, b.y)
    end
    common.RemoveRect = function(_, rect)
        if rect == nil then return end
        if ctx.handle:is_valid(rect) then ctx.handle:destroy(rect, 'RemoveRect') end
    end
    common.SetRect = function(_, rect, minx, miny, maxx, maxy)
        local s = H.state(ctx, rect, 'rect', 'SetRect')
        s.minx, s.miny = minx + 0.0, miny + 0.0
        s.maxx, s.maxy = maxx + 0.0, maxy + 0.0
    end
    common.SetRectFromLoc = function(_, rect, min_loc, max_loc)
        local a = H.state(ctx, min_loc, 'location', 'SetRectFromLoc')
        local b = H.state(ctx, max_loc, 'location', 'SetRectFromLoc')
        common.SetRect(_, rect, a.x, a.y, b.x, b.y)
    end
    common.MoveRectTo = function(_, rect, minx, miny)
        local s = H.state(ctx, rect, 'rect', 'MoveRectTo')
        local w, h = s.maxx - s.minx, s.maxy - s.miny
        s.minx, s.miny = minx + 0.0, miny + 0.0
        s.maxx, s.maxy = s.minx + w, s.miny + h
    end
    common.MoveRectToLoc = function(_, rect, loc)
        local ls = H.state(ctx, loc, 'location', 'MoveRectToLoc')
        common.MoveRectTo(_, rect, ls.x, ls.y)
    end
    common.GetRectCenterX = function(_, rect)
        local s = H.state(ctx, rect, 'rect', 'GetRectCenterX')
        return (s.minx + s.maxx) / 2.0
    end
    common.GetRectCenterY = function(_, rect)
        local s = H.state(ctx, rect, 'rect', 'GetRectCenterY')
        return (s.miny + s.maxy) / 2.0
    end
    common.GetRectMinX = function(_, rect) return H.state(ctx, rect, 'rect', 'GetRectMinX').minx end
    common.GetRectMinY = function(_, rect) return H.state(ctx, rect, 'rect', 'GetRectMinY').miny end
    common.GetRectMaxX = function(_, rect) return H.state(ctx, rect, 'rect', 'GetRectMaxX').maxx end
    common.GetRectMaxY = function(_, rect) return H.state(ctx, rect, 'rect', 'GetRectMaxY').maxy end
    common.GetRectCenter = function(_, rect)
        local s = H.state(ctx, rect, 'rect', 'GetRectCenter')
        return new_location((s.minx + s.maxx) / 2.0, (s.miny + s.maxy) / 2.0)
    end
    common.GetWorldBounds = function()
        return new_rect(-16384.0, -16384.0, 16384.0, 16384.0)
    end

    -------------------------------------------------------------------
    -- 区域（region）
    -------------------------------------------------------------------
    local function new_region()
        local region = ctx.handle:create('region', {})
        local rec = ctx.handle:rec_of(region)
        rec.state = make_region_state(ctx, rec.id)
        return region
    end
    common.CreateRegion = function() return new_region() end
    common.RemoveRegion = function(_, region)
        if region == nil then return end
        if ctx.handle:is_valid(region) then ctx.handle:destroy(region, 'RemoveRegion') end
    end
    common.RegionAddRect = function(_, region, rect)
        local rs = H.state(ctx, region, 'region', 'RegionAddRect')
        local rect_state = H.state(ctx, rect, 'rect', 'RegionAddRect')
        rs.rects[#rs.rects + 1] = {
            minx = rect_state.minx,
            miny = rect_state.miny,
            maxx = rect_state.maxx,
            maxy = rect_state.maxy,
        }
    end
    common.RegionClearRect = function(_, region, rect)
        local rs = H.state(ctx, region, 'region', 'RegionClearRect')
        local rect_state = H.state(ctx, rect, 'rect', 'RegionClearRect')
        for i, r in ipairs(rs.rects) do
            if r.minx == rect_state.minx and r.miny == rect_state.miny
                and r.maxx == rect_state.maxx and r.maxy == rect_state.maxy then
                table.remove(rs.rects, i)
                return
            end
        end
    end
    common.RegionAddCell = function(_, region, x, y)
        local rs = H.state(ctx, region, 'region', 'RegionAddCell')
        local cx, cy = H.real(x, 'RegionAddCell'), H.real(y, 'RegionAddCell')
        rs.rects[#rs.rects + 1] = { minx = cx, miny = cy, maxx = cx + 128.0, maxy = cy + 128.0 }
    end
    common.RegionAddCellAtLoc = function(_, region, loc)
        local ls = H.state(ctx, loc, 'location', 'RegionAddCellAtLoc')
        common.RegionAddCell(_, region, ls.x, ls.y)
    end
    common.RegionClearCell = function(_, region, x, y)
        local rs = H.state(ctx, region, 'region', 'RegionClearCell')
        local cx, cy = H.real(x, 'RegionClearCell'), H.real(y, 'RegionClearCell')
        for i, r in ipairs(rs.rects) do
            if r.minx == cx and r.miny == cy then
                table.remove(rs.rects, i)
                return
            end
        end
    end
    common.RegionClearCellAtLoc = function(_, region, loc)
        local ls = H.state(ctx, loc, 'location', 'RegionClearCellAtLoc')
        common.RegionClearCell(_, region, ls.x, ls.y)
    end
    common.IsPointInRegion = function(_, region, x, y)
        local rs = H.state(ctx, region, 'region', 'IsPointInRegion')
        local px, py = H.real(x, 'IsPointInRegion'), H.real(y, 'IsPointInRegion')
        for _, r in ipairs(rs.rects) do
            if px >= r.minx and px <= r.maxx and py >= r.miny and py <= r.maxy then
                return true
            end
        end
        return false
    end
    common.IsLocationInRegion = function(_, region, loc)
        local ls = H.state(ctx, loc, 'location', 'IsLocationInRegion')
        return common.IsPointInRegion(_, region, ls.x, ls.y)
    end
    common.IsUnitInRegion = function(_, region, unit)
        local us = H.state(ctx, unit, 'unit', 'IsUnitInRegion')
        return common.IsPointInRegion(_, region, us.x, us.y)
    end

    -------------------------------------------------------------------
    -- 可点击物（trackable）
    -------------------------------------------------------------------
    common.CreateTrackable = function(_, model, x, y, z, facing)
        return ctx.handle:create('trackable', {
            model = H.string(model, 'CreateTrackable'),
            x = H.real(x, 'CreateTrackable'),
            y = H.real(y, 'CreateTrackable'),
            z = H.real(z, 'CreateTrackable'),
            facing = H.real(facing, 'CreateTrackable'),
        })
    end
    common.TriggerRegisterTrackableHitEvent = function(_, trig, trackable)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterTrackableHitEvent')
        H.state(ctx, trackable, 'trackable', 'TriggerRegisterTrackableHitEvent')
        return ctx:register_event(trig, 'trackable', 'hit', {})
    end
    common.TriggerRegisterTrackableTrackEvent = function(_, trig, trackable)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterTrackableTrackEvent')
        H.state(ctx, trackable, 'trackable', 'TriggerRegisterTrackableTrackEvent')
        return ctx:register_event(trig, 'trackable', 'track', {})
    end

    api:impls_table('jass.common', common)
    -- 这些函数在标准 Blizzard.j 里也有包装，注册给 jass.code 以免直接走通用层
    for name, fn in pairs(common) do
        local code = api.db.modules['jass.code'] and api.db.modules['jass.code'].functions[name]
        if code and not api:impl_of('jass.code', name) then
            api:impl('jass.code', name, fn)
        end
    end
    return common
end

return R
