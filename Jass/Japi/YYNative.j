native EXNetConsume                 takes player p,integer consume returns boolean
native EXNetCommonConsume           takes player p,integer consume returns boolean
native EXGetPlayerRealName          takes player p returns string
native EXNetUseItem                 takes player player_id,string itemid,integer amount returns boolean
native EXNetGetTime                 takes nothing returns string
native EXNetStatRemoteData          takes integer player_id, string key ,string value returns boolean
native EXNetSaveRemoteData          takes integer player_id, string Key ,string value returns boolean
native EXNetLoadRemoteData          takes integer player_id, string Key returns boolean
native EXNetIsYYHighLadder          takes nothing returns boolean
native EXIsOversea                  takes nothing returns boolean
native EXNetBit32And                takes integer v1, integer v2 returns integer
native EXNetBit32Or                 takes integer v1, integer v2 returns integer
native EXNetGetYYAssistantValue     takes string key returns integer
native EXSetLanguage                takes integer i returns integer
native EXTranslateString            takes string s returns string
native EXGetGamePlaySecs            takes player p returns integer
native EXAppealRandomSeed           takes nothing returns nothing
native EXIsRandomSeedPrepared       takes nothing returns boolean
native EXGetRandomInteger           takes integer low, integer high returns integer
native EXDestoryRandomSeed          takes nothing returns nothing
native EXInitGameLog                takes string name returns nothing
native EXWriteGameLog               takes integer lv, string txt returns nothing
native EXNetCommonBuyProduct        takes player p, integer productId returns boolean
native EXNetCommonBuyQueryCost      takes integer productId returns integer
native EXNetCommonBuyQueryStatus    takes integer productId returns string
native EXNetCommonBuyQueryItem      takes integer productId returns string
native EXNetCommonBuyQueryItemCount takes integer productId returns integer
native EXNetCommonBuyQueryType      takes integer productId returns integer
native EXNetCommonBuyQueryName      takes integer productId returns string
native EXSendRmtScriptData          takes player p, string eventId, string data returns boolean
native EXTriggerRegisterSyncData    takes trigger t, string eventId returns nothing
native EXGetTriggerSyncData         takes nothing returns string
native EXGetTriggerSyncPlayer       takes nothing returns player
native EXNetCheckRandSavExist       takes player p, string rKey returns boolean
native EXNetGenRandSav              takes player p, string rKey, string gKey returns boolean
native EXNetDelRandSav              takes player p, string rKey returns boolean
native EXNetGetRandSavData          takes player p, string rKey returns integer
native EXNetGetRandSavGroupId       takes player p, string rKey returns string
native EXNetGetRandSavTimestamp     takes player p, string rKey returns integer
native EXNetGetRandSavTriggerLimit  takes player p, string rKey returns integer
native EXNetGetStdSavTriggerLimit   takes player p, string key returns integer
native EXNetGetGlobalSav            takes player p, string key returns string

// YY Hook 的缓存相关数据
native SyncStoredInteger		    takes gamecache cache, string missionKey, string key returns nothing
native SyncStoredReal   		    takes gamecache cache, string missionKey, string key returns nothing
native SyncStoredBoolean		    takes gamecache cache, string missionKey, string key returns nothing
native SyncStoredString 		    takes gamecache cache, string missionKey, string key returns nothing
