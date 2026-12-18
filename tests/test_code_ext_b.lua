-- tests/test_code_ext_b.lua — jass.code 扩展 B（Blizzard.j 缺失函数 291 个）覆盖与行为测试
--
-- 运行（项目根目录）：
--   bin\lua53.exe tests\run.lua code扩展B
--
-- 说明：A 组（code_ext_a.lua）与本模块互相调用对方的 jass.code helper（通过 api:impl_of 在调用时
-- 解析）；本测试只验证 B 组 291 个函数的注册与行为，不依赖 A 组内部实现细节。
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'

    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    local function state(rt, handle)
        return rt.ctx.handle:state(handle)
    end

    local function count_units(rt, player, type_id)
        local n = 0
        local pid = player and rt.ctx.handle:id_of(player)
        for _, rec in rt.ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if not pid or (st.owner and rt.ctx.handle:id_of(st.owner) == pid) then
                if not type_id or st.type_id == type_id then n = n + 1 end
            end
        end
        return n
    end

    local function find_unit(rt, player, type_id)
        local pid = player and rt.ctx.handle:id_of(player)
        for unit, rec in rt.ctx.handle:iter_alive 'unit' do
            local st = rec.state
            if st.type_id == type_id and (not pid or (st.owner and rt.ctx.handle:id_of(st.owner) == pid)) then
                return unit
            end
        end
        return nil
    end

    local function clear_units(rt)
        local C = rt.api.modules['jass.common']
        local list = {}
        for unit in rt.ctx.handle:iter_alive 'unit' do list[#list + 1] = unit end
        for _, unit in ipairs(list) do C.RemoveUnit(unit) end
    end

    local function clear_items(rt)
        local C = rt.api.modules['jass.common']
        local list = {}
        for item in rt.ctx.handle:iter_alive 'item' do list[#list + 1] = item end
        for _, item in ipairs(list) do C.RemoveItem(item) end
    end

    local function messages_text(rt)
        local parts = {}
        for _, entry in ipairs(rt.ctx.messages or {}) do
            parts[#parts + 1] = tostring(entry.text)
        end
        return table.concat(parts, '\n')
    end

    -----------------------------------------------------------------------
    -- 1. 覆盖：291 个名字全部有独立注册
    -----------------------------------------------------------------------
    h.test('code扩展B: 291 个分配函数全部独立注册（不是通用层 stub）', function()
        local rt = h.runtime()
        local f = assert(io.open(SIM_ROOT .. '/logs/assign_code_b.txt', 'rb'))
        local names = {}
        for line in f:lines() do
            local name = line:gsub('\r', ''):gsub('^%s+', ''):gsub('%s+$', '')
            if name ~= '' then names[#names + 1] = name end
        end
        f:close()
        h.eq(#names, 291, '分配名单数量')
        local seen, unique = {}, 0
        for _, name in ipairs(names) do
            local impl = rt.api:impl_of('jass.code', name)
            h.truthy(type(impl) == 'function', name .. ' 应有独立实现')
            if not seen[impl] then
                seen[impl] = true
                unique = unique + 1
            end
        end
        h.eq(unique, 291, '291 个名字应映射到 291 个独立闭包')
        -- 走模块 wrapper 调用一个 B 组薄包装，确认不会落到通用层
        rt.api.modules['jass.code'].MultiboardAllowDisplayBJ(true)
        rt.api.modules['jass.code'].MeleeStartingVisibility()
        h.eq(rt.api.stub_stats['jass.code.MultiboardAllowDisplayBJ'], nil, '不应记录 stub')
        h.eq(rt.api.stub_stats['jass.code.MeleeStartingVisibility'], nil, '不应记录 stub')
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 2. Melee：种族起手单位、英雄令牌、随机英雄、血精灵/暗夜/亡灵布局
    -----------------------------------------------------------------------
    h.test('code扩展B: MeleeStartingUnits* 四族起手布局、英雄令牌与随机英雄', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0, p12 = C.Player(0), C.Player(12)

        -- 人族（有矿）：城镇大厅 + 5 农民 + Amic
        local mine = C.CreateUnit(p12, fourcc('ngol'), 100, 0, 0)
        local loc = C.Location(200, 0)
        B.MeleeStartingUnitsForPlayer(h.const(rt, 'RACE_HUMAN'), p0, loc, false)
        h.eq(count_units(rt, p0), 6, '人族单位总数')
        h.eq(count_units(rt, p0, fourcc('htow')), 1, '城镇大厅')
        h.eq(count_units(rt, p0, fourcc('hpea')), 5, '农民数量')
        local town = find_unit(rt, p0, fourcc('htow'))
        h.truthy(town, '应找到城镇大厅')
        h.eq(C.GetUnitAbilityLevel(town, fourcc('Amic')), 1, '城镇大厅应有 Amic')
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 兽族（无矿）：大厅 + 5 苦工；非随机英雄模式给 1 个英雄令牌
        loc = C.Location(6000, 6000)
        B.MeleeStartingUnitsOrc(p0, loc, true, false, false)
        h.eq(count_units(rt, p0, fourcc('ogre')), 1, '兽族大厅')
        h.eq(count_units(rt, p0, fourcc('opeo')), 5, '苦工数量')
        h.eq(count_units(rt, p0), 6, '无矿兽族总数')
        h.eq(C.GetPlayerState(p0, h.const(rt, 'PLAYER_STATE_RESOURCE_HERO_TOKENS')), 1, '英雄令牌')
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 随机英雄模式：多一个英雄单位
        C.SetMapFlag(h.const(rt, 'MAP_RANDOM_HERO'), true)
        loc = C.Location(6000, 6000)
        B.MeleeStartingUnitsOrc(p0, loc, true, false, false)
        h.eq(count_units(rt, p0), 7, '随机英雄兽族总数')
        local heroes = 0
        for unit, rec in ctx.handle:iter_alive 'unit' do
            if rec.state.owner and ctx.handle:id_of(rec.state.owner) == ctx.handle:id_of(p0)
                and C.IsUnitType(unit, h.const(rt, 'UNIT_TYPE_HERO')) then
                heroes = heroes + 1
            end
        end
        h.eq(heroes, 1, '随机英雄应恰好 1 个')
        C.SetMapFlag(h.const(rt, 'MAP_RANDOM_HERO'), false)
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 亡灵（有矿）：通灵塔 + 被腐化的金矿 + 食尸鬼 + 3 侍僧；bj_ghoul[0] 记录；金矿资源保留
        mine = C.CreateUnit(p12, fourcc('ngol'), 100, 0, 0)
        C.SetResourceAmount(mine, 1500)
        loc = C.Location(200, 0)
        B.MeleeStartingUnitsUndead(p0, loc, false, false, false)
        h.eq(count_units(rt, p0, fourcc('unpl')), 1, '通灵塔')
        h.eq(count_units(rt, p0, fourcc('ugol')), 1, '被腐化的金矿')
        h.eq(count_units(rt, p0, fourcc('ugho')), 1, '食尸鬼')
        h.eq(count_units(rt, p0, fourcc('uaco')), 3, '侍僧')
        h.eq(count_units(rt, p0), 6, '亡灵总数')
        local new_mine = find_unit(rt, p0, fourcc('ugol'))
        h.eq(C.GetResourceAmount(new_mine), 1500, '腐化金矿应保留资源量')
        local ghouls = rawget(_G, 'bj_ghoul')
        h.truthy(type(ghouls) == 'table' and ghouls[0] ~= nil, 'bj_ghoul[0] 应记录食尸鬼')
        h.eq(ghouls[0], find_unit(rt, p0, fourcc('ugho')), 'bj_ghoul[0] 指向食尸鬼')
        local world = ctx.game.world
        h.truthy(world and world.blight and #world.blight.ops >= 1, '应记录 SetBlightLoc 调用')
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 暗夜精灵（有矿）：生命之树 + 5 小精灵，并下达 entangleinstant
        mine = C.CreateUnit(p12, fourcc('ngol'), 100, 0, 0)
        loc = C.Location(200, 0)
        B.MeleeStartingUnitsNightElf(p0, loc, false, false, false)
        h.eq(count_units(rt, p0, fourcc('etol')), 1, '生命之树')
        h.eq(count_units(rt, p0, fourcc('ewsp')), 5, '小精灵数量')
        local tree = find_unit(rt, p0, fourcc('etol'))
        h.eq(state(rt, tree).order and state(rt, tree).order.name, 'entangleinstant', '生命之树缠绕金矿指令')
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 未知种族：12 只绵羊 + 英雄令牌
        loc = C.Location(0, 0)
        B.MeleeStartingUnitsUnknownRace(C.Player(2), loc, true, false, false)
        h.eq(count_units(rt, C.Player(2), fourcc('nshe')), 12, '绵羊数量')
        h.eq(C.GetPlayerState(C.Player(2), h.const(rt, 'PLAYER_STATE_RESOURCE_HERO_TOKENS')), 1, '未知种族英雄令牌')
        C.RemoveLocation(loc)
        clear_units(rt)

        -- 未识别种族：什么也不做
        loc = C.Location(0, 0)
        B.MeleeStartingUnitsForPlayer(99, p0, loc, false)
        h.eq(count_units(rt), 0, '未识别种族不应创建单位')
        C.RemoveLocation(loc)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    h.test('code扩展B: Melee 可见性、用户判定、英雄筛选器与触发器动作', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local p0, p4 = C.Player(0), C.Player(4)

        B.MeleeStartingVisibility()
        h.eq(rawget(_G, 'GetTimeOfDay')(), rawget(_G, 'bj_MELEE_STARTING_TOD'), '开始时间设为 8 点')

        h.truthy(B.MeleeWasUserPlayer(p0), '玩家 0 是用户')
        h.falsy(B.MeleeWasUserPlayer(p4), '电脑玩家不是用户')

        local foot = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        rt.ctx.filter_unit = foot
        h.falsy(B.MeleeTrainedUnitIsHeroBJFilter(), '步兵不是英雄')
        h.truthy(B.UnitAddTypeBJ(h.const(rt, 'UNIT_TYPE_HERO'), foot), 'UnitAddTypeBJ 添加英雄类型')
        rt.ctx.filter_unit = foot
        h.truthy(B.MeleeTrainedUnitIsHeroBJFilter(), '加了英雄类型后筛选器为真')
        h.truthy(B.UnitRemoveTypeBJ(h.const(rt, 'UNIT_TYPE_HERO'), foot), 'UnitRemoveTypeBJ 移除英雄类型')
        rt.ctx.filter_unit = foot
        h.falsy(B.MeleeTrainedUnitIsHeroBJFilter(), '移除英雄类型后筛选器为假')

        -- 无事件上下文时 MeleeTriggerAction* 应安全返回（不崩溃）
        h.truthy(pcall(B.MeleeTriggerActionAllianceChange), 'MeleeTriggerActionAllianceChange 可调用')
        h.truthy(pcall(B.MeleeTriggerActionUnitDeath), 'MeleeTriggerActionUnitDeath 可调用')
        h.truthy(pcall(B.MeleeTriggerActionConstructCancel), 'MeleeTriggerActionConstructCancel 可调用')
        h.truthy(pcall(B.MeleeTriggerActionUnitConstructionStart), 'MeleeTriggerActionUnitConstructionStart 可调用')
        h.truthy(pcall(B.MeleeTriggerActionPlayerDefeated), 'MeleeTriggerActionPlayerDefeated 无事件安全')
        h.truthy(pcall(B.MeleeTriggerActionPlayerLeft), 'MeleeTriggerActionPlayerLeft 无事件安全')

        C.RemoveUnit(foot)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 3. Multiboard*BJ
    -----------------------------------------------------------------------
    h.test('code扩展B: Multiboard*BJ 行列/单格/全部格/颜色/宽度/图标与显示控制', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local mb = C.CreateMultiboard()
        C.MultiboardSetRowCount(mb, 2)
        C.MultiboardSetColumnCount(mb, 3)

        B.MultiboardSetTitleTextColorBJ(mb, 100, 50, 0, 20)
        local tc = state(rt, mb).title_color
        h.eq(tc.r, 255, '标题红')
        h.eq(tc.g, 127, '标题绿')
        h.eq(tc.b, 0, '标题蓝')
        h.eq(tc.a, 204, '标题透明度（100-20=80%）')

        B.MultiboardSetItemValueBJ(mb, 0, 0, 'all cells')
        B.MultiboardSetItemStyleBJ(mb, 0, 0, true, false)
        B.MultiboardSetItemWidthBJ(mb, 0, 0, 50)
        B.MultiboardSetItemColorBJ(mb, 0, 0, 100, 0, 0, 0)
        B.MultiboardSetItemIconBJ(mb, 0, 0, 'icon.blp')
        local items = state(rt, mb).items
        h.eq(items[0][0].value, 'all cells', '单元格 (0,0)')
        h.eq(items[1][2].value, 'all cells', '单元格 (1,2) 也被覆盖')
        h.eq(items[1][0].show_value, true, 'showValue')
        h.eq(items[0][2].show_icon, false, 'showIcon')
        h.near(items[0][0].width, 0.5, 1e-9, '宽度按百分比 /100')
        h.eq(items[1][2].icon, 'icon.blp', '图标')
        h.eq(items[0][1].value_color.r, 255, '颜色红')
        h.eq(items[0][1].value_color.g, 0, '颜色绿')
        h.eq(items[0][1].value_color.a, 255, '透明度 0% -> alpha 255')

        -- 单行/单列：列 2、行 1（1 基）→ 内部 [0][1]
        B.MultiboardSetItemValueBJ(mb, 2, 1, 'only cell')
        h.eq(items[0][1].value, 'only cell', '指定列/行')
        h.eq(items[0][0].value, 'all cells', '其他格不被覆盖')
        -- 单列全部行
        B.MultiboardSetItemStyleBJ(mb, 0, 2, false, true)
        h.eq(items[1][0].show_value, false, '单行全部列 showValue')
        h.eq(items[1][0].show_icon, true, '单行全部列 showIcon')
        h.eq(items[0][0].show_value, true, '第 1 行不受影响')

        B.MultiboardDisplayBJ(true, mb)
        h.eq(state(rt, mb).shown, true, '显示')
        B.MultiboardMinimizeBJ(true, mb)
        h.eq(state(rt, mb).minimized, true, '最小化')
        B.MultiboardAllowDisplayBJ(false)
        h.eq(C.IsMultiboardDisplayed(mb), false, 'AllowDisplay false 抑制显示')
        B.MultiboardAllowDisplayBJ(true)
        h.eq(C.IsMultiboardDisplayed(mb), true, 'AllowDisplay true 恢复显示')

        C.DestroyMultiboard(mb)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 4. Select* 与本地玩家门控
    -----------------------------------------------------------------------
    h.test('code扩展B: Select* 选中/清除/本地玩家门控与 SelectGroupBJEnum', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local p0, p1 = C.Player(0), C.Player(1)
        local u1 = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        local u2 = C.CreateUnit(p0, fourcc('hfoo'), 100, 0, 0)
        local u3 = C.CreateUnit(p0, fourcc('hfoo'), 200, 0, 0)

        B.SelectUnitSingle(u1)
        h.eq(state(rt, u1).selected, true, 'SelectUnitSingle 选中')
        h.eq(state(rt, u2).selected, false, '同组其他单位未选中')
        B.SelectUnitAdd(u2)
        h.eq(state(rt, u2).selected, true, 'SelectUnitAdd')
        B.SelectUnitRemove(u1)
        h.eq(state(rt, u1).selected, false, 'SelectUnitRemove')

        B.SelectUnitAddForPlayer(u1, p1)
        h.eq(state(rt, u1).selected, false, '非本地玩家 SelectUnitAddForPlayer 不生效')
        B.SelectUnitAddForPlayer(u1, p0)
        h.eq(state(rt, u1).selected, true, '本地玩家 SelectUnitAddForPlayer 生效')

        B.SelectUnitForPlayerSingle(u3, p1)
        h.eq(state(rt, u3).selected, false, '非本地玩家 SelectUnitForPlayerSingle 不生效')
        h.eq(state(rt, u2).selected, true, '非本地玩家不清除现有选择')
        B.SelectUnitForPlayerSingle(u3, p0)
        h.eq(state(rt, u3).selected, true, '本地玩家 SelectUnitForPlayerSingle 选中')
        h.eq(state(rt, u1).selected, false, 'SelectUnitForPlayerSingle 先清空')
        h.eq(state(rt, u2).selected, false, 'SelectUnitForPlayerSingle 先清空 2')
        B.SelectUnitRemoveForPlayer(u3, p1)
        h.eq(state(rt, u3).selected, true, '非本地玩家 SelectUnitRemoveForPlayer 不生效')
        B.SelectUnitRemoveForPlayer(u3, p0)
        h.eq(state(rt, u3).selected, false, '本地玩家 SelectUnitRemoveForPlayer 生效')

        local group = C.CreateGroup()
        C.GroupClear(group)
        C.GroupAddUnit(group, u1)
        C.GroupAddUnit(group, u2)
        C.ForGroup(group, B.SelectGroupBJEnum)
        h.eq(state(rt, u1).selected, true, 'SelectGroupBJEnum 选中 u1')
        h.eq(state(rt, u2).selected, true, 'SelectGroupBJEnum 选中 u2')
        h.eq(state(rt, u3).selected, false, 'SelectGroupBJEnum 不选 u3')
        C.DestroyGroup(group)

        C.RemoveUnit(u1)
        C.RemoveUnit(u2)
        C.RemoveUnit(u3)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 5. QueuedTrigger* 与 PostTriggerExecuteBJ
    -----------------------------------------------------------------------
    h.test('code扩展B: QueuedTrigger 队列/条件/清空与 PostTriggerExecuteBJ', function()
        local rt = h.runtime()
        rt:run_source([=[
            TEST = { log = {}, allow = false }
            local function mk(name)
                local t = jass.CreateTrigger()
                jass.TriggerAddAction(t, function() TEST.log[#TEST.log + 1] = name end)
                return t
            end
            TEST.t1 = mk('t1')
            TEST.t2 = mk('t2')
            TEST.cond = jass.CreateTrigger()
            jass.TriggerAddCondition(TEST.cond, function() return TEST.allow end)
            jass.TriggerAddAction(TEST.cond, function() TEST.log[#TEST.log + 1] = 'cond' end)

            TEST.add1 = jass.QueuedTriggerAddBJ(TEST.t1, false)
            TEST.count1 = jass.QueuedTriggerCountBJ()
            TEST.add2 = jass.QueuedTriggerAddBJ(TEST.t2, false)
            TEST.count2 = jass.QueuedTriggerCountBJ()
            TEST.idx_t2 = jass.QueuedTriggerGetIndex(TEST.t2)
            jass.QueuedTriggerCheck()
            jass.QueuedTriggerDoneBJ()
            TEST.count3 = jass.QueuedTriggerCountBJ()
            jass.QueuedTriggerDoneBJ()
            TEST.count4 = jass.QueuedTriggerCountBJ()

            jass.QueuedTriggerAddBJ(TEST.t1, false)
            jass.QueuedTriggerAddBJ(TEST.t2, false)
            jass.QueuedTriggerRemoveBJ(TEST.t2)
            TEST.count5 = jass.QueuedTriggerCountBJ()
            TEST.idx_t1 = jass.QueuedTriggerGetIndex(TEST.t1)
            jass.QueuedTriggerClearInactiveBJ()
            TEST.count6 = jass.QueuedTriggerCountBJ()
            jass.QueuedTriggerClearBJ()
            TEST.count7 = jass.QueuedTriggerCountBJ()

            TEST.allow = false
            jass.QueuedTriggerAddBJ(TEST.cond, true)
            TEST.count8 = jass.QueuedTriggerCountBJ()
            TEST.allow = true
            jass.QueuedTriggerAddBJ(TEST.cond, true)
            TEST.count9 = jass.QueuedTriggerCountBJ()
            TEST.allow = false
            TEST.post_false = jass.PostTriggerExecuteBJ(TEST.cond, true)
            TEST.allow = true
            TEST.post_true = jass.PostTriggerExecuteBJ(TEST.cond, true)
            jass.QueuedTriggerClearBJ()
            TEST.count_after_clear = jass.QueuedTriggerCountBJ()
        ]=])
        local T = rawget(_G, 'TEST')
        h.truthy(T.add1 and T.add2, '入队返回 true')
        h.eq(T.count1, 1, '首个触发器立即执行且留在队列里等待 Done')
        h.eq(T.count2, 2, '第二个触发器等第一个 Done')
        h.eq(T.idx_t2, 1, 'QueuedTriggerGetIndex 0 基下标')
        h.eq(T.count3, 1, 'Done 后执行下一个')
        h.eq(T.count4, 0, '再次 Done 清空')
        h.eq(T.count5, 1, 'QueuedTriggerRemoveBJ 移除未执行项')
        h.eq(T.idx_t1, 0, 't1 在队首')
        h.eq(T.count6, 1, 'ClearInactiveBJ 保留正在执行的那一个')
        h.eq(T.count7, 0, 'ClearBJ 清空')
        h.eq(T.count8, 0, '条件为 false 时 TriggerExecuteBJ 不执行并从队列移除')
        h.eq(T.count9, 1, '条件为 true 时执行并保留在队列')
        h.eq(T.post_false, false, 'PostTriggerExecuteBJ 条件不满足返回 false')
        h.eq(T.post_true, true, 'PostTriggerExecuteBJ 条件满足返回 true')
        h.eq(T.count_after_clear, 0, '收尾 ClearBJ')
        h.eq(table.concat(T.log, ','), 't1,t2,t1,cond', '执行顺序')

        h.match(messages_text(rt), 'TrigQueue%s+Check', 'QueuedTriggerCheck 输出诊断文本')
        h.match(messages_text(rt), 'q%[0%]=x q%[1%]=x %(2 total%)', 'QueuedTriggerCheck 明细')

        local timeout = rawget(_G, 'bj_queuedExecTimeoutTimer')
        h.truthy(timeout, '应创建队列超时计时器')
        h.eq(state(rt, timeout).timeout, rawget(_G, 'bj_QUEUED_TRIGGER_TIMEOUT'), '超时时间')
        h.eq(state(rt, timeout).paused, true, 'Clear 后计时器已暂停')

        rt:advance(0)
        h.eq(table.concat(T.log, ','), 't1,t2,t1,cond,cond', 'PostTriggerExecuteBJ 的零延迟触发执行动作')

        rt:run_source([=[
            jass.DestroyTrigger(TEST.t1)
            jass.DestroyTrigger(TEST.t2)
            jass.DestroyTrigger(TEST.cond)
        ]=])
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 6. 声音 / 音乐
    -----------------------------------------------------------------------
    h.test('code扩展B: PlaySound*/PlayMusic*/SetSound*/SetMusic* 状态转发', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx

        local s = C.CreateSound('a.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(s, 1000)
        B.PlaySoundBJ(s)
        h.eq(rawget(_G, 'bj_lastPlayedSound'), s, 'PlaySoundBJ 记录 bj_lastPlayedSound')
        h.eq(state(rt, s).playing, true, 'PlaySoundBJ 开始播放')
        B.SetSoundVolumeBJ(s, 50)
        h.eq(state(rt, s).volume, 63, 'SetSoundVolumeBJ 百分比 -> 0..127')
        local loc = C.Location(10, 20)
        B.SetSoundPositionLocBJ(s, loc, 5)
        h.eq(state(rt, s).x, 10, 'SetSoundPositionLocBJ x')
        h.eq(state(rt, s).y, 20, 'SetSoundPositionLocBJ y')
        h.eq(state(rt, s).z, 5, 'SetSoundPositionLocBJ z')
        B.SetSoundConeAnglesBJ(s, 30, 90, 50)
        h.eq(state(rt, s).cone_inside, 30, 'SetSoundConeAnglesBJ inside')
        h.eq(state(rt, s).cone_outside, 90, 'SetSoundConeAnglesBJ outside')
        h.eq(state(rt, s).cone_volume, 63, 'SetSoundConeAnglesBJ 音量')
        B.SetSoundDistanceCutoffBJ(s, 800)
        h.eq(state(rt, s).cutoff, 800, 'SetSoundDistanceCutoffBJ')
        B.SetSoundPitchBJ(s, 1.25)
        h.near(state(rt, s).pitch, 1.25, 1e-9, 'SetSoundPitchBJ')
        B.SetSoundOffsetBJ(2.0, s)
        h.eq(state(rt, s).position_ms, 2000, 'SetSoundOffsetBJ 参数顺序为 (秒, sound)')
        B.StopSoundBJ(s, false)
        h.eq(state(rt, s).playing, false, 'StopSoundBJ')

        local s2 = C.CreateSound('b.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(s2, 1000)
        local loc2 = C.Location(30, 40)
        B.PlaySoundAtPointBJ(s2, 100, loc2, 7)
        h.eq(state(rt, s2).x, 30, 'PlaySoundAtPointBJ x')
        h.eq(state(rt, s2).y, 40, 'PlaySoundAtPointBJ y')
        h.eq(state(rt, s2).z, 7, 'PlaySoundAtPointBJ z')
        h.eq(state(rt, s2).volume, 127, 'PlaySoundAtPointBJ 音量')
        h.eq(state(rt, s2).playing, true, 'PlaySoundAtPointBJ 播放')
        h.eq(rawget(_G, 'bj_lastPlayedSound'), s2, 'PlaySoundAtPointBJ 经 PlaySoundBJ 记录')

        local unit = C.CreateUnit(C.Player(0), fourcc('hfoo'), 0, 0, 0)
        local s3 = C.CreateSound('c.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(s3, 1000)
        B.PlaySoundOnUnitBJ(s3, 50, unit)
        h.eq(state(rt, s3).unit, unit, 'PlaySoundOnUnitBJ 挂到单位')
        h.eq(state(rt, s3).volume, 63, 'PlaySoundOnUnitBJ 音量')
        h.eq(state(rt, s3).playing, true, 'PlaySoundOnUnitBJ 播放')

        local s4 = C.CreateSound('d.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(s4, 5000)
        B.PlaySoundFromOffsetBJ(s4, 100, 1.25)
        h.eq(state(rt, s4).playing, true, 'PlaySoundFromOffsetBJ 播放')
        h.eq(state(rt, s4).position_ms, 1250, 'PlaySoundFromOffsetBJ 起始偏移 1.25s -> 1250ms')

        -- PlaySound(name)：创建 + 播放 + KillSoundWhenDone（时长未知时 1s 后销毁）
        local before = ctx.handle.counts.sound or 0
        B.PlaySound('e.wav')
        h.eq(ctx.handle.counts.sound or 0, before + 1, 'PlaySound 创建音频句柄')
        rt:advance(1.5)
        h.eq(ctx.handle.counts.sound or 0, before, 'KillSoundWhenDone 延迟释放')

        B.PlayMusicBJ('music_a')
        h.eq(rawget(_G, 'bj_lastPlayedMusic'), 'music_a', 'PlayMusicBJ 记录 bj_lastPlayedMusic')
        h.eq(ctx.game.music.name, 'music_a', '音乐名')
        h.eq(ctx.game.music.playing, true, '音乐播放中')
        B.PlayMusicExBJ('music_b', 2.0, 0.5)
        h.eq(ctx.game.music.name, 'music_b', 'PlayMusicExBJ 名称')
        h.eq(ctx.game.music.from_ms, 2000, 'PlayMusicExBJ 起始偏移毫秒')
        h.eq(ctx.game.music.position_ms, 2000, 'PlayMusicExBJ 位置')
        B.SetMusicOffsetBJ(3.0)
        h.eq(ctx.game.music.position_ms, 3000, 'SetMusicOffsetBJ')
        B.SetMusicVolumeBJ(50)
        h.eq(ctx.game.music.volume, 63, 'SetMusicVolumeBJ')
        B.PlayThematicMusicBJ('thematic_a')
        h.eq(ctx.game.music.thematic, true, 'PlayThematicMusicBJ 主题音乐')
        h.eq(ctx.game.music.name, 'thematic_a', '主题音乐名')
        B.PlayThematicMusicExBJ('thematic_b', 1.5)
        h.eq(ctx.game.music.from_ms, 1500, 'PlayThematicMusicExBJ 偏移')
        h.eq(ctx.game.music.name, 'thematic_b', 'PlayThematicMusicExBJ 名称')
        B.SetThematicMusicOffsetBJ(2.5)
        h.eq(ctx.game.music.position_ms, 2500, 'SetThematicMusicOffsetBJ')
        B.SetMapMusicIndexedBJ('map_a', 2)
        h.eq(ctx.game.music.map_music.name, 'map_a', 'SetMapMusicIndexedBJ 名称')
        h.eq(ctx.game.music.map_music.random, false, 'SetMapMusicIndexedBJ random=false')
        h.eq(ctx.game.music.map_music.index, 2, 'SetMapMusicIndexedBJ index')
        B.SetMapMusicRandomBJ('map_b')
        h.eq(ctx.game.music.map_music.name, 'map_b', 'SetMapMusicRandomBJ 名称')
        h.eq(ctx.game.music.map_music.random, true, 'SetMapMusicRandomBJ random=true')
        h.eq(ctx.game.music.map_music.index, 0, 'SetMapMusicRandomBJ index=0')
        B.StopMusicBJ(true)
        h.eq(ctx.game.music.playing, false, 'StopMusicBJ')
        B.ResumeMusicBJ()
        h.eq(ctx.game.music.playing, true, 'ResumeMusicBJ')

        C.RemoveLocation(loc)
        C.RemoveLocation(loc2)
        C.RemoveUnit(unit)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    h.test('code扩展B: 环境音/DNC、音量组立即与延迟应用', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx

        rawget(_G, 'SetTimeOfDay')(12.0)
        B.SetAmbientDaySound('day_a')
        local day = rawget(_G, 'bj_dayAmbientSound')
        h.truthy(day, 'bj_dayAmbientSound 已创建')
        h.eq(state(rt, day).playing, true, '白天环境音在 12 点播放')
        h.eq(state(rt, day).label, 'day_a', '环境音 label')
        B.SetAmbientNightSound('night_a')
        local night = rawget(_G, 'bj_nightAmbientSound')
        h.truthy(night, 'bj_nightAmbientSound 已创建')
        h.eq(state(rt, night).playing, false, '夜晚环境音在 12 点不播放')
        h.eq(state(rt, night).label, 'night_a', '夜晚环境音 label')

        B.SetDNCSoundsDay()
        h.eq(rawget(_G, 'bj_dncIsDaytime'), true, 'SetDNCSoundsDay 记录白天')
        rawget(_G, 'SetTimeOfDay')(22.0)
        B.SetDNCSoundsNight()
        h.eq(rawget(_G, 'bj_dncIsDaytime'), false, 'SetDNCSoundsNight 切换到夜晚')
        h.eq(state(rt, night).playing, true, '夜晚环境音开始播放')
        h.eq(state(rt, day).playing, false, '白天环境音停止')
        rawget(_G, 'SetTimeOfDay')(7.0)
        B.SetDNCSoundsDay()
        h.eq(state(rt, day).playing, true, '清晨切回白天环境音')
        h.eq(state(rt, night).playing, false, '清晨停止夜晚环境音')

        rawset(_G, 'bj_useDawnDuskSounds', true)
        local dawn = C.CreateMIDISound('dawn', 20, 20)
        rawset(_G, 'bj_dawnSound', dawn)
        B.SetDNCSoundsDawn()
        h.eq(state(rt, dawn).playing, true, 'SetDNCSoundsDawn 播放 bj_dawnSound')
        local dusk = C.CreateMIDISound('dusk', 20, 20)
        rawset(_G, 'bj_duskSound', dusk)
        B.SetDNCSoundsDusk()
        h.eq(state(rt, dusk).playing, true, 'SetDNCSoundsDusk 播放 bj_duskSound')
        rawset(_G, 'bj_useDawnDuskSounds', false)
        local dawn_before = state(rt, dawn).play_count
        B.SetDNCSoundsDawn()
        h.eq(state(rt, dawn).play_count, dawn_before, 'bj_useDawnDuskSounds=false 时不播放')
        rawset(_G, 'bj_useDawnDuskSounds', true)

        -- 音量组：立即版
        B.SetCineModeVolumeGroupsImmediateBJ()
        local vol = ctx.game.world.volume
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')], 0.4, 1e-9, 'CineMode COMBAT')
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')], 0.55, 1e-9, 'CineMode MUSIC')
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_FIRE')], 0.6, 1e-9, 'CineMode FIRE')
        B.SetSpeechVolumeGroupsImmediateBJ()
        vol = ctx.game.world.volume
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')], 0.25, 1e-9, 'Speech COMBAT')
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_SPELLS')], 0.25, 1e-9, 'Speech SPELLS')
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')], 0.55, 1e-9, 'Speech MUSIC')

        B.VolumeGroupSetVolumeBJ(h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC'), 50)
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')], 0.5, 1e-9, 'VolumeGroupSetVolumeBJ 百分比')
        B.VolumeGroupSetVolumeForPlayerBJ(C.Player(1), h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC'), 0.3)
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')], 0.5, 1e-9, '非本地玩家音量不改')
        B.VolumeGroupSetVolumeForPlayerBJ(C.Player(0), h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC'), 0.3)
        h.near(vol[h.const(rt, 'SOUND_VOLUMEGROUP_MUSIC')], 0.3, 1e-9, '本地玩家音量生效')

        B.SetCineModeVolumeGroupsImmediateBJ()
        h.near(ctx.game.world.volume[h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')], 0.4, 1e-9, '重置前 COMBAT=0.4')
        B.VolumeGroupResetBJ()
        h.truthy(rawget(_G, 'bj_volumeGroupsTimer'), '应创建 bj_volumeGroupsTimer')
        rt:advance(0.05)
        h.near(ctx.game.world.volume[h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')], 1.0, 1e-9,
            'VolumeGroupResetBJ 经延迟计时器生效')
        B.SetSpeechVolumeGroupsBJ()
        rt:advance(0.05)
        h.near(ctx.game.world.volume[h.const(rt, 'SOUND_VOLUMEGROUP_COMBAT')], 0.25, 1e-9,
            'SetSpeechVolumeGroupsBJ 经延迟计时器生效')
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 7. 镜头
    -----------------------------------------------------------------------
    h.test('code扩展B: Camera* 转发、本地玩家门控、边界与扩展字段', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0, p1 = C.Player(0), C.Player(1)

        B.PanCameraToForPlayer(p0, 100, 200)
        local cam = ctx.game.camera
        h.eq(cam.x, 100, 'PanCameraToForPlayer x')
        h.eq(cam.y, 200, 'PanCameraToForPlayer y')
        B.PanCameraToForPlayer(p1, 300, 400)
        h.eq(cam.x, 100, '非本地玩家 PanCameraToForPlayer 不改镜头')

        local loc = C.Location(150, 250)
        B.PanCameraToLocForPlayer(p0, loc)
        h.eq(cam.x, 150, 'PanCameraToLocForPlayer x')
        h.eq(cam.y, 250, 'PanCameraToLocForPlayer y')
        B.PanCameraToTimedForPlayer(p0, 11, 22, 1.0)
        h.eq(cam.x, 11, 'PanCameraToTimedForPlayer x')
        h.eq(cam.y, 22, 'PanCameraToTimedForPlayer y')
        local loc2 = C.Location(33, 44)
        B.PanCameraToTimedLocForPlayer(p0, loc2, 0.5)
        h.eq(cam.x, 33, 'PanCameraToTimedLocForPlayer x')
        h.eq(cam.y, 44, 'PanCameraToTimedLocForPlayer y')
        local loc3 = C.Location(55, 66)
        B.PanCameraToTimedLocWithZForPlayer(p0, loc3, 7.5, 0.5)
        h.eq(cam.x, 55, 'PanCameraToTimedLocWithZForPlayer x')
        h.eq(cam.y, 66, 'PanCameraToTimedLocWithZForPlayer y')
        h.near(cam.z, 7.5, 1e-9, 'PanCameraToTimedLocWithZForPlayer z')

        local field = h.const(rt, 'CAMERA_FIELD_TARGET_DISTANCE')
        B.SetCameraFieldForPlayer(p0, field, 1234.0, 0.0)
        h.near(C.GetCameraField(field), 1234.0, 1e-9, 'SetCameraFieldForPlayer 生效')
        B.SetCameraFieldForPlayer(p1, field, 999.0, 0.0)
        h.near(C.GetCameraField(field), 1234.0, 1e-9, '非本地玩家 SetCameraFieldForPlayer 不改')

        local loc4 = C.Location(77, 88)
        B.SetCameraQuickPositionLocForPlayer(p0, loc4)
        h.eq(cam.quick_x, 77, 'SetCameraQuickPositionLocForPlayer x')
        h.eq(cam.quick_y, 88, 'SetCameraQuickPositionLocForPlayer y')
        local loc5 = C.Location(99, 111)
        B.SetCameraQuickPositionLoc(loc5)
        h.eq(cam.quick_x, 99, 'SetCameraQuickPositionLoc x')
        h.eq(cam.quick_y, 111, 'SetCameraQuickPositionLoc y')
        B.SetCameraQuickPositionForPlayer(p0, 1, 2)
        h.eq(cam.quick_x, 1, 'SetCameraQuickPositionForPlayer x')
        B.SetCameraQuickPositionForPlayer(p1, 5, 6)
        h.eq(cam.quick_x, 1, '非本地玩家 SetCameraQuickPositionForPlayer 不改')

        B.SetCameraPositionForPlayer(p0, 10, 20)
        h.eq(cam.x, 10, 'SetCameraPositionForPlayer x')
        h.eq(cam.y, 20, 'SetCameraPositionForPlayer y')
        local loc6 = C.Location(12, 22)
        B.SetCameraPositionLocForPlayer(p0, loc6)
        h.eq(cam.x, 12, 'SetCameraPositionLocForPlayer x')
        h.eq(cam.y, 22, 'SetCameraPositionLocForPlayer y')

        local r1 = C.Rect(-100, -200, 300, 400)
        B.SetCameraBoundsToRect(r1)
        h.eq(cam.bounds[1], -100, 'SetCameraBoundsToRect minX')
        h.eq(cam.bounds[2], -200, 'SetCameraBoundsToRect minY')
        h.eq(cam.bounds[3], 300, 'SetCameraBoundsToRect maxX')
        h.eq(cam.bounds[4], 400, 'SetCameraBoundsToRect maxY')
        local readback = B.GetCurrentCameraBoundsMapRectBJ()
        h.eq(C.GetRectMinX(readback), -100, 'GetCurrentCameraBoundsMapRectBJ 读回 minX')
        h.eq(C.GetRectMaxY(readback), 400, 'GetCurrentCameraBoundsMapRectBJ 读回 maxY')
        C.RemoveRect(readback)
        local r2 = C.Rect(0, 0, 50, 50)
        B.SetCameraBoundsToRectForPlayerBJ(p1, r2)
        h.eq(cam.bounds[1], -100, '非本地玩家 SetCameraBoundsToRectForPlayerBJ 不改')
        B.SetCameraBoundsToRectForPlayerBJ(p0, r2)
        h.eq(cam.bounds[1], 0, 'SetCameraBoundsToRectForPlayerBJ 生效')
        h.eq(cam.bounds[4], 50, 'SetCameraBoundsToRectForPlayerBJ maxY')

        local unit = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        B.SetCameraTargetControllerNoZForPlayer(p0, unit, 5, 6, true)
        h.eq(cam.target_controller.unit, unit, 'target_controller.unit')
        h.eq(cam.target_controller.xoffset, 5, 'target_controller.xoffset')
        h.eq(cam.target_controller.yoffset, 6, 'target_controller.yoffset')
        h.eq(cam.target_controller.inherit_orientation, true, 'target_controller.inherit')
        B.SetCameraOrientControllerForPlayerBJ(p0, unit, 7, 8)
        h.eq(cam.orient_controller.unit, unit, 'orient_controller.unit')
        h.eq(cam.orient_controller.xoffset, 7, 'orient_controller.xoffset')
        h.eq(cam.orient_controller.yoffset, 8, 'orient_controller.yoffset')
        h.eq(cam.target_controller, nil, 'orient controller 与 target controller 互斥')

        B.SetCinematicCameraForPlayer(p0, 'cam.mdx')
        h.eq(cam.cinematic_model, 'cam.mdx', 'SetCinematicCameraForPlayer')
        B.SetCinematicCameraForPlayer(p1, 'other.mdx')
        h.eq(cam.cinematic_model, 'cam.mdx', '非本地玩家不改 cinematic camera')

        B.RotateCameraAroundLocBJ(90, loc2, p0, 1.0)
        h.truthy(cam.rotate, 'RotateCameraAroundLocBJ 记录 rotate')
        h.near(cam.rotate.radians, 90.0 * rawget(_G, 'bj_DEGTORAD'), 1e-9, 'RotateCameraAroundLocBJ 弧度')
        h.eq(cam.rotate.x, 33, 'RotateCameraAroundLocBJ x')
        h.near(cam.rotate.duration, 1.0, 1e-9, 'RotateCameraAroundLocBJ duration')

        B.StopCameraForPlayerBJ(p0)
        h.eq(cam.stopped, true, 'StopCameraForPlayerBJ')
        B.ResetToGameCameraForPlayer(p0, 0.0)
        h.eq(cam.x, 0, 'ResetToGameCameraForPlayer x')
        h.eq(cam.y, 0, 'ResetToGameCameraForPlayer y')
        h.eq(cam.z, 0, 'ResetToGameCameraForPlayer z')

        -- SmartCameraPanBJ：近处不动、中距离平移、远处 snap
        B.PanCameraToForPlayer(p0, 0, 0)
        local near_loc = C.Location(100, 0)
        B.SmartCameraPanBJ(p0, near_loc, 1.0)
        h.eq(cam.x, 0, 'SmartCameraPanBJ 近距离不移动')
        local mid_loc = C.Location(1000, 0)
        B.SmartCameraPanBJ(p0, mid_loc, 1.0)
        h.eq(cam.x, 1000, 'SmartCameraPanBJ 中距离平移')
        local far_loc = C.Location(5100, 0)
        B.SmartCameraPanBJ(p0, far_loc, 1.0)
        h.eq(cam.x, 5100, 'SmartCameraPanBJ 远距离 snap')
        B.SmartCameraPanBJ(p1, C.Location(-5000, 0), 1.0)
        h.eq(cam.x, 5100, '非本地玩家 SmartCameraPanBJ 不改')

        for _, l in ipairs({ loc, loc2, loc3, loc4, loc5, loc6, near_loc, mid_loc, far_loc }) do
            C.RemoveLocation(l)
        end
        C.RemoveRect(r1)
        C.RemoveRect(r2)
        C.RemoveUnit(unit)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 8. Ping
    -----------------------------------------------------------------------
    h.test('code扩展B: PingMinimap* 按 force/本地玩家门控并记录 ping', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local f0, f1 = C.CreateForce(), C.CreateForce()
        C.ForceAddPlayer(f0, C.Player(0))
        C.ForceAddPlayer(f1, C.Player(1))
        local function npings() return #(ctx.game.pings or {}) end

        local n = npings()
        B.PingMinimapForForce(f0, 10, 20, 3.0)
        h.eq(npings(), n + 1, 'PingMinimapForForce 本地玩家在 force 内')
        local entry = ctx.game.pings[npings()]
        h.eq(entry.x, 10, 'ping x')
        h.eq(entry.y, 20, 'ping y')
        h.eq(entry.duration, 3.0, 'ping duration')
        B.PingMinimapForForce(f1, 30, 40, 3.0)
        h.eq(npings(), n + 1, '本地玩家不在 force 内不 ping')
        B.PingMinimapForPlayer(C.Player(1), 50, 60, 2.0)
        h.eq(npings(), n + 1, '非本地玩家 PingMinimapForPlayer 不 ping')
        B.PingMinimapForPlayer(C.Player(0), 50, 60, 2.0)
        h.eq(npings(), n + 2, '本地玩家 PingMinimapForPlayer')

        B.PingMinimapForForceEx(f0, 70, 80, 4.0, h.const(rt, 'bj_MINIMAPPINGSTYLE_SIMPLE') or 0, 100, 50, 0)
        h.eq(npings(), n + 3, 'PingMinimapForForceEx SIMPLE')
        entry = ctx.game.pings[npings()]
        h.eq(entry.x, 70, 'PingMinimapForForceEx x')
        h.eq(entry.duration, 4.0, 'PingMinimapForForceEx duration')
        B.PingMinimapForForceEx(f1, 70, 80, 4.0, 0, 100, 50, 0)
        h.eq(npings(), n + 3, 'PingMinimapForForceEx 非本地 force 不 ping')
        B.PingMinimapForForceEx(f0, 1, 2, 1.0, 99, 0, 0, 0)
        h.eq(npings(), n + 3, '未识别 ping style 忽略')

        local loc = C.Location(11, 22)
        B.PingMinimapLocForForce(f0, loc, 2.0)
        h.eq(npings(), n + 4, 'PingMinimapLocForForce')
        entry = ctx.game.pings[npings()]
        h.eq(entry.x, 11, 'PingMinimapLocForForce x')
        h.eq(entry.y, 22, 'PingMinimapLocForForce y')
        B.PingMinimapLocForForceEx(f0, loc, 2.0, 1, 10, 20, 30)
        h.eq(npings(), n + 5, 'PingMinimapLocForForceEx')
        B.PingMinimapLocForPlayer(C.Player(0), loc, 2.0)
        h.eq(npings(), n + 6, 'PingMinimapLocForPlayer 本地')
        B.PingMinimapLocForPlayer(C.Player(1), loc, 2.0)
        h.eq(npings(), n + 6, 'PingMinimapLocForPlayer 非本地不生效')

        C.RemoveLocation(loc)
        C.DestroyForce(f0)
        C.DestroyForce(f1)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 9. 地形 / 环境 / 时间
    -----------------------------------------------------------------------
    h.test('code扩展B: Terrain*/SetBlight*/SetDoodad*/SetWaterBaseColorBJ/时间包装', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local path = h.const(rt, 'PATHING_TYPE_WALKABILITY')
        local loc = C.Location(512, 512)

        B.SetTerrainPathableBJ(loc, path, false)
        h.falsy(C.IsTerrainPathable(512, 512, path), 'SetTerrainPathableBJ false')
        B.SetTerrainPathableBJ(loc, path, true)
        h.truthy(C.IsTerrainPathable(512, 512, path), 'SetTerrainPathableBJ true')
        B.SetTerrainTypeBJ(loc, 7, 3, 1, 0)
        h.eq(C.GetTerrainType(512, 512), 7, 'SetTerrainTypeBJ 类型')
        h.eq(C.GetTerrainVariance(512, 512), 3, 'SetTerrainTypeBJ 变体')

        B.SetWaterBaseColorBJ(100, 50, 0, 0)
        local wc = ctx.game.world.environment.water_color
        h.eq(wc.red, 255, '水面红')
        h.eq(wc.green, 127, '水面绿')
        h.eq(wc.blue, 0, '水面蓝')
        h.eq(wc.alpha, 255, '水面 alpha（透明 0%）')

        B.SetTerrainFogExBJ(1, 100, 500, 0.25, 50, 25, 75)
        local fog = ctx.game.world.fog.terrain
        h.eq(fog.style, 1, '地形雾 style')
        h.near(fog.zstart, 100, 1e-9, '地形雾 zstart')
        h.near(fog.zend, 500, 1e-9, '地形雾 zend')
        h.near(fog.density, 0.25, 1e-9, '地形雾 density')
        h.near(fog.red, 0.5, 1e-9, '地形雾 red 按百分比缩放')
        h.near(fog.green, 0.25, 1e-9, '地形雾 green')
        h.near(fog.blue, 0.75, 1e-9, '地形雾 blue')
        B.ResetTerrainFogBJ()
        fog = ctx.game.world.fog.terrain
        h.eq(fog.style, 0, 'ResetTerrainFogBJ 恢复默认 style')
        h.near(fog.zstart, 0, 1e-9, 'ResetTerrainFogBJ 恢复默认 zstart')

        B.SetTimeOfDayScalePercentBJ(200)
        h.near(C.GetTimeOfDayScale(), 2.0, 1e-9, 'SetTimeOfDayScalePercentBJ')
        B.UseTimeOfDayBJ(false)
        h.eq(ctx.game.tod_suspended, true, 'UseTimeOfDayBJ(false) 挂起时间')
        B.UseTimeOfDayBJ(true)
        h.eq(ctx.game.tod_suspended, false, 'UseTimeOfDayBJ(true) 恢复时间')

        local rect = C.Rect(400, 400, 600, 600)
        B.SetBlightRectBJ(true, C.Player(0), rect)
        local ops = ctx.game.world.blight.ops
        local op = ops[#ops]
        h.eq(op.kind, 'rect', 'SetBlightRectBJ 记录 rect op')
        h.eq(op.add, true, 'SetBlightRectBJ add')
        B.SetBlightRadiusLocBJ(true, C.Player(0), loc, 256)
        ops = ctx.game.world.blight.ops
        op = ops[#ops]
        h.eq(op.kind, 'loc', 'SetBlightRadiusLocBJ 记录 loc op')
        h.eq(op.radius, 256, 'SetBlightRadiusLocBJ radius')

        B.SetDoodadAnimationBJ('stand', 123, 200, loc)
        local da = ctx.game.world.doodad_animations
        local last = da[#da]
        h.eq(last.mode, 'radius', 'SetDoodadAnimationBJ mode')
        h.eq(last.anim_name, 'stand', 'SetDoodadAnimationBJ anim')
        h.eq(last.doodad_id, 123, 'SetDoodadAnimationBJ doodadID')
        h.eq(last.radius, 200, 'SetDoodadAnimationBJ radius')
        B.SetDoodadAnimationRectBJ('death', 456, rect)
        da = ctx.game.world.doodad_animations
        last = da[#da]
        h.eq(last.mode, 'rect', 'SetDoodadAnimationRectBJ mode')
        h.eq(last.anim_name, 'death', 'SetDoodadAnimationRectBJ anim')
        h.eq(last.doodad_id, 456, 'SetDoodadAnimationRectBJ doodadID')

        C.RemoveRect(rect)
        C.RemoveLocation(loc)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    h.test('code扩展B: TerrainDeformation* 包装、参数校验、最后句柄与停止', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local loc = C.Location(512, 512)
        local loc2 = C.Location(612, 512)

        local crater = B.TerrainDeformationCraterBJ(0.5, false, loc, 100, 10)
        h.truthy(crater, 'TerrainDeformationCraterBJ 返回句柄')
        h.eq(state(rt, crater).kind, 'crater', 'crater kind')
        h.eq(state(rt, crater).active, true, 'crater active')
        h.eq(rawget(_G, 'bj_lastCreatedTerrainDeformation'), crater, 'bj_lastCreatedTerrainDeformation')

        local ripple = B.TerrainDeformationRippleBJ(0.5, true, loc, 10, 100, 8, 1.0, 20.0)
        h.truthy(ripple, 'TerrainDeformationRippleBJ 返回句柄')
        h.eq(state(rt, ripple).kind, 'ripple', 'ripple kind')
        h.falsy(B.TerrainDeformationRippleBJ(0.5, false, loc, 10, 0, 8, 1, 20), 'endRadius<=0 返回 nil')
        h.falsy(B.TerrainDeformationRippleBJ(0.5, false, loc, 10, 100, 8, 0, 20), 'wavePeriod<=0 返回 nil')
        h.falsy(B.TerrainDeformationRippleBJ(0.5, false, loc, 10, 100, 8, 1, 0), 'waveWidth<=0 返回 nil')

        local wave = B.TerrainDeformationWaveBJ(1.0, loc, loc2, 50, 5, 0.1)
        h.truthy(wave, 'TerrainDeformationWaveBJ 返回句柄')
        h.eq(state(rt, wave).kind, 'wave', 'wave kind')
        h.falsy(B.TerrainDeformationWaveBJ(0.0, loc, loc2, 50, 5, 0.1), 'duration<=0 返回 nil')
        h.falsy(B.TerrainDeformationWaveBJ(1.0, loc, loc, 50, 5, 0.1), 'source==target 返回 nil')

        local rnd = B.TerrainDeformationRandomBJ(0.5, loc, 100, 1, 5, 0.1)
        h.truthy(rnd, 'TerrainDeformationRandomBJ 返回句柄')
        h.eq(state(rt, rnd).kind, 'random', 'random kind')
        h.eq(rawget(_G, 'bj_lastCreatedTerrainDeformation'), rnd, '最后创建的变形')

        B.TerrainDeformationStopBJ(crater, 0.0)
        h.falsy(rt.ctx.handle:is_valid(crater), 'TerrainDeformationStopBJ 0ms 立即销毁')
        C.TerrainDeformStopAll()
        C.RemoveLocation(loc)
        C.RemoveLocation(loc2)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 10. 图像 / 闪电 / 飘字 / 可破坏物 / 门 / 天气 / ubersplat
    -----------------------------------------------------------------------
    h.test('code扩展B: Image/Lightning/TextTag/Destructable/Gate/Weather/Ubersplat 包装', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0 = C.Player(0)

        local img = C.CreateImage('x.blp', 10, 10, 10, 0, 0, 0, 0, 0, 0, 0)
        B.ShowImageBJ(true, img)
        h.eq(state(rt, img).shown, true, 'ShowImageBJ')
        local loc = C.Location(30, 40)
        B.SetImagePositionBJ(img, loc, 5)
        h.eq(state(rt, img).pos_x, 30, 'SetImagePositionBJ x')
        h.eq(state(rt, img).pos_y, 40, 'SetImagePositionBJ y')
        h.eq(state(rt, img).pos_z, 5, 'SetImagePositionBJ z')
        B.SetImageColorBJ(img, 100, 0, 0, 0)
        local ic = state(rt, img).color
        h.eq(ic.r, 255, 'SetImageColorBJ r')
        h.eq(ic.g, 0, 'SetImageColorBJ g')
        h.eq(ic.a, 255, 'SetImageColorBJ alpha')

        local bolt = C.AddLightning('LEAS', false, 0, 0, 10, 10)
        h.eq(B.SetLightningColorBJ(bolt, 1, 0.5, 0.25, 1), true, 'SetLightningColorBJ 返回 true')
        local bc = state(rt, bolt).color
        h.near(bc.r, 1, 1e-9, 'SetLightningColorBJ r')
        h.near(bc.g, 0.5, 1e-9, 'SetLightningColorBJ g')
        h.near(bc.b, 0.25, 1e-9, 'SetLightningColorBJ b')
        h.near(bc.a, 1, 1e-9, 'SetLightningColorBJ a')
        local l1 = C.Location(5, 6)
        local l2 = C.Location(7, 8)
        h.eq(B.MoveLightningLoc(bolt, l1, l2), true, 'MoveLightningLoc 返回 true')
        h.eq(state(rt, bolt).x1, 5, 'MoveLightningLoc x1')
        h.eq(state(rt, bolt).y1, 6, 'MoveLightningLoc y1')
        h.eq(state(rt, bolt).x2, 7, 'MoveLightningLoc x2')
        h.eq(state(rt, bolt).y2, 8, 'MoveLightningLoc y2')

        local tag = C.CreateTextTag()
        B.SetTextTagAgeBJ(tag, 5.0)
        h.near(state(rt, tag).age_base, 5.0, 1e-9, 'SetTextTagAgeBJ')
        local f0, f1 = C.CreateForce(), C.CreateForce()
        C.ForceAddPlayer(f0, p0)
        C.ForceAddPlayer(f1, C.Player(1))
        B.ShowTextTagForceBJ(false, tag, f0)
        h.eq(state(rt, tag).visible, false, 'ShowTextTagForceBJ 本地 force 生效')
        B.ShowTextTagForceBJ(true, tag, f1)
        h.eq(state(rt, tag).visible, false, 'ShowTextTagForceBJ 非本地 force 不生效')
        B.ShowTextTagForceBJ(true, tag, f0)
        h.eq(state(rt, tag).visible, true, 'ShowTextTagForceBJ 恢复可见')

        local splat = C.CreateUbersplat(0, 0, 'splat', 255, 255, 255, 255, false, false)
        B.ShowUbersplatBJ(false, splat)
        h.eq(state(rt, splat).shown, false, 'ShowUbersplatBJ')

        local d = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0)
        B.ShowDestructableBJ(false, d)
        h.eq(state(rt, d).visible, false, 'ShowDestructableBJ')
        B.SetDestructableInvulnerableBJ(d, true)
        h.eq(state(rt, d).invulnerable, true, 'SetDestructableInvulnerableBJ')
        B.SetDestructableMaxLifeBJ(d, 200.0)
        h.near(state(rt, d).max_life, 200.0, 1e-9, 'SetDestructableMaxLifeBJ')
        B.SetDestructableLifePercentBJ(d, 50.0)
        h.near(state(rt, d).life, 100.0, 1e-9, 'SetDestructableLifePercentBJ 50% of 200')
        B.SetDestAnimationSpeedPercent(d, 50.0)
        h.near(state(rt, d).animation_speed, 0.5, 1e-9, 'SetDestAnimationSpeedPercent')
        B.QueueDestructableAnimationBJ(d, 'death')
        local queue = state(rt, d).animation_queue
        h.eq(queue[#queue], 'death', 'QueueDestructableAnimationBJ')

        local open = rawget(_G, 'bj_GATEOPERATION_OPEN')
        local close = rawget(_G, 'bj_GATEOPERATION_CLOSE')
        local destroy = rawget(_G, 'bj_GATEOPERATION_DESTROY')
        B.ModifyGateBJ(open, d)
        h.near(state(rt, d).life, 0.0, 1e-9, 'ModifyGateBJ OPEN 击杀')
        h.eq(state(rt, d).animation, 'death alternate', 'ModifyGateBJ OPEN 动画')
        B.ModifyGateBJ(close, d)
        h.near(state(rt, d).life, 200.0, 1e-9, 'ModifyGateBJ CLOSE 恢复生命')
        h.eq(state(rt, d).animation, 'stand', 'ModifyGateBJ CLOSE 动画')
        B.ModifyGateBJ(destroy, d)
        h.near(state(rt, d).life, 0.0, 1e-9, 'ModifyGateBJ DESTROY 击杀')
        h.eq(state(rt, d).animation, 'death', 'ModifyGateBJ DESTROY 动画')

        local wrect = C.Rect(-10, -10, 10, 10)
        local weather = C.AddWeatherEffect(wrect, 1)
        B.RemoveWeatherEffectBJ(weather)
        h.falsy(rt.ctx.handle:is_valid(weather), 'RemoveWeatherEffectBJ 销毁天气句柄')

        C.DestroyImage(img)
        C.DestroyLightning(bolt)
        C.DestroyTextTag(tag)
        C.DestroyUbersplat(splat)
        C.RemoveDestructable(d)
        C.DestroyForce(f0)
        C.DestroyForce(f1)
        C.RemoveLocation(loc)
        C.RemoveLocation(l1)
        C.RemoveLocation(l2)
        C.RemoveRect(wrect)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 11. Save*HandleBJ 与存档 / 恢复
    -----------------------------------------------------------------------
    h.test('code扩展B: Save*HandleBJ 句柄保存/读取往返（含复合句柄共享层兜底）', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local p0 = C.Player(0)
        local ht = C.InitHashtable()
        local mission = 100
        local key = 0
        local function roundtrip(save_fn, load_name, handle, label)
            key = key + 1
            h.eq(save_fn(handle, key, mission, ht), true, label .. ' Save 返回 true')
            h.truthy(C.HaveSavedHandle(ht, mission, key), label .. ' HaveSavedHandle')
            local loaded = C[load_name](ht, mission, key)
            h.eq(loaded, handle, label .. ' Load 往返')
        end

        local unit = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        local player = C.Player(0)
        local loc = C.Location(1, 2)
        local rect = C.Rect(0, 0, 10, 10)
        local group = C.CreateGroup()
        local force = C.CreateForce()
        local trigger = C.CreateTrigger()
        local timer = C.CreateTimer()
        local sound = C.CreateSound('x.wav', false, false, true, 12700, 12700, '')
        local tag = C.CreateTextTag()
        local td = C.CreateTimerDialog(timer)
        local mb = C.CreateMultiboard()
        C.MultiboardSetRowCount(mb, 1)
        C.MultiboardSetColumnCount(mb, 1)
        local mbi = C.MultiboardGetItem(mb, 0, 0)
        local quest = C.CreateQuest()
        local qi = C.QuestCreateItem(quest)
        local dc = C.CreateDefeatCondition()
        local img = C.CreateImage('x.blp', 10, 10, 10, 0, 0, 0, 0, 0, 0, 0)
        local bolt = C.AddLightning('LEAS', false, 0, 0, 10, 10)
        local splat = C.CreateUbersplat(0, 0, 'splat', 255, 255, 255, 255, false, false)
        local item = C.CreateItem(fourcc('rin1'), 0, 0)
        local dest = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0)
        local dialog = C.DialogCreate()

        roundtrip(B.SaveUnitHandleBJ, 'LoadUnitHandle', unit, 'Unit')
        roundtrip(B.SavePlayerHandleBJ, 'LoadPlayerHandle', player, 'Player')
        roundtrip(B.SaveLocationHandleBJ, 'LoadLocationHandle', loc, 'Location')
        roundtrip(B.SaveRectHandleBJ, 'LoadRectHandle', rect, 'Rect')
        roundtrip(B.SaveGroupHandleBJ, 'LoadGroupHandle', group, 'Group')
        roundtrip(B.SaveForceHandleBJ, 'LoadForceHandle', force, 'Force')
        roundtrip(B.SaveTriggerHandleBJ, 'LoadTriggerHandle', trigger, 'Trigger')
        roundtrip(B.SaveTimerHandleBJ, 'LoadTimerHandle', timer, 'Timer')
        roundtrip(B.SaveSoundHandleBJ, 'LoadSoundHandle', sound, 'Sound')
        roundtrip(B.SaveTextTagHandleBJ, 'LoadTextTagHandle', tag, 'TextTag')
        roundtrip(B.SaveTimerDialogHandleBJ, 'LoadTimerDialogHandle', td, 'TimerDialog')
        roundtrip(B.SaveMultiboardHandleBJ, 'LoadMultiboardHandle', mb, 'Multiboard')
        roundtrip(B.SaveMultiboardItemHandleBJ, 'LoadMultiboardItemHandle', mbi, 'MultiboardItem')
        C.MultiboardReleaseItem(mbi)
        roundtrip(B.SaveQuestHandleBJ, 'LoadQuestHandle', quest, 'Quest')
        roundtrip(B.SaveQuestItemHandleBJ, 'LoadQuestItemHandle', qi, 'QuestItem')
        roundtrip(B.SaveDefeatConditionHandleBJ, 'LoadDefeatConditionHandle', dc, 'DefeatCondition')
        roundtrip(B.SaveImageHandleBJ, 'LoadImageHandle', img, 'Image')
        roundtrip(B.SaveLightningHandleBJ, 'LoadLightningHandle', bolt, 'Lightning')
        roundtrip(B.SaveUbersplatHandleBJ, 'LoadUbersplatHandle', splat, 'Ubersplat')
        roundtrip(B.SaveItemHandleBJ, 'LoadItemHandle', item, 'Item')
        roundtrip(B.SaveDestructableHandleBJ, 'LoadDestructableHandle', dest, 'Destructable')
        roundtrip(B.SaveDialogHandleBJ, 'LoadDialogHandle', dialog, 'Dialog')

        C.DestroyMultiboard(mb)
        C.DestroyQuest(quest)
        C.DestroyDefeatCondition(dc)
        C.DestroyTimerDialog(td)
        C.DestroyTimer(timer)
        C.DestroyTrigger(trigger)
        C.DestroyGroup(group)
        C.DestroyForce(force)
        C.RemoveLocation(loc)
        C.RemoveRect(rect)
        C.StopSound(sound, true, false)
        C.DestroyTextTag(tag)
        C.DestroyImage(img)
        C.DestroyLightning(bolt)
        C.DestroyUbersplat(splat)
        C.RemoveItem(item)
        C.RemoveDestructable(dest)
        C.DialogDestroy(dialog)
        C.RemoveUnit(unit)
        C.FlushParentHashtable(ht)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    h.test('code扩展B: StoreUnitBJ/RestoreUnitLocFacing*/SaveAnd*/SaveDyingWidget/SetNextLevel', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0 = C.Player(0)
        local cache = C.InitGameCache('ext_b_cache')
        local unit = C.CreateUnit(p0, fourcc('hfoo'), 10, 20, 45)
        h.eq(B.StoreUnitBJ(unit, 'u1', 'mission', cache), true, 'StoreUnitBJ 返回 true')

        local loc = C.Location(100, 200)
        local restored = B.RestoreUnitLocFacingAngleBJ('u1', 'mission', cache, p0, loc, 90)
        h.truthy(restored, 'RestoreUnitLocFacingAngleBJ 返回新单位')
        h.eq(rawget(_G, 'bj_lastLoadedUnit'), restored, 'bj_lastLoadedUnit')
        h.eq(C.GetUnitTypeId(restored), fourcc('hfoo'), '恢复后的单位类型')
        h.near(C.GetUnitX(restored), 100, 1e-6, '恢复位置 x')
        h.near(C.GetUnitY(restored), 200, 1e-6, '恢复位置 y')
        h.near(C.GetUnitFacing(restored), 90, 0.01, '恢复朝向')

        local look = C.Location(100, 300)
        local restored2 = B.RestoreUnitLocFacingPointBJ('u1', 'mission', cache, p0, loc, look)
        h.truthy(restored2, 'RestoreUnitLocFacingPointBJ 返回新单位')
        h.near(C.GetUnitFacing(restored2), 90, 0.01, '朝点恢复朝向')

        local missing = B.RestoreUnitLocFacingAngleBJ('nope', 'mission', cache, p0, loc, 0)
        h.eq(missing, nil, '缺失存档单位返回 nil')
        h.eq(rawget(_G, 'bj_lastLoadedUnit'), nil, 'bj_lastLoadedUnit 置 nil')

        local saved_ev = ctx.current_event
        ctx.current_event = { widget = unit }
        B.SaveDyingWidget()
        ctx.current_event = saved_ev
        h.eq(rawget(_G, 'bj_lastDyingWidget'), unit, 'SaveDyingWidget 记录 GetTriggerWidget')

        B.SetNextLevelBJ('next.w3x')
        h.eq(rawget(_G, 'bj_changeLevelMapName'), 'next.w3x', 'SetNextLevelBJ 设置')
        B.SetNextLevelBJ('')
        h.eq(rawget(_G, 'bj_changeLevelMapName'), nil, 'SetNextLevelBJ 空串置 nil')

        B.SaveAndChangeLevelBJ('save1', 'level2.w3x', true)
        local cl = ctx.game.meta and ctx.game.meta.change_level
        h.truthy(cl, 'SaveAndChangeLevelBJ 经 ChangeLevel 记录')
        h.eq(cl.map, 'level2.w3x', 'ChangeLevel 地图')
        h.eq(cl.do_score_screen, true, 'ChangeLevel doScoreScreen')
        B.SaveAndLoadGameBJ('save2', 'load2.w3x', false)
        h.eq(ctx.game.meta.change_level.map, 'level2.w3x', 'SaveAndLoadGameBJ 不覆盖 ChangeLevel 记录')
        -- 共享层不访问真实存档目录：Remove/Rename 返回 false，但会把请求记录到 meta.save.ops
        h.eq(B.RemoveSaveDirectoryBJ('dir_a'), false, 'RemoveSaveDirectoryBJ 返回 false（本地无真实存档目录）')
        h.eq(B.RenameSaveDirectoryBJ('dir_a', 'dir_b'), false, 'RenameSaveDirectoryBJ 返回 false')
        local ops = ctx.game.meta.save.ops
        h.eq(ops[#ops - 1].op, 'remove_dir', '记录 remove_dir')
        h.eq(ops[#ops - 1].source, 'dir_a', 'remove_dir 源目录')
        h.eq(ops[#ops].op, 'rename_dir', '记录 rename_dir')
        h.eq(ops[#ops].dest, 'dir_b', 'rename_dir 目标目录')

        C.RemoveLocation(loc)
        C.RemoveLocation(look)
        C.RemoveUnit(unit)
        C.RemoveUnit(restored)
        C.RemoveUnit(restored2)
        C.FlushGameCache(cache)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 12. ReplaceUnitBJ 与英雄属性 / 等级 / 技能点
    -----------------------------------------------------------------------
    h.test('code扩展B: ReplaceUnitBJ（相对/绝对/隐藏/ugol）与英雄属性/等级/技能点', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local p0 = C.Player(0)
        local HERO_STAT_STR = rawget(_G, 'bj_HEROSTAT_STR')
        local ADD = rawget(_G, 'bj_MODIFYMETHOD_ADD')
        local SUB = rawget(_G, 'bj_MODIFYMETHOD_SUB')
        local SET = rawget(_G, 'bj_MODIFYMETHOD_SET')
        local RELATIVE = rawget(_G, 'bj_UNIT_STATE_METHOD_RELATIVE')
        local ABSOLUTE = rawget(_G, 'bj_UNIT_STATE_METHOD_ABSOLUTE')
        local DEFAULTS = rawget(_G, 'bj_UNIT_STATE_METHOD_DEFAULTS')

        -- 英雄属性与技能点
        local hero = C.CreateUnit(p0, fourcc('Hpal'), 0, 0, 0)
        B.SetHeroStat(hero, HERO_STAT_STR, 15)
        h.eq(C.GetHeroStr(hero, false), 15, 'SetHeroStat')
        B.ModifyHeroStat(HERO_STAT_STR, hero, ADD, 5)
        h.eq(C.GetHeroStr(hero, false), 20, 'ModifyHeroStat ADD')
        B.ModifyHeroStat(HERO_STAT_STR, hero, SUB, 3)
        h.eq(C.GetHeroStr(hero, false), 17, 'ModifyHeroStat SUB')
        B.ModifyHeroStat(HERO_STAT_STR, hero, SET, 30)
        h.eq(C.GetHeroStr(hero, false), 30, 'ModifyHeroStat SET')
        B.ModifyHeroStat(HERO_STAT_STR, hero, 99, 1)
        h.eq(C.GetHeroStr(hero, false), 30, 'ModifyHeroStat 未知方式忽略')
        B.SetHeroStat(hero, HERO_STAT_STR, -5)
        h.eq(C.GetHeroStr(hero, false), 30, 'SetHeroStat 负数忽略')
        h.eq(B.ModifyHeroSkillPoints(hero, ADD, 3), true, 'ModifyHeroSkillPoints ADD')
        h.eq(C.GetHeroSkillPoints(hero), 3, '技能点 ADD 结果')
        h.eq(B.ModifyHeroSkillPoints(hero, SUB, 1), true, 'ModifyHeroSkillPoints SUB')
        h.eq(C.GetHeroSkillPoints(hero), 2, '技能点 SUB 结果')
        h.eq(B.ModifyHeroSkillPoints(hero, SET, 5), true, 'ModifyHeroSkillPoints SET')
        h.eq(C.GetHeroSkillPoints(hero), 5, '技能点 SET 结果')
        h.eq(B.ModifyHeroSkillPoints(hero, 99, 1), false, 'ModifyHeroSkillPoints 未知方式返回 false')
        h.eq(C.GetHeroSkillPoints(hero), 5, '技能点未变')

        local lvl = C.GetHeroLevel(hero)
        B.SetHeroLevelBJ(hero, lvl + 2, false)
        h.eq(C.GetHeroLevel(hero), lvl + 2, 'SetHeroLevelBJ 升级')
        B.SetHeroLevelBJ(hero, lvl, false)
        h.eq(C.GetHeroLevel(hero), lvl, 'SetHeroLevelBJ 降级（UnitStripHeroLevel）')
        B.SuspendHeroXPBJ(false, hero)
        h.eq(state(rt, hero).suspend_xp, true, 'SuspendHeroXPBJ(false) 挂起经验')
        B.SuspendHeroXPBJ(true, hero)
        h.eq(state(rt, hero).suspend_xp, false, 'SuspendHeroXPBJ(true) 恢复经验')
        C.RemoveUnit(hero)

        -- ReplaceUnitBJ：RELATIVE 继承生命比例
        local old = C.CreateUnit(p0, fourcc('hfoo'), 50, 60, 45)
        C.SetUnitState(old, C.UNIT_STATE_LIFE, 210.0)
        h.near(C.GetUnitState(old, C.UNIT_STATE_LIFE), 210.0, 1e-6)
        local new = B.ReplaceUnitBJ(old, fourcc('hkni'), RELATIVE)
        h.truthy(new, 'ReplaceUnitBJ 返回新单位')
        h.eq(rawget(_G, 'bj_lastReplacedUnit'), new, 'bj_lastReplacedUnit')
        h.eq(C.GetUnitTypeId(new), fourcc('hkni'), '替换后的类型')
        h.falsy(rt.ctx.handle:is_valid(old), '旧单位已移除')
        h.near(C.GetUnitX(new), 50, 1e-6, '替换后 x')
        h.near(C.GetUnitY(new), 60, 1e-6, '替换后 y')
        h.near(C.GetUnitState(new, C.UNIT_STATE_LIFE),
            C.GetUnitState(new, C.UNIT_STATE_MAX_LIFE) * 0.5, 0.01, 'RELATIVE 生命比例')
        C.RemoveUnit(new)

        -- ReplaceUnitBJ：ABSOLUTE 生命/经验/物品（英雄 -> 英雄）
        local hero2 = C.CreateUnit(p0, fourcc('Hpal'), 0, 0, 0)
        C.SetUnitState(hero2, C.UNIT_STATE_LIFE, 100.0)
        C.SetHeroXP(hero2, 500, false)
        local carried = C.CreateItem(fourcc('rin1'), 0, 0)
        h.truthy(C.UnitAddItem(hero2, carried), '英雄获得物品')
        local new_hero = B.ReplaceUnitBJ(hero2, fourcc('Hmkg'), ABSOLUTE)
        h.truthy(new_hero, '英雄替换返回新英雄')
        h.near(C.GetUnitState(new_hero, C.UNIT_STATE_LIFE), 100.0, 1e-6, 'ABSOLUTE 生命')
        h.eq(C.GetHeroXP(new_hero), 500, '英雄经验复制')
        h.eq(C.UnitItemInSlot(new_hero, 0), carried, '英雄物品迁移')
        h.falsy(rt.ctx.handle:is_valid(hero2), '旧英雄已移除')
        C.RemoveUnit(new_hero)
        clear_items(rt)

        -- 隐藏单位替换：先 Kill 再 Remove（不抛错）
        local hidden_old = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        C.ShowUnit(hidden_old, false)
        local hidden_new = B.ReplaceUnitBJ(hidden_old, fourcc('hfoo'), DEFAULTS)
        h.truthy(hidden_new, '隐藏单位替换成功')
        h.falsy(rt.ctx.handle:is_valid(hidden_old), '隐藏旧单位已移除')
        C.RemoveUnit(hidden_new)

        -- newUnitId='ugol' 走 CreateBlightedGoldmine（兼容共享层多参签名）
        local old_mine = C.CreateUnit(C.Player(12), fourcc('ngol'), 0, 0, 0)
        C.SetResourceAmount(old_mine, 800)
        local new_mine = B.ReplaceUnitBJ(old_mine, fourcc('ugol'), DEFAULTS)
        h.truthy(new_mine, 'ugol 替换返回新金矿')
        h.eq(C.GetUnitTypeId(new_mine), fourcc('ugol'), 'ugol 类型')
        h.eq(C.GetResourceAmount(new_mine), 800, '金矿资源复制')
        C.RemoveUnit(new_mine)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 13. Unit 扩展包装 / 集结点 / 掉落 / 唤醒
    -----------------------------------------------------------------------
    h.test('code扩展B: Unit 扩展/集结点/物品掉落/唤醒包装', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local p0 = C.Player(0)
        local HERO = h.const(rt, 'UNIT_TYPE_HERO')
        local u = C.CreateUnit(p0, fourcc('hfoo'), 100, 100, 0)
        local u2 = C.CreateUnit(p0, fourcc('hfoo'), 120, 100, 0)

        h.eq(B.UnitAddTypeBJ(HERO, u), true, 'UnitAddTypeBJ 首次成功')
        h.truthy(C.IsUnitType(u, HERO), 'UnitAddTypeBJ 生效')
        h.eq(B.UnitAddTypeBJ(HERO, u), false, 'UnitAddTypeBJ 重复返回 false')
        h.eq(B.UnitRemoveTypeBJ(HERO, u), true, 'UnitRemoveTypeBJ')
        h.falsy(C.IsUnitType(u, HERO), 'UnitRemoveTypeBJ 生效')

        h.eq(B.UnitCanSleepBJ(u), true, 'UnitCanSleepBJ')
        B.UnitSetCanSleepBJ(u, true)
        h.eq(state(rt, u).sleep, true, 'UnitSetCanSleepBJ(true) 写入 sleep 状态')
        h.eq(B.UnitIsSleepingBJ(u), true, 'UnitIsSleepingBJ')
        B.UnitWakeUpBJ(u)
        h.falsy(B.UnitIsSleepingBJ(u), 'UnitWakeUpBJ 唤醒')
        B.UnitSetCanSleepBJ(u, false)
        h.eq(state(rt, u).sleep, false, 'UnitSetCanSleepBJ(false)')

        h.eq(B.UnitGenerateAlarms(u, false), true, 'UnitGenerateAlarms(false) 忽略警报')
        h.eq(state(rt, u).ignore_alarm, true, 'ignore_alarm=true')
        h.eq(B.UnitGenerateAlarms(u, true), false, 'UnitGenerateAlarms(true)')
        h.eq(state(rt, u).ignore_alarm, false, 'ignore_alarm=false')
        B.UnitPauseTimedLifeBJ(true, u)
        h.eq(state(rt, u).timed_life_paused, true, 'UnitPauseTimedLifeBJ')
        B.UnitAddIndicatorBJ(u, 100, 0, 0, 0)
        local ind = state(rt, u).indicator
        h.truthy(ind, 'UnitAddIndicatorBJ 记录 indicator')
        h.eq(ind.red, 255, 'indicator red')
        h.eq(ind.green, 0, 'indicator green')
        h.eq(ind.alpha, 255, 'indicator alpha')
        h.eq(type(B.UnitCountBuffsExBJ(2, 3, u, false, false)), 'number', 'UnitCountBuffsExBJ 返回数字')
        B.UnitRemoveBuffsExBJ(2, 3, u, false, false)
        B.SetUnitUseFoodBJ(false, u)
        h.eq(state(rt, u).use_food, false, 'SetUnitUseFoodBJ')

        -- 集结点（IssuePointOrderLoc / IssueTargetOrder 记录 setrally）
        local loc = C.Location(300, 400)
        B.SetUnitRallyPoint(u, loc)
        local order = state(rt, u).order
        h.eq(order.name, 'setrally', 'SetUnitRallyPoint 指令名')
        h.eq(order.kind, 'point', 'SetUnitRallyPoint 点指令')
        h.eq(order.x, 300, 'SetUnitRallyPoint x')
        h.eq(order.y, 400, 'SetUnitRallyPoint y')
        B.SetUnitRallyUnit(u, u2)
        order = state(rt, u).order
        h.eq(order.name, 'setrally', 'SetUnitRallyUnit 指令名')
        h.eq(order.kind, 'target', 'SetUnitRallyUnit 目标指令')
        h.eq(order.target, u2, 'SetUnitRallyUnit 目标')
        local d = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0)
        B.SetUnitRallyDestructable(u, d)
        order = state(rt, u).order
        h.eq(order.name, 'setrally', 'SetUnitRallyDestructable 指令名')
        h.eq(order.target, d, 'SetUnitRallyDestructable 目标')

        -- UnitDropItemPointBJ：需要物品在单位背包
        local item = C.CreateItem(fourcc('rin1'), 0, 0)
        h.truthy(C.UnitAddItem(u, item), '单位获得物品')
        h.eq(B.UnitDropItemPointBJ(u, item, 222, 333), true, 'UnitDropItemPointBJ 返回 true')
        h.eq(state(rt, item).x, 222, 'UnitDropItemPointBJ x')
        h.eq(state(rt, item).y, 333, 'UnitDropItemPointBJ y')
        h.truthy(C.UnitAddItem(u, item), '再次给物品')
        h.eq(B.UnitDropItemTargetBJ(u, item, u2), true, 'UnitDropItemTargetBJ 返回 true')

        -- UnitDropItem：新建物品、SetItemDropID、UpdateStockAvailability
        local dropped = B.UnitDropItem(u, fourcc('rin1'))
        h.truthy(dropped, 'UnitDropItem 返回物品')
        h.eq(state(rt, dropped).drop_id, C.GetUnitTypeId(u), 'SetItemDropID')
        h.eq(rawget(_G, 'bj_stockAllowedPermanent')[1], true, 'UnitDropItem 更新可售标记')
        local witem = B.WidgetDropItem(u, fourcc('rin1'))
        h.truthy(witem, 'WidgetDropItem 返回物品')
        local ix, iy = C.GetItemX(witem), C.GetItemY(witem)
        h.truthy(ix >= 68 and ix <= 132 and iy >= 68 and iy <= 132, 'WidgetDropItem 在单位 ±32 范围')
        h.eq(B.UnitDropItem(u, -1), nil, 'UnitDropItem(-1) 返回 nil')
        h.eq(B.WidgetDropItem(u, -1), nil, 'WidgetDropItem(-1) 返回 nil')

        -- WakePlayerUnits
        C.UnitAddSleep(u, true)
        h.eq(state(rt, u).sleep, true)
        B.WakePlayerUnits(p0)
        h.eq(state(rt, u).sleep, false, 'WakePlayerUnits 唤醒玩家单位')

        C.RemoveLocation(loc)
        C.RemoveDestructable(d)
        clear_items(rt)
        C.RemoveUnit(u)
        C.RemoveUnit(u2)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 14. TriggerRegister*
    -----------------------------------------------------------------------
    h.test('code扩展B: TriggerRegister* 包装（键盘/TOD/范围/对话框/游戏事件/区域死亡）', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0 = C.Player(0)
        local trig = C.CreateTrigger()
        local regs = state(rt, trig).registrations
        local function n() return #regs end
        local base = n()

        B.TriggerRegisterPlayerKeyEventBJ(trig, p0, 0, 0)
        h.eq(n(), base + 1, '按键注册增加登记')
        h.eq(regs[n()].event, h.const(rt, 'EVENT_PLAYER_ARROW_LEFT_DOWN'), 'Depress Left')
        B.TriggerRegisterPlayerKeyEventBJ(trig, p0, 1, 1)
        h.eq(regs[n()].event, h.const(rt, 'EVENT_PLAYER_ARROW_RIGHT_UP'), 'Release Right')
        local before = n()
        h.eq(B.TriggerRegisterPlayerKeyEventBJ(trig, p0, 0, 99), nil, '未知按键返回 nil')
        h.eq(n(), before, '未知按键不注册')

        B.TriggerRegisterGameStateEventTimeOfDay(trig, h.const(rt, 'GREATER_THAN') or 4, 6.0)
        local r = regs[n()]
        h.eq(r.family, 'gamestateevent', 'GameStateEvent family')
        h.eq(r.event, h.const(rt, 'GAME_STATE_TIME_OF_DAY'), 'GameStateEvent state')
        h.eq(r.limit, 6.0, 'GameStateEvent limit')

        local dialog = C.DialogCreate()
        B.TriggerRegisterDialogEventBJ(trig, dialog)
        r = regs[n()]
        h.eq(r.family, 'dialogevent', 'DialogEvent family')
        h.eq(r.event, ctx.handle:id_of(dialog), 'DialogEvent 以对话框 id 为 key')

        B.TriggerRegisterShowSkillEventBJ(trig)
        r = regs[n()]
        h.eq(r.family, 'gameevent', 'ShowSkill family')
        h.eq(r.event, h.const(rt, 'EVENT_GAME_SHOW_SKILL'), 'ShowSkill event')
        B.TriggerRegisterBuildSubmenuEventBJ(trig)
        r = regs[n()]
        h.eq(r.family, 'gameevent', 'BuildSubmenu family')
        h.eq(r.event, h.const(rt, 'EVENT_GAME_BUILD_SUBMENU'), 'BuildSubmenu event')

        local unit = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        local target = C.CreateUnit(C.Player(1), fourcc('hfoo'), 1000, 1000, 0)
        local reg = B.TriggerRegisterDistanceBetweenUnits(trig, target, nil, 500)
        h.truthy(reg, 'TriggerRegisterDistanceBetweenUnits 返回登记')
        h.eq(reg.family, 'unitinrange', 'DistanceBetweenUnits family')
        h.eq(reg.range, 500, 'DistanceBetweenUnits range')
        h.eq(reg.target, target, 'DistanceBetweenUnits target')
        reg = B.TriggerRegisterUnitInRangeSimple(trig, 300, target)
        h.truthy(reg, 'TriggerRegisterUnitInRangeSimple 返回登记')
        h.eq(reg.family, 'unitinrange', 'UnitInRangeSimple family')
        h.eq(reg.range, 300, 'UnitInRangeSimple range')

        local rect = C.Rect(-50, -50, 50, 50)
        local d1 = C.CreateDestructable(fourcc('LTlt'), -10, 0, 0, 1.0, 0)
        local d2 = C.CreateDestructable(fourcc('LTlt'), 10, 0, 0, 1.0, 0)
        local before_regs = n()
        B.TriggerRegisterDestDeathInRegionEvent(trig, rect)
        h.eq(rawget(_G, 'bj_destInRegionDiesTrig'), trig, 'bj_destInRegionDiesTrig')
        h.eq(rawget(_G, 'bj_destInRegionDiesCount'), 2, '区域内 2 个可破坏物登记')
        h.eq(n(), before_regs + 2, '登记 2 个 widgetevent')
        h.eq(regs[before_regs + 1].family, 'widgetevent', 'DestDeath family 1')
        h.eq(regs[before_regs + 2].family, 'widgetevent', 'DestDeath family 2')

        C.DestroyTrigger(trig)
        C.DialogDestroy(dialog)
        C.RemoveDestructable(d1)
        C.RemoveDestructable(d2)
        C.RemoveRect(rect)
        C.RemoveUnit(unit)
        C.RemoveUnit(target)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 15. 过场电影 / 传话 / 等待 / 救援
    -----------------------------------------------------------------------
    h.test('code扩展B: SetCinematicSceneBJ/文传话/WaitForSound/WaitTransmissionDuration/Rescue', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0, p1 = C.Player(0), C.Player(1)
        local sound = C.CreateSound('voice.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(sound, 1000)

        B.SetCinematicSceneBJ(sound, fourcc('Hpal'), 1, 'Speaker', 'hello', 3.0, 2.0)
        h.eq(rawget(_G, 'bj_cineSceneLastSound'), sound, 'bj_cineSceneLastSound')
        h.eq(state(rt, sound).playing, true, 'SetCinematicSceneBJ 经 PlaySoundBJ 播放')
        local cs = ctx.game.cinematic_scene
        h.eq(cs.text, 'hello', 'cinematic text')
        h.eq(cs.speaker_title, 'Speaker', 'cinematic speaker')
        h.eq(cs.portrait_unit_id, fourcc('Hpal'), 'cinematic portraitUnitId')
        h.eq(cs.scene_duration, 3.0, 'cinematic sceneDuration')
        h.eq(cs.voiceover_duration, 2.0, 'cinematic voiceoverDuration')

        B.TryInitCinematicBehaviorBJ()
        local cine = rawget(_G, 'bj_cineSceneBeingSkipped')
        h.truthy(cine, 'bj_cineSceneBeingSkipped 已创建')
        h.eq(#state(rt, cine).registrations, rawget(_G, 'bj_MAX_PLAYERS'), '过场跳过触发器按 bj_MAX_PLAYERS 注册')
        h.eq(#state(rt, cine).actions, 1, '过场跳过触发器有动作')
        B.TryInitCinematicBehaviorBJ()
        h.eq(rawget(_G, 'bj_cineSceneBeingSkipped'), cine, 'TryInitCinematicBehaviorBJ 幂等')

        B.TryInitRescuableTriggersBJ()
        local rescue_trigger = rawget(_G, 'bj_rescueUnitBehavior')
        h.truthy(rescue_trigger, 'bj_rescueUnitBehavior 已创建')
        h.eq(#state(rt, rescue_trigger).registrations, rawget(_G, 'bj_MAX_PLAYER_SLOTS'),
            '救援触发器按 bj_MAX_PLAYER_SLOTS 注册')
        h.eq(#state(rt, rescue_trigger).actions, 1, '救援触发器有动作')
        B.TryInitRescuableTriggersBJ()
        h.eq(rawget(_G, 'bj_rescueUnitBehavior'), rescue_trigger, 'TryInitRescuableTriggersBJ 幂等')

        local force0, force1 = C.CreateForce(), C.CreateForce()
        C.ForceAddPlayer(force0, p0)
        C.ForceAddPlayer(force1, p1)
        local loc = C.Location(300, 400)
        local SET = rawget(_G, 'bj_TIMETYPE_SET')

        B.TransmissionFromUnitTypeWithNameBJ(force0, p0, fourcc('hfoo'), 'Footman', loc, sound,
            'msg type', SET, 0.5, false)
        h.near(rawget(_G, 'bj_lastTransmissionDuration'), 0.5, 1e-9, 'UnitType 传话时长')
        h.eq(rawget(_G, 'bj_lastPlayedSound'), sound, 'UnitType 传话 bj_lastPlayedSound')
        cs = ctx.game.cinematic_scene
        h.eq(cs.text, 'msg type', 'UnitType 传话文本')
        h.eq(cs.speaker_title, 'Footman', 'UnitType 传话 speaker')
        h.eq(cs.portrait_unit_id, fourcc('hfoo'), 'UnitType 传话 portrait')

        local unit = C.CreateUnit(p0, fourcc('hfoo'), 10, 20, 0)
        B.TransmissionFromUnitWithNameBJ(force0, unit, 'Unit', sound, 'msg unit', SET, 0.25, false)
        h.near(rawget(_G, 'bj_lastTransmissionDuration'), 0.25, 1e-9, 'Unit 传话时长')
        cs = ctx.game.cinematic_scene
        h.eq(cs.text, 'msg unit', 'Unit 传话文本')
        h.eq(cs.speaker_title, 'Unit', 'Unit 传话 speaker')
        h.truthy(state(rt, unit).indicator, 'Unit 传话添加 indicator')

        local prev_text = cs.text
        local prev_dur = rawget(_G, 'bj_lastTransmissionDuration')
        B.TransmissionFromUnitTypeWithNameBJ(force1, p0, fourcc('hfoo'), 'Other', loc, sound,
            'should not show', SET, 0.1, false)
        h.eq(ctx.game.cinematic_scene.text, prev_text, '非本地 force 不更新 cinematic scene')
        h.near(rawget(_G, 'bj_lastTransmissionDuration'), 0.1, 1e-9, '非本地 force 仍计算时长')
        h.near(prev_dur, 0.25, 1e-9)

        -- WaitTransmissionDuration / WaitForSoundBJ 在触发器线程里按虚拟时间等待
        rawset(_G, 'TEST', { done = {} })
        rt:run_source([=[
            local t1 = jass.CreateTrigger()
            jass.TriggerAddAction(t1, function()
                jass.WaitTransmissionDuration(nil, 1, 0.5)
                TEST.done.set = true
            end)
            jass.TriggerExecute(t1)
            TEST.t1 = t1
            local t2 = jass.CreateTrigger()
            jass.TriggerAddAction(t2, function()
                jass.WaitTransmissionDuration(nil, 99, 0.0)
                TEST.done.nil_sound = true
            end)
            jass.TriggerExecute(t2)
            TEST.t2 = t2
        ]=])
        local T = rawget(_G, 'TEST')
        h.falsy(T.done.set, 'SET 等待未到点')
        h.falsy(T.done.nil_sound, '无声音等待未到点')
        rt:advance(0.4)
        h.falsy(T.done.set, '0.4s 后 SET 仍未结束')
        rt:advance(0.1)
        h.truthy(T.done.set, '0.5s 后 SET 等待结束')
        h.falsy(T.done.nil_sound, '4.9s 时无声音等待尚未结束')
        rt:advance(4.4)
        h.falsy(T.done.nil_sound, '4.9s 时仍等待')
        rt:advance(0.1)
        h.truthy(T.done.nil_sound, '5.0s 后 bj_NOTHING_SOUND_DURATION 等待结束')
        C.DestroyTrigger(T.t1)
        C.DestroyTrigger(T.t2)

        local long_sound = C.CreateSound('long.wav', false, false, true, 12700, 12700, '')
        C.SetSoundDuration(long_sound, 1000)
        C.StartSound(long_sound)
        rawset(_G, 'TEST', { sound = long_sound, done = {} })
        rt:run_source([=[
            local t = jass.CreateTrigger()
            jass.TriggerAddAction(t, function()
                jass.WaitForSoundBJ(TEST.sound, 0.2)
                TEST.done.wait_sound = true
            end)
            jass.TriggerExecute(t)
            TEST.trig = t
        ]=])
        T = rawget(_G, 'TEST')
        rt:advance(0.7)
        h.falsy(T.done.wait_sound, 'WaitForSoundBJ 0.7s 尚未结束')
        rt:advance(0.1)
        h.truthy(T.done.wait_sound, 'WaitForSoundBJ 在 0.8s 结束（时长 1s，offset 0.2s）')
        C.DestroyTrigger(T.trig)

        -- RescueUnitBJ 与 TriggerActionUnitRescuedBJ
        local rescued = C.CreateUnit(p1, fourcc('hfoo'), 100, 200, 0)
        local pings_before = #(ctx.game.pings or {})
        B.RescueUnitBJ(rescued, p0, true)
        h.eq(ctx.handle:id_of(state(rt, rescued).owner), ctx.handle:id_of(p0), 'RescueUnitBJ 改 owner')
        h.truthy(state(rt, rescued).indicator, 'RescueUnitBJ 添加 indicator')
        h.eq(#(ctx.game.pings or {}), pings_before + 1, 'RescueUnitBJ 对本地救援者 ping')
        B.RescueUnitBJ(rescued, p0, true)
        h.eq(#(ctx.game.pings or {}), pings_before + 1, '同 owner 不再 rescue/ping')

        local rescuer_unit = C.CreateUnit(p0, fourcc('hpea'), 40, 50, 0)
        local rescued2 = C.CreateUnit(p1, fourcc('hfoo'), 60, 70, 0)
        local saved_ev = ctx.current_event
        ctx.current_event = { unit = rescued2, data = { unit = rescued2, rescuer = rescuer_unit } }
        B.TriggerActionUnitRescuedBJ()
        ctx.current_event = saved_ev
        h.eq(ctx.handle:id_of(state(rt, rescued2).owner), ctx.handle:id_of(p0),
            'TriggerActionUnitRescuedBJ 经 GetRescuer 改 owner')

        B.SetRescueUnitColorChangeBJ(false)
        h.eq(rawget(_G, 'bj_rescueChangeColorUnit'), false, 'SetRescueUnitColorChangeBJ')
        B.SetRescueBuildingColorChangeBJ(false)
        h.eq(rawget(_G, 'bj_rescueChangeColorBldg'), false, 'SetRescueBuildingColorChangeBJ')
        B.SetRescueUnitColorChangeBJ(true)
        B.SetRescueBuildingColorChangeBJ(true)

        C.DestroyForce(force0)
        C.DestroyForce(force1)
        C.RemoveLocation(loc)
        C.RemoveUnit(unit)
        C.RemoveUnit(rescued)
        C.RemoveUnit(rescuer_unit)
        C.RemoveUnit(rescued2)
        C.DestroyTrigger(cine)
        C.DestroyTrigger(rescue_trigger)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 16. 随机与 Stock
    -----------------------------------------------------------------------
    h.test('code扩展B: RandomDist/Random*InRect 与 UpdateStockAvailability/Stock 更新', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx

        B.RandomDistReset()
        h.eq(B.RandomDistChoose(), -1, '空概率表返回 -1')
        B.RandomDistAddItem(111, 10)
        B.RandomDistAddItem(222, 0)
        h.eq(B.RandomDistChoose(), 111, '唯一非零概率项')
        B.RandomDistReset()
        h.eq(B.RandomDistChoose(), -1, '重置后为空')

        local rect = C.Rect(-50, -50, 50, 50)
        local i1 = C.CreateItem(fourcc('rin1'), -10, 0)
        local i2 = C.CreateItem(fourcc('rin1'), 10, 0)
        local picked = B.RandomItemInRectSimpleBJ(rect)
        h.truthy(picked == i1 or picked == i2, 'RandomItemInRectSimpleBJ 返回候选之一')
        h.eq(rawget(_G, 'bj_itemRandomConsidered'), 2, 'RandomItemInRect 遍历计数')
        local picked2 = B.RandomItemInRectBJ(rect, nil)
        h.truthy(picked2 == i1 or picked2 == i2, 'RandomItemInRectBJ(nil filter)')

        local d1 = C.CreateDestructable(fourcc('LTlt'), -10, 0, 0, 1.0, 0)
        local d2 = C.CreateDestructable(fourcc('LTlt'), 10, 0, 0, 1.0, 0)
        local dpick = B.RandomDestructableInRectSimpleBJ(rect)
        h.truthy(dpick == d1 or dpick == d2, 'RandomDestructableInRectSimpleBJ 返回候选之一')
        h.eq(rawget(_G, 'bj_destRandomConsidered'), 2, 'RandomDestructable 遍历计数')
        local dpick2 = B.RandomDestructableInRectBJ(rect, nil)
        h.truthy(dpick2 == d1 or dpick2 == d2, 'RandomDestructableInRectBJ(nil filter)')

        -- SLK 兜底：UpdateStockAvailability 按物品 class/Level 设置允许组合
        local item_p = C.CreateItem(fourcc('rin1'), 0, 0) -- Permanent lvl1
        B.UpdateStockAvailability(item_p)
        h.eq(rawget(_G, 'bj_stockAllowedPermanent')[1], true, 'Permanent 1 标记')
        local item_c = C.CreateItem(fourcc('pnvu'), 0, 0) -- Charged lvl3
        B.UpdateStockAvailability(item_c)
        h.eq(rawget(_G, 'bj_stockAllowedCharged')[3], true, 'Charged 3 标记')
        local item_a = C.CreateItem(fourcc('ratf'), 0, 0) -- Artifact lvl7
        B.UpdateStockAvailability(item_a)
        h.eq(rawget(_G, 'bj_stockAllowedArtifact')[7], true, 'Artifact 7 标记')
        h.eq(C.GetItemType(item_p), 0, 'UpdateStockAvailability 写回 item_type，GetItemType 可读')
        h.eq(C.GetItemLevel(item_p), 1, 'UpdateStockAvailability 写回 level，GetItemLevel 可读')

        local mp = C.CreateUnit(C.Player(0), 1852666475, 0, 0, 0) -- marketplace（SLK name = marketplace）
        C.AddItemToStock(mp, fourcc('rin1'), 2, 5)
        C.AddUnitToStock(mp, fourcc('hfoo'), 1, 2)
        h.truthy(state(rt, mp).stock.items[fourcc('rin1')], 'AddItemToStock 预置')
        B.RemoveItemFromStockBJ(fourcc('rin1'), mp)
        h.eq(state(rt, mp).stock.items[fourcc('rin1')], nil, 'RemoveItemFromStockBJ 参数顺序')
        B.RemoveUnitFromStockBJ(fourcc('hfoo'), mp)
        h.eq(state(rt, mp).stock.units[fourcc('hfoo')], nil, 'RemoveUnitFromStockBJ 参数顺序')

        -- UpdateEachStockBuilding：marketplace 通过枚举补货
        ctx.game.world = ctx.game.world or {}
        ctx.game.world.random = { items_by_type = { [0] = { [1] = { fourcc('rin1') } } } }
        rawset(_G, 'bj_stockAllowedPermanent', {})
        rawset(_G, 'bj_stockAllowedCharged', {})
        rawset(_G, 'bj_stockAllowedArtifact', {})
        rawset(_G, 'bj_stockPickedItemType', 0)
        rawset(_G, 'bj_stockPickedItemLevel', 0)
        B.UpdateEachStockBuilding(0, 1)
        local entry = state(rt, mp).stock.items[fourcc('rin1')]
        h.truthy(entry, 'UpdateEachStockBuilding 给 marketplace 补货')
        h.eq(entry.current, 1, '补货 current')
        h.eq(entry.max, 1, '补货 max')
        h.eq(rawget(_G, 'bj_stockPickedItemType'), 0, 'bj_stockPickedItemType')
        h.eq(rawget(_G, 'bj_stockPickedItemLevel'), 1, 'bj_stockPickedItemLevel')

        -- PerformStockUpdates：单一允许组合时确定
        rawset(_G, 'bj_stockAllowedPermanent', { [1] = true })
        rawset(_G, 'bj_stockAllowedCharged', {})
        rawset(_G, 'bj_stockAllowedArtifact', {})
        rawset(_G, 'bj_stockPickedItemType', 9)
        rawset(_G, 'bj_stockPickedItemLevel', 9)
        B.PerformStockUpdates()
        h.eq(rawget(_G, 'bj_stockPickedItemType'), 0, 'PerformStockUpdates 选 Permanent')
        h.eq(rawget(_G, 'bj_stockPickedItemLevel'), 1, 'PerformStockUpdates 选 level 1')

        B.StartStockUpdates()
        local timer = rawget(_G, 'bj_stockUpdateTimer')
        h.truthy(timer, 'StartStockUpdates 创建 bj_stockUpdateTimer')
        local ts = state(rt, timer)
        h.eq(ts.running, true, '补货计时器运行中')
        h.eq(ts.periodic, true, '补货计时器周期')
        h.near(ts.timeout, rawget(_G, 'bj_STOCK_RESTOCK_INTERVAL'), 1e-9, '补货周期')

        C.DestroyTimer(timer)
        rawset(_G, 'bj_stockUpdateTimer', nil)
        clear_items(rt)
        clear_units(rt)
        C.RemoveRect(rect)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 17. TimerDialog 与玩家/战役元数据
    -----------------------------------------------------------------------
    h.test('code扩展B: TimerDialog* 与 SetPlayer*/SetCampaign*/SetMission* 包装', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0, p1 = C.Player(0), C.Player(1)
        local timer = C.CreateTimer()
        local td = C.CreateTimerDialog(timer)

        B.TimerDialogSetTitleBJ(td, 'hello')
        h.eq(state(rt, td).title, 'hello', 'TimerDialogSetTitleBJ')
        B.TimerDialogSetSpeedBJ(td, 2.0)
        h.near(state(rt, td).speed, 2.0, 1e-9, 'TimerDialogSetSpeedBJ')
        B.TimerDialogSetTitleColorBJ(td, 100, 0, 0, 0)
        local tc = state(rt, td).title_color
        h.eq(tc.r, 255, 'TimerDialogSetTitleColorBJ r')
        h.eq(tc.g, 0, 'TimerDialogSetTitleColorBJ g')
        h.eq(tc.a, 255, 'TimerDialogSetTitleColorBJ alpha')
        B.TimerDialogSetTimeColorBJ(td, 0, 100, 0, 0)
        tc = state(rt, td).time_color
        h.eq(tc.r, 0, 'TimerDialogSetTimeColorBJ r')
        h.eq(tc.g, 255, 'TimerDialogSetTimeColorBJ g')
        h.eq(tc.a, 255, 'TimerDialogSetTimeColorBJ alpha')
        B.TimerDialogDisplayBJ(true, td)
        h.eq(state(rt, td).shown, true, 'TimerDialogDisplayBJ')
        B.TimerDialogDisplayForPlayerBJ(false, td, p1)
        h.eq(state(rt, td).shown, true, '非本地玩家 TimerDialogDisplayForPlayerBJ 不改')
        B.TimerDialogDisplayForPlayerBJ(false, td, p0)
        h.eq(state(rt, td).shown, false, '本地玩家 TimerDialogDisplayForPlayerBJ 生效')

        B.SetPlayerMaxHeroesAllowed(3, p0)
        h.eq(C.GetPlayerTechMaxAllowed(p0, fourcc('HERO')), 3, 'SetPlayerMaxHeroesAllowed')
        B.SetPlayerTaxRateBJ(25, h.const(rt, 'PLAYER_STATE_RESOURCE_GOLD'), p0, p1)
        h.eq(C.GetPlayerTaxRate(p0, p1, h.const(rt, 'PLAYER_STATE_RESOURCE_GOLD')), 25, 'SetPlayerTaxRateBJ')

        local unit = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        rawset(_G, 'bj_setPlayerTargetColor', 3)
        local group = C.CreateGroup()
        C.GroupAddUnit(group, unit)
        C.ForGroup(group, B.SetPlayerColorBJEnum)
        h.eq(state(rt, unit).color, 3, 'SetPlayerColorBJEnum 用 bj_setPlayerTargetColor')

        local INDEX_H = rawget(_G, 'bj_CAMPAIGN_INDEX_H')
        local INDEX_XN = rawget(_G, 'bj_CAMPAIGN_INDEX_XN')
        B.SetCampaignMenuRaceBJ(INDEX_H)
        h.eq(ctx.game.campaign.menu_race, h.const(rt, 'RACE_HUMAN'), 'SetCampaignMenuRaceBJ 人族')
        B.SetCampaignMenuRaceBJ(INDEX_XN)
        h.eq(ctx.game.campaign.menu_race_ex, rawget(_G, 'bj_CAMPAIGN_OFFSET_XN'),
            'SetCampaignMenuRaceBJ 资料片 offset')
        B.SetCampaignAvailableBJ(true, INDEX_H)
        local campaign = ctx.game.campaign
        h.eq(campaign.available[INDEX_H], true, 'SetCampaignAvailableBJ 可用')
        h.eq(ctx.game.meta.tutorial_cleared, true, 'SetCampaignAvailableBJ(H) 清除教学')
        h.eq(campaign.force_select_screen, true, 'ForceCampaignSelectScreen')
        h.eq(campaign.menu_race, h.const(rt, 'RACE_HUMAN'), 'SetCampaignAvailableBJ 同步菜单种族')
        B.SetMissionAvailableBJ(true, 1001)
        h.eq(campaign.missions[1][1], true, 'SetMissionAvailableBJ 1001 -> 战役 1 任务 1')
        B.ShowCustomCampaignButton(true, 3)
        h.eq(campaign.buttons[2], true, 'ShowCustomCampaignButton 1 基 -> 0 基')
        h.eq(C.GetCustomCampaignButtonVisible(2), true, 'GetCustomCampaignButtonVisible')
        -- 电影可用性：common 层为 no-op，至少不抛错
        h.truthy(pcall(B.SetCinematicAvailableBJ, true, rawget(_G, 'bj_CINEMATICINDEX_HOP')),
            'SetCinematicAvailableBJ 可调用')

        C.DestroyGroup(group)
        C.RemoveUnit(unit)
        C.DestroyTimerDialog(td)
        C.DestroyTimer(timer)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    -----------------------------------------------------------------------
    -- 18. 槽位 / 队伍 / 暂停 / Melee AI / 共享 / 移除玩家 / 结算
    -----------------------------------------------------------------------
    h.test('code扩展B: 槽位/TeamInitPlayerSlots/OneOnOne/PauseAllUnitsBJ/PickMeleeAI/ShareAI/RemovePlayer', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        local p0 = C.Player(0)

        for i = 0, 3 do B.SetPlayerSlotAvailable(C.Player(i), C.MAP_CONTROL_USER) end
        B.TeamInitPlayerSlots(2)
        h.eq(C.GetPlayerTeam(C.Player(0)), 0, 'TeamInit p0')
        h.eq(C.GetPlayerTeam(C.Player(1)), 1, 'TeamInit p1')
        h.eq(C.GetPlayerTeam(C.Player(2)), 0, 'TeamInit p2')
        h.eq(C.GetPlayerTeam(C.Player(3)), 1, 'TeamInit p3')
        B.OneOnOneInitPlayerSlots()
        h.eq(C.GetPlayerTeam(C.Player(0)), 0, 'OneOnOneInitPlayerSlots p0')
        h.eq(C.GetPlayerTeam(C.Player(1)), 1, 'OneOnOneInitPlayerSlots p1')
        h.eq(C.GetPlayerTeam(C.Player(2)), 0, 'OneOnOneInitPlayerSlots p2')
        h.eq(C.GetPlayerTeam(C.Player(3)), 1, 'OneOnOneInitPlayerSlots p3')

        -- PauseAllUnitsBJ：暂停所有玩家单位 + 电脑 AI
        local u0 = C.CreateUnit(p0, fourcc('hfoo'), 0, 0, 0)
        local u5 = C.CreateUnit(C.Player(5), fourcc('hfoo'), 0, 0, 0)
        B.PauseAllUnitsBJ(true)
        h.eq(state(rt, u0).paused, true, 'PauseAllUnitsBJ(true) 用户单位')
        h.eq(state(rt, u5).paused, true, 'PauseAllUnitsBJ(true) 电脑单位')
        local ai5 = ctx.game.ai and ctx.game.ai.players and ctx.game.ai.players[5]
        h.truthy(ai5, 'PauseCompAI 建立 AI 状态')
        h.eq(ai5.paused, true, 'PauseCompAI 暂停电脑 AI')
        B.PauseAllUnitsBJ(false)
        h.eq(state(rt, u0).paused, false, 'PauseAllUnitsBJ(false) 恢复')
        h.eq(ai5.paused, false, 'PauseCompAI 恢复')

        -- PickMeleeAI：NEWBIE 固定 s1；非 NEWBIE 在可用脚本间随机
        local p1 = C.Player(1)
        ctx.game.ai = ctx.game.ai or { players = {}, history = {}, commands = {} }
        ctx.game.ai.players[1] = ctx.game.ai.players[1] or { commands = {} }
        ctx.game.ai.players[1].difficulty = h.const(rt, 'AI_DIFFICULTY_NEWBIE')
        B.PickMeleeAI(p1, 'easy.ai', 'h1.ai', 'h2.ai')
        h.eq(ctx.game.ai.players[1].script, 'easy.ai', 'PickMeleeAI NEWBIE 固定 s1')
        ctx.game.ai.players[1].difficulty = h.const(rt, 'AI_DIFFICULTY_NORMAL')
        B.PickMeleeAI(p1, 'only.ai')
        h.eq(ctx.game.ai.players[1].script, 'only.ai', 'PickMeleeAI 仅 s1')
        B.PickMeleeAI(p1, 's1.ai', 's2.ai')
        local script = ctx.game.ai.players[1].script
        h.truthy(script == 's1.ai' or script == 's2.ai', 'PickMeleeAI 两个脚本随机')

        -- ShareEverythingWithTeamAI：只对同盟的电脑玩家共享
        local computer4 = C.Player(4)
        local PASSIVE = h.const(rt, 'ALLIANCE_PASSIVE')
        local VISION = h.const(rt, 'ALLIANCE_SHARED_VISION')
        local CONTROL = h.const(rt, 'ALLIANCE_SHARED_CONTROL')
        local ADV = h.const(rt, 'ALLIANCE_SHARED_ADVANCED_CONTROL')
        C.SetPlayerAlliance(p0, computer4, PASSIVE, true)
        C.SetPlayerAlliance(computer4, p0, PASSIVE, true)
        B.ShareEverythingWithTeamAI(p0)
        h.truthy(C.GetPlayerAlliance(p0, computer4, VISION), 'ShareAI VISION')
        h.truthy(C.GetPlayerAlliance(p0, computer4, CONTROL), 'ShareAI CONTROL')
        h.truthy(C.GetPlayerAlliance(p0, computer4, ADV), 'ShareAI ADVANCED_CONTROL')
        h.falsy(C.GetPlayerAlliance(p0, C.Player(5), VISION), '未同盟电脑不共享')

        -- RemovePlayerPreserveUnitsBJ：victory / defeat 分支都移除玩家并记录
        B.RemovePlayerPreserveUnitsBJ(C.Player(1), h.const(rt, 'PLAYER_GAME_RESULT_DEFEAT'), false)
        h.eq(ctx.game.meta.left_players[1].result, h.const(rt, 'PLAYER_GAME_RESULT_DEFEAT'), 'defeat 结果记录')
        h.eq(C.GetPlayerSlotState(C.Player(1)), h.const(rt, 'PLAYER_SLOT_STATE_LEFT'), 'defeat 后槽位 LEFT')
        B.RemovePlayerPreserveUnitsBJ(C.Player(2), h.const(rt, 'PLAYER_GAME_RESULT_VICTORY'), false)
        h.eq(ctx.game.meta.left_players[2].result, h.const(rt, 'PLAYER_GAME_RESULT_VICTORY'), 'victory 结果记录')

        clear_units(rt)
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

    h.test('code扩展B: MeleeTournamentFinishNowRuleA 平局与胜负分支', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local B = rt.api.modules['jass.code']
        local ctx = rt.ctx
        h.eq(B.MeleeWasUserPlayer(C.Player(0)), true)
        h.falsy(rawget(_G, 'bj_meleeGameOver'), '初始 gameOver=false')

        -- 默认 4 个用户玩家分数均为 1、互不同盟；multiplier=3 时 1 < 3*1 → 平局
        B.MeleeTournamentFinishNowRuleA(3)
        h.eq(rawget(_G, 'bj_meleeGameOver'), true, 'RuleA 设置 bj_meleeGameOver')
        h.eq(ctx.game.meta.left_players[0].result, h.const(rt, 'PLAYER_GAME_RESULT_TIE'), '平局 result=TIE')
        h.eq(ctx.game.meta.left_players[1].result, h.const(rt, 'PLAYER_GAME_RESULT_TIE'), '平局 p1 TIE')
        h.eq(ctx.game.meta.left_players[3].result, h.const(rt, 'PLAYER_GAME_RESULT_TIE'), '平局 p3 TIE')
        h.eq(ctx.game.meta.left_players[4], nil, '电脑玩家不参与结算')

        -- 新 runtime 验证 multiplier=1 的胜负分支：一队胜、其他队败
        h.dispose_all()
        rt = h.runtime()
        C = rt.api.modules['jass.common']
        B = rt.api.modules['jass.code']
        ctx = rt.ctx
        B.MeleeTournamentFinishNowRuleA(1)
        local left = ctx.game.meta.left_players
        local victory, defeat = 0, 0
        for _, pid in ipairs({ 0, 1, 2, 3 }) do
            local r = left[pid] and left[pid].result
            if r == h.const(rt, 'PLAYER_GAME_RESULT_VICTORY') then victory = victory + 1 end
            if r == h.const(rt, 'PLAYER_GAME_RESULT_DEFEAT') then defeat = defeat + 1 end
        end
        h.eq(victory, 1, 'multiplier=1 应恰好 1 队（1 人）胜利')
        h.eq(defeat, 3, 'multiplier=1 其余 3 人失败')
        h.eq(rawget(_G, 'bj_meleeGameOver'), true, 'gameOver=true')

        -- 已结束时 MeleeTriggerTournamentFinishNow 直接返回
        local before = ctx.game.meta.left_players[0].count or 1
        B.MeleeTriggerTournamentFinishNow()
        h.eq(ctx.game.meta.left_players[0].count or 1, before, 'gameOver 后不再重复结算')
        h.eq(#rt:errors(), 0, '不应有运行期错误')
    end)

end

return define
