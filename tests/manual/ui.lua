-- tests/manual/ui.lua — UI / 表现类 native 自测
--
--   bin\lua53.exe run.lua tests\manual\ui.lua --time 2 --verbose --stubs 40
--
-- 覆盖 src/sim/natives/common_ui.lua 注册的全部 native（jass.common 208 个 +
-- jass.code 2 个文本输出函数）。每个功能小节都用 sim.leakcheck 包住：
-- 小节结束时不能有新增未销毁句柄，脚本结尾再统一核对：
--   * 实现清单与 data/api_db.lua 一致、每个函数都已注册实现；
--   * 每个实现的函数都被本脚本真正调用过（相关函数 0 个走通用层）；
--   * 运行期 0 错误、测试创建的 UI 句柄全部释放。
local sim = require 'sim'
local C = require 'jass.common'
local Code = require 'jass.code'
local UI = require 'sim.natives.common_ui'
local ctx = sim.ctx

local failures = 0
local sections = 0

local function check(cond, msg)
    if cond then return true end
    failures = failures + 1
    print('[FAIL] ' .. tostring(msg))
    return false
end

local function valid(handle)
    return ctx.handle:is_valid(handle)
end

--- 每个功能小节：统计泄漏 + 捕获异常
local function section(name, fn)
    sections = sections + 1
    local report = sim.leakcheck(fn, { origin = 'UI 自测: ' .. name })
    if report.error then
        failures = failures + 1
        local first = tostring(report.error):match('^[^\n]*') or tostring(report.error)
        print('[FAIL] ' .. name .. ' 抛出错误: ' .. first)
        return
    end
    if report.leak_count > 0 then
        local parts = {}
        for type_name, count in pairs(report.leak_by_type) do
            parts[#parts + 1] = type_name .. '×' .. count
        end
        table.sort(parts)
        failures = failures + 1
        print('[FAIL] ' .. name .. ' 句柄泄漏: ' .. table.concat(parts, ', '))
        return
    end
    print(('[ OK ] %s（%.2fs 窗口内无泄漏）'):format(name, report.window))
end

-----------------------------------------------------------------------------
-- 0) 实现清单：与 data/api_db.lua 和模块实际注册表交叉核对
-----------------------------------------------------------------------------
-- 本模块应覆盖的 native 名单（jass.common 里的 UI/表现类族 + jass.code 里被归入
-- code 的两个文本输出函数）。共 210 个。
local REQUIRED = {
    "AddLightning", "AddLightningEx", "AddSpecialEffect", "AddSpecialEffectLoc", "AddSpecialEffectTarget",
    "AddSpellEffect", "AddSpellEffectById", "AddSpellEffectByIdLoc", "AddSpellEffectLoc", "AddSpellEffectTarget",
    "AddSpellEffectTargetById", "AddWeatherEffect", "AttachSoundToUnit", "ClearMapMusic", "ClearTextMessages",
    "CreateFogModifierRadius", "CreateFogModifierRadiusLoc", "CreateFogModifierRect", "CreateImage", "CreateLeaderboard",
    "CreateMIDISound", "CreateMultiboard", "CreateQuest", "CreateSound", "CreateSoundFilenameWithLabel",
    "CreateSoundFromLabel", "CreateTextTag", "CreateTimerDialog", "CreateUbersplat", "DestroyEffect",
    "DestroyFogModifier", "DestroyImage", "DestroyLeaderboard", "DestroyLightning", "DestroyMultiboard",
    "DestroyQuest", "DestroyTextTag", "DestroyTimerDialog", "DestroyUbersplat", "DialogAddButton",
    "DialogAddQuitButton", "DialogClear", "DialogCreate", "DialogDestroy", "DialogDisplay",
    "DialogSetMessage", "DisplayCineFilter", "DisplayLoadDialog", "DisplayTextToForce", "DisplayTextToPlayer",
    "DisplayTimedTextFromPlayer", "DisplayTimedTextToForce", "DisplayTimedTextToPlayer", "EnableWeatherEffect", "EndThematicMusic",
    "FinishUbersplat", "FlashQuestDialogButton", "FogModifierStart", "FogModifierStop", "ForceCinematicSubtitles",
    "ForceQuestDialogUpdate", "GetLightningColorA", "GetLightningColorB", "GetLightningColorG", "GetLightningColorR",
    "GetSoundDuration", "GetSoundFileDuration", "GetSoundIsLoading", "GetSoundIsPlaying", "IsCineFilterDisplayed",
    "IsLeaderboardDisplayed", "IsMultiboardDisplayed", "IsMultiboardMinimized", "IsQuestCompleted", "IsQuestDiscovered",
    "IsQuestEnabled", "IsQuestFailed", "IsQuestItemCompleted", "IsQuestRequired", "IsTimerDialogDisplayed",
    "KillSoundWhenDone", "LeaderboardAddItem", "LeaderboardClear", "LeaderboardDisplay", "LeaderboardGetItemCount",
    "LeaderboardGetLabelText", "LeaderboardGetPlayerIndex", "LeaderboardHasPlayerItem", "LeaderboardRemoveItem", "LeaderboardRemovePlayerItem",
    "LeaderboardSetItemLabel", "LeaderboardSetItemLabelColor", "LeaderboardSetItemStyle", "LeaderboardSetItemValue", "LeaderboardSetItemValueColor",
    "LeaderboardSetLabel", "LeaderboardSetLabelColor", "LeaderboardSetSizeByItemCount", "LeaderboardSetStyle", "LeaderboardSetValueColor",
    "LeaderboardSortItemsByLabel", "LeaderboardSortItemsByPlayer", "LeaderboardSortItemsByValue", "MoveLightning", "MoveLightningEx",
    "MultiboardClear", "MultiboardDisplay", "MultiboardGetColumnCount", "MultiboardGetItem", "MultiboardGetRowCount",
    "MultiboardGetTitleText", "MultiboardMinimize", "MultiboardReleaseItem", "MultiboardSetColumnCount", "MultiboardSetItemIcon",
    "MultiboardSetItemStyle", "MultiboardSetItemValue", "MultiboardSetItemValueColor", "MultiboardSetItemWidth", "MultiboardSetItemsIcon",
    "MultiboardSetItemsStyle", "MultiboardSetItemsValue", "MultiboardSetItemsValueColor", "MultiboardSetItemsWidth", "MultiboardSetRowCount",
    "MultiboardSetTitleText", "MultiboardSetTitleTextColor", "MultiboardSuppressDisplay", "NewSoundEnvironment", "PlayMusic",
    "PlayMusicEx", "PlayThematicMusic", "PlayThematicMusicEx", "PlayerGetLeaderboard", "PlayerSetLeaderboard",
    "QuestCreateItem", "QuestItemSetCompleted", "QuestItemSetDescription", "QuestSetCompleted", "QuestSetDescription",
    "QuestSetDiscovered", "QuestSetEnabled", "QuestSetFailed", "QuestSetIconPath", "QuestSetRequired",
    "QuestSetTitle", "RegisterStackedSound", "RemoveWeatherEffect", "ResetUbersplat", "ResumeMusic",
    "SetCineFilterBlendMode", "SetCineFilterDuration", "SetCineFilterEndColor", "SetCineFilterEndUV", "SetCineFilterStartColor",
    "SetCineFilterStartUV", "SetCineFilterTexMapFlags", "SetCineFilterTexture", "SetImageAboveWater", "SetImageColor",
    "SetImageConstantHeight", "SetImagePosition", "SetImageRender", "SetImageRenderAlways", "SetImageType",
    "SetLightningColor", "SetMapMusic", "SetMusicPlayPosition", "SetMusicVolume", "SetSoundChannel",
    "SetSoundConeAngles", "SetSoundConeOrientation", "SetSoundDistanceCutoff", "SetSoundDistances", "SetSoundDuration",
    "SetSoundParamsFromLabel", "SetSoundPitch", "SetSoundPlayPosition", "SetSoundPosition", "SetSoundVelocity",
    "SetSoundVolume", "SetTextTagAge", "SetTextTagColor", "SetTextTagFadepoint", "SetTextTagLifespan",
    "SetTextTagPermanent", "SetTextTagPos", "SetTextTagPosUnit", "SetTextTagSuspended", "SetTextTagText",
    "SetTextTagVelocity", "SetTextTagVisibility", "SetThematicMusicPlayPosition", "SetUbersplatRender", "SetUbersplatRenderAlways",
    "ShowImage", "ShowUbersplat", "StartSound", "StopMusic", "StopSound",
    "TimerDialogDisplay", "TimerDialogSetRealTimeRemaining", "TimerDialogSetSpeed", "TimerDialogSetTimeColor", "TimerDialogSetTitle",
    "TimerDialogSetTitleColor", "TriggerRegisterDialogButtonEvent", "TriggerRegisterDialogEvent", "TriggerWaitForSound", "UnregisterStackedSound",
}

