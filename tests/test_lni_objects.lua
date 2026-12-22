-- tests/test_lni_objects.lua — w3x2lni LNI 模式 table/*.ini 物编叠加
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local FIX = SIM_ROOT .. '/tests/fixtures/lni_map'

    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    h.test('LNI物编: --map 读取 table/*.ini，支持 _parent 继承与新建单位', function()
        local CLI = require 'sim.cli'
        local opts, err = CLI.parse({ '--map', FIX, 'main.lua' })
        h.truthy(opts)
        h.falsy(err)
        h.eq(opts.map_dir, FIX)
        h.eq(opts.script, 'main.lua')
        local opts2 = CLI.parse({ '--map-path', FIX, 'main.lua' })
        h.eq(opts2.map_dir, FIX, '--map-path 应作为 --map 的别名')

        local rt = h.runtime({ map_dir = FIX })
        local si = rt.ctx.slk_info
        local slk = rt.ctx.slk
        h.truthy(si.lni, '应记录 LNI 物编加载信息')
        h.eq(si.lni.table_dir, FIX .. '/table')
        h.eq(#si.lni.errors, 0)
        h.eq(si.lni.groups.unit.created, 3, 'h001 / h002 / H005 为新对象')
        h.eq(si.lni.groups.unit.modified, 2, 'hfoo / ogru 为修改已有对象')
        h.eq(si.counts.units, 839, '836 个基础 LNI 单位 + 3 个新单位')
        h.eq(#si.files, 16, '8 个基础 LNI 文件 + 8 个地图 LNI table 文件')
        for i = 1, #si.files do h.match(si.files[i], '%.ini$', '只读 INI 数据') end

        -- 已有对象：HP 同步 realHP；dmgplus1 变化后重算 min/max/avg；LNI Name 成为显示名
        local hfoo = rt.ctx:unit_type_info(fourcc('hfoo'))
        h.eq(hfoo.name, '测试步兵')
        h.eq(hfoo.hp, 1234)
        h.eq(hfoo.max_hp, 1234)
        h.near(hfoo.attack, 101.5, 1e-9)
        h.eq(hfoo.attack_min, 101)
        h.eq(hfoo.attack_max, 102)
        local rec_hfoo = slk.unit[fourcc('hfoo')]
        h.eq(rec_hfoo.realHP, 1234)
        h.eq(rec_hfoo._parent, 'hfoo')
        h.eq(rec_hfoo.abilList, 'Adef,Aihn', '未覆盖的 abilList 保持默认')

        -- 新建 h001 继承 hfoo（包括修改后的 HP/dmgplus1），并覆盖自己的字段
        local h001 = rt.ctx:unit_type_info(fourcc('h001'))
        h.eq(h001.name, '自定义步兵')
        h.eq(h001.hp, 500)
        h.eq(h001.max_hp, 500)
        h.near(h001.attack, 21.5, 1e-9)
        h.eq(h001.attack_min, 21)
        h.eq(h001.attack_max, 22)
        h.eq(h001.armor, 2, 'h001 的护甲继承 hfoo')
        h.eq(slk.unit[fourcc('h001')].abilList, 'Adef')
        h.eq(slk.unit[fourcc('h001')]._parent, 'hfoo')

        -- 继承链：h002 -> h001 -> hfoo；只覆盖 def，其余取 h001 最终值
        local h002 = rt.ctx:unit_type_info(fourcc('h002'))
        h.eq(h002.name, '自定义步兵')
        h.eq(h002.hp, 500)
        h.eq(h002.armor, 9)
        h.near(h002.attack, 21.5, 1e-9)
        h.eq(slk.unit[fourcc('h002')]._parent, 'h001')

        -- 新单位可以被 CreateUnit / GetUnitName 使用
        local C = rt.api.modules['jass.common']
        local unit = C.CreateUnit(C.Player(0), fourcc('h001'), 0, 0, 0)
        h.eq(C.GetUnitName(unit), '自定义步兵')
        h.eq(C.GetUnitState(unit, C.UNIT_STATE_MAX_LIFE), 500)
        C.RemoveUnit(unit)

        -- weapsOn=0 覆盖生效；H005 继承 Hmkg 后成为 10000 血的新英雄
        local ogru = rt.ctx:unit_type_info(fourcc('ogru'))
        h.eq(ogru.armor, 7)
        h.falsy(ogru.has_attack, 'ogru 被 weapsOn=0 关闭攻击')
        local H005 = rt.ctx:unit_type_info(fourcc('H005'))
        h.eq(H005.name, '雷神')
        h.eq(H005.hp, 10000)
        h.eq(H005.max_hp, 10000)
        h.truthy(H005.hero)
        h.eq(slk.unit[fourcc('H005')]._parent, 'Hmkg')
    end)

    h.test('LNI物编: 覆盖 misc/技能/物品/其他对象并影响战斗公式', function()
        local rt = h.runtime({ map_dir = FIX .. '/table' })
        local si = rt.ctx.slk_info
        local slk = rt.ctx.slk
        h.eq(si.lni.table_dir, FIX .. '/table', '--map 可直接指向 table 目录')
        h.eq(#si.lni.errors, 0)
        h.eq(si.counts.units, 839)
        h.eq(si.counts.ability, 800)
        h.eq(si.counts.item, 274)
        h.eq(si.counts.buff, 246)
        h.eq(si.counts.upgrade, 90)
        h.eq(si.counts.destructable, 248)
        h.eq(si.counts.doodad, 470)

        -- misc 覆盖在 Combat 构造前生效
        h.near(tonumber(slk.misc.Misc.DefenseArmor), 0.02)
        h.eq(slk.misc.Misc.DamageBonusNormal, '1.00,1.00,1.00,1.00,1.00,1.00,1.00,1.00')
        h.near(tonumber(slk.misc.InfoPanel.AttackAverage), 2.5)
        h.near(tonumber(slk.misc.Info.AttackAverage), 2.5)
        local combat = rt.ctx.combat
        h.near(combat.defense_armor, 0.02)
        h.near(combat:armor_multiplier(2), 1 - (0.02 * 2) / (1 + 0.02 * 2), 1e-9)
        h.near(combat:damage_multiplier('normal', 'medium'), 1.0)

        -- 技能标量覆盖 Cool1/Cost1；新技能 A001 的等级数组展开为 Cool1/Cool2/DataA1...
        h.near(slk.ability[fourcc('AHhb')].Cool1, 1.5)
        h.near(slk.ability[fourcc('AHhb')].Cost1, 10)
        local a001 = slk.ability[fourcc('A001')]
        h.truthy(a001)
        h.eq(a001.name, '测试圣光')
        h.eq(a001.alias, 'A001')
        h.eq(a001.code, 'AHhb', '新技能保留父技能的 code')
        h.eq(a001.levels, 2)
        h.near(a001.Cool1, 2.5)
        h.near(a001.Cool2, 3.5)
        h.near(a001.DataA1, 100)
        h.near(a001.DataA2, 200)
        -- 基础 LNI 的 Ubertip 本来就是等级数组；直接覆盖后仍保持数组形态。
        h.eq(type(a001.ubertip), 'table')
        h.eq(a001.ubertip[1], '一级说明')
        h.eq(a001.ubertip[2], '二级说明')

        -- 物品
        h.eq(slk.item[fourcc('phea')].goldcost, 999)
        local i001 = slk.item[fourcc('I001')]
        h.eq(i001.name, '超级药水')
        h.eq(i001.goldcost, 50)
        h.eq(i001.itemID, 'I001')
        h.eq(i001.abilList, 'AIh1', '新物品继承父物品 abilList')

        -- buff / 科技 / 可破坏物 / doodad
        h.eq(slk.buff[fourcc('BHds')].SpecialArt, 'test_art')
        local b001 = slk.buff[fourcc('B001')]
        h.eq(b001.name, '测试护盾')
        h.eq(b001.alias, 'B001')
        h.eq(b001.code, 'BHds')
        h.eq(slk.upgrade[fourcc('Rhme')].goldbase, 111)
        local r001 = slk.upgrade[fourcc('R001')]
        h.eq(r001.name, '测试升级')
        h.eq(r001.upgradeid, 'R001')
        h.eq(r001.maxlevel, 4)
        h.eq(r001.goldbase, 111, '新科技继承修改后的父科技字段')
        h.eq(slk.destructable[fourcc('LTlt')].HP, 77)
        local l001 = slk.destructable[fourcc('L001')]
        h.eq(l001.Name, '测试树')
        h.eq(l001.HP, 88)
        h.eq(l001.DestructableID, 'L001')
        h.eq(slk.doodad[fourcc('APms')].Name, '测试蘑菇')
        local q001 = slk.doodad[fourcc('Q001')]
        h.eq(q001.Name, '测试物体')
        h.eq(q001.doodID, 'Q001')
    end)

    h.test('LNI物编: --map 指向 map 子目录可回找 table；--slk 读取 INI 且在 LNI 之前叠加', function()
        local dir = SIM_ROOT .. '/tests/tmp/lni_slk_override'
        local path = h.write_tmp('lni_slk_override/unit.ini', [==[
[hfoo]
_parent = "hfoo"
HP = 4321
level = 8
]==])
        local rt = h.runtime({ slk_dir = dir, map_dir = FIX .. '/map' })
        local si = rt.ctx.slk_info
        h.eq(si.lni.table_dir, FIX .. '/table', '应能由 map 子目录回找父级 table')
        h.eq(#si.lni.errors, 0)
        h.eq(#si.slk_override.errors, 0)
        local info = rt.ctx:unit_type_info(fourcc('hfoo'))
        h.eq(info.hp, 1234, 'LNI 的 HP 覆盖应晚于 --slk')
        h.eq(info.level, 8, 'LNI 未覆盖的 level 仍来自 --slk')
        h.eq(info.name, '测试步兵', 'LNI 的 Name 生效')
        h.eq(si.dirs[2], dir:gsub('^%./', ''))
        h.eq(#si.files, 17, '8 基础 INI + 1 --slk INI + 8 地图 LNI 文件')
        for i = 1, #si.files do h.match(si.files[i], '%.ini$') end
        os.remove(path)
    end)

    h.test('LNI物编: 找不到 table/*.ini 时记录加载错误，基础 LNI 数据仍可用', function()
        local rt = h.runtime({ map_dir = SIM_ROOT .. '/tests/fixtures/no_such_lni_map' })
        local si = rt.ctx.slk_info
        h.truthy(si.lni)
        h.eq(#si.lni.errors, 1)
        h.eq(si.lni.table_dir, nil)
        local errs = rt.ctx.errors.list
        h.eq(#errs, 1)
        h.truthy(string.find(tostring(errs[1].message), 'table/*.ini', 1, true))
        h.eq(si.counts.units, 836)
        h.eq(rt.ctx:unit_type_info(fourcc('hfoo')).name, '步兵')
        h.eq(rt.ctx:unit_type_info(fourcc('hfoo')).hp, 420)
    end)
end

return define
