---@class dzeffectgroup: handle

---@meta kknative.j

---@class jass.japi
local mt = {}
---@return unit
function mt.DzGetSelectedLeaderUnit() end

---@return boolean
function mt.DzIsChatBoxOpen() end

---@param whichUnit unit
---@param visible   boolean
function mt.DzSetUnitPreselectUIVisible(whichUnit, visible) end

---@param whichEffect effect
---@param index       integer
---@param flag        integer
function mt.DzSetEffectAnimation(whichEffect, index, flag) end

---@param whichEffect effect
---@param x           real
---@param y           real
---@param z           real
function mt.DzSetEffectPos(whichEffect, x, y, z) end

---@param whichEffect effect
---@param color       integer
function mt.DzSetEffectVertexColor(whichEffect, color) end

---@param whichEffect effect
---@param alpha       integer
function mt.DzSetEffectVertexAlpha(whichEffect, alpha) end

---@param whichEffect effect
---@param model       string
function mt.DzSetEffectModel(whichEffect, model) end

---@param whichHandle effect
---@param playerId    integer
function mt.DzSetEffectTeamColor(whichHandle, playerId) end

---@param whichframe integer
---@param enable     boolean
function mt.DzFrameSetClip(whichframe, enable) end

---@param width  integer
---@param height integer
---@return boolean
function mt.DzChangeWindowSize(width, height) end

---@param whichEffect effect
---@param anim        string
---@param link        string
function mt.DzPlayEffectAnimation(whichEffect, anim, link) end

---@param parent      widget
---@param attachPoint string
---@param whichEffect effect
function mt.DzBindEffect(parent, attachPoint, whichEffect) end

---@param whichEffect effect
function mt.DzUnbindEffect(whichEffect) end

---@param whichUnit widget
---@param scale     real
function mt.DzSetWidgetSpriteScale(whichUnit, scale) end

---@param whichHandle effect
---@param scale       real
function mt.DzSetEffectScale(whichHandle, scale) end

---@param whichEffect effect
---@return integer
function mt.DzGetEffectVertexColor(whichEffect) end

---@param whichEffect effect
---@return integer
function mt.DzGetEffectVertexAlpha(whichEffect) end

---@param whichEffect item
---@param index       integer
---@return ability
function mt.DzGetItemAbility(whichEffect, index) end

---@param whichframe integer
---@return integer
function mt.DzFrameGetChildrenCount(whichframe) end

---@param whichframe integer
---@param index      integer
---@return integer
function mt.DzFrameGetChild(whichframe, index) end

---@param enable boolean
function mt.DzUnlockBlpSizeLimit(enable) end

---@param store unit
---@param p     player
---@return unit
function mt.DzGetActivePatron(store, p) end

---@return integer
function mt.DzGetLocalSelectUnitCount() end

---@param index integer
---@return unit
function mt.DzGetLocalSelectUnit(index) end

---@return integer
function mt.DzGetJassStringTableCount() end

---@param path string
function mt.DzModelRemoveFromCache(path) end

function mt.DzModelRemoveAllFromCache() end

---@param index integer
---@return integer
function mt.DzFrameGetInfoPanelSelectButton(index) end

---@param index integer
---@return integer
function mt.DzFrameGetInfoPanelBuffButton(index) end

---@return integer
function mt.DzFrameGetPeonBar() end

---@param whichframe integer
---@return integer
function mt.DzFrameGetCommandBarButtonNumberText(whichframe) end

---@param whichframe integer
---@return integer
function mt.DzFrameGetCommandBarButtonNumberOverlay(whichframe) end

---@param whichframe integer
---@return integer
function mt.DzFrameGetCommandBarButtonCooldownIndicator(whichframe) end

---@param whichframe integer
---@return integer
function mt.DzFrameGetCommandBarButtonAutoCastIndicator(whichframe) end

---@param show boolean
function mt.DzToggleFPS(show) end

---@return integer
function mt.DzGetFPS() end

---@param x real
---@param y real
---@return real
function mt.DzFrameWorldToMinimapPosX(x, y) end

---@param x real
---@param y real
---@return real
function mt.DzFrameWorldToMinimapPosY(x, y) end

---@param whichunit unit
---@param path      string
function mt.DzWidgetSetMinimapIcon(whichunit, path) end

---@param whichunit unit
---@param enable    boolean
function mt.DzWidgetSetMinimapIconEnable(whichunit, enable) end

---@return integer
function mt.DzFrameGetWorldFrameMessage() end

---@param whichframe integer
---@param text       string
---@param color      integer
---@param duration   real
---@param permanent  boolean
function mt.DzSimpleMessageFrameAddMessage(whichframe, text, color, duration, permanent) end

---@param whichframe integer
function mt.DzSimpleMessageFrameClear(whichframe) end

---@param x real
---@param y real
---@return real
function mt.DzConvertScreenPositionX(x, y) end

---@param x real
---@param y real
---@return real
function mt.DzConvertScreenPositionY(x, y) end

---@param func code
function mt.DzRegisterOnBuildLocal(func) end

---@return integer
function mt.DzGetOnBuildOrderId() end

---@return integer
function mt.DzGetOnBuildOrderType() end

---@return widget
function mt.DzGetOnBuildAgent() end

---@param func code
function mt.DzRegisterOnTargetLocal(func) end

---@return integer
function mt.DzGetOnTargetAbilId() end

---@return integer
function mt.DzGetOnTargetOrderId() end

---@return integer
function mt.DzGetOnTargetOrderType() end

---@return widget
function mt.DzGetOnTargetAgent() end

---@return widget
function mt.DzGetOnTargetInstantTarget() end

---@param url string
---@return boolean
function mt.DzOpenQQGroupUrl(url) end

---@param enable boolean
function mt.DzFrameEnableClipRect(enable) end

---@param whichUnit unit
---@param name      string
function mt.DzSetUnitName(whichUnit, name) end

---@param whichUnit unit
---@param modelFile string
function mt.DzSetUnitPortrait(whichUnit, modelFile) end

---@param whichUnit unit
---@param value     string
function mt.DzSetUnitDescription(whichUnit, value) end

---@param whichUnit unit
---@param arc       real
function mt.DzSetUnitMissileArc(whichUnit, arc) end

---@param whichUnit unit
---@param modelFile string
function mt.DzSetUnitMissileModel(whichUnit, modelFile) end

---@param whichUnit unit
---@param name      string
function mt.DzSetUnitProperName(whichUnit, name) end

---@param whichUnit unit
---@param enable    boolean
function mt.DzSetUnitMissileHoming(whichUnit, enable) end

---@param whichUnit unit
---@param speed     real
function mt.DzSetUnitMissileSpeed(whichUnit, speed) end

---@param whichHandle effect
---@param enable      boolean
function mt.DzSetEffectVisible(whichHandle, enable) end

---@param whichUnit   unit
---@param whichPlayer player
---@param hp          real
---@param mp          real
---@param x           real
---@param y           real
function mt.DzReviveUnit(whichUnit, whichPlayer, hp, mp, x, y) end

