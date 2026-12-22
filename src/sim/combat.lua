-- sim/combat.lua — SLK 驱动的简化战斗模拟
--
-- 定位：给触发器/伤害事件/泄漏检查提供一个“能真的打起来”的演示级战斗循环。
-- 规则用 data/lni 的 INI 物编（单位/武器/杂项）数据：
--   * 伤害 = 骰子掷出的原始伤害 × 攻防类型克制倍率 × 护甲减伤；
--   * 护甲减伤/克制矩阵读取 slk.misc.Misc.DefenseArmor 与 DamageBonus*；
--   * `sim.combat.attack(unit, target)` 立即结算一次攻击（走真实 UnitDamageTarget，
--     会派发 EVENT_UNIT_DAMAGED / 死亡事件）；
--   * `sim.combat.duel(a, b, opts)` 用调度器推进一场自动战斗：按 SLK 的 spd 接近、
--     按 rangeN1 判断射程、按 cool1 冷却攻击，直到一方死亡或超时。
--
-- 与真实魔兽的差异：没有攻击前摇/后摇、弹道飞行、闪避、暴击、命令队列和寻路；
-- 接近是直线移动；攻防类型表是固定索引（0=小型/1=中型/...，与常见 1.27 数据一致）。
local Combat = {}
Combat.__index = Combat

---------------------------------------------------------------------------
-- 攻防类型表
--   攻击：spells normal pierce siege magic chaos hero
--   护甲：small  medium large  fortified normal hero divine unarmored
---------------------------------------------------------------------------
local ATTACK_TYPES = { 'spells', 'normal', 'pierce', 'siege', 'magic', 'chaos', 'hero' }
local ARMOR_TYPES = { 'small', 'medium', 'large', 'fortified', 'normal', 'hero', 'divine', 'unarmored' }
local ATTACK_SLOT, ARMOR_SLOT = {}, {}
for i, name in ipairs(ATTACK_TYPES) do ATTACK_SLOT[name] = i end
for i, name in ipairs(ARMOR_TYPES) do ARMOR_SLOT[name] = i end

local ATTACK_ALIASES = {
    spell = 'spells', spells = 'spells',
    normal = 'normal', melee = 'normal',
    pierce = 'pierce', siege = 'siege', magic = 'magic', chaos = 'chaos', hero = 'hero',
    ['法术'] = 'spells', ['普通'] = 'normal', ['穿刺'] = 'pierce', ['攻城'] = 'siege',
    ['魔法'] = 'magic', ['混乱'] = 'chaos', ['英雄'] = 'hero',
}
local ARMOR_ALIASES = {
    small = 'small', medium = 'medium', large = 'large', fortified = 'fortified',
    normal = 'normal', hero = 'hero', divine = 'divine', unarmored = 'unarmored',
    unarmoured = 'unarmored',
    ['小型'] = 'small', ['中型'] = 'medium', ['大型'] = 'large', ['城墙'] = 'fortified',
    ['普通'] = 'normal', ['英雄'] = 'hero', ['神圣'] = 'divine', ['无装甲'] = 'unarmored',
}

local DEFAULT_DAMAGE_BONUS = {
    { 1.00, 1.00, 1.00, 1.00, 1.00, 0.75, 0.05, 1.00 }, -- spells
    { 1.00, 1.50, 1.00, 0.70, 1.00, 1.00, 0.05, 1.00 }, -- normal
    { 2.00, 0.75, 1.00, 0.35, 1.00, 0.50, 0.05, 1.50 }, -- pierce
    { 1.00, 0.50, 1.00, 1.50, 1.00, 0.50, 0.05, 1.50 }, -- siege
    { 1.25, 0.75, 2.00, 0.35, 1.00, 0.50, 0.05, 1.00 }, -- magic
    { 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00 }, -- chaos
    { 1.00, 1.00, 1.00, 0.50, 1.00, 1.00, 0.05, 1.00 }, -- hero
}
local DAMAGE_BONUS_KEYS = {
    'DamageBonusSpells', 'DamageBonusNormal', 'DamageBonusPierce', 'DamageBonusSiege',
    'DamageBonusMagic', 'DamageBonusChaos', 'DamageBonusHero',
}

