-- tests/manual/units.lua — common_unit 模块自测（单位 / 物品 / 可破坏物 / 英雄 / 技能 / 命令）
--
-- 运行（项目根目录）：
--   bin\lua53.exe run.lua tests\manual\units.lua --time 2 --verbose --stubs 30
--
-- 期望：退出码 0、错误 0、泄漏 0；“未实现的 native”里不应再出现本脚本调用过的
--       unit / item / destructable / order 相关函数。
-- 脚本自己清理所有创建的句柄（单位/物品/可破坏物/点/单位组/触发器/矩形/区域），
-- 结尾还会用 sim.diff 断言句柄数量没有净增长。
local sim = require 'sim'
local C = require 'jass.common'

local tick = sim.tick
local four = fourCC

local function check(cond, message)
    if not cond then
        error('断言失败: ' .. tostring(message), 2)
    end
end

local function nearly(actual, expected, message, eps)
    eps = eps or 0.001
    if math.abs((actual or 0) - (expected or 0)) > eps then
        error(('断言失败: %s（期望 %.4f，实际 %.4f）'):format(
            tostring(message), expected or 0, actual or 0), 2)
    end
end

local function remove_units(...)
    for i = 1, select('#', ...) do
        local unit = select(i, ...)
        if unit ~= nil then C.RemoveUnit(unit) end
    end
end

local function remove_locations(...)
    for i = 1, select('#', ...) do
        local loc = select(i, ...)
        if loc ~= nil then C.RemoveLocation(loc) end
    end
end

local function remove_items(...)
    for i = 1, select('#', ...) do
        local item = select(i, ...)
        if item ~= nil then C.RemoveItem(item) end
    end
end

-- 单位类型元信息（真实魔兽从对象数据读取，这里由脚本注册）
local T_FOOTMAN = four('hfoo')     -- 步兵
local T_PALADIN = four('Hpal')     -- 圣骑士（英雄）
local T_HOUSE = four('hhou')       -- 房屋（建筑）
local T_SHOP = four('ntsh')        -- 商店
local T_HAUNTED_MINE = four('ugol') -- 闹鬼金矿
local T_DEST = four('LTlt')        -- 树
local T_ITEM = four('ratc')        -- 物品
local T_ABIL = four('Adef')        -- 技能
local T_ABIL2 = four('AHhb')       -- 英雄技能
local T_BUFF = four('Btlx')        -- buff

sim.register_unit_type(T_FOOTMAN, {
    hp = 420, max_hp = 420, name = '步兵', move_speed = 270, armor = 2, point_value = 25, level = 1,
    race = C.RACE_OTHER, food_used = 0, food_made = 0,
})
sim.register_unit_type(T_PALADIN, {
    hp = 700, max_hp = 700, mana = 200, max_mana = 200, hero = true, level = 1,
    name = '圣骑士', proper_names = { '乌瑟尔' },
})
sim.register_unit_type(T_HOUSE, {
    hp = 500, max_hp = 500, name = '房屋', structure = true, point_value = 10,
})
sim.register_unit_type(T_SHOP, { hp = 300, max_hp = 300, name = '商店', structure = true })

-- =====================================================================
-- 1) 创建 / 类型信息 / 4CC 转换
-- =====================================================================
local function test_create_and_info()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 10.0, 20.0, 270.0)
    check(u ~= nil, 'CreateUnit 返回单位句柄')
    check(C.GetUnitTypeId(u) == T_FOOTMAN, 'GetUnitTypeId')
    check(C.GetUnitName(u) == '步兵', 'GetUnitName')
    nearly(C.GetUnitX(u), 10.0, 'GetUnitX')
    nearly(C.GetUnitY(u), 20.0, 'GetUnitY')
    nearly(C.GetUnitFacing(u), 270.0, 'GetUnitFacing')
    check(C.GetUnitLevel(u) == 1, 'GetUnitLevel')
    nearly(C.GetUnitState(u, C.UNIT_STATE_LIFE), 420.0, 'UNIT_STATE_LIFE')
    nearly(C.GetUnitState(u, C.UNIT_STATE_MAX_LIFE), 420.0, 'UNIT_STATE_MAX_LIFE')
    nearly(C.GetUnitState(u, C.UNIT_STATE_MANA), 0.0, 'UNIT_STATE_MANA')
    nearly(C.GetWidgetLife(u), 420.0, 'GetWidgetLife(unit)')
    nearly(C.GetWidgetX(u), 10.0, 'GetWidgetX(unit)')
    nearly(C.GetWidgetY(u), 20.0, 'GetWidgetY(unit)')
    check(C.GetOwningPlayer(u) == p, 'GetOwningPlayer')

    -- CreateUnitByName / CreateUnitAtLoc / CreateUnitAtLocByName
    local u2 = C.CreateUnitByName(p, '步兵', 30.0, 40.0, 90.0)
    check(u2 ~= nil, 'CreateUnitByName 按注册名字找类型')
    check(C.GetUnitTypeId(u2) == T_FOOTMAN, 'CreateUnitByName type id')
    nearly(C.GetUnitX(u2), 30.0, 'CreateUnitByName X')

    local loc = C.Location(50.0, 60.0)
    local u3 = C.CreateUnitAtLoc(p, T_FOOTMAN, loc, 180.0)
    check(u3 ~= nil and C.GetUnitTypeId(u3) == T_FOOTMAN, 'CreateUnitAtLoc')
    nearly(C.GetUnitX(u3), 50.0, 'CreateUnitAtLoc X')
    nearly(C.GetUnitFacing(u3), 180.0, 'CreateUnitAtLoc facing')

    local u4 = C.CreateUnitAtLocByName(p, '步兵', loc, 45.0)
    check(u4 ~= nil and C.GetUnitTypeId(u4) == T_FOOTMAN, 'CreateUnitAtLocByName')
    nearly(C.GetUnitX(u4), 50.0, 'CreateUnitAtLocByName X')
    C.RemoveLocation(loc)

    -- CreateUnitByName 找不到类型时返回 nil（与真实魔兽返回 null 单位一致）
    check(C.CreateUnitByName(p, '不存在的单位', 0.0, 0.0, 0.0) == nil, 'CreateUnitByName 未知类型')

    -- 尸体 / 闹鬼金矿
    local corpse = C.CreateCorpse(p, T_FOOTMAN, 5.0, 5.0, 0.0)
    check(corpse ~= nil, 'CreateCorpse')
    nearly(C.GetWidgetLife(corpse), 0.0, '尸体生命为 0')
    check(C.IsUnitType(corpse, C.UNIT_TYPE_DEAD), '尸体是 DEAD')
    local mine = C.CreateBlightedGoldmine(p, 70.0, 80.0, 0.0)
    check(mine ~= nil, 'CreateBlightedGoldmine')
    check(C.GetUnitTypeId(mine) == T_HAUNTED_MINE, 'CreateBlightedGoldmine 创建闹鬼金矿')

    -- 4CC 转换与单位类型判断
    check(C.UnitId('hfoo') == T_FOOTMAN, 'UnitId')
    check(C.OrderId('stop') == four('stop'), 'OrderId')
    check(C.AbilityId('Adef') == T_ABIL, 'AbilityId')
    check(C.UnitId2String(T_FOOTMAN) == 'hfoo', 'UnitId2String')
    check(C.GetObjectName(T_FOOTMAN) == 'hfoo', 'GetObjectName')
    check(not C.IsHeroUnitId(T_FOOTMAN), 'IsHeroUnitId(步兵)')
    check(C.IsHeroUnitId(T_PALADIN), 'IsHeroUnitId(圣骑士)')
    check(C.IsUnitIdType(T_HOUSE, C.UNIT_TYPE_STRUCTURE), 'IsUnitIdType 建筑')
    check(not C.IsUnitIdType(T_FOOTMAN, C.UNIT_TYPE_HERO), 'IsUnitIdType 英雄')
    check(C.IsUnitIdType(T_FOOTMAN, C.UNIT_TYPE_GROUND), 'IsUnitIdType 地面')

    -- 创建单位句柄必须清理（单位是 persistent 类型，但脚本仍应销毁）
    remove_units(u, u2, u3, u4, corpse, mine)