local function sorted(list)
    table.sort(list)
    return list
end

local function manifest_check()
    local registered = UI.names or {}
    local by_module = UI.names_by_module or {}
    local expected, actual = {}, {}
    for _, name in ipairs(REQUIRED) do expected[name] = (expected[name] or 0) + 1 end
    for _, name in ipairs(registered) do actual[name] = (actual[name] or 0) + 1 end

    local missing, extra = {}, {}
    for name in pairs(expected) do
        if not actual[name] then missing[#missing + 1] = name end
    end
    for name in pairs(actual) do
        if not expected[name] then extra[#extra + 1] = name end
    end
    sorted(missing)
    sorted(extra)
    check(#REQUIRED >= 150 and #REQUIRED <= 220,
        ('实现数量应在 150-220 之间，实际 %d'):format(#REQUIRED))
    check(#missing == 0, '模块漏注册: ' .. table.concat(missing, ', '))
    check(#extra == 0, '模块多注册: ' .. table.concat(extra, ', '))

    local bad_db, bad_impl = {}, {}
    local common_count, code_count = 0, 0
    for _, name in ipairs(REQUIRED) do
        local module_name = by_module[name] or 'jass.common'
        if module_name == 'jass.common' then
            common_count = common_count + 1
        else
            code_count = code_count + 1
        end
        local db_module = ctx.db.modules[module_name]
        if not (db_module and db_module.functions[name]) then
            bad_db[#bad_db + 1] = module_name .. '.' .. name
        end
        if not ctx.api:impl_of(module_name, name) then
            bad_impl[#bad_impl + 1] = module_name .. '.' .. name
        end
    end
    sorted(bad_db)
    sorted(bad_impl)
    check(#bad_db == 0, '以下名字不在 data/api_db.lua: ' .. table.concat(bad_db, ', '))
    check(#bad_impl == 0, '以下名字没有注册实现: ' .. table.concat(bad_impl, ', '))
    print(('实现清单核对通过: %d 个函数（jass.common %d / jass.code %d）')
        :format(#REQUIRED, common_count, code_count))
end

manifest_check()

-- 记录测试开始前的句柄基线（启动阶段其他模块可能创建常驻句柄，例如 bj 模块的全局玩家组）
local initial_types = sim.snapshot().types

-----------------------------------------------------------------------------
-- 1) 对话框 / 对话框事件
-----------------------------------------------------------------------------
local dialog_click = {}

section('对话框与 dialogevent', function()
    local dlg = C.DialogCreate()
    check(valid(dlg), 'DialogCreate 应返回句柄')
    C.DialogSetMessage(dlg, '请选择')
    local button_ok = C.DialogAddButton(dlg, '确定', 70)
    local button_cancel = C.DialogAddButton(dlg, '取消', 0)
    local button_quit = C.DialogAddQuitButton(dlg, false, '退出游戏', 0)
    check(valid(button_ok) and valid(button_cancel) and valid(button_quit),
        'DialogAddButton / DialogAddQuitButton 应返回按钮句柄')

    C.DialogDisplay(sim.player(0), dlg, true)
    C.DialogDisplay(sim.player(0), dlg, false)

    -- 触发器方式验证按钮点击：dialogevent 的 event_id 用对话框句柄 id，
    -- 数据里带 { button, dialog, player }。
    local trig_dialog = C.CreateTrigger()
    C.TriggerRegisterDialogEvent(trig_dialog, dlg)
    C.TriggerAddAction(trig_dialog, function()
        dialog_click.dialog_event = {
            button = C.GetClickedButton(),
            dialog = C.GetClickedDialog(),
            player = C.GetTriggerPlayer(),
        }
    end)
    local trig_button = C.CreateTrigger()
    C.TriggerRegisterDialogButtonEvent(trig_button, button_ok)
    C.TriggerAddAction(trig_button, function()
        dialog_click.button_event = {
            button = C.GetClickedButton(),
            dialog = C.GetClickedDialog(),
        }
    end)

    local fired = sim.fire_event('dialogevent', ctx.handle:id_of(dlg), {
        button = button_ok,
        dialog = dlg,
        player = sim.player(0),
    })
    check(fired == 2, ('一次点击应命中 2 个触发器，实际 %s 个'):format(tostring(fired)))
    sim.tick(0.1)
    check(dialog_click.dialog_event and dialog_click.dialog_event.button == button_ok,
        'GetClickedButton 应返回被点击的按钮')
    check(dialog_click.dialog_event and dialog_click.dialog_event.dialog == dlg,
        'GetClickedDialog 应返回被点击的对话框')
    check(dialog_click.dialog_event and dialog_click.dialog_event.player == sim.player(0),
        'GetTriggerPlayer 应返回点击的玩家')
    check(dialog_click.button_event and dialog_click.button_event.button == button_ok,
        'TriggerRegisterDialogButtonEvent 的动作应收到按钮')
    check(dialog_click.button_event and dialog_click.button_event.dialog == dlg,
        'TriggerRegisterDialogButtonEvent 的动作应收到对话框')

    -- DialogClear 应连同标题与全部按钮一起清空（jassdoc 行为）
    C.DialogClear(dlg)
    check(not valid(button_ok) and not valid(button_cancel) and not valid(button_quit),
        'DialogClear 应销毁全部按钮')
    C.DestroyTrigger(trig_dialog)
    C.DestroyTrigger(trig_button)
    C.DialogDestroy(dlg)
    check(not valid(dlg), 'DialogDestroy 应销毁对话框句柄')

    -- DialogDestroy 也要释放还挂着的按钮
    local dlg2 = C.DialogCreate()
    local button2 = C.DialogAddButton(dlg2, '关闭', 0)
    C.DialogDestroy(dlg2)
    check(not valid(dlg2), 'DialogDestroy 应销毁对话框句柄')
    check(not valid(button2), 'DialogDestroy 应释放对话框里的按钮')
end)

-----------------------------------------------------------------------------
-- 2) 任务（quest / questitem）
-----------------------------------------------------------------------------
section('任务', function()
    local quest = C.CreateQuest()
    check(valid(quest), 'CreateQuest 应返回句柄')
    C.QuestSetTitle(quest, '主线任务')
    C.QuestSetDescription(quest, '收集资源并击退敌人')
    C.QuestSetIconPath(quest, 'ReplaceableTextures\\CommandButtons\\BTNSelectHeroOn.blp')
    C.QuestSetRequired(quest, true)
    C.QuestSetCompleted(quest, false)
    C.QuestSetFailed(quest, false)
    C.QuestSetDiscovered(quest, true)
    C.QuestSetEnabled(quest, true)
    check(C.IsQuestRequired(quest) == true, 'IsQuestRequired')
    check(C.IsQuestCompleted(quest) == false, 'IsQuestCompleted（false）')
    check(C.IsQuestFailed(quest) == false, 'IsQuestFailed（false）')
    check(C.IsQuestDiscovered(quest) == true, 'IsQuestDiscovered')
    check(C.IsQuestEnabled(quest) == true, 'IsQuestEnabled')
    C.QuestSetCompleted(quest, true)
    check(C.IsQuestCompleted(quest) == true, 'IsQuestCompleted（true）')
    C.QuestSetFailed(quest, true)
    check(C.IsQuestFailed(quest) == true, 'IsQuestFailed（true）')
    C.QuestSetEnabled(quest, false)
    check(C.IsQuestEnabled(quest) == false, 'IsQuestEnabled（false）')

    local item1 = C.QuestCreateItem(quest)
    local item2 = C.QuestCreateItem(quest)
    C.QuestItemSetDescription(item1, '收集 10 木材')
    C.QuestItemSetCompleted(item1, true)
    C.QuestItemSetDescription(item2, '击杀首领')
    C.QuestItemSetCompleted(item2, false)
    check(C.IsQuestItemCompleted(item1) == true, 'IsQuestItemCompleted（已完成）')
    check(C.IsQuestItemCompleted(item2) == false, 'IsQuestItemCompleted（未完成）')

    C.FlashQuestDialogButton()
    C.ForceQuestDialogUpdate()

    -- 真实魔兽没有单独的 DestroyQuestItem，DestroyQuest 会连同子条目释放
    C.DestroyQuest(quest)
    check(not valid(quest), 'DestroyQuest 应销毁任务句柄')
    check(not valid(item1) and not valid(item2), 'DestroyQuest 应连同任务条目一起释放')
end)

-----------------------------------------------------------------------------
-- 3) 排行榜（leaderboard，条目下标 0 基）
-----------------------------------------------------------------------------
section('排行榜', function()
    local lb = C.CreateLeaderboard()
    check(valid(lb), 'CreateLeaderboard 应返回句柄')
    check(C.LeaderboardGetItemCount(lb) == 0, '新排行榜条目数应为 0')

    C.LeaderboardSetLabel(lb, '资源排行')
    C.LeaderboardSetLabelColor(lb, 255, 200, 0, 255)
    C.LeaderboardSetValueColor(lb, 0, 255, 0, 255)
    C.LeaderboardSetStyle(lb, true, true, true, false)
    check(C.LeaderboardGetLabelText(lb) == '资源排行', 'LeaderboardGetLabelText')

    C.LeaderboardAddItem(lb, '玩家2', 10, sim.player(1))
    C.LeaderboardAddItem(lb, '玩家1', 30, sim.player(0))
    C.LeaderboardAddItem(lb, '野怪', 50, nil)
    check(C.LeaderboardGetItemCount(lb) == 3, 'LeaderboardAddItem 后条目数应为 3')
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(1)) == 0, '0 基下标：玩家2 应在第 0 项')
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(0)) == 1, '0 基下标：玩家1 应在第 1 项')
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(2)) == -1, '不在榜上的玩家应返回 -1')
    check(C.LeaderboardHasPlayerItem(lb, sim.player(0)) == true, 'LeaderboardHasPlayerItem（在榜）')
    check(C.LeaderboardHasPlayerItem(lb, sim.player(2)) == false, 'LeaderboardHasPlayerItem（不在榜）')

    -- 按值升序 / 降序
    C.LeaderboardSortItemsByValue(lb, true)
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(1)) == 0, '按值升序：10 分应排第 0')
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(0)) == 1, '按值升序：30 分应排第 1')
    C.LeaderboardSortItemsByValue(lb, false)
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(0)) == 1,
        '按值降序：30 分应排第 1（50 分的无玩家条目排第 0）')

    -- 按玩家（0 号玩家在 1 号前，无玩家的条目最后）
    C.LeaderboardSortItemsByPlayer(lb, true)
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(0)) == 0, '按玩家排序：玩家1 应排第 0')
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(1)) == 1, '按玩家排序：玩家2 应排第 1')

    -- 按标签（先改标签再排序）
    C.LeaderboardSetItemLabel(lb, C.LeaderboardGetPlayerIndex(lb, sim.player(1)), 'A小队')
    C.LeaderboardSortItemsByLabel(lb, true)
    check(C.LeaderboardGetPlayerIndex(lb, sim.player(1)) == 0, '按标签升序：A小队 应排第 0')

    -- 条目样式 / 颜色
    C.LeaderboardSetItemValue(lb, 0, 99)
    C.LeaderboardSetItemStyle(lb, 0, true, false, false)
    C.LeaderboardSetItemLabelColor(lb, 0, 1, 2, 3, 4)
    C.LeaderboardSetItemValueColor(lb, 0, 5, 6, 7, 8)
    C.LeaderboardSetSizeByItemCount(lb, C.LeaderboardGetItemCount(lb))
    local before = C.LeaderboardGetItemCount(lb)
    C.LeaderboardAddItem(lb, '玩家2（新）', 77, sim.player(1))
    check(C.LeaderboardGetItemCount(lb) == before, '同一玩家重复 AddItem 应替换旧条目而不是新增')

    C.LeaderboardDisplay(lb, true)
    check(C.IsLeaderboardDisplayed(lb) == true, 'IsLeaderboardDisplayed（显示）')
    C.LeaderboardDisplay(lb, false)
    check(C.IsLeaderboardDisplayed(lb) == false, 'IsLeaderboardDisplayed（隐藏）')

    C.PlayerSetLeaderboard(sim.player(0), lb)
    check(C.PlayerGetLeaderboard(sim.player(0)) == lb, 'PlayerGetLeaderboard 应返回绑定的排行榜')
    C.PlayerSetLeaderboard(sim.player(0), nil)
    check(C.PlayerGetLeaderboard(sim.player(0)) == nil, 'PlayerSetLeaderboard(nil) 应解绑')
    C.PlayerSetLeaderboard(sim.player(0), lb)

    C.LeaderboardRemoveItem(lb, 0)
    check(C.LeaderboardGetItemCount(lb) == before - 1, 'LeaderboardRemoveItem 后条目数应减 1')
    C.LeaderboardRemovePlayerItem(lb, sim.player(0))
    check(C.LeaderboardHasPlayerItem(lb, sim.player(0)) == false, 'LeaderboardRemovePlayerItem 应移除该玩家条目')
    C.LeaderboardClear(lb)
    check(C.LeaderboardGetItemCount(lb) == 0, 'LeaderboardClear 后条目数应为 0')

    C.DestroyLeaderboard(lb)
    check(not valid(lb), 'DestroyLeaderboard 应销毁排行榜句柄')
    check(C.PlayerGetLeaderboard(sim.player(0)) == nil, '排行榜销毁后 PlayerGetLeaderboard 应返回 nil')
