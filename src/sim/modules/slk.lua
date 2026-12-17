-- sim/modules/slk.lua — Warcraft III SYLK（*.slk）对象数据加载器
--
-- `jass.slk` 在真实平台里来自游戏 MPQ 中的单位/物品/技能等 SLK 表。本地没有 MPQ，
-- 因此这里读取项目自带的示例数据（data/slk/）以及可选的 --slk DIR 覆盖目录：
--   * unit: unitbalance.slk + unitui.slk + unitweapons.slk + unitdata.slk（按 ID 合并）
--   * item / ability / buff / upgrade / destructable / doodad
--   * misc（自定义 section/key/value 表）
--
-- 语法是 SYLK 的 `C;X<col>;Y<row>;K<value>` 子集；解析后数值列转 number、TRUE/FALSE
-- 转 boolean、带引号的文本保持 string。jass.slk 的顶层表按 4CC 整数索引，也支持
-- `slk.unit['hfoo']` 这样的 4 字符字符串索引；未收录的 ID 继续返回旧的宽松占位记录，
-- 避免地图读取未知物编字段时直接 nil 崩溃。
--
-- 示例数据是有意精简的演示数值（非暴雪官方完整 SLK）；真实地图可用 --slk 指向从
-- w3x2lni/MPQ 导出的 `units/*.slk`、`doodads/doodads.slk`、`misc.slk` 目录。
local U = require 'sim.util'

local M = {}

-----------------------------------------------------------------------------
-- 4CC 工具
-----------------------------------------------------------------------------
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

