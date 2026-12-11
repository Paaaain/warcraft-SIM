//===========================================================================
// DbCompat.j — 补充 .j 中缺少的标准库声明
// 由 tools/gen_jass_compat.lua 从 .meta 生成，请勿手工修改。
//===========================================================================

native AddLightning takes string codeName, boolean checkVisibility, real x1, real y1, real x2, real y2 returns lightning
native AddLightningEx takes string codeName, boolean checkVisibility, real x1, real y1, real z1, real x2, real y2, real z2 returns lightning
function AddLightningLoc takes string codeName, location where1, location where2 returns lightning
function AddSpecialEffectTargetDestructableBJ takes string attachPointName, widget targetWidget, string modelName returns effect
function AddSpecialEffectTargetItemBJ takes string attachPointName, widget targetWidget, string modelName returns effect
native ConvertAttackType takes integer i returns attacktype
native ConvertDamageType takes integer i returns damagetype
native ConvertPathingType takes integer i returns pathingtype
native ConvertPlayerScore takes integer i returns playerscore
native ConvertSoundType takes integer i returns soundtype
native ConvertWeaponType takes integer i returns weapontype
native CreateImage takes string file, real sizeX, real sizeY, real sizeZ, real posX, real posY, real posZ, real originX, real originY, real originZ, integer imageType returns image
function CreateImageBJ takes string file, real size, location where, real zOffset, integer imageType returns image
function CreateMultiboardBJ takes integer cols, integer rows, string title returns multiboard
native CreateUbersplat takes real x, real y, string name, integer red, integer green, integer blue, integer alpha, boolean forcePaused, boolean noBirthTime returns ubersplat
function CreateUbersplatBJ takes location where, string name, real red, real green, real blue, real alpha, boolean forcePaused, boolean noBirthTime returns ubersplat
native DecUnitAbilityLevel takes unit whichUnit, integer abilcode returns integer
function DecUnitAbilityLevelSwapped takes integer abilcode, unit whichUnit returns integer
native DestroyImage takes image whichImage returns nothing
native DestroyLightning takes lightning whichBolt returns boolean
function DestroyLightningBJ takes lightning whichBolt returns boolean
function DestroyMultiboardBJ takes multiboard mb returns nothing
native DestroyUbersplat takes ubersplat whichSplat returns nothing
native EnableDragSelect takes boolean state, boolean ui returns nothing
native EnableMinimapFilterButtons takes boolean enableAlly, boolean enableCreep returns nothing
native EnablePreSelect takes boolean state, boolean ui returns nothing
native EnableSelect takes boolean state, boolean ui returns nothing
native FinishUbersplat takes ubersplat whichSplat returns nothing
native FlushChildHashtable takes hashtable table, integer parentKey returns nothing
function FlushChildHashtableBJ takes integer missionKey, hashtable table returns nothing
native FlushParentHashtable takes hashtable table returns nothing
function FlushParentHashtableBJ takes hashtable table returns nothing
native GetAbilityEffect takes string abilityString, effecttype t, integer index returns string
function GetAbilityEffectBJ takes integer abilcode, effecttype t, integer index returns string
native GetAbilityEffectById takes integer abilityId, effecttype t, integer index returns string
function GetAbilityName takes integer abilcode returns string
native GetAbilitySound takes string abilityString, soundtype t returns string
function GetAbilitySoundBJ takes integer abilcode, soundtype t returns string
native GetAbilitySoundById takes integer abilityId, soundtype t returns string
native GetCreepCampFilterState takes nothing returns boolean
native GetDestructableName takes destructable d returns string
native GetEventDamageSource takes nothing returns unit
function GetFadeFromSecondsAsReal takes real seconds returns real
native GetHandleId takes handle h returns integer
function GetHandleIdBJ takes handle h returns integer
native GetHeroProperName takes unit whichHero returns string
native GetItemCharges takes item whichItem returns integer
native GetItemName takes item whichItem returns string
native GetItemUserData takes item whichItem returns integer
function GetLastCreatedHashtableBJ takes nothing returns hashtable
function GetLastCreatedImage takes nothing returns image
function GetLastCreatedLightningBJ takes nothing returns lightning
function GetLastCreatedMultiboard takes nothing returns multiboard
function GetLastCreatedUbersplat takes nothing returns ubersplat
native GetLightningColorA takes lightning whichBolt returns real
function GetLightningColorABJ takes lightning whichBolt returns real
native GetLightningColorB takes lightning whichBolt returns real
function GetLightningColorBBJ takes lightning whichBolt returns real
native GetLightningColorG takes lightning whichBolt returns real
function GetLightningColorGBJ takes lightning whichBolt returns real
native GetLightningColorR takes lightning whichBolt returns real
function GetLightningColorRBJ takes lightning whichBolt returns real
native GetLocationZ takes location whichLocation returns real
native GetObjectName takes integer objectId returns string
native GetPlayerScore takes player whichPlayer, playerscore whichPlayerScore returns integer
function GetPlayerTaxRateBJ takes playerstate whichResource, player sourcePlayer, player otherPlayer returns integer
native GetSelectedUnit takes nothing returns unit
native GetSpellTargetDestructable takes nothing returns destructable
native GetSpellTargetItem takes nothing returns item
native GetSpellTargetLoc takes nothing returns location
native GetSpellTargetUnit takes nothing returns unit
native GetSpellTargetX takes nothing returns real
native GetSpellTargetY takes nothing returns real
native GetTerrainType takes real x, real y returns integer
function GetTerrainTypeBJ takes location where returns integer
native GetTerrainVariance takes real x, real y returns integer
function GetTerrainVarianceBJ takes location where returns integer
native GetTriggerDestructable takes nothing returns destructable
native GetUnitAbilityLevel takes unit whichUnit, integer abilcode returns integer
function GetUnitAbilityLevelSwapped takes integer abilcode, unit whichUnit returns integer
native GetUnitCurrentOrder takes unit whichUnit returns integer
native GetUnitLevel takes unit whichUnit returns integer
native GetUnitRallyDestructable takes unit whichUnit returns destructable
native GetUnitRallyPoint takes unit whichUnit returns location
native GetUnitRallyUnit takes unit whichUnit returns unit
function GroupTargetItemOrder takes group whichGroup, string order, widget targetWidget returns boolean
native HaveSavedBoolean takes hashtable table, integer parentKey, integer childKey returns boolean
native HaveSavedHandle takes hashtable table, integer parentKey, integer childKey returns boolean
native HaveSavedInteger takes hashtable table, integer parentKey, integer childKey returns boolean
native HaveSavedReal takes hashtable table, integer parentKey, integer childKey returns boolean
native HaveSavedString takes hashtable table, integer parentKey, integer childKey returns boolean
function HaveSavedValue takes integer key, integer valueType, integer missionKey, hashtable table returns boolean
native IncUnitAbilityLevel takes unit whichUnit, integer abilcode returns integer
function IncUnitAbilityLevelSwapped takes integer abilcode, unit whichUnit returns integer
native InitHashtable takes nothing returns hashtable
function InitHashtableBJ takes nothing returns hashtable
native IsPointBlighted takes real x, real y returns boolean
function IsPointBlightedBJ takes location where returns boolean
native IsTerrainPathable takes real x, real y, pathingtype t returns boolean
function IsTerrainPathableBJ takes location where, pathingtype t returns boolean
native IssueInstantPointOrder takes unit whichUnit, string order, real x, real y, widget instantTargetWidget returns boolean
native IssueInstantPointOrderById takes unit whichUnit, integer order, real x, real y, widget instantTargetWidget returns boolean
function IssueTargetItemOrder takes unit whichUnit, string order, widget targetWidget returns boolean
native LoadAbilityHandle takes hashtable table, integer parentKey, integer childKey returns ability
function LoadAbilityHandleBJ takes integer key, integer missionKey, hashtable table returns ability
native LoadBoolean takes hashtable table, integer parentKey, integer childKey returns boolean
function LoadBooleanBJ takes integer key, integer missionKey, hashtable table returns boolean
native LoadBooleanExprHandle takes hashtable table, integer parentKey, integer childKey returns boolexpr
function LoadBooleanExprHandleBJ takes integer key, integer missionKey, hashtable table returns boolexpr
native LoadButtonHandle takes hashtable table, integer parentKey, integer childKey returns button
function LoadButtonHandleBJ takes integer key, integer missionKey, hashtable table returns button
native LoadDefeatConditionHandle takes hashtable table, integer parentKey, integer childKey returns defeatcondition
function LoadDefeatConditionHandleBJ takes integer key, integer missionKey, hashtable table returns defeatcondition
native LoadDestructableHandle takes hashtable table, integer parentKey, integer childKey returns destructable
function LoadDestructableHandleBJ takes integer key, integer missionKey, hashtable table returns destructable
native LoadDialogHandle takes hashtable table, integer parentKey, integer childKey returns dialog
function LoadDialogHandleBJ takes integer key, integer missionKey, hashtable table returns dialog
native LoadEffectHandle takes hashtable table, integer parentKey, integer childKey returns effect
function LoadEffectHandleBJ takes integer key, integer missionKey, hashtable table returns effect
native LoadFogModifierHandle takes hashtable table, integer parentKey, integer childKey returns fogmodifier
function LoadFogModifierHandleBJ takes integer key, integer missionKey, hashtable table returns fogmodifier
native LoadFogStateHandle takes hashtable table, integer parentKey, integer childKey returns fogstate
function LoadFogStateHandleBJ takes integer key, integer missionKey, hashtable table returns fogstate
native LoadForceHandle takes hashtable table, integer parentKey, integer childKey returns force
function LoadForceHandleBJ takes integer key, integer missionKey, hashtable table returns force
native LoadGroupHandle takes hashtable table, integer parentKey, integer childKey returns group
function LoadGroupHandleBJ takes integer key, integer missionKey, hashtable table returns group
native LoadHashtableHandle takes hashtable table, integer parentKey, integer childKey returns hashtable
function LoadHashtableHandleBJ takes integer key, integer missionKey, hashtable table returns hashtable
native LoadImageHandle takes hashtable table, integer parentKey, integer childKey returns image
function LoadImageHandleBJ takes integer key, integer missionKey, hashtable table returns image
native LoadInteger takes hashtable table, integer parentKey, integer childKey returns integer
function LoadIntegerBJ takes integer key, integer missionKey, hashtable table returns integer
native LoadItemHandle takes hashtable table, integer parentKey, integer childKey returns item
function LoadItemHandleBJ takes integer key, integer missionKey, hashtable table returns item
native LoadItemPoolHandle takes hashtable table, integer parentKey, integer childKey returns itempool
function LoadItemPoolHandleBJ takes integer key, integer missionKey, hashtable table returns itempool
native LoadLeaderboardHandle takes hashtable table, integer parentKey, integer childKey returns leaderboard
function LoadLeaderboardHandleBJ takes integer key, integer missionKey, hashtable table returns leaderboard
native LoadLightningHandle takes hashtable table, integer parentKey, integer childKey returns lightning
function LoadLightningHandleBJ takes integer key, integer missionKey, hashtable table returns lightning
native LoadLocationHandle takes hashtable table, integer parentKey, integer childKey returns location
function LoadLocationHandleBJ takes integer key, integer missionKey, hashtable table returns location
native LoadMultiboardHandle takes hashtable table, integer parentKey, integer childKey returns multiboard
function LoadMultiboardHandleBJ takes integer key, integer missionKey, hashtable table returns multiboard
native LoadMultiboardItemHandle takes hashtable table, integer parentKey, integer childKey returns multiboarditem
function LoadMultiboardItemHandleBJ takes integer key, integer missionKey, hashtable table returns multiboarditem
native LoadPlayerHandle takes hashtable table, integer parentKey, integer childKey returns player
function LoadPlayerHandleBJ takes integer key, integer missionKey, hashtable table returns player
native LoadQuestHandle takes hashtable table, integer parentKey, integer childKey returns quest
function LoadQuestHandleBJ takes integer key, integer missionKey, hashtable table returns quest
native LoadQuestItemHandle takes hashtable table, integer parentKey, integer childKey returns questitem
function LoadQuestItemHandleBJ takes integer key, integer missionKey, hashtable table returns questitem
native LoadReal takes hashtable table, integer parentKey, integer childKey returns real
function LoadRealBJ takes integer key, integer missionKey, hashtable table returns real
native LoadRectHandle takes hashtable table, integer parentKey, integer childKey returns rect
function LoadRectHandleBJ takes integer key, integer missionKey, hashtable table returns rect
native LoadRegionHandle takes hashtable table, integer parentKey, integer childKey returns region
function LoadRegionHandleBJ takes integer key, integer missionKey, hashtable table returns region
native LoadSoundHandle takes hashtable table, integer parentKey, integer childKey returns sound
function LoadSoundHandleBJ takes integer key, integer missionKey, hashtable table returns sound
native LoadStr takes hashtable table, integer parentKey, integer childKey returns string
function LoadStringBJ takes integer key, integer missionKey, hashtable table returns string
native LoadTextTagHandle takes hashtable table, integer parentKey, integer childKey returns texttag
function LoadTextTagHandleBJ takes integer key, integer missionKey, hashtable table returns texttag
native LoadTimerDialogHandle takes hashtable table, integer parentKey, integer childKey returns timerdialog
function LoadTimerDialogHandleBJ takes integer key, integer missionKey, hashtable table returns timerdialog
native LoadTimerHandle takes hashtable table, integer parentKey, integer childKey returns timer
function LoadTimerHandleBJ takes integer key, integer missionKey, hashtable table returns timer
native LoadTrackableHandle takes hashtable table, integer parentKey, integer childKey returns trackable
function LoadTrackableHandleBJ takes integer key, integer missionKey, hashtable table returns trackable
native LoadTriggerActionHandle takes hashtable table, integer parentKey, integer childKey returns triggeraction
function LoadTriggerActionHandleBJ takes integer key, integer missionKey, hashtable table returns triggeraction
native LoadTriggerConditionHandle takes hashtable table, integer parentKey, integer childKey returns triggercondition
function LoadTriggerConditionHandleBJ takes integer key, integer missionKey, hashtable table returns triggercondition
native LoadTriggerEventHandle takes hashtable table, integer parentKey, integer childKey returns event
function LoadTriggerEventHandleBJ takes integer key, integer missionKey, hashtable table returns event
native LoadTriggerHandle takes hashtable table, integer parentKey, integer childKey returns trigger
function LoadTriggerHandleBJ takes integer key, integer missionKey, hashtable table returns trigger
native LoadUbersplatHandle takes hashtable table, integer parentKey, integer childKey returns ubersplat
function LoadUbersplatHandleBJ takes integer key, integer missionKey, hashtable table returns ubersplat
native LoadUnitHandle takes hashtable table, integer parentKey, integer childKey returns unit
function LoadUnitHandleBJ takes integer key, integer missionKey, hashtable table returns unit
native LoadUnitPoolHandle takes hashtable table, integer parentKey, integer childKey returns unitpool
function LoadUnitPoolHandleBJ takes integer key, integer missionKey, hashtable table returns unitpool
native LoadWidgetHandle takes hashtable table, integer parentKey, integer childKey returns widget
function LoadWidgetHandleBJ takes integer key, integer missionKey, hashtable table returns widget
native MoveLightning takes lightning whichBolt, boolean checkVisibility, real x1, real y1, real x2, real y2 returns boolean
native MoveLightningEx takes lightning whichBolt, boolean checkVisibility, real x1, real y1, real z1, real x2, real y2, real z2 returns boolean
function MoveLightningLoc takes lightning whichBolt, location where1, location where2 returns boolean
function MultiboardDisplayBJ takes boolean show, multiboard mb returns nothing
function MultiboardMinimizeBJ takes boolean minimize, multiboard mb returns nothing
function MultiboardSetItemColorBJ takes multiboard mb, integer col, integer row, real red, real green, real blue, real transparency returns nothing
function MultiboardSetItemIconBJ takes multiboard mb, integer col, integer row, string iconFileName returns nothing
function MultiboardSetItemStyleBJ takes multiboard mb, integer col, integer row, boolean showValue, boolean showIcon returns nothing
function MultiboardSetItemValueBJ takes multiboard mb, integer col, integer row, string val returns nothing
function MultiboardSetItemWidthBJ takes multiboard mb, integer col, integer row, real width returns nothing
function MultiboardSetTitleTextColorBJ takes multiboard mb, real red, real green, real blue, real transparency returns nothing
native RemoveSavedBoolean takes hashtable table, integer parentKey, integer childKey returns nothing
native RemoveSavedHandle takes hashtable table, integer parentKey, integer childKey returns nothing
native RemoveSavedInteger takes hashtable table, integer parentKey, integer childKey returns nothing
native RemoveSavedReal takes hashtable table, integer parentKey, integer childKey returns nothing
native RemoveSavedString takes hashtable table, integer parentKey, integer childKey returns nothing
native ResetUbersplat takes ubersplat whichSplat returns nothing
native SaveAbilityHandle takes hashtable table, integer parentKey, integer childKey, ability whichAbility returns boolean
function SaveAbilityHandleBJ takes ability whichAbility, integer key, integer missionKey, hashtable table returns boolean
native SaveAgentHandle takes hashtable table, integer parentKey, integer childKey, agent whichAgent returns boolean
function SaveAgentHandleBJ takes agent whichAgent, integer key, integer missionKey, hashtable table returns boolean
native SaveBoolean takes hashtable table, integer parentKey, integer childKey, boolean value returns nothing
function SaveBooleanBJ takes boolean value, integer key, integer missionKey, hashtable table returns nothing
native SaveBooleanExprHandle takes hashtable table, integer parentKey, integer childKey, boolexpr whichBoolexpr returns boolean
function SaveBooleanExprHandleBJ takes boolexpr whichBoolexpr, integer key, integer missionKey, hashtable table returns boolean
native SaveButtonHandle takes hashtable table, integer parentKey, integer childKey, button whichButton returns boolean
function SaveButtonHandleBJ takes button whichButton, integer key, integer missionKey, hashtable table returns boolean
native SaveDefeatConditionHandle takes hashtable table, integer parentKey, integer childKey, defeatcondition whichDefeatcondition returns boolean
function SaveDefeatConditionHandleBJ takes defeatcondition whichDefeatcondition, integer key, integer missionKey, hashtable table returns boolean
native SaveDestructableHandle takes hashtable table, integer parentKey, integer childKey, destructable whichDestructable returns boolean
function SaveDestructableHandleBJ takes destructable whichDestructable, integer key, integer missionKey, hashtable table returns boolean
native SaveDialogHandle takes hashtable table, integer parentKey, integer childKey, dialog whichDialog returns boolean
function SaveDialogHandleBJ takes dialog whichDialog, integer key, integer missionKey, hashtable table returns boolean
native SaveEffectHandle takes hashtable table, integer parentKey, integer childKey, effect whichEffect returns boolean
function SaveEffectHandleBJ takes effect whichEffect, integer key, integer missionKey, hashtable table returns boolean
native SaveFogModifierHandle takes hashtable table, integer parentKey, integer childKey, fogmodifier whichFogModifier returns boolean
function SaveFogModifierHandleBJ takes fogmodifier whichFogModifier, integer key, integer missionKey, hashtable table returns boolean
native SaveFogStateHandle takes hashtable table, integer parentKey, integer childKey, fogstate whichFogState returns boolean
function SaveFogStateHandleBJ takes fogstate whichFogState, integer key, integer missionKey, hashtable table returns boolean
native SaveForceHandle takes hashtable table, integer parentKey, integer childKey, force whichForce returns boolean
function SaveForceHandleBJ takes force whichForce, integer key, integer missionKey, hashtable table returns boolean
native SaveGroupHandle takes hashtable table, integer parentKey, integer childKey, group whichGroup returns boolean
function SaveGroupHandleBJ takes group whichGroup, integer key, integer missionKey, hashtable table returns boolean
native SaveHashtableHandle takes hashtable table, integer parentKey, integer childKey, hashtable whichHashtable returns boolean
function SaveHashtableHandleBJ takes hashtable whichHashtable, integer key, integer missionKey, hashtable table returns boolean
native SaveImageHandle takes hashtable table, integer parentKey, integer childKey, image whichImage returns boolean
function SaveImageHandleBJ takes image whichImage, integer key, integer missionKey, hashtable table returns boolean
native SaveInteger takes hashtable table, integer parentKey, integer childKey, integer value returns nothing
function SaveIntegerBJ takes integer value, integer key, integer missionKey, hashtable table returns nothing
native SaveItemHandle takes hashtable table, integer parentKey, integer childKey, item whichItem returns boolean
function SaveItemHandleBJ takes item whichItem, integer key, integer missionKey, hashtable table returns boolean
native SaveItemPoolHandle takes hashtable table, integer parentKey, integer childKey, itempool whichItempool returns boolean
function SaveItemPoolHandleBJ takes itempool whichItempool, integer key, integer missionKey, hashtable table returns boolean
native SaveLeaderboardHandle takes hashtable table, integer parentKey, integer childKey, leaderboard whichLeaderboard returns boolean
function SaveLeaderboardHandleBJ takes leaderboard whichLeaderboard, integer key, integer missionKey, hashtable table returns boolean
native SaveLightningHandle takes hashtable table, integer parentKey, integer childKey, lightning whichLightning returns boolean
function SaveLightningHandleBJ takes lightning whichLightning, integer key, integer missionKey, hashtable table returns boolean
native SaveLocationHandle takes hashtable table, integer parentKey, integer childKey, location whichLocation returns boolean
function SaveLocationHandleBJ takes location whichLocation, integer key, integer missionKey, hashtable table returns boolean
native SaveMultiboardHandle takes hashtable table, integer parentKey, integer childKey, multiboard whichMultiboard returns boolean
function SaveMultiboardHandleBJ takes multiboard whichMultiboard, integer key, integer missionKey, hashtable table returns boolean
native SaveMultiboardItemHandle takes hashtable table, integer parentKey, integer childKey, multiboarditem whichMultiboarditem returns boolean
function SaveMultiboardItemHandleBJ takes multiboarditem whichMultiboarditem, integer key, integer missionKey, hashtable table returns boolean
native SavePlayerHandle takes hashtable table, integer parentKey, integer childKey, player whichPlayer returns boolean
function SavePlayerHandleBJ takes player whichPlayer, integer key, integer missionKey, hashtable table returns boolean
native SaveQuestHandle takes hashtable table, integer parentKey, integer childKey, quest whichQuest returns boolean
function SaveQuestHandleBJ takes quest whichQuest, integer key, integer missionKey, hashtable table returns boolean
native SaveQuestItemHandle takes hashtable table, integer parentKey, integer childKey, questitem whichQuestitem returns boolean
function SaveQuestItemHandleBJ takes questitem whichQuestitem, integer key, integer missionKey, hashtable table returns boolean
native SaveReal takes hashtable table, integer parentKey, integer childKey, real value returns nothing
function SaveRealBJ takes real value, integer key, integer missionKey, hashtable table returns nothing
native SaveRectHandle takes hashtable table, integer parentKey, integer childKey, rect whichRect returns boolean
function SaveRectHandleBJ takes rect whichRect, integer key, integer missionKey, hashtable table returns boolean
native SaveRegionHandle takes hashtable table, integer parentKey, integer childKey, region whichRegion returns boolean
function SaveRegionHandleBJ takes region whichRegion, integer key, integer missionKey, hashtable table returns boolean
native SaveSoundHandle takes hashtable table, integer parentKey, integer childKey, sound whichSound returns boolean
function SaveSoundHandleBJ takes sound whichSound, integer key, integer missionKey, hashtable table returns boolean
native SaveStr takes hashtable table, integer parentKey, integer childKey, string value returns boolean
function SaveStringBJ takes string value, integer key, integer missionKey, hashtable table returns boolean
native SaveTextTagHandle takes hashtable table, integer parentKey, integer childKey, texttag whichTexttag returns boolean
function SaveTextTagHandleBJ takes texttag whichTexttag, integer key, integer missionKey, hashtable table returns boolean
native SaveTimerDialogHandle takes hashtable table, integer parentKey, integer childKey, timerdialog whichTimerdialog returns boolean
function SaveTimerDialogHandleBJ takes timerdialog whichTimerdialog, integer key, integer missionKey, hashtable table returns boolean
native SaveTimerHandle takes hashtable table, integer parentKey, integer childKey, timer whichTimer returns boolean
function SaveTimerHandleBJ takes timer whichTimer, integer key, integer missionKey, hashtable table returns boolean
native SaveTrackableHandle takes hashtable table, integer parentKey, integer childKey, trackable whichTrackable returns boolean
function SaveTrackableHandleBJ takes trackable whichTrackable, integer key, integer missionKey, hashtable table returns boolean
native SaveTriggerActionHandle takes hashtable table, integer parentKey, integer childKey, triggeraction whichTriggeraction returns boolean
function SaveTriggerActionHandleBJ takes triggeraction whichTriggeraction, integer key, integer missionKey, hashtable table returns boolean
native SaveTriggerConditionHandle takes hashtable table, integer parentKey, integer childKey, triggercondition whichTriggercondition returns boolean
function SaveTriggerConditionHandleBJ takes triggercondition whichTriggercondition, integer key, integer missionKey, hashtable table returns boolean
native SaveTriggerEventHandle takes hashtable table, integer parentKey, integer childKey, event whichEvent returns boolean
function SaveTriggerEventHandleBJ takes event whichEvent, integer key, integer missionKey, hashtable table returns boolean
native SaveTriggerHandle takes hashtable table, integer parentKey, integer childKey, trigger whichTrigger returns boolean
function SaveTriggerHandleBJ takes trigger whichTrigger, integer key, integer missionKey, hashtable table returns boolean
native SaveUbersplatHandle takes hashtable table, integer parentKey, integer childKey, ubersplat whichUbersplat returns boolean
function SaveUbersplatHandleBJ takes ubersplat whichUbersplat, integer key, integer missionKey, hashtable table returns boolean
native SaveUnitHandle takes hashtable table, integer parentKey, integer childKey, unit whichUnit returns boolean
function SaveUnitHandleBJ takes unit whichUnit, integer key, integer missionKey, hashtable table returns boolean
native SaveUnitPoolHandle takes hashtable table, integer parentKey, integer childKey, unitpool whichUnitpool returns boolean
function SaveUnitPoolHandleBJ takes unitpool whichUnitpool, integer key, integer missionKey, hashtable table returns boolean
native SaveWidgetHandle takes hashtable table, integer parentKey, integer childKey, widget whichWidget returns boolean
function SaveWidgetHandleBJ takes widget whichWidget, integer key, integer missionKey, hashtable table returns boolean
native SetCreepCampFilterState takes boolean state returns nothing
native SetImageAboveWater takes image whichImage, boolean flag, boolean useWaterAlpha returns nothing
native SetImageColor takes image whichImage, integer red, integer green, integer blue, integer alpha returns nothing
function SetImageColorBJ takes image whichImage, real red, real green, real blue, real alpha returns nothing
native SetImageConstantHeight takes image whichImage, boolean flag, real height returns nothing
native SetImagePosition takes image whichImage, real x, real y, real z returns nothing
function SetImagePositionBJ takes image whichImage, location where, real zOffset returns nothing
native SetImageRender takes image whichImage, boolean flag returns nothing
native SetImageRenderAlways takes image whichImage, boolean flag returns nothing
native SetImageType takes image whichImage, integer imageType returns nothing
native SetItemCharges takes item whichItem, integer charges returns nothing
native SetItemUserData takes item whichItem, integer data returns nothing
native SetLightningColor takes lightning whichBolt, real r, real g, real b, real a returns boolean
function SetLightningColorBJ takes lightning whichBolt, real r, real g, real b, real a returns boolean
function SetPlayerTaxRateBJ takes integer rate, playerstate whichResource, player sourcePlayer, player otherPlayer returns nothing
native SetTerrainPathable takes real x, real y, pathingtype t, boolean flag returns nothing
function SetTerrainPathableBJ takes location where, pathingtype t, boolean flag returns nothing
native SetTerrainType takes real x, real y, integer terrainType, integer variation, integer area, integer shape returns nothing
function SetTerrainTypeBJ takes location where, integer terrainType, integer variation, integer area, integer shape returns nothing
native SetTextTagAge takes texttag t, real age returns nothing
function SetTextTagAgeBJ takes texttag tt, real age returns nothing
native SetTextTagFadepoint takes texttag t, real fadepoint returns nothing
function SetTextTagFadepointBJ takes texttag tt, real fadepoint returns nothing
native SetTextTagLifespan takes texttag t, real lifespan returns nothing
function SetTextTagLifespanBJ takes texttag tt, real lifespan returns nothing
native SetTextTagPermanent takes texttag t, boolean flag returns nothing
function SetTextTagPermanentBJ takes texttag tt, boolean flag returns nothing
function SetTextTagPosBJ takes texttag tt, location loc, real zOffset returns nothing
function SetTextTagPosUnitBJ takes texttag tt, unit whichUnit, real zOffset returns nothing
native SetTextTagSuspended takes texttag t, boolean flag returns nothing
function SetTextTagSuspendedBJ takes texttag tt, boolean flag returns nothing
function SetTextTagTextBJ takes texttag tt, string s, real size returns nothing
native SetUbersplatRender takes ubersplat whichSplat, boolean flag returns nothing
native SetUbersplatRenderAlways takes ubersplat whichSplat, boolean flag returns nothing
native SetUnitAbilityLevel takes unit whichUnit, integer abilcode, integer level returns integer
function SetUnitAbilityLevelSwapped takes integer abilcode, unit whichUnit, integer level returns integer
native SetUnitPointValueByType takes integer unitType, integer newPointValue returns nothing
function SetUnitRallyDestructable takes unit whichUnit, destructable targDest returns nothing
function SetUnitRallyPoint takes unit whichUnit, location targPos returns nothing
function SetUnitRallyUnit takes unit whichUnit, unit targUnit returns nothing
native SetWaterDeforms takes boolean val returns nothing
native ShowImage takes image whichImage, boolean flag returns nothing
function ShowImageBJ takes boolean flag, image whichImage returns nothing
native ShowUbersplat takes ubersplat whichSplat, boolean flag returns nothing
function ShowUbersplatBJ takes boolean flag, ubersplat whichSplat returns nothing
native StringCase takes string source, boolean upper returns string
native StringHash takes string s returns integer
function StringHashBJ takes string s returns integer
native StringLength takes string s returns integer
function TriggerRegisterPlayerEventLeave takes trigger trig, player whichPlayer returns event
native UnitAddType takes unit whichUnit, unittype whichUnitType returns boolean
function UnitAddTypeBJ takes unittype whichType, unit whichUnit returns boolean
native UnitDamagePoint takes unit whichUnit, real delay, real radius, real x, real y, real amount, boolean attack, boolean ranged, attacktype attackType, damagetype damageType, weapontype weaponType returns boolean
function UnitDamagePointLoc takes unit whichUnit, real delay, real radius, location loc, real amount, attacktype whichAttack, damagetype whichDamage returns boolean
native UnitDamageTarget takes unit whichUnit, widget target, real amount, boolean attack, boolean ranged, attacktype attackType, damagetype damageType, weapontype weaponType returns boolean
function UnitDamageTargetBJ takes unit whichUnit, unit target, real amount, attacktype whichAttack, damagetype whichDamage returns boolean
native UnitDropItemPoint takes unit whichUnit, item whichItem, real x, real y returns boolean
function UnitDropItemPointBJ takes unit whichUnit, item whichItem, real x, real y returns boolean
function UnitDropItemPointLoc takes unit whichUnit, item whichItem, location loc returns boolean
native UnitDropItemSlot takes unit whichUnit, item whichItem, integer slot returns boolean
function UnitDropItemSlotBJ takes unit whichUnit, item whichItem, integer slot returns boolean
native UnitDropItemTarget takes unit whichUnit, item whichItem, widget target returns boolean
function UnitDropItemTargetBJ takes unit whichUnit, item whichItem, widget target returns boolean
function UnitHasBuffBJ takes unit whichUnit, integer buffcode returns boolean
function UnitInventoryCount takes unit whichUnit returns integer
native UnitInventorySize takes unit whichUnit returns integer
function UnitInventorySizeBJ takes unit whichUnit returns integer
native UnitMakeAbilityPermanent takes unit whichUnit, boolean permanent, integer abilityId returns boolean
function UnitMakeAbilityPermanentBJ takes boolean permanent, integer abilityId, unit whichUnit returns boolean
function UnitRemoveBuffBJ takes integer buffcode, unit whichUnit returns boolean
native UnitRemoveType takes unit whichUnit, unittype whichUnitType returns boolean
function UnitRemoveTypeBJ takes unittype whichType, unit whichUnit returns boolean
native string takes nothing returns string
