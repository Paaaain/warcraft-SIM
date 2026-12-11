# Merkava JAPI 接口说明

本文档只说明当前可用 JAPI 的接口签名和功能。

## 1. Script 回调事件

事件值：

| 事件值     | 功能               |
| ---------- | ------------------ |
| `0xE00001` | 额外状态条更新     |
| `0xE00002` | 额外状态条绑定单位 |
| `0xE00003` | 额外状态条释放单位 |

- `RegisterCmScriptEvent(eventId) -> boolean`：订阅指定 Script 事件，成功返回 `true`。
- `SetCmScriptCallback(callback) -> nothing`：设置 Script 事件的统一回调函数。
- `GetCmEventId() -> integer`：在回调中取得当前事件值。
- `GetCmUnit() -> unit`：在额外状态条事件中取得当前单位，没有单位时返回 `0`。

## 2. Unit 单位

### 2.1 死亡与动画

- `SetUnitDeathDestroy(whichUnit, enable) -> nothing`：控制单位死亡流程结束后是否销毁。传 `false` 可保留死亡单位，适合单位池；传 `true` 恢复正常销毁。
- `SetUnitSubAnim(whichUnit, animId, isAdd) -> boolean`：添加或移除单位 SubAnim。`isAdd=true` 添加，`false` 移除。
- `SetUnitPrimaryAnim(whichUnit, animId, animFlags, notifyChange) -> real`：立即切换单位主动画，返回动画切换结果；单位无效时返回 `0`。
- `QueueUnitPrimaryAnim(whichUnit, animId, animFlags, notifyChange) -> nothing`：把主动画加入单位动画队列，按队列顺序播放。

### 2.2 攻击与技能

- `GetUnitAttackSpeed(whichUnit) -> real`：取得单位当前攻击速度因子；单位没有攻击能力时返回 `0`。
- `SetUnitAttackSpeed(whichUnit, value) -> nothing`：设置单位攻击速度因子。
- `ResetUnitAttackCooldown(whichUnit) -> nothing`：立即清除单位当前攻击冷却。
- `SetUnitAbilityEnable(whichUnit, abilityId, enable) -> nothing`：启用或禁用单位身上的指定技能。
- `SetUnitAutoAttack(whichUnit, enable) -> nothing`：控制单位是否停止自动扫描攻击目标。当前接口传 `true` 表示停止自动扫描，传 `false` 表示恢复自动扫描。
- `GetUnitAatkTargs(whichUnit, attackIndex) -> integer`：获取指定攻击的目标允许标志，原生攻击序号为 `0` 或 `1`。
- `SetUnitAatkTargs(whichUnit, attackIndex, targetFlags) -> nothing`：设置指定攻击的目标允许标志，原生攻击序号为 `0` 或 `1`。框架业务使用单位的 `setAttackTargs()`，由框架按攻击类型生成免疫检查位。
- `IsUnitIdle(whichUnit) -> boolean`：单位当前没有动作且没有攻击目标时返回 `true`。

### 2.3 隐身、转向与碰撞

- `SetUnitPermInvis(whichUnit, isGhost, fade) -> nothing`：增加或移除单位永久隐身。`isGhost=true` 增加，`false` 移除；`fade` 为淡化参数。
- `SetUnitAllowTurningOnly(whichUnit, enable) -> nothing`：传 `true` 时只允许单位转向，传 `false` 时恢复移动。
- `UnitShareDetectable(whichUnit, whichPlayer, flag) -> nothing`：增加或减少指定玩家对单位的侦测。`true` 增加，`false` 减少。
- `SetUnitWindWalk(whichUnit, makeWalkthru) -> nothing`：设置或取消单位的 WindWalk 穿越效果。
- `SetUnitWindWalkBlock(whichUnit, makeWalkthru) -> nothing`：设置单位是否参与 WindWalk 阻挡。
- `SetUnitGhostVisible(whichUnit, makeWalkthru, makeBuildable) -> nothing`：设置 ghost 单位是否可穿越、是否允许在其位置建造。
- `CheckUnitTargetFlags(whichTarget, whichSource, targetFlags) -> boolean`：检查目标是否符合指定目标允许标志。
- `GetWidgetTargetFlags(whichWidget) -> integer`：取得 widget 的目标分类标志。

