---@meta jass.common

---@class handle             :integer|userdata -- * 句柄
---@class frame              :handle           -- * UI 控件帧（JAPI Frame*/DzFrame*）
---@class integer            :number           -- * 整数
---@class real               :number           -- * 实数
---@class code               :function         -- * 代码片段
---@class agent              :handle           -- * 代理
---@class event              :agent            -- * 事件
---@class player             :agent            -- * 玩家
---@class widget             :agent            -- * 物体
---@class unit               :widget           -- * 单位
---@class destructable       :widget           -- * 可破坏物
---@class item               :widget           -- * 物品
---@class ability            :agent            -- * 技能
---@class buff               :ability          -- * 状态
---@class force              :agent            -- * 玩家组
---@class group              :agent            -- * 单位组
---@class trigger            :agent            -- * 触发器
---@class triggercondition   :agent            -- * 触发器-条件
---@class triggeraction      :handle           -- * 触发器-动作
---@class timer              :agent            -- * 计时器
---@class location           :agent            -- * 点
---@class region             :agent            -- * 不规则区域
---@class rect               :agent            -- * 矩形区域
---@class boolexpr           :agent            -- * 条件表达式
---@class sound              :agent            -- * 音效
---@class conditionfunc      :boolexpr         -- * 条件方法
---@class filterfunc         :boolexpr         -- * 过滤方法
---@class unitpool           :handle           -- * 单位池
---@class itempool           :handle           -- * 物品池
---@class race               :handle           -- * 种族
---@class alliancetype       :handle           -- * 联盟类型
---@class racepreference     :handle           -- * 预设种族
---@class gamestate          :handle           -- * 游戏状态
---@class igamestate         :gamestate        -- * 游戏状态-整数
---@class fgamestate         :gamestate        -- * 游戏状态-浮点数
---@class playerstate        :handle           -- * 玩家属性
---@class playerscore        :handle           -- * 玩家分数
---@class playergameresult   :handle           -- * 玩家游戏结果
---@class unitstate          :handle           -- * 单位属性
---@class aidifficulty       :handle           -- * AI难度
---@class eventid            :handle           -- * 事件ID
---@class gameevent          :eventid          -- * 游戏事件
---@class playerevent        :eventid          -- * 玩家事件
---@class playerunitevent    :eventid          -- * 玩家单位事件
---@class unitevent          :eventid          -- * 单位事件
---@class limitop            :eventid          -- * 比较算符
---@class widgetevent        :eventid          -- * 物件事件
---@class dialogevent        :eventid          -- * 对话事件
---@class unittype           :handle           -- * 单位类型
---@class gamespeed          :handle           -- * 游戏速度
---@class gamedifficulty     :handle           -- * 游戏难度
---@class gametype           :handle           -- * 游戏类型
---@class mapflag            :handle           -- * 地图属性
---@class mapvisibility      :handle           -- * 地图可见性
---@class mapsetting         :handle           -- * 地图设置
---@class mapdensity         :handle           -- * 地图密度
---@class mapcontrol         :handle           -- * 玩家控制者类型
---@class playerslotstate    :handle           -- * 玩家槽位状态
---@class volumegroup        :handle           -- * 声道
---@class camerafield        :handle           -- * 镜头属性
---@class camerasetup        :handle           -- * 镜头设置
---@class playercolor        :handle           -- * 玩家颜色
---@class placement          :handle           -- * 出生点放置方式
---@class startlocprio       :handle           -- * 出生点分布优先权
---@class raritycontrol      :handle           -- * 稀有度动画控制
---@class blendmode          :handle           -- * 混合模式
---@class texmapflags        :handle           -- * 贴图标志
---@class effect             :agent            -- * 特效
---@class effecttype         :handle           -- * 特效类型
---@class weathereffect      :handle           -- * 天气效果
---@class terraindeformation :handle           -- * 地形变形
---@class fogstate           :handle           -- * 迷雾状态
---@class fogmodifier        :agent            -- * 迷雾修改器
---@class dialog             :agent            -- * 对话框
---@class button             :agent            -- * 对话框-按钮
---@class quest              :agent            -- * 任务
---@class questitem          :agent            -- * 任务要求
---@class defeatcondition    :agent            -- * 任务失败条件
---@class timerdialog        :agent            -- * 计时器框
---@class leaderboard        :agent            -- * 排行榜
---@class multiboard         :agent            -- * 多面板
---@class multiboarditem     :agent            -- * 多面板项目
---@class trackable          :agent            -- * 可追踪物
---@class gamecache          :agent            -- * 游戏缓存
---@class version            :handle           -- * 版本
---@class itemtype           :handle           -- * 物品类型
---@class texttag            :handle           -- * 文本标签
---@class attacktype         :handle           -- * 攻击类型
---@class damagetype         :handle           -- * 伤害类型
---@class weapontype         :handle           -- * 武器类型
---@class soundtype          :handle           -- * 音效类型
---@class lightning          :handle           -- * 闪电效果
---@class pathingtype        :handle           -- * 路径类型
---@class image              :handle           -- * 图像
---@class ubersplat          :handle           -- * 地表纹理变化
---@class hashtable          :agent            -- * 哈希表

---@meta

