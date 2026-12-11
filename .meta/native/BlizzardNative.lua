---@meta blizzardnative.j

---@class jass.japi
local mt = {}

---@return real
function mt.DzGetMouseTerrainX() end

---@return real
function mt.DzGetMouseTerrainY() end

---@return real
function mt.DzGetMouseTerrainZ() end

---@return boolean
function mt.DzIsMouseOverUI() end

---@return integer
function mt.DzGetMouseX() end

---@return integer
function mt.DzGetMouseY() end

---@return integer
function mt.DzGetMouseXRelative() end

---@return integer
function mt.DzGetMouseYRelative() end

---@param x integer
---@param y integer
function mt.DzSetMousePos(x, y) end

---@param trig   trigger
---@param btn    integer
---@param status integer
---@param sync   boolean
---@param func   string
function mt.DzTriggerRegisterMouseEvent(trig, btn, status, sync, func) end

---@param trig       trigger
---@param btn        integer
---@param status     integer
---@param sync       boolean
---@param funcHandle code
function mt.DzTriggerRegisterMouseEventByCode(trig, btn, status, sync, funcHandle) end

---@param trig   trigger
---@param key    integer
---@param status integer
---@param sync   boolean
---@param func   string
function mt.DzTriggerRegisterKeyEvent(trig, key, status, sync, func) end

---@param trig       trigger
---@param key        integer
---@param status     integer
---@param sync       boolean
---@param funcHandle code
function mt.DzTriggerRegisterKeyEventByCode(trig, key, status, sync, funcHandle) end

---@param trig trigger
---@param sync boolean
---@param func string
function mt.DzTriggerRegisterMouseWheelEvent(trig, sync, func) end

---@param trig       trigger
---@param sync       boolean
---@param funcHandle code
function mt.DzTriggerRegisterMouseWheelEventByCode(trig, sync, funcHandle) end

---@param trig trigger
---@param sync boolean
---@param func string
function mt.DzTriggerRegisterMouseMoveEvent(trig, sync, func) end

---@param trig       trigger
---@param sync       boolean
---@param funcHandle code
function mt.DzTriggerRegisterMouseMoveEventByCode(trig, sync, funcHandle) end

---@return integer
function mt.DzGetTriggerKey() end

---@return integer
function mt.DzGetWheelDelta() end

---@param iKey integer
---@return boolean
function mt.DzIsKeyDown(iKey) end

---@return player
function mt.DzGetTriggerKeyPlayer() end

---@return integer
function mt.DzGetWindowWidth() end

---@return integer
function mt.DzGetWindowHeight() end

---@return integer
function mt.DzGetWindowX() end

---@return integer
function mt.DzGetWindowY() end

---@param trig trigger
---@param sync boolean
---@param func string
function mt.DzTriggerRegisterWindowResizeEvent(trig, sync, func) end

---@param trig       trigger
---@param sync       boolean
---@param funcHandle code
function mt.DzTriggerRegisterWindowResizeEventByCode(trig, sync, funcHandle) end

---@return boolean
function mt.DzIsWindowActive() end

---@param d destructable
---@param x real
---@param y real
function mt.DzDestructablePosition(d, x, y) end

---@param whichUnit unit
---@param x         real
---@param y         real
function mt.DzSetUnitPosition(whichUnit, x, y) end

---@param funcName string
function mt.DzExecuteFunc(funcName) end

---@return unit
function mt.DzGetUnitUnderMouse() end

---@param whichUnit unit
---@param path      string
---@param texId     integer
function mt.DzSetUnitTexture(whichUnit, path, texId) end

---@param address integer
---@param value   real
function mt.DzSetMemory(address, value) end

---@param whichUnit unit
---@param id        integer
function mt.DzSetUnitID(whichUnit, id) end

---@param whichUnit unit
---@param path      string
function mt.DzSetUnitModel(whichUnit, path) end

---@param map string
function mt.DzSetWar3MapMap(map) end

---@return string
function mt.DzGetLocale() end

---@param whichUnit unit
---@param level     integer
---@return integer
function mt.DzGetUnitNeededXP(whichUnit, level) end

---@param trig   trigger
---@param prefix string
---@param server boolean
function mt.DzTriggerRegisterSyncData(trig, prefix, server) end

---@param prefix string
---@param data   string
function mt.DzSyncData(prefix, data) end

---@return string
function mt.DzGetTriggerSyncPrefix() end

---@return string
function mt.DzGetTriggerSyncData() end

---@return player
function mt.DzGetTriggerSyncPlayer() end

---@param prefix  string
---@param data    string
---@param dataLen integer
function mt.DzSyncBuffer(prefix, data, dataLen) end

---@param prefix string
---@param data   string
function mt.DzSyncDataImmediately(prefix, data) end