end)

-----------------------------------------------------------------------------
-- 4) 多面板（multiboard / multiboarditem）
-----------------------------------------------------------------------------
section('多面板', function()
    local mb = C.CreateMultiboard()
    check(valid(mb), 'CreateMultiboard 应返回句柄')
    check(C.MultiboardGetRowCount(mb) == 0 and C.MultiboardGetColumnCount(mb) == 0,
        '新多面板默认 0 行 0 列')
    check(C.IsMultiboardDisplayed(mb) == false, '新多面板默认不显示')
    check(C.IsMultiboardMinimized(mb) == false, '新多面板默认不最小化')

    C.MultiboardSetTitleText(mb, '战况')
    C.MultiboardSetTitleTextColor(mb, 255, 255, 0, 255)
    check(C.MultiboardGetTitleText(mb) == '战况', 'MultiboardGetTitleText')
    C.MultiboardSetRowCount(mb, 3)
    C.MultiboardSetColumnCount(mb, 2)
    check(C.MultiboardGetRowCount(mb) == 3 and C.MultiboardGetColumnCount(mb) == 2,
        'SetRowCount / SetColumnCount 后应能读回')
    check(C.MultiboardGetItem(mb, 3, 0) == nil, '越界的 MultiboardGetItem 应返回 nil')

    -- 单格操作：每次 GetItem 一个句柄，用完 ReleaseItem
    local items = {}
    for row = 0, 2 do
        for col = 0, 1 do
            local item = C.MultiboardGetItem(mb, row, col)
            check(item ~= nil, ('MultiboardGetItem(%d,%d) 应返回句柄'):format(row, col))
            C.MultiboardSetItemStyle(item, true, false)
            C.MultiboardSetItemValue(item, ('%d,%d'):format(row, col))
            C.MultiboardSetItemIcon(item, 'ui\\x.blp')
            C.MultiboardSetItemWidth(item, 0.05)
            C.MultiboardSetItemValueColor(item, 255, 255, 255, 255)
            items[#items + 1] = item
        end
    end
    for _, item in ipairs(items) do
        C.MultiboardReleaseItem(item)
        check(not valid(item), 'MultiboardReleaseItem 应销毁单元格句柄')
    end

    -- 批量：作用于全部单元格
    C.MultiboardSetItemsStyle(mb, true, true)
    C.MultiboardSetItemsValue(mb, '-')
    C.MultiboardSetItemsIcon(mb, 'ui\\y.blp')
    C.MultiboardSetItemsWidth(mb, 0.1)
    C.MultiboardSetItemsValueColor(mb, 1, 2, 3, 4)

    -- 显示 / 最小化 / 全局抑制
    C.MultiboardDisplay(mb, true)
    check(C.IsMultiboardDisplayed(mb) == true, 'IsMultiboardDisplayed（显示）')
    C.MultiboardSuppressDisplay(true)
    check(C.IsMultiboardDisplayed(mb) == false, 'MultiboardSuppressDisplay 生效时 IsMultiboardDisplayed 应为 false')
    C.MultiboardSuppressDisplay(false)
    check(C.IsMultiboardDisplayed(mb) == true, '取消抑制后应恢复显示')
    C.MultiboardMinimize(mb, true)
    check(C.IsMultiboardMinimized(mb) == true, 'IsMultiboardMinimized（最小化）')
    C.MultiboardMinimize(mb, false)
    check(C.IsMultiboardMinimized(mb) == false, 'IsMultiboardMinimized（展开）')

    -- MultiboardClear：清空条目、行列归零、保留标题；旧 item 句柄按 jassdoc 仍有效
    local old_item = C.MultiboardGetItem(mb, 0, 0)
    C.MultiboardClear(mb)
    check(C.MultiboardGetRowCount(mb) == 0 and C.MultiboardGetColumnCount(mb) == 0,
        'MultiboardClear 后行列数应归零')
    check(C.MultiboardGetTitleText(mb) == '战况', 'MultiboardClear 应保留标题')
    C.MultiboardReleaseItem(old_item)

    -- DestroyMultiboard 应释放还没 Release 的单元格句柄
    local mb2 = C.CreateMultiboard()
    C.MultiboardSetRowCount(mb2, 1)
    C.MultiboardSetColumnCount(mb2, 1)
    local pending_item = C.MultiboardGetItem(mb2, 0, 0)
    C.DestroyMultiboard(mb2)
    check(not valid(pending_item), 'DestroyMultiboard 应释放未 Release 的单元格句柄')

    C.DestroyMultiboard(mb)
    check(not valid(mb), 'DestroyMultiboard 应销毁多面板句柄')
end)

-----------------------------------------------------------------------------
-- 5) 飘字（texttag）
-----------------------------------------------------------------------------
section('飘字', function()
    local unit = ctx:create_unit(sim.player(0), 0, 100.0, 200.0, 0.0)

    local tag = C.CreateTextTag()
    check(valid(tag), 'CreateTextTag 应返回句柄')
    C.SetTextTagText(tag, '+100', 0.024)
    C.SetTextTagPos(tag, 100.0, 200.0, 50.0)
    C.SetTextTagPosUnit(tag, unit, 10.0)
    C.SetTextTagColor(tag, 255, 255, 0, 255)
    C.SetTextTagVelocity(tag, 0.0, 1.0)
    C.SetTextTagVisibility(tag, true)
    C.SetTextTagSuspended(tag, true)
    C.SetTextTagSuspended(tag, false)
    C.SetTextTagPermanent(tag, true)
    C.SetTextTagPermanent(tag, false)
    C.SetTextTagAge(tag, 1.0)
    C.SetTextTagLifespan(tag, 50.0)
    C.SetTextTagFadepoint(tag, 1.0)
    C.DestroyTextTag(tag)
    check(not valid(tag), 'DestroyTextTag 应销毁飘字句柄')

    -- lifespan 到期后由虚拟时钟自动销毁（近似真实魔兽行为）
    local auto = C.CreateTextTag()
    C.SetTextTagText(auto, '自动到期', 0.02)
    C.SetTextTagLifespan(auto, 0.1)
    sim.tick(0.2)
    check(not valid(auto), '飘字 lifespan 到期后应自动销毁')

    ctx.handle:destroy(unit, '测试清理单位')
end)