---@class jass.common                          -- * common.j 函数
---@field FALSE                                 boolean          @ false                       -- * false
---@field TRUE                                  boolean          @ true                        -- * true
---@field JASS_MAX_ARRAY_SIZE                   integer          @ 8192                        -- * Jass 数组最大 长度
---@field PLAYER_NEUTRAL_PASSIVE                integer          @ 15                          -- * 中立被动玩家 ID
---@field PLAYER_NEUTRAL_AGGRESSIVE             integer          @ 12                          -- * 中立敌对玩家 ID
---@field PLAYER_COLOR_RED                      playercolor      @ ConvertPlayerColor(0)       -- * 玩家颜色 红色
---@field PLAYER_COLOR_BLUE                     playercolor      @ ConvertPlayerColor(1)       -- * 玩家颜色 蓝色
---@field PLAYER_COLOR_CYAN                     playercolor      @ ConvertPlayerColor(2)       -- * 玩家颜色 青色
---@field PLAYER_COLOR_PURPLE                   playercolor      @ ConvertPlayerColor(3)       -- * 玩家颜色 紫色
---@field PLAYER_COLOR_YELLOW                   playercolor      @ ConvertPlayerColor(4)       -- * 玩家颜色 黄色
---@field PLAYER_COLOR_ORANGE                   playercolor      @ ConvertPlayerColor(5)       -- * 玩家颜色 橙色
---@field PLAYER_COLOR_GREEN                    playercolor      @ ConvertPlayerColor(6)       -- * 玩家颜色 绿色
---@field PLAYER_COLOR_PINK                     playercolor      @ ConvertPlayerColor(7)       -- * 玩家颜色 粉色
---@field PLAYER_COLOR_LIGHT_GRAY               playercolor      @ ConvertPlayerColor(8)       -- * 玩家颜色 浅灰色
---@field PLAYER_COLOR_LIGHT_BLUE               playercolor      @ ConvertPlayerColor(9)       -- * 玩家颜色 亮蓝色
---@field PLAYER_COLOR_AQUA                     playercolor      @ ConvertPlayerColor(10)      -- * 玩家颜色 青色
---@field PLAYER_COLOR_BROWN                    playercolor      @ ConvertPlayerColor(11)      -- * 玩家颜色 棕色
---@field RACE_HUMAN                            race             @ ConvertRace(1)              -- * 种族 - 人类
---@field RACE_ORC                              race             @ ConvertRace(2)              -- * 种族 - 兽人
---@field RACE_UNDEAD                           race             @ ConvertRace(3)              -- * 种族 - 亡灵
---@field RACE_NIGHTELF                         race             @ ConvertRace(4)              -- * 种族 - 暗夜精灵
---@field RACE_DEMON                            race             @ ConvertRace(5)              -- * 种族 - 恶魔
---@field RACE_OTHER                            race             @ ConvertRace(7)              -- * 种族 - 其他
---@field PLAYER_GAME_RESULT_VICTORY            playergameresult @ ConvertPlayerGameResult(0)  -- * 玩家游戏结果 胜利
---@field PLAYER_GAME_RESULT_DEFEAT             playergameresult @ ConvertPlayerGameResult(1)  -- * 玩家游戏结果 战败
---@field PLAYER_GAME_RESULT_TIE                playergameresult @ ConvertPlayerGameResult(2)  -- * 玩家游戏结果 平局
---@field PLAYER_GAME_RESULT_NEUTRAL            playergameresult @ ConvertPlayerGameResult(3)  -- * 玩家游戏结果 不确定
---@field ALLIANCE_PASSIVE                      alliancetype     @ ConvertAllianceType(0)      -- * 联盟类型 联盟不侵犯
---@field ALLIANCE_HELP_REQUEST                 alliancetype     @ ConvertAllianceType(1)      -- * 联盟类型 救援请求
---@field ALLIANCE_HELP_RESPONSE                alliancetype     @ ConvertAllianceType(2)      -- * 联盟类型 帮助响应
---@field ALLIANCE_SHARED_XP                    alliancetype     @ ConvertAllianceType(3)      -- * 联盟类型 共享经验
---@field ALLIANCE_SHARED_SPELLS                alliancetype     @ ConvertAllianceType(4)      -- * 联盟类型 魔法锁定
---@field ALLIANCE_SHARED_VISION                alliancetype     @ ConvertAllianceType(5)      -- * 联盟类型 共享视野
---@field ALLIANCE_SHARED_CONTROL               alliancetype     @ ConvertAllianceType(6)      -- * 联盟类型 共享控制权
---@field ALLIANCE_SHARED_ADVANCED_CONTROL      alliancetype     @ ConvertAllianceType(7)      -- * 联盟类型 完全共享单位控制权
---@field ALLIANCE_RESCUABLE                    alliancetype     @ ConvertAllianceType(8)      -- * 联盟类型 可被救援
---@field ALLIANCE_SHARED_VISION_FORCED         alliancetype     @ ConvertAllianceType(9)      -- * 联盟类型 强制共享视野
---@field VERSION_REIGN_OF_CHAOS                version          @ ConvertVersion(0)           -- * 游戏版本 混乱之治
---@field VERSION_FROZEN_THRONE                 version          @ ConvertVersion(1)           -- * 游戏版本 冰封王座
---@field ATTACK_TYPE_NORMAL                    attacktype       @ ConvertAttackType(0)        -- * 攻击类型 普通
---@field ATTACK_TYPE_MELEE                     attacktype       @ ConvertAttackType(1)        -- * 攻击类型 近战
---@field ATTACK_TYPE_PIERCE                    attacktype       @ ConvertAttackType(2)        -- * 攻击类型 穿刺
---@field ATTACK_TYPE_SIEGE                     attacktype       @ ConvertAttackType(3)        -- * 攻击类型 攻城
---@field ATTACK_TYPE_MAGIC                     attacktype       @ ConvertAttackType(4)        -- * 攻击类型 魔法
---@field ATTACK_TYPE_CHAOS                     attacktype       @ ConvertAttackType(5)        -- * 攻击类型 混乱
---@field ATTACK_TYPE_HERO                      attacktype       @ ConvertAttackType(6)        -- * 攻击类型 英雄
---@field DAMAGE_TYPE_UNKNOWN                   damagetype       @ ConvertDamageType(0)        -- * 伤害类型 未知
---@field DAMAGE_TYPE_NORMAL                    damagetype       @ ConvertDamageType(4)        -- * 伤害类型 普通
---@field DAMAGE_TYPE_ENHANCED                  damagetype       @ ConvertDamageType(5)        -- * 伤害类型 强化
---@field DAMAGE_TYPE_FIRE                      damagetype       @ ConvertDamageType(8)        -- * 伤害类型 火焰
---@field DAMAGE_TYPE_COLD                      damagetype       @ ConvertDamageType(9)        -- * 伤害类型 冰冻
---@field DAMAGE_TYPE_LIGHTNING                 damagetype       @ ConvertDamageType(10)       -- * 伤害类型 闪电
---@field DAMAGE_TYPE_POISON                    damagetype       @ ConvertDamageType(11)       -- * 伤害类型 毒药
---@field DAMAGE_TYPE_DISEASE                   damagetype       @ ConvertDamageType(12)       -- * 伤害类型 疾病
---@field DAMAGE_TYPE_DIVINE                    damagetype       @ ConvertDamageType(13)       -- * 伤害类型 神圣
---@field DAMAGE_TYPE_MAGIC                     damagetype       @ ConvertDamageType(14)       -- * 伤害类型 魔法
---@field DAMAGE_TYPE_SONIC                     damagetype       @ ConvertDamageType(15)       -- * 伤害类型 音速
---@field DAMAGE_TYPE_ACID                      damagetype       @ ConvertDamageType(16)       -- * 伤害类型 酸性
---@field DAMAGE_TYPE_FORCE                     damagetype       @ ConvertDamageType(17)       -- * 伤害类型 力量
---@field DAMAGE_TYPE_DEATH                     damagetype       @ ConvertDamageType(18)       -- * 伤害类型 死亡
---@field DAMAGE_TYPE_MIND                      damagetype       @ ConvertDamageType(19)       -- * 伤害类型 精神
---@field DAMAGE_TYPE_PLANT                     damagetype       @ ConvertDamageType(20)       -- * 伤害类型 植物
---@field DAMAGE_TYPE_DEFENSIVE                 damagetype       @ ConvertDamageType(21)       -- * 伤害类型 防御
---@field DAMAGE_TYPE_DEMOLITION                damagetype       @ ConvertDamageType(22)       -- * 伤害类型 破坏
---@field DAMAGE_TYPE_SLOW_POISON               damagetype       @ ConvertDamageType(23)       -- * 伤害类型 慢性毒药
---@field DAMAGE_TYPE_SPIRIT_LINK               damagetype       @ ConvertDamageType(24)       -- * 伤害类型 灵魂锁链
---@field DAMAGE_TYPE_SHADOW_STRIKE             damagetype       @ ConvertDamageType(25)       -- * 伤害类型 暗影突袭
---@field DAMAGE_TYPE_UNIVERSAL                 damagetype       @ ConvertDamageType(26)       -- * 伤害类型 通用
---@field WEAPON_TYPE_WHOKNOWS                  weapontype       @ ConvertWeaponType(0)        -- * 武器声音类型 无
---@field WEAPON_TYPE_METAL_LIGHT_CHOP          weapontype       @ ConvertWeaponType(1)        -- * 武器声音类型 金属轻砍
---@field WEAPON_TYPE_METAL_MEDIUM_CHOP         weapontype       @ ConvertWeaponType(2)        -- * 武器声音类型 金属中砍
---@field WEAPON_TYPE_METAL_HEAVY_CHOP          weapontype       @ ConvertWeaponType(3)        -- * 武器声音类型 金属重砍
---@field WEAPON_TYPE_METAL_LIGHT_SLICE         weapontype       @ ConvertWeaponType(4)        -- * 武器声音类型 金属轻切
---@field WEAPON_TYPE_METAL_MEDIUM_SLICE        weapontype       @ ConvertWeaponType(5)        -- * 武器声音类型 金属中切
---@field WEAPON_TYPE_METAL_HEAVY_SLICE         weapontype       @ ConvertWeaponType(6)        -- * 武器声音类型 金属重切
---@field WEAPON_TYPE_METAL_MEDIUM_BASH         weapontype       @ ConvertWeaponType(7)        -- * 武器声音类型 金属中击
---@field WEAPON_TYPE_METAL_HEAVY_BASH          weapontype       @ ConvertWeaponType(8)        -- * 武器声音类型 金属重击
---@field WEAPON_TYPE_METAL_MEDIUM_STAB         weapontype       @ ConvertWeaponType(9)        -- * 武器声音类型 金属中刺
---@field WEAPON_TYPE_METAL_HEAVY_STAB          weapontype       @ ConvertWeaponType(10)       -- * 武器声音类型 金属重刺
---@field WEAPON_TYPE_WOOD_LIGHT_SLICE          weapontype       @ ConvertWeaponType(11)       -- * 武器声音类型 木头轻切
---@field WEAPON_TYPE_WOOD_MEDIUM_SLICE         weapontype       @ ConvertWeaponType(12)       -- * 武器声音类型 木头中切
---@field WEAPON_TYPE_WOOD_HEAVY_SLICE          weapontype       @ ConvertWeaponType(13)       -- * 武器声音类型 木头重切
---@field WEAPON_TYPE_WOOD_LIGHT_BASH           weapontype       @ ConvertWeaponType(14)       -- * 武器声音类型 木头轻击
---@field WEAPON_TYPE_WOOD_MEDIUM_BASH          weapontype       @ ConvertWeaponType(15)       -- * 武器声音类型 木头中击
---@field WEAPON_TYPE_WOOD_HEAVY_BASH           weapontype       @ ConvertWeaponType(16)       -- * 武器声音类型 木头重击
---@field WEAPON_TYPE_WOOD_LIGHT_STAB           weapontype       @ ConvertWeaponType(17)       -- * 武器声音类型 木头轻刺
---@field WEAPON_TYPE_WOOD_MEDIUM_STAB          weapontype       @ ConvertWeaponType(18)       -- * 武器声音类型 木头中刺
---@field WEAPON_TYPE_CLAW_LIGHT_SLICE          weapontype       @ ConvertWeaponType(19)       -- * 武器声音类型 利爪轻切
---@field WEAPON_TYPE_CLAW_MEDIUM_SLICE         weapontype       @ ConvertWeaponType(20)       -- * 武器声音类型 利爪中切
---@field WEAPON_TYPE_CLAW_HEAVY_SLICE          weapontype       @ ConvertWeaponType(21)       -- * 武器声音类型 利爪重切
---@field WEAPON_TYPE_AXE_MEDIUM_CHOP           weapontype       @ ConvertWeaponType(22)       -- * 武器声音类型 斧头中砍
---@field WEAPON_TYPE_ROCK_HEAVY_BASH           weapontype       @ ConvertWeaponType(23)       -- * 武器声音类型 岩石重击
---@field PATHING_TYPE_ANY                      pathingtype      @ ConvertPathingType(0)       -- * 路径类型 任何
---@field PATHING_TYPE_WALKABILITY              pathingtype      @ ConvertPathingType(1)       -- * 路径类型 可通行地面
---@field PATHING_TYPE_FLYABILITY               pathingtype      @ ConvertPathingType(2)       -- * 路径类型 可通行空中
---@field PATHING_TYPE_BUILDABILITY             pathingtype      @ ConvertPathingType(3)       -- * 路径类型 可建造地面
---@field PATHING_TYPE_PEONHARVESTPATHING       pathingtype      @ ConvertPathingType(4)       -- * 路径类型 任何采集工人可通行
---@field PATHING_TYPE_BLIGHTPATHING            pathingtype      @ ConvertPathingType(5)       -- * 路径类型 荒芜地表
---@field PATHING_TYPE_FLOATABILITY             pathingtype      @ ConvertPathingType(6)       -- * 路径类型 可通行海面
---@field PATHING_TYPE_AMPHIBIOUSPATHING        pathingtype      @ ConvertPathingType(7)       -- * 路径类型 两栖单位可通行
---@field RACE_PREF_HUMAN                       racepreference   @ ConvertRacePref(1)          -- * 预设种族 人类
---@field RACE_PREF_ORC                         racepreference   @ ConvertRacePref(2)          -- * 预设种族 兽人
---@field RACE_PREF_NIGHTELF                    racepreference   @ ConvertRacePref(4)          -- * 预设种族 暗夜精灵
---@field RACE_PREF_UNDEAD                      racepreference   @ ConvertRacePref(8)          -- * 预设种族 亡灵
---@field RACE_PREF_DEMON                       racepreference   @ ConvertRacePref(16)         -- * 预设种族 恶魔
---@field RACE_PREF_RANDOM                      racepreference   @ ConvertRacePref(32)         -- * 预设种族 随机
---@field RACE_PREF_USER_SELECTABLE             racepreference   @ ConvertRacePref(64)         -- * 预设种族 用户可选
---@field MAP_CONTROL_USER                      mapcontrol       @ ConvertMapControl(0)        -- * 玩家控制者类型 用户
---@field MAP_CONTROL_COMPUTER                  mapcontrol       @ ConvertMapControl(1)        -- * 玩家控制者类型 电脑
---@field MAP_CONTROL_RESCUABLE                 mapcontrol       @ ConvertMapControl(2)        -- * 玩家控制者类型 可营救
---@field MAP_CONTROL_NEUTRAL                   mapcontrol       @ ConvertMapControl(3)        -- * 玩家控制者类型 中立
---@field MAP_CONTROL_CREEP                     mapcontrol       @ ConvertMapControl(4)        -- * 玩家控制者类型 中立敌对
---@field MAP_CONTROL_NONE                      mapcontrol       @ ConvertMapControl(5)        -- * 玩家控制者类型 无
---@field GAME_TYPE_MELEE                       gametype         @ ConvertGameType(1)          -- * 游戏（队伍）类型 对战
---@field GAME_TYPE_FFA                         gametype         @ ConvertGameType(2)          -- * 游戏（队伍）类型 自由竞赛/混战
---@field GAME_TYPE_USE_MAP_SETTINGS            gametype         @ ConvertGameType(4)          -- * 游戏（队伍）类型 使用地图设置
---@field GAME_TYPE_BLIZ                        gametype         @ ConvertGameType(8)          -- * 游戏（队伍）类型 官方地图设置
---@field GAME_TYPE_ONE_ON_ONE                  gametype         @ ConvertGameType(16)         -- * 游戏（队伍）类型 1 V 1
---@field GAME_TYPE_TWO_TEAM_PLAY               gametype         @ ConvertGameType(32)         -- * 游戏（队伍）类型 2支队伍竞赛
---@field GAME_TYPE_THREE_TEAM_PLAY             gametype         @ ConvertGameType(64)         -- * 游戏（队伍）类型 3支队伍竞赛
---@field GAME_TYPE_FOUR_TEAM_PLAY              gametype         @ ConvertGameType(128)        -- * 游戏（队伍）类型 4支队伍竞赛
---@field MAP_FOG_HIDE_TERRAIN                  mapflag          @ ConvertMapFlag(1)           -- *
---@field MAP_FOG_MAP_EXPLORED                  mapflag          @ ConvertMapFlag(2)           -- *
---@field MAP_FOG_ALWAYS_VISIBLE                mapflag          @ ConvertMapFlag(4)           -- *
---@field MAP_USE_HANDICAPS                     mapflag          @ ConvertMapFlag(8)           -- *
---@field MAP_OBSERVERS                         mapflag          @ ConvertMapFlag(16)          -- *
---@field MAP_OBSERVERS_ON_DEATH                mapflag          @ ConvertMapFlag(32)          -- *
---@field MAP_FIXED_COLORS                      mapflag          @ ConvertMapFlag(128)         -- *
---@field MAP_LOCK_RESOURCE_TRADING             mapflag          @ ConvertMapFlag(256)         -- *
---@field MAP_RESOURCE_TRADING_ALLIES_ONLY      mapflag          @ ConvertMapFlag(512)         -- *
---@field MAP_LOCK_ALLIANCE_CHANGES             mapflag          @ ConvertMapFlag(1024)        -- *
---@field MAP_ALLIANCE_CHANGES_HIDDEN           mapflag          @ ConvertMapFlag(2048)        -- *
---@field MAP_CHEATS                            mapflag          @ ConvertMapFlag(4096)        -- *
---@field MAP_CHEATS_HIDDEN                     mapflag          @ ConvertMapFlag(8192)        -- *
---@field MAP_LOCK_SPEED                        mapflag          @ ConvertMapFlag(8192*2)      -- *
---@field MAP_LOCK_RANDOM_SEED                  mapflag          @ ConvertMapFlag(8192*4)      -- *
---@field MAP_SHARED_ADVANCED_CONTROL           mapflag          @ ConvertMapFlag(8192*8)      -- *
---@field MAP_RANDOM_HERO                       mapflag          @ ConvertMapFlag(8192*16)     -- *
---@field MAP_RANDOM_RACES                      mapflag          @ ConvertMapFlag(8192*32)     -- *
---@field MAP_RELOADED                          mapflag          @ ConvertMapFlag(8192*64)     -- *
---@field MAP_PLACEMENT_RANDOM                  placement        @ ConvertPlacement(0)         -- *
---@field MAP_PLACEMENT_FIXED                   placement        @ ConvertPlacement(1)         -- *
---@field MAP_PLACEMENT_USE_MAP_SETTINGS        placement        @ ConvertPlacement(2)         -- *
---@field MAP_PLACEMENT_TEAMS_TOGETHER          placement        @ ConvertPlacement(3)         -- *
---@field MAP_LOC_PRIO_LOW                      startlocprio     @ ConvertStartLocPrio(0)      -- *
---@field MAP_LOC_PRIO_HIGH                     startlocprio     @ ConvertStartLocPrio(1)      -- *
---@field MAP_LOC_PRIO_NOT                      startlocprio     @ ConvertStartLocPrio(2)      -- *
---@field MAP_DENSITY_NONE                      mapdensity       @ ConvertMapDensity(0)        -- *
---@field MAP_DENSITY_LIGHT                     mapdensity       @ ConvertMapDensity(1)        -- *
---@field MAP_DENSITY_MEDIUM                    mapdensity       @ ConvertMapDensity(2)        -- *
---@field MAP_DENSITY_HEAVY                     mapdensity       @ ConvertMapDensity(3)        -- *
---@field MAP_DIFFICULTY_EASY                   gamedifficulty   @ ConvertGameDifficulty(0)    -- *
---@field MAP_DIFFICULTY_NORMAL                 gamedifficulty   @ ConvertGameDifficulty(1)    -- *
---@field MAP_DIFFICULTY_HARD                   gamedifficulty   @ ConvertGameDifficulty(2)    -- *
---@field MAP_DIFFICULTY_INSANE                 gamedifficulty   @ ConvertGameDifficulty(3)    -- *
---@field MAP_SPEED_SLOWEST                     gamespeed        @ ConvertGameSpeed(0)         -- *
---@field MAP_SPEED_SLOW                        gamespeed        @ ConvertGameSpeed(1)         -- *
---@field MAP_SPEED_NORMAL                      gamespeed        @ ConvertGameSpeed(2)         -- *
---@field MAP_SPEED_FAST                        gamespeed        @ ConvertGameSpeed(3)         -- *
---@field MAP_SPEED_FASTEST                     gamespeed        @ ConvertGameSpeed(4)         -- *
---@field PLAYER_SLOT_STATE_EMPTY               playerslotstate  @ ConvertPlayerSlotState(0)   -- *
---@field PLAYER_SLOT_STATE_PLAYING             playerslotstate  @ ConvertPlayerSlotState(1)   -- *
---@field PLAYER_SLOT_STATE_LEFT                playerslotstate  @ ConvertPlayerSlotState(2)   -- *
---@field SOUND_VOLUMEGROUP_UNITMOVEMENT        volumegroup      @ ConvertVolumeGroup(0)       -- *
---@field SOUND_VOLUMEGROUP_UNITSOUNDS          volumegroup      @ ConvertVolumeGroup(1)       -- *
---@field SOUND_VOLUMEGROUP_COMBAT              volumegroup      @ ConvertVolumeGroup(2)       -- *
---@field SOUND_VOLUMEGROUP_SPELLS              volumegroup      @ ConvertVolumeGroup(3)       -- *
---@field SOUND_VOLUMEGROUP_UI                  volumegroup      @ ConvertVolumeGroup(4)       -- *
---@field SOUND_VOLUMEGROUP_MUSIC               volumegroup      @ ConvertVolumeGroup(5)       -- *
---@field SOUND_VOLUMEGROUP_AMBIENTSOUNDS       volumegroup      @ ConvertVolumeGroup(6)       -- *
---@field SOUND_VOLUMEGROUP_FIRE                volumegroup      @ ConvertVolumeGroup(7)       -- *
---@field GAME_STATE_DIVINE_INTERVENTION        igamestate       @ ConvertIGameState(0)        -- *
---@field GAME_STATE_DISCONNECTED               igamestate       @ ConvertIGameState(1)        -- *
---@field GAME_STATE_TIME_OF_DAY                fgamestate       @ ConvertFGameState(2)        -- *
---@field PLAYER_STATE_GAME_RESULT              playerstate      @ ConvertPlayerState(0)       -- *
---@field PLAYER_STATE_RESOURCE_GOLD            playerstate      @ ConvertPlayerState(1)       -- *
---@field PLAYER_STATE_RESOURCE_LUMBER          playerstate      @ ConvertPlayerState(2)       -- *
---@field PLAYER_STATE_RESOURCE_HERO_TOKENS     playerstate      @ ConvertPlayerState(3)       -- *
---@field PLAYER_STATE_RESOURCE_FOOD_CAP        playerstate      @ ConvertPlayerState(4)       -- *
---@field PLAYER_STATE_RESOURCE_FOOD_USED       playerstate      @ ConvertPlayerState(5)       -- *
---@field PLAYER_STATE_FOOD_CAP_CEILING         playerstate      @ ConvertPlayerState(6)       -- *
---@field PLAYER_STATE_GIVES_BOUNTY             playerstate      @ ConvertPlayerState(7)       -- *
---@field PLAYER_STATE_ALLIED_VICTORY           playerstate      @ ConvertPlayerState(8)       -- *
---@field PLAYER_STATE_PLACED                   playerstate      @ ConvertPlayerState(9)       -- *
---@field PLAYER_STATE_OBSERVER_ON_DEATH        playerstate      @ ConvertPlayerState(10)      -- *
---@field PLAYER_STATE_OBSERVER                 playerstate      @ ConvertPlayerState(11)      -- *
---@field PLAYER_STATE_UNFOLLOWABLE             playerstate      @ ConvertPlayerState(12)      -- *
---@field PLAYER_STATE_GOLD_UPKEEP_RATE         playerstate      @ ConvertPlayerState(13)      -- *
---@field PLAYER_STATE_LUMBER_UPKEEP_RATE       playerstate      @ ConvertPlayerState(14)      -- *
---@field PLAYER_STATE_GOLD_GATHERED            playerstate      @ ConvertPlayerState(15)      -- *
---@field PLAYER_STATE_LUMBER_GATHERED          playerstate      @ ConvertPlayerState(16)      -- *
---@field PLAYER_STATE_NO_CREEP_SLEEP           playerstate      @ ConvertPlayerState(25)      -- *
---@field UNIT_STATE_LIFE                       unitstate        @ ConvertUnitState(0)         -- *
---@field UNIT_STATE_MAX_LIFE                   unitstate        @ ConvertUnitState(1)         -- *
---@field UNIT_STATE_MANA                       unitstate        @ ConvertUnitState(2)         -- *
---@field UNIT_STATE_MAX_MANA                   unitstate        @ ConvertUnitState(3)         -- *
---@field AI_DIFFICULTY_NEWBIE                  aidifficulty     @ ConvertAIDifficulty(0)      -- *
---@field AI_DIFFICULTY_NORMAL                  aidifficulty     @ ConvertAIDifficulty(1)      -- *
---@field AI_DIFFICULTY_INSANE                  aidifficulty     @ ConvertAIDifficulty(2)      -- *
---@field PLAYER_SCORE_UNITS_TRAINED            playerscore      @ ConvertPlayerScore(0)       -- *
---@field PLAYER_SCORE_UNITS_KILLED             playerscore      @ ConvertPlayerScore(1)       -- *
---@field PLAYER_SCORE_STRUCT_BUILT             playerscore      @ ConvertPlayerScore(2)       -- *
---@field PLAYER_SCORE_STRUCT_RAZED             playerscore      @ ConvertPlayerScore(3)       -- *
---@field PLAYER_SCORE_TECH_PERCENT             playerscore      @ ConvertPlayerScore(4)       -- *
---@field PLAYER_SCORE_FOOD_MAXPROD             playerscore      @ ConvertPlayerScore(5)       -- *
---@field PLAYER_SCORE_FOOD_MAXUSED             playerscore      @ ConvertPlayerScore(6)       -- *
---@field PLAYER_SCORE_HEROES_KILLED            playerscore      @ ConvertPlayerScore(7)       -- *
---@field PLAYER_SCORE_ITEMS_GAINED             playerscore      @ ConvertPlayerScore(8)       -- *
---@field PLAYER_SCORE_MERCS_HIRED              playerscore      @ ConvertPlayerScore(9)       -- *
---@field PLAYER_SCORE_GOLD_MINED_TOTAL         playerscore      @ ConvertPlayerScore(10)      -- *
---@field PLAYER_SCORE_GOLD_MINED_UPKEEP        playerscore      @ ConvertPlayerScore(11)      -- *
---@field PLAYER_SCORE_GOLD_LOST_UPKEEP         playerscore      @ ConvertPlayerScore(12)      -- *
---@field PLAYER_SCORE_GOLD_LOST_TAX            playerscore      @ ConvertPlayerScore(13)      -- *
---@field PLAYER_SCORE_GOLD_GIVEN               playerscore      @ ConvertPlayerScore(14)      -- *
---@field PLAYER_SCORE_GOLD_RECEIVED            playerscore      @ ConvertPlayerScore(15)      -- *
---@field PLAYER_SCORE_LUMBER_TOTAL             playerscore      @ ConvertPlayerScore(16)      -- *
---@field PLAYER_SCORE_LUMBER_LOST_UPKEEP       playerscore      @ ConvertPlayerScore(17)      -- *
---@field PLAYER_SCORE_LUMBER_LOST_TAX          playerscore      @ ConvertPlayerScore(18)      -- *
---@field PLAYER_SCORE_LUMBER_GIVEN             playerscore      @ ConvertPlayerScore(19)      -- *
---@field PLAYER_SCORE_LUMBER_RECEIVED          playerscore      @ ConvertPlayerScore(20)      -- *
---@field PLAYER_SCORE_UNIT_TOTAL               playerscore      @ ConvertPlayerScore(21)      -- *
---@field PLAYER_SCORE_HERO_TOTAL               playerscore      @ ConvertPlayerScore(22)      -- *
---@field PLAYER_SCORE_RESOURCE_TOTAL           playerscore      @ ConvertPlayerScore(23)      -- *
---@field PLAYER_SCORE_TOTAL                    playerscore      @ ConvertPlayerScore(24)      -- *
---@field EVENT_GAME_VICTORY                    gameevent        @ ConvertGameEvent(0)         -- *
---@field EVENT_GAME_END_LEVEL                  gameevent        @ ConvertGameEvent(1)         -- *
---@field EVENT_GAME_VARIABLE_LIMIT             gameevent        @ ConvertGameEvent(2)         -- *
---@field EVENT_GAME_STATE_LIMIT                gameevent        @ ConvertGameEvent(3)         -- *
---@field EVENT_GAME_TIMER_EXPIRED              gameevent        @ ConvertGameEvent(4)         -- *
---@field EVENT_GAME_ENTER_REGION               gameevent        @ ConvertGameEvent(5)         -- *
---@field EVENT_GAME_LEAVE_REGION               gameevent        @ ConvertGameEvent(6)         -- *
---@field EVENT_GAME_TRACKABLE_HIT              gameevent        @ ConvertGameEvent(7)         -- *
---@field EVENT_GAME_TRACKABLE_TRACK            gameevent        @ ConvertGameEvent(8)         -- *
---@field EVENT_GAME_SHOW_SKILL                 gameevent        @ ConvertGameEvent(9)         -- *
---@field EVENT_GAME_BUILD_SUBMENU              gameevent        @ ConvertGameEvent(10)        -- *
---@field EVENT_PLAYER_STATE_LIMIT              playerevent      @ ConvertPlayerEvent(11)      -- *
---@field EVENT_PLAYER_ALLIANCE_CHANGED         playerevent      @ ConvertPlayerEvent(12)      -- *
---@field EVENT_PLAYER_DEFEAT                   playerevent      @ ConvertPlayerEvent(13)      -- *
---@field EVENT_PLAYER_VICTORY                  playerevent      @ ConvertPlayerEvent(14)      -- *
---@field EVENT_PLAYER_LEAVE                    playerevent      @ ConvertPlayerEvent(15)      -- *
---@field EVENT_PLAYER_CHAT                     playerevent      @ ConvertPlayerEvent(16)      -- *
---@field EVENT_PLAYER_END_CINEMATIC            playerevent      @ ConvertPlayerEvent(17)      -- *
---@field EVENT_PLAYER_UNIT_ATTACKED            playerunitevent  @ ConvertPlayerUnitEvent(18)  -- *
---@field EVENT_PLAYER_UNIT_RESCUED             playerunitevent  @ ConvertPlayerUnitEvent(19)  -- *
---@field EVENT_PLAYER_UNIT_DEATH               playerunitevent  @ ConvertPlayerUnitEvent(20)  -- *
---@field EVENT_PLAYER_UNIT_DECAY               playerunitevent  @ ConvertPlayerUnitEvent(21)  -- *
---@field EVENT_PLAYER_UNIT_DETECTED            playerunitevent  @ ConvertPlayerUnitEvent(22)  -- *
---@field EVENT_PLAYER_UNIT_HIDDEN              playerunitevent  @ ConvertPlayerUnitEvent(23)  -- *
---@field EVENT_PLAYER_UNIT_SELECTED            playerunitevent  @ ConvertPlayerUnitEvent(24)  -- *
---@field EVENT_PLAYER_UNIT_DESELECTED          playerunitevent  @ ConvertPlayerUnitEvent(25)  -- *
---@field EVENT_PLAYER_UNIT_CONSTRUCT_START     playerunitevent  @ ConvertPlayerUnitEvent(26)  -- *
---@field EVENT_PLAYER_UNIT_CONSTRUCT_CANCEL    playerunitevent  @ ConvertPlayerUnitEvent(27)  -- *
---@field EVENT_PLAYER_UNIT_CONSTRUCT_FINISH    playerunitevent  @ ConvertPlayerUnitEvent(28)  -- *
---@field EVENT_PLAYER_UNIT_UPGRADE_START       playerunitevent  @ ConvertPlayerUnitEvent(29)  -- *
---@field EVENT_PLAYER_UNIT_UPGRADE_CANCEL      playerunitevent  @ ConvertPlayerUnitEvent(30)  -- *
---@field EVENT_PLAYER_UNIT_UPGRADE_FINISH      playerunitevent  @ ConvertPlayerUnitEvent(31)  -- *
---@field EVENT_PLAYER_UNIT_TRAIN_START         playerunitevent  @ ConvertPlayerUnitEvent(32)  -- *
---@field EVENT_PLAYER_UNIT_TRAIN_CANCEL        playerunitevent  @ ConvertPlayerUnitEvent(33)  -- *
---@field EVENT_PLAYER_UNIT_TRAIN_FINISH        playerunitevent  @ ConvertPlayerUnitEvent(34)  -- *
---@field EVENT_PLAYER_UNIT_RESEARCH_START      playerunitevent  @ ConvertPlayerUnitEvent(35)  -- *
---@field EVENT_PLAYER_UNIT_RESEARCH_CANCEL     playerunitevent  @ ConvertPlayerUnitEvent(36)  -- *
---@field EVENT_PLAYER_UNIT_RESEARCH_FINISH     playerunitevent  @ ConvertPlayerUnitEvent(37)  -- *
---@field EVENT_PLAYER_UNIT_ISSUED_ORDER        playerunitevent  @ ConvertPlayerUnitEvent(38)  -- *
---@field EVENT_PLAYER_UNIT_ISSUED_POINT_ORDER  playerunitevent  @ ConvertPlayerUnitEvent(39)  -- *
---@field EVENT_PLAYER_UNIT_ISSUED_TARGET_ORDER playerunitevent  @ ConvertPlayerUnitEvent(40)  -- *
---@field EVENT_PLAYER_UNIT_ISSUED_UNIT_ORDER   playerunitevent  @ ConvertPlayerUnitEvent(40)  -- *
---@field EVENT_PLAYER_HERO_LEVEL               playerunitevent  @ ConvertPlayerUnitEvent(41)  -- *
---@field EVENT_PLAYER_HERO_SKILL               playerunitevent  @ ConvertPlayerUnitEvent(42)  -- *
---@field EVENT_PLAYER_HERO_REVIVABLE           playerunitevent  @ ConvertPlayerUnitEvent(43)  -- *
---@field EVENT_PLAYER_HERO_REVIVE_START        playerunitevent  @ ConvertPlayerUnitEvent(44)  -- *
---@field EVENT_PLAYER_HERO_REVIVE_CANCEL       playerunitevent  @ ConvertPlayerUnitEvent(45)  -- *
---@field EVENT_PLAYER_HERO_REVIVE_FINISH       playerunitevent  @ ConvertPlayerUnitEvent(46)  -- *
---@field EVENT_PLAYER_UNIT_SUMMON              playerunitevent  @ ConvertPlayerUnitEvent(47)  -- *
---@field EVENT_PLAYER_UNIT_DROP_ITEM           playerunitevent  @ ConvertPlayerUnitEvent(48)  -- *
---@field EVENT_PLAYER_UNIT_PICKUP_ITEM         playerunitevent  @ ConvertPlayerUnitEvent(49)  -- *
---@field EVENT_PLAYER_UNIT_USE_ITEM            playerunitevent  @ ConvertPlayerUnitEvent(50)  -- *
---@field EVENT_PLAYER_UNIT_LOADED              playerunitevent  @ ConvertPlayerUnitEvent(51)  -- *
---@field EVENT_UNIT_DAMAGED                    unitevent        @ ConvertUnitEvent(52)        -- *
---@field EVENT_UNIT_DEATH                      unitevent        @ ConvertUnitEvent(53)        -- *
---@field EVENT_UNIT_DECAY                      unitevent        @ ConvertUnitEvent(54)        -- *
---@field EVENT_UNIT_DETECTED                   unitevent        @ ConvertUnitEvent(55)        -- *
---@field EVENT_UNIT_HIDDEN                     unitevent        @ ConvertUnitEvent(56)        -- *
---@field EVENT_UNIT_SELECTED                   unitevent        @ ConvertUnitEvent(57)        -- *
---@field EVENT_UNIT_DESELECTED                 unitevent        @ ConvertUnitEvent(58)        -- *
---@field EVENT_UNIT_STATE_LIMIT                unitevent        @ ConvertUnitEvent(59)        -- *
---@field EVENT_UNIT_ACQUIRED_TARGET            unitevent        @ ConvertUnitEvent(60)        -- *
---@field EVENT_UNIT_TARGET_IN_RANGE            unitevent        @ ConvertUnitEvent(61)        -- *
---@field EVENT_UNIT_ATTACKED                   unitevent        @ ConvertUnitEvent(62)        -- *
---@field EVENT_UNIT_RESCUED                    unitevent        @ ConvertUnitEvent(63)        -- *
---@field EVENT_UNIT_CONSTRUCT_CANCEL           unitevent        @ ConvertUnitEvent(64)        -- *
---@field EVENT_UNIT_CONSTRUCT_FINISH           unitevent        @ ConvertUnitEvent(65)        -- *
---@field EVENT_UNIT_UPGRADE_START              unitevent        @ ConvertUnitEvent(66)        -- *
---@field EVENT_UNIT_UPGRADE_CANCEL             unitevent        @ ConvertUnitEvent(67)        -- *
---@field EVENT_UNIT_UPGRADE_FINISH             unitevent        @ ConvertUnitEvent(68)        -- *
---@field EVENT_UNIT_TRAIN_START                unitevent        @ ConvertUnitEvent(69)        -- *
---@field EVENT_UNIT_TRAIN_CANCEL               unitevent        @ ConvertUnitEvent(70)        -- *
---@field EVENT_UNIT_TRAIN_FINISH               unitevent        @ ConvertUnitEvent(71)        -- *
---@field EVENT_UNIT_RESEARCH_START             unitevent        @ ConvertUnitEvent(72)        -- *
---@field EVENT_UNIT_RESEARCH_CANCEL            unitevent        @ ConvertUnitEvent(73)        -- *
---@field EVENT_UNIT_RESEARCH_FINISH            unitevent        @ ConvertUnitEvent(74)        -- *
---@field EVENT_UNIT_ISSUED_ORDER               unitevent        @ ConvertUnitEvent(75)        -- *
---@field EVENT_UNIT_ISSUED_POINT_ORDER         unitevent        @ ConvertUnitEvent(76)        -- *
---@field EVENT_UNIT_ISSUED_TARGET_ORDER        unitevent        @ ConvertUnitEvent(77)        -- *
---@field EVENT_UNIT_HERO_LEVEL                 unitevent        @ ConvertUnitEvent(78)        -- *
---@field EVENT_UNIT_HERO_SKILL                 unitevent        @ ConvertUnitEvent(79)        -- *
---@field EVENT_UNIT_HERO_REVIVABLE             unitevent        @ ConvertUnitEvent(80)        -- *
---@field EVENT_UNIT_HERO_REVIVE_START          unitevent        @ ConvertUnitEvent(81)        -- *
---@field EVENT_UNIT_HERO_REVIVE_CANCEL         unitevent        @ ConvertUnitEvent(82)        -- *
---@field EVENT_UNIT_HERO_REVIVE_FINISH         unitevent        @ ConvertUnitEvent(83)        -- *
---@field EVENT_UNIT_SUMMON                     unitevent        @ ConvertUnitEvent(84)        -- *
---@field EVENT_UNIT_DROP_ITEM                  unitevent        @ ConvertUnitEvent(85)        -- *
---@field EVENT_UNIT_PICKUP_ITEM                unitevent        @ ConvertUnitEvent(86)        -- *
---@field EVENT_UNIT_USE_ITEM                   unitevent        @ ConvertUnitEvent(87)        -- *
---@field EVENT_UNIT_LOADED                     unitevent        @ ConvertUnitEvent(88)        -- *
---@field EVENT_WIDGET_DEATH                    widgetevent      @ ConvertWidgetEvent(89)      -- *
---@field EVENT_DIALOG_BUTTON_CLICK             dialogevent      @ ConvertDialogEvent(90)      -- *
---@field EVENT_DIALOG_CLICK                    dialogevent      @ ConvertDialogEvent(91)      -- *
---@field EVENT_GAME_LOADED                     gameevent        @ ConvertGameEvent(256)       -- *
---@field EVENT_GAME_TOURNAMENT_FINISH_SOON     gameevent        @ ConvertGameEvent(257)       -- *
---@field EVENT_GAME_TOURNAMENT_FINISH_NOW      gameevent        @ ConvertGameEvent(258)       -- *
---@field EVENT_GAME_SAVE                       gameevent        @ ConvertGameEvent(259)       -- *
---@field EVENT_PLAYER_ARROW_LEFT_DOWN          playerevent      @ ConvertPlayerEvent(261)     -- *
---@field EVENT_PLAYER_ARROW_LEFT_UP            playerevent      @ ConvertPlayerEvent(262)     -- *
---@field EVENT_PLAYER_ARROW_RIGHT_DOWN         playerevent      @ ConvertPlayerEvent(263)     -- *
---@field EVENT_PLAYER_ARROW_RIGHT_UP           playerevent      @ ConvertPlayerEvent(264)     -- *
---@field EVENT_PLAYER_ARROW_DOWN_DOWN          playerevent      @ ConvertPlayerEvent(265)     -- *
---@field EVENT_PLAYER_ARROW_DOWN_UP            playerevent      @ ConvertPlayerEvent(266)     -- *
---@field EVENT_PLAYER_ARROW_UP_DOWN            playerevent      @ ConvertPlayerEvent(267)     -- *
---@field EVENT_PLAYER_ARROW_UP_UP              playerevent      @ ConvertPlayerEvent(268)     -- *
---@field EVENT_PLAYER_UNIT_SELL                playerunitevent  @ ConvertPlayerUnitEvent(269) -- *
---@field EVENT_PLAYER_UNIT_CHANGE_OWNER        playerunitevent  @ ConvertPlayerUnitEvent(270) -- *
---@field EVENT_PLAYER_UNIT_SELL_ITEM           playerunitevent  @ ConvertPlayerUnitEvent(271) -- *
---@field EVENT_PLAYER_UNIT_SPELL_CHANNEL       playerunitevent  @ ConvertPlayerUnitEvent(272) -- *
---@field EVENT_PLAYER_UNIT_SPELL_CAST          playerunitevent  @ ConvertPlayerUnitEvent(273) -- *
---@field EVENT_PLAYER_UNIT_SPELL_EFFECT        playerunitevent  @ ConvertPlayerUnitEvent(274) -- *
---@field EVENT_PLAYER_UNIT_SPELL_FINISH        playerunitevent  @ ConvertPlayerUnitEvent(275) -- *
---@field EVENT_PLAYER_UNIT_SPELL_ENDCAST       playerunitevent  @ ConvertPlayerUnitEvent(276) -- *
---@field EVENT_PLAYER_UNIT_PAWN_ITEM           playerunitevent  @ ConvertPlayerUnitEvent(277) -- *
---@field EVENT_UNIT_SELL                       unitevent        @ ConvertUnitEvent(286)       -- *
---@field EVENT_UNIT_CHANGE_OWNER               unitevent        @ ConvertUnitEvent(287)       -- *
---@field EVENT_UNIT_SELL_ITEM                  unitevent        @ ConvertUnitEvent(288)       -- *
---@field EVENT_UNIT_SPELL_CHANNEL              unitevent        @ ConvertUnitEvent(289)       -- *
---@field EVENT_UNIT_SPELL_CAST                 unitevent        @ ConvertUnitEvent(290)       -- *
---@field EVENT_UNIT_SPELL_EFFECT               unitevent        @ ConvertUnitEvent(291)       -- *
---@field EVENT_UNIT_SPELL_FINISH               unitevent        @ ConvertUnitEvent(292)       -- *
---@field EVENT_UNIT_SPELL_ENDCAST              unitevent        @ ConvertUnitEvent(293)       -- *
---@field EVENT_UNIT_PAWN_ITEM                  unitevent        @ ConvertUnitEvent(294)       -- *
---@field LESS_THAN                             limitop          @ ConvertLimitOp(0)           -- *
---@field LESS_THAN_OR_EQUAL                    limitop          @ ConvertLimitOp(1)           -- *
---@field EQUAL                                 limitop          @ ConvertLimitOp(2)           -- *
---@field GREATER_THAN_OR_EQUAL                 limitop          @ ConvertLimitOp(3)           -- *
---@field GREATER_THAN                          limitop          @ ConvertLimitOp(4)           -- *
---@field NOT_EQUAL                             limitop          @ ConvertLimitOp(5)           -- *
---@field UNIT_TYPE_HERO                        unittype         @ ConvertUnitType(0)          -- *
---@field UNIT_TYPE_DEAD                        unittype         @ ConvertUnitType(1)          -- *
---@field UNIT_TYPE_STRUCTURE                   unittype         @ ConvertUnitType(2)          -- *
---@field UNIT_TYPE_FLYING                      unittype         @ ConvertUnitType(3)          -- *
---@field UNIT_TYPE_GROUND                      unittype         @ ConvertUnitType(4)          -- *
---@field UNIT_TYPE_ATTACKS_FLYING              unittype         @ ConvertUnitType(5)          -- *
---@field UNIT_TYPE_ATTACKS_GROUND              unittype         @ ConvertUnitType(6)          -- *
---@field UNIT_TYPE_MELEE_ATTACKER              unittype         @ ConvertUnitType(7)          -- *
---@field UNIT_TYPE_RANGED_ATTACKER             unittype         @ ConvertUnitType(8)          -- *
---@field UNIT_TYPE_GIANT                       unittype         @ ConvertUnitType(9)          -- *
---@field UNIT_TYPE_SUMMONED                    unittype         @ ConvertUnitType(10)         -- *
---@field UNIT_TYPE_STUNNED                     unittype         @ ConvertUnitType(11)         -- *
---@field UNIT_TYPE_PLAGUED                     unittype         @ ConvertUnitType(12)         -- *
---@field UNIT_TYPE_SNARED                      unittype         @ ConvertUnitType(13)         -- *
---@field UNIT_TYPE_UNDEAD                      unittype         @ ConvertUnitType(14)         -- *
---@field UNIT_TYPE_MECHANICAL                  unittype         @ ConvertUnitType(15)         -- *
---@field UNIT_TYPE_PEON                        unittype         @ ConvertUnitType(16)         -- *
---@field UNIT_TYPE_SAPPER                      unittype         @ ConvertUnitType(17)         -- *
---@field UNIT_TYPE_TOWNHALL                    unittype         @ ConvertUnitType(18)         -- *
---@field UNIT_TYPE_ANCIENT                     unittype         @ ConvertUnitType(19)         -- *
---@field UNIT_TYPE_TAUREN                      unittype         @ ConvertUnitType(20)         -- *
---@field UNIT_TYPE_POISONED                    unittype         @ ConvertUnitType(21)         -- *
---@field UNIT_TYPE_POLYMORPHED                 unittype         @ ConvertUnitType(22)         -- *
---@field UNIT_TYPE_SLEEPING                    unittype         @ ConvertUnitType(23)         -- *
---@field UNIT_TYPE_RESISTANT                   unittype         @ ConvertUnitType(24)         -- *
---@field UNIT_TYPE_ETHEREAL                    unittype         @ ConvertUnitType(25)         -- *
---@field UNIT_TYPE_MAGIC_IMMUNE                unittype         @ ConvertUnitType(26)         -- *
---@field ITEM_TYPE_PERMANENT                   itemtype         @ ConvertItemType(0)          -- *
---@field ITEM_TYPE_CHARGED                     itemtype         @ ConvertItemType(1)          -- *
---@field ITEM_TYPE_POWERUP                     itemtype         @ ConvertItemType(2)          -- *
---@field ITEM_TYPE_ARTIFACT                    itemtype         @ ConvertItemType(3)          -- *
---@field ITEM_TYPE_PURCHASABLE                 itemtype         @ ConvertItemType(4)          -- *
---@field ITEM_TYPE_CAMPAIGN                    itemtype         @ ConvertItemType(5)          -- *
---@field ITEM_TYPE_MISCELLANEOUS               itemtype         @ ConvertItemType(6)          -- *
---@field ITEM_TYPE_UNKNOWN                     itemtype         @ ConvertItemType(7)          -- *
---@field ITEM_TYPE_ANY                         itemtype         @ ConvertItemType(8)          -- *
---@field ITEM_TYPE_TOME                        itemtype         @ ConvertItemType(2)          -- *
---@field CAMERA_FIELD_TARGET_DISTANCE          camerafield      @ ConvertCameraField(0)       -- *
---@field CAMERA_FIELD_FARZ                     camerafield      @ ConvertCameraField(1)       -- *
---@field CAMERA_FIELD_ANGLE_OF_ATTACK          camerafield      @ ConvertCameraField(2)       -- *
---@field CAMERA_FIELD_FIELD_OF_VIEW            camerafield      @ ConvertCameraField(3)       -- *
---@field CAMERA_FIELD_ROLL                     camerafield      @ ConvertCameraField(4)       -- *
---@field CAMERA_FIELD_ROTATION                 camerafield      @ ConvertCameraField(5)       -- *
---@field CAMERA_FIELD_ZOFFSET                  camerafield      @ ConvertCameraField(6)       -- *
---@field BLEND_MODE_NONE                       blendmode        @ ConvertBlendMode(0)         -- *
---@field BLEND_MODE_DONT_CARE                  blendmode        @ ConvertBlendMode(0)         -- *
---@field BLEND_MODE_KEYALPHA                   blendmode        @ ConvertBlendMode(1)         -- *
---@field BLEND_MODE_BLEND                      blendmode        @ ConvertBlendMode(2)         -- *
---@field BLEND_MODE_ADDITIVE                   blendmode        @ ConvertBlendMode(3)         -- *
---@field BLEND_MODE_MODULATE                   blendmode        @ ConvertBlendMode(4)         -- *
---@field BLEND_MODE_MODULATE_2X                blendmode        @ ConvertBlendMode(5)         -- *
---@field RARITY_FREQUENT                       raritycontrol    @ ConvertRarityControl(0)     -- *
---@field RARITY_RARE                           raritycontrol    @ ConvertRarityControl(1)     -- *
---@field TEXMAP_FLAG_NONE                      texmapflags      @ ConvertTexMapFlags(0)       -- *
---@field TEXMAP_FLAG_WRAP_U                    texmapflags      @ ConvertTexMapFlags(1)       -- *
---@field TEXMAP_FLAG_WRAP_V                    texmapflags      @ ConvertTexMapFlags(2)       -- *
---@field TEXMAP_FLAG_WRAP_UV                   texmapflags      @ ConvertTexMapFlags(3)       -- *
---@field FOG_OF_WAR_MASKED                     fogstate         @ ConvertFogState(1)          -- *
---@field FOG_OF_WAR_FOGGED                     fogstate         @ ConvertFogState(2)          -- *
---@field FOG_OF_WAR_VISIBLE                    fogstate         @ ConvertFogState(4)          -- *
---@field CAMERA_MARGIN_LEFT                    integer          @ 0                           -- *
---@field CAMERA_MARGIN_RIGHT                   integer          @ 1                           -- *
---@field CAMERA_MARGIN_TOP                     integer          @ 2                           -- *
---@field CAMERA_MARGIN_BOTTOM                  integer          @ 3                           -- *
---@field EFFECT_TYPE_EFFECT                    effecttype       @ ConvertEffectType(0)        -- *
---@field EFFECT_TYPE_TARGET                    effecttype       @ ConvertEffectType(1)        -- *
---@field EFFECT_TYPE_CASTER                    effecttype       @ ConvertEffectType(2)        -- *
---@field EFFECT_TYPE_SPECIAL                   effecttype       @ ConvertEffectType(3)        -- *
---@field EFFECT_TYPE_AREA_EFFECT               effecttype       @ ConvertEffectType(4)        -- *
---@field EFFECT_TYPE_MISSILE                   effecttype       @ ConvertEffectType(5)        -- *
---@field EFFECT_TYPE_LIGHTNING                 effecttype       @ ConvertEffectType(6)        -- *
---@field SOUND_TYPE_EFFECT                     soundtype        @ ConvertSoundType(0)         -- *
---@field SOUND_TYPE_EFFECT_LOOPED              soundtype        @ ConvertSoundType(1)         -- *
local common = {}