---@param whichUnit unit
---@return ability
function mt.DzGetAttackAbility(whichUnit) end

---@param whichHandle ability
function mt.DzAttackAbilityEndCooldown(whichHandle) end

---@param uid  integer
---@param id   integer
---@param n    integer
---@param name string
---@return boolean
function mt.EXSetUnitArrayString(uid, id, n, name) end

---@param uid integer
---@param id  integer
---@param n   integer
---@return boolean
function mt.EXSetUnitInteger(uid, id, n) end

---@param id     integer
---@param var    integer
---@param x      real
---@param y      real
---@param z      real
---@param rotate real
---@param scale  real
---@return integer
function mt.DzDoodadCreate(id, var, x, y, z, rotate, scale) end

---@param doodad integer
---@return integer
function mt.DzDoodadGetTypeId(doodad) end

---@param doodad    integer
---@param modelFile string
function mt.DzDoodadSetModel(doodad, modelFile) end

---@param doodad integer
---@param color  integer
function mt.DzDoodadSetTeamColor(doodad, color) end

---@param doodad integer
---@param color  integer
function mt.DzDoodadSetColor(doodad, color) end

---@param doodad integer
---@return real
function mt.DzDoodadGetX(doodad) end

---@param doodad integer
---@return real
function mt.DzDoodadGetY(doodad) end

---@param doodad integer
---@return real
function mt.DzDoodadGetZ(doodad) end

---@param doodad integer
---@param x      real
---@param y      real
---@param z      real
function mt.DzDoodadSetPosition(doodad, x, y, z) end

---@param doodad integer
---@param angle  real
---@param axisX  real
---@param axisY  real
---@param axisZ  real
function mt.DzDoodadSetOrientMatrixRotate(doodad, angle, axisX, axisY, axisZ) end

---@param doodad integer
---@param x      real
---@param y      real
---@param z      real
function mt.DzDoodadSetOrientMatrixScale(doodad, x, y, z) end

---@param doodad integer
function mt.DzDoodadSetOrientMatrixResize(doodad) end

---@param doodad integer
---@param enable boolean
function mt.DzDoodadSetVisible(doodad, enable) end

---@param doodad     integer
---@param animName   string
---@param animRandom boolean
function mt.DzDoodadSetAnimation(doodad, animName, animRandom) end

---@param doodad integer
---@param scale  real
function mt.DzDoodadSetTimeScale(doodad, scale) end

---@param doodad integer
---@return real
function mt.DzDoodadGetTimeScale(doodad) end

---@param doodad integer
---@return integer
function mt.DzDoodadGetCurrentAnimationIndex(doodad) end

---@param doodad integer
---@return integer
function mt.DzDoodadGetAnimationCount(doodad) end

---@param doodad integer
---@param index  integer
---@return string
function mt.DzDoodadGetAnimationName(doodad, index) end

---@param doodad integer
---@param index  integer
---@return integer
function mt.DzDoodadGetAnimationTime(doodad, index) end

---@param enable boolean
function mt.DzUnlockOpCodeLimit(enable) end

---@param content string
---@return boolean
function mt.DzSetClipboard(content) end

---@param doodad integer
function mt.DzDoodadRemove(doodad) end

---@param whichPlayer  player
---@param techid       integer
---@param removelevels integer
function mt.DzRemovePlayerTechResearched(whichPlayer, techid, removelevels) end

---@param whichUnit unit
---@param abilcode  integer
---@return ability
function mt.DzUnitFindAbility(whichUnit, abilcode) end

---@param whichAbility ability
---@param key          string
---@param value        string
function mt.DzAbilitySetStringData(whichAbility, key, value) end

---@param whichAbility ability
---@param enable       boolean
---@param hideUI       boolean
function mt.DzAbilitySetEnable(whichAbility, enable, hideUI) end

---@param whichUnit unit
---@param moveType  string
function mt.DzUnitSetMoveType(whichUnit, moveType) end

---@param frame integer
---@return real
function mt.DzFrameGetWidth(frame) end

---@param frame integer
---@param index integer
---@param flag  integer
function mt.DzFrameSetAnimateByIndex(frame, index, flag) end

---@param uid   integer
---@param id    integer
---@param index integer
---@param v     integer
function mt.DzSetUnitDataCacheInteger(uid, id, index, v) end

---@param uid integer
---@param id  integer
---@param lv  integer
---@param v   integer
function mt.DzUnitUIAddLevelArrayInteger(uid, id, lv, v) end

---@param msg string
function mt.DzWriteLog(msg) end

---@return string
function mt.DzTextTagGetFont() end

---@param fileName string
function mt.DzTextTagSetFont(fileName) end

---@param t     texttag
---@param alpha integer
function mt.DzTextTagSetStartAlpha(t, alpha) end

---@param t texttag
---@return integer
function mt.DzTextTagGetShadowColor(t) end

---@param t     texttag
---@param color integer
function mt.DzTextTagSetShadowColor(t, color) end

---@param g group
---@return integer
function mt.DzGroupGetCount(g) end

---@param g     group
---@param index integer
---@return unit
function mt.DzGroupGetUnitAt(g, index) end

---@param p      player
---@param unitId integer
---@param x      real
---@param y      real
---@param face   real
---@return unit
function mt.DzUnitCreateIllusion(p, unitId, x, y, face) end

---@param u unit
---@return unit
function mt.DzUnitCreateIllusionFromUnit(u) end

---@param s             string
---@param whichString   string
---@param caseSensitive boolean
---@return boolean
function mt.DzStringContains(s, whichString, caseSensitive) end

---@param s             string
---@param whichString   string
---@param off           integer
---@param caseSensitive boolean
---@return integer
function mt.DzStringFind(s, whichString, off, caseSensitive) end

---@param s             string
---@param whichString   string
---@param off           integer
---@param caseSensitive boolean
---@return integer
function mt.DzStringFindFirstOf(s, whichString, off, caseSensitive) end

---@param s             string
---@param whichString   string
---@param off           integer
---@param caseSensitive boolean
---@return integer
function mt.DzStringFindFirstNotOf(s, whichString, off, caseSensitive) end

---@param s             string
---@param whichString   string
---@param off           integer
---@param caseSensitive boolean
---@return integer
function mt.DzStringFindLastOf(s, whichString, off, caseSensitive) end

---@param s             string
---@param whichString   string
---@param off           integer
---@param caseSensitive boolean
---@return integer
function mt.DzStringFindLastNotOf(s, whichString, off, caseSensitive) end

---@param s string
---@return string
function mt.DzStringTrimLeft(s) end

---@param s string
---@return string
function mt.DzStringTrimRight(s) end

---@param s string
---@return string
function mt.DzStringTrim(s) end

---@param s string
---@return string
function mt.DzStringReverse(s) end

---@param s             string
---@param whichString   string
---@param replaceWith   string
---@param caseSensitive boolean
---@return string
function mt.DzStringReplace(s, whichString, replaceWith, caseSensitive) end

