-- tests/manual/japi.lua — jass.japi 平台接口自测
--
-- 覆盖：
--   * md5 已知向量（空串 / abc / fox / 中文）
--   * 帧：创建、属性读写、坐标、父子/子控件、脚本回调保存、销毁（含子控件递归销毁）
--   * 简化帧：CreateSimpleFrame + 自动生成的 simpleBackdrop 子控件、查找、销毁
--   * 内建 UI 控件查找（SimpleFrameFindByName / SimpleFontStringFindByName / SimpleTextureFindByName）
--   * 鼠标 / 键盘 / 窗口 / 聊天状态（通过 ctx.japi.input 注入）
--   * 单位 / 技能 / 物品 / Buff 数据扩展（EX*），特效属性与绑定
--   * 装饰物 doodad 创建/查询/删除
--   * 同步 / 消息 / 剪贴板 / 平台默认值
--
-- 所有句柄在本脚本内销毁；帧生命周期用 sim.leakcheck 单独断言无泄漏。
-- 运行：bin\lua53.exe run.lua tests\manual\japi.lua --time 2 --verbose --stubs 40
local sim = require 'sim'
local jass = require 'jass.common'
local japi = require 'jass.japi'

local function check(cond, label)
    if not cond then
        error('断言失败: ' .. tostring(label), 2)
    end
end

local function check_near(actual, expected, label, eps)
    eps = eps or 1e-6
    if type(actual) ~= 'number' or math.abs(actual - expected) > eps then
        error(('断言失败: %s（期望 %s，实际 %s）'):format(tostring(label), tostring(expected), tostring(actual)), 2)
    end
end

local function assert_clean(report, label)
    local ok, err = pcall(sim.assert_no_leak, report)
    if not ok then
        error(('句柄泄漏: %s: %s'):format(tostring(label), tostring(err)), 2)
    end
end

-------------------------------------------------------------------------------
-- 预创建内建 UI 帧（避免它们落进后面 leakcheck 的窗口里被误判成泄漏）
-------------------------------------------------------------------------------
local gameui = japi.GetGameUI()
check(gameui ~= nil and gameui ~= 0, 'GetGameUI 应返回帧句柄')
check(japi.DzGetGameUI() == gameui, 'DzGetGameUI 与 GetGameUI 应返回同一控件')

-------------------------------------------------------------------------------
-- 1. md5
-------------------------------------------------------------------------------
check(japi.md5('') == 'd41d8cd98f00b204e9800998ecf8427e', 'md5 空串')
check(japi.md5('abc') == '900150983cd24fb0d6963f7d28e17f72', 'md5 abc')
check(japi.md5('The quick brown fox jumps over the lazy dog') == '9e107d9d372bb6826bd81d3542a419d6',
    'md5 fox')