### 2.4 状态条与单位提示

- `SetExtraStatbar(whichUnit, simpleFrame, x, y) -> nothing`：把 SimpleFrame 绑定为单位额外状态条，并设置偏移。`simpleFrame=0` 时解除绑定。
- `IsExtraStatbarShow(whichUnit) -> boolean`：判断单位额外状态条当前是否显示。
- `SetStatbarColour(whichUnit, colour) -> nothing`：设置单位原状态条颜色。
- `SetStatbarShow(whichUnit, show) -> nothing`：显示或隐藏单位原状态条。
- `SetUnitTipShow(whichUnit, show) -> nothing`：显示或隐藏单位鼠标提示。
- `SetUnitTipOffset(whichUnit, x, y) -> nothing`：设置单位鼠标提示的二维偏移。

## 3. Item 物品

- `SetItemCooldown(whichItem, cooldown, duration) -> nothing`：设置并启动物品冷却。
- `SetItemIconPath(whichItem, iconPath) -> nothing`：修改物品实例图标。
- `SetItemPreselectName(whichItem, preselectName) -> nothing`：修改物品实例的预选名称。
- `SetItemOrderType(whichItem, buttonType) -> nothing`：设置物品命令按钮类型。
- `GetItemOrderType(whichItem) -> integer`：取得物品命令按钮类型。
- `SetItemIgnoreCost(whichItem, enable) -> nothing`：设置物品使用时是否忽略成本。
- `SetItemIgnoreCooldown(whichItem, enable) -> nothing`：设置物品使用时是否忽略冷却。
- `SetItemIgnoreUses(whichItem, enable) -> nothing`：设置物品使用时是否忽略使用次数。
- `SetItemANclRange(whichItem, range) -> boolean`：设置物品 Channel 技能的施法距离，负数设置失败。
- `SetItemANclArea(whichItem, area) -> boolean`：设置物品 Channel 技能的作用范围，负数设置失败。
- `SetItemANclTargs(whichItem, targetFlags) -> boolean`：设置物品 Channel 技能的目标允许标志。
- `SetItemANclCost(whichItem, cost) -> boolean`：设置物品 Channel 技能的消耗，负数设置失败。

常用按钮类型：

| 值    | 类型         |
| ----- | ------------ |
| `1`   | 立即执行     |
| `2`   | 点目标       |
| `4`   | 单位目标     |
| `8`   | 建造         |
| `16`  | 指定目标建造 |
| `32`  | 子菜单       |
| `64`  | 被动         |
| `128` | 立即指定单位 |
| `256` | 双目标       |

## 4. AbilityChannel

以下接口用于修改单位身上的 Channel 技能。

### 4.1 施法参数

- `SetANclChannelDuration(whichUnit, abilityId, duration) -> nothing`：设置持续施法时间。
- `SetANclCastPoint(whichUnit, abilityId, duration) -> nothing`：设置施法前摇。
- `SetANclCastBackswing(whichUnit, abilityId, duration) -> nothing`：设置施法后摇。
- `SetANclInterrupt(whichUnit, abilityId, enable) -> nothing`：设置持续施法是否允许中断。
- `SetANclRange(whichUnit, abilityId, range) -> boolean`：设置施法距离，负数设置失败。
- `SetANclArea(whichUnit, abilityId, area) -> boolean`：设置作用范围，负数设置失败。
- `SetANclHotkey(whichUnit, abilityId, hotkey) -> boolean`：设置 ASCII 热键。只接受 `0..0x7F`，小写字母会转成大写。
- `SetANclTargs(whichUnit, abilityId, targetFlags) -> boolean`：设置目标允许标志。
- `SetANclCost(whichUnit, abilityId, cost) -> boolean`：设置技能消耗，负数设置失败。

