-- tests/test_japi_misc_ext.lua — jass.japi 其余 221 个平台扩展（位运算/字符串/特效组/表格/杂项）
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end

    ---------------------------------------------------------------------------
    -- 1. 覆盖：221 个分配名字全部由本模块独立注册
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 221 个分配函数全部独立注册', function()
        local rt = h.runtime()
        local names = {}
        for line in io.lines(SIM_ROOT .. '/logs/assign_japi_misc.txt') do
            line = line:gsub('\r$', '')
            if line ~= '' then names[#names + 1] = line end
        end
        h.eq(#names, 221, '分配表函数数')
        local J = rt.api.modules['jass.japi']
        local missing, no_wrapper = {}, {}
        for _, name in ipairs(names) do
            if not rt.api:impl_of('jass.japi', name) then missing[#missing + 1] = name end
            if type(J[name]) ~= 'function' then no_wrapper[#no_wrapper + 1] = name end
        end
        h.eq(#missing, 0, '缺失实现: ' .. table.concat(missing, ','))
        h.eq(#no_wrapper, 0, '缺失包装器: ' .. table.concat(no_wrapper, ','))
        h.eq(rt.ctx.japi.misc_ext_registered, 221, '本模块独立注册数量')
        h.eq(rt.ctx.japi.misc_ext_skipped, 0, '不应跳过/覆盖已有实现')
        -- 调用后不应落进通用层 stub
        h.eq(J.DzBitAnd(0xF0, 0x0F), 0)
        h.eq(J.DzStringTrim(' x '), 'x')
        h.eq(rt.api.stub_stats['jass.japi.DzBitAnd'], nil, 'DzBitAnd 不应走通用层')
        h.eq(rt.api.stub_stats['jass.japi.DzStringTrim'], nil, 'DzStringTrim 不应走通用层')
        h.eq(rt.api.call_counts['jass.japi.DzBitAnd'] ~= nil, true)
    end)

    h.test('JAPI扩展M: 221 个分配函数无参调用均不抛错', function()
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']
        local names = {}
        for line in io.lines(SIM_ROOT .. '/logs/assign_japi_misc.txt') do
            line = line:gsub('\r$', '')
            if line ~= '' then names[#names + 1] = line end
        end
        local failures = {}
        for _, name in ipairs(names) do
            local ok, err = pcall(J[name])
            if not ok then failures[#failures + 1] = name .. ': ' .. tostring(err) end
        end
        h.eq(#failures, 0, table.concat(failures, ' | '))
        -- 清理无参调用顺带创建的句柄/计时器，避免干扰后续用例
        local S = rt.ctx.japi
        for _, g in pairs(S.effect_groups or {}) do
            if rt.ctx.handle:is_valid(g) then J.DzEffectGroupDestroy(g) end
        end
        for id in pairs((S.timers and S.timers.list) or {}) do J.timer_destroy(id) end
    end)

    ---------------------------------------------------------------------------
    -- 2. 位运算
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: DzBit 32 位位运算与位/字节读写', function()
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']

        h.eq(J.DzBitAnd(0xF0F0, 0x0FF0), 0x00F0)
        h.eq(J.DzBitOr(0x00F0, 0x0F00), 0x0FF0)
        h.eq(J.DzBitXor(0xFF00, 0x0FF0), 0xF0F0)
        h.eq(J.DzBitNot(0), -1)
        h.eq(J.DzBitNot(0xFFFFFFFF), 0)
        h.eq(J.DzBitNot(0x7FFFFFFF), -2147483648)
        h.eq(J.DzBitAnd(-1, 0xFF), 0xFF, '负数按 32 位补码参与运算')

        h.eq(J.DzBitShiftLeft(1, 4), 16)
        h.eq(J.DzBitShiftLeft(1, 31), -2147483648, '32 位有符号溢出')
        h.eq(J.DzBitShiftLeft(1, 32), 0)
        h.eq(J.DzBitShiftRight(8, 2), 2)
        h.eq(J.DzBitShiftRight(-8, 1), -4, '算术右移保留符号')
        h.eq(J.DzBitShiftRight(0xFFFFFFFF, 1), -1)
        h.eq(J.DzBitShiftRight(1, 32), 0)
        h.eq(J.DzBitShiftRight(-1, 32), -1)
        h.eq(J.DzBitShiftLeft(0x10, -1), 8, '负位移转为反向位移')
        h.eq(J.DzBitShiftRight(8, -1), 16)

        h.eq(J.DzBitGet(0x10, 4), 1)
        h.eq(J.DzBitGet(0x10, 3), 0)
        h.eq(J.DzBitGet(0x80000000, 31), 1)
        h.eq(J.DzBitGet(0, 32), 0)
        h.eq(J.DzBitSet(0, 4, 1), 16)
        h.eq(J.DzBitSet(0x10, 4, 0), 0)
        h.eq(J.DzBitSet(0, 31, 1), -2147483648)

        h.eq(J.DzBitGetByte(0x12345678, 0), 0x78)
        h.eq(J.DzBitGetByte(0x12345678, 1), 0x56)
        h.eq(J.DzBitGetByte(0x12345678, 2), 0x34)
        h.eq(J.DzBitGetByte(0x12345678, 3), 0x12)
        h.eq(J.DzBitGetByte(0x12345678, 4), 0)
        local v = J.DzBitSetByte(0, 1, 0xAB)
        h.eq(v, 0xAB00)
        h.eq(J.DzBitGetByte(v, 1), 0xAB)
        h.eq(J.DzBitSetByte(0x12345678, 0, 0xFF), 0x123456FF)

        h.eq(J.DzBitToInt(0x78, 0x56, 0x34, 0x12), 0x12345678)
        h.eq(J.DzBitToInt(0xFF, 0xFF, 0xFF, 0xFF), -1)
        h.eq(J.DzBitToInt(0, 0, 0, 0x80), -2147483648)
        local all = 0
        all = J.DzBitSetByte(all, 0, 0x78)
        all = J.DzBitSetByte(all, 1, 0x56)
        all = J.DzBitSetByte(all, 2, 0x34)
        all = J.DzBitSetByte(all, 3, 0x12)
        h.eq(all, 0x12345678, 'SetByte 组合可按字节读回')
        local x = -123456789
        h.eq(J.DzBitToInt(J.DzBitGetByte(x, 0), J.DzBitGetByte(x, 1),
            J.DzBitGetByte(x, 2), J.DzBitGetByte(x, 3)), x, 'ToInt/GetByte 往返')
    end)

    ---------------------------------------------------------------------------
    -- 3. 字符串
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: DzString 查找、替换、插入和裁剪', function()
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']

        h.eq(J.DzStringContains('Hello World', 'World', true), true)
        h.eq(J.DzStringContains('Hello World', 'world', true), false)
        h.eq(J.DzStringContains('Hello World', 'world', false), true)
        h.eq(J.DzStringContains('abc', '', true), true)

        h.eq(J.DzStringFind('abcabc', 'bc', 0, true), 1)
        h.eq(J.DzStringFind('abcabc', 'bc', 2, true), 4)
        h.eq(J.DzStringFind('abcabc', 'BC', 0, false), 1)
        h.eq(J.DzStringFind('abcabc', 'BC', 0, true), -1)
        h.eq(J.DzStringFind('abc', 'z', 0, true), -1)
        h.eq(J.DzStringFind('abc', '', 3, true), 3)
        h.eq(J.DzStringFind('abc', 'a', 5, true), -1)

        h.eq(J.DzStringFindFirstOf('hello', 'lo', 0, true), 2)
        h.eq(J.DzStringFindFirstOf('hello', 'LO', 0, false), 2)
        h.eq(J.DzStringFindFirstOf('hello', 'lo', 3, true), 3)
        h.eq(J.DzStringFindFirstOf('hello', '', 0, true), -1)
        h.eq(J.DzStringFindFirstNotOf('aaab', 'a', 0, true), 3)
        h.eq(J.DzStringFindFirstNotOf('aaab', 'a', 4, true), -1)
        h.eq(J.DzStringFindFirstNotOf('abc', '', 0, true), 0)

        h.eq(J.DzStringFindLastOf('abcabc', 'ab', 5, true), 4)
        h.eq(J.DzStringFindLastOf('abcabc', 'ab', 0, true), 0)
        h.eq(J.DzStringFindLastOf('abcabc', 'x', 5, true), -1)
        h.eq(J.DzStringFindLastOf('abcabc', 'ab', nil, true), 4)
        h.eq(J.DzStringFindLastNotOf('abcabc', 'abc', 5, true), -1)
        h.eq(J.DzStringFindLastNotOf('abcabx', 'abc', 5, true), 5)
        h.eq(J.DzStringFindLastNotOf('abcabx', 'abc', 3, true), -1)

        h.eq(J.DzStringInsert('abcd', 2, 'XY'), 'abXYcd')
        h.eq(J.DzStringInsert('abcd', 0, 'X'), 'Xabcd')
        h.eq(J.DzStringInsert('abcd', 99, 'X'), 'abcdX')
        h.eq(J.DzStringInsert('abcd', -3, 'X'), 'Xabcd')

        h.eq(J.DzStringReplace('a-b-a', 'a', 'X', true), 'X-b-X')
        h.eq(J.DzStringReplace('aA', 'a', 'X', true), 'XA')
        h.eq(J.DzStringReplace('aA', 'a', 'X', false), 'XX')
        h.eq(J.DzStringReplace('abc', '', 'X', true), 'abc')

        h.eq(J.DzStringReverse('abcd'), 'dcba')
        h.eq(J.DzStringReverse(''), '')
        h.eq(J.DzStringTrim(' \t hello \r\n '), 'hello')
        h.eq(J.DzStringTrimLeft('  hi  '), 'hi  ')
        h.eq(J.DzStringTrimRight('  hi  '), '  hi')
        h.eq(J.DzStringTrim('   '), '')
    end)

    ---------------------------------------------------------------------------
    -- 4. 特效属性：Dz* 与 EX* 共用 state.japi_effect
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 特效属性读写与 EX*/Dz* 状态互通', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local u = C.CreateUnit(C.Player(0), fourcc('hfoo'), 0, 0, 0)
        local e = C.AddSpecialEffect('Misc.mdx', 10, 20)

        h.eq(J.DzGetEffectVertexColor(e), 0xFFFFFFFF)
        h.eq(J.DzGetEffectVertexAlpha(e), 255)

        J.DzSetEffectVertexColor(e, 0xFF112233)
        J.DzSetEffectVertexAlpha(e, 128)
        h.eq(J.DzGetEffectVertexColor(e), 0xFF112233)
        h.eq(J.DzGetEffectVertexAlpha(e), 128)
        h.eq(J.EXGetEffectColor(e), 0x80112233, 'EXGetEffectColor 应看到同步后的 ARGB')

        J.DzSetEffectPos(e, 100.0, 200.0, 5.0)
        h.near(J.EXGetEffectX(e), 100.0)
        h.near(J.EXGetEffectY(e), 200.0)
        h.near(J.EXGetEffectZ(e), 5.0)
        local st = rt.ctx.handle:rec_of(e).state
        h.near(st.x, 100.0, 1e-6, '基础 effect state 的 x 同步')

        J.DzSetEffectScale(e, 2.5)
        h.near(J.EXGetEffectSize(e), 2.5, 1e-6, 'DzSetEffectScale 与 EXGetEffectSize 互通')
        J.DzSetEffectVisible(e, false)
        J.DzSetEffectFogVisible(e, false)
        J.DzSetEffectMaskVisible(e, false)
        h.eq(J.DzSetEffectAlwaysRender(e, true), true)
        h.eq(J.DzSetEffectGroupBlacklist(e, true), true)
        h.eq(J.DzSetEffectAttachedModelScale(e, 2.0, 3.0, 4.0), true)
        J.DzSetEffectTeamColor(e, 2)
        J.DzSetEffectModel(e, 'Custom.mdx')
        J.DzSetEffectAnimation(e, 7, 3)
        local p = st.japi_effect
        h.eq(p.visible, false)
        h.eq(p.fog_visible, false)
        h.eq(p.mask_visible, false)
        h.eq(p.always_render, true)
        h.eq(p.group_blacklist, true)
        h.near(p.attached_scale[1], 2.0)
        h.near(p.attached_scale[3], 4.0)
        h.eq(p.team_color, 2)
        h.eq(p.animation, 7)
        h.eq(p.animation_flag, 3)
        h.eq(st.model, 'Custom.mdx')
        h.truthy(rt.ctx.japi.model_cache['Custom.mdx'], 'SetEffectModel 记入模型缓存')

        J.DzPlayEffectAnimation(e, 'Stand', 'Link')
        h.eq(p.animation, 'Stand')
        h.eq(p.animation_link, 'Link')

        h.eq(J.DzEffectBindEffect(u, 'overhead', e) == nil, true)
        h.eq(p.bound_to, u)
        h.eq(p.attach_point, 'overhead')
        C.SetUnitX(u, 500.0)
        C.SetUnitY(u, 600.0)
        rt.ctx.handle:rec_of(u).state.z = 25.0
        h.eq(J.DzUpdateEffectSmartPosition(e), true)
        h.near(J.EXGetEffectX(e), 500.0)
        h.near(J.EXGetEffectY(e), 600.0)
        h.near(J.EXGetEffectZ(e), 25.0)

        J.DzEffectReplayBirth(e)
        h.eq(p.replayed, true)

        C.DestroyEffect(e)
        C.RemoveUnit(u)
    end)

    ---------------------------------------------------------------------------
    -- 5. 特效组与句柄映射/哈希表
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 特效组增删、范围矩形枚举、回调与句柄存取', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local e1 = C.AddSpecialEffect('a.mdx', 0.0, 0.0)
        local e2 = C.AddSpecialEffect('b.mdx', 100.0, 0.0)
        local e3 = C.AddSpecialEffect('c.mdx', 500.0, 0.0)

        local g = J.DzEffectGroupCreate()
        h.truthy(g ~= nil and g ~= 0, 'DzEffectGroupCreate 应返回句柄')
        h.eq(rt.ctx.handle:type_of(g), 'dzeffectgroup')
        h.eq(J.DzEffectGroupGetSize(g), 0)
        h.eq(J.DzEffectGroupAdd(g, e1, false), 1)
        h.eq(J.DzEffectGroupAdd(g, e1, false), 1, '不允许重复时大小不变')
        h.eq(J.DzEffectGroupAdd(g, e1, true), 2, '允许重复时可重复加入')
        h.eq(J.DzEffectGroupContains(g, e1), true)
        h.eq(J.DzEffectGroupAt(g, 0), e1)
        h.eq(J.DzEffectGroupAt(g, 1), e1)
        h.eq(J.DzEffectGroupAt(g, 2), nil)
        h.eq(J.DzEffectGroupRemove(g, e1, true), true)
        h.eq(J.DzEffectGroupGetSize(g), 1)
        h.eq(J.DzEffectGroupRemove(g, e1, false), true)
        h.eq(J.DzEffectGroupGetSize(g), 0)
        h.eq(J.DzEffectGroupContains(g, e1), false)
        h.eq(J.DzEffectGroupRemove(g, e1, false), false)

        h.eq(J.DzEffectGroupAdd(g, e2, false), 1)
        h.eq(J.DzEffectGroupAdd(g, e3, false), 2)
        -- 清空后按范围枚举：e1(0,0)、e2(100,0) 在 150 内，e3(500,0) 不在
        h.eq(J.DzEffectGroupEnumRange(g, 0.0, 0.0, 150.0, true, false), 2)
        h.eq(J.DzEffectGroupGetSize(g), 2)
        h.eq(J.DzEffectGroupContains(g, e1), true)
        h.eq(J.DzEffectGroupContains(g, e2), true)
        h.eq(J.DzEffectGroupContains(g, e3), false)
        -- clear=false 时已存在的效果不再重复加入
        h.eq(J.DzEffectGroupEnumRange(g, 0.0, 0.0, 50.0, false, false), 0)
        h.eq(J.DzEffectGroupGetSize(g), 2)

        local rect = C.Rect(-10.0, -10.0, 10.0, 10.0)
        h.eq(J.DzEffectGroupEnumRect(g, rect, true, false), 1)
        h.eq(J.DzEffectGroupGetSize(g), 1)
        h.eq(J.DzEffectGroupContains(g, e1), true)
        h.eq(J.DzEffectGroupContains(g, e2), false)

        -- 回调枚举：DzGetEnumEffect 在回调内可读，回调后恢复
        local visited, count = {}, 0
        local n = J.DzForEffectGroup(g, function(effect)
            count = count + 1
            h.eq(effect, J.DzGetEnumEffect(), '回调参数与 DzGetEnumEffect 一致')
            visited[#visited + 1] = effect
        end)
        h.eq(n, 1)
        h.eq(count, 1)
        h.eq(visited[1], e1)
        h.eq(J.DzGetEnumEffect(), nil, '枚举结束后 DzGetEnumEffect 应恢复')
        h.eq(J.DzForEffectGroup(g, nil), 0, '空回调返回 0')

        -- 句柄/ID 存入哈希表并可还原
        local ht = C.InitHashtable()
        h.eq(J.SaveDzEffectGroupHandle(ht, 1, 2, g), true)
        h.eq(J.LoadDzEffectGroupHandle(ht, 1, 2), g)
        h.eq(C.HaveSavedHandle(ht, 1, 2), true, 'SaveDzEffectGroupHandle 应可被 HaveSavedHandle 看到')
        h.eq(J.LoadDzEffectGroupHandle(ht, 9, 9), nil)
        local gid = C.GetHandleId(g)
        h.eq(J.DzHandle2EffectGroup(gid), g)
        h.eq(J.DzSaveHandleId(ht, 3, 4, gid), true)
        h.eq(J.DzLoadHandleId(ht, 3, 4), gid)
        h.eq(J.DzHandle2EffectGroup(J.DzLoadHandleId(ht, 3, 4)), g)
        h.eq(J.DzSaveHandleIdEx(ht, 5, 6, 12345, 7), true)
        h.eq(J.DzLoadHandleId(ht, 5, 6), 12345)
        local entry = rt.ctx.handle:rec_of(ht).state.parents[5][6]
        h.eq(entry.handle_type, 7, 'DzSaveHandleIdEx 保存 handleType')
        h.eq(J.DzLoadHandleId(ht, 7, 7), 0)

        h.eq(J.DzEffectGroupDestroy(g), true)
        h.eq(J.DzEffectGroupDestroy(g), false)
        h.eq(J.DzHandle2EffectGroup(gid), nil, '销毁后 Handle2EffectGroup 返回 nil')

        C.DestroyEffect(e1)
        C.DestroyEffect(e2)
        C.DestroyEffect(e3)
        C.FlushParentHashtable(ht)
    end)

    ---------------------------------------------------------------------------
    -- 6. 物品属性 / 文字标签
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 物品属性与文字标签状态读写', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local item = C.CreateItem(fourcc('phea'), 0.0, 0.0)

        h.near(J.DzItemGetSize(item), 0.0)
        h.eq(J.DzItemGetVertexColor(item), 0xFFFFFFFF)
        h.near(J.DzGetItemCollisionSize(item), 0.0)

        J.DzItemSetSize(item, 1.75)
        h.near(J.DzItemGetSize(item), 1.75)
        h.near(J.EXGetItemSize(item), 1.75, 1e-6, 'DzItemSetSize 与 EXGetItemSize 互通')
        J.DzSetItemCollisionSize(item, 12.5)
        h.near(J.DzGetItemCollisionSize(item), 12.5)

        J.DzItemMatScale(item, 2.0, 3.0, 4.0)
        J.DzItemMatRotateX(item, 10.0)
        J.DzItemMatRotateY(item, 20.0)
        J.DzItemMatRotateZ(item, 30.0)
        local matrix = rt.ctx.handle:rec_of(item).state.japi.matrix
        h.near(matrix[1], 2.0)
        h.near(matrix[2], 3.0)
        h.near(matrix[3], 4.0)
        h.near(matrix[4], 10.0)
        h.near(matrix[5], 20.0)
        h.near(matrix[6], 30.0)
        J.DzItemMatReset(item)
        matrix = rt.ctx.handle:rec_of(item).state.japi.matrix
        h.near(matrix[1], 1.0)
        h.near(matrix[4], 0.0)
        h.near(matrix[6], 0.0)
        -- 原有 EXItemMat* 修改的同一份 bag 能被 Dz* 看到
        J.EXItemMatScale(item, 5.0, 6.0, 7.0)
        J.EXItemMatRotateZ(item, 90.0)
        matrix = rt.ctx.handle:rec_of(item).state.japi.matrix
        h.near(matrix[1], 5.0)
        h.near(matrix[6], 90.0)
        J.EXSetItemColor(item, 0xAABBCCDD)
        h.eq(J.DzItemGetVertexColor(item), 0xAABBCCDD)
        C.RemoveItem(item)

        local tag = C.CreateTextTag()
        h.eq(J.DzTextTagGetShadowColor(tag), 0xFF000000)
        J.DzTextTagSetShadowColor(tag, 0x80123456)
        h.eq(J.DzTextTagGetShadowColor(tag), 0x80123456)
        J.DzTextTagSetStartAlpha(tag, 100)
        h.eq(rt.ctx.handle:rec_of(tag).state.japi_start_alpha, 100)
        h.eq(J.DzTextTagGetFont(), '')
        J.DzTextTagSetFont('Fonts\\Test.ttf')
        h.eq(J.DzTextTagGetFont(), 'Fonts\\Test.ttf')
        J.SetTextTagMaxCount(500)
        h.eq(rt.ctx.japi.texttag_max_count, 500)
        C.DestroyTextTag(tag)
    end)

    ---------------------------------------------------------------------------
    -- 7. 单位组 / 选中单位 / 攻击技能 / 队列动画
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 单位组、选中单位、攻击技能与队列动画', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local p0 = C.Player(0)
        local u1 = C.CreateUnit(p0, fourcc('hfoo'), 0.0, 0.0, 0.0)
        local u2 = C.CreateUnit(p0, fourcc('Hpal'), 10.0, 0.0, 0.0)

        local grp = C.CreateGroup()
        C.GroupAddUnit(grp, u1)
        C.GroupAddUnit(grp, u2)
        h.eq(J.DzGroupGetCount(grp), 2)
        h.eq(J.DzGroupGetUnitAt(grp, 0), u1, 'DzGroupGetUnitAt 为 0 起点')
        h.eq(J.DzGroupGetUnitAt(grp, 1), u2)
        h.eq(J.DzGroupGetUnitAt(grp, 2), nil)
        C.DestroyGroup(grp)

        C.ClearSelection()
        C.SelectUnit(u1, true)
        C.SelectUnit(u2, true)
        h.eq(J.DzGetLocalSelectUnitCount(), 2)
        h.eq(J.DzGetLocalSelectUnit(0), u1)
        h.eq(J.DzGetLocalSelectUnit(1), u2)
        h.eq(J.DzGetLocalSelectUnit(2), nil)
        h.eq(J.GetPlayerSelectedUnit(0), u1)
        h.eq(J.DzGetSelectedLeaderUnit(), u2, '有英雄选中时优先返回英雄')

        h.eq(J.DzGetAttackAbility(u1), J.DzGetAttackAbility(u1), '攻击技能句柄应缓存复用')
        local ab = J.DzGetAttackAbility(u1)
        h.eq(rt.ctx.handle:type_of(ab), 'ability')
        h.eq(J.EXGetAbilityId(ab), 0x4161746B) -- 'Aatk'
        h.eq(J.DzGetAttackAbility(u2) ~= ab, true, '不同单位有不同的攻击技能句柄')

        J.QueueUnitPrimaryAnim(u1, 5, 2, true)
        J.QueueUnitPrimaryAnim(u1, 6, 0, false)
        local queue = rt.ctx.handle:rec_of(u1).state.japi.primary_anim_queue
        h.eq(#queue, 2)
        h.eq(queue[1].anim_id, 5)
        h.eq(queue[1].anim_flags, 2)
        h.eq(queue[1].notify_change, true)
        h.eq(queue[2].anim_id, 6)
        h.eq(queue[2].notify_change, false)

        C.ClearSelection()
        C.RemoveUnit(u1)
        C.RemoveUnit(u2)
    end)

    ---------------------------------------------------------------------------
    -- 8. 构建/目标/换装上下文与选中物品
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 构建/目标/换装上下文与物品/过滤器查询', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local S = rt.ctx.japi
        local p0 = C.Player(0)
        local u1 = C.CreateUnit(p0, fourcc('hfoo'), 0.0, 0.0, 0.0)
        local u2 = C.CreateUnit(p0, fourcc('hpal'), 20.0, 0.0, 0.0)
        local item = C.CreateItem(fourcc('phea'), 0.0, 0.0)

        S.on_build = { agent = u1, order_id = 111, order_type = 2 }
        h.eq(J.DzGetOnBuildAgent(), u1)
        h.eq(J.DzGetOnBuildOrderId(), 111)
        h.eq(J.DzGetOnBuildOrderType(), 2)
        S.on_target = { abil_id = 222, agent = u1, instant_target = u2, order_id = 333, order_type = 4 }
        h.eq(J.DzGetOnTargetAbilId(), 222)
        h.eq(J.DzGetOnTargetAgent(), u1)
        h.eq(J.DzGetOnTargetInstantTarget(), u2)
        h.eq(J.DzGetOnTargetOrderId(), 333)
        h.eq(J.DzGetOnTargetOrderType(), 4)
        S.swap_item_slot = { from_slot = 1, to_slot = 5 }
        h.eq(J.DzGetSwapItemSlotEventFromSlotID(), 1)
        h.eq(J.DzGetSwapItemSlotEventToSlotID(), 5)
        S.async_building = { ability_id = 444, unit_id = 555 }
        h.eq(J.DzAsyncGetCurrentBuildingAbilityId(), 444)
        h.eq(J.DzAsyncGetCurrentBuildingUnitId(), 555)
        S.local_chat_recipient = 3
        h.eq(J.DzGetLocalChatRecipient(), 3)

        h.eq(J.RegisterCmScriptEvent(0xE00001), true)
        h.truthy(S.cm_events[0xE00001])
        local cm_cb = function() end
        J.SetCmScriptCallback(cm_cb)
        h.eq(S.cm_callback, cm_cb)
        S.cm_event_id = 0xE00001
        S.cm_unit = u1
        h.eq(J.GetCmEventId(), 0xE00001)
        h.eq(J.GetCmUnit(), u1)
        rt.ctx.current_event = {
            id = 0xE00002, unit = u2,
            data = { cm_event_id = 0xE00003, cm_unit = u2, damage = 77.5 },
        }
        h.eq(J.GetCmEventId(), 0xE00003)
        h.eq(J.GetCmUnit(), u2)
        h.near(J.GetEventDamage(), 77.5, 1e-6, 'GetEventDamage 应转发 common 事件数据')
        rt.ctx.current_event = nil

        S.extra = S.extra or {}
        S.extra[9] = true
        h.eq(J.RequestExtraBooleanData3(9, nil, '', '', false, 0, 0, 0), true)

        S.active_patron = { [C.GetHandleId(u1)] = { [0] = u2 } }
        h.eq(J.DzGetActivePatron(u1, p0), u2)
        S.last_selected_item = item
        h.eq(J.DzGetLastSelectedItem(), item)
        S.player_last_selected_item = { [0] = item }
        h.eq(J.DzGetPlayerLastSelectedItem(p0), item)
        S.current_filter = u1
        h.eq(J.GetCurrentFilter(), u1)
        S.current_filter = nil

        C.RemoveItem(item)
        C.RemoveUnit(u1)
        C.RemoveUnit(u2)
    end)

    ---------------------------------------------------------------------------
    -- 9. 平台开关 / 聊天 / 剪贴板 / 日志 / 杂项 EX
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 平台开关、聊天、剪贴板、日志与网络默认', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local S = rt.ctx.japi
        local p0 = C.Player(0)
        local u = C.CreateUnit(p0, fourcc('hfoo'), 0.0, 0.0, 0.0)

        h.eq(S.options.item_preselect_ui, true)
        J.DzDisableItemPreselectUi()
        h.eq(S.options.item_preselect_ui, false)
        J.DisableItemPreselectUi()
        h.eq(S.options.item_preselect_ui, false)
        J.DzDisableUnitPreselectUi()
        h.eq(S.options.unit_preselect_ui, false)
        J.DzDisableLoadingPressAKey()
        h.eq(S.options.loading_press_a_key, false)
        J.DzDisableRemoveExtraDeadHero()
        h.eq(S.options.remove_extra_dead_hero, false)
        J.DzDisableAttackSpeedLimit()
        h.eq(S.options.attack_speed_limit, false)
        J.DzEnableHashtableSetNull(true)
        h.eq(S.options.hashtable_set_null, true)
        J.DzSetBuffBarShowDuplicatedBuff(true)
        h.eq(S.options.buffbar_show_duplicated, true)
        J.DzSetMoveSpeedBonusesStack(true)
        h.eq(S.options.move_speed_bonuses_stack, true)
        J.DzUnlockBlpSizeLimit(true)
        h.eq(S.options.blp_size_limit_unlocked, true)
        J.DzUnlockOpCodeLimit(true)
        h.eq(S.options.opcode_limit_unlocked, true)

        J.DzBuffBarResize(3, 4)
        h.eq(S.buffbar.row, 3)
        h.eq(S.buffbar.col, 4)
        J.DzEnableDrawSkillPanel(u, true)
        h.eq(rt.ctx.handle:rec_of(u).state.japi.draw_skill_panel, true)
        J.DzEnableDrawSkillPanelByPlayer(p0, true)
        h.eq(rt.ctx:player_state(p0).japi_draw_skill_panel, true)

        J.DzSetSpeed(1.5)
        h.near(S.speed_ratio, 1.5)
        h.near(rt.ctx.game.speed_ratio, 1.5)
        J.DzSetGameConstantFoodCeiling(250)
        h.eq(S.game_constants.food_ceiling, 250)
        h.eq(rt.ctx.game.food_ceiling, 250)
        J.DzSetGlobalUnitMinMaxMoveSpeed(1, 2, 3, 4, 5, 6, 7, 8, 9, 10)
        h.near(S.move_speed_limits.building_min, 1.0)
        h.near(S.move_speed_limits.windwalk_max, 10.0)
        J.DzSetMinMaxAttackSpeedFactor(0.5, 2.5)
        h.near(S.attack_speed_factor.min, 0.5)
        h.near(S.attack_speed_factor.max, 2.5)
        J.DzSetHashtableLimit(4096)
        h.eq(S.hashtable_limit, 4096)
        h.eq(J.DzSetPlayerPathFindingLimit(p0, 11, 22, 33, 44), true)
        h.eq(rt.ctx:player_state(p0).pathfinding_limit[3], 33)

        local tech = fourcc('Rhme')
        C.SetPlayerTechResearched(p0, tech, 3)
        J.DzRemovePlayerTechResearched(p0, tech, 2)
        h.eq(C.GetPlayerTechCount(p0, tech, true), 1, 'RemovePlayerTechResearched 应扣减等级')
        J.DzRemovePlayerTechResearched(p0, tech, 9)
        h.eq(C.GetPlayerTechCount(p0, tech, true), 0, '等级不应低于 0')

        J.DzSetWidgetSpriteScale(u, 1.5)
        h.near(rt.ctx.handle:rec_of(u).state.japi.sprite_scale, 1.5)
        J.DzSetWidgetTexture(u, 'tex.blp', 2)
        h.eq(rt.ctx.handle:rec_of(u).state.japi.textures[2], 'tex.blp')
        J.DzWidgetSetMinimapIcon(u, 'icon.blp')
        h.eq(rt.ctx.handle:rec_of(u).state.japi.minimap_icon, 'icon.blp')
        J.DzWidgetSetMinimapIconEnable(u, false)
        h.eq(rt.ctx.handle:rec_of(u).state.japi.minimap_icon_enabled, false)
        J.DzUpdateMinimap()
        h.eq(S.minimap_update_count, 1)

        h.eq(J.DzSetClipboard('剪贴板内容'), true)
        h.eq(S.clipboard, '剪贴板内容')
        J.DzPlayerSendChat(p0, 'hello all', 0)
        h.eq(#S.sent_chats, 1)
        h.eq(S.sent_chats[1].text, 'hello all')
        local found_chat = false
        for _, m in ipairs(rt.ctx.messages) do
            if m.text == 'hello all' then found_chat = true end
        end
        h.eq(found_chat, true, 'DzPlayerSendChat 应写入 ctx.messages')
        J.DzWriteLog('misc log line')
        h.eq(S.written_logs[1].text, 'misc log line')
        local found_log = false
        for _, l in ipairs(rt.ctx.logs) do
            if l.text == 'misc log line' then found_log = true end
        end
        h.eq(found_log, true)

        h.eq(J.DzOpenQQGroupUrl('https://example.invalid/qq'), false)
        h.eq(S.qq_urls[1], 'https://example.invalid/qq')
        h.eq(J.AddJreEnv('java-path'), true)
        h.eq(S.jre_env[1], 'java-path')
        J.SetOwner('owner-name')
        h.eq(S.owner, 'owner-name')
        J.TrySeach()
        h.eq(S.try_search_count, 1)
        h.eq(J.EXPolygon('poly', 1, 2, u, 4, 5), true)
        h.eq(S.polygons[1].text, 'poly')
        h.eq(S.polygons[1].c, u)
        h.eq(J.EXSendRmtScriptData(p0, 'evt', 'data'), false)
        h.eq(S.rmt_script_data[1].event_id, 'evt')
        h.eq(J.EXNetCommonBuyProduct(p0, 42), false)
        h.eq(S.net_common_buy[1].product_id, 42)
        h.eq(J.EXNetDelRandSav(p0, 'rk'), false)
        h.eq(J.EXNetGenRandSav(p0, 'rk', 'gk'), false)
        h.eq(#S.net_rand_sav_ops, 2)
        h.eq(J.RunJarFile('tool.jar'), false)
        h.eq(S.jar_file_attempts[1], 'tool.jar')
        h.eq(J.png2tga_file('pic.png'), false)
        h.eq(S.png2tga_attempts[1], 'pic.png')
        h.eq(J.DzPositionCanPlaceAround(0.0, 0.0, 16.0, 1), true)
        h.eq(J.DzPositionCanPlaceAround(999999.0, 0.0, 16.0, 1), false)

        h.eq(J.NetGetGameSpeed(), C.GetGameSpeed())
        J.NetSetGameSpeed(3)
        h.eq(C.GetGameSpeed(), 3)
        h.eq(J.NetGetGameSpeed(), 3)
        J.NetSetGameSpeed()
        h.eq(C.GetGameSpeed(), 3, '无参 NetSetGameSpeed 不应改变速度')

        C.RemoveUnit(u)
    end)

    ---------------------------------------------------------------------------
    -- 10. 物编 DB 与字段写入
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: Create*DB 与 Item/Destructable/Upgrade 字段记忆', function()
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']
        local S = rt.ctx.japi
        local parent, child = fourcc('AHhb'), fourcc('X01a')

        h.eq(J.CreateAbilityDB(parent, child), true)
        h.eq(J.CreateBuffDB(parent, child), true)
        h.eq(J.CreateDestructableDB(parent, child), true)
        h.eq(J.CreateDoodadDB(parent, child), true)
        h.eq(J.CreateItemDB(parent, child), true)
        h.eq(J.CreateUnitDB(parent, child), true)
        h.eq(J.CreateUpgradeDB(parent, child), true)
        h.eq(J.CreateUnitDB(parent, 0), false, 'childId 为 0 应失败')

        h.eq(S.object_db.ability[child].parent, parent)
        h.eq(S.object_db.buff[child].parent, parent)
        h.eq(S.object_db.destructable[child].parent, parent)
        h.eq(S.object_db.doodad[child].parent, parent)
        h.eq(S.object_db.item[child].parent, parent)
        h.eq(S.object_db.unit[child].parent, parent)
        h.eq(S.object_db.upgrade[child].parent, parent)

        h.eq(J.SetItemFieldInteger(child, 5, 42), true)
        h.eq(J.SetItemFieldReal(child, 5, 1.25), true)
        h.eq(J.SetItemFieldString(child, 5, 'item-name'), true)
        local item_fields = S.object_db.item[child].fields[5]
        h.eq(item_fields.integer, 42)
        h.near(item_fields.real, 1.25)
        h.eq(item_fields.string, 'item-name')

        h.eq(J.SetDestructableFieldInteger(child, 6, 77), true)
        h.eq(J.SetDestructableFieldReal(child, 6, 2.5), true)
        h.eq(J.SetDestructableFieldString(child, 6, 'tree'), true)
        local dest_fields = S.object_db.destructable[child].fields[6]
        h.eq(dest_fields.integer, 77)
        h.near(dest_fields.real, 2.5)
        h.eq(dest_fields.string, 'tree')

        h.eq(J.SetUpgradeFieldInteger(child, 7, 2, 99), true)
        h.eq(J.SetUpgradeFieldReal(child, 7, 2, 3.5), true)
        h.eq(J.SetUpgradeFieldString(child, 7, 2, 'upgrade'), true)
        local up_fields = S.object_db.upgrade[child].levels[2][7]
        h.eq(up_fields.integer, 99)
        h.near(up_fields.real, 3.5)
        h.eq(up_fields.string, 'upgrade')
        -- 未 Create 的对象写入字段时自动补记录
        local auto = fourcc('phea')
        h.eq(J.SetItemFieldInteger(auto, 1, 7), true)
        h.truthy(S.object_db.item[auto])
        h.eq(S.object_db.item[auto].fields[1].integer, 7)
    end)

    ---------------------------------------------------------------------------
    -- 11. 队列订单与本地订单
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: DzQueue* 订单转发与 Local*Order 选中单位订单', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local p0 = C.Player(0)
        local u = C.CreateUnit(p0, fourcc('hfoo'), 0.0, 0.0, 0.0)
        local target = C.CreateUnit(p0, fourcc('hfoo'), 1.0, 1.0, 0.0)
        local ust = rt.ctx.handle:rec_of(u).state

        h.eq(J.DzQueueIssueImmediateOrderById(u, 1001), true)
        h.eq(C.GetUnitCurrentOrder(u), 1001)
        h.eq(J.DzQueueIssuePointOrderById(u, 1002, 123.5, -45.0), true)
        h.eq(C.GetUnitCurrentOrder(u), 1002)
        h.near(ust.order.x, 123.5)
        h.near(ust.order.y, -45.0)
        h.eq(J.DzQueueIssueInstantPointOrderById(u, 1003, 1.0, 2.0, target), true)
        h.eq(C.GetUnitCurrentOrder(u), 1003)
        h.eq(J.DzQueueIssueInstantTargetOrderById(u, 1004, target, target), true)
        h.eq(C.GetUnitCurrentOrder(u), 1004)
        h.eq(J.DzQueueIssueTargetOrderById(u, 1005, target), true)
        h.eq(C.GetUnitCurrentOrder(u), 1005)
        h.eq(ust.order.target, target)
        h.eq(J.DzQueueIssueBuildOrderById(u, fourcc('hhou'), 10.0, 20.0), true)
        h.eq(C.GetUnitCurrentOrder(u), fourcc('hhou'))

        local grp = C.CreateGroup()
        C.GroupAddUnit(grp, u)
        C.GroupAddUnit(grp, target)
        h.eq(J.DzQueueGroupImmediateOrderById(grp, 2001), true)
        h.eq(C.GetUnitCurrentOrder(u), 2001)
        h.eq(C.GetUnitCurrentOrder(target), 2001)
        h.eq(J.DzQueueGroupPointOrderById(grp, 2002, 5.0, 6.0), true)
        h.eq(C.GetUnitCurrentOrder(u), 2002)
        h.eq(J.DzQueueGroupTargetOrderById(grp, 2003, target), true)
        h.eq(C.GetUnitCurrentOrder(u), 2003)
        C.DestroyGroup(grp)

        h.eq(J.DzQueueIssueNeutralImmediateOrderById(p0, u, 3001), true)
        h.eq(C.GetUnitCurrentOrder(u), 3001)
        h.eq(J.DzQueueIssueNeutralPointOrderById(p0, u, 3002, 7.0, 8.0), true)
        h.eq(C.GetUnitCurrentOrder(u), 3002)
        h.eq(J.DzQueueIssueNeutralTargetOrderById(p0, u, 3003, target), true)
        h.eq(C.GetUnitCurrentOrder(u), 3003)

        C.ClearSelection()
        C.SelectUnit(u, true)
        J.LocalOrder(4001, 0)
        h.eq(C.GetUnitCurrentOrder(u), 4001)
        J.LocalPointOrder(4002, 9.0, 10.0, 0)
        h.eq(C.GetUnitCurrentOrder(u), 4002)
        h.near(ust.order.x, 9.0)
        J.LocalTargetOrder(4003, target, 0)
        h.eq(C.GetUnitCurrentOrder(u), 4003)
        h.eq(ust.order.target, target)
        h.eq(#rt.ctx.japi.local_orders, 3)
        h.eq(rt.ctx.japi.local_orders[2].kind, 'point')

        C.ClearSelection()
        C.RemoveUnit(u)
        C.RemoveUnit(target)
    end)

    ---------------------------------------------------------------------------
    -- 12. 转换、字符串表、模型缓存、随机数
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 坐标转换、字符串表、模型缓存与随机整数', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']
        local S = rt.ctx.japi

        local seen = {}
        h.eq(J.DzConvertWorldPosition(10.0, 20.0, 30.0, function(x, y, z)
            seen = { x, y, z }
        end), true)
        h.near(seen[1], 10.0)
        h.near(seen[2], 20.0)
        h.near(seen[3], 30.0)
        h.near(J.DzGetConvertWorldPositionX(), 10.0)
        h.near(J.DzGetConvertWorldPositionY(), 20.0)
        h.eq(J.DzConvertScreenPositionX(12.5, 40.0), 12.5)
        h.eq(J.DzConvertScreenPositionY(12.5, 40.0), 40.0)

        h.eq(J.DzConvertStr2Targs(''), 0)
        h.eq(J.DzConvertTargs2Str(0), '')
        local a = J.DzConvertStr2Targs('alpha')
        local b = J.DzConvertStr2Targs('alpha')
        local c = J.DzConvertStr2Targs('beta')
        h.truthy(a ~= 0)
        h.eq(a, b, '相同字符串复用同一 id')
        h.neq(a, c)
        h.eq(J.DzConvertTargs2Str(a), 'alpha')
        h.eq(J.DzConvertTargs2Str(c), 'beta')
        h.eq(J.DzConvertTargs2Str(9999), '')
        h.eq(J.DzGetJassStringTableCount(), 2)

        local path = h.write_tmp('japi_misc_strings.txt', '')
        h.eq(J.ReleaseString('alpha'), true)
        h.eq(J.ReleaseString('alpha'), false)
        h.eq(J.DzGetJassStringTableCount(), 1)
        h.eq(J.DzConvertTargs2Str(a), '')
        J.DumpAllString(path)
        local f = assert(io.open(path, 'rb'))
        local dumped = f:read('a')
        f:close()
        h.eq(dumped, 'beta\n', 'DumpAllString 应写出当前字符串表')
        h.remove_tmp('japi_misc_strings.txt')
        J.ReleaseAllString()
        h.eq(J.DzGetJassStringTableCount(), 0)
        h.eq(J.DzConvertTargs2Str(c), '')

        S.model_cache['m1.mdx'] = true
        J.DzModelRemoveFromCache('m1.mdx')
        h.eq(S.model_cache['m1.mdx'], nil)
        S.model_cache['m2.mdx'] = true
        S.model_cache['m3.mdx'] = true
        J.DzModelRemoveAllFromCache()
        h.eq(next(S.model_cache), nil)
        S.model_cache['m4.mdx'] = true
        h.eq(J.ReleaseModel('m4.mdx'), true)
        h.eq(S.model_cache['m4.mdx'], nil)
        h.eq(J.ReleaseModel(''), false)
        J.ReleaseMemory()
        h.eq(S.memory_release_count, 1)

        C.SetRandomSeed(12345)
        local r1 = J.EXGetRandomInteger(1, 1000)
        C.SetRandomSeed(12345)
        local r2 = J.EXGetRandomInteger(1, 1000)
        h.eq(r1, r2, 'EXGetRandomInteger 受同一随机种子驱动')
        h.truthy(r1 >= 1 and r1 <= 1000)
        h.eq(J.EXGetRandomInteger(7, 7), 7)
    end)

    ---------------------------------------------------------------------------
    -- 13. 计时器、脚本编译、代码表与延迟执行
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: 计时器、脚本编译、代码表与 wait_execute_func', function()
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']
        local S = rt.ctx.japi

        local timer_id = J.timer_start()
        h.truthy(timer_id > 0)
        rt:advance(2.5)
        h.near(J.timer_end(timer_id), 2.5, 1e-6)
        rt:advance(1.0)
        h.near(J.timer_end(timer_id), 2.5, 1e-6, 'timer_end 后停止计时')
        J.timer_destroy(timer_id)
        h.near(J.timer_end(timer_id), 0.0)

        local prev_compiled = rawget(_G, 'JAPI_MISC_COMPILED')
        rawset(_G, 'JAPI_MISC_COMPILED', nil)
        J.compile_script('JAPI_MISC_SCRIPT', 'JAPI_MISC_COMPILED = (JAPI_MISC_COMPILED or 0) + 1')
        h.truthy(S.compiled_scripts['JAPI_MISC_SCRIPT'])
        J.do_script('JAPI_MISC_SCRIPT', false)
        h.eq(rawget(_G, 'JAPI_MISC_COMPILED'), 1)
        J.do_script('JAPI_MISC_SCRIPT', true)
        h.eq(rawget(_G, 'JAPI_MISC_COMPILED'), 1, 'async=true 应延迟执行')
        rt:advance(0.0)
        h.eq(rawget(_G, 'JAPI_MISC_COMPILED'), 2)

        local calls = 0
        local prev_target = rawget(_G, 'JAPI_MISC_TARGET')
        local target_fn = function() calls = calls + 1 end
        rawset(_G, 'JAPI_MISC_TARGET', target_fn)
        J.execute_func('JAPI_MISC_TARGET')
        h.eq(calls, 1)
        h.eq(J.get_code_id('JAPI_MISC_TARGET'), target_fn)
        local addr = J.get_code_addr('JAPI_MISC_TARGET')
        h.truthy(addr > 0)
        h.eq(J.get_code_addr('JAPI_MISC_TARGET'), addr, '同一代码名地址稳定')
        h.eq(J.get_code_name(addr), 'JAPI_MISC_TARGET')
        h.eq(J.get_code_name(0), '')
        h.eq(J.get_code_id('JAPI_MISC_NO_SUCH_CODE'), nil)
        h.eq(J.get_code_addr('JAPI_MISC_NO_SUCH_CODE'), 0)
        J.execute_func('JAPI_MISC_NO_SUCH_CODE')
        h.truthy(#(S.missing_code or {}) >= 1, '缺失函数应记录但不抛错')

        local got = {}
        for i = 1, 5 do
            rawset(_G, 'JAPI_MISC_WAIT_' .. i, function(...)
                got[i] = table.pack(...)
            end)
        end
        J.wait_execute_func(0.25, 'JAPI_MISC_WAIT_1', 11)
        J.wait_execute_func2(0.25, 'JAPI_MISC_WAIT_2', 11, 22)
        J.wait_execute_func3(0.25, 'JAPI_MISC_WAIT_3', 11, 22, 33)
        J.wait_execute_func4(0.25, 'JAPI_MISC_WAIT_4', 11, 22, 33, 44)
        J.wait_execute_func5(0.25, 'JAPI_MISC_WAIT_5', 11, 22, 33, 44, 55)
        rt:advance(0.2)
        h.eq(got[1], nil, '延迟未到不应执行')
        rt:advance(0.1)
        for i = 1, 5 do
            h.truthy(got[i], 'wait_execute_func' .. (i > 1 and i or '') .. ' 应被调用')
            h.eq(got[i].n, i)
            for j = 1, i do h.eq(got[i][j], j * 11) end
        end

        -- 清理测试用全局，避免污染后续用例
        rawset(_G, 'JAPI_MISC_COMPILED', prev_compiled)
        rawset(_G, 'JAPI_MISC_TARGET', prev_target)
        for i = 1, 5 do rawset(_G, 'JAPI_MISC_WAIT_' .. i, nil) end
    end)

    ---------------------------------------------------------------------------
    -- 14. XLSX（CSV/TSV 文本工作簿）
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: DzXlsx 文本工作簿解析、单元格类型与关闭', function()
        local csv_path = h.write_tmp('japi_misc_book.csv',
            'name,value,flag,ratio\nalpha,42,true,1.5\nbeta,-7,false,2.25\n')
        local quoted_path = h.write_tmp('japi_misc_quoted.csv',
            'a,"b,c"\n"say ""hi""",2\n')
        local tsv_path = h.write_tmp('japi_misc_tab.tsv', 'x\ty\n1\t2\n')
        local zip_path = h.write_tmp('japi_misc_zip.xlsx', 'PK\3\4junk')
        local rt = h.runtime()
        local J = rt.api.modules['jass.japi']

        local id = J.DzXlsxOpen(csv_path)
        h.truthy(id ~= 0)
        h.eq(J.DzXlsxWorksheetGetRowCount(id, 'Sheet1'), 3)
        h.eq(J.DzXlsxWorksheetGetColumnCount(id, 'Sheet1'), 4)
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 1, 1), 4, '表头 name 是字符串')
        h.eq(J.DzXlsxWorksheetGetCellString(id, 'Sheet1', 2, 1), 'alpha')
        h.eq(J.DzXlsxWorksheetGetCellInteger(id, 'Sheet1', 2, 2), 42)
        h.eq(J.DzXlsxWorksheetGetCellFloat(id, 'Sheet1', 2, 4), 1.5)
        h.eq(J.DzXlsxWorksheetGetCellBoolean(id, 'Sheet1', 2, 3), true)
        h.eq(J.DzXlsxWorksheetGetCellBoolean(id, 'Sheet1', 3, 3), false)
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 2, 2), 2, '整数类型码 2')
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 3, 2), 2, '负数仍是整数')
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 2, 4), 3, '小数类型码 3')
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 2, 3), 1, '布尔类型码 1')
        h.eq(J.DzXlsxWorksheetGetCellInteger(id, 'Sheet1', 3, 2), -7)
        h.eq(J.DzXlsxWorksheetGetCellString(id, 'Sheet1', 2, 3), 'TRUE')
        h.eq(J.DzXlsxWorksheetGetCellString(id, 'Sheet1', 2, 4), '1.5')
        h.eq(J.DzXlsxWorksheetGetCellType(id, 'Sheet1', 99, 99), 0)
        h.eq(J.DzXlsxWorksheetGetCellString(id, 'Sheet1', 99, 99), '')
        h.eq(J.DzXlsxWorksheetGetCellInteger(id, 'Sheet1', 99, 99), 0)
        h.eq(J.DzXlsxWorksheetGetCellFloat(id, 'Sheet1', 99, 99), 0.0)
        h.eq(J.DzXlsxWorksheetGetCellBoolean(id, 'Sheet1', 99, 99), false)
        h.eq(J.DzXlsxWorksheetGetColumnCount(id, 'NoSuchSheet'), 0)
        h.eq(J.DzXlsxWorksheetGetRowCount(id, 'NoSuchSheet'), 0)
        h.eq(J.DzXlsxClose(id), true)
        h.eq(J.DzXlsxClose(id), false)

        local qid = J.DzXlsxOpen(quoted_path)
        h.truthy(qid ~= 0)
        h.eq(J.DzXlsxWorksheetGetRowCount(qid, 'Sheet1'), 2)
        h.eq(J.DzXlsxWorksheetGetColumnCount(qid, 'Sheet1'), 2)
        h.eq(J.DzXlsxWorksheetGetCellString(qid, 'Sheet1', 1, 2), 'b,c')
        h.eq(J.DzXlsxWorksheetGetCellString(qid, 'Sheet1', 2, 1), 'say "hi"')
        h.eq(J.DzXlsxWorksheetGetCellInteger(qid, 'Sheet1', 2, 2), 2)
        J.DzXlsxClose(qid)

        local tid = J.DzXlsxOpen(tsv_path)
        h.truthy(tid ~= 0)
        h.eq(J.DzXlsxWorksheetGetColumnCount(tid, 'Sheet1'), 2)
        h.eq(J.DzXlsxWorksheetGetCellString(tid, 'Sheet1', 1, 2), 'y')
        h.eq(J.DzXlsxWorksheetGetCellInteger(tid, 'Sheet1', 2, 2), 2)
        J.DzXlsxClose(tid)

        local zid = J.DzXlsxOpen(zip_path)
        h.truthy(zid ~= 0, '二进制 xlsx 应返回空工作簿句柄而不是崩溃')
        h.eq(J.DzXlsxWorksheetGetRowCount(zid, 'Sheet1'), 0)
        J.DzXlsxClose(zid)
        h.eq(J.DzXlsxOpen(csv_path .. '.not-exist'), 0)

        h.remove_tmp('japi_misc_book.csv')
        h.remove_tmp('japi_misc_quoted.csv')
        h.remove_tmp('japi_misc_tab.tsv')
        h.remove_tmp('japi_misc_zip.xlsx')
    end)

    ---------------------------------------------------------------------------
    -- 15. 特效定时消亡
    ---------------------------------------------------------------------------
    h.test('JAPI扩展M: DzDieEffectTimed 按虚拟时间销毁特效', function()
        local rt = h.runtime()
        local C = rt.api.modules['jass.common']
        local J = rt.api.modules['jass.japi']

        local e = C.AddSpecialEffect('Misc.mdx', 0.0, 0.0)
        h.eq(J.DzDieEffectTimed(e, 1.0), true)
        rt:advance(0.5)
        h.eq(rt.ctx.handle:is_valid(e), true, '未到期应存活')
        rt:advance(0.6)
        h.eq(rt.ctx.handle:is_valid(e), false, '到期后句柄应被销毁')
        h.eq(J.DzDieEffectTimed(nil, 1.0), false)

        local e2 = C.AddSpecialEffect('Misc.mdx', 0.0, 0.0)
        h.eq(J.DzDieEffectTimed(e2, 0.0), true)
        h.eq(rt.ctx.handle:is_valid(e2), false, '0 秒立即消亡')
    end)
end

return define