-----------------------------------------------------------------------------
-- 6) 特效 / 技能特效（effect）
-----------------------------------------------------------------------------
section('特效', function()
    local unit = ctx:create_unit(sim.player(0), 0, 0.0, 0.0, 0.0)
    local loc = C.Location(10.0, 20.0)
    local model = 'Abilities\\Spells\\Human\\HolyBolt\\HolyBoltSpecialArt.mdl'
    local effects = {
        C.AddSpecialEffect(model, 10.0, 20.0),
        C.AddSpecialEffectLoc(model, loc),
        C.AddSpecialEffectTarget(model, unit, 'overhead'),
        C.AddSpellEffect('AHbz', 0, 1.0, 2.0),
        C.AddSpellEffectLoc('AHbz', 0, loc),
        C.AddSpellEffectById(fourCC('AHbz'), 0, 1.0, 2.0),
        C.AddSpellEffectByIdLoc(fourCC('AHbz'), 0, loc),
        C.AddSpellEffectTarget(model, 0, unit, 'origin'),
        C.AddSpellEffectTargetById(fourCC('AHbz'), 0, unit, 'origin'),
    }
    for index, effect in ipairs(effects) do
        check(valid(effect), ('第 %d 个特效句柄应有效'):format(index))
        C.DestroyEffect(effect)
        check(not valid(effect), ('第 %d 个特效句柄应已销毁'):format(index))
    end
    C.RemoveLocation(loc)
    ctx.handle:destroy(unit, '测试清理单位')
end)