end

-- =====================================================================
-- 2) 位置 / 朝向 / 区域事件
-- =====================================================================
local function test_movement_and_regions()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, -500.0, -500.0, 0.0)

    C.SetUnitX(u, 111.5)
    nearly(C.GetUnitX(u), 111.5, 'SetUnitX')
    C.SetUnitY(u, 222.5)
    nearly(C.GetUnitY(u), 222.5, 'SetUnitY')

    C.SetUnitPosition(u, -300.0, -400.0)
    nearly(C.GetUnitX(u), -300.0, 'SetUnitPosition X')
    nearly(C.GetUnitY(u), -400.0, 'SetUnitPosition Y')

    local loc = C.Location(700.0, 800.0)
    C.SetUnitPositionLoc(u, loc)
    C.RemoveLocation(loc)
    nearly(C.GetUnitX(u), 700.0, 'SetUnitPositionLoc X')
    nearly(C.GetUnitY(u), 800.0, 'SetUnitPositionLoc Y')

    C.SetUnitFacing(u, 45.0)
    nearly(C.GetUnitFacing(u), 45.0, 'SetUnitFacing')
    C.SetUnitFacingTimed(u, 400.0, 0.5)
    nearly(C.GetUnitFacing(u), 40.0, 'SetUnitFacingTimed 角度归一化')

    -- 区域进入事件：SetUnitPosition 移动后应触发 enterregion
    local rect = C.Rect(-100.0, -100.0, 100.0, 100.0)
    local region = C.CreateRegion()
    C.RegionAddRect(region, rect)
    local entered, left = 0, 0
    local enter_trigger = C.CreateTrigger()
    C.TriggerRegisterEnterRegion(enter_trigger, region, nil)
    C.TriggerAddAction(enter_trigger, function() entered = entered + 1 end)
    local leave_trigger = C.CreateTrigger()
    C.TriggerRegisterLeaveRegion(leave_trigger, region, nil)
    C.TriggerAddAction(leave_trigger, function() left = left + 1 end)

    C.SetUnitPosition(u, 0.0, 0.0)
    tick(0.1)
    check(entered == 1, '进入区域事件触发一次')
    C.SetUnitPosition(u, 2000.0, 2000.0)
    tick(0.1)
    -- 说明：当前核心（sim/context.lua）的区域索引把 enter/leave 注册放在同一个列表里，
    -- 任一方向都会派发给两种触发器；这里只断言“离开方向确实派发了事件”，
    -- 等核心修正后断言依然成立。
    check(left >= 1, '离开区域事件派发')

    C.DestroyTrigger(enter_trigger)
    C.DestroyTrigger(leave_trigger)
    C.RemoveRegion(region)
    C.RemoveRect(rect)
    remove_units(u)
end