-----------------------------------------------------------------------------
-- SYLK 子集解析
-----------------------------------------------------------------------------
--- 解析一条 C 记录：`C;X<n>;Y<n>;K<value>[;...]`；Y 省略时沿用上一行。
local function parse_c_line(line)
    local i = 3 -- skip "C;"
    local x, y, raw, quoted
    while i <= #line do
        local tag = line:sub(i, i)
        i = i + 1
        if tag == 'X' or tag == 'Y' then
            local s = i
            while i <= #line and line:sub(i, i):match '%d' do i = i + 1 end
            local n = tonumber(line:sub(s, i - 1))
            if tag == 'X' then x = n else y = n end
            if line:sub(i, i) == ';' then i = i + 1 end
        elseif tag == 'K' then
            if line:sub(i, i) == '"' then
                quoted = true
                i = i + 1
                local parts = {}
                while i <= #line do
                    local ch = line:sub(i, i)
                    if ch == '"' then
                        if line:sub(i + 1, i + 1) == '"' then
                            parts[#parts + 1] = '"'
                            i = i + 2
                        else
                            i = i + 1
                            break
                        end
                    else
                        parts[#parts + 1] = ch
                        i = i + 1
                    end
                end
                raw = table.concat(parts)
            else
                local s = i
                while i <= #line and line:sub(i, i) ~= ';' do i = i + 1 end
                raw = line:sub(s, i - 1)
            end
            -- 跳过 K 后面的其它可选字段，直到行尾（例如格式/公式）
            while i <= #line and line:sub(i, i) ~= ';' do i = i + 1 end
            if line:sub(i, i) == ';' then i = i + 1 end
        else
            -- 未知字段：跳到下一个分号
            while i <= #line and line:sub(i, i) ~= ';' do i = i + 1 end
            if line:sub(i, i) == ';' then i = i + 1 end
        end
    end
    return x, y, raw, quoted
end

local function convert_value(raw, quoted)
    if quoted then return raw end
    if raw == 'TRUE' or raw == 'true' then return true end
    if raw == 'FALSE' or raw == 'false' then return false end
    local n = tonumber(raw)
    if n ~= nil then return n end
    return raw
end

--- 解析一个 SYLK 文本，返回记录数组与表头。
--- 每条记录：{ id = 第一列原值, id_text = 字符串, fields = { [列名] = 值 } }
---@return table|nil records
---@return string|nil err
function M.parse_sylk(text)
    text = tostring(text or '')
    if text:sub(1, 3) == '\239\187\191' then text = text:sub(4) end
    local rows = {}
    local cur_y = 1
    for line in text:gmatch '[^\r\n]+' do
        if line:sub(1, 1) == 'C' and line:sub(2, 2) == ';' then
            local x, y, raw, quoted = parse_c_line(line)
            if x and x > 0 then
                if y then cur_y = y end
                local row = rows[cur_y]
                if not row then row = {}; rows[cur_y] = row end
                row[x] = convert_value(raw or '', quoted)
            end
        end
    end

    local min_y, max_y
    for y in pairs(rows) do
        if not min_y or y < min_y then min_y = y end
        if not max_y or y > max_y then max_y = y end
    end
    if not min_y then return {}, nil end

    local header_row = rows[min_y]
    local headers, max_col = {}, 0
    for x, name in pairs(header_row) do
        if type(name) == 'string' and name ~= '' then
            headers[x] = name
            if x > max_col then max_col = x end
        end
    end
    if max_col == 0 then
        return nil, 'SLK 缺少表头行'
    end

    local records = {}
    for y = min_y + 1, max_y do
        local row = rows[y]
        if row and row[1] ~= nil and row[1] ~= '' then
            local fields = {}
            for x = 1, max_col do
                local name = headers[x]
                if name then fields[name] = row[x] end
            end
            local id = row[1]
            records[#records + 1] = {
                id = id,
                id_text = tostring(id),
                fields = fields,
            }
        end
    end
    return records, nil
end

-- 同一进程内复用解析结果：默认基本库约 3.8 MB，测试会 boot 很多次 Runtime。
-- 读文件很便宜；比较文本内容可确保 --slk 覆盖文件被改写时缓存不会失效。
local PARSE_CACHE = {}
local function read_records(path)
    local text = U.readfile(path)
    if not text then return nil end
    local cached = PARSE_CACHE[path]
    if cached and cached.text == text then return cached.records, cached.err end
    local records, err = M.parse_sylk(text)
    PARSE_CACHE[path] = { text = text, records = records, err = err }
    return records, err
end

-----------------------------------------------------------------------------
-- 宽松占位表（兼容旧 jass.slk 行为）
-----------------------------------------------------------------------------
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

--- 嵌套宽松表：用于 misc.xxx.yyy 的缺失字段兜底。
local function wrap_nested(tbl)
    local mt
    mt = {
        __index = function(t, key)
            local child = setmetatable({}, mt)
            rawset(t, key, child)
            return child
        end,
        __metatable = false,
    }
    setmetatable(tbl, mt)
    for _, v in pairs(tbl) do
        if type(v) == 'table' then wrap_nested(v) end
    end
    return tbl
end

-----------------------------------------------------------------------------
-- 文件组定义
-----------------------------------------------------------------------------
local OBJECT_GROUPS = {
    unit = {
        'units/unitbalance.slk',
        'units/unitui.slk',
        'units/unitweapons.slk',
        'units/unitdata.slk',
        'units/unitabilities.slk',
    },
    item = { 'units/itemdata.slk' },
    ability = { 'units/abilitydata.slk' },
    buff = { 'units/abilitybuffdata.slk' },
    upgrade = { 'units/upgradedata.slk' },
    destructable = { 'units/destructabledata.slk' },
    doodad = { 'doodads/doodads.slk' },
}

local GROUP_ORDER = { 'unit', 'item', 'ability', 'buff', 'upgrade', 'destructable', 'doodad' }

--- 读取一个对象组的全部文件，按 ID 合并字段。
local function load_group(ctx, dirs, group)
    local by_id = {}
    local order = {}
    local files_used = {}
    for _, dir in ipairs(dirs) do
        for _, rel in ipairs(OBJECT_GROUPS[group]) do
            local path = U.joinpath(dir, rel)
            local records, err = read_records(path)
            if records then
                files_used[#files_used + 1] = path
                for _, rec in ipairs(records) do
                    local existing = by_id[rec.id_text]
                    if not existing then
                        existing = { _id = rec.id_text, _sources = {} }
                        by_id[rec.id_text] = existing
                        order[#order + 1] = rec.id_text
                    end
                    for k, v in pairs(rec.fields) do existing[k] = v end
                    existing._sources[#existing._sources + 1] = path
                end
            elseif err then
                ctx.errors:capture('load', '[slk] ' .. path .. ': ' .. tostring(err),
                    { origin = '加载 SLK ' .. path })
                ctx:log('error', '[slk] 解析失败: ' .. path .. ': ' .. tostring(err))
            end
        end
    end
    return by_id, order, files_used
end

--- 读取 misc.slk（section / key / value 三列）。
local function load_misc(ctx, dirs)
    local misc = wrap_nested({})
    local files_used = {}
    for _, dir in ipairs(dirs) do
        local path = U.joinpath(dir, 'misc.slk')
        local records, err = read_records(path)
        if records then
            files_used[#files_used + 1] = path
            for _, rec in ipairs(records) do
                local f = rec.fields
                local section = f.section
                local key = f.key
                if type(section) == 'string' and section ~= ''
                    and type(key) == 'string' and key ~= '' and f.value ~= nil then
                    local sub = misc[section]
                    if type(sub) ~= 'table' then
                        sub = wrap_nested({})
                        misc[section] = sub
                    end
                    sub[key] = f.value
                end
            end
        elseif err then
            ctx.errors:capture('load', '[slk] ' .. path .. ': ' .. tostring(err),
                { origin = '加载 SLK ' .. path })
            ctx:log('error', '[slk] 解析失败: ' .. path .. ': ' .. tostring(err))
        end
    end
    return misc, files_used
end

-----------------------------------------------------------------------------
-- 单位元信息（供 CreateUnit / 战斗模拟使用）
-----------------------------------------------------------------------------
local RACE_MAP = {
    human = 1, orc = 2, undead = 3, nightelf = 4, demon = 5, other = 7,
}

local function num(v, default)
    local n = tonumber(v)
    if n == nil then return default end
    return n
end

local function is_hero_id(id_text)
    local first = id_text:sub(1, 1)
    return first:upper() == first and first:lower() ~= first
end

local function avg_damage(rec)
    local avg = num(rec.avgdmg1)
    if avg ~= nil then return avg end
    local dice = num(rec.dice1, 0)
    local sides = num(rec.sides1, 0)
    local plus = num(rec.dmgplus1, 0)
    return dice * (sides + 1) / 2 + plus
end

local function min_damage(rec)
    local value = num(rec.mindmg1)
    if value ~= nil then return value end
    return num(rec.dice1, 0) + num(rec.dmgplus1, 0)
end

local function max_damage(rec)
    local value = num(rec.maxdmg1)
    if value ~= nil then return value end
    return num(rec.dice1, 0) * num(rec.sides1, 0) + num(rec.dmgplus1, 0)
end

local function register_unit_types(ctx, by_id)
    local count = 0
    for id_text, rec in pairs(by_id) do
        local weapon_on = num(rec.weapsOn)
        local avg = avg_damage(rec)
        local dmin = min_damage(rec)
        local dmax = max_damage(rec)
        if weapon_on == nil then
            weapon_on = (avg > 0) and 1 or 0
        end
        local max_hp = num(rec.realHP, num(rec.HP, 100))
        local max_mana = num(rec.realM, num(rec.manaN, 0))
        local is_building = num(rec.isbldg, 0) == 1
        local meta = {
            name = rec.name or rec.Name or '',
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
        local key = fourcc(id_text)
        ctx:register_unit_type(key or id_text, meta)
        count = count + 1
    end
    return count
end

-----------------------------------------------------------------------------
-- 加载入口
-----------------------------------------------------------------------------
--- 创建 jass.slk 实例并挂到 ctx.slk；同时把单位数据注册进 ctx.unit_types。
function M.new(ctx)
    local dirs = {}
    local default_dir = U.joinpath(ctx.simRoot or '.', 'data/slk')
    dirs[#dirs + 1] = default_dir
    local custom = ctx.cfg and ctx.cfg.slk_dir or ''
    if custom ~= '' then dirs[#dirs + 1] = custom end

    local slk = {}
    local files = {}
    local counts = {}

    for _, group in ipairs(GROUP_ORDER) do
        local by_id, _, used = load_group(ctx, dirs, group)
        for _, path in ipairs(used) do files[#files + 1] = path end
        local raw = {}
        for id_text, fields in pairs(by_id) do
            local key = fourcc(id_text) or id_text
            raw[key] = fields
        end
        slk[group] = wrap_object_table(raw)
    end

    local misc, misc_files = load_misc(ctx, dirs)
    for _, path in ipairs(misc_files) do files[#files + 1] = path end
    -- MiscMetaData 的 jass.slk 分类叫 Info，而 1.27 的 prebuilt misc 数据里的 section 叫 InfoPanel。
    local info_panel = rawget(misc, 'InfoPanel')
    if info_panel ~= nil and rawget(misc, 'Info') == nil then
        rawset(misc, 'Info', info_panel)
    end
    slk.misc = misc
    slk.miscsData = misc

    -- 可选：w3x2lni LNI 模式地图的 table/*.ini 物编覆盖（在 1.27a 默认基本库与 --slk 之上）
    local lni_info
    local map_dir = ctx.cfg and ctx.cfg.map_dir or ''
    if map_dir ~= '' then
        local ok, result = pcall(function()
            return require('sim.modules.lni_objects').apply(ctx, slk, map_dir)
        end)
        if ok then
            lni_info = result
        else
            local msg = '[lni] 物编叠加异常: ' .. tostring(result)
            ctx.errors:capture('load', msg, { origin = '加载 LNI 物编' })
            ctx:log('error', msg)
            lni_info = { map_dir = map_dir, errors = { msg }, files = {}, groups = {} }
        end
        for _, path in ipairs(lni_info.files or {}) do files[#files + 1] = path end
    end

    for _, group in ipairs(GROUP_ORDER) do
        counts[group] = 0
        for _, rec in pairs(slk[group]) do
            if type(rec) == 'table' and not rec.__auto then
                counts[group] = counts[group] + 1
            end
        end
    end

    -- 用最终（含 LNI 自定义/覆盖）的单位表重建 ctx.unit_types。
    local unit_by_id = {}
    for key, rec in pairs(slk.unit) do
        if type(rec) == 'table' and not rec.__auto then
            local id = rec._id
            if not id then
                id = type(key) == 'number' and text_of_fourcc(key) or tostring(key)
            end
            if id then unit_by_id[id] = rec end
        end
    end
    counts.units = register_unit_types(ctx, unit_by_id)

    ctx.slk = slk
    ctx.slk_info = {
        dirs = dirs,
        files = files,
        counts = counts,
        lni = lni_info,
        unit_balance = (function()
            local n = 0
            for _ in pairs(unit_by_id) do n = n + 1 end
            return n
        end)(),
    }
    return slk
end

M.fourcc = fourcc
M.text_of_fourcc = text_of_fourcc
M.OBJECT_GROUPS = OBJECT_GROUPS

return M