function mt.DzFrameHideInterface() end

---@param upperHeight  real
---@param bottomHeight real
function mt.DzFrameEditBlackBorders(upperHeight, bottomHeight) end

---@return integer
function mt.DzFrameGetPortrait() end

---@return integer
function mt.DzFrameGetMinimap() end

---@param row    integer
---@param column integer
---@return integer
function mt.DzFrameGetCommandBarButton(row, column) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetHeroBarButton(buttonId) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetHeroHPBar(buttonId) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetHeroManaBar(buttonId) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetItemBarButton(buttonId) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetMinimapButton(buttonId) end

---@param buttonId integer
---@return integer
function mt.DzFrameGetUpperButtonBarButton(buttonId) end

---@return integer
function mt.DzFrameGetTooltip() end

---@return integer
function mt.DzFrameGetChatMessage() end

---@return integer
function mt.DzFrameGetUnitMessage() end

---@return integer
function mt.DzFrameGetTopMessage() end

---@param r integer
---@param g integer
---@param b integer
---@param a integer
---@return integer
function mt.DzGetColor(r, g, b, a) end

---@param func string
function mt.DzFrameSetUpdateCallback(func) end

---@param funcHandle code
function mt.DzFrameSetUpdateCallbackByCode(funcHandle) end

---@param frame  integer
---@param enable boolean
function mt.DzFrameShow(frame, enable) end

---@param frame  string
---@param parent integer
---@param id     integer
---@return integer
function mt.DzCreateFrame(frame, parent, id) end

---@param frame  string
---@param parent integer
---@param id     integer
---@return integer
function mt.DzCreateSimpleFrame(frame, parent, id) end

---@param frame integer
function mt.DzDestroyFrame(frame) end

---@param fileName string
function mt.DzLoadToc(fileName) end

---@param frame         integer
---@param point         integer
---@param relativeFrame integer
---@param relativePoint integer
---@param x             real
---@param y             real
function mt.DzFrameSetPoint(frame, point, relativeFrame, relativePoint, x, y) end

---@param frame integer
---@param point integer
---@param x     real
---@param y     real
function mt.DzFrameSetAbsolutePoint(frame, point, x, y) end

---@param frame integer
function mt.DzFrameClearAllPoints(frame) end

---@param name   integer
---@param enable boolean
function mt.DzFrameSetEnable(name, enable) end

---@param frame   integer
---@param eventId integer
---@param func    string
---@param sync    boolean
function mt.DzFrameSetScript(frame, eventId, func, sync) end

---@param frame      integer
---@param eventId    integer
---@param funcHandle code
---@param sync       boolean
function mt.DzFrameSetScriptByCode(frame, eventId, funcHandle, sync) end

---@param frame      integer
---@param eventId    integer
---@param funcHandle code
---@param sync       boolean
function mt.DzFrameSetScriptBlock(frame, eventId, funcHandle, sync) end

---@param frame    integer
---@param eventId  integer
---@param funcName string
function mt.DzFrameSetScriptAsync(frame, eventId, funcName) end

---@param frame   integer
---@param eventId integer
---@param func    code
function mt.DzFrameSetScriptByCodeAsync(frame, eventId, func) end

---@param frame   integer
---@param eventId integer
---@param func    code
function mt.DzFrameSetScriptBlockAsync(frame, eventId, func) end

---@return player
function mt.DzGetTriggerUIEventPlayer() end

---@return integer
function mt.DzGetTriggerUIEventFrame() end

---@param name string
---@param id   integer
---@return integer
function mt.DzFrameFindByName(name, id) end

---@param name string
---@param id   integer
---@return integer
function mt.DzSimpleFrameFindByName(name, id) end

---@param name string
---@param id   integer
---@return integer
function mt.DzSimpleFontStringFindByName(name, id) end

---@param name string
---@param id   integer
---@return integer
function mt.DzSimpleTextureFindByName(name, id) end

---@return integer
function mt.DzGetGameUI() end

---@param frame integer
function mt.DzClickFrame(frame) end

---@param value real
function mt.DzSetCustomFovFix(value) end

---@param enable boolean
function mt.DzEnableWideScreen(enable) end

---@param frame integer
---@param text  string
function mt.DzFrameSetText(frame, text) end

---@param frame integer
---@return string
function mt.DzFrameGetText(frame) end

---@param frame integer
---@param size  integer
function mt.DzFrameSetTextSizeLimit(frame, size) end

---@param frame integer
---@return integer
function mt.DzFrameGetTextSizeLimit(frame) end

---@param frame integer
---@param color integer
function mt.DzFrameSetTextColor(frame, color) end

---@return integer
function mt.DzGetMouseFocus() end

---@param frame         integer
---@param relativeFrame integer
---@return boolean
function mt.DzFrameSetAllPoints(frame, relativeFrame) end

