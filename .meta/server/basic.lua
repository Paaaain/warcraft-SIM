---@meta _G

---@alias ErrorCode
---| 0      # 正常
---| 1      # 未知错误
---| 2      # 房间不存在
---| 3      # 玩家不存在
---| 4      # 事件 Key   长度不符合规范
---| 5      # 事件 Key   内容不符合规范
---| 6      # 事件 Value 长度不符合规范
---| 7      # 事件 Value 内容不符合规范
---| 8      # 存档 Key   长度不符合规范
---| 9      # 存档 Value 长度不符合规范
---| 10     # 文本内容超过限制
---| 11     # 脚本存档超过长度限制
---| 1259   # 商城道具数量不足
---| 10133  # 没有商城道具
---| 100001 # 存档初始化失败(获取存档时返回)
---| 100002 # Lua 参数长度错误
---| 100003 # Lua 参数类型错误
---| 100004 # Lua 玩家索引超出范围错误

---@alias EventCallBack fun(eventId: integer, eventName: string, content: string , playerIndex: integer)

---@alias EventName string
---| "_roomloaded"  # 房间加载完成
---| "_roomover"    # 房间结束
---| "_playerexit"  # 玩家退出
---| "_playerleave" # 玩家暂时离开游戏
---| "_playerjoin"  # 玩家重新加入游戏
---| "_rdata"       # 当脚本调用MsSetReadArchiv时候，将会触发可读存档更新事件
---| "_citemret"    # 当脚本调用MsConsumeItem时候，将会触发道具消耗结果返回
---| "_mlroomfail"  # 当云脚本启动失败后（即脚本还没有进入到运行状态后），则发送失败事件 游戏逻辑自动进行决定是否退出游戏
---| "_yyuseitem"   # 当脚本调用YYUseItem时，将会触发道具使用事件

---@param eventName EventName
---@param callback  EventCallBack
function _G.RegisterEvent(eventName, callback) end

---@param eventId integer
function _G.UnregisterEvent(eventId) end

---@param playerIndex integer
---@return            string playerName
function _G.MsGetPlayerName(playerIndex) end

---@param playerIndex integer
---@return            integer mapLevel
function _G.MsGetPlayerMapLevel(playerIndex) end

---@param playerIndex integer
---@return            integer mapExp
function _G.MsGetPlayerMapExp(playerIndex) end

---@param playerIndex integer
---@return            integer playedTime (in seconds)
function _G.MsGetPlayedTime(playerIndex) end

---@param playerIndex integer
---@return            integer playedTime (in seconds)
function _G.MsGetTestPlayTime(playerIndex) end

---@param playerIndex integer
---@return            integer playedCount
function _G.MsGetPlayedCount(playerIndex) end

---@return integer roomStart
function _G.MsGetRoomStartTs() end

---@return integer roomLoaded
function _G.MsGetRoomLoadedTs() end

---@return integer roomGameTime (in seconds)
function _G.MsGetRoomGameTime() end

---@return integer roomPlayerCount
function _G.MsGetRoomPlayerCount() end

---@return integer roomModeId
function _G.MsGetRoomModeId() end

---@param playerIndex integer
---@param itemId      string
---@return            integer itemCount
function _G.MsGetPlayerItem(playerIndex, itemId) end

---@param playerIndex integer
---@param itemInfo    string -- JSON string: '{"key1": 1, "key2": 1}'
---@return            integer trans_id
function _G.MsConsumeItem(playerIndex, itemInfo) end

---@param playerIndex integer
---@return              string scriptArchive
function _G.MsGetScriptArchive(playerIndex) end

---@param playerIndex   integer
---@param scriptArchive string
---@param scriptLength  integer
---@return              ErrorCode status
function _G.MsSaveScriptArchive(playerIndex, scriptArchive, scriptLength) end

---@param playerIndex integer
---@param archiveKey  string
---@return            string? archiveValue
function _G.MsGetCommonArchive(playerIndex, archiveKey) end

---@param playerIndex integer
---@param archiveKey  string
---@return            string? archiveValue
function _G.MsGetReadArchive(playerIndex, archiveKey) end

---@param playerIndex  integer
---@param archiveKey   string
---@param archiveValue string
---@return             ErrorCode status
function _G.MsSetReadArchive(playerIndex, archiveKey, archiveValue) end

---@param playerIndex integer
---@param archiveKey  string
---@return            string archiveValue
function _G.MsGetCfgArchive(playerIndex, archiveKey) end

---@param index     integer
---@param eventName EventName
---@param content   string
---@return          ErrorCode status
function _G.MsSendMlEvent(index, eventName, content) end

---@param playerIndex integer
---@param eventName   EventName
---@param content     string
---@return            ErrorCode status
function _G.MsSendMlEvent(playerIndex, eventName, content) end

---@param playerIndex integer
---@param reason      string
---@return            ErrorCode status
function _G.MsEnd(playerIndex, reason) end

---@param configKey string
---@return          string    configValue
---@return          ErrorCode status
function _G.YYGetGameCfg(configKey) end

---@param playerIndex integer
---@param itemId      integer
---@param itemCount   integer
function _G.YYUseItem(playerIndex, itemId, itemCount) end

---@param playerIndex integer
---@param itemId      integer
---@return            integer   itemCount
---@return            ErrorCode status
function _G.YYGetItem(playerIndex, itemId) end

---@param playerIndex integer
---@param itemId      integer
---@return            integer   isHave @ 1: 有该道具，0: 没有该道具
---@return            integer   status
function _G.YYGetStatus(playerIndex, itemId) end

---@param playerIndex integer
---@return            string?   scriptArchive
---@return            ErrorCode status
function _G.YYGetArchive(playerIndex) end

---@param playerIndex  integer
---@param key          string
---@param value        string
---@return             ErrorCode status
function _G.YYSaveArchive(playerIndex, key, value) end

---@alias Array<T>  {[integer]:T}
---@alias Object<T> {[string]:T}
---@alias Record<T> {[T]:boolean}
---@alias float     number

return _G
