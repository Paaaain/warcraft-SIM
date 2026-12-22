-- sim/modules/slk.lua — jass.slk 的 INI（w3x2lni LNI）对象数据
--
-- 与 YDWE 的 jass.slk 原理一致：基础数据不再读取 *.slk，而是读取 data/lni/Custom
-- 下的 unit.ini / item.ini / ability.ini / buff.ini / upgrade.ini /
-- destructable.ini / doodad.ini / misc.ini；随后可叠加 --slk 指向的 LNI 目录，
-- 最后叠加 --map 指向的地图 table/*.ini（地图优先）。原 *.slk 文件完全不参与运行时。
--
-- 基础记录保留 data/lni 的原始字段名（通常为小写，技能等级等数组保持为 Lua 数组），
-- 同时提供旧 SLK 大小写访问兼容（例如 rec.HP 读取 rec.hp、rec.Cool1 读取 rec.cool[1]）。
local U = require 'sim.util'
local LNI = require 'sim.modules.lni_objects'

local M = {}

local GROUP_ORDER = { 'unit', 'item', 'ability', 'buff', 'upgrade', 'destructable', 'doodad' }
local OBJECT_FILES = LNI.OBJECT_FILES
local BASE_CACHE = {}
local LEGACY_ID_FIELDS = {
    unit = { 'unitBalanceID', 'unitUIID', 'unitWeapID', 'unitAbilID', 'unitID' },
    ability = { 'alias' },
    item = { 'itemID' },
    buff = { 'alias' },
    upgrade = { 'upgradeid' },
    destructable = { 'DestructableID' },
    doodad = { 'doodID' },
}

local function fourcc(s)
    if type(s) ~= 'string' or #s ~= 4 then return nil end
    local a, b, c, d = s:byte(1, 4)
    local v = ((a * 256 + b) * 256 + c) * 256 + d
    if v > 0x7FFFFFFF then v = v - 0x100000000 end
    return v
end

local function text_of_fourcc(n)
    local ok, s = pcall(string.pack, '>i4', n)
    if not ok or #s ~= 4 then return nil end
    return s
end

local function deep_copy(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = deep_copy(v) end
    return out
end

--- 旧代码/测试仍可能用 SLK 的大小写字段名；数据本体始终保留 LNI 的小写原始键。
local record_mt = {
    __index = function(rec, key)
        if type(key) ~= 'string' then return nil end
        local lower = key:lower()
        local value = rawget(rec, lower)
        if value ~= nil then return value end
        -- skill/upgrade 的数组字段：Cool1 -> rec.cool[1]，DataA2 -> rec.dataa[2]。
        local base, index = lower:match '^(.-)(%d+)$'
        if base and base ~= '' then
            local array = rawget(rec, base)
            if type(array) == 'table' then return array[tonumber(index)] end
            -- LNI 的标量等级覆盖（如 Cool = 1.5）等同于旧 SLK 的第一级 Cool1。
            if array ~= nil and tonumber(index) == 1 then return array end
        end
        return nil
    end,
}

local function new_auto_record(key)
    -- 技能记录至少要有 Order（部分框架把它作为 play_skills 的键）
    return { Order = key, __auto = true }
end

local function wrap_object_table(raw)
    return setmetatable(raw, {
        __index = function(t, key)
            if type(key) == 'string' then
                local n = fourcc(key)
                if n ~= nil then
                    local found = rawget(t, n)
                    if found ~= nil then return found end
                end
            end
            local rec = new_auto_record(key)
            rawset(t, key, rec)
            return rec
        end,
        __metatable = false,
    })
end

--- misc 也保留 LNI 的小写键；旧代码的驼峰名（DefenseArmor / InfoPanel）通过大小写不敏感读取。
local function wrap_misc(tbl)
    setmetatable(tbl, {
        __index = function(t, key)
            if type(key) == 'string' then
                local value = rawget(t, key:lower())
                if value ~= nil then return value end
                if key == 'Info' then
                    local info = rawget(t, 'InfoPanel')
                    if info ~= nil then rawset(t, 'Info', info); return info end
                end
                -- 旧 SLK misc 的宽松嵌套占位：未知 section/key 返回空表而不是 nil。
                local child = wrap_misc({})
                rawset(t, key, child)
                return child
            end
        end,
    })
    return tbl
end

local function resolve_lni_dir(path)
    if not path or path == '' then return nil end
    local dir = U.normpath(path):gsub('^%./', '')
    if U.file_exists(U.joinpath(dir, 'unit.ini')) then return dir end
    for _, name in ipairs { 'Custom', 'Melee' } do
        local sub = U.joinpath(dir, name)
        if U.file_exists(U.joinpath(sub, 'unit.ini')) then return sub end
    end
    return nil
end

local function parse_ini_cached(ctx, path)
    local cached = BASE_CACHE[path]
    if cached then return cached.root end
    local text, read_err = U.readfile(path)
    if not text then return nil, read_err end
    if type(ctx.lni_parse) ~= 'function' then return nil, 'LNI 解析器尚未初始化' end
    local root, parse_err = ctx.lni_parse(text, path)
    if type(root) ~= 'table' then
        return nil, parse_err and tostring(parse_err) or '解析结果不是 table'
    end
    BASE_CACHE[path] = { root = root }
    return root
end

--- 基础单位从 LNI 的 hp/manan/dice1/sides1/dmgplus1 派生旧 SLK 的 realhp/realm/avgdmg1 等列。
local function prepare_base_unit(rec)
    local changed = {}
    for _, name in ipairs { 'hp', 'manan', 'dice1', 'sides1', 'dmgplus1' } do
        if rawget(rec, name) ~= nil then changed[name] = true end
    end
    LNI.sync_unit_derived(rec, changed, LNI.ci_map(rec))
end

local function load_base_group(ctx, base_dir, group)
    local path = U.joinpath(base_dir, OBJECT_FILES[group])
    local root, err = parse_ini_cached(ctx, path)
    if not root then return nil, err, path end
    local raw = {}
    for id, body in pairs(root) do
        if type(id) == 'string' and id:sub(1, 1) ~= '_' and type(body) == 'table' then
            local rec = deep_copy(body)
            setmetatable(rec, record_mt)
            -- LNI 基础记录用 _id/_code 表示 ID；补齐旧 SLK 的 ID 列供地图新对象继承时更新。
            for _, field in ipairs(LEGACY_ID_FIELDS[group] or {}) do
                if rawget(rec, field) == nil then rec[field] = id end
            end
            if (group == 'ability' or group == 'buff') and rawget(rec, 'code') == nil then
                rec.code = rec._code or id
            end
            if group == 'unit' then prepare_base_unit(rec) end
            raw[fourcc(id) or id] = rec
        end
    end
    return raw, nil, path
end

local function misc_copy_value(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for i = 1, #value do out[i] = tostring(value[i]) end
    return table.concat(out, ',')
end

local function load_misc_base(ctx, base_dir)
    local path = U.joinpath(base_dir, 'misc.ini')
    local root, err = parse_ini_cached(ctx, path)
    local misc = wrap_misc({})
    if not root then return misc, err, path end
    for section, body in pairs(root) do
        if type(section) == 'string' and section:sub(1, 1) ~= '_' and type(body) == 'table' then
            local target = wrap_misc({})
            for key, value in pairs(body) do
                if type(key) == 'string' and key:sub(1, 1) ~= '_' then
                    target[key] = misc_copy_value(value)
                end
            end
            misc[section] = target
        end
    end
    local info_panel = rawget(misc, 'InfoPanel')
    if info_panel ~= nil and rawget(misc, 'Info') == nil then rawset(misc, 'Info', info_panel) end
    return misc, nil, path
end

local function count_known(tbl)
    local n = 0
    for _, value in pairs(tbl) do
        if type(value) == 'table' and not value.__auto then n = n + 1 end
    end
    return n
end

local RACE_MAP = { human = 1, orc = 2, undead = 3, nightelf = 4, neutral = 5, creep = 6 }

local function is_hero_id(id_text)
    return type(id_text) == 'string' and #id_text >= 1 and id_text:match '^[A-Z]' ~= nil
end

local function register_unit_types(ctx, by_id)
    local count = 0
    local function num(value, default)
        local n = tonumber(value)
        if n == nil then return default end
        return n
    end
    for id_text, rec in pairs(by_id) do
        local weapon_on = num(rec.weapsOn)
        local dice = num(rec.dice1, 0)
        local sides = num(rec.sides1, 0)
        local bonus = num(rec.dmgplus1, 0)
        local avg = num(rec.avgdmg1, dice * (sides + 1) / 2 + bonus)
        local dmin = num(rec.mindmg1, dice + bonus)
        local dmax = num(rec.maxdmg1, dice * sides + bonus)
        if weapon_on == nil then weapon_on = (avg > 0) and 1 or 0 end
        local max_hp = num(rec.realHP, num(rec.HP, 100))
        local max_mana = num(rec.realM, num(rec.manaN, 0))
        local is_building = num(rec.isbldg, 0) == 1
        local meta = {
            name = rec.name or rec.Name or '',
            -- LNI 的 name 是本地化显示名；旧内部英文名仍用于建筑/商店类型判定。
            internal_name = rec._name or rec.name or '',
            hero = is_hero_id(id_text),
            level = num(rec.level, 1),
            hp = max_hp,
            max_hp = max_hp,
            mana = max_mana,
            max_mana = max_mana,
            regen_hp = num(rec.regenHP, 0),
            regen_mana = num(rec.regenMana, 0),
            armor = num(rec.def, 0),
            armor_type = rec.defType or 'normal',
            attack = avg,
            attack_min = dmin,
            attack_max = dmax,
            attack_avg = avg,
            attack_cooldown = num(rec.cool1, 1.0),
            attack_range = num(rec.rangeN1, 90),
            acquisition_range = num(rec.acquire, 500),
            attack_type = rec.atkType1 or 'normal',
            weapon_type = rec.weapTp1 or 'normal',
            weapons_on = weapon_on,
            has_attack = weapon_on ~= 0 and dmax > 0,
            damage_dice = num(rec.dice1, 1),
            damage_sides = num(rec.sides1, 0),
            damage_bonus = num(rec.dmgplus1, 0),
            move_speed = num(rec.spd, 270),
            collision_size = num(rec.collision, 0),
            building = is_building,
            structure = is_building,
            race = RACE_MAP[tostring(rec.race or ''):lower()],
            food_used = num(rec.fused, 0),
            food_made = num(rec.fmade, 0),
            gold_cost = num(rec.goldcost, 0),
            lumber_cost = num(rec.lumbercost, 0),
            point_value = num(rec.points, 0),
            sight = num(rec.sight, 0),
            night_sight = num(rec.nsight, 0),
        }
        ctx:register_unit_type(fourcc(id_text) or id_text, meta)
        count = count + 1
    end
    return count
end

--- 创建 jass.slk：基础数据来自 data/lni/Custom（或 cfg.lni_data_dir），
--- 可叠加 --slk 指向的 INI 目录，最后叠加 --map 的地图 LNI table/*.ini。
function M.new(ctx)
    local slk = {}
    local files, load_errors = {}, {}
    local default_base = U.joinpath(ctx.simRoot or '.', 'data/lni/Custom')
    local base_dir = default_base
    local requested_base = ctx.cfg and (ctx.cfg.lni_data_dir or ctx.cfg.lni_base_dir) or ''
    if requested_base ~= '' then
        local resolved = resolve_lni_dir(requested_base)
        if resolved then base_dir = resolved end
    end

    for _, group in ipairs(GROUP_ORDER) do
        local raw, err, path = load_base_group(ctx, base_dir, group)
        if raw then
            slk[group] = wrap_object_table(raw)
            files[#files + 1] = path
        else
            local msg = ('[lni] 读取基础物编失败 %s: %s'):format(path, tostring(err))
            load_errors[#load_errors + 1] = msg
            ctx.errors:capture('load', msg, { origin = '加载基础 LNI 物编' })
            ctx:log('error', msg)
            slk[group] = wrap_object_table({})
        end
    end
    local misc, misc_err, misc_path = load_misc_base(ctx, base_dir)
    if misc_err then
        local msg = ('[lni] 读取基础 misc.ini 失败 %s: %s'):format(misc_path, tostring(misc_err))
        load_errors[#load_errors + 1] = msg
        ctx.errors:capture('load', msg, { origin = '加载基础 LNI 物编' })
        ctx:log('error', msg)
    else
        files[#files + 1] = misc_path
    end
    slk.misc = misc
    -- 兼容旧 SLK 的别名。
    slk.miscsData = misc

    local dirs = { base_dir }
    local override_info
    local slk_dir = ctx.cfg and ctx.cfg.slk_dir or ''
    if slk_dir ~= '' then
        local override_dir = resolve_lni_dir(slk_dir)
        if override_dir then
            dirs[#dirs + 1] = override_dir
            local ok, result = pcall(LNI.apply, ctx, slk, override_dir)
            if ok then
                override_info = result
            else
                local msg = '[lni] slk_dir 叠加异常: ' .. tostring(result)
                load_errors[#load_errors + 1] = msg
                ctx.errors:capture('load', msg, { origin = '加载 LNI 覆盖物编' })
                ctx:log('error', msg)
                override_info = { files = {}, groups = {}, errors = { msg } }
            end
            for _, path in ipairs(override_info.files or {}) do files[#files + 1] = path end
        else
            local msg = ('[lni] --slk 目录中没有 unit.ini 等 INI 物编：%s'):format(tostring(slk_dir))
            load_errors[#load_errors + 1] = msg
            ctx.errors:capture('load', msg, { origin = '加载 LNI 覆盖物编' })
            ctx:log('error', msg)
        end
    end

    local lni_info
    local map_dir = ctx.cfg and ctx.cfg.map_dir or ''
    if map_dir ~= '' then
        local has_map_script = require('sim.modules.globals').find_map_source(map_dir) ~= nil
        local found_table = LNI.locate_table(map_dir) ~= nil
        if not found_table and has_map_script then
            -- --map 只提供 war3map.j 时没有 LNI table/*.ini 是正常情况。
            lni_info = { map_dir = map_dir, files = {}, groups = {}, errors = {}, skipped = true }
        else
            local ok, result = pcall(LNI.apply, ctx, slk, map_dir)
            if ok then
                lni_info = result
            else
                local msg = '[lni] 地图物编叠加异常: ' .. tostring(result)
                load_errors[#load_errors + 1] = msg
                ctx.errors:capture('load', msg, { origin = '加载地图 LNI 物编' })
                ctx:log('error', msg)
                lni_info = { map_dir = map_dir, files = {}, groups = {}, errors = { msg } }
            end
        end
        for _, path in ipairs(lni_info.files or {}) do files[#files + 1] = path end
    end

    local counts = {}
    for _, group in ipairs(GROUP_ORDER) do counts[group] = count_known(slk[group]) end

    local unit_by_id = {}
    for key, rec in pairs(slk.unit) do
        if type(rec) == 'table' and not rec.__auto then
            local id = rec._id
            if not id then id = type(key) == 'number' and text_of_fourcc(key) or tostring(key) end
            if id then unit_by_id[id] = rec end
        end
    end
    counts.units = register_unit_types(ctx, unit_by_id)

    ctx.slk = slk
    ctx.slk_info = {
        backend = 'lni',
        base_dir = base_dir,
        dirs = dirs,
        files = files,
        counts = counts,
        slk_override = override_info,
        lni = lni_info,
        errors = load_errors,
        unit_balance = counts.units,
    }
    return slk
end

M.fourcc = fourcc
M.text_of_fourcc = text_of_fourcc
M.GROUP_ORDER = GROUP_ORDER
M.resolve_lni_dir = resolve_lni_dir

return M