---@param frame  integer
---@param enable boolean
---@return boolean
function mt.DzFrameSetFocus(frame, enable) end

---@param frame     integer
---@param modelFile string
---@param modelType integer
---@param flag      integer
function mt.DzFrameSetModel(frame, modelFile, modelType, flag) end

---@param frame integer
---@return boolean
function mt.DzFrameGetEnable(frame) end

---@param frame integer
---@param alpha integer
function mt.DzFrameSetAlpha(frame, alpha) end

---@param frame integer
---@return integer
function mt.DzFrameGetAlpha(frame) end

---@param frame    integer
---@param animId   integer
---@param autocast boolean
function mt.DzFrameSetAnimate(frame, animId, autocast) end

---@param frame  integer
---@param offset real
function mt.DzFrameSetAnimateOffset(frame, offset) end

---@param frame   integer
---@param texture string
---@param flag    integer
function mt.DzFrameSetTexture(frame, texture, flag) end

---@param frame integer
---@param scale real
function mt.DzFrameSetScale(frame, scale) end

---@param frame   integer
---@param tooltip integer
function mt.DzFrameSetTooltip(frame, tooltip) end

---@param frame  integer
---@param enable boolean
function mt.DzFrameCageMouse(frame, enable) end

---@param frame integer
---@return real
function mt.DzFrameGetValue(frame) end

---@param frame    integer
---@param minValue real
---@param maxValue real
function mt.DzFrameSetMinMaxValue(frame, minValue, maxValue) end

---@param frame integer
---@param step  real
function mt.DzFrameSetStepValue(frame, step) end

---@param frame integer
---@param value real
function mt.DzFrameSetValue(frame, value) end

---@param frame integer
---@param w     real
---@param h     real
function mt.DzFrameSetSize(frame, w, h) end

---@param frameType string
---@param name      string
---@param parent    integer
---@param template  string
---@param id        integer
---@return integer
function mt.DzCreateFrameByTagName(frameType, name, parent, template, id) end

---@param frame integer
---@param color integer
function mt.DzFrameSetVertexColor(frame, color) end

---@param enable boolean
function mt.DzOriginalUIAutoResetPoint(enable) end

---@param frame    integer
---@param priority integer
function mt.DzFrameSetPriority(frame, priority) end

---@param frame  integer
---@param parent integer
function mt.DzFrameSetParent(frame, parent) end

---@param frame integer
---@return real
function mt.DzFrameGetHeight(frame) end

---@param frame    integer
---@param fileName string
---@param height   real
---@param flag     integer
function mt.DzFrameSetFont(frame, fileName, height, flag) end

---@param frame integer
---@return integer
function mt.DzFrameGetParent(frame) end

---@param frame integer
---@param align integer
function mt.DzFrameSetTextAlignment(frame, align) end

---@param frame integer
---@return string
function mt.DzFrameGetName(frame) end

---@return integer
function mt.DzGetClientWidth() end

---@return integer
function mt.DzGetClientHeight() end

---@param frame integer
---@return boolean
function mt.DzFrameIsVisible(frame) end

---@param frame  integer
---@param enable boolean
function mt.DzSimpleFrameShow(frame, enable) end

---@param frame integer
---@param text  string
function mt.DzFrameAddText(frame, text) end

---@param whichUnit unit
---@param disable   boolean
function mt.DzUnitSilence(whichUnit, disable) end

---@param whichUnit unit
---@param disable   boolean
function mt.DzUnitDisableAttack(whichUnit, disable) end

---@param whichUnit unit
---@param disable   boolean
function mt.DzUnitDisableInventory(whichUnit, disable) end

function mt.DzUpdateMinimap() end

---@param whichUnit   unit
---@param alpha       integer
---@param forceUpdate boolean
function mt.DzUnitChangeAlpha(whichUnit, alpha, forceUpdate) end

---@param whichUnit unit
---@param state     boolean
function mt.DzUnitSetCanSelect(whichUnit, state) end

---@param whichUnit unit
---@param state     boolean
function mt.DzUnitSetTargetable(whichUnit, state) end

---@param cache string
function mt.DzSaveMemoryCache(cache) end

---@return string
function mt.DzGetMemoryCache() end

---@param ratio real
function mt.DzSetSpeed(ratio) end

---@param x        real
---@param y        real
---@param z        real
---@param callback code
---@return boolean
function mt.DzConvertWorldPosition(x, y, z, callback) end

---@return real
function mt.DzGetConvertWorldPositionX() end

---@return real
function mt.DzGetConvertWorldPositionY() end

---@param parent integer
---@param icon   string
---@param name   string
---@param desc   string
---@return integer
function mt.DzCreateCommandButton(parent, icon, name, desc) end

return mt