-----------------------------------------------------------------------------
-- 7) 贴图（image）
-----------------------------------------------------------------------------
section('贴图', function()
    local image = C.CreateImage('ui\\test.blp',
        64.0, 64.0, 0.0,
        0.0, 0.0, 0.0,
        0.0, 0.0, 0.0,
        1)
    check(valid(image), 'CreateImage 应返回句柄')
    C.ShowImage(image, true)
    C.SetImagePosition(image, 10.0, 20.0, 30.0)
    C.SetImageColor(image, 255, 255, 255, 200)
    C.SetImageRender(image, true)
    C.SetImageRenderAlways(image, true)
    C.SetImageAboveWater(image, true, false)
    C.SetImageType(image, 2)
    C.SetImageConstantHeight(image, true, 100.0)
    C.ShowImage(image, false)
    C.DestroyImage(image)
    check(not valid(image), 'DestroyImage 应销毁贴图句柄')
end)

-----------------------------------------------------------------------------
-- 8) 音效（sound）
-----------------------------------------------------------------------------
section('音效', function()
    local unit = ctx:create_unit(sim.player(0), 0, 0.0, 0.0, 0.0)
    local snd1 = C.CreateSound('Sound\\x.wav', false, true, false, 10, 10, 'DefaultEAXON')
    local snd2 = C.CreateSoundFilenameWithLabel('Sound\\y.wav', false, true, false, 10, 10, 'SndLabel')
    local snd3 = C.CreateSoundFromLabel('SndLabel', false, false, false, 10, 10)
    local snd4 = C.CreateMIDISound('MusicLabel', 10, 10)
    check(valid(snd1) and valid(snd2) and valid(snd3) and valid(snd4), '四个 CreateSound* 都应返回句柄')

    C.SetSoundDuration(snd1, 2000)
    check(C.GetSoundDuration(snd1) == 2000, 'SetSoundDuration / GetSoundDuration 应读回毫秒数')
    check(C.GetSoundFileDuration('Sound\\x.wav') == 0, '本地没有音频文件，GetSoundFileDuration 返回 0')

    C.StartSound(snd1)
    check(C.GetSoundIsPlaying(snd1) == true, 'StartSound 后 GetSoundIsPlaying 应为 true')
    check(C.GetSoundIsLoading(snd1) == false, 'GetSoundIsLoading 本地恒为 false')

    C.SetSoundVolume(snd1, 100)
    C.SetSoundChannel(snd1, 0)
    C.SetSoundPitch(snd1, 1.5)
    C.SetSoundPosition(snd1, 1.0, 2.0, 3.0)
    C.SetSoundDistances(snd1, 10.0, 100.0)
    C.SetSoundDistanceCutoff(snd1, 500.0)
    C.SetSoundConeAngles(snd1, 45.0, 90.0, 80)
    C.SetSoundConeOrientation(snd1, 0.0, 0.0, 1.0)
    C.SetSoundVelocity(snd1, 1.0, 0.0, 0.0)
    C.SetSoundPlayPosition(snd1, 500)
    C.SetSoundParamsFromLabel(snd1, 'SndLabel')
    C.AttachSoundToUnit(snd2, unit)
    C.RegisterStackedSound(snd2, true, 128.0, 128.0)
    C.UnregisterStackedSound(snd2, true, 128.0, 128.0)
    C.NewSoundEnvironment('CombatSoundsEAX')

    -- StopSound(killWhenDone=true) 立即释放句柄（真实魔兽唯一的立即释放途径）
    C.StopSound(snd2, true, false)
    check(not valid(snd2), 'StopSound(killWhenDone=true) 应立即销毁音效句柄')

    -- TriggerWaitForSound 只能在回调线程里等待
    C.SetSoundDuration(snd3, 100)
    C.StartSound(snd3)
    local timer = C.CreateTimer()
    local waited = false
    C.TimerStart(timer, 0.01, false, function()
        C.TriggerWaitForSound(snd3, 0.04)
        waited = true
        C.StopSound(snd3, true, false)
        C.DestroyTimer(timer)
    end)
    sim.tick(0.5)
    check(waited, 'TriggerWaitForSound 应在回调线程里等待完毕')
    check(not valid(timer), '计时器回调里应销毁计时器')
    check(not valid(snd3), 'TriggerWaitForSound 后 StopSound(kill) 应释放音效')

    -- KillSoundWhenDone：播放中按剩余时长释放
    C.SetSoundDuration(snd4, 100)
    C.StartSound(snd4)
    C.KillSoundWhenDone(snd4)
    sim.tick(0.3)
    check(not valid(snd4), 'KillSoundWhenDone 应在估算剩余时长后释放句柄')

    -- KillSoundWhenDone：未播放时按估算时长（1 秒）释放
    local snd5 = C.CreateSound('Sound\\z.wav', false, false, false, 10, 10, 'DefaultEAXON')
    C.KillSoundWhenDone(snd5)
    sim.tick(1.2)
    check(not valid(snd5), '未播放的 KillSoundWhenDone 也应在估算时长后释放句柄')

    C.StopSound(snd1, true, false)
    check(not valid(snd1), 'StopSound 应释放最后一个音效句柄')
    ctx.handle:destroy(unit, '测试清理单位')
end)