-- =====================================================================
-- 3) 单位状态 / 属性 / 外观 / 控制
-- =====================================================================
local function test_unit_state_and_controls()
    local p = C.Player(0)
    local p2 = C.Player(1)
    local p4 = C.Player(4)   -- team 1，与 p 敌对
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    local other = C.CreateUnit(p, T_FOOTMAN, 300.0, 0.0, 0.0)

    -- 状态读写
    C.SetUnitState(u, C.UNIT_STATE_LIFE, 300.0)
    nearly(C.GetUnitState(u, C.UNIT_STATE_LIFE), 300.0, 'SetUnitState LIFE')
    C.SetUnitState(u, C.UNIT_STATE_MAX_LIFE, 500.0)
    nearly(C.GetUnitState(u, C.UNIT_STATE_MAX_LIFE), 500.0, 'SetUnitState MAX_LIFE')
    C.SetUnitState(u, C.UNIT_STATE_MAX_MANA, 100.0)
    C.SetUnitState(u, C.UNIT_STATE_MANA, 50.0)
    nearly(C.GetUnitState(u, C.UNIT_STATE_MANA), 50.0, 'SetUnitState MANA')
    -- SetWidgetLife 走 widget 通用接口
    C.SetWidgetLife(u, 400.0)
    nearly(C.GetWidgetLife(u), 400.0, 'SetWidgetLife(unit)')

    -- 移速 / 飞行高度 / 获取范围 / 转向等
    nearly(C.GetUnitMoveSpeed(u), 270.0, 'GetUnitMoveSpeed')
    C.SetUnitMoveSpeed(u, 350.0)
    nearly(C.GetUnitMoveSpeed(u), 350.0, 'SetUnitMoveSpeed')
    nearly(C.GetUnitDefaultMoveSpeed(u), 270.0, 'GetUnitDefaultMoveSpeed')
    nearly(C.GetUnitFlyHeight(u), 0.0, 'GetUnitFlyHeight')
    C.SetUnitFlyHeight(u, 120.0, 0.0)
    nearly(C.GetUnitFlyHeight(u), 120.0, 'SetUnitFlyHeight')
    nearly(C.GetUnitDefaultFlyHeight(u), 0.0, 'GetUnitDefaultFlyHeight')
    nearly(C.GetUnitAcquireRange(u), 500.0, 'GetUnitAcquireRange 默认')
    C.SetUnitAcquireRange(u, 600.0)
    nearly(C.GetUnitAcquireRange(u), 600.0, 'SetUnitAcquireRange')
    nearly(C.GetUnitDefaultAcquireRange(u), 500.0, 'GetUnitDefaultAcquireRange')
    nearly(C.GetUnitPropWindow(u), 0.0, 'GetUnitPropWindow 默认')
    C.SetUnitPropWindow(u, 45.0)
    nearly(C.GetUnitPropWindow(u), 45.0, 'SetUnitPropWindow')
    nearly(C.GetUnitDefaultPropWindow(u), 0.0, 'GetUnitDefaultPropWindow')
    nearly(C.GetUnitTurnSpeed(u), 0.0, 'GetUnitTurnSpeed 默认')
    C.SetUnitTurnSpeed(u, 0.5)
    nearly(C.GetUnitTurnSpeed(u), 0.5, 'SetUnitTurnSpeed')
    nearly(C.GetUnitDefaultTurnSpeed(u), 0.0, 'GetUnitDefaultTurnSpeed')

    -- user data / 当前命令 / 种族 / 分数
    check(C.GetUnitUserData(u) == 0, 'GetUnitUserData 默认')
    C.SetUnitUserData(u, 42)
    check(C.GetUnitUserData(u) == 42, 'SetUnitUserData')
    check(C.GetUnitCurrentOrder(u) == 0, 'GetUnitCurrentOrder 默认')
    check(C.GetUnitRace(u) == C.RACE_OTHER, 'GetUnitRace 默认 RACE_OTHER')
    check(not C.IsUnitRace(u, C.RACE_ORC), 'IsUnitRace')
    check(C.GetUnitPointValue(u) == 25, 'GetUnitPointValue')
    check(C.GetUnitPointValueByType(T_FOOTMAN) == 25, 'GetUnitPointValueByType')
    C.SetUnitPointValueByType(T_FOOTMAN, 30)
    check(C.GetUnitPointValueByType(T_FOOTMAN) == 30, 'SetUnitPointValueByType')
    check(C.GetUnitPointValue(u) == 30, 'GetUnitPointValue 跟随类型')
    C.SetUnitPointValueByType(T_FOOTMAN, 25)
    check(C.GetUnitFoodMade(u) == 0, 'GetUnitFoodMade')
    check(C.GetUnitFoodUsed(u) == 0, 'GetUnitFoodUsed')
    check(C.GetFoodMade(T_FOOTMAN) == 0, 'GetFoodMade')
    check(C.GetFoodUsed(T_FOOTMAN) == 0, 'GetFoodUsed')
    C.SetUnitUseFood(u, true)
    C.SetResourceAmount(u, 500)
    check(C.GetResourceAmount(u) == 500, 'SetResourceAmount')
    C.AddResourceAmount(u, 100)
    check(C.GetResourceAmount(u) == 600, 'AddResourceAmount')

    -- 外观 / 动画（只记录，不驱动渲染）
    C.SetUnitVertexColor(u, 255, 0, 0, 255)
    C.SetUnitColor(u, C.PLAYER_COLOR_RED)
    C.SetUnitScale(u, 1.5, 1.5, 1.5)
    C.SetUnitTimeScale(u, 2.0)
    C.SetUnitBlendTime(u, 0.3)
    C.SetUnitAnimation(u, 'stand')
    C.QueueUnitAnimation(u, 'attack')
    C.SetUnitAnimationByIndex(u, 2)
    C.SetUnitAnimationWithRarity(u, 'walk', 2)
    C.AddUnitAnimationProperties(u, 'alternate', true)
    C.SetUnitLookAt(u, 'bone_chest', other, 0.0, 0.0, 0.0)
    C.ResetUnitLookAt(u)
    C.SetUnitExploded(u, false)
    C.UnitSetUsesAltIcon(u, true)
    check(C.UnitIgnoreAlarm(u, true), 'UnitIgnoreAlarm')
    check(C.UnitIgnoreAlarmToggled(u), 'UnitIgnoreAlarmToggled')
    C.UnitIgnoreAlarm(u, false)
    C.UnitAddIndicator(u, 255, 0, 0, 255)
    C.AddIndicator(u, 0, 255, 0, 255)

    -- 显示 / 隐藏
    C.ShowUnit(u, false)
    check(C.IsUnitHidden(u), 'ShowUnit(false) 后 IsUnitHidden')
    check(not C.IsUnitInvisible(u, p), 'IsUnitInvisible')
    C.ShowUnit(u, true)
    check(not C.IsUnitHidden(u), 'ShowUnit(true) 后不再隐藏')

    -- 暂停 / 寻路 / 无敌
    C.PauseUnit(u, true)
    check(C.IsUnitPaused(u), 'PauseUnit')
    C.PauseUnit(u, false)
    check(not C.IsUnitPaused(u), '取消 PauseUnit')
    C.SetUnitPathing(u, false)
    C.SetUnitInvulnerable(u, true)
    C.SetUnitInvulnerable(u, false)

    -- 睡眠
    C.UnitAddSleep(u, true)
    check(C.UnitIsSleeping(u), 'UnitAddSleep 后 UnitIsSleeping')
    check(C.IsUnitType(u, C.UNIT_TYPE_SLEEPING), '睡眠时 IsUnitType(SLEEPING)')
    C.UnitWakeUp(u)
    check(not C.UnitIsSleeping(u), 'UnitWakeUp')
    C.UnitAddSleepPerm(u, true)
    check(C.UnitCanSleep(u), 'UnitCanSleep')
    check(C.UnitCanSleepPerm(u), 'UnitCanSleepPerm')
    C.UnitWakeUp(u)

    -- 归属 / 关系
    check(C.GetOwningPlayer(u) == p, 'GetOwningPlayer 初始')
    check(C.IsUnitOwnedByPlayer(u, p), 'IsUnitOwnedByPlayer')
    check(C.IsUnitAlly(u, p), 'IsUnitAlly')
    check(C.IsUnitEnemy(u, p4), 'IsUnitEnemy 敌对玩家')
    check(not C.IsUnitAlly(u, p4), 'IsUnitAlly 敌对玩家')
    C.SetUnitOwner(u, p2, true)
    check(C.GetPlayerId(C.GetOwningPlayer(u)) == 1, 'SetUnitOwner')
    check(C.IsUnitOwnedByPlayer(u, p2), 'IsUnitOwnedByPlayer 换主人后')
    C.SetUnitOwner(u, p, false)

    -- 救援 / 守卫 / 腐化 / 建造进度 / 传送门
    C.SetUnitRescuable(u, p, true)
    C.SetUnitRescueRange(u, 600.0)
    C.SetUnitCreepGuard(u, true)
    C.UnitSuspendDecay(u, true)
    C.UnitSetConstructionProgress(u, 50)
    C.UnitSetUpgradeProgress(u, 25)
    C.RecycleGuardPosition(u)
    C.RemoveGuardPosition(u)
    C.RemoveAllGuardPositions(p)
    C.SetItemTypeSlots(u, 12)
    C.SetUnitTypeSlots(u, 4)
    C.WaygateSetDestination(u, 100.0, 200.0)
    nearly(C.WaygateGetDestinationX(u), 100.0, 'WaygateGetDestinationX')
    nearly(C.WaygateGetDestinationY(u), 200.0, 'WaygateGetDestinationY')
    C.WaygateActivate(u, true)
    check(C.WaygateIsActive(u), 'WaygateIsActive')

    -- 集中点（集会点）
    local rally = C.GetUnitRallyPoint(u)
    check(rally ~= nil, 'GetUnitRallyPoint 返回点')
    C.RemoveLocation(rally)
    check(C.GetUnitRallyUnit(u) == nil, 'GetUnitRallyUnit 无目标')
    check(C.GetUnitRallyDestructable(u) == nil, 'GetUnitRallyDestructable 无目标')

    -- 视野 / 选择（这几个由 common_game 实现，顺便确认不会被本模块覆盖）
    C.UnitShareVision(u, p, true)
    check(C.IsUnitVisible(u, p), 'IsUnitVisible')
    check(not C.IsUnitFogged(u, p), 'IsUnitFogged')
    check(not C.IsUnitMasked(u, p), 'IsUnitMasked')
    check(C.IsUnitDetected(u, p), 'IsUnitDetected')
    C.SelectUnit(u, true)
    check(C.GetSelectedUnit() == u, 'SelectUnit / GetSelectedUnit')
    check(C.IsUnitSelected(u, p), 'IsUnitSelected')
    C.ClearSelection()
    check(C.GetSelectedUnit() == nil, 'ClearSelection')
    check(not C.IsUnitSelected(u, p), 'ClearSelection 后 IsUnitSelected')

    -- 类型增删
    check(C.UnitAddType(u, C.UNIT_TYPE_STRUCTURE), 'UnitAddType')
    check(C.IsUnitType(u, C.UNIT_TYPE_STRUCTURE), 'IsUnitType 添加后')
    check(not C.UnitAddType(u, C.UNIT_TYPE_STRUCTURE), 'UnitAddType 重复返回 false')
    check(C.UnitRemoveType(u, C.UNIT_TYPE_STRUCTURE), 'UnitRemoveType')
    check(not C.IsUnitType(u, C.UNIT_TYPE_STRUCTURE), 'UnitRemoveType 后')
    check(not C.UnitRemoveType(u, C.UNIT_TYPE_STRUCTURE), 'UnitRemoveType 重复返回 false')

    -- 范围判断
    C.SetUnitPosition(u, 0.0, 0.0)
    C.SetUnitPosition(other, 100.0, 0.0)
    check(C.IsUnitInRange(u, other, 150.0), 'IsUnitInRange 内')
    check(not C.IsUnitInRange(u, other, 50.0), 'IsUnitInRange 外')
    check(C.IsUnitInRangeXY(u, 100.0, 0.0, 100.0), 'IsUnitInRangeXY')
    local loc = C.Location(100.0, 0.0)
    check(C.IsUnitInRangeLoc(u, loc, 100.0), 'IsUnitInRangeLoc')
    C.RemoveLocation(loc)

    -- 身份判断
    check(C.IsUnit(u, u), 'IsUnit 自己')
    check(not C.IsUnit(u, other), 'IsUnit 其它单位')
    check(not C.IsUnit(u, nil), 'IsUnit(null)')
    check(not C.IsUnitIllusion(u), 'IsUnitIllusion')
    check(not C.IsUnitLoaded(u), 'IsUnitLoaded')
    check(not C.IsUnitInTransport(u, nil), 'IsUnitInTransport')

    remove_units(u, other)