### 4.2 命令按钮

- `SetANclIconPath(whichUnit, abilityId, iconPath) -> nothing`：设置技能按钮图标。
- `SetANclButtonPosition(whichUnit, abilityId, x, y) -> nothing`：设置技能按钮坐标。
- `SetANclButtonType(whichUnit, abilityId, buttonType) -> nothing`：设置技能按钮类型。
- `GetANclButtonType(whichUnit, abilityId) -> integer`：取得技能按钮类型，无效时返回 `0`。
- `SetANclAutocastVisible(whichUnit, abilityId, enable) -> nothing`：显示或隐藏自动施法按钮表现。
- `SetANclNumberValue(whichUnit, abilityId, value) -> nothing`：设置按钮数字角标值。
- `SetANclNumberVisible(whichUnit, abilityId, enable) -> nothing`：显示或隐藏按钮数字角标。

### 4.3 动画与特殊规则

- `SetANclChannelAnim(whichUnit, abilityId, animId) -> nothing`：设置持续施法动画 ID。超出 `0..255` 时使用默认 Channel 动画。
- `SetANclSpellAnim(whichUnit, abilityId, animData) -> nothing`：设置最多四个施法动画 ID。四个动画按高字节到低字节打包，`0xFF` 表示跳过该位置。
- `SetANclSpellAnimFlags(whichUnit, abilityId, animFlags) -> nothing`：设置施法动画标志。
- `SetANclNeutal(whichUnit, abilityId, enable) -> nothing`：设置技能是否使用中立交互规则。接口名固定为 `Neutal`。
- `SetANclShares(whichUnit, abilityId, whichPlayer, enable) -> nothing`：设置技能是否对指定玩家共享。
- `SetANclIgnoreCost(whichUnit, abilityId, enable) -> nothing`：设置技能是否忽略消耗。
- `SetANclIgnoreCooldown(whichUnit, abilityId, enable) -> nothing`：设置技能是否忽略冷却。

## 5. SpellBook 魔法书

- `SpellBookAddAbility(whichUnit, spellBookAbilityId, abilityId) -> boolean`：把技能加入单位的指定魔法书。魔法书最多容纳 11 个技能。
- `SpellBookRemoveAbility(whichUnit, spellBookAbilityId, abilityId) -> boolean`：从单位的指定魔法书移除技能，并自动整理空出的按钮位置。

## 6. 自定义玩家单位事件

自定义事件值：

| 事件值    | 功能                       |
| --------- | -------------------------- |
| `0x10001` | 攻击准备完成               |
| `0x10002` | 攻击出手                   |
| `0x10003` | 单位发布命令               |
| `0x10004` | 中立交互建立关联           |
| `0x10005` | 中立交互解除关联           |
| `0x10006` | 技能冷却结束               |
| `0x10007` | 保留的死亡单位到达销毁阶段 |

- `TriggerRegisterPlayerUnitEvent(whichTrigger, whichPlayer, whichEvent, filter) -> event`：为玩家注册上述自定义单位事件，失败返回 `0`。
- `GetTriggerUnit() -> unit`：取得当前事件的主体单位。
- `GetTriggerPlayer() -> player`：取得当前事件所属玩家。
- `GetTriggerTarget() -> widget`：取得当前事件目标，没有目标时返回 `0`。
- `GetSpellItem() -> item`：取得当前技能事件关联的物品，没有时返回 `0`。
- `GetCooldownAbilityId() -> integer`：在技能冷却结束事件中取得技能 ID，其他事件返回 `0`。
- `GetIssuedOrderId() -> integer`：在命令事件中取得命令 ID。
- `GetIssuedOrderType() -> integer`：在命令事件中取得命令对象类型 ID。
- `GetIssuedPlayer() -> player`：在命令事件中取得发出命令的玩家。
- `GetOrderPointX() -> real`：取得命令目标点 X，不含目标点时返回 `0`。
- `GetOrderPointY() -> real`：取得命令目标点 Y，不含目标点时返回 `0`。
- `GetOrderTarget2() -> item`：取得双目标命令的第二个物品目标，其他命令返回 `0`。
- `SetOrderCancel(cancel) -> nothing`：在命令事件中传 `true` 阻止当前命令继续执行。

