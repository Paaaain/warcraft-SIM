---@meta Merkava

---@class jass.japi
local mt = {}

---@enum Merkava.EventId
local enum = {
    0xE00001, -- 额外状态条更新
    0xE00002, -- 额外状态条绑定单位
    0xE00003, -- 额外状态条释放单位
}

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
