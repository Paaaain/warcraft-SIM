-- tests/test_slk.lua — SLK 对象数据、自动注册与 --slk 覆盖
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local U = require 'sim.util'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    local function slk_of(rt)
        local slk = package.loaded['jass.slk']
        h.truthy(slk, 'jass.slk 应已装载')
        h.truthy(slk == rt.ctx.slk)
        return slk
    end

    h.test('SLK: data/lni/Custom 基础物编已加载到 jass.slk（单位/物品/技能/杂项）', function()
        local rt = h.runtime()
        local slk = slk_of(rt)
        h.eq(rt.ctx.slk_info.backend, 'lni')
        h.eq(rt.ctx.slk_info.base_dir, U.joinpath(SIM_ROOT, 'data/lni/Custom'))
        h.eq(rt.ctx.slk_info.counts.units, 836)
        h.eq(rt.ctx.slk_info.counts.item, 273)
        h.eq(rt.ctx.slk_info.counts.ability, 799)
        h.eq(rt.ctx.slk_info.counts.buff, 245)
        h.eq(rt.ctx.slk_info.counts.upgrade, 89)
        h.eq(rt.ctx.slk_info.counts.destructable, 247)
        h.eq(rt.ctx.slk_info.counts.doodad, 469)
        h.eq(#rt.ctx.slk_info.files, 8, '7 个对象 INI + misc.ini')
        for i = 1, #rt.ctx.slk_info.files do
            h.match(rt.ctx.slk_info.files[i], '%.ini$', '基础数据只应读取 INI')
        end
        h.eq(slk.unit[fourcc('hfoo')].HP, 420)
        h.eq(slk.unit[fourcc('hfoo')].hp, 420, 'LNI 原始小写字段')
        h.eq(slk.unit[fourcc('hfoo')].name, '步兵', 'LNI 本地化显示名')
        h.eq(slk.unit[fourcc('hfoo')]._name, 'footman', 'LNI 内部英文名')
        h.eq(slk.unit[fourcc('hfoo')].def, 2)
        h.eq(slk.unit[fourcc('hfoo')].deftype, 'large')
        h.eq(slk.unit[fourcc('hfoo')].defType, 'large', '旧驼峰字段应兼容读取')
        h.eq(slk.unit[fourcc('hfoo')].atkType1, 'normal')
        h.eq(slk.unit[fourcc('hfoo')].rangeN1, 90)
        h.near(slk.unit[fourcc('hfoo')].cool1, 1.35)
        h.eq(slk.unit[fourcc('hfoo')].weapsOn, 1)
        h.truthy(slk.unit['hfoo'] == slk.unit[fourcc('hfoo')], '4 字符字符串别名应命中同一记录')
        h.eq(slk.unit[fourcc('hfoo')].abilList, 'Adef,Aihn')
        h.eq(slk.unit[fourcc('Hpal')].name, '圣骑士')
        h.eq(slk.unit[fourcc('Hpal')]._name, 'paladin')
        h.eq(slk.unit[fourcc('Hpal')].realM, 0)
        h.match(slk.unit[fourcc('Hpal')].heroAbilList, 'AHhb')

        h.eq(slk.item[fourcc('phea')].class, 'Purchasable')
        h.eq(slk.item[fourcc('phea')].goldcost, 150)
        h.eq(slk.item[fourcc('phea')].abilList, 'AIh1')
        h.eq(slk.ability[fourcc('AHhb')].name, '神圣之光')
        h.eq(slk.ability[fourcc('AHhb')].levels, 3)
        h.eq(slk.ability[fourcc('AHhb')].Cost1, 65)
        h.near(slk.ability[fourcc('AHhb')].Cool1, 5.0)
        h.near(slk.ability[fourcc('AHhb')].DataA2, 400.0, 1e-6, '数组字段兼容列名访问')
        h.eq(slk.buff[fourcc('BHds')].bufftip, '神圣护甲')
        h.eq(slk.upgrade[fourcc('Rhme')].name[1], '铁剑术')
        h.eq(slk.upgrade[fourcc('Rhme')].maxlevel, 3)
        h.eq(slk.destructable[fourcc('LTlt')].Name, 'WESTRING_DEST_SUMMER_TREE_WALL')
        h.eq(slk.destructable[fourcc('LTlt')].HP, 50)
        h.eq(slk.doodad[fourcc('APms')].Name, 'WESTRING_DOOD_APMS')
        h.eq(slk.doodad[fourcc('APms')].category, 'E')
        h.eq(slk.misc.Misc.defensearmor, 0.06, 'misc 原始 LNI 小写键')
        h.near(tonumber(slk.misc.Misc.DefenseArmor), 0.06)
        h.match(slk.misc.Misc.DamageBonusNormal, '1%.50')
        h.eq(slk.misc.Misc.DamageBonusSpells, '1.00,1.00,1.00,1.00,1.00,0.75,0.05,1.00')
        h.near(tonumber(slk.misc.InfoPanel.AttackAverage), 1.5)
        h.near(tonumber(slk.misc.Info.AttackAverage), 1.5)
    end)

    h.test('SLK: 未收录对象保持宽松占位，不因缺数据崩溃', function()
        local rt = h.runtime()
        local slk = slk_of(rt)
        local unknown = slk.unit[fourcc('zzzz')]
        h.eq(type(unknown), 'table')
        h.truthy(unknown.__auto)
        h.eq(unknown.Order, fourcc('zzzz'))
        local unknown_ability = slk.ability[fourcc('ZZZZ')]
        h.eq(unknown_ability.Order, fourcc('ZZZZ'))
        h.eq(type(slk.misc.NoSuchSection.SomeKey), 'table')
    end)

    h.test('SLK: CreateUnit 自动获得 SLK 的 HP/名称/等级/速度/攻击属性', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local fi = rt.ctx:unit_type_info(fourcc('hfoo'))
        h.eq(fi.name, '步兵')
        h.eq(fi.hp, 420)
        h.eq(fi.attack, 12.5)
        h.eq(fi.attack_min, 12)
        h.eq(fi.attack_max, 13)
        h.near(fi.attack_cooldown, 1.35)
        h.eq(fi.attack_range, 90)
        h.eq(fi.attack_type, 'normal')
        h.eq(fi.armor_type, 'large')
        h.eq(fi.race, 1)
        h.truthy(fi.has_attack)

        local unit = C.CreateUnit(C.Player(0), fourcc('hfoo'), 0, 0, 0)
        h.eq(C.GetUnitName(unit), '步兵')
        h.eq(C.GetUnitState(unit, C.UNIT_STATE_MAX_LIFE), 420)
        h.eq(C.GetUnitLevel(unit), 2)
        h.eq(C.GetUnitMoveSpeed(unit), 270)
        h.truthy(rt.ctx.combat:stats(unit).has_attack)
        C.RemoveUnit(unit)

        local house = C.CreateUnit(C.Player(0), fourcc('hhou'), 0, 0, 0)
        h.eq(C.GetUnitName(house), '农场')
        h.falsy(rt.ctx.combat:stats(house).has_attack, 'weapsOn=0 的单位不应有攻击')
        C.RemoveUnit(house)

        local worker = C.CreateUnit(C.Player(0), fourcc('hpea'), 0, 0, 0)
        h.truthy(rt.ctx.combat:stats(worker).has_attack, 'weapsOn=3 的农民应有攻击')
        C.RemoveUnit(worker)
    end)

    h.test('SLK: slk_dir 读取 LNI INI 覆盖层并与 data/lni 合并', function()
        local dir = SIM_ROOT .. '/tests/tmp/slk_override'
        local path = h.write_tmp('slk_override/unit.ini', [==[
[hfoo]
_parent = "hfoo"
HP = 999
]==])
        local rt = h.runtime({ slk_dir = dir })
        local info = rt.ctx:unit_type_info(fourcc('hfoo'))
        h.eq(info.hp, 999, '覆盖层 HP 应生效')
        h.eq(info.name, '步兵', '未覆盖的 Name 仍来自 data/lni')
        h.near(info.attack, 12.5, 1e-6, '未覆盖的攻击数据仍保留')
        local dirs = rt.ctx.slk_info.dirs
        h.eq(dirs[1], U.joinpath(SIM_ROOT, 'data/lni/Custom'))
        h.eq(dirs[2], U.normpath(dir):gsub('^%./', ''))
        h.eq(#rt.ctx.slk_info.files, 9, '8 个基础 INI + 1 个覆盖 INI')
        for i = 1, #rt.ctx.slk_info.files do
            h.match(rt.ctx.slk_info.files[i], '%.ini$')
        end
        os.remove(path)
    end)
end

return define
