-- sim/src/sim/world.lua — 玩家 / 单位 / 物品 / 可破坏物 / 技能
local U = require 'sim.util'

local W = {}

local function resolveMap(consts, names)
    local map = {}
    for field, names_ in pairs(names) do
        for _, n in ipairs(names_) do
            local v = consts[n]
            if v ~= nil then map[v] = field end
        end
    end
    return map
end

function W.install(ctx)
    local C = ctx.consts['jass.common'] or {}

    ctx.playerStateField = resolveMap(C, {
        game_result        = { 'PLAYER_STATE_GAME_RESULT' },
        gold               = { 'PLAYER_STATE_RESOURCE_GOLD' },
        lumber             = { 'PLAYER_STATE_RESOURCE_LUMBER' },
        hero_tokens        = { 'PLAYER_STATE_RESOURCE_HERO_TOKENS' },
        food_cap           = { 'PLAYER_STATE_RESOURCE_FOOD_CAP' },
        food_used          = { 'PLAYER_STATE_RESOURCE_FOOD_USED' },
        food_cap_ceiling   = { 'PLAYER_STATE_FOOD_CAP_CEILING' },
        gives_bounty       = { 'PLAYER_STATE_GIVES_BOUNTY' },
        allied_victory     = { 'PLAYER_STATE_ALLIED_VICTORY' },
        placed             = { 'PLAYER_STATE_PLACED' },
        observer_on_death  = { 'PLAYER_STATE_OBSERVER_ON_DEATH' },
        observer           = { 'PLAYER_STATE_OBSERVER' },
        unfollowable       = { 'PLAYER_STATE_UNFOLLOWABLE' },
        gold_upkeep_rate   = { 'PLAYER_STATE_GOLD_UPKEEP_RATE' },
        lumber_upkeep_rate = { 'PLAYER_STATE_LUMBER_UPKEEP_RATE' },
        gold_gathered      = { 'PLAYER_STATE_GOLD_GATHERED' },
        lumber_gathered    = { 'PLAYER_STATE_LUMBER_GATHERED' },
        no_creep_sleep     = { 'PLAYER_STATE_NO_CREEP_SLEEP' },
    })

    ctx.unitStateField = resolveMap(C, {
        life     = { 'UNIT_STATE_LIFE' },
        max_life = { 'UNIT_STATE_MAX_LIFE' },
        mana     = { 'UNIT_STATE_MANA' },
        max_mana = { 'UNIT_STATE_MAX_MANA' },
    })

    ctx.unitTypeFlags = {}
    for _, pair in ipairs {
        { 'UNIT_TYPE_HERO',            'hero' },
        { 'UNIT_TYPE_DEAD',            'dead' },
        { 'UNIT_TYPE_STRUCTURE',       'structure' },
        { 'UNIT_TYPE_FLYING',          'flying' },
        { 'UNIT_TYPE_MECHANICAL',      'mechanical' },
        { 'UNIT_TYPE_UNDEAD',          'undead' },
        { 'UNIT_TYPE_MAGIC_IMMUNE',    'magic_immune' },
        { 'UNIT_TYPE_PEON',            'peon' },
        { 'UNIT_TYPE_SAPPER',          'sapper' },
        { 'UNIT_TYPE_RANGED_ATTACKER', 'ranged' },
        { 'UNIT_TYPE_ANCIENT',         'ancient' },
        { 'UNIT_TYPE_TAUREN',          'tauren' },
        { 'UNIT_TYPE_POISONED',        'poisoned' },
        { 'UNIT_TYPE_POLYMORPHED',     'polymorphed' },
        { 'UNIT_TYPE_SLEEPING',        'sleeping' },
        { 'UNIT_TYPE_RESISTANT',       'resistant' },
        { 'UNIT_TYPE_ETHEREAL',        'ethereal' },
        { 'UNIT_TYPE_BOSS',            'boss' },
        { 'UNIT_TYPE_SUMMONED',        'summoned' },
        { 'UNIT_TYPE_STUNNED',         'stunned' },
        { 'UNIT_TYPE_PLAGUED',         'plagued' },
        { 'UNIT_TYPE_SNARED',          'snared' },
    } do
        local v = C[pair[1]]
        if v ~= nil then ctx.unitTypeFlags[v] = pair[2] end
    end

    ctx.unitData = {}       -- handle id -> unit data
    ctx.itemData = {}       -- handle id -> item data
    ctx.destData = {}       -- handle id -> destructable data
    ctx.unitTypes = {}      -- fourcc -> 类型元数据
    ctx.playerAlliance = {} -- [playerId][allianceType] = flag

    -- ------------------------------------------------------------------
    -- 玩家
    -- ------------------------------------------------------------------
    local names = {
        [0]  = 'Player 1',
        [1]  = 'Player 2',
        [2]  = 'Player 3',
        [3]  = 'Player 4',
        [4]  = 'Player 5',
        [5]  = 'Player 6',
        [6]  = 'Player 7',
        [7]  = 'Player 8',
        [8]  = 'Player 9',
        [9]  = 'Player 10',
        [10] = 'Player 11',
        [11] = 'Player 12',
        [12] = 'Neutral Hostile',
        [13] = 'Neutral Victim',
        [14] = 'Neutral Extra',
        [15] = 'Neutral Passive',
    }
    for i = 0, 15 do
        local h                                  = ctx.handle:new('player', 'Player')
        local online                             = i < (ctx.cfg.online_players or 4)
        local data                               = {
            id                 = i,
            handle             = h,
            name               = names[i] or ('Player ' .. (i + 1)),
            race               = C.RACE_HUMAN or 1,
            color              = C.PLAYER_COLOR_RED or 0,
            controller         = online and (C.MAP_CONTROL_USER or 0) or (C.MAP_CONTROL_COMPUTER or 1),
            slot_state         = online and (C.PLAYER_SLOT_STATE_PLAYING or 1) or (C.PLAYER_SLOT_STATE_EMPTY or 0),
            team               = (i <= 11) and 0 or 3,
            start_location     = i,
            gold               = 0,
            lumber             = 0,
            hero_tokens        = 0,
            food_cap           = 0,
            food_used          = 0,
            food_cap_ceiling   = 300,
            game_result        = 0,
            gold_gathered      = 0,
            lumber_gathered    = 0,
            gold_upkeep_rate   = 0,
            lumber_upkeep_rate = 0,
            gives_bounty       = true,
            allied_victory     = false,
            placed             = true,
            observer           = false,
            observer_on_death  = false,
            unfollowable       = false,
            no_creep_sleep     = false,
            handicap           = 100.0,
            tax_rate           = 0.0,
        }
        ctx.handle.records[ctx.handle:id(h)].tag = 'player' .. i
        ctx.players[i]                           = data
        ctx.playerAlliance[i]                    = {}
    end
    ctx.neutralHostile = 12
    ctx.neutralVictim  = 13
    ctx.neutralExtra   = 14
    ctx.neutralPassive = 15

    function ctx:player(i)
        i = U.to_int(i) or 0
        return self.players[i] or self.players[0]
    end

    function ctx:playerId(p)
        local rec = self.handle:rec(p)
        if not rec then return nil end
        local d = self.players[0]
        -- 通过句柄 id 反查
        for i = 0, 15 do
            if self.players[i].handle == p then return i end
        end
        return nil
    end

    function ctx:localPlayer()
        return self.players[0].handle
    end

    -- ------------------------------------------------------------------
    -- 单位
    -- ------------------------------------------------------------------
    function ctx:unitType(typeId)
        local t = self.unitTypes[typeId]
        if not t then
            t = {
                id       = typeId,
                hero     = false,
                name     = string.format('单位%08X', typeId or 0),
                max_life = 100.0,
                max_mana = 0.0,
                speed    = 270.0,
                level    = 1,
                flags    = {},
            }
            self.unitTypes[typeId] = t
        end
        return t
    end

    function ctx:registerUnitType(typeId, meta)
        local t = self:unitType(typeId)
        for k, v in pairs(meta or {}) do t[k] = v end
        return t
    end

    function ctx:newUnit(typeId, owner, x, y, face)
        local ut = self:unitType(typeId)
        local h = self.handle:new('unit', 'CreateUnit')
        local data = {
            handle        = h,
            typeId        = typeId,
            owner         = owner or self.players[self.neutralPassive].handle,
            x             = x or 0.0,
            y             = y or 0.0,
            z             = 0.0,
            facing        = face or 270.0,
            life          = ut.max_life,
            max_life      = ut.max_life,
            mana          = ut.max_mana,
            max_mana      = ut.max_mana,
            name          = ut.name,
            level         = ut.level or 1,
            hero          = ut.hero == true,
            hero_level    = ut.hero and 1 or 0,
            xp            = 0,
            str           = ut.str or 0,
            agi           = ut.agi or 0,
            int           = ut.int or 0,
            abilities     = {},
            items         = {},
            dead          = false,
            hidden        = false,
            paused        = false,
            invulnerable  = false,
            selected      = false,
            removed       = false,
            user_data     = 0,
            scale         = 1.0,
            vertex_color  = 0xFFFFFFFF,
            move_speed    = ut.speed or 270.0,
            acquire_range = 500.0,
            orders        = {},
            regions       = {},
            flags         = {},
            summoned      = false,
            timed_life    = nil,
            owner_player  = owner,
        }
        for k, v in pairs(ut.flags or {}) do data.flags[k] = v end
        self.unitData[self.handle:id(h)] = data
        self.units[#self.units + 1] = data
        return h
    end

    function ctx:unit(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.unitData[rec.id]
    end

    function ctx:requireUnit(h, where)
        local rec = self.handle:check(h, where or 'unit')
        if not rec then return nil end
        return self.unitData[rec.id]
    end

    function ctx:unitOwnerId(u)
        local data = self:unit(u)
        local owner = data and data.owner
        for i = 0, 15 do
            if self.players[i].handle == owner then return i end
        end
        return self.neutralPassive
    end

    function ctx:removeUnit(u)
        local data = self:unit(u)
        if not data then return false end
        data.removed = true
        data.dead = true
        for i = #self.units, 1, -1 do
            if self.units[i] == data then table.remove(self.units, i) end
        end
        self.unitData[self.handle:id(u)] = nil
        self:clearProps(self.handle:id(u))
        return true
    end

    function ctx:killUnit(u)
        local data = self:unit(u)
        if not data or data.dead then return end
        data.dead = true
        data.life = 0.0
        self:emit('playerunit', { unit = u, playerid = self:unitOwnerId(u), eventid = C.EVENT_PLAYER_UNIT_DEATH, killer = nil })
        self:emit('unitevent', { unit = u, eventid = C.EVENT_UNIT_DEATH })
        self:emit('widgetdeath', { widget = u })
    end

    function ctx:aliveUnits()
        local out = {}
        for _, d in ipairs(self.units) do
            if not d.dead and not d.removed then out[#out + 1] = d.handle end
        end
        return out
    end

    function ctx:unitFlagged(u, flag)
        local data = self:unit(u)
        if not data then return false end
        local name = self.unitTypeFlags[flag]
        if name == 'dead' then return data.dead end
        if name == 'hero' then return data.hero end
        if name == 'summoned' then return data.summoned end
        if name then return data.flags[name] == true end
        return false
    end

    -- ------------------------------------------------------------------
    -- 物品
    -- ------------------------------------------------------------------
    function ctx:newItem(typeId, x, y, owner)
        local h = self.handle:new('item', 'CreateItem')
        local data = {
            handle = h,
            typeId = typeId,
            x = x or 0.0,
            y = y or 0.0,
            charges = 1,
            owner = owner,
            alive = true,
            name = string.format('物品%08X', typeId or 0),
            level = 1,
        }
        self.itemData[self.handle:id(h)] = data
        self.items[#self.items + 1] = data
        return h
    end

    function ctx:item(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.itemData[rec.id]
    end

    function ctx:removeItem(h)
        local data = self:item(h)
        if not data then return false end
        data.alive = false
        for i = #self.items, 1, -1 do
            if self.items[i] == data then table.remove(self.items, i) end
        end
        self.itemData[self.handle:id(h)] = nil
        self:clearProps(self.handle:id(h))
        return true
    end

    -- ------------------------------------------------------------------
    -- 可破坏物
    -- ------------------------------------------------------------------
    function ctx:newDestructable(typeId, x, y, face)
        local h = self.handle:new('destructable', 'CreateDestructable')
        local data = {
            handle = h,
            typeId = typeId,
            x = x or 0.0,
            y = y or 0.0,
            facing = face or 0.0,
            life = 100.0,
            max_life = 100.0,
            dead = false,
            removed = false,
            name = string.format('可破坏物%08X', typeId or 0),
        }
        self.destData[self.handle:id(h)] = data
        self.destructables[#self.destructables + 1] = data
        return h
    end

    function ctx:destructable(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.destData[rec.id]
    end

    function ctx:removeDestructable(h)
        local data = self:destructable(h)
        if not data then return false end
        data.removed = true
        for i = #self.destructables, 1, -1 do
            if self.destructables[i] == data then table.remove(self.destructables, i) end
        end
        self.destData[self.handle:id(h)] = nil
        return true
    end

    -- ------------------------------------------------------------------
    -- 技能 / 联盟 / 玩家状态
    -- ------------------------------------------------------------------
    function ctx:setPlayerState(player, whichState, value)
        local p = self:player(self:playerId(player) or 0)
        local field = self.playerStateField[whichState]
        if field then p[field] = value end
        self:emit('playerstate', {
            playerid = self:playerId(player) or 0,
            player = player,
            state = whichState,
            value = value,
        })
    end

    function ctx:getPlayerState(player, whichState)
        local p = self:player(self:playerId(player) or 0)
        local field = self.playerStateField[whichState]
        if field then return p[field] end
        return 0
    end

    function ctx:setAlliance(source, other, allianceType, flag)
        local a = self:playerId(source) or 0
        local b = self:playerId(other) or 0
        self.playerAlliance[a][allianceType] = flag and true or false
    end

    function ctx:getAlliance(source, other, allianceType)
        local a = self:playerId(source) or 0
        local b = self:playerId(other) or 0
        local v = self.playerAlliance[a][allianceType]
        return v == true
    end

    function ctx:isAlly(p1, p2)
        local a = self.players[self:playerId(p1) or 0]
        local b = self.players[self:playerId(p2) or 0]
        if a == b then return true end
        local passive = C.ALLIANCE_PASSIVE
        if passive ~= nil then
            local v = self.playerAlliance[a.id] and self.playerAlliance[a.id][passive]
            if v then return true end
        end
        return a.team == b.team and a.team ~= nil and a.id < 12 and b.id < 12
    end
end

return W
