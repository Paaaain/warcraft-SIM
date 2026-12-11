//===========================================================================
// MerkavaApi.j — 由 Jass/Japi/MerkavaApi.lua 转换的 native 声明
//===========================================================================

native TimerDialogSetRemainingSeconds takes timerdialog dialog, real seconds returns nothing
native TestBlinkPlace takes unit whichUnit, location where returns boolean
native RegisterCmScriptEvent takes integer eventId returns boolean
native SetCmScriptCallback takes code callback returns nothing
native GetCmEventId takes nothing returns integer
native GetCmUnit takes nothing returns unit
native SetUnitDeathDestroy takes unit whichUnit, boolean destroy returns nothing
native ChangeModel takes handle objectHandle, string modelPath, boolean notifyChange returns boolean
native GetModelFile takes handle objectHandle returns string
native SetUnitSubAnim takes unit whichUnit, integer animId, boolean isAdd returns boolean
native SetUnitPrimaryAnim takes unit whichUnit, integer animId, integer animFlags, boolean notifyChange returns integer
native QueueUnitPrimaryAnim takes unit whichUnit, integer animId, integer animFlags, boolean notifyChange returns nothing
native GetUnitAttackSpeed takes unit whichUnit returns real
native SetUnitAttackSpeed takes unit whichUnit, real attackSpeed returns nothing
native ResetUnitAttackCooldown takes unit whichUnit returns nothing
native SetUnitAutoAttack takes unit whichUnit, boolean enable returns nothing
native GetUnitAatkTargs takes unit whichUnit, integer attackIndex returns integer
native SetUnitAatkTargs takes unit whichUnit, integer attackIndex, integer target returns nothing
native IsUnitIdle takes unit whichUnit returns boolean
native SetUnitPermInvis takes unit whichUnit, boolean enable, real fade returns nothing
native SetUnitAllowTurningOnly takes unit whichUnit, boolean enable returns nothing
native UnitShareDetectable takes unit whichUnit, player whichPlayer, boolean flag returns nothing
native SetUnitWindWalk takes unit whichUnit, boolean makeWalkthru returns nothing
native SetUnitWindWalkBlock takes unit whichUnit, boolean makeBlock returns nothing
native SetUnitGhostVisible takes unit whichUnit, boolean makeWalkthru, boolean makeBuildable returns nothing
native CheckUnitTargetFlags takes unit whichTarget, unit whichSource, integer targetFlags returns boolean
native GetWidgetTargetFlags takes widget whichWidget returns integer
native TriggerRegisterGameEvent takes trigger whichTrigger, integer eventId returns event
native TriggerRegisterPlayerEvent takes trigger whichTrigger, player whichPlayer, integer eventId returns event
native TriggerRegisterPlayerUnitEvent takes trigger whichTrigger, player whichPlayer, integer eventId, boolexpr filter returns event
native TriggerRemoveEvent takes trigger whichTrigger, event whichEvent returns nothing
native GetMiscInteger takes string section, string key, integer index returns integer
native GetMiscReal takes string section, string key, integer index returns real
native GetMiscBoolean takes string section, string key, integer index returns boolean
native GetMiscString takes string section, string key, integer index returns string
native GetMiscNumValues takes string section, string key returns integer
native CreateUnitDB takes integer parentId, integer childId returns boolean
native SetUnitFieldInteger takes integer id, integer fieldId, integer value returns boolean
native SetUnitFieldReal takes integer id, integer fieldId, real value returns boolean
native SetUnitFieldString takes integer id, integer fieldId, string value returns boolean
native CreateItemDB takes integer parentId, integer childId returns boolean
native SetItemFieldInteger takes integer id, integer fieldId, integer value returns boolean
native SetItemFieldReal takes integer id, integer fieldId, real value returns boolean
native SetItemFieldString takes integer id, integer fieldId, string value returns boolean
native CreateAbilityDB takes integer parentId, integer childId returns boolean
native SetAbilityFieldInteger takes integer id, integer fieldId, integer level, integer value returns boolean
native SetAbilityFieldReal takes integer id, integer fieldId, integer level, real value returns boolean
native SetAbilityFieldString takes integer id, integer fieldId, integer level, string value returns boolean
native CreateBuffDB takes integer parentId, integer childId returns boolean
native SetBuffFieldInteger takes integer id, integer fieldId, integer value returns boolean
native SetBuffFieldReal takes integer id, integer fieldId, real value returns boolean
native SetBuffFieldString takes integer id, integer fieldId, string value returns boolean
native CreateUpgradeDB takes integer parentId, integer childId returns boolean
native SetUpgradeFieldInteger takes integer id, integer fieldId, integer level, integer value returns boolean
native SetUpgradeFieldReal takes integer id, integer fieldId, integer level, real value returns boolean
native SetUpgradeFieldString takes integer id, integer fieldId, integer level, string value returns boolean
native CreateDoodadDB takes integer parentId, integer childId returns boolean
native SetDoodadFieldInteger takes integer id, integer fieldId, integer value, integer variation returns boolean
native SetDoodadFieldReal takes integer id, integer fieldId, real value, integer variation returns boolean
native SetDoodadFieldString takes integer id, integer fieldId, string value, integer variation returns boolean
native CreateDestructableDB takes integer parentId, integer childId returns boolean
native SetDestructableFieldInteger takes integer id, integer fieldId, integer value returns boolean
native SetDestructableFieldReal takes integer id, integer fieldId, real value returns boolean
native SetDestructableFieldString takes integer id, integer fieldId, string value returns boolean