-- 负数护甲增伤表（与社区 1.27 公式一致；-0.06 表示多受 6% 伤害）。
local NEGATIVE_ARMOR = {
    [0] = 0.00, [1] = -0.06, [2] = -0.11, [3] = -0.16, [4] = -0.21,
    [5] = -0.26, [6] = -0.31, [7] = -0.35, [8] = -0.39, [9] = -0.42,
    [10] = -0.46, [11] = -0.49, [12] = -0.52, [13] = -0.55, [14] = -0.57,
    [15] = -0.60, [16] = -0.62, [17] = -0.65, [18] = -0.67, [19] = -0.69,
    [20] = -0.71,
}

local function norm(s, aliases, fallback)
    s = tostring(s or ''):lower()
    return aliases[s] or (fallback and fallback[s] or nil) or s
end

local function round2(x)
    return math.floor(x * 100 + 0.5) / 100
end

local function parse_bonus(raw)
    local out = {}
    if type(raw) == 'table' then
        for i = 1, 8 do out[i] = tonumber(raw[i]) or 1.0 end
        return out
    end
    local i = 0
    for part in tostring(raw or ''):gmatch '[^,%s]+' do
        i = i + 1
        if i <= 8 then out[i] = tonumber(part) or 1.0 end
    end
    if i == 0 then return nil end
    for n = 1, 8 do out[n] = out[n] or 1.0 end
    return out
end

local function misc_value(ctx, section, key)
    local slk = ctx and ctx.slk
    local misc = slk and slk.misc
    local sub = misc and misc[section]
    if type(sub) == 'table' then return sub[key] end
    return nil
end

function Combat.new(ctx)
    local self = setmetatable({
        ctx = ctx,
        damage_bonus = {},
        defense_armor = 0.06,
        negative_armor = NEGATIVE_ARMOR,
        battles = {},
        last_battle = nil,
    }, Combat)
    local defense = tonumber(misc_value(ctx, 'Misc', 'DefenseArmor'))
    if defense then self.defense_armor = defense end
    for i, key in ipairs(DAMAGE_BONUS_KEYS) do
        local raw = misc_value(ctx, 'Misc', key)
        local parsed = parse_bonus(raw)
        if parsed then
            self.damage_bonus[i] = parsed
        else
            local copy = {}
            for j = 1, 8 do copy[j] = DEFAULT_DAMAGE_BONUS[i][j] end
            self.damage_bonus[i] = copy
        end
    end
    return self
end

-----------------------------------------------------------------------------
-- 伤害公式
-----------------------------------------------------------------------------
function Combat:armor_multiplier(armor)
    armor = tonumber(armor) or 0.0
    if armor >= 0 then
        local reduction = self.defense_armor * armor / (self.defense_armor * armor + 1.0)
        return 1.0 - reduction
    end
    local n = math.floor(-armor)
    if n > 20 then n = 20 end
    if n < 0 then n = 0 end
    local reduction = self.negative_armor[n] or 0.0
    return 1.0 - reduction
end

function Combat:damage_multiplier(attack_type, armor_type)
    local a = norm(attack_type, ATTACK_ALIASES)
    local d = norm(armor_type, ARMOR_ALIASES)
    local ai, di = ATTACK_SLOT[a], ARMOR_SLOT[d]
    if not ai or not di then return 1.0 end
    local row = self.damage_bonus[ai]
    return (row and row[di]) or 1.0
end