-----------------------------------------------------------------------------
-- 9) 音乐（全局状态，无句柄）
-----------------------------------------------------------------------------
section('音乐', function()
    local g = ctx.game
    C.PlayMusic('Sound\\Music\\x.mp3')
    check(g.music ~= nil and g.music.name == 'Sound\\Music\\x.mp3' and g.music.playing == true,
        'PlayMusic 应记录当前音乐并开始播放')
    C.PlayMusicEx('Sound\\Music\\y.mp3', 1000, 500)
    check(g.music.from_ms == 1000, 'PlayMusicEx 应记录起始毫秒')
    C.SetMusicVolume(80)
    check(g.music.volume == 80, 'SetMusicVolume')
    C.SetMusicPlayPosition(500)
    check(g.music.position_ms == 500, 'SetMusicPlayPosition')
    C.StopMusic(true)
    check(g.music.playing == false, 'StopMusic')
    C.ResumeMusic()
    check(g.music.playing == true, 'ResumeMusic 应恢复播放')

    C.PlayThematicMusic('Sound\\Music\\z.mp3')
    check(g.music.thematic == true, 'PlayThematicMusic 应标记主题音乐')
    C.PlayThematicMusicEx('Sound\\Music\\w.mp3', 200)
    check(g.music.thematic == true and g.music.from_ms == 200, 'PlayThematicMusicEx')
    C.SetThematicMusicPlayPosition(300)
    check(g.music.position_ms == 300, 'SetThematicMusicPlayPosition')
    C.EndThematicMusic()
    check(g.music.thematic == false, 'EndThematicMusic')

    C.SetMapMusic('Sound\\Music\\a.mp3', true, 2)
    check(g.music.map_music ~= nil and g.music.map_music.random == true and g.music.map_music.index == 2,
        'SetMapMusic 应记录地图音乐列表')
    C.ClearMapMusic()
    check(g.music.map_music == nil and g.music.playing == false, 'ClearMapMusic 应清空地图音乐并停止播放')
end)

