-- tests/test_code_ext_a.lua — jass.code A 组 291 个 Blizzard.j 函数的覆盖与行为
--
-- 结构：每个用例独立 h.runtime()；验证「独立实现」（不是通用层 stub）与代表性行为。
-- 说明：common_ui 的 dialogevent 不按 button 过滤（既有约定），因此弹窗类只验证
-- 按钮/文本/触发器状态，动作函数（CustomVictoryOkBJ 等）直接调用验证。
local function define(h)
    local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'
    local function fourcc(s)
        local a, b, c, d = s:byte(1, 4)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    local function modules(rt)
        return rt.api.modules['jass.common'], rt.api.modules['jass.code']
    end
    local function all_handles(rt, type_name)
        local out = {}
        for unit, rec in rt.ctx.handle:iter_alive(type_name) do out[#out + 1] = unit end
        return out
    end
    local function latest(rt, type_name)
        local found, best = nil, -1
        for value in rt.ctx.handle:iter_alive(type_name) do
            local id = rt.ctx.handle:id_of(value)
            if id > best then found, best = value, id end
        end
        return found
    end
    local function count_handles(rt, type_name)
        local n = 0
        for _ in rt.ctx.handle:iter_alive(type_name) do n = n + 1 end
        return n
    end
    local function read_assign_list()
        local names = {}
        local f = io.open(SIM_ROOT .. '/logs/assign_code_a.txt', 'r')
        if not f then return names end
        for line in f:lines() do
            local n = line:gsub('\r', '')
            if n ~= '' then names[#names + 1] = n end
        end
        f:close()
        return names
    end

    -------------------------------------------------------------------
    -- 1. 覆盖：291 个名字全部是 code_ext_a 自己的独立实现
    -------------------------------------------------------------------
    h.test('code扩展: A 组 291 个 jass.code 函数均有独立实现（缺失 0）', function()
        local rt = h.runtime()
        local mod = require 'sim.natives.code_ext_a'
        h.truthy(type(mod.names) == 'table', '模块应导出 R.names')
        local registered = {}
        for _, n in ipairs(mod.names) do registered[n] = true end
        h.eq(#mod.names, 291, 'code_ext_a 注册函数数量')

        local names = read_assign_list()
        if #names == 0 then
            -- 极端情况：logs 不在时退化为模块名单本身
            names = mod.names
        end
        h.eq(#names, 291, 'A 组名单数量')

        local missing, foreign = {}, {}
        for _, n in ipairs(names) do
            if not rt.api:impl_of('jass.code', n) then missing[#missing + 1] = n end
            if not registered[n] then foreign[#foreign + 1] = n end
        end
        h.eq(#missing, 0, '仍走通用层的函数: ' .. table.concat(missing, ', '))
        h.eq(#foreign, 0, '不是 code_ext_a 提供的: ' .. table.concat(foreign, ', '))

        local impls = rt.api.impls['jass.code']
        for _, n in ipairs(names) do
            h.eq(type(impls[n]), 'function', n .. ' 应有实现函数')
        end
        -- 独立实现：impls 表中有这些名字，而 modules 的 wrapper 只是转发
        local code = rt.api.modules['jass.code']
        h.truthy(type(code.CreateLeaderboardBJ) == 'function')
    end)

    -------------------------------------------------------------------
    -- 2. 排行榜
    -------------------------------------------------------------------
    h.test('code扩展: 排行榜 BJ 的创建/索引/排序/颜色/标签/显示/销毁', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local f = C.CreateForce()
        C.ForceAddPlayer(f, C.Player(0))
        C.ForceAddPlayer(f, C.Player(1))

        local lb = B.CreateLeaderboardBJ(f, 'Arena')
        h.eq(B.GetLastCreatedLeaderboard(), lb, 'bj_lastCreatedLeaderboard')
        h.eq(C.LeaderboardGetLabelText(lb), 'Arena')
        h.truthy(C.IsLeaderboardDisplayed(lb), 'CreateLeaderboardBJ 默认显示')
        h.eq(C.PlayerGetLeaderboard(C.Player(0)), lb, 'force 内玩家设置排行榜')
        h.eq(C.PlayerGetLeaderboard(C.Player(1)), lb)
        h.eq(C.PlayerGetLeaderboard(C.Player(2)), nil, 'force 外玩家没有设置')

        B.LeaderboardAddItemBJ(C.Player(0), lb, 'A', 10)
        B.LeaderboardAddItemBJ(C.Player(1), lb, 'B', 20)
        h.eq(B.LeaderboardGetItemCountBJ(lb), 2)
        h.eq(C.LeaderboardGetItemCount(lb), 2)
        h.eq(B.LeaderboardGetPlayerIndexBJ(C.Player(0), lb), 1, 'BJ 索引是 0 基 + 1')
        h.eq(B.LeaderboardGetPlayerIndexBJ(C.Player(5), lb), 0, '不在榜上 -> 0')
        h.truthy(B.LeaderboardHasPlayerItemBJ(lb, C.Player(1)))
        h.eq(B.LeaderboardGetIndexedPlayerBJ(2, lb), C.Player(1))
        h.eq(B.LeaderboardGetIndexedPlayerBJ(9, lb), C.Player(C.PLAYER_NEUTRAL_PASSIVE),
            '越界返回中立被动玩家')

        local st = rt.ctx.handle:state(lb)
        h.eq(st.size, 2, 'LeaderboardResizeBJ: label 非空时 size=itemcount')

        -- 排序：值 / 标签 / 玩家
        B.LeaderboardSortItemsBJ(lb, B.bj_SORTTYPE_SORTBYVALUE, true)
        h.eq(st.items[1].player_id, 0, '值升序第一个是 value=10 的玩家0')
        B.LeaderboardSortItemsBJ(lb, B.bj_SORTTYPE_SORTBYVALUE, false)
        h.eq(st.items[1].player_id, 1)
        B.LeaderboardSortItemsByLabelBJ(lb, true)
        h.eq(st.items[1].label, 'A')
        B.LeaderboardSortItemsByPlayerBJ(lb, true)
        h.eq(st.items[1].player_id, 0)

        -- 玩家条目修改（此时 p0 在 0 基索引 0）
        B.LeaderboardSetPlayerItemValueBJ(C.Player(0), lb, 77)
        B.LeaderboardSetPlayerItemLabelBJ(C.Player(0), lb, 'AA')
        B.LeaderboardSetPlayerItemStyleBJ(C.Player(0), lb, true, false, false)
        B.LeaderboardSetPlayerItemLabelColorBJ(C.Player(0), lb, 100, 50, 0, 100)
        B.LeaderboardSetPlayerItemValueColorBJ(C.Player(0), lb, 0, 100, 50, 0)
        local it = st.items[1]
        h.eq(it.value, 77)
        h.eq(it.label, 'AA')
        h.truthy(it.style.label)
        h.falsy(it.style.value)
        h.falsy(it.style.icon)
        h.eq(it.label_color.r, 255)
        h.eq(it.label_color.g, 127, 'PercentTo255(50)=127')
        h.eq(it.label_color.a, 0, '透明度 100 -> alpha 0')
        h.eq(it.value_color.g, 255)
        h.eq(it.value_color.a, 255)

        -- 排行榜级颜色 / 样式
        B.LeaderboardSetLabelColorBJ(lb, 100, 0, 0, 50)
        B.LeaderboardSetValueColorBJ(lb, 0, 0, 100, 0)
        B.LeaderboardSetStyleBJ(lb, false, false, true, false)
        h.eq(st.label_color.r, 255)
        h.eq(st.label_color.a, 127)
        h.eq(st.value_color.b, 255)
        h.eq(st.value_color.a, 255)
        h.falsy(st.style.label)
        h.falsy(st.style.names)
        h.truthy(st.style.values)
        h.falsy(st.style.icons)

        -- 空 label 时 size 要减 1
        B.LeaderboardSetLabelBJ(lb, '')
        h.eq(st.size, 1, 'label 为空时 size=itemcount-1')
        B.LeaderboardSetLabelBJ(lb, 'Arena2')
        h.eq(st.size, 2)

        -- 同一玩家重复 Add：先移除旧条目
        B.LeaderboardAddItemBJ(C.Player(0), lb, 'A2', 5)
        h.eq(C.LeaderboardGetItemCount(lb), 2, '同玩家重复 Add 不增加条目')
        h.eq(B.LeaderboardGetPlayerIndexBJ(C.Player(0), lb), 2, '移除后重新追加')

        B.LeaderboardRemovePlayerItemBJ(C.Player(1), lb)
        h.eq(C.LeaderboardGetItemCount(lb), 1)
        h.falsy(B.LeaderboardHasPlayerItemBJ(lb, C.Player(1)))

        B.LeaderboardDisplayBJ(false, lb)
        h.falsy(C.IsLeaderboardDisplayed(lb))

        B.DestroyLeaderboardBJ(lb)
        h.falsy(rt.ctx.handle:is_valid(lb), 'DestroyLeaderboardBJ 销毁句柄')
    end)

    -------------------------------------------------------------------
    -- 3. 对话框 / 点击事件
    -------------------------------------------------------------------
    h.test('code扩展: 对话框 BJ 的按钮/last-created/消息/点击事件访问器', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local dlg = C.DialogCreate()
        local b1 = B.DialogAddButtonBJ(dlg, '确定')
        h.eq(B.GetLastCreatedButtonBJ(), b1)
        local b2 = B.DialogAddButtonWithHotkeyBJ(dlg, '取消', 27)
        h.eq(B.GetLastCreatedButtonBJ(), b2)
        h.neq(b1, b2)

        local dst = rt.ctx.handle:state(dlg)
        h.eq(#dst.buttons, 2)
        h.eq(rt.ctx.handle:state(b1).text, '确定')
        h.eq(rt.ctx.handle:state(b1).hotkey, 0)
        h.eq(rt.ctx.handle:state(b2).text, '取消')
        h.eq(rt.ctx.handle:state(b2).hotkey, 27)

        B.DialogSetMessageBJ(dlg, '说明文字')
        h.eq(dst.message, '说明文字')
        B.DialogDisplayBJ(true, dlg, C.Player(0))
        h.truthy(dst.shown[0])
        B.DialogDisplayBJ(false, dlg, C.Player(0))
        h.falsy(dst.shown[0])

        -- 点击事件：common_ui 约定 event_id = 对话框句柄 id
        local seen = {}
        local t = C.CreateTrigger()
        C.TriggerRegisterDialogButtonEvent(t, b1)
        C.TriggerAddAction(t, function()
            seen.button = B.GetClickedButtonBJ()
            seen.dialog = B.GetClickedDialogBJ()
        end)
        rt.ctx:fire_event('dialogevent', rt.ctx.handle:id_of(dlg),
            { button = b1, dialog = dlg, player = C.Player(0) })
        h.eq(seen.button, b1)
        h.eq(seen.dialog, dlg)

        B.DialogClearBJ(dlg)
        h.eq(#dst.buttons, 0, 'DialogClearBJ 清空按钮')
        h.eq(dst.message, '', 'DialogClear 同时清空标题')
        B.DialogClearBJ(dlg) -- 再次清空不报错
    end)

    -------------------------------------------------------------------
    -- 4. 计时器窗口 / 多面板
    -------------------------------------------------------------------
    h.test('code扩展: 计时器窗口与多面板 BJ 包装', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local timer = C.CreateTimer()
        local td = B.CreateTimerDialogBJ(timer, '倒计时')
        h.eq(B.GetLastCreatedTimerDialogBJ(), td)
        local tdst = rt.ctx.handle:state(td)
        h.eq(tdst.title, '倒计时')
        h.eq(tdst.timer, timer)
        h.truthy(tdst.shown, 'CreateTimerDialogBJ 默认显示')
        h.truthy(C.IsTimerDialogDisplayed(td))
        B.DestroyTimerDialogBJ(td)
        h.falsy(rt.ctx.handle:is_valid(td))

        local mb = B.CreateMultiboardBJ(3, 4, '面板')
        h.eq(B.GetLastCreatedMultiboard(), mb)
        h.eq(C.MultiboardGetRowCount(mb), 4)
        h.eq(C.MultiboardGetColumnCount(mb), 3)
        h.eq(C.MultiboardGetTitleText(mb), '面板')
        h.truthy(C.IsMultiboardDisplayed(mb))
        B.DestroyMultiboardBJ(mb)
        h.falsy(rt.ctx.handle:is_valid(mb))
    end)

    -------------------------------------------------------------------
    -- 5. 雾修饰 / 贴图 / 地面纹理 / 天气 / last-created
    -------------------------------------------------------------------
    h.test('code扩展: 雾修饰/贴图/地面纹理/天气与 last-created 全局', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local loc = C.Location(120, 240)
        local rect = C.Rect(0, 0, 300, 300)

        local fmod = B.CreateFogModifierRectSimple(C.Player(0), 0, rect, true)
        h.eq(B.GetLastCreatedFogModifier(), fmod)
        local fst = rt.ctx.handle:state(fmod)
        h.eq(fst.kind, 'rect')
        h.eq(fst.bounds.maxx, 300)
        h.truthy(fst.after_units)
        h.falsy(fst.running, 'Simple 只创建不启动')
        local fm2 = B.CreateFogModifierRectBJ(true, C.Player(1), 0, rect)
        h.truthy(rt.ctx.handle:state(fm2).running, 'enabled=true 时 FogModifierStart')
        h.eq(B.GetLastCreatedFogModifier(), fm2)
        local fm3 = B.CreateFogModifierRadiusLocSimple(C.Player(0), 0, loc, 500, false)
        h.eq(rt.ctx.handle:state(fm3).radius, 500)
        h.falsy(rt.ctx.handle:state(fm3).running)
        local fm4 = B.CreateFogModifierRadiusLocBJ(true, C.Player(0), 0, loc, 250)
        h.eq(rt.ctx.handle:state(fm4).radius, 250)
        h.truthy(rt.ctx.handle:state(fm4).running)
        h.eq(B.GetLastCreatedFogModifier(), fm4)

        local img = B.CreateImageBJ('war3mapImported/icon.blp', 64, loc, 12.5, 2)
        h.eq(B.GetLastCreatedImage(), img)
        local ist = rt.ctx.handle:state(img)
        h.eq(ist.file, 'war3mapImported/icon.blp')
        h.eq(ist.pos_x, 120)
        h.eq(ist.pos_y, 240)
        h.eq(ist.pos_z, 12.5)
        h.eq(ist.size_x, 64)
        h.eq(ist.size_y, 64)
        h.eq(ist.size_z, 64)
        h.eq(ist.image_type, 2)

        -- Ubersplat：alpha = PercentTo255(100 - alpha)
        local ub = B.CreateUbersplatBJ(loc, 'splat', 100, 50, 0, 25, false, true)
        h.eq(B.GetLastCreatedUbersplat(), ub)
        local ust = rt.ctx.handle:state(ub)
        h.eq(ust.color.r, 255)
        h.eq(ust.color.g, 127)
        h.eq(ust.color.a, 191, 'alpha 25 -> 191')
        h.truthy(ust.no_birth_time)
        h.falsy(ust.paused)

        local we = B.AddWeatherEffectSaveLast(rect, 7)
        h.eq(B.GetLastCreatedWeatherEffect(), we)
        h.eq(rt.ctx.handle:state(we).effect_id, 7)
        h.falsy(rt.ctx.handle:state(we).enabled, '天气创建默认关闭')

        -- 尚未创建过的 last-created 是 nil（不是 0/false）
        h.eq(B.GetLastCreatedTerrainDeformation(), nil)
        h.eq(B.GetLastHauntedGoldMine(), nil)
        h.eq(B.GetLastReplacedUnitBJ(), nil)
        h.eq(B.GetLastRestoredUnitBJ(), nil)
        h.eq(B.GetLastTransmissionDurationBJ(), 0.0)
        h.eq(B.GetLastPlayedMusic(), '')
        h.eq(B.GetLastPlayedSound(), nil)
    end)

    -------------------------------------------------------------------
    -- 6. Load*HandleBJ（38 个名字 + LoadGameBJ）
    -------------------------------------------------------------------
    h.test('code扩展: 38 个 Load*HandleBJ 转发并完成 33 类句柄往返', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local ht = C.InitHashtable()
        local p = C.Player(0)
        local mb = C.CreateMultiboard()
        C.MultiboardSetRowCount(mb, 1)
        C.MultiboardSetColumnCount(mb, 1)
        local q = C.CreateQuest()
        local values = {
            Unit = C.CreateUnit(p, fourcc('hfoo'), 0, 0, 0),
            Widget = C.CreateUnit(p, fourcc('hfoo'), 1, 1, 0),
            Location = C.Location(1, 2),
            Group = C.CreateGroup(),
            Force = C.CreateForce(),
            Dialog = C.DialogCreate(),
            Button = C.DialogAddButton(C.DialogCreate(), 'x', 0),
            Leaderboard = C.CreateLeaderboard(),
            Multiboard = C.CreateMultiboard(),
            MultiboardItem = C.MultiboardGetItem(mb, 0, 0),
            TimerDialog = C.CreateTimerDialog(nil),
            Timer = C.CreateTimer(),
            Trigger = C.CreateTrigger(),
            Sound = C.CreateSoundFromLabel('x', false, false, false, 0, 0),
            Effect = C.AddSpecialEffect('x', 0, 0),
            Image = C.CreateImage('x', 1, 1, 1, 0, 0, 0, 0, 0, 0, 0),
            Ubersplat = C.CreateUbersplat(0, 0, 'x', 0, 0, 0, 0, false, false),
            Lightning = C.AddLightning('x', false, 0, 0, 0, 0),
            Trackable = C.CreateTrackable('x', 0, 0, 0, 0),
            Rect = C.Rect(0, 0, 1, 1),
            Region = C.CreateRegion(),
            Quest = q,
            QuestItem = C.QuestCreateItem(q),
            Destructable = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0),
            Item = C.CreateItem(fourcc('phea'), 0, 0),
            FogModifier = C.CreateFogModifierRect(p, 0, C.Rect(0, 0, 1, 1), false, false),
            Player = p,
            DefeatCondition = C.CreateDefeatCondition(),
            ItemPool = C.CreateItemPool(),
            UnitPool = C.CreateUnitPool(),
            BooleanExpr = C.Filter(function() return true end),
            Hashtable = C.InitHashtable(),
            TextTag = C.CreateTextTag(),
        }

        local roundtrips = 0
        for suffix, value in pairs(values) do
            local save = C['Save' .. suffix .. 'Handle']
            h.truthy(save ~= nil, 'Save' .. suffix .. 'Handle 应存在')
            save(ht, 11, 22, value)
            local got = B['Load' .. suffix .. 'HandleBJ'](22, 11, ht)
            h.eq(got, value, suffix .. ' 句柄往返（key, missionKey, table 顺序）')
            roundtrips = roundtrips + 1
        end
        h.eq(roundtrips, 33, '可创建的句柄类型数')

        -- 全部 38 个 Load*HandleBJ 名字：未保存的 key 都安全返回 null
        local suffixes = {
            'Ability', 'BooleanExpr', 'Button', 'DefeatCondition', 'Destructable', 'Dialog',
            'Effect', 'FogModifier', 'FogState', 'Force', 'Group', 'Hashtable', 'Image',
            'Item', 'ItemPool', 'Leaderboard', 'Lightning', 'Location', 'Multiboard',
            'MultiboardItem', 'Player', 'Quest', 'QuestItem', 'Rect', 'Region', 'Sound',
            'TextTag', 'TimerDialog', 'Timer', 'Trackable', 'TriggerAction',
            'TriggerCondition', 'TriggerEvent', 'Trigger', 'Ubersplat', 'Unit', 'UnitPool',
            'Widget',
        }
        h.eq(#suffixes, 38)
        for _, suffix in ipairs(suffixes) do
            local fn = B['Load' .. suffix .. 'HandleBJ']
            h.eq(type(fn), 'function', 'Load' .. suffix .. 'HandleBJ 应已实现')
            local ok, value = pcall(fn, 999, 987, ht)
            h.truthy(ok, suffix .. ' 未保存 key 调用不应抛错')
            h.eq(value, nil, suffix .. ' 未保存 key 返回 null')
        end

        -- 只保存了 (mission=11, key=22)；用错顺序取不到
        h.eq(B.LoadUnitHandleBJ(11, 22, ht), nil, 'key / missionKey 顺序写反时取不到')
        -- LoadGameBJ 是 common.LoadGame 的包装（不抛错）
        h.truthy(pcall(function() B.LoadGameBJ('no-such-save.w3g', false) end))
    end)

    -------------------------------------------------------------------
    -- 7. 镜头
    -------------------------------------------------------------------
    h.test('code扩展: 镜头边界、平滑、噪声与当前镜头 setup', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        h.eq(C.GetCameraBoundMinX(), -16384.0)
        h.eq(C.GetCameraBoundMaxX(), 16384.0)

        B.AdjustCameraBoundsBJ(B.bj_CAMERABOUNDS_ADJUST_ADD, 100, 200, 300, 400)
        h.eq(C.GetCameraBoundMinX(), -16484.0)
        h.eq(C.GetCameraBoundMaxX(), 16584.0)
        h.eq(C.GetCameraBoundMinY(), -16784.0)
        h.eq(C.GetCameraBoundMaxY(), 16684.0)

        -- 只对本地玩家（sim 里是 Player(0)）生效
        B.AdjustCameraBoundsForPlayerBJ(B.bj_CAMERABOUNDS_ADJUST_SUB, C.Player(1), 999, 999, 999, 999)
        h.eq(C.GetCameraBoundMinX(), -16484.0, '非本地玩家不调整边界')
        B.AdjustCameraBoundsForPlayerBJ(B.bj_CAMERABOUNDS_ADJUST_SUB, C.Player(0), 100, 200, 300, 400)
        h.eq(C.GetCameraBoundMinX(), -16384.0)
        h.eq(C.GetCameraBoundMaxX(), 16384.0)
        h.eq(C.GetCameraBoundMinY(), -16384.0)
        h.eq(C.GetCameraBoundMaxY(), 16384.0)
        -- 未识别的 adjustMethod 忽略
        B.AdjustCameraBoundsBJ(99, 1, 1, 1, 1)
        h.eq(C.GetCameraBoundMinX(), -16384.0)

        -- 平滑因子
        B.CameraSetSmoothingFactorBJ(0.6)
        h.near(rt.ctx.game.camera.smoothing_factor, 0.6)
        B.CameraResetSmoothingFactorBJ()
        h.near(rt.ctx.game.camera.smoothing_factor, 0.0)

        -- 噪声：仅本地玩家生效；EQ 噪声 richter 夹在 [2,5]
        B.CameraSetSourceNoiseForPlayer(C.Player(1), 9, 9)
        B.CameraSetSourceNoiseForPlayer(C.Player(0), 5, 10)
        local noise = rt.ctx.game.world.camera_noise
        h.eq(noise.source.magnitude, 5)
        h.eq(noise.source.velocity, 10)
        B.CameraSetTargetNoiseForPlayer(C.Player(0), 3, 4)
        h.eq(noise.target.magnitude, 3)
        h.eq(noise.target.velocity, 4)
        B.CameraClearNoiseForPlayer(C.Player(0))
        h.eq(noise.source.magnitude, 0)
        h.eq(noise.target.magnitude, 0)
        B.CameraSetEQNoiseForPlayer(C.Player(0), 1.0)
        h.eq(noise.target.magnitude, 2, 'magnitude*2')
        h.eq(noise.target.velocity, 100, 'richter 夹到 2 -> 10^2')
        h.truthy(noise.target.vertical_only)
        h.eq(noise.source.magnitude, 2)
        B.CameraSetEQNoiseForPlayer(C.Player(0), 10.0)
        h.eq(noise.target.velocity, 1000000, 'richter 夹到 5 -> 10^5')

        -- 当前镜头 setup
        local setup = C.CreateCameraSetup()
        C.CameraSetupSetDestPosition(setup, 300, 400, 0)
        C.CameraSetupSetField(setup, C.CAMERA_FIELD_TARGET_DISTANCE, 2000, 0)
        B.CameraSetupApplyForPlayer(true, setup, C.Player(1), 0.5)
        h.eq(C.GetCameraTargetPositionX(), 0.0, '非本地玩家不应用镜头 setup')
        B.CameraSetupApplyForPlayer(true, setup, C.Player(0), 0.5)
        h.eq(C.GetCameraTargetPositionX(), 300.0)
        h.eq(C.GetCameraTargetPositionY(), 400.0)
        h.eq(C.GetCameraField(C.CAMERA_FIELD_TARGET_DISTANCE), 2000.0)
        h.eq(B.CameraSetupGetFieldSwap(C.CAMERA_FIELD_TARGET_DISTANCE, setup), 2000.0)

        local cur = B.GetCurrentCameraSetup()
        h.eq(C.CameraSetupGetField(cur, C.CAMERA_FIELD_TARGET_DISTANCE), 2000.0)
        h.eq(C.CameraSetupGetDestPositionX(cur), 300.0)
        h.eq(C.CameraSetupGetDestPositionY(cur), 400.0)
    end)

    -------------------------------------------------------------------
    -- 8. 电影滤镜 / 电影模式
    -------------------------------------------------------------------
    h.test('code扩展: 电影滤镜 FADEOUTIN 的两段计时与 FADEOUT 不自动结束', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        B.CinematicFadeBJ(B.bj_CINEFADETYPE_FADEOUTIN, 2.0, 'fade.blp', 100, 50, 0, 20)
        local cf = rt.ctx.game.cine_filter
        h.truthy(cf.shown)
        h.eq(cf.texture, 'fade.blp')
        h.near(cf.duration, 1.0, 1e-9, 'FADEOUTIN 前半段 duration=1.0')
        h.eq(cf.start_color.r, 255)
        h.eq(cf.start_color.g, 127)
        h.eq(cf.start_color.a, 0, 'startTrans=100 -> alpha 0')
        h.eq(cf.end_color.a, 204, 'endTrans=20 -> alpha 204')
        h.eq(rt.ctx.game.meta.ui.user_ui, false, 'CinematicFadeCommonBJ 关 UI')

        rt:advance(1.0)
        h.eq(rt.ctx.game.cine_filter.start_color.a, 204, '中途翻回：start alpha=204')
        h.eq(rt.ctx.game.cine_filter.end_color.a, 0)
        h.near(rt.ctx.game.cine_filter.duration, 1.0)
        rt:advance(1.1)
        h.falsy(rt.ctx.game.cine_filter.shown, 'FinishCinematicFadeAfterBJ 结束滤镜')
        h.truthy(rt.ctx.game.meta.ui.user_ui, '结束恢复 UI')

        -- FADEOUT 不排 finish 计时器（真实 Blizzard.j 如此）
        B.CinematicFadeBJ(B.bj_CINEFADETYPE_FADEOUT, 0.5, 'black.blp', 0, 0, 0, 0)
        rt:advance(1.0)
        h.truthy(rt.ctx.game.cine_filter.shown, 'FADEOUT 后保持显示')
        h.eq(rt.ctx.game.cine_filter.texture, 'black.blp')
        B.AbortCinematicFadeBJ()
        B.DisplayCineFilterBJ(false)
        h.falsy(rt.ctx.game.cine_filter.shown)

        -- 通用滤镜
        B.CinematicFilterGenericBJ(0.0, C.BLEND_MODE_BLEND, 'g.blp', 100, 0, 0, 0, 0, 0, 100, 100)
        h.truthy(rt.ctx.game.cine_filter.shown)
        h.eq(rt.ctx.game.cine_filter.texture, 'g.blp')
        h.eq(rt.ctx.game.cine_filter.start_color.r, 255)
        h.eq(rt.ctx.game.cine_filter.end_color.b, 255)
        h.eq(rt.ctx.game.cine_filter.end_color.a, 0)
        B.DisplayCineFilterBJ(false)
    end)

    h.test('code扩展: 电影模式切换状态并在退出时恢复', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local f = C.CreateForce()
        for i = 0, 15 do C.ForceAddPlayer(f, C.Player(i)) end
        C.SetGameSpeed(3)
        h.eq(C.GetGameSpeed(), 3)

        B.CinematicModeBJ(true, f)
        local ui = rt.ctx.game.meta.ui
        h.eq(C.GetGameSpeed(), B.bj_CINEMODE_GAMESPEED)
        h.falsy(C.IsFogEnabled())
        h.falsy(C.IsFogMaskEnabled())
        h.falsy(B.IsDawnDuskEnabled())
        h.truthy(C.IsMapFlagSet(C.MAP_LOCK_SPEED))
        h.falsy(ui.user_control)
        h.falsy(ui.interface_visible)
        h.falsy(ui.occlusion)
        h.eq(rt.ctx.game.random_seed, 0, '电影模式固定随机种子 0')
        h.eq(rawget(_G, 'bj_cineModePriorSpeed'), 3, '记录进入前的速度')
        h.truthy(rawget(_G, 'bj_cineModeAlreadyIn'))

        local saved_seed = rawget(_G, 'bj_cineModeSavedSeed')
        C.SetRandomSeed(123)
        B.CinematicModeBJ(false, f)
        h.eq(C.GetGameSpeed(), 3, '退出恢复进入前的速度')
        h.truthy(C.IsFogEnabled())
        h.truthy(C.IsFogMaskEnabled())
        h.truthy(B.IsDawnDuskEnabled())
        h.falsy(C.IsMapFlagSet(C.MAP_LOCK_SPEED))
        h.truthy(ui.user_control)
        h.truthy(ui.interface_visible)
        h.truthy(ui.occlusion)
        h.falsy(rawget(_G, 'bj_cineModeAlreadyIn'))
        h.eq(rt.ctx.game.random_seed, saved_seed, '退出时用进入模式时记录的种子 SetRandomSeed')

        -- EnableOcclusionBJ：只对本地玩家所在的 force 生效
        local only1 = C.CreateForce()
        C.ForceAddPlayer(only1, C.Player(1))
        B.EnableOcclusionBJ(false, only1)
        h.truthy(ui.occlusion, 'force 不含本地玩家时不生效')
        B.EnableOcclusionBJ(false, f)
        h.falsy(ui.occlusion)
    end)

    -------------------------------------------------------------------
    -- 9. 声音 / 传话时长
    -------------------------------------------------------------------
    h.test('code扩展: 声音包装与 GetTransmissionDuration', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local snd = C.CreateSoundFromLabel('x', false, false, false, 0, 0)
        C.SetSoundDuration(snd, 2500)
        h.near(B.GetSoundDurationBJ(snd), 2.5)
        h.near(B.GetSoundDurationBJ(nil), B.bj_NOTHING_SOUND_DURATION, 1e-9)
        h.near(B.GetSoundFileDurationBJ('x.mp3'), 0.0)
        h.falsy(B.GetSoundIsPlayingBJ(snd))
        C.StartSound(snd)
        h.truthy(B.GetSoundIsPlayingBJ(snd))

        local u = C.CreateUnit(C.Player(0), fourcc('hfoo'), 0, 0, 0)
        B.AttachSoundToUnitBJ(snd, u)
        h.eq(rt.ctx.handle:state(snd).unit, u)

        h.near(B.GetTransmissionDuration(snd, B.bj_TIMETYPE_ADD, 1.5), 4.0)
        h.near(B.GetTransmissionDuration(snd, B.bj_TIMETYPE_SET, 3.0), 3.0)
        h.near(B.GetTransmissionDuration(snd, B.bj_TIMETYPE_SUB, 5.0), 0.0, 1e-9, '不低于 0')
        h.near(B.GetTransmissionDuration(snd, 99, 3.0), 2.5, 1e-9, '未知 timeType 用声音时长')

        -- 音乐 / 音效 last 全局（由 bj.lua / code_ext_b 的 Play*BJ 设置，这里直接读写全局验证）
        rawset(_G, 'bj_lastPlayedMusic', 'track.mp3')
        h.eq(B.GetLastPlayedMusic(), 'track.mp3')
        rawset(_G, 'bj_lastPlayedSound', snd)
        h.eq(B.GetLastPlayedSound(), snd)

        B.KillSoundWhenDoneBJ(snd)
        h.truthy(rt.ctx.handle:is_valid(snd))
        rt:advance(3.0)
        h.falsy(rt.ctx.handle:is_valid(snd), 'KillSoundWhenDoneBJ 到期销毁 sound 句柄')

        -- 音乐包装（若 code_ext_b 的实现已装载）
        if rt.api:impl_of('jass.code', 'PlayMusicBJ') then
            B.PlayMusicBJ('music.mp3')
            h.eq(B.GetLastPlayedMusic(), 'music.mp3')
            B.EndThematicMusicBJ()
            B.ClearMapMusicBJ()
        end
    end)

    -------------------------------------------------------------------
    -- 10. Melee：建筑计数 / 残废 / 对手判定
    -------------------------------------------------------------------
    h.test('code扩展: Melee 建筑计数、关键建筑、残废与对手判定', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0, p1 = C.Player(0), C.Player(1)
        local htow = C.CreateUnit(p0, fourcc('htow'), 0, 0, 0)
        C.CreateUnit(p0, fourcc('hhou'), 200, 0, 0)
        C.CreateUnit(p1, fourcc('hhou'), 400, 0, 0)

        h.eq(B.MeleeGetAllyStructureCount(p0), 2, '未结盟只数自己')
        h.eq(B.MeleeGetAllyKeyStructureCount(p0), 1, 'htow 是 key structure')
        h.falsy(B.MeleePlayerIsCrippled(p0), '有关键建筑不算残废')

        C.SetPlayerAlliance(p0, p1, C.ALLIANCE_PASSIVE, true)
        C.SetPlayerAlliance(p1, p0, C.ALLIANCE_PASSIVE, true)
        h.eq(B.MeleeGetAllyStructureCount(p0), 3, '同盟的建筑也计入')
        h.eq(B.MeleeGetAllyStructureCount(p1), 3)
        h.eq(B.MeleeGetAllyKeyStructureCount(p1), 1)
        h.eq(B.MeleeGetAllyCount(p0), 1)
        h.eq(B.MeleeGetAllyCount(p1), 1)

        C.RemoveUnit(htow)
        h.truthy(B.MeleePlayerIsCrippled(p0), '无关键建筑但仍有建筑 -> 残废')
        h.truthy(B.MeleePlayerIsCrippled(p1))

        h.truthy(B.MeleePlayerIsOpponent(0, 1), '互盟但未开 allied victory -> 仍是对手')
        C.SetPlayerState(p0, C.PLAYER_STATE_ALLIED_VICTORY, 1)
        C.SetPlayerState(p1, C.PLAYER_STATE_ALLIED_VICTORY, 1)
        h.falsy(B.MeleePlayerIsOpponent(0, 1), '互盟且双方 allied victory -> 不是对手')
        h.falsy(B.MeleePlayerIsOpponent(0, 0), '自己不是对手')
        rt.ctx.player_by_id[2].slot_state = C.PLAYER_SLOT_STATE_EMPTY
        h.falsy(B.MeleePlayerIsOpponent(0, 2), '未使用的槽位不是对手')

        rawget(_G, 'bj_meleeDefeated')[1] = true
        h.eq(B.MeleeGetAllyCount(p0), 0, '已 defeated 的盟友不计入')
    end)

    h.test('code扩展: Melee 残废计时器、恢复与超时暴露', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)
        C.CreateUnit(p0, fourcc('hhou'), 0, 0, 0)

        B.MeleeCheckForCrippledPlayers()
        h.truthy(rawget(_G, 'bj_playerIsCrippled')[0], '只有普通建筑 -> 残废')
        local timer = rawget(_G, 'bj_crippledTimer')[0]
        local window = rawget(_G, 'bj_crippledTimerWindows')[0]
        h.truthy(timer ~= nil and rt.ctx.handle:is_valid(timer))
        h.truthy(window ~= nil and rt.ctx.handle:is_valid(window))
        h.eq(rt.ctx.handle:state(window).title, 'CRIPPLE_TIMER_HUMAN')
        h.truthy(C.IsTimerDialogDisplayed(window))
        h.eq(rt.ctx.handle:state(timer).timeout, B.bj_MELEE_CRIPPLE_TIMEOUT)
        h.eq(rt.ctx.messages[#rt.ctx.messages].text, 'CRIPPLE_WARNING_HUMAN',
            '残废警告按种族取本地化 key')

        local htow = C.CreateUnit(p0, fourcc('htow'), 100, 0, 0)
        B.MeleeCheckForCrippledPlayers()
        h.falsy(rawget(_G, 'bj_playerIsCrippled')[0], '造出城镇大厅 -> 不再残废')
        h.falsy(C.IsTimerDialogDisplayed(window))
        h.truthy(rt.ctx.handle:state(timer).paused, '恢复后暂停残废计时器')
        h.eq(rt.ctx.messages[#rt.ctx.messages].text, 'CRIPPLE_UNCRIPPLED')

        C.RemoveUnit(htow)
        B.MeleeCheckForCrippledPlayers()
        h.truthy(rawget(_G, 'bj_playerIsCrippled')[0])
        h.truthy(C.IsTimerDialogDisplayed(window))
        rt:advance(B.bj_MELEE_CRIPPLE_TIMEOUT)
        h.falsy(C.IsTimerDialogDisplayed(window), '超时后隐藏残废计时窗')
        h.truthy(rawget(_G, 'bj_playerIsExposed')[0], '超时后暴露玩家')
        local rec = rt.ctx.game.meta.crippled[0]
        h.truthy(rec and rec.flag == true, 'CripplePlayer 暴露记录')
        h.truthy(rt.ctx.messages[#rt.ctx.messages].text:find('CRIPPLE_REVEALING_PREFIX', 1, true),
            '超时后广播揭示消息')
    end)

    h.test('code扩展: Melee 胜负判定、胜利/失败枚举与 RemovePlayer 结果', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        for i = 2, 15 do rt.ctx.player_by_id[i].slot_state = C.PLAYER_SLOT_STATE_EMPTY end
        local p0, p1 = C.Player(0), C.Player(1)
        local hhou = C.CreateUnit(p0, fourcc('hhou'), 0, 0, 0)
        C.CreateUnit(p1, fourcc('htow'), 100, 0, 0)
        local defeated = rawget(_G, 'bj_meleeDefeated')
        local victoried = rawget(_G, 'bj_meleeVictoried')
        for i = 0, 11 do
            defeated[i] = false
            victoried[i] = false
        end
        -- 空槽位在 MeleeInitVictoryDefeat 里会被标记为 defeated
        for i = 2, 11 do defeated[i] = true end
        rawset(_G, 'bj_meleeGameOver', false)

        -- MeleeCheckForVictors：0 已被标记失败后，1 是唯一没有对手的玩家
        defeated[0] = true
        local victors = B.MeleeCheckForVictors()
        h.truthy(C.IsPlayerInForce(p1, victors))
        h.falsy(C.IsPlayerInForce(p0, victors))
        h.truthy(rawget(_G, 'bj_meleeGameOver'))
        defeated[0] = false
        rawset(_G, 'bj_meleeGameOver', false)

        -- 双方都有建筑：比赛未结束
        B.MeleeCheckForLosersAndVictors()
        h.falsy(defeated[0], '仍有普通建筑的 p0 暂不淘汰')
        h.falsy(victoried[1])
        h.falsy(rawget(_G, 'bj_meleeGameOver'), '双方都有建筑时未结束')

        -- p0 失去最后一个建筑 -> 淘汰；p1 成为唯一获胜者
        C.RemoveUnit(hhou)
        B.MeleeCheckForLosersAndVictors()
        h.truthy(defeated[0], '没有建筑的 p0 被淘汰')
        h.truthy(victoried[1], '唯一存活的 p1 获胜')
        h.truthy(rawget(_G, 'bj_meleeGameOver'))
        local left = rt.ctx.game.meta.left_players
        h.eq(left[0].result, C.PLAYER_GAME_RESULT_DEFEAT)
        h.eq(left[1].result, C.PLAYER_GAME_RESULT_VICTORY)
        h.eq(C.GetPlayerSlotState(p0), C.PLAYER_SLOT_STATE_LEFT)
        h.eq(C.GetPlayerSlotState(p1), C.PLAYER_SLOT_STATE_LEFT)
    end)

    -------------------------------------------------------------------
    -- 11. Melee：辅助函数 / 随机英雄 / 初始资源与英雄限制
    -------------------------------------------------------------------
    h.test('code扩展: Melee 最近矿、投影点、矩形内点、随机英雄与发物品', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)

        h.eq(B.MeleeGetNearestValueWithin(5, 0, 10), 5)
        h.eq(B.MeleeGetNearestValueWithin(-1, 0, 10), 0)
        h.eq(B.MeleeGetNearestValueWithin(11, 0, 10), 10)

        local src = C.Location(150, -50)
        local r = C.Rect(0, 0, 100, 100)
        local within = B.MeleeGetLocWithinRect(src, r)
        h.eq(C.GetLocationX(within), 100.0)
        h.eq(C.GetLocationY(within), 0.0)

        local o = C.Location(0, 0)
        local t = C.Location(100, 0)
        local proj = B.MeleeGetProjectedLoc(o, t, 50, 0)
        h.near(C.GetLocationX(proj), 50.0)
        h.near(C.GetLocationY(proj), 0.0)
        local perp = B.MeleeGetProjectedLoc(o, t, 50, math.pi / 2)
        h.near(C.GetLocationX(perp), 0.0, 1e-4)
        h.near(C.GetLocationY(perp), 50.0, 1e-4)

        local mine1 = C.CreateUnit(C.Player(12), fourcc('ngol'), 100, 0, 0)
        local mine2 = C.CreateUnit(C.Player(12), fourcc('ngol'), 500, 0, 0)
        h.eq(B.MeleeFindNearestMine(o, 1000), mine1)
        local from_mid = C.Location(400, 0)
        h.eq(B.MeleeFindNearestMine(from_mid, 1000), mine2)
        h.eq(B.MeleeFindNearestMine(o, 50), nil, '范围内无矿 -> nil')
        h.eq(rawget(_G, 'bj_meleeNearestMine'), nil)

        -- 随机英雄 + 初始物品（stwp），受 bj_MELEE_MAX_TWINKED_HEROES 上限约束
        rawset(_G, 'bj_meleeGrantHeroItems', true)
        rawset(_G, 'bj_MELEE_MAX_TWINKED_HEROES', 1)
        rawget(_G, 'bj_meleeTwinkedHeroes')[0] = 0
        local hero_loc = C.Location(300, 300)
        local hero = B.MeleeRandomHeroLoc(p0, fourcc('Hpal'), fourcc('Hamg'),
            fourcc('Hmkg'), fourcc('Hblm'), hero_loc)
        local tid = C.GetUnitTypeId(hero)
        h.truthy(tid == fourcc('Hpal') or tid == fourcc('Hamg')
            or tid == fourcc('Hmkg') or tid == fourcc('Hblm'), '英雄类型来自给定 4 个之一')
        h.eq(C.GetUnitX(hero), 300.0)
        h.eq(C.GetUnitY(hero), 300.0)
        local item = C.UnitItemInSlot(hero, 0)
        h.truthy(item ~= nil, 'MeleeGrantItemsToHero 发放 stwp')
        h.eq(C.GetItemTypeId(item), fourcc('stwp'))
        h.eq(rawget(_G, 'bj_meleeTwinkedHeroes')[0], 1)
        local hero2 = B.MeleeRandomHeroLoc(p0, fourcc('Hpal'), fourcc('Hamg'),
            fourcc('Hmkg'), fourcc('Hblm'), hero_loc)
        h.eq(C.UnitItemInSlot(hero2, 0), nil, '超过 twinked 上限不再发放')
        h.eq(rawget(_G, 'bj_meleeTwinkedHeroes')[0], 1)
    end)

    h.test('code扩展: Melee 初始资源/英雄限制/清理中立/英雄物品入口', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)

        C.SetPlayerState(p0, C.PLAYER_STATE_RESOURCE_GOLD, 0)
        C.SetPlayerState(p0, C.PLAYER_STATE_RESOURCE_LUMBER, 0)
        B.MeleeStartingResources()
        h.eq(C.GetPlayerState(p0, C.PLAYER_STATE_RESOURCE_GOLD), B.bj_MELEE_STARTING_GOLD_V1)
        h.eq(C.GetPlayerState(p0, C.PLAYER_STATE_RESOURCE_LUMBER), B.bj_MELEE_STARTING_LUMBER_V1)

        B.MeleeStartingHeroLimit()
        h.eq(C.GetPlayerTechMaxAllowed(p0, fourcc('HERO')), B.bj_MELEE_HERO_LIMIT)
        h.eq(C.GetPlayerTechMaxAllowed(p0, fourcc('Hamg')), B.bj_MELEE_HERO_TYPE_LIMIT)
        h.eq(C.GetPlayerTechMaxAllowed(p0, fourcc('Nfir')), B.bj_MELEE_HERO_TYPE_LIMIT)

        -- 清理中立单位：敌对全清，被动非建筑清，被动建筑保留
        local hostile = C.CreateUnit(C.Player(12), fourcc('hfoo'), 0, 0, 0)
        local passive = C.CreateUnit(C.Player(15), fourcc('hfoo'), 10, 0, 0)
        local passive_bldg = C.CreateUnit(C.Player(15), fourcc('hhou'), 20, 0, 0)
        B.MeleeClearNearbyUnits(0, 0, 500)
        h.falsy(rt.ctx.handle:is_valid(hostile), '中立敌对单位被移除')
        h.falsy(rt.ctx.handle:is_valid(passive), '中立被动非建筑被移除')
        h.truthy(rt.ctx.handle:is_valid(passive_bldg), '中立被动建筑保留')

        -- MeleeGrantHeroItems 注册触发器并置标记；MeleeGrantItemsToHero 可独立调用
        rawset(_G, 'bj_meleeGrantHeroItems', false)
        B.MeleeGrantHeroItems()
        h.truthy(rawget(_G, 'bj_meleeGrantHeroItems'))
        h.eq(rawget(_G, 'bj_meleeTwinkedHeroes')[0], 0)
        h.truthy(rawget(_G, 'filterMeleeTrainedUnitIsHeroBJ') ~= nil,
            'MeleeGrantHeroItems 会准备英雄过滤器')
        rawset(_G, 'bj_MELEE_MAX_TWINKED_HEROES', 2)
        local hero = C.CreateUnit(p0, fourcc('Hpal'), 0, 0, 0)
        B.MeleeGrantItemsToHero(hero)
        local item = C.UnitItemInSlot(hero, 0)
        h.truthy(item ~= nil)
        h.eq(C.GetItemTypeId(item), fourcc('stwp'))
        h.eq(rawget(_G, 'bj_meleeTwinkedHeroes')[0], 1)
    end)

    h.test('code扩展: MeleeStartingAI 给电脑玩家按种族启动脚本', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        B.MeleeStartingAI()
        if rt.api:impl_of('jass.code', 'PickMeleeAI') then
            local ai = rt.ctx.game.ai and rt.ctx.game.ai.players
            h.truthy(ai ~= nil, 'AI 状态应建立')
            h.truthy(ai[4] ~= nil, '默认第 5 个槽位是电脑，应启动 AI')
            h.eq(ai[4].mode, 'melee')
            h.eq(ai[4].script, 'human.ai', '默认种族 human -> human.ai')
            h.eq(ai[0], nil, '用户玩家不启动 AI')
        end
    end)

    -------------------------------------------------------------------
    -- 12. Init* / 槽位 / 游戏开始检测
    -------------------------------------------------------------------
    h.test('code扩展: Init* 初始化、槽位可用性与游戏开始检测', function()
        local rt = h.runtime({ players = 1 })
        local C, B = modules(rt)

        h.falsy(rawget(_G, 'bj_slotControlReady'))
        B.CheckInitPlayerSlotAvailability()
        h.truthy(rawget(_G, 'bj_slotControlReady'))
        h.eq(rawget(_G, 'bj_slotControlUsed')[0], false)
        h.eq(rawget(_G, 'bj_slotControl')[0], C.MAP_CONTROL_USER)
        rawget(_G, 'bj_slotControlUsed')[0] = true
        B.CheckInitPlayerSlotAvailability()
        h.eq(rawget(_G, 'bj_slotControlUsed')[0], true, 'ready 后不再重置槽位')

        B.InitBlizzardGlobals()
        h.truthy(rawget(_G, 'bj_isSinglePlayer'), 'players=1 时应判定为单机')
        h.truthy(rawget(_G, 'bj_rescueSound') ~= nil)
        h.truthy(rawget(_G, 'bj_victoryDialogSound') ~= nil)
        h.truthy(rawget(_G, 'bj_defeatDialogSound') ~= nil)
        h.truthy(rawget(_G, 'filterGetUnitsInRectOfPlayer') ~= nil)
        h.truthy(rawget(_G, 'filterGetUnitsOfTypeIdAll') ~= nil)
        h.truthy(rawget(_G, 'filterLivingPlayerUnitsOfTypeId') ~= nil)
        h.truthy(rawget(_G, 'filterMeleeTrainedUnitIsHeroBJ') ~= nil)
        h.truthy(rawget(_G, 'bj_FORCE_PLAYER')[0] ~= nil)
        h.truthy(rawget(_G, 'bj_FORCE_ALL_PLAYERS') ~= nil)
        h.truthy(rawget(_G, 'bj_delayedSuspendDecayTrig') ~= nil)
        h.eq(rawget(_G, 'bj_MELEE_MAX_TWINKED_HEROES'), B.bj_MELEE_MAX_TWINKED_HEROES_V1)
        h.eq(rawget(_G, 'bj_queuedExecTotal'), 0)
        h.eq(rawget(_G, 'bj_groupCountUnits'), 0)

        B.InitMapRects()
        local area = rawget(_G, 'bj_mapInitialPlayableArea')
        h.truthy(area ~= nil)
        h.eq(C.GetRectMinX(area), C.GetCameraBoundMinX())
        h.eq(C.GetRectMaxY(area), C.GetCameraBoundMaxY())
        h.truthy(rawget(_G, 'bj_mapInitialCameraBounds') ~= nil)

        B.InitNeutralBuildings()
        h.truthy(rawget(_G, 'bj_stockUpdateTimer') ~= nil)
        h.truthy(rawget(_G, 'bj_stockItemPurchased') ~= nil)
        h.falsy(rawget(_G, 'bj_stockAllowedPermanent')[0])
        h.falsy(rawget(_G, 'bj_stockAllowedCharged')[5])
        h.falsy(rawget(_G, 'bj_stockAllowedArtifact')[10])

        B.InitDNCSounds()
        h.truthy(rawget(_G, 'bj_dawnSound') ~= nil)
        h.truthy(rawget(_G, 'bj_duskSound') ~= nil)
        h.truthy(rawget(_G, 'bj_dncSoundsDawn') ~= nil)
        h.truthy(rawget(_G, 'bj_dncSoundsDusk') ~= nil)
        h.truthy(rawget(_G, 'bj_dncSoundsDay') ~= nil)
        h.truthy(rawget(_G, 'bj_dncSoundsNight') ~= nil)

        B.InitQueuedTriggers()
        h.truthy(rawget(_G, 'bj_queuedExecTimeout') ~= nil)
        h.truthy(B.IsTriggerQueueEmptyBJ())

        -- InitSummonableCaps：已研究 Rhrt 的玩家不限制 hrtt
        C.SetPlayerTechResearched(C.Player(0), fourcc('Rhrt'), 1)
        B.InitSummonableCaps()
        h.eq(C.GetPlayerTechMaxAllowed(C.Player(0), fourcc('hrtt')), -1,
            '已研究 Rhrt -> 不限制 hrtt')
        h.eq(C.GetPlayerTechMaxAllowed(C.Player(0), fourcc('otbk')), 0,
            '未研究 Robk -> otbk 上限 0')
        h.eq(C.GetPlayerTechMaxAllowed(C.Player(0), fourcc('uske')), B.bj_MAX_SKELETONS)

        h.falsy(rawget(_G, 'bj_gameStarted'))
        B.DetectGameStarted()
        h.truthy(rawget(_G, 'bj_gameStartedTimer') ~= nil)
        rt:advance(0.02)
        h.truthy(rawget(_G, 'bj_gameStarted'))
        h.eq(rawget(_G, 'bj_gameStartedTimer'), nil, 'MarkGameStarted 销毁计时器')

        B.ConfigureNeutralVictim()
        h.truthy(C.GetPlayerAlliance(C.Player(13), C.Player(0), C.ALLIANCE_PASSIVE))
        h.falsy(C.GetPlayerAlliance(C.Player(0), C.Player(13), C.ALLIANCE_PASSIVE))
        h.truthy(C.GetPlayerAlliance(C.Player(13), C.Player(12), C.ALLIANCE_PASSIVE))
        h.truthy(C.GetPlayerAlliance(C.Player(12), C.Player(13), C.ALLIANCE_PASSIVE))
        h.eq(C.GetPlayerState(C.Player(13), C.PLAYER_STATE_GIVES_BOUNTY), 0)

        -- InitRescuableBehaviorBJ / InitGenericPlayerSlots 可安全调用
        h.truthy(pcall(function() B.InitRescuableBehaviorBJ() end))
        h.truthy(pcall(function() B.InitGenericPlayerSlots() end))
        -- IsTriggerQueuedBJ：队列为空时任何触发器都不在队列里
        if rt.api:impl_of('jass.code', 'QueuedTriggerGetIndex') then
            local trig = C.CreateTrigger()
            h.falsy(B.IsTriggerQueuedBJ(trig))
        end
    end)

    -------------------------------------------------------------------
    -- 13. 弹窗流程：CustomVictory / CustomDefeat / GameOver
    -------------------------------------------------------------------
    h.test('code扩展: CustomVictoryDialogBJ 弹窗与 CustomVictoryOkBJ/SkipBJ 动作', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)
        B.CustomVictoryDialogBJ(p0)
        local dlg = latest(rt, 'dialog')
        h.truthy(dlg ~= nil, '应创建对话框')
        local dst = rt.ctx.handle:state(dlg)
        h.eq(dst.message, 'GAMEOVER_VICTORY_MSG')
        h.eq(#dst.buttons, 2)
        h.eq(rt.ctx.handle:state(dst.buttons[1]).text, 'GAMEOVER_CONTINUE')
        h.eq(rt.ctx.handle:state(dst.buttons[2]).text, 'GAMEOVER_QUIT_MISSION')
        h.truthy(dst.shown[0])
        h.truthy(rt.ctx.game.meta.ui.user_control)
        h.falsy(rt.ctx.game.meta.ui.user_ui)

        rawset(_G, 'bj_changeLevelShowScores', true)
        rawset(_G, 'bj_changeLevelMapName', nil)
        B.CustomVictoryOkBJ()
        h.truthy(rt.ctx.game.ended, 'CustomVictoryOkBJ 调 EndGame')
    end)

    h.test('code扩展: 单机 CustomDefeatDialogBJ 的按钮集合与 CustomDefeat* 动作', function()
        local rt = h.runtime({ players = 1 })
        local C, B = modules(rt)
        local p0 = C.Player(0)
        B.CustomDefeatDialogBJ(p0, '失败')
        h.truthy(rawget(_G, 'bj_isSinglePlayer'), 'players=1 时懒计算出单机')
        local dlg = latest(rt, 'dialog')
        local dst = rt.ctx.handle:state(dlg)
        h.eq(dst.message, '失败')
        h.eq(#dst.buttons, 4, '单机+非简单难度: 重启/降难度/读取/退出')
        h.truthy(rt.ctx.game.paused, '单机失败弹窗会暂停游戏')
        h.falsy(rt.ctx.game.meta.ui.user_ui)
        h.eq(C.GetGameDifficulty(), C.MAP_DIFFICULTY_HARD)

        B.CustomDefeatReduceDifficultyBJ()
        h.eq(C.GetGameDifficulty(), C.MAP_DIFFICULTY_NORMAL)
        B.CustomDefeatLoadBJ()
        h.truthy(rt.ctx.game.load_dialog_requested)
        B.CustomDefeatRestartBJ()
        h.falsy(rt.ctx.game.paused)
        B.CustomDefeatQuitBJ()
        h.truthy(rt.ctx.game.ended, 'CustomDefeatQuitBJ 调 EndGame')
        h.eq(C.GetGameDifficulty(), C.GetDefaultDifficulty())
    end)

    h.test('code扩展: CustomVictoryBJ/CustomDefeatBJ/GameOverDialogBJ/MeleeDefeatDialogBJ', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)

        B.CustomVictoryBJ(p0, false, true)
        h.truthy(rt.ctx.game.ended)
        h.eq(rawget(_G, 'bj_changeLevelShowScores'), true)
        h.eq(rt.ctx.game.meta.left_players[0].result, C.PLAYER_GAME_RESULT_VICTORY)

        B.GameOverDialogBJ(C.Player(1), true)
        local dlg = latest(rt, 'dialog')
        local dst = rt.ctx.handle:state(dlg)
        h.eq(dst.message, 'GAMEOVER_GAME_OVER')
        h.eq(#dst.buttons, 1)
        h.eq(rt.ctx.handle:state(dst.buttons[1]).text, 'GAMEOVER_OK')
        h.truthy(rt.ctx.handle:state(dst.buttons[1]).quit)

        B.MeleeDefeatDialogBJ(C.Player(2), false)
        local dlg2 = latest(rt, 'dialog')
        local dst2 = rt.ctx.handle:state(dlg2)
        h.eq(dst2.message, 'GAMEOVER_DEFEAT_MSG')
        h.eq(#dst2.buttons, 1, '未开启 observers_on_death 时只有退出按钮')

        C.SetMapFlag(C.MAP_OBSERVERS_ON_DEATH, true)
        B.MeleeDefeatDialogBJ(C.Player(3), true)
        local dlg3 = latest(rt, 'dialog')
        local dst3 = rt.ctx.handle:state(dlg3)
        h.eq(#dst3.buttons, 2, '开启 observers_on_death 时多一个继续观战按钮')
        h.eq(rt.ctx.handle:state(dst3.buttons[1]).text, 'GAMEOVER_CONTINUE_OBSERVING')
        h.eq(rt.ctx.handle:state(dst3.buttons[2]).text, 'GAMEOVER_QUIT_GAME')

        B.CustomDefeatBJ(C.Player(1), '输掉')
        h.eq(rt.ctx.game.meta.left_players[1].result, C.PLAYER_GAME_RESULT_DEFEAT)
        local dlgd = latest(rt, 'dialog')
        h.eq(rt.ctx.handle:state(dlgd).message, '输掉')
        h.eq(#rt.ctx.handle:state(dlgd).buttons, 1, '非单机失败弹窗只有退出按钮')
    end)

    -------------------------------------------------------------------
    -- 14. 英雄 / 物品 / 地形 / 玩家组 / 库存等薄包装
    -------------------------------------------------------------------
    h.test('code扩展: 英雄/物品/地形/玩家组/库存/资源等薄包装', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0, p1 = C.Player(0), C.Player(1)

        local hero = C.CreateUnit(p0, fourcc('Hpal'), 0, 0, 0)
        C.SetHeroStr(hero, 15, true)
        C.SetHeroAgi(hero, 8, true)
        C.SetHeroInt(hero, 12, true)
        h.eq(B.GetHeroStatBJ(B.bj_HEROSTAT_STR, hero, true), 15)
        h.eq(B.GetHeroStatBJ(B.bj_HEROSTAT_AGI, hero, true), 8)
        h.eq(B.GetHeroStatBJ(B.bj_HEROSTAT_INT, hero, true), 12)
        h.eq(B.GetHeroStatBJ(99, hero, true), 0)
        B.AddHeroXPSwapped(250, hero, false)
        h.eq(C.GetHeroXP(hero), 250)

        h.eq(B.GetAbilityName(fourcc('AHhb')), C.GetObjectName(fourcc('AHhb')))
        h.eq(B.GetAbilityEffectBJ(fourcc('AHhb'), 0, 0),
            C.GetAbilityEffectById(fourcc('AHhb'), 0, 0))
        h.eq(B.GetAbilitySoundBJ(fourcc('AHhb'), 0),
            C.GetAbilitySoundById(fourcc('AHhb'), 0))

        local bolt = C.AddLightning('CLPB', false, 0, 0, 0, 0)
        C.SetLightningColor(bolt, 0.25, 0.5, 0.75, 1.0)
        h.near(B.GetLightningColorRBJ(bolt), 0.25)
        h.near(B.GetLightningColorGBJ(bolt), 0.5)
        h.near(B.GetLightningColorBBJ(bolt), 0.75)
        h.near(B.GetLightningColorABJ(bolt), 1.0)

        local item = C.CreateItem(fourcc('phea'), 10, 10)
        C.SetItemVisible(item, false)
        h.truthy(B.CheckItemStatus(item, B.bj_ITEM_STATUS_HIDDEN))
        h.falsy(B.CheckItemStatus(item, B.bj_ITEM_STATUS_OWNED))
        h.falsy(B.CheckItemStatus(item, 99))
        h.eq(B.CheckItemcodeStatus(fourcc('phea'), B.bj_ITEMCODE_STATUS_SELLABLE),
            C.IsItemIdSellable(fourcc('phea')))
        h.falsy(B.CheckItemcodeStatus(fourcc('phea'), 99))

        local loc = C.Location(0, 0)
        h.eq(B.GetTerrainTypeBJ(loc), C.GetTerrainType(0, 0))
        h.eq(B.GetTerrainCliffLevelBJ(loc), C.GetTerrainCliffLevel(0, 0))
        h.eq(B.GetTerrainVarianceBJ(loc), C.GetTerrainVariance(0, 0))
        h.eq(B.IsPointBlightedBJ(loc), C.IsPointBlighted(0, 0))
        h.eq(B.IsTerrainPathableBJ(loc, 0), C.IsTerrainPathable(0, 0, 0))
        C.SetTimeOfDayScale(0.5)
        h.near(B.GetTimeOfDayScalePercentBJ(), 50.0)

        C.SetPlayerTaxRate(p0, p1, C.PLAYER_STATE_RESOURCE_GOLD, 15)
        h.eq(B.GetPlayerTaxRateBJ(C.PLAYER_STATE_RESOURCE_GOLD, p0, p1), 15)
        C.SetCustomCampaignButtonVisible(0, true)
        h.truthy(B.IsCustomCampaignButtonVisibile(1))

        -- 玩家组 by map control（默认 4 个用户 0..3，4..11 为电脑）
        local users = B.GetPlayersByMapControl(C.MAP_CONTROL_USER)
        h.truthy(C.IsPlayerInForce(p0, users))
        h.falsy(C.IsPlayerInForce(C.Player(11), users))
        local computers = B.GetPlayersByMapControl(C.MAP_CONTROL_COMPUTER)
        h.truthy(C.IsPlayerInForce(C.Player(11), computers))
        h.falsy(C.IsPlayerInForce(p0, computers))

        -- 库存 / 资源
        local shop = C.CreateUnit(p0, fourcc('hhou'), 0, 0, 0)
        B.AddItemToStockBJ(fourcc('phea'), shop, 1, 3)
        local stock = rt.ctx.handle:state(shop).stock
        h.truthy(stock and stock.items[fourcc('phea')] ~= nil)
        h.eq(stock.items[fourcc('phea')].current, 1)
        h.eq(stock.items[fourcc('phea')].max, 3)
        B.AddUnitToStockBJ(fourcc('hpea'), shop, 2, 5)
        local ustock = rt.ctx.handle:state(shop).stock.units[fourcc('hpea')]
        h.truthy(ustock ~= nil)
        h.eq(ustock.current, 2)
        h.eq(ustock.max, 5)

        local mine = C.CreateUnit(C.Player(12), fourcc('ngol'), 0, 0, 0)
        C.SetResourceAmount(mine, 1000)
        B.AddResourceAmountBJ(250, mine)
        h.eq(C.GetResourceAmount(mine), 1250)

        B.LockGuardPosition(hero)
        h.truthy(rt.ctx.handle:state(hero).creep_guard)
        h.truthy(B.DoesUnitGenerateAlarms(hero))
        C.UnitIgnoreAlarm(hero, true)
        h.falsy(B.DoesUnitGenerateAlarms(hero))

        local g = C.CreateGroup()
        C.GroupAddUnit(g, hero)
        local order_ok = pcall(function()
            B.GroupTargetDestructableOrder(g, 'attack',
                C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1, 0))
            B.GroupTargetItemOrder(g, 'smart', item)
        end)
        h.truthy(order_ok, 'GroupTarget*Order 应安全转发')

        B.EnableCreepSleepBJ(true)
        h.eq(C.GetPlayerState(C.Player(12), C.PLAYER_STATE_NO_CREEP_SLEEP), 0)
        B.EnableCreepSleepBJ(false)
        h.eq(C.GetPlayerState(C.Player(12), C.PLAYER_STATE_NO_CREEP_SLEEP), 1)
    end)

    -------------------------------------------------------------------
    -- 15. 尸体 / 闹鬼金矿 / 电梯
    -------------------------------------------------------------------
    h.test('code扩展: 尸体/闹鬼金矿/电梯与 last-created unit 语义', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0 = C.Player(0)

        local loc = C.Location(50, 60)
        local corpse = B.CreateCorpseLocBJ(fourcc('hfoo'), p0, loc)
        h.eq(B.GetLastCreatedUnit(), corpse, 'CreateCorpseLocBJ 设置 bj_lastCreatedUnit')
        h.eq(C.GetUnitX(corpse), 50.0)
        h.eq(C.GetUnitY(corpse), 60.0)
        h.falsy(B.IsUnitAliveBJ(corpse))

        local c2 = B.CreatePermanentCorpseLocBJ(B.bj_CORPSETYPE_FLESH, fourcc('hfoo'), p0, loc, 0)
        h.eq(rt.ctx.handle:state(c2).animation, 'decay flesh')
        h.truthy(C.IsUnitInGroup(c2, rawget(_G, 'bj_suspendDecayFleshGroup')))
        local c3 = B.CreatePermanentCorpseLocBJ(B.bj_CORPSETYPE_BONE, fourcc('hfoo'), p0, loc, 0)
        h.eq(rt.ctx.handle:state(c3).animation, 'decay bone')
        h.truthy(C.IsUnitInGroup(c3, rawget(_G, 'bj_suspendDecayBoneGroup')))
        h.eq(B.GetLastCreatedUnit(), c3)

        -- 闹鬼金矿：ngol -> BlightGoldMineForPlayer；非 ngol -> nil
        local gm = C.CreateUnit(C.Player(12), fourcc('ngol'), 700, 800, 0)
        C.SetResourceAmount(gm, 5000)
        local haunted = B.BlightGoldMineForPlayer(gm, p0)
        h.eq(B.GetLastHauntedGoldMine(), haunted)
        h.eq(C.GetUnitTypeId(haunted), fourcc('ugol'), 'BlightGoldMineForPlayer 应生成闹鬼金矿 ugol')
        h.eq(C.GetResourceAmount(haunted), 5000)
        h.eq(C.GetUnitX(haunted), 700.0)
        h.eq(C.GetUnitY(haunted), 800.0)
        h.falsy(rt.ctx.handle:is_valid(gm), '原金矿被移除')
        local not_mine = C.CreateUnit(C.Player(12), fourcc('hfoo'), 0, 0, 0)
        h.eq(B.BlightGoldMineForPlayerBJ(not_mine, p0), nil, '非 ngol 返回 nil')

        -- 电梯高度（destructable 的 occluder_height / animation）
        local d = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0)
        h.eq(B.GetElevatorHeight(d), 1)
        B.ChangeElevatorHeight(d, 2)
        h.eq(B.GetElevatorHeight(d), 2)
        h.eq(rt.ctx.handle:state(d).occluder_height, B.bj_CLIFFHEIGHT)
        h.eq(rt.ctx.handle:state(d).animation, 'death')
        B.ChangeElevatorHeight(d, 3)
        h.eq(B.GetElevatorHeight(d), 3)
        h.eq(rt.ctx.handle:state(d).animation, 'death second')
        B.ChangeElevatorHeight(d, 99) -- 上限 3；旧 3 -> stand third
        h.eq(B.GetElevatorHeight(d), 3)
        h.eq(rt.ctx.handle:state(d).animation, 'stand third')
        B.ChangeElevatorHeight(d, 0) -- 下限 1；旧 3 -> birth third
        h.eq(B.GetElevatorHeight(d), 1)
        h.eq(rt.ctx.handle:state(d).animation, 'birth third')

        -- 换墙：附近没有电梯 -> 4 个方向各建一个 blocker
        local before = count_handles(rt, 'destructable')
        B.ChangeElevatorWalls(true, B.bj_ELEVATOR_WALL_TYPE_ALL, d)
        local blockers = {}
        for ds in rt.ctx.handle:iter_alive('destructable') do
            if C.GetDestructableTypeId(ds) == B.bj_ELEVATOR_BLOCKER_CODE then
                blockers[#blockers + 1] = ds
            end
        end
        h.eq(#blockers, 4, '四个方向各创建一个 blocker')
        h.eq(count_handles(rt, 'destructable'), before + 4)
        for _, b in ipairs(blockers) do
            h.falsy(C.GetDestructableLife(b) > 0, 'open=true -> blocker 死亡')
        end
        B.ChangeElevatorWalls(false, B.bj_ELEVATOR_WALL_TYPE_ALL, d)
        for _, b in ipairs(blockers) do
            h.truthy(C.GetDestructableLife(b) > 0, 'open=false -> blocker 复活')
        end
        h.truthy(rawget(_G, 'bj_elevatorWallBlocker') ~= nil, '枚举回调记录 blocker')
        h.eq(C.GetDestructableTypeId(rawget(_G, 'bj_elevatorWallBlocker')),
            B.bj_ELEVATOR_BLOCKER_CODE)
    end)

    -------------------------------------------------------------------
    -- 16. 过滤器 / 枚举回调
    -------------------------------------------------------------------
    h.test('code扩展: 过滤器与枚举回调配合 GroupEnum / ForGroup', function()
        local rt = h.runtime()
        local C, B = modules(rt)
        local p0, p1 = C.Player(0), C.Player(1)
        local u1 = C.CreateUnit(p0, fourcc('hfoo'), 10, 0, 0)
        local u2 = C.CreateUnit(p0, fourcc('hfoo'), 20, 0, 0)
        local u3 = C.CreateUnit(p1, fourcc('hfoo'), 30, 0, 0)

        B.InitBlizzardGlobals()
        rawset(_G, 'bj_groupEnumTypeId', fourcc('hfoo'))
        local g = C.CreateGroup()
        C.GroupEnumUnitsOfType(g, fourcc('hfoo'), rawget(_G, 'filterGetUnitsOfTypeIdAll'))
        h.eq(B.CountUnitsInGroup(g), 3, 'GetUnitsOfTypeIdAllFilter 放行 hfoo')
        rawset(_G, 'bj_groupEnumTypeId', fourcc('hpea'))
        C.GroupEnumUnitsOfType(g, fourcc('hfoo'), rawget(_G, 'filterGetUnitsOfTypeIdAll'))
        h.eq(B.CountUnitsInGroup(g), 0, '类型不匹配全部过滤掉')

        rawset(_G, 'bj_groupEnumOwningPlayer', p0)
        local r = C.Rect(0, -10, 100, 10)
        C.GroupEnumUnitsInRect(g, r, rawget(_G, 'filterGetUnitsInRectOfPlayer'))
        h.eq(B.CountUnitsInGroup(g), 2, '只保留 p0 的 2 个单位')
        C.KillUnit(u1)
        rawset(_G, 'bj_livingPlayerUnitsTypeId', fourcc('hfoo'))
        C.GroupEnumUnitsInRect(g, r, rawget(_G, 'filterLivingPlayerUnitsOfTypeId'))
        h.eq(B.CountUnitsInGroup(g), 2, '死亡的 u1 被过滤（只剩 2 个活的）')

        -- EnumDestructablesInCircleBJ：半径外的不触发
        local d1 = C.CreateDestructable(fourcc('LTlt'), 0, 0, 0, 1.0, 0)
        C.CreateDestructable(fourcc('LTlt'), 500, 0, 0, 1.0, 0)
        local hits = {}
        B.EnumDestructablesInCircleBJ(100, C.Location(0, 0), function()
            hits[#hits + 1] = C.GetEnumDestructable()
        end)
        h.eq(#hits, 1, '半径 100 只命中 d1')
        h.eq(hits[1], d1)
        -- EnumDestructablesInRectAll / EnumItemsInRectBJ
        local hit_count = 0
        B.EnumDestructablesInRectAll(C.Rect(-10, -10, 10, 10), function() hit_count = hit_count + 1 end)
        h.eq(hit_count, 1)
        local item_hits = 0
        C.CreateItem(fourcc('phea'), 0, 0)
        B.EnumItemsInRectBJ(C.Rect(-10, -10, 10, 10), function() item_hits = item_hits + 1 end)
        h.eq(item_hits, 1)

        -- GroupAddGroupEnum / GroupRemoveGroupEnum
        local src = C.CreateGroup()
        C.GroupAddUnit(src, u2)
        C.GroupAddUnit(src, u3)
        local dest = C.CreateGroup()
        rawset(_G, 'bj_groupAddGroupDest', dest)
        C.ForGroup(src, function() B.GroupAddGroupEnum() end)
        h.eq(B.CountUnitsInGroup(dest), 2)
        rawset(_G, 'bj_groupRemoveGroupDest', dest)
        local only_u2 = C.CreateGroup()
        C.GroupAddUnit(only_u2, u2)
        C.ForGroup(only_u2, function() B.GroupRemoveGroupEnum() end)
        h.eq(B.CountUnitsInGroup(dest), 1)
        h.falsy(C.IsUnitInGroup(u2, dest))

        -- CountUnitsInGroupEnum
        rawset(_G, 'bj_groupCountUnits', 0)
        C.ForGroup(src, function() B.CountUnitsInGroupEnum() end)
        h.eq(rawget(_G, 'bj_groupCountUnits'), 2)

        -- GetLastCreatedGroupEnum -> bj_groupLastCreatedDest
        local dest2 = C.CreateGroup()
        rawset(_G, 'bj_groupLastCreatedDest', dest2)
        C.ForGroup(src, function() B.GetLastCreatedGroupEnum() end)
        h.eq(B.CountUnitsInGroup(dest2), 2)

        -- GroupPickRandomUnitEnum
        rawset(_G, 'bj_groupRandomConsidered', 0)
        rawset(_G, 'bj_groupRandomCurrentPick', nil)
        C.ForGroup(src, function() B.GroupPickRandomUnitEnum() end)
        h.eq(rawget(_G, 'bj_groupRandomConsidered'), 2)
        local pick = rawget(_G, 'bj_groupRandomCurrentPick')
        h.truthy(pick == u2 or pick == u3, '随机结果来自组内')

        -- GetRandomSubGroupEnum（want >= total 时全部加入）
        local dest3 = C.CreateGroup()
        rawset(_G, 'bj_randomSubGroupGroup', dest3)
        rawset(_G, 'bj_randomSubGroupWant', 2)
        rawset(_G, 'bj_randomSubGroupTotal', 2)
        rawset(_G, 'bj_randomSubGroupChance', 1.0)
        C.ForGroup(src, function() B.GetRandomSubGroupEnum() end)
        h.eq(B.CountUnitsInGroup(dest3), 2)
        h.eq(rawget(_G, 'bj_randomSubGroupWant'), 0)
        h.eq(rawget(_G, 'bj_randomSubGroupTotal'), 0)

        -- ForcePickRandomPlayer / ForcePickRandomPlayerEnum / CountPlayersInForceEnum
        local f = C.CreateForce()
        C.ForceAddPlayer(f, p0)
        C.ForceAddPlayer(f, p1)
        rawset(_G, 'bj_forceRandomConsidered', 0)
        rawset(_G, 'bj_forceRandomCurrentPick', nil)
        C.ForForce(f, function() B.ForcePickRandomPlayerEnum() end)
        h.eq(rawget(_G, 'bj_forceRandomConsidered'), 2)
        local fp = B.ForcePickRandomPlayer(f)
        h.truthy(fp == p0 or fp == p1)
        rawset(_G, 'bj_forceCountPlayers', 0)
        C.ForForce(f, function() B.CountPlayersInForceEnum() end)
        h.eq(rawget(_G, 'bj_forceCountPlayers'), 2)

        -- 组状态枚举回调
        rawset(_G, 'bj_isUnitGroupDeadResult', true)
        C.ForGroup(src, function() B.IsUnitGroupDeadBJEnum() end)
        h.falsy(rawget(_G, 'bj_isUnitGroupDeadResult'), '组里有活单位 -> 非全死')
        rawset(_G, 'bj_isUnitGroupEmptyResult', true)
        C.ForGroup(src, function() B.IsUnitGroupEmptyBJEnum() end)
        h.falsy(rawget(_G, 'bj_isUnitGroupEmptyResult'))
        rawset(_G, 'bj_isUnitGroupInRectRect', C.Rect(0, -10, 100, 10))
        rawset(_G, 'bj_isUnitGroupInRectResult', true)
        C.ForGroup(src, function() B.IsUnitGroupInRectBJEnum() end)
        h.truthy(rawget(_G, 'bj_isUnitGroupInRectResult'), 'src 中 u2/u3 都在矩形内')

        -- IssueHauntOrderAtLocBJFilter 只放行 ngol
        C.CreateUnit(C.Player(12), fourcc('ngol'), 0, 0, 0)
        local mines = C.CreateGroup()
        C.GroupEnumUnitsOfType(mines, fourcc('ngol'),
            rawget(_G, 'filterIssueHauntOrderAtLocBJ'))
        h.eq(B.CountUnitsInGroup(mines), 1)
    end)
end

return define