---
---@param i integer -- *
---@return race
function common.ConvertRace(i) end

---
---@param i integer -- *
---@return alliancetype
function common.ConvertAllianceType(i) end

---
---@param i integer -- *
---@return racepreference
function common.ConvertRacePref(i) end

---
---@param i integer -- *
---@return igamestate
function common.ConvertIGameState(i) end

---
---@param i integer -- *
---@return fgamestate
function common.ConvertFGameState(i) end

---
---@param i integer -- *
---@return playerstate
function common.ConvertPlayerState(i) end

---
---@param i integer -- *
---@return playerscore
function common.ConvertPlayerScore(i) end

---
---@param i integer -- *
---@return playergameresult
function common.ConvertPlayerGameResult(i) end

---
---@param i integer -- *
---@return unitstate
function common.ConvertUnitState(i) end

---
---@param i integer -- *
---@return aidifficulty
function common.ConvertAIDifficulty(i) end

---
---@param i integer -- *
---@return gameevent
function common.ConvertGameEvent(i) end

---
---@param i integer -- *
---@return playerevent
function common.ConvertPlayerEvent(i) end

---
---@param i integer -- *
---@return playerunitevent
function common.ConvertPlayerUnitEvent(i) end

---
---@param i integer -- *
---@return widgetevent
function common.ConvertWidgetEvent(i) end

---
---@param i integer -- *
---@return dialogevent
function common.ConvertDialogEvent(i) end

---
---@param i integer -- *
---@return unitevent
function common.ConvertUnitEvent(i) end

---
---@param i integer -- *
---@return limitop
function common.ConvertLimitOp(i) end

---
---@param i integer -- *
---@return unittype
function common.ConvertUnitType(i) end

---
---@param i integer -- *
---@return gamespeed
function common.ConvertGameSpeed(i) end

---
---@param i integer -- *
---@return placement
function common.ConvertPlacement(i) end

---
---@param i integer -- *
---@return startlocprio
function common.ConvertStartLocPrio(i) end

---
---@param i integer -- *
---@return gamedifficulty
function common.ConvertGameDifficulty(i) end

---
---@param i integer -- *
---@return gametype
function common.ConvertGameType(i) end

---
---@param i integer -- *
---@return mapflag
function common.ConvertMapFlag(i) end

---
---@param i integer -- *
---@return mapvisibility
function common.ConvertMapVisibility(i) end

---
---@param i integer -- *
---@return mapsetting
function common.ConvertMapSetting(i) end

---
---@param i integer -- *
---@return mapdensity
function common.ConvertMapDensity(i) end

---
---@param i integer -- *
---@return mapcontrol
function common.ConvertMapControl(i) end

---
---@param i integer -- *
---@return playercolor
function common.ConvertPlayerColor(i) end

---
---@param i integer -- *
---@return playerslotstate
function common.ConvertPlayerSlotState(i) end

---
---@param i integer -- *
---@return volumegroup
function common.ConvertVolumeGroup(i) end

---
---@param i integer -- *
---@return camerafield
function common.ConvertCameraField(i) end

---
---@param i integer -- *
---@return blendmode
function common.ConvertBlendMode(i) end

---
---@param i integer -- *
---@return raritycontrol
function common.ConvertRarityControl(i) end

---
---@param i integer -- *
---@return texmapflags
function common.ConvertTexMapFlags(i) end

---
---@param i integer -- *
---@return fogstate
function common.ConvertFogState(i) end

---
---@param i integer -- *
---@return effecttype
function common.ConvertEffectType(i) end

---
---@param i integer -- *
---@return version
function common.ConvertVersion(i) end

---
---@param i integer -- *
---@return itemtype
function common.ConvertItemType(i) end

---
---@param i integer -- *
---@return attacktype
function common.ConvertAttackType(i) end

---
---@param i integer -- *
---@return damagetype
function common.ConvertDamageType(i) end

---
---@param i integer -- *
---@return weapontype
function common.ConvertWeaponType(i) end

---
---@param i integer -- *
---@return soundtype
function common.ConvertSoundType(i) end

---
---@param i integer -- *
---@return pathingtype
function common.ConvertPathingType(i) end

---
---@param orderIdString string -- *
---@return integer
function common.OrderId(orderIdString) end

---
---@param orderId integer -- *
---@return string
function common.OrderId2String(orderId) end

---
---@param unitIdString string -- *
---@return integer
function common.UnitId(unitIdString) end

---
---@param unitId integer -- *
---@return string
function common.UnitId2String(unitId) end

---
---@param abilityIdString string -- *
---@return integer
function common.AbilityId(abilityIdString) end

---
---@param abilityId integer -- *
---@return string
function common.AbilityId2String(abilityId) end

---
---@param objectId integer -- *
---@return string
function common.GetObjectName(objectId) end

---
---@param degrees real -- *
---@return real
function common.Deg2Rad(degrees) end

---
---@param radians real -- *
---@return real
function common.Rad2Deg(radians) end

---
---@param radians real -- *
---@return real
function common.Sin(radians) end

---
---@param radians real -- *
---@return real
function common.Cos(radians) end

---
---@param radians real -- *
---@return real
function common.Tan(radians) end

---
---@param y real -- *
---@return real
function common.Asin(y) end

---
---@param x real -- *
---@return real
function common.Acos(x) end

---
---@param x real -- *
---@return real
function common.Atan(x) end

---
---@param y real -- *
---@param x real -- *
---@return real
function common.Atan2(y, x) end

---
---@param x real -- *
---@return real
function common.SquareRoot(x) end

---
---@param x     real -- *
---@param power real -- *
---@return real
function common.Pow(x, power) end

---
---@param i integer -- *
---@return real
function common.I2R(i) end

---
---@param r real -- *
---@return integer
function common.R2I(r) end

---
---@param i integer -- *
---@return string
function common.I2S(i) end

---
---@param r real -- *
---@return string
function common.R2S(r) end

---
---@param r         real    -- *
---@param width     integer -- *
---@param precision integer -- *
---@return string
function common.R2SW(r, width, precision) end

---
---@param s string -- *
---@return integer
function common.S2I(s) end

---
---@param s string -- *
---@return real
function common.S2R(s) end

---
---@param h handle -- *
---@return integer
function common.GetHandleId(h) end

---
---@param source string  -- *
---@param start  integer -- *
---@param stop   integer -- *
---@return string
function common.SubString(source, start, stop) end

---
---@param s string -- *
---@return integer
function common.StringLength(s) end

---
---@param source string  -- *
---@param upper  boolean -- *
---@return string
function common.StringCase(source, upper) end

---
---@param s string -- *
---@return integer
function common.StringHash(s) end

---
---@param source string -- *
---@return string
function common.GetLocalizedString(source) end

---
---@param source string -- *
---@return integer
function common.GetLocalizedHotkey(source) end

---
---@param name string -- *
function common.SetMapName(name) end

---
---@param description string -- *
function common.SetMapDescription(description) end

---
---@param teamcount integer -- *
function common.SetTeams(teamcount) end

---
---@param playercount integer -- *
function common.SetPlayers(playercount) end

---
---@param whichStartLoc integer -- *
---@param x             real    -- *
---@param y             real    -- *
function common.DefineStartLocation(whichStartLoc, x, y) end

---
---@param whichStartLoc integer  -- *
---@param whichLocation location -- *
function common.DefineStartLocationLoc(whichStartLoc, whichLocation) end

---
---@param whichStartLoc integer -- *
---@param prioSlotCount integer -- *
function common.SetStartLocPrioCount(whichStartLoc, prioSlotCount) end

---
---@param whichStartLoc      integer      -- *
---@param prioSlotIndex      integer      -- *
---@param otherStartLocIndex integer      -- *
---@param priority           startlocprio -- *
function common.SetStartLocPrio(whichStartLoc, prioSlotIndex, otherStartLocIndex, priority) end

---
---@param whichStartLoc integer -- *
---@param prioSlotIndex integer -- *
---@return integer
function common.GetStartLocPrioSlot(whichStartLoc, prioSlotIndex) end

---
---@param whichStartLoc integer -- *
---@param prioSlotIndex integer -- *
---@return startlocprio
function common.GetStartLocPrio(whichStartLoc, prioSlotIndex) end

---
---@param whichGameType gametype -- *
---@param value         boolean  -- *
function common.SetGameTypeSupported(whichGameType, value) end

---
---@param whichMapFlag mapflag -- *
---@param value        boolean -- *
function common.SetMapFlag(whichMapFlag, value) end

---
---@param whichPlacementType placement -- *
function common.SetGamePlacement(whichPlacementType) end

---
---@param whichspeed gamespeed -- *
function common.SetGameSpeed(whichspeed) end

---
---@param whichdifficulty gamedifficulty -- *
function common.SetGameDifficulty(whichdifficulty) end

---
---@param whichdensity mapdensity -- *
function common.SetResourceDensity(whichdensity) end

---
---@param whichdensity mapdensity -- *
function common.SetCreatureDensity(whichdensity) end

---
---@return integer
function common.GetTeams() end

---
---@return integer
function common.GetPlayers() end

---
---@param whichGameType gametype -- *
---@return boolean
function common.IsGameTypeSupported(whichGameType) end

---
---@return gametype
function common.GetGameTypeSelected() end

---
---@param whichMapFlag mapflag -- *
---@return boolean
function common.IsMapFlagSet(whichMapFlag) end

---
---@return placement
function common.GetGamePlacement() end

---
---@return gamespeed
function common.GetGameSpeed() end

---
---@return gamedifficulty
function common.GetGameDifficulty() end

---
---@return mapdensity
function common.GetResourceDensity() end

---
---@return mapdensity
function common.GetCreatureDensity() end

---
---@param whichStartLocation integer -- *
---@return real
function common.GetStartLocationX(whichStartLocation) end

---
---@param whichStartLocation integer -- *
---@return real
function common.GetStartLocationY(whichStartLocation) end

---
---@param whichStartLocation integer -- *
---@return location
function common.GetStartLocationLoc(whichStartLocation) end

---
---@param whichPlayer player  -- *
---@param whichTeam   integer -- *
function common.SetPlayerTeam(whichPlayer, whichTeam) end

---
---@param whichPlayer   player  -- *
---@param startLocIndex integer -- *
function common.SetPlayerStartLocation(whichPlayer, startLocIndex) end

---
---@param whichPlayer   player  -- *
---@param startLocIndex integer -- *
function common.ForcePlayerStartLocation(whichPlayer, startLocIndex) end

---
---@param whichPlayer player      -- *
---@param color       playercolor -- *
function common.SetPlayerColor(whichPlayer, color) end

---
---@param sourcePlayer         player       -- *
---@param otherPlayer          player       -- *
---@param whichAllianceSetting alliancetype -- *
---@param value                boolean      -- *
function common.SetPlayerAlliance(sourcePlayer, otherPlayer, whichAllianceSetting, value) end

---
---@param sourcePlayer  player      -- *
---@param otherPlayer   player      -- *
---@param whichResource playerstate -- *
---@param rate          integer     -- *
function common.SetPlayerTaxRate(sourcePlayer, otherPlayer, whichResource, rate) end

---
---@param whichPlayer         player         -- *
---@param whichRacePreference racepreference -- *
function common.SetPlayerRacePreference(whichPlayer, whichRacePreference) end

---
---@param whichPlayer player  -- *
---@param value       boolean -- *
function common.SetPlayerRaceSelectable(whichPlayer, value) end

---
---@param whichPlayer player     -- *
---@param controlType mapcontrol -- *
function common.SetPlayerController(whichPlayer, controlType) end

---
---@param whichPlayer player -- *
---@param name        string -- *
function common.SetPlayerName(whichPlayer, name) end

---
---@param whichPlayer player  -- *
---@param flag        boolean -- *
function common.SetPlayerOnScoreScreen(whichPlayer, flag) end

---
---@param whichPlayer player -- *
---@return integer
function common.GetPlayerTeam(whichPlayer) end

---
---@param whichPlayer player -- *
---@return integer
function common.GetPlayerStartLocation(whichPlayer) end

---
---@param whichPlayer player -- *
---@return playercolor
function common.GetPlayerColor(whichPlayer) end

---
---@param whichPlayer player -- *
---@return boolean
function common.GetPlayerSelectable(whichPlayer) end

---
---@param whichPlayer player -- *
---@return mapcontrol
function common.GetPlayerController(whichPlayer) end

---
---@param whichPlayer player -- *
---@return playerslotstate
function common.GetPlayerSlotState(whichPlayer) end

---
---@param sourcePlayer  player      -- *
---@param otherPlayer   player      -- *
---@param whichResource playerstate -- *
---@return integer
function common.GetPlayerTaxRate(sourcePlayer, otherPlayer, whichResource) end

---
---@param whichPlayer player         -- *
---@param pref        racepreference -- *
---@return boolean
function common.IsPlayerRacePrefSet(whichPlayer, pref) end

---
---@param whichPlayer player -- *
---@return string
function common.GetPlayerName(whichPlayer) end

---
---@return timer
function common.CreateTimer() end

---
---@param whichTimer timer -- *
function common.DestroyTimer(whichTimer) end

---
---@param whichTimer  timer   -- *
---@param timeout     real    -- *
---@param periodic    boolean -- *
---@param handlerFunc code?   -- *
function common.TimerStart(whichTimer, timeout, periodic, handlerFunc) end

---
---@param whichTimer timer -- *
---@return real
function common.TimerGetElapsed(whichTimer) end

---
---@param whichTimer timer -- *
---@return real
function common.TimerGetRemaining(whichTimer) end

---
---@param whichTimer timer -- *
---@return real
function common.TimerGetTimeout(whichTimer) end

---
---@param whichTimer timer -- *
function common.PauseTimer(whichTimer) end

---
---@param whichTimer timer -- *
function common.ResumeTimer(whichTimer) end

---
---@return timer
function common.GetExpiredTimer() end

---
---@return group
function common.CreateGroup() end

---
---@param whichGroup group -- *
function common.DestroyGroup(whichGroup) end

---
---@param whichGroup group -- *
---@param whichUnit  unit  -- *
function common.GroupAddUnit(whichGroup, whichUnit) end

---
---@param whichGroup group -- *
---@param whichUnit  unit  -- *
function common.GroupRemoveUnit(whichGroup, whichUnit) end

---
---@param whichGroup group -- *
function common.GroupClear(whichGroup) end

---
---@param whichGroup group    -- *
---@param unitname   string   -- *
---@param filter     boolexpr -- *
function common.GroupEnumUnitsOfType(whichGroup, unitname, filter) end

---
---@param whichGroup  group    -- *
---@param whichPlayer player   -- *
---@param filter      boolexpr -- *
function common.GroupEnumUnitsOfPlayer(whichGroup, whichPlayer, filter) end

---
---@param whichGroup group    -- *
---@param unitname   string   -- *
---@param filter     boolexpr -- *
---@param countLimit integer  -- *
function common.GroupEnumUnitsOfTypeCounted(whichGroup, unitname, filter, countLimit) end

---
---@param whichGroup group    -- *
---@param r          rect     -- *
---@param filter     boolexpr -- *
function common.GroupEnumUnitsInRect(whichGroup, r, filter) end

---
---@param whichGroup group    -- *
---@param r          rect     -- *
---@param filter     boolexpr -- *
---@param countLimit integer  -- *
function common.GroupEnumUnitsInRectCounted(whichGroup, r, filter, countLimit) end

---
---@param whichGroup group    -- *
---@param x          real     -- *
---@param y          real     -- *
---@param radius     real     -- *
---@param filter     boolexpr -- *
function common.GroupEnumUnitsInRange(whichGroup, x, y, radius, filter) end

---
---@param whichGroup    group    -- *
---@param whichLocation location -- *
---@param radius        real     -- *
---@param filter        boolexpr -- *
function common.GroupEnumUnitsInRangeOfLoc(whichGroup, whichLocation, radius, filter) end

---
---@param whichGroup group    -- *
---@param x          real     -- *
---@param y          real     -- *
---@param radius     real     -- *
---@param filter     boolexpr -- *
---@param countLimit integer  -- *
function common.GroupEnumUnitsInRangeCounted(whichGroup, x, y, radius, filter, countLimit) end

---
---@param whichGroup    group    -- *
---@param whichLocation location -- *
---@param radius        real     -- *
---@param filter        boolexpr -- *
---@param countLimit    integer  -- *
function common.GroupEnumUnitsInRangeOfLocCounted(whichGroup, whichLocation, radius, filter, countLimit) end

---
---@param whichGroup  group    -- *
---@param whichPlayer player   -- *
---@param filter      boolexpr -- *
function common.GroupEnumUnitsSelected(whichGroup, whichPlayer, filter) end

---
---@param whichGroup group  -- *
---@param order      string -- *
---@return boolean
function common.GroupImmediateOrder(whichGroup, order) end

---
---@param whichGroup group   -- *
---@param order      integer -- *
---@return boolean
function common.GroupImmediateOrderById(whichGroup, order) end

---
---@param whichGroup group  -- *
---@param order      string -- *
---@param x          real   -- *
---@param y          real   -- *
---@return boolean
function common.GroupPointOrder(whichGroup, order, x, y) end

---
---@param whichGroup    group    -- *
---@param order         string   -- *
---@param whichLocation location -- *
---@return boolean
function common.GroupPointOrderLoc(whichGroup, order, whichLocation) end