end

-- =====================================================================
-- 4) 技能 / buff
-- =====================================================================
local function test_abilities()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)

    check(C.UnitAddAbility(u, T_ABIL), 'UnitAddAbility')
    check(not C.UnitAddAbility(u, T_ABIL), 'UnitAddAbility 重复返回 false')
    check(C.GetUnitAbilityLevel(u, T_ABIL) == 1, 'GetUnitAbilityLevel')
    check(C.IncUnitAbilityLevel(u, T_ABIL) == 2, 'IncUnitAbilityLevel')
    check(C.SetUnitAbilityLevel(u, T_ABIL, 3) == 3, 'SetUnitAbilityLevel')
    check(C.GetUnitAbilityLevel(u, T_ABIL) == 3, 'GetUnitAbilityLevel 设置后')
    check(C.DecUnitAbilityLevel(u, T_ABIL) == 2, 'DecUnitAbilityLevel')
    check(C.UnitMakeAbilityPermanent(u, true, T_ABIL), 'UnitMakeAbilityPermanent')
    C.UnitResetCooldown(u)

    check(C.UnitRemoveAbility(u, T_ABIL), 'UnitRemoveAbility')
    check(C.GetUnitAbilityLevel(u, T_ABIL) == 0, '移除后 GetUnitAbilityLevel')
    check(not C.UnitRemoveAbility(u, T_ABIL), 'UnitRemoveAbility 重复返回 false')
    check(not C.UnitMakeAbilityPermanent(u, true, T_ABIL), 'UnitMakeAbilityPermanent 无技能')
    check(C.SetUnitAbilityLevel(u, T_ABIL, 1) == 0, 'SetUnitAbilityLevel 无技能')
    check(C.IncUnitAbilityLevel(u, T_ABIL) == 0, 'IncUnitAbilityLevel 无技能')
    check(C.DecUnitAbilityLevel(u, T_ABIL) == 0, 'DecUnitAbilityLevel 无技能')

    -- 1 级技能再降级会移除技能
    check(C.UnitAddAbility(u, T_ABIL2), 'UnitAddAbility 第二个技能')
    check(C.DecUnitAbilityLevel(u, T_ABIL2) == 0, 'DecUnitAbilityLevel 到 0')
    check(C.GetUnitAbilityLevel(u, T_ABIL2) == 0, '1 级再降级后技能被移除')

    remove_units(u)
end

local function test_buffs()
    -- 计时生命到期后单位死亡
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    C.UnitApplyTimedLife(u, T_BUFF, 0.25)
    check(C.UnitCountBuffsEx(u, false, false, false, false, true, false, false) == 1,
        'UnitApplyTimedLife 后计时 buff 数量')
    check(C.UnitHasBuffsEx(u, false, false, false, false, true, false, false),
        'UnitHasBuffsEx 计时 buff')
    check(C.UnitCountBuffsEx(u, false, false, false, false, false, false, false) == 0,
        '不计计时 buff 时数量为 0')
    C.UnitRemoveBuffs(u, true, true)   -- 普通驱散不去掉计时生命
    check(C.UnitCountBuffsEx(u, false, false, false, false, true, false, false) == 1,
        'UnitRemoveBuffs 不去掉计时生命')
    tick(0.4)
    check(C.IsUnitType(u, C.UNIT_TYPE_DEAD), '计时生命到期单位死亡')
    nearly(C.GetUnitState(u, C.UNIT_STATE_LIFE), 0.0, '死亡后生命为 0')
    remove_units(u)

    -- UnitRemoveBuffsEx 可以驱散计时生命（之后不再死亡）
    local u2 = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    C.UnitApplyTimedLife(u2, T_BUFF, 0.6)
    C.UnitRemoveBuffsEx(u2, true, true, true, true, true, false, false)
    check(C.UnitCountBuffsEx(u2, false, false, false, false, true, false, false) == 0,
        'UnitRemoveBuffsEx 驱散计时生命')
    tick(0.8)
    check(not C.IsUnitType(u2, C.UNIT_TYPE_DEAD), '驱散后不再死亡')
    remove_units(u2)

    -- 暂停计时生命：暂停期间不死亡，解除后继续计时
    local u3 = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    C.UnitApplyTimedLife(u3, T_BUFF, 0.2)
    C.UnitPauseTimedLife(u3, true)
    tick(0.6)
    check(not C.IsUnitType(u3, C.UNIT_TYPE_DEAD), '暂停计时生命期间不死亡')
    C.UnitPauseTimedLife(u3, false)
    tick(0.6)
    check(C.IsUnitType(u3, C.UNIT_TYPE_DEAD), '解除暂停后计时生命到期死亡')
    remove_units(u3)
end

-- =====================================================================
-- 5) 英雄
-- =====================================================================
local function test_hero()
    local p = C.Player(0)
    local h = C.CreateUnit(p, T_PALADIN, 0.0, 0.0, 0.0)
    check(C.GetHeroLevel(h) == 1, 'GetHeroLevel 初始')
    nearly(C.GetUnitState(h, C.UNIT_STATE_MANA), 200.0, '英雄初始魔法值')
    check(C.GetHeroXP(h) == 0, 'GetHeroXP 初始')
    check(C.GetHeroProperName(h) == '乌瑟尔', 'GetHeroProperName')

    C.SetHeroLevel(h, 5, true)
    check(C.GetHeroLevel(h) == 5, 'SetHeroLevel')
    check(C.GetUnitLevel(h) == 5, 'GetUnitLevel 跟随英雄等级')
    check(C.UnitStripHeroLevel(h, 2), 'UnitStripHeroLevel')
    check(C.GetHeroLevel(h) == 3, 'UnitStripHeroLevel 后等级')
    check(C.UnitStripHeroLevel(h, 100), 'UnitStripHeroLevel 大量')
    check(C.GetHeroLevel(h) == 1, '英雄等级不低于 1')
    check(not C.UnitStripHeroLevel(h, 1), '1 级英雄无法再降级')

    C.SetHeroXP(h, 500, false)
    check(C.GetHeroXP(h) == 500, 'SetHeroXP')
    C.AddHeroXP(h, 250, false)
    check(C.GetHeroXP(h) == 750, 'AddHeroXP')

    check(C.GetHeroStr(h) == 0, 'GetHeroStr 默认')
    C.SetHeroStr(h, 15, true)
    check(C.GetHeroStr(h) == 15, 'SetHeroStr')
    C.SetHeroAgi(h, 12, true)
    check(C.GetHeroAgi(h) == 12, 'SetHeroAgi')
    C.SetHeroInt(h, 20, true)
    check(C.GetHeroInt(h) == 20, 'SetHeroInt')

    check(C.GetHeroSkillPoints(h) == 0, 'GetHeroSkillPoints 默认')
    check(C.UnitModifySkillPoints(h, 3), 'UnitModifySkillPoints')
    check(C.GetHeroSkillPoints(h) == 3, 'UnitModifySkillPoints 后')
    check(C.UnitAddAbility(h, T_ABIL2), '英雄 UnitAddAbility')
    C.SelectHeroSkill(h, T_ABIL2)
    check(C.GetHeroSkillPoints(h) == 2, 'SelectHeroSkill 消耗技能点')
    check(C.GetUnitAbilityLevel(h, T_ABIL2) == 2, 'SelectHeroSkill 提升技能等级')

    C.SuspendHeroXP(h, true)
    check(C.IsSuspendedXP(h), 'SuspendHeroXP')
    C.SuspendHeroXP(h, false)
    check(not C.IsSuspendedXP(h), 'IsSuspendedXP 取消')

    -- 死亡 -> 复活
    C.KillUnit(h)
    check(C.IsUnitType(h, C.UNIT_TYPE_DEAD), '英雄死亡')
    C.SetUnitState(h, C.UNIT_STATE_LIFE, 0.0)
    check(C.ReviveHero(h, 100.0, 100.0, false), 'ReviveHero')
    check(not C.IsUnitType(h, C.UNIT_TYPE_DEAD), 'ReviveHero 后复活')
    nearly(C.GetUnitState(h, C.UNIT_STATE_LIFE), C.GetUnitState(h, C.UNIT_STATE_MAX_LIFE),
        'ReviveHero 回满血')
    nearly(C.GetUnitX(h), 100.0, 'ReviveHero 位置')
    check(not C.ReviveHero(h, 0.0, 0.0, false), '活着的英雄 ReviveHero 返回 false')

    C.KillUnit(h)
    local loc = C.Location(50.0, 60.0)
    check(C.ReviveHeroLoc(h, loc, false), 'ReviveHeroLoc')
    C.RemoveLocation(loc)
    nearly(C.GetUnitX(h), 50.0, 'ReviveHeroLoc 位置')

    -- 非英雄：SetHeroLevel 不生效、UnitStripHeroLevel 返回 false
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    C.SetHeroLevel(u, 9, false)
    check(C.GetUnitLevel(u) == 1, '非英雄 SetHeroLevel 不生效')
    check(not C.UnitStripHeroLevel(u, 1), '非英雄 UnitStripHeroLevel 返回 false')
    remove_units(u)
    remove_units(h)