--- 取单位的当前战斗属性（生命/魔法取运行时状态，静态属性来自 SLK 注册的 unit_type_info）。
function Combat:stats(unit)
    local ctx = self.ctx
    local rec = ctx.handle:rec_of(unit)
    if not rec or rec.type ~= 'unit' or rec.destroyed then
        error('sim.combat.stats: 无效或已销毁的单位句柄', 2)
    end
    local ust = rec.state
    local info = ctx:unit_type_info(ust.type_id or 0)
    local base_attack = tonumber(info.attack) or 0.0
    local amin = tonumber(info.attack_min)
    local amax = tonumber(info.attack_max)
    local aavg = tonumber(info.attack_avg)
    if amin == nil then amin = base_attack end
    if amax == nil then amax = amin end
    if aavg == nil then aavg = (amin + amax) / 2.0 end
    local cd = tonumber(info.attack_cooldown)
    if cd == nil or cd <= 0 then cd = 1.0 end
    local armor = tonumber(info.armor)
    if armor == nil then armor = tonumber(ust.armor) or 0.0 end
    local speed = tonumber(ust.move_speed)
    if speed == nil then speed = tonumber(info.move_speed) or 0.0 end
    local has_attack = info.has_attack
    if has_attack == nil then has_attack = amax > 0 end
    return {
        unit = unit,
        type_id = ust.type_id,
        name = ust.name or info.name or '',
        hero = ust.hero == true or info.hero == true,
        level = tonumber(ust.level) or tonumber(info.level) or 1,
        alive = ust.alive ~= false,
        hp = tonumber(ust.hp) or 0.0,
        max_hp = tonumber(ust.max_hp) or tonumber(info.max_hp) or 0.0,
        mana = tonumber(ust.mana) or 0.0,
        max_mana = tonumber(ust.max_mana) or tonumber(info.max_mana) or 0.0,
        x = tonumber(ust.x) or 0.0,
        y = tonumber(ust.y) or 0.0,
        armor = armor,
        armor_type = norm(info.armor_type or 'normal', ARMOR_ALIASES),
        attack = aavg,
        attack_min = amin,
        attack_max = amax,
        attack_avg = aavg,
        attack_cooldown = cd,
        attack_range = tonumber(info.attack_range) or 90.0,
        acquisition_range = tonumber(info.acquisition_range) or 500.0,
        attack_type = norm(info.attack_type or 'normal', ATTACK_ALIASES),
        weapon_type = tostring(info.weapon_type or 'normal'):lower(),
        weapons_on = info.weapons_on == true or tonumber(info.weapons_on) ~= 0,
        has_attack = has_attack == true or has_attack == 1,
        damage_dice = tonumber(info.damage_dice),
        damage_sides = tonumber(info.damage_sides),
        damage_bonus = tonumber(info.damage_bonus),
        move_speed = speed,
        collision_size = tonumber(info.collision_size) or 0.0,
        food_used = tonumber(info.food_used) or 0,
        food_made = tonumber(info.food_made) or 0,
        gold_cost = tonumber(info.gold_cost) or 0,
        lumber_cost = tonumber(info.lumber_cost) or 0,
    }
end

--- 只掷伤害并套用克制/护甲倍率，不扣血。opts.average=true 时用期望伤害。
function Combat:roll_damage(attacker, target, opts)
    opts = opts or {}
    local ast = self:stats(attacker)
    local tst = self:stats(target)
    if not ast.has_attack then return nil end
    local raw
    if opts.average then
        raw = ast.attack_avg
    elseif ast.damage_dice and ast.damage_dice > 0
        and ast.damage_sides and ast.damage_sides >= 1 then
        raw = ast.damage_bonus or 0.0
        for _ = 1, ast.damage_dice do
            raw = raw + self.ctx.rng:next_int(1, ast.damage_sides)
        end
    else
        local lo = math.ceil(ast.attack_min)
        local hi = math.floor(ast.attack_max)
        if hi < lo then
            raw = ast.attack_avg
        else
            raw = self.ctx.rng:next_int(lo, hi)
        end
    end
    local armor_mult = self:armor_multiplier(tst.armor)
    local type_mult = self:damage_multiplier(ast.attack_type, tst.armor_type)
    local final = round2(math.max(0.0, raw * armor_mult * type_mult))
    return {
        attacker = attacker,
        target = target,
        raw = raw,
        final = final,
        armor_multiplier = armor_mult,
        type_multiplier = type_mult,
        attack_type = ast.attack_type,
        armor_type = tst.armor_type,
        target_armor = tst.armor,
    }
end

