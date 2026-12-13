-- tests/manual/bj.lua — jass.code（Blizzard.j）常用函数自测
--
-- 运行（项目根目录）：
--   bin\lua53.exe run.lua tests\manual\bj.lua --time 2 --verbose --stubs 40
--
-- 目标：脚本调用到的 jass.code 函数全部走实现（不落到通用层）；脚本里创建的
-- 瞬时句柄（点/矩形/组/force/触发器/计时器/任务/特效/文字标签等）全部销毁；
-- 结束时 0 错误 0 泄漏。
local sim = require 'sim'
local ctx = sim.ctx

-- ===========================================================================
-- 断言工具
-- ===========================================================================
local checks = 0

local function fail(what, detail)
    error(string.format('断言失败: %s%s', what, detail and ('（' .. detail .. '）') or ''), 3)
end

local function check(cond, what)
    checks = checks + 1
    if not cond then fail(what) end
end

local function eq(actual, expected, what)
    checks = checks + 1
    if actual ~= expected then
        fail(what, string.format('期望 %s，实际 %s', tostring(expected), tostring(actual)))
    end
end

local function near(actual, expected, eps, what)
    checks = checks + 1
    if type(actual) ~= 'number' or math.abs(actual - expected) > eps then
        fail(what, string.format('期望 ≈%.3f，实际 %s', expected, tostring(actual)))
    end
end

local function positive(value, what)
    checks = checks + 1
    if type(value) ~= 'number' or value <= 0 then
        fail(what, '期望正数，实际 ' .. tostring(value))
    end
end

-- ===========================================================================
-- 句柄清理工具
-- ===========================================================================
local function drop_location(loc)
    if loc ~= nil then jass.RemoveLocation(loc) end
end

local function drop_rect(rect)
    if rect ~= nil then jass.RemoveRect(rect) end
end

local function drop_group(group)
    if group ~= nil then jass.DestroyGroup(group) end
end

local function drop_force(force)
    if force ~= nil then jass.DestroyForce(force) end
end

--- 没有对应 Destroy native 的句柄（游戏缓存等）用注册表直接销毁
local function drop_handle(handle)
    if handle == nil then return end
    local rec = ctx.handle:rec_of(handle)
    if rec and not rec.destroyed then
        ctx.handle:destroy(handle, '测试清理')
    end
end

