-- sim/src/sim/natives_common.lua — jass.common 的真实语义实现
--
-- 只实现有实际行为含义的 native（创建/销毁、状态、事件、枚举、存储……）。
-- 其余函数由 generic.lua 按签名兜底，仍然可以调用。
local N = {}

function N.install(ctx)
    local C = ctx.consts['jass.common'] or {}
    local M = {}
    local function d(name, fn) M[name] = fn end

    local function fn(x)
        x = x or 0
        return x * 1.0
    end

    local function dist2(x1, y1, x2, y2)
        local dx, dy = x1 - x2, y1 - y2
        return dx * dx + dy * dy
    end

    -- ==================================================================
    -- 数学 / 转换
    -- ==================================================================
    d('Sin', math.sin)
    d('Cos', math.cos)
    d('Tan', math.tan)
    d('Asin', math.asin)
    d('Acos', math.acos)
    d('Atan', math.atan)
    d('Atan2', function(y, x) return math.atan(y, x) end)
    d('SquareRoot', function(x) return math.sqrt(x or 0) end)
    d('Pow', function(x, p) return (x or 0) ^ (p or 0) end)
    d('I2R', function(i) return (i or 0) * 1.0 end)
    d('R2I', function(r) return math.floor((r or 0) + 0.5) end)
    d('R2S', function(r) return tostring(r or 0) end)
    d('S2R', function(s) return tonumber(s) or 0.0 end)
    d('I2S', function(i) return tostring(math.tointeger(i) or i or 0) end)
    d('S2I', function(s) return math.tointeger(tonumber(s) or 0) or 0 end)
    d('Deg2Rad', function(d_) return (d_ or 0) * math.pi / 180 end)
    d('Rad2Deg', function(r) return (r or 0) * 180 / math.pi end)
    d('StringLength', function(s) return #tostring(s or '') end)
    d('SubString', function(s, start, end_)
        s = tostring(s or '')
        start = math.max(0, math.floor(start or 0)) + 1
        end_ = math.floor(end_ or 0)
        if end_ < start then return '' end
        return s:sub(start, end_)
    end)
    d('StringCase', function(s, upper)
        s = tostring(s or '')
        if upper then return s:upper() end
        return s:lower()
    end)
    d('GetHandleId', function(h)
        if h == nil then return 0 end
        if type(h) == 'number' then return h end
        return ctx.handle:id(h) or 0
    end)
    d('GetRandomInt', function(low, high)
        low = math.floor(low or 0)
        high = math.floor(high or 0)
        if high < low then low, high = high, low end
        return math.random(low, high)
    end)
    d('GetRandomReal', function(low, high)
        low, high = low or 0.0, high or 0.0
        if high < low then low, high = high, low end
        return low + (high - low) * math.random()
    end)
    d('SetRandomSeed', function(seed) math.randomseed(seed or 0) end)

    -- ==================================================================
    -- 玩家 / 玩家组
    -- ==================================================================
    d('Player', function(i) return ctx:player(i).handle end)
    d('GetPlayerId', function(p)
        local id = ctx:playerId(p)
        return id or 0
    end)
    d('GetPlayerName', function(p) return ctx:player(ctx:playerId(p) or 0).name end)
    d('SetPlayerName', function(p, name)
        local pl = ctx:player(ctx:playerId(p) or 0)
        local old = pl.name
        pl.name = tostring(name or ''):sub(1, 15)
        return old
    end)
    d('GetPlayerRace', function(p) return ctx:player(ctx:playerId(p) or 0).race end)
    d('GetPlayerColor', function(p) return ctx:player(ctx:playerId(p) or 0).color end)
    d('GetPlayerController', function(p) return ctx:player(ctx:playerId(p) or 0).controller end)
    d('GetPlayerSlotState', function(p) return ctx:player(ctx:playerId(p) or 0).slot_state end)
    d('GetPlayerTeam', function(p) return ctx:player(ctx:playerId(p) or 0).team end)
    d('GetPlayerStartLocation', function(p) return ctx:player(ctx:playerId(p) or 0).start_location end)
    d('SetPlayerTeam', function(p, team) ctx:player(ctx:playerId(p) or 0).team = team end)
    d('SetPlayerColor', function(p, color) ctx:player(ctx:playerId(p) or 0).color = color end)
    d('SetPlayerRace', function(p, race) ctx:player(ctx:playerId(p) or 0).race = race end)
    d('GetPlayerSelectable', function() return true end)
    d('GetLocalPlayer', function() return ctx:localPlayer() end)
    d('GetPlayerState', function(p, which) return ctx:getPlayerState(p, which) end)
    d('SetPlayerState', function(p, which, value) ctx:setPlayerState(p, which, value) end)
    d('SetPlayerHandicap', function(p, v) ctx:player(ctx:playerId(p) or 0).handicap = v end)
    d('GetPlayerHandicap', function(p) return ctx:player(ctx:playerId(p) or 0).handicap end)
    d('SetPlayerHandicapXP', function(p, v) ctx:player(ctx:playerId(p) or 0).handicap_xp = v end)
    d('IsPlayerAlly', function(a, b) return ctx:isAlly(a, b) end)
    d('SetPlayerAlliance', function(a, b, t, flag) ctx:setAlliance(a, b, t, flag) end)
    d('GetPlayerAlliance', function(a, b, t) return ctx:getAlliance(a, b, t) end)

    d('CreateForce', function()
        local h = ctx.handle:new('force', 'CreateForce')
        ctx.forceData = ctx.forceData or {}
        ctx.forceData[ctx.handle:id(h)] = { players = {}, order = {} }
        return h
    end)
    local function forceOf(h)
        ctx.forceData = ctx.forceData or {}
        local rec = ctx.handle:check(h, 'force')
        return rec and ctx.forceData[rec.id]
    end
    d('DestroyForce', function(h)
        local rec = ctx.handle:rec(h)
        if rec then ctx.forceData[rec.id] = nil end
        return ctx.handle:destroy(h, { reason = 'DestroyForce' })
    end)
    d('ForceAddPlayer', function(force, p)
        local f = forceOf(force)
        if not f then return end
        local id = ctx:playerId(p) or 0
        f.players[id] = true
        f.order[#f.order + 1] = id
    end)
    d('ForceRemovePlayer', function(force, p)
        local f = forceOf(force)
        if not f then return end
        local id = ctx:playerId(p) or 0
        f.players[id] = nil
        for i = #f.order, 1, -1 do
            if f.order[i] == id then table.remove(f.order, i) end
        end
    end)
    d('ForceClear', function(force)
        local f = forceOf(force)
        if f then
            f.players = {}; f.order = {}
        end
    end)
    d('IsPlayerInForce', function(p, force)
        local f = forceOf(force)
        if not f then return false end
        return f.players[ctx:playerId(p) or 0] == true
    end)
    d('ForForce', function(force, callback)
        local f = forceOf(force)
        if not f or not callback then return end
        local snapshot = {}
        for i, id in ipairs(f.order) do snapshot[i] = id end
        for _, id in ipairs(snapshot) do
            ctx:pushResponse { forcePlayer = ctx.players[id].handle }
            local ok, err = pcall(callback)
            ctx:popResponse()
            if not ok then ctx.errors[#ctx.errors + 1] = { message = tostring(err) } end
        end
    end)
    d('ForceEnumPlayers', function(force, filter)
        local f = forceOf(force)
        if not f then return end
        local filterFn = filter and ctx:boolFn(filter)
        for i = 0, 15 do
            local pass = true
            if filterFn then
                ctx:pushResponse { filterPlayer = ctx.players[i].handle }
                local ok, r = pcall(filterFn)
                ctx:popResponse()
                if not ok or r == false then pass = false end
            end
            if pass then
                f.players[i] = true
                f.order[#f.order + 1] = i
            end
        end
    end)
    d('GetForcePlayer', function() return (ctx:response() or {}).forcePlayer end)

    -- ==================================================================
    -- 单位
    -- ==================================================================
    d('CreateUnit', function(whichPlayer, unitid, x, y, face)
        return ctx:newUnit(unitid, whichPlayer, x, y, face)
    end)
    d('CreateUnitAtLoc', function(whichPlayer, unitid, loc, face)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:newUnit(unitid, whichPlayer, l.x, l.y, face)
    end)
    d('CreateUnitByName', function(whichPlayer, name, x, y, face)
        return ctx:newUnit(0, whichPlayer, x, y, face)
    end)
    d('RemoveUnit', function(u)
        local data = ctx:unit(u)
        if not data then return end
        ctx:killUnit(u)
        ctx:removeUnit(u)
        ctx.handle:destroy(u, { reason = 'RemoveUnit' })
    end)
    d('KillUnit', function(u) ctx:killUnit(u) end)
    d('ReviveHero', function(u, x, y, doEyecandy)
        local data = ctx:unit(u)
        if not data then return false end
        data.dead = false
        data.life = data.max_life
        data.x, data.y = x or data.x, y or data.y
        ctx:emit('unitevent', { unit = u, eventid = C.EVENT_UNIT_HERO_REVIVE_FINISH })
        return true
    end)
    d('ReviveHeroLoc', function(u, loc, doEyecandy)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:common 'ReviveHero' (u, l.x, l.y, doEyecandy)
    end)
    d('GetUnitX', function(u)
        local data = ctx:unit(u); return data and data.x or 0.0
    end)
    d('GetUnitY', function(u)
        local data = ctx:unit(u); return data and data.y or 0.0
    end)
    d('GetUnitFacing', function(u)
        local data = ctx:unit(u); return data and data.facing or 0.0
    end)
    d('SetUnitFacing', function(u, f)
        local data = ctx:unit(u); if data then data.facing = f end
    end)
    d('SetUnitFacingTimed', function(u, f, t)
        local data = ctx:unit(u); if data then data.facing = f end
    end)
    d('SetUnitX', function(u, x)
        local data = ctx:unit(u)
        if data then ctx:moveUnit(u, x, data.y) end
    end)
    d('SetUnitY', function(u, y)
        local data = ctx:unit(u)
        if data then ctx:moveUnit(u, data.x, y) end
    end)
    d('SetUnitPosition', function(u, x, y) ctx:moveUnit(u, x, y) end)
    d('SetUnitPositionLoc', function(u, loc)
        local l = ctx:loc(loc)
        if l then ctx:moveUnit(u, l.x, l.y) end
    end)
    d('GetUnitLoc', function(u)
        local data = ctx:unit(u)
        return ctx:location(data and data.x or 0.0, data and data.y or 0.0)
    end)
    d('GetUnitTypeId', function(u)
        local data = ctx:unit(u); return data and data.typeId or 0
    end)
    d('GetUnitName', function(u)
        local data = ctx:unit(u); return data and data.name or ''
    end)
    d('GetUnitLevel', function(u)
        local data = ctx:unit(u); return data and data.level or 0
    end)
    d('GetUnitOwner', function(u)
        local data = ctx:unit(u); return data and data.owner
    end)
    d('GetOwningPlayer', function(u)
        local data = ctx:unit(u); return data and data.owner
    end)
    d('GetUnitPointValue', function(u) return 1 end)
    d('GetUnitPointValueByType', function(t) return 1 end)
    d('SetUnitOwner', function(u, p, changeColor)
        local data = ctx:unit(u)
        if data then
            data.owner = p; data.owner_player = p
        end
    end)
    d('SetUnitUserData', function(u, v)
        local data = ctx:unit(u); if data then data.user_data = v end
    end)
    d('GetUnitUserData', function(u)
        local data = ctx:unit(u); return data and data.user_data or 0
    end)
    d('ShowUnit', function(u, show)
        local data = ctx:unit(u); if data then data.hidden = not show end
    end)
    d('IsUnitHidden', function(u)
        local data = ctx:unit(u); return data and data.hidden or false
    end)
    d('PauseUnit', function(u, pause)
        local data = ctx:unit(u); if data then data.paused = pause and true or false end
    end)
    d('IsUnitPaused', function(u)
        local data = ctx:unit(u); return data and data.paused or false
    end)
    d('SetUnitInvulnerable', function(u, flag)
        local data = ctx:unit(u); if data then data.invulnerable = flag and true or false end
    end)
    d('IsUnitInvulnerable', function(u)
        local data = ctx:unit(u); return data and data.invulnerable or false
    end)
    d('SetUnitScale', function(u, x, y, z)
        local data = ctx:unit(u); if data then data.scale = x end
    end)
    d('SetUnitVertexColor', function(u, r, g, b, a)
        local data = ctx:unit(u); if data then data.vertex_color = { r, g, b, a } end
    end)
    d('SetUnitTimeScale', function(u, s)
        local data = ctx:unit(u); if data then data.time_scale = s end
    end)
    d('SetUnitMoveSpeed', function(u, s)
        local data = ctx:unit(u); if data then data.move_speed = s end
    end)
    d('GetUnitMoveSpeed', function(u)
        local data = ctx:unit(u); return data and data.move_speed or 0.0
    end)
    d('SetUnitTurnSpeed', function(u, s)
        local data = ctx:unit(u); if data then data.turn_speed = s end
    end)
    d('GetUnitTurnSpeed', function(u)
        local data = ctx:unit(u); return data and data.turn_speed or 0.0
    end)
    d('SetUnitAcquireRange', function(u, r)
        local data = ctx:unit(u); if data then data.acquire_range = r end
    end)
    d('GetUnitAcquireRange', function(u)
        local data = ctx:unit(u); return data and data.acquire_range or 0.0
    end)
    d('SetUnitCreepGuard', function() end)
    d('SetUnitExploded', function() end)
    d('SetUnitAnimation', function(u, anim)
        local data = ctx:unit(u); if data then data.animation = anim end
    end)
    d('QueueUnitAnimation', function() end)
    d('SetUnitAnimationByIndex', function() end)
    d('SetUnitAnimationWithRarity', function() end)
    d('AddUnitAnimationProperties', function() end)
    d('SetUnitBlendTime', function() end)
    d('SetUnitTimeScalePercent', function(u, p) end)
    d('UnitApplyTimedLife', function(u, buffId, duration)
        local data = ctx:unit(u)
        if not data then return end
        data.timed_life = (data.timed_life or 0) + duration
        local h = u
        ctx.sched:schedule(ctx.sched.now + duration, function()
            local d2 = ctx:unit(h)
            if d2 and not d2.removed then ctx:killUnit(h) end
        end, 'timedlife')
    end)
    d('UnitShareVision', function() end)
    d('UnitAddSleep', function() end)
    d('UnitAddSleepPerm', function() end)
    d('UnitWakeUp', function() end)
    d('SetUnitCreepSleep', function() end)
    d('SetUnitRallyPoint', function() end)
    d('SetUnitRallyUnit', function() end)
    d('SetUnitRallyDestructable', function() end)
    d('SetUnitColor', function() end)
    d('SetUnitRescuable', function() end)
    d('SetUnitRescueRange', function() end)
    d('UnitAddIndicator', function() end)
    d('UnitDamageIndicator', function() end)

    d('GetUnitState', function(u, which)
        local data = ctx:unit(u)
        if not data then return 0.0 end
        local field = ctx.unitStateField[which]
        return field and data[field] or 0.0
    end)
    d('SetUnitState', function(u, which, value)
        local data = ctx:unit(u)
        if not data then return end
        local field = ctx.unitStateField[which]
        if field then data[field] = value end
        ctx:emit('unitstate', { unit = u, state = which, value = value })
    end)
    d('GetWidgetLife', function(w)
        local data = ctx:unit(w)
        if data then return data.life end
        local ddata = ctx:destructable(w)
        if ddata then return ddata.life end
        return 0.0
    end)
    d('SetWidgetLife', function(w, life)
        local data = ctx:unit(w)
        if data then
            data.life = math.max(0, life)
            if data.life <= 0 and not data.dead then ctx:killUnit(w) end
            return
        end
        local ddata = ctx:destructable(w)
        if ddata then ddata.life = math.max(0, life) end
    end)
    d('IsUnitType', function(u, which)
        return ctx:unitFlagged(u, which)
    end)
    d('IsUnit', function(u) return ctx:unit(u) ~= nil end)
    d('GetUnitStateSwap', function(which, u) return ctx:common 'GetUnitState' (u, which) end)
    d('UnitDamageTarget', function(source, target, amount, attack, damageType, weaponType, ability, isRanged, isAttack)
        local data = ctx:unit(target)
        if not data then return false end
        local dmg = amount or 0.0
        if data.invulnerable then dmg = 0 end
        data.life = math.max(0, data.life - dmg)
        ctx:pushResponse { damage = dmg, damageSource = source, unit = target }
        ctx:emit('unitevent', {
            unit = target,
            eventid = C.EVENT_UNIT_DAMAGED,
            damage = dmg,
            damageSource = source,
        })
        ctx:emit('playerunit', {
            unit = target,
            eventid = C.EVENT_PLAYER_UNIT_ATTACKED,
            damage = dmg,
            attacker = source,
        })
        ctx:popResponse()
        if data.life <= 0 and not data.dead then ctx:killUnit(target) end
        return true
    end)
    d('UnitDamagePoint', function() return false end)
    d('GetEventDamage', function() return (ctx:response() or {}).damage or 0.0 end)
    d('GetEventDamageSource', function() return (ctx:response() or {}).damageSource end)
    d('GetAttacker', function() return (ctx:response() or {}).attacker end)
    d('GetAttackedUnitBJ', function() return (ctx:response() or {}).unit end)
    d('GetDyingUnit', function() return (ctx:response() or {}).unit end)
    d('GetKillingUnit', function() return (ctx:response() or {}).killer end)
    d('GetTriggerUnit', function() return (ctx:response() or {}).unit end)
    d('GetTriggerWidget', function() return (ctx:response() or {}).widget or (ctx:response() or {}).unit end)
    d('GetEnteringUnit', function() return (ctx:response() or {}).unit end)
    d('GetLeavingUnit', function() return (ctx:response() or {}).unit end)
    d('GetSummoningUnit', function() return (ctx:response() or {}).summoningUnit end)
    d('GetSummonedUnit', function() return (ctx:response() or {}).unit end)
    d('GetOrderedUnit', function() return (ctx:response() or {}).unit end)
    d('GetOrderTargetUnit', function() return (ctx:response() or {}).targetUnit end)
    d('GetOrderTargetDestructable', function() return (ctx:response() or {}).targetDestructable end)
    d('GetOrderTargetItem', function() return (ctx:response() or {}).targetItem end)
    d('GetTriggerPlayer', function()
        local r = ctx:response() or {}
        local id = r.playerid
        if id == nil and r.player ~= nil then id = ctx:playerId(r.player) end
        return ctx.players[id or 0].handle
    end)
    d('GetTriggeringTrigger', function() return (ctx:response() or {}).trigger end)
    d('GetTriggerEventId', function() return (ctx:response() or {}).eventid end)
    d('GetTriggerEvalCount', function(t)
        local data = ctx:trigger(t); return data and data.eval_count or 0
    end)
    d('GetTriggerExecCount', function(t)
        local data = ctx:trigger(t); return data and data.exec_count or 0
    end)
    d('GetTriggeringRegion', function() return (ctx:response() or {}).region end)
    d('GetTriggeringTrackable', function() return (ctx:response() or {}).trackable end)
    d('GetTriggerDestructable', function() return (ctx:response() or {}).widget end)
    d('GetEventPlayerChatString', function() return (ctx:response() or {}).text or '' end)
    d('GetEventPlayerChatStringMatched', function() return (ctx:response() or {}).matched or '' end)
    d('GetEventPlayerState', function() return (ctx:response() or {}).state end)
    d('GetEventUnitState', function() return (ctx:response() or {}).state end)
    d('GetEventGameState', function() return (ctx:response() or {}).state end)
    d('GetEventTargetUnit', function() return (ctx:response() or {}).targetUnit end)
    d('GetOrderPointX', function() return (ctx:response() or {}).x or 0.0 end)
    d('GetOrderPointY', function() return (ctx:response() or {}).y or 0.0 end)
    d('GetOrderPointLoc', function()
        local r = ctx:response() or {}
        return ctx:location(r.x or 0.0, r.y or 0.0)
    end)
    d('GetOrderTarget', function() return (ctx:response() or {}).targetUnit end)
    d('GetIssuedOrderId', function() return (ctx:response() or {}).order or 0 end)
    d('IsUnitInRange', function(u, other, distance)
        local a, b = ctx:unit(u), ctx:unit(other)
        if not a or not b then return false end
        return dist2(a.x, a.y, b.x, b.y) <= (distance or 0) ^ 2
    end)
    d('IsUnitInRangeXY', function(u, x, y, distance)
        local a = ctx:unit(u)
        if not a then return false end
        return dist2(a.x, a.y, x or 0.0, y or 0.0) <= (distance or 0) ^ 2
    end)
    d('IsUnitInRangeLoc', function(u, loc, distance)
        local l = ctx:loc(loc) or { x = 0.0, y = 0.0 }
        local a = ctx:unit(u)
        if not a then return false end
        return dist2(a.x, a.y, l.x, l.y) <= (distance or 0) ^ 2
    end)

    -- 技能
    d('UnitAddAbility', function(u, id)
        local data = ctx:unit(u)
        if not data then return false end
        data.abilities[id] = data.abilities[id] or 1
        return true
    end)
    d('UnitRemoveAbility', function(u, id)
        local data = ctx:unit(u)
        if not data then return false end
        local had = data.abilities[id] ~= nil
        data.abilities[id] = nil
        return had
    end)
    d('UnitMakeAbilityPermanent', function() return true end)
    d('UnitRemoveBuffs', function(u, removePositive, removeNegative)
        local data = ctx:unit(u)
        if data then data.buffs = {} end
    end)
    d('UnitRemoveBuffsEx', function() end)
    d('UnitHasBuffsEx', function() return false end)
    d('UnitCountBuffsEx', function() return 0 end)
    d('UnitAddBuff', function() end)
    d('GetUnitAbilityLevel', function(u, id)
        local data = ctx:unit(u)
        if not data then return 0 end
        return data.abilities[id] or 0
    end)
    d('SetUnitAbilityLevel', function(u, id, level)
        local data = ctx:unit(u)
        if not data then return 0 end
        if data.abilities[id] then data.abilities[id] = level end
        return data.abilities[id] or 0
    end)
    d('IncUnitAbilityLevel', function(u, id)
        return ctx:common 'SetUnitAbilityLevel' (u, id, (ctx:common 'GetUnitAbilityLevel' (u, id) or 0) + 1)
    end)
    d('DecUnitAbilityLevel', function(u, id)
        return ctx:common 'SetUnitAbilityLevel' (u, id, math.max(0, (ctx:common 'GetUnitAbilityLevel' (u, id) or 0) - 1))
    end)
    d('SelectUnit', function(u, flag)
        local data = ctx:unit(u)
        if data then data.selected = flag and true or false end
        if flag then
            ctx:emit('playerunit', { unit = u, eventid = C.EVENT_PLAYER_UNIT_SELECTED, playerid = 0 })
        end
    end)
    d('ClearSelection', function()
        for _, data in ipairs(ctx.units) do data.selected = false end
    end)
    d('GetSelectedUnit', function()
        for _, data in ipairs(ctx.units) do
            if data.selected and not data.dead then return data.handle end
        end
        return nil
    end)
    d('GetUnitRallyPoint', function(u)
        local data = ctx:unit(u)
        return ctx:location(data and data.x or 0.0, data and data.y or 0.0)
    end)
    d('GetUnitRallyUnit', function() return nil end)
    d('GetUnitRallyDestructable', function() return nil end)
    d('SetUnitAbilityCooldown', function() end)
    d('UnitResetCooldown', function() end)
    d('UnitStripHeroLevel', function(u, levels)
        local data = ctx:unit(u)
        if data then data.hero_level = math.max(1, (data.hero_level or 1) - (levels or 1)) end
        return true
    end)
    d('GetHeroLevel', function(u)
        local data = ctx:unit(u); return data and (data.hero_level or 1) or 0
    end)
    d('SetHeroLevel', function(u, level, showEyeCandy)
        local data = ctx:unit(u)
        if data then
            data.hero_level = level; data.hero = true
        end
    end)
    d('GetHeroXP', function(u)
        local data = ctx:unit(u); return data and data.xp or 0
    end)
    d('SetHeroXP', function(u, xp, showEyeCandy)
        local data = ctx:unit(u)
        if data then data.xp = xp end
    end)
    d('AddHeroXP', function(u, xp, showEyeCandy)
        local data = ctx:unit(u)
        if data then data.xp = (data.xp or 0) + (xp or 0) end
    end)
    local heroAttrs = { Str = 'str', Agi = 'agi', Int = 'int' }
    for suffix, field in pairs(heroAttrs) do
        d('GetHero' .. suffix, function(u, includeBonuses)
            local data = ctx:unit(u)
            return data and data[field] or 0
        end)
        d('SetHero' .. suffix, function(u, value, permanent)
            local data = ctx:unit(u)
            if data then data[field] = value end
        end)
        d('ModifyHero' .. suffix, function(u, value, method)
            local data = ctx:unit(u)
            if data then data[field] = (data[field] or 0) + (value or 0) end
        end)
    end
    d('GetHeroProperName', function(u)
        local data = ctx:unit(u); return data and data.name or ''
    end)

    -- 物品（单位侧）
    d('UnitAddItem', function(u, item)
        local data = ctx:unit(u)
        local idata = ctx:item(item)
        if not data or not idata then return false end
        for slot = 1, 6 do
            if not data.items[slot] then
                data.items[slot] = item
                idata.owner = u
                ctx:emit('playerunit', {
                    unit = u, eventid = C.EVENT_PLAYER_UNIT_PICKUP_ITEM, item = item,
                })
                return true
            end
        end
        return false
    end)
    d('UnitAddItemById', function(u, itemId)
        local item = ctx:newItem(itemId)
        if ctx:common 'UnitAddItem' (u, item) then return item end
        ctx.handle:destroy(item, { reason = 'UnitAddItemById(full)' })
        return nil
    end)
    d('UnitAddItemToSlotById', function(u, itemId, slot)
        local data = ctx:unit(u)
        if not data then return false end
        local item = ctx:newItem(itemId)
        data.items[slot] = item
        return true
    end)
    d('UnitRemoveItem', function(u, item)
        local data = ctx:unit(u)
        if not data then return end
        for slot = 1, 6 do
            if data.items[slot] == item then
                data.items[slot] = nil
                ctx:emit('playerunit', {
                    unit = u, eventid = C.EVENT_PLAYER_UNIT_DROP_ITEM, item = item,
                })
                return
            end
        end
    end)
    d('UnitRemoveItemFromSlot', function(u, slot)
        local data = ctx:unit(u)
        if not data then return nil end
        local item = data.items[slot]
        data.items[slot] = nil
        return item
    end)
    d('UnitItemInSlot', function(u, slot)
        local data = ctx:unit(u)
        return data and data.items[slot or 1] or nil
    end)
    d('UnitInventorySize', function() return 6 end)

    -- 命令
    local function issue(kind, u, order, extra)
        local data = ctx:unit(u)
        if not data then return false end
        local entry = { order = order, kind = kind }
        for k, v in pairs(extra or {}) do entry[k] = v end
        data.orders[#data.orders + 1] = entry
        local payload = {
            unit = u,
            order = order,
            targetUnit = extra and extra.targetUnit,
            x = extra and extra.x,
            y = extra and extra.y,
        }
        local specific = C.EVENT_PLAYER_UNIT_ISSUED_ORDER
        if kind == 'point' then
            specific = C.EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER
        elseif kind == 'target' then
            specific = C.EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER
        end
        payload.eventid = specific
        ctx:emit('playerunit', payload)
        ctx:emit('unitevent', {
            unit = u,
            eventid = C.EVENT_UNIT_ISSUED_ORDER,
            order = order,
            x = payload.x,
            y = payload.y,
            targetUnit = payload.targetUnit,
        })
        return true
    end
    d('IssueImmediateOrder', function(u, order) return issue('immediate', u, order) end)
    d('IssueImmediateOrderById', function(u, order) return issue('immediate', u, order) end)
    d('IssuePointOrder', function(u, order, x, y) return issue('point', u, order, { x = x, y = y }) end)
    d('IssuePointOrderById', function(u, order, x, y) return issue('point', u, order, { x = x, y = y }) end)
    d('IssuePointOrderLoc', function(u, order, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return issue('point', u, order, { x = l.x, y = l.y })
    end)
    d('IssuePointOrderByIdLoc', function(u, order, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return issue('point', u, order, { x = l.x, y = l.y })
    end)
    d('IssueTargetOrder', function(u, order, target)
        return issue('target', u, order, { targetUnit = target })
    end)
    d('IssueTargetOrderById', function(u, order, target)
        return issue('target', u, order, { targetUnit = target })
    end)

    -- ==================================================================
    -- 单位组
    -- ==================================================================
    d('CreateGroup', function()
        local h = ctx.handle:new('group', 'CreateGroup')
        ctx.groupData = ctx.groupData or {}
        ctx.groupData[ctx.handle:id(h)] = { units = {}, order = {} }
        return h
    end)
    local function groupOf(h)
        ctx.groupData = ctx.groupData or {}
        local rec = ctx.handle:check(h, 'group')
        return rec and ctx.groupData[rec.id]
    end
    ctx.groupOf = groupOf
    d('DestroyGroup', function(h)
        local rec = ctx.handle:rec(h)
        if rec then ctx.groupData[rec.id] = nil end
        return ctx.handle:destroy(h, { reason = 'DestroyGroup' })
    end)
    d('GroupAddUnit', function(g, u)
        local grp = groupOf(g)
        if not grp then return false end
        local rec = ctx.handle:rec(u)
        if not rec then return false end
        if not grp.units[rec.id] then
            grp.units[rec.id] = true
            grp.order[#grp.order + 1] = u
        end
        return true
    end)
    d('GroupRemoveUnit', function(g, u)
        local grp = groupOf(g)
        if not grp then return false end
        local rec = ctx.handle:rec(u)
        if not rec or not grp.units[rec.id] then return false end
        grp.units[rec.id] = nil
        for i = #grp.order, 1, -1 do
            if grp.order[i] == u then table.remove(grp.order, i) end
        end
        return true
    end)
    d('GroupClear', function(g)
        local grp = groupOf(g)
        if grp then
            grp.units = {}; grp.order = {}
        end
    end)
    d('IsUnitInGroup', function(u, g)
        local grp = groupOf(g)
        local rec = ctx.handle:rec(u)
        return (grp and rec and grp.units[rec.id]) == true
    end)
    d('FirstOfGroup', function(g)
        local grp = groupOf(g)
        if not grp then return nil end
        for _, u in ipairs(grp.order) do
            if ctx.handle:isAlive(u) then return u end
        end
        return nil
    end)
    d('ForGroup', function(g, callback)
        local grp = groupOf(g)
        if not grp or not callback then return end
        local snapshot = {}
        for i, u in ipairs(grp.order) do snapshot[i] = u end
        for _, u in ipairs(snapshot) do
            if ctx.handle:isAlive(u) then
                ctx:pushResponse { enumunit = u, unit = u }
                local ok, err = pcall(callback)
                ctx:popResponse()
                if not ok then ctx.errors[#ctx.errors + 1] = { message = tostring(err) } end
            end
        end
    end)
    d('GetEnumUnit', function() return (ctx:response() or {}).enumunit end)
    d('GetFilterUnit', function() return (ctx:response() or {}).filterunit or (ctx:response() or {}).enumunit end)
    d('GetFilterPlayer', function() return (ctx:response() or {}).filterPlayer end)
    d('CountUnitsInGroup', function(g)
        local grp = groupOf(g)
        if not grp then return 0 end
        local n = 0
        for _ in pairs(grp.units) do n = n + 1 end
        return n
    end)

    local function enumCandidates(filterFn, pred)
        local out = {}
        for _, data in ipairs(ctx.units) do
            if not data.dead and not data.removed and pred(data) then
                local pass = true
                if filterFn then
                    ctx:pushResponse { filterunit = data.handle }
                    local ok, r = pcall(filterFn)
                    ctx:popResponse()
                    if not ok or r == false then pass = false end
                end
                if pass then out[#out + 1] = data.handle end
            end
        end
        return out
    end
    local function fillGroup(g, units)
        local grp = groupOf(g)
        if not grp then return end
        for _, u in ipairs(units) do
            local rec = ctx.handle:rec(u)
            if rec and not grp.units[rec.id] then
                grp.units[rec.id] = true
                grp.order[#grp.order + 1] = u
            end
        end
    end
    d('GroupEnumUnitsInRange', function(g, x, y, radius, filter)
        local filterFn = filter and ctx:boolFn(filter)
        local r2 = (radius or 0) ^ 2
        fillGroup(g, enumCandidates(filterFn, function(data)
            return dist2(data.x, data.y, x, y) <= r2
        end))
    end)
    d('GroupEnumUnitsInRect', function(g, rect, filter)
        local r = ctx:rectOf(rect)
        local filterFn = filter and ctx:boolFn(filter)
        if not r then return end
        fillGroup(g, enumCandidates(filterFn, function(data)
            return ctx:rectContains(r, data.x, data.y)
        end))
    end)
    d('GroupEnumUnitsOfPlayer', function(g, p, filter)
        local pid = ctx:playerId(p)
        local filterFn = filter and ctx:boolFn(filter)
        fillGroup(g, enumCandidates(filterFn, function(data)
            return ctx:playerId(data.owner) == pid
        end))
    end)
    d('GroupEnumUnitsOfType', function(g, unitName, filter)
        local filterFn = filter and ctx:boolFn(filter)
        fillGroup(g, enumCandidates(filterFn, function(data)
            return data.name == unitName
        end))
    end)
    d('GroupEnumUnitsSelected', function(g, p, filter)
        local pid = ctx:playerId(p)
        local filterFn = filter and ctx:boolFn(filter)
        fillGroup(g, enumCandidates(filterFn, function(data)
            return data.selected and ctx:playerId(data.owner) == pid
        end))
    end)
    d('GroupEnumUnitsInRangeOfLoc', function(g, loc, radius, filter)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        ctx:common 'GroupEnumUnitsInRange' (g, l.x, l.y, radius, filter)
    end)

    -- ==================================================================
    -- 点 / 矩形 / 区域
    -- ==================================================================
    d('CreateLocation', function(x, y) return ctx:location(x, y) end)
    d('Location', function(x, y) return ctx:location(x, y) end)
    d('RemoveLocation', function(l) ctx:removeLocation(l) end)
    d('GetLocationX', function(l)
        local d_ = ctx:loc(l); return d_ and d_.x or 0.0
    end)
    d('GetLocationY', function(l)
        local d_ = ctx:loc(l); return d_ and d_.y or 0.0
    end)
    d('GetLocationZ', function() return 0.0 end)
    d('SetLocation', function(l, x, y)
        local d_ = ctx:loc(l)
        if d_ then d_.x, d_.y = x, y end
    end)
    d('MoveLocation', function(l, x, y)
        local d_ = ctx:loc(l)
        if d_ then d_.x, d_.y = x, y end
    end)
    d('Rect', function(x, y, x2, y2) return ctx:rect(x, y, x2, y2) end)
    d('RectFromLoc', function(a, b)
        local la, lb = ctx:loc(a) or { x = 0, y = 0 }, ctx:loc(b) or { x = 0, y = 0 }
        return ctx:rect(la.x, la.y, lb.x, lb.y)
    end)
    d('RemoveRect', function(r) ctx:removeRect(r) end)
    d('SetRect', function(r, x, y, x2, y2)
        local d_ = ctx:rectOf(r)
        if d_ then
            d_.minx, d_.maxx = math.min(x, x2), math.max(x, x2)
            d_.miny, d_.maxy = math.min(y, y2), math.max(y, y2)
        end
    end)
    d('SetRectFromLoc', function(r, a, b)
        local la, lb = ctx:loc(a) or { x = 0, y = 0 }, ctx:loc(b) or { x = 0, y = 0 }
        ctx:common 'SetRect' (r, la.x, la.y, lb.x, lb.y)
    end)
    d('MoveRectTo', function(r, x, y)
        local d_ = ctx:rectOf(r)
        if not d_ then return end
        local w, h = d_.maxx - d_.minx, d_.maxy - d_.miny
        d_.minx, d_.maxx = x, x + w
        d_.miny, d_.maxy = y, y + h
    end)
    d('MoveRectToLoc', function(r, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        ctx:common 'MoveRectTo' (r, l.x, l.y)
    end)
    d('GetRectMinX', function(r)
        local d_ = ctx:rectOf(r); return d_ and d_.minx or 0.0
    end)
    d('GetRectMaxX', function(r)
        local d_ = ctx:rectOf(r); return d_ and d_.maxx or 0.0
    end)
    d('GetRectMinY', function(r)
        local d_ = ctx:rectOf(r); return d_ and d_.miny or 0.0
    end)
    d('GetRectMaxY', function(r)
        local d_ = ctx:rectOf(r); return d_ and d_.maxy or 0.0
    end)
    d('GetRectCenterX', function(r)
        local d_ = ctx:rectOf(r); return d_ and (d_.minx + d_.maxx) / 2 or 0.0
    end)
    d('GetRectCenterY', function(r)
        local d_ = ctx:rectOf(r); return d_ and (d_.miny + d_.maxy) / 2 or 0.0
    end)
    d('GetRectCenter', function(r)
        local d_ = ctx:rectOf(r) or { minx = 0, maxx = 0, miny = 0, maxy = 0 }
        return ctx:location((d_.minx + d_.maxx) / 2, (d_.miny + d_.maxy) / 2)
    end)
    d('RectContainsCoords', function(r, x, y)
        local d_ = ctx:rectOf(r)
        return d_ ~= nil and ctx:rectContains(d_, x, y)
    end)
    d('RectContainsLoc', function(r, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:common 'RectContainsCoords' (r, l.x, l.y)
    end)
    d('RectContainsUnit', function(r, u)
        local data = ctx:unit(u)
        if not data then return false end
        return ctx:common 'RectContainsCoords' (r, data.x, data.y)
    end)
    d('CreateRegion', function() return ctx:region() end)
    d('RemoveRegion', function(r) ctx:removeRegion(r) end)
    d('RegionAddRect', function(region, r)
        local rd = ctx:regionOf(region)
        local rect = ctx:rectOf(r)
        if rd and rect then rd.rects[#rd.rects + 1] = rect end
    end)
    d('RegionClearRect', function(region, r)
        local rd = ctx:regionOf(region)
        local rect = ctx:rectOf(r)
        if not rd then return end
        for i = #rd.rects, 1, -1 do
            if rd.rects[i] == rect then table.remove(rd.rects, i) end
        end
    end)
    d('RegionAddCell', function(region, x, y)
        local rd = ctx:regionOf(region)
        if rd then rd.cells[#rd.cells + 1] = { x = x, y = y } end
    end)
    d('RegionClearCell', function() end)
    d('RegionAddCellAtLoc', function(region, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        ctx:common 'RegionAddCell' (region, l.x, l.y)
    end)
    d('RegionClearCellAtLoc', function() end)
    d('IsPointInRegion', function(region, x, y) return ctx:pointInRegion(region, x, y) end)
    d('IsUnitInRegion', function(region, u)
        local data = ctx:unit(u)
        if not data then return false end
        return ctx:pointInRegion(region, data.x, data.y)
    end)
    d('GetWorldBounds', function() return ctx:rect(-16384, -16384, 16384, 16384) end)

    -- ==================================================================
    -- 计时器
    -- ==================================================================
    ctx.timerData = {}
    d('CreateTimer', function()
        local h = ctx.handle:new('timer', 'CreateTimer')
        ctx.timerData[ctx.handle:id(h)] = {
            handle = h,
            timeout = 0.0,
            remaining = 0.0,
            periodic = false,
            elapsed = 0.0,
            paused = false,
            running = false,
            handler = nil,
            generation = 0,
        }
        return h
    end)
    local function timerOf(h)
        local rec = ctx.handle:check(h, 'timer')
        return rec and ctx.timerData[rec.id]
    end
    ctx.timerOf = timerOf
    function ctx:startTimer(timerHandle, timeout, periodic, handler)
        local data = timerOf(timerHandle)
        if not data then return end
        data.timeout = timeout or 0.0
        data.periodic = periodic and true or false
        data.handler = handler
        data.paused = false
        data.running = true
        data.remaining = data.timeout
        data.generation = data.generation + 1
        local gen = data.generation
        local function fire()
            local d_ = ctx.timerData[ctx.handle:id(timerHandle)]
            if not d_ or d_.generation ~= gen or not d_.running then return end
            if d_.paused then
                -- 暂停期间保持“待触发”状态，恢复后继续计时
                ctx.sched:schedule(ctx.sched.now + (d_.timeout > 0 and d_.timeout or 0.01), fire, 'timer')
                return
            end
            d_.elapsed = d_.elapsed + d_.timeout
            ctx:emit('timerexpire', { timer = timerHandle })
            ctx:emit('timer', { timer = timerHandle })
            if d_.handler then
                local fn = d_.handler
                ctx.sched:spawn(function()
                    ctx:pushResponse { timer = timerHandle }
                    local ok, err = pcall(fn)
                    ctx:popResponse()
                    if not ok then
                        ctx.errors[#ctx.errors + 1] = {
                            message = ('定时器回调出错 %.2fs: %s'):format(ctx.sched.now, tostring(err)),
                            at = ctx.sched.now,
                        }
                    end
                end)
            end
            if d_.periodic then
                d_.remaining = d_.timeout
                ctx.sched:schedule(ctx.sched.now + d_.timeout, fire, 'timer')
            else
                d_.running = false
                d_.remaining = 0.0
            end
        end
        ctx.sched:schedule(ctx.sched.now + data.timeout, fire, 'timer')
    end

    d('TimerStart', function(t, timeout, periodic, handler)
        ctx:startTimer(t, timeout, periodic, handler)
    end)
    d('DestroyTimer', function(t)
        local rec = ctx.handle:rec(t)
        if rec then
            local data = ctx.timerData[rec.id]
            if data then
                data.running = false; data.generation = data.generation + 1
            end
            ctx.timerData[rec.id] = nil
        end
        return ctx.handle:destroy(t, { reason = 'DestroyTimer' })
    end)
    d('TimerGetTimeout', function(t)
        local data = timerOf(t); return data and data.timeout or 0.0
    end)
    d('TimerGetRemaining', function(t)
        local data = timerOf(t)
        if not data then return 0.0 end
        if not data.running then return 0.0 end
        return data.remaining or 0.0
    end)
    d('TimerGetElapsed', function(t)
        local data = timerOf(t); return data and data.elapsed or 0.0
    end)
    d('PauseTimer', function(t)
        local data = timerOf(t)
        if data then data.paused = true end
    end)
    d('ResumeTimer', function(t)
        local data = timerOf(t)
        if data then data.paused = false end
    end)
    d('GetExpiredTimer', function() return (ctx:response() or {}).timer end)
    d('TimerDialogSetTitle', function(td, title)
        local data = ctx:timerDialog(td)
        if data then data.title = title end
    end)
    d('TimerDialogSetTitleColor', function() end)
    d('TimerDialogSetTimeColor', function() end)
    d('TimerDialogSetSpeed', function() end)
    d('TimerDialogSetRealTimeRemaining', function() end)
    d('TimerDialogDisplay', function(td, show)
        local data = ctx:timerDialog(td)
        if data then data.shown = show and true or false end
    end)
    d('IsTimerDialogDisplayed', function(td)
        local data = ctx:timerDialog(td)
        return data and data.shown or false
    end)

    -- ==================================================================
    -- 触发器 / 事件
    -- ==================================================================
    d('CreateTrigger', function() return ctx:createTrigger() end)
    d('DestroyTrigger', function(t) ctx:destroyTrigger(t) end)
    d('ResetTrigger', function(t)
        local data = ctx:trigger(t)
        if data then
            data.exec_count = 0; data.eval_count = 0
        end
    end)
    d('EnableTrigger', function(t)
        local data = ctx:trigger(t)
        if data then data.enabled = true end
    end)
    d('DisableTrigger', function(t)
        local data = ctx:trigger(t)
        if data then data.enabled = false end
    end)
    d('IsTriggerEnabled', function(t)
        local data = ctx:trigger(t)
        return data and data.enabled or false
    end)
    d('TriggerWaitOnSleeps', function() end)
    d('IsTriggerWaitOnSleeps', function() return false end)
    d('TriggerAddAction', function(t, actionFunc)
        return ctx:addAction(t, actionFunc)
    end)
    d('TriggerAddCondition', function(t, condition)
        return ctx:addCondition(t, condition)
    end)
    d('TriggerRemoveAction', function(t, a) ctx:removeAction(t, a) end)
    d('TriggerRemoveCondition', function(t, c) ctx:removeCondition(t, c) end)
    d('TriggerClearActions', function(t)
        local data = ctx:trigger(t)
        if not data then return end
        for _, a in ipairs(data.actions) do
            if ctx.handle:rec(a.handle) then ctx.handle:destroy(a.handle, { reason = 'TriggerClearActions' }) end
        end
        data.actions = {}
    end)
    d('TriggerClearConditions', function(t)
        local data = ctx:trigger(t)
        if not data then return end
        for _, c in ipairs(data.conditions) do
            if ctx.handle:rec(c.handle) then ctx.handle:destroy(c.handle, { reason = 'TriggerClearConditions' }) end
        end
        data.conditions = {}
    end)
    d('TriggerExecute', function(t) ctx:triggerExecute(t) end)
    d('TriggerEvaluate', function(t) return ctx:triggerEvaluate(t) end)
    d('Condition', function(fn) return ctx:booleanExpr(fn, 'conditionfunc', 'Condition') end)
    d('Filter', function(fn) return ctx:booleanExpr(fn, 'filterfunc', 'Filter') end)
    d('And', function(a, b)
        local fa, fb = ctx:boolFn(a), ctx:boolFn(b)
        return ctx:booleanExpr(function() return fa() and fb() end, 'boolexpr', 'And')
    end)
    d('Or', function(a, b)
        local fa, fb = ctx:boolFn(a), ctx:boolFn(b)
        return ctx:booleanExpr(function() return fa() or fb() end, 'boolexpr', 'Or')
    end)
    d('Not', function(a)
        local fa = ctx:boolFn(a)
        return ctx:booleanExpr(function() return not fa() end, 'boolexpr', 'Not')
    end)
    d('DestroyBoolExpr', function(b)
        ctx.boolData = ctx.boolData or {}
        local rec = ctx.handle:rec(b)
        if rec then ctx.boolData[rec.id] = nil end
        return ctx.handle:destroy(b, { reason = 'DestroyBoolExpr' })
    end)
    d('DestroyCondition', function(b) return ctx.handle:destroy(b, { reason = 'DestroyCondition' }) end)
    d('DestroyFilter', function(b) return ctx.handle:destroy(b, { reason = 'DestroyFilter' }) end)

    local function addEvent(triggerHandle, desc)
        local t = ctx:trigger(triggerHandle)
        if not t then return triggerHandle end
        t.events[#t.events + 1] = desc
        return triggerHandle
    end
    d('TriggerRegisterTimerEvent', function(t, timeout, periodic)
        local token = {}
        addEvent(t, { kind = 'triggertimer', token = token })
        local generation = 0
        local function schedule(at)
            generation = generation + 1
            local myGen = generation
            ctx.sched:schedule(at, function()
                if myGen ~= generation then return end
                if not ctx.handle:isAlive(t) then return end
                local data = ctx:trigger(t)
                if not data or not data.enabled then return end
                ctx:emit('triggertimer', { token = token })
                if periodic then
                    schedule(ctx.sched.now + timeout)
                end
            end, 'trigger-timer')
        end
        schedule(ctx.sched.now + (timeout or 0))
        return t
    end)
    d('TriggerRegisterTimerExpireEvent', function(t, timer)
        addEvent(t, { kind = 'timerexpire', timer = timer })
        return t
    end)
    d('TriggerRegisterGameEvent', function(t, eventid)
        addEvent(t, { kind = 'gameevent', eventid = eventid })
        return t
    end)
    d('TriggerRegisterGameStateEvent', function(t, whichState, op, limit)
        addEvent(t, { kind = 'gamestate', state = whichState, op = op, limit = limit })
        return t
    end)
    d('TriggerRegisterPlayerEvent', function(t, whichPlayer, eventid)
        addEvent(t, { kind = 'playerevent', playerid = ctx:playerId(whichPlayer) or 0, eventid = eventid })
        return t
    end)
    d('TriggerRegisterPlayerUnitEvent', function(t, whichPlayer, eventid, filter)
        addEvent(t, { kind = 'playerunit', playerid = ctx:playerId(whichPlayer) or 0, eventid = eventid })
        return t
    end)
    d('TriggerRegisterUnitEvent', function(t, unit, eventid)
        addEvent(t, { kind = 'unitevent', unit = unit, eventid = eventid })
        return t
    end)
    d('TriggerRegisterFilterUnitEvent', function(t, unit, eventid, filter)
        addEvent(t, { kind = 'unitevent', unit = unit, eventid = eventid })
        return t
    end)
    d('TriggerRegisterEnterRegion', function(t, region, filter)
        addEvent(t, { kind = 'regionenter', region = region })
        return t
    end)
    d('TriggerRegisterLeaveRegion', function(t, region, filter)
        addEvent(t, { kind = 'regionleave', region = region })
        return t
    end)
    d('TriggerRegisterDeathEvent', function(t, widget)
        addEvent(t, { kind = 'widgetdeath', widget = widget })
        return t
    end)
    d('TriggerRegisterDialogEvent', function(t, dialog)
        addEvent(t, { kind = 'dialog', dialog = dialog })
        return t
    end)
    d('TriggerRegisterDialogButtonEvent', function(t, button)
        addEvent(t, { kind = 'dialogbutton', button = button })
        return t
    end)
    d('TriggerRegisterTrackableHitEvent', function(t, trackable)
        addEvent(t, { kind = 'trackablehit', trackable = trackable })
        return t
    end)
    d('TriggerRegisterTrackableTrackEvent', function(t, trackable)
        addEvent(t, { kind = 'trackabletrack', trackable = trackable })
        return t
    end)
    d('TriggerRegisterUnitInRange', function(t, unit, range, filter)
        addEvent(t, { kind = 'unitinrange', unit = unit, radius = range })
        return t
    end)
    d('TriggerRegisterPlayerStateEvent', function(t, whichPlayer, whichState, op, limit)
        addEvent(t, {
            kind = 'playerstate',
            playerid = ctx:playerId(whichPlayer) or 0,
            state = whichState,
            op = op,
            limit = limit,
        })
        return t
    end)
    d('TriggerRegisterUnitStateEvent', function(t, unit, whichState, op, limit)
        addEvent(t, { kind = 'unitstate', unit = unit, state = whichState, op = op, limit = limit })
        return t
    end)
    d('TriggerRegisterPlayerAllianceChange', function(t, whichPlayer, allianceType)
        addEvent(t, { kind = 'alliancechange', playerid = ctx:playerId(whichPlayer) or 0, alliance = allianceType })
        return t
    end)
    d('TriggerRegisterPlayerChatEvent', function(t, whichPlayer, chatMessageToCompareTo, exactMatchOnly)
        addEvent(t, {
            kind = 'chat',
            playerid = ctx:playerId(whichPlayer) or 0,
            text = chatMessageToCompareTo,
            exact = exactMatchOnly and true or false,
        })
        return t
    end)
    d('TriggerRegisterVariableEvent', function(t, varName, op, limit)
        addEvent(t, { kind = 'variable', name = varName, op = op, limit = limit })
        return t
    end)

    -- 单位进入范围（由移动触发）
    function ctx:checkInRange(unitHandle)
        local data = self:unit(unitHandle)
        if not data then return end
        for _, t in ipairs(self.triggers) do
            if t.enabled then
                for _, desc in ipairs(t.events) do
                    if desc.kind == 'unitinrange' and desc.unit ~= nil then
                        local watch = self:unit(desc.unit)
                        if watch and not watch.dead then
                            local r = desc.radius or 0
                            if dist2(watch.x, watch.y, data.x, data.y) <= r * r then
                                self:pushResponse { entering = true, unit = desc.unit, otherUnit = unitHandle }
                                self:fireTrigger(t, {
                                    kind = 'unitinrange',
                                    entering = true,
                                    unit = desc.unit,
                                    otherUnit = unitHandle,
                                    eventid = C.EVENT_UNIT_TARGET_IN_RANGE,
                                })
                                self:popResponse()
                            end
                        end
                    end
                end
            end
        end
    end

    -- 聊天 / 变量事件的公开触发点
    function ctx:sendChat(playerIndex, text, matched)
        self:emit('chat', {
            playerid = playerIndex or 0,
            player = self.players[playerIndex or 0].handle,
            text = text or '',
            matched = matched or text or '',
        })
    end

    function ctx:setGameState(state, value)
        self.gameStates = self.gameStates or {}
        if state == (C.GAME_STATE_TIME_OF_DAY or 2) then self.timeOfDay = value end
        local prev = self.gameStates[state]
        self.gameStates[state] = value
        if prev ~= value then
            self:emit('gamestate', { state = state, value = value })
        end
    end

    -- ==================================================================
    -- 物品 / 可破坏物
    -- ==================================================================
    d('CreateItem', function(itemid, x, y) return ctx:newItem(itemid, x, y) end)
    d('CreateItemAtPosition', function(itemid, x, y) return ctx:newItem(itemid, x, y) end)
    d('CreateItemLoc', function(itemid, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:newItem(itemid, l.x, l.y)
    end)
    d('RemoveItem', function(item)
        ctx:removeItem(item)
        ctx.handle:destroy(item, { reason = 'RemoveItem' })
    end)
    d('GetItemTypeId', function(item)
        local data = ctx:item(item); return data and data.typeId or 0
    end)
    d('GetItemX', function(item)
        local data = ctx:item(item); return data and data.x or 0.0
    end)
    d('GetItemY', function(item)
        local data = ctx:item(item); return data and data.y or 0.0
    end)
    d('SetItemPosition', function(item, x, y)
        local data = ctx:item(item)
        if data then data.x, data.y = x, y end
    end)
    d('SetItemDropOnDeath', function() end)
    d('SetItemDroppable', function() end)
    d('SetItemPawnable', function() end)
    d('SetItemPlayer', function(item, p, changeColor)
        local data = ctx:item(item)
        if data then data.owner = p end
    end)
    d('GetItemPlayer', function(item)
        local data = ctx:item(item); return data and data.owner
    end)
    d('GetItemCharges', function(item)
        local data = ctx:item(item); return data and data.charges or 0
    end)
    d('SetItemCharges', function(item, charges)
        local data = ctx:item(item)
        if data then data.charges = charges end
    end)
    d('GetItemName', function(item)
        local data = ctx:item(item); return data and data.name or ''
    end)
    d('GetItemLevel', function(item)
        local data = ctx:item(item); return data and data.level or 0
    end)
    d('GetItemType', function() return 0 end)
    d('IsItemOwned', function(item)
        local data = ctx:item(item); return data ~= nil and data.owner ~= nil
    end)
    d('IsItemPowerup', function() return false end)
    d('IsItemSellable', function() return true end)
    d('IsItemPawnable', function() return true end)
    d('IsItemIdPowerup', function() return false end)

    d('CreateDestructable', function(objectid, x, y, face, scale, variation)
        return ctx:newDestructable(objectid, x, y, face)
    end)
    d('CreateDestructableZ', function(objectid, x, y, z, face, scale, variation)
        return ctx:newDestructable(objectid, x, y, face)
    end)
    d('CreateDestructableLoc', function(objectid, loc, face, scale, variation)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return ctx:newDestructable(objectid, l.x, l.y, face)
    end)
    d('RemoveDestructable', function(des)
        ctx:removeDestructable(des)
        ctx.handle:destroy(des, { reason = 'RemoveDestructable' })
    end)
    d('KillDestructable', function(des)
        local data = ctx:destructable(des)
        if data then
            data.dead = true; data.life = 0
        end
    end)
    d('GetDestructableX', function(des)
        local data = ctx:destructable(des); return data and data.x or 0.0
    end)
    d('GetDestructableY', function(des)
        local data = ctx:destructable(des); return data and data.y or 0.0
    end)
    d('GetDestructableLife', function(des)
        local data = ctx:destructable(des); return data and data.life or 0.0
    end)
    d('SetDestructableLife', function(des, life)
        local data = ctx:destructable(des)
        if data then data.life = life end
    end)
    d('GetDestructableMaxLife', function(des)
        local data = ctx:destructable(des); return data and data.max_life or 0.0
    end)
    d('GetDestructableTypeId', function(des)
        local data = ctx:destructable(des); return data and data.typeId or 0
    end)
    d('GetDestructableName', function(des)
        local data = ctx:destructable(des); return data and data.name or ''
    end)
    d('DestructableRestoreLife', function(des, life, birth)
        local data = ctx:destructable(des)
        if data then
            data.life = life; data.dead = false
        end
    end)

    -- ==================================================================
    -- 哈希表 / 游戏缓存
    -- ==================================================================
    d('InitHashtable', function() return ctx:newHashtable() end)
    d('FlushParentHashtable', function(h) ctx:hashFlushParent(h) end)
    d('FlushChildHashtable', function(h, child) ctx:hashFlushChild(h, child) end)
    d('SaveInteger', function(h, parent, child, key, value) ctx:hashSet(h, parent, child, key, 'integer', value) end)
    d('LoadInteger', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) or 0 end)
    d('HaveSavedInteger', function(h, parent, child, key)
        local v = ctx:hashGet(h, parent, child, key)
        return v ~= nil
    end)
    d('SaveReal', function(h, parent, child, key, value) ctx:hashSet(h, parent, child, key, 'real', value) end)
    d('LoadReal', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) or 0.0 end)
    d('HaveSavedReal', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) ~= nil end)
    d('SaveBoolean', function(h, parent, child, key, value) ctx:hashSet(h, parent, child, key, 'boolean', value) end)
    d('LoadBoolean', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) or false end)
    d('HaveSavedBoolean', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) ~= nil end)
    d('SaveStr', function(h, parent, child, key, value) ctx:hashSet(h, parent, child, key, 'string', value) end)
    d('LoadStr', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) or '' end)
    d('HaveSavedString', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) ~= nil end)
    d('RemoveSavedInteger', function(h, parent, child, key) ctx:hashRemove(h, parent, child, key) end)
    d('RemoveSavedReal', function(h, parent, child, key) ctx:hashRemove(h, parent, child, key) end)
    d('RemoveSavedBoolean', function(h, parent, child, key) ctx:hashRemove(h, parent, child, key) end)
    d('RemoveSavedString', function(h, parent, child, key) ctx:hashRemove(h, parent, child, key) end)
    d('RemoveSavedHandle', function(h, parent, child, key) ctx:hashRemove(h, parent, child, key) end)

    local handleTypes = {
        'Unit', 'Item', 'Destructable', 'Trigger', 'Timer', 'Group', 'Force', 'Location',
        'Rect', 'Region', 'Sound', 'Effect', 'Lightning', 'Image', 'Ubersplat', 'Trackable',
        'Dialog', 'Button', 'Quest', 'QuestItem', 'Leaderboard', 'Multiboard', 'MultiboardItem',
        'TimerDialog', 'FogModifier', 'GameCache', 'TextTag', 'Ability', 'WeatherEffect',
    }
    for _, t in ipairs(handleTypes) do
        d('Save' .. t .. 'Handle', function(h, parent, child, key, value)
            ctx:hashSet(h, parent, child, key, t, value)
        end)
        d('Load' .. t .. 'Handle', function(h, parent, child, key)
            return ctx:hashGet(h, parent, child, key)
        end)
        d('HaveSaved' .. t .. 'Handle', function(h, parent, child, key)
            return ctx:hashGet(h, parent, child, key) ~= nil
        end)
    end
    d('SaveAgentHandle', function(h, parent, child, key, value) ctx:hashSet(h, parent, child, key, 'agent', value) end)
    d('LoadAgentHandle', function(h, parent, child, key) return ctx:hashGet(h, parent, child, key) end)

    d('InitGameCache', function(name)
        local h = ctx.handle:new('gamecache', 'InitGameCache')
        ctx.gameCacheData = ctx.gameCacheData or {}
        ctx.gameCacheData[ctx.handle:id(h)] = ctx:gameCache(name or 'cache.w3v')
        return h
    end)
    local function cacheOf(h)
        ctx.gameCacheData = ctx.gameCacheData or {}
        local rec = ctx.handle:rec(h)
        return rec and ctx.gameCacheData[rec.id]
    end
    d('FlushGameCache', function(h)
        local cache = cacheOf(h)
        if cache then cache.data = {} end
    end)
    d('FlushStoredMission', function(h, mission)
        local cache = cacheOf(h)
        if cache then cache.data[mission] = nil end
    end)
    d('StoreInteger', function(h, mission, key, value)
        local cache = cacheOf(h); if cache then ctx:cacheSet(cache, mission, key, 'integer', value) end
    end)
    d('GetStoredInteger', function(h, mission, key)
        local cache = cacheOf(h); if not cache then return 0 end
        return ctx:cacheGet(cache, mission, key, 0)
    end)
    d('HaveStoredInteger', function(h, mission, key)
        local cache = cacheOf(h)
        return cache ~= nil and ctx:cacheGet(cache, mission, key) ~= nil
    end)
    d('StoreReal', function(h, mission, key, value)
        local cache = cacheOf(h); if cache then ctx:cacheSet(cache, mission, key, 'real', value) end
    end)
    d('GetStoredReal', function(h, mission, key)
        local cache = cacheOf(h); if not cache then return 0.0 end
        return ctx:cacheGet(cache, mission, key, 0.0)
    end)
    d('HaveStoredReal', function(h, mission, key)
        local cache = cacheOf(h)
        return cache ~= nil and ctx:cacheGet(cache, mission, key) ~= nil
    end)
    d('StoreBoolean', function(h, mission, key, value)
        local cache = cacheOf(h); if cache then ctx:cacheSet(cache, mission, key, 'boolean', value) end
    end)
    d('GetStoredBoolean', function(h, mission, key)
        local cache = cacheOf(h); if not cache then return false end
        return ctx:cacheGet(cache, mission, key, false)
    end)
    d('HaveStoredBoolean', function(h, mission, key)
        local cache = cacheOf(h)
        return cache ~= nil and ctx:cacheGet(cache, mission, key) ~= nil
    end)
    d('StoreString', function(h, mission, key, value)
        local cache = cacheOf(h); if cache then ctx:cacheSet(cache, mission, key, 'string', value) end
    end)
    d('GetStoredString', function(h, mission, key)
        local cache = cacheOf(h); if not cache then return '' end
        return ctx:cacheGet(cache, mission, key, '')
    end)
    d('HaveStoredString', function(h, mission, key)
        local cache = cacheOf(h)
        return cache ~= nil and ctx:cacheGet(cache, mission, key) ~= nil
    end)
    for _, t in ipairs { 'Unit', 'Item', 'Destructable', 'Trigger', 'Timer', 'Group', 'Force',
        'Location', 'Rect', 'Region', 'Sound', 'Effect', 'TextTag', 'Leaderboard', 'Multiboard' } do
        d('Store' .. t, function(h, mission, key, value)
            local cache = cacheOf(h)
            if cache then ctx:cacheSet(cache, mission, key, t, value) end
        end)
        d('GetStored' .. t, function(h, mission, key)
            local cache = cacheOf(h)
            if not cache then return nil end
            return ctx:cacheGet(cache, mission, key)
        end)
        d('HaveStored' .. t, function(h, mission, key)
            local cache = cacheOf(h)
            return cache ~= nil and ctx:cacheGet(cache, mission, key) ~= nil
        end)
    end
    for _, kind in ipairs { 'Integer', 'Real', 'Boolean', 'String', 'Unit' } do
        d('SyncStored' .. kind, function() end)
    end
    d('ReloadGameCachesFromDisk', function() return true end)

    -- ==================================================================
    -- 对话框 / 任务 / 排行榜 / 多面板
    -- ==================================================================
    d('DialogCreate', function() return ctx:newDialog() end)
    d('DialogDestroy', function(dlg) return ctx.handle:destroy(dlg, { reason = 'DialogDestroy' }) end)
    d('DialogClear', function(dlg)
        local d_ = ctx:dialog(dlg)
        if not d_ then return end
        for _, b in ipairs(d_.buttons) do
            if ctx.handle:rec(b.handle) then ctx.handle:destroy(b.handle, { reason = 'DialogClear' }) end
        end
        d_.buttons = {}
        d_.title = ''
    end)
    d('DialogSetMessage', function(dlg, text)
        local d_ = ctx:dialog(dlg)
        if d_ then d_.title = text end
    end)
    d('DialogAddButton', function(dlg, text, hotkey)
        return ctx:dialogAddButton(dlg, text, hotkey)
    end)
    d('DialogAddQuitButton', function(dlg, doScoreScreen, text, hotkey)
        return ctx:dialogAddButton(dlg, text, hotkey)
    end)
    d('DialogDisplay', function(p, dlg, show)
        local d_ = ctx:dialog(dlg)
        if d_ then d_.visible = show and true or false end
    end)
    d('DialogSetAsync', function() end)
    d('GetClickedButton', function() return (ctx:response() or {}).button end)
    d('GetClickedDialog', function() return (ctx:response() or {}).dialog end)

    d('CreateQuest', function() return ctx:newQuest() end)
    d('DestroyQuest', function(q) return ctx.handle:destroy(q, { reason = 'DestroyQuest' }) end)
    d('QuestSetTitle', function(q, title)
        local d_ = ctx:quest(q); if d_ then d_.title = title end
    end)
    d('QuestSetDescription', function(q, desc)
        local d_ = ctx:quest(q); if d_ then d_.description = desc end
    end)
    d('QuestSetIconPath', function(q, icon)
        local d_ = ctx:quest(q); if d_ then d_.icon = icon end
    end)
    d('QuestSetRequired', function(q, flag)
        local d_ = ctx:quest(q); if d_ then d_.required = flag end
    end)
    d('QuestSetCompleted', function(q, flag)
        local d_ = ctx:quest(q); if d_ then d_.completed = flag end
    end)
    d('QuestSetDiscovered', function(q, flag)
        local d_ = ctx:quest(q); if d_ then d_.discovered = flag end
    end)
    d('QuestSetFailed', function(q, flag)
        local d_ = ctx:quest(q); if d_ then d_.failed = flag end
    end)
    d('QuestSetEnabled', function() end)
    d('IsQuestCompleted', function(q)
        local d_ = ctx:quest(q); return d_ and d_.completed or false
    end)
    d('IsQuestDiscovered', function(q)
        local d_ = ctx:quest(q); return d_ and d_.discovered or false
    end)
    d('IsQuestFailed', function(q)
        local d_ = ctx:quest(q); return d_ and d_.failed or false
    end)
    d('IsQuestRequired', function(q)
        local d_ = ctx:quest(q); return d_ and d_.required or false
    end)
    d('IsQuestEnabled', function() return true end)
    d('QuestCreateItem', function(q) return ctx:newQuestItem(q, '') end)
    d('QuestItemSetDescription', function(qi, desc)
        local d_ = ctx:questItem(qi); if d_ then d_.description = desc end
    end)
    d('QuestItemSetCompleted', function(qi, flag)
        local d_ = ctx:questItem(qi); if d_ then d_.completed = flag end
    end)
    d('IsQuestItemCompleted', function(qi)
        local d_ = ctx:questItem(qi); return d_ and d_.completed or false
    end)
    d('CreateDefeatCondition', function()
        local h = ctx.handle:new('defeatcondition', 'CreateDefeatCondition')
        return h
    end)
    d('DestroyDefeatCondition', function(h)
        return ctx.handle:destroy(h, { reason = 'DestroyDefeatCondition' })
    end)
    d('DefeatConditionSetDescription', function() end)
    d('FlashQuestDialogButton', function() end)
    d('ForceQuestDialogUpdate', function() end)

    d('CreateLeaderboard', function() return ctx:newLeaderboard() end)
    d('DestroyLeaderboard', function(lb)
        return ctx.handle:destroy(lb, { reason = 'DestroyLeaderboard' })
    end)
    d('LeaderboardDisplay', function(lb, show)
        local d_ = ctx:leaderboard(lb); if d_ then d_.shown = show end
    end)
    d('LeaderboardSetLabel', function(lb, label)
        local d_ = ctx:leaderboard(lb); if d_ then d_.label = label end
    end)
    d('LeaderboardAddItem', function(lb, label, value, p)
        local d_ = ctx:leaderboard(lb)
        if not d_ then return end
        d_.rows[#d_.rows + 1] = { label = label, value = value, player = p }
    end)
    d('LeaderboardRemoveItem', function(lb, index)
        local d_ = ctx:leaderboard(lb)
        if d_ then table.remove(d_.rows, index + 1) end
    end)
    d('LeaderboardClear', function(lb)
        local d_ = ctx:leaderboard(lb); if d_ then d_.rows = {} end
    end)
    d('LeaderboardSortItemsByLabel', function() end)
    d('LeaderboardSortItemsByPlayer', function() end)
    d('LeaderboardSortItemsByValue', function() end)
    d('LeaderboardHasPlayerItem', function(lb, p)
        local d_ = ctx:leaderboard(lb)
        if not d_ then return false end
        for _, row in ipairs(d_.rows) do if row.player == p then return true end end
        return false
    end)
    d('LeaderboardGetItemCount', function(lb)
        local d_ = ctx:leaderboard(lb); return d_ and #d_.rows or 0
    end)
    d('LeaderboardSetItemValue', function() end)
    d('LeaderboardSetItemLabel', function() end)
    d('LeaderboardSetItemStyle', function() end)
    d('LeaderboardSetItemLabelColor', function() end)
    d('LeaderboardSetItemValueColor', function() end)
    d('LeaderboardSetLabelColor', function() end)
    d('LeaderboardSetValueColor', function() end)
    d('LeaderboardSetStyle', function() end)
    d('LeaderboardGetLabelText', function(lb)
        local d_ = ctx:leaderboard(lb); return d_ and d_.label or ''
    end)
    d('PlayerSetLeaderboard', function() end)
    d('PlayerGetLeaderboard', function() return nil end)

    d('CreateMultiboard', function() return ctx:newMultiboard() end)
    d('DestroyMultiboard', function(mb)
        return ctx.handle:destroy(mb, { reason = 'DestroyMultiboard' })
    end)
    d('MultiboardDisplay', function(mb, show)
        local d_ = ctx:multiboard(mb); if d_ then d_.shown = show end
    end)
    d('IsMultiboardDisplayed', function(mb)
        local d_ = ctx:multiboard(mb); return d_ and d_.shown or false
    end)
    d('MultiboardMinimize', function(mb, flag)
        local d_ = ctx:multiboard(mb); if d_ then d_.minimized = flag end
    end)
    d('IsMultiboardMinimized', function(mb)
        local d_ = ctx:multiboard(mb); return d_ and d_.minimized or false
    end)
    d('MultiboardClear', function(mb)
        local d_ = ctx:multiboard(mb); if d_ then d_.values = {} end
    end)
    d('MultiboardSetTitleText', function(mb, text)
        local d_ = ctx:multiboard(mb); if d_ then d_.title = text end
    end)
    d('MultiboardGetTitleText', function(mb)
        local d_ = ctx:multiboard(mb); return d_ and d_.title or ''
    end)
    d('MultiboardSetTitleTextColor', function() end)
    d('MultiboardSetRowCount', function(mb, rows)
        local d_ = ctx:multiboard(mb); if d_ then d_.rows = rows end
    end)
    d('MultiboardSetColumnCount', function(mb, cols)
        local d_ = ctx:multiboard(mb); if d_ then d_.cols = cols end
    end)
    d('MultiboardSetItemsStyle', function() end)
    d('MultiboardSetItemsValue', function() end)
    d('MultiboardSetItemsValueColor', function() end)
    d('MultiboardSetItemsWidth', function() end)
    d('MultiboardSetItemsIcon', function() end)
    d('MultiboardGetRowCount', function(mb)
        local d_ = ctx:multiboard(mb); return d_ and d_.rows or 0
    end)
    d('MultiboardGetColumnCount', function(mb)
        local d_ = ctx:multiboard(mb); return d_ and d_.cols or 0
    end)
    d('MultiboardGetItem', function(mb, row, col) return ctx:multiboardItem(mb, row, col) end)
    d('MultiboardReleaseItem', function(item)
        local rec = ctx.handle:rec(item)
        if rec then
            ctx.mbItemData = ctx.mbItemData or {}
            ctx.mbItemData[rec.id] = nil
        end
        return ctx.handle:destroy(item, { reason = 'MultiboardReleaseItem' })
    end)
    d('MultiboardSetItemValue', function(item, value)
        local d_ = ctx:mbItem(item); if d_ then d_.value = value end
    end)
    d('MultiboardSetItemStyle', function(item, showValue, showIcon)
        local d_ = ctx:mbItem(item); if d_ then d_.style = { showValue, showIcon } end
    end)
    d('MultiboardSetItemWidth', function(item, width)
        local d_ = ctx:mbItem(item); if d_ then d_.width = width end
    end)
    d('MultiboardSetItemIcon', function(item, icon)
        local d_ = ctx:mbItem(item); if d_ then d_.icon = icon end
    end)
    d('MultiboardSetItemValueColor', function() end)

    -- ==================================================================
    -- 音效 / 特效 / 文本标签 / 闪电 / 图像 / 地表 / 迷雾 / 天气 / 追踪
    -- ==================================================================
    d('CreateSound', function(name, looping, is3D, stopFade, fadeIn, fadeOut, effectSound)
        local h = ctx.handle:new('sound', 'CreateSound')
        ctx:setProp(ctx.handle:id(h), 'SoundName', table.pack(name))
        return h
    end)
    d('CreateSoundFilenameWithLabel', function(name, looping, is3D, stopFade, fadeIn, fadeOut, label)
        return ctx:common 'CreateSound' (name, looping, is3D, stopFade, fadeIn, fadeOut, false)
    end)
    d('DestroySound', function(s) return ctx.handle:destroy(s, { reason = 'DestroySound' }) end)
    d('PlaySound', function(s, volume, rate)
        ctx.sounds = ctx.sounds or {}
        ctx.sounds[#ctx.sounds + 1] = { sound = s, at = ctx.sched.now, volume = volume }
    end)
    d('StopSound', function(s, killWhenDone, fadeOut) end)
    d('KillSoundWhenDone', function(s) end)
    d('SetSoundVolume', function(s, v) ctx:setProp(ctx.handle:id(s), 'SoundVolume', table.pack(v)) end)
    d('SetSoundPitch', function() end)
    d('SetSoundDistances', function() end)
    d('SetSoundDistanceCutoff', function() end)
    d('SetSoundConeAngles', function() end)
    d('SetSoundConeOrientation', function() end)
    d('SetSoundPosition', function() end)
    d('SetSoundVelocity', function() end)
    d('AttachSoundToUnit', function() end)
    d('SetSoundParamsFromLabel', function() end)
    d('SetSoundDuration', function() end)
    d('GetSoundDuration', function() return 1000 end)
    d('SetSoundChannel', function() end)
    d('SetSoundPlayPosition', function() end)
    d('SetSoundMixType', function() end)
    d('SetSoundFacialAnimationLabel', function() end)
    d('SetSoundFacialAnimationGroupLabel', function() end)
    d('SetSoundFacialAnimationSetFilepath', function() end)
    d('IsSoundPlaying', function() return false end)

    local function createEffect(ctor, x, y)
        local h = ctx.handle:new('effect', ctor)
        ctx.effectData = ctx.effectData or {}
        ctx.effectData[ctx.handle:id(h)] = { x = x, y = y or 0.0, z = 0.0 }
        ctx.lastEffect = h
        return h
    end
    d('AddSpecialEffect', function(model, x, y) return createEffect('AddSpecialEffect', x, y) end)
    d('AddSpecialEffectLoc', function(model, loc)
        local l = ctx:loc(loc) or { x = 0, y = 0 }
        return createEffect('AddSpecialEffectLoc', l.x, l.y)
    end)
    d('AddSpecialEffectTarget', function(model, target, attach)
        return createEffect('AddSpecialEffectTarget', 0, 0)
    end)
    d('DestroyEffect', function(e)
        ctx.effectData = ctx.effectData or {}
        local rec = ctx.handle:rec(e)
        if rec then ctx.effectData[rec.id] = nil end
        return ctx.handle:destroy(e, { reason = 'DestroyEffect' })
    end)
    d('GetLastCreatedEffectBJ', function() return ctx.lastEffect end)

    d('CreateTextTag', function()
        local h = ctx.handle:new('texttag', 'CreateTextTag')
        ctx.textData = ctx.textData or {}
        ctx.textData[ctx.handle:id(h)] = { text = '', size = 10.0, x = 0.0, y = 0.0, z = 0.0, visible = true }
        return h
    end)
    d('DestroyTextTag', function(t)
        ctx.textData = ctx.textData or {}
        local rec = ctx.handle:rec(t)
        if rec then ctx.textData[rec.id] = nil end
        return ctx.handle:destroy(t, { reason = 'DestroyTextTag' })
    end)
    d('SetTextTagText', function(t, text, size)
        ctx.textData = ctx.textData or {}
        local rec = ctx.handle:rec(t)
        local data = rec and ctx.textData[rec.id]
        if data then
            data.text = text; data.size = size
        end
        return data
    end)
    d('SetTextTagPos', function(t, x, y, z)
        ctx.textData = ctx.textData or {}
        local rec = ctx.handle:rec(t)
        local data = rec and ctx.textData[rec.id]
        if data then data.x, data.y, data.z = x, y, z end
    end)
    d('SetTextTagPosUnit', function() end)
    d('SetTextTagColor', function() end)
    d('SetTextTagVelocity', function() end)
    d('SetTextTagVisibility', function(t, flag)
        ctx.textData = ctx.textData or {}
        local rec = ctx.handle:rec(t)
        local data = rec and ctx.textData[rec.id]
        if data then data.visible = flag end
    end)
    d('SetTextTagSuspended', function() end)
    d('SetTextTagPermanent', function(t, flag) end)
    d('SetTextTagAge', function() end)
    d('SetTextTagLifespan', function() end)
    d('SetTextTagFadepoint', function() end)

    d('AddLightning', function(name, checkVisibility, x1, y1, x2, y2)
        local h = ctx.handle:new('lightning', 'AddLightning')
        ctx.lightData = ctx.lightData or {}
        ctx.lightData[ctx.handle:id(h)] = { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }
        return h
    end)
    d('AddLightningLoc', function(name, a, b)
        local la, lb = ctx:loc(a) or { x = 0, y = 0 }, ctx:loc(b) or { x = 0, y = 0 }
        return ctx:common 'AddLightning' (name, true, la.x, la.y, lb.x, lb.y)
    end)
    d('DestroyLightning', function(l)
        ctx.lightData = ctx.lightData or {}
        local rec = ctx.handle:rec(l)
        if rec then ctx.lightData[rec.id] = nil end
        return ctx.handle:destroy(l, { reason = 'DestroyLightning' })
    end)
    d('MoveLightning', function(l, checkVisibility, x1, y1, x2, y2)
        ctx.lightData = ctx.lightData or {}
        local rec = ctx.handle:rec(l)
        local data = rec and ctx.lightData[rec.id]
        if data then data.x1, data.y1, data.x2, data.y2 = x1, y1, x2, y2 end
        return true
    end)
    d('MoveLightningLoc', function(l, a, b) return true end)
    d('SetLightningColor', function() return true end)

    d('CreateImage', function(name, x, y, z, width, height, originX, originY, imageType)
        local h = ctx.handle:new('image', 'CreateImage')
        return h
    end)
    d('DestroyImage', function(i) return ctx.handle:destroy(i, { reason = 'DestroyImage' }) end)
    d('ShowImage', function() end)
    d('SetImagePosition', function() end)
    d('SetImageConstantHeight', function() end)
    d('SetImageColor', function() end)
    d('SetImageRender', function() end)
    d('SetImageRenderAlways', function() end)
    d('SetImageAboveWater', function() end)
    d('SetImageType', function() end)

    d('CreateUbersplat', function(x, y, name, r, g, b, a, forcePaused, noBirthTime)
        local h = ctx.handle:new('ubersplat', 'CreateUbersplat')
        return h
    end)
    d('DestroyUbersplat', function(u) return ctx.handle:destroy(u, { reason = 'DestroyUbersplat' }) end)
    d('ResetUbersplat', function() end)
    d('FinishUbersplat', function() end)
    d('ShowUbersplat', function() end)
    d('SetUbersplatRender', function() end)
    d('SetUbersplatRenderAlways', function() end)

    d('CreateFogModifierRect', function(p, whichState, rect, useSharedVision, afterUnits)
        local h = ctx.handle:new('fogmodifier', 'CreateFogModifierRect')
        ctx:setProp(ctx.handle:id(h), 'FogState', table.pack(whichState))
        return h
    end)
    d('CreateFogModifierRadius', function(p, whichState, x, y, radius, useSharedVision, afterUnits)
        local h = ctx.handle:new('fogmodifier', 'CreateFogModifierRadius')
        ctx:setProp(ctx.handle:id(h), 'FogState', table.pack(whichState))
        return h
    end)
    d('CreateFogModifierRadiusLoc', function(p, whichState, loc, radius, useSharedVision, afterUnits)
        local h = ctx.handle:new('fogmodifier', 'CreateFogModifierRadiusLoc')
        return h
    end)
    d('DestroyFogModifier', function(f) return ctx.handle:destroy(f, { reason = 'DestroyFogModifier' }) end)
    d('FogModifierStart', function(f) ctx:setProp(ctx.handle:id(f), 'FogStarted', table.pack(true)) end)
    d('FogModifierStop', function(f) ctx:setProp(ctx.handle:id(f), 'FogStarted', table.pack(false)) end)
    d('SetFogStateRect', function() end)
    d('SetFogStateRadius', function() end)
    d('SetFogStateRadiusLoc', function() end)

    d('AddWeatherEffect', function(r, effectId)
        local h = ctx.handle:new('weathereffect', 'AddWeatherEffect')
        return h
    end)
    d('RemoveWeatherEffect', function(w)
        return ctx.handle:destroy(w, { reason = 'RemoveWeatherEffect' })
    end)
    d('EnableWeatherEffect', function(w, enable) end)

    d('CreateTrackable', function(modelPath, x, y, z, facing)
        local h = ctx.handle:new('trackable', 'CreateTrackable')
        ctx.trackData = ctx.trackData or {}
        ctx.trackData[ctx.handle:id(h)] = { x = x, y = y, z = z }
        return h
    end)

    -- ==================================================================
    -- 镜头 / 时间 / 游戏状态 / 杂项
    -- ==================================================================
    d('GetGameTime', function() return ctx.sched.now end)
    d('GetTimeOfDay', function() return ctx.timeOfDay or 8.0 end)
    d('SetTimeOfDay', function(t)
        ctx.timeOfDay = t
        ctx:setGameState(C.GAME_STATE_TIME_OF_DAY or 2, t)
    end)
    d('GetGameSpeed', function() return ctx.gameSpeed or 2 end)
    d('SetGameSpeed', function(s) ctx.gameSpeed = s end)
    d('GetGameDifficulty', function() return C.MAP_DIFFICULTY_NORMAL or 1 end)
    d('GetGameTypeSelected', function() return 0 end)
    d('SetGameTypeSupported', function() end)
    d('SetMapFlag', function() end)
    d('SetGamePlacement', function() end)
    d('GetPlayerCount', function()
        local n = 0
        for i = 0, 11 do
            if ctx.players[i].slot_state == (C.PLAYER_SLOT_STATE_PLAYING or 1) then n = n + 1 end
        end
        return n
    end)
    d('GetTeams', function() return 2 end)
    d('ChooseRandomCreep', function(level) return 0 end)
    d('ChooseRandomNPBuilding', function() return 0 end)
    d('ChooseRandomItem', function(level) return 0 end)
    d('ChooseRandomItemEx', function(type_, level) return 0 end)
    d('SetTerrainType', function() end)
    d('GetTerrainType', function() return 0 end)
    d('SetCameraBounds', function() end)
    d('CameraSetupCreate', function() return ctx.handle:new('camerasetup', 'CreateCameraSetup') end)
    d('CreateCameraSetup', function() return ctx.handle:new('camerasetup', 'CreateCameraSetup') end)
    d('SetCameraField', function() end)
    d('GetCameraField', function() return 0.0 end)
    d('AdjustCameraField', function() end)
    d('SetCameraPosition', function() end)
    d('SetCameraTargetController', function() end)
    d('SetCameraQuickPosition', function() end)
    d('ResetToGameCamera', function() end)
    d('StopCamera', function() end)
    d('PanCameraTo', function() end)
    d('PanCameraToTimed', function() end)
    d('PanCameraToWithZ', function() end)
    d('PanCameraToTimedWithZ', function() end)
    d('CameraSetSmoothingFactor', function() end)
    d('CameraSetSourceNoise', function() end)
    d('CameraSetTargetNoise', function() end)
    d('CameraSetEQNoiseForPlayer', function() end)
    d('CameraClearNoiseForPlayer', function() end)
    d('SetCinematicScene', function() end)
    d('EndCinematicScene', function() end)
    d('ForceCinematicSubtitles', function() end)
    d('SetCineFilterTexture', function() end)
    d('SetCineFilterBlendMode', function() end)
    d('SetCineFilterTexMapFlags', function() end)
    d('SetCineFilterStartUV', function() end)
    d('SetCineFilterEndUV', function() end)
    d('SetCineFilterStartColor', function() end)
    d('SetCineFilterEndColor', function() end)
    d('SetCineFilterDuration', function() end)
    d('DisplayCineFilter', function() end)
    d('IsCineFilterDisplayed', function() return false end)
    d('SetCinematicCamera', function() end)

    d('CreateTimerDialog', function(t) return ctx:newTimerDialog(t) end)
    d('DestroyTimerDialog', function(td)
        return ctx.handle:destroy(td, { reason = 'DestroyTimerDialog' })
    end)

    d('PlayMusic', function() end)
    d('PlayMusicEx', function() end)
    d('StopMusic', function() end)
    d('ResumeMusic', function() end)
    d('SetMapMusic', function() end)
    d('ClearMapMusic', function() end)
    d('PlayThematicMusic', function() end)
    d('PlayThematicMusicEx', function() end)
    d('EndThematicMusic', function() end)
    d('SetMusicVolume', function() end)
    d('SetMusicPlayPosition', function() end)
    d('SetThematicMusicPlayPosition', function() end)
    d('VolumeGroupSetVolume', function() end)
    d('VolumeGroupReset', function() end)

    d('Preload', function() end)
    d('PreloadEnd', function() end)
    d('PreloadStart', function() end)
    d('PreloadRefresh', function() end)
    d('PreloadEndEx', function() end)
    d('PreloadGenClear', function() end)
    d('PreloadGenStart', function() end)
    d('PreloadGenEnd', function() end)
    d('Preloader', function() end)

    d('DisplayTextToPlayer', function(p, x, y, text) ctx:printText('msg', p, text) end)
    d('DisplayTimedTextToPlayer', function(p, x, y, duration, text) ctx:printText('msg', p, text) end)
    d('DisplayTimedTextFromPlayer', function(p, x, y, duration, text) ctx:printText('msg', p, text) end)
    d('ClearTextMessages', function() end)
    d('DisplayChatMessage', function() end)
    d('DisplayCinematicText', function() end)

    d('Cheat', function(s) end)
    d('IsCheatEnabled', function() return false end)
    d('IsSinglePlayer', function() return true end)
    d('IsMultiplayer', function() return false end)
    d('IsUserControlled', function() return true end)
    d('IsVisibleToPlayer', function() return true end)
    d('IsLocationVisibleToPlayer', function() return true end)
    d('IsFogEnabled', function() return false end)
    d('IsFogOfWarEnabled', function() return false end)
    d('IsUnitVisible', function() return true end)
    d('IsUnitDetected', function() return true end)
    d('IsUnitFogged', function() return false end)
    d('IsUnitMasked', function() return false end)
    d('IsUnitSelected', function(u)
        local data = ctx:unit(u); return data and data.selected or false
    end)

    d('TriggerSleepAction', function(timeout)
        ctx.sched:sleep(math.max(0, timeout or 0))
    end)
    d('TriggerSyncReady', function() end)
    d('TriggerSyncStart', function() end)
    d('TriggerSyncICall', function() return 0 end)

    -- 其它创建型 native：给真实句柄，让泄漏检测有意义
    d('CreateUnitPool', function() return ctx.handle:new('unitpool', 'CreateUnitPool') end)
    d('DestroyUnitPool', function(h) return ctx.handle:destroy(h, { reason = 'DestroyUnitPool' }) end)
    d('CreateItemPool', function() return ctx.handle:new('itempool', 'CreateItemPool') end)
    d('DestroyItemPool', function(h) return ctx.handle:destroy(h, { reason = 'DestroyItemPool' }) end)

    for name, f in pairs(M) do
        if f == nil then
            -- 占位（值写为 nil 表示“不用实现”，交给 generic 层）
            M[name] = nil
        end
    end

    -- 输出记录（供日志/测试断言）
    function ctx:printText(kind, player, text)
        local id = self:playerId(player) or 0
        self.messages[#self.messages + 1] = {
            kind = kind, player = id, text = tostring(text or ''), at = self.sched.now,
        }
        if self.cfg.verbose then
            io.write(('[%6.2f][P%d] %s\n'):format(self.sched.now, id, tostring(text)))
        end
    end

    ctx:defs('jass.common', M)
end

return N
