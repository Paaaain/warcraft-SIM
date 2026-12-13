---@meta Merkava

---@class jass.japi
local mt = {}

---设置计时器窗口显示的剩余秒数。
---@param dialog timerdialog
---@param seconds real
function mt.TimerDialogSetRemainingSeconds(dialog, seconds) end

---查询闪烁落点，成功时写回坐标。
---@param whichUnit unit
---@param where location
---@return boolean
function mt.TestBlinkPlace(whichUnit, where) end

---@alias Merkava.EventId
---| 0xE00001 # 额外状态条更新
---| 0xE00002 # 额外状态条绑定单位
---| 0xE00003 # 额外状态条释放单位

---@param eventId Merkava.EventId
---@return        boolean
function mt.RegisterCmScriptEvent(eventId) end

---@param callback fun()
function mt.SetCmScriptCallback(callback) end

---@return Merkava.EventId
function mt.GetCmEventId() end

---@return unit
function mt.GetCmUnit() end

---@param unit    unit
---@param destroy boolean
function mt.SetUnitDeathDestroy(unit, destroy) end

---更换对象的模型。
---@param objectHandle handle
---@param modelPath string
---@param notifyChange boolean
---@return boolean
function mt.ChangeModel(objectHandle, modelPath, notifyChange) end

---读取对象当前的模型路径。
---@param objectHandle handle
---@return string?
function mt.GetModelFile(objectHandle) end

---@param unit   unit
---@param animId integer
---@param isAdd  boolean
---@return       boolean
function mt.SetUnitSubAnim(unit, animId, isAdd) end

---@param unit         unit
---@param animId       integer
---@param animFlags    integer
---@param notifyChange boolean
---@return             integer
function mt.SetUnitPrimaryAnim(unit, animId, animFlags, notifyChange) end

---@param unit         unit
---@param animId       integer
---@param animFlags    integer
---@param notifyChange boolean
function mt.QueueUnitPrimaryAnim(unit, animId, animFlags, notifyChange) end

---@param unit unit
---@return     number
function mt.GetUnitAttackSpeed(unit) end

---@param unit        unit
---@param attackSpeed number
function mt.SetUnitAttackSpeed(unit, attackSpeed) end

---@param unit unit
function mt.ResetUnitAttackCooldown(unit) end

---@param unit unit
---@param enable boolean
function mt.SetUnitAutoAttack(unit, enable) end

---@param unit        unit
---@param attackIndex integer -- 0 | 1
---@return            integer
function mt.GetUnitAatkTargs(unit, attackIndex) end

---@param unit        unit
---@param attackIndex integer -- 0 | 1
---@param target      integer
function mt.SetUnitAatkTargs(unit, attackIndex, target) end

---@param unit unit
---@return     boolean
function mt.IsUnitIdle(unit) end

---@param unit   unit
---@param enable boolean
---@param fade   real
function mt.SetUnitPermInvis(unit, enable, fade) end

---@param unit   unit
---@param enable boolean
function mt.SetUnitAllowTurningOnly(unit, enable) end

---@param unit   unit
---@param player player
---@param flag   boolean
function mt.UnitShareDetectable(unit, player, flag) end

---@param unit         unit
---@param makeWalkthru boolean
function mt.SetUnitWindWalk(unit, makeWalkthru) end

---@param unit        unit
---@param makeBlock   boolean
function mt.SetUnitWindWalkBlock(unit, makeBlock) end

---@param unit          unit
---@param makeWalkthru  boolean
---@param makeBuildable boolean
function mt.SetUnitGhostVisible(unit, makeWalkthru, makeBuildable) end

---@param whichTarget  unit
---@param whichSource  unit
---@param targetFlags  integer
---@return boolean
function mt.CheckUnitTargetFlags(whichTarget, whichSource, targetFlags) end

---@param whichWidget widget
---@return            integer
function mt.GetWidgetTargetFlags(whichWidget) end

---注册 Merkava 的游戏事件。
---@param whichTrigger trigger
---@param eventId integer 扩展事件编号
---@return event
function mt.TriggerRegisterGameEvent(whichTrigger, eventId) end