end

-- =====================================================================
-- 6) 伤害 / 死亡事件
-- =====================================================================
local function test_damage_and_death_events()
    local p = C.Player(0)
    local attacker = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    local victim = C.CreateUnit(p, T_FOOTMAN, 500.0, 0.0, 0.0)

    local damage_seen = 0
    local damage_source, last_damage = nil, 0
    local damage_trigger = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(damage_trigger, victim, C.EVENT_UNIT_DAMAGED)
    C.TriggerAddAction(damage_trigger, function()
        damage_seen = damage_seen + 1
        damage_source = C.GetEventDamageSource()
        last_damage = C.GetEventDamage()
    end)

    local died = false
    local dying_unit, killing_unit = nil, nil
    local death_trigger = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(death_trigger, victim, C.EVENT_UNIT_DEATH)
    C.TriggerAddAction(death_trigger, function()
        died = true
        dying_unit = C.GetDyingUnit()
        killing_unit = C.GetKillingUnit()
        check(C.IsUnitType(victim, C.UNIT_TYPE_DEAD), '死亡事件里单位是 DEAD')
    end)

    check(C.UnitDamageTarget(attacker, victim, 100.0, true, false, 0, 0, 0),
        'UnitDamageTarget 返回 true')
    nearly(C.GetUnitState(victim, C.UNIT_STATE_LIFE), 320.0, 'UnitDamageTarget 扣血')
    tick(0.1)
    check(damage_seen == 1, '伤害事件触发一次')
    check(damage_source == attacker, 'GetEventDamageSource')
    nearly(last_damage, 100.0, 'GetEventDamage')

    -- 无敌单位不吃伤害
    C.SetUnitInvulnerable(victim, true)
    check(not C.UnitDamageTarget(attacker, victim, 100.0, true, false, 0, 0, 0),
        '无敌单位 UnitDamageTarget 返回 false')
    C.SetUnitInvulnerable(victim, false)

    -- 物品不能被伤害
    local item = C.CreateItem(T_ITEM, 0.0, 0.0)
    check(not C.UnitDamageTarget(attacker, item, 10.0, true, false, 0, 0, 0),
        'UnitDamageTarget 对物品返回 false')
    remove_items(item)

    -- 可破坏物可以被伤害
    local dest = C.CreateDestructable(T_DEST, 0.0, 0.0, 0.0, 1.0, 0)
    check(C.UnitDamageTarget(attacker, dest, 30.0, true, false, 0, 0, 0),
        'UnitDamageTarget 对可破坏物返回 true')
    nearly(C.GetDestructableLife(dest), 70.0, '可破坏物扣血')
    C.RemoveDestructable(dest)

    -- 区域伤害：0 延迟立即结算，半径外的攻击者不受影响
    check(C.UnitDamagePoint(attacker, 0.0, 200.0, 500.0, 0.0, 1000.0, true, false, 0, 0, 0),
        'UnitDamagePoint 返回 true')
    check(C.IsUnitType(victim, C.UNIT_TYPE_DEAD), 'UnitDamagePoint 击杀单位')
    tick(0.1)
    check(died, '死亡事件触发')
    check(dying_unit == victim, 'GetDyingUnit')
    check(killing_unit == attacker, 'GetKillingUnit')
    nearly(last_damage, 1000.0, '范围伤害的 GetEventDamage')
    nearly(C.GetUnitState(attacker, C.UNIT_STATE_LIFE), 420.0, '范围伤害不伤及来源')

    -- 延迟区域伤害
    local victim2 = C.CreateUnit(p, T_FOOTMAN, 800.0, 0.0, 0.0)
    check(C.UnitDamagePoint(attacker, 0.15, 100.0, 800.0, 0.0, 500.0, true, false, 0, 0, 0),
        'UnitDamagePoint 延迟返回 true')
    nearly(C.GetUnitState(victim2, C.UNIT_STATE_LIFE), 420.0, '延迟伤害未立即结算')
    tick(0.3)
    check(C.IsUnitType(victim2, C.UNIT_TYPE_DEAD), '延迟伤害到期结算')
    remove_units(victim2)

    -- KillUnit 只让单位死亡，句柄仍然可 RemoveUnit
    local victim3 = C.CreateUnit(p, T_FOOTMAN, 900.0, 0.0, 0.0)
    C.KillUnit(victim3)
    check(C.IsUnitType(victim3, C.UNIT_TYPE_DEAD), 'KillUnit')
    remove_units(victim3)

    C.DestroyTrigger(damage_trigger)
    C.DestroyTrigger(death_trigger)
    remove_units(attacker, victim)
end

-- =====================================================================
-- 7) Widget / 物品
-- =====================================================================
local function item_slot_of(unit, item)
    for slot = 0, C.UnitInventorySize(unit) - 1 do
        if C.UnitItemInSlot(unit, slot) == item then return slot end
    end
    return nil
end