local md5_cn = japi.md5('魔兽虚拟 Sim')
check(#md5_cn == 32 and md5_cn:match('^[0-9a-f]+$') ~= nil, 'md5 中文应为 32 位小写十六进制')
check(japi.md5('abc') == japi.md5('abc'), 'md5 应可重复')

-------------------------------------------------------------------------------
-- 2. 帧生命周期（用 leakcheck 断言块内无未销毁句柄）
-------------------------------------------------------------------------------
local frame_report = sim.leakcheck(function()
    local frame = japi.CreateFrame('FRAME', gameui, 0)
    check(frame ~= nil and frame ~= 0, 'CreateFrame')
    check(japi.FrameGetType(frame) == 'FRAME', 'FrameGetType')
    check(japi.FrameGetAlpha(frame) == 255, '默认 alpha')

    japi.FrameSetText(frame, '测试文本')
    check(japi.FrameGetText(frame) == '测试文本', 'SetText/GetText')
    japi.FrameSetTextColor(frame, 0xFF00FF00)
    check(japi.FrameGetTextColor(frame) == 0xFF00FF00, 'TextColor')
    japi.FrameSetAlpha(frame, 128)
    check(japi.FrameGetAlpha(frame) == 128, 'Alpha')

    japi.FrameSetSize(frame, 0.4, 0.1)
    check_near(japi.FrameGetWidth(frame), 0.4, 'GetWidth')
    check_near(japi.FrameGetHeight(frame), 0.1, 'GetHeight')
    japi.FrameSetScale(frame, 2.0)
    check_near(japi.DzFrameGetRealWidth(frame), 0.8, 'RealWidth')

    japi.FrameSetPoint(frame, 0, gameui, 4, 0.1, -0.1)
    local state = sim.ctx.handle:rec_of(frame).state
    check(#state.points == 1, 'FrameSetPoint 应记录锚点')
    check_near(state.points[1].x, 0.1, '锚点 x')
    japi.FrameSetAbsolutePoint(frame, 0, 0.2, 0.3)
    check(#state.points == 2, 'FrameSetAbsolutePoint 应追加锚点')
    japi.FrameClearAllPoints(frame)
    check(#state.points == 0, 'FrameClearAllPoints')

    japi.FrameSetEnable(frame, false)
    check(japi.FrameGetEnable(frame) == false, 'Enable')
    japi.FrameShow(frame, true)
    check(japi.FrameIsShow(frame) == true, 'Show')
    check(japi.DzFrameIsVisible(frame) == true, 'DzFrameIsVisible')

    japi.FrameSetTexture(frame, 'ui\\test.blp', 0)
    japi.FrameSetTextSizeLimit(frame, 64)
    check(japi.DzFrameGetTextSizeLimit(frame) == 64, 'TextSizeLimit')

    -- 脚本回调：只保存，不能在没有事件时主动调用
    local called = false
    japi.RegisterFrameEvent(frame)
    japi.DzFrameSetScript(frame, 1, 'FrameEventCallBack', true)
    japi.DzFrameSetScriptByCode(frame, 2, function() called = true end, true)
    local scripts = sim.ctx.handle:rec_of(frame).state.scripts
    check(scripts[1] ~= nil and scripts[1].func == 'FrameEventCallBack', 'DzFrameSetScript 应保存回调名')
    check(type(scripts[2]) == 'table' and type(scripts[2].code) == 'function', 'DzFrameSetScriptByCode 应保存函数')
    check(called == false, '没有事件时不应主动调用脚本回调')

    -- 父子关系与自动子控件（BUTTON 会带 3 个 BACKDROP 子控件）
    local child = japi.CreateFrameByTagName('BUTTON', '测试按钮', frame, 'button.fdf', 7)
    check(child ~= nil and child ~= 0, 'CreateFrameByTagName')
    check(japi.FrameGetParent(child) == frame, 'FrameGetParent')
    check(japi.DzFrameGetChildrenCount(frame) == 1, '子控件数量')
    check(japi.FrameGetChilds(frame, 0) == child, 'FrameGetChilds 枚举首个')
    check(japi.FrameGetChilds(frame, child) == 0, 'FrameGetChilds 枚举结束')
    local button_children = japi.DzFrameGetChildrenCount(child)
    check(button_children == 3, 'BUTTON 应自动生成 3 个子控件，实际 ' .. tostring(button_children))
    local first = japi.DzFrameGetChild(child, 0)
    check(first ~= 0, 'DzFrameGetChild')
    check(japi.FrameGetType(first) == 'BACKDROP', 'BUTTON 子控件类型')
    japi.FrameSetText(first, '子控件')
    check(japi.FrameGetText(first) == '子控件', '子控件文本')

    -- 销毁父帧应递归销毁子帧
    japi.DestroyFrame(frame)
    check(sim.ctx.handle:is_valid(frame) == false, 'DestroyFrame 后句柄应失效')
    check(sim.ctx.handle:is_valid(child) == false, '父帧销毁应连带子帧')
    check(sim.ctx.handle:is_valid(first) == false, '父帧销毁应连带孙子帧')
end)
assert_clean(frame_report, '帧生命周期')

-------------------------------------------------------------------------------
-- 3. 简化帧（CreateSimpleFrame + 自动 simpleBackdrop 子控件）
-------------------------------------------------------------------------------
local simple_report = sim.leakcheck(function()
    local sf = japi.CreateSimpleFrame('simpleClass(9001)', gameui, 9001)
    check(sf ~= nil and sf ~= 0, 'CreateSimpleFrame')
    check(japi.FrameGetType(sf) == 'SIMPLEFRAME', '简化帧类型')
    local backdrop = japi.FrameFindByName('simpleBackdrop(9001)', 9001)
    check(backdrop ~= nil and backdrop ~= 0, '简化帧应自动生成 simpleBackdrop')
    check(japi.FrameGetType(backdrop) == 'BACKDROP', 'simpleBackdrop 类型')
    japi.DzSimpleFrameShow(sf, true)
    check(japi.FrameIsShow(sf) == true, 'DzSimpleFrameShow')
    japi.FrameSetTexture(backdrop, 'ui\\simple.blp', 0)
    japi.DestroySimpleFrame(sf)
    check(sim.ctx.handle:is_valid(sf) == false, 'DestroySimpleFrame 后句柄应失效')
    check(sim.ctx.handle:is_valid(backdrop) == false, 'simpleBackdrop 应随简化帧销毁')
end)
assert_clean(simple_report, '简化帧')

-------------------------------------------------------------------------------
-- 4. 内建 UI 控件查找
-------------------------------------------------------------------------------
local builtin_simple = japi.SimpleFrameFindByName('SimpleInfoPanelIconHero', 6)
local builtin_simple2 = japi.SimpleFrameFindByName('SimpleInfoPanelUnitDetail', 0)
local builtin_font = japi.SimpleFontStringFindByName('ResourceBarGoldText', 0)
local builtin_texture = japi.SimpleTextureFindByName('InfoPanelIconBackdrop', 0)
check(builtin_simple ~= 0, 'SimpleInfoPanelIconHero')
check(builtin_simple2 ~= 0, 'SimpleInfoPanelUnitDetail')
check(builtin_font ~= 0, 'ResourceBarGoldText')
check(builtin_texture ~= 0, 'InfoPanelIconBackdrop')
check(japi.SimpleFrameFindByName('SimpleReplayPanel', 0) == 0, 'SimpleReplayPanel 不应存在（非回放模式）')
check(japi.FrameFindByName('不存在的控件', 0) == 0, 'FrameFindByName 未知名字应返回 0')

-------------------------------------------------------------------------------
-- 5. 鼠标 / 键盘 / 窗口 / 聊天状态
-------------------------------------------------------------------------------
local input = sim.ctx.japi.input
input.mouse_x, input.mouse_y = 321, 123
check(japi.DzGetMouseX() == 321, 'DzGetMouseX 读取注入值')
check(japi.DzGetMouseY() == 123, 'DzGetMouseY 读取注入值')
check_near(japi.GetMouseX(), 321.0, 'GetMouseX')
japi.DzSetMousePos(55, 66)
check(japi.DzGetMouseX() == 55 and japi.DzGetMouseY() == 66, 'DzSetMousePos')

input.terrain_x, input.terrain_y, input.terrain_z = 1000.0, -2000.0, 16.0
check_near(japi.DzGetMouseTerrainX(), 1000.0, 'DzGetMouseTerrainX')
check_near(japi.DzGetMouseTerrainY(), -2000.0, 'DzGetMouseTerrainY')
check_near(japi.DzGetMouseTerrainZ(), 16.0, 'DzGetMouseTerrainZ')

check(japi.DzIsMouseOverUI() == false, 'DzIsMouseOverUI 默认 false')
input.over_ui = true
check(japi.DzIsMouseOverUI() == true, 'DzIsMouseOverUI 注入 true')

check(japi.DzIsWindowActive() == true, 'DzIsWindowActive 默认 true')
check(japi.IsWindowActive() == true, 'IsWindowActive')
check(japi.GetWindowWidth() == 1920 and japi.GetWindowHeight() == 1080, '默认窗口尺寸')
japi.DzChangeWindowSize(1280, 720)
check(japi.DzGetWindowWidth() == 1280 and japi.DzGetWindowHeight() == 720, 'DzChangeWindowSize')
japi.SetWindowSize(1600, 900)
check(japi.GetWindowWidth() == 1600 and japi.GetWindowHeight() == 900, 'SetWindowSize')
check(japi.DzGetClientWidth() == 1920, 'DzGetClientWidth')

check(japi.GetKeyState(65) == false, '按键默认抬起')
japi.SetKeyboard(65, true)
check(japi.GetKeyState(65) == true, 'SetKeyboard/GetKeyState')
check(japi.DzIsKeyDown(65) == true, 'DzIsKeyDown')
japi.SetKeyboard(65, false)
check(japi.DzIsKeyDown(65) == false, 'SetKeyboard 抬起')

input.wheel = 3
check_near(japi.GetWheelDelta(), 3.0, 'GetWheelDelta')
check(japi.DzGetWheelDelta() == 3, 'DzGetWheelDelta')

check(japi.GetChatState() == false, 'GetChatState 默认 false')
input.chat_open = true
check(japi.DzIsChatBoxOpen() == true, 'DzIsChatBoxOpen')
input.chat_open = false

check(japi.GetTriggerKey() == 0, 'GetTriggerKey 默认 0')
check(japi.DzGetTriggerKeyPlayer() == nil, 'DzGetTriggerKeyPlayer 默认 nil')
check(japi.GetTriggerKey() == 0, 'GetTriggerKey 重复读取')

-- 鼠标悬停控件 / 鼠标下的单位
local focus_frame = japi.CreateFrame('FRAME', gameui, 0)
input.focus_frame = focus_frame
check(japi.GetMouseFocus() == focus_frame, 'GetMouseFocus')
check(japi.DzGetMouseFocus() == focus_frame, 'DzGetMouseFocus')
japi.DestroyFrame(focus_frame)
input.focus_frame = 0
check(japi.GetMouseFocus() == 0, 'GetMouseFocus 清除后为 0')

-------------------------------------------------------------------------------
-- 6. 单位 / 技能 / 数据扩展
-------------------------------------------------------------------------------
local unit_type = 0x68706572 -- 'hper'（测试用任意 FourCC）
japi.EXSetUnitArrayString(unit_type, 10, 0, '测试单位')
check(japi.EXGetUnitArrayString(unit_type, 10, 0) == '测试单位', 'EXSet/GetUnitArrayString')
japi.EXSetUnitInteger(unit_type, 10, 1)
check(japi.EXGetUnitInteger(unit_type, 10) == 1, 'EXSet/GetUnitInteger')
japi.EXSetUnitReal(unit_type, 5, 1.25)
check_near(japi.EXGetUnitReal(unit_type, 5), 1.25, 'EXSet/GetUnitReal')
japi.EXSetUnitString(unit_type, 7, 'abc')
check(japi.EXGetUnitString(unit_type, 7) == 'abc', 'EXSet/GetUnitString')

local unit = sim.ctx:create_unit(sim.ctx:player(0), unit_type, 1000.0, 1000.0, 270.0)
check(unit ~= nil, '创建测试单位')
local unit_state = sim.ctx.handle:rec_of(unit).state

japi.SetUnitState(unit, 1, 800.0)
check_near(japi.GetUnitState(unit, 1), 800.0, 'Set/GetUnitState 最大生命')
japi.SetUnitState(unit, 0, 500.0)
check_near(japi.GetUnitState(unit, 0), 500.0, 'Set/GetUnitState 生命')
check_near(unit_state.hp, 500.0, 'SetUnitState 应同步单位状态')
check_near(unit_state.max_hp, 800.0, 'SetUnitState 最大生命应同步')
japi.EXPauseUnit(unit, true)
check(unit_state.paused == true, 'EXPauseUnit')
japi.EXSetUnitFacing(unit, 90.0)
check_near(unit_state.facing, 90.0, 'EXSetUnitFacing')
japi.SetUnitName(unit, '测试单位名字')
check(unit_state.name == '测试单位名字', 'SetUnitName')
japi.SetUnitModel(unit, 'war3mapImported\\test.mdx')
check(japi.GetModelFile(unit) == 'war3mapImported\\test.mdx', 'SetUnitModel/GetModelFile')
check(japi.ChangeModel(unit, 'war3mapImported\\test2.mdx', true) == true, 'ChangeModel')
check(japi.GetModelFile(unit) == 'war3mapImported\\test2.mdx', 'ChangeModel 后读回')
japi.SetUnitAttackSpeed(unit, 1.75)
japi.SetUnitCollisionSize(unit, 32.0)
check(japi.GetUnitAddress(unit) == 0, 'GetUnitAddress 默认 0')
check(japi.TestBlinkPlace(unit, nil) == true, 'TestBlinkPlace')

-- 技能：EXGetUnitAbility 惰性创建技能句柄，数据 Set 后 Get 可读回
local ability_id = 0x41626572 -- 'Aber'
local ability = japi.EXGetUnitAbility(unit, ability_id)
check(ability ~= nil and ability ~= 0, 'EXGetUnitAbility')
check(japi.EXGetAbilityId(ability) == ability_id, 'EXGetAbilityId')
check(japi.UnitHasAbility(unit, ability_id) == true, 'UnitHasAbility')
japi.EXSetAbilityDataReal(ability, 1, 102, 1.5)
check_near(japi.EXGetAbilityDataReal(ability, 1, 102), 1.5, 'EXSet/GetAbilityDataReal')
japi.EXSetAbilityDataInteger(ability, 1, 103, 7)
check(japi.EXGetAbilityDataInteger(ability, 1, 103) == 7, 'EXSet/GetAbilityDataInteger')
japi.EXSetAbilityDataString(ability, 1, 104, '技能提示')
check(japi.EXGetAbilityDataString(ability, 1, 104) == '技能提示', 'EXSet/GetAbilityDataString')
japi.EXSetAbilityState(ability, 0, 2.5)
check_near(japi.EXGetAbilityState(ability, 0), 2.5, 'EXSet/GetAbilityState')
japi.SetUnitAbilityCool(unit, ability_id, 3.0, 5.0)
check_near(japi.GetUnitAbilityCool(unit, ability_id), 3.0, 'Set/GetUnitAbilityCool')
check_near(japi.GetUnitAbilityMaxCool(unit, ability_id), 5.0, 'GetUnitAbilityMaxCool')
check(japi.SetUnitAbilityButtonShow(unit, ability_id, false) == true, 'SetUnitAbilityButtonShow')
check(japi.GetUnitSpellAbility(unit, ability_id) ~= nil, 'GetUnitSpellAbility')

-- 技能“按类型 id”的数据
local ability_type = 0x41626572
japi.EXSetAbilityString(ability_type, 1, 200, '按类型的数据')
check(japi.EXGetAbilityString(ability_type, 1, 200) == '按类型的数据', 'EXSet/GetAbilityString')

-- 物品 / Buff 数据
japi.EXSetItemDataString(0x49303031, 5, '物品名字')
check(japi.EXGetItemDataString(0x49303031, 5) == '物品名字', 'EXSet/GetItemDataString')
japi.EXSetBuffDataString(0x42303031, 2, 'buff 数据')
check(japi.EXGetBuffDataString(0x42303031, 2) == 'buff 数据', 'EXSet/GetBuffDataString')

-- 特效扩展属性（特效句柄由 common.j 创建；这里直接建一个 effect 句柄做属性测试）
local effect = sim.ctx.handle:create('effect', {})
japi.EXSetEffectVisible(effect, true)
japi.EXSetEffectSize(effect, 2.0)
japi.EXSetEffectColor(effect, 0xFF00FF00)
check_near(japi.EXGetEffectSize(effect), 2.0, 'EXSet/GetEffectSize')
check(japi.EXGetEffectColor(effect) == 0xFF00FF00, 'EXSet/GetEffectColor')
japi.EXEffectMatReset(effect)
japi.EXEffectMatScale(effect, 2.0, 2.0, 2.0)
japi.EXEffectMatRotateZ(effect, 45.0)
japi.BindEffect(unit, 'overhead', effect)
japi.UnBindEffect(effect)
check(japi.EXPlayEffectAnimation(effect, 'birth', '') == 0, 'EXPlayEffectAnimation')
sim.ctx.handle:destroy(effect, '测试清理')

-- 鼠标下的单位
input.terrain_x, input.terrain_y, input.terrain_z = 1000.0, 1000.0, 0.0
check(japi.DzGetUnitUnderMouse() == unit, 'DzGetUnitUnderMouse 命中近处单位')
check(japi.GetTargetObject() == unit, 'GetTargetObject 同 DzGetUnitUnderMouse')

-- 平台扩展：地图脚本常用 register_japi 声明标准 j 文件里没有的平台接口
register_japi [[
native UnitAlive takes unit whichUnit returns boolean
native GetTriggerEvent takes nothing returns integer
]]
check(japi.UnitAlive(unit) == true, 'UnitAlive 存活单位')
check(japi.GetTriggerEvent() == 0, 'GetTriggerEvent 默认 0')

-- 清理单位与技能句柄
sim.ctx.handle:destroy(ability, '测试清理')
sim.ctx.handle:destroy(unit, '测试清理')
check(sim.ctx.handle:is_valid(unit) == false, '单位清理')

-------------------------------------------------------------------------------
-- 7. 装饰物 doodad
-------------------------------------------------------------------------------
local doodad_report = sim.leakcheck(function()
    local doodad = japi.CreateDoodad(0x4C743030, 0, 100.0, 200.0, 0.0, 90.0, 1.5)
    check(doodad ~= nil and doodad ~= 0, 'CreateDoodad')
    check_near(japi.DzDoodadGetX(doodad), 100.0, 'DzDoodadGetX')
    check_near(japi.GetDoodadY(doodad), 200.0, 'GetDoodadY')
    check(japi.GetDoodadTypeId(doodad) == 0x4C743030, 'GetDoodadTypeId')
    japi.DzDoodadSetPosition(doodad, 1.0, 2.0, 3.0)
    check_near(japi.GetDoodadX(doodad), 1.0, 'SetDoodadPosition 后读回 X')
    check_near(japi.GetDoodadZ(doodad), 3.0, 'SetDoodadPosition 后读回 Z')
    japi.SetDoodadVisible(doodad, false)
    local anim_index = japi.SetDoodadAnimation(doodad, 'birth', false)
    check(anim_index >= 0, 'SetDoodadAnimation')
    check(japi.GetDoodadAnimationCount(doodad) >= 1, '动画数量')
    japi.DzDoodadRemove(doodad)
    check(sim.ctx.handle:is_valid(doodad) == false, 'DzDoodadRemove 后句柄失效')
end)
assert_clean(doodad_report, '装饰物')

-------------------------------------------------------------------------------
-- 8. 同步 / 消息 / 剪贴板 / 平台数据
-------------------------------------------------------------------------------
japi.DzSyncData('test-prefix', 'payload')
local sync = sim.ctx.japi.sync
check(#sync.entries >= 1, 'DzSyncData 应记录同步数据')
check(sync.entries[#sync.entries].data == 'payload', '同步数据内容')
check(japi.DzGetTriggerSyncData() == '', 'DzGetTriggerSyncData 默认空串')
check(japi.DzGetTriggerSyncPrefix() == '', 'DzGetTriggerSyncPrefix 默认空串')
japi.DzTriggerRegisterSyncData(nil, 'test-prefix', true)
check(#sync.registrations >= 1, 'DzTriggerRegisterSyncData 记录注册')

japi.EXDisplayChat(sim.ctx:player(0), 0, '测试聊天')
check(#sim.ctx.messages >= 1, 'EXDisplayChat 应产生消息')
japi.SendMessage(0, 0, '测试消息')
japi.SendCustomMessage('自定义消息')
check(#(sim.ctx.japi.custom_messages or {}) == 1, 'SendCustomMessage 记录')
japi.set_copy_str('剪贴板内容')
check(japi.get_copy_str() == '剪贴板内容', 'set_copy_str/get_copy_str')

-- GetMisc*：默认 0/false/''，宿主可写 ctx.japi.misc 注入
check(japi.GetMiscInteger('Misc', 'MaxHeroLevel', 0) == 0, 'GetMiscInteger 默认 0')
check(japi.GetMiscReal('Misc', 'DefenseArmor', 0) == 0.0, 'GetMiscReal 默认 0')
check(japi.GetMiscBoolean('Misc', 'Flag', 0) == false, 'GetMiscBoolean 默认 false')
check(japi.GetMiscString('Misc', 'Text', 0) == '', 'GetMiscString 默认空串')
check(japi.GetMiscNumValues('Misc', 'Unknown') == 0, 'GetMiscNumValues 默认 0')
sim.ctx.japi.misc.Misc = { MaxHeroLevel = 10, HeroFactorXP = { 100, 200, 300 } }
check(japi.GetMiscInteger('Misc', 'MaxHeroLevel', 0) == 10, 'GetMiscInteger 注入值')
check(japi.GetMiscNumValues('Misc', 'HeroFactorXP') == 3, 'GetMiscNumValues 注入值')
check(japi.GetMiscInteger('Misc', 'HeroFactorXP', 1) == 200, 'GetMiscInteger 数组下标')

-- RequestExtra*：默认值与注入
check(japi.RequestExtraIntegerData(9999, sim.ctx:player(0), 'a', 'b', false, 0, 0, 0) == 0,
    'RequestExtraIntegerData 默认 0')
sim.ctx.japi.extra[9999] = 42
check(japi.RequestExtraIntegerData(9999, sim.ctx:player(0), 'a', 'b', false, 0, 0, 0) == 42,
    'RequestExtraIntegerData 注入值')

-- 平台环境查询
check(#japi.GetPluginVersion() > 0, 'GetPluginVersion')
check(japi.GetGameVersion() > 0, 'GetGameVersion')
check(#japi.GetMapName() > 0, 'GetMapName')
check(japi.GetFps() > 0, 'GetFps')
check(japi.DzGetFPS() > 0, 'DzGetFPS')
check(#japi.DzGetLocale() > 0, 'DzGetLocale')
check(japi.EXGetPlayerRealName(sim.ctx:player(0)) ~= '', 'EXGetPlayerRealName')
check(japi.EXNetGetTime() == '0', 'EXNetGetTime')
check(japi.EXNetBit32And(0xF0, 0x0F) == 0, 'EXNetBit32And')
check(japi.EXNetUseItem(sim.ctx:player(0), 'item', 1) == false, 'EXNetUseItem 默认 false')
check(japi.GetStoreTarget(nil, nil) == nil, 'GetStoreTarget 默认 nil')
check(japi.GetRealSelectUnit() == nil, 'GetRealSelectUnit 默认 nil')

-- 平台服务器接口（DzAPI_Map_*）：地图脚本用 register_japi 声明，本地返回安全默认值
register_japi [[
native DzAPI_Map_IsRPGLadder takes nothing returns boolean
native DzAPI_Map_GetServerValue takes player whichPlayer, string key returns string
]]
check(japi.DzAPI_Map_IsRPGLadder() == false, 'DzAPI_Map_IsRPGLadder 默认 false')
check(japi.DzAPI_Map_GetServerValue(sim.ctx:player(0), 'key') == '', 'DzAPI_Map_GetServerValue 默认空串')

-- 触发器注册委托给 jass.common（jass.japi 里的同名平台接口）
local trigger = jass.CreateTrigger()
local registration = japi.TriggerRegisterPlayerUnitEvent(trigger, sim.ctx:player(0), 20, nil)
check(registration ~= nil, 'japi.TriggerRegisterPlayerUnitEvent 应委托 common 注册')
japi.TriggerRemoveEvent(trigger, registration)
jass.DestroyTrigger(trigger)

-------------------------------------------------------------------------------
-- 9. 收尾：销毁测试期间创建的内建 UI 占位控件（常驻缓存），避免遗留句柄
-------------------------------------------------------------------------------
japi.DestroyFrame(builtin_simple)
japi.DestroyFrame(builtin_simple2)
japi.DestroyFrame(builtin_font)
japi.DestroyFrame(builtin_texture)
japi.DestroyFrame(gameui)
check(sim.ctx.handle:is_valid(gameui) == false, 'GameUI 占位帧清理')

-------------------------------------------------------------------------------
-- 10. 收尾检查：测试调用过的 japi 函数不能落到“未实现 native”
-------------------------------------------------------------------------------
local stubs = sim.stubs(true, 500)
for _, rec in ipairs(stubs) do
    check(rec.module ~= 'jass.japi', '调用了未实现的 japi native: ' .. tostring(rec.name))
end

io.write('[japi 自测] 全部通过\n')
io.write(('[japi 自测] 帧/简化帧/doodad 泄漏检查通过；jass.japi 未实现调用数 0\n'))