-----------------------------------------------------------------------------
-- 10) 地面纹理（ubersplat）
-----------------------------------------------------------------------------
section('地面纹理', function()
    local splat = C.CreateUbersplat(100.0, 200.0, 'Doodads\\Terrain\\x.blp', 255, 0, 0, 255, false, false)
    check(valid(splat), 'CreateUbersplat 应返回句柄')
    C.SetUbersplatRender(splat, true)
    C.SetUbersplatRenderAlways(splat, true)
    C.ShowUbersplat(splat, true)
    C.ShowUbersplat(splat, false)
    C.FinishUbersplat(splat)
    C.ResetUbersplat(splat)
    C.DestroyUbersplat(splat)
    check(not valid(splat), 'DestroyUbersplat 应销毁句柄')
end)

-----------------------------------------------------------------------------
-- 11) 闪电（lightning）
-----------------------------------------------------------------------------
section('闪电', function()
    local bolt = C.AddLightning('CLPB', true, 0.0, 0.0, 100.0, 100.0)
    local bolt_ex = C.AddLightningEx('CLPB', false, 0.0, 0.0, 0.0, 100.0, 100.0, 50.0)
    check(valid(bolt) and valid(bolt_ex), 'AddLightning / AddLightningEx 应返回句柄')

    check(C.SetLightningColor(bolt, 0.5, 0.25, 1.0, 0.75) == true, 'SetLightningColor 应返回 true')
    check(math.abs(C.GetLightningColorR(bolt) - 0.5) < 1e-6, 'GetLightningColorR')
    check(math.abs(C.GetLightningColorG(bolt) - 0.25) < 1e-6, 'GetLightningColorG')
    check(math.abs(C.GetLightningColorB(bolt) - 1.0) < 1e-6, 'GetLightningColorB')
    check(math.abs(C.GetLightningColorA(bolt) - 0.75) < 1e-6, 'GetLightningColorA')

    check(C.MoveLightning(bolt, true, 10.0, 20.0, 30.0, 40.0) == true, 'MoveLightning 应返回 true')
    check(C.MoveLightningEx(bolt_ex, false, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0) == true,
        'MoveLightningEx 应返回 true')
    check(C.DestroyLightning(bolt) == true, 'DestroyLightning 应返回 true')
    C.DestroyLightning(bolt_ex)
    check(not valid(bolt) and not valid(bolt_ex), 'DestroyLightning 应销毁两个闪电句柄')
end)

-----------------------------------------------------------------------------
-- 12) 天气（weathereffect）
-----------------------------------------------------------------------------
section('天气', function()
    local rect = C.Rect(-1024.0, -1024.0, 1024.0, 1024.0)
    local weather = C.AddWeatherEffect(rect, fourCC('RAhr'))
    check(valid(weather), 'AddWeatherEffect 应返回句柄')
    C.EnableWeatherEffect(weather, true)
    C.EnableWeatherEffect(weather, false)
    C.RemoveRect(rect) -- 天气区域用拷贝保存，删矩形不影响效果
    C.RemoveWeatherEffect(weather)
    check(not valid(weather), 'RemoveWeatherEffect 应销毁句柄')
end)

-----------------------------------------------------------------------------
-- 13) 雾（fogmodifier）
-----------------------------------------------------------------------------
section('雾', function()
    local rect = C.Rect(0.0, 0.0, 512.0, 512.0)
    local loc = C.Location(256.0, 256.0)
    local f_rect = C.CreateFogModifierRect(sim.player(0), 0, rect, false, false)
    local f_radius = C.CreateFogModifierRadius(sim.player(0), 0, 100.0, 100.0, 200.0, false, false)
    local f_radius_loc = C.CreateFogModifierRadiusLoc(sim.player(0), 0, loc, 200.0, false, false)
    check(valid(f_rect) and valid(f_radius) and valid(f_radius_loc),
        'CreateFogModifier* 三种形式都应返回句柄')

    C.FogModifierStart(f_rect)
    C.FogModifierStop(f_rect)
    C.FogModifierStart(f_radius)
    C.FogModifierStop(f_radius)
    C.FogModifierStart(f_radius_loc)
    C.FogModifierStop(f_radius_loc)
    C.DestroyFogModifier(f_rect)
    C.DestroyFogModifier(f_radius)
    C.DestroyFogModifier(f_radius_loc)
    check(not valid(f_rect) and not valid(f_radius) and not valid(f_radius_loc),
        'DestroyFogModifier 应销毁所有雾修改器句柄')
    C.RemoveRect(rect)
    C.RemoveLocation(loc)
end)

-----------------------------------------------------------------------------
-- 14) 计时器窗口（timerdialog）
-----------------------------------------------------------------------------
section('计时器窗口', function()
    local timer = C.CreateTimer()
    local td = C.CreateTimerDialog(timer)
    check(valid(td), 'CreateTimerDialog 应返回句柄')
    C.TimerDialogSetTitle(td, '进攻倒计时')
    C.TimerDialogSetTitleColor(td, 255, 255, 0, 255)
    C.TimerDialogSetTimeColor(td, 255, 0, 0, 255)
    C.TimerDialogSetSpeed(td, 2.0)
    C.TimerDialogSetRealTimeRemaining(td, 30.0)
    check(C.IsTimerDialogDisplayed(td) == false, '计时器窗口默认隐藏')
    C.TimerDialogDisplay(td, true)
    check(C.IsTimerDialogDisplayed(td) == true, 'TimerDialogDisplay(true)')
    C.TimerDialogDisplay(td, false)
    check(C.IsTimerDialogDisplayed(td) == false, 'TimerDialogDisplay(false)')
    C.DestroyTimerDialog(td)
    check(not valid(td), 'DestroyTimerDialog 应销毁窗口句柄')
    C.DestroyTimer(timer)
end)