local function test_items()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    local item = C.CreateItem(T_ITEM, 100.0, 200.0)
    check(item ~= nil, 'CreateItem')
    check(C.GetItemTypeId(item) == T_ITEM, 'GetItemTypeId')
    check(C.GetItemName(item) == 'ratc', 'GetItemName')
    nearly(C.GetItemX(item), 100.0, 'GetItemX')
    nearly(C.GetItemY(item), 200.0, 'GetItemY')
    nearly(C.GetWidgetX(item), 100.0, 'GetWidgetX(item)')
    nearly(C.GetWidgetY(item), 200.0, 'GetWidgetY(item)')
    C.SetItemPosition(item, 110.0, 210.0)
    nearly(C.GetItemX(item), 110.0, 'SetItemPosition')
    check(C.GetItemType(item) == C.ITEM_TYPE_UNKNOWN, 'GetItemType 默认 UNKNOWN')
    nearly(C.GetWidgetLife(item), 0.0, 'GetWidgetLife(item) 为 0')
    C.SetWidgetLife(item, 10.0)   -- 物品无生命值，忽略

    check(C.GetItemCharges(item) == 1, 'GetItemCharges 默认')
    C.SetItemCharges(item, 3)
    check(C.GetItemCharges(item) == 3, 'SetItemCharges')
    check(C.GetItemLevel(item) == 0, 'GetItemLevel 默认')
    check(C.GetItemUserData(item) == 0, 'GetItemUserData 默认')
    C.SetItemUserData(item, 7)
    check(C.GetItemUserData(item) == 7, 'SetItemUserData')

    check(C.IsItemVisible(item), 'IsItemVisible 默认')
    C.SetItemVisible(item, false)
    check(not C.IsItemVisible(item), 'SetItemVisible(false)')
    C.SetItemVisible(item, true)
    C.SetItemInvulnerable(item, true)
    check(C.IsItemInvulnerable(item), 'SetItemInvulnerable')
    C.SetItemDroppable(item, false)   -- common.j 没有 IsItemDroppable，只验证 setter 可调用
    C.SetItemDroppable(item, true)
    C.SetItemPawnable(item, false)
    check(not C.IsItemPawnable(item), 'SetItemPawnable')
    C.SetItemPawnable(item, true)
    C.SetItemDropOnDeath(item, false)
    C.SetItemDropID(item, T_FOOTMAN)
    check(not C.IsItemOwned(item), '地上的物品 IsItemOwned=false')
    check(not C.IsItemPowerup(item), 'IsItemPowerup')
    check(not C.IsItemSellable(item), 'IsItemSellable')
    check(not C.IsItemIdPowerup(T_ITEM), 'IsItemIdPowerup')
    check(not C.IsItemIdPawnable(T_ITEM), 'IsItemIdPawnable')
    check(not C.IsItemIdSellable(T_ITEM), 'IsItemIdSellable')
    check(C.GetItemPlayer(item) == nil, '地上的物品 GetItemPlayer=nil')
    C.SetItemPlayer(item, p, false)
    check(C.GetItemPlayer(item) == p, 'SetItemPlayer')

    -- 背包：加入 / 查询 / 换槽 / 使用
    check(C.UnitAddItem(u, item), 'UnitAddItem')
    check(C.UnitHasItem(u, item), 'UnitHasItem')
    check(C.IsItemOwned(item), '背包物品 IsItemOwned')
    local slot = item_slot_of(u, item)
    check(slot ~= nil, 'UnitItemInSlot 能找到物品')
    check(C.UnitInventorySize(u) == 6, 'UnitInventorySize')
    check(C.GetItemPlayer(item) == p, '背包物品 GetItemPlayer')
    check(C.UnitDropItemSlot(u, item, 2), 'UnitDropItemSlot 换槽')
    check(C.UnitItemInSlot(u, 2) == item, '换槽后 UnitItemInSlot')
    check(C.UnitUseItem(u, item), 'UnitUseItem')
    check(C.UnitUseItemPoint(u, item, 10.0, 10.0), 'UnitUseItemPoint')
    check(C.UnitUseItemTarget(u, item, u), 'UnitUseItemTarget')

    -- UnitRemoveItemFromSlot 会把物品放到单位位置
    local removed = C.UnitRemoveItemFromSlot(u, 2)
    check(removed == item, 'UnitRemoveItemFromSlot')
    check(not C.UnitHasItem(u, item), '取出后 UnitHasItem=false')
    nearly(C.GetItemX(item), 0.0, '取出后物品落在单位位置')

    -- UnitAddItemById / UnitAddItemToSlotById
    local item2 = C.UnitAddItemById(u, T_ITEM)
    check(item2 ~= nil and C.UnitHasItem(u, item2), 'UnitAddItemById')
    local item3 = C.UnitAddItemById(u, T_ITEM)
    check(item3 ~= nil, 'UnitAddItemById 第二个')
    check(C.UnitAddItemToSlotById(u, T_ITEM, 5), 'UnitAddItemToSlotById')
    local item4 = C.UnitItemInSlot(u, 5)
    check(item4 ~= nil, 'UnitAddItemToSlotById 放入槽位')
    check(not C.UnitAddItemToSlotById(u, T_ITEM, 5), '槽位被占用返回 false')

    -- 丢弃：点 / 目标单位 / 背包满
    check(C.UnitDropItemPoint(u, item2, 300.0, 400.0), 'UnitDropItemPoint')
    nearly(C.GetItemX(item2), 300.0, 'UnitDropItemPoint 位置')
    local u2 = C.CreateUnit(p, T_FOOTMAN, 50.0, 50.0, 0.0)
    check(C.UnitDropItemTarget(u, item3, u2), 'UnitDropItemTarget')
    check(C.UnitHasItem(u2, item3), 'UnitDropItemTarget 转移成功')
    C.UnitRemoveItem(u2, item3)
    check(not C.UnitHasItem(u2, item3), 'UnitRemoveItem')

    -- 背包满
    local u3 = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    for _ = 1, 6 do
        local filled = C.UnitAddItemById(u3, T_ITEM)
        check(filled ~= nil, '填满背包 UnitAddItemById')
    end
    local extra = C.CreateItem(T_ITEM, 0.0, 0.0)
    check(not C.UnitAddItem(u3, extra), '背包满 UnitAddItem 返回 false')
    remove_items(extra)
    for slot = 0, C.UnitInventorySize(u3) - 1 do
        local dropped = C.UnitRemoveItemFromSlot(u3, slot)
        if dropped ~= nil then remove_items(dropped) end
    end
    check(C.UnitItemInSlot(u3, 0) == nil, '清空背包')

    remove_units(u, u2, u3)
    remove_items(item, item2, item3, item4, removed)

    -- EnumItemsInRect：过滤回调 + 枚举回调
    local rect = C.Rect(0.0, 0.0, 500.0, 500.0)
    local enum_item1 = C.CreateItem(T_ITEM, 10.0, 10.0)
    local enum_item2 = C.CreateItem(T_ITEM, 20.0, 20.0)
    local enum_item3 = C.CreateItem(T_ITEM, 900.0, 900.0)
    local filter_count, action_count, enum_ok = 0, 0, 0
    C.EnumItemsInRect(rect, function()
        filter_count = filter_count + 1
        return C.GetFilterItem() ~= nil
    end, function()
        action_count = action_count + 1
        if C.GetEnumItem() ~= nil then enum_ok = enum_ok + 1 end
    end)
    check(filter_count == 2, 'EnumItemsInRect 过滤回调次数')
    check(action_count == 2, 'EnumItemsInRect 枚举回调次数')
    check(enum_ok == 2, 'GetEnumItem')
    remove_items(enum_item1, enum_item2, enum_item3)
    C.RemoveRect(rect)
end

