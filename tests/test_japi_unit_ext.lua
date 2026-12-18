-- tests/test_japi_unit_ext.lua — jass.japi 单位 / 技能 / Buff 扩展（270 个）
--
-- 覆盖：
--   * logs/assign_japi_unit.txt 的 270 个名字全部有独立实现（非通用层 stub）；
--   * DzUnitAddBuff*（104 个）按 (target, source, buffId, level, priority, duration, data...) 记录，
--     并同步到 common 的 unit.state.buffs；
--   * DzGet/SetUnitAbility* 的技能字段默认值读 SLK、Set 后可读回；
--   * 单位字段（SLK 默认 + Set/Get）、英雄主属性、命令队列、DzKillUnit、幻象、背包与字段表；
--   * 270 个函数无参调用不抛错、不落通用层。

local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'

    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    local function assignment_names()
        local path = SIM_ROOT .. '/logs/assign_japi_unit.txt'
        local f = assert(io.open(path, 'r'), '无法读取分配列表: ' .. path)
        local names = {}
        for line in f:lines() do
            local name = line:gsub('%s+', '')
            if name ~= '' then names[#names + 1] = name end
        end
        f:close()
        return names
    end

    local function with_runtime(fn)
        local rt = h.runtime()
        return fn(rt, rt.api.modules['jass.japi'], rt.api.modules['jass.common'], rt.ctx)
    end

    h.test('JAPI扩展U: 270 个分配函数已独立注册且双写法可用', function()
        with_runtime(function(rt)
            local names = assignment_names()
            h.eq(#names, 270, '分配列表数量')
            local api = rt.api
            local missing = {}
            for _, name in ipairs(names) do
                if not api:impl_of('jass.japi', name) then
                    missing[#missing + 1] = name
                end
            end
            h.eq(#missing, 0, '缺失实现: ' .. table.concat(missing, ', '))
            h.eq(rt.ctx.japi.unit_ext_impl_count, 270)
            h.truthy(rt.ctx.japi.unit_ext_installed, '扩展模块应已安装')

            -- 独立实现：都在 impls 表里，不是通用层自动占位。
            local impls = api.impls['jass.japi']
            for _, name in ipairs(names) do
                h.truthy(impls[name], name .. ' 应有独立 impl')
            end

            -- Set*/DzSet* 双写法：数据库里成对存在的短名也共享同一实现。
            local module = api.modules['jass.japi']
            for _, pair in ipairs({
                { 'DzSetUnitAbilityArea', 'SetUnitAbilityArea' },
                { 'DzSetUnitAbilityDataB', 'SetUnitAbilityDataB' },
                { 'DzSetUnitAbilityDataC', 'SetUnitAbilityDataC' },
                { 'DzSetUnitAbilityDataD', 'SetUnitAbilityDataD' },
                { 'DzSetUnitAbilityDataE', 'SetUnitAbilityDataE' },
                { 'DzSetUnitAbilityTargs', 'SetUnitAbilityTargs' },
            }) do
                h.truthy(api:impl_of('jass.japi', pair[1]), pair[1] .. ' 应已实现')
                h.truthy(api:impl_of('jass.japi', pair[2]), pair[2] .. ' 应已实现')
                h.truthy(module[pair[1]] ~= nil and module[pair[2]] ~= nil,
                    pair[1] .. '/' .. pair[2] .. ' 包装器应存在')
            end
        end)
    end)

    h.test('JAPI扩展U: 270 个函数无参调用不抛错且不落通用层', function()
        with_runtime(function(rt)
            local names = assignment_names()
            local before = rt.api.stub_calls
            for _, name in ipairs(names) do
                local fn = rt.api.modules['jass.japi'][name]
                h.eq(type(fn), 'function', name .. ' 应为 jass.japi 模块函数')
                local ok, err = pcall(fn)
                h.truthy(ok, name .. ' 无参调用抛错: ' .. tostring(err))
            end
            h.eq(rt.api.stub_calls, before, '这些调用不应落到通用层')
        end)
    end)

    h.test('JAPI扩展U: DzUnitAddBuff 记录 buff 并与 common buff 状态同步', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local u = ctx:create_unit(p, fourcc('hfoo'), 100.0, 200.0, 0.0)
            local src = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            local buff_id = fourcc('BHds')
            local type_id = buff_id

            local ok = J.DzUnitAddBuff(u, src, type_id, buff_id, 2, 5, 8.0,
                1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10.5, 11.5)
            h.eq(ok, true, 'DzUnitAddBuff 应返回 true')
            local list = rt.ctx.japi.unitBuffs[u]
            h.eq(type(list), 'table', 'ctx.japi.unitBuffs 应有该单位记录')
            h.eq(#list, 1)
            local rec = list[1]
            h.eq(rec.buff_id, buff_id)
            h.eq(rec.type_id, type_id)
            h.eq(rec.level, 2)
            h.eq(rec.priority, 5)
            h.near(rec.duration, 8.0)
            h.near(rec.expire, 8.0)
            h.eq(rec.source, src)
            h.near(rec.data.data1, 1.5)
            h.near(rec.data.data2, 2.5)
            h.near(rec.data.data11, 11.5)
            h.eq(rec.positive, true)

            local ust = ctx.handle:rec_of(u).state
            h.eq(ust.japi.unitBuffs, list, 'unit.state.japi.unitBuffs 与 ctx.japi.unitBuffs 同一表')
            h.eq(ust.buffs[#ust.buffs], rec, '应追加到 common 的 unit.buffs')
            h.truthy(C.UnitCountBuffsEx(u, true, false, true, false, false, false, false) >= 1,
                'common UnitCountBuffsEx 应能看到新增 buff')

            -- 特化签名：BEer(target, source, buffId, level, priority, duration, dps)
            h.eq(J.DzUnitAddBuffBEer(u, src, buff_id, 1, 1, 4.0, 12.5), true)
            h.eq(#list, 2)
            h.near(list[2].data.dps, 12.5)
            h.eq(list[2].api, 'DzUnitAddBuffBEer')

            -- 带 owner / targetFlags 的多参数 buff
            h.eq(J.DzUnitAddBuffBEim(u, buff_id, 1, 1, 3.0, 10.0, 0.5, 200.0, 5.0, 7, p), true)
            h.eq(#list, 3)
            h.near(list[3].data.manaCost, 10.0)
            h.near(list[3].data.interval, 0.5)
            h.eq(list[3].data.targetFlags, 7)
            h.eq(list[3].owner, p)

            -- 无效目标返回 false，不产生记录
            h.eq(J.DzUnitAddBuffBHds(0, buff_id, 1, 1, 5.0), false)
            h.eq(J.DzUnitAddBuff(nil), false)
            h.eq(#list, 3)

            -- 再次添加应累加
            h.eq(J.DzUnitAddBuffBvul(u, fourcc('Bvul'), 1, 1, 6.0), true)
            h.eq(#list, 4)
            h.eq(ust.buffs[#ust.buffs], list[4])
        end)
    end)

    h.test('JAPI扩展U: 技能字段默认读 SLK，Set 后可读回且与旧接口互通', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local u = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            local abil = fourcc('AHhb') -- Holy Light: DataA1=200, Cost1=65, Rng1=800, reqLevel=1

            h.near(J.DzGetUnitAbilityDataA(u, abil), 200.0)
            h.eq(J.DzGetUnitAbilityCost(u, abil), 65)
            h.near(J.DzGetUnitAbilityRange(u, abil), 800.0)
            h.near(J.DzGetUnitAbilityArea(u, abil), 0.0)
            h.near(J.DzGetUnitAbilityCastPoint(u, abil), 0.0)
            h.near(J.DzGetUnitAbilityDuration(u, abil), 0.0)
            h.eq(J.DzGetUnitAbilityReqLevel(u, abil), 1)
            h.eq(J.DzGetUnitAbilityArt(u, abil), '')
            h.eq(J.DzGetUnitAbilityTip(u, abil), '')
            h.eq(J.DzGetUnitAbilityUberTip(u, abil), '')
            h.eq(J.DzGetUnitAbilityMissileArt(u, abil), '')
            h.eq(J.DzGetUnitAbilityMissileHoming(u, abil), false)
            h.eq(J.DzGetUnitAbilityMissileCount(u, abil), 0)
            h.eq(J.DzGetUnitAbilityTechReach(u, abil), false)
            h.eq(J.DzGetUnitAbilitySpellBookList(u, abil), '')
            h.eq(J.DzGetUnitAbilityTargs(u, abil), 0)
            h.eq(J.DzGetUnitAbilityIsDisabled(u, abil), false)
            h.eq(J.DzGetUnitAbilityDisabledCount(u, abil), 0)
            h.eq(J.DzGetUnitAbilityEngineeringUpgradeNewId(u, abil), 0)

            -- SetUnitAbilityDataB / 短别名 SetUnitAbilityDataB 与 Dz 版本互通
            h.eq(J.DzSetUnitAbilityDataB(u, abil, 42.5), true)
            h.near(J.DzGetUnitAbilityDataB(u, abil), 42.5)
            h.eq(J.SetUnitAbilityDataB(u, abil, 43.5), true)
            h.near(J.DzGetUnitAbilityDataB(u, abil), 43.5)
            h.eq(J.DzSetUnitAbilityDataC(u, abil, 2.25), true)
            h.near(J.DzGetUnitAbilityDataC(u, abil), 2.25)
            h.eq(J.DzSetUnitAbilityDataD(u, abil, 3.25), true)
            h.near(J.DzGetUnitAbilityDataD(u, abil), 3.25)
            h.eq(J.DzSetUnitAbilityDataE(u, abil, 4.25), true)
            h.near(J.DzGetUnitAbilityDataE(u, abil), 4.25)
            h.eq(J.DzSetUnitAbilityDataF(u, abil, 5.25), true)
            h.near(J.DzGetUnitAbilityDataF(u, abil), 5.25)
            h.eq(J.DzSetUnitAbilityDataI(u, abil, 6.25), true)
            h.near(J.DzGetUnitAbilityDataI(u, abil), 6.25)

            -- japi.lua 里已有的 SetUnitAbilityDataA / Cost / Range / ReqLevel / UnitId 驱动新 getter
            J.SetUnitAbilityDataA(u, abil, 999.0)
            h.near(J.DzGetUnitAbilityDataA(u, abil), 999.0)
            J.SetUnitAbilityCost(u, abil, 12)
            J.SetUnitAbilityRange(u, abil, 123.0)
            J.SetUnitAbilityReqLevel(u, abil, 3)
            J.SetUnitAbilityUnitId(u, abil, fourcc('hpea'))
            h.eq(J.DzGetUnitAbilityCost(u, abil), 12)
            h.near(J.DzGetUnitAbilityRange(u, abil), 123.0)
            h.eq(J.DzGetUnitAbilityReqLevel(u, abil), 3)
            h.eq(J.DzGetUnitAbilityUnitId(u, abil), fourcc('hpea'))

            -- 直接字段 setter/getter
            h.eq(J.DzSetUnitAbilityArea(u, abil, 250.0), true)
            h.near(J.DzGetUnitAbilityArea(u, abil), 250.0)
            h.eq(J.DzSetUnitAbilityCastPoint(u, abil, 1.25), true)
            h.near(J.DzGetUnitAbilityCastPoint(u, abil), 1.25)
            h.eq(J.DzSetUnitAbilityCastTime(u, abil, 0.5), true)
            h.near(J.DzGetUnitAbilityCastTime(u, abil), 0.5)
            h.eq(J.DzSetUnitAbilityBackSwing(u, abil, 0.7), true)
            h.near(J.DzGetUnitAbilityBackSwing(u, abil), 0.7)
            h.eq(J.DzSetUnitAbilityDuration(u, abil, 4.0), true)
            h.near(J.DzGetUnitAbilityDuration(u, abil), 4.0)
            h.eq(J.DzSetUnitAbilityHeroDuration(u, abil, 2.0), true)
            h.near(J.DzGetUnitAbilityHeroDuration(u, abil), 2.0)
            h.eq(J.DzSetUnitAbilityArt(u, abil, 'art\\icon.blp'), true)
            h.eq(J.DzGetUnitAbilityArt(u, abil), 'art\\icon.blp')
            h.eq(J.DzSetUnitAbilityTip(u, abil, '技能提示'), true)
            h.eq(J.DzGetUnitAbilityTip(u, abil), '技能提示')
            h.eq(J.DzSetUnitAbilityUberTip(u, abil, '扩展提示'), true)
            h.eq(J.DzGetUnitAbilityUberTip(u, abil), '扩展提示')
            h.eq(J.DzSetUnitAbilityOrderId(u, abil, fourcc('AHhb')), true)
            h.eq(J.DzGetUnitAbilityOrderId(u, abil), fourcc('AHhb'))
            h.eq(J.DzSetUnitAbilityBuildOrderId(u, abil, fourcc('hpea')), true)
            h.eq(J.DzGetUnitAbilityBuildOrderId(u, abil), fourcc('hpea'))
            h.eq(J.DzSetUnitAbilityTargs(u, abil, 15), true)
            h.eq(J.DzGetUnitAbilityTargs(u, abil), 15)
            h.eq(J.SetUnitAbilityTargs(u, abil, 31), true)
            h.eq(J.DzGetUnitAbilityTargs(u, abil), 31)
            h.eq(J.DzSetUnitAbilityTechReach(u, abil, true), true)
            h.eq(J.DzGetUnitAbilityTechReach(u, abil), true)
            h.eq(J.DzSetUnitAbilityTechReachTip(u, abil, '科技提示'), true)
            h.eq(J.DzSetUnitAbilityBuildModel(u, abil, 'build.mdx', 1.5), true)
            local f = ctx.handle:rec_of(u).state.japi.unit_ability_fields[abil]
            h.eq(f.build_model, 'build.mdx')
            h.near(f.build_model_scale, 1.5)
            h.eq(f.tech_reach_tip, '科技提示')

            -- 导弹相关
            h.eq(J.DzSetUnitAbilityMissileArt(u, abil, 'missile.mdx'), true)
            h.eq(J.DzGetUnitAbilityMissileArt(u, abil), 'missile.mdx')
            h.eq(J.DzSetUnitAbilityMissileSpeed(u, abil, 900.0), true)
            h.near(J.DzGetUnitAbilityMissileSpeed(u, abil), 900.0)
            h.eq(J.DzSetUnitAbilityMissileArc(u, abil, 0.35), true)
            h.near(J.DzGetUnitAbilityMissileArc(u, abil), 0.35)
            h.eq(J.DzSetUnitAbilityMissileHoming(u, abil, true), true)
            h.eq(J.DzGetUnitAbilityMissileHoming(u, abil), true)
            h.eq(J.DzSetUnitAbilityMissileCount(u, abil, 3), true)
            h.eq(J.DzGetUnitAbilityMissileCount(u, abil), 3)
            h.eq(J.DzSetUnitAbilityMissileDamage(u, abil, 11.0, 22.0, 0, 0), true)
            h.near(J.DzGetUnitAbilityMissileDamage(u, abil), 11.0)
            h.near(J.DzGetUnitAbilityMissileMaxDamage(u, abil), 22.0)

            -- 禁用计数
            h.eq(J.DzSetUnitAbilityDisable(u, abil), true)
            h.eq(J.DzGetUnitAbilityDisabledCount(u, abil), 1)
            h.eq(J.DzGetUnitAbilityIsDisabled(u, abil), true)
            h.eq(J.DzSetUnitAbilityDisable(u, abil), true)
            h.eq(J.DzGetUnitAbilityDisabledCount(u, abil), 2)
            h.eq(J.DzSetUnitAbilityEnable(u, abil), true)
            h.eq(J.DzGetUnitAbilityDisabledCount(u, abil), 0)
            h.eq(J.DzGetUnitAbilityIsDisabled(u, abil), false)

            -- 技能书列表
            h.eq(J.DzSetUnitAbilitySpellBookList(u, abil, 'A000,A001', true), true)
            h.eq(J.DzGetUnitAbilitySpellBookList(u, abil), 'A000,A001')
            h.eq(J.DzSetUnitAbilitySpellBookAddAbility(u, abil, fourcc('A002')), true)
            h.match(J.DzGetUnitAbilitySpellBookList(u, abil), 'A002')
            h.eq(J.DzSetUnitAbilitySpellBookAddAbility(u, abil, fourcc('A002')), true)
            local sb = J.DzGetUnitAbilitySpellBookList(u, abil)
            local _, cnt = sb:gsub('A002', '')
            h.eq(cnt, 1, '重复添加同一技能不应重复写入')
            h.eq(J.DzSetUnitAbilitySpellBookRemoveAbility(u, abil, fourcc('A000')), true)
            sb = J.DzGetUnitAbilitySpellBookList(u, abil)
            h.eq(sb:find('A000', 1, true), nil)
            h.truthy(sb:find('A002', 1, true))

            -- 工程升级映射
            h.eq(J.DzSetUnitAbilityEngineeringUpgrade(u, abil, fourcc('AHds'), true), true)
            h.eq(J.DzGetUnitAbilityEngineeringUpgradeNewId(u, abil), fourcc('AHds'))
            h.eq(J.DzGetUnitAbilityEngineeringUpgradeOldId(u, fourcc('AHds')), abil)
            h.eq(J.DzSetUnitAbilityEngineeringUpgradeCancel(u, abil), true)
            h.eq(J.DzGetUnitAbilityEngineeringUpgradeNewId(u, abil), 0)
            h.eq(J.DzGetUnitAbilityEngineeringUpgradeOldId(u, fourcc('AHds')), 0)

            -- Update 递增更新序号
            local before = rt.ctx.japi.ability_update_seq or 0
            h.eq(J.DzSetUnitAbilityUpdate(u, abil), true)
            h.eq(rt.ctx.japi.ability_update_seq, before + 1)

            -- 技能等级 2 的 SLK 默认值（DataA2=400），未被覆盖的技能读等级对应的列
            local u2 = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            h.eq(C.UnitAddAbility(u2, abil), true)
            h.eq(C.SetUnitAbilityLevel(u2, abil, 2), 2)
            h.near(J.DzGetUnitAbilityDataA(u2, abil), 400.0)
            h.near(J.DzGetUnitAbilityRange(u2, abil), 800.0)

            -- 未知技能 → 安全默认
            h.eq(J.DzGetUnitAbilityArt(u2, 0), '')
            h.eq(J.DzGetUnitAbilityMissileCount(u2, 0), 0)
            h.eq(J.DzGetUnitAbilityTechReach(u2, 0), false)
            h.eq(J.DzGetUnitAbilityTargs(u2, 0), 0)
            h.near(J.DzGetUnitAbilityDataA(0, 0), 0.0)
            h.eq(J.DzSetUnitAbilityArea(0, 0, 1.0), false)
        end)
    end)

    h.test('JAPI扩展U: DzUnitFindAbility 句柄与 DzAbility* 状态', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local u = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            local abil = fourcc('AHhb')

            -- hfoo 的 abilList 是 Adef,Aihn，不含 AHhb，也未 UnitAddAbility
            h.eq(J.DzUnitFindAbility(u, abil), nil)
            h.eq(C.UnitAddAbility(u, abil), true)
            local h1 = J.DzUnitFindAbility(u, abil)
            h.truthy(h1, '已添加的技能应能查到句柄')
            h.eq(J.DzUnitFindAbility(u, abil), h1, '重复查找应返回同一句柄')
            h.eq(ctx.handle:rec_of(h1).type, 'ability')
            h.eq(J.EXGetAbilityId(h1), abil)
            h.eq(J.EXGetUnitAbilityLevel(h1), 1)
            h.eq(J.EXGetUnitAbility(u, abil), h1, '与 EXGetUnitAbility 共用缓存')

            local ast = ctx.handle:rec_of(h1).state
            h.eq(ast.owner_unit, u)
            J.DzAbilitySetStringData(h1, 'key', 'value')
            h.eq(ast.fields.key, 'value')
            h.eq(ast.string_data.key, 'value')

            -- 禁用/启用同步到单位的技能禁用计数
            J.DzAbilitySetEnable(h1, false, true)
            h.eq(ast.enabled, false)
            h.eq(ast.disabled, true)
            h.eq(ast.hide_ui, true)
            h.eq(J.DzGetUnitAbilityIsDisabled(u, abil), true)
            h.eq(J.DzGetUnitAbilityDisabledCount(u, abil), 1)
            J.DzAbilitySetEnable(h1, true, false)
            h.eq(ast.enabled, true)
            h.eq(J.DzGetUnitAbilityIsDisabled(u, abil), false)

            -- 结束冷却
            ast.cooldown = 9.0
            J.DzAttackAbilityEndCooldown(h1)
            h.near(ast.cooldown, 0.0)
            h.near(ast.states.cooldown, 0.0)

            -- 英雄 SLK 自带技能（heroAbilList）无需 UnitAddAbility 也能 FindAbility
            local hero = ctx:create_unit(p, fourcc('Hpal'), 0.0, 0.0, 0.0)
            local hs = J.DzUnitFindAbility(hero, fourcc('AHhb'))
            h.truthy(hs, 'Hpal 的 heroAbilList 包含 AHhb')
            h.eq(J.DzUnitFindAbility(hero, fourcc('ZZZZ')), nil)
            h.eq(J.DzUnitFindAbility(nil, abil), nil)
        end)
    end)

    h.test('JAPI扩展U: 单位字段 SLK 默认、Set 读回与开关状态', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local u = ctx:create_unit(p, fourcc('hfoo'), 10.0, 20.0, 0.0)
            local ust = ctx.handle:rec_of(u).state

            -- hfoo 的 SLK 默认值
            h.near(J.DzGetUnitBackSwing(u), 0.5)
            h.near(J.DzGetUnitCastPoint(u), 0.3)
            h.near(J.DzGetUnitCollisionSize(u), 31.0)
            h.near(J.DzGetUnitLifeRegen(u), 0.25)
            h.eq(J.DzGetUnitManaRegen(u), 0.0)
            h.near(J.DzGetUnitPojectileLaunchZ(u), 60.0)
            h.near(J.DzGetUnitPojectileLaunchY(u), 0.0)
            h.eq(J.DzGetUnitOverheadOffset(u), 0.0)
            h.near(J.DzGetUnitMaxSpeed(u), 270.0) -- hfoo maxSpd=0 → 当前移动速度
            h.near(J.DzGetUnitMinSpeed(u), 0.0)

            h.eq(J.DzSetUnitBackSwing(u, 0.75), true)
            h.near(J.DzGetUnitBackSwing(u), 0.75)
            h.eq(J.DzSetUnitCastPoint(u, 0.8), true)
            h.near(J.DzGetUnitCastPoint(u), 0.8)
            h.eq(J.DzSetUnitLifeRegen(u, 2.5), true)
            h.near(J.DzGetUnitLifeRegen(u), 2.5)
            h.near(ust.life_regen, 2.5)
            h.eq(J.DzSetUnitManaRegen(u, 1.25), true)
            h.near(J.DzGetUnitManaRegen(u), 1.25)
            h.eq(J.DzSetUnitMaxSpeed(u, 400.0, true), true)
            h.near(J.DzGetUnitMaxSpeed(u), 400.0)
            h.eq(ust.japi.max_speed_ignore_polymorph, true)
            h.eq(J.DzSetUnitMinSpeed(u, 100.0, false), true)
            h.near(J.DzGetUnitMinSpeed(u), 100.0)

            -- 位置
            h.eq(J.DzSetUnitXY(u, 123.5, -45.25), true)
            h.near(C.GetUnitX(u), 123.5)
            h.near(C.GetUnitY(u), -45.25)
            J.SetUnitPosition2(u, 7.5, 8.5)
            h.near(C.GetUnitX(u), 7.5)
            h.near(C.GetUnitY(u), 8.5)
            h.eq(J.DzSetUnitXY(0, 1.0, 2.0), false)

            -- 描述 / 选择缩放 / 透明度
            J.DzSetUnitDescription(u, '测试描述')
            h.eq(ust.description, '测试描述')
            J.DzSetUnitSelectScale(u, 1.5)
            h.near(ust.japi.select_scale, 1.5)
            J.DzUnitChangeAlpha(u, 128, true)
            h.eq(ust.vertex_color[4], 128)
            h.eq(ust.japi.alpha, 128)

            -- 控制开关 getter/setter
            J.DzSetUnitDisableControlOrder(u, true)
            h.eq(J.DzGetUnitDisableControlOrder(u), true)
            J.DzSetUnitDisableControlOrder(u, false)
            h.eq(J.DzGetUnitDisableControlOrder(u), false)
            J.DzSetUnitDisableLocalOrder(u, true)
            h.eq(J.DzGetUnitDisableLocalOrder(u), true)
            J.DzSetUnitHitIgnore(u, true)
            h.eq(ust.japi.hit_ignore, true)
            J.DzSetUnitPreselectUIVisible(u, false)
            h.eq(ust.japi.preselect_ui_visible, false)

            -- 攻击目标类型 / 计数 / 作为目标类型 / 目标允许判定
            J.DzSetUnitAttack1TargetType(u, 5)
            h.eq(J.DzGetUnitAttack1TargetType(u), 5)
            J.DzSetUnitAttack2TargetType(u, 9)
            h.eq(J.DzGetUnitAttack2TargetType(u), 9)
            J.DzSetUnitAsAttackTargetType(u, 2)
            h.eq(J.DzGetUnitAsAttackTargetType(u), 2)
            h.eq(J.CheckUnitTargetFlags(u, u, 2), true)
            h.eq(J.CheckUnitTargetFlags(u, u, 1), false)
            h.eq(J.CheckUnitTargetFlags(u, u, 3), true)
            h.eq(J.CheckUnitTargetFlags(0, u, 2), false)
            h.eq(J.DzSetUnitAttackTargetCount(u, 1, 3), true)
            h.eq(J.DzGetUnitAttackTargetCount(u, 1), 3)
            h.eq(J.DzGetUnitAttackTargetCount(u, 2), 1) -- hfoo 的 SLK targCount2=1
            -- 默认（未 Set）作为目标类型按 SLK：hfoo 地面 = 1
            local u2 = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            h.eq(J.DzGetUnitAsAttackTargetType(u2), 1)
            h.eq(J.DzGetUnitAttack1TargetType(u2), 0)
            h.eq(J.DzGetUnitAttackTargetCount(u2, 1), 1) -- targCount1=1

            -- 攻击速度：默认 1/cool1，SetUnitAttackSpeed 覆盖后读回
            h.near(J.GetUnitAttackSpeed(u), 1.0 / 1.35, 1e-6)
            J.SetUnitAttackSpeed(u, 2.0)
            h.near(J.GetUnitAttackSpeed(u), 2.0)

            -- 控制状态
            J.DzUnitSetMoveType(u, 'fly')
            h.eq(ust.flying, true)
            h.eq(ust.move_type, 'fly')
            J.DzUnitSilence(u, true)
            h.eq(ust.silenced, true)
            J.DzUnitDisableAttack(u, true)
            h.eq(ust.disable_attack, true)
            J.DzUnitDisableInventory(u, true)
            h.eq(ust.disable_inventory, true)
            J.SetUnitAutoAttack(u, false)
            h.eq(ust.auto_attack, false)
            J.DzUnitSetCanSelect(u, false)
            h.eq(ust.selectable, false)
            J.DzUnitSetTargetable(u, false)
            h.eq(ust.targetable, false)
            J.SetUnitGhostVisible(u, true, true)
            h.eq(ust.ghost_visible, true)
            h.eq(ust.japi.ghost_walkthru, true)
            h.eq(ust.japi.ghost_buildable, true)
            J.SetUnitWindWalk(u, true)
            h.eq(ust.wind_walk, true)
            h.eq(ust.japi.wind_walk_walkthru, true)
            J.SetUnitWindWalkBlock(u, true)
            h.eq(ust.wind_walk_block, true)
        end)
    end)

    h.test('JAPI扩展U: 英雄主属性（0=STR 1=AGI 2=INT）读写', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local hero = ctx:create_unit(p, fourcc('Hpal'), 0.0, 0.0, 0.0)

            h.eq(J.DzGetHeroPrimaryAttributeType(hero), 0) -- Hpal Primary=STR
            h.eq(J.DzGetHeroPrimaryAttribute(hero, false), 22)
            h.eq(J.DzGetHeroPrimaryAttribute(hero, true), 22)
            h.near(J.DzGetHeroPrimaryAttributePlus(hero, 0), 2.7)
            h.near(J.DzGetHeroPrimaryAttributePlus(hero, 1), 1.5)
            h.near(J.DzGetHeroPrimaryAttributePlus(hero, 2), 1.8)

            h.eq(J.DzSetHeroPrimaryAttribute(hero, 50), true)
            h.eq(J.DzGetHeroPrimaryAttribute(hero, false), 50)

            h.eq(J.DzSetHeroPrimaryAttributeType(hero, 2, true), true)
            h.eq(J.DzGetHeroPrimaryAttributeType(hero), 2)
            h.eq(J.DzGetHeroPrimaryAttribute(hero, false), 17) -- Hpal INT=17

            local level = C.GetHeroLevel(hero)
            h.eq(J.DzSetHeroPrimaryAttributePlus(hero, 2, 4.0, true), true)
            h.near(J.DzGetHeroPrimaryAttributePlus(hero, 2), 4.0)
            h.eq(J.DzGetHeroPrimaryAttribute(hero, false), 17, 'keep_current_bonus=true 保留当前值')

            h.eq(J.DzSetHeroPrimaryAttributePlus(hero, 2, 5.0, false), true)
            -- 上一次 keep_current_bonus=true 已把成长从 1.8 改成 4.0，所以这次增量是 5.0-4.0
            local expected = math.floor(17 + (5.0 - 4.0) * (level - 1) + 0.5)
            h.eq(J.DzGetHeroPrimaryAttribute(hero, false), expected)

            -- 无效句柄 / 非法属性下标
            h.eq(J.DzGetHeroPrimaryAttribute(nil, false), 0)
            h.eq(J.DzGetHeroPrimaryAttributeType(nil), 0)
            h.near(J.DzGetHeroPrimaryAttributePlus(nil, 0), 0.0)
            h.near(J.DzGetHeroPrimaryAttributePlus(hero, 9), 0.0)
            h.eq(J.DzSetHeroPrimaryAttribute(nil, 1), false)
            h.eq(J.DzSetHeroPrimaryAttributeType(nil, 1, true), false)
            h.eq(J.DzSetHeroPrimaryAttributeType(hero, 9, true), false)
            h.eq(J.DzSetHeroPrimaryAttributePlus(nil, 1, 2.0, true), false)
            h.eq(J.DzSetHeroPrimaryAttributePlus(hero, 9, 2.0, true), false)

            -- 非英雄单位：安全默认
            local u = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            h.eq(J.DzGetHeroPrimaryAttributeType(u), 0)
            h.eq(J.DzGetHeroPrimaryAttribute(u, false), 0)
            h.near(J.DzGetHeroPrimaryAttributePlus(u, 0), 0.0)
        end)
    end)

    h.test('JAPI扩展U: 命令队列、DzUnitOrders* 与 IsUnitIdle', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local u = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            local ust = ctx.handle:rec_of(u).state

            h.eq(J.DzUnitOrdersCount(u), 0)
            h.eq(J.IsUnitIdle(u), true)
            h.eq(C.IssuePointOrder(u, 'move', 10.0, 20.0), true)
            h.eq(J.DzUnitOrdersCount(u), 1, '当前命令计 1 条')
            h.eq(J.IsUnitIdle(u), false)
            h.eq(J.DzUnitOrdersCount(0), 0)
            h.eq(J.IsUnitIdle(0), false)

            -- 队列：当前命令 + 3 条排队
            ust.orders = { { id = 1 }, { id = 2 }, { id = 3 } }
            h.eq(J.DzUnitOrdersCount(u), 4)
            J.DzUnitOrdersReverse(u)
            h.eq(ust.orders[1].id, 3)
            h.eq(ust.orders[2].id, 2)
            h.eq(ust.orders[3].id, 1)

            J.DzUnitOrdersClear(u, true)
            h.eq(#ust.orders, 0, 'onlyQueued=true 只清排队')
            h.eq(J.DzUnitOrdersCount(u), 1, '当前命令保留')
            h.eq(J.IsUnitIdle(u), false)

            J.DzUnitOrdersForceStop(u, true)
            h.eq(J.DzUnitOrdersCount(u), 0)
            h.eq(ust.order_id, 0)
            h.eq(J.IsUnitIdle(u), true)

            -- Exec：无当前命令时把队首提为当前命令并计数
            ust.orders = { { id = 7 }, { id = 8 } }
            ust.order = nil
            ust.order_id = 0
            J.DzUnitOrdersExec(u)
            h.eq(ust.orders_exec_count, 1)
            h.eq(ust.order.id, 7)
            h.eq(ust.order_id, 7)
            h.eq(J.DzUnitOrdersCount(u), 2)
            h.eq(J.IsUnitIdle(u), false)

            J.DzUnitOrdersClear(u, false)
            h.eq(J.DzUnitOrdersCount(u), 0)
            h.eq(J.IsUnitIdle(u), true)
            -- nil 句柄安全
            J.DzUnitOrdersClear(nil, false)
            J.DzUnitOrdersExec(nil)
            J.DzUnitOrdersReverse(nil)
            J.DzUnitOrdersForceStop(nil, true)
        end)
    end)

    h.test('JAPI扩展U: DzKillUnit 返回 8 个布尔并真正杀死单位', function()
        with_runtime(function(rt, J, C, ctx)
            local p = ctx:player(0)
            local victim = ctx:create_unit(p, fourcc('hfoo'), 0.0, 0.0, 0.0)
            local killer = ctx:create_unit(p, fourcc('hfoo'), 50.0, 50.0, 0.0)
            local res = table.pack(J.DzKillUnit(victim, killer))
            h.eq(res.n, 8, '按 db 签名返回 8 个 boolean')
            h.eq(res[1], true)  -- 成功击杀
            h.eq(res[2], true)  -- 击杀前存活
            h.eq(res[3], false) -- 非英雄
            h.eq(res[4], false) -- 非建筑
            h.eq(res[5], false) -- 非幻象
            h.eq(res[6], true)  -- 有主人
            h.eq(res[7], true)  -- 击杀者有效
            h.eq(res[8], true)  -- 已派发死亡事件

            local vst = ctx.handle:rec_of(victim).state
            h.eq(vst.alive, false)
            h.near(vst.hp, 0.0)
            h.eq(ctx.handle:rec_of(killer).state.alive, true, '击杀者不应受影响')

            local dead = table.pack(J.DzKillUnit(victim, killer))
            h.eq(dead.n, 8)
            h.eq(dead[1], false, '已死亡单位不再算击杀成功')
            h.eq(dead[2], false, '已死亡单位不再算击杀成功')
            h.eq(dead[8], false)

            local invalid = table.pack(J.DzKillUnit(nil, nil))
            h.eq(invalid.n, 8)
            for i = 1, 8 do h.eq(invalid[i], false) end

            -- 英雄标志
            local hero = ctx:create_unit(p, fourcc('Hpal'), 0.0, 0.0, 0.0)
            local hres = table.pack(J.DzKillUnit(hero, nil))
            h.eq(hres[1], true)
            h.eq(hres[3], true, 'Hpal 是英雄')
            h.eq(hres[7], false, '无击杀者')

            -- 幻象与放置检查
            local ill = J.DzUnitCreateIllusion(p, fourcc('hfoo'), 5.0, 6.0, 90.0)
            h.truthy(ill)
            h.eq(ctx.handle:is_valid(ill), true)
            local ist = ctx.handle:rec_of(ill).state
            h.near(ist.x, 5.0)
            h.near(ist.y, 6.0)
            h.near(ist.facing, 90.0)
            h.eq(ist.japi.illusion, true)
            local ill2 = J.DzUnitCreateIllusionFromUnit(killer)
            h.truthy(ill2)
            local ist2 = ctx.handle:rec_of(ill2).state
            h.eq(ist2.japi.illusion, true)
            h.eq(ist2.type_id, fourcc('hfoo'))
            h.eq(J.DzUnitCreateIllusionFromUnit(nil), nil)
            h.eq(J.DzUnitCreateIllusion(nil, fourcc('hfoo'), 0.0, 0.0, 0.0), nil)

            h.eq(J.DzUnitCanPlaceAround(killer, 1.0, 2.0), true)
            h.eq(J.DzUnitCanPlaceAround(0, 1.0, 2.0), false)
            h.eq(J.DzUnitCanPlaceAround(nil, 1.0, 2.0), false)
        end)
    end)

    h.test('JAPI扩展U: Set*Field* 字段表、数据缓存与背包状态', function()
        with_runtime(function(rt, J, C, ctx)
            local uid = fourcc('hfoo')
            h.eq(J.SetUnitFieldInteger(uid, 7, 42), true)
            h.eq(J.SetUnitFieldReal(uid, 8, 1.5), true)
            h.eq(J.SetUnitFieldString(uid, 9, 'abc'), true)
            h.eq(J.EXGetUnitInteger(uid, 7), 42)
            h.near(J.EXGetUnitReal(uid, 8), 1.5)
            h.eq(J.EXGetUnitString(uid, 9), 'abc')
            h.eq(rt.ctx.japi.unitFields[uid].ints[7], 42)
            h.near(rt.ctx.japi.unitFields[uid].reals[8], 1.5)
            h.eq(rt.ctx.japi.unitFields[uid].strs[9], 'abc')

            local aid = fourcc('AHhb')
            h.eq(J.SetAbilityFieldInteger(aid, 10, 2, 77), true)
            h.eq(J.SetAbilityFieldReal(aid, 11, 1, 2.5), true)
            h.eq(J.SetAbilityFieldString(aid, 12, 1, '技能名'), true)
            h.eq(rt.ctx.japi.abilityFields[aid][10][2], 77)
            h.near(rt.ctx.japi.abilityFields[aid][11][1], 2.5)
            h.eq(rt.ctx.japi.abilityFields[aid][12][1], '技能名')
            h.eq(J.EXGetAbilityString(aid, 1, 12), '技能名')

            local bid = fourcc('BHds')
            h.eq(J.SetBuffFieldInteger(bid, 1, 3), true)
            h.eq(J.SetBuffFieldReal(bid, 2, 4.5), true)
            h.eq(J.SetBuffFieldString(bid, 3, 'buff'), true)
            h.eq(rt.ctx.japi.buffFields[bid].ints[1], 3)
            h.near(rt.ctx.japi.buffFields[bid].reals[2], 4.5)
            h.eq(rt.ctx.japi.buffFields[bid].strs[3], 'buff')
            h.eq(J.EXGetBuffDataString(bid, 3), 'buff')

            -- 单位数据缓存 / UI 等级数组
            J.DzSetUnitDataCacheInteger(uid, 5, 2, 9)
            h.eq(rt.ctx.japi.unitDataCache[uid][5][2], 9)
            J.DzUnitUIAddLevelArrayInteger(uid, 5, 3, 11)
            h.eq(rt.ctx.japi.unitUILevelArray[uid][5][3], 11)

            -- 背包界面管理
            h.eq(J.DzGetInventoryMaxSize(), 6)
            h.eq(J.DzStartManageInventory(8), true)
            h.eq(J.DzGetInventoryMaxSize(), 8)
            h.eq(J.DzSetInventoryHotkey(0, 'Q'), true)
            h.eq(rt.ctx.japi.inventory.hotkeys[0], 'Q')
            h.eq(J.DzGetInventoryDropSlotOrderID(2), 2)
            h.eq(J.DzGetInventoryUseSlotOrderID(3), 3)

            -- 平台内存/事件补丁类
            J.SetHeroLevels(nil)
            h.eq(rt.ctx.japi.hero_levels_set, false)
            h.eq(J.DzFixUnitEventMemoryLeak() == nil, true)
            h.eq(rt.ctx.japi.unit_event_memory_leak_fixed, 1)
        end)
    end)
end

return define