-----------------------------------------------------------------------------
-- 15) 文本输出（ctx:message 记录）
-----------------------------------------------------------------------------
section('文本输出', function()
    local before = #ctx.messages
    C.DisplayTextToPlayer(sim.player(0), 0.5, 0.5, '你好')
    C.DisplayTimedTextToPlayer(sim.player(0), 0.5, 0.5, 3.0, '定时消息')
    C.DisplayTimedTextFromPlayer(sim.player(0), 0.0, 0.0, 2.0, '%s 说：集合')
    C.DisplayTextToPlayer(nil, 0.0, 0.0, '无目标玩家也能记录')

    -- 构造 force（玩家 0、1）验证 DisplayTextToForce 遍历 force 成员；
    -- 状态格式与 common_game.lua 的实现一致：{ list = {索引...}, set = {[索引]=true} }
    -- 注意：这两个名字在 data/api_db.lua 里属于 jass.code，bj 模块也可能提供同名实现，
    -- 因此这里只断言“force 里每个玩家各收到一条”，不依赖具体由哪个模块实现。
    local force = ctx.handle:create('force', { list = { 0, 1 }, set = { [0] = true, [1] = true } })
    Code.DisplayTextToForce(force, '全体注意')
    Code.DisplayTimedTextToForce(force, 4.0, '全体注意（定时）')
    ctx.handle:destroy(force, '测试清理玩家组')

    local delta = #ctx.messages - before
    check(delta == 8, ('DisplayText* 应记录 8 条消息，实际 %d 条'):format(delta))
    check(ctx.messages[before + 1] and ctx.messages[before + 1].text == '你好',
        'DisplayTextToPlayer 的记录文本')
    check(ctx.messages[before + 3] and ctx.messages[before + 3].text == '玩家1 说：集合',
        'DisplayTimedTextFromPlayer 应把第一个 %s 替换成玩家名')

    -- 无效（nil）force：不同模块的容错策略可能是“记录一条”或“忽略”，只要求不崩溃即可
    Code.DisplayTextToForce(nil, '无效 force 不应导致崩溃')

    C.ClearTextMessages()
    check(ctx.game.text_messages_cleared == sim.now(), 'ClearTextMessages 应记录清屏时间')
    C.DisplayLoadDialog()
    check(ctx.game.load_dialog_requested == true, 'DisplayLoadDialog 应记录读取对话框请求')
end)

-----------------------------------------------------------------------------
-- 16) 电影滤镜（cinefilter）
-----------------------------------------------------------------------------
section('电影滤镜', function()
    C.SetCineFilterTexture('ui\\filter.blp')
    C.SetCineFilterBlendMode(1)
    C.SetCineFilterTexMapFlags(0)
    C.SetCineFilterDuration(4.0)
    C.SetCineFilterStartColor(0, 0, 0, 255)
    C.SetCineFilterEndColor(255, 255, 255, 0)
    C.SetCineFilterStartUV(0.0, 0.0, 1.0, 1.0)
    C.SetCineFilterEndUV(0.0, 0.0, 1.0, 1.0)
    check(C.IsCineFilterDisplayed() == false, 'CineFilter 默认不显示')
    C.DisplayCineFilter(true)
    check(C.IsCineFilterDisplayed() == true, 'DisplayCineFilter(true)')
    C.DisplayCineFilter(false)
    check(C.IsCineFilterDisplayed() == false, 'DisplayCineFilter(false)')
    C.ForceCinematicSubtitles(true)
    check(ctx.game.cinematic_subtitles == true, 'ForceCinematicSubtitles')
end)

-----------------------------------------------------------------------------
-- 17) 收尾核对：调用覆盖 / 通用层 / 错误 / 残余句柄
-----------------------------------------------------------------------------
local missing_calls = {}
for _, name in ipairs(REQUIRED) do
    local module_name = (UI.names_by_module or {})[name] or 'jass.common'
    local key = module_name .. '.' .. name
    if not ctx.api.call_counts[key] then
        missing_calls[#missing_calls + 1] = key
    end
end
sorted(missing_calls)
check(#missing_calls == 0, '以下实现没有被自测调用到: ' .. table.concat(missing_calls, ', '))

local required_set = {}
for _, name in ipairs(REQUIRED) do required_set[name] = true end
local stub_list = sim.stubs(true, 5000)
local ui_stubs = {}
for _, rec in ipairs(stub_list) do
    if required_set[rec.name] and (rec.module == 'jass.common' or rec.module == 'jass.code') then
        ui_stubs[#ui_stubs + 1] = rec.module .. '.' .. rec.name
    end
end
sorted(ui_stubs)
check(#ui_stubs == 0, '本模块函数仍然走了通用层: ' .. table.concat(ui_stubs, ', '))

check(#ctx.errors.list == 0, ('运行期不应有捕获错误，实际 %d 种'):format(#ctx.errors.list))

local snap = sim.snapshot()
local owned_types = {
    'dialog', 'button', 'quest', 'questitem', 'leaderboard', 'multiboard', 'multiboarditem',
    'texttag', 'effect', 'image', 'sound', 'lightning', 'ubersplat', 'weathereffect',
    'fogmodifier', 'timerdialog', 'force', 'timer', 'trigger', 'conditionfunc', 'filterfunc',
}
local leaked_ui = {}
for _, type_name in ipairs(owned_types) do
    local count = snap.types[type_name] or 0
    local initial = initial_types[type_name] or 0
    if count > initial then
        leaked_ui[#leaked_ui + 1] = type_name .. '×' .. (count - initial)
    end
end
check(#leaked_ui == 0, '测试结束后仍有未释放的 UI 句柄: ' .. table.concat(leaked_ui, ', '))

local _, stub_total = sim.stubs(true, 1)
print('---------------------------------------------')
print(('UI native 实现数: %d'):format(#REQUIRED))
print(('自测小节: %d'):format(sections))
print(('native 调用: %d（实现 %d / 通用层 %d）')
    :format(ctx.api.calls, ctx.api.impl_calls, ctx.api.stub_calls))
print(('未实现 native 种类: %d'):format(stub_total))
print(('测试失败项: %d'):format(failures))

if failures > 0 then
    error(('UI 自测失败：%d 项检查未通过'):format(failures), 0)
end
print('UI 自测全部通过')