## 7. Damage 与受击反应

- `EnableAllDamage(enable) -> nothing`：全局启用或禁用伤害。
- `UnitCallForEnmity(whichUnit, whichAttacker) -> boolean`：让单位根据指定攻击者处理受击仇恨，处理成功返回 `true`。
- `UnitCallForFlee(whichUnit, whichAttacker) -> nothing`：让单位根据指定攻击者处理受击逃跑。
- `UnitCallForHelp(whichUnit, whichAttacker, updateNotification) -> nothing`：让单位针对指定攻击者执行求援。
- `UnitAttackNotify(whichUnit) -> nothing`：触发单位攻击通知。
- `DestructablePlayHitAnim(whichDest) -> nothing`：让可破坏物播放受击动画。
- `WidgetPlayHitSound(whichWidget, whichAttacker, weaponType) -> nothing`：按攻击者和武器类型播放目标的受击声音。

## 8. Object 运行时物编

### 8.1 创建物编

- `CreateUnitDB(parentId, childId) -> boolean`：复制父单位物编，创建新的运行时单位物编。
- `CreateItemDB(parentId, childId) -> boolean`：复制父物品物编，创建新的运行时物品物编。
- `CreateAbilityDB(parentId, childId) -> boolean`：复制父技能物编，创建新的运行时技能物编。
- `CreateDoodadDB(parentId, childId) -> boolean`：复制父装饰物定义，创建新的运行时 Doodad 物编。

`parentId` 和 `childId` 使用整数 FourCC。

### 8.2 单位字段

- `GetUnitFieldInteger(unitId, fieldId) -> integer`：读取单位整数物编字段。
- `GetUnitFieldReal(unitId, fieldId) -> real`：读取单位实数物编字段。
- `GetUnitFieldString(unitId, fieldId) -> string`：读取单位字符串物编字段。
- `SetUnitFieldInteger(unitId, fieldId, value) -> boolean`：设置单位整数物编字段。
- `SetUnitFieldReal(unitId, fieldId, value) -> boolean`：设置单位实数物编字段。
- `SetUnitFieldString(unitId, fieldId, value) -> boolean`：设置单位字符串物编字段。

### 8.3 物品字段

- `GetItemFieldInteger(itemId, fieldId) -> integer`：读取物品整数物编字段。
- `GetItemFieldReal(itemId, fieldId) -> real`：读取物品实数物编字段。
- `GetItemFieldString(itemId, fieldId) -> string`：读取物品字符串物编字段。
- `SetItemFieldInteger(itemId, fieldId, value) -> boolean`：设置物品整数物编字段。
- `SetItemFieldReal(itemId, fieldId, value) -> boolean`：设置物品实数物编字段。
- `SetItemFieldString(itemId, fieldId, value) -> boolean`：设置物品字符串物编字段。

### 8.4 技能字段

- `GetAbilityFieldInteger(abilityId, fieldId, level) -> integer`：读取指定等级的技能整数物编字段。
- `GetAbilityFieldReal(abilityId, fieldId, level) -> real`：读取指定等级的技能实数物编字段。
- `GetAbilityFieldString(abilityId, fieldId, level) -> string`：读取指定等级的技能字符串物编字段。
- `SetAbilityFieldInteger(abilityId, fieldId, level, value) -> boolean`：设置指定等级的技能整数物编字段。
- `SetAbilityFieldReal(abilityId, fieldId, level, value) -> boolean`：设置指定等级的技能实数物编字段。
- `SetAbilityFieldString(abilityId, fieldId, level, value) -> boolean`：设置指定等级的技能字符串物编字段。

### 8.5 Doodad 字段