--- 立即执行一次攻击；通过真实的 UnitDamageTarget 走伤害/死亡事件。
--- opts: average(用期望伤害), check_range(超出攻击距离则不打), range_bonus(米制容差)
function Combat:attack(attacker, target, opts)
    opts = opts or {}
    local ctx = self.ctx
    local a_state = ctx:unit_state(attacker)
    local t_state = ctx:unit_state(target)
    if not a_state or not t_state then return nil end
    if a_state.alive == false or t_state.alive == false then return nil end
    local ast = self:stats(attacker)
    local tst = self:stats(target)
    if not ast.has_attack then return nil end
    if opts.check_range then
        local dx, dy = tst.x - ast.x, tst.y - ast.y
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist > ast.attack_range + (tonumber(opts.range_bonus) or 0.0) + 1e-9 then return nil end
    end
    local rolled = self:roll_damage(attacker, target, opts)
    if not rolled then return nil end

    local C = ctx.api and ctx.api.modules and ctx.api.modules['jass.common'] or {}
    local attack_const = ({ normal = C.ATTACK_TYPE_NORMAL, pierce = C.ATTACK_TYPE_PIERCE,
        siege = C.ATTACK_TYPE_SIEGE, magic = C.ATTACK_TYPE_MAGIC, chaos = C.ATTACK_TYPE_CHAOS,
        hero = C.ATTACK_TYPE_HERO, spells = C.ATTACK_TYPE_MAGIC })[ast.attack_type]
    local impl = ctx.api and ctx.api:impl_of('jass.common', 'UnitDamageTarget')
    local hp_before = tst.hp
    local applied = false
    if impl then
        applied = impl(ctx, attacker, target, rolled.final, true, ast.weapon_type ~= 'normal',
            attack_const or C.ATTACK_TYPE_NORMAL or 0, C.DAMAGE_TYPE_NORMAL or 4,
            C.WEAPON_TYPE_WHOKNOWS or 0) == true
    end
    local after = ctx:unit_state(target)
    local hp_after = after and (tonumber(after.hp) or 0.0) or 0.0
    local killed = (not after) or after.alive == false or hp_after <= 0.0
    return {
        attacker = attacker,
        target = target,
        time = ctx:now(),
        raw = rolled.raw,
        final = rolled.final,
        armor_multiplier = rolled.armor_multiplier,
        type_multiplier = rolled.type_multiplier,
        attack_type = rolled.attack_type,
        armor_type = rolled.armor_type,
        target_armor = rolled.target_armor,
        hp_before = hp_before,
        hp_after = hp_after,
        killed = killed,
        applied = applied,
    }
end

-----------------------------------------------------------------------------
-- 自动对战（调度器）
-----------------------------------------------------------------------------
local Battle = {}
Battle.__index = Battle

local function battle_stats(battle, unit)
    local ok, result = pcall(function() return battle.combat:stats(unit) end)
    if ok then return result end
    return nil
end

function Battle:_finish(reason, forced_winner)
    if self.done then return end
    local ctx = self.combat.ctx
    self.done = true
    self.end_time = ctx:now()
    self.reason = reason or 'stopped'
    local a_state = ctx:unit_state(self.attacker)
    local b_state = ctx:unit_state(self.defender)
    local a_alive = a_state ~= nil and a_state.alive ~= false
    local b_alive = b_state ~= nil and b_state.alive ~= false
    if forced_winner ~= nil then
        self.winner = forced_winner
        self.loser = (forced_winner == self.attacker) and self.defender or self.attacker
    elseif a_alive and not b_alive then
        self.winner, self.loser = self.attacker, self.defender
    elseif b_alive and not a_alive then
        self.winner, self.loser = self.defender, self.attacker
    end
    local callback = self.opts.on_done
    if type(callback) == 'function' and not self._callback_done then
        self._callback_done = true
        local ok, err = xpcall(function() callback(self) end, function(e)
            return debug.traceback(tostring(e), 2)
        end)
        if not ok then
            ctx.errors:capture('runtime', err, { origin = 'sim.combat.duel on_done 回调' })
        end
    end
end

--- 主动停止一场战斗（reason 默认 'stopped'；不会自动判定胜者）。
function Battle:stop(reason)
    self:_finish(reason or 'stopped')
end