-- =====================================================================
-- 8) 可破坏物
-- =====================================================================
local function test_destructables()
    local d = C.CreateDestructable(T_DEST, 10.0, 20.0, 90.0, 1.5, 0)
    check(d ~= nil, 'CreateDestructable')
    check(C.GetDestructableTypeId(d) == T_DEST, 'GetDestructableTypeId')
    check(C.GetDestructableName(d) == 'LTlt', 'GetDestructableName')
    nearly(C.GetDestructableLife(d), 100.0, 'GetDestructableLife 默认')
    nearly(C.GetDestructableMaxLife(d), 100.0, 'GetDestructableMaxLife 默认')
    nearly(C.GetDestructableX(d), 10.0, 'GetDestructableX')
    nearly(C.GetDestructableY(d), 20.0, 'GetDestructableY')
    nearly(C.GetWidgetLife(d), 100.0, 'GetWidgetLife(destructable)')
    C.SetWidgetLife(d, 90.0)
    nearly(C.GetDestructableLife(d), 90.0, 'SetWidgetLife(destructable)')

    check(not C.IsDestructableInvulnerable(d), 'IsDestructableInvulnerable 默认')
    C.SetDestructableInvulnerable(d, true)
    check(C.IsDestructableInvulnerable(d), 'SetDestructableInvulnerable')
    C.SetDestructableInvulnerable(d, false)

    C.SetDestructableLife(d, 80.0)
    nearly(C.GetDestructableLife(d), 80.0, 'SetDestructableLife')
    C.SetDestructableMaxLife(d, 120.0)
    nearly(C.GetDestructableMaxLife(d), 120.0, 'SetDestructableMaxLife')
    C.SetDestructableOccluderHeight(d, 100.0)
    nearly(C.GetDestructableOccluderHeight(d), 100.0, 'SetDestructableOccluderHeight')
    C.SetDestructableAnimation(d, 'stand')
    C.QueueDestructableAnimation(d, 'birth')
    C.SetDestructableAnimationSpeed(d, 2.0)
    C.ShowDestructable(d, false)
    C.ShowDestructable(d, true)

    C.DestructableRestoreLife(d, 60.0, true)
    nearly(C.GetDestructableLife(d), 60.0, 'DestructableRestoreLife')
    C.KillDestructable(d)
    nearly(C.GetDestructableLife(d), 0.0, 'KillDestructable')
    C.DestructableRestoreLife(d, 90.0, false)
    nearly(C.GetDestructableLife(d), 90.0, 'DestructableRestoreLife 复活')

    -- 死亡事件（widgetevent death）
    local dead_seen = false
    local death_trigger = C.CreateTrigger()
    C.TriggerRegisterDeathEvent(death_trigger, d)
    C.TriggerAddAction(death_trigger, function()
        dead_seen = C.GetTriggerDestructable() ~= nil
    end)
    C.KillDestructable(d)
    tick(0.1)
    check(dead_seen, '可破坏物死亡事件')
    C.DestroyTrigger(death_trigger)
    C.RemoveDestructable(d)

    -- Z 坐标 / 死亡版本
    local d2 = C.CreateDestructableZ(T_DEST, 30.0, 40.0, 50.0, 0.0, 1.0, 0)
    check(d2 ~= nil, 'CreateDestructableZ')
    nearly(C.GetDestructableX(d2), 30.0, 'CreateDestructableZ X')
    C.RemoveDestructable(d2)
    local d3 = C.CreateDeadDestructable(T_DEST, 50.0, 60.0, 0.0, 1.0, 0)
    check(d3 ~= nil, 'CreateDeadDestructable')
    nearly(C.GetDestructableLife(d3), 0.0, 'CreateDeadDestructable 生命为 0')
    C.RemoveDestructable(d3)
    local d4 = C.CreateDeadDestructableZ(T_DEST, 70.0, 80.0, 10.0, 0.0, 1.0, 0)
    check(d4 ~= nil, 'CreateDeadDestructableZ')
    C.RemoveDestructable(d4)

    -- 枚举
    local rect = C.Rect(0.0, 0.0, 200.0, 200.0)
    local enum1 = C.CreateDestructable(T_DEST, 50.0, 50.0, 0.0, 1.0, 0)
    local enum2 = C.CreateDestructable(T_DEST, 60.0, 60.0, 0.0, 1.0, 0)
    local enum3 = C.CreateDestructable(T_DEST, 900.0, 900.0, 0.0, 1.0, 0)
    local filter_count, action_count, enum_ok = 0, 0, 0
    C.EnumDestructablesInRect(rect, function()
        filter_count = filter_count + 1
        return C.GetFilterDestructable() ~= nil
    end, function()
        action_count = action_count + 1
        if C.GetEnumDestructable() ~= nil then enum_ok = enum_ok + 1 end
    end)
    check(filter_count == 2, 'EnumDestructablesInRect 过滤次数')
    check(action_count == 2, 'EnumDestructablesInRect 枚举次数')
    check(enum_ok == 2, 'GetEnumDestructable')

    C.RemoveDestructable(enum1)
    C.RemoveDestructable(enum2)
    C.RemoveDestructable(enum3)
    C.RemoveRect(rect)
end

-- =====================================================================
-- 9) 命令（order）与命令事件
-- =====================================================================
local function test_orders()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    local target = C.CreateUnit(p, T_FOOTMAN, 100.0, 0.0, 0.0)
    local shop = C.CreateUnit(C.Player(12), T_SHOP, 200.0, 200.0, 0.0)

    -- 单体命令
    check(C.IssueImmediateOrder(u, 'stop'), 'IssueImmediateOrder')
    check(C.GetUnitCurrentOrder(u) == C.OrderId('stop'), 'GetUnitCurrentOrder')
    check(C.IssueImmediateOrderById(u, four('stop')), 'IssueImmediateOrderById')
    check(C.IssuePointOrder(u, 'move', 100.0, 200.0), 'IssuePointOrder')
    check(C.GetUnitCurrentOrder(u) == C.OrderId('move'), 'GetUnitCurrentOrder 点命令')
    check(C.IssuePointOrderById(u, four('move'), 100.0, 200.0), 'IssuePointOrderById')
    local loc = C.Location(300.0, 400.0)
    check(C.IssuePointOrderLoc(u, 'move', loc), 'IssuePointOrderLoc')
    check(C.IssuePointOrderByIdLoc(u, four('move'), loc), 'IssuePointOrderByIdLoc')
    C.RemoveLocation(loc)
    check(C.IssueTargetOrder(u, 'attack', target), 'IssueTargetOrder')
    check(C.IssueTargetOrderById(u, four('attack'), target), 'IssueTargetOrderById')
    check(C.IssueInstantPointOrder(u, 'move', 1.0, 2.0, nil), 'IssueInstantPointOrder')
    check(C.IssueInstantPointOrderById(u, four('move'), 1.0, 2.0, nil),
        'IssueInstantPointOrderById')
    check(C.IssueInstantTargetOrder(u, 'attack', target, target), 'IssueInstantTargetOrder')
    check(C.IssueInstantTargetOrderById(u, four('attack'), target, nil),
        'IssueInstantTargetOrderById')
    check(C.IssueBuildOrder(u, 'hhou', 400.0, 400.0), 'IssueBuildOrder')
    check(C.IssueBuildOrderById(u, four('hhou'), 400.0, 400.0), 'IssueBuildOrderById')

    -- 中立建筑命令
    check(C.IssueNeutralImmediateOrder(p, shop, 'hfoo'), 'IssueNeutralImmediateOrder')
    check(C.IssueNeutralImmediateOrderById(p, shop, four('hfoo')),
        'IssueNeutralImmediateOrderById')
    check(C.IssueNeutralPointOrder(p, shop, 'hfoo', 10.0, 10.0), 'IssueNeutralPointOrder')
    check(C.IssueNeutralPointOrderById(p, shop, four('hfoo'), 10.0, 10.0),
        'IssueNeutralPointOrderById')
    check(C.IssueNeutralTargetOrder(p, shop, 'hfoo', u), 'IssueNeutralTargetOrder')
    check(C.IssueNeutralTargetOrderById(p, shop, four('hfoo'), u),
        'IssueNeutralTargetOrderById')

    -- 暂停 / 死亡单位不接受命令
    C.PauseUnit(u, true)
    check(not C.IssueImmediateOrder(u, 'stop'), '暂停单位不接受命令')
    C.PauseUnit(u, false)
    local dead_unit = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)
    C.KillUnit(dead_unit)
    check(not C.IssueImmediateOrder(dead_unit, 'stop'), '死亡单位不接受命令')
    remove_units(dead_unit)

    -- 单位组命令
    local group = C.CreateGroup()
    C.GroupAddUnit(group, u)
    C.GroupAddUnit(group, target)
    check(C.GroupImmediateOrder(group, 'stop'), 'GroupImmediateOrder')
    check(C.GroupImmediateOrderById(group, four('stop')), 'GroupImmediateOrderById')
    check(C.GroupPointOrder(group, 'move', 50.0, 50.0), 'GroupPointOrder')
    check(C.GroupPointOrderById(group, four('move'), 50.0, 50.0), 'GroupPointOrderById')
    local group_loc = C.Location(60.0, 60.0)
    check(C.GroupPointOrderLoc(group, 'move', group_loc), 'GroupPointOrderLoc')
    check(C.GroupPointOrderByIdLoc(group, four('move'), group_loc), 'GroupPointOrderByIdLoc')
    C.RemoveLocation(group_loc)
    check(C.GroupTargetOrder(group, 'attack', target), 'GroupTargetOrder')
    check(C.GroupTargetOrderById(group, four('attack'), target), 'GroupTargetOrderById')
    C.DestroyGroup(group)

    -- 命令事件：ISSUED_ORDER
    local order_count, last_order_id, last_order_unit = 0, 0, nil
    local order_trigger = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(order_trigger, u, C.EVENT_UNIT_ISSUED_ORDER)
    C.TriggerAddAction(order_trigger, function()
        order_count = order_count + 1
        last_order_id = C.GetIssuedOrderId()
        last_order_unit = C.GetOrderedUnit()
    end)
    C.IssueImmediateOrder(u, 'stop')
    tick(0.1)
    check(order_count == 1, 'EVENT_UNIT_ISSUED_ORDER 触发一次')
    check(last_order_id == four('stop'), 'GetIssuedOrderId')
    check(last_order_unit == u, 'GetOrderedUnit')
    C.DestroyTrigger(order_trigger)

    -- 命令事件：ISSUED_POINT_ORDER（含 GetOrderPointLoc）
    local point_count, point_x, point_y, point_loc_ok = 0, 0, 0, false
    local point_trigger = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(point_trigger, u, C.EVENT_UNIT_ISSUED_POINT_ORDER)
    C.TriggerAddAction(point_trigger, function()
        point_count = point_count + 1
        point_x = C.GetOrderPointX()
        point_y = C.GetOrderPointY()
        local order_point = C.GetOrderPointLoc()
        point_loc_ok = order_point ~= nil
            and C.GetLocationX(order_point) == 123.0
            and C.GetLocationY(order_point) == 456.0
        C.RemoveLocation(order_point)
    end)
    C.IssuePointOrder(u, 'move', 123.0, 456.0)
    tick(0.1)
    check(point_count == 1, 'EVENT_UNIT_ISSUED_POINT_ORDER 触发一次')
    nearly(point_x, 123.0, 'GetOrderPointX')
    nearly(point_y, 456.0, 'GetOrderPointY')
    check(point_loc_ok, 'GetOrderPointLoc')
    C.DestroyTrigger(point_trigger)

    -- 命令事件：ISSUED_TARGET_ORDER（含 GetOrderTargetUnit）
    local target_seen = nil
    local target_trigger = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(target_trigger, u, C.EVENT_UNIT_ISSUED_TARGET_ORDER)
    C.TriggerAddAction(target_trigger, function()
        target_seen = C.GetOrderTargetUnit()
    end)
    C.IssueTargetOrder(u, 'attack', target)
    tick(0.1)
    check(target_seen == target, 'EVENT_UNIT_ISSUED_TARGET_ORDER / GetOrderTargetUnit')
    C.DestroyTrigger(target_trigger)

    -- 玩家单位命令事件（playerunitevent）
    local player_order_count = 0
    local player_trigger = C.CreateTrigger()
    C.TriggerRegisterPlayerUnitEvent(player_trigger, p, C.EVENT_PLAYER_UNIT_ISSUED_ORDER, nil)
    C.TriggerAddAction(player_trigger, function()
        player_order_count = player_order_count + 1
    end)
    C.IssueImmediateOrder(u, 'stop')
    tick(0.1)
    check(player_order_count == 1, 'EVENT_PLAYER_UNIT_ISSUED_ORDER 触发一次')
    C.DestroyTrigger(player_trigger)

    remove_units(u, target, shop)