- `GetDoodadFieldInteger(doodadId, fieldId, variation) -> integer`：读取 Doodad 整数字段。
- `GetDoodadFieldReal(doodadId, fieldId, variation) -> real`：读取 Doodad 实数字段。
- `GetDoodadFieldString(doodadId, fieldId, variation) -> string`：读取 Doodad 字符串字段。
- `SetDoodadFieldInteger(doodadId, fieldId, value, variation) -> boolean`：设置 Doodad 整数字段。
- `SetDoodadFieldReal(doodadId, fieldId, value, variation) -> boolean`：设置 Doodad 实数字段。
- `SetDoodadFieldString(doodadId, fieldId, value, variation) -> boolean`：设置 Doodad 字符串字段。

`variation` 始终位于末位。普通字段静默忽略该参数；`vertR/vertG/vertB` 使用 `1..numVar`。

## 9. Terrain 基础地形

- `SetTerrainTypePathable(terrainType, pathingType, pathable) -> nothing`：修改指定地形类型的通行属性。`pathingType=1/2/3` 分别表示地面、飞行、建造。
- `IsTerrainPathable(x, y, pathingType) -> boolean`：判断坐标是否允许指定通行类型，`pathingType` 范围为 `0..7`。

## 10. TerrainGroup 动态地形

TerrainGroup 先收集地形修改，再通过 Refresh 一次性应用。

### 10.1 生命周期

- `TerrainGroupCreate() -> integer`：创建 TerrainGroup，成功返回非零句柄，失败返回 `0`。
- `TerrainGroupRefresh(group) -> nothing`：应用该 Group 中尚未刷新的地形修改。
- `TerrainGroupDestroy(group, restore) -> nothing`：销毁 Group。`restore=true` 时恢复该 Group 已应用的修改，`false` 时保留修改结果。

### 10.2 地形笔刷

- `TerrainGroupSetHeightBrush(group, x, y, brush, area, shape, startStroke, reverse) -> nothing`：添加高度笔刷操作。
- `TerrainGroupSetHeight(group, x, y, height, area, shape) -> nothing`：把指定区域推平到目标高度。
- `TerrainGroupSetCliffBrush(group, x, y, cliffType, brush, area, shape, startStroke) -> nothing`：添加悬崖笔刷操作。
- `TerrainGroupSetRamp(group, x, y, place) -> nothing`：放置或移除斜坡。
- `TerrainGroupSetWater(group, x, y, cliffType, waterBrush, area, shape, startStroke) -> nothing`：添加水面笔刷，`waterBrush` 只接受 `5` 或 `6`。
- `TerrainGroupSetBoundary(group, x, y, area, shape, enable) -> nothing`：设置或清除地图边界。

高度笔刷：

| brush | 功能 |
| ----- | ---- |
| `0`   | 隆起 |
| `1`   | 下陷 |
| `2`   | 推平 |
| `3`   | 噪声 |
| `4`   | 平滑 |

`area` 必须大于等于 `1`，`shape` 只接受 `0` 或 `1`。连续推平笔刷的第一条命令传 `startStroke=true`，后续命令传 `false`。

### 10.3 地形数据

- `TerrainGroupSetPathingFlags(group, x, y, flags) -> nothing`：设置路径格标志，`flags` 范围为 `0..255`。
- `TerrainGroupSetVertexFlags(group, x, y, flags) -> nothing`：设置地形顶点标志，范围为 `0..65535`。
- `TerrainGroupSetVertexCliffData(group, x, y, cliffData) -> nothing`：设置地形顶点悬崖数据，范围为 `0..255`。
- `TerrainGroupSetVertexData(group, x, y, groundHeight, waterHeight, textureAndFlags, variances, cliffLevelType) -> nothing`：设置地形顶点的地面高度、水面高度、纹理、变化和悬崖数据。
- `TerrainGroupSetShadow(group, x, y, enabled) -> nothing`：设置指定位置的静态阴影。
- `TerrainGroupSetTerrainType(group, x, y, terrainType, variation, area, shape) -> nothing`：设置指定区域的地表类型。
- `TerrainGroupSetTerrainPathable(group, x, y, pathingType, pathable) -> nothing`：设置指定位置的通行状态，`pathingType` 范围为 `0..7`。
- `TerrainGroupSetWaterBaseColor(group, red, green, blue, alpha) -> nothing`：设置水体基础颜色，各通道范围为 `0..255`。
- `TerrainGroupSetWaterDeforms(group, enabled) -> nothing`：启用或禁用水面形变。
- `TerrainGroupSetCliffDoodad(group, id, x, y) -> nothing`：在指定位置添加悬崖装饰物，`id` 使用整数 FourCC。