---
---@param whichGroup group   -- *
---@param order      integer -- *
---@param x          real    -- *
---@param y          real    -- *
---@return boolean
function common.GroupPointOrderById(whichGroup, order, x, y) end

---
---@param whichGroup    group    -- *
---@param order         integer  -- *
---@param whichLocation location -- *
---@return boolean
function common.GroupPointOrderByIdLoc(whichGroup, order, whichLocation) end

---
---@param whichGroup   group  -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function common.GroupTargetOrder(whichGroup, order, targetWidget) end

---
---@param whichGroup   group   -- *
---@param order        integer -- *
---@param targetWidget widget  -- *
---@return boolean
function common.GroupTargetOrderById(whichGroup, order, targetWidget) end

---
---@param whichGroup group -- *
---@param callback   code  -- *
function common.ForGroup(whichGroup, callback) end

---
---@param whichGroup group -- *
---@return unit
function common.FirstOfGroup(whichGroup) end

---
---@return force
function common.CreateForce() end

---
---@param whichForce force -- *
function common.DestroyForce(whichForce) end

---
---@param whichForce  force  -- *
---@param whichPlayer player -- *
function common.ForceAddPlayer(whichForce, whichPlayer) end

---
---@param whichForce  force  -- *
---@param whichPlayer player -- *
function common.ForceRemovePlayer(whichForce, whichPlayer) end

---
---@param whichForce force -- *
function common.ForceClear(whichForce) end

---
---@param whichForce force    -- *
---@param filter     boolexpr -- *
function common.ForceEnumPlayers(whichForce, filter) end

---
---@param whichForce force    -- *
---@param filter     boolexpr -- *
---@param countLimit integer  -- *
function common.ForceEnumPlayersCounted(whichForce, filter, countLimit) end

---
---@param whichForce  force    -- *
---@param whichPlayer player   -- *
---@param filter      boolexpr -- *
function common.ForceEnumAllies(whichForce, whichPlayer, filter) end

---
---@param whichForce  force    -- *
---@param whichPlayer player   -- *
---@param filter      boolexpr -- *
function common.ForceEnumEnemies(whichForce, whichPlayer, filter) end

---
---@param whichForce force -- *
---@param callback   code  -- *
function common.ForForce(whichForce, callback) end

---
---@param minx real -- *
---@param miny real -- *
---@param maxx real -- *
---@param maxy real -- *
---@return rect
function common.Rect(minx, miny, maxx, maxy) end

---
---@param min location -- *
---@param max location -- *
---@return rect
function common.RectFromLoc(min, max) end

---
---@param whichRect rect -- *
function common.RemoveRect(whichRect) end

---
---@param whichRect rect -- *
---@param minx      real -- *
---@param miny      real -- *
---@param maxx      real -- *
---@param maxy      real -- *
function common.SetRect(whichRect, minx, miny, maxx, maxy) end

---
---@param whichRect rect     -- *
---@param min       location -- *
---@param max       location -- *
function common.SetRectFromLoc(whichRect, min, max) end

---
---@param whichRect  rect -- *
---@param newCenterX real -- *
---@param newCenterY real -- *
function common.MoveRectTo(whichRect, newCenterX, newCenterY) end

---
---@param whichRect    rect     -- *
---@param newCenterLoc location -- *
function common.MoveRectToLoc(whichRect, newCenterLoc) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectCenterX(whichRect) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectCenterY(whichRect) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectMinX(whichRect) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectMinY(whichRect) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectMaxX(whichRect) end

---
---@param whichRect rect -- *
---@return real
function common.GetRectMaxY(whichRect) end

---
---@return region
function common.CreateRegion() end

---
---@param whichRegion region -- *
function common.RemoveRegion(whichRegion) end

---
---@param whichRegion region -- *
---@param r           rect   -- *
function common.RegionAddRect(whichRegion, r) end

---
---@param whichRegion region -- *
---@param r           rect   -- *
function common.RegionClearRect(whichRegion, r) end

---
---@param whichRegion region -- *
---@param x           real   -- *
---@param y           real   -- *
function common.RegionAddCell(whichRegion, x, y) end

---
---@param whichRegion   region   -- *
---@param whichLocation location -- *
function common.RegionAddCellAtLoc(whichRegion, whichLocation) end

---
---@param whichRegion region -- *
---@param x           real   -- *
---@param y           real   -- *
function common.RegionClearCell(whichRegion, x, y) end

---
---@param whichRegion   region   -- *
---@param whichLocation location -- *
function common.RegionClearCellAtLoc(whichRegion, whichLocation) end

---
---@param x real -- *
---@param y real -- *
---@return location
function common.Location(x, y) end

---
---@param whichLocation location -- *
function common.RemoveLocation(whichLocation) end

---
---@param whichLocation location -- *
---@param newX          real     -- *
---@param newY          real     -- *
function common.MoveLocation(whichLocation, newX, newY) end

---
---@param whichLocation location -- *
---@return real
function common.GetLocationX(whichLocation) end

---
---@param whichLocation location -- *
---@return real
function common.GetLocationY(whichLocation) end

---
---@param whichLocation location -- *
---@return real
function common.GetLocationZ(whichLocation) end

---
---@param whichRegion region -- *
---@param whichUnit   unit   -- *
---@return boolean
function common.IsUnitInRegion(whichRegion, whichUnit) end

---
---@param whichRegion region -- *
---@param x           real   -- *
---@param y           real   -- *
---@return boolean
function common.IsPointInRegion(whichRegion, x, y) end

---
---@param whichRegion   region   -- *
---@param whichLocation location -- *
---@return boolean
function common.IsLocationInRegion(whichRegion, whichLocation) end

---
---@return rect
function common.GetWorldBounds() end

---
---@return trigger
function common.CreateTrigger() end

---
---@param whichTrigger trigger -- *
function common.DestroyTrigger(whichTrigger) end

---
---@param whichTrigger trigger -- *
function common.ResetTrigger(whichTrigger) end

---
---@param whichTrigger trigger -- *
function common.EnableTrigger(whichTrigger) end

---
---@param whichTrigger trigger -- *
function common.DisableTrigger(whichTrigger) end

---
---@param whichTrigger trigger -- *
---@return boolean
function common.IsTriggerEnabled(whichTrigger) end

---
---@param whichTrigger trigger -- *
---@param flag         boolean -- *
function common.TriggerWaitOnSleeps(whichTrigger, flag) end

---
---@param whichTrigger trigger -- *
---@return boolean
function common.IsTriggerWaitOnSleeps(whichTrigger) end

---
---@return unit
function common.GetFilterUnit() end

---
---@return unit
function common.GetEnumUnit() end

---
---@return destructable
function common.GetFilterDestructable() end

---
---@return destructable
function common.GetEnumDestructable() end

---
---@return item
function common.GetFilterItem() end

---
---@return item
function common.GetEnumItem() end

---
---@return player
function common.GetFilterPlayer() end

---
---@return player
function common.GetEnumPlayer() end

---
---@return trigger
function common.GetTriggeringTrigger() end

---
---@return eventid
function common.GetTriggerEventId() end

---
---@param whichTrigger trigger -- *
---@return integer
function common.GetTriggerEvalCount(whichTrigger) end

---
---@param whichTrigger trigger -- *
---@return integer
function common.GetTriggerExecCount(whichTrigger) end

---
---@param funcName string -- *
function common.ExecuteFunc(funcName) end

---
---@param operandA boolexpr -- *
---@param operandB boolexpr -- *
---@return boolexpr
function common.And(operandA, operandB) end

---
---@param operandA boolexpr -- *
---@param operandB boolexpr -- *
---@return boolexpr
function common.Or(operandA, operandB) end

---
---@param operand boolexpr -- *
---@return boolexpr
function common.Not(operand) end

---
---@param func code -- *
---@return conditionfunc
function common.Condition(func) end

---
---@param c conditionfunc -- *
function common.DestroyCondition(c) end

---
---@param func code -- *
---@return filterfunc
function common.Filter(func) end

---
---@param f filterfunc -- *
function common.DestroyFilter(f) end

---
---@param e boolexpr -- *
function common.DestroyBoolExpr(e) end

---
---@param whichTrigger trigger -- *
---@param varName      string  -- *
---@param opcode       limitop -- *
---@param limitval     real    -- *
---@return event
function common.TriggerRegisterVariableEvent(whichTrigger, varName, opcode, limitval) end

---
---@return string
function common.string() end

---
---@param whichTrigger trigger -- *
---@param timeout      real    -- *
---@param periodic     boolean -- *
---@return event
function common.TriggerRegisterTimerEvent(whichTrigger, timeout, periodic) end

---
---@param whichTrigger trigger -- *
---@param t            timer   -- *
---@return event
function common.TriggerRegisterTimerExpireEvent(whichTrigger, t) end

---
---@param whichTrigger trigger   -- *
---@param whichState   gamestate -- *
---@param opcode       limitop   -- *
---@param limitval     real      -- *
---@return event
function common.TriggerRegisterGameStateEvent(whichTrigger, whichState, opcode, limitval) end

---
---@param whichTrigger trigger -- *
---@param whichDialog  dialog  -- *
---@return event
function common.TriggerRegisterDialogEvent(whichTrigger, whichDialog) end

---
---@param whichTrigger trigger -- *
---@param whichButton  button  -- *
---@return event
function common.TriggerRegisterDialogButtonEvent(whichTrigger, whichButton) end

---
---@return gamestate
function common.GetEventGameState() end

---
---@param whichTrigger   trigger   -- *
---@param whichGameEvent gameevent -- *
---@return event
function common.TriggerRegisterGameEvent(whichTrigger, whichGameEvent) end

---
---@return player
function common.GetWinningPlayer() end

---
---@param whichTrigger trigger  -- *
---@param whichRegion  region   -- *
---@param filter       boolexpr -- *
---@return event
function common.TriggerRegisterEnterRegion(whichTrigger, whichRegion, filter) end

---
---@return region
function common.GetTriggeringRegion() end

---
---@return unit
function common.GetEnteringUnit() end

---
---@param whichTrigger trigger  -- *
---@param whichRegion  region   -- *
---@param filter       boolexpr -- *
---@return event
function common.TriggerRegisterLeaveRegion(whichTrigger, whichRegion, filter) end

---
---@return unit
function common.GetLeavingUnit() end

---
---@param whichTrigger trigger   -- *
---@param t            trackable -- *
---@return event
function common.TriggerRegisterTrackableHitEvent(whichTrigger, t) end

---
---@param whichTrigger trigger   -- *
---@param t            trackable -- *
---@return event
function common.TriggerRegisterTrackableTrackEvent(whichTrigger, t) end

---
---@return trackable
function common.GetTriggeringTrackable() end

---
---@return button
function common.GetClickedButton() end

---
---@return dialog
function common.GetClickedDialog() end

---
---@return real
function common.GetTournamentFinishSoonTimeRemaining() end

---
---@return integer
function common.GetTournamentFinishNowRule() end

---
---@return player
function common.GetTournamentFinishNowPlayer() end

---
---@param whichPlayer player -- *
---@return integer
function common.GetTournamentScore(whichPlayer) end

---
---@return string
function common.GetSaveBasicFilename() end

---
---@param whichTrigger     trigger     -- *
---@param whichPlayer      player      -- *
---@param whichPlayerEvent playerevent -- *
---@return event
function common.TriggerRegisterPlayerEvent(whichTrigger, whichPlayer, whichPlayerEvent) end

---
---@return player
function common.GetTriggerPlayer() end

---
---@param whichTrigger         trigger         -- *
---@param whichPlayer          player          -- *
---@param whichPlayerUnitEvent playerunitevent -- *
---@param filter               boolexpr        -- *
---@return event
function common.TriggerRegisterPlayerUnitEvent(whichTrigger, whichPlayer, whichPlayerUnitEvent, filter) end

---
---@return unit
function common.GetLevelingUnit() end

---
---@return unit
function common.GetLearningUnit() end

---
---@return integer
function common.GetLearnedSkill() end

---
---@return integer
function common.GetLearnedSkillLevel() end

---
---@return unit
function common.GetRevivableUnit() end

---
---@return unit
function common.GetRevivingUnit() end

---
---@return unit
function common.GetAttacker() end

---
---@return unit
function common.GetRescuer() end

---
---@return unit
function common.GetDyingUnit() end

---
---@return unit
function common.GetKillingUnit() end

---
---@return unit
function common.GetDecayingUnit() end

---
---@return unit
function common.GetSelectedUnit() end

---
---@return unit
function common.GetConstructingStructure() end

---
---@return unit
function common.GetCancelledStructure() end

---
---@return unit
function common.GetConstructedStructure() end

---
---@return unit
function common.GetResearchingUnit() end

---
---@return integer
function common.GetResearched() end

---
---@return integer
function common.GetTrainedUnitType() end

---
---@return unit
function common.GetTrainedUnit() end

---
---@return unit
function common.GetDetectedUnit() end

---
---@return unit
function common.GetSummoningUnit() end

---
---@return unit
function common.GetSummonedUnit() end

---
---@return unit
function common.GetTransportUnit() end

---
---@return unit
function common.GetLoadedUnit() end

---
---@return unit
function common.GetSellingUnit() end

---
---@return unit
function common.GetSoldUnit() end

---
---@return unit
function common.GetBuyingUnit() end

---
---@return item
function common.GetSoldItem() end

---
---@return unit
function common.GetChangingUnit() end

---
---@return player
function common.GetChangingUnitPrevOwner() end

---
---@return unit
function common.GetManipulatingUnit() end

---
---@return item
function common.GetManipulatedItem() end

---
---@return unit
function common.GetOrderedUnit() end

---
---@return integer
function common.GetIssuedOrderId() end

---
---@return real
function common.GetOrderPointX() end

---
---@return real
function common.GetOrderPointY() end

---
---@return location
function common.GetOrderPointLoc() end

---
---@return widget
function common.GetOrderTarget() end

---
---@return destructable
function common.GetOrderTargetDestructable() end

---
---@return item
function common.GetOrderTargetItem() end

---
---@return unit
function common.GetOrderTargetUnit() end

---
---@return unit
function common.GetSpellAbilityUnit() end

---
---@return integer
function common.GetSpellAbilityId() end

---
---@return ability
function common.GetSpellAbility() end

---
---@return location
function common.GetSpellTargetLoc() end

---
---@return real
function common.GetSpellTargetX() end

---
---@return real
function common.GetSpellTargetY() end

---
---@return destructable
function common.GetSpellTargetDestructable() end

---
---@return item
function common.GetSpellTargetItem() end

---
---@return unit
function common.GetSpellTargetUnit() end

---
---@param whichTrigger  trigger      -- *
---@param whichPlayer   player       -- *
---@param whichAlliance alliancetype -- *
---@return event
function common.TriggerRegisterPlayerAllianceChange(whichTrigger, whichPlayer, whichAlliance) end

---
---@param whichTrigger trigger     -- *
---@param whichPlayer  player      -- *
---@param whichState   playerstate -- *
---@param opcode       limitop     -- *
---@param limitval     real        -- *
---@return event
function common.TriggerRegisterPlayerStateEvent(whichTrigger, whichPlayer, whichState, opcode, limitval) end

---
---@return playerstate
function common.GetEventPlayerState() end

---
---@param whichTrigger        trigger -- *
---@param whichPlayer         player  -- *
---@param chatMessageToDetect string  -- *
---@param exactMatchOnly      boolean -- *
---@return event
function common.TriggerRegisterPlayerChatEvent(whichTrigger, whichPlayer, chatMessageToDetect, exactMatchOnly) end

---
---@return string
function common.GetEventPlayerChatString() end

---
---@return string
function common.GetEventPlayerChatStringMatched() end

---
---@param whichTrigger trigger -- *
---@param whichWidget  widget  -- *
---@return event
function common.TriggerRegisterDeathEvent(whichTrigger, whichWidget) end

---
---@return unit
function common.GetTriggerUnit() end

---
---@param whichTrigger trigger   -- *
---@param whichUnit    unit      -- *
---@param whichState   unitstate -- *
---@param opcode       limitop   -- *
---@param limitval     real      -- *
---@return event
function common.TriggerRegisterUnitStateEvent(whichTrigger, whichUnit, whichState, opcode, limitval) end

---
---@return unitstate
function common.GetEventUnitState() end

---
---@param whichTrigger trigger   -- *
---@param whichUnit    unit      -- *
---@param whichEvent   unitevent -- *
---@return event
function common.TriggerRegisterUnitEvent(whichTrigger, whichUnit, whichEvent) end

---
---@return real
function common.GetEventDamage() end

---
---@return unit
function common.GetEventDamageSource() end

---
---@return player
function common.GetEventDetectingPlayer() end

---
---@param whichTrigger trigger   -- *
---@param whichUnit    unit      -- *
---@param whichEvent   unitevent -- *
---@param filter       boolexpr  -- *
---@return event
function common.TriggerRegisterFilterUnitEvent(whichTrigger, whichUnit, whichEvent, filter) end

---
---@return unit
function common.GetEventTargetUnit() end

---
---@param whichTrigger trigger  -- *
---@param whichUnit    unit     -- *
---@param range        real     -- *
---@param filter       boolexpr -- *
---@return event
function common.TriggerRegisterUnitInRange(whichTrigger, whichUnit, range, filter) end

---
---@param whichTrigger trigger  -- *
---@param condition    boolexpr -- *
---@return triggercondition
function common.TriggerAddCondition(whichTrigger, condition) end

---
---@param whichTrigger   trigger          -- *
---@param whichCondition triggercondition -- *
function common.TriggerRemoveCondition(whichTrigger, whichCondition) end

---
---@param whichTrigger trigger -- *
function common.TriggerClearConditions(whichTrigger) end

---
---@param whichTrigger trigger -- *
---@param actionFunc   code    -- *
---@return triggeraction
function common.TriggerAddAction(whichTrigger, actionFunc) end

---
---@param whichTrigger trigger       -- *
---@param whichAction  triggeraction -- *
function common.TriggerRemoveAction(whichTrigger, whichAction) end

---
---@param whichTrigger trigger -- *
function common.TriggerClearActions(whichTrigger) end

---
---@param timeout real -- *
function common.TriggerSleepAction(timeout) end

---
---@param s      sound -- *
---@param offset real  -- *
function common.TriggerWaitForSound(s, offset) end

---
---@param whichTrigger trigger -- *
---@return boolean
function common.TriggerEvaluate(whichTrigger) end

---
---@param whichTrigger trigger -- *
function common.TriggerExecute(whichTrigger) end

---
---@param whichTrigger trigger -- *
function common.TriggerExecuteWait(whichTrigger) end

---
function common.TriggerSyncStart() end

---
function common.TriggerSyncReady() end

---
---@param whichWidget widget -- *
---@return real
function common.GetWidgetLife(whichWidget) end

---
---@param whichWidget widget -- *
---@param newLife     real   -- *
function common.SetWidgetLife(whichWidget, newLife) end

---
---@param whichWidget widget -- *
---@return real
function common.GetWidgetX(whichWidget) end

---
---@param whichWidget widget -- *
---@return real
function common.GetWidgetY(whichWidget) end

---
---@return widget
function common.GetTriggerWidget() end

---
---@param objectid  integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@param face      real    -- *
---@param scale     real    -- *
---@param variation integer -- *
---@return destructable
function common.CreateDestructable(objectid, x, y, face, scale, variation) end

---
---@param objectid  integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@param z         real    -- *
---@param face      real    -- *
---@param scale     real    -- *
---@param variation integer -- *
---@return destructable
function common.CreateDestructableZ(objectid, x, y, z, face, scale, variation) end

---
---@param objectid  integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@param face      real    -- *
---@param scale     real    -- *
---@param variation integer -- *
---@return destructable
function common.CreateDeadDestructable(objectid, x, y, face, scale, variation) end

---
---@param objectid  integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@param z         real    -- *
---@param face      real    -- *
---@param scale     real    -- *
---@param variation integer -- *
---@return destructable
function common.CreateDeadDestructableZ(objectid, x, y, z, face, scale, variation) end

---
---@param d destructable -- *
function common.RemoveDestructable(d) end

---
---@param d destructable -- *
function common.KillDestructable(d) end

---
---@param d    destructable -- *
---@param flag boolean      -- *
function common.SetDestructableInvulnerable(d, flag) end

---
---@param d destructable -- *
---@return boolean
function common.IsDestructableInvulnerable(d) end

---
---@param r          rect     -- *
---@param filter     boolexpr -- *
---@param actionFunc code     -- *
function common.EnumDestructablesInRect(r, filter, actionFunc) end

---
---@param d destructable -- *
---@return integer
function common.GetDestructableTypeId(d) end

---
---@param d destructable -- *
---@return real
function common.GetDestructableX(d) end

---
---@param d destructable -- *
---@return real
function common.GetDestructableY(d) end

---
---@param d    destructable -- *
---@param life real         -- *
function common.SetDestructableLife(d, life) end

---
---@param d destructable -- *
---@return real
function common.GetDestructableLife(d) end

---
---@param d   destructable -- *
---@param max real         -- *
function common.SetDestructableMaxLife(d, max) end

---
---@param d destructable -- *
---@return real
function common.GetDestructableMaxLife(d) end

---
---@param d     destructable -- *
---@param life  real         -- *
---@param birth boolean      -- *
function common.DestructableRestoreLife(d, life, birth) end

---
---@param d              destructable -- *
---@param whichAnimation string       -- *
function common.QueueDestructableAnimation(d, whichAnimation) end

---
---@param d              destructable -- *
---@param whichAnimation string       -- *
function common.SetDestructableAnimation(d, whichAnimation) end

---
---@param d           destructable -- *
---@param speedFactor real         -- *
function common.SetDestructableAnimationSpeed(d, speedFactor) end

---
---@param d    destructable -- *
---@param flag boolean      -- *
function common.ShowDestructable(d, flag) end

---
---@param d destructable -- *
---@return real
function common.GetDestructableOccluderHeight(d) end

---
---@param d      destructable -- *
---@param height real         -- *
function common.SetDestructableOccluderHeight(d, height) end

---
---@param d destructable -- *
---@return string
function common.GetDestructableName(d) end

---
---@return destructable
function common.GetTriggerDestructable() end

---
---@param itemid integer -- *
---@param x      real    -- *
---@param y      real    -- *
---@return item
function common.CreateItem(itemid, x, y) end

---
---@param whichItem item -- *
function common.RemoveItem(whichItem) end

---
---@param whichItem item -- *
---@return player
function common.GetItemPlayer(whichItem) end

---
---@param i item -- *
---@return integer
function common.GetItemTypeId(i) end

---
---@param i item -- *
---@return real
function common.GetItemX(i) end

---
---@param i item -- *
---@return real
function common.GetItemY(i) end

---
---@param i item -- *
---@param x real -- *
---@param y real -- *
function common.SetItemPosition(i, x, y) end

---
---@param whichItem item    -- *
---@param flag      boolean -- *
function common.SetItemDropOnDeath(whichItem, flag) end

---
---@param i    item    -- *
---@param flag boolean -- *
function common.SetItemDroppable(i, flag) end

---
---@param i    item    -- *
---@param flag boolean -- *
function common.SetItemPawnable(i, flag) end

---
---@param whichItem   item    -- *
---@param whichPlayer player  -- *
---@param changeColor boolean -- *
function common.SetItemPlayer(whichItem, whichPlayer, changeColor) end

---
---@param whichItem item    -- *
---@param flag      boolean -- *
function common.SetItemInvulnerable(whichItem, flag) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemInvulnerable(whichItem) end

---
---@param whichItem item    -- *
---@param show      boolean -- *
function common.SetItemVisible(whichItem, show) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemVisible(whichItem) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemOwned(whichItem) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemPowerup(whichItem) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemSellable(whichItem) end

---
---@param whichItem item -- *
---@return boolean
function common.IsItemPawnable(whichItem) end

---
---@param itemId integer -- *
---@return boolean
function common.IsItemIdPowerup(itemId) end

---
---@param itemId integer -- *
---@return boolean
function common.IsItemIdSellable(itemId) end

---
---@param itemId integer -- *
---@return boolean
function common.IsItemIdPawnable(itemId) end

---
---@param r          rect     -- *
---@param filter     boolexpr -- *
---@param actionFunc code     -- *
function common.EnumItemsInRect(r, filter, actionFunc) end

---
---@param whichItem item -- *
---@return integer
function common.GetItemLevel(whichItem) end

---
---@param whichItem item -- *
---@return itemtype
function common.GetItemType(whichItem) end

---
---@param whichItem item    -- *
---@param unitId    integer -- *
function common.SetItemDropID(whichItem, unitId) end

---
---@param whichItem item -- *
---@return string
function common.GetItemName(whichItem) end

---
---@param whichItem item -- *
---@return integer
function common.GetItemCharges(whichItem) end

---
---@param whichItem item    -- *
---@param charges   integer -- *
function common.SetItemCharges(whichItem, charges) end

---
---@param whichItem item -- *
---@return integer
function common.GetItemUserData(whichItem) end

---
---@param whichItem item    -- *
---@param data      integer -- *
function common.SetItemUserData(whichItem, data) end