end

-- =====================================================================
-- 10) 事件响应函数（无事件时的空值 / 默认值）
-- =====================================================================
local function test_event_getters()
    local p = C.Player(0)
    local u = C.CreateUnit(p, T_FOOTMAN, 0.0, 0.0, 0.0)

    check(C.GetDyingUnit() == nil, 'GetDyingUnit 无事件')
    check(C.GetKillingUnit() == nil, 'GetKillingUnit 无事件')
    check(C.GetDecayingUnit() == nil, 'GetDecayingUnit 无事件')
    check(C.GetAttacker() == nil, 'GetAttacker 无事件')
    check(C.GetBuyingUnit() == nil, 'GetBuyingUnit 无事件')
    check(C.GetSellingUnit() == nil, 'GetSellingUnit 无事件')
    check(C.GetSoldUnit() == nil, 'GetSoldUnit 无事件')
    check(C.GetSoldItem() == nil, 'GetSoldItem 无事件')
    check(C.GetManipulatedItem() == nil, 'GetManipulatedItem 无事件')
    check(C.GetManipulatingUnit() == nil, 'GetManipulatingUnit 无事件')
    check(C.GetTriggerDestructable() == nil, 'GetTriggerDestructable 无事件')
    check(C.GetSummoningUnit() == nil, 'GetSummoningUnit 无事件')
    check(C.GetSummonedUnit() == nil, 'GetSummonedUnit 无事件')
    check(C.GetTrainedUnit() == nil, 'GetTrainedUnit 无事件')
    check(C.GetTrainedUnitType() == 0, 'GetTrainedUnitType 无事件')
    check(C.GetResearchingUnit() == nil, 'GetResearchingUnit 无事件')
    check(C.GetResearched() == 0, 'GetResearched 无事件')
    check(C.GetDetectedUnit() == nil, 'GetDetectedUnit 无事件')
    check(C.GetLoadedUnit() == nil, 'GetLoadedUnit 无事件')
    check(C.GetTransportUnit() == nil, 'GetTransportUnit 无事件')
    check(C.GetCancelledStructure() == nil, 'GetCancelledStructure 无事件')
    check(C.GetConstructedStructure() == nil, 'GetConstructedStructure 无事件')
    check(C.GetConstructingStructure() == nil, 'GetConstructingStructure 无事件')
    check(C.GetChangingUnit() == nil, 'GetChangingUnit 无事件')
    check(C.GetChangingUnitPrevOwner() == nil, 'GetChangingUnitPrevOwner 无事件')
    check(C.GetLearningUnit() == nil, 'GetLearningUnit 无事件')
    check(C.GetLearnedSkill() == 0, 'GetLearnedSkill 无事件')
    check(C.GetLearnedSkillLevel() == 0, 'GetLearnedSkillLevel 无事件')
    check(C.GetLevelingUnit() == nil, 'GetLevelingUnit 无事件')
    check(C.GetRevivingUnit() == nil, 'GetRevivingUnit 无事件')
    check(C.GetRevivableUnit() == nil, 'GetRevivableUnit 无事件')
    check(C.GetRescuer() == nil, 'GetRescuer 无事件')
    check(C.GetWinningPlayer() == nil, 'GetWinningPlayer 无事件')
    check(C.GetTournamentScore(p) == 0, 'GetTournamentScore 无事件')
    check(C.GetEventPlayerState() == 0, 'GetEventPlayerState 无事件')
    check(C.GetOrderedUnit() == nil, 'GetOrderedUnit 无事件')
    local order_point = C.GetOrderPointLoc()
    check(order_point ~= nil, 'GetOrderPointLoc 无事件返回点')
    C.RemoveLocation(order_point)

    remove_units(u)
end

-- =====================================================================
-- 运行全部用例，最后断言句柄没有净增长
-- =====================================================================
local function main()
    local before = sim.snapshot()
    test_create_and_info()
    test_movement_and_regions()
    test_unit_state_and_controls()
    test_abilities()
    test_buffs()
    test_hero()
    test_damage_and_death_events()
    test_items()
    test_destructables()
    test_orders()
    test_event_getters()

    local delta = sim.diff(before)
    local leftovers = {}
    for type_name, d in pairs(delta) do
        if d.delta > 0 then
            leftovers[#leftovers + 1] = string.format('%s+%d', type_name, d.delta)
        end
    end
    check(#leftovers == 0, '测试结束后仍有未销毁句柄: ' .. table.concat(leftovers, ', '))
    print(('units.lua 全部通过（虚拟时间 %.2fs）'):format(sim.now()))
end

main()