## 11. Doodad 运行时装饰物

- `CreateDoodad2(typeId, variation, x, y, z, facing, size, stateFlags) -> integer`：创建运行时装饰物，成功返回非零装饰物索引，失败返回 `0`。`facing` 使用角度，`size` 为整体缩放。
- `SetDoodadMatrix(doodadIndex, x, y, z, facing, scaleX, scaleY, scaleZ, stateFlags) -> boolean`：修改装饰物位置、朝向和三轴缩放。

`stateFlags` 包含 `0x4` 时固定 Z；不包含时会按地形调整高度。

## 12. SimpleRegion / SimpleFrame

### 12.1 通用 Region

- `SimpleRegionSetVertexColor(regionHandle, color) -> nothing`：设置 Region 顶点颜色。
- `SimpleRegionSetBlendMode(regionHandle, blendMode) -> nothing`：设置纹理 Region 的混合模式。
- `SimpleRegionShow(regionHandle, isShow) -> nothing`：显示或隐藏 Region。
- `SimpleRegionSetFrame(regionHandle, parentHandle, drawLayer, isShow) -> nothing`：设置 Region 的父 Frame、绘制层和显示状态。

### 12.2 SimpleTexture

- `CreateSimpleTexture(parentHandle, drawLayer, show) -> integer`：创建 SimpleTexture，成功返回非零句柄。`show=true` 表示创建后显示。
- `DestroySimpleTexture(textureHandle) -> nothing`：销毁由 `CreateSimpleTexture` 创建的纹理。
- `SimpleTextureSetTexture(textureHandle, file, flag) -> nothing`：设置纹理文件和纹理标志。

### 12.3 SimpleFontString

- `CreateSimpleFontString(parentHandle, drawLayer, isHide) -> integer`：创建 SimpleFontString，成功返回非零句柄。`isHide=true` 表示创建后隐藏。
- `DestroySimpleFontString(stringHandle) -> nothing`：销毁由 `CreateSimpleFontString` 创建的文字对象。
- `SimpleFontStringSetFont(stringHandle, font, height, outline) -> nothing`：设置字体、字号和描边。
- `SimpleFontStringSetText(stringHandle, text) -> nothing`：设置文字内容。
- `SimpleFontStringSetAlignment(stringHandle, mode, alignment) -> nothing`：设置文字对齐。`mode=0` 设置水平对齐，`mode=1` 设置垂直对齐。
- `SimpleFontStringSetShadowColour(stringHandle, color) -> nothing`：设置文字阴影颜色。
- `SimpleFontStringSetShadowOffset(stringHandle, x, y) -> nothing`：设置文字阴影偏移。
- `SimpleFontStringSetSpacing(stringHandle, spacing) -> nothing`：设置字符间距。

## 13. War3Image 模型与特效

- `ChangeModel(whichHandle, model, notifyChange) -> boolean`：修改单位、物品、可破坏物或特效等对象的模型，成功返回 `true`。
- `GetModelFile(whichHandle) -> string`：取得对象当前模型路径。
- `SetEffectPrimaryAnim(whichEffect, animId, animFlags) -> real`：立即设置特效主动画，返回动画时长。
- `QueueEffectPrimaryAnim(whichEffect, animId, animFlags) -> real`：排队播放特效主动画，返回动画时长。

## 14. Lightning 闪电