---@param s             string
---@param whichPosition integer
---@param whichString   string
---@return string
function mt.DzStringInsert(s, whichPosition, whichString) end

---@param i         integer
---@param byteIndex integer
---@return integer
function mt.DzBitGet(i, byteIndex) end

---@param i         integer
---@param byteIndex integer
---@param byteValue integer
---@return integer
function mt.DzBitSet(i, byteIndex, byteValue) end

---@param i         integer
---@param byteIndex integer
---@return integer
function mt.DzBitGetByte(i, byteIndex) end

---@param i         integer
---@param byteIndex integer
---@param byteValue integer
---@return integer
function mt.DzBitSetByte(i, byteIndex, byteValue) end

---@param i integer
---@return integer
function mt.DzBitNot(i) end

---@param a integer
---@param b integer
---@return integer
function mt.DzBitAnd(a, b) end

---@param a integer
---@param b integer
---@return integer
function mt.DzBitOr(a, b) end

---@param a integer
---@param b integer
---@return integer
function mt.DzBitXor(a, b) end

---@param i           integer
---@param bitsToShift integer
---@return integer
function mt.DzBitShiftLeft(i, bitsToShift) end

---@param i           integer
---@param bitsToShift integer
---@return integer
function mt.DzBitShiftRight(i, bitsToShift) end

---@param b1 integer
---@param b2 integer
---@param b3 integer
---@param b4 integer
---@return integer
function mt.DzBitToInt(b1, b2, b3, b4) end

---@param whichGroup group
---@param order      integer
---@return boolean
function mt.DzQueueGroupImmediateOrderById(whichGroup, order) end

---@param whichGroup group
---@param order      integer
---@param x          real
---@param y          real
---@return boolean
function mt.DzQueueGroupPointOrderById(whichGroup, order, x, y) end

---@param whichGroup   group
---@param order        integer
---@param targetWidget widget
---@return boolean
function mt.DzQueueGroupTargetOrderById(whichGroup, order, targetWidget) end

---@param whichUnit unit
---@param order     integer
---@return boolean
function mt.DzQueueIssueImmediateOrderById(whichUnit, order) end

---@param whichUnit unit
---@param order     integer
---@param x         real
---@param y         real
---@return boolean
function mt.DzQueueIssuePointOrderById(whichUnit, order, x, y) end

---@param whichUnit    unit
---@param order        integer
---@param targetWidget widget
---@return boolean
function mt.DzQueueIssueTargetOrderById(whichUnit, order, targetWidget) end

---@param whichUnit           unit
---@param order               integer
---@param x                   real
---@param y                   real
---@param instantTargetWidget widget
---@return boolean
function mt.DzQueueIssueInstantPointOrderById(whichUnit, order, x, y, instantTargetWidget) end

---@param whichUnit           unit
---@param order               integer
---@param targetWidget        widget
---@param instantTargetWidget widget
---@return boolean
function mt.DzQueueIssueInstantTargetOrderById(whichUnit, order, targetWidget, instantTargetWidget) end

---@param whichPeon unit
---@param unitId    integer
---@param x         real
---@param y         real
---@return boolean
function mt.DzQueueIssueBuildOrderById(whichPeon, unitId, x, y) end

---@param forWhichPlayer   player
---@param neutralStructure unit
---@param unitId           integer
---@return boolean
function mt.DzQueueIssueNeutralImmediateOrderById(forWhichPlayer, neutralStructure, unitId) end

---@param forWhichPlayer   player
---@param neutralStructure unit
---@param unitId           integer
---@param x                real
---@param y                real
---@return boolean
function mt.DzQueueIssueNeutralPointOrderById(forWhichPlayer, neutralStructure, unitId, x, y) end

---@param forWhichPlayer   player
---@param neutralStructure unit
---@param unitId           integer
---@param target           widget
---@return boolean
function mt.DzQueueIssueNeutralTargetOrderById(forWhichPlayer, neutralStructure, unitId, target) end

---@param u unit
---@return integer
function mt.DzUnitOrdersCount(u) end

---@param u          unit
---@param onlyQueued boolean
function mt.DzUnitOrdersClear(u, onlyQueued) end

---@param u unit
function mt.DzUnitOrdersExec(u) end

---@param u          unit
---@param clearQueue boolean
function mt.DzUnitOrdersForceStop(u, clearQueue) end

---@param u unit
function mt.DzUnitOrdersReverse(u) end

---@param filePath string
---@return integer
function mt.DzXlsxOpen(filePath) end

---@param docHandle integer
---@return boolean
function mt.DzXlsxClose(docHandle) end

---@param docHandle integer
---@param sheetName string
---@return integer
function mt.DzXlsxWorksheetGetRowCount(docHandle, sheetName) end

---@param docHandle integer
---@param sheetName string
---@return integer
function mt.DzXlsxWorksheetGetColumnCount(docHandle, sheetName) end

---@param docHandle integer
---@param sheetName string
---@param row       integer
---@param column    integer
---@return integer
function mt.DzXlsxWorksheetGetCellType(docHandle, sheetName, row, column) end

---@param docHandle integer
---@param sheetName string
---@param row       integer
---@param column    integer
---@return string
function mt.DzXlsxWorksheetGetCellString(docHandle, sheetName, row, column) end

---@param docHandle integer
---@param sheetName string
---@param row       integer
---@param column    integer
---@return integer
function mt.DzXlsxWorksheetGetCellInteger(docHandle, sheetName, row, column) end

---@param docHandle integer
---@param sheetName string
---@param row       integer
---@param column    integer
---@return boolean
function mt.DzXlsxWorksheetGetCellBoolean(docHandle, sheetName, row, column) end

---@param docHandle integer
---@param sheetName string
---@param row       integer
---@param column    integer
---@return real
function mt.DzXlsxWorksheetGetCellFloat(docHandle, sheetName, row, column) end