---
---@param id     player  -- *
---@param unitid integer -- *
---@param x      real    -- *
---@param y      real    -- *
---@param face   real    -- *
---@return unit
function common.CreateUnit(id, unitid, x, y, face) end

---
---@param whichPlayer player -- *
---@param unitname    string -- *
---@param x           real   -- *
---@param y           real   -- *
---@param face        real   -- *
---@return unit
function common.CreateUnitByName(whichPlayer, unitname, x, y, face) end

---
---@param id            player   -- *
---@param unitid        integer  -- *
---@param whichLocation location -- *
---@param face          real     -- *
---@return unit
function common.CreateUnitAtLoc(id, unitid, whichLocation, face) end

---
---@param id            player   -- *
---@param unitname      string   -- *
---@param whichLocation location -- *
---@param face          real     -- *
---@return unit
function common.CreateUnitAtLocByName(id, unitname, whichLocation, face) end

---
---@param whichPlayer player  -- *
---@param unitid      integer -- *
---@param x           real    -- *
---@param y           real    -- *
---@param face        real    -- *
---@return unit
function common.CreateCorpse(whichPlayer, unitid, x, y, face) end

---
---@param whichUnit unit -- *
function common.KillUnit(whichUnit) end

---
---@param whichUnit unit -- *
function common.RemoveUnit(whichUnit) end

---
---@param whichUnit unit    -- *
---@param show      boolean -- *
function common.ShowUnit(whichUnit, show) end

---
---@param whichUnit      unit      -- *
---@param whichUnitState unitstate -- *
---@param newVal         real      -- *
function common.SetUnitState(whichUnit, whichUnitState, newVal) end

---
---@param whichUnit unit -- *
---@param newX      real -- *
function common.SetUnitX(whichUnit, newX) end

---
---@param whichUnit unit -- *
---@param newY      real -- *
function common.SetUnitY(whichUnit, newY) end

---
---@param whichUnit unit -- *
---@param newX      real -- *
---@param newY      real -- *
function common.SetUnitPosition(whichUnit, newX, newY) end

---
---@param whichUnit     unit     -- *
---@param whichLocation location -- *
function common.SetUnitPositionLoc(whichUnit, whichLocation) end

---
---@param whichUnit   unit -- *
---@param facingAngle real -- *
function common.SetUnitFacing(whichUnit, facingAngle) end

---
---@param whichUnit   unit -- *
---@param facingAngle real -- *
---@param duration    real -- *
function common.SetUnitFacingTimed(whichUnit, facingAngle, duration) end

---
---@param whichUnit unit -- *
---@param newSpeed  real -- *
function common.SetUnitMoveSpeed(whichUnit, newSpeed) end

---
---@param whichUnit unit -- *
---@param newHeight real -- *
---@param rate      real -- *
function common.SetUnitFlyHeight(whichUnit, newHeight, rate) end

---
---@param whichUnit    unit -- *
---@param newTurnSpeed real -- *
function common.SetUnitTurnSpeed(whichUnit, newTurnSpeed) end

---
---@param whichUnit          unit -- *
---@param newPropWindowAngle real -- *
function common.SetUnitPropWindow(whichUnit, newPropWindowAngle) end

---
---@param whichUnit       unit -- *
---@param newAcquireRange real -- *
function common.SetUnitAcquireRange(whichUnit, newAcquireRange) end

