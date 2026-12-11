-- sim/src/sim/natives_bj.lua — jass.code（Blizzard.j）的常用 BJ 函数
local N = {}

function N.install(ctx)
    local C = ctx.consts['jass.common'] or {}
    local M = {}
    local function d(name, fn) M[name] = fn end
    local common = function(n) return ctx.api['jass.common'][n] end

    local function last(type_)
        return ctx.lastCreated[type_]
    end
    local function setLast(type_, v)
        ctx.lastCreated[type_] = v
        return v
    end

    -- ---------------------------------------------------------------
    -- 触发器注册
    -- ---------------------------------------------------------------
    d('TriggerRegisterAnyUnitEventBJ', function(trig, eventid)
        for i = 0, 15 do
            ctx:common 'TriggerRegisterPlayerUnitEvent' (trig, ctx.players[i].handle, eventid, nil)
        end
        return trig
    end)
    d('TriggerRegisterPlayerUnitEventSimple', function(trig, p, eventid)
        return ctx:common 'TriggerRegisterPlayerUnitEvent' (trig, p, eventid, nil)
    end)
    d('TriggerRegisterPlayerEventVictory', function(trig, p)
        return ctx:common 'TriggerRegisterPlayerEvent' (trig, p, C.EVENT_PLAYER_VICTORY)
    end)
    d('TriggerRegisterPlayerEventDefeat', function(trig, p)
        return ctx:common 'TriggerRegisterPlayerEvent' (trig, p, C.EVENT_PLAYER_DEFEAT)
    end)
    d('TriggerRegisterPlayerEventLeave', function(trig, p)
        return ctx:common 'TriggerRegisterPlayerEvent' (trig, p, C.EVENT_PLAYER_LEAVE)
    end)
    d('TriggerRegisterPlayerEventAllianceChanged', function(trig, p)
        return ctx:common 'TriggerRegisterPlayerEvent' (trig, p, C.EVENT_PLAYER_ALLIANCE_CHANGED)
    end)
    d('TriggerRegisterPlayerEventEndCinematic', function(trig, p)
        return ctx:common 'TriggerRegisterPlayerEvent' (trig, p, C.EVENT_PLAYER_END_CINEMATIC)
    end)
    local function regionFromRect(rect)
        local region = ctx:region()
        ctx:common 'RegionAddRect' (region, rect)
        return region
    end
    ctx.regionFromRect = regionFromRect
    d('TriggerRegisterEnterRectSimple', function(trig, rect)
        return ctx:common 'TriggerRegisterEnterRegion' (trig, regionFromRect(rect), nil)
    end)
    d('TriggerRegisterLeaveRectSimple', function(trig, rect)
        return ctx:common 'TriggerRegisterLeaveRegion' (trig, regionFromRect(rect), nil)
    end)
    d('TriggerRegisterEnterRegionSimple', function(trig, region)
        return ctx:common 'TriggerRegisterEnterRegion' (trig, region, nil)
    end)
    d('TriggerRegisterLeaveRegionSimple', function(trig, region)
        return ctx:common 'TriggerRegisterLeaveRegion' (trig, region, nil)
    end)
    d('TriggerRegisterTimerEventSingle', function(trig, timeout)
        return ctx:common 'TriggerRegisterTimerEvent' (trig, timeout, false)
    end)
    d('TriggerRegisterTimerEventPeriodic', function(trig, timeout)
        return ctx:common 'TriggerRegisterTimerEvent' (trig, timeout, true)
    end)
    d('TriggerRegisterTimerExpireEventBJ', function(trig, timer)
        return ctx:common 'TriggerRegisterTimerExpireEvent' (trig, timer)
    end)
    d('TriggerRegisterGameStateEventTimeOfDay', function(trig, op, limit)
        return ctx:common 'TriggerRegisterGameStateEvent' (trig, C.GAME_STATE_TIME_OF_DAY, op, limit)
    end)
    d('TriggerRegisterUnitLifeEvent', function(trig, u, op, limit)
        return ctx:common 'TriggerRegisterUnitStateEvent' (trig, u, C.UNIT_STATE_LIFE, op, limit)
    end)
    d('TriggerRegisterUnitManaEvent', function(trig, u, op, limit)
        return ctx:common 'TriggerRegisterUnitStateEvent' (trig, u, C.UNIT_STATE_MANA, op, limit)
    end)
    d('TriggerRegisterDistanceBetweenUnits', function(trig, whichUnit, whichFilter, distance)
        return ctx:common 'TriggerRegisterUnitInRange' (trig, whichUnit, distance, whichFilter)
    end)
    d('TriggerRegisterUnitInRangeSimple', function(trig, range, whichUnit)
        return ctx:common 'TriggerRegisterUnitInRange' (trig, whichUnit, range, nil)
    end)
    d('TriggerRegisterDestDeathInRegionEvent', function(trig, region)
        return ctx:common 'TriggerRegisterDeathEvent' (trig, region)
    end)

    d('ConditionalTriggerExecute', function(trig)
        if ctx:triggerEvaluate(trig) then
            ctx:triggerExecute(trig)
            return true
        end
        return false
    end)
    d('TriggerExecuteBJ', function(trig, checkConditions)
        if not checkConditions or ctx:triggerEvaluate(trig) then
            ctx:triggerExecute(trig)
        end
    end)
    d('PostTriggerExecuteBJ', function(trig) ctx:triggerExecute(trig) end)
    d('EnableTriggerBJ', function(trig) ctx:common 'EnableTrigger' (trig) end)
    d('DisableTriggerBJ', function(trig) ctx:common 'DisableTrigger' (trig) end)
    d('IsTriggerEnabledBJ', function(trig) return ctx:common 'IsTriggerEnabled' (trig) end)
    d('CreateTriggerBJ', function() return ctx:createTrigger() end)
    d('DestroyTriggerBJ', function(trig) ctx:destroyTrigger(trig) end)

    -- ---------------------------------------------------------------
    -- 通用工具
    -- ---------------------------------------------------------------
    d('DoNothing', function() end)
    d('PolledWait', function(duration) ctx.sched:sleep(duration or 0) end)
    d('WaitForCondition', function() return true end)
    d('GetConvertedPlayerId', function(p) return (ctx:playerId(p) or 0) + 1 end)
    d('GetUnitName', function(u) return ctx:common 'GetUnitName' (u) end)
    d('GetLastCreatedUnit', function() return last 'unit' end)
    d('GetLastCreatedItem', function() return last 'item' end)
    d('GetLastCreatedDestructable', function() return last 'destructable' end)
    d('GetLastCreatedGroup', function() return last 'group' end)
    d('GetLastCreatedTimerBJ', function() return last 'timer' end)
    d('GetLastCreatedTimerDialogBJ', function() return last 'timerdialog' end)
    d('GetLastCreatedTextTag', function() return last 'texttag' end)
    d('GetLastCreatedWeatherEffect', function() return last 'weathereffect' end)
    d('GetLastCreatedFogModifier', function() return last 'fogmodifier' end)
    d('GetLastCreatedLightningBJ', function() return last 'lightning' end)
    d('GetLastCreatedQuestBJ', function() return last 'quest' end)
    d('GetLastCreatedQuestItemBJ', function() return last 'questitem' end)
    d('GetLastCreatedLeaderboard', function() return last 'leaderboard' end)
    d('GetLastCreatedMultiboard', function() return last 'multiboard' end)
    d('GetLastCreatedButtonBJ', function() return last 'button' end)
    d('GetLastCreatedEffectBJ', function() return last 'effect' end)
    d('GetLastCreatedCinematic', function() return nil end)

    -- ---------------------------------------------------------------
    -- 单位创建 / 定位
    -- ---------------------------------------------------------------
    d('CreateUnitAtLoc', function(p, id, loc, face)
        return ctx:common 'CreateUnitAtLoc' (p, id, loc, face)
    end)
    d('CreateUnitAtLocByName', function(p, name, loc, face)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:common 'CreateUnitByName' (p, name, l.x, l.y, face)
    end)
    d('CreateUnitAtLocSaveLast', function(p, id, loc, face)
        return setLast('unit', ctx:common 'CreateUnitAtLoc' (p, id, loc, face))
    end)
    d('CreateNUnitsAtLoc', function(count, id, p, loc, face)
        local g = ctx:common 'CreateGroup' ()
        setLast('group', g)
        for _ = 1, math.max(0, count or 0) do
            local u = ctx:common 'CreateUnitAtLoc' (p, id, loc, face)
            setLast('unit', u)
            ctx:common 'GroupAddUnit' (g, u)
        end
        return g
    end)
    d('CreateNUnitsAtLocFacingLocBJ', function(count, id, p, loc, lookAt)
        return ctx:bj 'CreateNUnitsAtLoc' (count, id, p, loc, 270.0)
    end)
    d('GetUnitLoc', function(u) return ctx:common 'GetUnitLoc' (u) end)
    d('GetPlayerStartLocationLoc', function(p)
        local pl = ctx:player(ctx:playerId(p) or 0)
        return ctx:location((pl.id % 4) * 1024 - 1536, (pl.id // 4) * 1024 - 1536)
    end)
    d('GetRandomLocInRect', function(rect)
        local r = ctx:rectOf(rect) or { minx = 0, maxx = 0, miny = 0, maxy = 0 }
        return ctx:location(
            r.minx + (r.maxx - r.minx) * math.random(),
            r.miny + (r.maxy - r.miny) * math.random()
        )
    end)
    d('GetRectCenter', function(r) return ctx:common 'GetRectCenter' (r) end)
    d('OffsetRectBJ', function(rect, dx, dy)
        local r = ctx:rectOf(rect)
        if not r then return rect end
        ctx:common 'SetRect' (rect, r.minx + dx, r.miny + dy, r.maxx + dx, r.maxy + dy)
        return rect
    end)
    d('RectFromCenterSizeBJ', function(center, width, height)
        local c = ctx:loc(center) or { x = 0, y = 0 }
        return ctx:rect(
            c.x - width / 2, c.y - height / 2,
            c.x + width / 2, c.y + height / 2
        )
    end)
    d('GetRectWidthBJ', function(r)
        local d_ = ctx:rectOf(r); return d_ and (d_.maxx - d_.minx) or 0.0
    end)
    d('GetRectHeightBJ', function(r)
        local d_ = ctx:rectOf(r); return d_ and (d_.maxy - d_.miny) or 0.0
    end)
    d('GetEntireMapRect', function() return ctx:rect(-16384, -16384, 16384, 16384) end)
    d('GetPlayableMapRect', function() return ctx:rect(-16384, -16384, 16384, 16384) end)
    d('GetCameraBoundsMapRect', function() return ctx:rect(-16384, -16384, 16384, 16384) end)
    d('GetCurrentCameraBoundsMapRectBJ', function() return ctx:rect(-16384, -16384, 16384, 16384) end)
    d('GetRectFromCircleBJ', function(center, radius)
        local c = ctx:loc(center) or { x = 0, y = 0 }
        return ctx:rect(c.x - radius, c.y - radius, c.x + radius, c.y + radius)
    end)
    d('CompareLocationsBJ', function(a, b)
        local la, lb = ctx:loc(a), ctx:loc(b)
        return la ~= nil and lb ~= nil and la.x == lb.x and la.y == lb.y
    end)
    d('CompareRectsBJ', function(a, b)
        local ra, rb = ctx:rectOf(a), ctx:rectOf(b)
        return ra ~= nil and rb ~= nil
            and ra.minx == rb.minx and ra.miny == rb.miny
            and ra.maxx == rb.maxx and ra.maxy == rb.maxy
    end)

    -- ---------------------------------------------------------------
    -- 单位操作
    -- ---------------------------------------------------------------
    d('SetUnitLifeBJ', function(u, life) ctx:common 'SetWidgetLife' (u, life) end)
    d('SetUnitManaBJ', function(u, mana)
        ctx:common 'SetUnitState' (u, C.UNIT_STATE_MANA, mana)
    end)
    d('SetUnitLifePercentBJ', function(u, percent)
        local d_ = ctx:unit(u)
        if d_ then ctx:common 'SetWidgetLife' (u, d_.max_life * percent / 100) end
    end)
    d('SetUnitManaPercentBJ', function(u, percent)
        local d_ = ctx:unit(u)
        if d_ then ctx:common 'SetUnitState' (u, C.UNIT_STATE_MANA, d_.max_mana * percent / 100) end
    end)
    d('GetUnitLifePercent', function(u)
        local d_ = ctx:unit(u)
        if not d_ or d_.max_life == 0 then return 0.0 end
        return d_.life * 100 / d_.max_life
    end)
    d('GetUnitManaPercent', function(u)
        local d_ = ctx:unit(u)
        if not d_ or d_.max_mana == 0 then return 0.0 end
        return d_.mana * 100 / d_.max_mana
    end)
    d('IsUnitAliveBJ', function(u)
        local d_ = ctx:unit(u)
        return d_ ~= nil and not d_.dead
    end)
    d('IsUnitDeadBJ', function(u)
        local d_ = ctx:unit(u)
        return d_ ~= nil and d_.dead
    end)
    d('UnitAddAbilityBJ', function(abilityId, u)
        return ctx:common 'UnitAddAbility' (u, abilityId)
    end)
    d('UnitRemoveAbilityBJ', function(abilityId, u)
        return ctx:common 'UnitRemoveAbility' (u, abilityId)
    end)
    d('GetUnitAbilityLevelSwapped', function(abilityId, u)
        return ctx:common 'GetUnitAbilityLevel' (u, abilityId)
    end)
    d('SetUnitAbilityLevelSwapped', function(abilityId, u, level)
        return ctx:common 'SetUnitAbilityLevel' (u, abilityId, level)
    end)
    d('IncUnitAbilityLevelSwapped', function(abilityId, u)
        return ctx:common 'IncUnitAbilityLevel' (u, abilityId)
    end)
    d('DecUnitAbilityLevelSwapped', function(abilityId, u)
        return ctx:common 'DecUnitAbilityLevel' (u, abilityId)
    end)
    d('UnitApplyTimedLifeBJ', function(duration, buffId, u)
        ctx:common 'UnitApplyTimedLife' (u, buffId, duration)
    end)
    d('SetUnitPositionLocFacingBJ', function(u, loc, facing)
        ctx:common 'SetUnitPositionLoc' (u, loc)
        ctx:common 'SetUnitFacing' (u, facing)
    end)
    d('SetUnitPositionLocFacingLocBJ', function(u, loc, lookAt)
        ctx:common 'SetUnitPositionLoc' (u, loc)
    end)
    d('SetUnitFacingToFaceUnitTimed', function(u, target, time)
        local a, b = ctx:unit(u), ctx:unit(target)
        if a and b then
            ctx:common 'SetUnitFacing' (u, math.deg(math.atan(b.y - a.y, b.x - a.x)))
        end
    end)
    d('SetUnitFacingToFaceLocTimed', function(u, loc, time)
        local a, l = ctx:unit(u), ctx:loc(loc)
        if a and l then
            ctx:common 'SetUnitFacing' (u, math.deg(math.atan(l.y - a.y, l.x - a.x)))
        end
    end)
    d('UnitAddItemSwapped', function(item, u) return ctx:common 'UnitAddItem' (u, item) end)
    d('UnitAddItemByIdSwapped', function(itemId, u)
        return ctx:common 'UnitAddItemById' (u, itemId)
    end)
    d('UnitRemoveItemSwapped', function(item, u) ctx:common 'UnitRemoveItem' (u, item) end)
    d('UnitDropItemPoint', function(u, item, x, y)
        ctx:common 'UnitRemoveItem' (u, item)
        ctx:common 'SetItemPosition' (item, x, y)
        return true
    end)
    d('UnitDropItemSlot', function(u, item, slot)
        ctx:common 'UnitRemoveItem' (u, item)
        local d_ = ctx:unit(u)
        if d_ then d_.items[slot] = item end
        return true
    end)
    d('UnitDropItemTarget', function(u, item, target)
        ctx:common 'UnitRemoveItem' (u, item)
        return true
    end)
    d('UnitUseItem', function(u, item) return true end)
    d('UnitUseItemPoint', function(u, item, x, y) return true end)
    d('UnitUseItemTarget', function(u, item, target) return true end)
    d('UnitHasItem', function(u, item)
        local d_ = ctx:unit(u)
        if not d_ then return false end
        for slot = 1, 6 do
            if d_.items[slot] == item then return true end
        end
        return false
    end)
    d('IsUnitInRange', function(u, other, distance)
        local a, b = ctx:unit(u), ctx:unit(other)
        if not a or not b then return false end
        local dx, dy = a.x - b.x, a.y - b.y
        return (dx * dx + dy * dy) <= (distance or 0) ^ 2
    end)
    d('IsUnitInRangeXY', function(u, x, y, distance)
        local a = ctx:unit(u)
        if not a then return false end
        local dx, dy = a.x - x, a.y - y
        return (dx * dx + dy * dy) <= (distance or 0) ^ 2
    end)
    d('IsUnitInRangeLoc', function(u, loc, distance)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:bj 'IsUnitInRangeXY' (u, l.x, l.y, distance)
    end)
    d('GetUnitUserData', function(u) return ctx:common 'GetUnitUserData' (u) end)
    d('GetUnitTypeId', function(u) return ctx:common 'GetUnitTypeId' (u) end)
    d('GetUnitFoodUsed', function(u) return 1 end)
    d('GetUnitFoodMade', function(u) return 0 end)

    -- 命令
    d('IssueImmediateOrderBJ', function(u, order) return ctx:common 'IssueImmediateOrder' (u, order) end)
    d('IssuePointOrderBJ', function(u, order, x, y) return ctx:common 'IssuePointOrder' (u, order, x, y) end)
    d('IssuePointOrderLocBJ', function(u, order, loc)
        return ctx:common 'IssuePointOrderLoc' (u, order, loc)
    end)
    d('IssueTargetOrderBJ', function(u, order, target)
        return ctx:common 'IssueTargetOrder' (u, order, target)
    end)
    d('IssueTargetDestructableOrder', function(u, order, target)
        return ctx:common 'IssueTargetOrder' (u, order, target)
    end)
    d('IssueTargetItemOrder', function(u, order, target)
        return ctx:common 'IssueTargetOrder' (u, order, target)
    end)
    d('GroupImmediateOrderBJ', function(g, order)
        ctx:common 'ForGroup' (g, function()
            ctx:common 'IssueImmediateOrder' (ctx:common 'GetEnumUnit' (), order)
        end)
    end)
    d('GroupPointOrderLocBJ', function(g, order, loc)
        ctx:common 'ForGroup' (g, function()
            ctx:common 'IssuePointOrderLoc' (ctx:common 'GetEnumUnit' (), order, loc)
        end)
    end)
    d('GroupTargetOrderBJ', function(g, order, target)
        ctx:common 'ForGroup' (g, function()
            ctx:common 'IssueTargetOrder' (ctx:common 'GetEnumUnit' (), order, target)
        end)
    end)
    d('GetOrderPointX', function() return (ctx:response() or {}).x or 0.0 end)
    d('GetOrderPointY', function() return (ctx:response() or {}).y or 0.0 end)
    d('GetOrderPointLoc', function()
        local r = ctx:response() or {}
        return ctx:location(r.x or 0.0, r.y or 0.0)
    end)
    d('GetOrderTarget', function() return (ctx:response() or {}).targetUnit end)
    d('GetIssuedOrderId', function() return (ctx:response() or {}).order or 0 end)

    -- ---------------------------------------------------------------
    -- 单位组
    -- ---------------------------------------------------------------
    d('ForGroupBJ', function(g, callback) ctx:common 'ForGroup' (g, callback) end)
    d('GroupAddGroup', function(src, dst)
        ctx:common 'ForGroup' (src, function()
            ctx:common 'GroupAddUnit' (dst, ctx:common 'GetEnumUnit' ())
        end)
    end)
    d('GroupRemoveGroup', function(src, dst)
        ctx:common 'ForGroup' (src, function()
            ctx:common 'GroupRemoveUnit' (dst, ctx:common 'GetEnumUnit' ())
        end)
    end)
    d('GroupAddUnitSimple', function(u, g) ctx:common 'GroupAddUnit' (g, u) end)
    d('GroupRemoveUnitSimple', function(u, g) ctx:common 'GroupRemoveUnit' (g, u) end)
    d('GroupPickRandomUnit', function(g)
        local units = {}
        ctx:common 'ForGroup' (g, function()
            units[#units + 1] = ctx:common 'GetEnumUnit' ()
        end)
        if #units == 0 then return nil end
        return units[math.random(1, #units)]
    end)
    d('GroupEnumUnitsInRectBJ', function(g, rect, filter)
        ctx:common 'GroupEnumUnitsInRect' (g, rect, filter)
    end)
    d('GetUnitsInRectAll', function(rect)
        local g = ctx:common 'CreateGroup' ()
        ctx:common 'GroupEnumUnitsInRect' (g, rect, nil)
        return setLast('group', g)
    end)
    d('GetUnitsInRectMatching', function(rect, filter)
        local g = ctx:common 'CreateGroup' ()
        ctx:common 'GroupEnumUnitsInRect' (g, rect, filter)
        return setLast('group', g)
    end)
    d('GetUnitsInRectOfPlayer', function(rect, p)
        local g = ctx:common 'CreateGroup' ()
        local pid = ctx:playerId(p)
        ctx:common 'GroupEnumUnitsInRect' (g, rect, nil)
        local filtered = {}
        ctx:common 'ForGroup' (g, function()
            local u = ctx:common 'GetEnumUnit' ()
            if ctx:playerId(ctx:unit(u).owner) == pid then
                filtered[#filtered + 1] = u
            end
        end)
        ctx:common 'GroupClear' (g)
        for _, u in ipairs(filtered) do ctx:common 'GroupAddUnit' (g, u) end
        return setLast('group', g)
    end)
    d('GetUnitsOfPlayerAll', function(p)
        local g = ctx:common 'CreateGroup' ()
        ctx:common 'GroupEnumUnitsOfPlayer' (g, p, nil)
        return setLast('group', g)
    end)
    d('GetUnitsOfTypeIdAll', function(unitId)
        local g = ctx:common 'CreateGroup' ()
        for _, data in ipairs(ctx.units) do
            if data.typeId == unitId and not data.dead then
                ctx:common 'GroupAddUnit' (g, data.handle)
            end
        end
        return setLast('group', g)
    end)
    d('GetUnitsSelectedAll', function(p)
        local g = ctx:common 'CreateGroup' ()
        ctx:common 'GroupEnumUnitsSelected' (g, p, nil)
        return setLast('group', g)
    end)
    d('CountUnitsInGroup', function(g)
        local grp = ctx.groupOf(g)
        if not grp then return 0 end
        local n = 0
        for _ in pairs(grp.units) do n = n + 1 end
        return n
    end)
    d('IsUnitGroupEmptyBJ', function(g) return (ctx:bj 'CountUnitsInGroup' (g) or 0) == 0 end)
    d('IsUnitGroupDeadBJ', function(g)
        local allDead = true
        ctx:common 'ForGroup' (g, function()
            if ctx:bj 'IsUnitAliveBJ' (ctx:common 'GetEnumUnit' ()) then allDead = false end
        end)
        return allDead
    end)
    d('IsUnitGroupInRectBJ', function(g, rect)
        local ok = true
        ctx:common 'ForGroup' (g, function()
            if not ctx:common 'RectContainsUnit' (rect, ctx:common 'GetEnumUnit' ()) then ok = false end
        end)
        return ok
    end)

    -- ---------------------------------------------------------------
    -- 计时器
    -- ---------------------------------------------------------------
    d('CreateTimerBJ', function(periodic, timeout)
        local t = ctx:common 'CreateTimer' ()
        setLast('timer', t)
        ctx.bjTimerPeriodic = periodic
        return t
    end)
    d('StartTimerBJ', function(timer, periodic, timeout)
        ctx:common 'TimerStart' (timer, timeout, periodic, nil)
        return setLast('timer', timer)
    end)
    d('DestroyTimerBJ', function(timer) ctx:common 'DestroyTimer' (timer) end)
    d('PauseTimerBJ', function(pause, timer)
        if pause then ctx:common 'PauseTimer' (timer) else ctx:common 'ResumeTimer' (timer) end
    end)
    d('CreateTimerDialogBJ', function(timer, title)
        local td = ctx:common 'CreateTimerDialog' (timer)
        ctx:common 'TimerDialogSetTitle' (td, title)
        return setLast('timerdialog', td)
    end)
    d('TimerDialogSetTitleBJ', function(td, title) ctx:common 'TimerDialogSetTitle' (td, title) end)
    d('TimerDialogDisplayBJ', function(display, td) ctx:common 'TimerDialogDisplay' (td, display) end)
    d('TimerDialogDisplayForPlayerBJ', function(display, td, p)
        ctx:common 'TimerDialogDisplay' (td, display)
    end)

    -- ---------------------------------------------------------------
    -- 特效 / 文本标签 / 天气 / 迷雾
    -- ---------------------------------------------------------------
    d('AddSpecialEffectLocBJ', function(loc, model)
        return setLast('effect', ctx:common 'AddSpecialEffectLoc' (model, loc))
    end)
    d('AddSpecialEffectTargetUnitBJ', function(attach, target, model)
        return setLast('effect', ctx:common 'AddSpecialEffectTarget' (model, target, attach))
    end)
    d('AddSpecialEffectTargetDestructableBJ', function(attach, target, model)
        return setLast('effect', ctx:common 'AddSpecialEffectTarget' (model, target, attach))
    end)
    d('AddSpecialEffectTargetItemBJ', function(attach, target, model)
        return setLast('effect', ctx:common 'AddSpecialEffectTarget' (model, target, attach))
    end)
    d('DestroyEffectBJ', function(e) ctx:common 'DestroyEffect' (e) end)
    d('AddWeatherEffectSaveLast', function(rect, id)
        return setLast('weathereffect', ctx:common 'AddWeatherEffect' (rect, id))
    end)
    d('RemoveWeatherEffectBJ', function(w) ctx:common 'RemoveWeatherEffect' (w) end)
    d('CreateFogModifierRectBJ', function(enabled, p, state, rect)
        local f = ctx:common 'CreateFogModifierRect' (p, state, rect, false, false)
        if enabled then ctx:common 'FogModifierStart' (f) end
        return setLast('fogmodifier', f)
    end)
    d('CreateFogModifierRectSimple', function(p, state, rect)
        return ctx:bj 'CreateFogModifierRectBJ' (true, p, state, rect)
    end)
    d('DestroyFogModifier', function(f) ctx:common 'DestroyFogModifier' (f) end)
    d('FogModifierStart', function(f) ctx:common 'FogModifierStart' (f) end)
    d('FogModifierStop', function(f) ctx:common 'FogModifierStop' (f) end)

    d('CreateTextTagUnitBJ', function(text, u, zOffset, size, r, g, b, a)
        local t = ctx:common 'CreateTextTag' ()
        ctx:common 'SetTextTagText' (t, text, size)
        local d_ = ctx:unit(u)
        if d_ then ctx:common 'SetTextTagPos' (t, d_.x, d_.y, (d_.z or 0) + zOffset) end
        return setLast('texttag', t)
    end)
    d('CreateTextTagLocBJ', function(text, loc, zOffset, size, r, g, b, a)
        local t = ctx:common 'CreateTextTag' ()
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        ctx:common 'SetTextTagText' (t, text, size)
        ctx:common 'SetTextTagPos' (t, l.x, l.y, zOffset)
        return setLast('texttag', t)
    end)
    d('SetTextTagTextBJ', function(t, text, size) ctx:common 'SetTextTagText' (t, text, size) end)
    d('SetTextTagPosUnitBJ', function(t, u, zOffset)
        local d_ = ctx:unit(u)
        if d_ then ctx:common 'SetTextTagPos' (t, d_.x, d_.y, (d_.z or 0) + zOffset) end
    end)
    d('SetTextTagColorBJ', function(t, r, g, b, a) ctx:common 'SetTextTagColor' (t, r, g, b, a) end)
    d('SetTextTagVelocityBJ', function() end)
    d('SetTextTagPermanentBJ', function(t, flag) ctx:common 'SetTextTagPermanent' (t, flag) end)
    d('SetTextTagAgeBJ', function(t, age) ctx:common 'SetTextTagAge' (t, age) end)
    d('SetTextTagLifespanBJ', function(t, span) ctx:common 'SetTextTagLifespan' (t, span) end)
    d('SetTextTagFadepointBJ', function(t, p) ctx:common 'SetTextTagFadepoint' (t, p) end)
    d('SetTextTagSuspendedBJ', function(t, flag) ctx:common 'SetTextTagSuspended' (t, flag) end)
    d('DestroyTextTagBJ', function(t) ctx:common 'DestroyTextTag' (t) end)

    d('AddLightningLoc', function(name, a, b)
        return setLast('lightning', ctx:common 'AddLightningLoc' (name, a, b))
    end)
    d('DestroyLightningBJ', function(l) ctx:common 'DestroyLightning' (l) end)
    d('MoveLightningLoc', function(l, a, b) ctx:common 'MoveLightningLoc' (l, a, b) end)

    -- ---------------------------------------------------------------
    -- 任务 / 排行榜 / 多面板 / 对话框
    -- ---------------------------------------------------------------
    d('CreateQuestBJ', function(questType, title, description, iconPath)
        local q = ctx:common 'CreateQuest' ()
        ctx:common 'QuestSetTitle' (q, title)
        ctx:common 'QuestSetDescription' (q, description)
        return setLast('quest', q)
    end)
    d('CreateQuestItemBJ', function(q, description)
        local qi = ctx:common 'QuestCreateItem' (q)
        ctx:common 'QuestItemSetDescription' (qi, description)
        return setLast('questitem', qi)
    end)
    d('QuestSetCompletedBJ', function(q, flag) ctx:common 'QuestSetCompleted' (q, flag) end)
    d('QuestSetFailedBJ', function(q, flag) ctx:common 'QuestSetFailed' (q, flag) end)
    d('QuestSetDiscoveredBJ', function(q, flag) ctx:common 'QuestSetDiscovered' (q, flag) end)
    d('QuestSetRequiredBJ', function(q, flag) ctx:common 'QuestSetRequired' (q, flag) end)
    d('QuestSetTitleBJ', function(q, title) ctx:common 'QuestSetTitle' (q, title) end)
    d('QuestSetDescriptionBJ', function(q, d_) ctx:common 'QuestSetDescription' (q, d_) end)
    d('QuestItemSetCompletedBJ', function(qi, flag) ctx:common 'QuestItemSetCompleted' (qi, flag) end)
    d('QuestItemSetDescriptionBJ', function(qi, d_) ctx:common 'QuestItemSetDescription' (qi, d_) end)
    d('DestroyQuestBJ', function(q) ctx:common 'DestroyQuest' (q) end)

    d('LeaderboardAddItemBJ', function(p, lb, label, value)
        ctx:common 'LeaderboardAddItem' (lb, label, value, p)
    end)
    d('LeaderboardSetLabelBJ', function(lb, label) ctx:common 'LeaderboardSetLabel' (lb, label) end)
    d('LeaderboardDisplayBJ', function(show, lb) ctx:common 'LeaderboardDisplay' (lb, show) end)

    d('MultiboardSetTitleTextBJ', function(mb, text) ctx:common 'MultiboardSetTitleText' (mb, text) end)
    d('MultiboardDisplayBJ', function(show, mb) ctx:common 'MultiboardDisplay' (mb, show) end)
    d('MultiboardMinimizeBJ', function(minimize, mb) ctx:common 'MultiboardMinimize' (mb, minimize) end)


    -- ---------------------------------------------------------------
    -- 文本输出
    -- ---------------------------------------------------------------
    d('DisplayTextToForce', function(force, text)
        ctx:common 'DisplayTextToPlayer' (ctx:localPlayer(), 0, 0, text)
    end)
    d('DisplayTimedTextToForce', function(force, duration, text)
        ctx:common 'DisplayTimedTextToPlayer' (ctx:localPlayer(), 0, 0, duration, text)
    end)
    d('BJDebugMsg', function(msg)
        ctx:printText('debug', ctx:localPlayer(), msg)
    end)

    -- ---------------------------------------------------------------
    -- 时间 / 天气
    -- ---------------------------------------------------------------
    d('GetTimeOfDay', function() return ctx.timeOfDay or 8.0 end)
    d('SetTimeOfDay', function(whatTime) ctx:setGameState(C.GAME_STATE_TIME_OF_DAY or 2, whatTime) end)
    d('SetTimeOfDayScalePercentBJ', function(p) ctx.timeScale = p end)
    d('GetTimeOfDayScalePercentBJ', function() return ctx.timeScale or 100 end)
    d('SuspendTimeOfDay', function(b) ctx.timeSuspended = b and true or false end)
    d('ResumeTimeOfDay', function() ctx.timeSuspended = false end)
    d('SuspendTimeOfDayBJ', function(b) ctx.timeSuspended = b and true or false end)

    -- ---------------------------------------------------------------
    -- 存档相关（映射到 gamecache）
    -- ---------------------------------------------------------------
    d('InitGameCacheBJ', function(name)
        return setLast('gamecache', ctx:common 'InitGameCache' (name))
    end)
    d('StoreIntegerBJ', function(value, key, mission, cache)
        ctx:common 'StoreInteger' (cache, mission, key, value)
    end)
    d('GetStoredIntegerBJ', function(key, mission, cache)
        return ctx:common 'GetStoredInteger' (cache, mission, key)
    end)
    d('HaveStoredIntegerBJ', function(key, mission, cache)
        return ctx:common 'HaveStoredInteger' (cache, mission, key)
    end)

    -- ---------------------------------------------------------------
    -- 其它
    -- ---------------------------------------------------------------
    d('SetCameraBoundsToRect', function(rect) end)
    d('SetCameraBoundsToRectForPlayerBJ', function(p, rect) end)
    d('PanCameraToTimedLocWithZForPlayer', function() end)
    d('VolumeGroupSetVolumeBJ', function() end)
    d('VolumeGroupResetBJ', function() end)
    d('SetCineModeVolumeGroupsBJ', function() end)
    d('SetCineModeVolumeGroupsImmediateBJ', function() end)
    d('SetSpeechVolumeGroupsBJ', function() end)
    d('SetSpeechVolumeGroupsImmediateBJ', function() end)
    d('PlaySoundBJ', function(soundHandle) ctx:common 'PlaySound' (soundHandle, 100, 100) end)
    d('PlaySoundOnUnitBJ', function(soundHandle, volume, u)
        ctx:common 'PlaySound' (soundHandle, volume, 100)
    end)
    d('PlaySoundAtPointBJ', function(soundHandle, volume, loc, rate)
        ctx:common 'PlaySound' (soundHandle, volume, rate or 100)
    end)
    d('StopSoundBJ', function(soundHandle, fadeOut) ctx:common 'StopSound' (soundHandle) end)
    d('EndThematicMusicBJ', function() end)

    ctx:defs('jass.code', M)
end

return N
