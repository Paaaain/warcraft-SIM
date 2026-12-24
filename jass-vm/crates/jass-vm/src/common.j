type agent extends handle
type aidifficulty extends handle
type alliancetype extends handle
type attacktype extends handle
type blendmode extends handle
type camerafield extends handle
type camerasetup extends handle
type damagetype extends handle
type dzeffectgroup extends handle
type effecttype extends handle
type eventid extends handle
type fogstate extends handle
type frame extends handle
type gamedifficulty extends handle
type gamespeed extends handle
type gamestate extends handle
type gametype extends handle
type image extends handle
type itempool extends handle
type itemtype extends handle
type lightning extends handle
type mapcontrol extends handle
type mapdensity extends handle
type mapflag extends handle
type mapsetting extends handle
type mapvisibility extends handle
type pathingtype extends handle
type placement extends handle
type playercolor extends handle
type playergameresult extends handle
type playerscore extends handle
type playerslotstate extends handle
type playerstate extends handle
type race extends handle
type racepreference extends handle
type raritycontrol extends handle
type soundtype extends handle
type startlocprio extends handle
type terraindeformation extends handle
type texmapflags extends handle
type texttag extends handle
type triggeraction extends handle
type ubersplat extends handle
type unitpool extends handle
type unitstate extends handle
type unittype extends handle
type version extends handle
type volumegroup extends handle
type weapontype extends handle
type weathereffect extends handle
type ability extends agent
type boolexpr extends agent
type button extends agent
type defeatcondition extends agent
type dialog extends agent
type dialogevent extends eventid
type effect extends agent
type event extends agent
type fgamestate extends gamestate
type fogmodifier extends agent
type force extends agent
type gamecache extends agent
type gameevent extends eventid
type group extends agent
type hashtable extends agent
type igamestate extends gamestate
type leaderboard extends agent
type limitop extends eventid
type location extends agent
type multiboard extends agent
type multiboarditem extends agent
type player extends agent
type playerevent extends eventid
type playerunitevent extends eventid
type quest extends agent
type questitem extends agent
type rect extends agent
type region extends agent
type sound extends agent
type timer extends agent
type timerdialog extends agent
type trackable extends agent
type trigger extends agent
type triggercondition extends agent
type unitevent extends eventid
type widget extends agent
type widgetevent extends eventid
type buff extends ability
type conditionfunc extends boolexpr
type destructable extends widget
type filterfunc extends boolexpr
type item extends widget
type unit extends widget
native AbilityId takes string p0 returns integer
native AbilityId2String takes integer p0 returns string
native Acos takes real p0 returns real
native AddHeroXP takes unit p0, integer p1, boolean p2 returns nothing
native AddIndicator takes widget p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native AddItemToAllStock takes integer p0, integer p1, integer p2 returns nothing
native AddItemToStock takes unit p0, integer p1, integer p2, integer p3 returns nothing
native AddLightning takes string p0, boolean p1, real p2, real p3, real p4, real p5 returns lightning
native AddLightningEx takes string p0, boolean p1, real p2, real p3, real p4, real p5, real p6, real p7 returns lightning
native AddPlayerTechResearched takes player p0, integer p1, integer p2 returns nothing
native AddResourceAmount takes unit p0, integer p1 returns nothing
native AddSpecialEffect takes string p0, real p1, real p2 returns effect
native AddSpecialEffectLoc takes string p0, location p1 returns effect
native AddSpecialEffectTarget takes string p0, widget p1, string p2 returns effect
native AddSpellEffect takes string p0, effecttype p1, real p2, real p3 returns effect
native AddSpellEffectById takes integer p0, effecttype p1, real p2, real p3 returns effect
native AddSpellEffectByIdLoc takes integer p0, effecttype p1, location p2 returns effect
native AddSpellEffectLoc takes string p0, effecttype p1, location p2 returns effect
native AddSpellEffectTarget takes string p0, effecttype p1, widget p2, string p3 returns effect
native AddSpellEffectTargetById takes integer p0, effecttype p1, widget p2, string p3 returns effect
native AddUnitAnimationProperties takes unit p0, string p1, boolean p2 returns nothing
native AddUnitToAllStock takes integer p0, integer p1, integer p2 returns nothing
native AddUnitToStock takes unit p0, integer p1, integer p2, integer p3 returns nothing
native AddWeatherEffect takes rect p0, integer p1 returns weathereffect
native AdjustCameraField takes camerafield p0, real p1, real p2 returns nothing
native And takes boolexpr p0, boolexpr p1 returns boolexpr
native Asin takes real p0 returns real
native Atan takes real p0 returns real
native Atan2 takes real p0, real p1 returns real
native AttachSoundToUnit takes sound p0, unit p1 returns nothing
native CachePlayerHeroData takes player p0 returns nothing
native CameraSetSmoothingFactor takes real p0 returns nothing
native CameraSetSourceNoise takes real p0, real p1 returns nothing
native CameraSetSourceNoiseEx takes real p0, real p1, boolean p2 returns nothing
native CameraSetTargetNoise takes real p0, real p1 returns nothing
native CameraSetTargetNoiseEx takes real p0, real p1, boolean p2 returns nothing
native CameraSetupApply takes camerasetup p0, boolean p1, boolean p2 returns nothing
native CameraSetupApplyForceDuration takes camerasetup p0, boolean p1, real p2 returns nothing
native CameraSetupApplyForceDurationWithZ takes camerasetup p0, real p1, real p2 returns nothing
native CameraSetupApplyWithZ takes camerasetup p0, real p1 returns nothing
native CameraSetupGetDestPositionLoc takes camerasetup p0 returns location
native CameraSetupGetDestPositionX takes camerasetup p0 returns real
native CameraSetupGetDestPositionY takes camerasetup p0 returns real
native CameraSetupGetField takes camerasetup p0, camerafield p1 returns real
native CameraSetupSetDestPosition takes camerasetup p0, real p1, real p2, real p3 returns nothing
native CameraSetupSetField takes camerasetup p0, camerafield p1, real p2, real p3 returns nothing
native ChangeLevel takes string p0, boolean p1 returns nothing
native Cheat takes string p0 returns nothing
native ChooseRandomCreep takes integer p0 returns integer
native ChooseRandomItem takes integer p0 returns integer
native ChooseRandomItemEx takes itemtype p0, integer p1 returns integer
native ChooseRandomNPBuilding takes nothing returns integer
native ClearMapMusic takes nothing returns nothing
native ClearSelection takes nothing returns nothing
native ClearTextMessages takes nothing returns nothing
native CommandAI takes player p0, integer p1, integer p2 returns nothing
native Condition takes code p0 returns conditionfunc
native ConvertAIDifficulty takes integer p0 returns aidifficulty
native ConvertAllianceType takes integer p0 returns alliancetype
native ConvertAttackType takes integer p0 returns attacktype
native ConvertBlendMode takes integer p0 returns blendmode
native ConvertCameraField takes integer p0 returns camerafield
native ConvertDamageType takes integer p0 returns damagetype
native ConvertDialogEvent takes integer p0 returns dialogevent
native ConvertEffectType takes integer p0 returns effecttype
native ConvertFGameState takes integer p0 returns fgamestate
native ConvertFogState takes integer p0 returns fogstate
native ConvertGameDifficulty takes integer p0 returns gamedifficulty
native ConvertGameEvent takes integer p0 returns gameevent
native ConvertGameSpeed takes integer p0 returns gamespeed
native ConvertGameType takes integer p0 returns gametype
native ConvertIGameState takes integer p0 returns igamestate
native ConvertItemType takes integer p0 returns itemtype
native ConvertLimitOp takes integer p0 returns limitop
native ConvertMapControl takes integer p0 returns mapcontrol
native ConvertMapDensity takes integer p0 returns mapdensity
native ConvertMapFlag takes integer p0 returns mapflag
native ConvertMapSetting takes integer p0 returns mapsetting
native ConvertMapVisibility takes integer p0 returns mapvisibility
native ConvertPathingType takes integer p0 returns pathingtype
native ConvertPlacement takes integer p0 returns placement
native ConvertPlayerColor takes integer p0 returns playercolor
native ConvertPlayerEvent takes integer p0 returns playerevent
native ConvertPlayerGameResult takes integer p0 returns playergameresult
native ConvertPlayerScore takes integer p0 returns playerscore
native ConvertPlayerSlotState takes integer p0 returns playerslotstate
native ConvertPlayerState takes integer p0 returns playerstate
native ConvertPlayerUnitEvent takes integer p0 returns playerunitevent
native ConvertRace takes integer p0 returns race
native ConvertRacePref takes integer p0 returns racepreference
native ConvertRarityControl takes integer p0 returns raritycontrol
native ConvertSoundType takes integer p0 returns soundtype
native ConvertStartLocPrio takes integer p0 returns startlocprio
native ConvertTexMapFlags takes integer p0 returns texmapflags
native ConvertUnitEvent takes integer p0 returns unitevent
native ConvertUnitState takes integer p0 returns unitstate
native ConvertUnitType takes integer p0 returns unittype
native ConvertVersion takes integer p0 returns version
native ConvertVolumeGroup takes integer p0 returns volumegroup
native ConvertWeaponType takes integer p0 returns weapontype
native ConvertWidgetEvent takes integer p0 returns widgetevent
native CopySaveGame takes string p0, string p1 returns boolean
native Cos takes real p0 returns real
native CreateBlightedGoldmine takes player p0, real p1, real p2, real p3 returns unit
native CreateCameraSetup takes nothing returns camerasetup
native CreateCorpse takes player p0, integer p1, real p2, real p3, real p4 returns unit
native CreateDeadDestructable takes integer p0, real p1, real p2, real p3, real p4, integer p5 returns destructable
native CreateDeadDestructableZ takes integer p0, real p1, real p2, real p3, real p4, real p5, integer p6 returns destructable
native CreateDefeatCondition takes nothing returns defeatcondition
native CreateDestructable takes integer p0, real p1, real p2, real p3, real p4, integer p5 returns destructable
native CreateDestructableZ takes integer p0, real p1, real p2, real p3, real p4, real p5, integer p6 returns destructable
native CreateFogModifierRadius takes player p0, fogstate p1, real p2, real p3, real p4, boolean p5, boolean p6 returns fogmodifier
native CreateFogModifierRadiusLoc takes player p0, fogstate p1, location p2, real p3, boolean p4, boolean p5 returns fogmodifier
native CreateFogModifierRect takes player p0, fogstate p1, rect p2, boolean p3, boolean p4 returns fogmodifier
native CreateForce takes nothing returns force
native CreateGroup takes nothing returns group
native CreateImage takes string p0, real p1, real p2, real p3, real p4, real p5, real p6, real p7, real p8, real p9, integer p10 returns image
native CreateItem takes integer p0, real p1, real p2 returns item
native CreateItemPool takes nothing returns itempool
native CreateLeaderboard takes nothing returns leaderboard
native CreateMIDISound takes string p0, integer p1, integer p2 returns sound
native CreateMultiboard takes nothing returns multiboard
native CreateQuest takes nothing returns quest
native CreateRegion takes nothing returns region
native CreateSound takes string p0, boolean p1, boolean p2, boolean p3, integer p4, integer p5, string p6 returns sound
native CreateSoundFilenameWithLabel takes string p0, boolean p1, boolean p2, boolean p3, integer p4, integer p5, string p6 returns sound
native CreateSoundFromLabel takes string p0, boolean p1, boolean p2, boolean p3, integer p4, integer p5 returns sound
native CreateTextTag takes nothing returns texttag
native CreateTimer takes nothing returns timer
native CreateTimerDialog takes timer p0 returns timerdialog
native CreateTrackable takes string p0, real p1, real p2, real p3 returns trackable
native CreateTrigger takes nothing returns trigger
native CreateUbersplat takes real p0, real p1, string p2, integer p3, integer p4, integer p5, integer p6, boolean p7, boolean p8 returns ubersplat
native CreateUnit takes player p0, integer p1, real p2, real p3, real p4 returns unit
native CreateUnitAtLoc takes player p0, integer p1, location p2, real p3 returns unit
native CreateUnitAtLocByName takes player p0, string p1, location p2, real p3 returns unit
native CreateUnitByName takes player p0, string p1, real p2, real p3, real p4 returns unit
native CreateUnitPool takes nothing returns unitpool
native CripplePlayer takes player p0, force p1, boolean p2 returns nothing
native DecUnitAbilityLevel takes unit p0, integer p1 returns integer
native DefeatConditionSetDescription takes defeatcondition p0, string p1 returns nothing
native DefineStartLocation takes integer p0, real p1, real p2 returns nothing
native DefineStartLocationLoc takes integer p0, location p1 returns nothing
native Deg2Rad takes real p0 returns real
native DestroyBoolExpr takes boolexpr p0 returns nothing
native DestroyCondition takes conditionfunc p0 returns nothing
native DestroyDefeatCondition takes defeatcondition p0 returns nothing
native DestroyEffect takes effect p0 returns nothing
native DestroyFilter takes filterfunc p0 returns nothing
native DestroyFogModifier takes fogmodifier p0 returns nothing
native DestroyForce takes force p0 returns nothing
native DestroyGroup takes group p0 returns nothing
native DestroyImage takes image p0 returns nothing
native DestroyItemPool takes itempool p0 returns nothing
native DestroyLeaderboard takes leaderboard p0 returns nothing
native DestroyLightning takes lightning p0 returns boolean
native DestroyMultiboard takes multiboard p0 returns nothing
native DestroyQuest takes quest p0 returns nothing
native DestroyTextTag takes texttag p0 returns nothing
native DestroyTimer takes timer p0 returns nothing
native DestroyTimerDialog takes timerdialog p0 returns nothing
native DestroyTrigger takes trigger p0 returns nothing
native DestroyUbersplat takes ubersplat p0 returns nothing
native DestroyUnitPool takes unitpool p0 returns nothing
native DestructableRestoreLife takes destructable p0, real p1, boolean p2 returns nothing
native DialogAddButton takes dialog p0, string p1, integer p2 returns button
native DialogAddQuitButton takes dialog p0, boolean p1, string p2, integer p3 returns button
native DialogClear takes dialog p0 returns nothing
native DialogCreate takes nothing returns dialog
native DialogDestroy takes dialog p0 returns nothing
native DialogDisplay takes player p0, dialog p1, boolean p2 returns nothing
native DialogSetMessage takes dialog p0, string p1 returns nothing
native DisableRestartMission takes boolean p0 returns nothing
native DisableTrigger takes trigger p0 returns nothing
native DisplayCineFilter takes boolean p0 returns nothing
native DisplayLoadDialog takes nothing returns nothing
native DisplayTextToPlayer takes player p0, real p1, real p2, string p3 returns nothing
native DisplayTimedTextFromPlayer takes player p0, real p1, real p2, real p3, string p4 returns nothing
native DisplayTimedTextToPlayer takes player p0, real p1, real p2, real p3, string p4 returns nothing
native DoNotSaveReplay takes nothing returns nothing
native EnableDragSelect takes boolean p0, boolean p1 returns nothing
native EnableMinimapFilterButtons takes boolean p0, boolean p1 returns nothing
native EnableOcclusion takes boolean p0 returns nothing
native EnablePreSelect takes boolean p0, boolean p1 returns nothing
native EnableSelect takes boolean p0, boolean p1 returns nothing
native EnableTrigger takes trigger p0 returns nothing
native EnableUserControl takes boolean p0 returns nothing
native EnableUserUI takes boolean p0 returns nothing
native EnableWeatherEffect takes weathereffect p0, boolean p1 returns nothing
native EnableWorldFogBoundary takes boolean p0 returns nothing
native EndCinematicScene takes nothing returns nothing
native EndGame takes boolean p0 returns nothing
native EndThematicMusic takes nothing returns nothing
native EnumDestructablesInRect takes rect p0, boolexpr p1, code p2 returns nothing
native EnumItemsInRect takes rect p0, boolexpr p1, code p2 returns nothing
native ExecuteFunc takes string p0 returns nothing
native Filter takes code p0 returns filterfunc
native FinishUbersplat takes ubersplat p0 returns nothing
native FirstOfGroup takes group p0 returns unit
native FlashQuestDialogButton takes nothing returns nothing
native FlushChildHashtable takes hashtable p0, integer p1 returns nothing
native FlushGameCache takes gamecache p0 returns nothing
native FlushParentHashtable takes hashtable p0 returns nothing
native FlushStoredBoolean takes gamecache p0, string p1, string p2 returns nothing
native FlushStoredInteger takes gamecache p0, string p1, string p2 returns nothing
native FlushStoredMission takes gamecache p0, string p1 returns nothing
native FlushStoredReal takes gamecache p0, string p1, string p2 returns nothing
native FlushStoredString takes gamecache p0, string p1, string p2 returns nothing
native FlushStoredUnit takes gamecache p0, string p1, string p2 returns nothing
native FogEnable takes boolean p0 returns nothing
native FogMaskEnable takes boolean p0 returns nothing
native FogModifierStart takes fogmodifier p0 returns nothing
native FogModifierStop takes fogmodifier p0 returns nothing
native ForForce takes force p0, code p1 returns nothing
native ForGroup takes group p0, code p1 returns nothing
native ForceAddPlayer takes force p0, player p1 returns nothing
native ForceCampaignSelectScreen takes nothing returns nothing
native ForceCinematicSubtitles takes boolean p0 returns nothing
native ForceClear takes force p0 returns nothing
native ForceEnumAllies takes force p0, player p1, boolexpr p2 returns nothing
native ForceEnumEnemies takes force p0, player p1, boolexpr p2 returns nothing
native ForceEnumPlayers takes force p0, boolexpr p1 returns nothing
native ForceEnumPlayersCounted takes force p0, boolexpr p1, integer p2 returns nothing
native ForcePlayerStartLocation takes player p0, integer p1 returns nothing
native ForceQuestDialogUpdate takes nothing returns nothing
native ForceRemovePlayer takes force p0, player p1 returns nothing
native ForceUICancel takes nothing returns nothing
native ForceUIKey takes string p0 returns nothing
native GetAIDifficulty takes player p0 returns aidifficulty
native GetAbilityEffect takes string p0, effecttype p1, integer p2 returns string
native GetAbilityEffectById takes integer p0, effecttype p1, integer p2 returns string
native GetAbilitySound takes string p0, soundtype p1 returns string
native GetAbilitySoundById takes integer p0, soundtype p1 returns string
native GetAllyColorFilterState takes nothing returns integer
native GetAttacker takes nothing returns unit
native GetBuyingUnit takes nothing returns unit
native GetCameraBoundMaxX takes nothing returns real
native GetCameraBoundMaxY takes nothing returns real
native GetCameraBoundMinX takes nothing returns real
native GetCameraBoundMinY takes nothing returns real
native GetCameraEyePositionLoc takes nothing returns location
native GetCameraEyePositionX takes nothing returns real
native GetCameraEyePositionY takes nothing returns real
native GetCameraEyePositionZ takes nothing returns real
native GetCameraField takes camerafield p0 returns real
native GetCameraMargin takes integer p0 returns real
native GetCameraTargetPositionLoc takes nothing returns location
native GetCameraTargetPositionX takes nothing returns real
native GetCameraTargetPositionY takes nothing returns real
native GetCameraTargetPositionZ takes nothing returns real
native GetCancelledStructure takes nothing returns unit
native GetChangingUnit takes nothing returns unit
native GetChangingUnitPrevOwner takes nothing returns player
native GetClickedButton takes nothing returns button
native GetClickedDialog takes nothing returns dialog
native GetConstructedStructure takes nothing returns unit
native GetConstructingStructure takes nothing returns unit
native GetCreatureDensity takes nothing returns mapdensity
native GetCreepCampFilterState takes nothing returns boolean
native GetCustomCampaignButtonVisible takes integer p0 returns boolean
native GetDecayingUnit takes nothing returns unit
native GetDefaultDifficulty takes nothing returns gamedifficulty
native GetDestructableLife takes destructable p0 returns real
native GetDestructableMaxLife takes destructable p0 returns real
native GetDestructableName takes destructable p0 returns string
native GetDestructableOccluderHeight takes destructable p0 returns real
native GetDestructableTypeId takes destructable p0 returns integer
native GetDestructableX takes destructable p0 returns real
native GetDestructableY takes destructable p0 returns real
native GetDetectedUnit takes nothing returns unit
native GetDyingUnit takes nothing returns unit
native GetEnteringUnit takes nothing returns unit
native GetEnumDestructable takes nothing returns destructable
native GetEnumItem takes nothing returns item
native GetEnumPlayer takes nothing returns player
native GetEnumUnit takes nothing returns unit
native GetEventDamage takes nothing returns real
native GetEventDamageSource takes nothing returns unit
native GetEventDetectingPlayer takes nothing returns player
native GetEventGameState takes nothing returns gamestate
native GetEventPlayerChatString takes nothing returns string
native GetEventPlayerChatStringMatched takes nothing returns string
native GetEventPlayerState takes nothing returns playerstate
native GetEventTargetUnit takes nothing returns unit
native GetEventUnitState takes nothing returns unitstate
native GetExpiredTimer takes nothing returns timer
native GetFilterDestructable takes nothing returns destructable
native GetFilterItem takes nothing returns item
native GetFilterPlayer takes nothing returns player
native GetFilterUnit takes nothing returns unit
native GetFloatGameState takes fgamestate p0 returns real
native GetFoodMade takes integer p0 returns integer
native GetFoodUsed takes integer p0 returns integer
native GetGameDifficulty takes nothing returns gamedifficulty
native GetGamePlacement takes nothing returns placement
native GetGameSpeed takes nothing returns gamespeed
native GetGameTypeSelected takes nothing returns gametype
native GetHandleId takes handle p0 returns integer
native GetHeroAgi takes unit p0, boolean p1 returns integer
native GetHeroInt takes unit p0, boolean p1 returns integer
native GetHeroLevel takes unit p0 returns integer
native GetHeroProperName takes unit p0 returns string
native GetHeroSkillPoints takes unit p0 returns integer
native GetHeroStr takes unit p0, boolean p1 returns integer
native GetHeroXP takes unit p0 returns integer
native GetIntegerGameState takes igamestate p0 returns integer
native GetIssuedOrderId takes nothing returns integer
native GetItemCharges takes item p0 returns integer
native GetItemLevel takes item p0 returns integer
native GetItemName takes item p0 returns string
native GetItemPlayer takes item p0 returns player
native GetItemType takes item p0 returns itemtype
native GetItemTypeId takes item p0 returns integer
native GetItemUserData takes item p0 returns integer
native GetItemX takes item p0 returns real
native GetItemY takes item p0 returns real
native GetKillingUnit takes nothing returns unit
native GetLearnedSkill takes nothing returns integer
native GetLearnedSkillLevel takes nothing returns integer
native GetLearningUnit takes nothing returns unit
native GetLeavingUnit takes nothing returns unit
native GetLevelingUnit takes nothing returns unit
native GetLightningColorA takes lightning p0 returns real
native GetLightningColorB takes lightning p0 returns real
native GetLightningColorG takes lightning p0 returns real
native GetLightningColorR takes lightning p0 returns real
native GetLoadedUnit takes nothing returns unit
native GetLocalPlayer takes nothing returns player
native GetLocalizedHotkey takes string p0 returns integer
native GetLocalizedString takes string p0 returns string
native GetLocationX takes location p0 returns real
native GetLocationY takes location p0 returns real
native GetLocationZ takes location p0 returns real
native GetManipulatedItem takes nothing returns item
native GetManipulatingUnit takes nothing returns unit
native GetObjectName takes integer p0 returns string
native GetOrderPointLoc takes nothing returns location
native GetOrderPointX takes nothing returns real
native GetOrderPointY takes nothing returns real
native GetOrderTarget takes nothing returns widget
native GetOrderTargetDestructable takes nothing returns destructable
native GetOrderTargetItem takes nothing returns item
native GetOrderTargetUnit takes nothing returns unit
native GetOrderedUnit takes nothing returns unit
native GetOwningPlayer takes unit p0 returns player
native GetPlayerAlliance takes player p0, player p1, alliancetype p2 returns boolean
native GetPlayerColor takes player p0 returns playercolor
native GetPlayerController takes player p0 returns mapcontrol
native GetPlayerHandicap takes player p0 returns real
native GetPlayerHandicapXP takes player p0 returns real
native GetPlayerId takes player p0 returns integer
native GetPlayerName takes player p0 returns string
native GetPlayerRace takes player p0 returns race
native GetPlayerScore takes player p0, playerscore p1 returns integer
native GetPlayerSelectable takes player p0 returns boolean
native GetPlayerSlotState takes player p0 returns playerslotstate
native GetPlayerStartLocation takes player p0 returns integer
native GetPlayerState takes player p0, playerstate p1 returns integer
native GetPlayerStructureCount takes player p0, boolean p1 returns integer
native GetPlayerTaxRate takes player p0, player p1, playerstate p2 returns integer
native GetPlayerTeam takes player p0 returns integer
native GetPlayerTechCount takes player p0, integer p1, boolean p2 returns integer
native GetPlayerTechMaxAllowed takes player p0, integer p1 returns integer
native GetPlayerTechResearched takes player p0, integer p1, boolean p2 returns boolean
native GetPlayerTypedUnitCount takes player p0, string p1, boolean p2, boolean p3 returns integer
native GetPlayerUnitCount takes player p0, boolean p1 returns integer
native GetPlayers takes nothing returns integer
native GetRandomInt takes integer p0, integer p1 returns integer
native GetRandomReal takes real p0, real p1 returns real
native GetRectCenterX takes rect p0 returns real
native GetRectCenterY takes rect p0 returns real
native GetRectMaxX takes rect p0 returns real
native GetRectMaxY takes rect p0 returns real
native GetRectMinX takes rect p0 returns real
native GetRectMinY takes rect p0 returns real
native GetRescuer takes nothing returns unit
native GetResearched takes nothing returns integer
native GetResearchingUnit takes nothing returns unit
native GetResourceAmount takes unit p0 returns integer
native GetResourceDensity takes nothing returns mapdensity
native GetRevivableUnit takes nothing returns unit
native GetRevivingUnit takes nothing returns unit
native GetSaveBasicFilename takes nothing returns string
native GetSelectedUnit takes nothing returns unit
native GetSellingUnit takes nothing returns unit
native GetSoldItem takes nothing returns item
native GetSoldUnit takes nothing returns unit
native GetSoundDuration takes sound p0 returns integer
native GetSoundFileDuration takes string p0 returns integer
native GetSoundIsLoading takes sound p0 returns boolean
native GetSoundIsPlaying takes sound p0 returns boolean
native GetSpellAbility takes nothing returns ability
native GetSpellAbilityId takes nothing returns integer
native GetSpellAbilityUnit takes nothing returns unit
native GetSpellTargetDestructable takes nothing returns destructable
native GetSpellTargetItem takes nothing returns item
native GetSpellTargetLoc takes nothing returns location
native GetSpellTargetUnit takes nothing returns unit
native GetSpellTargetX takes nothing returns real
native GetSpellTargetY takes nothing returns real
native GetStartLocPrio takes integer p0, integer p1 returns startlocprio
native GetStartLocPrioSlot takes integer p0, integer p1 returns integer
native GetStartLocationLoc takes integer p0 returns location
native GetStartLocationX takes integer p0 returns real
native GetStartLocationY takes integer p0 returns real
native GetStoredBoolean takes gamecache p0, string p1, string p2 returns boolean
native GetStoredInteger takes gamecache p0, string p1, string p2 returns integer
native GetStoredReal takes gamecache p0, string p1, string p2 returns real
native GetStoredString takes gamecache p0, string p1, string p2 returns string
native GetSummonedUnit takes nothing returns unit
native GetSummoningUnit takes nothing returns unit
native GetTeams takes nothing returns integer
native GetTerrainCliffLevel takes real p0, real p1 returns integer
native GetTerrainType takes real p0, real p1 returns integer
native GetTerrainVariance takes real p0, real p1 returns integer
native GetTimeOfDayScale takes nothing returns real
native GetTournamentFinishNowPlayer takes nothing returns player
native GetTournamentFinishNowRule takes nothing returns integer
native GetTournamentFinishSoonTimeRemaining takes nothing returns real
native GetTournamentScore takes player p0 returns integer
native GetTrainedUnit takes nothing returns unit
native GetTrainedUnitType takes nothing returns integer
native GetTransportUnit takes nothing returns unit
native GetTriggerDestructable takes nothing returns destructable
native GetTriggerEvalCount takes trigger p0 returns integer
native GetTriggerEventId takes nothing returns eventid
native GetTriggerExecCount takes trigger p0 returns integer
native GetTriggerPlayer takes nothing returns player
native GetTriggerUnit takes nothing returns unit
native GetTriggerWidget takes nothing returns widget
native GetTriggeringRegion takes nothing returns region
native GetTriggeringTrackable takes nothing returns trackable
native GetTriggeringTrigger takes nothing returns trigger
native GetUnitAbilityLevel takes unit p0, integer p1 returns integer
native GetUnitAcquireRange takes unit p0 returns real
native GetUnitCurrentOrder takes unit p0 returns integer
native GetUnitDefaultAcquireRange takes unit p0 returns real
native GetUnitDefaultFlyHeight takes unit p0 returns real
native GetUnitDefaultMoveSpeed takes unit p0 returns real
native GetUnitDefaultPropWindow takes unit p0 returns real
native GetUnitDefaultTurnSpeed takes unit p0 returns real
native GetUnitFacing takes unit p0 returns real
native GetUnitFlyHeight takes unit p0 returns real
native GetUnitFoodMade takes unit p0 returns integer
native GetUnitFoodUsed takes unit p0 returns integer
native GetUnitLevel takes unit p0 returns integer
native GetUnitLoc takes unit p0 returns location
native GetUnitMoveSpeed takes unit p0 returns real
native GetUnitName takes unit p0 returns string
native GetUnitPointValue takes unit p0 returns integer
native GetUnitPointValueByType takes integer p0 returns integer
native GetUnitPropWindow takes unit p0 returns real
native GetUnitRace takes unit p0 returns race
native GetUnitRallyDestructable takes unit p0 returns destructable
native GetUnitRallyPoint takes unit p0 returns location
native GetUnitRallyUnit takes unit p0 returns unit
native GetUnitState takes unit p0, unitstate p1 returns real
native GetUnitTurnSpeed takes unit p0 returns real
native GetUnitTypeId takes unit p0 returns integer
native GetUnitUserData takes unit p0 returns integer
native GetUnitX takes unit p0 returns real
native GetUnitY takes unit p0 returns real
native GetWidgetLife takes widget p0 returns real
native GetWidgetX takes widget p0 returns real
native GetWidgetY takes widget p0 returns real
native GetWinningPlayer takes nothing returns player
native GetWorldBounds takes nothing returns rect
native GroupAddUnit takes group p0, unit p1 returns nothing
native GroupClear takes group p0 returns nothing
native GroupEnumUnitsInRange takes group p0, real p1, real p2, real p3, boolexpr p4 returns nothing
native GroupEnumUnitsInRangeCounted takes group p0, real p1, real p2, real p3, boolexpr p4, integer p5 returns nothing
native GroupEnumUnitsInRangeOfLoc takes group p0, location p1, real p2, boolexpr p3 returns nothing
native GroupEnumUnitsInRangeOfLocCounted takes group p0, location p1, real p2, boolexpr p3, integer p4 returns nothing
native GroupEnumUnitsInRect takes group p0, rect p1, boolexpr p2 returns nothing
native GroupEnumUnitsInRectCounted takes group p0, rect p1, boolexpr p2, integer p3 returns nothing
native GroupEnumUnitsOfPlayer takes group p0, player p1, boolexpr p2 returns nothing
native GroupEnumUnitsOfType takes group p0, string p1, boolexpr p2 returns nothing
native GroupEnumUnitsOfTypeCounted takes group p0, string p1, boolexpr p2, integer p3 returns nothing
native GroupEnumUnitsSelected takes group p0, player p1, boolexpr p2 returns nothing
native GroupImmediateOrder takes group p0, string p1 returns boolean
native GroupImmediateOrderById takes group p0, integer p1 returns boolean
native GroupPointOrder takes group p0, string p1, real p2, real p3 returns boolean
native GroupPointOrderById takes group p0, integer p1, real p2, real p3 returns boolean
native GroupPointOrderByIdLoc takes group p0, integer p1, location p2 returns boolean
native GroupPointOrderLoc takes group p0, string p1, location p2 returns boolean
native GroupRemoveUnit takes group p0, unit p1 returns nothing
native GroupTargetOrder takes group p0, string p1, widget p2 returns boolean
native GroupTargetOrderById takes group p0, integer p1, widget p2 returns boolean
native HaveSavedBoolean takes hashtable p0, integer p1, integer p2 returns boolean
native HaveSavedHandle takes hashtable p0, integer p1, integer p2 returns boolean
native HaveSavedInteger takes hashtable p0, integer p1, integer p2 returns boolean
native HaveSavedReal takes hashtable p0, integer p1, integer p2 returns boolean
native HaveSavedString takes hashtable p0, integer p1, integer p2 returns boolean
native HaveStoredBoolean takes gamecache p0, string p1, string p2 returns boolean
native HaveStoredInteger takes gamecache p0, string p1, string p2 returns boolean
native HaveStoredReal takes gamecache p0, string p1, string p2 returns boolean
native HaveStoredString takes gamecache p0, string p1, string p2 returns boolean
native HaveStoredUnit takes gamecache p0, string p1, string p2 returns boolean
native I2R takes integer p0 returns real
native I2S takes integer p0 returns string
native IncUnitAbilityLevel takes unit p0, integer p1 returns integer
native InitGameCache takes string p0 returns gamecache
native InitHashtable takes nothing returns hashtable
native IsCineFilterDisplayed takes nothing returns boolean
native IsDestructableInvulnerable takes destructable p0 returns boolean
native IsFogEnabled takes nothing returns boolean
native IsFogMaskEnabled takes nothing returns boolean
native IsFoggedToPlayer takes real p0, real p1, player p2 returns boolean
native IsGameTypeSupported takes gametype p0 returns boolean
native IsHeroUnitId takes integer p0 returns boolean
native IsItemIdPawnable takes integer p0 returns boolean
native IsItemIdPowerup takes integer p0 returns boolean
native IsItemIdSellable takes integer p0 returns boolean
native IsItemInvulnerable takes item p0 returns boolean
native IsItemOwned takes item p0 returns boolean
native IsItemPawnable takes item p0 returns boolean
native IsItemPowerup takes item p0 returns boolean
native IsItemSellable takes item p0 returns boolean
native IsItemVisible takes item p0 returns boolean
native IsLeaderboardDisplayed takes leaderboard p0 returns boolean
native IsLocationFoggedToPlayer takes location p0, player p1 returns boolean
native IsLocationInRegion takes region p0, location p1 returns boolean
native IsLocationMaskedToPlayer takes location p0, player p1 returns boolean
native IsLocationVisibleToPlayer takes location p0, player p1 returns boolean
native IsMapFlagSet takes mapflag p0 returns boolean
native IsMaskedToPlayer takes real p0, real p1, player p2 returns boolean
native IsMultiboardDisplayed takes multiboard p0 returns boolean
native IsMultiboardMinimized takes multiboard p0 returns boolean
native IsNoDefeatCheat takes nothing returns boolean
native IsNoVictoryCheat takes nothing returns boolean
native IsPlayerAlly takes player p0, player p1 returns boolean
native IsPlayerEnemy takes player p0, player p1 returns boolean
native IsPlayerInForce takes player p0, force p1 returns boolean
native IsPlayerObserver takes player p0 returns boolean
native IsPlayerRacePrefSet takes player p0, racepreference p1 returns boolean
native IsPointBlighted takes real p0, real p1 returns boolean
native IsPointInRegion takes region p0, real p1, real p2 returns boolean
native IsQuestCompleted takes quest p0 returns boolean
native IsQuestDiscovered takes quest p0 returns boolean
native IsQuestEnabled takes quest p0 returns boolean
native IsQuestFailed takes quest p0 returns boolean
native IsQuestItemCompleted takes questitem p0 returns boolean
native IsQuestRequired takes quest p0 returns boolean
native IsSuspendedXP takes unit p0 returns boolean
native IsTerrainPathable takes real p0, real p1, pathingtype p2 returns boolean
native IsTimerDialogDisplayed takes timerdialog p0 returns boolean
native IsTriggerEnabled takes trigger p0 returns boolean
native IsTriggerWaitOnSleeps takes trigger p0 returns boolean
native IsUnit takes unit p0, unit p1 returns boolean
native IsUnitAlly takes unit p0, player p1 returns boolean
native IsUnitDetected takes unit p0, player p1 returns boolean
native IsUnitEnemy takes unit p0, player p1 returns boolean
native IsUnitFogged takes unit p0, player p1 returns boolean
native IsUnitHidden takes unit p0 returns boolean
native IsUnitIdType takes integer p0, unittype p1 returns boolean
native IsUnitIllusion takes unit p0 returns boolean
native IsUnitInForce takes unit p0, force p1 returns boolean
native IsUnitInGroup takes unit p0, group p1 returns boolean
native IsUnitInRange takes unit p0, unit p1, real p2 returns boolean
native IsUnitInRangeLoc takes unit p0, location p1, real p2 returns boolean
native IsUnitInRangeXY takes unit p0, real p1, real p2, real p3 returns boolean
native IsUnitInRegion takes region p0, unit p1 returns boolean
native IsUnitInTransport takes unit p0, unit p1 returns boolean
native IsUnitInvisible takes unit p0, player p1 returns boolean
native IsUnitLoaded takes unit p0 returns boolean
native IsUnitMasked takes unit p0, player p1 returns boolean
native IsUnitOwnedByPlayer takes unit p0, player p1 returns boolean
native IsUnitPaused takes unit p0 returns boolean
native IsUnitRace takes unit p0, race p1 returns boolean
native IsUnitSelected takes unit p0, player p1 returns boolean
native IsUnitType takes unit p0, unittype p1 returns boolean
native IsUnitVisible takes unit p0, player p1 returns boolean
native IsVisibleToPlayer takes real p0, real p1, player p2 returns boolean
native IssueBuildOrder takes unit p0, string p1, real p2, real p3 returns boolean
native IssueBuildOrderById takes unit p0, integer p1, real p2, real p3 returns boolean
native IssueImmediateOrder takes unit p0, string p1 returns boolean
native IssueImmediateOrderById takes unit p0, integer p1 returns boolean
native IssueInstantPointOrder takes unit p0, string p1, real p2, real p3, widget p4 returns boolean
native IssueInstantPointOrderById takes unit p0, integer p1, real p2, real p3, widget p4 returns boolean
native IssueInstantTargetOrder takes unit p0, string p1, widget p2, widget p3 returns boolean
native IssueInstantTargetOrderById takes unit p0, integer p1, widget p2, widget p3 returns boolean
native IssueNeutralImmediateOrder takes player p0, unit p1, string p2 returns boolean
native IssueNeutralImmediateOrderById takes player p0, unit p1, integer p2 returns boolean
native IssueNeutralPointOrder takes player p0, unit p1, string p2, real p3, real p4 returns boolean
native IssueNeutralPointOrderById takes player p0, unit p1, integer p2, real p3, real p4 returns boolean
native IssueNeutralTargetOrder takes player p0, unit p1, string p2, widget p3 returns boolean
native IssueNeutralTargetOrderById takes player p0, unit p1, integer p2, widget p3 returns boolean
native IssuePointOrder takes unit p0, string p1, real p2, real p3 returns boolean
native IssuePointOrderById takes unit p0, integer p1, real p2, real p3 returns boolean
native IssuePointOrderByIdLoc takes unit p0, integer p1, location p2 returns boolean
native IssuePointOrderLoc takes unit p0, string p1, location p2 returns boolean
native IssueTargetOrder takes unit p0, string p1, widget p2 returns boolean
native IssueTargetOrderById takes unit p0, integer p1, widget p2 returns boolean
native ItemPoolAddItemType takes itempool p0, integer p1, real p2 returns nothing
native ItemPoolRemoveItemType takes itempool p0, integer p1 returns nothing
native KillDestructable takes destructable p0 returns nothing
native KillSoundWhenDone takes sound p0 returns nothing
native KillUnit takes unit p0 returns nothing
native LeaderboardAddItem takes leaderboard p0, string p1, integer p2, player p3 returns nothing
native LeaderboardClear takes leaderboard p0 returns nothing
native LeaderboardDisplay takes leaderboard p0, boolean p1 returns nothing
native LeaderboardGetItemCount takes leaderboard p0 returns integer
native LeaderboardGetLabelText takes leaderboard p0 returns string
native LeaderboardGetPlayerIndex takes leaderboard p0, player p1 returns integer
native LeaderboardHasPlayerItem takes leaderboard p0, player p1 returns boolean
native LeaderboardRemoveItem takes leaderboard p0, integer p1 returns nothing
native LeaderboardRemovePlayerItem takes leaderboard p0, player p1 returns nothing
native LeaderboardSetItemLabel takes leaderboard p0, integer p1, string p2 returns nothing
native LeaderboardSetItemLabelColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4, integer p5 returns nothing
native LeaderboardSetItemStyle takes leaderboard p0, integer p1, boolean p2, boolean p3, boolean p4 returns nothing
native LeaderboardSetItemValue takes leaderboard p0, integer p1, integer p2 returns nothing
native LeaderboardSetItemValueColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4, integer p5 returns nothing
native LeaderboardSetLabel takes leaderboard p0, string p1 returns nothing
native LeaderboardSetLabelColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native LeaderboardSetSizeByItemCount takes leaderboard p0, integer p1 returns nothing
native LeaderboardSetStyle takes leaderboard p0, boolean p1, boolean p2, boolean p3, boolean p4 returns nothing
native LeaderboardSetValueColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native LeaderboardSortItemsByLabel takes leaderboard p0, boolean p1 returns nothing
native LeaderboardSortItemsByPlayer takes leaderboard p0, boolean p1 returns nothing
native LeaderboardSortItemsByValue takes leaderboard p0, boolean p1 returns nothing
native LoadAbilityHandle takes hashtable p0, integer p1, integer p2 returns ability
native LoadBoolean takes hashtable p0, integer p1, integer p2 returns boolean
native LoadBooleanExprHandle takes hashtable p0, integer p1, integer p2 returns boolexpr
native LoadButtonHandle takes hashtable p0, integer p1, integer p2 returns button
native LoadDefeatConditionHandle takes hashtable p0, integer p1, integer p2 returns defeatcondition
native LoadDestructableHandle takes hashtable p0, integer p1, integer p2 returns destructable
native LoadDialogHandle takes hashtable p0, integer p1, integer p2 returns dialog
native LoadEffectHandle takes hashtable p0, integer p1, integer p2 returns effect
native LoadFogModifierHandle takes hashtable p0, integer p1, integer p2 returns fogmodifier
native LoadFogStateHandle takes hashtable p0, integer p1, integer p2 returns fogstate
native LoadForceHandle takes hashtable p0, integer p1, integer p2 returns force
native LoadGame takes string p0, boolean p1 returns nothing
native LoadGroupHandle takes hashtable p0, integer p1, integer p2 returns group
native LoadHashtableHandle takes hashtable p0, integer p1, integer p2 returns hashtable
native LoadImageHandle takes hashtable p0, integer p1, integer p2 returns image
native LoadInteger takes hashtable p0, integer p1, integer p2 returns integer
native LoadItemHandle takes hashtable p0, integer p1, integer p2 returns item
native LoadItemPoolHandle takes hashtable p0, integer p1, integer p2 returns itempool
native LoadLeaderboardHandle takes hashtable p0, integer p1, integer p2 returns leaderboard
native LoadLightningHandle takes hashtable p0, integer p1, integer p2 returns lightning
native LoadLocationHandle takes hashtable p0, integer p1, integer p2 returns location
native LoadMultiboardHandle takes hashtable p0, integer p1, integer p2 returns multiboard
native LoadMultiboardItemHandle takes hashtable p0, integer p1, integer p2 returns multiboarditem
native LoadPlayerHandle takes hashtable p0, integer p1, integer p2 returns player
native LoadQuestHandle takes hashtable p0, integer p1, integer p2 returns quest
native LoadQuestItemHandle takes hashtable p0, integer p1, integer p2 returns questitem
native LoadReal takes hashtable p0, integer p1, integer p2 returns real
native LoadRectHandle takes hashtable p0, integer p1, integer p2 returns rect
native LoadRegionHandle takes hashtable p0, integer p1, integer p2 returns region
native LoadSoundHandle takes hashtable p0, integer p1, integer p2 returns sound
native LoadStr takes hashtable p0, integer p1, integer p2 returns string
native LoadTextTagHandle takes hashtable p0, integer p1, integer p2 returns texttag
native LoadTimerDialogHandle takes hashtable p0, integer p1, integer p2 returns timerdialog
native LoadTimerHandle takes hashtable p0, integer p1, integer p2 returns timer
native LoadTrackableHandle takes hashtable p0, integer p1, integer p2 returns trackable
native LoadTriggerActionHandle takes hashtable p0, integer p1, integer p2 returns triggeraction
native LoadTriggerConditionHandle takes hashtable p0, integer p1, integer p2 returns triggercondition
native LoadTriggerEventHandle takes hashtable p0, integer p1, integer p2 returns event
native LoadTriggerHandle takes hashtable p0, integer p1, integer p2 returns trigger
native LoadUbersplatHandle takes hashtable p0, integer p1, integer p2 returns ubersplat
native LoadUnitHandle takes hashtable p0, integer p1, integer p2 returns unit
native LoadUnitPoolHandle takes hashtable p0, integer p1, integer p2 returns unitpool
native LoadWidgetHandle takes hashtable p0, integer p1, integer p2 returns widget
native Location takes real p0, real p1 returns location
native MoveLightning takes lightning p0, boolean p1, real p2, real p3, real p4, real p5 returns boolean
native MoveLightningEx takes lightning p0, boolean p1, real p2, real p3, real p4, real p5, real p6, real p7 returns boolean
native MoveLocation takes location p0, real p1, real p2 returns nothing
native MoveRectTo takes rect p0, real p1, real p2 returns nothing
native MoveRectToLoc takes rect p0, location p1 returns nothing
native MultiboardClear takes multiboard p0 returns nothing
native MultiboardDisplay takes multiboard p0, boolean p1 returns nothing
native MultiboardGetColumnCount takes multiboard p0 returns integer
native MultiboardGetItem takes multiboard p0, integer p1, integer p2 returns multiboarditem
native MultiboardGetRowCount takes multiboard p0 returns integer
native MultiboardGetTitleText takes multiboard p0 returns string
native MultiboardMinimize takes multiboard p0, boolean p1 returns nothing
native MultiboardReleaseItem takes multiboarditem p0 returns nothing
native MultiboardSetColumnCount takes multiboard p0, integer p1 returns nothing
native MultiboardSetItemIcon takes multiboarditem p0, string p1 returns nothing
native MultiboardSetItemStyle takes multiboarditem p0, boolean p1, boolean p2 returns nothing
native MultiboardSetItemValue takes multiboarditem p0, string p1 returns nothing
native MultiboardSetItemValueColor takes multiboarditem p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native MultiboardSetItemWidth takes multiboarditem p0, real p1 returns nothing
native MultiboardSetItemsIcon takes multiboard p0, string p1 returns nothing
native MultiboardSetItemsStyle takes multiboard p0, boolean p1, boolean p2 returns nothing
native MultiboardSetItemsValue takes multiboard p0, string p1 returns nothing
native MultiboardSetItemsValueColor takes multiboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native MultiboardSetItemsWidth takes multiboard p0, real p1 returns nothing
native MultiboardSetRowCount takes multiboard p0, integer p1 returns nothing
native MultiboardSetTitleText takes multiboard p0, string p1 returns nothing
native MultiboardSetTitleTextColor takes multiboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native MultiboardSuppressDisplay takes boolean p0 returns nothing
native NewSoundEnvironment takes string p0 returns nothing
native Not takes boolexpr p0 returns boolexpr
native Or takes boolexpr p0, boolexpr p1 returns boolexpr
native OrderId takes string p0 returns integer
native OrderId2String takes integer p0 returns string
native PanCameraTo takes real p0, real p1 returns nothing
native PanCameraToTimed takes real p0, real p1, real p2 returns nothing
native PanCameraToTimedWithZ takes real p0, real p1, real p2, real p3 returns nothing
native PanCameraToWithZ takes real p0, real p1, real p2 returns nothing
native PauseCompAI takes player p0, boolean p1 returns nothing
native PauseGame takes boolean p0 returns nothing
native PauseTimer takes timer p0 returns nothing
native PauseUnit takes unit p0, boolean p1 returns nothing
native PingMinimap takes real p0, real p1, real p2 returns nothing
native PingMinimapEx takes real p0, real p1, real p2, integer p3, integer p4, integer p5, boolean p6 returns nothing
native PlaceRandomItem takes itempool p0, real p1, real p2 returns item
native PlaceRandomUnit takes unitpool p0, player p1, real p2, real p3, real p4 returns unit
native PlayCinematic takes string p0 returns nothing
native PlayModelCinematic takes string p0 returns nothing
native PlayMusic takes string p0 returns nothing
native PlayMusicEx takes string p0, integer p1, integer p2 returns nothing
native PlayThematicMusic takes string p0 returns nothing
native PlayThematicMusicEx takes string p0, integer p1 returns nothing
native Player takes integer p0 returns player
native PlayerGetLeaderboard takes player p0 returns leaderboard
native PlayerSetLeaderboard takes player p0, leaderboard p1 returns nothing
native Pow takes real p0, real p1 returns real
native Preload takes string p0 returns nothing
native PreloadEnd takes real p0 returns nothing
native PreloadEndEx takes nothing returns nothing
native PreloadGenClear takes nothing returns nothing
native PreloadGenEnd takes string p0 returns nothing
native PreloadGenStart takes nothing returns nothing
native PreloadRefresh takes nothing returns nothing
native PreloadStart takes nothing returns nothing
native Preloader takes string p0 returns nothing
native QuestCreateItem takes quest p0 returns questitem
native QuestItemSetCompleted takes questitem p0, boolean p1 returns nothing
native QuestItemSetDescription takes questitem p0, string p1 returns nothing
native QuestSetCompleted takes quest p0, boolean p1 returns nothing
native QuestSetDescription takes quest p0, string p1 returns nothing
native QuestSetDiscovered takes quest p0, boolean p1 returns nothing
native QuestSetEnabled takes quest p0, boolean p1 returns nothing
native QuestSetFailed takes quest p0, boolean p1 returns nothing
native QuestSetIconPath takes quest p0, string p1 returns nothing
native QuestSetRequired takes quest p0, boolean p1 returns nothing
native QuestSetTitle takes quest p0, string p1 returns nothing
native QueueDestructableAnimation takes destructable p0, string p1 returns nothing
native QueueUnitAnimation takes unit p0, string p1 returns nothing
native R2I takes real p0 returns integer
native R2S takes real p0 returns string
native R2SW takes real p0, integer p1, integer p2 returns string
native Rad2Deg takes real p0 returns real
native Rect takes real p0, real p1, real p2, real p3 returns rect
native RectFromLoc takes location p0, location p1 returns rect
native RecycleGuardPosition takes unit p0 returns nothing
native RegionAddCell takes region p0, real p1, real p2 returns nothing
native RegionAddCellAtLoc takes region p0, location p1 returns nothing
native RegionAddRect takes region p0, rect p1 returns nothing
native RegionClearCell takes region p0, real p1, real p2 returns nothing
native RegionClearCellAtLoc takes region p0, location p1 returns nothing
native RegionClearRect takes region p0, rect p1 returns nothing
native RegisterStackedSound takes sound p0, boolean p1, real p2, real p3 returns nothing
native ReloadGame takes nothing returns nothing
native ReloadGameCachesFromDisk takes nothing returns boolean
native RemoveAllGuardPositions takes player p0 returns nothing
native RemoveDestructable takes destructable p0 returns nothing
native RemoveGuardPosition takes unit p0 returns nothing
native RemoveItem takes item p0 returns nothing
native RemoveItemFromAllStock takes integer p0 returns nothing
native RemoveItemFromStock takes unit p0, integer p1 returns nothing
native RemoveLocation takes location p0 returns nothing
native RemovePlayer takes player p0, playergameresult p1 returns nothing
native RemoveRect takes rect p0 returns nothing
native RemoveRegion takes region p0 returns nothing
native RemoveSaveDirectory takes string p0 returns boolean
native RemoveSavedBoolean takes hashtable p0, integer p1, integer p2 returns nothing
native RemoveSavedHandle takes hashtable p0, integer p1, integer p2 returns nothing
native RemoveSavedInteger takes hashtable p0, integer p1, integer p2 returns nothing
native RemoveSavedReal takes hashtable p0, integer p1, integer p2 returns nothing
native RemoveSavedString takes hashtable p0, integer p1, integer p2 returns nothing
native RemoveUnit takes unit p0 returns nothing
native RemoveUnitFromAllStock takes integer p0 returns nothing
native RemoveUnitFromStock takes unit p0, integer p1 returns nothing
native RemoveWeatherEffect takes weathereffect p0 returns nothing
native RenameSaveDirectory takes string p0, string p1 returns boolean
native ResetTerrainFog takes nothing returns nothing
native ResetToGameCamera takes real p0 returns nothing
native ResetTrigger takes trigger p0 returns nothing
native ResetUbersplat takes ubersplat p0 returns nothing
native ResetUnitLookAt takes unit p0 returns nothing
native RestartGame takes boolean p0 returns nothing
native RestoreUnit takes gamecache p0, string p1, string p2, player p3, real p4, real p5, real p6 returns unit
native ResumeMusic takes nothing returns nothing
native ResumeTimer takes timer p0 returns nothing
native ReviveHero takes unit p0, real p1, real p2, boolean p3 returns boolean
native ReviveHeroLoc takes unit p0, location p1, boolean p2 returns boolean
native S2I takes string p0 returns integer
native S2R takes string p0 returns real
native SaveAbilityHandle takes hashtable p0, integer p1, integer p2, ability p3 returns boolean
native SaveAgentHandle takes hashtable p0, integer p1, integer p2, agent p3 returns boolean
native SaveBoolean takes hashtable p0, integer p1, integer p2, boolean p3 returns nothing
native SaveBooleanExprHandle takes hashtable p0, integer p1, integer p2, boolexpr p3 returns boolean
native SaveButtonHandle takes hashtable p0, integer p1, integer p2, button p3 returns boolean
native SaveDefeatConditionHandle takes hashtable p0, integer p1, integer p2, defeatcondition p3 returns boolean
native SaveDestructableHandle takes hashtable p0, integer p1, integer p2, destructable p3 returns boolean
native SaveDialogHandle takes hashtable p0, integer p1, integer p2, dialog p3 returns boolean
native SaveEffectHandle takes hashtable p0, integer p1, integer p2, effect p3 returns boolean
native SaveFogModifierHandle takes hashtable p0, integer p1, integer p2, fogmodifier p3 returns boolean
native SaveFogStateHandle takes hashtable p0, integer p1, integer p2, fogstate p3 returns boolean
native SaveForceHandle takes hashtable p0, integer p1, integer p2, force p3 returns boolean
native SaveGame takes string p0 returns nothing
native SaveGameCache takes gamecache p0 returns boolean
native SaveGameExists takes string p0 returns boolean
native SaveGroupHandle takes hashtable p0, integer p1, integer p2, group p3 returns boolean
native SaveHashtableHandle takes hashtable p0, integer p1, integer p2, hashtable p3 returns boolean
native SaveImageHandle takes hashtable p0, integer p1, integer p2, image p3 returns boolean
native SaveInteger takes hashtable p0, integer p1, integer p2, integer p3 returns nothing
native SaveItemHandle takes hashtable p0, integer p1, integer p2, item p3 returns boolean
native SaveItemPoolHandle takes hashtable p0, integer p1, integer p2, itempool p3 returns boolean
native SaveLeaderboardHandle takes hashtable p0, integer p1, integer p2, leaderboard p3 returns boolean
native SaveLightningHandle takes hashtable p0, integer p1, integer p2, lightning p3 returns boolean
native SaveLocationHandle takes hashtable p0, integer p1, integer p2, location p3 returns boolean
native SaveMultiboardHandle takes hashtable p0, integer p1, integer p2, multiboard p3 returns boolean
native SaveMultiboardItemHandle takes hashtable p0, integer p1, integer p2, multiboarditem p3 returns boolean
native SavePlayerHandle takes hashtable p0, integer p1, integer p2, player p3 returns boolean
native SaveQuestHandle takes hashtable p0, integer p1, integer p2, quest p3 returns boolean
native SaveQuestItemHandle takes hashtable p0, integer p1, integer p2, questitem p3 returns boolean
native SaveReal takes hashtable p0, integer p1, integer p2, real p3 returns nothing
native SaveRectHandle takes hashtable p0, integer p1, integer p2, rect p3 returns boolean
native SaveRegionHandle takes hashtable p0, integer p1, integer p2, region p3 returns boolean
native SaveSoundHandle takes hashtable p0, integer p1, integer p2, sound p3 returns boolean
native SaveStr takes hashtable p0, integer p1, integer p2, string p3 returns boolean
native SaveTextTagHandle takes hashtable p0, integer p1, integer p2, texttag p3 returns boolean
native SaveTimerDialogHandle takes hashtable p0, integer p1, integer p2, timerdialog p3 returns boolean
native SaveTimerHandle takes hashtable p0, integer p1, integer p2, timer p3 returns boolean
native SaveTrackableHandle takes hashtable p0, integer p1, integer p2, trackable p3 returns boolean
native SaveTriggerActionHandle takes hashtable p0, integer p1, integer p2, triggeraction p3 returns boolean
native SaveTriggerConditionHandle takes hashtable p0, integer p1, integer p2, triggercondition p3 returns boolean
native SaveTriggerEventHandle takes hashtable p0, integer p1, integer p2, event p3 returns boolean
native SaveTriggerHandle takes hashtable p0, integer p1, integer p2, trigger p3 returns boolean
native SaveUbersplatHandle takes hashtable p0, integer p1, integer p2, ubersplat p3 returns boolean
native SaveUnitHandle takes hashtable p0, integer p1, integer p2, unit p3 returns boolean
native SaveUnitPoolHandle takes hashtable p0, integer p1, integer p2, unitpool p3 returns boolean
native SaveWidgetHandle takes hashtable p0, integer p1, integer p2, widget p3 returns boolean
native SelectHeroSkill takes unit p0, integer p1 returns nothing
native SelectUnit takes unit p0, boolean p1 returns nothing
native SetAllItemTypeSlots takes integer p0 returns nothing
native SetAllUnitTypeSlots takes integer p0 returns nothing
native SetAllyColorFilterState takes integer p0 returns nothing
native SetAltMinimapIcon takes string p0 returns nothing
native SetBlight takes player p0, real p1, real p2, real p3, boolean p4 returns nothing
native SetBlightLoc takes player p0, location p1, real p2, boolean p3 returns nothing
native SetBlightPoint takes player p0, real p1, real p2, boolean p3 returns nothing
native SetBlightRect takes player p0, rect p1, boolean p2 returns nothing
native SetCameraBounds takes real p0, real p1, real p2, real p3, real p4, real p5, real p6, real p7 returns nothing
native SetCameraField takes camerafield p0, real p1, real p2 returns nothing
native SetCameraOrientController takes unit p0, real p1, real p2 returns nothing
native SetCameraPosition takes real p0, real p1 returns nothing
native SetCameraQuickPosition takes real p0, real p1 returns nothing
native SetCameraRotateMode takes real p0, real p1, real p2, real p3 returns nothing
native SetCameraTargetController takes unit p0, real p1, real p2, boolean p3 returns nothing
native SetCampaignAvailable takes integer p0, boolean p1 returns nothing
native SetCampaignMenuRace takes race p0 returns nothing
native SetCampaignMenuRaceEx takes integer p0 returns nothing
native SetCineFilterBlendMode takes blendmode p0 returns nothing
native SetCineFilterDuration takes real p0 returns nothing
native SetCineFilterEndColor takes integer p0, integer p1, integer p2, integer p3 returns nothing
native SetCineFilterEndUV takes real p0, real p1, real p2, real p3 returns nothing
native SetCineFilterStartColor takes integer p0, integer p1, integer p2, integer p3 returns nothing
native SetCineFilterStartUV takes real p0, real p1, real p2, real p3 returns nothing
native SetCineFilterTexMapFlags takes texmapflags p0 returns nothing
native SetCineFilterTexture takes string p0 returns nothing
native SetCinematicCamera takes string p0 returns nothing
native SetCinematicScene takes integer p0, playercolor p1, string p2, string p3, real p4, real p5 returns nothing
native SetCreatureDensity takes mapdensity p0 returns nothing
native SetCreepCampFilterState takes boolean p0 returns nothing
native SetCustomCampaignButtonVisible takes integer p0, boolean p1 returns nothing
native SetDayNightModels takes string p0, string p1 returns nothing
native SetDefaultDifficulty takes gamedifficulty p0 returns nothing
native SetDestructableAnimation takes destructable p0, string p1 returns nothing
native SetDestructableAnimationSpeed takes destructable p0, real p1 returns nothing
native SetDestructableInvulnerable takes destructable p0, boolean p1 returns nothing
native SetDestructableLife takes destructable p0, real p1 returns nothing
native SetDestructableMaxLife takes destructable p0, real p1 returns nothing
native SetDestructableOccluderHeight takes destructable p0, real p1 returns nothing
native SetDoodadAnimation takes real p0, real p1, real p2, integer p3, boolean p4, string p5, boolean p6 returns nothing
native SetDoodadAnimationRect takes rect p0, integer p1, string p2, boolean p3 returns nothing
native SetEdCinematicAvailable takes integer p0, boolean p1 returns nothing
native SetFloatGameState takes fgamestate p0, real p1 returns nothing
native SetFogStateRadius takes player p0, fogstate p1, real p2, real p3, real p4, boolean p5 returns nothing
native SetFogStateRadiusLoc takes player p0, fogstate p1, location p2, real p3, boolean p4 returns nothing
native SetFogStateRect takes player p0, fogstate p1, rect p2, boolean p3 returns nothing
native SetGameDifficulty takes gamedifficulty p0 returns nothing
native SetGamePlacement takes placement p0 returns nothing
native SetGameSpeed takes gamespeed p0 returns nothing
native SetGameTypeSupported takes gametype p0, boolean p1 returns nothing
native SetHeroAgi takes unit p0, integer p1, boolean p2 returns nothing
native SetHeroInt takes unit p0, integer p1, boolean p2 returns nothing
native SetHeroLevel takes unit p0, integer p1, boolean p2 returns nothing
native SetHeroStr takes unit p0, integer p1, boolean p2 returns nothing
native SetHeroXP takes unit p0, integer p1, boolean p2 returns nothing
native SetImageAboveWater takes image p0, boolean p1, boolean p2 returns nothing
native SetImageColor takes image p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native SetImageConstantHeight takes image p0, boolean p1, real p2 returns nothing
native SetImagePosition takes image p0, real p1, real p2, real p3 returns nothing
native SetImageRender takes image p0, boolean p1 returns nothing
native SetImageRenderAlways takes image p0, boolean p1 returns nothing
native SetImageType takes image p0, integer p1 returns nothing
native SetIntegerGameState takes igamestate p0, integer p1 returns nothing
native SetIntroShotModel takes string p0 returns nothing
native SetIntroShotText takes string p0 returns nothing
native SetItemCharges takes item p0, integer p1 returns nothing
native SetItemDropID takes item p0, integer p1 returns nothing
native SetItemDropOnDeath takes item p0, boolean p1 returns nothing
native SetItemDroppable takes item p0, boolean p1 returns nothing
native SetItemInvulnerable takes item p0, boolean p1 returns nothing
native SetItemPawnable takes item p0, boolean p1 returns nothing
native SetItemPlayer takes item p0, player p1, boolean p2 returns nothing
native SetItemPosition takes item p0, real p1, real p2 returns nothing
native SetItemTypeSlots takes unit p0, integer p1 returns nothing
native SetItemUserData takes item p0, integer p1 returns nothing
native SetItemVisible takes item p0, boolean p1 returns nothing
native SetLightningColor takes lightning p0, real p1, real p2, real p3, real p4 returns boolean
native SetMapDescription takes string p0 returns nothing
native SetMapFlag takes mapflag p0, boolean p1 returns nothing
native SetMapMusic takes string p0, boolean p1, integer p2 returns nothing
native SetMapName takes string p0 returns nothing
native SetMissionAvailable takes integer p0, integer p1, boolean p2 returns nothing
native SetMusicPlayPosition takes integer p0 returns nothing
native SetMusicVolume takes integer p0 returns nothing
native SetOpCinematicAvailable takes integer p0, boolean p1 returns nothing
native SetPlayerAbilityAvailable takes player p0, integer p1, boolean p2 returns nothing
native SetPlayerAlliance takes player p0, player p1, alliancetype p2, boolean p3 returns nothing
native SetPlayerColor takes player p0, playercolor p1 returns nothing
native SetPlayerController takes player p0, mapcontrol p1 returns nothing
native SetPlayerHandicap takes player p0, real p1 returns nothing
native SetPlayerHandicapXP takes player p0, real p1 returns nothing
native SetPlayerName takes player p0, string p1 returns nothing
native SetPlayerOnScoreScreen takes player p0, boolean p1 returns nothing
native SetPlayerRacePreference takes player p0, racepreference p1 returns nothing
native SetPlayerRaceSelectable takes player p0, boolean p1 returns nothing
native SetPlayerStartLocation takes player p0, integer p1 returns nothing
native SetPlayerState takes player p0, playerstate p1, integer p2 returns nothing
native SetPlayerTaxRate takes player p0, player p1, playerstate p2, integer p3 returns nothing
native SetPlayerTeam takes player p0, integer p1 returns nothing
native SetPlayerTechMaxAllowed takes player p0, integer p1, integer p2 returns nothing
native SetPlayerTechResearched takes player p0, integer p1, integer p2 returns nothing
native SetPlayerUnitsOwner takes player p0, integer p1 returns nothing
native SetPlayers takes integer p0 returns nothing
native SetRandomSeed takes integer p0 returns nothing
native SetRect takes rect p0, real p1, real p2, real p3, real p4 returns nothing
native SetRectFromLoc takes rect p0, location p1, location p2 returns nothing
native SetReservedLocalHeroButtons takes integer p0 returns nothing
native SetResourceAmount takes unit p0, integer p1 returns nothing
native SetResourceDensity takes mapdensity p0 returns nothing
native SetSkyModel takes string p0 returns nothing
native SetSoundChannel takes sound p0, integer p1 returns nothing
native SetSoundConeAngles takes sound p0, real p1, real p2, integer p3 returns nothing
native SetSoundConeOrientation takes sound p0, real p1, real p2, real p3 returns nothing
native SetSoundDistanceCutoff takes sound p0, real p1 returns nothing
native SetSoundDistances takes sound p0, real p1, real p2 returns nothing
native SetSoundDuration takes sound p0, integer p1 returns nothing
native SetSoundParamsFromLabel takes sound p0, string p1 returns nothing
native SetSoundPitch takes sound p0, real p1 returns nothing
native SetSoundPlayPosition takes sound p0, integer p1 returns nothing
native SetSoundPosition takes sound p0, real p1, real p2, real p3 returns nothing
native SetSoundVelocity takes sound p0, real p1, real p2, real p3 returns nothing
native SetSoundVolume takes sound p0, integer p1 returns nothing
native SetStartLocPrio takes integer p0, integer p1, integer p2, startlocprio p3 returns nothing
native SetStartLocPrioCount takes integer p0, integer p1 returns nothing
native SetTeams takes integer p0 returns nothing
native SetTerrainFog takes real p0, real p1, real p2, real p3, real p4 returns nothing
native SetTerrainFogEx takes integer p0, real p1, real p2, real p3, real p4, real p5, real p6 returns nothing
native SetTerrainPathable takes real p0, real p1, pathingtype p2, boolean p3 returns nothing
native SetTerrainType takes real p0, real p1, integer p2, integer p3, integer p4, integer p5 returns nothing
native SetTextTagAge takes texttag p0, real p1 returns nothing
native SetTextTagColor takes texttag p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native SetTextTagFadepoint takes texttag p0, real p1 returns nothing
native SetTextTagLifespan takes texttag p0, real p1 returns nothing
native SetTextTagPermanent takes texttag p0, boolean p1 returns nothing
native SetTextTagPos takes texttag p0, real p1, real p2, real p3 returns nothing
native SetTextTagPosUnit takes texttag p0, unit p1, real p2 returns nothing
native SetTextTagSuspended takes texttag p0, boolean p1 returns nothing
native SetTextTagText takes texttag p0, string p1, real p2 returns nothing
native SetTextTagVelocity takes texttag p0, real p1, real p2 returns nothing
native SetTextTagVisibility takes texttag p0, boolean p1 returns nothing
native SetThematicMusicPlayPosition takes integer p0 returns nothing
native SetTimeOfDayScale takes real p0 returns nothing
native SetTutorialCleared takes boolean p0 returns nothing
native SetUbersplatRender takes ubersplat p0, boolean p1 returns nothing
native SetUbersplatRenderAlways takes ubersplat p0, boolean p1 returns nothing
native SetUnitAbilityLevel takes unit p0, integer p1, integer p2 returns integer
native SetUnitAcquireRange takes unit p0, real p1 returns nothing
native SetUnitAnimation takes unit p0, string p1 returns nothing
native SetUnitAnimationByIndex takes unit p0, integer p1 returns nothing
native SetUnitAnimationWithRarity takes unit p0, string p1, raritycontrol p2 returns nothing
native SetUnitBlendTime takes unit p0, real p1 returns nothing
native SetUnitColor takes unit p0, playercolor p1 returns nothing
native SetUnitCreepGuard takes unit p0, boolean p1 returns nothing
native SetUnitExploded takes unit p0, boolean p1 returns nothing
native SetUnitFacing takes unit p0, real p1 returns nothing
native SetUnitFacingTimed takes unit p0, real p1, real p2 returns nothing
native SetUnitFlyHeight takes unit p0, real p1, real p2 returns nothing
native SetUnitFog takes real p0, real p1, real p2, real p3, real p4 returns nothing
native SetUnitInvulnerable takes unit p0, boolean p1 returns nothing
native SetUnitLookAt takes unit p0, string p1, unit p2, real p3, real p4, real p5 returns nothing
native SetUnitMoveSpeed takes unit p0, real p1 returns nothing
native SetUnitOwner takes unit p0, player p1, boolean p2 returns nothing
native SetUnitPathing takes unit p0, boolean p1 returns nothing
native SetUnitPointValueByType takes integer p0, integer p1 returns nothing
native SetUnitPosition takes unit p0, real p1, real p2 returns nothing
native SetUnitPositionLoc takes unit p0, location p1 returns nothing
native SetUnitPropWindow takes unit p0, real p1 returns nothing
native SetUnitRescuable takes unit p0, player p1, boolean p2 returns nothing
native SetUnitRescueRange takes unit p0, real p1 returns nothing
native SetUnitScale takes unit p0, real p1, real p2, real p3 returns nothing
native SetUnitState takes unit p0, unitstate p1, real p2 returns nothing
native SetUnitTimeScale takes unit p0, real p1 returns nothing
native SetUnitTurnSpeed takes unit p0, real p1 returns nothing
native SetUnitTypeSlots takes unit p0, integer p1 returns nothing
native SetUnitUseFood takes unit p0, boolean p1 returns nothing
native SetUnitUserData takes unit p0, integer p1 returns nothing
native SetUnitVertexColor takes unit p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native SetUnitX takes unit p0, real p1 returns nothing
native SetUnitY takes unit p0, real p1 returns nothing
native SetWaterBaseColor takes integer p0, integer p1, integer p2, integer p3 returns nothing
native SetWaterDeforms takes boolean p0 returns nothing
native SetWidgetLife takes widget p0, real p1 returns nothing
native ShowDestructable takes destructable p0, boolean p1 returns nothing
native ShowImage takes image p0, boolean p1 returns nothing
native ShowInterface takes boolean p0, real p1 returns nothing
native ShowUbersplat takes ubersplat p0, boolean p1 returns nothing
native ShowUnit takes unit p0, boolean p1 returns nothing
native Sin takes real p0 returns real
native SquareRoot takes real p0 returns real
native StartCampaignAI takes player p0, string p1 returns nothing
native StartMeleeAI takes player p0, string p1 returns nothing
native StartSound takes sound p0 returns nothing
native StopCamera takes nothing returns nothing
native StopMusic takes boolean p0 returns nothing
native StopSound takes sound p0, boolean p1, boolean p2 returns nothing
native StoreBoolean takes gamecache p0, string p1, string p2, boolean p3 returns nothing
native StoreInteger takes gamecache p0, string p1, string p2, integer p3 returns nothing
native StoreReal takes gamecache p0, string p1, string p2, real p3 returns nothing
native StoreString takes gamecache p0, string p1, string p2, string p3 returns boolean
native StoreUnit takes gamecache p0, string p1, string p2, unit p3 returns boolean
native StringCase takes string p0, boolean p1 returns string
native StringHash takes string p0 returns integer
native StringLength takes string p0 returns integer
native SubString takes string p0, integer p1, integer p2 returns string
native SuspendHeroXP takes unit p0, boolean p1 returns nothing
native SuspendTimeOfDay takes boolean p0 returns nothing
native SyncSelections takes nothing returns nothing
native SyncStoredBoolean takes gamecache p0, string p1, string p2 returns nothing
native SyncStoredInteger takes gamecache p0, string p1, string p2 returns nothing
native SyncStoredReal takes gamecache p0, string p1, string p2 returns nothing
native SyncStoredString takes gamecache p0, string p1, string p2 returns nothing
native SyncStoredUnit takes gamecache p0, string p1, string p2 returns nothing
native Tan takes real p0 returns real
native TerrainDeformCrater takes real p0, real p1, real p2, real p3, integer p4, boolean p5 returns terraindeformation
native TerrainDeformRandom takes real p0, real p1, real p2, real p3, real p4, integer p5, integer p6 returns terraindeformation
native TerrainDeformRipple takes real p0, real p1, real p2, real p3, integer p4, integer p5, real p6, real p7, real p8, boolean p9 returns terraindeformation
native TerrainDeformStop takes terraindeformation p0, integer p1 returns nothing
native TerrainDeformStopAll takes nothing returns nothing
native TerrainDeformWave takes real p0, real p1, real p2, real p3, real p4, real p5, real p6, real p7, integer p8, integer p9 returns terraindeformation
native TimerDialogDisplay takes timerdialog p0, boolean p1 returns nothing
native TimerDialogSetRealTimeRemaining takes timerdialog p0, real p1 returns nothing
native TimerDialogSetSpeed takes timerdialog p0, real p1 returns nothing
native TimerDialogSetTimeColor takes timerdialog p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native TimerDialogSetTitle takes timerdialog p0, string p1 returns nothing
native TimerDialogSetTitleColor takes timerdialog p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native TimerGetElapsed takes timer p0 returns real
native TimerGetRemaining takes timer p0 returns real
native TimerGetTimeout takes timer p0 returns real
native TimerStart takes timer p0, real p1, boolean p2, code p3 returns nothing
native TriggerAddAction takes trigger p0, code p1 returns triggeraction
native TriggerAddCondition takes trigger p0, boolexpr p1 returns triggercondition
native TriggerClearActions takes trigger p0 returns nothing
native TriggerClearConditions takes trigger p0 returns nothing
native TriggerEvaluate takes trigger p0 returns boolean
native TriggerExecute takes trigger p0 returns nothing
native TriggerExecuteWait takes trigger p0 returns nothing
native TriggerRegisterDeathEvent takes trigger p0, widget p1 returns event
native TriggerRegisterDialogButtonEvent takes trigger p0, button p1 returns event
native TriggerRegisterDialogEvent takes trigger p0, dialog p1 returns event
native TriggerRegisterEnterRegion takes trigger p0, region p1, boolexpr p2 returns event
native TriggerRegisterFilterUnitEvent takes trigger p0, unit p1, unitevent p2, boolexpr p3 returns event
native TriggerRegisterGameEvent takes trigger p0, gameevent p1 returns event
native TriggerRegisterGameStateEvent takes trigger p0, gamestate p1, limitop p2, real p3 returns event
native TriggerRegisterLeaveRegion takes trigger p0, region p1, boolexpr p2 returns event
native TriggerRegisterPlayerAllianceChange takes trigger p0, player p1, alliancetype p2 returns event
native TriggerRegisterPlayerChatEvent takes trigger p0, player p1, string p2, boolean p3 returns event
native TriggerRegisterPlayerEvent takes trigger p0, player p1, playerevent p2 returns event
native TriggerRegisterPlayerStateEvent takes trigger p0, player p1, playerstate p2, limitop p3, real p4 returns event
native TriggerRegisterPlayerUnitEvent takes trigger p0, player p1, playerunitevent p2, boolexpr p3 returns event
native TriggerRegisterTimerEvent takes trigger p0, real p1, boolean p2 returns event
native TriggerRegisterTimerExpireEvent takes trigger p0, timer p1 returns event
native TriggerRegisterTrackableHitEvent takes trigger p0, trackable p1 returns event
native TriggerRegisterTrackableTrackEvent takes trigger p0, trackable p1 returns event
native TriggerRegisterUnitEvent takes trigger p0, unit p1, unitevent p2 returns event
native TriggerRegisterUnitInRange takes trigger p0, unit p1, real p2, boolexpr p3 returns event
native TriggerRegisterUnitStateEvent takes trigger p0, unit p1, unitstate p2, limitop p3, real p4 returns event
native TriggerRegisterVariableEvent takes trigger p0, string p1, limitop p2, real p3 returns event
native TriggerRemoveAction takes trigger p0, triggeraction p1 returns nothing
native TriggerRemoveCondition takes trigger p0, triggercondition p1 returns nothing
native TriggerSleepAction takes real p0 returns nothing
native TriggerSyncReady takes nothing returns nothing
native TriggerSyncStart takes nothing returns nothing
native TriggerWaitForSound takes sound p0, real p1 returns nothing
native TriggerWaitOnSleeps takes trigger p0, boolean p1 returns nothing
native UnitAddAbility takes unit p0, integer p1 returns boolean
native UnitAddIndicator takes unit p0, integer p1, integer p2, integer p3, integer p4 returns nothing
native UnitAddItem takes unit p0, item p1 returns boolean
native UnitAddItemById takes unit p0, integer p1 returns item
native UnitAddItemToSlotById takes unit p0, integer p1, integer p2 returns boolean
native UnitAddSleep takes unit p0, boolean p1 returns nothing
native UnitAddSleepPerm takes unit p0, boolean p1 returns nothing
native UnitAddType takes unit p0, unittype p1 returns boolean
native UnitApplyTimedLife takes unit p0, integer p1, real p2 returns nothing
native UnitCanSleep takes unit p0 returns boolean
native UnitCanSleepPerm takes unit p0 returns boolean
native UnitCountBuffsEx takes unit p0, boolean p1, boolean p2, boolean p3, boolean p4, boolean p5, boolean p6, boolean p7 returns integer
native UnitDamagePoint takes unit p0, real p1, real p2, real p3, real p4, real p5, boolean p6, boolean p7, attacktype p8, damagetype p9, weapontype p10 returns boolean
native UnitDamageTarget takes unit p0, widget p1, real p2, boolean p3, boolean p4, attacktype p5, damagetype p6, weapontype p7 returns boolean
native UnitDropItemPoint takes unit p0, item p1, real p2, real p3 returns boolean
native UnitDropItemSlot takes unit p0, item p1, integer p2 returns boolean
native UnitDropItemTarget takes unit p0, item p1, widget p2 returns boolean
native UnitHasBuffsEx takes unit p0, boolean p1, boolean p2, boolean p3, boolean p4, boolean p5, boolean p6, boolean p7 returns boolean
native UnitHasItem takes unit p0, item p1 returns boolean
native UnitId takes string p0 returns integer
native UnitId2String takes integer p0 returns string
native UnitIgnoreAlarm takes unit p0, boolean p1 returns boolean
native UnitIgnoreAlarmToggled takes unit p0 returns boolean
native UnitInventorySize takes unit p0 returns integer
native UnitIsSleeping takes unit p0 returns boolean
native UnitItemInSlot takes unit p0, integer p1 returns item
native UnitMakeAbilityPermanent takes unit p0, boolean p1, integer p2 returns boolean
native UnitModifySkillPoints takes unit p0, integer p1 returns boolean
native UnitPauseTimedLife takes unit p0, boolean p1 returns nothing
native UnitPoolAddUnitType takes unitpool p0, integer p1, real p2 returns nothing
native UnitPoolRemoveUnitType takes unitpool p0, integer p1 returns nothing
native UnitRemoveAbility takes unit p0, integer p1 returns boolean
native UnitRemoveBuffs takes unit p0, boolean p1, boolean p2 returns nothing
native UnitRemoveBuffsEx takes unit p0, boolean p1, boolean p2, boolean p3, boolean p4, boolean p5, boolean p6, boolean p7 returns nothing
native UnitRemoveItem takes unit p0, item p1 returns nothing
native UnitRemoveItemFromSlot takes unit p0, integer p1 returns item
native UnitRemoveType takes unit p0, unittype p1 returns boolean
native UnitResetCooldown takes unit p0 returns nothing
native UnitSetConstructionProgress takes unit p0, integer p1 returns nothing
native UnitSetUpgradeProgress takes unit p0, integer p1 returns nothing
native UnitSetUsesAltIcon takes unit p0, boolean p1 returns nothing
native UnitShareVision takes unit p0, player p1, boolean p2 returns nothing
native UnitStripHeroLevel takes unit p0, integer p1 returns boolean
native UnitSuspendDecay takes unit p0, boolean p1 returns nothing
native UnitUseItem takes unit p0, item p1 returns boolean
native UnitUseItemPoint takes unit p0, item p1, real p2, real p3 returns boolean
native UnitUseItemTarget takes unit p0, item p1, widget p2 returns boolean
native UnitWakeUp takes unit p0 returns nothing
native UnregisterStackedSound takes sound p0, boolean p1, real p2, real p3 returns nothing
native VersionCompatible takes version p0 returns boolean
native VersionGet takes nothing returns version
native VersionSupported takes version p0 returns boolean
native VolumeGroupReset takes nothing returns nothing
native VolumeGroupSetVolume takes volumegroup p0, real p1 returns nothing
native WaygateActivate takes unit p0, boolean p1 returns nothing
native WaygateGetDestinationX takes unit p0 returns real
native WaygateGetDestinationY takes unit p0 returns real
native WaygateIsActive takes unit p0 returns boolean
native WaygateSetDestination takes unit p0, real p1, real p2 returns nothing
globals
constant aidifficulty AI_DIFFICULTY_INSANE = ConvertAIDifficulty(2)
constant aidifficulty AI_DIFFICULTY_NEWBIE = ConvertAIDifficulty(0)
constant aidifficulty AI_DIFFICULTY_NORMAL = ConvertAIDifficulty(1)
constant alliancetype ALLIANCE_HELP_REQUEST = ConvertAllianceType(1)
constant alliancetype ALLIANCE_HELP_RESPONSE = ConvertAllianceType(2)
constant alliancetype ALLIANCE_PASSIVE = ConvertAllianceType(0)
constant alliancetype ALLIANCE_RESCUABLE = ConvertAllianceType(8)
constant alliancetype ALLIANCE_SHARED_ADVANCED_CONTROL = ConvertAllianceType(7)
constant alliancetype ALLIANCE_SHARED_CONTROL = ConvertAllianceType(6)
constant alliancetype ALLIANCE_SHARED_SPELLS = ConvertAllianceType(4)
constant alliancetype ALLIANCE_SHARED_VISION = ConvertAllianceType(5)
constant alliancetype ALLIANCE_SHARED_VISION_FORCED = ConvertAllianceType(9)
constant alliancetype ALLIANCE_SHARED_XP = ConvertAllianceType(3)
constant attacktype ATTACK_TYPE_CHAOS = ConvertAttackType(5)
constant attacktype ATTACK_TYPE_HERO = ConvertAttackType(6)
constant attacktype ATTACK_TYPE_MAGIC = ConvertAttackType(4)
constant attacktype ATTACK_TYPE_MELEE = ConvertAttackType(1)
constant attacktype ATTACK_TYPE_NORMAL = ConvertAttackType(0)
constant attacktype ATTACK_TYPE_PIERCE = ConvertAttackType(2)
constant attacktype ATTACK_TYPE_SIEGE = ConvertAttackType(3)
constant blendmode BLEND_MODE_ADDITIVE = ConvertBlendMode(3)
constant blendmode BLEND_MODE_BLEND = ConvertBlendMode(2)
constant blendmode BLEND_MODE_DONT_CARE = ConvertBlendMode(0)
constant blendmode BLEND_MODE_KEYALPHA = ConvertBlendMode(1)
constant blendmode BLEND_MODE_MODULATE = ConvertBlendMode(4)
constant blendmode BLEND_MODE_MODULATE_2X = ConvertBlendMode(5)
constant blendmode BLEND_MODE_NONE = ConvertBlendMode(0)
constant camerafield CAMERA_FIELD_ANGLE_OF_ATTACK = ConvertCameraField(2)
constant camerafield CAMERA_FIELD_FARZ = ConvertCameraField(1)
constant camerafield CAMERA_FIELD_FIELD_OF_VIEW = ConvertCameraField(3)
constant camerafield CAMERA_FIELD_ROLL = ConvertCameraField(4)
constant camerafield CAMERA_FIELD_ROTATION = ConvertCameraField(5)
constant camerafield CAMERA_FIELD_TARGET_DISTANCE = ConvertCameraField(0)
constant camerafield CAMERA_FIELD_ZOFFSET = ConvertCameraField(6)
constant integer CAMERA_MARGIN_BOTTOM = 3
constant integer CAMERA_MARGIN_LEFT = 0
constant integer CAMERA_MARGIN_RIGHT = 1
constant integer CAMERA_MARGIN_TOP = 2
constant damagetype DAMAGE_TYPE_ACID = ConvertDamageType(16)
constant damagetype DAMAGE_TYPE_COLD = ConvertDamageType(9)
constant damagetype DAMAGE_TYPE_DEATH = ConvertDamageType(18)
constant damagetype DAMAGE_TYPE_DEFENSIVE = ConvertDamageType(21)
constant damagetype DAMAGE_TYPE_DEMOLITION = ConvertDamageType(22)
constant damagetype DAMAGE_TYPE_DISEASE = ConvertDamageType(12)
constant damagetype DAMAGE_TYPE_DIVINE = ConvertDamageType(13)
constant damagetype DAMAGE_TYPE_ENHANCED = ConvertDamageType(5)
constant damagetype DAMAGE_TYPE_FIRE = ConvertDamageType(8)
constant damagetype DAMAGE_TYPE_FORCE = ConvertDamageType(17)
constant damagetype DAMAGE_TYPE_LIGHTNING = ConvertDamageType(10)
constant damagetype DAMAGE_TYPE_MAGIC = ConvertDamageType(14)
constant damagetype DAMAGE_TYPE_MIND = ConvertDamageType(19)
constant damagetype DAMAGE_TYPE_NORMAL = ConvertDamageType(4)
constant damagetype DAMAGE_TYPE_PLANT = ConvertDamageType(20)
constant damagetype DAMAGE_TYPE_POISON = ConvertDamageType(11)
constant damagetype DAMAGE_TYPE_SHADOW_STRIKE = ConvertDamageType(25)
constant damagetype DAMAGE_TYPE_SLOW_POISON = ConvertDamageType(23)
constant damagetype DAMAGE_TYPE_SONIC = ConvertDamageType(15)
constant damagetype DAMAGE_TYPE_SPIRIT_LINK = ConvertDamageType(24)
constant damagetype DAMAGE_TYPE_UNIVERSAL = ConvertDamageType(26)
constant damagetype DAMAGE_TYPE_UNKNOWN = ConvertDamageType(0)
constant effecttype EFFECT_TYPE_AREA_EFFECT = ConvertEffectType(4)
constant effecttype EFFECT_TYPE_CASTER = ConvertEffectType(2)
constant effecttype EFFECT_TYPE_EFFECT = ConvertEffectType(0)
constant effecttype EFFECT_TYPE_LIGHTNING = ConvertEffectType(6)
constant effecttype EFFECT_TYPE_MISSILE = ConvertEffectType(5)
constant effecttype EFFECT_TYPE_SPECIAL = ConvertEffectType(3)
constant effecttype EFFECT_TYPE_TARGET = ConvertEffectType(1)
constant limitop EQUAL = ConvertLimitOp(2)
constant dialogevent EVENT_DIALOG_BUTTON_CLICK = ConvertDialogEvent(90)
constant dialogevent EVENT_DIALOG_CLICK = ConvertDialogEvent(91)
constant gameevent EVENT_GAME_BUILD_SUBMENU = ConvertGameEvent(10)
constant gameevent EVENT_GAME_END_LEVEL = ConvertGameEvent(1)
constant gameevent EVENT_GAME_ENTER_REGION = ConvertGameEvent(5)
constant gameevent EVENT_GAME_LEAVE_REGION = ConvertGameEvent(6)
constant gameevent EVENT_GAME_LOADED = ConvertGameEvent(256)
constant gameevent EVENT_GAME_SAVE = ConvertGameEvent(259)
constant gameevent EVENT_GAME_SHOW_SKILL = ConvertGameEvent(9)
constant gameevent EVENT_GAME_STATE_LIMIT = ConvertGameEvent(3)
constant gameevent EVENT_GAME_TIMER_EXPIRED = ConvertGameEvent(4)
constant gameevent EVENT_GAME_TOURNAMENT_FINISH_NOW = ConvertGameEvent(258)
constant gameevent EVENT_GAME_TOURNAMENT_FINISH_SOON = ConvertGameEvent(257)
constant gameevent EVENT_GAME_TRACKABLE_HIT = ConvertGameEvent(7)
constant gameevent EVENT_GAME_TRACKABLE_TRACK = ConvertGameEvent(8)
constant gameevent EVENT_GAME_VARIABLE_LIMIT = ConvertGameEvent(2)
constant gameevent EVENT_GAME_VICTORY = ConvertGameEvent(0)
constant playerevent EVENT_PLAYER_ALLIANCE_CHANGED = ConvertPlayerEvent(12)
constant playerevent EVENT_PLAYER_ARROW_DOWN_DOWN = ConvertPlayerEvent(265)
constant playerevent EVENT_PLAYER_ARROW_DOWN_UP = ConvertPlayerEvent(266)
constant playerevent EVENT_PLAYER_ARROW_LEFT_DOWN = ConvertPlayerEvent(261)
constant playerevent EVENT_PLAYER_ARROW_LEFT_UP = ConvertPlayerEvent(262)
constant playerevent EVENT_PLAYER_ARROW_RIGHT_DOWN = ConvertPlayerEvent(263)
constant playerevent EVENT_PLAYER_ARROW_RIGHT_UP = ConvertPlayerEvent(264)
constant playerevent EVENT_PLAYER_ARROW_UP_DOWN = ConvertPlayerEvent(267)
constant playerevent EVENT_PLAYER_ARROW_UP_UP = ConvertPlayerEvent(268)
constant playerevent EVENT_PLAYER_CHAT = ConvertPlayerEvent(16)
constant playerevent EVENT_PLAYER_DEFEAT = ConvertPlayerEvent(13)
constant playerevent EVENT_PLAYER_END_CINEMATIC = ConvertPlayerEvent(17)
constant playerunitevent EVENT_PLAYER_HERO_LEVEL = ConvertPlayerUnitEvent(41)
constant playerunitevent EVENT_PLAYER_HERO_REVIVABLE = ConvertPlayerUnitEvent(43)
constant playerunitevent EVENT_PLAYER_HERO_REVIVE_CANCEL = ConvertPlayerUnitEvent(45)
constant playerunitevent EVENT_PLAYER_HERO_REVIVE_FINISH = ConvertPlayerUnitEvent(46)
constant playerunitevent EVENT_PLAYER_HERO_REVIVE_START = ConvertPlayerUnitEvent(44)
constant playerunitevent EVENT_PLAYER_HERO_SKILL = ConvertPlayerUnitEvent(42)
constant playerevent EVENT_PLAYER_LEAVE = ConvertPlayerEvent(15)
constant playerevent EVENT_PLAYER_STATE_LIMIT = ConvertPlayerEvent(11)
constant playerunitevent EVENT_PLAYER_UNIT_ATTACKED = ConvertPlayerUnitEvent(18)
constant playerunitevent EVENT_PLAYER_UNIT_CHANGE_OWNER = ConvertPlayerUnitEvent(270)
constant playerunitevent EVENT_PLAYER_UNIT_CONSTRUCT_CANCEL = ConvertPlayerUnitEvent(27)
constant playerunitevent EVENT_PLAYER_UNIT_CONSTRUCT_FINISH = ConvertPlayerUnitEvent(28)
constant playerunitevent EVENT_PLAYER_UNIT_CONSTRUCT_START = ConvertPlayerUnitEvent(26)
constant playerunitevent EVENT_PLAYER_UNIT_DEATH = ConvertPlayerUnitEvent(20)
constant playerunitevent EVENT_PLAYER_UNIT_DECAY = ConvertPlayerUnitEvent(21)
constant playerunitevent EVENT_PLAYER_UNIT_DESELECTED = ConvertPlayerUnitEvent(25)
constant playerunitevent EVENT_PLAYER_UNIT_DETECTED = ConvertPlayerUnitEvent(22)
constant playerunitevent EVENT_PLAYER_UNIT_DROP_ITEM = ConvertPlayerUnitEvent(48)
constant playerunitevent EVENT_PLAYER_UNIT_HIDDEN = ConvertPlayerUnitEvent(23)
constant playerunitevent EVENT_PLAYER_UNIT_ISSUED_ORDER = ConvertPlayerUnitEvent(38)
constant playerunitevent EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER = ConvertPlayerUnitEvent(39)
constant playerunitevent EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER = ConvertPlayerUnitEvent(40)
constant playerunitevent EVENT_PLAYER_UNIT_ISSUED_UNIT_ORDER = ConvertPlayerUnitEvent(40)
constant playerunitevent EVENT_PLAYER_UNIT_LOADED = ConvertPlayerUnitEvent(51)
constant playerunitevent EVENT_PLAYER_UNIT_PAWN_ITEM = ConvertPlayerUnitEvent(277)
constant playerunitevent EVENT_PLAYER_UNIT_PICKUP_ITEM = ConvertPlayerUnitEvent(49)
constant playerunitevent EVENT_PLAYER_UNIT_RESCUED = ConvertPlayerUnitEvent(19)
constant playerunitevent EVENT_PLAYER_UNIT_RESEARCH_CANCEL = ConvertPlayerUnitEvent(36)
constant playerunitevent EVENT_PLAYER_UNIT_RESEARCH_FINISH = ConvertPlayerUnitEvent(37)
constant playerunitevent EVENT_PLAYER_UNIT_RESEARCH_START = ConvertPlayerUnitEvent(35)
constant playerunitevent EVENT_PLAYER_UNIT_SELECTED = ConvertPlayerUnitEvent(24)
constant playerunitevent EVENT_PLAYER_UNIT_SELL = ConvertPlayerUnitEvent(269)
constant playerunitevent EVENT_PLAYER_UNIT_SELL_ITEM = ConvertPlayerUnitEvent(271)
constant playerunitevent EVENT_PLAYER_UNIT_SPELL_CAST = ConvertPlayerUnitEvent(273)
constant playerunitevent EVENT_PLAYER_UNIT_SPELL_CHANNEL = ConvertPlayerUnitEvent(272)
constant playerunitevent EVENT_PLAYER_UNIT_SPELL_EFFECT = ConvertPlayerUnitEvent(274)
constant playerunitevent EVENT_PLAYER_UNIT_SPELL_ENDCAST = ConvertPlayerUnitEvent(276)
constant playerunitevent EVENT_PLAYER_UNIT_SPELL_FINISH = ConvertPlayerUnitEvent(275)
constant playerunitevent EVENT_PLAYER_UNIT_SUMMON = ConvertPlayerUnitEvent(47)
constant playerunitevent EVENT_PLAYER_UNIT_TRAIN_CANCEL = ConvertPlayerUnitEvent(33)
constant playerunitevent EVENT_PLAYER_UNIT_TRAIN_FINISH = ConvertPlayerUnitEvent(34)
constant playerunitevent EVENT_PLAYER_UNIT_TRAIN_START = ConvertPlayerUnitEvent(32)
constant playerunitevent EVENT_PLAYER_UNIT_UPGRADE_CANCEL = ConvertPlayerUnitEvent(30)
constant playerunitevent EVENT_PLAYER_UNIT_UPGRADE_FINISH = ConvertPlayerUnitEvent(31)
constant playerunitevent EVENT_PLAYER_UNIT_UPGRADE_START = ConvertPlayerUnitEvent(29)
constant playerunitevent EVENT_PLAYER_UNIT_USE_ITEM = ConvertPlayerUnitEvent(50)
constant playerevent EVENT_PLAYER_VICTORY = ConvertPlayerEvent(14)
constant unitevent EVENT_UNIT_ACQUIRED_TARGET = ConvertUnitEvent(60)
constant unitevent EVENT_UNIT_ATTACKED = ConvertUnitEvent(62)
constant unitevent EVENT_UNIT_CHANGE_OWNER = ConvertUnitEvent(287)
constant unitevent EVENT_UNIT_CONSTRUCT_CANCEL = ConvertUnitEvent(64)
constant unitevent EVENT_UNIT_CONSTRUCT_FINISH = ConvertUnitEvent(65)
constant unitevent EVENT_UNIT_DAMAGED = ConvertUnitEvent(52)
constant unitevent EVENT_UNIT_DEATH = ConvertUnitEvent(53)
constant unitevent EVENT_UNIT_DECAY = ConvertUnitEvent(54)
constant unitevent EVENT_UNIT_DESELECTED = ConvertUnitEvent(58)
constant unitevent EVENT_UNIT_DETECTED = ConvertUnitEvent(55)
constant unitevent EVENT_UNIT_DROP_ITEM = ConvertUnitEvent(85)
constant unitevent EVENT_UNIT_HERO_LEVEL = ConvertUnitEvent(78)
constant unitevent EVENT_UNIT_HERO_REVIVABLE = ConvertUnitEvent(80)
constant unitevent EVENT_UNIT_HERO_REVIVE_CANCEL = ConvertUnitEvent(82)
constant unitevent EVENT_UNIT_HERO_REVIVE_FINISH = ConvertUnitEvent(83)
constant unitevent EVENT_UNIT_HERO_REVIVE_START = ConvertUnitEvent(81)
constant unitevent EVENT_UNIT_HERO_SKILL = ConvertUnitEvent(79)
constant unitevent EVENT_UNIT_HIDDEN = ConvertUnitEvent(56)
constant unitevent EVENT_UNIT_ISSUED_ORDER = ConvertUnitEvent(75)
constant unitevent EVENT_UNIT_ISSUED_POINT_ORDER = ConvertUnitEvent(76)
constant unitevent EVENT_UNIT_ISSUED_TARGET_ORDER = ConvertUnitEvent(77)
constant unitevent EVENT_UNIT_LOADED = ConvertUnitEvent(88)
constant unitevent EVENT_UNIT_PAWN_ITEM = ConvertUnitEvent(294)
constant unitevent EVENT_UNIT_PICKUP_ITEM = ConvertUnitEvent(86)
constant unitevent EVENT_UNIT_RESCUED = ConvertUnitEvent(63)
constant unitevent EVENT_UNIT_RESEARCH_CANCEL = ConvertUnitEvent(73)
constant unitevent EVENT_UNIT_RESEARCH_FINISH = ConvertUnitEvent(74)
constant unitevent EVENT_UNIT_RESEARCH_START = ConvertUnitEvent(72)
constant unitevent EVENT_UNIT_SELECTED = ConvertUnitEvent(57)
constant unitevent EVENT_UNIT_SELL = ConvertUnitEvent(286)
constant unitevent EVENT_UNIT_SELL_ITEM = ConvertUnitEvent(288)
constant unitevent EVENT_UNIT_SPELL_CAST = ConvertUnitEvent(290)
constant unitevent EVENT_UNIT_SPELL_CHANNEL = ConvertUnitEvent(289)
constant unitevent EVENT_UNIT_SPELL_EFFECT = ConvertUnitEvent(291)
constant unitevent EVENT_UNIT_SPELL_ENDCAST = ConvertUnitEvent(293)
constant unitevent EVENT_UNIT_SPELL_FINISH = ConvertUnitEvent(292)
constant unitevent EVENT_UNIT_STATE_LIMIT = ConvertUnitEvent(59)
constant unitevent EVENT_UNIT_SUMMON = ConvertUnitEvent(84)
constant unitevent EVENT_UNIT_TARGET_IN_RANGE = ConvertUnitEvent(61)
constant unitevent EVENT_UNIT_TRAIN_CANCEL = ConvertUnitEvent(70)
constant unitevent EVENT_UNIT_TRAIN_FINISH = ConvertUnitEvent(71)
constant unitevent EVENT_UNIT_TRAIN_START = ConvertUnitEvent(69)
constant unitevent EVENT_UNIT_UPGRADE_CANCEL = ConvertUnitEvent(67)
constant unitevent EVENT_UNIT_UPGRADE_FINISH = ConvertUnitEvent(68)
constant unitevent EVENT_UNIT_UPGRADE_START = ConvertUnitEvent(66)
constant unitevent EVENT_UNIT_USE_ITEM = ConvertUnitEvent(87)
constant widgetevent EVENT_WIDGET_DEATH = ConvertWidgetEvent(89)
constant boolean FALSE = false
constant fogstate FOG_OF_WAR_FOGGED = ConvertFogState(2)
constant fogstate FOG_OF_WAR_MASKED = ConvertFogState(1)
constant fogstate FOG_OF_WAR_VISIBLE = ConvertFogState(4)
constant igamestate GAME_STATE_DISCONNECTED = ConvertIGameState(1)
constant igamestate GAME_STATE_DIVINE_INTERVENTION = ConvertIGameState(0)
constant fgamestate GAME_STATE_TIME_OF_DAY = ConvertFGameState(2)
constant gametype GAME_TYPE_BLIZ = ConvertGameType(8)
constant gametype GAME_TYPE_FFA = ConvertGameType(2)
constant gametype GAME_TYPE_FOUR_TEAM_PLAY = ConvertGameType(128)
constant gametype GAME_TYPE_MELEE = ConvertGameType(1)
constant gametype GAME_TYPE_ONE_ON_ONE = ConvertGameType(16)
constant gametype GAME_TYPE_THREE_TEAM_PLAY = ConvertGameType(64)
constant gametype GAME_TYPE_TWO_TEAM_PLAY = ConvertGameType(32)
constant gametype GAME_TYPE_USE_MAP_SETTINGS = ConvertGameType(4)
constant limitop GREATER_THAN = ConvertLimitOp(4)
constant limitop GREATER_THAN_OR_EQUAL = ConvertLimitOp(3)
constant itemtype ITEM_TYPE_ANY = ConvertItemType(8)
constant itemtype ITEM_TYPE_ARTIFACT = ConvertItemType(3)
constant itemtype ITEM_TYPE_CAMPAIGN = ConvertItemType(5)
constant itemtype ITEM_TYPE_CHARGED = ConvertItemType(1)
constant itemtype ITEM_TYPE_MISCELLANEOUS = ConvertItemType(6)
constant itemtype ITEM_TYPE_PERMANENT = ConvertItemType(0)
constant itemtype ITEM_TYPE_POWERUP = ConvertItemType(2)
constant itemtype ITEM_TYPE_PURCHASABLE = ConvertItemType(4)
constant itemtype ITEM_TYPE_TOME = ConvertItemType(2)
constant itemtype ITEM_TYPE_UNKNOWN = ConvertItemType(7)
constant integer JASS_MAX_ARRAY_SIZE = 8192
constant limitop LESS_THAN = ConvertLimitOp(0)
constant limitop LESS_THAN_OR_EQUAL = ConvertLimitOp(1)
constant mapflag MAP_ALLIANCE_CHANGES_HIDDEN = ConvertMapFlag(2048)
constant mapflag MAP_CHEATS = ConvertMapFlag(4096)
constant mapflag MAP_CHEATS_HIDDEN = ConvertMapFlag(8192)
constant mapcontrol MAP_CONTROL_COMPUTER = ConvertMapControl(1)
constant mapcontrol MAP_CONTROL_CREEP = ConvertMapControl(4)
constant mapcontrol MAP_CONTROL_NEUTRAL = ConvertMapControl(3)
constant mapcontrol MAP_CONTROL_NONE = ConvertMapControl(5)
constant mapcontrol MAP_CONTROL_RESCUABLE = ConvertMapControl(2)
constant mapcontrol MAP_CONTROL_USER = ConvertMapControl(0)
constant mapdensity MAP_DENSITY_HEAVY = ConvertMapDensity(3)
constant mapdensity MAP_DENSITY_LIGHT = ConvertMapDensity(1)
constant mapdensity MAP_DENSITY_MEDIUM = ConvertMapDensity(2)
constant mapdensity MAP_DENSITY_NONE = ConvertMapDensity(0)
constant gamedifficulty MAP_DIFFICULTY_EASY = ConvertGameDifficulty(0)
constant gamedifficulty MAP_DIFFICULTY_HARD = ConvertGameDifficulty(2)
constant gamedifficulty MAP_DIFFICULTY_INSANE = ConvertGameDifficulty(3)
constant gamedifficulty MAP_DIFFICULTY_NORMAL = ConvertGameDifficulty(1)
constant mapflag MAP_FIXED_COLORS = ConvertMapFlag(128)
constant mapflag MAP_FOG_ALWAYS_VISIBLE = ConvertMapFlag(4)
constant mapflag MAP_FOG_HIDE_TERRAIN = ConvertMapFlag(1)
constant mapflag MAP_FOG_MAP_EXPLORED = ConvertMapFlag(2)
constant mapflag MAP_LOCK_ALLIANCE_CHANGES = ConvertMapFlag(1024)
constant mapflag MAP_LOCK_RANDOM_SEED = ConvertMapFlag(32768)
constant mapflag MAP_LOCK_RESOURCE_TRADING = ConvertMapFlag(256)
constant mapflag MAP_LOCK_SPEED = ConvertMapFlag(16384)
constant startlocprio MAP_LOC_PRIO_HIGH = ConvertStartLocPrio(1)
constant startlocprio MAP_LOC_PRIO_LOW = ConvertStartLocPrio(0)
constant startlocprio MAP_LOC_PRIO_NOT = ConvertStartLocPrio(2)
constant mapflag MAP_OBSERVERS = ConvertMapFlag(16)
constant mapflag MAP_OBSERVERS_ON_DEATH = ConvertMapFlag(32)
constant placement MAP_PLACEMENT_FIXED = ConvertPlacement(1)
constant placement MAP_PLACEMENT_RANDOM = ConvertPlacement(0)
constant placement MAP_PLACEMENT_TEAMS_TOGETHER = ConvertPlacement(3)
constant placement MAP_PLACEMENT_USE_MAP_SETTINGS = ConvertPlacement(2)
constant mapflag MAP_RANDOM_HERO = ConvertMapFlag(131072)
constant mapflag MAP_RANDOM_RACES = ConvertMapFlag(262144)
constant mapflag MAP_RELOADED = ConvertMapFlag(524288)
constant mapflag MAP_RESOURCE_TRADING_ALLIES_ONLY = ConvertMapFlag(512)
constant mapflag MAP_SHARED_ADVANCED_CONTROL = ConvertMapFlag(65536)
constant gamespeed MAP_SPEED_FAST = ConvertGameSpeed(3)
constant gamespeed MAP_SPEED_FASTEST = ConvertGameSpeed(4)
constant gamespeed MAP_SPEED_NORMAL = ConvertGameSpeed(2)
constant gamespeed MAP_SPEED_SLOW = ConvertGameSpeed(1)
constant gamespeed MAP_SPEED_SLOWEST = ConvertGameSpeed(0)
constant mapflag MAP_USE_HANDICAPS = ConvertMapFlag(8)
constant limitop NOT_EQUAL = ConvertLimitOp(5)
constant pathingtype PATHING_TYPE_AMPHIBIOUSPATHING = ConvertPathingType(7)
constant pathingtype PATHING_TYPE_ANY = ConvertPathingType(0)
constant pathingtype PATHING_TYPE_BLIGHTPATHING = ConvertPathingType(5)
constant pathingtype PATHING_TYPE_BUILDABILITY = ConvertPathingType(3)
constant pathingtype PATHING_TYPE_FLOATABILITY = ConvertPathingType(6)
constant pathingtype PATHING_TYPE_FLYABILITY = ConvertPathingType(2)
constant pathingtype PATHING_TYPE_PEONHARVESTPATHING = ConvertPathingType(4)
constant pathingtype PATHING_TYPE_WALKABILITY = ConvertPathingType(1)
constant playercolor PLAYER_COLOR_AQUA = ConvertPlayerColor(10)
constant playercolor PLAYER_COLOR_BLUE = ConvertPlayerColor(1)
constant playercolor PLAYER_COLOR_BROWN = ConvertPlayerColor(11)
constant playercolor PLAYER_COLOR_CYAN = ConvertPlayerColor(2)
constant playercolor PLAYER_COLOR_GREEN = ConvertPlayerColor(6)
constant playercolor PLAYER_COLOR_LIGHT_BLUE = ConvertPlayerColor(9)
constant playercolor PLAYER_COLOR_LIGHT_GRAY = ConvertPlayerColor(8)
constant playercolor PLAYER_COLOR_ORANGE = ConvertPlayerColor(5)
constant playercolor PLAYER_COLOR_PINK = ConvertPlayerColor(7)
constant playercolor PLAYER_COLOR_PURPLE = ConvertPlayerColor(3)
constant playercolor PLAYER_COLOR_RED = ConvertPlayerColor(0)
constant playercolor PLAYER_COLOR_YELLOW = ConvertPlayerColor(4)
constant playergameresult PLAYER_GAME_RESULT_DEFEAT = ConvertPlayerGameResult(1)
constant playergameresult PLAYER_GAME_RESULT_NEUTRAL = ConvertPlayerGameResult(3)
constant playergameresult PLAYER_GAME_RESULT_TIE = ConvertPlayerGameResult(2)
constant playergameresult PLAYER_GAME_RESULT_VICTORY = ConvertPlayerGameResult(0)
constant integer PLAYER_NEUTRAL_AGGRESSIVE = 12
constant integer PLAYER_NEUTRAL_PASSIVE = 15
constant playerscore PLAYER_SCORE_FOOD_MAXPROD = ConvertPlayerScore(5)
constant playerscore PLAYER_SCORE_FOOD_MAXUSED = ConvertPlayerScore(6)
constant playerscore PLAYER_SCORE_GOLD_GIVEN = ConvertPlayerScore(14)
constant playerscore PLAYER_SCORE_GOLD_LOST_TAX = ConvertPlayerScore(13)
constant playerscore PLAYER_SCORE_GOLD_LOST_UPKEEP = ConvertPlayerScore(12)
constant playerscore PLAYER_SCORE_GOLD_MINED_TOTAL = ConvertPlayerScore(10)
constant playerscore PLAYER_SCORE_GOLD_MINED_UPKEEP = ConvertPlayerScore(11)
constant playerscore PLAYER_SCORE_GOLD_RECEIVED = ConvertPlayerScore(15)
constant playerscore PLAYER_SCORE_HEROES_KILLED = ConvertPlayerScore(7)
constant playerscore PLAYER_SCORE_HERO_TOTAL = ConvertPlayerScore(22)
constant playerscore PLAYER_SCORE_ITEMS_GAINED = ConvertPlayerScore(8)
constant playerscore PLAYER_SCORE_LUMBER_GIVEN = ConvertPlayerScore(19)
constant playerscore PLAYER_SCORE_LUMBER_LOST_TAX = ConvertPlayerScore(18)
constant playerscore PLAYER_SCORE_LUMBER_LOST_UPKEEP = ConvertPlayerScore(17)
constant playerscore PLAYER_SCORE_LUMBER_RECEIVED = ConvertPlayerScore(20)
constant playerscore PLAYER_SCORE_LUMBER_TOTAL = ConvertPlayerScore(16)
constant playerscore PLAYER_SCORE_MERCS_HIRED = ConvertPlayerScore(9)
constant playerscore PLAYER_SCORE_RESOURCE_TOTAL = ConvertPlayerScore(23)
constant playerscore PLAYER_SCORE_STRUCT_BUILT = ConvertPlayerScore(2)
constant playerscore PLAYER_SCORE_STRUCT_RAZED = ConvertPlayerScore(3)
constant playerscore PLAYER_SCORE_TECH_PERCENT = ConvertPlayerScore(4)
constant playerscore PLAYER_SCORE_TOTAL = ConvertPlayerScore(24)
constant playerscore PLAYER_SCORE_UNITS_KILLED = ConvertPlayerScore(1)
constant playerscore PLAYER_SCORE_UNITS_TRAINED = ConvertPlayerScore(0)
constant playerscore PLAYER_SCORE_UNIT_TOTAL = ConvertPlayerScore(21)
constant playerslotstate PLAYER_SLOT_STATE_EMPTY = ConvertPlayerSlotState(0)
constant playerslotstate PLAYER_SLOT_STATE_LEFT = ConvertPlayerSlotState(2)
constant playerslotstate PLAYER_SLOT_STATE_PLAYING = ConvertPlayerSlotState(1)
constant playerstate PLAYER_STATE_ALLIED_VICTORY = ConvertPlayerState(8)
constant playerstate PLAYER_STATE_FOOD_CAP_CEILING = ConvertPlayerState(6)
constant playerstate PLAYER_STATE_GAME_RESULT = ConvertPlayerState(0)
constant playerstate PLAYER_STATE_GIVES_BOUNTY = ConvertPlayerState(7)
constant playerstate PLAYER_STATE_GOLD_GATHERED = ConvertPlayerState(15)
constant playerstate PLAYER_STATE_GOLD_UPKEEP_RATE = ConvertPlayerState(13)
constant playerstate PLAYER_STATE_LUMBER_GATHERED = ConvertPlayerState(16)
constant playerstate PLAYER_STATE_LUMBER_UPKEEP_RATE = ConvertPlayerState(14)
constant playerstate PLAYER_STATE_NO_CREEP_SLEEP = ConvertPlayerState(25)
constant playerstate PLAYER_STATE_OBSERVER = ConvertPlayerState(11)
constant playerstate PLAYER_STATE_OBSERVER_ON_DEATH = ConvertPlayerState(10)
constant playerstate PLAYER_STATE_PLACED = ConvertPlayerState(9)
constant playerstate PLAYER_STATE_RESOURCE_FOOD_CAP = ConvertPlayerState(4)
constant playerstate PLAYER_STATE_RESOURCE_FOOD_USED = ConvertPlayerState(5)
constant playerstate PLAYER_STATE_RESOURCE_GOLD = ConvertPlayerState(1)
constant playerstate PLAYER_STATE_RESOURCE_HERO_TOKENS = ConvertPlayerState(3)
constant playerstate PLAYER_STATE_RESOURCE_LUMBER = ConvertPlayerState(2)
constant playerstate PLAYER_STATE_UNFOLLOWABLE = ConvertPlayerState(12)
constant race RACE_DEMON = ConvertRace(5)
constant race RACE_HUMAN = ConvertRace(1)
constant race RACE_NIGHTELF = ConvertRace(4)
constant race RACE_ORC = ConvertRace(2)
constant race RACE_OTHER = ConvertRace(7)
constant racepreference RACE_PREF_DEMON = ConvertRacePref(16)
constant racepreference RACE_PREF_HUMAN = ConvertRacePref(1)
constant racepreference RACE_PREF_NIGHTELF = ConvertRacePref(4)
constant racepreference RACE_PREF_ORC = ConvertRacePref(2)
constant racepreference RACE_PREF_RANDOM = ConvertRacePref(32)
constant racepreference RACE_PREF_UNDEAD = ConvertRacePref(8)
constant racepreference RACE_PREF_USER_SELECTABLE = ConvertRacePref(64)
constant race RACE_UNDEAD = ConvertRace(3)
constant raritycontrol RARITY_FREQUENT = ConvertRarityControl(0)
constant raritycontrol RARITY_RARE = ConvertRarityControl(1)
constant soundtype SOUND_TYPE_EFFECT = ConvertSoundType(0)
constant soundtype SOUND_TYPE_EFFECT_LOOPED = ConvertSoundType(1)
constant volumegroup SOUND_VOLUMEGROUP_AMBIENTSOUNDS = ConvertVolumeGroup(6)
constant volumegroup SOUND_VOLUMEGROUP_COMBAT = ConvertVolumeGroup(2)
constant volumegroup SOUND_VOLUMEGROUP_FIRE = ConvertVolumeGroup(7)
constant volumegroup SOUND_VOLUMEGROUP_MUSIC = ConvertVolumeGroup(5)
constant volumegroup SOUND_VOLUMEGROUP_SPELLS = ConvertVolumeGroup(3)
constant volumegroup SOUND_VOLUMEGROUP_UI = ConvertVolumeGroup(4)
constant volumegroup SOUND_VOLUMEGROUP_UNITMOVEMENT = ConvertVolumeGroup(0)
constant volumegroup SOUND_VOLUMEGROUP_UNITSOUNDS = ConvertVolumeGroup(1)
constant texmapflags TEXMAP_FLAG_NONE = ConvertTexMapFlags(0)
constant texmapflags TEXMAP_FLAG_WRAP_U = ConvertTexMapFlags(1)
constant texmapflags TEXMAP_FLAG_WRAP_UV = ConvertTexMapFlags(3)
constant texmapflags TEXMAP_FLAG_WRAP_V = ConvertTexMapFlags(2)
constant boolean TRUE = true
constant unitstate UNIT_STATE_LIFE = ConvertUnitState(0)
constant unitstate UNIT_STATE_MANA = ConvertUnitState(2)
constant unitstate UNIT_STATE_MAX_LIFE = ConvertUnitState(1)
constant unitstate UNIT_STATE_MAX_MANA = ConvertUnitState(3)
constant unittype UNIT_TYPE_ANCIENT = ConvertUnitType(19)
constant unittype UNIT_TYPE_ATTACKS_FLYING = ConvertUnitType(5)
constant unittype UNIT_TYPE_ATTACKS_GROUND = ConvertUnitType(6)
constant unittype UNIT_TYPE_DEAD = ConvertUnitType(1)
constant unittype UNIT_TYPE_ETHEREAL = ConvertUnitType(25)
constant unittype UNIT_TYPE_FLYING = ConvertUnitType(3)
constant unittype UNIT_TYPE_GIANT = ConvertUnitType(9)
constant unittype UNIT_TYPE_GROUND = ConvertUnitType(4)
constant unittype UNIT_TYPE_HERO = ConvertUnitType(0)
constant unittype UNIT_TYPE_MAGIC_IMMUNE = ConvertUnitType(26)
constant unittype UNIT_TYPE_MECHANICAL = ConvertUnitType(15)
constant unittype UNIT_TYPE_MELEE_ATTACKER = ConvertUnitType(7)
constant unittype UNIT_TYPE_PEON = ConvertUnitType(16)
constant unittype UNIT_TYPE_PLAGUED = ConvertUnitType(12)
constant unittype UNIT_TYPE_POISONED = ConvertUnitType(21)
constant unittype UNIT_TYPE_POLYMORPHED = ConvertUnitType(22)
constant unittype UNIT_TYPE_RANGED_ATTACKER = ConvertUnitType(8)
constant unittype UNIT_TYPE_RESISTANT = ConvertUnitType(24)
constant unittype UNIT_TYPE_SAPPER = ConvertUnitType(17)
constant unittype UNIT_TYPE_SLEEPING = ConvertUnitType(23)
constant unittype UNIT_TYPE_SNARED = ConvertUnitType(13)
constant unittype UNIT_TYPE_STRUCTURE = ConvertUnitType(2)
constant unittype UNIT_TYPE_STUNNED = ConvertUnitType(11)
constant unittype UNIT_TYPE_SUMMONED = ConvertUnitType(10)
constant unittype UNIT_TYPE_TAUREN = ConvertUnitType(20)
constant unittype UNIT_TYPE_TOWNHALL = ConvertUnitType(18)
constant unittype UNIT_TYPE_UNDEAD = ConvertUnitType(14)
constant version VERSION_FROZEN_THRONE = ConvertVersion(1)
constant version VERSION_REIGN_OF_CHAOS = ConvertVersion(0)
constant weapontype WEAPON_TYPE_AXE_MEDIUM_CHOP = ConvertWeaponType(22)
constant weapontype WEAPON_TYPE_CLAW_HEAVY_SLICE = ConvertWeaponType(21)
constant weapontype WEAPON_TYPE_CLAW_LIGHT_SLICE = ConvertWeaponType(19)
constant weapontype WEAPON_TYPE_CLAW_MEDIUM_SLICE = ConvertWeaponType(20)
constant weapontype WEAPON_TYPE_METAL_HEAVY_BASH = ConvertWeaponType(8)
constant weapontype WEAPON_TYPE_METAL_HEAVY_CHOP = ConvertWeaponType(3)
constant weapontype WEAPON_TYPE_METAL_HEAVY_SLICE = ConvertWeaponType(6)
constant weapontype WEAPON_TYPE_METAL_HEAVY_STAB = ConvertWeaponType(10)
constant weapontype WEAPON_TYPE_METAL_LIGHT_CHOP = ConvertWeaponType(1)
constant weapontype WEAPON_TYPE_METAL_LIGHT_SLICE = ConvertWeaponType(4)
constant weapontype WEAPON_TYPE_METAL_MEDIUM_BASH = ConvertWeaponType(7)
constant weapontype WEAPON_TYPE_METAL_MEDIUM_CHOP = ConvertWeaponType(2)
constant weapontype WEAPON_TYPE_METAL_MEDIUM_SLICE = ConvertWeaponType(5)
constant weapontype WEAPON_TYPE_METAL_MEDIUM_STAB = ConvertWeaponType(9)
constant weapontype WEAPON_TYPE_ROCK_HEAVY_BASH = ConvertWeaponType(23)
constant weapontype WEAPON_TYPE_WHOKNOWS = ConvertWeaponType(0)
constant weapontype WEAPON_TYPE_WOOD_HEAVY_BASH = ConvertWeaponType(16)
constant weapontype WEAPON_TYPE_WOOD_HEAVY_SLICE = ConvertWeaponType(13)
constant weapontype WEAPON_TYPE_WOOD_LIGHT_BASH = ConvertWeaponType(14)
constant weapontype WEAPON_TYPE_WOOD_LIGHT_SLICE = ConvertWeaponType(11)
constant weapontype WEAPON_TYPE_WOOD_LIGHT_STAB = ConvertWeaponType(17)
constant weapontype WEAPON_TYPE_WOOD_MEDIUM_BASH = ConvertWeaponType(15)
constant weapontype WEAPON_TYPE_WOOD_MEDIUM_SLICE = ConvertWeaponType(12)
constant weapontype WEAPON_TYPE_WOOD_MEDIUM_STAB = ConvertWeaponType(18)
endglobals
