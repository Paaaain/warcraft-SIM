-- sim/natives/japi_unit_ext.lua — jass.japi 的单位 / 技能 / Buff 扩展（DZ / KK 平台）
--
-- 真实平台里这些函数是 C 层直接改写 CUnit / CAbility / CBuff 的内存字段。
-- 本地没有引擎内存，本模块的策略：
--   * 单位字段（速度/前后摇/施法点/恢复/攻击目标类型/控制开关……）写到 unit.state 的
--     `japi` 袋子里；能从 SLK 读到的默认值（backSw1、castpt、collision、regenHP、
--     maxSpd/minSpd、launchZ、targCount1……）优先读 SLK，Set 之后 Get 读回覆盖值；
--   * 单位技能字段写到 `unit.state.japi.unit_ability_fields[abil_code]`，与 japi.lua 里
--     已有的 SetUnitAbilityCool/DataA/Range/ReqLevel/UnitId 等共享同一张表；未 Set 的
--     字段按当前技能等级读 ctx.slk.ability 的 Area1/Rng1/DataA1/Cast1... 默认值；
--   * DzUnitAddBuff* 共 104 个：统一按函数签名的参数名把 target/source/buffId/level/
--     priority/duration/owner 之外的参数收进 data 表，记录到 ctx.japi.unitBuffs[unit]
--     并同步追加到 unit.state.buffs（common 的 UnitCountBuffsEx/UnitRemoveBuffs 能看到）；
--   * DzUnitOrders* 读写 unit.state.orders（排队）与 unit.state.order/order_id（当前）；
--   * 技能句柄 DzUnitFindAbility 与 japi.lua 的 EXGetUnitAbility 共用 ctx.japi.ability_cache，
--     ability handle 的 state 结构与 japi.lua 的 new_ability 一致（ability_id/level/data/
--     states/fields/owner_kind/owner_id），并额外记 owner_unit 便于同步禁用状态；
--   * SetUnitField* / SetAbilityField* / SetBuffField* 写按对象 id 索引的字段表，同时镜像到
--     japi.lua 已有的 unit_type_data / ability_type_data / buff_data，EXGetUnitInteger /
--     EXGetAbilityString / EXGetBuffDataString 可以读到；
--   * 纯 C 层/平台内存相关的调用（DzFixUnitEventMemoryLeak、SetHeroLevels 等）记录状态或
--     安全空操作，绝不 error。
--
-- 与真实魔兽的差异：buff 只建模记录与持续时间戳，不驱动周期伤害/驱散结算；DzKillUnit
-- 按 db 的返回签名返回 8 个布尔（第 1 个仍是“是否成功击杀”）；英雄主属性使用
-- 0=STR, 1=AGI, 2=INT（对应 bj_HEROSTAT_*）。

local R = {}

-------------------------------------------------------------------------------
-- 小工具
-------------------------------------------------------------------------------
local function num_int(v)
    if v == nil then return 0 end
    local n = tonumber(v)
    if not n then return 0 end
    return math.tointeger(n) or math.floor(n)
end

local function num_real(v)
    if v == nil then return 0.0 end
    local n = tonumber(v)
    if not n then return 0.0 end
    return n + 0.0
end

local function to_bool(v)
    return v == true or v == 1 or v == '1' or v == 'true'
end

local function to_str(v)
    if v == nil then return '' end
    return tostring(v)
end

-- 4 字符 FourCC 字符串（'AHhb'）→ 整数；非 4 字符直接交给 tonumber。
local function fourcc_id(s)
    if type(s) ~= 'string' or #s ~= 4 then return nil end
    local a, b, c, d = s:byte(1, 4)
    return ((a * 256 + b) * 256 + c) * 256 + d
end

-- 可接受整数 id 或 4 字符字符串（真实脚本里两者都常见）。
local function to_id(v)
    if type(v) == 'string' then
        return fourcc_id(v) or num_int(v)
    end
    return num_int(v)
end

-- 整数 FourCC → 可读 4 字符（不可打印则退回十进制字符串），用于 SpellBook 列表。
local function id_text(id)
    id = num_int(id)
    local a = (id >> 24) & 0xFF
    local b = (id >> 16) & 0xFF
    local c = (id >> 8) & 0xFF
    local d = id & 0xFF
    if a >= 32 and a < 127 and b >= 32 and b < 127
        and c >= 32 and c < 127 and d >= 32 and d < 127 then
        return string.char(a, b, c, d)
    end
    return tostring(id)
end