- `GetLightningState(whichLightning, propertyId) -> real`：读取闪电数值属性。
- `SetLightningState(whichLightning, propertyId, value) -> boolean`：设置闪电数值属性。
- `GetLightningTexture(whichLightning) -> string`：取得闪电纹理路径。
- `SetLightningTexture(whichLightning, texture) -> boolean`：设置闪电纹理路径。

属性编号：

| ID  | 属性     |
| --- | -------- |
| `1` | 线段长度 |
| `2` | 宽度     |
| `3` | 噪声缩放 |
| `4` | 纹理坐标 |
| `5` | 持续时间 |

## 15. Misc 配置读取

- `GetMiscInteger(section, key, index) -> integer`：读取 Misc 整数值。
- `GetMiscNumValues(section, key) -> integer`：取得 Misc 配置项的值数量。
- `GetMiscString(section, key, index) -> string`：读取 Misc 字符串值。
- `GetMiscReal(section, key, index) -> real`：读取 Misc 实数值。
- `GetMiscBoolean(section, key, index) -> boolean`：读取 Misc 布尔值。

`index` 从 `0` 开始。

## 16. Player UI

- `GetPlayerUIColour(whichPlayer) -> integer`：取得玩家的 UI 文本颜色。玩家无效时返回 `0xFFFFFFFF`。

## 17. Sound 声音

- `SetSoundInternalFlags(whichSound, flags) -> nothing`：设置声音内部控制标志。

## 18. Aneu 中立交互

- `SetAenuRefreshRange(whichUnit) -> nothing`：刷新单位中立交互技能的作用范围。修改中立交互距离后调用此接口使新范围生效。

## 19. Random 随机数

- `ProgressivePercent(percent) -> real`：把 `0..100` 的百分数映射为原版递增概率系数。原版暴击用它把物编概率换算成随连续失败递增的基础系数；例如 15% 应传 `15.0`，不是 `0.15`。
- `RandomNormal(randomType) -> real`：从指定的原版随机流生成 `[0, 1)` 随机数。`randomType` 的有效范围是 `0..44`，暴击使用 `3`。

## 20. Test 世界渲染调试

- `WorldShowTerrain(show) -> nothing`：设置地形显示。
- `WorldToggleWaterDisplay() -> nothing`：切换水面显示。
- `WorldSetWavesDisplay(show) -> nothing`：设置普通水波。
- `WorldSetCliffWavesDisplay(show) -> nothing`：设置悬崖水波。
- `WorldSetRollingWavesDisplay(show) -> nothing`：设置滚动水波。
- `SetTerrainGridMode(mode) -> nothing`：设置地形网格模式。0 关闭，1 大型网格，2 大型和中型网格，3 大型、中型和小型网格。
- `SetTerrainPathingDisplay(show) -> nothing`：设置寻路图显示，并在开启时刷新地形模型。
- `WorldSetPathMapDisplayLevel(level) -> nothing`：设置寻路图显示层级。
- `WorldSetPathMapDisplayPlane(plane) -> nothing`：设置寻路图显示平面。
- `WorldToggleShadowDisplay() -> nothing`：切换阴影显示。
- `WorldSetShadowImagesDisplay(show) -> nothing`：设置 Shadow Images 层显示。
- `WorldSetFogDisplay(show) -> nothing`：设置场景雾显示。
- `WorldSetBlightPuffDisplay(show) -> nothing`：设置腐地烟雾显示。
- `WorldToggleBlightDisplay() -> nothing`：切换腐地显示。
- `WorldSetWeatherDisplay(show) -> nothing`：设置天气效果显示。
- `WorldSetSplatDisplay(show) -> nothing`：设置 Splat 显示。
- `WorldSetUbersplatDisplay(show) -> nothing`：设置 Ubersplat 显示。
- `WorldToggleInterpCliffNorms() -> nothing`：切换悬崖法线插值。

`WorldToggleFoliageDisplay` 与 `WorldReloadFoliage` 不属于 1.27 的可用世界渲染协议，本组不开放这两个空壳接口。