local function group_to_list(group)
    local list = {}
    ForGroup(group, function()
        local unit = GetEnumUnit()
        if unit ~= nil then list[#list + 1] = unit end
    end)
    return list
end

-- ===========================================================================
-- 基础环境：注册单位类型
-- ===========================================================================
print('=== jass.code（Blizzard.j）自测开始 ===')

local FOOTMAN = fourCC('hfoo')   -- 步兵：100 血 / 50 蓝
local KNIGHT = fourCC('hkni')    -- 骑士：200 血
local HERO_ID = fourCC('H000')   -- 英雄：500 血
local GOLD_MINE = fourCC('ngol')
sim.register_unit_type(FOOTMAN, {
    hp = 100.0, max_hp = 100.0, mana = 50.0, max_mana = 50.0, name = '步兵', move_speed = 270.0,
})
sim.register_unit_type(KNIGHT, {
    hp = 200.0, max_hp = 200.0, mana = 0.0, max_mana = 0.0, name = '骑士', move_speed = 270.0,
})
sim.register_unit_type(HERO_ID, {
    hp = 500.0, max_hp = 500.0, mana = 100.0, max_mana = 100.0, hero = true, name = '英雄',
    move_speed = 320.0,
})
sim.register_unit_type(GOLD_MINE, {
    hp = 100000.0, max_hp = 100000.0, name = '金矿', move_speed = 0.0,
})

local p0 = Player(0)
local p1 = Player(1)

-- 常用的测试用点（最后统一删除）
local spawn_loc = Location(0.0, 0.0)
local units_loc = Location(500.0, 500.0)

-- ===========================================================================
-- 一、调试 / 显示
-- ===========================================================================
local message_count = #sim.messages()
BJDebugMsg('bj 自测：BJDebugMsg')
check(#sim.messages() > message_count, 'BJDebugMsg 产生消息')

local force0 = GetForceOfPlayer(p0)
message_count = #sim.messages()
DisplayTextToForce(force0, 'bj 自测：DisplayTextToForce')
check(#sim.messages() > message_count, 'DisplayTextToForce 产生消息')
message_count = #sim.messages()
DisplayTimedTextToForce(force0, 2.0, 'bj 自测：DisplayTimedTextToForce')
check(#sim.messages() > message_count, 'DisplayTimedTextToForce 产生消息')
ClearTextMessagesBJ(force0)
DestroyForce(force0)
DoNothing()
CommentString('注释不产生任何行为')
print('[ok] 调试 / 显示函数')

-- ===========================================================================
-- 二、数学 / 数值
-- ===========================================================================
eq(RMaxBJ(1.5, 2.5), 2.5, 'RMaxBJ')
eq(RMinBJ(1.5, 2.5), 1.5, 'RMinBJ')
eq(RAbsBJ(-3.25), 3.25, 'RAbsBJ')
eq(RSignBJ(0.0), 1.0, 'RSignBJ 零按正数处理')
eq(RSignBJ(-2.0), -1.0, 'RSignBJ 负数')
eq(IMaxBJ(3, 9), 9, 'IMaxBJ')
eq(IMinBJ(3, 9), 3, 'IMinBJ')
eq(IAbsBJ(-7), 7, 'IAbsBJ')
eq(ISignBJ(0), 1, 'ISignBJ 零按正数处理')
eq(ISignBJ(-5), -1, 'ISignBJ 负数')
eq(ModuloInteger(7, 3), 1, 'ModuloInteger')
eq(ModuloInteger(-7, 3), 2, 'ModuloInteger 负数结果非负')
eq(ModuloInteger(5, 0), 0, 'ModuloInteger 除零返回 0')
near(ModuloReal(7.5, 2.0), 1.5, 1e-6, 'ModuloReal')
near(ModuloReal(-1.0, 3.0), 2.0, 1e-6, 'ModuloReal 负数结果非负')
near(SinBJ(90.0), 1.0, 1e-4, 'SinBJ 角度制')
near(CosBJ(180.0), -1.0, 1e-4, 'CosBJ 角度制')
near(TanBJ(45.0), 1.0, 1e-4, 'TanBJ 角度制')
near(AsinBJ(1.0), 90.0, 1e-3, 'AsinBJ 返回角度')
near(AcosBJ(0.0), 90.0, 1e-3, 'AcosBJ 返回角度')
near(AtanBJ(1.0), 45.0, 1e-3, 'AtanBJ 返回角度')
near(Atan2BJ(1.0, 1.0), 45.0, 1e-3, 'Atan2BJ')
eq(PercentToInt(50.0, 100), 50, 'PercentToInt')
eq(PercentToInt(150.0, 100), 100, 'PercentToInt 上限截断')
eq(PercentTo255(100.0), 255, 'PercentTo255')
eq(IntegerTertiaryOp(true, 1, 2), 1, 'IntegerTertiaryOp true')
eq(IntegerTertiaryOp(false, 1, 2), 2, 'IntegerTertiaryOp false')
eq(GetBooleanAnd(true, false), false, 'GetBooleanAnd')
eq(GetBooleanOr(false, true), true, 'GetBooleanOr')
local direction = GetRandomDirectionDeg()
check(direction >= 0.0 and direction <= 360.0, 'GetRandomDirectionDeg 范围')
local percentage = GetRandomPercentageBJ()
check(percentage >= 0.0 and percentage <= 100.0, 'GetRandomPercentageBJ 范围')
eq(GetFadeFromSeconds(0.0), 10000, 'GetFadeFromSeconds 除零')
eq(GetFadeFromSeconds(4.0), 32, 'GetFadeFromSeconds')
eq(GetFadeFromSecondsAsReal(0.0), 10000.0, 'GetFadeFromSecondsAsReal 除零')
near(TextTagSize2Height(10.0), 0.023, 1e-9, 'TextTagSize2Height')
near(TextTagSpeed2Velocity(128.0), 0.071, 1e-9, 'TextTagSpeed2Velocity')
print('[ok] 数学 / 数值函数')

-- ===========================================================================
-- 三、点 / 矩形 / 出生点
-- ===========================================================================
local loc_a = Location(100.0, 200.0)
local loc_b = Location(400.0, 600.0)
near(DistanceBetweenPoints(loc_a, loc_b), 500.0, 1e-6, 'DistanceBetweenPoints')
near(AngleBetweenPoints(loc_a, loc_b), math.deg(math.atan(400.0, 300.0)), 1e-6, 'AngleBetweenPoints')

local offset = OffsetLocation(loc_a, 10.0, -20.0)
eq(GetLocationX(offset), 110.0, 'OffsetLocation X')
eq(GetLocationY(offset), 180.0, 'OffsetLocation Y')
drop_location(offset)

local polar = PolarProjectionBJ(loc_a, 100.0, 90.0)
near(GetLocationX(polar), 100.0, 1e-3, 'PolarProjectionBJ X')
near(GetLocationY(polar), 300.0, 1e-3, 'PolarProjectionBJ Y')
drop_location(polar)

local rect = Rect(-100.0, -100.0, 100.0, 100.0)
local rect_center = GetRectCenter(rect)
eq(GetLocationX(rect_center), 0.0, 'GetRectCenter X')
eq(GetLocationY(rect_center), 0.0, 'GetRectCenter Y')
drop_location(rect_center)

near(GetRectWidthBJ(rect), 200.0, 1e-6, 'GetRectWidthBJ')
near(GetRectHeightBJ(rect), 200.0, 1e-6, 'GetRectHeightBJ')

local offset_rect = OffsetRectBJ(rect, 50.0, 20.0)
eq(GetRectMinX(offset_rect), -50.0, 'OffsetRectBJ minX')
eq(GetRectMinY(offset_rect), -80.0, 'OffsetRectBJ minY')
drop_rect(offset_rect)

local circle_rect = GetRectFromCircleBJ(loc_a, 50.0)
eq(GetRectMinX(circle_rect), 50.0, 'GetRectFromCircleBJ minX')
eq(GetRectMaxX(circle_rect), 150.0, 'GetRectFromCircleBJ maxX')
drop_rect(circle_rect)

local center_size_rect = RectFromCenterSizeBJ(loc_a, 200.0, 100.0)
eq(GetRectMinX(center_size_rect), 0.0, 'RectFromCenterSizeBJ minX')
eq(GetRectMaxY(center_size_rect), 250.0, 'RectFromCenterSizeBJ maxY')
drop_rect(center_size_rect)

check(RectContainsCoords(rect, 0.0, 0.0), 'RectContainsCoords 内部')
check(not RectContainsCoords(rect, 500.0, 0.0), 'RectContainsCoords 外部')
local inside_loc_a = Location(50.0, 50.0)
check(RectContainsLoc(rect, inside_loc_a), 'RectContainsLoc 内部')
drop_location(inside_loc_a)
check(not RectContainsLoc(rect, loc_b), 'RectContainsLoc 外部')

local random_loc = GetRandomLocInRect(rect)
check(RectContainsLoc(rect, random_loc), 'GetRandomLocInRect 落在矩形内')
drop_location(random_loc)

local loc_a_same = Location(100.0, 200.0)
check(CompareLocationsBJ(loc_a, loc_a_same), 'CompareLocationsBJ 同坐标')
drop_location(loc_a_same)
local rect_same = Rect(-100.0, -100.0, 100.0, 100.0)
check(CompareRectsBJ(rect, rect_same), 'CompareRectsBJ 同坐标')
drop_rect(rect_same)

-- 出生点（本地没有地图出生点数据，用 4x4 网格近似）
local start_x = GetPlayerStartLocationX(p0)
local start_y = GetPlayerStartLocationY(p0)
check(type(start_x) == 'number' and type(start_y) == 'number', 'GetPlayerStartLocationX/Y 返回数字')
local start_loc = GetPlayerStartLocationLoc(p0)
near(GetLocationX(start_loc), start_x, 1e-6, 'GetPlayerStartLocationLoc 与 X 一致')
near(GetLocationY(start_loc), start_y, 1e-6, 'GetPlayerStartLocationLoc 与 Y 一致')
drop_location(start_loc)

local playable_rect = GetPlayableMapRect()
check(playable_rect ~= nil and GetRectMaxX(playable_rect) > GetRectMinX(playable_rect), 'GetPlayableMapRect')
local camera_bounds_rect = GetCameraBoundsMapRect()
check(camera_bounds_rect ~= nil, 'GetCameraBoundsMapRect')
local current_bounds = GetCurrentCameraBoundsMapRectBJ()
check(current_bounds ~= nil, 'GetCurrentCameraBoundsMapRectBJ')
drop_rect(current_bounds)
local entire_rect = GetEntireMapRect()
check(entire_rect ~= nil, 'GetEntireMapRect')
drop_rect(entire_rect)

drop_location(loc_b)
drop_location(loc_a)
drop_rect(rect)
print('[ok] 点 / 矩形 / 出生点函数')

-- ===========================================================================
-- 四、玩家 / 玩家组 / 联盟
-- ===========================================================================
eq(GetConvertedPlayerId(p0), 1, 'GetConvertedPlayerId')
eq(GetHandleId(ConvertedPlayer(1)), GetHandleId(p0), 'ConvertedPlayer(1) == Player(0)')

-- 玩家状态
SetPlayerStateBJ(p0, PLAYER_STATE_RESOURCE_GOLD, 1000)
eq(GetPlayerState(p0, PLAYER_STATE_RESOURCE_GOLD), 1000, 'SetPlayerStateBJ 金币')
local gathered_before = GetPlayerState(p0, PLAYER_STATE_GOLD_GATHERED)
AdjustPlayerStateBJ(50, p0, PLAYER_STATE_RESOURCE_GOLD)
eq(GetPlayerState(p0, PLAYER_STATE_RESOURCE_GOLD), 1050, 'AdjustPlayerStateBJ 金币')
eq(GetPlayerState(p0, PLAYER_STATE_GOLD_GATHERED), gathered_before + 50,
    'AdjustPlayerStateBJ 同步已采集金币')
AdjustPlayerStateSimpleBJ(p0, PLAYER_STATE_RESOURCE_LUMBER, 25)
eq(GetPlayerState(p0, PLAYER_STATE_RESOURCE_LUMBER), 525, 'AdjustPlayerStateSimpleBJ 木材')
SetPlayerFlagBJ(PLAYER_STATE_OBSERVER, true, p0)
check(IsPlayerFlagSetBJ(PLAYER_STATE_OBSERVER, p0), 'SetPlayerFlagBJ / IsPlayerFlagSetBJ')
SetPlayerFlagBJ(PLAYER_STATE_OBSERVER, false, p0)
check(not IsPlayerFlagSetBJ(PLAYER_STATE_OBSERVER, p0), 'IsPlayerFlagSetBJ false')

SetPlayerHandicapBJ(p0, 75.0)
near(GetPlayerHandicapBJ(p0), 75.0, 1e-6, 'SetPlayerHandicapBJ / GetPlayerHandicapBJ')
SetPlayerHandicapXPBJ(p0, 150.0)
near(GetPlayerHandicapXPBJ(p0), 150.0, 1e-6, 'SetPlayerHandicapXPBJ / GetPlayerHandicapXPBJ')
SetPlayerColorBJ(p0, PLAYER_COLOR_BLUE, false)
eq(GetPlayerColor(p0), PLAYER_COLOR_BLUE, 'SetPlayerColorBJ')

SetPlayerTechMaxAllowedSwap(fourCC('hfoo'), 5, p0)
eq(GetPlayerTechMaxAllowedSwap(fourCC('hfoo'), p0), 5, 'SetPlayerTechMaxAllowedSwap')
SetPlayerTechResearchedSwap(fourCC('Rhme'), 2, p0)
eq(GetPlayerTechCountSimple(fourCC('Rhme'), p0), 2, 'GetPlayerTechCountSimple / SetPlayerTechResearchedSwap')
SetPlayerUnitAvailableBJ(fourCC('hfoo'), false, p0)
eq(GetPlayerTechMaxAllowedSwap(fourCC('hfoo'), p0), 0, 'SetPlayerUnitAvailableBJ 禁止生产')
SetPlayerUnitAvailableBJ(fourCC('hfoo'), true, p0)
eq(GetPlayerTechMaxAllowedSwap(fourCC('hfoo'), p0), -1, 'SetPlayerUnitAvailableBJ 允许生产')
SetPlayerAbilityAvailableBJ(false, fourCC('AHhb'), p0)
SetPlayerOnScoreScreenBJ(false, p0)

check(IsPlayerSlotState(p0, PLAYER_SLOT_STATE_LEFT) == (GetPlayerSlotState(p0) == PLAYER_SLOT_STATE_LEFT),
    'IsPlayerSlotState 与 GetPlayerSlotState 一致')

-- 玩家组
local force_a = GetForceOfPlayer(p0)
eq(CountPlayersInForceBJ(force_a), 1, 'GetForceOfPlayer / CountPlayersInForceBJ')
local force_b = GetForceOfPlayer(p1)
eq(CountPlayersInForceBJ(force_b), 1, 'GetForceOfPlayer p1')
local force_empty = CreateForce()
ForceAddPlayerSimple(p0, force_empty)
eq(CountPlayersInForceBJ(force_empty), 1, 'ForceAddPlayerSimple')
ForceRemovePlayerSimple(p0, force_empty)
eq(CountPlayersInForceBJ(force_empty), 0, 'ForceRemovePlayerSimple')
DestroyForce(force_empty)

-- 联盟状态（互相同盟才算同盟）
-- 真实 Blizzard.j 的 SetPlayerAllianceStateBJ 只设置一个方向，互相同盟要两个方向都设置
SetPlayerAllianceStateBJ(p0, p1, bj_ALLIANCE_ALLIED_VISION)
SetPlayerAllianceStateBJ(p1, p0, bj_ALLIANCE_ALLIED_VISION)
check(PlayersAreCoAllied(p0, p1), 'SetPlayerAllianceStateBJ bj_ALLIANCE_ALLIED_VISION 后互为同盟')
check(GetPlayerAlliance(p0, p1, ALLIANCE_SHARED_VISION), '联盟状态包含共享视野')
check(GetPlayerAlliance(p0, p1, ALLIANCE_PASSIVE), '联盟状态包含被动同盟')
SetPlayerAllianceStateBJ(p0, p1, bj_ALLIANCE_UNALLIED)
SetPlayerAllianceStateBJ(p1, p0, bj_ALLIANCE_UNALLIED)
check(not PlayersAreCoAllied(p0, p1), 'SetPlayerAllianceStateBJ bj_ALLIANCE_UNALLIED 后解除同盟')
SetPlayerAllianceStateAllyBJ(p0, p1, true)
check(GetPlayerAlliance(p0, p1, ALLIANCE_PASSIVE), 'SetPlayerAllianceStateAllyBJ')
SetPlayerAllianceStateAllyBJ(p0, p1, false)
SetPlayerAllianceStateVisionBJ(p0, p1, true)
check(GetPlayerAlliance(p0, p1, ALLIANCE_SHARED_VISION), 'SetPlayerAllianceStateVisionBJ')
SetPlayerAllianceStateVisionBJ(p0, p1, false)
SetPlayerAllianceStateControlBJ(p0, p1, true)
check(GetPlayerAlliance(p0, p1, ALLIANCE_SHARED_CONTROL), 'SetPlayerAllianceStateControlBJ')
SetPlayerAllianceStateControlBJ(p0, p1, false)
SetPlayerAllianceStateFullControlBJ(p0, p1, true)
check(GetPlayerAlliance(p0, p1, ALLIANCE_SHARED_ADVANCED_CONTROL), 'SetPlayerAllianceStateFullControlBJ')
SetPlayerAllianceStateFullControlBJ(p0, p1, false)
SetPlayerAllianceBJ(p0, ALLIANCE_SHARED_XP, true, p1)
check(GetPlayerAlliance(p0, p1, ALLIANCE_SHARED_XP), 'SetPlayerAllianceBJ')
SetPlayerAllianceBJ(p0, ALLIANCE_SHARED_XP, false, p1)

local players_all = GetPlayersAll()
eq(CountPlayersInForceBJ(players_all), 16, 'GetPlayersAll 包含 16 个槽位')
local allies = GetPlayersAllies(p0)
positive(CountPlayersInForceBJ(allies), 'GetPlayersAllies 至少包含自己')
drop_force(allies)
local enemies = GetPlayersEnemies(p0)
check(CountPlayersInForceBJ(enemies) >= 0, 'GetPlayersEnemies 可调用')
drop_force(enemies)
local matching = GetPlayersMatching(nil)
eq(CountPlayersInForceBJ(matching), 16, 'GetPlayersMatching(nil) 枚举全部玩家')
drop_force(matching)
drop_force(force_a)
drop_force(force_b)

-- 全量联盟设置（真实实现遍历 16x16 槽位）
local source_force = GetForceOfPlayer(p0)
local target_force = GetForceOfPlayer(p1)
SetForceAllianceStateBJ(source_force, target_force, bj_ALLIANCE_ALLIED)
check(GetPlayerAlliance(p0, p1, ALLIANCE_PASSIVE), 'SetForceAllianceStateBJ 设置同盟')
SetForceAllianceStateBJ(source_force, target_force, bj_ALLIANCE_UNALLIED)
check(not GetPlayerAlliance(p0, p1, ALLIANCE_PASSIVE), 'SetForceAllianceStateBJ 解除同盟')
ShareEverythingWithTeam(p0)
drop_force(source_force)
drop_force(target_force)
print('[ok] 玩家 / 玩家组 / 联盟函数')

-- ===========================================================================
-- 五、单位创建 / 状态 / 技能
-- ===========================================================================
local unit_a = CreateUnitAtLocSaveLast(p0, FOOTMAN, spawn_loc, 270.0)
check(unit_a ~= nil, 'CreateUnitAtLocSaveLast 创建单位')
eq(GetLastCreatedUnit(), unit_a, 'GetLastCreatedUnit')
near(GetUnitX(unit_a), 0.0, 1e-6, 'CreateUnitAtLocSaveLast X')
near(GetUnitY(unit_a), 0.0, 1e-6, 'CreateUnitAtLocSaveLast Y')
local spawn_rect = Rect(-100.0, -100.0, 100.0, 100.0)
check(RectContainsUnit(spawn_rect, unit_a), 'RectContainsUnit 单位在矩形内')
drop_rect(spawn_rect)

-- 一次创建 3 个单位（返回 bj_lastCreatedGroup；复制一份给脚本自己销毁）
CreateNUnitsAtLoc(3, FOOTMAN, p0, units_loc, 0.0)
local three_group = GetLastCreatedGroup()
local three_list = group_to_list(three_group)
eq(#three_list, 3, 'CreateNUnitsAtLoc 创建 3 个单位')
for _, unit in ipairs(three_list) do
    check(IsUnitAliveBJ(unit), 'CreateNUnitsAtLoc 创建的单位存活')
end
eq(GetLastCreatedUnit(), three_list[#three_list], 'GetLastCreatedUnit 是最后创建的单位')

-- 朝向 lookAt 创建
local look_loc = Location(900.0, 500.0)
CreateNUnitsAtLocFacingLocBJ(2, FOOTMAN, p0, units_loc, look_loc)
local facing_group = GetLastCreatedGroup()
local facing_list = group_to_list(facing_group)
eq(#facing_list, 2, 'CreateNUnitsAtLocFacingLocBJ 创建 2 个单位')
near(GetUnitFacing(facing_list[1]), 0.0, 1.0, 'CreateNUnitsAtLocFacingLocBJ 朝向 lookAt')
drop_location(look_loc)
drop_group(three_group)
drop_group(facing_group)

-- 单位状态
SetUnitLifeBJ(unit_a, 40.0)
eq(GetUnitStateSwap(UNIT_STATE_LIFE, unit_a), 40.0, 'SetUnitLifeBJ')
near(GetUnitLifePercent(unit_a), 40.0, 1e-6, 'GetUnitLifePercent')
SetUnitLifePercentBJ(unit_a, 80.0)
near(GetUnitLifePercent(unit_a), 80.0, 1e-6, 'SetUnitLifePercentBJ')
SetUnitManaBJ(unit_a, 30.0)
eq(GetUnitStateSwap(UNIT_STATE_MANA, unit_a), 30.0, 'SetUnitManaBJ')
near(GetUnitManaPercent(unit_a), 60.0, 1e-6, 'GetUnitManaPercent')
SetUnitManaPercentBJ(unit_a, 100.0)
near(GetUnitManaPercent(unit_a), 100.0, 1e-6, 'SetUnitManaPercentBJ')
near(GetUnitStatePercent(unit_a, UNIT_STATE_LIFE, UNIT_STATE_MAX_LIFE), 80.0, 1e-6,
    'GetUnitStatePercent')
check(IsUnitAliveBJ(unit_a), 'IsUnitAliveBJ')
check(not IsUnitDeadBJ(unit_a), 'IsUnitDeadBJ 存活时为 false')
check(not IsUnitHiddenBJ(unit_a), 'IsUnitHiddenBJ 默认 false')
check(not IsUnitPausedBJ(unit_a), 'IsUnitPausedBJ 默认 false')
check(not IsUnitIllusionBJ(unit_a), 'IsUnitIllusionBJ 默认 false')
check(not IsUnitLoadedBJ(unit_a), 'IsUnitLoadedBJ 默认 false')
check(not IsUnitInTransportBJ(unit_a, unit_a), 'IsUnitInTransportBJ 默认 false')

-- 技能
local ability = fourCC('A000')
check(UnitAddAbilityBJ(ability, unit_a), 'UnitAddAbilityBJ')
eq(GetUnitAbilityLevelSwapped(ability, unit_a), 1, 'GetUnitAbilityLevelSwapped 添加后为 1')
check(UnitHasBuffBJ(unit_a, ability), 'UnitHasBuffBJ（真实实现等价于技能等级 > 0）')
check(not UnitHasBuffBJ(unit_a, fourCC('B000')), 'UnitHasBuffBJ 未添加 buff 时为 false')
eq(IncUnitAbilityLevelSwapped(ability, unit_a), 2, 'IncUnitAbilityLevelSwapped')
eq(SetUnitAbilityLevelSwapped(ability, unit_a, 3), 3, 'SetUnitAbilityLevelSwapped')
eq(DecUnitAbilityLevelSwapped(ability, unit_a), 2, 'DecUnitAbilityLevelSwapped')
check(UnitMakeAbilityPermanentBJ(true, ability, unit_a), 'UnitMakeAbilityPermanentBJ')
check(UnitRemoveAbilityBJ(ability, unit_a), 'UnitRemoveAbilityBJ')
eq(GetUnitAbilityLevelSwapped(ability, unit_a), 0, 'UnitRemoveAbilityBJ 后等级为 0')
UnitRemoveBuffsBJ(bj_REMOVEBUFFS_ALL, unit_a)
UnitRemoveBuffsBJ(bj_REMOVEBUFFS_POSITIVE, unit_a)
UnitRemoveBuffsBJ(bj_REMOVEBUFFS_NEGATIVE, unit_a)
UnitRemoveBuffsBJ(bj_REMOVEBUFFS_NONTLIFE, unit_a)
check(UnitRemoveBuffBJ(fourCC('B000'), unit_a) ~= nil, 'UnitRemoveBuffBJ 可调用')

-- 位置 / 朝向
local move_loc = Location(300.0, 400.0)
SetUnitPositionLocFacingBJ(unit_a, move_loc, 90.0)
near(GetUnitX(unit_a), 300.0, 1e-6, 'SetUnitPositionLocFacingBJ X')
near(GetUnitY(unit_a), 400.0, 1e-6, 'SetUnitPositionLocFacingBJ Y')
near(GetUnitFacing(unit_a), 90.0, 1e-6, 'SetUnitPositionLocFacingBJ 朝向')

local look_at = Location(300.0, 500.0)
SetUnitPositionLocFacingLocBJ(unit_a, move_loc, look_at)
near(GetUnitFacing(unit_a), 90.0, 1e-2, 'SetUnitPositionLocFacingLocBJ 朝向')
SetUnitFacingToFaceLocTimed(unit_a, look_at, 0.0)
near(GetUnitFacing(unit_a), 90.0, 1e-2, 'SetUnitFacingToFaceLocTimed')
SetUnitFacingToFaceUnitTimed(unit_a, facing_list[1], 0.0)
check(GetUnitFacing(unit_a) >= 0.0 and GetUnitFacing(unit_a) < 360.0, 'SetUnitFacingToFaceUnitTimed')
drop_location(look_at)
drop_location(move_loc)

-- 外观 / 动画 / 物理参数（本地只记录状态，可安全调用）
SetUnitFlyHeightBJ(unit_a, 100.0, 0.0)
PauseUnitBJ(true, unit_a)
check(IsUnitPausedBJ(unit_a), 'PauseUnitBJ / IsUnitPausedBJ')
PauseUnitBJ(false, unit_a)
SetUnitVertexColorBJ(unit_a, 100.0, 50.0, 0.0, 0.0)
SetUnitScalePercent(unit_a, 150.0, 150.0, 150.0)
SetUnitTimeScalePercent(unit_a, 50.0)
SetUnitTurnSpeedBJ(unit_a, 0.6)
SetUnitPropWindowBJ(unit_a, 90.0)
near(GetUnitPropWindowBJ(unit_a), 90.0, 1e-3, 'SetUnitPropWindowBJ / GetUnitPropWindowBJ')
check(type(GetUnitDefaultPropWindowBJ(unit_a)) == 'number', 'GetUnitDefaultPropWindowBJ')
SetUnitAcquireRangeBJ(unit_a, 600.0)
SetUnitBlendTimeBJ(unit_a, 0.15)
ResetUnitAnimation(unit_a)
QueueUnitAnimationBJ(unit_a, 'attack')
AddUnitAnimationPropertiesBJ(true, 'alternate', unit_a)
SetUnitExplodedBJ(unit_a, false)
UnitSuspendDecayBJ(false, unit_a)
UnitSetUsesAltIconBJ(false, unit_a)
UnitShareVisionBJ(true, unit_a, p1)

-- 显示 / 隐藏
ShowUnitHide(unit_a)
check(IsUnitHiddenBJ(unit_a), 'ShowUnitHide / IsUnitHiddenBJ')
ShowUnitShow(unit_a)
check(not IsUnitHiddenBJ(unit_a), 'ShowUnitShow')

-- 伤害
local damage_unit = CreateUnitAtLocSaveLast(p0, KNIGHT, spawn_loc, 270.0)
local life_before = GetUnitStateSwap(UNIT_STATE_LIFE, damage_unit)
check(UnitDamageTargetBJ(unit_a, damage_unit, 30.0, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_NORMAL),
    'UnitDamageTargetBJ')
near(GetUnitStateSwap(UNIT_STATE_LIFE, damage_unit), life_before - 30.0, 1e-3, 'UnitDamageTargetBJ 扣血')
local point_damage_loc = Location(0.0, 0.0)
UnitDamagePointLoc(unit_a, 0.0, 300.0, point_damage_loc, 10.0, ATTACK_TYPE_NORMAL, DAMAGE_TYPE_NORMAL)
sim.tick(0.0)
check(GetUnitStateSwap(UNIT_STATE_LIFE, damage_unit) < life_before - 30.0, 'UnitDamagePointLoc 范围伤害')
drop_location(point_damage_loc)

-- 限时生命 / 爆炸
local timed_unit = CreateUnitAtLocSaveLast(p0, FOOTMAN, spawn_loc, 270.0)
UnitApplyTimedLifeBJ(0.1, fourCC('B000'), timed_unit)
local explode_unit = CreateUnitAtLocSaveLast(p0, FOOTMAN, spawn_loc, 270.0)
ExplodeUnitBJ(explode_unit)
check(IsUnitDeadBJ(explode_unit), 'ExplodeUnitBJ 杀死单位')
sim.tick(0.3)
check(IsUnitDeadBJ(timed_unit), 'UnitApplyTimedLifeBJ 到时死亡')

-- 单位死亡后清理（RemoveUnit 由 jass.common 提供）
jass.RemoveUnit(timed_unit)
jass.RemoveUnit(explode_unit)
jass.RemoveUnit(damage_unit)
drop_location(units_loc)
print('[ok] 单位创建 / 状态 / 技能函数')

-- ===========================================================================
-- 六、单位组
-- ===========================================================================
local group_source = CreateGroup()
for _, unit in ipairs(three_list) do GroupAddUnit(group_source, unit) end
eq(CountUnitsInGroup(group_source), 3, '单位组基础内容')
local group_copy = CreateGroup()
GroupAddGroup(group_source, group_copy)
eq(CountUnitsInGroup(group_copy), 3, 'GroupAddGroup')
GroupRemoveGroup(group_source, group_copy)
eq(CountUnitsInGroup(group_copy), 0, 'GroupRemoveGroup')

GroupAddUnitSimple(unit_a, group_copy)
check(IsUnitInGroup(unit_a, group_copy), 'GroupAddUnitSimple')
GroupRemoveUnitSimple(unit_a, group_copy)
check(not IsUnitInGroup(unit_a, group_copy), 'GroupRemoveUnitSimple')

-- GetLastCreatedGroup 复制的是 bj_lastCreatedGroup（最后一批是 2 个朝向单位）
local last_created_copy = GetLastCreatedGroup()
eq(CountUnitsInGroup(last_created_copy), 2, 'GetLastCreatedGroup 复制 bj_lastCreatedGroup')
drop_group(last_created_copy)

-- 枚举类返回的新组由脚本负责销毁
local wide_rect = Rect(-1000.0, -1000.0, 1000.0, 1000.0)
local rect_all = GetUnitsInRectAll(wide_rect)
check(CountUnitsInGroup(rect_all) >= 5, 'GetUnitsInRectAll 至少包含 5 个测试单位')
drop_group(rect_all)
local rect_matching = GetUnitsInRectMatching(wide_rect, nil)
check(CountUnitsInGroup(rect_matching) >= 5, 'GetUnitsInRectMatching')
drop_group(rect_matching)
local rect_of_player = GetUnitsInRectOfPlayer(wide_rect, p0)
check(CountUnitsInGroup(rect_of_player) >= 5, 'GetUnitsInRectOfPlayer')
drop_group(rect_of_player)
drop_rect(wide_rect)

local range_loc = Location(0.0, 0.0)
local range_all = GetUnitsInRangeOfLocAll(2000.0, range_loc)
check(CountUnitsInGroup(range_all) >= 1, 'GetUnitsInRangeOfLocAll')
drop_group(range_all)
local range_matching = GetUnitsInRangeOfLocMatching(2000.0, range_loc, nil)
check(CountUnitsInGroup(range_matching) >= 1, 'GetUnitsInRangeOfLocMatching')
drop_group(range_matching)
drop_location(range_loc)

local player_all = GetUnitsOfPlayerAll(p0)
check(CountUnitsInGroup(player_all) >= 5, 'GetUnitsOfPlayerAll')
local player_matching = GetUnitsOfPlayerMatching(p0, nil)
check(CountUnitsInGroup(player_matching) >= 5, 'GetUnitsOfPlayerMatching')
drop_group(player_matching)
local player_type = GetUnitsOfPlayerAndTypeId(p0, FOOTMAN)
check(CountUnitsInGroup(player_type) >= 5, 'GetUnitsOfPlayerAndTypeId')
drop_group(player_type)
local type_all = GetUnitsOfTypeIdAll(FOOTMAN)
check(CountUnitsInGroup(type_all) >= 1, 'GetUnitsOfTypeIdAll')
drop_group(type_all)

local sub = GetRandomSubGroup(2, player_all)
check(CountUnitsInGroup(sub) <= 2, 'GetRandomSubGroup 数量不超过请求')
drop_group(sub)
check(GroupPickRandomUnit(player_all) ~= nil, 'GroupPickRandomUnit')

local for_group_count = 0
ForGroupBJ(player_all, function()
    for_group_count = for_group_count + 1
end)
eq(for_group_count, CountUnitsInGroup(player_all), 'ForGroupBJ 遍历全部单位')

local empty_group = CreateGroup()
check(IsUnitGroupEmptyBJ(empty_group), 'IsUnitGroupEmptyBJ 空组')
drop_group(empty_group)
check(not IsUnitGroupDeadBJ(player_all), 'IsUnitGroupDeadBJ 有活单位时为 false')
local group_rect = Rect(-2000.0, -2000.0, 2000.0, 2000.0)
check(IsUnitGroupInRectBJ(player_all, group_rect), 'IsUnitGroupInRectBJ 全部在矩形内')
drop_rect(group_rect)

SelectGroupBJ(group_source)
check(GetSelectedUnit() ~= nil, 'SelectGroupBJ 选中单位')
local selected_group = GetUnitsSelectedAll(p0)
check(CountUnitsInGroup(selected_group) >= 1, 'GetUnitsSelectedAll')
drop_group(selected_group)
SelectGroupForPlayerBJ(group_source, p0)
ClearSelection()

check(CountLivingPlayerUnitsOfTypeId(FOOTMAN, p0) >= 5, 'CountLivingPlayerUnitsOfTypeId')
drop_group(player_all)
drop_group(group_source)
drop_group(group_copy)
print('[ok] 单位组函数')

-- ===========================================================================
-- 七、物品
-- ===========================================================================
local hero = CreateUnitAtLocSaveLast(p0, HERO_ID, spawn_loc, 270.0)
local ground_item = CreateItemLoc(fourCC('ratc'), spawn_loc)
check(ground_item ~= nil, 'CreateItemLoc')
local ground_rect = Rect(-100.0, -100.0, 100.0, 100.0)
check(RectContainsItem(ground_item, ground_rect), 'RectContainsItem 物品在地面且在矩形内')
drop_rect(ground_rect)
eq(GetLastCreatedItem(), ground_item, 'GetLastCreatedItem')
local inv_item = UnitAddItemByIdSwapped(fourCC('ratc'), hero)
check(inv_item ~= nil, 'UnitAddItemByIdSwapped')
eq(UnitInventoryCount(hero), 1, 'UnitInventoryCount')
check(UnitInventorySizeBJ(hero) >= 6, 'UnitInventorySizeBJ')
check(UnitItemInSlotBJ(hero, 1) == inv_item, 'UnitItemInSlotBJ')
eq(GetInventoryIndexOfItemTypeBJ(hero, fourCC('ratc')), 1, 'GetInventoryIndexOfItemTypeBJ')
check(UnitHasItemOfTypeBJ(hero, fourCC('ratc')), 'UnitHasItemOfTypeBJ')
check(GetItemOfTypeFromUnitBJ(hero, fourCC('ratc')) == inv_item, 'GetItemOfTypeFromUnitBJ')
UnitRemoveItemSwapped(inv_item, hero)
eq(GetLastRemovedItem(), inv_item, 'GetLastRemovedItem')
eq(UnitInventoryCount(hero), 0, 'UnitRemoveItemSwapped')

-- 再放一个物品测试“按槽位移除”
check(UnitAddItemSwapped(ground_item, hero), 'UnitAddItemSwapped')
eq(UnitInventoryCount(hero), 1, 'UnitAddItemSwapped 后背包数量')
local removed = UnitRemoveItemFromSlotSwapped(1, hero)
check(removed == ground_item, 'UnitRemoveItemFromSlotSwapped')
eq(UnitInventoryCount(hero), 0, 'UnitRemoveItemFromSlotSwapped 后背包为空')

-- 物品位置 / 可见性 / 生命
check(UnitAddItemSwapped(inv_item, hero), '重新给英雄物品')
local drop_loc = Location(120.0, 130.0)
check(UnitDropItemPointLoc(hero, inv_item, drop_loc), 'UnitDropItemPointLoc')
near(GetItemX(inv_item), 120.0, 1e-6, 'UnitDropItemPointLoc X')
SetItemPositionLoc(inv_item, spawn_loc)
near(GetItemX(inv_item), 0.0, 1e-6, 'SetItemPositionLoc')
SetItemLifeBJ(inv_item, 66.0)
near(GetItemLifeBJ(inv_item), 0.0, 1e-6, 'GetItemLifeBJ 物品没有生命值（真实魔兽同样返回 0）')
SetItemVisibleBJ(false, inv_item)
check(IsItemHiddenBJ(inv_item), 'SetItemVisibleBJ / IsItemHiddenBJ')
SetItemVisibleBJ(true, inv_item)
check(not IsItemHiddenBJ(inv_item), 'SetItemVisibleBJ true')
SetItemInvulnerableBJ(inv_item, true)
SetItemDroppableBJ(inv_item, false)
SetItemDropOnDeathBJ(inv_item, false)
SetItemPlayerBJ(inv_item, p1, false)
local item_loc_result = GetItemLoc(inv_item)
check(item_loc_result ~= nil, 'GetItemLoc')
drop_location(item_loc_result)
check(UnitAddItemSwapped(ground_item, hero), '再次给英雄物品')
check(UnitDropItemSlotBJ(hero, ground_item, 1), 'UnitDropItemSlotBJ')
drop_location(drop_loc)

-- 使用物品（本地没有物品效果系统，只要求返回布尔值、不抛错）
check(UnitAddItemSwapped(inv_item, hero), '给英雄物品用于使用')
local use_loc = Location(400.0, 400.0)
check(type(UnitUseItemPointLoc(hero, inv_item, use_loc)) == 'boolean', 'UnitUseItemPointLoc 可调用')
check(type(UnitUseItemDestructable(hero, inv_item, facing_list[1])) == 'boolean',
    'UnitUseItemDestructable 可调用')
drop_location(use_loc)

-- item 为持久对象，仍主动 RemoveItem 保持世界干净
jass.RemoveItem(ground_item)
jass.RemoveItem(inv_item)
print('[ok] 物品函数')

-- ===========================================================================
-- 八、触发器 / 计时器 / 等待
-- ===========================================================================
local periodic_hits = 0
local periodic_trigger = CreateTrigger()
TriggerRegisterTimerEventPeriodic(periodic_trigger, 0.1)
TriggerAddAction(periodic_trigger, function() periodic_hits = periodic_hits + 1 end)
sim.tick(0.35)
check(periodic_hits >= 3, 'TriggerRegisterTimerEventPeriodic 周期触发')
DestroyTrigger(periodic_trigger)

local single_hits = 0
local single_trigger = CreateTrigger()
TriggerRegisterTimerEventSingle(single_trigger, 0.1)
TriggerAddAction(single_trigger, function() single_hits = single_hits + 1 end)
sim.tick(0.3)
eq(single_hits, 1, 'TriggerRegisterTimerEventSingle 只触发一次')
DestroyTrigger(single_trigger)

-- 计时器到期事件 + StartTimerBJ / PauseTimerBJ / DestroyTimerBJ
local expire_hits = 0
local expire_timer = CreateTimer()
local expire_trigger = CreateTrigger()
TriggerRegisterTimerExpireEventBJ(expire_trigger, expire_timer)
TriggerAddAction(expire_trigger, function() expire_hits = expire_hits + 1 end)
StartTimerBJ(expire_timer, false, 0.1)
eq(GetLastCreatedTimerBJ(), expire_timer, 'GetLastCreatedTimerBJ')
sim.tick(0.3)
eq(expire_hits, 1, 'TriggerRegisterTimerExpireEventBJ / StartTimerBJ')
PauseTimerBJ(true, expire_timer)
PauseTimerBJ(false, expire_timer)
DestroyTimerBJ(expire_timer)
DestroyTrigger(expire_trigger)

local created_timer = CreateTimerBJ(true, 0.1)
eq(GetLastCreatedTimerBJ(), created_timer, 'CreateTimerBJ / GetLastCreatedTimerBJ')
DestroyTimerBJ(created_timer)

-- PolledWait：在回调线程里等待（总时长精确）
local poll_elapsed
local poll_timer = CreateTimer()
local poll_start = sim.now()
TimerStart(poll_timer, 0.05, false, function()
    PolledWait(0.25)
    poll_elapsed = sim.now() - poll_start
    DestroyTimer(poll_timer)
end)
sim.tick(1.0)
near(poll_elapsed, 0.30, 0.02, 'PolledWait 等待总时长')

-- 区域进入 / 离开（TriggerRegisterEnterRegionSimple / LeaveRegionSimple）
local enter_hits, leave_hits = 0, 0
local region = CreateRegion()
local region_rect = Rect(-100.0, -100.0, 100.0, 100.0)
RegionAddRect(region, region_rect)
local enter_trigger = CreateTrigger()
TriggerRegisterEnterRegionSimple(enter_trigger, region)
TriggerAddAction(enter_trigger, function() enter_hits = enter_hits + 1 end)
local leave_trigger = CreateTrigger()
TriggerRegisterLeaveRegionSimple(leave_trigger, region)
TriggerAddAction(leave_trigger, function() leave_hits = leave_hits + 1 end)
local inside_loc = Location(0.0, 0.0)
local outside_loc = Location(800.0, 800.0)
local region_unit = CreateUnitAtLocSaveLast(p0, FOOTMAN, inside_loc, 270.0)
SetUnitPositionLocFacingBJ(region_unit, outside_loc, 0.0)
sim.tick(0.0)
SetUnitPositionLocFacingBJ(region_unit, inside_loc, 0.0)
sim.tick(0.0)
eq(leave_hits, 1, 'TriggerRegisterLeaveRegionSimple 离开区域')
eq(enter_hits, 1, 'TriggerRegisterEnterRegionSimple 进入区域')
DestroyTrigger(enter_trigger)
DestroyTrigger(leave_trigger)
RemoveRegion(region)
drop_rect(region_rect)
drop_location(inside_loc)
drop_location(outside_loc)
jass.RemoveUnit(region_unit)

-- TriggerRegisterEnterRectSimple / TriggerRegisterLeaveRectSimple：
-- 真实 Blizzard.j 每次调用都会新建一个 region 且不回收（其已知泄漏点）；
-- 测试里注册完成后自己把新建的 region 移除，保证不留下句柄。
local regions_before = {}
for _, region_rec in ctx.handle:iter_alive('region') do
    regions_before[region_rec.id] = true
end
local rect_trigger = CreateTrigger()
local rect_entry = Rect(-200.0, -200.0, 200.0, 200.0)
TriggerRegisterEnterRectSimple(rect_trigger, rect_entry)
TriggerRegisterLeaveRectSimple(rect_trigger, rect_entry)
DestroyTrigger(rect_trigger)
for region_proxy, region_rec in ctx.handle:iter_alive('region') do
    if not regions_before[region_rec.id] then
        jass.RemoveRegion(region_proxy)
    end
end
drop_rect(rect_entry)

-- 任意单位事件
local death_hits = 0
local death_trigger = CreateTrigger()
TriggerRegisterAnyUnitEventBJ(death_trigger, EVENT_PLAYER_UNIT_DEATH)
TriggerAddAction(death_trigger, function() death_hits = death_hits + 1 end)
local victim = CreateUnitAtLocSaveLast(p0, FOOTMAN, spawn_loc, 270.0)
local killer = CreateUnitAtLocSaveLast(p1, KNIGHT, spawn_loc, 270.0)
ExplodeUnitBJ(victim)
sim.tick(0.0)
check(death_hits >= 1, 'TriggerRegisterAnyUnitEventBJ 死亡事件')
DestroyTrigger(death_trigger)
jass.RemoveUnit(victim)
jass.RemoveUnit(killer)

-- 玩家事件注册系列（验证注册不报错；事件派发由 common_event 负责）
local p_event_trigger = CreateTrigger()
TriggerRegisterPlayerEventVictory(p_event_trigger, p0)
TriggerRegisterPlayerEventDefeat(p_event_trigger, p0)
TriggerRegisterPlayerEventLeave(p_event_trigger, p0)
TriggerRegisterPlayerEventEndCinematic(p_event_trigger, p0)
TriggerRegisterPlayerEventAllianceChanged(p_event_trigger, p0)
TriggerRegisterPlayerUnitEventSimple(p_event_trigger, p0, EVENT_PLAYER_UNIT_DEATH)
TriggerRegisterPlayerSelectionEventBJ(p_event_trigger, p0, true)
TriggerRegisterPlayerSelectionEventBJ(p_event_trigger, p0, false)
TriggerRegisterUnitLifeEvent(p_event_trigger, unit_a, GREATER_THAN, 10.0)
TriggerRegisterUnitManaEvent(p_event_trigger, unit_a, GREATER_THAN, 10.0)
TriggerRegisterGameSavedEventBJ(p_event_trigger)
TriggerRegisterGameLoadedEventBJ(p_event_trigger)
DestroyTrigger(p_event_trigger)

-- 直接执行 / 条件执行
local direct_hits = 0
local direct_trigger = CreateTrigger()
TriggerAddCondition(direct_trigger, Condition(function() return true end))
TriggerAddAction(direct_trigger, function() direct_hits = direct_hits + 1 end)
ConditionalTriggerExecute(direct_trigger)
sim.tick(0.0)
check(direct_hits >= 1, 'ConditionalTriggerExecute 条件为真时执行')
check(TriggerExecuteBJ(direct_trigger, true), 'TriggerExecuteBJ 条件为真')
sim.tick(0.0)
check(direct_hits >= 2, 'TriggerExecuteBJ 执行动作')
DestroyTrigger(direct_trigger)

print('[ok] 触发器 / 计时器 / 等待函数')

-- ===========================================================================
-- 九、任务 / 失败条件
-- ===========================================================================
local quest_force = GetForceOfPlayer(p0)
local quest = CreateQuestBJ(bj_QUESTTYPE_REQ_DISCOVERED, '主线任务', '任务描述', 'icon.blp')
check(quest ~= nil, 'CreateQuestBJ')
eq(GetLastCreatedQuestBJ(), quest, 'GetLastCreatedQuestBJ')
local quest_item = CreateQuestItemBJ(quest, '任务条目 1')
check(quest_item ~= nil, 'CreateQuestItemBJ')
eq(GetLastCreatedQuestItemBJ(), quest_item, 'GetLastCreatedQuestItemBJ')
QuestSetTitleBJ(quest, '新标题')
QuestSetDescriptionBJ(quest, '新描述')
QuestSetDiscoveredBJ(quest, true)
QuestSetCompletedBJ(quest, false)
QuestSetFailedBJ(quest, false)
QuestSetEnabledBJ(true, quest)
QuestItemSetDescriptionBJ(quest_item, '新条目描述')
QuestItemSetCompletedBJ(quest_item, true)
QuestMessageBJ(quest_force, bj_QUESTMESSAGE_DISCOVERED, '发现任务：主线任务')
FlashQuestDialogButtonBJ()
DestroyQuestBJ(quest)
DestroyForce(quest_force)

local defeat_condition = CreateDefeatConditionBJ('基地被摧毁')
check(defeat_condition ~= nil, 'CreateDefeatConditionBJ')
eq(GetLastCreatedDefeatConditionBJ(), defeat_condition, 'GetLastCreatedDefeatConditionBJ')
DefeatConditionSetDescriptionBJ(defeat_condition, '新的失败条件')
DestroyDefeatConditionBJ(defeat_condition)
print('[ok] 任务 / 失败条件函数')

-- ===========================================================================
-- 十、特效 / 闪电 / 可破坏物 / 文字标签
-- ===========================================================================
local effect_loc = Location(0.0, 0.0)
local effect = AddSpecialEffectLocBJ(effect_loc, 'Abilities\\Spells\\Other\\DispelMagic\\DispelMagicTarget.mdl')
check(effect ~= nil, 'AddSpecialEffectLocBJ')
eq(GetLastCreatedEffectBJ(), effect, 'GetLastCreatedEffectBJ')
DestroyEffectBJ(effect)
local effect_2 = AddSpecialEffectTargetUnitBJ('overhead', unit_a,
    'Abilities\\Spells\\Other\\DispelMagic\\DispelMagicTarget.mdl')
check(effect_2 ~= nil, 'AddSpecialEffectTargetUnitBJ')
DestroyEffectBJ(effect_2)
drop_location(effect_loc)

local lightning_loc_a = Location(0.0, 0.0)
local lightning_loc_b = Location(300.0, 300.0)
local bolt = AddLightningLoc('CLPB', lightning_loc_a, lightning_loc_b)
check(bolt ~= nil, 'AddLightningLoc')
eq(GetLastCreatedLightningBJ(), bolt, 'GetLastCreatedLightningBJ')
check(DestroyLightningBJ(bolt), 'DestroyLightningBJ')
drop_location(lightning_loc_a)
drop_location(lightning_loc_b)

local dest_loc = Location(700.0, 700.0)
local destructable = CreateDestructableLoc(fourCC('LTlt'), dest_loc, 0.0, 1.0, 0)
check(destructable ~= nil, 'CreateDestructableLoc')
eq(GetLastCreatedDestructable(), destructable, 'GetLastCreatedDestructable')
check(IsDestructableAliveBJ(destructable), 'IsDestructableAliveBJ')
check(not IsDestructableDeadBJ(destructable), 'IsDestructableDeadBJ')
SetDestructableAnimationBJ(destructable, 'stand')
SetItemLifeBJ(destructable, 66.0)
near(GetItemLifeBJ(destructable), 66.0, 1e-6, 'SetItemLifeBJ / GetItemLifeBJ 可破坏物')
local destructable_loc = GetDestructableLoc(destructable)
near(GetLocationX(destructable_loc), 700.0, 1e-6, 'GetDestructableLoc X')
drop_location(destructable_loc)
local dead_destructable = CreateDeadDestructableLocBJ(fourCC('LTlt'), dest_loc, 0.0, 1.0, 0)
check(IsDestructableDeadBJ(dead_destructable), 'CreateDeadDestructableLocBJ 创建已死亡的可破坏物')
jass.RemoveDestructable(destructable)
jass.RemoveDestructable(dead_destructable)
drop_location(dest_loc)

-- 文字标签
local tag_loc = Location(0.0, 0.0)
local tag = CreateTextTagLocBJ('飘字', tag_loc, 0.0, 10.0, 100.0, 0.0, 0.0, 0.0)
check(tag ~= nil, 'CreateTextTagLocBJ')
eq(GetLastCreatedTextTag(), tag, 'GetLastCreatedTextTag')
SetTextTagTextBJ(tag, '新飘字', 12.0)
SetTextTagPosBJ(tag, tag_loc, 50.0)
SetTextTagColorBJ(tag, 0.0, 100.0, 0.0, 0.0)
SetTextTagVelocityBJ(tag, 64.0, 90.0)
SetTextTagLifespanBJ(tag, 2.0)
SetTextTagFadepointBJ(tag, 1.0)
SetTextTagPermanentBJ(tag, false)
SetTextTagSuspendedBJ(tag, false)
DestroyTextTagBJ(tag)
local unit_tag = CreateTextTagUnitBJ('单位飘字', unit_a, 0.0, 10.0, 0.0, 0.0, 100.0, 0.0)
check(unit_tag ~= nil, 'CreateTextTagUnitBJ')
SetTextTagPosUnitBJ(unit_tag, unit_a, 30.0)
DestroyTextTagBJ(unit_tag)
drop_location(tag_loc)
print('[ok] 特效 / 闪电 / 可破坏物 / 文字标签函数')

-- ===========================================================================
-- 十一、指令（order）
-- ===========================================================================
local order_loc = Location(200.0, 200.0)
local move_target = Location(400.0, 400.0)
check(IssueImmediateOrderBJ(unit_a, 'stop'), 'IssueImmediateOrderBJ')
check(IssuePointOrderLocBJ(unit_a, 'move', move_target), 'IssuePointOrderLocBJ')
check(IssueTargetOrderBJ(unit_a, 'attack', facing_list[1]), 'IssueTargetOrderBJ')
check(IssueTargetDestructableOrder(unit_a, 'attack', facing_list[1]),
    'IssueTargetDestructableOrder 可调用')
check(IssueTargetItemOrder(unit_a, 'smart', facing_list[1]), 'IssueTargetItemOrder 可调用')
check(IssueBuildOrderByIdLocBJ(unit_a, FOOTMAN, order_loc), 'IssueBuildOrderByIdLocBJ')
check(IssueTrainOrderByIdBJ(unit_a, FOOTMAN), 'IssueTrainOrderByIdBJ')
check(IssueUpgradeOrderByIdBJ(unit_a, fourCC('Rhme')), 'IssueUpgradeOrderByIdBJ')

local mine = CreateUnitAtLocSaveLast(p0, GOLD_MINE, order_loc, 0.0)
check(IssueHauntOrderAtLocBJ(unit_a, order_loc), 'IssueHauntOrderAtLocBJ 找到附近目标')
jass.RemoveUnit(mine)

local order_group = CreateGroup()
GroupAddUnit(order_group, unit_a)
GroupAddUnit(order_group, facing_list[1])
check(GroupImmediateOrderBJ(order_group, 'stop'), 'GroupImmediateOrderBJ')
check(GroupPointOrderLocBJ(order_group, 'move', move_target), 'GroupPointOrderLocBJ')
check(GroupTargetOrderBJ(order_group, 'attack', facing_list[1]), 'GroupTargetOrderBJ')
check(GroupTrainOrderByIdBJ(order_group, FOOTMAN), 'GroupTrainOrderByIdBJ')
DestroyGroup(order_group)
drop_location(order_loc)
drop_location(move_target)
print('[ok] 指令函数')

-- ===========================================================================
-- 十二、游戏缓存 / 哈希表
-- ===========================================================================
local cache = InitGameCacheBJ('bj-test.w3v')
check(cache ~= nil, 'InitGameCacheBJ')
eq(GetLastCreatedGameCacheBJ(), cache, 'GetLastCreatedGameCacheBJ')
StoreIntegerBJ(42, 'intKey', 'bj-mission', cache)
eq(GetStoredIntegerBJ('intKey', 'bj-mission', cache), 42, 'StoreIntegerBJ / GetStoredIntegerBJ')
StoreRealBJ(1.5, 'realKey', 'bj-mission', cache)
near(GetStoredRealBJ('realKey', 'bj-mission', cache), 1.5, 1e-6, 'StoreRealBJ / GetStoredRealBJ')
StoreBooleanBJ(true, 'boolKey', 'bj-mission', cache)
eq(GetStoredBooleanBJ('boolKey', 'bj-mission', cache), true, 'StoreBooleanBJ / GetStoredBooleanBJ')
StoreStringBJ('值', 'strKey', 'bj-mission', cache)
eq(GetStoredStringBJ('strKey', 'bj-mission', cache), '值', 'StoreStringBJ / GetStoredStringBJ')
check(HaveStoredValue('intKey', bj_GAMECACHE_INTEGER, 'bj-mission', cache), 'HaveStoredValue')
check(not HaveStoredValue('missing', bj_GAMECACHE_INTEGER, 'bj-mission', cache), 'HaveStoredValue 不存在')
FlushStoredMissionBJ('bj-mission', cache)
check(not HaveStoredValue('intKey', bj_GAMECACHE_INTEGER, 'bj-mission', cache), 'FlushStoredMissionBJ')
FlushGameCacheBJ(cache)
eq(SaveGameCacheBJ(cache), false, 'SaveGameCacheBJ（本地不支持存档，返回 false）')
drop_handle(cache)

local table_handle = InitHashtableBJ()
check(table_handle ~= nil, 'InitHashtableBJ')
eq(GetLastCreatedHashtableBJ(), table_handle, 'GetLastCreatedHashtableBJ')
SaveIntegerBJ(7, 1, 2, table_handle)
eq(LoadIntegerBJ(1, 2, table_handle), 7, 'SaveIntegerBJ / LoadIntegerBJ')
SaveRealBJ(2.5, 2, 2, table_handle)
near(LoadRealBJ(2, 2, table_handle), 2.5, 1e-6, 'SaveRealBJ / LoadRealBJ')
SaveBooleanBJ(true, 3, 2, table_handle)
eq(LoadBooleanBJ(3, 2, table_handle), true, 'SaveBooleanBJ / LoadBooleanBJ')
SaveStringBJ('文本', 4, 2, table_handle)
eq(LoadStringBJ(4, 2, table_handle), '文本', 'SaveStringBJ / LoadStringBJ')
check(HaveSavedValue(1, bj_HASHTABLE_INTEGER, 2, table_handle), 'HaveSavedValue')
check(not HaveSavedValue(9, bj_HASHTABLE_INTEGER, 2, table_handle), 'HaveSavedValue 不存在')
FlushChildHashtableBJ(2, table_handle)
check(not HaveSavedValue(1, bj_HASHTABLE_INTEGER, 2, table_handle), 'FlushChildHashtableBJ')
FlushParentHashtableBJ(table_handle)
drop_handle(table_handle)
print('[ok] 游戏缓存 / 哈希表函数')

-- ===========================================================================
-- 十三、字符串 / 循环索引 / 杂项 / Waygate
-- ===========================================================================
eq(GetHandleIdBJ(unit_a), GetHandleId(unit_a), 'GetHandleIdBJ')
eq(StringHashBJ('abcdef'), StringHash('abcdef'), 'StringHashBJ')
eq(StringIdentity('原样返回'), '原样返回', 'StringIdentity')
eq(SubStringBJ('abcdef', 2, 4), 'bcd', 'SubStringBJ')
eq(String2UnitIdBJ('hfoo'), fourCC('hfoo'), 'String2UnitIdBJ')
eq(UnitId2StringBJ(fourCC('hfoo')), 'hfoo', 'UnitId2StringBJ')
eq(UnitId2OrderIdBJ(fourCC('hfoo')), fourCC('hfoo'), 'UnitId2OrderIdBJ')
eq(String2OrderIdBJ('hfoo'), fourCC('hfoo'), 'String2OrderIdBJ')
eq(OrderId2StringBJ(fourCC('hfoo')), 'hfoo', 'OrderId2StringBJ（回退到单位 ID）')
eq(OrderId2StringBJ(fourCC('Aatk')), 'Aatk', 'OrderId2StringBJ（指令 ID）')

SetForLoopIndexA(5)
eq(GetForLoopIndexA(), 5, 'SetForLoopIndexA / GetForLoopIndexA')
SetForLoopIndexB(9)
eq(GetForLoopIndexB(), 9, 'SetForLoopIndexB / GetForLoopIndexB')

local old_tod = GetTimeOfDay()
SetTimeOfDay(12.0)
near(GetTimeOfDay(), 12.0, 1e-6, 'SetTimeOfDay / GetTimeOfDay')
SetTimeOfDay(old_tod)
InitBlizzard()
eq(GetIssuedOrderIdBJ(), 0, 'GetIssuedOrderIdBJ 无事件时为 0')
eq(GetAttackedUnitBJ(), nil, 'GetAttackedUnitBJ 无事件时为 null')
eq(GetKillingUnitBJ(), nil, 'GetKillingUnitBJ 无事件时为 null')
eq(GetDyingDestructable(), nil, 'GetDyingDestructable 无事件时为 null')
eq(GetLoadedUnitBJ(), nil, 'GetLoadedUnitBJ 无事件时为 null')
eq(GetTransportUnitBJ(), nil, 'GetTransportUnitBJ 无事件时为 null')

-- Waygate（本地只记录状态）
WaygateActivateBJ(false, unit_a)
check(not WaygateIsActiveBJ(unit_a), 'WaygateActivateBJ / WaygateIsActiveBJ')
WaygateActivateBJ(true, unit_a)
check(WaygateIsActiveBJ(unit_a), 'WaygateActivateBJ 重新激活')
local waygate_loc = Location(250.0, 250.0)
WaygateSetDestinationLocBJ(unit_a, waygate_loc)
local waygate_dest = WaygateGetDestinationLocBJ(unit_a)
near(GetLocationX(waygate_dest), 250.0, 1e-6, 'WaygateSetDestinationLocBJ / GetDestination X')
near(GetLocationY(waygate_dest), 250.0, 1e-6, 'WaygateSetDestinationLocBJ / GetDestination Y')
drop_location(waygate_dest)
drop_location(waygate_loc)

-- 玩家单位统计 / 清理：用 GetUnitsOfPlayerAll 把本脚本创建的单位全部移除
local cleanup_group = GetUnitsOfPlayerAll(p0)
local cleanup_units = group_to_list(cleanup_group)
for _, unit in ipairs(cleanup_units) do
    jass.RemoveUnit(unit)
end
DestroyGroup(cleanup_group)
local final_group = GetUnitsOfPlayerAll(p0)
eq(CountUnitsInGroup(final_group), 0, '测试单位已全部移除')
DestroyGroup(final_group)
drop_location(spawn_loc)
print('[ok] 字符串 / 循环索引 / 杂项函数')

-- ===========================================================================
-- 十四、覆盖检查：本脚本调用到的 jass.code 函数不能落到通用层
-- ===========================================================================
local stubs = sim.stubs(true, 500)
local code_stubs = {}
local common_stubs = {}
for _, record in ipairs(stubs) do
    if record.module == 'jass.code' then
        code_stubs[#code_stubs + 1] = record.name .. '×' .. record.count
    elseif record.module == 'jass.common' then
        common_stubs[#common_stubs + 1] = record.name .. '×' .. record.count
    end
end
if #code_stubs > 0 then
    fail('仍有 jass.code 函数落到通用层', table.concat(code_stubs, ', '))
end
checks = checks + 1
if #common_stubs > 0 then
    print('[warn] 本次调用到的未实现 jass.common: ' .. table.concat(common_stubs, ', '))
end

print(string.format('=== jass.code 自测通过：%d 项断言，jass.code 函数全部走实现 ===', checks))
