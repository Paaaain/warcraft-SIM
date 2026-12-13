---@meta yynative.j

---@class jass.japi
local mt = {}
---@param p       player
---@param consume integer
---@return boolean
function mt.EXNetConsume(p, consume) end

---@param p       player
---@param consume integer
---@return boolean
function mt.EXNetCommonConsume(p, consume) end

---@param p player
---@return string
function mt.EXGetPlayerRealName(p) end

---@param player_id player
---@param itemid    string
---@param amount    integer
---@return boolean
function mt.EXNetUseItem(player_id, itemid, amount) end

---@return string
function mt.EXNetGetTime() end

---@param player_id integer
---@param key       string
---@param value     string
---@return boolean
function mt.EXNetStatRemoteData(player_id, key, value) end

---@param player_id integer
---@param Key       string
---@param value     string
---@return boolean
function mt.EXNetSaveRemoteData(player_id, Key, value) end

---@param player_id integer
---@param Key       string
---@return boolean
function mt.EXNetLoadRemoteData(player_id, Key) end

---@return boolean
function mt.EXNetIsYYHighLadder() end

---@return boolean
function mt.EXIsOversea() end

---@param v1 integer
---@param v2 integer
---@return integer
function mt.EXNetBit32And(v1, v2) end

---@param v1 integer
---@param v2 integer
---@return integer
function mt.EXNetBit32Or(v1, v2) end

---@param key string
---@return integer
function mt.EXNetGetYYAssistantValue(key) end

---@param i integer
---@return integer
function mt.EXSetLanguage(i) end

---@param s string
---@return string
function mt.EXTranslateString(s) end

---@param p player
---@return integer
function mt.EXGetGamePlaySecs(p) end

function mt.EXAppealRandomSeed() end

---@return boolean
function mt.EXIsRandomSeedPrepared() end

---@param low  integer
---@param high integer
---@return integer
function mt.EXGetRandomInteger(low, high) end

function mt.EXDestoryRandomSeed() end

---@param name string
function mt.EXInitGameLog(name) end

---@param lv  integer
---@param txt string
function mt.EXWriteGameLog(lv, txt) end

---@param p         player
---@param productId integer
---@return boolean
function mt.EXNetCommonBuyProduct(p, productId) end

---@param productId integer
---@return integer
function mt.EXNetCommonBuyQueryCost(productId) end

---@param productId integer
---@return string
function mt.EXNetCommonBuyQueryStatus(productId) end

---@param productId integer
---@return string
function mt.EXNetCommonBuyQueryItem(productId) end

---@param productId integer
---@return integer
function mt.EXNetCommonBuyQueryItemCount(productId) end

---@param productId integer
---@return integer
function mt.EXNetCommonBuyQueryType(productId) end

---@param productId integer
---@return string
function mt.EXNetCommonBuyQueryName(productId) end

---@param p       player
---@param eventId string
---@param data    string
---@return boolean
function mt.EXSendRmtScriptData(p, eventId, data) end

---@param t       trigger
---@param eventId string
function mt.EXTriggerRegisterSyncData(t, eventId) end

---@return string
function mt.EXGetTriggerSyncData() end

---@return player
function mt.EXGetTriggerSyncPlayer() end

---@param p    player
---@param rKey string
---@return boolean
function mt.EXNetCheckRandSavExist(p, rKey) end

---@param p    player
---@param rKey string
---@param gKey string
---@return boolean
function mt.EXNetGenRandSav(p, rKey, gKey) end

---@param p    player
---@param rKey string
---@return boolean
function mt.EXNetDelRandSav(p, rKey) end

---@param p    player
---@param rKey string
---@return integer
function mt.EXNetGetRandSavData(p, rKey) end

---@param p    player
---@param rKey string
---@return string
function mt.EXNetGetRandSavGroupId(p, rKey) end

---@param p    player
---@param rKey string
---@return integer
function mt.EXNetGetRandSavTimestamp(p, rKey) end

---@param p    player
---@param rKey string
---@return integer
function mt.EXNetGetRandSavTriggerLimit(p, rKey) end

---@param p   player
---@param key string
---@return integer
function mt.EXNetGetStdSavTriggerLimit(p, key) end

---@param p   player
---@param key string
---@return string
function mt.EXNetGetGlobalSav(p, key) end

---@param cache      gamecache
---@param missionKey string
---@param key        string
function mt.SyncStoredInteger(cache, missionKey, key) end

---@param cache      gamecache
---@param missionKey string
---@param key        string
function mt.SyncStoredReal(cache, missionKey, key) end

---@param cache      gamecache
---@param missionKey string
---@param key        string
function mt.SyncStoredBoolean(cache, missionKey, key) end

---@param cache      gamecache
---@param missionKey string
---@param key        string
function mt.SyncStoredString(cache, missionKey, key) end

return mt
