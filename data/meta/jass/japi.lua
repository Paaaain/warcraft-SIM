---@meta jass.japi

---@class jass.japi
local japi = {}

--- * AddJreEnv
---@param  arg1 string -- *
---@return boolean
function japi.AddJreEnv(arg1) end

--- * BindEffect
---@param  arg1 handle -- *
---@param  arg2 string -- *
---@param  arg3 handle -- *
function japi.BindEffect(arg1, arg2, arg3) end

--- * CommandButtonClick
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.CommandButtonClick(arg1, arg2) end

--- * CreateCommandButton
---@return integer
function japi.CreateCommandButton() end

--- * CreateDoodad
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
---@param  arg5 real -- *
---@param  arg6 real -- *
---@param  arg7 real -- *
---@return integer
function japi.CreateDoodad(arg1, arg2, arg3, arg4, arg5, arg6, arg7) end

--- * CreateFrame
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return integer
function japi.CreateFrame(arg1, arg2, arg3) end

--- * CreateFrameByTagName
---@param  arg1 string -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 string -- *
---@param  arg5 integer -- *
---@return integer
function japi.CreateFrameByTagName(arg1, arg2, arg3, arg4, arg5) end

--- * CreateSimpleFrame
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return integer
function japi.CreateSimpleFrame(arg1, arg2, arg3) end

--- * DestroyCommandButton
---@param  arg1 integer -- *
function japi.DestroyCommandButton(arg1) end

--- * DestroyFrame
---@param  arg1 integer -- *
function japi.DestroyFrame(arg1) end

--- * DestroySimpleFrame
---@param  arg1 integer -- *
function japi.DestroySimpleFrame(arg1) end

--- * DisableItemPreselectUi
function japi.DisableItemPreselectUi() end

--- * DumpAllString
---@param  arg1 string -- *
function japi.DumpAllString(arg1) end

--- * EXBlendButtonIcon
---@param  arg1 string -- *
---@param  arg2 string -- *
---@param  arg3 string -- *
---@return boolean
function japi.EXBlendButtonIcon(arg1, arg2, arg3) end