---
---@param whichUnit  unit    -- *
---@param creepGuard boolean -- *
function common.SetUnitCreepGuard(whichUnit, creepGuard) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitAcquireRange(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitTurnSpeed(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitPropWindow(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitFlyHeight(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitDefaultAcquireRange(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitDefaultTurnSpeed(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitDefaultPropWindow(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitDefaultFlyHeight(whichUnit) end

---
---@param whichUnit   unit    -- *
---@param whichPlayer player  -- *
---@param changeColor boolean -- *
function common.SetUnitOwner(whichUnit, whichPlayer, changeColor) end

---
---@param whichUnit  unit        -- *
---@param whichColor playercolor -- *
function common.SetUnitColor(whichUnit, whichColor) end

---
---@param whichUnit unit -- *
---@param scaleX    real -- *
---@param scaleY    real -- *
---@param scaleZ    real -- *
function common.SetUnitScale(whichUnit, scaleX, scaleY, scaleZ) end

---
---@param whichUnit unit -- *
---@param timeScale real -- *
function common.SetUnitTimeScale(whichUnit, timeScale) end

---
---@param whichUnit unit -- *
---@param blendTime real -- *
function common.SetUnitBlendTime(whichUnit, blendTime) end

---
---@param whichUnit unit    -- *
---@param red       integer -- *
---@param green     integer -- *
---@param blue      integer -- *
---@param alpha     integer -- *
function common.SetUnitVertexColor(whichUnit, red, green, blue, alpha) end

---
---@param whichUnit      unit   -- *
---@param whichAnimation string -- *
function common.QueueUnitAnimation(whichUnit, whichAnimation) end

---
---@param whichUnit      unit   -- *
---@param whichAnimation string -- *
function common.SetUnitAnimation(whichUnit, whichAnimation) end

---
---@param whichUnit      unit    -- *
---@param whichAnimation integer -- *
function common.SetUnitAnimationByIndex(whichUnit, whichAnimation) end

---
---@param whichUnit      unit          -- *
---@param whichAnimation string        -- *
---@param rarity         raritycontrol -- *
function common.SetUnitAnimationWithRarity(whichUnit, whichAnimation, rarity) end

---
---@param whichUnit      unit    -- *
---@param animProperties string  -- *
---@param add            boolean -- *
function common.AddUnitAnimationProperties(whichUnit, animProperties, add) end

---
---@param whichUnit    unit   -- *
---@param whichBone    string -- *
---@param lookAtTarget unit   -- *
---@param offsetX      real   -- *
---@param offsetY      real   -- *
---@param offsetZ      real   -- *
function common.SetUnitLookAt(whichUnit, whichBone, lookAtTarget, offsetX, offsetY, offsetZ) end

---
---@param whichUnit unit -- *
function common.ResetUnitLookAt(whichUnit) end

---
---@param whichUnit     unit    -- *
---@param byWhichPlayer player  -- *
---@param flag          boolean -- *
function common.SetUnitRescuable(whichUnit, byWhichPlayer, flag) end

---
---@param whichUnit unit -- *
---@param range     real -- *
function common.SetUnitRescueRange(whichUnit, range) end

---
---@param whichHero unit    -- *
---@param newStr    integer -- *
---@param permanent boolean -- *
function common.SetHeroStr(whichHero, newStr, permanent) end

---
---@param whichHero unit    -- *
---@param newAgi    integer -- *
---@param permanent boolean -- *
function common.SetHeroAgi(whichHero, newAgi, permanent) end

---
---@param whichHero unit    -- *
---@param newInt    integer -- *
---@param permanent boolean -- *
function common.SetHeroInt(whichHero, newInt, permanent) end

---
---@param whichHero      unit    -- *
---@param includeBonuses boolean -- *
---@return integer
function common.GetHeroStr(whichHero, includeBonuses) end

---
---@param whichHero      unit    -- *
---@param includeBonuses boolean -- *
---@return integer
function common.GetHeroAgi(whichHero, includeBonuses) end

---
---@param whichHero      unit    -- *
---@param includeBonuses boolean -- *
---@return integer
function common.GetHeroInt(whichHero, includeBonuses) end

---
---@param whichHero     unit    -- *
---@param howManyLevels integer -- *
---@return boolean
function common.UnitStripHeroLevel(whichHero, howManyLevels) end

---
---@param whichHero unit -- *
---@return integer
function common.GetHeroXP(whichHero) end

---
---@param whichHero    unit    -- *
---@param newXpVal     integer -- *
---@param showEyeCandy boolean -- *
function common.SetHeroXP(whichHero, newXpVal, showEyeCandy) end

---
---@param whichHero unit -- *
---@return integer
function common.GetHeroSkillPoints(whichHero) end

---
---@param whichHero       unit    -- *
---@param skillPointDelta integer -- *
---@return boolean
function common.UnitModifySkillPoints(whichHero, skillPointDelta) end

---
---@param whichHero    unit    -- *
---@param xpToAdd      integer -- *
---@param showEyeCandy boolean -- *
function common.AddHeroXP(whichHero, xpToAdd, showEyeCandy) end

---
---@param whichHero    unit    -- *
---@param level        integer -- *
---@param showEyeCandy boolean -- *
function common.SetHeroLevel(whichHero, level, showEyeCandy) end

---
---@param whichHero unit -- *
---@return integer
function common.GetHeroLevel(whichHero) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitLevel(whichUnit) end

---
---@param whichHero unit -- *
---@return string
function common.GetHeroProperName(whichHero) end

---
---@param whichHero unit    -- *
---@param flag      boolean -- *
function common.SuspendHeroXP(whichHero, flag) end

---
---@param whichHero unit -- *
---@return boolean
function common.IsSuspendedXP(whichHero) end

---
---@param whichHero unit    -- *
---@param abilcode  integer -- *
function common.SelectHeroSkill(whichHero, abilcode) end

---
---@param whichUnit unit    -- *
---@param abilcode  integer -- *
---@return integer
function common.GetUnitAbilityLevel(whichUnit, abilcode) end

---
---@param whichUnit unit    -- *
---@param abilcode  integer -- *
---@return integer
function common.DecUnitAbilityLevel(whichUnit, abilcode) end

---
---@param whichUnit unit    -- *
---@param abilcode  integer -- *
---@return integer
function common.IncUnitAbilityLevel(whichUnit, abilcode) end

---
---@param whichUnit unit    -- *
---@param abilcode  integer -- *
---@param level     integer -- *
---@return integer
function common.SetUnitAbilityLevel(whichUnit, abilcode, level) end

---
---@param whichHero  unit    -- *
---@param x          real    -- *
---@param y          real    -- *
---@param doEyecandy boolean -- *
---@return boolean
function common.ReviveHero(whichHero, x, y, doEyecandy) end

---
---@param whichHero  unit     -- *
---@param loc        location -- *
---@param doEyecandy boolean  -- *
---@return boolean
function common.ReviveHeroLoc(whichHero, loc, doEyecandy) end

---
---@param whichUnit unit    -- *
---@param exploded  boolean -- *
function common.SetUnitExploded(whichUnit, exploded) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.SetUnitInvulnerable(whichUnit, flag) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.PauseUnit(whichUnit, flag) end

---
---@param whichHero unit -- *
---@return boolean
function common.IsUnitPaused(whichHero) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.SetUnitPathing(whichUnit, flag) end

---
function common.ClearSelection() end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.SelectUnit(whichUnit, flag) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitPointValue(whichUnit) end

---
---@param unitType integer -- *
---@return integer
function common.GetUnitPointValueByType(unitType) end

---
---@param unitType      integer -- *
---@param newPointValue integer -- *
function common.SetUnitPointValueByType(unitType, newPointValue) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@return boolean
function common.UnitAddItem(whichUnit, whichItem) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
---@return item
function common.UnitAddItemById(whichUnit, itemId) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
---@param itemSlot  integer -- *
---@return boolean
function common.UnitAddItemToSlotById(whichUnit, itemId, itemSlot) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
function common.UnitRemoveItem(whichUnit, whichItem) end

---
---@param whichUnit unit    -- *
---@param itemSlot  integer -- *
---@return item
function common.UnitRemoveItemFromSlot(whichUnit, itemSlot) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@return boolean
function common.UnitHasItem(whichUnit, whichItem) end

---
---@param whichUnit unit    -- *
---@param itemSlot  integer -- *
---@return item
function common.UnitItemInSlot(whichUnit, itemSlot) end

---
---@param whichUnit unit -- *
---@return integer
function common.UnitInventorySize(whichUnit) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@param x         real -- *
---@param y         real -- *
---@return boolean
function common.UnitDropItemPoint(whichUnit, whichItem, x, y) end

---
---@param whichUnit unit    -- *
---@param whichItem item    -- *
---@param slot      integer -- *
---@return boolean
function common.UnitDropItemSlot(whichUnit, whichItem, slot) end

---
---@param whichUnit unit   -- *
---@param whichItem item   -- *
---@param target    widget -- *
---@return boolean
function common.UnitDropItemTarget(whichUnit, whichItem, target) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@return boolean
function common.UnitUseItem(whichUnit, whichItem) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@param x         real -- *
---@param y         real -- *
---@return boolean
function common.UnitUseItemPoint(whichUnit, whichItem, x, y) end

---
---@param whichUnit unit   -- *
---@param whichItem item   -- *
---@param target    widget -- *
---@return boolean
function common.UnitUseItemTarget(whichUnit, whichItem, target) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitX(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitY(whichUnit) end

---
---@param whichUnit unit -- *
---@return location
function common.GetUnitLoc(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitFacing(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitMoveSpeed(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function common.GetUnitDefaultMoveSpeed(whichUnit) end

---
---@param whichUnit      unit      -- *
---@param whichUnitState unitstate -- *
---@return real
function common.GetUnitState(whichUnit, whichUnitState) end

---
---@param whichUnit unit -- *
---@return player
function common.GetOwningPlayer(whichUnit) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitTypeId(whichUnit) end

---
---@param whichUnit unit -- *
---@return race
function common.GetUnitRace(whichUnit) end

---
---@param whichUnit unit -- *
---@return string
function common.GetUnitName(whichUnit) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitFoodUsed(whichUnit) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitFoodMade(whichUnit) end

---
---@param unitId integer -- *
---@return integer
function common.GetFoodMade(unitId) end

---
---@param unitId integer -- *
---@return integer
function common.GetFoodUsed(unitId) end

---
---@param whichUnit unit    -- *
---@param useFood   boolean -- *
function common.SetUnitUseFood(whichUnit, useFood) end

---
---@param whichUnit unit -- *
---@return location
function common.GetUnitRallyPoint(whichUnit) end

---
---@param whichUnit unit -- *
---@return unit
function common.GetUnitRallyUnit(whichUnit) end

---
---@param whichUnit unit -- *
---@return destructable
function common.GetUnitRallyDestructable(whichUnit) end

---
---@param whichUnit  unit  -- *
---@param whichGroup group -- *
---@return boolean
function common.IsUnitInGroup(whichUnit, whichGroup) end

---
---@param whichUnit  unit  -- *
---@param whichForce force -- *
---@return boolean
function common.IsUnitInForce(whichUnit, whichForce) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitOwnedByPlayer(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitAlly(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitEnemy(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitVisible(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitDetected(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitInvisible(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitFogged(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitMasked(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsUnitSelected(whichUnit, whichPlayer) end

---
---@param whichUnit unit -- *
---@param whichRace race -- *
---@return boolean
function common.IsUnitRace(whichUnit, whichRace) end

---
---@param whichUnit     unit     -- *
---@param whichUnitType unittype -- *
---@return boolean
function common.IsUnitType(whichUnit, whichUnitType) end

---
---@param whichUnit          unit -- *
---@param whichSpecifiedUnit unit -- *
---@return boolean
function common.IsUnit(whichUnit, whichSpecifiedUnit) end

---
---@param whichUnit unit -- *
---@param otherUnit unit -- *
---@param distance  real -- *
---@return boolean
function common.IsUnitInRange(whichUnit, otherUnit, distance) end

---
---@param whichUnit unit -- *
---@param x         real -- *
---@param y         real -- *
---@param distance  real -- *
---@return boolean
function common.IsUnitInRangeXY(whichUnit, x, y, distance) end

---
---@param whichUnit     unit     -- *
---@param whichLocation location -- *
---@param distance      real     -- *
---@return boolean
function common.IsUnitInRangeLoc(whichUnit, whichLocation, distance) end

---
---@param whichUnit unit -- *
---@return boolean
function common.IsUnitHidden(whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function common.IsUnitIllusion(whichUnit) end

---
---@param whichUnit      unit -- *
---@param whichTransport unit -- *
---@return boolean
function common.IsUnitInTransport(whichUnit, whichTransport) end

---
---@param whichUnit unit -- *
---@return boolean
function common.IsUnitLoaded(whichUnit) end

---
---@param unitId integer -- *
---@return boolean
function common.IsHeroUnitId(unitId) end

---
---@param unitId        integer  -- *
---@param whichUnitType unittype -- *
---@return boolean
function common.IsUnitIdType(unitId, whichUnitType) end

---
---@param whichUnit   unit    -- *
---@param whichPlayer player  -- *
---@param share       boolean -- *
function common.UnitShareVision(whichUnit, whichPlayer, share) end

---
---@param whichUnit unit    -- *
---@param suspend   boolean -- *
function common.UnitSuspendDecay(whichUnit, suspend) end

---
---@param whichUnit     unit     -- *
---@param whichUnitType unittype -- *
---@return boolean
function common.UnitAddType(whichUnit, whichUnitType) end

---
---@param whichUnit     unit     -- *
---@param whichUnitType unittype -- *
---@return boolean
function common.UnitRemoveType(whichUnit, whichUnitType) end

---
---@param whichUnit unit    -- *
---@param abilityId integer -- *
---@return boolean
function common.UnitAddAbility(whichUnit, abilityId) end

---
---@param whichUnit unit    -- *
---@param abilityId integer -- *
---@return boolean
function common.UnitRemoveAbility(whichUnit, abilityId) end

---
---@param whichUnit unit    -- *
---@param permanent boolean -- *
---@param abilityId integer -- *
---@return boolean
function common.UnitMakeAbilityPermanent(whichUnit, permanent, abilityId) end

---
---@param whichUnit      unit    -- *
---@param removePositive boolean -- *
---@param removeNegative boolean -- *
function common.UnitRemoveBuffs(whichUnit, removePositive, removeNegative) end

---
---@param whichUnit      unit    -- *
---@param removePositive boolean -- *
---@param removeNegative boolean -- *
---@param magic          boolean -- *
---@param physical       boolean -- *
---@param timedLife      boolean -- *
---@param aura           boolean -- *
---@param autoDispel     boolean -- *
function common.UnitRemoveBuffsEx(whichUnit, removePositive, removeNegative, magic, physical, timedLife, aura, autoDispel) end

---
---@param whichUnit      unit    -- *
---@param removePositive boolean -- *
---@param removeNegative boolean -- *
---@param magic          boolean -- *
---@param physical       boolean -- *
---@param timedLife      boolean -- *
---@param aura           boolean -- *
---@param autoDispel     boolean -- *
---@return boolean
function common.UnitHasBuffsEx(whichUnit, removePositive, removeNegative, magic, physical, timedLife, aura, autoDispel) end

---
---@param whichUnit      unit    -- *
---@param removePositive boolean -- *
---@param removeNegative boolean -- *
---@param magic          boolean -- *
---@param physical       boolean -- *
---@param timedLife      boolean -- *
---@param aura           boolean -- *
---@param autoDispel     boolean -- *
---@return integer
function common.UnitCountBuffsEx(whichUnit, removePositive, removeNegative, magic, physical, timedLife, aura, autoDispel) end

---
---@param whichUnit unit    -- *
---@param add       boolean -- *
function common.UnitAddSleep(whichUnit, add) end

---
---@param whichUnit unit -- *
---@return boolean
function common.UnitCanSleep(whichUnit) end

---
---@param whichUnit unit    -- *
---@param add       boolean -- *
function common.UnitAddSleepPerm(whichUnit, add) end

---
---@param whichUnit unit -- *
---@return boolean
function common.UnitCanSleepPerm(whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function common.UnitIsSleeping(whichUnit) end

---
---@param whichUnit unit -- *
function common.UnitWakeUp(whichUnit) end

---
---@param whichUnit unit    -- *
---@param buffId    integer -- *
---@param duration  real    -- *
function common.UnitApplyTimedLife(whichUnit, buffId, duration) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
---@return boolean
function common.UnitIgnoreAlarm(whichUnit, flag) end

---
---@param whichUnit unit -- *
---@return boolean
function common.UnitIgnoreAlarmToggled(whichUnit) end

---
---@param whichUnit unit -- *
function common.UnitResetCooldown(whichUnit) end

---
---@param whichUnit              unit    -- *
---@param constructionPercentage integer -- *
function common.UnitSetConstructionProgress(whichUnit, constructionPercentage) end

---
---@param whichUnit         unit    -- *
---@param upgradePercentage integer -- *
function common.UnitSetUpgradeProgress(whichUnit, upgradePercentage) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.UnitPauseTimedLife(whichUnit, flag) end

---
---@param whichUnit unit    -- *
---@param flag      boolean -- *
function common.UnitSetUsesAltIcon(whichUnit, flag) end

---
---@param whichUnit  unit       -- *
---@param delay      real       -- *
---@param radius     real       -- *
---@param x          real       -- *
---@param y          real       -- *
---@param amount     real       -- *
---@param attack     boolean    -- *
---@param ranged     boolean    -- *
---@param attackType attacktype -- *
---@param damageType damagetype -- *
---@param weaponType weapontype -- *
---@return boolean
function common.UnitDamagePoint(whichUnit, delay, radius, x, y, amount, attack, ranged, attackType, damageType, weaponType) end

---
---@param whichUnit  unit       -- *
---@param target     widget     -- *
---@param amount     real       -- *
---@param attack     boolean    -- *
---@param ranged     boolean    -- *
---@param attackType attacktype -- *
---@param damageType damagetype -- *
---@param weaponType weapontype -- *
---@return boolean
function common.UnitDamageTarget(whichUnit, target, amount, attack, ranged, attackType, damageType, weaponType) end

---
---@param whichUnit unit   -- *
---@param order     string -- *
---@return boolean
function common.IssueImmediateOrder(whichUnit, order) end

---
---@param whichUnit unit    -- *
---@param order     integer -- *
---@return boolean
function common.IssueImmediateOrderById(whichUnit, order) end

---
---@param whichUnit unit   -- *
---@param order     string -- *
---@param x         real   -- *
---@param y         real   -- *
---@return boolean
function common.IssuePointOrder(whichUnit, order, x, y) end

---
---@param whichUnit     unit     -- *
---@param order         string   -- *
---@param whichLocation location -- *
---@return boolean
function common.IssuePointOrderLoc(whichUnit, order, whichLocation) end

---
---@param whichUnit unit    -- *
---@param order     integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@return boolean
function common.IssuePointOrderById(whichUnit, order, x, y) end

---
---@param whichUnit     unit     -- *
---@param order         integer  -- *
---@param whichLocation location -- *
---@return boolean
function common.IssuePointOrderByIdLoc(whichUnit, order, whichLocation) end

---
---@param whichUnit    unit   -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function common.IssueTargetOrder(whichUnit, order, targetWidget) end

---
---@param whichUnit    unit    -- *
---@param order        integer -- *
---@param targetWidget widget  -- *
---@return boolean
function common.IssueTargetOrderById(whichUnit, order, targetWidget) end

---
---@param whichUnit           unit   -- *
---@param order               string -- *
---@param x                   real   -- *
---@param y                   real   -- *
---@param instantTargetWidget widget -- *
---@return boolean
function common.IssueInstantPointOrder(whichUnit, order, x, y, instantTargetWidget) end

---
---@param whichUnit           unit    -- *
---@param order               integer -- *
---@param x                   real    -- *
---@param y                   real    -- *
---@param instantTargetWidget widget  -- *
---@return boolean
function common.IssueInstantPointOrderById(whichUnit, order, x, y, instantTargetWidget) end

---
---@param whichUnit           unit   -- *
---@param order               string -- *
---@param targetWidget        widget -- *
---@param instantTargetWidget widget -- *
---@return boolean
function common.IssueInstantTargetOrder(whichUnit, order, targetWidget, instantTargetWidget) end

---
---@param whichUnit           unit    -- *
---@param order               integer -- *
---@param targetWidget        widget  -- *
---@param instantTargetWidget widget  -- *
---@return boolean
function common.IssueInstantTargetOrderById(whichUnit, order, targetWidget, instantTargetWidget) end

---
---@param whichPeon   unit   -- *
---@param unitToBuild string -- *
---@param x           real   -- *
---@param y           real   -- *
---@return boolean
function common.IssueBuildOrder(whichPeon, unitToBuild, x, y) end

---
---@param whichPeon unit    -- *
---@param unitId    integer -- *
---@param x         real    -- *
---@param y         real    -- *
---@return boolean
function common.IssueBuildOrderById(whichPeon, unitId, x, y) end

---
---@param forWhichPlayer   player -- *
---@param neutralStructure unit   -- *
---@param unitToBuild      string -- *
---@return boolean
function common.IssueNeutralImmediateOrder(forWhichPlayer, neutralStructure, unitToBuild) end

---
---@param forWhichPlayer   player  -- *
---@param neutralStructure unit    -- *
---@param unitId           integer -- *
---@return boolean
function common.IssueNeutralImmediateOrderById(forWhichPlayer, neutralStructure, unitId) end

---
---@param forWhichPlayer   player -- *
---@param neutralStructure unit   -- *
---@param unitToBuild      string -- *
---@param x                real   -- *
---@param y                real   -- *
---@return boolean
function common.IssueNeutralPointOrder(forWhichPlayer, neutralStructure, unitToBuild, x, y) end

---
---@param forWhichPlayer   player  -- *
---@param neutralStructure unit    -- *
---@param unitId           integer -- *
---@param x                real    -- *
---@param y                real    -- *
---@return boolean
function common.IssueNeutralPointOrderById(forWhichPlayer, neutralStructure, unitId, x, y) end

---
---@param forWhichPlayer   player -- *
---@param neutralStructure unit   -- *
---@param unitToBuild      string -- *
---@param target           widget -- *
---@return boolean
function common.IssueNeutralTargetOrder(forWhichPlayer, neutralStructure, unitToBuild, target) end

---
---@param forWhichPlayer   player  -- *
---@param neutralStructure unit    -- *
---@param unitId           integer -- *
---@param target           widget  -- *
---@return boolean
function common.IssueNeutralTargetOrderById(forWhichPlayer, neutralStructure, unitId, target) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitCurrentOrder(whichUnit) end

---
---@param whichUnit unit    -- *
---@param amount    integer -- *
function common.SetResourceAmount(whichUnit, amount) end

---
---@param whichUnit unit    -- *
---@param amount    integer -- *
function common.AddResourceAmount(whichUnit, amount) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetResourceAmount(whichUnit) end

---
---@param waygate unit -- *
---@return real
function common.WaygateGetDestinationX(waygate) end

---
---@param waygate unit -- *
---@return real
function common.WaygateGetDestinationY(waygate) end

---
---@param waygate unit -- *
---@param x       real -- *
---@param y       real -- *
function common.WaygateSetDestination(waygate, x, y) end

---
---@param waygate  unit    -- *
---@param activate boolean -- *
function common.WaygateActivate(waygate, activate) end

---
---@param waygate unit -- *
---@return boolean
function common.WaygateIsActive(waygate) end

---
---@param itemId       integer -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function common.AddItemToAllStock(itemId, currentStock, stockMax) end

---
---@param whichUnit    unit    -- *
---@param itemId       integer -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function common.AddItemToStock(whichUnit, itemId, currentStock, stockMax) end

---
---@param unitId       integer -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function common.AddUnitToAllStock(unitId, currentStock, stockMax) end

---
---@param whichUnit    unit    -- *
---@param unitId       integer -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function common.AddUnitToStock(whichUnit, unitId, currentStock, stockMax) end

---
---@param itemId integer -- *
function common.RemoveItemFromAllStock(itemId) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
function common.RemoveItemFromStock(whichUnit, itemId) end

---
---@param unitId integer -- *
function common.RemoveUnitFromAllStock(unitId) end

---
---@param whichUnit unit    -- *
---@param unitId    integer -- *
function common.RemoveUnitFromStock(whichUnit, unitId) end

---
---@param slots integer -- *
function common.SetAllItemTypeSlots(slots) end

---
---@param slots integer -- *
function common.SetAllUnitTypeSlots(slots) end

---
---@param whichUnit unit    -- *
---@param slots     integer -- *
function common.SetItemTypeSlots(whichUnit, slots) end

---
---@param whichUnit unit    -- *
---@param slots     integer -- *
function common.SetUnitTypeSlots(whichUnit, slots) end

---
---@param whichUnit unit -- *
---@return integer
function common.GetUnitUserData(whichUnit) end

---
---@param whichUnit unit    -- *
---@param data      integer -- *
function common.SetUnitUserData(whichUnit, data) end

---
---@param number integer -- *
---@return player
function common.Player(number) end

---
---@return player
function common.GetLocalPlayer() end

---
---@param whichPlayer player -- *
---@param otherPlayer player -- *
---@return boolean
function common.IsPlayerAlly(whichPlayer, otherPlayer) end

---
---@param whichPlayer player -- *
---@param otherPlayer player -- *
---@return boolean
function common.IsPlayerEnemy(whichPlayer, otherPlayer) end

---
---@param whichPlayer player -- *
---@param whichForce  force  -- *
---@return boolean
function common.IsPlayerInForce(whichPlayer, whichForce) end

---
---@param whichPlayer player -- *
---@return boolean
function common.IsPlayerObserver(whichPlayer) end

---
---@param x           real   -- *
---@param y           real   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsVisibleToPlayer(x, y, whichPlayer) end

---
---@param whichLocation location -- *
---@param whichPlayer   player   -- *
---@return boolean
function common.IsLocationVisibleToPlayer(whichLocation, whichPlayer) end

---
---@param x           real   -- *
---@param y           real   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsFoggedToPlayer(x, y, whichPlayer) end

---
---@param whichLocation location -- *
---@param whichPlayer   player   -- *
---@return boolean
function common.IsLocationFoggedToPlayer(whichLocation, whichPlayer) end

---
---@param x           real   -- *
---@param y           real   -- *
---@param whichPlayer player -- *
---@return boolean
function common.IsMaskedToPlayer(x, y, whichPlayer) end

---
---@param whichLocation location -- *
---@param whichPlayer   player   -- *
---@return boolean
function common.IsLocationMaskedToPlayer(whichLocation, whichPlayer) end

---
---@param whichPlayer player -- *
---@return race
function common.GetPlayerRace(whichPlayer) end

---
---@param whichPlayer player -- *
---@return integer
function common.GetPlayerId(whichPlayer) end

---
---@param whichPlayer       player  -- *
---@param includeIncomplete boolean -- *
---@return integer
function common.GetPlayerUnitCount(whichPlayer, includeIncomplete) end

---
---@param whichPlayer       player  -- *
---@param unitName          string  -- *
---@param includeIncomplete boolean -- *
---@param includeUpgrades   boolean -- *
---@return integer
function common.GetPlayerTypedUnitCount(whichPlayer, unitName, includeIncomplete, includeUpgrades) end

---
---@param whichPlayer       player  -- *
---@param includeIncomplete boolean -- *
---@return integer
function common.GetPlayerStructureCount(whichPlayer, includeIncomplete) end

---
---@param whichPlayer      player      -- *
---@param whichPlayerState playerstate -- *
---@return integer
function common.GetPlayerState(whichPlayer, whichPlayerState) end

---
---@param whichPlayer      player      -- *
---@param whichPlayerScore playerscore -- *
---@return integer
function common.GetPlayerScore(whichPlayer, whichPlayerScore) end

---
---@param sourcePlayer         player       -- *
---@param otherPlayer          player       -- *
---@param whichAllianceSetting alliancetype -- *
---@return boolean
function common.GetPlayerAlliance(sourcePlayer, otherPlayer, whichAllianceSetting) end

---
---@param whichPlayer player -- *
---@return real
function common.GetPlayerHandicap(whichPlayer) end

---
---@param whichPlayer player -- *
---@return real
function common.GetPlayerHandicapXP(whichPlayer) end

---
---@param whichPlayer player -- *
---@param handicap    real   -- *
function common.SetPlayerHandicap(whichPlayer, handicap) end

---
---@param whichPlayer player -- *
---@param handicap    real   -- *
function common.SetPlayerHandicapXP(whichPlayer, handicap) end

---
---@param whichPlayer player  -- *
---@param techid      integer -- *
---@param maximum     integer -- *
function common.SetPlayerTechMaxAllowed(whichPlayer, techid, maximum) end

---
---@param whichPlayer player  -- *
---@param techid      integer -- *
---@return integer
function common.GetPlayerTechMaxAllowed(whichPlayer, techid) end

---
---@param whichPlayer player  -- *
---@param techid      integer -- *
---@param levels      integer -- *
function common.AddPlayerTechResearched(whichPlayer, techid, levels) end

---
---@param whichPlayer player  -- *
---@param techid      integer -- *
---@param setToLevel  integer -- *
function common.SetPlayerTechResearched(whichPlayer, techid, setToLevel) end

---
---@param whichPlayer  player  -- *
---@param techid       integer -- *
---@param specificonly boolean -- *
---@return boolean
function common.GetPlayerTechResearched(whichPlayer, techid, specificonly) end

---
---@param whichPlayer  player  -- *
---@param techid       integer -- *
---@param specificonly boolean -- *
---@return integer
function common.GetPlayerTechCount(whichPlayer, techid, specificonly) end

---
---@param whichPlayer player  -- *
---@param newOwner    integer -- *
function common.SetPlayerUnitsOwner(whichPlayer, newOwner) end

---
---@param whichPlayer    player  -- *
---@param toWhichPlayers force   -- *
---@param flag           boolean -- *
function common.CripplePlayer(whichPlayer, toWhichPlayers, flag) end

---
---@param whichPlayer player  -- *
---@param abilid      integer -- *
---@param avail       boolean -- *
function common.SetPlayerAbilityAvailable(whichPlayer, abilid, avail) end

---
---@param whichPlayer      player      -- *
---@param whichPlayerState playerstate -- *
---@param value            integer     -- *
function common.SetPlayerState(whichPlayer, whichPlayerState, value) end

---
---@param whichPlayer player           -- *
---@param gameResult  playergameresult -- *
function common.RemovePlayer(whichPlayer, gameResult) end

---
---@param whichPlayer player -- *
function common.CachePlayerHeroData(whichPlayer) end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param where           rect     -- *
---@param useSharedVision boolean  -- *
function common.SetFogStateRect(forWhichPlayer, whichState, where, useSharedVision) end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param centerx         real     -- *
---@param centerY         real     -- *
---@param radius          real     -- *
---@param useSharedVision boolean  -- *
function common.SetFogStateRadius(forWhichPlayer, whichState, centerx, centerY, radius, useSharedVision) end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param center          location -- *
---@param radius          real     -- *
---@param useSharedVision boolean  -- *
function common.SetFogStateRadiusLoc(forWhichPlayer, whichState, center, radius, useSharedVision) end

---
---@param enable boolean -- *
function common.FogMaskEnable(enable) end

---
---@return boolean
function common.IsFogMaskEnabled() end

---
---@param enable boolean -- *
function common.FogEnable(enable) end

---
---@return boolean
function common.IsFogEnabled() end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param where           rect     -- *
---@param useSharedVision boolean  -- *
---@param afterUnits      boolean  -- *
---@return fogmodifier
function common.CreateFogModifierRect(forWhichPlayer, whichState, where, useSharedVision, afterUnits) end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param centerx         real     -- *
---@param centerY         real     -- *
---@param radius          real     -- *
---@param useSharedVision boolean  -- *
---@param afterUnits      boolean  -- *
---@return fogmodifier
function common.CreateFogModifierRadius(forWhichPlayer, whichState, centerx, centerY, radius, useSharedVision, afterUnits) end

---
---@param forWhichPlayer  player   -- *
---@param whichState      fogstate -- *
---@param center          location -- *
---@param radius          real     -- *
---@param useSharedVision boolean  -- *
---@param afterUnits      boolean  -- *
---@return fogmodifier
function common.CreateFogModifierRadiusLoc(forWhichPlayer, whichState, center, radius, useSharedVision, afterUnits) end

---
---@param whichFogModifier fogmodifier -- *
function common.DestroyFogModifier(whichFogModifier) end

---
---@param whichFogModifier fogmodifier -- *
function common.FogModifierStart(whichFogModifier) end

---
---@param whichFogModifier fogmodifier -- *
function common.FogModifierStop(whichFogModifier) end

---
---@return version
function common.VersionGet() end

---
---@param whichVersion version -- *
---@return boolean
function common.VersionCompatible(whichVersion) end

---
---@param whichVersion version -- *
---@return boolean
function common.VersionSupported(whichVersion) end

---
---@param doScoreScreen boolean -- *
function common.EndGame(doScoreScreen) end

---
---@param newLevel      string  -- *
---@param doScoreScreen boolean -- *
function common.ChangeLevel(newLevel, doScoreScreen) end

---
---@param doScoreScreen boolean -- *
function common.RestartGame(doScoreScreen) end

---
function common.ReloadGame() end

---
---@param r race -- *
function common.SetCampaignMenuRace(r) end

---
---@param campaignIndex integer -- *
function common.SetCampaignMenuRaceEx(campaignIndex) end

---
function common.ForceCampaignSelectScreen() end

---
---@param saveFileName  string  -- *
---@param doScoreScreen boolean -- *
function common.LoadGame(saveFileName, doScoreScreen) end

---
---@param saveFileName string -- *
function common.SaveGame(saveFileName) end

---
---@param sourceDirName string -- *
---@param destDirName   string -- *
---@return boolean
function common.RenameSaveDirectory(sourceDirName, destDirName) end

---
---@param sourceDirName string -- *
---@return boolean
function common.RemoveSaveDirectory(sourceDirName) end

---
---@param sourceSaveName string -- *
---@param destSaveName   string -- *
---@return boolean
function common.CopySaveGame(sourceSaveName, destSaveName) end

---
---@param saveName string -- *
---@return boolean
function common.SaveGameExists(saveName) end

---
function common.SyncSelections() end

---
---@param whichFloatGameState fgamestate -- *
---@param value               real       -- *
function common.SetFloatGameState(whichFloatGameState, value) end

---
---@param whichFloatGameState fgamestate -- *
---@return real
function common.GetFloatGameState(whichFloatGameState) end

---
---@param whichIntegerGameState igamestate -- *
---@param value                 integer    -- *
function common.SetIntegerGameState(whichIntegerGameState, value) end

---
---@param whichIntegerGameState igamestate -- *
---@return integer
function common.GetIntegerGameState(whichIntegerGameState) end

---
---@param cleared boolean -- *
function common.SetTutorialCleared(cleared) end

---
---@param campaignNumber integer -- *
---@param missionNumber  integer -- *
---@param available      boolean -- *
function common.SetMissionAvailable(campaignNumber, missionNumber, available) end

---
---@param campaignNumber integer -- *
---@param available      boolean -- *
function common.SetCampaignAvailable(campaignNumber, available) end

---
---@param campaignNumber integer -- *
---@param available      boolean -- *
function common.SetOpCinematicAvailable(campaignNumber, available) end

---
---@param campaignNumber integer -- *
---@param available      boolean -- *
function common.SetEdCinematicAvailable(campaignNumber, available) end

---
---@return gamedifficulty
function common.GetDefaultDifficulty() end

---
---@param g gamedifficulty -- *
function common.SetDefaultDifficulty(g) end

---
---@param whichButton integer -- *
---@param visible     boolean -- *
function common.SetCustomCampaignButtonVisible(whichButton, visible) end

---
---@param whichButton integer -- *
---@return boolean
function common.GetCustomCampaignButtonVisible(whichButton) end

---
function common.DoNotSaveReplay() end

---
---@return dialog
function common.DialogCreate() end

---
---@param whichDialog dialog -- *
function common.DialogDestroy(whichDialog) end

---
---@param whichDialog dialog -- *
function common.DialogClear(whichDialog) end

---
---@param whichDialog dialog -- *
---@param messageText string -- *
function common.DialogSetMessage(whichDialog, messageText) end

---
---@param whichDialog dialog  -- *
---@param buttonText  string  -- *
---@param hotkey      integer -- *
---@return button
function common.DialogAddButton(whichDialog, buttonText, hotkey) end

---
---@param whichDialog   dialog  -- *
---@param doScoreScreen boolean -- *
---@param buttonText    string  -- *
---@param hotkey        integer -- *
---@return button
function common.DialogAddQuitButton(whichDialog, doScoreScreen, buttonText, hotkey) end

---
---@param whichPlayer player  -- *
---@param whichDialog dialog  -- *
---@param flag        boolean -- *
function common.DialogDisplay(whichPlayer, whichDialog, flag) end

---
---@return boolean
function common.ReloadGameCachesFromDisk() end

---
---@param campaignFile string -- *
---@return gamecache
function common.InitGameCache(campaignFile) end

---
---@param whichCache gamecache -- *
---@return boolean
function common.SaveGameCache(whichCache) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@param value      integer   -- *
function common.StoreInteger(cache, missionKey, key, value) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@param value      real      -- *
function common.StoreReal(cache, missionKey, key, value) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@param value      boolean   -- *
function common.StoreBoolean(cache, missionKey, key, value) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@param whichUnit  unit      -- *
---@return boolean
function common.StoreUnit(cache, missionKey, key, whichUnit) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@param value      string    -- *
---@return boolean
function common.StoreString(cache, missionKey, key, value) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.SyncStoredInteger(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.SyncStoredReal(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.SyncStoredBoolean(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.SyncStoredUnit(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.SyncStoredString(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.HaveStoredInteger(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.HaveStoredReal(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.HaveStoredBoolean(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.HaveStoredUnit(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.HaveStoredString(cache, missionKey, key) end

---
---@param cache gamecache -- *
function common.FlushGameCache(cache) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
function common.FlushStoredMission(cache, missionKey) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.FlushStoredInteger(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.FlushStoredReal(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.FlushStoredBoolean(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.FlushStoredUnit(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
function common.FlushStoredString(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return integer
function common.GetStoredInteger(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return real
function common.GetStoredReal(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return boolean
function common.GetStoredBoolean(cache, missionKey, key) end

---
---@param cache      gamecache -- *
---@param missionKey string    -- *
---@param key        string    -- *
---@return string
function common.GetStoredString(cache, missionKey, key) end

---
---@param cache          gamecache -- *
---@param missionKey     string    -- *
---@param key            string    -- *
---@param forWhichPlayer player    -- *
---@param x              real      -- *
---@param y              real      -- *
---@param facing         real      -- *
---@return unit
function common.RestoreUnit(cache, missionKey, key, forWhichPlayer, x, y, facing) end

---
---@return hashtable
function common.InitHashtable() end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param value     integer   -- *
function common.SaveInteger(table, parentKey, childKey, value) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param value     real      -- *
function common.SaveReal(table, parentKey, childKey, value) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param value     boolean   -- *
function common.SaveBoolean(table, parentKey, childKey, value) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param value     string    -- *
---@return boolean
function common.SaveStr(table, parentKey, childKey, value) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichPlayer player    -- *
---@return boolean
function common.SavePlayerHandle(table, parentKey, childKey, whichPlayer) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichWidget widget    -- *
---@return boolean
function common.SaveWidgetHandle(table, parentKey, childKey, whichWidget) end

---
---@param table             hashtable    -- *
---@param parentKey         integer      -- *
---@param childKey          integer      -- *
---@param whichDestructable destructable -- *
---@return boolean
function common.SaveDestructableHandle(table, parentKey, childKey, whichDestructable) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param whichItem item      -- *
---@return boolean
function common.SaveItemHandle(table, parentKey, childKey, whichItem) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param whichUnit unit      -- *
---@return boolean
function common.SaveUnitHandle(table, parentKey, childKey, whichUnit) end

---
---@param table        hashtable -- *
---@param parentKey    integer   -- *
---@param childKey     integer   -- *
---@param whichAbility ability   -- *
---@return boolean
function common.SaveAbilityHandle(table, parentKey, childKey, whichAbility) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichTimer timer     -- *
---@return boolean
function common.SaveTimerHandle(table, parentKey, childKey, whichTimer) end

---
---@param table        hashtable -- *
---@param parentKey    integer   -- *
---@param childKey     integer   -- *
---@param whichTrigger trigger   -- *
---@return boolean
function common.SaveTriggerHandle(table, parentKey, childKey, whichTrigger) end

---
---@param table                 hashtable        -- *
---@param parentKey             integer          -- *
---@param childKey              integer          -- *
---@param whichTriggercondition triggercondition -- *
---@return boolean
function common.SaveTriggerConditionHandle(table, parentKey, childKey, whichTriggercondition) end

---
---@param table              hashtable     -- *
---@param parentKey          integer       -- *
---@param childKey           integer       -- *
---@param whichTriggeraction triggeraction -- *
---@return boolean
function common.SaveTriggerActionHandle(table, parentKey, childKey, whichTriggeraction) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichEvent event     -- *
---@return boolean
function common.SaveTriggerEventHandle(table, parentKey, childKey, whichEvent) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichForce force     -- *
---@return boolean
function common.SaveForceHandle(table, parentKey, childKey, whichForce) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichGroup group     -- *
---@return boolean
function common.SaveGroupHandle(table, parentKey, childKey, whichGroup) end

---
---@param table         hashtable -- *
---@param parentKey     integer   -- *
---@param childKey      integer   -- *
---@param whichLocation location  -- *
---@return boolean
function common.SaveLocationHandle(table, parentKey, childKey, whichLocation) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@param whichRect rect      -- *
---@return boolean
function common.SaveRectHandle(table, parentKey, childKey, whichRect) end

---
---@param table         hashtable -- *
---@param parentKey     integer   -- *
---@param childKey      integer   -- *
---@param whichBoolexpr boolexpr  -- *
---@return boolean
function common.SaveBooleanExprHandle(table, parentKey, childKey, whichBoolexpr) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichSound sound     -- *
---@return boolean
function common.SaveSoundHandle(table, parentKey, childKey, whichSound) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichEffect effect    -- *
---@return boolean
function common.SaveEffectHandle(table, parentKey, childKey, whichEffect) end

---
---@param table         hashtable -- *
---@param parentKey     integer   -- *
---@param childKey      integer   -- *
---@param whichUnitpool unitpool  -- *
---@return boolean
function common.SaveUnitPoolHandle(table, parentKey, childKey, whichUnitpool) end

---
---@param table         hashtable -- *
---@param parentKey     integer   -- *
---@param childKey      integer   -- *
---@param whichItempool itempool  -- *
---@return boolean
function common.SaveItemPoolHandle(table, parentKey, childKey, whichItempool) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichQuest quest     -- *
---@return boolean
function common.SaveQuestHandle(table, parentKey, childKey, whichQuest) end

---
---@param table          hashtable -- *
---@param parentKey      integer   -- *
---@param childKey       integer   -- *
---@param whichQuestitem questitem -- *
---@return boolean
function common.SaveQuestItemHandle(table, parentKey, childKey, whichQuestitem) end

---
---@param table                hashtable       -- *
---@param parentKey            integer         -- *
---@param childKey             integer         -- *
---@param whichDefeatcondition defeatcondition -- *
---@return boolean
function common.SaveDefeatConditionHandle(table, parentKey, childKey, whichDefeatcondition) end

---
---@param table            hashtable   -- *
---@param parentKey        integer     -- *
---@param childKey         integer     -- *
---@param whichTimerdialog timerdialog -- *
---@return boolean
function common.SaveTimerDialogHandle(table, parentKey, childKey, whichTimerdialog) end

---
---@param table            hashtable   -- *
---@param parentKey        integer     -- *
---@param childKey         integer     -- *
---@param whichLeaderboard leaderboard -- *
---@return boolean
function common.SaveLeaderboardHandle(table, parentKey, childKey, whichLeaderboard) end

---
---@param table           hashtable  -- *
---@param parentKey       integer    -- *
---@param childKey        integer    -- *
---@param whichMultiboard multiboard -- *
---@return boolean
function common.SaveMultiboardHandle(table, parentKey, childKey, whichMultiboard) end

---
---@param table               hashtable      -- *
---@param parentKey           integer        -- *
---@param childKey            integer        -- *
---@param whichMultiboarditem multiboarditem -- *
---@return boolean
function common.SaveMultiboardItemHandle(table, parentKey, childKey, whichMultiboarditem) end

---
---@param table          hashtable -- *
---@param parentKey      integer   -- *
---@param childKey       integer   -- *
---@param whichTrackable trackable -- *
---@return boolean
function common.SaveTrackableHandle(table, parentKey, childKey, whichTrackable) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichDialog dialog    -- *
---@return boolean
function common.SaveDialogHandle(table, parentKey, childKey, whichDialog) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichButton button    -- *
---@return boolean
function common.SaveButtonHandle(table, parentKey, childKey, whichButton) end

---
---@param table        hashtable -- *
---@param parentKey    integer   -- *
---@param childKey     integer   -- *
---@param whichTexttag texttag   -- *
---@return boolean
function common.SaveTextTagHandle(table, parentKey, childKey, whichTexttag) end

---
---@param table          hashtable -- *
---@param parentKey      integer   -- *
---@param childKey       integer   -- *
---@param whichLightning lightning -- *
---@return boolean
function common.SaveLightningHandle(table, parentKey, childKey, whichLightning) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichImage image     -- *
---@return boolean
function common.SaveImageHandle(table, parentKey, childKey, whichImage) end

---
---@param table          hashtable -- *
---@param parentKey      integer   -- *
---@param childKey       integer   -- *
---@param whichUbersplat ubersplat -- *
---@return boolean
function common.SaveUbersplatHandle(table, parentKey, childKey, whichUbersplat) end

---
---@param table       hashtable -- *
---@param parentKey   integer   -- *
---@param childKey    integer   -- *
---@param whichRegion region    -- *
---@return boolean
function common.SaveRegionHandle(table, parentKey, childKey, whichRegion) end

---
---@param table         hashtable -- *
---@param parentKey     integer   -- *
---@param childKey      integer   -- *
---@param whichFogState fogstate  -- *
---@return boolean
function common.SaveFogStateHandle(table, parentKey, childKey, whichFogState) end

---
---@param table            hashtable   -- *
---@param parentKey        integer     -- *
---@param childKey         integer     -- *
---@param whichFogModifier fogmodifier -- *
---@return boolean
function common.SaveFogModifierHandle(table, parentKey, childKey, whichFogModifier) end

---
---@param table      hashtable -- *
---@param parentKey  integer   -- *
---@param childKey   integer   -- *
---@param whichAgent agent     -- *
---@return boolean
function common.SaveAgentHandle(table, parentKey, childKey, whichAgent) end

---
---@param table          hashtable -- *
---@param parentKey      integer   -- *
---@param childKey       integer   -- *
---@param whichHashtable hashtable -- *
---@return boolean
function common.SaveHashtableHandle(table, parentKey, childKey, whichHashtable) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return integer
function common.LoadInteger(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return real
function common.LoadReal(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.LoadBoolean(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return string
function common.LoadStr(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return player
function common.LoadPlayerHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return widget
function common.LoadWidgetHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return destructable
function common.LoadDestructableHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return item
function common.LoadItemHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return unit
function common.LoadUnitHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return ability
function common.LoadAbilityHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return timer
function common.LoadTimerHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return trigger
function common.LoadTriggerHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return triggercondition
function common.LoadTriggerConditionHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return triggeraction
function common.LoadTriggerActionHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return event
function common.LoadTriggerEventHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return force
function common.LoadForceHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return group
function common.LoadGroupHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return location
function common.LoadLocationHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return rect
function common.LoadRectHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolexpr
function common.LoadBooleanExprHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return sound
function common.LoadSoundHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return effect
function common.LoadEffectHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return unitpool
function common.LoadUnitPoolHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return itempool
function common.LoadItemPoolHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return quest
function common.LoadQuestHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return questitem
function common.LoadQuestItemHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return defeatcondition
function common.LoadDefeatConditionHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return timerdialog
function common.LoadTimerDialogHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return leaderboard
function common.LoadLeaderboardHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return multiboard
function common.LoadMultiboardHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return multiboarditem
function common.LoadMultiboardItemHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return trackable
function common.LoadTrackableHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return dialog
function common.LoadDialogHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return button
function common.LoadButtonHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return texttag
function common.LoadTextTagHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return lightning
function common.LoadLightningHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return image
function common.LoadImageHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return ubersplat
function common.LoadUbersplatHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return region
function common.LoadRegionHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return fogstate
function common.LoadFogStateHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return fogmodifier
function common.LoadFogModifierHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return hashtable
function common.LoadHashtableHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.HaveSavedInteger(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.HaveSavedReal(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.HaveSavedBoolean(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.HaveSavedString(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
---@return boolean
function common.HaveSavedHandle(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
function common.RemoveSavedInteger(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
function common.RemoveSavedReal(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
function common.RemoveSavedBoolean(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
function common.RemoveSavedString(table, parentKey, childKey) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
---@param childKey  integer   -- *
function common.RemoveSavedHandle(table, parentKey, childKey) end

---
---@param table hashtable -- *
function common.FlushParentHashtable(table) end

---
---@param table     hashtable -- *
---@param parentKey integer   -- *
function common.FlushChildHashtable(table, parentKey) end

---
---@param lowBound  integer -- *
---@param highBound integer -- *
---@return integer
function common.GetRandomInt(lowBound, highBound) end

---
---@param lowBound  real -- *
---@param highBound real -- *
---@return real
function common.GetRandomReal(lowBound, highBound) end

---
---@return unitpool
function common.CreateUnitPool() end

---
---@param whichPool unitpool -- *
function common.DestroyUnitPool(whichPool) end

---
---@param whichPool unitpool -- *
---@param unitId    integer  -- *
---@param weight    real     -- *
function common.UnitPoolAddUnitType(whichPool, unitId, weight) end

---
---@param whichPool unitpool -- *
---@param unitId    integer  -- *
function common.UnitPoolRemoveUnitType(whichPool, unitId) end

---
---@param whichPool      unitpool -- *
---@param forWhichPlayer player   -- *
---@param x              real     -- *
---@param y              real     -- *
---@param facing         real     -- *
---@return unit
function common.PlaceRandomUnit(whichPool, forWhichPlayer, x, y, facing) end

---
---@return itempool
function common.CreateItemPool() end

---
---@param whichItemPool itempool -- *
function common.DestroyItemPool(whichItemPool) end

---
---@param whichItemPool itempool -- *
---@param itemId        integer  -- *
---@param weight        real     -- *
function common.ItemPoolAddItemType(whichItemPool, itemId, weight) end

---
---@param whichItemPool itempool -- *
---@param itemId        integer  -- *
function common.ItemPoolRemoveItemType(whichItemPool, itemId) end

---
---@param whichItemPool itempool -- *
---@param x             real     -- *
---@param y             real     -- *
---@return item
function common.PlaceRandomItem(whichItemPool, x, y) end

---
---@param level integer -- *
---@return integer
function common.ChooseRandomCreep(level) end

---
---@return integer
function common.ChooseRandomNPBuilding() end

---
---@param level integer -- *
---@return integer
function common.ChooseRandomItem(level) end

---
---@param whichType itemtype -- *
---@param level     integer  -- *
---@return integer
function common.ChooseRandomItemEx(whichType, level) end

---
---@param seed integer -- *
function common.SetRandomSeed(seed) end

---
---@param a real -- *
---@param b real -- *
---@param c real -- *
---@param d real -- *
---@param e real -- *
function common.SetTerrainFog(a, b, c, d, e) end

---
function common.ResetTerrainFog() end

---
---@param a real -- *
---@param b real -- *
---@param c real -- *
---@param d real -- *
---@param e real -- *
function common.SetUnitFog(a, b, c, d, e) end

---
---@param style   integer -- *
---@param zstart  real    -- *
---@param zend    real    -- *
---@param density real    -- *
---@param red     real    -- *
---@param green   real    -- *
---@param blue    real    -- *
function common.SetTerrainFogEx(style, zstart, zend, density, red, green, blue) end

---
---@param toPlayer player -- *
---@param x        real   -- *
---@param y        real   -- *
---@param message  string -- *
function common.DisplayTextToPlayer(toPlayer, x, y, message) end

---
---@param toPlayer player -- *
---@param x        real   -- *
---@param y        real   -- *
---@param duration real   -- *
---@param message  string -- *
function common.DisplayTimedTextToPlayer(toPlayer, x, y, duration, message) end

---
---@param toPlayer player -- *
---@param x        real   -- *
---@param y        real   -- *
---@param duration real   -- *
---@param message  string -- *
function common.DisplayTimedTextFromPlayer(toPlayer, x, y, duration, message) end

---
function common.ClearTextMessages() end

---
---@param terrainDNCFile string -- *
---@param unitDNCFile    string -- *
function common.SetDayNightModels(terrainDNCFile, unitDNCFile) end

---
---@param skyModelFile string -- *
function common.SetSkyModel(skyModelFile) end

---
---@param b boolean -- *
function common.EnableUserControl(b) end

---
---@param b boolean -- *
function common.EnableUserUI(b) end

---
---@param b boolean -- *
function common.SuspendTimeOfDay(b) end

---
---@param r real -- *
function common.SetTimeOfDayScale(r) end

---
---@return real
function common.GetTimeOfDayScale() end

---
---@param flag         boolean -- *
---@param fadeDuration real    -- *
function common.ShowInterface(flag, fadeDuration) end

---
---@param flag boolean -- *
function common.PauseGame(flag) end

---
---@param whichUnit unit    -- *
---@param red       integer -- *
---@param green     integer -- *
---@param blue      integer -- *
---@param alpha     integer -- *
function common.UnitAddIndicator(whichUnit, red, green, blue, alpha) end

---
---@param whichWidget widget  -- *
---@param red         integer -- *
---@param green       integer -- *
---@param blue        integer -- *
---@param alpha       integer -- *
function common.AddIndicator(whichWidget, red, green, blue, alpha) end

---
---@param x        real -- *
---@param y        real -- *
---@param duration real -- *
function common.PingMinimap(x, y, duration) end

---
---@param x            real    -- *
---@param y            real    -- *
---@param duration     real    -- *
---@param red          integer -- *
---@param green        integer -- *
---@param blue         integer -- *
---@param extraEffects boolean -- *
function common.PingMinimapEx(x, y, duration, red, green, blue, extraEffects) end

---
---@param flag boolean -- *
function common.EnableOcclusion(flag) end

---
---@param introText string -- *
function common.SetIntroShotText(introText) end

---
---@param introModelPath string -- *
function common.SetIntroShotModel(introModelPath) end

---
---@param b boolean -- *
function common.EnableWorldFogBoundary(b) end

---
---@param modelName string -- *
function common.PlayModelCinematic(modelName) end

---
---@param movieName string -- *
function common.PlayCinematic(movieName) end

---
---@param key string -- *
function common.ForceUIKey(key) end

---
function common.ForceUICancel() end

---
function common.DisplayLoadDialog() end

---
---@param iconPath string -- *
function common.SetAltMinimapIcon(iconPath) end

---
---@param flag boolean -- *
function common.DisableRestartMission(flag) end

---
---@return texttag
function common.CreateTextTag() end

---
---@param t texttag -- *
function common.DestroyTextTag(t) end

---
---@param t      texttag -- *
---@param s      string  -- *
---@param height real    -- *
function common.SetTextTagText(t, s, height) end

---
---@param t            texttag -- *
---@param x            real    -- *
---@param y            real    -- *
---@param heightOffset real    -- *
function common.SetTextTagPos(t, x, y, heightOffset) end

---
---@param t            texttag -- *
---@param whichUnit    unit    -- *
---@param heightOffset real    -- *
function common.SetTextTagPosUnit(t, whichUnit, heightOffset) end

---
---@param t     texttag -- *
---@param red   integer -- *
---@param green integer -- *
---@param blue  integer -- *
---@param alpha integer -- *
function common.SetTextTagColor(t, red, green, blue, alpha) end

---
---@param t    texttag -- *
---@param xvel real    -- *
---@param yvel real    -- *
function common.SetTextTagVelocity(t, xvel, yvel) end

---
---@param t    texttag -- *
---@param flag boolean -- *
function common.SetTextTagVisibility(t, flag) end

---
---@param t    texttag -- *
---@param flag boolean -- *
function common.SetTextTagSuspended(t, flag) end

---
---@param t    texttag -- *
---@param flag boolean -- *
function common.SetTextTagPermanent(t, flag) end

---
---@param t   texttag -- *
---@param age real    -- *
function common.SetTextTagAge(t, age) end

---
---@param t        texttag -- *
---@param lifespan real    -- *
function common.SetTextTagLifespan(t, lifespan) end

---
---@param t         texttag -- *
---@param fadepoint real    -- *
function common.SetTextTagFadepoint(t, fadepoint) end

---
---@param reserved integer -- *
function common.SetReservedLocalHeroButtons(reserved) end

---
---@return integer
function common.GetAllyColorFilterState() end

---
---@param state integer -- *
function common.SetAllyColorFilterState(state) end

---
---@return boolean
function common.GetCreepCampFilterState() end

---
---@param state boolean -- *
function common.SetCreepCampFilterState(state) end

---
---@param enableAlly  boolean -- *
---@param enableCreep boolean -- *
function common.EnableMinimapFilterButtons(enableAlly, enableCreep) end

---
---@param state boolean -- *
---@param ui    boolean -- *
function common.EnableDragSelect(state, ui) end

---
---@param state boolean -- *
---@param ui    boolean -- *
function common.EnablePreSelect(state, ui) end

---
---@param state boolean -- *
---@param ui    boolean -- *
function common.EnableSelect(state, ui) end

---
---@param trackableModelPath string -- *
---@param x                  real   -- *
---@param y                  real   -- *
---@param facing             real   -- *
---@return trackable
function common.CreateTrackable(trackableModelPath, x, y, facing) end

---
---@return quest
function common.CreateQuest() end

---
---@param whichQuest quest -- *
function common.DestroyQuest(whichQuest) end

---
---@param whichQuest quest  -- *
---@param title      string -- *
function common.QuestSetTitle(whichQuest, title) end

---
---@param whichQuest  quest  -- *
---@param description string -- *
function common.QuestSetDescription(whichQuest, description) end

---
---@param whichQuest quest  -- *
---@param iconPath   string -- *
function common.QuestSetIconPath(whichQuest, iconPath) end

---
---@param whichQuest quest   -- *
---@param required   boolean -- *
function common.QuestSetRequired(whichQuest, required) end

---
---@param whichQuest quest   -- *
---@param completed  boolean -- *
function common.QuestSetCompleted(whichQuest, completed) end

---
---@param whichQuest quest   -- *
---@param discovered boolean -- *
function common.QuestSetDiscovered(whichQuest, discovered) end

---
---@param whichQuest quest   -- *
---@param failed     boolean -- *
function common.QuestSetFailed(whichQuest, failed) end

---
---@param whichQuest quest   -- *
---@param enabled    boolean -- *
function common.QuestSetEnabled(whichQuest, enabled) end

---
---@param whichQuest quest -- *
---@return boolean
function common.IsQuestRequired(whichQuest) end

---
---@param whichQuest quest -- *
---@return boolean
function common.IsQuestCompleted(whichQuest) end

---
---@param whichQuest quest -- *
---@return boolean
function common.IsQuestDiscovered(whichQuest) end

---
---@param whichQuest quest -- *
---@return boolean
function common.IsQuestFailed(whichQuest) end

---
---@param whichQuest quest -- *
---@return boolean
function common.IsQuestEnabled(whichQuest) end

---
---@param whichQuest quest -- *
---@return questitem
function common.QuestCreateItem(whichQuest) end

---
---@param whichQuestItem questitem -- *
---@param description    string    -- *
function common.QuestItemSetDescription(whichQuestItem, description) end

---
---@param whichQuestItem questitem -- *
---@param completed      boolean   -- *
function common.QuestItemSetCompleted(whichQuestItem, completed) end

---
---@param whichQuestItem questitem -- *
---@return boolean
function common.IsQuestItemCompleted(whichQuestItem) end

---
---@return defeatcondition
function common.CreateDefeatCondition() end

---
---@param whichCondition defeatcondition -- *
function common.DestroyDefeatCondition(whichCondition) end

---
---@param whichCondition defeatcondition -- *
---@param description    string          -- *
function common.DefeatConditionSetDescription(whichCondition, description) end

---
function common.FlashQuestDialogButton() end

---
function common.ForceQuestDialogUpdate() end

---
---@param t timer -- *
---@return timerdialog
function common.CreateTimerDialog(t) end

---
---@param whichDialog timerdialog -- *
function common.DestroyTimerDialog(whichDialog) end

---
---@param whichDialog timerdialog -- *
---@param title       string      -- *
function common.TimerDialogSetTitle(whichDialog, title) end

---
---@param whichDialog timerdialog -- *
---@param red         integer     -- *
---@param green       integer     -- *
---@param blue        integer     -- *
---@param alpha       integer     -- *
function common.TimerDialogSetTitleColor(whichDialog, red, green, blue, alpha) end

---
---@param whichDialog timerdialog -- *
---@param red         integer     -- *
---@param green       integer     -- *
---@param blue        integer     -- *
---@param alpha       integer     -- *
function common.TimerDialogSetTimeColor(whichDialog, red, green, blue, alpha) end

---
---@param whichDialog     timerdialog -- *
---@param speedMultFactor real        -- *
function common.TimerDialogSetSpeed(whichDialog, speedMultFactor) end

---
---@param whichDialog timerdialog -- *
---@param display     boolean     -- *
function common.TimerDialogDisplay(whichDialog, display) end

---
---@param whichDialog timerdialog -- *
---@return boolean
function common.IsTimerDialogDisplayed(whichDialog) end

---
---@param whichDialog   timerdialog -- *
---@param timeRemaining real        -- *
function common.TimerDialogSetRealTimeRemaining(whichDialog, timeRemaining) end

---
---@return leaderboard
function common.CreateLeaderboard() end

---
---@param lb leaderboard -- *
function common.DestroyLeaderboard(lb) end

---
---@param lb   leaderboard -- *
---@param show boolean     -- *
function common.LeaderboardDisplay(lb, show) end

---
---@param lb leaderboard -- *
---@return boolean
function common.IsLeaderboardDisplayed(lb) end

---
---@param lb leaderboard -- *
---@return integer
function common.LeaderboardGetItemCount(lb) end

---
---@param lb    leaderboard -- *
---@param count integer     -- *
function common.LeaderboardSetSizeByItemCount(lb, count) end

---
---@param lb    leaderboard -- *
---@param label string      -- *
---@param value integer     -- *
---@param p     player      -- *
function common.LeaderboardAddItem(lb, label, value, p) end

---
---@param lb    leaderboard -- *
---@param index integer     -- *
function common.LeaderboardRemoveItem(lb, index) end

---
---@param lb leaderboard -- *
---@param p  player      -- *
function common.LeaderboardRemovePlayerItem(lb, p) end

---
---@param lb leaderboard -- *
function common.LeaderboardClear(lb) end

---
---@param lb        leaderboard -- *
---@param ascending boolean     -- *
function common.LeaderboardSortItemsByValue(lb, ascending) end

---
---@param lb        leaderboard -- *
---@param ascending boolean     -- *
function common.LeaderboardSortItemsByPlayer(lb, ascending) end

---
---@param lb        leaderboard -- *
---@param ascending boolean     -- *
function common.LeaderboardSortItemsByLabel(lb, ascending) end

---
---@param lb leaderboard -- *
---@param p  player      -- *
---@return boolean
function common.LeaderboardHasPlayerItem(lb, p) end

---
---@param lb leaderboard -- *
---@param p  player      -- *
---@return integer
function common.LeaderboardGetPlayerIndex(lb, p) end

---
---@param lb    leaderboard -- *
---@param label string      -- *
function common.LeaderboardSetLabel(lb, label) end

---
---@param lb leaderboard -- *
---@return string
function common.LeaderboardGetLabelText(lb) end

---
---@param toPlayer player      -- *
---@param lb       leaderboard -- *
function common.PlayerSetLeaderboard(toPlayer, lb) end

---
---@param toPlayer player -- *
---@return leaderboard
function common.PlayerGetLeaderboard(toPlayer) end

---
---@param lb    leaderboard -- *
---@param red   integer     -- *
---@param green integer     -- *
---@param blue  integer     -- *
---@param alpha integer     -- *
function common.LeaderboardSetLabelColor(lb, red, green, blue, alpha) end

---
---@param lb    leaderboard -- *
---@param red   integer     -- *
---@param green integer     -- *
---@param blue  integer     -- *
---@param alpha integer     -- *
function common.LeaderboardSetValueColor(lb, red, green, blue, alpha) end

---
---@param lb         leaderboard -- *
---@param showLabel  boolean     -- *
---@param showNames  boolean     -- *
---@param showValues boolean     -- *
---@param showIcons  boolean     -- *
function common.LeaderboardSetStyle(lb, showLabel, showNames, showValues, showIcons) end

---
---@param lb        leaderboard -- *
---@param whichItem integer     -- *
---@param val       integer     -- *
function common.LeaderboardSetItemValue(lb, whichItem, val) end

---
---@param lb        leaderboard -- *
---@param whichItem integer     -- *
---@param val       string      -- *
function common.LeaderboardSetItemLabel(lb, whichItem, val) end

---
---@param lb        leaderboard -- *
---@param whichItem integer     -- *
---@param showLabel boolean     -- *
---@param showValue boolean     -- *
---@param showIcon  boolean     -- *
function common.LeaderboardSetItemStyle(lb, whichItem, showLabel, showValue, showIcon) end

---
---@param lb        leaderboard -- *
---@param whichItem integer     -- *
---@param red       integer     -- *
---@param green     integer     -- *
---@param blue      integer     -- *
---@param alpha     integer     -- *
function common.LeaderboardSetItemLabelColor(lb, whichItem, red, green, blue, alpha) end

---
---@param lb        leaderboard -- *
---@param whichItem integer     -- *
---@param red       integer     -- *
---@param green     integer     -- *
---@param blue      integer     -- *
---@param alpha     integer     -- *
function common.LeaderboardSetItemValueColor(lb, whichItem, red, green, blue, alpha) end

---
---@return multiboard
function common.CreateMultiboard() end

---
---@param lb multiboard -- *
function common.DestroyMultiboard(lb) end

---
---@param lb   multiboard -- *
---@param show boolean    -- *
function common.MultiboardDisplay(lb, show) end

---
---@param lb multiboard -- *
---@return boolean
function common.IsMultiboardDisplayed(lb) end

---
---@param lb       multiboard -- *
---@param minimize boolean    -- *
function common.MultiboardMinimize(lb, minimize) end

---
---@param lb multiboard -- *
---@return boolean
function common.IsMultiboardMinimized(lb) end

---
---@param lb multiboard -- *
function common.MultiboardClear(lb) end

---
---@param lb    multiboard -- *
---@param label string     -- *
function common.MultiboardSetTitleText(lb, label) end

---
---@param lb multiboard -- *
---@return string
function common.MultiboardGetTitleText(lb) end

---
---@param lb    multiboard -- *
---@param red   integer    -- *
---@param green integer    -- *
---@param blue  integer    -- *
---@param alpha integer    -- *
function common.MultiboardSetTitleTextColor(lb, red, green, blue, alpha) end

---
---@param lb multiboard -- *
---@return integer
function common.MultiboardGetRowCount(lb) end

---
---@param lb multiboard -- *
---@return integer
function common.MultiboardGetColumnCount(lb) end

---
---@param lb    multiboard -- *
---@param count integer    -- *
function common.MultiboardSetColumnCount(lb, count) end

---
---@param lb    multiboard -- *
---@param count integer    -- *
function common.MultiboardSetRowCount(lb, count) end

---
---@param lb         multiboard -- *
---@param showValues boolean    -- *
---@param showIcons  boolean    -- *
function common.MultiboardSetItemsStyle(lb, showValues, showIcons) end

---
---@param lb    multiboard -- *
---@param value string     -- *
function common.MultiboardSetItemsValue(lb, value) end

---
---@param lb    multiboard -- *
---@param red   integer    -- *
---@param green integer    -- *
---@param blue  integer    -- *
---@param alpha integer    -- *
function common.MultiboardSetItemsValueColor(lb, red, green, blue, alpha) end

---
---@param lb    multiboard -- *
---@param width real       -- *
function common.MultiboardSetItemsWidth(lb, width) end

---
---@param lb       multiboard -- *
---@param iconPath string     -- *
function common.MultiboardSetItemsIcon(lb, iconPath) end

---
---@param lb     multiboard -- *
---@param row    integer    -- *
---@param column integer    -- *
---@return multiboarditem
function common.MultiboardGetItem(lb, row, column) end

---
---@param mbi multiboarditem -- *
function common.MultiboardReleaseItem(mbi) end

---
---@param mbi       multiboarditem -- *
---@param showValue boolean        -- *
---@param showIcon  boolean        -- *
function common.MultiboardSetItemStyle(mbi, showValue, showIcon) end

---
---@param mbi multiboarditem -- *
---@param val string         -- *
function common.MultiboardSetItemValue(mbi, val) end

---
---@param mbi   multiboarditem -- *
---@param red   integer        -- *
---@param green integer        -- *
---@param blue  integer        -- *
---@param alpha integer        -- *
function common.MultiboardSetItemValueColor(mbi, red, green, blue, alpha) end

---
---@param mbi   multiboarditem -- *
---@param width real           -- *
function common.MultiboardSetItemWidth(mbi, width) end

---
---@param mbi          multiboarditem -- *
---@param iconFileName string         -- *
function common.MultiboardSetItemIcon(mbi, iconFileName) end

---
---@param flag boolean -- *
function common.MultiboardSuppressDisplay(flag) end

---
---@param x real -- *
---@param y real -- *
function common.SetCameraPosition(x, y) end

---
---@param x real -- *
---@param y real -- *
function common.SetCameraQuickPosition(x, y) end

---
---@param x1 real -- *
---@param y1 real -- *
---@param x2 real -- *
---@param y2 real -- *
---@param x3 real -- *
---@param y3 real -- *
---@param x4 real -- *
---@param y4 real -- *
function common.SetCameraBounds(x1, y1, x2, y2, x3, y3, x4, y4) end

---
function common.StopCamera() end

---
---@param duration real -- *
function common.ResetToGameCamera(duration) end

---
---@param x real -- *
---@param y real -- *
function common.PanCameraTo(x, y) end

---
---@param x        real -- *
---@param y        real -- *
---@param duration real -- *
function common.PanCameraToTimed(x, y, duration) end

---
---@param x           real -- *
---@param y           real -- *
---@param zOffsetDest real -- *
function common.PanCameraToWithZ(x, y, zOffsetDest) end

---
---@param x           real -- *
---@param y           real -- *
---@param zOffsetDest real -- *
---@param duration    real -- *
function common.PanCameraToTimedWithZ(x, y, zOffsetDest, duration) end

---
---@param cameraModelFile string -- *
function common.SetCinematicCamera(cameraModelFile) end

---
---@param x              real -- *
---@param y              real -- *
---@param radiansToSweep real -- *
---@param duration       real -- *
function common.SetCameraRotateMode(x, y, radiansToSweep, duration) end

---
---@param whichField camerafield -- *
---@param value      real        -- *
---@param duration   real        -- *
function common.SetCameraField(whichField, value, duration) end

---
---@param whichField camerafield -- *
---@param offset     real        -- *
---@param duration   real        -- *
function common.AdjustCameraField(whichField, offset, duration) end

---
---@param whichUnit          unit    -- *
---@param xoffset            real    -- *
---@param yoffset            real    -- *
---@param inheritOrientation boolean -- *
function common.SetCameraTargetController(whichUnit, xoffset, yoffset, inheritOrientation) end

---
---@param whichUnit unit -- *
---@param xoffset   real -- *
---@param yoffset   real -- *
function common.SetCameraOrientController(whichUnit, xoffset, yoffset) end

---
---@return camerasetup
function common.CreateCameraSetup() end

---
---@param whichSetup camerasetup -- *
---@param whichField camerafield -- *
---@param value      real        -- *
---@param duration   real        -- *
function common.CameraSetupSetField(whichSetup, whichField, value, duration) end

---
---@param whichSetup camerasetup -- *
---@param whichField camerafield -- *
---@return real
function common.CameraSetupGetField(whichSetup, whichField) end

---
---@param whichSetup camerasetup -- *
---@param x          real        -- *
---@param y          real        -- *
---@param duration   real        -- *
function common.CameraSetupSetDestPosition(whichSetup, x, y, duration) end

---
---@param whichSetup camerasetup -- *
---@return location
function common.CameraSetupGetDestPositionLoc(whichSetup) end

---
---@param whichSetup camerasetup -- *
---@return real
function common.CameraSetupGetDestPositionX(whichSetup) end

---
---@param whichSetup camerasetup -- *
---@return real
function common.CameraSetupGetDestPositionY(whichSetup) end

---
---@param whichSetup camerasetup -- *
---@param doPan      boolean     -- *
---@param panTimed   boolean     -- *
function common.CameraSetupApply(whichSetup, doPan, panTimed) end

---
---@param whichSetup  camerasetup -- *
---@param zDestOffset real        -- *
function common.CameraSetupApplyWithZ(whichSetup, zDestOffset) end

---
---@param whichSetup    camerasetup -- *
---@param doPan         boolean     -- *
---@param forceDuration real        -- *
function common.CameraSetupApplyForceDuration(whichSetup, doPan, forceDuration) end

---
---@param whichSetup    camerasetup -- *
---@param zDestOffset   real        -- *
---@param forceDuration real        -- *
function common.CameraSetupApplyForceDurationWithZ(whichSetup, zDestOffset, forceDuration) end

---
---@param mag      real -- *
---@param velocity real -- *
function common.CameraSetTargetNoise(mag, velocity) end

---
---@param mag      real -- *
---@param velocity real -- *
function common.CameraSetSourceNoise(mag, velocity) end

---
---@param mag      real    -- *
---@param velocity real    -- *
---@param vertOnly boolean -- *
function common.CameraSetTargetNoiseEx(mag, velocity, vertOnly) end

---
---@param mag      real    -- *
---@param velocity real    -- *
---@param vertOnly boolean -- *
function common.CameraSetSourceNoiseEx(mag, velocity, vertOnly) end

---
---@param factor real -- *
function common.CameraSetSmoothingFactor(factor) end

---
---@param filename string -- *
function common.SetCineFilterTexture(filename) end

---
---@param whichMode blendmode -- *
function common.SetCineFilterBlendMode(whichMode) end

---
---@param whichFlags texmapflags -- *
function common.SetCineFilterTexMapFlags(whichFlags) end

---
---@param minu real -- *
---@param minv real -- *
---@param maxu real -- *
---@param maxv real -- *
function common.SetCineFilterStartUV(minu, minv, maxu, maxv) end

---
---@param minu real -- *
---@param minv real -- *
---@param maxu real -- *
---@param maxv real -- *
function common.SetCineFilterEndUV(minu, minv, maxu, maxv) end

---
---@param red   integer -- *
---@param green integer -- *
---@param blue  integer -- *
---@param alpha integer -- *
function common.SetCineFilterStartColor(red, green, blue, alpha) end

---
---@param red   integer -- *
---@param green integer -- *
---@param blue  integer -- *
---@param alpha integer -- *
function common.SetCineFilterEndColor(red, green, blue, alpha) end

---
---@param duration real -- *
function common.SetCineFilterDuration(duration) end

---
---@param flag boolean -- *
function common.DisplayCineFilter(flag) end

---
---@return boolean
function common.IsCineFilterDisplayed() end

---
---@param portraitUnitId    integer     -- *
---@param color             playercolor -- *
---@param speakerTitle      string      -- *
---@param text              string      -- *
---@param sceneDuration     real        -- *
---@param voiceoverDuration real        -- *
function common.SetCinematicScene(portraitUnitId, color, speakerTitle, text, sceneDuration, voiceoverDuration) end

---
function common.EndCinematicScene() end

---
---@param flag boolean -- *
function common.ForceCinematicSubtitles(flag) end

---
---@param whichMargin integer -- *
---@return real
function common.GetCameraMargin(whichMargin) end

---
---@return real
function common.GetCameraBoundMinX() end

---
---@return real
function common.GetCameraBoundMinY() end

---
---@return real
function common.GetCameraBoundMaxX() end

---
---@return real
function common.GetCameraBoundMaxY() end

---
---@param whichField camerafield -- *
---@return real
function common.GetCameraField(whichField) end

---
---@return real
function common.GetCameraTargetPositionX() end

---
---@return real
function common.GetCameraTargetPositionY() end

---
---@return real
function common.GetCameraTargetPositionZ() end

---
---@return location
function common.GetCameraTargetPositionLoc() end

---
---@return real
function common.GetCameraEyePositionX() end

---
---@return real
function common.GetCameraEyePositionY() end

---
---@return real
function common.GetCameraEyePositionZ() end

---
---@return location
function common.GetCameraEyePositionLoc() end

---
---@param environmentName string -- *
function common.NewSoundEnvironment(environmentName) end

---
---@param fileName           string  -- *
---@param looping            boolean -- *
---@param is3D               boolean -- *
---@param stopwhenoutofrange boolean -- *
---@param fadeInRate         integer -- *
---@param fadeOutRate        integer -- *
---@param eaxSetting         string  -- *
---@return sound
function common.CreateSound(fileName, looping, is3D, stopwhenoutofrange, fadeInRate, fadeOutRate, eaxSetting) end

---
---@param fileName           string  -- *
---@param looping            boolean -- *
---@param is3D               boolean -- *
---@param stopwhenoutofrange boolean -- *
---@param fadeInRate         integer -- *
---@param fadeOutRate        integer -- *
---@param SLKEntryName       string  -- *
---@return sound
function common.CreateSoundFilenameWithLabel(fileName, looping, is3D, stopwhenoutofrange, fadeInRate, fadeOutRate, SLKEntryName) end

---
---@param soundLabel         string  -- *
---@param looping            boolean -- *
---@param is3D               boolean -- *
---@param stopwhenoutofrange boolean -- *
---@param fadeInRate         integer -- *
---@param fadeOutRate        integer -- *
---@return sound
function common.CreateSoundFromLabel(soundLabel, looping, is3D, stopwhenoutofrange, fadeInRate, fadeOutRate) end

---
---@param soundLabel  string  -- *
---@param fadeInRate  integer -- *
---@param fadeOutRate integer -- *
---@return sound
function common.CreateMIDISound(soundLabel, fadeInRate, fadeOutRate) end

---
---@param soundHandle sound  -- *
---@param soundLabel  string -- *
function common.SetSoundParamsFromLabel(soundHandle, soundLabel) end

---
---@param soundHandle sound -- *
---@param cutoff      real  -- *
function common.SetSoundDistanceCutoff(soundHandle, cutoff) end

---
---@param soundHandle sound   -- *
---@param channel     integer -- *
function common.SetSoundChannel(soundHandle, channel) end

---
---@param soundHandle sound   -- *
---@param volume      integer -- *
function common.SetSoundVolume(soundHandle, volume) end

---
---@param soundHandle sound -- *
---@param pitch       real  -- *
function common.SetSoundPitch(soundHandle, pitch) end

---
---@param soundHandle sound   -- *
---@param millisecs   integer -- *
function common.SetSoundPlayPosition(soundHandle, millisecs) end

---
---@param soundHandle sound -- *
---@param minDist     real  -- *
---@param maxDist     real  -- *
function common.SetSoundDistances(soundHandle, minDist, maxDist) end

---
---@param soundHandle   sound   -- *
---@param inside        real    -- *
---@param outside       real    -- *
---@param outsideVolume integer -- *
function common.SetSoundConeAngles(soundHandle, inside, outside, outsideVolume) end

---
---@param soundHandle sound -- *
---@param x           real  -- *
---@param y           real  -- *
---@param z           real  -- *
function common.SetSoundConeOrientation(soundHandle, x, y, z) end

---
---@param soundHandle sound -- *
---@param x           real  -- *
---@param y           real  -- *
---@param z           real  -- *
function common.SetSoundPosition(soundHandle, x, y, z) end

---
---@param soundHandle sound -- *
---@param x           real  -- *
---@param y           real  -- *
---@param z           real  -- *
function common.SetSoundVelocity(soundHandle, x, y, z) end

---
---@param soundHandle sound -- *
---@param whichUnit   unit  -- *
function common.AttachSoundToUnit(soundHandle, whichUnit) end

---
---@param soundHandle sound -- *
function common.StartSound(soundHandle) end

---
---@param soundHandle  sound   -- *
---@param killWhenDone boolean -- *
---@param fadeOut      boolean -- *
function common.StopSound(soundHandle, killWhenDone, fadeOut) end

---
---@param soundHandle sound -- *
function common.KillSoundWhenDone(soundHandle) end

---
---@param musicName string  -- *
---@param random    boolean -- *
---@param index     integer -- *
function common.SetMapMusic(musicName, random, index) end

---
function common.ClearMapMusic() end

---
---@param musicName string -- *
function common.PlayMusic(musicName) end

---
---@param musicName   string  -- *
---@param frommsecs   integer -- *
---@param fadeinmsecs integer -- *
function common.PlayMusicEx(musicName, frommsecs, fadeinmsecs) end

---
---@param fadeOut boolean -- *
function common.StopMusic(fadeOut) end

---
function common.ResumeMusic() end

---
---@param musicFileName string -- *
function common.PlayThematicMusic(musicFileName) end

---
---@param musicFileName string  -- *
---@param frommsecs     integer -- *
function common.PlayThematicMusicEx(musicFileName, frommsecs) end

---
function common.EndThematicMusic() end

---
---@param volume integer -- *
function common.SetMusicVolume(volume) end

---
---@param millisecs integer -- *
function common.SetMusicPlayPosition(millisecs) end

---
---@param millisecs integer -- *
function common.SetThematicMusicPlayPosition(millisecs) end

---
---@param soundHandle sound   -- *
---@param duration    integer -- *
function common.SetSoundDuration(soundHandle, duration) end

---
---@param soundHandle sound -- *
---@return integer
function common.GetSoundDuration(soundHandle) end

---
---@param musicFileName string -- *
---@return integer
function common.GetSoundFileDuration(musicFileName) end

---
---@param vgroup volumegroup -- *
---@param scale  real        -- *
function common.VolumeGroupSetVolume(vgroup, scale) end

---
function common.VolumeGroupReset() end

---
---@param soundHandle sound -- *
---@return boolean
function common.GetSoundIsPlaying(soundHandle) end

---
---@param soundHandle sound -- *
---@return boolean
function common.GetSoundIsLoading(soundHandle) end

---
---@param soundHandle sound   -- *
---@param byPosition  boolean -- *
---@param rectwidth   real    -- *
---@param rectheight  real    -- *
function common.RegisterStackedSound(soundHandle, byPosition, rectwidth, rectheight) end

---
---@param soundHandle sound   -- *
---@param byPosition  boolean -- *
---@param rectwidth   real    -- *
---@param rectheight  real    -- *
function common.UnregisterStackedSound(soundHandle, byPosition, rectwidth, rectheight) end

---
---@param where    rect    -- *
---@param effectID integer -- *
---@return weathereffect
function common.AddWeatherEffect(where, effectID) end

---
---@param whichEffect weathereffect -- *
function common.RemoveWeatherEffect(whichEffect) end

---
---@param whichEffect weathereffect -- *
---@param enable      boolean       -- *
function common.EnableWeatherEffect(whichEffect, enable) end

---
---@param x         real    -- *
---@param y         real    -- *
---@param radius    real    -- *
---@param depth     real    -- *
---@param duration  integer -- *
---@param permanent boolean -- *
---@return terraindeformation
function common.TerrainDeformCrater(x, y, radius, depth, duration, permanent) end

---
---@param x              real    -- *
---@param y              real    -- *
---@param radius         real    -- *
---@param depth          real    -- *
---@param duration       integer -- *
---@param count          integer -- *
---@param spaceWaves     real    -- *
---@param timeWaves      real    -- *
---@param radiusStartPct real    -- *
---@param limitNeg       boolean -- *
---@return terraindeformation
function common.TerrainDeformRipple(x, y, radius, depth, duration, count, spaceWaves, timeWaves, radiusStartPct, limitNeg) end

---
---@param x         real    -- *
---@param y         real    -- *
---@param dirX      real    -- *
---@param dirY      real    -- *
---@param distance  real    -- *
---@param speed     real    -- *
---@param radius    real    -- *
---@param depth     real    -- *
---@param trailTime integer -- *
---@param count     integer -- *
---@return terraindeformation
function common.TerrainDeformWave(x, y, dirX, dirY, distance, speed, radius, depth, trailTime, count) end

---
---@param x              real    -- *
---@param y              real    -- *
---@param radius         real    -- *
---@param minDelta       real    -- *
---@param maxDelta       real    -- *
---@param duration       integer -- *
---@param updateInterval integer -- *
---@return terraindeformation
function common.TerrainDeformRandom(x, y, radius, minDelta, maxDelta, duration, updateInterval) end

---
---@param deformation terraindeformation -- *
---@param duration    integer            -- *
function common.TerrainDeformStop(deformation, duration) end

---
function common.TerrainDeformStopAll() end

---
---@param modelName string -- *
---@param x         real   -- *
---@param y         real   -- *
---@return effect
function common.AddSpecialEffect(modelName, x, y) end

---
---@param modelName string   -- *
---@param where     location -- *
---@return effect
function common.AddSpecialEffectLoc(modelName, where) end

---
---@param modelName       string -- *
---@param targetWidget    widget -- *
---@param attachPointName string -- *
---@return effect
function common.AddSpecialEffectTarget(modelName, targetWidget, attachPointName) end

---
---@param whichEffect effect -- *
function common.DestroyEffect(whichEffect) end

---
---@param abilityString string     -- *
---@param t             effecttype -- *
---@param x             real       -- *
---@param y             real       -- *
---@return effect
function common.AddSpellEffect(abilityString, t, x, y) end

---
---@param abilityString string     -- *
---@param t             effecttype -- *
---@param where         location   -- *
---@return effect
function common.AddSpellEffectLoc(abilityString, t, where) end

---
---@param abilityId integer    -- *
---@param t         effecttype -- *
---@param x         real       -- *
---@param y         real       -- *
---@return effect
function common.AddSpellEffectById(abilityId, t, x, y) end

---
---@param abilityId integer    -- *
---@param t         effecttype -- *
---@param where     location   -- *
---@return effect
function common.AddSpellEffectByIdLoc(abilityId, t, where) end

---
---@param modelName    string     -- *
---@param t            effecttype -- *
---@param targetWidget widget     -- *
---@param attachPoint  string     -- *
---@return effect
function common.AddSpellEffectTarget(modelName, t, targetWidget, attachPoint) end

---
---@param abilityId    integer    -- *
---@param t            effecttype -- *
---@param targetWidget widget     -- *
---@param attachPoint  string     -- *
---@return effect
function common.AddSpellEffectTargetById(abilityId, t, targetWidget, attachPoint) end

---
---@param codeName        string  -- *
---@param checkVisibility boolean -- *
---@param x1              real    -- *
---@param y1              real    -- *
---@param x2              real    -- *
---@param y2              real    -- *
---@return lightning
function common.AddLightning(codeName, checkVisibility, x1, y1, x2, y2) end

---
---@param codeName        string  -- *
---@param checkVisibility boolean -- *
---@param x1              real    -- *
---@param y1              real    -- *
---@param z1              real    -- *
---@param x2              real    -- *
---@param y2              real    -- *
---@param z2              real    -- *
---@return lightning
function common.AddLightningEx(codeName, checkVisibility, x1, y1, z1, x2, y2, z2) end

---
---@param whichBolt lightning -- *
---@return boolean
function common.DestroyLightning(whichBolt) end

---
---@param whichBolt       lightning -- *
---@param checkVisibility boolean   -- *
---@param x1              real      -- *
---@param y1              real      -- *
---@param x2              real      -- *
---@param y2              real      -- *
---@return boolean
function common.MoveLightning(whichBolt, checkVisibility, x1, y1, x2, y2) end

---
---@param whichBolt       lightning -- *
---@param checkVisibility boolean   -- *
---@param x1              real      -- *
---@param y1              real      -- *
---@param z1              real      -- *
---@param x2              real      -- *
---@param y2              real      -- *
---@param z2              real      -- *
---@return boolean
function common.MoveLightningEx(whichBolt, checkVisibility, x1, y1, z1, x2, y2, z2) end

---
---@param whichBolt lightning -- *
---@return real
function common.GetLightningColorA(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function common.GetLightningColorR(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function common.GetLightningColorG(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function common.GetLightningColorB(whichBolt) end

---
---@param whichBolt lightning -- *
---@param r         real      -- *
---@param g         real      -- *
---@param b         real      -- *
---@param a         real      -- *
---@return boolean
function common.SetLightningColor(whichBolt, r, g, b, a) end

---
---@param abilityString string     -- *
---@param t             effecttype -- *
---@param index         integer    -- *
---@return string
function common.GetAbilityEffect(abilityString, t, index) end

---
---@param abilityId integer    -- *
---@param t         effecttype -- *
---@param index     integer    -- *
---@return string
function common.GetAbilityEffectById(abilityId, t, index) end

---
---@param abilityString string    -- *
---@param t             soundtype -- *
---@return string
function common.GetAbilitySound(abilityString, t) end

---
---@param abilityId integer   -- *
---@param t         soundtype -- *
---@return string
function common.GetAbilitySoundById(abilityId, t) end

---
---@param x real -- *
---@param y real -- *
---@return integer
function common.GetTerrainCliffLevel(x, y) end

---
---@param red   integer -- *
---@param green integer -- *
---@param blue  integer -- *
---@param alpha integer -- *
function common.SetWaterBaseColor(red, green, blue, alpha) end

---
---@param val boolean -- *
function common.SetWaterDeforms(val) end

---
---@param x real -- *
---@param y real -- *
---@return integer
function common.GetTerrainType(x, y) end

---
---@param x real -- *
---@param y real -- *
---@return integer
function common.GetTerrainVariance(x, y) end

---
---@param x           real    -- *
---@param y           real    -- *
---@param terrainType integer -- *
---@param variation   integer -- *
---@param area        integer -- *
---@param shape       integer -- *
function common.SetTerrainType(x, y, terrainType, variation, area, shape) end

---
---@param x real        -- *
---@param y real        -- *
---@param t pathingtype -- *
---@return boolean
function common.IsTerrainPathable(x, y, t) end

---
---@param x    real        -- *
---@param y    real        -- *
---@param t    pathingtype -- *
---@param flag boolean     -- *
function common.SetTerrainPathable(x, y, t, flag) end

---
---@param file      string  -- *
---@param sizeX     real    -- *
---@param sizeY     real    -- *
---@param sizeZ     real    -- *
---@param posX      real    -- *
---@param posY      real    -- *
---@param posZ      real    -- *
---@param originX   real    -- *
---@param originY   real    -- *
---@param originZ   real    -- *
---@param imageType integer -- *
---@return image
function common.CreateImage(file, sizeX, sizeY, sizeZ, posX, posY, posZ, originX, originY, originZ, imageType) end

---
---@param whichImage image -- *
function common.DestroyImage(whichImage) end

---
---@param whichImage image   -- *
---@param flag       boolean -- *
function common.ShowImage(whichImage, flag) end

---
---@param whichImage image   -- *
---@param flag       boolean -- *
---@param height     real    -- *
function common.SetImageConstantHeight(whichImage, flag, height) end

---
---@param whichImage image -- *
---@param x          real  -- *
---@param y          real  -- *
---@param z          real  -- *
function common.SetImagePosition(whichImage, x, y, z) end

---
---@param whichImage image   -- *
---@param red        integer -- *
---@param green      integer -- *
---@param blue       integer -- *
---@param alpha      integer -- *
function common.SetImageColor(whichImage, red, green, blue, alpha) end

---
---@param whichImage image   -- *
---@param flag       boolean -- *
function common.SetImageRender(whichImage, flag) end

---
---@param whichImage image   -- *
---@param flag       boolean -- *
function common.SetImageRenderAlways(whichImage, flag) end

---
---@param whichImage    image   -- *
---@param flag          boolean -- *
---@param useWaterAlpha boolean -- *
function common.SetImageAboveWater(whichImage, flag, useWaterAlpha) end

---
---@param whichImage image   -- *
---@param imageType  integer -- *
function common.SetImageType(whichImage, imageType) end

---
---@param x           real    -- *
---@param y           real    -- *
---@param name        string  -- *
---@param red         integer -- *
---@param green       integer -- *
---@param blue        integer -- *
---@param alpha       integer -- *
---@param forcePaused boolean -- *
---@param noBirthTime boolean -- *
---@return ubersplat
function common.CreateUbersplat(x, y, name, red, green, blue, alpha, forcePaused, noBirthTime) end

---
---@param whichSplat ubersplat -- *
function common.DestroyUbersplat(whichSplat) end

---
---@param whichSplat ubersplat -- *
function common.ResetUbersplat(whichSplat) end

---
---@param whichSplat ubersplat -- *
function common.FinishUbersplat(whichSplat) end

---
---@param whichSplat ubersplat -- *
---@param flag       boolean   -- *
function common.ShowUbersplat(whichSplat, flag) end

---
---@param whichSplat ubersplat -- *
---@param flag       boolean   -- *
function common.SetUbersplatRender(whichSplat, flag) end

---
---@param whichSplat ubersplat -- *
---@param flag       boolean   -- *
function common.SetUbersplatRenderAlways(whichSplat, flag) end

---
---@param whichPlayer player  -- *
---@param x           real    -- *
---@param y           real    -- *
---@param radius      real    -- *
---@param addBlight   boolean -- *
function common.SetBlight(whichPlayer, x, y, radius, addBlight) end

---
---@param whichPlayer player  -- *
---@param r           rect    -- *
---@param addBlight   boolean -- *
function common.SetBlightRect(whichPlayer, r, addBlight) end

---
---@param whichPlayer player  -- *
---@param x           real    -- *
---@param y           real    -- *
---@param addBlight   boolean -- *
function common.SetBlightPoint(whichPlayer, x, y, addBlight) end

---
---@param whichPlayer   player   -- *
---@param whichLocation location -- *
---@param radius        real     -- *
---@param addBlight     boolean  -- *
function common.SetBlightLoc(whichPlayer, whichLocation, radius, addBlight) end

---
---@param id   player -- *
---@param x    real   -- *
---@param y    real   -- *
---@param face real   -- *
---@return unit
function common.CreateBlightedGoldmine(id, x, y, face) end

---
---@param x real -- *
---@param y real -- *
---@return boolean
function common.IsPointBlighted(x, y) end

---
---@param x           real    -- *
---@param y           real    -- *
---@param radius      real    -- *
---@param doodadID    integer -- *
---@param nearestOnly boolean -- *
---@param animName    string  -- *
---@param animRandom  boolean -- *
function common.SetDoodadAnimation(x, y, radius, doodadID, nearestOnly, animName, animRandom) end

---
---@param r          rect    -- *
---@param doodadID   integer -- *
---@param animName   string  -- *
---@param animRandom boolean -- *
function common.SetDoodadAnimationRect(r, doodadID, animName, animRandom) end

---
---@param num    player -- *
---@param script string -- *
function common.StartMeleeAI(num, script) end

---
---@param num    player -- *
---@param script string -- *
function common.StartCampaignAI(num, script) end

---
---@param num     player  -- *
---@param command integer -- *
---@param data    integer -- *
function common.CommandAI(num, command, data) end

---
---@param p     player  -- *
---@param pause boolean -- *
function common.PauseCompAI(p, pause) end

---
---@param num player -- *
---@return aidifficulty
function common.GetAIDifficulty(num) end

---
---@param hUnit unit -- *
function common.RemoveGuardPosition(hUnit) end

---
---@param hUnit unit -- *
function common.RecycleGuardPosition(hUnit) end

---
---@param num player -- *
function common.RemoveAllGuardPositions(num) end

---
---@param cheatStr string -- *
function common.Cheat(cheatStr) end

---
---@return boolean
function common.IsNoVictoryCheat() end

---
---@return boolean
function common.IsNoDefeatCheat() end

---
---@param filename string -- *
function common.Preload(filename) end

---
---@param timeout real -- *
function common.PreloadEnd(timeout) end

---
function common.PreloadStart() end

---
function common.PreloadRefresh() end

---
function common.PreloadEndEx() end

---
function common.PreloadGenClear() end

---
function common.PreloadGenStart() end

---
---@param filename string -- *
function common.PreloadGenEnd(filename) end

---
---@param filename string -- *
function common.Preloader(filename) end

return common