---注册 Merkava 的玩家事件。
---@param whichTrigger trigger
---@param whichPlayer player
---@param eventId integer 扩展事件编号
---@return event
function mt.TriggerRegisterPlayerEvent(whichTrigger, whichPlayer, eventId) end

---注册 Merkava 的玩家单位事件。
---@param whichTrigger trigger
---@param whichPlayer player
---@param eventId integer 扩展事件编号
---@param filter? boolexpr
---@return event
function mt.TriggerRegisterPlayerUnitEvent(whichTrigger, whichPlayer, eventId, filter) end

---从触发器注销一条原生事件。
---@param whichTrigger trigger
---@param whichEvent event
function mt.TriggerRemoveEvent(whichTrigger, whichEvent) end

---读取游戏常量的整数值。
---@param section string
---@param key string
---@param index integer 从 0 开始
---@return integer
function mt.GetMiscInteger(section, key, index) end

---读取游戏常量的实数值。
---@param section string
---@param key string
---@param index integer 从 0 开始
---@return real
function mt.GetMiscReal(section, key, index) end

---读取游戏常量的布尔值。
---@param section string
---@param key string
---@param index integer 从 0 开始
---@return boolean
function mt.GetMiscBoolean(section, key, index) end

---读取游戏常量的字符串值。
---@param section string
---@param key string
---@param index integer 从 0 开始
---@return string?
function mt.GetMiscString(section, key, index) end

---返回游戏常量字段包含的值的个数。
---@param section string
---@param key string
---@return integer
function mt.GetMiscNumValues(section, key) end

-- 运行时物编读写使用整数 4CC。

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateUnitDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value integer
---@return boolean
function mt.SetUnitFieldInteger(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value real
---@return boolean
function mt.SetUnitFieldReal(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value string
---@return boolean
function mt.SetUnitFieldString(id, fieldId, value) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateItemDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value integer
---@return boolean
function mt.SetItemFieldInteger(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value real
---@return boolean
function mt.SetItemFieldReal(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value string
---@return boolean
function mt.SetItemFieldString(id, fieldId, value) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateAbilityDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value integer
---@return boolean
function mt.SetAbilityFieldInteger(id, fieldId, level, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value real
---@return boolean
function mt.SetAbilityFieldReal(id, fieldId, level, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value string
---@return boolean
function mt.SetAbilityFieldString(id, fieldId, level, value) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateBuffDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value integer
---@return boolean
function mt.SetBuffFieldInteger(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value real
---@return boolean
function mt.SetBuffFieldReal(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value string
---@return boolean
function mt.SetBuffFieldString(id, fieldId, value) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateUpgradeDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value integer
---@return boolean
function mt.SetUpgradeFieldInteger(id, fieldId, level, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value real
---@return boolean
function mt.SetUpgradeFieldReal(id, fieldId, level, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param level integer 从 1 开始
---@param value string
---@return boolean
function mt.SetUpgradeFieldString(id, fieldId, level, value) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateDoodadDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value integer
---@param variation integer 有变体的字段从 1 开始
---@return boolean
function mt.SetDoodadFieldInteger(id, fieldId, value, variation) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value real
---@param variation integer 有变体的字段从 1 开始
---@return boolean
function mt.SetDoodadFieldReal(id, fieldId, value, variation) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value string
---@param variation integer 有变体的字段从 1 开始
---@return boolean
function mt.SetDoodadFieldString(id, fieldId, value, variation) end

---@param parentId integer 父物编 4CC
---@param childId integer 新物编 4CC
---@return boolean
function mt.CreateDestructableDB(parentId, childId) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value integer
---@return boolean
function mt.SetDestructableFieldInteger(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value real
---@return boolean
function mt.SetDestructableFieldReal(id, fieldId, value) end

---@param id integer 物编 4CC
---@param fieldId integer 项目字段表中的编号
---@param value string
---@return boolean
function mt.SetDestructableFieldString(id, fieldId, value) end