--- 启动一场自动对战：a 与 b 按 SLK 的移动速度接近、攻击距离和攻速循环出手。
--- opts: average(bool), approach(bool), tick(number, 默认 0.05), max_time(number, 默认 60),
---       on_done(function(battle))
function Combat:duel(attacker, defender, opts)
    opts = opts or {}
    local ctx = self.ctx
    local a_state = ctx:unit_state(attacker)
    local b_state = ctx:unit_state(defender)
    if not a_state or not b_state then
        error('sim.combat.duel: 需要两个存活的单位句柄', 2)
    end
    if attacker == defender then
        error('sim.combat.duel: 不能和自己对战', 2)
    end
    if a_state.alive == false or b_state.alive == false then
        error('sim.combat.duel: 参战单位已死亡', 2)
    end
    local battle = setmetatable({
        combat = self,
        attacker = attacker,
        defender = defender,
        opts = opts,
        start_time = ctx:now(),
        end_time = nil,
        done = false,
        winner = nil,
        loser = nil,
        reason = nil,
        attacks = 0,
        log = {},
        damage_done = { [attacker] = 0.0, [defender] = 0.0 },
        next_attack = { [attacker] = 0.0, [defender] = 0.0 },
        average = opts.average == true,
        approach = opts.approach ~= false,
        tick = math.max(0.01, tonumber(opts.tick) or 0.05),
        max_time = tonumber(opts.max_time) or 60.0,
        _callback_done = false,
    }, Battle)
    if battle.max_time <= 0 then battle.max_time = math.huge end
    self.battles[#self.battles + 1] = battle
    self.last_battle = battle

    local function tick()
        if battle.done then return end
        local now = ctx:now()
        if now - battle.start_time > battle.max_time + 1e-9 then
            battle:_finish('timeout')
            return
        end
        local pair = {
            { unit = attacker, target = defender },
            { unit = defender, target = attacker },
        }
        for _, entry in ipairs(pair) do
            if battle.done then break end
            local unit, target = entry.unit, entry.target
            local u_state = ctx:unit_state(unit)
            local t_state = ctx:unit_state(target)
            if not u_state or not t_state or u_state.alive == false or t_state.alive == false then
                battle:_finish('death')
                break
            end
            local ust = battle_stats(battle, unit)
            local tst = battle_stats(battle, target)
            if not ust or not tst then
                battle:_finish('unit_removed')
                break
            end
            local dx, dy = tst.x - ust.x, tst.y - ust.y
            local dist = math.sqrt(dx * dx + dy * dy)
            local reach = ust.attack_range
            if dist > reach + 1e-9 and battle.approach and ust.move_speed > 0 then
                local remain = dist - reach
                local step = math.min(ust.move_speed * battle.tick, remain)
                if step > 0 then
                    local nx = ust.x + dx / dist * step
                    local ny = ust.y + dy / dist * step
                    local setpos = ctx.api:impl_of('jass.common', 'SetUnitPosition')
                    if setpos then
                        setpos(ctx, unit, nx, ny)
                    else
                        u_state.x, u_state.y = nx, ny
                    end
                    dist = dist - step
                end
            end
            if dist <= reach + 1e-9 and ust.has_attack
                and now + 1e-9 >= (battle.next_attack[unit] or 0.0) then
                local result = self:attack(unit, target, { average = battle.average })
                if result then
                    battle.attacks = battle.attacks + 1
                    battle.damage_done[unit] = (battle.damage_done[unit] or 0.0) + result.final
                    battle.log[#battle.log + 1] = result
                    battle.next_attack[unit] = now + ust.attack_cooldown
                    if result.killed then
                        battle:_finish('death', unit)
                        break
                    end
                end
            end
        end
        if not battle.done then
            ctx.sched:delay(battle.tick, tick, '战斗模拟: 自动对战')
        end
    end

    ctx.sched:delay(0.0, tick, '战斗模拟: 自动对战')
    return battle
end

function Combat:stop_all(reason)
    local list = {}
    for _, battle in ipairs(self.battles) do
        if not battle.done then list[#list + 1] = battle end
    end
    for _, battle in ipairs(list) do battle:stop(reason) end
end

function Combat:active_battles()
    local out = {}
    for _, battle in ipairs(self.battles) do
        if not battle.done then out[#out + 1] = battle end
    end
    return out
end

Combat.ATTACK_TYPES = ATTACK_TYPES
Combat.ARMOR_TYPES = ARMOR_TYPES
Combat.NEGATIVE_ARMOR = NEGATIVE_ARMOR

return Combat
