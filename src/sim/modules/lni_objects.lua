-- sim/modules/lni_objects.lua — w3x2lni LNI 模式物编 table/*.ini 叠加
--
-- w3x2lni 的 LNI 模式把地图自定义物编写成「只含差异」的 table/*.ini：
--   table/unit.ini / ability.ini / item.ini / buff.ini / upgrade.ini /
--   destructable.ini / doodad.ini / misc.ini
-- 每个 [ID] 段用 `_parent = "基础ID"` 表示继承/修改哪个默认对象；同 ID 的段是修改自身，
-- 新 ID 是复制父对象后覆盖字段。这里把这些表叠加到已加载的 1.27a 默认 SLK 基本库上，
-- 让 `jass.slk`、`CreateUnit` 和 `sim.combat` 看到地图实际物编。
--
-- 映射规则：
--   * 字段名优先按当前记录做大小写不敏感匹配（如 LNI 的 Name → unitui 的 name；
--     Ubertip → unit 的 uberTip）；
--   * 技能的等级数组（Cool / Cost / DataA / targs ...）展开成 SLK 的 Cool1/Cool2...
--   * Name / Tip / Ubertip 等 profile 字段：标量写 name/tip/ubertip；数组取首级写 name，
--     原数组放 name_levels / tip_levels / ubertip_levels；
--   * 单位 HP↔realHP、manaN↔realM 同步，dice1/sides1/dmgplus1 变化时重算
--     mindmg1/maxdmg1/avgdmg1，保证战斗模拟读到 LNI 覆盖后的数值；
--   * 其余字段原名保留，方便读取 Add/Art/EditorSuffix 等 profile 字段。
local U = require 'sim.util'

local M = {}

local GROUP_ORDER = { 'unit', 'ability', 'item', 'buff', 'upgrade', 'destructable', 'doodad' }
local OBJECT_FILES = {
    unit = 'unit.ini',
    ability = 'ability.ini',
    item = 'item.ini',
    buff = 'buff.ini',
    upgrade = 'upgrade.ini',
    destructable = 'destructable.ini',
    doodad = 'doodad.ini',
}
local MISC_FILE = 'misc.ini'

-- 新对象复制父对象记录后，把记录里的主键列改成新 ID（ability 的 code 保留父技能代码）。
local ID_FIELDS = {
    unit = { 'unitBalanceID', 'unitUIID', 'unitWeapID', 'unitAbilID', 'unitID' },
    ability = { 'alias' },
    item = { 'itemID' },
    buff = { 'alias' },
    upgrade = { 'upgradeid' },
    destructable = { 'DestructableID' },
    doodad = { 'doodID' },
}

-- 技能表里常见的等级后缀列前缀（值可能有 1..4 级）。即使某条基础记录恰好缺少对应列，
-- 也按 SLK 命名规则展开。
local ABILITY_LEVEL_PREFIXES = {}
for _, name in ipairs({
    'Area', 'BuffID', 'Cast', 'Cool', 'Cost', 'Dur', 'EfctID', 'HeroDur', 'Rng',
    'targs', 'UnitID',
    'DataA', 'DataB', 'DataC', 'DataD', 'DataE', 'DataF', 'DataG', 'DataH', 'DataI',
}) do
    ABILITY_LEVEL_PREFIXES[name:lower()] = true
end

local function fourcc(s)
    if type(s) ~= 'string' or #s ~= 4 then return nil end
    local a, b, c, d = s:byte(1, 4)
    local v = ((a * 256 + b) * 256 + c) * 256 + d
    if v > 0x7FFFFFFF then v = v - 0x100000000 end
    return v
end

local function count_known(tbl)
    local n = 0
    for _, v in pairs(tbl) do
        if type(v) == 'table' and not v.__auto then n = n + 1 end
    end
    return n
end

local function copy_record(rec)
    local copy = {}
    for k, v in pairs(rec) do
        if k ~= '_sources' then copy[k] = v end
    end
    local mt = getmetatable(rec)
    if type(mt) == 'table' then setmetatable(copy, mt) end
    return copy
end

local function ci_map(rec)
    local map = {}
    for k in pairs(rec) do
        if type(k) == 'string' then map[k:lower()] = k end
    end
    return map
end

local function table_max_index(v)
    local n = 0
    for k in pairs(v) do
        if type(k) == 'number' and k > n then n = k end
    end
    return n
end

local function profile_alias(group, key)
    local lk = key:lower()
    if lk == 'name' then return 'name' end
    if lk == 'propernames' then return 'propernames' end
    if lk == 'hotkey' then return 'hotkey' end
    if lk == 'tip' then return 'tip' end
    if lk == 'ubertip' then return group == 'unit' and 'uberTip' or 'ubertip' end
    if lk == 'description' then return 'description' end
    if lk == 'editorname' then return 'editorName' end
    if lk == 'art' then return 'art' end
    return nil
end

--- 把一段 LNI 对象字段写入 rec，返回 (changed, key_ci)。changed 的 key 均为小写。
local function apply_fields(group, rec, fields, path, ctx)
    local key_ci = ci_map(rec)
    local changed = {}
    local level_prefixes = {}
    for k in pairs(rec) do
        if type(k) == 'string' then
            local prefix = k:match '^(.-)%d+$'
            if prefix and prefix ~= '' then level_prefixes[prefix:lower()] = true end
        end
    end
    if group == 'ability' then
        for k in pairs(ABILITY_LEVEL_PREFIXES) do level_prefixes[k] = true end
    end

    local function set_key(key, value)
        rec[key] = value
        key_ci[key:lower()] = key
        changed[key:lower()] = true
    end

    local keys = {}
    for k in pairs(fields) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)

    for _, raw_key in ipairs(keys) do
        if type(raw_key) == 'string' and raw_key:sub(1, 1) ~= '_' then
            local value = fields[raw_key]
            local lk = raw_key:lower()
            local direct = key_ci[lk]
            if direct then
                set_key(direct, value)
            elseif level_prefixes[lk] then
                if type(value) == 'table' then
                    local n = table_max_index(value)
                    for i = 1, n do
                        if value[i] ~= nil then
                            set_key(key_ci[lk .. i] or (raw_key .. i), value[i])
                        end
                    end
                else
                    set_key(key_ci[lk .. '1'] or (raw_key .. '1'), value)
                end
            else
                local alias = profile_alias(group, raw_key)
                if type(value) == 'table' then
                    if alias then
                        if value[1] ~= nil then set_key(alias, value[1]) end
                        set_key(alias .. '_levels', value)
                    else
                        set_key(raw_key, value)
                    end
                elseif alias then
                    set_key(alias, value)
                else
                    set_key(raw_key, value)
                end
            end
        end
    end
    return changed, key_ci
end

--- 单位派生列同步：LNI 只写 HP/dmgplus1 等原始字段，SLK 里还有 realHP / avgdmg1 等。
local function sync_unit_derived(rec, changed, key_ci)
    local function get(name)
        return rec[key_ci[name] or name]
    end
    local function set(name, value)
        local actual = key_ci[name] or name
        rec[actual] = value
        key_ci[name] = actual
    end

    if changed.hp and not changed.realhp then
        set('realhp', get('hp'))
    elseif changed.realhp and not changed.hp then
        set('hp', get('realhp'))
    end
    if changed.manan and not changed.realm then
        set('realm', get('manan'))
    elseif changed.realm and not changed.manan then
        set('manan', get('realm'))
    end

    if (changed.dice1 or changed.sides1 or changed.dmgplus1)
        and not (changed.mindmg1 or changed.maxdmg1 or changed.avgdmg1) then
        local dice = tonumber(get('dice1')) or 0
        local sides = tonumber(get('sides1')) or 0
        local plus = tonumber(get('dmgplus1')) or 0
        set('mindmg1', dice + plus)
        set('maxdmg1', dice * sides + plus)
        set('avgdmg1', dice * (sides + 1) / 2 + plus)
    end
end

local function apply_object_group(ctx, slk, group, root, path, info)
    local tbl = slk[group]
    local sections, ids = {}, {}
    for id, body in pairs(root) do
        if type(id) == 'string' and type(body) == 'table' then
            sections[id] = body
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)

    local resolved, visiting = {}, {}
    local modified, created = 0, 0

    local function get_base(id)
        local rec = rawget(tbl, fourcc(id) or id)
        if rec and rec.__auto then return nil end
        return rec
    end

    local function put_record(id, rec)
        rec._id = id
        rawset(tbl, fourcc(id) or id, rec)
    end

    local resolve
    resolve = function(id)
        if resolved[id] ~= nil then return resolved[id] end
        local section = sections[id]
        if not section then
            local base = get_base(id)
            if base then resolved[id] = base end
            return base
        end
        if visiting[id] then
            local msg = ('[lni] %s: 对象 %s 的 _parent 出现循环'):format(path, id)
            info.errors[#info.errors + 1] = msg
            ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
            ctx:log('error', msg)
            return nil
        end
        visiting[id] = true
        local parent = section._parent
        if parent == nil then parent = id end
        parent = tostring(parent)
        local existed = get_base(id) ~= nil
        local rec
        if parent == id then
            rec = get_base(id) or {}
        else
            local base = resolve(parent)
            if not base then
                local msg = ('[lni] %s: 对象 %s 的 _parent=%q 不存在，按空对象继续'):format(
                    path, id, parent)
                info.errors[#info.errors + 1] = msg
                ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
                ctx:log('error', msg)
                base = {}
            end
            rec = copy_record(base)
            rec._id = id
            for _, field in ipairs(ID_FIELDS[group] or {}) do
                if rec[field] ~= nil then rec[field] = id end
            end
        end

        local changed, key_ci = apply_fields(group, rec, section, path, ctx)
        if group == 'unit' then sync_unit_derived(rec, changed, key_ci) end
        rec._parent = parent
        rec._id = id
        if existed then
            modified = modified + 1
        else
            created = created + 1
        end
        put_record(id, rec)
        visiting[id] = nil
        resolved[id] = rec
        return rec
    end

    for _, id in ipairs(ids) do resolve(id) end
    info.groups[group] = {
        modified = modified,
        created = created,
        total = count_known(tbl),
    }
end

local function misc_value(value)
    if type(value) == 'table' then
        local out, n = {}, table_max_index(value)
        for i = 1, n do out[i] = tostring(value[i]) end
        return table.concat(out, ',')
    end
    return value
end

local function apply_misc(ctx, misc, root, path, info)
    local modified = 0
    for section, body in pairs(root) do
        if type(section) == 'string' and type(body) == 'table' then
            local sub = misc[section] -- 未知 section 由 misc 的宽松表自动创建
            local key_ci = ci_map(sub)
            for key, value in pairs(body) do
                if type(key) == 'string' and key:sub(1, 1) ~= '_' then
                    local value2 = misc_value(value)
                    local target = key_ci[key:lower()]
                    if target then
                        sub[target] = value2
                    else
                        sub[key] = value2
                        key_ci[key:lower()] = key
                    end
                    modified = modified + 1
                end
            end
        end
    end
    info.misc = { modified = modified }
end

local function try_table_dir(dir)
    local found, files = {}, {}
    for _, group in ipairs(GROUP_ORDER) do
        local path = U.joinpath(dir, OBJECT_FILES[group])
        local text = U.readfile(path)
        if text then
            found[group] = { path = path, text = text }
            files[#files + 1] = path
        end
    end
    local misc_path = U.joinpath(dir, MISC_FILE)
    local misc_text = U.readfile(misc_path)
    if misc_text then
        found.misc = { path = misc_path, text = misc_text }
        files[#files + 1] = misc_path
    end
    return (#files > 0) and found or nil, files, dir
end

local function locate_table(map_dir)
    local dir = U.normpath(map_dir)
    local candidates = {
        U.joinpath(dir, 'table'),
        dir,
        U.joinpath(U.dirname(dir), 'table'),
    }
    local tried, seen = {}, {}
    for _, candidate in ipairs(candidates) do
        local norm = U.normpath(candidate)
        if not seen[norm] then
            seen[norm] = true
            tried[#tried + 1] = norm
            local found, files = try_table_dir(norm)
            if found then return found, files, norm, tried end
        end
    end
    return nil, {}, nil, tried
end

--- 把 w3x2lni LNI 模式的 map 物编叠加到 slk（默认 SLK 基本库已经加载）。
--- @param map_dir string 项目目录（含 table/）、table 目录本身，或 project/map 这类 map 子目录
--- @return table info  { map_dir, table_dir, files, groups, misc, errors, backend }
function M.apply(ctx, slk, map_dir)
    local info = {
        map_dir = map_dir,
        backend = ctx.lni_backend,
        files = {},
        groups = {},
        errors = {},
    }
    local found, files, table_dir, tried = locate_table(map_dir)
    if not found then
        local msg = ('[lni] 未找到物编 table/*.ini：%s（尝试过 %s）'):format(
            tostring(map_dir), table.concat(tried, ', '))
        info.errors[#info.errors + 1] = msg
        ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
        ctx:log('error', msg)
        return info
    end
    info.table_dir = table_dir
    info.files = files

    local parser = ctx.lni_parse
    if type(parser) ~= 'function' then
        local msg = '[lni] LNI 解析器尚未初始化，无法读取 table/*.ini'
        info.errors[#info.errors + 1] = msg
        ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
        ctx:log('error', msg)
        return info
    end

    for _, group in ipairs(GROUP_ORDER) do
        local entry = found[group]
        if entry then
            local ok, root = pcall(parser, entry.text, entry.path)
            if not ok or type(root) ~= 'table' then
                local msg = ('[lni] 解析失败 %s: %s'):format(
                    entry.path, tostring(root))
                info.errors[#info.errors + 1] = msg
                ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
                ctx:log('error', msg)
            else
                local ok2, err2 = pcall(apply_object_group, ctx, slk, group, root,
                    entry.path, info)
                if not ok2 then
                    local msg = ('[lni] 叠加失败 %s: %s'):format(
                        entry.path, tostring(err2))
                    info.errors[#info.errors + 1] = msg
                    ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
                    ctx:log('error', msg)
                end
            end
        end
    end

    if found.misc then
        local entry = found.misc
        local ok, root = pcall(parser, entry.text, entry.path)
        if not ok or type(root) ~= 'table' then
            local msg = ('[lni] 解析失败 %s: %s'):format(entry.path, tostring(root))
            info.errors[#info.errors + 1] = msg
            ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
            ctx:log('error', msg)
        else
            local ok2, err2 = pcall(apply_misc, ctx, slk.misc, root, entry.path, info)
            if not ok2 then
                local msg = ('[lni] 叠加失败 %s: %s'):format(entry.path, tostring(err2))
                info.errors[#info.errors + 1] = msg
                ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
                ctx:log('error', msg)
            end
        end
    end

    ctx:log('info', ('[lni] 已读取 %d 个 table/*.ini 物编文件：%s'):format(
        #files, table.concat(files, ', ')))
    return info
end

M.OBJECT_FILES = OBJECT_FILES
M.GROUP_ORDER = GROUP_ORDER
M.locate_table = locate_table
M.sync_unit_derived = sync_unit_derived
M.ci_map = ci_map

return M