---@param frame  integer
---@param left   real
---@param top    real
---@param right  real
---@param bottom real
function mt.DzFrameSetTexCoord(frame, left, top, right, bottom) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityRange(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityRange(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityArea(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityArea(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param cool      real
---@param max_cool  real
---@return boolean
function mt.DzSetUnitAbilityCool(Unit, abil_code, cool, max_cool) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityCool(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityMaxCool(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataA(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataA(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataB(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataB(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataC(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataC(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataD(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataD(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     real
---@return boolean
function mt.DzSetUnitAbilityDataE(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return real
function mt.DzGetUnitAbilityDataE(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param x         integer
---@param y         integer
---@return boolean
function mt.DzSetUnitAbilityButtonPos(Unit, abil_code, x, y) end

---@param Unit      unit
---@param abil_code integer
---@param key       string
---@return boolean
function mt.DzSetUnitAbilityHotkey(Unit, abil_code, key) end

---@param targs integer
---@return string
function mt.DzConvertTargs2Str(targs) end

---@param targs string
---@return integer
function mt.DzConvertStr2Targs(targs) end

---@param Unit      unit
---@param abil_code integer
---@param value     integer
---@return boolean
function mt.DzSetUnitAbilityTargs(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return integer
function mt.DzGetUnitAbilityTargs(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     integer
---@return boolean
function mt.DzSetUnitAbilityCost(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return integer
function mt.DzGetUnitAbilityCost(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     integer
---@return boolean
function mt.DzSetUnitAbilityReqLevel(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return integer
function mt.DzGetUnitAbilityReqLevel(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     integer
---@return boolean
function mt.DzSetUnitAbilityUnitId(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return integer
function mt.DzGetUnitAbilityUnitId(Unit, abil_code) end

---@param Unit      unit
---@param abil_code integer
---@param value     integer
---@return boolean
function mt.DzSetUnitAbilityBuildOrderId(Unit, abil_code, value) end

---@param Unit      unit
---@param abil_code integer
---@return integer
function mt.DzGetUnitAbilityBuildOrderId(Unit, abil_code) end

---@param Unit        unit
---@param abil_code   integer
---@param model_path  string
---@param model_scale real
---@return boolean
function mt.DzSetUnitAbilityBuildModel(Unit, abil_code, model_path, model_scale) end

---@param Unit      unit
---@param abil_code integer
---@return boolean
function mt.DzUnitHasAbility(Unit, abil_code) end

---@return integer
function mt.KKCreateCommandButton() end

---@param btn integer
function mt.KKDestroyCommandButton(btn) end

---@param btn        integer
---@param mouse_type integer
function mt.KKCommandButtonClick(btn, mouse_type) end

---@param mouse_type integer
---@param target     widget
---@return boolean
function mt.KKCommandTargetClick(mouse_type, target) end

---@param mouse_type integer
---@param x          real
---@param y          real
---@param z          real
---@return boolean
function mt.KKCommandTerrainClick(mouse_type, x, y, z) end

---@param btn       integer
---@param Unit      unit
---@param abil_code integer
function mt.KKSetCommandUnitAbility(btn, Unit, abil_code) end

---@param Item item
---@return integer
function mt.DzItemGetVertexColor(Item) end

---@param Item item
---@param size real
function mt.DzItemSetSize(Item, size) end

---@param Item item
---@return real
function mt.DzItemGetSize(Item) end

---@param Item item
---@param x    real
function mt.DzItemMatRotateX(Item, x) end

---@param Item item
---@param y    real
function mt.DzItemMatRotateY(Item, y) end

---@param Item item
---@param z    real
function mt.DzItemMatRotateZ(Item, z) end

---@param Item item
---@param x    real
---@param y    real
---@param z    real
function mt.DzItemMatScale(Item, x, y, z) end

---@param Item item
function mt.DzItemMatReset(Item) end

---@return item
function mt.DzGetLastSelectedItem() end

---@param Widget agent
---@param scale  real
function mt.DzSetPariticle2Size(Widget, scale) end

---@param Unit unit
---@param size real
function mt.DzSetUnitCollisionSize(Unit, size) end

---@param Unit unit
---@return real
function mt.DzGetUnitCollisionSize(Unit) end

---@param Handle      agent
---@param TexturePath string
---@param ReplaceId   integer
function mt.DzSetWidgetTexture(Handle, TexturePath, ReplaceId) end

---@param Unit  unit
---@param scale real
function mt.DzSetUnitSelectScale(Unit, scale) end

---@param Unit   unit
---@param ignore boolean
function mt.DzSetUnitHitIgnore(Unit, ignore) end

---@param Handle     agent
---@param AttachName string
---@param eff        effect
function mt.DzEffectBindEffect(Handle, AttachName, eff) end

---@param frame  integer
---@param ignore boolean
function mt.DzFrameSetIgnoreTrackEvents(frame, ignore) end

---@param parent_frame integer
---@return integer
function mt.DzFrameAddModel(parent_frame) end

---@param model_frame   integer
---@param model_file    string
---@param team_color_id integer
function mt.DzFrameSetModel2(model_frame, model_file, team_color_id) end

---@param model_frame  integer
---@param attach_point string
---@param model_file   string
---@return integer
function mt.DzFrameAddModelEffect(model_frame, attach_point, model_file) end

---@param model_frame  integer
---@param effect_frame integer
function mt.DzFrameRemoveModelEffect(model_frame, effect_frame) end

---@param model_frame integer
---@param anim_index  integer
function mt.DzFrameSetModelAnimationByIndex(model_frame, anim_index) end

---@param model_frame integer
---@param animation   string
function mt.DzFrameSetModelAnimation(model_frame, animation) end

---@param model_frame integer
---@param x           real
---@param y           real
---@param z           real
function mt.DzFrameSetModelCameraSource(model_frame, x, y, z) end

---@param model_frame integer
---@param x           real
---@param y           real
---@param z           real
function mt.DzFrameSetModelCameraTarget(model_frame, x, y, z) end

---@param model_frame integer
---@param size        real
function mt.DzFrameSetModelSize(model_frame, size) end

---@param model_frame integer
---@return real
function mt.DzFrameGetModelSize(model_frame) end

---@param model_frame integer
---@param x           real
---@param y           real
---@param z           real
function mt.DzFrameSetModelPosition(model_frame, x, y, z) end

---@param model_frame integer
---@param x           real
function mt.DzFrameSetModelX(model_frame, x) end

---@param model_frame integer
---@return real
function mt.DzFrameGetModelX(model_frame) end

---@param model_frame integer
---@param y           real
function mt.DzFrameSetModelY(model_frame, y) end

---@param model_frame integer
---@return real
function mt.DzFrameGetModelY(model_frame) end

---@param model_frame integer
---@param z           real
function mt.DzFrameSetModelZ(model_frame, z) end

---@param model_frame integer
---@return real
function mt.DzFrameGetModelZ(model_frame) end

---@param model_frame integer
---@param speed       real
function mt.DzFrameSetModelSpeed(model_frame, speed) end

---@param model_frame integer
---@return real
function mt.DzFrameGetModelSpeed(model_frame) end

---@param model_frame integer
---@param x           real
---@param y           real
---@param z           real
function mt.DzFrameSetModelScale(model_frame, x, y, z) end

---@param model_frame integer
function mt.DzFrameSetModelMatReset(model_frame) end

---@param model_frame integer
---@param x           real
function mt.DzFrameSetModelRotateX(model_frame, x) end

---@param model_frame integer
---@param y           real
function mt.DzFrameSetModelRotateY(model_frame, y) end

---@param model_frame integer
---@param z           real
function mt.DzFrameSetModelRotateZ(model_frame, z) end

---@param model_frame integer
---@param color       integer
function mt.DzFrameSetModelColor(model_frame, color) end

---@param model_frame integer
---@return integer
function mt.DzFrameGetModelColor(model_frame) end

---@param model_frame        integer
---@param texture_file       string
---@param replace_texutre_id integer
function mt.DzFrameSetModelTexture(model_frame, texture_file, replace_texutre_id) end

---@param model_frame integer
---@param scale       real
function mt.DzFrameSetModelParticle2Size(model_frame, scale) end

---@return integer
function mt.DzGetGlueUI() end

---@return integer
function mt.DzFrameGetMouse() end

---@param frame integer
---@return integer
function mt.DzFrameGetContext(frame) end

---@param frame integer
---@return string
function mt.DzFrameGetName(frame) end

---@param frame   integer
---@param name    string
---@param context integer
function mt.DzFrameSetNameContext(frame, name, context) end

---@param text_frame integer
---@param spacing    real
function mt.DzFrameSetTextFontSpacing(text_frame, spacing) end

---@param cmd_btn integer
---@return integer
function mt.KKCommandGetCooldownModel(cmd_btn) end

---@param cmd_btn integer
---@param size    real
function mt.KKCommandSetCooldownModelSize(cmd_btn, size) end

---@param cmd_btn integer
---@param width   real
---@param height  real
function mt.KKCommandSetCooldownModelSize2(cmd_btn, width, height) end

---@param p player
---@return item
function mt.DzGetPlayerLastSelectedItem(p) end

---@return integer
function mt.DzGetCacheModelCount() end

---@param max_fps integer
function mt.DzSetMaxFps(max_fps) end

---@param u         unit
---@param is_enable boolean
function mt.DzEnableDrawSkillPanel(u, is_enable) end

---@param p         player
---@param is_enable boolean
function mt.DzEnableDrawSkillPanelByPlayer(p, is_enable) end

---@param eff        effect
---@param is_visible boolean
function mt.DzSetEffectFogVisible(eff, is_visible) end

---@param eff        effect
---@param is_visible boolean
function mt.DzSetEffectMaskVisible(eff, is_visible) end

---@param frame        integer
---@param u            widget
---@param world_x      real
---@param world_y      real
---@param world_z      real
---@param screen_x     real
---@param screen_y     real
---@param fog_visible  boolean
---@param unit_visible boolean
---@param dead_visible boolean
function mt.DzFrameBindWidget(frame, u, world_x, world_y, world_z, screen_x, screen_y, fog_visible, unit_visible, dead_visible) end

---@param frame       integer
---@param world_x     real
---@param world_y     real
---@param world_z     real
---@param screen_x    real
---@param screen_y    real
---@param fog_visible boolean
function mt.DzFrameBindWorldPos(frame, world_x, world_y, world_z, screen_x, screen_y, fog_visible) end

---@param frame integer
function mt.DzFrameUnBind(frame) end

function mt.DzDisableUnitPreselectUi() end

function mt.DzDisableItemPreselectUi() end

---@return integer
function mt.DzFrameGetLowerLevelFrame() end

---@param check_box_frame integer
---@param checked         boolean
function mt.DzFrameSetCheckBoxState(check_box_frame, checked) end

---@param check_box_frame integer
---@return boolean
function mt.DzFrameGetCheckBoxState(check_box_frame) end

---@param frame integer
---@return boolean
function mt.DzFrameIsFocus(frame) end

---@param frame     integer
---@param is_active boolean
function mt.DzFrameSetEditBoxActive(frame, is_active) end

---@param frame      integer
---@param is_disable boolean
function mt.DzFrameSetEditBoxDisableIme(frame, is_disable) end

---@return boolean
function mt.DzIsWindowMode() end

---@return boolean
function mt.DzIsWindowActive() end

---@param x integer
---@param y integer
function mt.DzWindowSetPoint(x, y) end

---@param width  integer
---@param height integer
function mt.DzWindowSetSize(width, height) end

---@return integer
function mt.DzGetSystemMetricsWidth() end

---@return integer
function mt.DzGetSystemMetricsHeight() end

---@return integer
function mt.DzGetDoodadsCount() end

---@param doodads_index integer
---@param x             real
---@param y             real
---@param z             real
function mt.DzSetDoodadsMatScale(doodads_index, x, y, z) end

---@param doodads_index integer
---@param x             real
function mt.DzSetDoodadsMatRotateX(doodads_index, x) end

---@param doodads_index integer
---@param y             real
function mt.DzSetDoodadsMatRotateY(doodads_index, y) end

---@param doodads_index integer
---@param z             real
function mt.DzSetDoodadsMatRotateZ(doodads_index, z) end

---@param doodads_index integer
function mt.DzSetDoodadsMatReset(doodads_index) end

---@param u        unit
---@param abil_id  integer
---@param art_path string
---@return boolean
function mt.DzSetUnitAbilityArt(u, abil_id, art_path) end

---@param u       unit
---@param abil_id integer
---@return string
function mt.DzGetUnitAbilityArt(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param tip     string
---@return boolean
function mt.DzSetUnitAbilityTip(u, abil_id, tip) end

---@param u       unit
---@param abil_id integer
---@return string
function mt.DzGetUnitAbilityTip(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param ubertip string
---@return boolean
function mt.DzSetUnitAbilityUberTip(u, abil_id, ubertip) end

---@param u       unit
---@param abil_id integer
---@return string
function mt.DzGetUnitAbilityUberTip(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzSetUnitAbilityUpdate(u, abil_id) end

---@param u        unit
---@param abil_id  integer
---@param order_id integer
---@return boolean
function mt.DzSetUnitAbilityOrderId(u, abil_id, order_id) end

---@param u       unit
---@param abil_id integer
---@return integer
function mt.DzGetUnitAbilityOrderId(u, abil_id) end

---@param u             unit
---@param abil_id       integer
---@param abil_list     string
---@param save_cooldown boolean
---@return boolean
function mt.DzSetUnitAbilitySpellBookList(u, abil_id, abil_list, save_cooldown) end

---@param u       unit
---@param abil_id integer
---@return string
function mt.DzGetUnitAbilitySpellBookList(u, abil_id) end

---@param u           unit
---@param abil_id     integer
---@param missile_art string
---@return boolean
function mt.DzSetUnitAbilityMissileArt(u, abil_id, missile_art) end

---@param u       unit
---@param abil_id integer
---@return string
function mt.DzGetUnitAbilityMissileArt(u, abil_id) end

---@param u             unit
---@param abil_id       integer
---@param missile_speed real
---@return boolean
function mt.DzSetUnitAbilityMissileSpeed(u, abil_id, missile_speed) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityMissileSpeed(u, abil_id) end

---@param u           unit
---@param abil_id     integer
---@param missile_arc real
---@return boolean
function mt.DzSetUnitAbilityMissileArc(u, abil_id, missile_arc) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityMissileArc(u, abil_id) end

---@param u              unit
---@param abil_id        integer
---@param missile_homing boolean
---@return boolean
function mt.DzSetUnitAbilityMissileHoming(u, abil_id, missile_homing) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzGetUnitAbilityMissileHoming(u, abil_id) end

---@param u             unit
---@param abil_id       integer
---@param missile_count integer
---@return boolean
function mt.DzSetUnitAbilityMissileCount(u, abil_id, missile_count) end

---@param u       unit
---@param abil_id integer
---@return integer
function mt.DzGetUnitAbilityMissileCount(u, abil_id) end

---@param u          unit
---@param abil_id    integer
---@param damage     real
---@param max_damage real
---@param atktp      attacktype
---@param dmgtp      damagetype
---@return boolean
function mt.DzSetUnitAbilityMissileDamage(u, abil_id, damage, max_damage, atktp, dmgtp) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityMissileDamage(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityMissileMaxDamage(u, abil_id) end

---@param p        player
---@param key_code integer
---@param is_down  integer
function mt.DzSendKeyboard(p, key_code, is_down) end

---@param p        player
---@param key_code integer
---@param is_down  integer
function mt.DzForceUiKeyboard(p, key_code, is_down) end

---@param p        player
---@param key_code integer
function mt.DzDisableWindowKeyboard(p, key_code) end

---@param p        player
---@param key_code integer
function mt.DzDisableGameUIKeyboard(p, key_code) end

---@param obj widget
---@param x   real
---@param y   real
---@return boolean
function mt.DzUnitCanPlaceAround(obj, x, y) end

---@param x              real
---@param y              real
---@param collision_size real
---@param collision_type integer
---@return boolean
function mt.DzPositionCanPlaceAround(x, y, collision_size, collision_type) end

---@param x real
---@param y real
---@return real
function mt.DzGetTerrainZ(x, y) end

---@param u unit
---@return real
function mt.DzGetUnitZ(u) end

---@param u widget
---@return real
function mt.DzGetUnitOverheadOffset(u) end

---@param frame     integer
---@param is_enable boolean
function mt.DzFrameSetModelEnableWideScreen(frame, is_enable) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzSetUnitAbilityEnable(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzSetUnitAbilityDisable(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzGetUnitAbilityIsDisabled(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@return integer
function mt.DzGetUnitAbilityDisabledCount(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param reach   boolean
---@return boolean
function mt.DzSetUnitAbilityTechReach(u, abil_id, reach) end

---@param u       unit
---@param abil_id integer
---@return boolean
function mt.DzGetUnitAbilityTechReach(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param tip     string
---@return boolean
function mt.DzSetUnitAbilityTechReachTip(u, abil_id, tip) end

---@return integer
function mt.DzAsyncGetCurrentBuildingAbilityId() end

---@return integer
function mt.DzAsyncGetCurrentBuildingUnitId() end

---@param is_unlock boolean
function mt.DzFrameUnlockMouseRectLimit(is_unlock) end

---@param simple_frame integer
---@return boolean
function mt.KKSimpleFrameIsVisible(simple_frame) end

---@return integer
function mt.DzFrameGetChatEditBar() end

---@return integer
function mt.DzGetLocalChatRecipient() end

---@param p         player
---@param msg       string
---@param recipient integer
function mt.DzPlayerSendChat(p, msg, recipient) end

---@param is_enable boolean
function mt.DzEnableHashtableSetNull(is_enable) end

---@param it   item
---@param size real
function mt.DzSetItemCollisionSize(it, size) end

---@param it item
---@return real
function mt.DzGetItemCollisionSize(it) end

---@param u          unit
---@param is_disable boolean
function mt.DzSetUnitDisableLocalOrder(u, is_disable) end

---@param u unit
---@return boolean
function mt.DzGetUnitDisableLocalOrder(u) end

---@param u          unit
---@param is_disable boolean
function mt.DzSetUnitDisableControlOrder(u, is_disable) end

---@param u unit
---@return boolean
function mt.DzGetUnitDisableControlOrder(u) end

---@param u           unit
---@param target_type integer
function mt.DzSetUnitAttack1TargetType(u, target_type) end

---@param u unit
---@return integer
function mt.DzGetUnitAttack1TargetType(u) end

---@param u           unit
---@param target_type integer
function mt.DzSetUnitAttack2TargetType(u, target_type) end

---@param u unit
---@return integer
function mt.DzGetUnitAttack2TargetType(u) end

---@param u           unit
---@param target_type integer
function mt.DzSetUnitAsAttackTargetType(u, target_type) end

---@param u unit
---@return integer
function mt.DzGetUnitAsAttackTargetType(u) end

---@param frame  integer
---@param left   real
---@param bottom real
---@param right  real
---@param top    real
---@param width  real
---@param height real
function mt.DzFrameBindAddHideRect(frame, left, bottom, right, top, width, height) end

---@param frame integer
---@return real
function mt.DzFrameGetRealWidth(frame) end

---@param frame integer
---@return real
function mt.DzFrameGetRealHeight(frame) end

---@param u           unit
---@param abil_id     integer
---@param add_abil_id integer
---@return boolean
function mt.DzSetUnitAbilitySpellBookAddAbility(u, abil_id, add_abil_id) end

---@param u              unit
---@param abil_id        integer
---@param remove_abil_id integer
---@return boolean
function mt.DzSetUnitAbilitySpellBookRemoveAbility(u, abil_id, remove_abil_id) end

---@param command_button integer
---@return integer
function mt.KKCommandButtonGetAbilityId(command_button) end

---@param command_button integer
---@return integer
function mt.KKCommandButtonGetOrderId(command_button) end

function mt.DzFixUnitEventMemoryLeak() end

---@param u unit
---@return real
function mt.DzGetUnitPojectileLaunchX(u) end

---@param u unit
---@return real
function mt.DzGetUnitPojectileLaunchY(u) end

---@param u unit
---@return real
function mt.DzGetUnitPojectileLaunchZ(u) end

---@param source      unit
---@param target      widget
---@param model       string
---@param team_color  integer
---@param color       integer
---@param x           real
---@param y           real
---@param z           real
---@param scale       real
---@param speed       real
---@param attack_type attacktype
---@param damage_type damagetype
---@param weapon_type weapontype
---@param damage      real
---@param arc         real
---@param homing      boolean
---@param can_miss    boolean
---@param never_miss  boolean
---@param attack      boolean
---@param flags       integer
---@return boolean
function mt.DzLaunchMissile(source, target, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, homing, can_miss, never_miss, attack,
                            flags)
end

---@param source       unit
---@param target       widget
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param arc          real
---@param homing       boolean
---@param can_miss     boolean
---@param never_miss   boolean
---@param attack       boolean
---@param flags        integer
---@param target_flags integer
---@param target_count integer
---@param bounce_range real
---@param damage_loss  real
---@return boolean
function mt.DzLaunchMissileBounce(source, target, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, homing, can_miss, never_miss,
                                  attack, flags, target_flags, target_count, bounce_range, damage_loss)
end

---@param source       unit
---@param target       widget
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param arc          real
---@param homing       boolean
---@param can_miss     boolean
---@param never_miss   boolean
---@param attack       boolean
---@param flags        integer
---@param target_flags integer
---@param damage_loss  real
---@param distance     real
---@param range        real
---@return boolean
function mt.DzLaunchMissileLine(source, target, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, homing, can_miss, never_miss,
                                attack, flags, target_flags, damage_loss, distance, range)
end

---@param source       unit
---@param target       widget
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param arc          real
---@param homing       boolean
---@param can_miss     boolean
---@param never_miss   boolean
---@param attack       boolean
---@param flags        integer
---@param target_flags integer
---@param half_factor  real
---@param quar_factor  real
---@param full_area    real
---@param half_area    real
---@param quar_area    real
---@return boolean
function mt.DzLaunchMissileSplash(source, target, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, homing, can_miss, never_miss,
                                  attack, flags, target_flags, half_factor, quar_factor, full_area, half_area, quar_area)
end

---@param source       unit
---@param target       widget
---@param target_x     real
---@param target_y     real
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param arc          real
---@param attack       boolean
---@param flags        integer
---@param min_distance real
---@param target_flags integer
---@param half_factor  real
---@param quar_factor  real
---@param full_area    real
---@param half_area    real
---@param quar_area    real
---@return boolean
function mt.DzLaunchArtillery(source, target, target_x, target_y, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, attack, flags,
                              min_distance, target_flags, half_factor, quar_factor, full_area, half_area, quar_area)
end

---@param source       unit
---@param target       widget
---@param target_x     real
---@param target_y     real
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param arc          real
---@param attack       boolean
---@param flags        integer
---@param min_distance real
---@param target_flags integer
---@param half_factor  real
---@param quar_factor  real
---@param full_area    real
---@param half_area    real
---@param quar_area    real
---@param damage_loss  real
---@param distance     real
---@param range        real
---@return boolean
function mt.DzLaunchArtilleryLine(source, target, target_x, target_y, model, team_color, color, x, y, z, scale, speed, attack_type, damage_type, weapon_type, damage, arc, attack,
                                  flags, min_distance, target_flags, half_factor, quar_factor, full_area, half_area, quar_area, damage_loss, distance, range)
end

---@param source       unit
---@param model        string
---@param team_color   integer
---@param color        integer
---@param x            real
---@param y            real
---@param z            real
---@param facing       real
---@param distance     real
---@param scale        real
---@param speed        real
---@param attack_type  attacktype
---@param damage_type  damagetype
---@param weapon_type  weapontype
---@param damage       real
---@param flags        integer
---@param target_flags integer
---@param start_radius real
---@param end_radius   real
---@param max_damage   real
---@param buffID       integer
---@return boolean
function mt.DzLaunchMissileCarrionSwarmEx(source, model, team_color, color, x, y, z, facing, distance, scale, speed, attack_type, damage_type, weapon_type, damage, flags,
                                          target_flags, start_radius, end_radius, max_damage, buffID)
end

---@param whichUnit unit
---@param killer    unit
---@return boolean
function mt.DzKillUnit(whichUnit, killer) end

---@param whichUnit unit
---@param x         real
---@param y         real
---@return boolean
function mt.DzSetUnitXY(whichUnit, x, y) end

---@param whichUnit           unit
---@param old_id              integer
---@param new_id              integer
---@param update_hero_ability boolean
---@return boolean
function mt.DzSetUnitAbilityEngineeringUpgrade(whichUnit, old_id, new_id, update_hero_ability) end

---@param whichUnit unit
---@param old_id    integer
---@return boolean
function mt.DzSetUnitAbilityEngineeringUpgradeCancel(whichUnit, old_id) end

---@param whichUnit unit
---@param old_id    integer
---@return integer
function mt.DzGetUnitAbilityEngineeringUpgradeNewId(whichUnit, old_id) end

---@param whichUnit unit
---@param new_id    integer
---@return integer
function mt.DzGetUnitAbilityEngineeringUpgradeOldId(whichUnit, new_id) end

---@param u       unit
---@param abil_id integer
---@param value   real
---@return boolean
function mt.DzSetUnitAbilityCastTime(u, abil_id, value) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityCastTime(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param value   real
---@return boolean
function mt.DzSetUnitAbilityDuration(u, abil_id, value) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityDuration(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param value   real
---@return boolean
function mt.DzSetUnitAbilityHeroDuration(u, abil_id, value) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityHeroDuration(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param value   real
---@return boolean
function mt.DzSetUnitAbilityCastPoint(u, abil_id, value) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityCastPoint(u, abil_id) end

---@param u       unit
---@param abil_id integer
---@param value   real
---@return boolean
function mt.DzSetUnitAbilityBackSwing(u, abil_id, value) end

---@param u       unit
---@param abil_id integer
---@return real
function mt.DzGetUnitAbilityBackSwing(u, abil_id) end

---@param whichUnit unit
---@param regen     real
---@return boolean
function mt.DzSetUnitLifeRegen(whichUnit, regen) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitLifeRegen(whichUnit) end

---@param whichUnit unit
---@param regen     real
---@return boolean
function mt.DzSetUnitManaRegen(whichUnit, regen) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitManaRegen(whichUnit) end

---@param whichUnit        unit
---@param speed            real
---@param ignore_polymorph boolean
---@return boolean
function mt.DzSetUnitMinSpeed(whichUnit, speed, ignore_polymorph) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitMinSpeed(whichUnit) end

---@param whichUnit        unit
---@param speed            real
---@param ignore_polymorph boolean
---@return boolean
function mt.DzSetUnitMaxSpeed(whichUnit, speed, ignore_polymorph) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitMaxSpeed(whichUnit) end

---@param whichUnit  unit
---@param cast_point real
---@return boolean
function mt.DzSetUnitCastPoint(whichUnit, cast_point) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitCastPoint(whichUnit) end

---@param whichUnit  unit
---@param back_swing real
---@return boolean
function mt.DzSetUnitBackSwing(whichUnit, back_swing) end

---@param whichUnit unit
---@return real
function mt.DzGetUnitBackSwing(whichUnit) end

---@param whichUnit    unit
---@param index        integer
---@param target_count integer
---@return boolean
function mt.DzSetUnitAttackTargetCount(whichUnit, index, target_count) end

---@param whichUnit unit
---@param index     integer
---@return integer
function mt.DzGetUnitAttackTargetCount(whichUnit, index) end

---@param whichUnit          unit
---@param attribute          integer
---@param keep_primary_bonus boolean
---@return boolean
function mt.DzSetHeroPrimaryAttributeType(whichUnit, attribute, keep_primary_bonus) end

---@param whichUnit unit
---@return integer
function mt.DzGetHeroPrimaryAttributeType(whichUnit) end

---@param whichUnit unit
---@param attribute integer
---@return boolean
function mt.DzSetHeroPrimaryAttribute(whichUnit, attribute) end

---@param whichUnit     unit
---@param include_bonus boolean
---@return integer
function mt.DzGetHeroPrimaryAttribute(whichUnit, include_bonus) end

---@param whichUnit          unit
---@param attreibute         integer
---@param value              real
---@param keep_current_bonus boolean
---@return boolean
function mt.DzSetHeroPrimaryAttributePlus(whichUnit, attreibute, value, keep_current_bonus) end

---@param whichUnit unit
---@param attribute integer
---@return real
function mt.DzGetHeroPrimaryAttributePlus(whichUnit, attribute) end

function mt.DzDisableAttackSpeedLimit() end

---@param min_factor real
---@param max_factor real
function mt.DzSetMinMaxAttackSpeedFactor(min_factor, max_factor) end

---@param is_enable boolean
function mt.DzSetMoveSpeedBonusesStack(is_enable) end

---@param building_min    real
---@param building_max    real
---@param unit_min        real
---@param unit_max        real
---@param GC_building_min real
---@param GC_building_max real
---@param GC_unit_min     real
---@param GC_unit_max     real
---@param harvest_min     real
---@param windwalk_max    real
function mt.DzSetGlobalUnitMinMaxMoveSpeed(building_min, building_max, unit_min, unit_max, GC_building_min, GC_building_max, GC_unit_min, GC_unit_max, harvest_min, windwalk_max) end

---@param whichHashtable hashtable
---@param parentKey      integer
---@param childKey       integer
---@param handleId       integer
---@return boolean
function mt.DzSaveHandleId(whichHashtable, parentKey, childKey, handleId) end

---@param whichHashtable hashtable
---@param parentKey      integer
---@param childKey       integer
---@param handleId       integer
---@param handleType     integer
---@return boolean
function mt.DzSaveHandleIdEx(whichHashtable, parentKey, childKey, handleId, handleType) end

---@param whichHashtable hashtable
---@param parentKey      integer
---@param childKey       integer
---@return integer
function mt.DzLoadHandleId(whichHashtable, parentKey, childKey) end

---@param maxCount integer
function mt.DzSetHashtableLimit(maxCount) end

function mt.DzDisableRemoveExtraDeadHero() end

---@param whichPlayer player
---@param limit1      integer
---@param limit2      integer
---@param limit3      integer
---@param limit4      integer
---@return boolean
function mt.DzSetPlayerPathFindingLimit(whichPlayer, limit1, limit2, limit3, limit4) end

---@param value integer
function mt.DzSetGameConstantFoodCeiling(value) end

function mt.DzDisableLoadingPressAKey() end

---@param whichMultiboard multiboard
---@return integer
function mt.DzMultiboardGetFrame(whichMultiboard) end

---@param whichTimerDialog timerdialog
---@return integer
function mt.DzTimerDialogGetFrame(whichTimerDialog) end

---@param whichFrame integer
---@param offsetX    real
---@param offsetY    real
---@param color      integer
---@return boolean
function mt.DzFrameAddTextShadow(whichFrame, offsetX, offsetY, color) end

---@param whichFrame integer
---@param count      integer
---@return boolean
function mt.DzFrameDuplicateTextShadow(whichFrame, count) end

---@param showAbility boolean
---@param showItem    boolean
function mt.DzSetCommandButtonShowCooldown(showAbility, showItem) end

---@param showAbility boolean
---@param showItem    boolean
function mt.DzSetCommandButtonShowHotkey(showAbility, showItem) end

---@param filepath string
function mt.DzSetCommandButtonHotkeyBackground(filepath) end

---@return dzeffectgroup
function mt.DzEffectGroupCreate() end

---@param whichEffectGroup dzeffectgroup
---@return integer
function mt.DzEffectGroupGetSize(whichEffectGroup) end

---@param whichEffectGroup dzeffectgroup
---@param index            integer
---@return effect
function mt.DzEffectGroupAt(whichEffectGroup, index) end

---@param whichEffectGroup dzeffectgroup
---@return integer
function mt.DzEffectGroupClear(whichEffectGroup) end

---@param whichEffectGroup dzeffectgroup
---@param whichEffect      effect
---@param allowDuplicate   boolean
---@return integer
function mt.DzEffectGroupAdd(whichEffectGroup, whichEffect, allowDuplicate) end

---@param whichEffectGroup dzeffectgroup
---@param whichEffect      effect
---@param firstOnly        boolean
---@return boolean
function mt.DzEffectGroupRemove(whichEffectGroup, whichEffect, firstOnly) end

---@param whichEffectGroup dzeffectgroup
---@param x                real
---@param y                real
---@param range            real
---@param clear            boolean
---@param allowDuplicate   boolean
---@return integer
function mt.DzEffectGroupEnumRange(whichEffectGroup, x, y, range, clear, allowDuplicate) end

---@param whichEffectGroup dzeffectgroup
---@param whichRect        rect
---@param clear            boolean
---@param allowDuplicate   boolean
---@return integer
function mt.DzEffectGroupEnumRect(whichEffectGroup, whichRect, clear, allowDuplicate) end

---@param whichEffectGroup dzeffectgroup
---@param whichEffect      effect
---@return boolean
function mt.DzEffectGroupContains(whichEffectGroup, whichEffect) end

---@param whichEffectGroup dzeffectgroup
---@return boolean
function mt.DzEffectGroupDestroy(whichEffectGroup) end

---@return effect
function mt.DzGetEnumEffect() end

---@param whichEffectGroup dzeffectgroup
---@param callback         code
---@return integer
function mt.DzForEffectGroup(whichEffectGroup, callback) end

---@param handleID integer
---@return dzeffectgroup
function mt.DzHandle2EffectGroup(handleID) end

---@param table     hashtable
---@param parentKey integer
---@param childKey  integer
---@param g         dzeffectgroup
---@return boolean
function mt.SaveDzEffectGroupHandle(table, parentKey, childKey, g) end

---@param table     hashtable
---@param parentKey integer
---@param childKey  integer
---@return dzeffectgroup
function mt.LoadDzEffectGroupHandle(table, parentKey, childKey) end

---@param whichEffect effect
---@return boolean
function mt.DzUpdateEffectSmartPosition(whichEffect) end

---@param whichEffect effect
---@return boolean
function mt.DzRemoveEffect(whichEffect) end

---@param whichEffect effect
---@param time        real
---@return boolean
function mt.DzRemoveEffectTimed(whichEffect, time) end

---@param whichEffect effect
---@param flag        boolean
---@return boolean
function mt.DzSetEffectAlwaysRender(whichEffect, flag) end

---@param whichEffect effect
---@param time        real
---@return boolean
function mt.DzDieEffectTimed(whichEffect, time) end

---@param whichEffect effect
---@param flag        boolean
---@return boolean
function mt.DzSetEffectGroupBlacklist(whichEffect, flag) end

---@param whichEffect effect
---@param scaleX      real
---@param scaleY      real
---@param scaleZ      real
---@return boolean
function mt.DzSetEffectAttachedModelScale(whichEffect, scaleX, scaleY, scaleZ) end

---@param frame  integer
---@param scaleX real
---@param scaleY real
---@param scaleZ real
---@return boolean
function mt.DzFrameSetAttachedModelScale(frame, scaleX, scaleY, scaleZ) end

---@param whichEffect effect
function mt.DzEffectReplayBirth(whichEffect) end

return mt