--- * EXBlpRect
---@param  arg1 string -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
---@return boolean
function japi.EXBlpRect(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * EXBlpSector
---@param  arg1 string -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
---@param  arg7 integer -- *
---@return boolean
function japi.EXBlpSector(arg1, arg2, arg3, arg4, arg5, arg6, arg7) end

--- * EXDclareButtonIcon
---@param  arg1 string -- *
function japi.EXDclareButtonIcon(arg1) end

--- * EXDisplayChat
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
function japi.EXDisplayChat(arg1, arg2, arg3) end

--- * EXEffectMatReset
---@param  arg1 handle -- *
function japi.EXEffectMatReset(arg1) end

--- * EXEffectMatRotateX
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXEffectMatRotateX(arg1, arg2) end

--- * EXEffectMatRotateY
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXEffectMatRotateY(arg1, arg2) end

--- * EXEffectMatRotateZ
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXEffectMatRotateZ(arg1, arg2) end

--- * EXEffectMatScale
---@param  arg1 handle -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.EXEffectMatScale(arg1, arg2, arg3, arg4) end

--- * EXExecuteScript
---@param  arg1 string -- *
---@return string
function japi.EXExecuteScript(arg1) end

--- * EXGetAbilityDataInteger
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return integer
function japi.EXGetAbilityDataInteger(arg1, arg2, arg3) end

--- * EXGetAbilityDataReal
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return real
function japi.EXGetAbilityDataReal(arg1, arg2, arg3) end

--- * EXGetAbilityDataString
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return string
function japi.EXGetAbilityDataString(arg1, arg2, arg3) end

--- * EXGetAbilityId
---@param  arg1 handle -- *
---@return integer
function japi.EXGetAbilityId(arg1) end

--- * EXGetAbilityState
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return real
function japi.EXGetAbilityState(arg1, arg2) end

--- * EXGetAbilityString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return string
function japi.EXGetAbilityString(arg1, arg2, arg3) end

--- * EXGetBuffDataString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return string
function japi.EXGetBuffDataString(arg1, arg2) end

--- * EXGetEffectColor
---@param  arg1 handle -- *
---@return integer
function japi.EXGetEffectColor(arg1) end

--- * EXGetEffectSize
---@param  arg1 handle -- *
---@return real
function japi.EXGetEffectSize(arg1) end

--- * EXGetEffectX
---@param  arg1 handle -- *
---@return real
function japi.EXGetEffectX(arg1) end

--- * EXGetEffectY
---@param  arg1 handle -- *
---@return real
function japi.EXGetEffectY(arg1) end

--- * EXGetEffectZ
---@param  arg1 handle -- *
---@return real
function japi.EXGetEffectZ(arg1) end

--- * EXGetEventDamageData
---@param  arg1 integer -- *
---@return integer
function japi.EXGetEventDamageData(arg1) end

--- * EXGetItemDataString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return string
function japi.EXGetItemDataString(arg1, arg2) end

--- * EXGetItemSize
---@param  arg1 integer -- *
---@return real
function japi.EXGetItemSize(arg1) end

--- * EXGetUnitAbility
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return handle
function japi.EXGetUnitAbility(arg1, arg2) end

--- * EXGetUnitAbilityByIndex
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return handle
function japi.EXGetUnitAbilityByIndex(arg1, arg2) end

--- * EXGetUnitAbilityLevel
---@param  arg1 handle -- *
---@return integer
function japi.EXGetUnitAbilityLevel(arg1) end

--- * EXGetUnitArrayString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return string
function japi.EXGetUnitArrayString(arg1, arg2, arg3) end

--- * EXGetUnitAttack1TargetType
---@param  arg1 handle -- *
---@return integer
function japi.EXGetUnitAttack1TargetType(arg1) end

--- * EXGetUnitAttack2TargetType
---@param  arg1 handle -- *
---@return integer
function japi.EXGetUnitAttack2TargetType(arg1) end

--- * EXGetUnitInteger
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.EXGetUnitInteger(arg1, arg2) end

--- * EXGetUnitReal
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return real
function japi.EXGetUnitReal(arg1, arg2) end

--- * EXGetUnitString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return string
function japi.EXGetUnitString(arg1, arg2) end

--- * EXItemMatReset
---@param  arg1 integer -- *
function japi.EXItemMatReset(arg1) end

--- * EXItemMatRotateX
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.EXItemMatRotateX(arg1, arg2) end

--- * EXItemMatRotateY
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.EXItemMatRotateY(arg1, arg2) end

--- * EXItemMatRotateZ
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.EXItemMatRotateZ(arg1, arg2) end

--- * EXItemMatScale
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.EXItemMatScale(arg1, arg2, arg3, arg4) end

--- * EXPauseUnit
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.EXPauseUnit(arg1, arg2) end

--- * EXPlayEffectAnimation
---@param  arg1 handle -- *
---@param  arg2 string -- *
---@param  arg3 string -- *
---@return integer
function japi.EXPlayEffectAnimation(arg1, arg2, arg3) end

--- * EXPolygon
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 handle -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
---@return boolean
function japi.EXPolygon(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * EXSetAbilityAEmeDataA
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return boolean
function japi.EXSetAbilityAEmeDataA(arg1, arg2) end

--- * EXSetAbilityDataInteger
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@return boolean
function japi.EXSetAbilityDataInteger(arg1, arg2, arg3, arg4) end

--- * EXSetAbilityDataReal
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 real -- *
---@return boolean
function japi.EXSetAbilityDataReal(arg1, arg2, arg3, arg4) end

--- * EXSetAbilityDataString
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 string -- *
---@return boolean
function japi.EXSetAbilityDataString(arg1, arg2, arg3, arg4) end

--- * EXSetAbilityState
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.EXSetAbilityState(arg1, arg2, arg3) end

--- * EXSetAbilityString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 string -- *
---@return boolean
function japi.EXSetAbilityString(arg1, arg2, arg3, arg4) end

--- * EXSetBuffDataString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
---@return boolean
function japi.EXSetBuffDataString(arg1, arg2, arg3) end

--- * EXSetEffectAnimation
---@param  arg1 handle -- *
---@param  arg2 integer -- *
function japi.EXSetEffectAnimation(arg1, arg2) end

--- * EXSetEffectColor
---@param  arg1 handle -- *
---@param  arg2 integer -- *
function japi.EXSetEffectColor(arg1, arg2) end

--- * EXSetEffectFogVisible
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.EXSetEffectFogVisible(arg1, arg2) end

--- * EXSetEffectMaskVisible
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.EXSetEffectMaskVisible(arg1, arg2) end

--- * EXSetEffectSize
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXSetEffectSize(arg1, arg2) end

--- * EXSetEffectSpeed
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXSetEffectSpeed(arg1, arg2) end

--- * EXSetEffectVisible
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.EXSetEffectVisible(arg1, arg2) end

--- * EXSetEffectXY
---@param  arg1 handle -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
function japi.EXSetEffectXY(arg1, arg2, arg3) end

--- * EXSetEffectZ
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXSetEffectZ(arg1, arg2) end

--- * EXSetEventDamage
---@param  arg1 real -- *
---@return boolean
function japi.EXSetEventDamage(arg1) end

--- * EXSetItemColor
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.EXSetItemColor(arg1, arg2) end

--- * EXSetItemDataString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
---@return boolean
function japi.EXSetItemDataString(arg1, arg2, arg3) end

--- * EXSetItemSize
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.EXSetItemSize(arg1, arg2) end

--- * EXSetUnitArrayString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 string -- *
---@return boolean
function japi.EXSetUnitArrayString(arg1, arg2, arg3, arg4) end

--- * EXSetUnitAttack1TargetType
---@param  arg1 handle -- *
---@param  arg2 integer -- *
function japi.EXSetUnitAttack1TargetType(arg1, arg2) end

--- * EXSetUnitAttack2TargetType
---@param  arg1 handle -- *
---@param  arg2 integer -- *
function japi.EXSetUnitAttack2TargetType(arg1, arg2) end

--- * EXSetUnitCollisionType
---@param  arg1 boolean -- *
---@param  arg2 handle -- *
---@param  arg3 integer -- *
function japi.EXSetUnitCollisionType(arg1, arg2, arg3) end

--- * EXSetUnitFacing
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.EXSetUnitFacing(arg1, arg2) end

--- * EXSetUnitInteger
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return boolean
function japi.EXSetUnitInteger(arg1, arg2, arg3) end

--- * EXSetUnitMoveType
---@param  arg1 handle -- *
---@param  arg2 integer -- *
function japi.EXSetUnitMoveType(arg1, arg2) end

--- * EXSetUnitReal
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.EXSetUnitReal(arg1, arg2, arg3) end

--- * EXSetUnitString
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
---@return boolean
function japi.EXSetUnitString(arg1, arg2, arg3) end

--- * FrameAddModel
---@param  arg1 integer -- *
---@return integer
function japi.FrameAddModel(arg1) end

--- * FrameAddModelEffect
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 string -- *
---@return integer
function japi.FrameAddModelEffect(arg1, arg2, arg3) end

--- * FrameCageMouse
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameCageMouse(arg1, arg2) end

--- * FrameClearAllPoints
---@param  arg1 integer -- *
function japi.FrameClearAllPoints(arg1) end

--- * FrameEditBlackBorders
---@param  arg1 real -- *
---@param  arg2 real -- *
function japi.FrameEditBlackBorders(arg1, arg2) end

--- * FrameFindByName
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameFindByName(arg1, arg2) end

--- * FrameGetAlpha
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetAlpha(arg1) end

--- * FrameGetBuffButton
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetBuffButton(arg1) end

--- * FrameGetButtonCooldownModel
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetButtonCooldownModel(arg1) end

--- * FrameGetButtonSimpleFrame
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetButtonSimpleFrame(arg1) end

--- * FrameGetButtonSimpleString
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetButtonSimpleString(arg1) end

--- * FrameGetChatMessage
---@return integer
function japi.FrameGetChatMessage() end

--- * FrameGetChilds
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameGetChilds(arg1, arg2) end

--- * FrameGetCommandBarButton
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameGetCommandBarButton(arg1, arg2) end

--- * FrameGetHeight
---@param  arg1 integer -- *
---@return real
function japi.FrameGetHeight(arg1) end

--- * FrameGetHeroBarButton
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetHeroBarButton(arg1) end

--- * FrameGetHeroHPBar
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetHeroHPBar(arg1) end

--- * FrameGetHeroManaBar
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetHeroManaBar(arg1) end

--- * FrameGetInfoSelectButton
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetInfoSelectButton(arg1) end

--- * FrameGetItemBackground
---@return integer
function japi.FrameGetItemBackground() end

--- * FrameGetItemBackgroundTexture
---@return integer
function japi.FrameGetItemBackgroundTexture() end

--- * FrameGetItemBar
---@return integer
function japi.FrameGetItemBar() end

--- * FrameGetItemBarButton
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetItemBarButton(arg1) end

--- * FrameGetMinimap
---@return integer
function japi.FrameGetMinimap() end

--- * FrameGetMinimapButton
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetMinimapButton(arg1) end

--- * FrameGetModelAnimationCount
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetModelAnimationCount(arg1) end

--- * FrameGetModelAnimationName
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return string
function japi.FrameGetModelAnimationName(arg1, arg2) end

--- * FrameGetModelAnimationTime
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameGetModelAnimationTime(arg1, arg2) end

--- * FrameGetModelSize
---@param  arg1 integer -- *
---@return real
function japi.FrameGetModelSize(arg1) end

--- * FrameGetModelSpeed
---@param  arg1 integer -- *
---@return real
function japi.FrameGetModelSpeed(arg1) end

--- * FrameGetModelX
---@param  arg1 integer -- *
---@return real
function japi.FrameGetModelX(arg1) end

--- * FrameGetModelY
---@param  arg1 integer -- *
---@return real
function japi.FrameGetModelY(arg1) end

--- * FrameGetModelZ
---@param  arg1 integer -- *
---@return real
function japi.FrameGetModelZ(arg1) end

--- * FrameGetMouse
---@return integer
function japi.FrameGetMouse() end

--- * FrameGetMouseBorders
---@return integer
function japi.FrameGetMouseBorders() end

--- * FrameGetName
---@param  arg1 integer -- *
---@return string
function japi.FrameGetName(arg1) end

--- * FrameGetOriginButtonTexture
---@param  arg1 integer -- *
---@return string
function japi.FrameGetOriginButtonTexture(arg1) end

--- * FrameGetParent
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetParent(arg1) end

--- * FrameGetPortrait
---@return integer
function japi.FrameGetPortrait() end

--- * FrameGetSimpleConsole
---@return integer
function japi.FrameGetSimpleConsole() end

--- * FrameGetSimpleConsole2
---@return integer
function japi.FrameGetSimpleConsole2() end

--- * FrameGetSimpleParent
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetSimpleParent(arg1) end

--- * FrameGetText
---@param  arg1 integer -- *
---@return string
function japi.FrameGetText(arg1) end

--- * FrameGetTextColor
---@param  arg1 integer -- *
---@return integer
function japi.FrameGetTextColor(arg1) end

--- * FrameGetTextHeight
---@param  arg1 integer -- *
---@return real
function japi.FrameGetTextHeight(arg1) end

--- * FrameGetTextWidth
---@param  arg1 integer -- *
---@return real
function japi.FrameGetTextWidth(arg1) end

--- * FrameGetTooltip
---@return integer
function japi.FrameGetTooltip() end

--- * FrameGetTopMessage
---@return integer
function japi.FrameGetTopMessage() end

--- * FrameGetType
---@param  arg1 integer -- *
---@return string
function japi.FrameGetType(arg1) end

--- * FrameGetUnitButton
---@return integer
function japi.FrameGetUnitButton() end

--- * FrameGetUnitMessage
---@return integer
function japi.FrameGetUnitMessage() end

--- * FrameGetWidth
---@param  arg1 integer -- *
---@return real
function japi.FrameGetWidth(arg1) end

--- * FrameHideInterface
function japi.FrameHideInterface() end

--- * FrameIsShow
---@param  arg1 integer -- *
---@return boolean
function japi.FrameIsShow(arg1) end

--- * FramePlayAnimation
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 string -- *
---@return integer
function japi.FramePlayAnimation(arg1, arg2, arg3) end

--- * FrameRemoveModelEffect
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameRemoveModelEffect(arg1, arg2) end

--- * FrameSetAbsolutePoint
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.FrameSetAbsolutePoint(arg1, arg2, arg3, arg4) end

--- * FrameSetAllPoints
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetAllPoints(arg1, arg2) end

--- * FrameSetAlpha
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetAlpha(arg1, arg2) end

--- * FrameSetAnimate
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 boolean -- *
function japi.FrameSetAnimate(arg1, arg2, arg3) end

--- * FrameSetAnimateOffset
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetAnimateOffset(arg1, arg2) end

--- * FrameSetAnimationByIndex
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetAnimationByIndex(arg1, arg2) end

--- * FrameSetButtonCooldownModelSize
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetButtonCooldownModelSize(arg1, arg2) end

--- * FrameSetEditFocus
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameSetEditFocus(arg1, arg2) end

--- * FrameSetEnable
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameSetEnable(arg1, arg2) end

--- * FrameSetFocus
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameSetFocus(arg1, arg2) end

--- * FrameSetHeight
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetHeight(arg1, arg2) end

--- * FrameSetIgnoreTrackEvents
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameSetIgnoreTrackEvents(arg1, arg2) end

--- * FrameSetLevel
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetLevel(arg1, arg2) end

--- * FrameSetModel
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
function japi.FrameSetModel(arg1, arg2, arg3, arg4) end

--- * FrameSetModel2
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
function japi.FrameSetModel2(arg1, arg2, arg3) end

--- * FrameSetModelCameraSource
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.FrameSetModelCameraSource(arg1, arg2, arg3, arg4) end

--- * FrameSetModelCameraTarget
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.FrameSetModelCameraTarget(arg1, arg2, arg3, arg4) end

--- * FrameSetModelColor
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetModelColor(arg1, arg2) end

--- * FrameSetModelPariticle2Size
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelPariticle2Size(arg1, arg2) end

--- * FrameSetModelRotateX
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelRotateX(arg1, arg2) end

--- * FrameSetModelRotateY
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelRotateY(arg1, arg2) end

--- * FrameSetModelRotateZ
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelRotateZ(arg1, arg2) end

--- * FrameSetModelScale
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.FrameSetModelScale(arg1, arg2, arg3, arg4) end

--- * FrameSetModelSize
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelSize(arg1, arg2) end

--- * FrameSetModelSpeed
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelSpeed(arg1, arg2) end

--- * FrameSetModelTexture
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
function japi.FrameSetModelTexture(arg1, arg2, arg3) end

--- * FrameSetModelX
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelX(arg1, arg2) end

--- * FrameSetModelXY
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
function japi.FrameSetModelXY(arg1, arg2, arg3) end

--- * FrameSetModelY
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelY(arg1, arg2) end

--- * FrameSetModelZ
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetModelZ(arg1, arg2) end

--- * FrameSetOriginButtonTexture
---@param  arg1 integer -- *
---@param  arg2 string -- *
function japi.FrameSetOriginButtonTexture(arg1, arg2) end

--- * FrameSetParent
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetParent(arg1, arg2) end

--- * FrameSetPoint
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 real -- *
---@param  arg6 real -- *
function japi.FrameSetPoint(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * FrameSetScale
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetScale(arg1, arg2) end

--- * FrameSetSimpleParent
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetSimpleParent(arg1, arg2) end

--- * FrameSetSize
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
function japi.FrameSetSize(arg1, arg2, arg3) end

--- * FrameSetText
---@param  arg1 integer -- *
---@param  arg2 string -- *
function japi.FrameSetText(arg1, arg2) end

--- * FrameSetTextColor
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.FrameSetTextColor(arg1, arg2) end

--- * FrameSetTextFont
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 real -- *
function japi.FrameSetTextFont(arg1, arg2, arg3) end

--- * FrameSetTextFontSpacing
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetTextFontSpacing(arg1, arg2) end

--- * FrameSetTexture
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
function japi.FrameSetTexture(arg1, arg2, arg3) end

--- * FrameSetViewPort
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameSetViewPort(arg1, arg2) end

--- * FrameSetWidth
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.FrameSetWidth(arg1, arg2) end

--- * FrameShow
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.FrameShow(arg1, arg2) end

--- * FrameShowInterface
function japi.FrameShowInterface() end

--- * FrameSimpleBindFrame
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.FrameSimpleBindFrame(arg1, arg2) end

--- * FrameSimpleUnBindFrame
---@param  arg1 integer -- *
---@return integer
function japi.FrameSimpleUnBindFrame(arg1) end

--- * GetCacheModelCount
---@return integer
function japi.GetCacheModelCount() end

--- * GetCacheStringCount
---@return integer
function japi.GetCacheStringCount() end

--- * GetChatState
---@return boolean
function japi.GetChatState() end

--- * GetCurrentFilter
---@return handle
function japi.GetCurrentFilter() end

--- * GetDoodadAddress
---@param  arg1 integer -- *
---@return integer
function japi.GetDoodadAddress(arg1) end

--- * GetDoodadAnimationCount
---@param  arg1 integer -- *
---@return integer
function japi.GetDoodadAnimationCount(arg1) end

--- * GetDoodadAnimationTime
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return integer
function japi.GetDoodadAnimationTime(arg1, arg2) end

--- * GetDoodadAnimationnName
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@return string
function japi.GetDoodadAnimationnName(arg1, arg2) end

--- * GetDoodadCount
---@return integer
function japi.GetDoodadCount() end

--- * GetDoodadCurrentAnimationIndex
---@param  arg1 integer -- *
---@return integer
function japi.GetDoodadCurrentAnimationIndex(arg1) end

--- * GetDoodadSpeed
---@param  arg1 integer -- *
---@return real
function japi.GetDoodadSpeed(arg1) end

--- * GetDoodadTypeId
---@param  arg1 integer -- *
---@return integer
function japi.GetDoodadTypeId(arg1) end

--- * GetDoodadX
---@param  arg1 integer -- *
---@return real
function japi.GetDoodadX(arg1) end

--- * GetDoodadY
---@param  arg1 integer -- *
---@return real
function japi.GetDoodadY(arg1) end

--- * GetDoodadZ
---@param  arg1 integer -- *
---@return real
function japi.GetDoodadZ(arg1) end

--- * GetEventDamage
---@return real
function japi.GetEventDamage() end

--- * GetFps
---@return real
function japi.GetFps() end

--- * GetGameUI
---@return integer
function japi.GetGameUI() end

--- * GetGameVersion
---@return integer
function japi.GetGameVersion() end

--- * GetGlueUI
---@return integer
function japi.GetGlueUI() end

--- * GetItemAbility
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return handle
function japi.GetItemAbility(arg1, arg2) end

--- * GetKeyState
---@param  arg1 integer -- *
---@return boolean
function japi.GetKeyState(arg1) end

--- * GetMapName
---@return string
function japi.GetMapName() end

--- * GetMapPath
---@return string
function japi.GetMapPath() end

--- * GetMessagePlayer
---@return handle
function japi.GetMessagePlayer() end

--- * GetMouseFocus
---@return integer
function japi.GetMouseFocus() end

--- * GetMouseVectorX
---@return real
function japi.GetMouseVectorX() end

--- * GetMouseVectorY
---@return real
function japi.GetMouseVectorY() end

--- * GetMouseX
---@return real
function japi.GetMouseX() end

--- * GetMouseY
---@return real
function japi.GetMouseY() end

--- * GetPlayerSelectedUnit
---@param  arg1 integer -- *
---@return handle
function japi.GetPlayerSelectedUnit(arg1) end

--- * GetPluginVersion
---@return string
function japi.GetPluginVersion() end

--- * GetRealSelectItem
---@return handle
function japi.GetRealSelectItem() end

--- * GetRealSelectUnit
---@return handle
function japi.GetRealSelectUnit() end

--- * GetSelectItem
---@param  arg1 handle -- *
---@return handle
function japi.GetSelectItem(arg1) end

--- * GetStoreTarget
---@param  arg1 handle -- *
---@param  arg2 handle -- *
---@return handle
function japi.GetStoreTarget(arg1, arg2) end

--- * GetTargetObject
---@return handle
function japi.GetTargetObject() end

--- * GetTriggerKey
---@return integer
function japi.GetTriggerKey() end

--- * GetTriggerMessage
---@return string
function japi.GetTriggerMessage() end

--- * GetUnitAbilityCool
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return real
function japi.GetUnitAbilityCool(arg1, arg2) end

--- * GetUnitAbilityMaxCool
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return real
function japi.GetUnitAbilityMaxCool(arg1, arg2) end

--- * GetUnitAddress
---@param  arg1 handle -- *
---@return integer
function japi.GetUnitAddress(arg1) end

--- * GetUnitSpellAbility
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return handle
function japi.GetUnitSpellAbility(arg1, arg2) end

--- * GetUnitState
---@param  arg1 handle -- *
---@param  arg2 handle -- *
---@return real
function japi.GetUnitState(arg1, arg2) end

--- * GetUsedMemory
---@return integer
function japi.GetUsedMemory() end

--- * GetUserId
---@return integer
function japi.GetUserId() end

--- * GetUserIdEx
---@return string
function japi.GetUserIdEx() end

--- * GetWar3Path
---@return string
function japi.GetWar3Path() end

--- * GetWheelDelta
---@return real
function japi.GetWheelDelta() end

--- * GetWindowHeight
---@return integer
function japi.GetWindowHeight() end

--- * GetWindowMouseX
---@return integer
function japi.GetWindowMouseX() end

--- * GetWindowMouseY
---@return integer
function japi.GetWindowMouseY() end

--- * GetWindowWidth
---@return integer
function japi.GetWindowWidth() end

--- * GetWindowX
---@return integer
function japi.GetWindowX() end

--- * GetWindowY
---@return integer
function japi.GetWindowY() end

--- * IsWindowActive
---@return boolean
function japi.IsWindowActive() end

--- * IsWindowMode
---@return boolean
function japi.IsWindowMode() end

--- * LoadToc
---@param  arg1 string -- *
function japi.LoadToc(arg1) end

--- * LocalOrder
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.LocalOrder(arg1, arg2) end

--- * LocalPointOrder
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 integer -- *
function japi.LocalPointOrder(arg1, arg2, arg3, arg4) end

--- * LocalTargetOrder
---@param  arg1 integer -- *
---@param  arg2 handle -- *
---@param  arg3 integer -- *
function japi.LocalTargetOrder(arg1, arg2, arg3) end

--- * NetGetGameSpeed
---@return integer
function japi.NetGetGameSpeed() end

--- * NetSetGameSpeed
function japi.NetSetGameSpeed() end

--- * RegisterFrameEvent
---@param  arg1 integer -- *
function japi.RegisterFrameEvent(arg1) end

--- * RegisterMessageEvent
---@param  arg1 handle -- *
function japi.RegisterMessageEvent(arg1) end

--- * ReleaseAllModel
function japi.ReleaseAllModel() end

--- * ReleaseAllString
function japi.ReleaseAllString() end

--- * ReleaseMemory
function japi.ReleaseMemory() end

--- * ReleaseModel
---@param  arg1 string -- *
---@return boolean
function japi.ReleaseModel(arg1) end

--- * ReleaseString
---@param  arg1 string -- *
---@return boolean
function japi.ReleaseString(arg1) end

--- * RequestExtraBooleanData
---@param  arg1 integer -- *
---@param  arg2 handle -- *
---@param  arg3 string -- *
---@param  arg4 string -- *
---@param  arg5 boolean -- *
---@param  arg6 integer -- *
---@param  arg7 integer -- *
---@param  arg8 integer -- *
---@return boolean
function japi.RequestExtraBooleanData(arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8) end

--- * RequestExtraBooleanData3
---@param  arg1 integer -- *
---@param  arg2 handle -- *
---@param  arg3 string -- *
---@param  arg4 string -- *
---@param  arg5 boolean -- *
---@param  arg6 integer -- *
---@param  arg7 integer -- *
---@param  arg8 integer -- *
---@return boolean
function japi.RequestExtraBooleanData3(arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8) end

--- * ReviveUnit
---@param  arg1 handle -- *
---@param  arg2 handle -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
---@param  arg5 real -- *
---@param  arg6 real -- *
function japi.ReviveUnit(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * RunJarFile
---@param  arg1 string -- *
---@return boolean
function japi.RunJarFile(arg1) end

--- * SendCustomMessage
---@param  arg1 string -- *
function japi.SendCustomMessage(arg1) end

--- * SendMessage
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
function japi.SendMessage(arg1, arg2, arg3) end

--- * SetCommandUnitAbility
---@param  arg1 integer -- *
---@param  arg2 handle -- *
---@param  arg3 integer -- *
function japi.SetCommandUnitAbility(arg1, arg2, arg3) end

--- * SetDoodadAnimation
---@param  arg1 integer -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@return integer
function japi.SetDoodadAnimation(arg1, arg2, arg3) end

--- * SetDoodadColor
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.SetDoodadColor(arg1, arg2) end

--- * SetDoodadMatResize
---@param  arg1 integer -- *
function japi.SetDoodadMatResize(arg1) end

--- * SetDoodadMatRotateX
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.SetDoodadMatRotateX(arg1, arg2) end

--- * SetDoodadMatRotateY
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.SetDoodadMatRotateY(arg1, arg2) end

--- * SetDoodadMatRotateZ
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.SetDoodadMatRotateZ(arg1, arg2) end

--- * SetDoodadMatScale
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.SetDoodadMatScale(arg1, arg2, arg3, arg4) end

--- * SetDoodadModel
---@param  arg1 integer -- *
---@param  arg2 string -- *
function japi.SetDoodadModel(arg1, arg2) end

--- * SetDoodadPosition
---@param  arg1 integer -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
function japi.SetDoodadPosition(arg1, arg2, arg3, arg4) end

--- * SetDoodadSpeed
---@param  arg1 integer -- *
---@param  arg2 real -- *
function japi.SetDoodadSpeed(arg1, arg2) end

--- * SetDoodadTeamColor
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.SetDoodadTeamColor(arg1, arg2) end

--- * SetDoodadVisible
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.SetDoodadVisible(arg1, arg2) end

--- * SetFps
---@param  arg1 integer -- *
function japi.SetFps(arg1) end

--- * SetFrameLimitScreen
---@param  arg1 boolean -- *
function japi.SetFrameLimitScreen(arg1) end

--- * SetHeroLevels
---@param  arg1 code -- *
function japi.SetHeroLevels(arg1) end

--- * SetKeyboard
---@param  arg1 integer -- *
---@param  arg2 boolean -- *
function japi.SetKeyboard(arg1, arg2) end

--- * SetMousePos
---@param  arg1 real -- *
---@param  arg2 real -- *
function japi.SetMousePos(arg1, arg2) end

--- * SetOwner
---@param  arg1 string -- *
function japi.SetOwner(arg1) end

--- * SetPariticle2Size
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.SetPariticle2Size(arg1, arg2) end

--- * SetTextTagMaxCount
---@param  arg1 integer -- *
function japi.SetTextTagMaxCount(arg1) end

--- * SetUnitAbilityArea
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityArea(arg1, arg2, arg3) end

--- * SetUnitAbilityButtonPos
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@return boolean
function japi.SetUnitAbilityButtonPos(arg1, arg2, arg3, arg4) end

--- * SetUnitAbilityButtonShow
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 boolean -- *
function japi.SetUnitAbilityButtonShow(arg1, arg2, arg3) end

--- * SetUnitAbilityCool
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@param  arg4 real -- *
---@return boolean
function japi.SetUnitAbilityCool(arg1, arg2, arg3, arg4) end

--- * SetUnitAbilityCost
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return boolean
function japi.SetUnitAbilityCost(arg1, arg2, arg3) end

--- * SetUnitAbilityDataA
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityDataA(arg1, arg2, arg3) end

--- * SetUnitAbilityDataB
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityDataB(arg1, arg2, arg3) end

--- * SetUnitAbilityDataC
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityDataC(arg1, arg2, arg3) end

--- * SetUnitAbilityDataD
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityDataD(arg1, arg2, arg3) end

--- * SetUnitAbilityDataE
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityDataE(arg1, arg2, arg3) end

--- * SetUnitAbilityHotkey
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
---@return boolean
function japi.SetUnitAbilityHotkey(arg1, arg2, arg3) end

--- * SetUnitAbilityRange
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 real -- *
---@return boolean
function japi.SetUnitAbilityRange(arg1, arg2, arg3) end

--- * SetUnitAbilityReqLevel
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return boolean
function japi.SetUnitAbilityReqLevel(arg1, arg2, arg3) end

--- * SetUnitAbilitySpellBookDataA
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 string -- *
---@return boolean
function japi.SetUnitAbilitySpellBookDataA(arg1, arg2, arg3) end

--- * SetUnitAbilityTargs
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return boolean
function japi.SetUnitAbilityTargs(arg1, arg2, arg3) end

--- * SetUnitAbilityUnitId
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@return boolean
function japi.SetUnitAbilityUnitId(arg1, arg2, arg3) end

--- * SetUnitCollisionSize
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.SetUnitCollisionSize(arg1, arg2) end

--- * SetUnitMissileArc
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.SetUnitMissileArc(arg1, arg2) end

--- * SetUnitMissileHoming
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.SetUnitMissileHoming(arg1, arg2) end

--- * SetUnitMissileModel
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitMissileModel(arg1, arg2) end

--- * SetUnitMissileSpeed
---@param  arg1 handle -- *
---@param  arg2 real -- *
function japi.SetUnitMissileSpeed(arg1, arg2) end

--- * SetUnitModel
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitModel(arg1, arg2) end

--- * SetUnitMoveType
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitMoveType(arg1, arg2) end

--- * SetUnitName
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitName(arg1, arg2) end

--- * SetUnitPortrait
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitPortrait(arg1, arg2) end

--- * SetUnitPosition2
---@param  arg1 handle -- *
---@param  arg2 real -- *
---@param  arg3 real -- *
function japi.SetUnitPosition2(arg1, arg2, arg3) end

--- * SetUnitPressUIVisible
---@param  arg1 handle -- *
---@param  arg2 boolean -- *
function japi.SetUnitPressUIVisible(arg1, arg2) end

--- * SetUnitProperName
---@param  arg1 handle -- *
---@param  arg2 string -- *
function japi.SetUnitProperName(arg1, arg2) end

--- * SetUnitState
---@param  arg1 handle -- *
---@param  arg2 handle -- *
---@param  arg3 real -- *
function japi.SetUnitState(arg1, arg2, arg3) end

--- * SetUnitTexture
---@param  arg1 handle -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
function japi.SetUnitTexture(arg1, arg2, arg3) end

--- * SetWar3MapMap
---@param  arg1 string -- *
function japi.SetWar3MapMap(arg1) end

--- * SetWindowPos
---@param  arg1 integer -- *
---@param  arg2 integer -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
function japi.SetWindowPos(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * SetWindowSize
---@param  arg1 integer -- *
---@param  arg2 integer -- *
function japi.SetWindowSize(arg1, arg2) end

--- * ShowFpsText
---@param  arg1 boolean -- *
function japi.ShowFpsText(arg1) end

--- * SimpleFontStringFindByName
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@return integer
function japi.SimpleFontStringFindByName(arg1, arg2) end

--- * SimpleFrameFindByName
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@return integer
function japi.SimpleFrameFindByName(arg1, arg2) end

--- * SimpleTextureFindByName
---@param  arg1 string -- *
---@param  arg2 integer -- *
---@return integer
function japi.SimpleTextureFindByName(arg1, arg2) end

--- * TrySeach
function japi.TrySeach() end

--- * UnBindEffect
---@param  arg1 handle -- *
function japi.UnBindEffect(arg1) end

--- * UnitHasAbility
---@param  arg1 handle -- *
---@param  arg2 integer -- *
---@return boolean
function japi.UnitHasAbility(arg1, arg2) end

--- * UnlockBlpSize
---@param  arg1 boolean -- *
function japi.UnlockBlpSize(arg1) end

--- * UnlockFps
---@param  arg1 boolean -- *
function japi.UnlockFps(arg1) end

--- * VirtualMpqRegisterPath
---@param  arg1 string -- *
function japi.VirtualMpqRegisterPath(arg1) end

--- * compile_script
---@param  arg1 string -- *
---@param  arg2 string -- *
function japi.compile_script(arg1, arg2) end

--- * do_script
---@param  arg1 string -- *
---@param  arg2 boolean -- *
function japi.do_script(arg1, arg2) end

--- * execute_func
---@param  arg1 string -- *
function japi.execute_func(arg1) end

--- * get_code_addr
---@param  arg1 string -- *
---@return integer
function japi.get_code_addr(arg1) end

--- * get_code_id
---@param  arg1 string -- *
---@return code
function japi.get_code_id(arg1) end

--- * get_code_name
---@param  arg1 integer -- *
---@return string
function japi.get_code_name(arg1) end

--- * get_copy_str
---@return string
function japi.get_copy_str() end

--- * md5
---@param  arg1 string -- *
---@return string
function japi.md5(arg1) end

--- * png2tga_file
---@param  arg1 string -- *
---@return boolean
function japi.png2tga_file(arg1) end

--- * set_copy_str
---@param  arg1 string -- *
function japi.set_copy_str(arg1) end

--- * timer_destroy
---@param  arg1 integer -- *
function japi.timer_destroy(arg1) end

--- * timer_end
---@param  arg1 integer -- *
---@return real
function japi.timer_end(arg1) end

--- * timer_start
---@return integer
function japi.timer_start() end

--- * wait_execute_func
---@param  arg1 real -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
function japi.wait_execute_func(arg1, arg2, arg3) end

--- * wait_execute_func2
---@param  arg1 real -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
function japi.wait_execute_func2(arg1, arg2, arg3, arg4) end

--- * wait_execute_func3
---@param  arg1 real -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
function japi.wait_execute_func3(arg1, arg2, arg3, arg4, arg5) end

--- * wait_execute_func4
---@param  arg1 real -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
function japi.wait_execute_func4(arg1, arg2, arg3, arg4, arg5, arg6) end

--- * wait_execute_func5
---@param  arg1 real -- *
---@param  arg2 string -- *
---@param  arg3 integer -- *
---@param  arg4 integer -- *
---@param  arg5 integer -- *
---@param  arg6 integer -- *
---@param  arg7 integer -- *
function japi.wait_execute_func5(arg1, arg2, arg3, arg4, arg5, arg6, arg7) end

return japi
