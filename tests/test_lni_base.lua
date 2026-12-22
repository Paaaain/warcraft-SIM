-- tests/test_lni_base.lua — jass.slk 的 data/lni INI 基础数据（不再读取 *.slk）
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local U = require 'sim.util'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    h.test('LNI基础: jass.slk 从 data/lni/Custom 的 INI 构建并兼容旧字段名', function()
        local rt = h.runtime()
        local slk, si = rt.ctx.slk, rt.ctx.slk_info
        h.eq(si.backend, 'lni')
        h.eq(si.base_dir, U.joinpath(SIM_ROOT, 'data/lni/Custom'))
        h.eq(si.dirs[1], U.joinpath(SIM_ROOT, 'data/lni/Custom'))
        h.eq(#si.files, 8, '7 个基础对象 INI + misc.ini')
        for i = 1, #si.files do
            h.match(si.files[i], '%.ini$', '基础数据文件应全部为 INI')
            h.truthy(U.file_exists(si.files[i]), '基础 INI 文件应存在: ' .. si.files[i])
        end
        h.eq(si.counts.units, 836)
        h.eq(si.counts.item, 273)
        h.eq(si.counts.ability, 799)
        h.eq(si.counts.buff, 245)
        h.eq(si.counts.upgrade, 89)
        h.eq(si.counts.destructable, 247)
        h.eq(si.counts.doodad, 469)
        h.eq(#rt.ctx.errors.list, 0)
        h.eq(require('sim.modules.slk').parse_sylk, nil, '运行时不再提供 SLK 文件解析器')
        h.falsy(U.file_exists(U.joinpath(SIM_ROOT, 'data/slk/units/unitbalance.slk')),
            '旧 data/slk 不再是基础数据')
        h.truthy(U.file_exists(U.joinpath(SIM_ROOT, 'data/lni/Custom/unit.ini')))

        local hfoo = slk.unit[fourcc('hfoo')]
        h.eq(hfoo.name, '步兵', '使用 LNI 的本地化显示名')
        h.eq(hfoo._name, 'footman')
        h.eq(hfoo.hp, 420, '保留 LNI 原始小写字段')
        h.eq(hfoo.HP, 420, '旧 SLK 大写字段兼容读取')
        h.eq(hfoo.realHP, 420, '从 hp 派生的旧字段')
        h.eq(hfoo.deftype, 'large')
        h.eq(hfoo.defType, 'large')
        h.eq(hfoo.atktype1, 'normal')
        h.eq(hfoo.atkType1, 'normal')
        h.eq(hfoo.rangen1, 90)
        h.eq(hfoo.rangeN1, 90)
        h.eq(hfoo.weapson, 1)
        h.eq(hfoo.weapsOn, 1)
        h.eq(hfoo.weaptp1, 'normal')
        h.eq(hfoo.weapTp1, 'normal')
        h.eq(hfoo.abillist, 'Adef,Aihn')
        h.eq(hfoo.abilList, 'Adef,Aihn')
        h.near(hfoo.mindmg1, 12)
        h.near(hfoo.maxdmg1, 13)
        h.near(hfoo.avgdmg1, 12.5)
        h.eq(hfoo.sides1, 2)

        local info = rt.ctx:unit_type_info(fourcc('hfoo'))
        h.eq(info.name, '步兵')
        h.eq(info.hp, 420)
        h.eq(info.attack, 12.5)
        h.eq(info.attack_min, 12)
        h.eq(info.attack_max, 13)
        h.near(info.attack_cooldown, 1.35)
        h.eq(info.attack_range, 90)
        h.eq(info.attack_type, 'normal')
        h.eq(info.armor_type, 'large')
        h.eq(info.race, 1)
        h.truthy(info.has_attack)

        local ability = slk.ability[fourcc('AHhb')]
        h.eq(ability.name, '神圣之光')
        h.truthy(type(ability.cool) == 'table')
        h.near(ability.cool[1], 5.0)
        h.near(ability.Cool1, 5.0, 1e-9, 'Cool1 应兼容映射到 cool[1]')
        h.eq(ability.cost[1], 65)
        h.eq(ability.Cost1, 65)
        h.near(ability.DataA2, 400.0, 1e-9, 'DataA2 应兼容映射到 dataa[2]')
        h.eq(ability.levels, 3)

        h.eq(slk.item[fourcc('phea')].name, '生命药水')
        h.eq(slk.item[fourcc('phea')].class, 'Purchasable')
        h.eq(slk.item[fourcc('phea')].goldcost, 150)
        h.eq(slk.item[fourcc('phea')].abilList, 'AIh1')
        h.eq(slk.buff[fourcc('BHds')].bufftip, '神圣护甲')
        h.eq(slk.upgrade[fourcc('Rhme')].maxlevel, 3)
        h.eq(slk.upgrade[fourcc('Rhme')].name[1], '铁剑术')
        h.eq(slk.destructable[fourcc('LTlt')].Name, 'WESTRING_DEST_SUMMER_TREE_WALL')
        h.near(slk.destructable[fourcc('LTlt')].HP, 50.0)
        h.eq(slk.doodad[fourcc('APms')].Name, 'WESTRING_DOOD_APMS')

        h.eq(slk.misc.Misc.defensearmor, 0.06, 'misc 保留 LNI 小写键')
        h.near(tonumber(slk.misc.Misc.DefenseArmor), 0.06, 1e-9, '旧 DefenseArmor 驼峰兼容')
        h.eq(type(slk.misc.InfoPanel), 'table')
        h.near(tonumber(slk.misc.InfoPanel.AttackAverage), 1.5)
        h.near(tonumber(slk.misc.Info.AttackAverage), 1.5)
        h.match(slk.misc.Misc.DamageBonusNormal, '1.00,1.50,1.00,0.70')
        h.eq(type(slk.misc.NoSuchSection.SomeKey), 'table')
    end)

    h.test('LNI基础: lni_data_dir 可选择 Melee 或 data/lni 根目录（默认 Custom）', function()
        local rt = h.runtime({ lni_data_dir = SIM_ROOT .. '/data/lni' })
        h.eq(rt.ctx.slk_info.base_dir, U.joinpath(SIM_ROOT, 'data/lni/Custom'),
            '指向 data/lni 根目录时默认选择 Custom')
        h.eq(rt.ctx.slk.unit[fourcc('Hpal')].sides2, 4)

        local melee = h.runtime({ lni_data_dir = SIM_ROOT .. '/data/lni/Melee' })
        h.eq(melee.ctx.slk_info.base_dir, U.joinpath(SIM_ROOT, 'data/lni/Melee'))
        h.eq(melee.ctx.slk.unit[fourcc('Hpal')].sides2, 6)
        h.eq(melee.ctx.slk_info.counts.units, 836)
        h.eq(melee.ctx.slk_info.counts.buff, 245)
        h.eq(#melee.ctx.errors.list, 0)
    end)
end

return define