local function parse_id_list(text)
    local result = {}
    for token in tostring(text or ''):gmatch('[^,%s]+') do
        result[#result + 1] = token
    end
    return result
end

local ABILITY_FIELD_SPECS = {
    Area          = { key = 'area',           kind = 'real',    slk = 'Area' },
    Art           = { key = 'art',            kind = 'string' },
    BackSwing     = { key = 'back_swing',     kind = 'real' },
    BuildOrderId  = { key = 'build_order_id', kind = 'integer' },
    CastPoint     = { key = 'cast_point',     kind = 'real',    slk = 'Cast' },
    CastTime      = { key = 'cast_time',      kind = 'real' },
    Cost          = { key = 'cost',           kind = 'integer', slk = 'Cost' },
    DataA         = { key = 'data_a',         kind = 'real',    slk = 'DataA' },
    DataB         = { key = 'data_b',         kind = 'real',    slk = 'DataB' },
    DataC         = { key = 'data_c',         kind = 'real',    slk = 'DataC' },
    DataD         = { key = 'data_d',         kind = 'real',    slk = 'DataD' },
    DataE         = { key = 'data_e',         kind = 'real',    slk = 'DataE' },
    DataF         = { key = 'data_f',         kind = 'real',    slk = 'DataF' },
    DataG         = { key = 'data_g',         kind = 'real',    slk = 'DataG' },
    DataH         = { key = 'data_h',         kind = 'real',    slk = 'DataH' },
    DataI         = { key = 'data_i',         kind = 'real',    slk = 'DataI' },
    Duration      = { key = 'duration',       kind = 'real',    slk = 'Dur' },
    HeroDuration  = { key = 'hero_duration',  kind = 'real',    slk = 'HeroDur' },
    MissileArc    = { key = 'missile_arc',    kind = 'real' },
    MissileArt    = { key = 'missile_art',    kind = 'string' },
    MissileCount  = { key = 'missile_count',  kind = 'integer' },
    MissileDamage = { key = 'missile_damage', kind = 'real' },
    MissileHoming = { key = 'missile_homing', kind = 'boolean' },
    MissileMaxDamage = { key = 'missile_max_damage', kind = 'real' },
    MissileSpeed  = { key = 'missile_speed',  kind = 'real' },
    OrderId       = { key = 'order_id',       kind = 'integer' },
    Range         = { key = 'range',          kind = 'real',    slk = 'Rng' },
    ReqLevel      = { key = 'req_level',      kind = 'integer', slk = 'reqLevel', flat = true },
    SpellBookList = { key = 'spell_book_list', kind = 'string' },
    Targs         = { key = 'targs',          kind = 'integer' },
    TechReach     = { key = 'tech_reach',     kind = 'boolean' },
    Tip           = { key = 'tip',            kind = 'string' },
    UberTip       = { key = 'uber_tip',       kind = 'string' },
    UnitId        = { key = 'unit_id',        kind = 'integer', slk = 'UnitID' },
}

-- 这些后缀有“Set”端同名函数；DataA/Cost/Range/ReqLevel/UnitId 的 setter 已由
-- japi.lua 的 Set*/DzSet* 双写法覆盖，不在这里重复注册。
local ABILITY_SETTER_SUFFIXES = {
    'Area', 'Art', 'BackSwing', 'BuildOrderId', 'CastPoint', 'CastTime',
    'DataB', 'DataC', 'DataD', 'DataE', 'DataF', 'DataG', 'DataH', 'DataI',
    'Duration', 'HeroDuration', 'MissileArc', 'MissileArt', 'MissileCount',
    'MissileHoming', 'MissileSpeed', 'OrderId', 'Targs', 'TechReach', 'Tip', 'UberTip',
}

local ABILITY_KIND_EMPTY = {
    real = 0.0,
    integer = 0,
    boolean = false,
    string = '',
}

local function normalize_value(kind, value)
    if kind == 'real' then return num_real(value) end
    if kind == 'integer' then return num_int(value) end
    if kind == 'boolean' then return to_bool(value) end
    return to_str(value)
end

local function normalize_default(kind, value)
    if kind == 'string' then
        if value == nil then return '' end
        return tostring(value)
    end
    if kind == 'boolean' then
        return value == true or value == 1 or value == '1' or value == 'true'
    end
    local n = tonumber(value)
    if kind == 'real' then
        if n == nil then return 0.0 end
        return n + 0.0
    end
    if n == nil then return 0 end
    return math.tointeger(n) or math.floor(n)
end

local HERO_ATTR_KEYS = { [0] = 'str', [1] = 'agi', [2] = 'int' }
local HERO_ATTR_SLK = { [0] = 'STR', [1] = 'AGI', [2] = 'INT' }

local function hero_attr_index(value)
    if type(value) == 'string' then
        local upper = value:upper()
        if upper == 'STR' then return 0 end
        if upper == 'AGI' then return 1 end
        if upper == 'INT' then return 2 end
        local n = tonumber(value)
        if n == nil then return nil end
        value = n
    end
    local n = num_int(value)
    if n == 0 or n == 1 or n == 2 then return n end
    return nil
end

-------------------------------------------------------------------------------
-- 安装
-------------------------------------------------------------------------------
function R.install(ctx, api)
    local handle = ctx.handle
    local S = ctx.japi
    if type(S) ~= 'table' then
        S = {}
        ctx.japi = S
    end
    local db_functions = api.db.modules['jass.japi'].functions

    -- ---- ctx.japi 上的新状态表（不覆盖 japi.lua 已有字段） ----
    S.unitBuffs = S.unitBuffs or {}            -- [unit handle] = buff 记录数组
    S.unitFields = S.unitFields or {}          -- [unit type id] = { ints/reals/strs }
    S.abilityFields = S.abilityFields or {}    -- [ability id][fieldId][level] = value
    S.buffFields = S.buffFields or {}          -- [buff id][fieldId] = value
    S.unitDataCache = S.unitDataCache or {}    -- DzSetUnitDataCacheInteger
    S.unitUILevelArray = S.unitUILevelArray or {} -- DzUnitUIAddLevelArrayInteger
    S.ability_engineering = S.ability_engineering or {}
    S.ability_update_seq = S.ability_update_seq or 0
    S.logged = S.logged or {}
    S.fallback_calls = S.fallback_calls or {}
    S.ability_cache = S.ability_cache or {}
    S.unit_type_data = S.unit_type_data or {}
    S.ability_type_data = S.ability_type_data or {}
    S.buff_data = S.buff_data or {}
    S.inventory = S.inventory or {}
    local inventory = S.inventory
    inventory.max_size = tonumber(inventory.max_size) or 6
    inventory.hotkeys = inventory.hotkeys or {}
    inventory.drop_slot_order = inventory.drop_slot_order or {}
    inventory.use_slot_order = inventory.use_slot_order or {}

    local impls = {}

    local function add(name, fn)
        if db_functions[name] == nil then return nil end
        -- 不覆盖其他模块已注册的实现（例如 japi.lua 的 Set*/DzSet* 别名）。
        if api:impl_of('jass.japi', name) ~= nil then return nil end
        impls[name] = fn
        return fn
    end

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    ---------------------------------------------------------------------------
    -- 句柄 / 状态辅助
    ---------------------------------------------------------------------------
    local function any_state(value)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec or rec.destroyed then return nil end
        if type(rec.state) ~= 'table' then return nil end
        return rec.state, rec
    end

    local function unit_state(value)
        local st, rec = any_state(value)
        if not st or rec.type ~= 'unit' then return nil end
        return st, rec
    end

    local function unit_bag(st)
        st.japi = st.japi or {}
        return st.japi
    end

    local function ability_state(value)
        local st, rec = any_state(value)
        if not st or rec.type ~= 'ability' then return nil end
        return st, rec
    end

    local function ability_handle_state(value)
        local st, rec = any_state(value)
        if st and rec.type == 'ability' then return st, rec end
        return nil
    end

    local function player_state_of(value)
        local st, rec = any_state(value)
        if st and rec.type == 'player' then return st, rec end
        return nil
    end

    -- SLK 记录（可能尚未加载：调用时再查 ctx.slk；缺失时返回 nil）。
    local function ability_slk(id)
        local slk = ctx.slk
        if not slk or not slk.ability then return nil end
        return rawget(slk.ability, id)
    end

    local function unit_slk(st)
        local slk = ctx.slk
        if not st or not slk or not slk.unit then return nil end
        return rawget(slk.unit, st.type_id)
    end

    local function unit_slk_num(st, field)
        local rec = unit_slk(st)
        if not rec then return nil end
        return tonumber(rec[field])
    end

    local function ability_level_of(st, id)
        if st and st.abilities then
            local lv = math.tointeger(tonumber(st.abilities[id]) or 0) or 0
            if lv > 0 then return lv end
        end
        return 1
    end

    local function ensure_unit_ability_fields(st, id)
        local bag = unit_bag(st)
        bag.unit_ability_fields = bag.unit_ability_fields or {}
        local fields = bag.unit_ability_fields[id]
        if not fields then
            fields = {}
            bag.unit_ability_fields[id] = fields
        end
        return fields
    end

    local function peek_unit_ability_fields(st, id)
        local bag = st and st.japi
        local all = bag and bag.unit_ability_fields
        return all and all[id] or nil
    end

    ---------------------------------------------------------------------------
    -- 类型化数据表：与 japi.lua 的 type_bag 结构一致
    -- ---------------------------------------------------------------------------
    local function slk_type_bag(store, id)
        local bag = store[id]
        if not bag then
            bag = { ints = {}, reals = {}, strs = {}, arrays = {} }
            store[id] = bag
        end
        return bag
    end

    ---------------------------------------------------------------------------
    -- 1. Buff：DzUnitAddBuff + 103 个 DzUnitAddBuffB*（共 104 个）
    --
    -- 参数名从 db 签名读取，统一映射；额外参数（dps/damage/.../owner）放进 data 表，
    -- 同时保留按位置的数组，便于调用方/测试核对。返回 boolean。
    ---------------------------------------------------------------------------
    local function add_buff_record(target, args, params, name)
        local st, rec = unit_state(target)
        if not st then return false end
        local record = {
            api = name,
            target = target,
            source = nil,
            type_id = 0,
            buff_id = 0,
            level = 1,
            priority = 0,
            duration = 0.0,
            owner = nil,
            time = ctx.sched.now,
            data = {},
            data_list = {},
            -- 与 common 的 buff 结构兼容：默认按“正面、魔法、非计时生命”buff 计数
            positive = true,
            negative = false,
            magic = true,
            physical = false,
            timed_life = false,
            aura = false,
            auto_dispel = false,
        }
        local core = {
            target = true, source = true, typeId = true, buffId = true,
            level = true, priority = true, duration = true, owner = true,
        }
        for i, param in ipairs(params) do
            local pname, ptype = param[1], param[2]
            local value = args[i]
            if pname == 'target' then
                record.target = value
            elseif pname == 'source' then
                record.source = value
            elseif pname == 'typeId' then
                record.type_id = to_id(value)
            elseif pname == 'buffId' then
                record.buff_id = to_id(value)
            elseif pname == 'level' then
                record.level = num_int(value)
            elseif pname == 'priority' then
                record.priority = num_int(value)
            elseif pname == 'duration' then
                record.duration = num_real(value)
            elseif pname == 'owner' then
                record.owner = value
            else
                local v
                if ptype == 'real' then v = num_real(value)
                elseif ptype == 'integer' then v = num_int(value)
                elseif ptype == 'boolean' then v = to_bool(value)
                elseif ptype == 'string' then v = to_str(value)
                else v = value end
                record.data[pname] = v
                record.data_list[#record.data_list + 1] = v
            end
        end
        local duration = record.duration
        if duration > 0.0 then
            record.expire = ctx.sched.now + duration
        else
            record.expire = ctx.sched.now
        end
        record.id = record.buff_id
        record.code = record.buff_id
        -- 兼容不同读取习惯的字段别名
        record.buffId = record.buff_id
        record.typeId = record.type_id
        record.expire_at = record.expire
        record.start_time = record.time
        record.target_unit = target
        record.data_by_name = record.data
        for i = 1, 11 do
            record['data' .. i] = record.data_list[i]
        end

        local list = S.unitBuffs[target]
        if not list then
            list = {}
            S.unitBuffs[target] = list
        end
        list[#list + 1] = record
        unit_bag(st).unitBuffs = list
        st.buffs = st.buffs or {}
        st.buffs[#st.buffs + 1] = record
        return true
    end

    -- 汇总本模块要注册的 buff 添加函数（与 assign_japi_unit.txt 的 104 个一致）。
    local buff_names = {}
    for name, sig in pairs(db_functions) do
        if name == 'DzUnitAddBuff' or name:match('^DzUnitAddBuffB') then
            buff_names[#buff_names + 1] = name
        end
    end
    table.sort(buff_names)
    for _, name in ipairs(buff_names) do
        local params = db_functions[name].params
        add(name, function(_, ...)
            local args = table.pack(...)
            return add_buff_record(args[1], args, params, name)
        end)
    end

    ---------------------------------------------------------------------------
    -- 2. 技能字段（DzGetUnitAbility* / DzSetUnitAbility*）
    ---------------------------------------------------------------------------
    local function ability_field_get(st, id, suffix)
        local spec = ABILITY_FIELD_SPECS[suffix]
        if not spec then return nil end
        local fields = peek_unit_ability_fields(st, id)
        if fields and fields[spec.key] ~= nil then
            return normalize_value(spec.kind, fields[spec.key])
        end
        local rec = ability_slk(id)
        if rec and spec.slk then
            local key = spec.slk
            if not spec.flat then
                key = key .. tostring(ability_level_of(st, id))
            end
            return normalize_default(spec.kind, rec[key])
        end
        return ABILITY_KIND_EMPTY[spec.kind]
    end

    local function ability_field_set(unit, ability_id, suffix, value)
        local st = unit_state(unit)
        if not st then return false end
        local spec = ABILITY_FIELD_SPECS[suffix]
        if not spec then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields[spec.key] = normalize_value(spec.kind, value)
        return true
    end

    -- 生成 34 个普通 getter；4 个特殊 getter 在下面单独注册。
    for suffix, spec in pairs(ABILITY_FIELD_SPECS) do
        local name = 'DzGetUnitAbility' .. suffix
        if db_functions[name] then
            local get_suffix = suffix
            local get_spec = spec
            add(name, function(_, unit, ability_id)
                local st = unit_state(unit)
                local id = to_id(ability_id)
                local fields = peek_unit_ability_fields(st, id)
                if fields and fields[get_spec.key] ~= nil then
                    return normalize_value(get_spec.kind, fields[get_spec.key])
                end
                local rec = ability_slk(id)
                if rec and get_spec.slk then
                    local key = get_spec.slk
                    if not get_spec.flat then
                        key = key .. tostring(ability_level_of(st, id))
                    end
                    return normalize_default(get_spec.kind, rec[key])
                end
                return ABILITY_KIND_EMPTY[get_spec.kind]
            end)
        end
    end

    -- 普通 setter（仅本任务分配的后缀；非分配后缀如 Cost/Range 已由 japi.lua 实现）
    for _, suffix in ipairs(ABILITY_SETTER_SUFFIXES) do
        local name = 'DzSetUnitAbility' .. suffix
        if db_functions[name] then
            local set_suffix = suffix
            add(name, function(_, unit, ability_id, value)
                return ability_field_set(unit, ability_id, set_suffix, value)
            end)
        end
    end

    -- 禁用计数 / 状态
    local function disabled_count_of(st, id)
        local fields = peek_unit_ability_fields(st, id)
        return fields and num_int(fields.disabled_count) or 0
    end

    add('DzGetUnitAbilityDisabledCount', function(_, unit, ability_id)
        local st = unit_state(unit)
        return disabled_count_of(st, to_id(ability_id))
    end)
    add('DzGetUnitAbilityIsDisabled', function(_, unit, ability_id)
        local st = unit_state(unit)
        return disabled_count_of(st, to_id(ability_id)) > 0
    end)
    add('DzSetUnitAbilityDisable', function(_, unit, ability_id)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields.disabled_count = num_int(fields.disabled_count) + 1
        return true
    end)
    add('DzSetUnitAbilityEnable', function(_, unit, ability_id)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields.disabled_count = 0
        return true
    end)

    -- 工程升级映射
    local function engineering_bag(st, create)
        local bag = unit_bag(st)
        local eng = bag.ability_engineering
        if not eng and create then
            eng = { new_of_old = {}, old_of_new = {} }
            bag.ability_engineering = eng
        end
        return eng or bag.ability_engineering or S.ability_engineering
    end

    add('DzGetUnitAbilityEngineeringUpgradeNewId', function(_, unit, old_id)
        local st = unit_state(unit)
        if not st then return 0 end
        local eng = engineering_bag(st, false)
        return eng and eng.new_of_old and num_int(eng.new_of_old[to_id(old_id)]) or 0
    end)
    add('DzGetUnitAbilityEngineeringUpgradeOldId', function(_, unit, new_id)
        local st = unit_state(unit)
        if not st then return 0 end
        local eng = engineering_bag(st, false)
        return eng and eng.old_of_new and num_int(eng.old_of_new[to_id(new_id)]) or 0
    end)
    add('DzSetUnitAbilityEngineeringUpgrade', function(_, unit, old_id, new_id, update_hero_ability)
        local st = unit_state(unit)
        if not st then return false end
        local eng = engineering_bag(st, true)
        local old = to_id(old_id)
        local new = to_id(new_id)
        eng.new_of_old[old] = new
        eng.old_of_new[new] = old
        eng.update_hero_ability = to_bool(update_hero_ability)
        return true
    end)
    add('DzSetUnitAbilityEngineeringUpgradeCancel', function(_, unit, old_id)
        local st = unit_state(unit)
        if not st then return false end
        local eng = engineering_bag(st, true)
        local old = to_id(old_id)
        local new = eng.new_of_old[old]
        if new ~= nil then
            eng.old_of_new[new] = nil
            eng.new_of_old[old] = nil
        end
        return true
    end)

    -- 技能更新信号
    add('DzSetUnitAbilityUpdate', function(_, unit, ability_id)
        local st = unit_state(unit)
        if not st then return false end
        S.ability_update_seq = (S.ability_update_seq or 0) + 1
        local bag = unit_bag(st)
        bag.ability_update_seq = S.ability_update_seq
        bag.ability_update_last = to_id(ability_id)
        bag.ability_update_time = ctx.sched.now
        return true
    end)

    -- 建造模型
    add('DzSetUnitAbilityBuildModel', function(_, unit, ability_id, model_path, model_scale)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields.build_model = to_str(model_path)
        fields.build_model_scale = num_real(model_scale)
        return true
    end)

    -- 导弹伤害（damage / max_damage / attacktype / damagetype）
    add('DzSetUnitAbilityMissileDamage', function(_, unit, ability_id, damage, max_damage, atktp, dmgtp)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields.missile_damage = num_real(damage)
        fields.missile_max_damage = num_real(max_damage)
        fields.missile_attack_type = num_int(atktp)
        fields.missile_damage_type = num_int(dmgtp)
        return true
    end)

    -- 科技提示（没有 getter，仅记忆）
    add('DzSetUnitAbilityTechReachTip', function(_, unit, ability_id, tip)
        local st = unit_state(unit)
        if not st then return false end
        ensure_unit_ability_fields(st, to_id(ability_id)).tech_reach_tip = to_str(tip)
        return true
    end)

    -- 技能书列表
    local function spellbook_list_of(st, id)
        local fields = peek_unit_ability_fields(st, id)
        if fields and fields.spell_book_list ~= nil then
            return to_str(fields.spell_book_list)
        end
        return ''
    end

    add('DzGetUnitAbilitySpellBookList', function(_, unit, ability_id)
        local st = unit_state(unit)
        return spellbook_list_of(st, to_id(ability_id))
    end)
    add('DzSetUnitAbilitySpellBookList', function(_, unit, ability_id, abil_list, save_cooldown)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        fields.spell_book_list = to_str(abil_list)
        fields.spell_book_save_cooldown = to_bool(save_cooldown)
        return true
    end)
    add('DzSetUnitAbilitySpellBookAddAbility', function(_, unit, ability_id, add_abil_id)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        local current = spellbook_list_of(st, to_id(ability_id))
        local list = parse_id_list(current)
        local add_id = to_id(add_abil_id)
        local token = id_text(add_id)
        local exists = false
        for _, item in ipairs(list) do
            if to_id(item) == add_id or item == token then exists = true; break end
        end
        if not exists then list[#list + 1] = token end
        fields.spell_book_list = table.concat(list, ',')
        return true
    end)
    add('DzSetUnitAbilitySpellBookRemoveAbility', function(_, unit, ability_id, remove_abil_id)
        local st = unit_state(unit)
        if not st then return false end
        local fields = ensure_unit_ability_fields(st, to_id(ability_id))
        local list = parse_id_list(spellbook_list_of(st, to_id(ability_id)))
        local remove_id = to_id(remove_abil_id)
        local kept = {}
        for _, item in ipairs(list) do
            if to_id(item) ~= remove_id and item ~= tostring(remove_id) then
                kept[#kept + 1] = item
            end
        end
        fields.spell_book_list = table.concat(kept, ',')
        return true
    end)

    -- 技能句柄（DzAbilitySetStringData / DzAbilitySetEnable / DzAttackAbilityEndCooldown）
    add('DzAbilitySetStringData', function(_, which_ability, key, value)
        local st = ability_handle_state(which_ability)
        if not st then return end
        st.fields = st.fields or {}
        st.string_data = st.string_data or {}
        st.fields[to_str(key)] = to_str(value)
        st.string_data[to_str(key)] = to_str(value)
    end)

    add('DzAbilitySetEnable', function(_, which_ability, enable, hide_ui)
        local st = ability_handle_state(which_ability)
        if not st then return end
        st.enabled = to_bool(enable)
        st.disabled = not st.enabled
        st.hide_ui = to_bool(hide_ui)
        -- 同步到所属单位的技能字段（若该句柄由 DzUnitFindAbility/EXGetUnitAbility 创建）
        local owner_unit = st.owner_unit
        local ust, rec = unit_state(owner_unit)
        if ust and st.ability_id ~= nil then
            local fields = ensure_unit_ability_fields(ust, num_int(st.ability_id))
            if st.disabled then
                fields.disabled_count = num_int(fields.disabled_count) + 1
            else
                fields.disabled_count = 0
            end
        end
    end)

    add('DzAttackAbilityEndCooldown', function(_, which_ability)
        local st = ability_handle_state(which_ability)
        if not st then return end
        st.cooldown = 0.0
        st.cooldown_end = ctx.sched.now
        st.states = st.states or {}
        st.states.cooldown = 0.0
        local owner_unit = st.owner_unit
        local ust = unit_state(owner_unit)
        if ust and st.ability_id ~= nil then
            local fields = ensure_unit_ability_fields(ust, num_int(st.ability_id))
            fields.cool = 0.0
            fields.cooldown_end = ctx.sched.now
        end
    end)

    -- -----------------------------------------------------------------------
    -- 3. 单位字段 reader（DzGetUnit*）与 writer（DzSetUnit*）
    -- -----------------------------------------------------------------------
    local function unit_get_number(unit, bag_key, slk_field, fallback)
        local st = unit_state(unit)
        if not st then return fallback or 0.0 end
        local bag = st.japi
        if bag and bag[bag_key] ~= nil then return num_real(bag[bag_key]) end
        if slk_field then
            local sv = unit_slk_num(st, slk_field)
            if sv ~= nil then return sv + 0.0 end
        end
        return fallback or 0.0
    end

    local function unit_set_number(unit, bag_key, value, state_keys)
        local st = unit_state(unit)
        if not st then return false end
        local bag = unit_bag(st)
        local v = num_real(value)
        bag[bag_key] = v
        if state_keys then
            for _, key in ipairs(state_keys) do st[key] = v end
        end
        return true
    end

    -- 前后摇 / 施法点 / 碰撞
    add('DzGetUnitBackSwing', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.back_swing ~= nil then return num_real(bag.back_swing) end
        local sv = unit_slk_num(st, 'backSw1')
        if sv ~= nil then return sv + 0.0 end
        return 0.0
    end)
    add('DzSetUnitBackSwing', function(_, unit, value)
        return unit_set_number(unit, 'back_swing', value, { 'back_swing' })
    end)
    add('DzGetUnitCastPoint', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.cast_point ~= nil then return num_real(bag.cast_point) end
        local sv = unit_slk_num(st, 'castpt')
        if sv ~= nil then return sv + 0.0 end
        return 0.0
    end)
    add('DzSetUnitCastPoint', function(_, unit, value)
        return unit_set_number(unit, 'cast_point', value, { 'cast_point' })
    end)
    add('DzGetUnitCollisionSize', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.collision_size ~= nil then return num_real(bag.collision_size) end
        local sv = unit_slk_num(st, 'collision')
        if sv ~= nil then return sv + 0.0 end
        local info = ctx:unit_type_info(st.type_id or 0)
        return num_real(info.collision_size)
    end)

    -- 恢复 / 速度
    add('DzGetUnitLifeRegen', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.life_regen ~= nil then return num_real(bag.life_regen) end
        if st.life_regen ~= nil and num_real(st.life_regen) ~= 0.0 then return num_real(st.life_regen) end
        local sv = unit_slk_num(st, 'regenHP')
        if sv ~= nil then return sv + 0.0 end
        local info = ctx:unit_type_info(st.type_id or 0)
        return num_real(info.regen_hp)
    end)
    add('DzSetUnitLifeRegen', function(_, unit, value)
        return unit_set_number(unit, 'life_regen', value, { 'life_regen' })
    end)
    add('DzGetUnitManaRegen', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.mana_regen ~= nil then return num_real(bag.mana_regen) end
        if st.mana_regen ~= nil and num_real(st.mana_regen) ~= 0.0 then return num_real(st.mana_regen) end
        local sv = unit_slk_num(st, 'regenMana')
        if sv ~= nil then return sv + 0.0 end
        local info = ctx:unit_type_info(st.type_id or 0)
        return num_real(info.regen_mana)
    end)
    add('DzSetUnitManaRegen', function(_, unit, value)
        return unit_set_number(unit, 'mana_regen', value, { 'mana_regen' })
    end)

    add('DzGetUnitMaxSpeed', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.max_speed ~= nil then return num_real(bag.max_speed) end
        local sv = unit_slk_num(st, 'maxSpd')
        if sv ~= nil and sv > 0.0 then return sv + 0.0 end
        local cur = tonumber(st.move_speed)
        if cur ~= nil then return cur + 0.0 end
        return unit_slk_num(st, 'spd') or 0.0
    end)
    add('DzSetUnitMaxSpeed', function(_, unit, speed, ignore_polymorph)
        local st = unit_state(unit)
        if not st then return false end
        local bag = unit_bag(st)
        bag.max_speed = num_real(speed)
        bag.max_speed_ignore_polymorph = to_bool(ignore_polymorph)
        st.max_speed = num_real(speed)
        return true
    end)
    add('DzGetUnitMinSpeed', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.min_speed ~= nil then return num_real(bag.min_speed) end
        local sv = unit_slk_num(st, 'minSpd')
        if sv ~= nil and sv > 0.0 then return sv + 0.0 end
        return 0.0
    end)
    add('DzSetUnitMinSpeed', function(_, unit, speed, ignore_polymorph)
        local st = unit_state(unit)
        if not st then return false end
        local bag = unit_bag(st)
        bag.min_speed = num_real(speed)
        bag.min_speed_ignore_polymorph = to_bool(ignore_polymorph)
        st.min_speed = num_real(speed)
        return true
    end)

    -- 攻击目标类型 / 目标计数 / 作为目标的类型
    add('DzGetUnitAttack1TargetType', function(_, unit)
        local st = unit_state(unit)
        local bag = st and st.japi
        return bag and num_int(bag.attack1_target_type) or 0
    end)
    add('DzGetUnitAttack2TargetType', function(_, unit)
        local st = unit_state(unit)
        local bag = st and st.japi
        return bag and num_int(bag.attack2_target_type) or 0
    end)
    add('DzSetUnitAttack1TargetType', function(_, unit, target_type)
        local st = unit_state(unit)
        if not st then return end
        unit_bag(st).attack1_target_type = num_int(target_type)
    end)
    add('DzSetUnitAttack2TargetType', function(_, unit, target_type)
        local st = unit_state(unit)
        if not st then return end
        unit_bag(st).attack2_target_type = num_int(target_type)
    end)

    -- 单位作为攻击目标的类型：1=地面 2=空中 4=建筑（本地自定义位），未设置时按 SLK 推导。
    local function default_target_type(st)
        local rec = unit_slk(st)
        if rec then
            local is_building = tonumber(rec.isbldg) == 1
            if is_building then return 4 end
            local movetp = tostring(rec.movetp or ''):lower()
            if movetp == 'fly' or movetp == 'flyer' or st.flying == true then return 2 end
        elseif st.flying == true then
            return 2
        end
        return 1
    end

    local function target_type_of(st)
        local bag = st.japi
        if bag then
            if bag.as_attack_target_type ~= nil then return num_int(bag.as_attack_target_type) end
            if bag.target_flags ~= nil then return num_int(bag.target_flags) end
        end
        return default_target_type(st)
    end

    add('DzGetUnitAsAttackTargetType', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0 end
        return target_type_of(st)
    end)
    add('DzSetUnitAsAttackTargetType', function(_, unit, target_type)
        local st = unit_state(unit)
        if not st then return end
        local bag = unit_bag(st)
        bag.as_attack_target_type = num_int(target_type)
        bag.target_flags = num_int(target_type)
    end)

    -- 来源单位的攻击目标类型（优先攻击1，其次 SLK targs1 文本 → 本地位）
    local TARGS_BITS = {
        ground = 1, air = 2, structure = 4, debris = 8, item = 16, ward = 32,
        tree = 64, wall = 128, organic = 256, notself = 512, invu = 1024,
        vuln = 2048, nonancient = 4096, self = 8192, player = 16384,
        ally = 32768, enemy = 65536, neutral = 131072, heroic = 262144,
        nonheroic = 524288, mechanical = 1048576, sapper = 2097152,
        ancient = 4194304, bridge = 8388608,
    }
    local function targs_text_to_bits(text)
        local bits = 0
        for token in tostring(text or ''):gmatch('[^,%s]+') do
            local bit = TARGS_BITS[token:lower()]
            if bit then bits = bits | bit end
        end
        return bits
    end
    local function unit_attack_target_bits(st)
        local bag = st.japi
        if bag and bag.attack1_target_type ~= nil then
            local v = num_int(bag.attack1_target_type)
            if v ~= 0 then return v end
        end
        if bag and bag.aatk_targs and bag.aatk_targs[1] then
            local v = num_int(bag.aatk_targs[1])
            if v ~= 0 then return v end
        end
        local rec = unit_slk(st)
        if rec then return targs_text_to_bits(rec.targs1) end
        return 0
    end

    add('CheckUnitTargetFlags', function(_, which_target, which_source, target_flags)
        local tst = unit_state(which_target)
        if not tst then return false end
        local flags = num_int(target_flags)
        if flags == 0 then
            local sst = unit_state(which_source)
            if sst then flags = unit_attack_target_bits(sst) end
        end
        if flags == 0 then return true end
        local tflags = target_type_of(tst)
        return (tflags & flags) ~= 0
    end)

    add('DzGetUnitAttackTargetCount', function(_, unit, index)
        local st = unit_state(unit)
        if not st then return 0 end
        local idx = num_int(index)
        if idx < 1 then idx = 1 end
        local bag = st.japi
        local stored = bag and bag.attack_target_count and bag.attack_target_count[idx]
        if stored ~= nil then return num_int(stored) end
        local sv = unit_slk_num(st, 'targCount' .. tostring(idx))
        if sv ~= nil then return math.tointeger(sv) or math.floor(sv) end
        return 0
    end)
    add('DzSetUnitAttackTargetCount', function(_, unit, index, target_count)
        local st = unit_state(unit)
        if not st then return false end
        local idx = num_int(index)
        if idx < 1 then idx = 1 end
        local bag = unit_bag(st)
        bag.attack_target_count = bag.attack_target_count or {}
        bag.attack_target_count[idx] = num_int(target_count)
        return true
    end)

    -- 控制开关 / 其它布尔字段
    local function unit_bool_get(unit, bag_key)
        local st = unit_state(unit)
        local bag = st and st.japi
        return bag and bag[bag_key] == true or false
    end

    local function unit_bool_set(unit, bag_key, state_key, value)
        local st = unit_state(unit)
        if not st then return false end
        local v = to_bool(value)
        unit_bag(st)[bag_key] = v
        if state_key then st[state_key] = v end
        return true
    end

    add('DzGetUnitDisableControlOrder', function(_, unit)
        return unit_bool_get(unit, 'disable_control_order')
    end)
    add('DzGetUnitDisableLocalOrder', function(_, unit)
        return unit_bool_get(unit, 'disable_local_order')
    end)
    add('DzSetUnitDisableControlOrder', function(_, unit, is_disable)
        unit_bool_set(unit, 'disable_control_order', 'disable_control_order', is_disable)
    end)
    add('DzSetUnitDisableLocalOrder', function(_, unit, is_disable)
        unit_bool_set(unit, 'disable_local_order', 'disable_local_order', is_disable)
    end)
    add('DzSetUnitHitIgnore', function(_, unit, ignore)
        unit_bool_set(unit, 'hit_ignore', 'hit_ignore', ignore)
    end)
    add('DzSetUnitPreselectUIVisible', function(_, unit, visible)
        unit_bool_set(unit, 'preselect_ui_visible', 'preselect_ui_visible', visible)
    end)
    add('SetUnitAutoAttack', function(_, unit, enable)
        unit_bool_set(unit, 'auto_attack', 'auto_attack', enable)
    end)

    add('DzSetUnitSelectScale', function(_, unit, scale)
        local st = unit_state(unit)
        if not st then return end
        unit_bag(st).select_scale = num_real(scale)
        st.select_scale = num_real(scale)
    end)

    add('DzSetUnitDescription', function(_, unit, value)
        local st = unit_state(unit)
        if not st then return end
        unit_bag(st).description = to_str(value)
        st.description = to_str(value)
    end)

    add('DzGetUnitOverheadOffset', function(_, widget)
        local st = any_state(widget)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.overhead_offset ~= nil then return num_real(bag.overhead_offset) end
        return 0.0
    end)

    add('DzGetUnitPojectileLaunchY', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.launch_y ~= nil then return num_real(bag.launch_y) end
        local sv = unit_slk_num(st, 'launchY')
        if sv ~= nil then return sv + 0.0 end
        return 0.0
    end)
    add('DzGetUnitPojectileLaunchZ', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.launch_z ~= nil then return num_real(bag.launch_z) end
        local sv = unit_slk_num(st, 'launchZ')
        if sv ~= nil then return sv + 0.0 end
        return 0.0
    end)

    -- 位置
    local function move_unit_xy(unit, x, y)
        local st = unit_state(unit)
        if not st then return false end
        local ox, oy = num_real(st.x), num_real(st.y)
        local nx, ny = num_real(x), num_real(y)
        st.x, st.y = nx, ny
        if type(ctx.check_regions) == 'function' then
            ctx:check_regions(unit, ox, oy, nx, ny)
        end
        return true
    end

    add('DzSetUnitXY', function(_, unit, x, y)
        return move_unit_xy(unit, x, y)
    end)
    add('SetUnitPosition2', function(_, unit, x, y)
        move_unit_xy(unit, x, y)
    end)

    -- 数据缓存 / UI 等级数组
    add('DzSetUnitDataCacheInteger', function(_, uid, id, index, value)
        local key = to_id(uid)
        local data_id = to_id(id)
        local idx = num_int(index)
        S.unitDataCache[key] = S.unitDataCache[key] or {}
        S.unitDataCache[key][data_id] = S.unitDataCache[key][data_id] or {}
        S.unitDataCache[key][data_id][idx] = num_int(value)
    end)
    add('DzUnitUIAddLevelArrayInteger', function(_, uid, id, lv, value)
        local key = to_id(uid)
        local data_id = to_id(id)
        local level = num_int(lv)
        S.unitUILevelArray[key] = S.unitUILevelArray[key] or {}
        S.unitUILevelArray[key][data_id] = S.unitUILevelArray[key][data_id] or {}
        S.unitUILevelArray[key][data_id][level] = num_int(value)
    end)

    -- 攻击速度
    add('GetUnitAttackSpeed', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0.0 end
        local bag = st.japi
        if bag and bag.attack_speed ~= nil then return num_real(bag.attack_speed) end
        local rec = unit_slk(st)
        local cd = rec and tonumber(rec.cool1) or nil
        if cd and cd > 0.0 then return 1.0 / cd end
        local info = ctx:unit_type_info(st.type_id or 0)
        cd = tonumber(info.attack_cooldown)
        if cd and cd > 0.0 then return 1.0 / cd end
        return 0.0
    end)

    -- 是否空闲：存活、未暂停且没有当前命令
    local function has_current_order(st)
        if st.order ~= nil then return true end
        local id = tonumber(st.order_id)
        return id ~= nil and id ~= 0
    end

    add('IsUnitIdle', function(_, unit)
        local st = unit_state(unit)
        if not st then return false end
        if st.alive == false or st.paused == true then return false end
        return not has_current_order(st)
    end)

    ---------------------------------------------------------------------------
    -- 4. 英雄主属性（0=STR, 1=AGI, 2=INT）
    ---------------------------------------------------------------------------
    local function hero_attrs(st)
        st.attributes = st.attributes or {}
        return st.attributes
    end

    local function hero_primary_type(st)
        local attrs = hero_attrs(st)
        if attrs.primary ~= nil then return num_int(attrs.primary) end
        local rec = unit_slk(st)
        local text = rec and tostring(rec.Primary or ''):upper() or ''
        if text == 'AGI' then return 1 end
        if text == 'INT' then return 2 end
        if text == 'STR' then return 0 end
        return 0
    end

    local function hero_attr_value(st, key)
        local attrs = hero_attrs(st)
        local current = attrs[key]
        if current ~= nil and (tonumber(current) ~= 0 or attrs[key .. '_set']) then
            return num_real(current)
        end
        local slk = unit_slk_num(st, key:upper())
        if slk ~= nil then return slk + 0.0 end
        return num_real(current)
    end

    local function hero_attr_plus(st, key)
        local attrs = hero_attrs(st)
        if attrs[key .. '_plus'] ~= nil then return num_real(attrs[key .. '_plus']) end
        local slk = unit_slk_num(st, key:upper() .. 'plus')
        if slk ~= nil then return slk + 0.0 end
        return 0.0
    end

    add('DzGetHeroPrimaryAttributeType', function(_, which_unit)
        local st = unit_state(which_unit)
        if not st then return 0 end
        return hero_primary_type(st)
    end)
    add('DzGetHeroPrimaryAttributePlus', function(_, which_unit, attribute)
        local st = unit_state(which_unit)
        if not st then return 0.0 end
        local idx = hero_attr_index(attribute)
        if idx == nil then return 0.0 end
        return hero_attr_plus(st, HERO_ATTR_KEYS[idx])
    end)
    add('DzGetHeroPrimaryAttribute', function(_, which_unit, include_bonus)
        local st = unit_state(which_unit)
        if not st then return 0 end
        local key = HERO_ATTR_KEYS[hero_primary_type(st)] or 'str'
        local value = hero_attr_value(st, key)
        if to_bool(include_bonus) then
            local attrs = hero_attrs(st)
            value = value + num_real(attrs[key .. '_bonus'])
        end
        return math.tointeger(math.floor(value + 0.5)) or math.floor(value + 0.5)
    end)
    add('DzSetHeroPrimaryAttribute', function(_, which_unit, attribute)
        local st = unit_state(which_unit)
        if not st then return false end
        local key = HERO_ATTR_KEYS[hero_primary_type(st)] or 'str'
        local attrs = hero_attrs(st)
        attrs[key] = num_int(attribute)
        attrs[key .. '_set'] = true
        return true
    end)
    add('DzSetHeroPrimaryAttributePlus', function(_, which_unit, attribute, value, keep_current_bonus)
        local st = unit_state(which_unit)
        if not st then return false end
        local idx = hero_attr_index(attribute)
        if idx == nil then return false end
        local key = HERO_ATTR_KEYS[idx]
        local attrs = hero_attrs(st)
        local level = math.tointeger(tonumber(st.level) or 1) or 1
        if level < 1 then level = 1 end
        local old_plus = hero_attr_plus(st, key)
        local new_plus = num_real(value)
        local current = hero_attr_value(st, key)
        if not to_bool(keep_current_bonus) then
            -- 不保留当前加成：按新的每级成长重算当前属性（等级 1 时成长不生效）
            current = current + (new_plus - old_plus) * (level - 1)
        end
        attrs[key] = current
        attrs[key .. '_set'] = true
        attrs[key .. '_plus'] = new_plus
        return true
    end)
    add('DzSetHeroPrimaryAttributeType', function(_, which_unit, attribute, keep_primary_bonus)
        local st = unit_state(which_unit)
        if not st then return false end
        local idx = hero_attr_index(attribute)
        if idx == nil then return false end
        local attrs = hero_attrs(st)
        attrs.primary = idx
        attrs.primary_keep_bonus = to_bool(keep_primary_bonus)
        return true
    end)

    ---------------------------------------------------------------------------
    -- 5. 物品栏（DZ 的背包界面管理接口）
    ---------------------------------------------------------------------------
    add('DzGetInventoryMaxSize', function()
        return num_int(inventory.max_size)
    end)
    add('DzStartManageInventory', function(_, max_size)
        inventory.max_size = math.max(0, num_int(max_size))
        inventory.managed = true
        return true
    end)
    add('DzSetInventoryHotkey', function(_, slot, hotkey)
        local idx = num_int(slot)
        inventory.hotkeys[idx] = to_str(hotkey)
        return true
    end)
    add('DzGetInventoryDropSlotOrderID', function(_, slot)
        local idx = num_int(slot)
        local mapped = inventory.drop_slot_order[idx]
        if mapped ~= nil then return num_int(mapped) end
        -- 默认按槽位号映射（本地没有真实物品拖放 order id）
        return idx
    end)
    add('DzGetInventoryUseSlotOrderID', function(_, slot)
        local idx = num_int(slot)
        local mapped = inventory.use_slot_order[idx]
        if mapped ~= nil then return num_int(mapped) end
        return idx
    end)

    ---------------------------------------------------------------------------
    -- 6. 命令队列（DzUnitOrders*）
    ---------------------------------------------------------------------------
    local function order_queue(st)
        st.orders = st.orders or {}
        return st.orders
    end

    local function orders_count_of(st)
        local n = #order_queue(st)
        if has_current_order(st) then n = n + 1 end
        return n
    end

    add('DzUnitOrdersCount', function(_, unit)
        local st = unit_state(unit)
        if not st then return 0 end
        return orders_count_of(st)
    end)
    add('DzUnitOrdersClear', function(_, unit, only_queued)
        local st = unit_state(unit)
        if not st then return end
        st.orders = {}
        if not to_bool(only_queued) then
            st.order = nil
            st.order_id = 0
            st.order_stopped = true
            st.order_clear_time = ctx.sched.now
        end
    end)
    add('DzUnitOrdersExec', function(_, unit)
        local st = unit_state(unit)
        if not st then return end
        st.orders_exec_count = num_int(st.orders_exec_count) + 1
        st.orders_exec_time = ctx.sched.now
        -- 没有当前命令时，把队首提到当前命令，模拟“执行队列”
        if not has_current_order(st) then
            local queue = order_queue(st)
            if #queue > 0 then
                local entry = table.remove(queue, 1)
                st.order = entry
                if type(entry) == 'table' then
                    st.order_id = num_int(entry.id or entry.order_id or entry.orderId)
                else
                    st.order_id = num_int(entry)
                end
            end
        end
    end)
    add('DzUnitOrdersForceStop', function(_, unit, clear_queue)
        local st = unit_state(unit)
        if not st then return end
        st.order = nil
        st.order_id = 0
        st.order_stopped = true
        st.order_stop_time = ctx.sched.now
        if to_bool(clear_queue) then
            st.orders = {}
        end
    end)
    add('DzUnitOrdersReverse', function(_, unit)
        local st = unit_state(unit)
        if not st then return end
        local queue = order_queue(st)
        local i, j = 1, #queue
        while i < j do
            queue[i], queue[j] = queue[j], queue[i]
            i = i + 1
            j = j - 1
        end
    end)

    ---------------------------------------------------------------------------
    -- 7. 单位控制 / 状态开关
    ---------------------------------------------------------------------------
    add('DzUnitSetCanSelect', function(_, which_unit, state)
        unit_bool_set(which_unit, 'selectable', 'selectable', state)
    end)
    add('DzUnitSetTargetable', function(_, which_unit, state)
        unit_bool_set(which_unit, 'targetable', 'targetable', state)
    end)
    add('DzUnitSetMoveType', function(_, which_unit, move_type)
        local st = unit_state(which_unit)
        if not st then return end
        local text = to_str(move_type)
        local bag = unit_bag(st)
        bag.move_type_name = text
        st.move_type = text
        local lower = text:lower()
        if lower == 'fly' or lower == 'flying' then
            st.flying = true
        elseif lower == 'foot' or lower == 'ground' or lower == 'walk' then
            st.flying = false
        end
    end)
    add('DzUnitSilence', function(_, which_unit, disable)
        unit_bool_set(which_unit, 'silenced', 'silenced', disable)
    end)
    add('DzUnitDisableAttack', function(_, which_unit, disable)
        unit_bool_set(which_unit, 'disable_attack', 'disable_attack', disable)
    end)
    add('DzUnitDisableInventory', function(_, which_unit, disable)
        unit_bool_set(which_unit, 'disable_inventory', 'disable_inventory', disable)
    end)
    add('DzUnitChangeAlpha', function(_, which_unit, alpha, force_update)
        local st = unit_state(which_unit)
        if not st then return end
        st.vertex_color = st.vertex_color or { 255, 255, 255, 255 }
        st.vertex_color[4] = num_int(alpha)
        local bag = unit_bag(st)
        bag.alpha = num_int(alpha)
        bag.force_update = to_bool(force_update)
    end)
    add('SetUnitGhostVisible', function(_, unit, make_walkthru, make_buildable)
        local st = unit_state(unit)
        if not st then return end
        local bag = unit_bag(st)
        st.ghost_visible = true
        bag.ghost_visible = true
        bag.ghost_walkthru = to_bool(make_walkthru)
        bag.ghost_buildable = to_bool(make_buildable)
        st.ghost_walkthru = to_bool(make_walkthru)
        st.ghost_buildable = to_bool(make_buildable)
    end)
    add('SetUnitWindWalk', function(_, unit, make_walkthru)
        local st = unit_state(unit)
        if not st then return end
        local bag = unit_bag(st)
        st.wind_walk = true
        bag.wind_walk = true
        bag.wind_walk_walkthru = to_bool(make_walkthru)
        st.wind_walk_walkthru = to_bool(make_walkthru)
    end)
    add('SetUnitWindWalkBlock', function(_, unit, make_block)
        local st = unit_state(unit)
        if not st then return end
        local v = to_bool(make_block)
        st.wind_walk_block = v
        unit_bag(st).wind_walk_block = v
    end)

    ---------------------------------------------------------------------------
    -- 8. 技能句柄 / 幻象 / 击杀
    ---------------------------------------------------------------------------
    local function ability_listed_on_unit(st, rec, id)
        if st.abilities and st.abilities[id] ~= nil then return true end
        if st.japi and st.japi.abilities and st.japi.abilities[id] ~= nil then return true end
        local slk = unit_slk(st)
        if slk then
            for _, field in ipairs({ 'abilList', 'heroAbilList' }) do
                local list_text = tostring(slk[field] or '')
                for token in list_text:gmatch('[^,%s]+') do
                    if to_id(token) == id then return true end
                end
            end
        end
        return false
    end

    -- 与 japi.lua 的 EXGetUnitAbility 共用 ability_cache，返回同构 ability handle。
    local function find_or_create_ability_handle(unit, rec, st, ability_id)
        local id = to_id(ability_id)
        local key = tostring(rec.id) .. ':' .. tostring(id)
        local cached = S.ability_cache[key]
        if cached ~= nil and handle:is_valid(cached) then
            local cached_st = ability_handle_state(cached)
            if cached_st then
                cached_st.level = ability_level_of(st, id)
                cached_st.owner_unit = unit
            end
            return cached, false
        end
        local h = handle:create('ability', {
            ability_id = id,
            level = ability_level_of(st, id),
            data = {},
            states = {},
            fields = {},
            owner_kind = 'unit',
            owner_id = rec.id,
            owner_unit = unit,
        })
        S.ability_cache[key] = h
        local bag = unit_bag(st)
        bag.abilities = bag.abilities or {}
        bag.abilities[id] = h
        bag.ability_order = bag.ability_order or {}
        bag.ability_order[#bag.ability_order + 1] = h
        return h, true
    end

    add('DzUnitFindAbility', function(_, which_unit, abilcode)
        local st, rec = unit_state(which_unit)
        if not st then return nil end
        local id = to_id(abilcode)
        local key = tostring(rec.id) .. ':' .. tostring(id)
        local cached = S.ability_cache[key]
        local exists = (cached ~= nil and handle:is_valid(cached)) or ability_listed_on_unit(st, rec, id)
        if not exists then return nil end
        local h = find_or_create_ability_handle(which_unit, rec, st, id)
        return h
    end)

    add('DzUnitCreateIllusion', function(_, p, unit_id, x, y, face)
        if p == nil then return nil end
        local unit = ctx:create_unit(p, to_id(unit_id), num_real(x), num_real(y), num_real(face))
        local st = ctx:unit_state(unit)
        if st then
            st.illusion = true
            st.is_illusion = true
            local bag = unit_bag(st)
            bag.illusion = true
            bag.created_by = 'DzUnitCreateIllusion'
        end
        return unit
    end)
    add('DzUnitCreateIllusionFromUnit', function(_, source_unit)
        local st, rec = unit_state(source_unit)
        if not st then return nil end
        local unit = ctx:create_unit(st.owner, st.type_id, st.x, st.y, st.facing)
        local nst = ctx:unit_state(unit)
        if nst then
            nst.hp = st.hp
            nst.max_hp = st.max_hp
            nst.mana = st.mana
            nst.max_mana = st.max_mana
            nst.hero = st.hero
            nst.level = st.level
            nst.name = st.name
            nst.illusion = true
            nst.is_illusion = true
            local bag = unit_bag(nst)
            bag.illusion = true
            bag.created_by = 'DzUnitCreateIllusionFromUnit'
            bag.illusion_source = source_unit
        end
        return unit
    end)

    add('DzUnitCanPlaceAround', function(_, obj, x, y)
        local st, rec = any_state(obj)
        if not st or rec.destroyed then return false end
        if rec.type ~= 'unit' and rec.type ~= 'item' and rec.type ~= 'destructable' then
            return false
        end
        -- 没有寻路/碰撞网格：合法 widget + 有限坐标即视为可以放置
        return x == nil or tonumber(x) ~= nil
    end)

    add('DzKillUnit', function(_, which_unit, killer)
        local st, rec = unit_state(which_unit)
        if not st then
            -- db 注解声明 8 个 boolean 返回值；无效目标全部 false
            return false, false, false, false, false, false, false, false
        end
        local was_alive = st.alive ~= false
        local info = ctx:unit_type_info(st.type_id or 0)
        local is_hero = st.hero == true or info.hero == true
        local is_building = info.building == true or info.structure == true
        local is_illusion = (st.japi and st.japi.illusion == true) or st.illusion == true
        local has_owner = st.owner ~= nil
        local killer_st, killer_rec = any_state(killer)
        local killer_valid = killer_st ~= nil and killer_rec.type == 'unit'
        local death_fired = false
        if was_alive then
            ctx:fire_unit_death(which_unit, killer_valid and killer or nil,
                killer_valid and killer or nil)
            death_fired = true
        end
        -- 返回（db 声明 8 个 boolean）：是否成功击杀 / 击杀前存活 / 英雄 / 建筑 /
        -- 幻象 / 有主人 / 击杀者有效 / 已派发死亡。无效句柄全 false。
        return was_alive, was_alive, is_hero, is_building, is_illusion, has_owner,
            killer_valid, death_fired
    end)

    -- 纯平台内存/事件补丁：本地无 C 层泄漏，记录调用即可
    add('DzFixUnitEventMemoryLeak', function()
        S.unit_event_memory_leak_fixed = (S.unit_event_memory_leak_fixed or 0) + 1
    end)

    add('SetHeroLevels', function(_, callback)
        S.hero_levels_callback = callback
        S.hero_levels_set = callback ~= nil
    end)

    ---------------------------------------------------------------------------
    -- 9. 通用对象字段 Set*Field*（unit / ability / buff）
    --
    -- id 是对象类型 id（FourCC / integer）；fieldId 是平台字段编号。值存进
    -- S.*Fields 表，同时镜像进 japi.lua 的 *_type_data 袋，EXGet* 能读到。
    ---------------------------------------------------------------------------
    local function field_bag(store, id)
        local bag = store[id]
        if not bag then
            bag = { ints = {}, reals = {}, strs = {} }
            store[id] = bag
        end
        return bag
    end

    add('SetUnitFieldInteger', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.unitFields, key).ints[fid] = num_int(value)
        slk_type_bag(S.unit_type_data, key).ints[fid] = num_int(value)
        return true
    end)
    add('SetUnitFieldReal', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.unitFields, key).reals[fid] = num_real(value)
        slk_type_bag(S.unit_type_data, key).reals[fid] = num_real(value)
        return true
    end)
    add('SetUnitFieldString', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.unitFields, key).strs[fid] = to_str(value)
        slk_type_bag(S.unit_type_data, key).strs[fid] = to_str(value)
        return true
    end)

    add('SetAbilityFieldInteger', function(_, id, field_id, level, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        local lv = math.max(1, num_int(level))
        S.abilityFields[key] = S.abilityFields[key] or {}
        local by_field = S.abilityFields[key]
        by_field[fid] = by_field[fid] or {}
        by_field[fid][lv] = num_int(value)
        slk_type_bag(S.ability_type_data, key).ints[fid] = num_int(value)
        return true
    end)
    add('SetAbilityFieldReal', function(_, id, field_id, level, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        local lv = math.max(1, num_int(level))
        S.abilityFields[key] = S.abilityFields[key] or {}
        local by_field = S.abilityFields[key]
        by_field[fid] = by_field[fid] or {}
        by_field[fid][lv] = num_real(value)
        slk_type_bag(S.ability_type_data, key).reals[fid] = num_real(value)
        return true
    end)
    add('SetAbilityFieldString', function(_, id, field_id, level, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        local lv = math.max(1, num_int(level))
        S.abilityFields[key] = S.abilityFields[key] or {}
        local by_field = S.abilityFields[key]
        by_field[fid] = by_field[fid] or {}
        by_field[fid][lv] = to_str(value)
        local bag = slk_type_bag(S.ability_type_data, key)
        bag.strs[fid] = to_str(value)
        bag.arrays[lv] = bag.arrays[lv] or {}
        bag.arrays[lv][fid] = to_str(value)
        return true
    end)

    add('SetBuffFieldInteger', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.buffFields, key).ints[fid] = num_int(value)
        slk_type_bag(S.buff_data, key).ints[fid] = num_int(value)
        return true
    end)
    add('SetBuffFieldReal', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.buffFields, key).reals[fid] = num_real(value)
        slk_type_bag(S.buff_data, key).reals[fid] = num_real(value)
        return true
    end)
    add('SetBuffFieldString', function(_, id, field_id, value)
        local key = to_id(id)
        local fid = num_int(field_id)
        field_bag(S.buffFields, key).strs[fid] = to_str(value)
        slk_type_bag(S.buff_data, key).strs[fid] = to_str(value)
        return true
    end)

    ---------------------------------------------------------------------------
    -- 10. 双写法：DzXxx <-> Xxx 短别名（不覆盖已有实现）
    ---------------------------------------------------------------------------
    local module = api.modules['jass.japi']
    local names = {}
    for name in pairs(impls) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        local fn = impls[name]
        local short = name:match('^Dz(.+)$')
        if short and db_functions[short] and module[short] ~= nil
            and impls[short] == nil and api:impl_of('jass.japi', short) == nil then
            impls[short] = fn
        end
        local long = 'Dz' .. name
        if long ~= name and db_functions[long] and module[long] ~= nil
            and impls[long] == nil and api:impl_of('jass.japi', long) == nil then
            impls[long] = fn
        end
    end

    local count = 0
    for _ in pairs(impls) do count = count + 1 end
    S.unit_ext_impl_count = count
    S.unit_ext_installed = true

    api:impls_table('jass.japi', impls)
    return impls
end

return R
