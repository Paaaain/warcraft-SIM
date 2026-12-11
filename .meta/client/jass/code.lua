---@meta jass.code

---@class jass.code -- * Blizzard.j
---@field bj_PI                             real               @ 3.14159                           -- *
---@field bj_E                              real               @ 2.71828                           -- *
---@field bj_CELLWIDTH                      real               @ 128.0                             -- *
---@field bj_CLIFFHEIGHT                    real               @ 128.0                             -- *
---@field bj_UNIT_FACING                    real               @ 270.0                             -- *
---@field bj_RADTODEG                       real               @ 180.0/bj_PI                       -- *
---@field bj_DEGTORAD                       real               @ bj_PI/180.0                       -- *
---@field bj_TEXT_DELAY_QUEST               real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_QUESTUPDATE         real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_QUESTDONE           real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_QUESTFAILED         real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_QUESTREQUIREMENT    real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_MISSIONFAILED       real               @ 20.00                             -- *
---@field bj_TEXT_DELAY_ALWAYSHINT          real               @ 12.00                             -- *
---@field bj_TEXT_DELAY_HINT                real               @ 12.00                             -- *
---@field bj_TEXT_DELAY_SECRET              real               @ 10.00                             -- *
---@field bj_TEXT_DELAY_UNITACQUIRED        real               @ 15.00                             -- *
---@field bj_TEXT_DELAY_UNITAVAILABLE       real               @ 10.00                             -- *
---@field bj_TEXT_DELAY_ITEMACQUIRED        real               @ 10.00                             -- *
---@field bj_TEXT_DELAY_WARNING             real               @ 12.00                             -- *
---@field bj_QUEUE_DELAY_QUEST              real               @ 5.00                              -- *
---@field bj_QUEUE_DELAY_HINT               real               @ 5.00                              -- *
---@field bj_QUEUE_DELAY_SECRET             real               @ 3.00                              -- *
---@field bj_HANDICAP_EASY                  real               @ 60.00                             -- *
---@field bj_GAME_STARTED_THRESHOLD         real               @ 0.01                              -- *
---@field bj_WAIT_FOR_COND_MIN_INTERVAL     real               @ 0.10                              -- *
---@field bj_POLLED_WAIT_INTERVAL           real               @ 0.10                              -- *
---@field bj_POLLED_WAIT_SKIP_THRESHOLD     real               @ 2.00                              -- *
---@field bj_MAX_INVENTORY                  integer            @ 6                                 -- *
---@field bj_MAX_PLAYERS                    integer            @ 12                                -- *
---@field bj_PLAYER_NEUTRAL_VICTIM          integer            @ 13                                -- *
---@field bj_PLAYER_NEUTRAL_EXTRA           integer            @ 14                                -- *
---@field bj_MAX_PLAYER_SLOTS               integer            @ 16                                -- *
---@field bj_MAX_SKELETONS                  integer            @ 25                                -- *
---@field bj_MAX_STOCK_ITEM_SLOTS           integer            @ 11                                -- *
---@field bj_MAX_STOCK_UNIT_SLOTS           integer            @ 11                                -- *
---@field bj_MAX_ITEM_LEVEL                 integer            @ 10                                -- *
---@field bj_TOD_DAWN                       real               @ 6.00                              -- *
---@field bj_TOD_DUSK                       real               @ 18.00                             -- *
---@field bj_MELEE_STARTING_TOD             real               @ 8.00                              -- *
---@field bj_MELEE_STARTING_GOLD_V0         integer            @ 750                               -- *
---@field bj_MELEE_STARTING_GOLD_V1         integer            @ 500                               -- *
---@field bj_MELEE_STARTING_LUMBER_V0       integer            @ 200                               -- *
---@field bj_MELEE_STARTING_LUMBER_V1       integer            @ 150                               -- *
---@field bj_MELEE_STARTING_HERO_TOKENS     integer            @ 1                                 -- *
---@field bj_MELEE_HERO_LIMIT               integer            @ 3                                 -- *
---@field bj_MELEE_HERO_TYPE_LIMIT          integer            @ 1                                 -- *
---@field bj_MELEE_MINE_SEARCH_RADIUS       real               @ 2000                              -- *
---@field bj_MELEE_CLEAR_UNITS_RADIUS       real               @ 1500                              -- *
---@field bj_MELEE_CRIPPLE_TIMEOUT          real               @ 120.00                            -- *
---@field bj_MELEE_CRIPPLE_MSG_DURATION     real               @ 20.00                             -- *
---@field bj_MELEE_MAX_TWINKED_HEROES_V0    integer            @ 3                                 -- *
---@field bj_MELEE_MAX_TWINKED_HEROES_V1    integer            @ 1                                 -- *
---@field bj_CREEP_ITEM_DELAY               real               @ 0.50                              -- *
---@field bj_STOCK_RESTOCK_INITIAL_DELAY    real               @ 120                               -- *
---@field bj_STOCK_RESTOCK_INTERVAL         real               @ 30                                -- *
---@field bj_STOCK_MAX_ITERATIONS           integer            @ 20                                -- *
---@field bj_MAX_DEST_IN_REGION_EVENTS      integer            @ 64                                -- *
---@field bj_CAMERA_MIN_FARZ                integer            @ 100                               -- *
---@field bj_CAMERA_DEFAULT_DISTANCE        integer            @ 1650                              -- *
---@field bj_CAMERA_DEFAULT_FARZ            integer            @ 5000                              -- *
---@field bj_CAMERA_DEFAULT_AOA             integer            @ 304                               -- *
---@field bj_CAMERA_DEFAULT_FOV             integer            @ 70                                -- *
---@field bj_CAMERA_DEFAULT_ROLL            integer            @ 0                                 -- *
---@field bj_CAMERA_DEFAULT_ROTATION        integer            @ 90                                -- *
---@field bj_RESCUE_PING_TIME               real               @ 2.00                              -- *
---@field bj_NOTHING_SOUND_DURATION         real               @ 5.00                              -- *
---@field bj_TRANSMISSION_PING_TIME         real               @ 1.00                              -- *
---@field bj_TRANSMISSION_IND_RED           integer            @ 255                               -- *
---@field bj_TRANSMISSION_IND_BLUE          integer            @ 255                               -- *
---@field bj_TRANSMISSION_IND_GREEN         integer            @ 255                               -- *
---@field bj_TRANSMISSION_IND_ALPHA         integer            @ 255                               -- *
---@field bj_TRANSMISSION_PORT_HANGTIME     real               @ 1.50                              -- *
---@field bj_CINEMODE_INTERFACEFADE         real               @ 0.50                              -- *
---@field bj_CINEMODE_GAMESPEED             gamespeed          @ MAP_SPEED_NORMAL                  -- *
---@field bj_CINEMODE_VOLUME_UNITMOVEMENT   real               @ 0.40                              -- *
---@field bj_CINEMODE_VOLUME_UNITSOUNDS     real               @ 0.00                              -- *
---@field bj_CINEMODE_VOLUME_COMBAT         real               @ 0.40                              -- *
---@field bj_CINEMODE_VOLUME_SPELLS         real               @ 0.40                              -- *
---@field bj_CINEMODE_VOLUME_UI             real               @ 0.00                              -- *
---@field bj_CINEMODE_VOLUME_MUSIC          real               @ 0.55                              -- *
---@field bj_CINEMODE_VOLUME_AMBIENTSOUNDS  real               @ 1.00                              -- *
---@field bj_CINEMODE_VOLUME_FIRE           real               @ 0.60                              -- *
---@field bj_SPEECH_VOLUME_UNITMOVEMENT     real               @ 0.25                              -- *
---@field bj_SPEECH_VOLUME_UNITSOUNDS       real               @ 0.00                              -- *
---@field bj_SPEECH_VOLUME_COMBAT           real               @ 0.25                              -- *
---@field bj_SPEECH_VOLUME_SPELLS           real               @ 0.25                              -- *
---@field bj_SPEECH_VOLUME_UI               real               @ 0.00                              -- *
---@field bj_SPEECH_VOLUME_MUSIC            real               @ 0.55                              -- *
---@field bj_SPEECH_VOLUME_AMBIENTSOUNDS    real               @ 1.00                              -- *
---@field bj_SPEECH_VOLUME_FIRE             real               @ 0.60                              -- *
---@field bj_SMARTPAN_TRESHOLD_PAN          real               @ 500                               -- *
---@field bj_SMARTPAN_TRESHOLD_SNAP         real               @ 3500                              -- *
---@field bj_MAX_QUEUED_TRIGGERS            integer            @ 100                               -- *
---@field bj_QUEUED_TRIGGER_TIMEOUT         real               @ 180.00                            -- *
---@field bj_CAMPAIGN_INDEX_T               integer            @ 0                                 -- *
---@field bj_CAMPAIGN_INDEX_H               integer            @ 1                                 -- *
---@field bj_CAMPAIGN_INDEX_U               integer            @ 2                                 -- *
---@field bj_CAMPAIGN_INDEX_O               integer            @ 3                                 -- *
---@field bj_CAMPAIGN_INDEX_N               integer            @ 4                                 -- *
---@field bj_CAMPAIGN_INDEX_XN              integer            @ 5                                 -- *
---@field bj_CAMPAIGN_INDEX_XH              integer            @ 6                                 -- *
---@field bj_CAMPAIGN_INDEX_XU              integer            @ 7                                 -- *
---@field bj_CAMPAIGN_INDEX_XO              integer            @ 8                                 -- *
---@field bj_CAMPAIGN_OFFSET_T              integer            @ 0                                 -- *
---@field bj_CAMPAIGN_OFFSET_H              integer            @ 1                                 -- *
---@field bj_CAMPAIGN_OFFSET_U              integer            @ 2                                 -- *
---@field bj_CAMPAIGN_OFFSET_O              integer            @ 3                                 -- *
---@field bj_CAMPAIGN_OFFSET_N              integer            @ 4                                 -- *
---@field bj_CAMPAIGN_OFFSET_XN             integer            @ 0                                 -- *
---@field bj_CAMPAIGN_OFFSET_XH             integer            @ 1                                 -- *
---@field bj_CAMPAIGN_OFFSET_XU             integer            @ 2                                 -- *
---@field bj_CAMPAIGN_OFFSET_XO             integer            @ 3                                 -- *
---@field bj_MISSION_INDEX_T00              integer            @ bj_CAMPAIGN_OFFSET_T * 1000 + 0   -- *
---@field bj_MISSION_INDEX_T01              integer            @ bj_CAMPAIGN_OFFSET_T * 1000 + 1   -- *
---@field bj_MISSION_INDEX_H00              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 0   -- *
---@field bj_MISSION_INDEX_H01              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 1   -- *
---@field bj_MISSION_INDEX_H02              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 2   -- *
---@field bj_MISSION_INDEX_H03              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 3   -- *
---@field bj_MISSION_INDEX_H04              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 4   -- *
---@field bj_MISSION_INDEX_H05              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 5   -- *
---@field bj_MISSION_INDEX_H06              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 6   -- *
---@field bj_MISSION_INDEX_H07              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 7   -- *
---@field bj_MISSION_INDEX_H08              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 8   -- *
---@field bj_MISSION_INDEX_H09              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 9   -- *
---@field bj_MISSION_INDEX_H10              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 10  -- *
---@field bj_MISSION_INDEX_H11              integer            @ bj_CAMPAIGN_OFFSET_H * 1000 + 11  -- *
---@field bj_MISSION_INDEX_U00              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 0   -- *
---@field bj_MISSION_INDEX_U01              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 1   -- *
---@field bj_MISSION_INDEX_U02              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 2   -- *
---@field bj_MISSION_INDEX_U03              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 3   -- *
---@field bj_MISSION_INDEX_U05              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 4   -- *
---@field bj_MISSION_INDEX_U07              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 5   -- *
---@field bj_MISSION_INDEX_U08              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 6   -- *
---@field bj_MISSION_INDEX_U09              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 7   -- *
---@field bj_MISSION_INDEX_U10              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 8   -- *
---@field bj_MISSION_INDEX_U11              integer            @ bj_CAMPAIGN_OFFSET_U * 1000 + 9   -- *
---@field bj_MISSION_INDEX_O00              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 0   -- *
---@field bj_MISSION_INDEX_O01              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 1   -- *
---@field bj_MISSION_INDEX_O02              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 2   -- *
---@field bj_MISSION_INDEX_O03              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 3   -- *
---@field bj_MISSION_INDEX_O04              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 4   -- *
---@field bj_MISSION_INDEX_O05              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 5   -- *
---@field bj_MISSION_INDEX_O06              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 6   -- *
---@field bj_MISSION_INDEX_O07              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 7   -- *
---@field bj_MISSION_INDEX_O08              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 8   -- *
---@field bj_MISSION_INDEX_O09              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 9   -- *
---@field bj_MISSION_INDEX_O10              integer            @ bj_CAMPAIGN_OFFSET_O * 1000 + 10  -- *
---@field bj_MISSION_INDEX_N00              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 0   -- *
---@field bj_MISSION_INDEX_N01              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 1   -- *
---@field bj_MISSION_INDEX_N02              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 2   -- *
---@field bj_MISSION_INDEX_N03              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 3   -- *
---@field bj_MISSION_INDEX_N04              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 4   -- *
---@field bj_MISSION_INDEX_N05              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 5   -- *
---@field bj_MISSION_INDEX_N06              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 6   -- *
---@field bj_MISSION_INDEX_N07              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 7   -- *
---@field bj_MISSION_INDEX_N08              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 8   -- *
---@field bj_MISSION_INDEX_N09              integer            @ bj_CAMPAIGN_OFFSET_N * 1000 + 9   -- *
---@field bj_MISSION_INDEX_XN00             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 0  -- *
---@field bj_MISSION_INDEX_XN01             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 1  -- *
---@field bj_MISSION_INDEX_XN02             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 2  -- *
---@field bj_MISSION_INDEX_XN03             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 3  -- *
---@field bj_MISSION_INDEX_XN04             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 4  -- *
---@field bj_MISSION_INDEX_XN05             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 5  -- *
---@field bj_MISSION_INDEX_XN06             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 6  -- *
---@field bj_MISSION_INDEX_XN07             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 7  -- *
---@field bj_MISSION_INDEX_XN08             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 8  -- *
---@field bj_MISSION_INDEX_XN09             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 9  -- *
---@field bj_MISSION_INDEX_XN10             integer            @ bj_CAMPAIGN_OFFSET_XN * 1000 + 10 -- *
---@field bj_MISSION_INDEX_XH00             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 0  -- *
---@field bj_MISSION_INDEX_XH01             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 1  -- *
---@field bj_MISSION_INDEX_XH02             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 2  -- *
---@field bj_MISSION_INDEX_XH03             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 3  -- *
---@field bj_MISSION_INDEX_XH04             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 4  -- *
---@field bj_MISSION_INDEX_XH05             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 5  -- *
---@field bj_MISSION_INDEX_XH06             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 6  -- *
---@field bj_MISSION_INDEX_XH07             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 7  -- *
---@field bj_MISSION_INDEX_XH08             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 8  -- *
---@field bj_MISSION_INDEX_XH09             integer            @ bj_CAMPAIGN_OFFSET_XH * 1000 + 9  -- *
---@field bj_MISSION_INDEX_XU00             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 0  -- *
---@field bj_MISSION_INDEX_XU01             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 1  -- *
---@field bj_MISSION_INDEX_XU02             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 2  -- *
---@field bj_MISSION_INDEX_XU03             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 3  -- *
---@field bj_MISSION_INDEX_XU04             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 4  -- *
---@field bj_MISSION_INDEX_XU05             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 5  -- *
---@field bj_MISSION_INDEX_XU06             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 6  -- *
---@field bj_MISSION_INDEX_XU07             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 7  -- *
---@field bj_MISSION_INDEX_XU08             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 8  -- *
---@field bj_MISSION_INDEX_XU09             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 9  -- *
---@field bj_MISSION_INDEX_XU10             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 10 -- *
---@field bj_MISSION_INDEX_XU11             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 11 -- *
---@field bj_MISSION_INDEX_XU12             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 12 -- *
---@field bj_MISSION_INDEX_XU13             integer            @ bj_CAMPAIGN_OFFSET_XU * 1000 + 13 -- *
---@field bj_MISSION_INDEX_XO00             integer            @ bj_CAMPAIGN_OFFSET_XO * 1000 + 0  -- *
---@field bj_CINEMATICINDEX_TOP             integer            @ 0                                 -- *
---@field bj_CINEMATICINDEX_HOP             integer            @ 1                                 -- *
---@field bj_CINEMATICINDEX_HED             integer            @ 2                                 -- *
---@field bj_CINEMATICINDEX_OOP             integer            @ 3                                 -- *
---@field bj_CINEMATICINDEX_OED             integer            @ 4                                 -- *
---@field bj_CINEMATICINDEX_UOP             integer            @ 5                                 -- *
---@field bj_CINEMATICINDEX_UED             integer            @ 6                                 -- *
---@field bj_CINEMATICINDEX_NOP             integer            @ 7                                 -- *
---@field bj_CINEMATICINDEX_NED             integer            @ 8                                 -- *
---@field bj_CINEMATICINDEX_XOP             integer            @ 9                                 -- *
---@field bj_CINEMATICINDEX_XED             integer            @ 10                                -- *
---@field bj_ALLIANCE_UNALLIED              integer            @ 0                                 -- *
---@field bj_ALLIANCE_UNALLIED_VISION       integer            @ 1                                 -- *
---@field bj_ALLIANCE_ALLIED                integer            @ 2                                 -- *
---@field bj_ALLIANCE_ALLIED_VISION         integer            @ 3                                 -- *
---@field bj_ALLIANCE_ALLIED_UNITS          integer            @ 4                                 -- *
---@field bj_ALLIANCE_ALLIED_ADVUNITS       integer            @ 5                                 -- *
---@field bj_ALLIANCE_NEUTRAL               integer            @ 6                                 -- *
---@field bj_ALLIANCE_NEUTRAL_VISION        integer            @ 7                                 -- *
---@field bj_KEYEVENTTYPE_DEPRESS           integer            @ 0                                 -- *
---@field bj_KEYEVENTTYPE_RELEASE           integer            @ 1                                 -- *
---@field bj_KEYEVENTKEY_LEFT               integer            @ 0                                 -- *
---@field bj_KEYEVENTKEY_RIGHT              integer            @ 1                                 -- *
---@field bj_KEYEVENTKEY_DOWN               integer            @ 2                                 -- *
---@field bj_KEYEVENTKEY_UP                 integer            @ 3                                 -- *
---@field bj_TIMETYPE_ADD                   integer            @ 0                                 -- *
---@field bj_TIMETYPE_SET                   integer            @ 1                                 -- *
---@field bj_TIMETYPE_SUB                   integer            @ 2                                 -- *
---@field bj_CAMERABOUNDS_ADJUST_ADD        integer            @ 0                                 -- *
---@field bj_CAMERABOUNDS_ADJUST_SUB        integer            @ 1                                 -- *
---@field bj_QUESTTYPE_REQ_DISCOVERED       integer            @ 0                                 -- *
---@field bj_QUESTTYPE_REQ_UNDISCOVERED     integer            @ 1                                 -- *
---@field bj_QUESTTYPE_OPT_DISCOVERED       integer            @ 2                                 -- *
---@field bj_QUESTTYPE_OPT_UNDISCOVERED     integer            @ 3                                 -- *
---@field bj_QUESTMESSAGE_DISCOVERED        integer            @ 0                                 -- *
---@field bj_QUESTMESSAGE_UPDATED           integer            @ 1                                 -- *
---@field bj_QUESTMESSAGE_COMPLETED         integer            @ 2                                 -- *
---@field bj_QUESTMESSAGE_FAILED            integer            @ 3                                 -- *
---@field bj_QUESTMESSAGE_REQUIREMENT       integer            @ 4                                 -- *
---@field bj_QUESTMESSAGE_MISSIONFAILED     integer            @ 5                                 -- *
---@field bj_QUESTMESSAGE_ALWAYSHINT        integer            @ 6                                 -- *
---@field bj_QUESTMESSAGE_HINT              integer            @ 7                                 -- *
---@field bj_QUESTMESSAGE_SECRET            integer            @ 8                                 -- *
---@field bj_QUESTMESSAGE_UNITACQUIRED      integer            @ 9                                 -- *
---@field bj_QUESTMESSAGE_UNITAVAILABLE     integer            @ 10                                -- *
---@field bj_QUESTMESSAGE_ITEMACQUIRED      integer            @ 11                                -- *
---@field bj_QUESTMESSAGE_WARNING           integer            @ 12                                -- *
---@field bj_SORTTYPE_SORTBYVALUE           integer            @ 0                                 -- *
---@field bj_SORTTYPE_SORTBYPLAYER          integer            @ 1                                 -- *
---@field bj_SORTTYPE_SORTBYLABEL           integer            @ 2                                 -- *
---@field bj_CINEFADETYPE_FADEIN            integer            @ 0                                 -- *
---@field bj_CINEFADETYPE_FADEOUT           integer            @ 1                                 -- *
---@field bj_CINEFADETYPE_FADEOUTIN         integer            @ 2                                 -- *
---@field bj_REMOVEBUFFS_POSITIVE           integer            @ 0                                 -- *
---@field bj_REMOVEBUFFS_NEGATIVE           integer            @ 1                                 -- *
---@field bj_REMOVEBUFFS_ALL                integer            @ 2                                 -- *
---@field bj_REMOVEBUFFS_NONTLIFE           integer            @ 3                                 -- *
---@field bj_BUFF_POLARITY_POSITIVE         integer            @ 0                                 -- *
---@field bj_BUFF_POLARITY_NEGATIVE         integer            @ 1                                 -- *
---@field bj_BUFF_POLARITY_EITHER           integer            @ 2                                 -- *
---@field bj_BUFF_RESIST_MAGIC              integer            @ 0                                 -- *
---@field bj_BUFF_RESIST_PHYSICAL           integer            @ 1                                 -- *
---@field bj_BUFF_RESIST_EITHER             integer            @ 2                                 -- *
---@field bj_BUFF_RESIST_BOTH               integer            @ 3                                 -- *
---@field bj_HEROSTAT_STR                   integer            @ 0                                 -- *
---@field bj_HEROSTAT_AGI                   integer            @ 1                                 -- *
---@field bj_HEROSTAT_INT                   integer            @ 2                                 -- *
---@field bj_MODIFYMETHOD_ADD               integer            @ 0                                 -- *
---@field bj_MODIFYMETHOD_SUB               integer            @ 1                                 -- *
---@field bj_MODIFYMETHOD_SET               integer            @ 2                                 -- *
---@field bj_UNIT_STATE_METHOD_ABSOLUTE     integer            @ 0                                 -- *
---@field bj_UNIT_STATE_METHOD_RELATIVE     integer            @ 1                                 -- *
---@field bj_UNIT_STATE_METHOD_DEFAULTS     integer            @ 2                                 -- *
---@field bj_UNIT_STATE_METHOD_MAXIMUM      integer            @ 3                                 -- *
---@field bj_GATEOPERATION_CLOSE            integer            @ 0                                 -- *
---@field bj_GATEOPERATION_OPEN             integer            @ 1                                 -- *
---@field bj_GATEOPERATION_DESTROY          integer            @ 2                                 -- *
---@field bj_GAMECACHE_BOOLEAN              integer            @ 0                                 -- *
---@field bj_GAMECACHE_INTEGER              integer            @ 1                                 -- *
---@field bj_GAMECACHE_REAL                 integer            @ 2                                 -- *
---@field bj_GAMECACHE_UNIT                 integer            @ 3                                 -- *
---@field bj_GAMECACHE_STRING               integer            @ 4                                 -- *
---@field bj_HASHTABLE_BOOLEAN              integer            @ 0                                 -- *
---@field bj_HASHTABLE_INTEGER              integer            @ 1                                 -- *
---@field bj_HASHTABLE_REAL                 integer            @ 2                                 -- *
---@field bj_HASHTABLE_STRING               integer            @ 3                                 -- *
---@field bj_HASHTABLE_HANDLE               integer            @ 4                                 -- *
---@field bj_ITEM_STATUS_HIDDEN             integer            @ 0                                 -- *
---@field bj_ITEM_STATUS_OWNED              integer            @ 1                                 -- *
---@field bj_ITEM_STATUS_INVULNERABLE       integer            @ 2                                 -- *
---@field bj_ITEM_STATUS_POWERUP            integer            @ 3                                 -- *
---@field bj_ITEM_STATUS_SELLABLE           integer            @ 4                                 -- *
---@field bj_ITEM_STATUS_PAWNABLE           integer            @ 5                                 -- *
---@field bj_ITEMCODE_STATUS_POWERUP        integer            @ 0                                 -- *
---@field bj_ITEMCODE_STATUS_SELLABLE       integer            @ 1                                 -- *
---@field bj_ITEMCODE_STATUS_PAWNABLE       integer            @ 2                                 -- *
---@field bj_MINIMAPPINGSTYLE_SIMPLE        integer            @ 0                                 -- *
---@field bj_MINIMAPPINGSTYLE_FLASHY        integer            @ 1                                 -- *
---@field bj_MINIMAPPINGSTYLE_ATTACK        integer            @ 2                                 -- *
---@field bj_CORPSE_MAX_DEATH_TIME          real               @ 8.00                              -- *
---@field bj_CORPSETYPE_FLESH               integer            @ 0                                 -- *
---@field bj_CORPSETYPE_BONE                integer            @ 1                                 -- *
---@field bj_ELEVATOR_BLOCKER_CODE          integer            @ 'DTep'                            -- *
---@field bj_ELEVATOR_CODE01                integer            @ 'DTrf'                            -- *
---@field bj_ELEVATOR_CODE02                integer            @ 'DTrx'                            -- *
---@field bj_ELEVATOR_WALL_TYPE_ALL         integer            @ 0                                 -- *
---@field bj_ELEVATOR_WALL_TYPE_EAST        integer            @ 1                                 -- *
---@field bj_ELEVATOR_WALL_TYPE_NORTH       integer            @ 2                                 -- *
---@field bj_ELEVATOR_WALL_TYPE_SOUTH       integer            @ 3                                 -- *
---@field bj_ELEVATOR_WALL_TYPE_WEST        integer            @ 4                                 -- *
---@field bj_FORCE_ALL_PLAYERS              force              @ null                              -- *
---@field bj_MELEE_MAX_TWINKED_HEROES       integer            @ 0                                 -- *
---@field bj_mapInitialPlayableArea         rect               @ null                              -- *
---@field bj_mapInitialCameraBounds         rect               @ null                              -- *
---@field bj_forLoopAIndex                  integer            @ 0                                 -- *
---@field bj_forLoopBIndex                  integer            @ 0                                 -- *
---@field bj_forLoopAIndexEnd               integer            @ 0                                 -- *
---@field bj_forLoopBIndexEnd               integer            @ 0                                 -- *
---@field bj_slotControlReady               boolean            @ false                             -- *
---@field bj_gameStartedTimer               timer              @ null                              -- *
---@field bj_gameStarted                    boolean            @ false                             -- *
---@field bj_volumeGroupsTimer              timer              @ CreateTimer()                     -- *
---@field bj_isSinglePlayer                 boolean            @ false                             -- *
---@field bj_dncSoundsDay                   trigger            @ null                              -- *
---@field bj_dncSoundsNight                 trigger            @ null                              -- *
---@field bj_dayAmbientSound                sound              @ null                              -- *
---@field bj_nightAmbientSound              sound              @ null                              -- *
---@field bj_dncSoundsDawn                  trigger            @ null                              -- *
---@field bj_dncSoundsDusk                  trigger            @ null                              -- *
---@field bj_dawnSound                      sound              @ null                              -- *
---@field bj_duskSound                      sound              @ null                              -- *
---@field bj_useDawnDuskSounds              boolean            @ true                              -- *
---@field bj_dncIsDaytime                   boolean            @ false                             -- *
---@field bj_pingMinimapSound               sound              @ null                              -- *
---@field bj_rescueSound                    sound              @ null                              -- *
---@field bj_questDiscoveredSound           sound              @ null                              -- *
---@field bj_questUpdatedSound              sound              @ null                              -- *
---@field bj_questCompletedSound            sound              @ null                              -- *
---@field bj_questFailedSound               sound              @ null                              -- *
---@field bj_questHintSound                 sound              @ null                              -- *
---@field bj_questSecretSound               sound              @ null                              -- *
---@field bj_questItemAcquiredSound         sound              @ null                              -- *
---@field bj_questWarningSound              sound              @ null                              -- *
---@field bj_victoryDialogSound             sound              @ null                              -- *
---@field bj_defeatDialogSound              sound              @ null                              -- *
---@field bj_stockItemPurchased             trigger            @ null                              -- *
---@field bj_stockUpdateTimer               timer              @ null                              -- *
---@field bj_stockPickedItemLevel           integer            @ 0                                 -- *
---@field bj_meleeVisibilityTrained         trigger            @ null                              -- *
---@field bj_meleeVisibilityIsDay           boolean            @ true                              -- *
---@field bj_meleeGrantHeroItems            boolean            @ false                             -- *
---@field bj_meleeNearestMineToLoc          location           @ null                              -- *
---@field bj_meleeNearestMine               unit               @ null                              -- *
---@field bj_meleeNearestMineDist           real               @ 0.00                              -- *
---@field bj_meleeGameOver                  boolean            @ false                             -- *
---@field bj_finishSoonAllExposed           boolean            @ false                             -- *
---@field bj_finishSoonTimerDialog          timerdialog        @ null                              -- *
---@field bj_rescueUnitBehavior             trigger            @ null                              -- *
---@field bj_rescueChangeColorUnit          boolean            @ true                              -- *
---@field bj_rescueChangeColorBldg          boolean            @ true                              -- *
---@field bj_cineSceneEndingTimer           timer              @ null                              -- *
---@field bj_cineSceneLastSound             sound              @ null                              -- *
---@field bj_cineSceneBeingSkipped          trigger            @ null                              -- *
---@field bj_cineModePriorSpeed             gamespeed          @ MAP_SPEED_NORMAL                  -- *
---@field bj_cineModePriorFogSetting        boolean            @ false                             -- *
---@field bj_cineModePriorMaskSetting       boolean            @ false                             -- *
---@field bj_cineModeAlreadyIn              boolean            @ false                             -- *
---@field bj_cineModePriorDawnDusk          boolean            @ false                             -- *
---@field bj_cineModeSavedSeed              integer            @ 0                                 -- *
---@field bj_cineFadeFinishTimer            timer              @ null                              -- *
---@field bj_cineFadeContinueTimer          timer              @ null                              -- *
---@field bj_cineFadeContinueRed            real               @ 0                                 -- *
---@field bj_cineFadeContinueGreen          real               @ 0                                 -- *
---@field bj_cineFadeContinueBlue           real               @ 0                                 -- *
---@field bj_cineFadeContinueTrans          real               @ 0                                 -- *
---@field bj_cineFadeContinueDuration       real               @ 0                                 -- *
---@field bj_cineFadeContinueTex            string             @ ""                                -- *
---@field bj_queuedExecTotal                integer            @ 0                                 -- *
---@field bj_queuedExecTimeoutTimer         timer              @ CreateTimer()                     -- *
---@field bj_queuedExecTimeout              trigger            @ null                              -- *
---@field bj_destInRegionDiesCount          integer            @ 0                                 -- *
---@field bj_destInRegionDiesTrig           trigger            @ null                              -- *
---@field bj_groupCountUnits                integer            @ 0                                 -- *
---@field bj_forceCountPlayers              integer            @ 0                                 -- *
---@field bj_groupEnumTypeId                integer            @ 0                                 -- *
---@field bj_groupEnumOwningPlayer          player             @ null                              -- *
---@field bj_groupAddGroupDest              group              @ null                              -- *
---@field bj_groupRemoveGroupDest           group              @ null                              -- *
---@field bj_groupRandomConsidered          integer            @ 0                                 -- *
---@field bj_groupRandomCurrentPick         unit               @ null                              -- *
---@field bj_groupLastCreatedDest           group              @ null                              -- *
---@field bj_randomSubGroupGroup            group              @ null                              -- *
---@field bj_randomSubGroupWant             integer            @ 0                                 -- *
---@field bj_randomSubGroupTotal            integer            @ 0                                 -- *
---@field bj_randomSubGroupChance           real               @ 0                                 -- *
---@field bj_destRandomConsidered           integer            @ 0                                 -- *
---@field bj_destRandomCurrentPick          destructable       @ null                              -- *
---@field bj_elevatorWallBlocker            destructable       @ null                              -- *
---@field bj_elevatorNeighbor               destructable       @ null                              -- *
---@field bj_itemRandomConsidered           integer            @ 0                                 -- *
---@field bj_itemRandomCurrentPick          item               @ null                              -- *
---@field bj_forceRandomConsidered          integer            @ 0                                 -- *
---@field bj_forceRandomCurrentPick         player             @ null                              -- *
---@field bj_makeUnitRescuableUnit          unit               @ null                              -- *
---@field bj_makeUnitRescuableFlag          boolean            @ true                              -- *
---@field bj_pauseAllUnitsFlag              boolean            @ true                              -- *
---@field bj_enumDestructableCenter         location           @ null                              -- *
---@field bj_enumDestructableRadius         real               @ 0                                 -- *
---@field bj_setPlayerTargetColor           playercolor        @ null                              -- *
---@field bj_isUnitGroupDeadResult          boolean            @ true                              -- *
---@field bj_isUnitGroupEmptyResult         boolean            @ true                              -- *
---@field bj_isUnitGroupInRectResult        boolean            @ true                              -- *
---@field bj_isUnitGroupInRectRect          rect               @ null                              -- *
---@field bj_changeLevelShowScores          boolean            @ false                             -- *
---@field bj_changeLevelMapName             string             @ null                              -- *
---@field bj_suspendDecayFleshGroup         group              @ CreateGroup()                     -- *
---@field bj_suspendDecayBoneGroup          group              @ CreateGroup()                     -- *
---@field bj_delayedSuspendDecayTimer       timer              @ CreateTimer()                     -- *
---@field bj_delayedSuspendDecayTrig        trigger            @ null                              -- *
---@field bj_livingPlayerUnitsTypeId        integer            @ 0                                 -- *
---@field bj_lastDyingWidget                widget             @ null                              -- *
---@field bj_randDistCount                  integer            @ 0                                 -- *
---@field bj_lastCreatedUnit                unit               @ null                              -- *
---@field bj_lastCreatedItem                item               @ null                              -- *
---@field bj_lastRemovedItem                item               @ null                              -- *
---@field bj_lastHauntedGoldMine            unit               @ null                              -- *
---@field bj_lastCreatedDestructable        destructable       @ null                              -- *
---@field bj_lastCreatedGroup               group              @ CreateGroup()                     -- *
---@field bj_lastCreatedFogModifier         fogmodifier        @ null                              -- *
---@field bj_lastCreatedEffect              effect             @ null                              -- *
---@field bj_lastCreatedWeatherEffect       weathereffect      @ null                              -- *
---@field bj_lastCreatedTerrainDeformation  terraindeformation @ null                              -- *
---@field bj_lastCreatedQuest               quest              @ null                              -- *
---@field bj_lastCreatedQuestItem           questitem          @ null                              -- *
---@field bj_lastCreatedDefeatCondition     defeatcondition    @ null                              -- *
---@field bj_lastStartedTimer               timer              @ CreateTimer()                     -- *
---@field bj_lastCreatedTimerDialog         timerdialog        @ null                              -- *
---@field bj_lastCreatedLeaderboard         leaderboard        @ null                              -- *
---@field bj_lastCreatedMultiboard          multiboard         @ null                              -- *
---@field bj_lastPlayedSound                sound              @ null                              -- *
---@field bj_lastPlayedMusic                string             @ ""                                -- *
---@field bj_lastTransmissionDuration       real               @ 0                                 -- *
---@field bj_lastCreatedGameCache           gamecache          @ null                              -- *
---@field bj_lastCreatedHashtable           hashtable          @ null                              -- *
---@field bj_lastLoadedUnit                 unit               @ null                              -- *
---@field bj_lastCreatedButton              button             @ null                              -- *
---@field bj_lastReplacedUnit               unit               @ null                              -- *
---@field bj_lastCreatedTextTag             texttag            @ null                              -- *
---@field bj_lastCreatedLightning           lightning          @ null                              -- *
---@field bj_lastCreatedImage               image              @ null                              -- *
---@field bj_lastCreatedUbersplat           ubersplat          @ null                              -- *
---@field filterIssueHauntOrderAtLocBJ      boolexpr           @ null                              -- *
---@field filterEnumDestructablesInCircleBJ boolexpr           @ null                              -- *
---@field filterGetUnitsInRectOfPlayer      boolexpr           @ null                              -- *
---@field filterGetUnitsOfTypeIdAll         boolexpr           @ null                              -- *
---@field filterGetUnitsOfPlayerAndTypeId   boolexpr           @ null                              -- *
---@field filterMeleeTrainedUnitIsHeroBJ    boolexpr           @ null                              -- *
---@field filterLivingPlayerUnitsOfTypeId   boolexpr           @ null                              -- *
---@field bj_wantDestroyGroup               boolean            @ false                             -- *
---@field bj_FORCE_PLAYER                   force[]            @ null                              -- *
---@field bj_slotControlUsed                boolean[]          @ null                              -- *
---@field bj_slotControl                    mapcontrol[]       @ null                              -- *
---@field bj_stockAllowedPermanent          boolean[]          @ null                              -- *
---@field bj_stockAllowedCharged            boolean[]          @ null                              -- *
---@field bj_stockAllowedArtifact           boolean[]          @ null                              -- *
---@field bj_meleeDefeated                  boolean[]          @ null                              -- *
---@field bj_meleeVictoried                 boolean[]          @ null                              -- *
---@field bj_ghoul                          unit[]             @ null                              -- *
---@field bj_crippledTimer                  timer[]            @ null                              -- *
---@field bj_crippledTimerWindows           timerdialog[]      @ null                              -- *
---@field bj_playerIsCrippled               boolean[]          @ null                              -- *
---@field bj_playerIsExposed                boolean[]          @ null                              -- *
---@field bj_meleeTwinkedHeroes             integer[]          @ null                              -- *
---@field bj_queuedExecTriggers             trigger[]          @ null                              -- *
---@field bj_queuedExecUseConds             boolean[]          @ null                              -- *
---@field bj_randDistID                     integer[]          @ null                              -- *
---@field bj_randDistChance                 integer[]          @ null                              -- *
local code = {}

---
---@param msg string -- *
function code.BJDebugMsg(msg) end

---
---@param a real -- *
---@param b real -- *
---@return real
function code.RMinBJ(a, b) end

---
---@param a real -- *
---@param b real -- *
---@return real
function code.RMaxBJ(a, b) end

---
---@param a real -- *
---@return real
function code.RAbsBJ(a) end

---
---@param a real -- *
---@return real
function code.RSignBJ(a) end

---
---@param a integer -- *
---@param b integer -- *
---@return integer
function code.IMinBJ(a, b) end

---
---@param a integer -- *
---@param b integer -- *
---@return integer
function code.IMaxBJ(a, b) end

---
---@param a integer -- *
---@return integer
function code.IAbsBJ(a) end

---
---@param a integer -- *
---@return integer
function code.ISignBJ(a) end

---
---@param degrees real -- *
---@return real
function code.SinBJ(degrees) end

---
---@param degrees real -- *
---@return real
function code.CosBJ(degrees) end

---
---@param degrees real -- *
---@return real
function code.TanBJ(degrees) end

---
---@param degrees real -- *
---@return real
function code.AsinBJ(degrees) end

---
---@param degrees real -- *
---@return real
function code.AcosBJ(degrees) end

---
---@param degrees real -- *
---@return real
function code.AtanBJ(degrees) end

---
---@param y real -- *
---@param x real -- *
---@return real
function code.Atan2BJ(y, x) end

---
---@param locA location -- *
---@param locB location -- *
---@return real
function code.AngleBetweenPoints(locA, locB) end

---
---@param locA location -- *
---@param locB location -- *
---@return real
function code.DistanceBetweenPoints(locA, locB) end

---
---@param source location -- *
---@param dist   real     -- *
---@param angle  real     -- *
---@return location
function code.PolarProjectionBJ(source, dist, angle) end

---
---@return real
function code.GetRandomDirectionDeg() end

---
---@return real
function code.GetRandomPercentageBJ() end

---
---@param whichRect rect -- *
---@return location
function code.GetRandomLocInRect(whichRect) end

---
---@param dividend integer -- *
---@param divisor  integer -- *
---@return integer
function code.ModuloInteger(dividend, divisor) end

---
---@param dividend real -- *
---@param divisor  real -- *
---@return real
function code.ModuloReal(dividend, divisor) end

---
---@param loc location -- *
---@param dx  real     -- *
---@param dy  real     -- *
---@return location
function code.OffsetLocation(loc, dx, dy) end

---
---@param r  rect -- *
---@param dx real -- *
---@param dy real -- *
---@return rect
function code.OffsetRectBJ(r, dx, dy) end

---
---@param center location -- *
---@param width  real     -- *
---@param height real     -- *
---@return rect
function code.RectFromCenterSizeBJ(center, width, height) end

---
---@param r rect -- *
---@param x real -- *
---@param y real -- *
---@return boolean
function code.RectContainsCoords(r, x, y) end

---
---@param r   rect     -- *
---@param loc location -- *
---@return boolean
function code.RectContainsLoc(r, loc) end

---
---@param r         rect -- *
---@param whichUnit unit -- *
---@return boolean
function code.RectContainsUnit(r, whichUnit) end

---
---@param whichItem item -- *
---@param r         rect -- *
---@return boolean
function code.RectContainsItem(whichItem, r) end

---
---@param trig trigger -- *
function code.ConditionalTriggerExecute(trig) end

---
---@param trig            trigger -- *
---@param checkConditions boolean -- *
---@return boolean
function code.TriggerExecuteBJ(trig, checkConditions) end

---
---@param trig            trigger -- *
---@param checkConditions boolean -- *
---@return boolean
function code.PostTriggerExecuteBJ(trig, checkConditions) end

---
function code.QueuedTriggerCheck() end

---
---@param trig trigger -- *
---@return integer
function code.QueuedTriggerGetIndex(trig) end

---
---@param trigIndex integer -- *
---@return boolean
function code.QueuedTriggerRemoveByIndex(trigIndex) end

---
---@return boolean
function code.QueuedTriggerAttemptExec() end

---
---@param trig            trigger -- *
---@param checkConditions boolean -- *
---@return boolean
function code.QueuedTriggerAddBJ(trig, checkConditions) end

---
---@param trig trigger -- *
function code.QueuedTriggerRemoveBJ(trig) end

---
function code.QueuedTriggerDoneBJ() end

---
function code.QueuedTriggerClearBJ() end

---
function code.QueuedTriggerClearInactiveBJ() end

---
---@return integer
function code.QueuedTriggerCountBJ() end

---
---@return boolean
function code.IsTriggerQueueEmptyBJ() end

---
---@param trig trigger -- *
---@return boolean
function code.IsTriggerQueuedBJ(trig) end

---
---@return integer
function code.GetForLoopIndexA() end

---
---@param newIndex integer -- *
function code.SetForLoopIndexA(newIndex) end

---
---@return integer
function code.GetForLoopIndexB() end

---
---@param newIndex integer -- *
function code.SetForLoopIndexB(newIndex) end

---
---@param duration real -- *
function code.PolledWait(duration) end

---
---@param flag   boolean -- *
---@param valueA integer -- *
---@param valueB integer -- *
---@return integer
function code.IntegerTertiaryOp(flag, valueA, valueB) end

---
function code.DoNothing() end

---
---@param commentString string -- *
function code.CommentString(commentString) end

---
---@param theString string -- *
---@return string
function code.StringIdentity(theString) end

---
---@param valueA boolean -- *
---@param valueB boolean -- *
---@return boolean
function code.GetBooleanAnd(valueA, valueB) end

---
---@param valueA boolean -- *
---@param valueB boolean -- *
---@return boolean
function code.GetBooleanOr(valueA, valueB) end

---
---@param percentage real    -- *
---@param max        integer -- *
---@return integer
function code.PercentToInt(percentage, max) end

---
---@param percentage real -- *
---@return integer
function code.PercentTo255(percentage) end

---
---@return real
function code.GetTimeOfDay() end

---
---@param whatTime real -- *
function code.SetTimeOfDay(whatTime) end

---
---@param scalePercent real -- *
function code.SetTimeOfDayScalePercentBJ(scalePercent) end

---
---@return real
function code.GetTimeOfDayScalePercentBJ() end

---
---@param soundName string -- *
function code.PlaySound(soundName) end

---
---@param A location -- *
---@param B location -- *
---@return boolean
function code.CompareLocationsBJ(A, B) end

---
---@param A rect -- *
---@param B rect -- *
---@return boolean
function code.CompareRectsBJ(A, B) end

---
---@param center location -- *
---@param radius real     -- *
---@return rect
function code.GetRectFromCircleBJ(center, radius) end

---
---@return camerasetup
function code.GetCurrentCameraSetup() end

---
---@param doPan       boolean     -- *
---@param whichSetup  camerasetup -- *
---@param whichPlayer player      -- *
---@param duration    real        -- *
function code.CameraSetupApplyForPlayer(doPan, whichSetup, whichPlayer, duration) end

---
---@param whichField camerafield -- *
---@param whichSetup camerasetup -- *
---@return real
function code.CameraSetupGetFieldSwap(whichField, whichSetup) end

---
---@param whichPlayer player      -- *
---@param whichField  camerafield -- *
---@param value       real        -- *
---@param duration    real        -- *
function code.SetCameraFieldForPlayer(whichPlayer, whichField, value, duration) end

---
---@param whichPlayer        player  -- *
---@param whichUnit          unit    -- *
---@param xoffset            real    -- *
---@param yoffset            real    -- *
---@param inheritOrientation boolean -- *
function code.SetCameraTargetControllerNoZForPlayer(whichPlayer, whichUnit, xoffset, yoffset, inheritOrientation) end

---
---@param whichPlayer player -- *
---@param x           real   -- *
---@param y           real   -- *
function code.SetCameraPositionForPlayer(whichPlayer, x, y) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
function code.SetCameraPositionLocForPlayer(whichPlayer, loc) end

---
---@param degrees     real     -- *
---@param loc         location -- *
---@param whichPlayer player   -- *
---@param duration    real     -- *
function code.RotateCameraAroundLocBJ(degrees, loc, whichPlayer, duration) end

---
---@param whichPlayer player -- *
---@param x           real   -- *
---@param y           real   -- *
function code.PanCameraToForPlayer(whichPlayer, x, y) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
function code.PanCameraToLocForPlayer(whichPlayer, loc) end

---
---@param whichPlayer player -- *
---@param x           real   -- *
---@param y           real   -- *
---@param duration    real   -- *
function code.PanCameraToTimedForPlayer(whichPlayer, x, y, duration) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param duration    real     -- *
function code.PanCameraToTimedLocForPlayer(whichPlayer, loc, duration) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param zOffset     real     -- *
---@param duration    real     -- *
function code.PanCameraToTimedLocWithZForPlayer(whichPlayer, loc, zOffset, duration) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param duration    real     -- *
function code.SmartCameraPanBJ(whichPlayer, loc, duration) end

---
---@param whichPlayer     player -- *
---@param cameraModelFile string -- *
function code.SetCinematicCameraForPlayer(whichPlayer, cameraModelFile) end

---
---@param whichPlayer player -- *
---@param duration    real   -- *
function code.ResetToGameCameraForPlayer(whichPlayer, duration) end

---
---@param whichPlayer player -- *
---@param magnitude   real   -- *
---@param velocity    real   -- *
function code.CameraSetSourceNoiseForPlayer(whichPlayer, magnitude, velocity) end

---
---@param whichPlayer player -- *
---@param magnitude   real   -- *
---@param velocity    real   -- *
function code.CameraSetTargetNoiseForPlayer(whichPlayer, magnitude, velocity) end

---
---@param whichPlayer player -- *
---@param magnitude   real   -- *
function code.CameraSetEQNoiseForPlayer(whichPlayer, magnitude) end

---
---@param whichPlayer player -- *
function code.CameraClearNoiseForPlayer(whichPlayer) end

---
---@return rect
function code.GetCurrentCameraBoundsMapRectBJ() end

---
---@return rect
function code.GetCameraBoundsMapRect() end

---
---@return rect
function code.GetPlayableMapRect() end

---
---@return rect
function code.GetEntireMapRect() end

---
---@param r rect -- *
function code.SetCameraBoundsToRect(r) end

---
---@param whichPlayer player -- *
---@param r           rect   -- *
function code.SetCameraBoundsToRectForPlayerBJ(whichPlayer, r) end

---
---@param adjustMethod integer -- *
---@param dxWest       real    -- *
---@param dxEast       real    -- *
---@param dyNorth      real    -- *
---@param dySouth      real    -- *
function code.AdjustCameraBoundsBJ(adjustMethod, dxWest, dxEast, dyNorth, dySouth) end

---
---@param adjustMethod integer -- *
---@param whichPlayer  player  -- *
---@param dxWest       real    -- *
---@param dxEast       real    -- *
---@param dyNorth      real    -- *
---@param dySouth      real    -- *
function code.AdjustCameraBoundsForPlayerBJ(adjustMethod, whichPlayer, dxWest, dxEast, dyNorth, dySouth) end

---
---@param whichPlayer player -- *
---@param x           real   -- *
---@param y           real   -- *
function code.SetCameraQuickPositionForPlayer(whichPlayer, x, y) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
function code.SetCameraQuickPositionLocForPlayer(whichPlayer, loc) end

---
---@param loc location -- *
function code.SetCameraQuickPositionLoc(loc) end

---
---@param whichPlayer player -- *
function code.StopCameraForPlayerBJ(whichPlayer) end

---
---@param whichPlayer player -- *
---@param whichUnit   unit   -- *
---@param xoffset     real   -- *
---@param yoffset     real   -- *
function code.SetCameraOrientControllerForPlayerBJ(whichPlayer, whichUnit, xoffset, yoffset) end

---
---@param factor real -- *
function code.CameraSetSmoothingFactorBJ(factor) end

---
function code.CameraResetSmoothingFactorBJ() end

---
---@param toForce force  -- *
---@param message string -- *
function code.DisplayTextToForce(toForce, message) end

---
---@param toForce  force  -- *
---@param duration real   -- *
---@param message  string -- *
function code.DisplayTimedTextToForce(toForce, duration, message) end

---
---@param toForce force -- *
function code.ClearTextMessagesBJ(toForce) end

---
---@param source string  -- *
---@param start  integer -- *
---@param stop   integer -- *
---@return string
function code.SubStringBJ(source, start, stop) end

---
---@param h handle -- *
---@return integer
function code.GetHandleIdBJ(h) end

---
---@param s string -- *
---@return integer
function code.StringHashBJ(s) end

---
---@param trig    trigger -- *
---@param timeout real    -- *
---@return event
function code.TriggerRegisterTimerEventPeriodic(trig, timeout) end

---
---@param trig    trigger -- *
---@param timeout real    -- *
---@return event
function code.TriggerRegisterTimerEventSingle(trig, timeout) end

---
---@param trig trigger -- *
---@param t    timer   -- *
---@return event
function code.TriggerRegisterTimerExpireEventBJ(trig, t) end

---
---@param trig        trigger         -- *
---@param whichPlayer player          -- *
---@param whichEvent  playerunitevent -- *
---@return event
function code.TriggerRegisterPlayerUnitEventSimple(trig, whichPlayer, whichEvent) end

---
---@param trig       trigger         -- *
---@param whichEvent playerunitevent -- *
function code.TriggerRegisterAnyUnitEventBJ(trig, whichEvent) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@param selected    boolean -- *
---@return event
function code.TriggerRegisterPlayerSelectionEventBJ(trig, whichPlayer, selected) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@param keType      integer -- *
---@param keKey       integer -- *
---@return event
function code.TriggerRegisterPlayerKeyEventBJ(trig, whichPlayer, keType, keKey) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@return event
function code.TriggerRegisterPlayerEventVictory(trig, whichPlayer) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@return event
function code.TriggerRegisterPlayerEventDefeat(trig, whichPlayer) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@return event
function code.TriggerRegisterPlayerEventLeave(trig, whichPlayer) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@return event
function code.TriggerRegisterPlayerEventAllianceChanged(trig, whichPlayer) end

---
---@param trig        trigger -- *
---@param whichPlayer player  -- *
---@return event
function code.TriggerRegisterPlayerEventEndCinematic(trig, whichPlayer) end

---
---@param trig     trigger -- *
---@param opcode   limitop -- *
---@param limitval real    -- *
---@return event
function code.TriggerRegisterGameStateEventTimeOfDay(trig, opcode, limitval) end

---
---@param trig        trigger -- *
---@param whichRegion region  -- *
---@return event
function code.TriggerRegisterEnterRegionSimple(trig, whichRegion) end

---
---@param trig        trigger -- *
---@param whichRegion region  -- *
---@return event
function code.TriggerRegisterLeaveRegionSimple(trig, whichRegion) end

---
---@param trig trigger -- *
---@param r    rect    -- *
---@return event
function code.TriggerRegisterEnterRectSimple(trig, r) end

---
---@param trig trigger -- *
---@param r    rect    -- *
---@return event
function code.TriggerRegisterLeaveRectSimple(trig, r) end

---
---@param trig      trigger  -- *
---@param whichUnit unit     -- *
---@param condition boolexpr -- *
---@param range     real     -- *
---@return event
function code.TriggerRegisterDistanceBetweenUnits(trig, whichUnit, condition, range) end

---
---@param trig      trigger -- *
---@param range     real    -- *
---@param whichUnit unit    -- *
---@return event
function code.TriggerRegisterUnitInRangeSimple(trig, range, whichUnit) end

---
---@param trig      trigger -- *
---@param whichUnit unit    -- *
---@param opcode    limitop -- *
---@param limitval  real    -- *
---@return event
function code.TriggerRegisterUnitLifeEvent(trig, whichUnit, opcode, limitval) end

---
---@param trig      trigger -- *
---@param whichUnit unit    -- *
---@param opcode    limitop -- *
---@param limitval  real    -- *
---@return event
function code.TriggerRegisterUnitManaEvent(trig, whichUnit, opcode, limitval) end

---
---@param trig        trigger -- *
---@param whichDialog dialog  -- *
---@return event
function code.TriggerRegisterDialogEventBJ(trig, whichDialog) end

---
---@param trig trigger -- *
---@return event
function code.TriggerRegisterShowSkillEventBJ(trig) end

---
---@param trig trigger -- *
---@return event
function code.TriggerRegisterBuildSubmenuEventBJ(trig) end

---
---@param trig trigger -- *
---@return event
function code.TriggerRegisterGameLoadedEventBJ(trig) end

---
---@param trig trigger -- *
---@return event
function code.TriggerRegisterGameSavedEventBJ(trig) end

---
function code.RegisterDestDeathInRegionEnum() end

---
---@param trig trigger -- *
---@param r    rect    -- *
function code.TriggerRegisterDestDeathInRegionEvent(trig, r) end

---
---@param where    rect    -- *
---@param effectID integer -- *
---@return weathereffect
function code.AddWeatherEffectSaveLast(where, effectID) end

---
---@return weathereffect
function code.GetLastCreatedWeatherEffect() end

---
---@param whichWeatherEffect weathereffect -- *
function code.RemoveWeatherEffectBJ(whichWeatherEffect) end

---
---@param duration  real     -- *
---@param permanent boolean  -- *
---@param where     location -- *
---@param radius    real     -- *
---@param depth     real     -- *
---@return terraindeformation
function code.TerrainDeformationCraterBJ(duration, permanent, where, radius, depth) end

---
---@param duration    real     -- *
---@param limitNeg    boolean  -- *
---@param where       location -- *
---@param startRadius real     -- *
---@param endRadius   real     -- *
---@param depth       real     -- *
---@param wavePeriod  real     -- *
---@param waveWidth   real     -- *
---@return terraindeformation
function code.TerrainDeformationRippleBJ(duration, limitNeg, where, startRadius, endRadius, depth, wavePeriod, waveWidth) end

---
---@param duration   real     -- *
---@param source     location -- *
---@param target     location -- *
---@param radius     real     -- *
---@param depth      real     -- *
---@param trailDelay real     -- *
---@return terraindeformation
function code.TerrainDeformationWaveBJ(duration, source, target, radius, depth, trailDelay) end

---
---@param duration       real     -- *
---@param where          location -- *
---@param radius         real     -- *
---@param minDelta       real     -- *
---@param maxDelta       real     -- *
---@param updateInterval real     -- *
---@return terraindeformation
function code.TerrainDeformationRandomBJ(duration, where, radius, minDelta, maxDelta, updateInterval) end

---
---@param deformation terraindeformation -- *
---@param duration    real               -- *
function code.TerrainDeformationStopBJ(deformation, duration) end

---
---@return terraindeformation
function code.GetLastCreatedTerrainDeformation() end

---
---@param codeName string   -- *
---@param where1   location -- *
---@param where2   location -- *
---@return lightning
function code.AddLightningLoc(codeName, where1, where2) end

---
---@param whichBolt lightning -- *
---@return boolean
function code.DestroyLightningBJ(whichBolt) end

---
---@param whichBolt lightning -- *
---@param where1    location  -- *
---@param where2    location  -- *
---@return boolean
function code.MoveLightningLoc(whichBolt, where1, where2) end

---
---@param whichBolt lightning -- *
---@return real
function code.GetLightningColorABJ(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function code.GetLightningColorRBJ(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function code.GetLightningColorGBJ(whichBolt) end

---
---@param whichBolt lightning -- *
---@return real
function code.GetLightningColorBBJ(whichBolt) end

---
---@param whichBolt lightning -- *
---@param r         real      -- *
---@param g         real      -- *
---@param b         real      -- *
---@param a         real      -- *
---@return boolean
function code.SetLightningColorBJ(whichBolt, r, g, b, a) end

---
---@return lightning
function code.GetLastCreatedLightningBJ() end

---
---@param abilcode integer    -- *
---@param t        effecttype -- *
---@param index    integer    -- *
---@return string
function code.GetAbilityEffectBJ(abilcode, t, index) end

---
---@param abilcode integer   -- *
---@param t        soundtype -- *
---@return string
function code.GetAbilitySoundBJ(abilcode, t) end

---
---@param where location -- *
---@return integer
function code.GetTerrainCliffLevelBJ(where) end

---
---@param where location -- *
---@return integer
function code.GetTerrainTypeBJ(where) end

---
---@param where location -- *
---@return integer
function code.GetTerrainVarianceBJ(where) end

---
---@param where       location -- *
---@param terrainType integer  -- *
---@param variation   integer  -- *
---@param area        integer  -- *
---@param shape       integer  -- *
function code.SetTerrainTypeBJ(where, terrainType, variation, area, shape) end

---
---@param where location    -- *
---@param t     pathingtype -- *
---@return boolean
function code.IsTerrainPathableBJ(where, t) end

---
---@param where location    -- *
---@param t     pathingtype -- *
---@param flag  boolean     -- *
function code.SetTerrainPathableBJ(where, t, flag) end

---
---@param red          real -- *
---@param green        real -- *
---@param blue         real -- *
---@param transparency real -- *
function code.SetWaterBaseColorBJ(red, green, blue, transparency) end

---
---@param whichPlayer   player   -- *
---@param whichFogState fogstate -- *
---@param r             rect     -- *
---@param afterUnits    boolean  -- *
---@return fogmodifier
function code.CreateFogModifierRectSimple(whichPlayer, whichFogState, r, afterUnits) end

---
---@param whichPlayer   player   -- *
---@param whichFogState fogstate -- *
---@param center        location -- *
---@param radius        real     -- *
---@param afterUnits    boolean  -- *
---@return fogmodifier
function code.CreateFogModifierRadiusLocSimple(whichPlayer, whichFogState, center, radius, afterUnits) end

---
---@param enabled       boolean  -- *
---@param whichPlayer   player   -- *
---@param whichFogState fogstate -- *
---@param r             rect     -- *
---@return fogmodifier
function code.CreateFogModifierRectBJ(enabled, whichPlayer, whichFogState, r) end

---
---@param enabled       boolean  -- *
---@param whichPlayer   player   -- *
---@param whichFogState fogstate -- *
---@param center        location -- *
---@param radius        real     -- *
---@return fogmodifier
function code.CreateFogModifierRadiusLocBJ(enabled, whichPlayer, whichFogState, center, radius) end

---
---@return fogmodifier
function code.GetLastCreatedFogModifier() end

---
function code.FogEnableOn() end

---
function code.FogEnableOff() end

---
function code.FogMaskEnableOn() end

---
function code.FogMaskEnableOff() end

---
---@param flag boolean -- *
function code.UseTimeOfDayBJ(flag) end

---
---@param style   integer -- *
---@param zstart  real    -- *
---@param zend    real    -- *
---@param density real    -- *
---@param red     real    -- *
---@param green   real    -- *
---@param blue    real    -- *
function code.SetTerrainFogExBJ(style, zstart, zend, density, red, green, blue) end

---
function code.ResetTerrainFogBJ() end

---
---@param animName string   -- *
---@param doodadID integer  -- *
---@param radius   real     -- *
---@param center   location -- *
function code.SetDoodadAnimationBJ(animName, doodadID, radius, center) end

---
---@param animName string  -- *
---@param doodadID integer -- *
---@param r        rect    -- *
function code.SetDoodadAnimationRectBJ(animName, doodadID, r) end

---
---@param add            boolean -- *
---@param animProperties string  -- *
---@param whichUnit      unit    -- *
function code.AddUnitAnimationPropertiesBJ(add, animProperties, whichUnit) end

---
---@param file      string   -- *
---@param size      real     -- *
---@param where     location -- *
---@param zOffset   real     -- *
---@param imageType integer  -- *
---@return image
function code.CreateImageBJ(file, size, where, zOffset, imageType) end

---
---@param flag       boolean -- *
---@param whichImage image   -- *
function code.ShowImageBJ(flag, whichImage) end

---
---@param whichImage image    -- *
---@param where      location -- *
---@param zOffset    real     -- *
function code.SetImagePositionBJ(whichImage, where, zOffset) end

---
---@param whichImage image -- *
---@param red        real  -- *
---@param green      real  -- *
---@param blue       real  -- *
---@param alpha      real  -- *
function code.SetImageColorBJ(whichImage, red, green, blue, alpha) end

---
---@return image
function code.GetLastCreatedImage() end

---
---@param where       location -- *
---@param name        string   -- *
---@param red         real     -- *
---@param green       real     -- *
---@param blue        real     -- *
---@param alpha       real     -- *
---@param forcePaused boolean  -- *
---@param noBirthTime boolean  -- *
---@return ubersplat
function code.CreateUbersplatBJ(where, name, red, green, blue, alpha, forcePaused, noBirthTime) end

---
---@param flag       boolean   -- *
---@param whichSplat ubersplat -- *
function code.ShowUbersplatBJ(flag, whichSplat) end

---
---@return ubersplat
function code.GetLastCreatedUbersplat() end

---
---@param soundHandle sound -- *
function code.PlaySoundBJ(soundHandle) end

---
---@param soundHandle sound   -- *
---@param fadeOut     boolean -- *
function code.StopSoundBJ(soundHandle, fadeOut) end

---
---@param soundHandle   sound -- *
---@param volumePercent real  -- *
function code.SetSoundVolumeBJ(soundHandle, volumePercent) end

---
---@param newOffset   real  -- *
---@param soundHandle sound -- *
function code.SetSoundOffsetBJ(newOffset, soundHandle) end

---
---@param soundHandle sound -- *
---@param cutoff      real  -- *
function code.SetSoundDistanceCutoffBJ(soundHandle, cutoff) end

---
---@param soundHandle sound -- *
---@param pitch       real  -- *
function code.SetSoundPitchBJ(soundHandle, pitch) end

---
---@param soundHandle sound    -- *
---@param loc         location -- *
---@param z           real     -- *
function code.SetSoundPositionLocBJ(soundHandle, loc, z) end

---
---@param soundHandle sound -- *
---@param whichUnit   unit  -- *
function code.AttachSoundToUnitBJ(soundHandle, whichUnit) end

---
---@param soundHandle          sound -- *
---@param inside               real  -- *
---@param outside              real  -- *
---@param outsideVolumePercent real  -- *
function code.SetSoundConeAnglesBJ(soundHandle, inside, outside, outsideVolumePercent) end

---
---@param soundHandle sound -- *
function code.KillSoundWhenDoneBJ(soundHandle) end

---
---@param soundHandle   sound    -- *
---@param volumePercent real     -- *
---@param loc           location -- *
---@param z             real     -- *
function code.PlaySoundAtPointBJ(soundHandle, volumePercent, loc, z) end

---
---@param soundHandle   sound -- *
---@param volumePercent real  -- *
---@param whichUnit     unit  -- *
function code.PlaySoundOnUnitBJ(soundHandle, volumePercent, whichUnit) end

---
---@param soundHandle    sound -- *
---@param volumePercent  real  -- *
---@param startingOffset real  -- *
function code.PlaySoundFromOffsetBJ(soundHandle, volumePercent, startingOffset) end

---
---@param musicFileName string -- *
function code.PlayMusicBJ(musicFileName) end

---
---@param musicFileName  string -- *
---@param startingOffset real   -- *
---@param fadeInTime     real   -- *
function code.PlayMusicExBJ(musicFileName, startingOffset, fadeInTime) end

---
---@param newOffset real -- *
function code.SetMusicOffsetBJ(newOffset) end

---
---@param musicName string -- *
function code.PlayThematicMusicBJ(musicName) end

---
---@param musicName      string -- *
---@param startingOffset real   -- *
function code.PlayThematicMusicExBJ(musicName, startingOffset) end

---
---@param newOffset real -- *
function code.SetThematicMusicOffsetBJ(newOffset) end

---
function code.EndThematicMusicBJ() end

---
---@param fadeOut boolean -- *
function code.StopMusicBJ(fadeOut) end

---
function code.ResumeMusicBJ() end

---
---@param volumePercent real -- *
function code.SetMusicVolumeBJ(volumePercent) end

---
---@param soundHandle sound -- *
---@return real
function code.GetSoundDurationBJ(soundHandle) end

---
---@param musicFileName string -- *
---@return real
function code.GetSoundFileDurationBJ(musicFileName) end

---
---@return sound
function code.GetLastPlayedSound() end

---
---@return string
function code.GetLastPlayedMusic() end

---
---@param vgroup  volumegroup -- *
---@param percent real        -- *
function code.VolumeGroupSetVolumeBJ(vgroup, percent) end

---
function code.SetCineModeVolumeGroupsImmediateBJ() end

---
function code.SetCineModeVolumeGroupsBJ() end

---
function code.SetSpeechVolumeGroupsImmediateBJ() end

---
function code.SetSpeechVolumeGroupsBJ() end

---
function code.VolumeGroupResetImmediateBJ() end

---
function code.VolumeGroupResetBJ() end

---
---@param soundHandle sound -- *
---@return boolean
function code.GetSoundIsPlayingBJ(soundHandle) end

---
---@param soundHandle sound -- *
---@param offset      real  -- *
function code.WaitForSoundBJ(soundHandle, offset) end

---
---@param musicName string  -- *
---@param index     integer -- *
function code.SetMapMusicIndexedBJ(musicName, index) end

---
---@param musicName string -- *
function code.SetMapMusicRandomBJ(musicName) end

---
function code.ClearMapMusicBJ() end

---
---@param add         boolean -- *
---@param soundHandle sound   -- *
---@param r           rect    -- *
function code.SetStackedSoundBJ(add, soundHandle, r) end

---
---@param whichPlayer player -- *
---@param soundHandle sound  -- *
function code.StartSoundForPlayerBJ(whichPlayer, soundHandle) end

---
---@param whichPlayer player      -- *
---@param vgroup      volumegroup -- *
---@param scale       real        -- *
function code.VolumeGroupSetVolumeForPlayerBJ(whichPlayer, vgroup, scale) end

---
---@param flag boolean -- *
function code.EnableDawnDusk(flag) end

---
---@return boolean
function code.IsDawnDuskEnabled() end

---
---@param inLabel string -- *
function code.SetAmbientDaySound(inLabel) end

---
---@param inLabel string -- *
function code.SetAmbientNightSound(inLabel) end

---
---@param where     location -- *
---@param modelName string   -- *
---@return effect
function code.AddSpecialEffectLocBJ(where, modelName) end

---
---@param attachPointName string -- *
---@param targetWidget    widget -- *
---@param modelName       string -- *
---@return effect
function code.AddSpecialEffectTargetUnitBJ(attachPointName, targetWidget, modelName) end

---
---@param attachPointName string -- *
---@param targetWidget    widget -- *
---@param modelName       string -- *
---@return effect
function code.AddSpecialEffectTargetDestructableBJ(attachPointName, targetWidget, modelName) end

---
---@param attachPointName string -- *
---@param targetWidget    widget -- *
---@param modelName       string -- *
---@return effect
function code.AddSpecialEffectTargetItemBJ(attachPointName, targetWidget, modelName) end

---
---@param whichEffect effect -- *
function code.DestroyEffectBJ(whichEffect) end

---
---@return effect
function code.GetLastCreatedEffectBJ() end

---
---@param whichItem item -- *
---@return location
function code.GetItemLoc(whichItem) end

---
---@param whichWidget widget -- *
---@return real
function code.GetItemLifeBJ(whichWidget) end

---
---@param whichWidget widget -- *
---@param life        real   -- *
function code.SetItemLifeBJ(whichWidget, life) end

---
---@param xpToAdd      integer -- *
---@param whichHero    unit    -- *
---@param showEyeCandy boolean -- *
function code.AddHeroXPSwapped(xpToAdd, whichHero, showEyeCandy) end

---
---@param whichHero    unit    -- *
---@param newLevel     integer -- *
---@param showEyeCandy boolean -- *
function code.SetHeroLevelBJ(whichHero, newLevel, showEyeCandy) end

---
---@param abilcode  integer -- *
---@param whichUnit unit    -- *
---@return integer
function code.DecUnitAbilityLevelSwapped(abilcode, whichUnit) end

---
---@param abilcode  integer -- *
---@param whichUnit unit    -- *
---@return integer
function code.IncUnitAbilityLevelSwapped(abilcode, whichUnit) end

---
---@param abilcode  integer -- *
---@param whichUnit unit    -- *
---@param level     integer -- *
---@return integer
function code.SetUnitAbilityLevelSwapped(abilcode, whichUnit, level) end

---
---@param abilcode  integer -- *
---@param whichUnit unit    -- *
---@return integer
function code.GetUnitAbilityLevelSwapped(abilcode, whichUnit) end

---
---@param whichUnit unit    -- *
---@param buffcode  integer -- *
---@return boolean
function code.UnitHasBuffBJ(whichUnit, buffcode) end

---
---@param buffcode  integer -- *
---@param whichUnit unit    -- *
---@return boolean
function code.UnitRemoveBuffBJ(buffcode, whichUnit) end

---
---@param whichItem item -- *
---@param whichHero unit -- *
---@return boolean
function code.UnitAddItemSwapped(whichItem, whichHero) end

---
---@param itemId    integer -- *
---@param whichHero unit    -- *
---@return item
function code.UnitAddItemByIdSwapped(itemId, whichHero) end

---
---@param whichItem item -- *
---@param whichHero unit -- *
function code.UnitRemoveItemSwapped(whichItem, whichHero) end

---
---@param itemSlot  integer -- *
---@param whichHero unit    -- *
---@return item
function code.UnitRemoveItemFromSlotSwapped(itemSlot, whichHero) end

---
---@param itemId integer  -- *
---@param loc    location -- *
---@return item
function code.CreateItemLoc(itemId, loc) end

---
---@return item
function code.GetLastCreatedItem() end

---
---@return item
function code.GetLastRemovedItem() end

---
---@param whichItem item     -- *
---@param loc       location -- *
function code.SetItemPositionLoc(whichItem, loc) end

---
---@return integer
function code.GetLearnedSkillBJ() end

---
---@param flag      boolean -- *
---@param whichHero unit    -- *
function code.SuspendHeroXPBJ(flag, whichHero) end

---
---@param whichPlayer     player -- *
---@param handicapPercent real   -- *
function code.SetPlayerHandicapXPBJ(whichPlayer, handicapPercent) end

---
---@param whichPlayer player -- *
---@return real
function code.GetPlayerHandicapXPBJ(whichPlayer) end

---
---@param whichPlayer     player -- *
---@param handicapPercent real   -- *
function code.SetPlayerHandicapBJ(whichPlayer, handicapPercent) end

---
---@param whichPlayer player -- *
---@return real
function code.GetPlayerHandicapBJ(whichPlayer) end

---
---@param whichStat      integer -- *
---@param whichHero      unit    -- *
---@param includeBonuses boolean -- *
---@return integer
function code.GetHeroStatBJ(whichStat, whichHero, includeBonuses) end

---
---@param whichHero unit    -- *
---@param whichStat integer -- *
---@param value     integer -- *
function code.SetHeroStat(whichHero, whichStat, value) end

---
---@param whichStat    integer -- *
---@param whichHero    unit    -- *
---@param modifyMethod integer -- *
---@param value        integer -- *
function code.ModifyHeroStat(whichStat, whichHero, modifyMethod, value) end

---
---@param whichHero    unit    -- *
---@param modifyMethod integer -- *
---@param value        integer -- *
---@return boolean
function code.ModifyHeroSkillPoints(whichHero, modifyMethod, value) end

---
---@param whichUnit unit -- *
---@param whichItem item -- *
---@param x         real -- *
---@param y         real -- *
---@return boolean
function code.UnitDropItemPointBJ(whichUnit, whichItem, x, y) end

---
---@param whichUnit unit     -- *
---@param whichItem item     -- *
---@param loc       location -- *
---@return boolean
function code.UnitDropItemPointLoc(whichUnit, whichItem, loc) end

---
---@param whichUnit unit    -- *
---@param whichItem item    -- *
---@param slot      integer -- *
---@return boolean
function code.UnitDropItemSlotBJ(whichUnit, whichItem, slot) end

---
---@param whichUnit unit   -- *
---@param whichItem item   -- *
---@param target    widget -- *
---@return boolean
function code.UnitDropItemTargetBJ(whichUnit, whichItem, target) end

---
---@param whichUnit unit   -- *
---@param whichItem item   -- *
---@param target    widget -- *
---@return boolean
function code.UnitUseItemDestructable(whichUnit, whichItem, target) end

---
---@param whichUnit unit     -- *
---@param whichItem item     -- *
---@param loc       location -- *
---@return boolean
function code.UnitUseItemPointLoc(whichUnit, whichItem, loc) end

---
---@param whichUnit unit    -- *
---@param itemSlot  integer -- *
---@return item
function code.UnitItemInSlotBJ(whichUnit, itemSlot) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
---@return integer
function code.GetInventoryIndexOfItemTypeBJ(whichUnit, itemId) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
---@return item
function code.GetItemOfTypeFromUnitBJ(whichUnit, itemId) end

---
---@param whichUnit unit    -- *
---@param itemId    integer -- *
---@return boolean
function code.UnitHasItemOfTypeBJ(whichUnit, itemId) end

---
---@param whichUnit unit -- *
---@return integer
function code.UnitInventoryCount(whichUnit) end

---
---@param whichUnit unit -- *
---@return integer
function code.UnitInventorySizeBJ(whichUnit) end

---
---@param whichItem item    -- *
---@param flag      boolean -- *
function code.SetItemInvulnerableBJ(whichItem, flag) end

---
---@param whichItem item    -- *
---@param flag      boolean -- *
function code.SetItemDropOnDeathBJ(whichItem, flag) end

---
---@param whichItem item    -- *
---@param flag      boolean -- *
function code.SetItemDroppableBJ(whichItem, flag) end

---
---@param whichItem   item    -- *
---@param whichPlayer player  -- *
---@param changeColor boolean -- *
function code.SetItemPlayerBJ(whichItem, whichPlayer, changeColor) end

---
---@param show      boolean -- *
---@param whichItem item    -- *
function code.SetItemVisibleBJ(show, whichItem) end

---
---@param whichItem item -- *
---@return boolean
function code.IsItemHiddenBJ(whichItem) end

---
---@param level integer -- *
---@return integer
function code.ChooseRandomItemBJ(level) end

---
---@param level     integer  -- *
---@param whichType itemtype -- *
---@return integer
function code.ChooseRandomItemExBJ(level, whichType) end

---
---@return integer
function code.ChooseRandomNPBuildingBJ() end

---
---@param level integer -- *
---@return integer
function code.ChooseRandomCreepBJ(level) end

---
---@param r          rect -- *
---@param actionFunc code -- *
function code.EnumItemsInRectBJ(r, actionFunc) end

---
function code.RandomItemInRectBJEnum() end

---
---@param r      rect     -- *
---@param filter boolexpr -- *
---@return item
function code.RandomItemInRectBJ(r, filter) end

---
---@param r rect -- *
---@return item
function code.RandomItemInRectSimpleBJ(r) end

---
---@param whichItem item    -- *
---@param status    integer -- *
---@return boolean
function code.CheckItemStatus(whichItem, status) end

---
---@param itemId integer -- *
---@param status integer -- *
---@return boolean
function code.CheckItemcodeStatus(itemId, status) end

---
---@param unitId integer -- *
---@return integer
function code.UnitId2OrderIdBJ(unitId) end

---
---@param unitIdString string -- *
---@return integer
function code.String2UnitIdBJ(unitIdString) end

---
---@param unitId integer -- *
---@return string
function code.UnitId2StringBJ(unitId) end

---
---@param orderIdString string -- *
---@return integer
function code.String2OrderIdBJ(orderIdString) end

---
---@param orderId integer -- *
---@return string
function code.OrderId2StringBJ(orderId) end

---
---@return integer
function code.GetIssuedOrderIdBJ() end

---
---@return unit
function code.GetKillingUnitBJ() end

---
---@param id     player   -- *
---@param unitid integer  -- *
---@param loc    location -- *
---@param face   real     -- *
---@return unit
function code.CreateUnitAtLocSaveLast(id, unitid, loc, face) end

---
---@return unit
function code.GetLastCreatedUnit() end

---
---@param count       integer  -- *
---@param unitId      integer  -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param face        real     -- *
---@return group
function code.CreateNUnitsAtLoc(count, unitId, whichPlayer, loc, face) end

---
---@param count       integer  -- *
---@param unitId      integer  -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param lookAt      location -- *
---@return group
function code.CreateNUnitsAtLocFacingLocBJ(count, unitId, whichPlayer, loc, lookAt) end

---
function code.GetLastCreatedGroupEnum() end

---
---@return group
function code.GetLastCreatedGroup() end

---
---@param unitid      integer  -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@return unit
function code.CreateCorpseLocBJ(unitid, whichPlayer, loc) end

---
---@param suspend   boolean -- *
---@param whichUnit unit    -- *
function code.UnitSuspendDecayBJ(suspend, whichUnit) end

---
function code.DelayedSuspendDecayStopAnimEnum() end

---
function code.DelayedSuspendDecayBoneEnum() end

---
function code.DelayedSuspendDecayFleshEnum() end

---
function code.DelayedSuspendDecay() end

---
function code.DelayedSuspendDecayCreate() end

---
---@param style       integer  -- *
---@param unitid      integer  -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param facing      real     -- *
---@return unit
function code.CreatePermanentCorpseLocBJ(style, unitid, whichPlayer, loc, facing) end

---
---@param whichState unitstate -- *
---@param whichUnit  unit      -- *
---@return real
function code.GetUnitStateSwap(whichState, whichUnit) end

---
---@param whichUnit     unit      -- *
---@param whichState    unitstate -- *
---@param whichMaxState unitstate -- *
---@return real
function code.GetUnitStatePercent(whichUnit, whichState, whichMaxState) end

---
---@param whichUnit unit -- *
---@return real
function code.GetUnitLifePercent(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function code.GetUnitManaPercent(whichUnit) end

---
---@param whichUnit unit -- *
function code.SelectUnitSingle(whichUnit) end

---
function code.SelectGroupBJEnum() end

---
---@param g group -- *
function code.SelectGroupBJ(g) end

---
---@param whichUnit unit -- *
function code.SelectUnitAdd(whichUnit) end

---
---@param whichUnit unit -- *
function code.SelectUnitRemove(whichUnit) end

---
---@param whichPlayer player -- *
function code.ClearSelectionForPlayer(whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
function code.SelectUnitForPlayerSingle(whichUnit, whichPlayer) end

---
---@param g           group  -- *
---@param whichPlayer player -- *
function code.SelectGroupForPlayerBJ(g, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
function code.SelectUnitAddForPlayer(whichUnit, whichPlayer) end

---
---@param whichUnit   unit   -- *
---@param whichPlayer player -- *
function code.SelectUnitRemoveForPlayer(whichUnit, whichPlayer) end

---
---@param whichUnit unit -- *
---@param newValue  real -- *
function code.SetUnitLifeBJ(whichUnit, newValue) end

---
---@param whichUnit unit -- *
---@param newValue  real -- *
function code.SetUnitManaBJ(whichUnit, newValue) end

---
---@param whichUnit unit -- *
---@param percent   real -- *
function code.SetUnitLifePercentBJ(whichUnit, percent) end

---
---@param whichUnit unit -- *
---@param percent   real -- *
function code.SetUnitManaPercentBJ(whichUnit, percent) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitDeadBJ(whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitAliveBJ(whichUnit) end

---
function code.IsUnitGroupDeadBJEnum() end

---
---@param g group -- *
---@return boolean
function code.IsUnitGroupDeadBJ(g) end

---
function code.IsUnitGroupEmptyBJEnum() end

---
---@param g group -- *
---@return boolean
function code.IsUnitGroupEmptyBJ(g) end

---
function code.IsUnitGroupInRectBJEnum() end

---
---@param g group -- *
---@param r rect  -- *
---@return boolean
function code.IsUnitGroupInRectBJ(g, r) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitHiddenBJ(whichUnit) end

---
---@param whichUnit unit -- *
function code.ShowUnitHide(whichUnit) end

---
---@param whichUnit unit -- *
function code.ShowUnitShow(whichUnit) end

---
---@return boolean
function code.IssueHauntOrderAtLocBJFilter() end

---
---@param whichPeon unit     -- *
---@param loc       location -- *
---@return boolean
function code.IssueHauntOrderAtLocBJ(whichPeon, loc) end

---
---@param whichPeon unit     -- *
---@param unitId    integer  -- *
---@param loc       location -- *
---@return boolean
function code.IssueBuildOrderByIdLocBJ(whichPeon, unitId, loc) end

---
---@param whichUnit unit    -- *
---@param unitId    integer -- *
---@return boolean
function code.IssueTrainOrderByIdBJ(whichUnit, unitId) end

---
---@param g      group   -- *
---@param unitId integer -- *
---@return boolean
function code.GroupTrainOrderByIdBJ(g, unitId) end

---
---@param whichUnit unit    -- *
---@param techId    integer -- *
---@return boolean
function code.IssueUpgradeOrderByIdBJ(whichUnit, techId) end

---
---@return unit
function code.GetAttackedUnitBJ() end

---
---@param whichUnit unit -- *
---@param newHeight real -- *
---@param rate      real -- *
function code.SetUnitFlyHeightBJ(whichUnit, newHeight, rate) end

---
---@param whichUnit unit -- *
---@param turnSpeed real -- *
function code.SetUnitTurnSpeedBJ(whichUnit, turnSpeed) end

---
---@param whichUnit  unit -- *
---@param propWindow real -- *
function code.SetUnitPropWindowBJ(whichUnit, propWindow) end

---
---@param whichUnit unit -- *
---@return real
function code.GetUnitPropWindowBJ(whichUnit) end

---
---@param whichUnit unit -- *
---@return real
function code.GetUnitDefaultPropWindowBJ(whichUnit) end

---
---@param whichUnit unit -- *
---@param blendTime real -- *
function code.SetUnitBlendTimeBJ(whichUnit, blendTime) end

---
---@param whichUnit    unit -- *
---@param acquireRange real -- *
function code.SetUnitAcquireRangeBJ(whichUnit, acquireRange) end

---
---@param whichUnit unit    -- *
---@param canSleep  boolean -- *
function code.UnitSetCanSleepBJ(whichUnit, canSleep) end

---
---@param whichUnit unit -- *
---@return boolean
function code.UnitCanSleepBJ(whichUnit) end

---
---@param whichUnit unit -- *
function code.UnitWakeUpBJ(whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function code.UnitIsSleepingBJ(whichUnit) end

---
function code.WakePlayerUnitsEnum() end

---
---@param whichPlayer player -- *
function code.WakePlayerUnits(whichPlayer) end

---
---@param enable boolean -- *
function code.EnableCreepSleepBJ(enable) end

---
---@param whichUnit unit    -- *
---@param generate  boolean -- *
---@return boolean
function code.UnitGenerateAlarms(whichUnit, generate) end

---
---@param whichUnit unit -- *
---@return boolean
function code.DoesUnitGenerateAlarms(whichUnit) end

---
function code.PauseAllUnitsBJEnum() end

---
---@param pause boolean -- *
function code.PauseAllUnitsBJ(pause) end

---
---@param pause     boolean -- *
---@param whichUnit unit    -- *
function code.PauseUnitBJ(pause, whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitPausedBJ(whichUnit) end

---
---@param flag      boolean -- *
---@param whichUnit unit    -- *
function code.UnitPauseTimedLifeBJ(flag, whichUnit) end

---
---@param duration  real    -- *
---@param buffId    integer -- *
---@param whichUnit unit    -- *
function code.UnitApplyTimedLifeBJ(duration, buffId, whichUnit) end

---
---@param share       boolean -- *
---@param whichUnit   unit    -- *
---@param whichPlayer player  -- *
function code.UnitShareVisionBJ(share, whichUnit, whichPlayer) end

---
---@param buffType  integer -- *
---@param whichUnit unit    -- *
function code.UnitRemoveBuffsBJ(buffType, whichUnit) end

---
---@param polarity  integer -- *
---@param resist    integer -- *
---@param whichUnit unit    -- *
---@param bTLife    boolean -- *
---@param bAura     boolean -- *
function code.UnitRemoveBuffsExBJ(polarity, resist, whichUnit, bTLife, bAura) end

---
---@param polarity  integer -- *
---@param resist    integer -- *
---@param whichUnit unit    -- *
---@param bTLife    boolean -- *
---@param bAura     boolean -- *
---@return integer
function code.UnitCountBuffsExBJ(polarity, resist, whichUnit, bTLife, bAura) end

---
---@param abilityId integer -- *
---@param whichUnit unit    -- *
---@return boolean
function code.UnitRemoveAbilityBJ(abilityId, whichUnit) end

---
---@param abilityId integer -- *
---@param whichUnit unit    -- *
---@return boolean
function code.UnitAddAbilityBJ(abilityId, whichUnit) end

---
---@param whichType unittype -- *
---@param whichUnit unit     -- *
---@return boolean
function code.UnitRemoveTypeBJ(whichType, whichUnit) end

---
---@param whichType unittype -- *
---@param whichUnit unit     -- *
---@return boolean
function code.UnitAddTypeBJ(whichType, whichUnit) end

---
---@param permanent boolean -- *
---@param abilityId integer -- *
---@param whichUnit unit    -- *
---@return boolean
function code.UnitMakeAbilityPermanentBJ(permanent, abilityId, whichUnit) end

---
---@param whichUnit unit    -- *
---@param exploded  boolean -- *
function code.SetUnitExplodedBJ(whichUnit, exploded) end

---
---@param whichUnit unit -- *
function code.ExplodeUnitBJ(whichUnit) end

---
---@return unit
function code.GetTransportUnitBJ() end

---
---@return unit
function code.GetLoadedUnitBJ() end

---
---@param whichUnit      unit -- *
---@param whichTransport unit -- *
---@return boolean
function code.IsUnitInTransportBJ(whichUnit, whichTransport) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitLoadedBJ(whichUnit) end

---
---@param whichUnit unit -- *
---@return boolean
function code.IsUnitIllusionBJ(whichUnit) end

---
---@param whichUnit       unit    -- *
---@param newUnitId       integer -- *
---@param unitStateMethod integer -- *
---@return unit
function code.ReplaceUnitBJ(whichUnit, newUnitId, unitStateMethod) end

---
---@return unit
function code.GetLastReplacedUnitBJ() end

---
---@param whichUnit unit     -- *
---@param loc       location -- *
---@param facing    real     -- *
function code.SetUnitPositionLocFacingBJ(whichUnit, loc, facing) end

---
---@param whichUnit unit     -- *
---@param loc       location -- *
---@param lookAt    location -- *
function code.SetUnitPositionLocFacingLocBJ(whichUnit, loc, lookAt) end

---
---@param itemId       integer -- *
---@param whichUnit    unit    -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function code.AddItemToStockBJ(itemId, whichUnit, currentStock, stockMax) end

---
---@param unitId       integer -- *
---@param whichUnit    unit    -- *
---@param currentStock integer -- *
---@param stockMax     integer -- *
function code.AddUnitToStockBJ(unitId, whichUnit, currentStock, stockMax) end

---
---@param itemId    integer -- *
---@param whichUnit unit    -- *
function code.RemoveItemFromStockBJ(itemId, whichUnit) end

---
---@param unitId    integer -- *
---@param whichUnit unit    -- *
function code.RemoveUnitFromStockBJ(unitId, whichUnit) end

---
---@param enable    boolean -- *
---@param whichUnit unit    -- *
function code.SetUnitUseFoodBJ(enable, whichUnit) end

---
---@param whichUnit   unit       -- *
---@param delay       real       -- *
---@param radius      real       -- *
---@param loc         location   -- *
---@param amount      real       -- *
---@param whichAttack attacktype -- *
---@param whichDamage damagetype -- *
---@return boolean
function code.UnitDamagePointLoc(whichUnit, delay, radius, loc, amount, whichAttack, whichDamage) end

---
---@param whichUnit   unit       -- *
---@param target      unit       -- *
---@param amount      real       -- *
---@param whichAttack attacktype -- *
---@param whichDamage damagetype -- *
---@return boolean
function code.UnitDamageTargetBJ(whichUnit, target, amount, whichAttack, whichDamage) end

---
---@param objectid  integer  -- *
---@param loc       location -- *
---@param facing    real     -- *
---@param scale     real     -- *
---@param variation integer  -- *
---@return destructable
function code.CreateDestructableLoc(objectid, loc, facing, scale, variation) end

---
---@param objectid  integer  -- *
---@param loc       location -- *
---@param facing    real     -- *
---@param scale     real     -- *
---@param variation integer  -- *
---@return destructable
function code.CreateDeadDestructableLocBJ(objectid, loc, facing, scale, variation) end

---
---@return destructable
function code.GetLastCreatedDestructable() end

---
---@param flag boolean      -- *
---@param d    destructable -- *
function code.ShowDestructableBJ(flag, d) end

---
---@param d    destructable -- *
---@param flag boolean      -- *
function code.SetDestructableInvulnerableBJ(d, flag) end

---
---@param d destructable -- *
---@return boolean
function code.IsDestructableInvulnerableBJ(d) end

---
---@param whichDestructable destructable -- *
---@return location
function code.GetDestructableLoc(whichDestructable) end

---
---@param r          rect -- *
---@param actionFunc code -- *
function code.EnumDestructablesInRectAll(r, actionFunc) end

---
---@return boolean
function code.EnumDestructablesInCircleBJFilter() end

---
---@param d destructable -- *
---@return boolean
function code.IsDestructableDeadBJ(d) end

---
---@param d destructable -- *
---@return boolean
function code.IsDestructableAliveBJ(d) end

---
function code.RandomDestructableInRectBJEnum() end

---
---@param r      rect     -- *
---@param filter boolexpr -- *
---@return destructable
function code.RandomDestructableInRectBJ(r, filter) end

---
---@param r rect -- *
---@return destructable
function code.RandomDestructableInRectSimpleBJ(r) end

---
---@param radius     real     -- *
---@param loc        location -- *
---@param actionFunc code     -- *
function code.EnumDestructablesInCircleBJ(radius, loc, actionFunc) end

---
---@param d       destructable -- *
---@param percent real         -- *
function code.SetDestructableLifePercentBJ(d, percent) end

---
---@param d   destructable -- *
---@param max real         -- *
function code.SetDestructableMaxLifeBJ(d, max) end

---
---@param gateOperation integer      -- *
---@param d             destructable -- *
function code.ModifyGateBJ(gateOperation, d) end

---
---@param d destructable -- *
---@return integer
function code.GetElevatorHeight(d) end

---
---@param d         destructable -- *
---@param newHeight integer      -- *
function code.ChangeElevatorHeight(d, newHeight) end

---
function code.NudgeUnitsInRectEnum() end

---
function code.NudgeItemsInRectEnum() end

---
---@param nudgeArea rect -- *
function code.NudgeObjectsInRect(nudgeArea) end

---
function code.NearbyElevatorExistsEnum() end

---
---@param x real -- *
---@param y real -- *
---@return boolean
function code.NearbyElevatorExists(x, y) end

---
function code.FindElevatorWallBlockerEnum() end

---
---@param x      real    -- *
---@param y      real    -- *
---@param facing real    -- *
---@param open   boolean -- *
function code.ChangeElevatorWallBlocker(x, y, facing, open) end

---
---@param open  boolean      -- *
---@param walls integer      -- *
---@param d     destructable -- *
function code.ChangeElevatorWalls(open, walls, d) end

---
---@param activate boolean -- *
---@param waygate  unit    -- *
function code.WaygateActivateBJ(activate, waygate) end

---
---@param waygate unit -- *
---@return boolean
function code.WaygateIsActiveBJ(waygate) end

---
---@param waygate unit     -- *
---@param loc     location -- *
function code.WaygateSetDestinationLocBJ(waygate, loc) end

---
---@param waygate unit -- *
---@return location
function code.WaygateGetDestinationLocBJ(waygate) end

---
---@param flag      boolean -- *
---@param whichUnit unit    -- *
function code.UnitSetUsesAltIconBJ(flag, whichUnit) end

---
---@param whichPlayer player -- *
---@param key         string -- *
function code.ForceUIKeyBJ(whichPlayer, key) end

---
---@param whichPlayer player -- *
function code.ForceUICancelBJ(whichPlayer) end

---
---@param whichGroup group -- *
---@param callback   code  -- *
function code.ForGroupBJ(whichGroup, callback) end

---
---@param whichUnit  unit  -- *
---@param whichGroup group -- *
function code.GroupAddUnitSimple(whichUnit, whichGroup) end

---
---@param whichUnit  unit  -- *
---@param whichGroup group -- *
function code.GroupRemoveUnitSimple(whichUnit, whichGroup) end

---
function code.GroupAddGroupEnum() end

---
---@param sourceGroup group -- *
---@param destGroup   group -- *
function code.GroupAddGroup(sourceGroup, destGroup) end

---
function code.GroupRemoveGroupEnum() end

---
---@param sourceGroup group -- *
---@param destGroup   group -- *
function code.GroupRemoveGroup(sourceGroup, destGroup) end

---
---@param whichPlayer player -- *
---@param whichForce  force  -- *
function code.ForceAddPlayerSimple(whichPlayer, whichForce) end

---
---@param whichPlayer player -- *
---@param whichForce  force  -- *
function code.ForceRemovePlayerSimple(whichPlayer, whichForce) end

---
function code.GroupPickRandomUnitEnum() end

---
---@param whichGroup group -- *
---@return unit
function code.GroupPickRandomUnit(whichGroup) end

---
function code.ForcePickRandomPlayerEnum() end

---
---@param whichForce force -- *
---@return player
function code.ForcePickRandomPlayer(whichForce) end

---
---@param whichPlayer player   -- *
---@param enumFilter  boolexpr -- *
---@param enumAction  code     -- *
function code.EnumUnitsSelected(whichPlayer, enumFilter, enumAction) end

---
---@param r      rect     -- *
---@param filter boolexpr -- *
---@return group
function code.GetUnitsInRectMatching(r, filter) end

---
---@param r rect -- *
---@return group
function code.GetUnitsInRectAll(r) end

---
---@return boolean
function code.GetUnitsInRectOfPlayerFilter() end

---
---@param r           rect   -- *
---@param whichPlayer player -- *
---@return group
function code.GetUnitsInRectOfPlayer(r, whichPlayer) end

---
---@param radius        real     -- *
---@param whichLocation location -- *
---@param filter        boolexpr -- *
---@return group
function code.GetUnitsInRangeOfLocMatching(radius, whichLocation, filter) end

---
---@param radius        real     -- *
---@param whichLocation location -- *
---@return group
function code.GetUnitsInRangeOfLocAll(radius, whichLocation) end

---
---@return boolean
function code.GetUnitsOfTypeIdAllFilter() end

---
---@param unitid integer -- *
---@return group
function code.GetUnitsOfTypeIdAll(unitid) end

---
---@param whichPlayer player   -- *
---@param filter      boolexpr -- *
---@return group
function code.GetUnitsOfPlayerMatching(whichPlayer, filter) end

---
---@param whichPlayer player -- *
---@return group
function code.GetUnitsOfPlayerAll(whichPlayer) end

---
---@return boolean
function code.GetUnitsOfPlayerAndTypeIdFilter() end

---
---@param whichPlayer player  -- *
---@param unitid      integer -- *
---@return group
function code.GetUnitsOfPlayerAndTypeId(whichPlayer, unitid) end

---
---@param whichPlayer player -- *
---@return group
function code.GetUnitsSelectedAll(whichPlayer) end

---
---@param whichPlayer player -- *
---@return force
function code.GetForceOfPlayer(whichPlayer) end

---
---@return force
function code.GetPlayersAll() end

---
---@param whichControl mapcontrol -- *
---@return force
function code.GetPlayersByMapControl(whichControl) end

---
---@param whichPlayer player -- *
---@return force
function code.GetPlayersAllies(whichPlayer) end

---
---@param whichPlayer player -- *
---@return force
function code.GetPlayersEnemies(whichPlayer) end

---
---@param filter boolexpr -- *
---@return force
function code.GetPlayersMatching(filter) end

---
function code.CountUnitsInGroupEnum() end

---
---@param g group -- *
---@return integer
function code.CountUnitsInGroup(g) end

---
function code.CountPlayersInForceEnum() end

---
---@param f force -- *
---@return integer
function code.CountPlayersInForceBJ(f) end

---
function code.GetRandomSubGroupEnum() end

---
---@param count       integer -- *
---@param sourceGroup group   -- *
---@return group
function code.GetRandomSubGroup(count, sourceGroup) end

---
---@return boolean
function code.LivingPlayerUnitsOfTypeIdFilter() end

---
---@param unitId      integer -- *
---@param whichPlayer player  -- *
---@return integer
function code.CountLivingPlayerUnitsOfTypeId(unitId, whichPlayer) end

---
---@param whichUnit unit -- *
function code.ResetUnitAnimation(whichUnit) end

---
---@param whichUnit    unit -- *
---@param percentScale real -- *
function code.SetUnitTimeScalePercent(whichUnit, percentScale) end

---
---@param whichUnit     unit -- *
---@param percentScaleX real -- *
---@param percentScaleY real -- *
---@param percentScaleZ real -- *
function code.SetUnitScalePercent(whichUnit, percentScaleX, percentScaleY, percentScaleZ) end

---
---@param whichUnit    unit -- *
---@param red          real -- *
---@param green        real -- *
---@param blue         real -- *
---@param transparency real -- *
function code.SetUnitVertexColorBJ(whichUnit, red, green, blue, transparency) end

---
---@param whichUnit    unit -- *
---@param red          real -- *
---@param green        real -- *
---@param blue         real -- *
---@param transparency real -- *
function code.UnitAddIndicatorBJ(whichUnit, red, green, blue, transparency) end

---
---@param whichDestructable destructable -- *
---@param red               real         -- *
---@param green             real         -- *
---@param blue              real         -- *
---@param transparency      real         -- *
function code.DestructableAddIndicatorBJ(whichDestructable, red, green, blue, transparency) end

---
---@param whichItem    item -- *
---@param red          real -- *
---@param green        real -- *
---@param blue         real -- *
---@param transparency real -- *
function code.ItemAddIndicatorBJ(whichItem, red, green, blue, transparency) end

---
---@param whichUnit unit     -- *
---@param target    location -- *
---@param duration  real     -- *
function code.SetUnitFacingToFaceLocTimed(whichUnit, target, duration) end

---
---@param whichUnit unit -- *
---@param target    unit -- *
---@param duration  real -- *
function code.SetUnitFacingToFaceUnitTimed(whichUnit, target, duration) end

---
---@param whichUnit      unit   -- *
---@param whichAnimation string -- *
function code.QueueUnitAnimationBJ(whichUnit, whichAnimation) end

---
---@param d              destructable -- *
---@param whichAnimation string       -- *
function code.SetDestructableAnimationBJ(d, whichAnimation) end

---
---@param d              destructable -- *
---@param whichAnimation string       -- *
function code.QueueDestructableAnimationBJ(d, whichAnimation) end

---
---@param d            destructable -- *
---@param percentScale real         -- *
function code.SetDestAnimationSpeedPercent(d, percentScale) end

---
---@param flag        boolean -- *
---@param whichDialog dialog  -- *
---@param whichPlayer player  -- *
function code.DialogDisplayBJ(flag, whichDialog, whichPlayer) end

---
---@param whichDialog dialog -- *
---@param message     string -- *
function code.DialogSetMessageBJ(whichDialog, message) end

---
---@param whichDialog dialog -- *
---@param buttonText  string -- *
---@return button
function code.DialogAddButtonBJ(whichDialog, buttonText) end

---
---@param whichDialog dialog  -- *
---@param buttonText  string  -- *
---@param hotkey      integer -- *
---@return button
function code.DialogAddButtonWithHotkeyBJ(whichDialog, buttonText, hotkey) end

---
---@param whichDialog dialog -- *
function code.DialogClearBJ(whichDialog) end

---
---@return button
function code.GetLastCreatedButtonBJ() end

---
---@return button
function code.GetClickedButtonBJ() end

---
---@return dialog
function code.GetClickedDialogBJ() end

---
---@param sourcePlayer         player       -- *
---@param whichAllianceSetting alliancetype -- *
---@param value                boolean      -- *
---@param otherPlayer          player       -- *
function code.SetPlayerAllianceBJ(sourcePlayer, whichAllianceSetting, value, otherPlayer) end

---
---@param sourcePlayer player  -- *
---@param otherPlayer  player  -- *
---@param flag         boolean -- *
function code.SetPlayerAllianceStateAllyBJ(sourcePlayer, otherPlayer, flag) end

---
---@param sourcePlayer player  -- *
---@param otherPlayer  player  -- *
---@param flag         boolean -- *
function code.SetPlayerAllianceStateVisionBJ(sourcePlayer, otherPlayer, flag) end

---
---@param sourcePlayer player  -- *
---@param otherPlayer  player  -- *
---@param flag         boolean -- *
function code.SetPlayerAllianceStateControlBJ(sourcePlayer, otherPlayer, flag) end

---
---@param sourcePlayer player  -- *
---@param otherPlayer  player  -- *
---@param flag         boolean -- *
function code.SetPlayerAllianceStateFullControlBJ(sourcePlayer, otherPlayer, flag) end

---
---@param sourcePlayer  player  -- *
---@param otherPlayer   player  -- *
---@param allianceState integer -- *
function code.SetPlayerAllianceStateBJ(sourcePlayer, otherPlayer, allianceState) end

---
---@param sourceForce   force   -- *
---@param targetForce   force   -- *
---@param allianceState integer -- *
function code.SetForceAllianceStateBJ(sourceForce, targetForce, allianceState) end

---
---@param playerA player -- *
---@param playerB player -- *
---@return boolean
function code.PlayersAreCoAllied(playerA, playerB) end

---
---@param whichPlayer player -- *
function code.ShareEverythingWithTeamAI(whichPlayer) end

---
---@param whichPlayer player -- *
function code.ShareEverythingWithTeam(whichPlayer) end

---
function code.ConfigureNeutralVictim() end

---
function code.MakeUnitsPassiveForPlayerEnum() end

---
---@param whichPlayer player -- *
function code.MakeUnitsPassiveForPlayer(whichPlayer) end

---
---@param whichPlayer player -- *
function code.MakeUnitsPassiveForTeam(whichPlayer) end

---
---@param gameResult playergameresult -- *
---@return boolean
function code.AllowVictoryDefeat(gameResult) end

---
function code.EndGameBJ() end

---
---@param whichPlayer player  -- *
---@param leftGame    boolean -- *
function code.MeleeVictoryDialogBJ(whichPlayer, leftGame) end

---
---@param whichPlayer player  -- *
---@param leftGame    boolean -- *
function code.MeleeDefeatDialogBJ(whichPlayer, leftGame) end

---
---@param whichPlayer player  -- *
---@param leftGame    boolean -- *
function code.GameOverDialogBJ(whichPlayer, leftGame) end

---
---@param whichPlayer player           -- *
---@param gameResult  playergameresult -- *
---@param leftGame    boolean          -- *
function code.RemovePlayerPreserveUnitsBJ(whichPlayer, gameResult, leftGame) end

---
function code.CustomVictoryOkBJ() end

---
function code.CustomVictoryQuitBJ() end

---
---@param whichPlayer player -- *
function code.CustomVictoryDialogBJ(whichPlayer) end

---
---@param whichPlayer player -- *
function code.CustomVictorySkipBJ(whichPlayer) end

---
---@param whichPlayer player  -- *
---@param showDialog  boolean -- *
---@param showScores  boolean -- *
function code.CustomVictoryBJ(whichPlayer, showDialog, showScores) end

---
function code.CustomDefeatRestartBJ() end

---
function code.CustomDefeatReduceDifficultyBJ() end

---
function code.CustomDefeatLoadBJ() end

---
function code.CustomDefeatQuitBJ() end

---
---@param whichPlayer player -- *
---@param message     string -- *
function code.CustomDefeatDialogBJ(whichPlayer, message) end

---
---@param whichPlayer player -- *
---@param message     string -- *
function code.CustomDefeatBJ(whichPlayer, message) end

---
---@param nextLevel string -- *
function code.SetNextLevelBJ(nextLevel) end

---
---@param flag        boolean -- *
---@param whichPlayer player  -- *
function code.SetPlayerOnScoreScreenBJ(flag, whichPlayer) end

---
---@param questType   integer -- *
---@param title       string  -- *
---@param description string  -- *
---@param iconPath    string  -- *
---@return quest
function code.CreateQuestBJ(questType, title, description, iconPath) end

---
---@param whichQuest quest -- *
function code.DestroyQuestBJ(whichQuest) end

---
---@param enabled    boolean -- *
---@param whichQuest quest   -- *
function code.QuestSetEnabledBJ(enabled, whichQuest) end

---
---@param whichQuest quest  -- *
---@param title      string -- *
function code.QuestSetTitleBJ(whichQuest, title) end

---
---@param whichQuest  quest  -- *
---@param description string -- *
function code.QuestSetDescriptionBJ(whichQuest, description) end

---
---@param whichQuest quest   -- *
---@param completed  boolean -- *
function code.QuestSetCompletedBJ(whichQuest, completed) end

---
---@param whichQuest quest   -- *
---@param failed     boolean -- *
function code.QuestSetFailedBJ(whichQuest, failed) end

---
---@param whichQuest quest   -- *
---@param discovered boolean -- *
function code.QuestSetDiscoveredBJ(whichQuest, discovered) end

---
---@return quest
function code.GetLastCreatedQuestBJ() end

---
---@param whichQuest  quest  -- *
---@param description string -- *
---@return questitem
function code.CreateQuestItemBJ(whichQuest, description) end

---
---@param whichQuestItem questitem -- *
---@param description    string    -- *
function code.QuestItemSetDescriptionBJ(whichQuestItem, description) end

---
---@param whichQuestItem questitem -- *
---@param completed      boolean   -- *
function code.QuestItemSetCompletedBJ(whichQuestItem, completed) end

---
---@return questitem
function code.GetLastCreatedQuestItemBJ() end

---
---@param description string -- *
---@return defeatcondition
function code.CreateDefeatConditionBJ(description) end

---
---@param whichCondition defeatcondition -- *
function code.DestroyDefeatConditionBJ(whichCondition) end

---
---@param whichCondition defeatcondition -- *
---@param description    string          -- *
function code.DefeatConditionSetDescriptionBJ(whichCondition, description) end

---
---@return defeatcondition
function code.GetLastCreatedDefeatConditionBJ() end

---
function code.FlashQuestDialogButtonBJ() end

---
---@param f           force   -- *
---@param messageType integer -- *
---@param message     string  -- *
function code.QuestMessageBJ(f, messageType, message) end

---
---@param t        timer   -- *
---@param periodic boolean -- *
---@param timeout  real    -- *
---@return timer
function code.StartTimerBJ(t, periodic, timeout) end

---
---@param periodic boolean -- *
---@param timeout  real    -- *
---@return timer
function code.CreateTimerBJ(periodic, timeout) end

---
---@param whichTimer timer -- *
function code.DestroyTimerBJ(whichTimer) end

---
---@param pause      boolean -- *
---@param whichTimer timer   -- *
function code.PauseTimerBJ(pause, whichTimer) end

---
---@return timer
function code.GetLastCreatedTimerBJ() end

---
---@param t     timer  -- *
---@param title string -- *
---@return timerdialog
function code.CreateTimerDialogBJ(t, title) end

---
---@param td timerdialog -- *
function code.DestroyTimerDialogBJ(td) end

---
---@param td    timerdialog -- *
---@param title string      -- *
function code.TimerDialogSetTitleBJ(td, title) end

---
---@param td           timerdialog -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.TimerDialogSetTitleColorBJ(td, red, green, blue, transparency) end

---
---@param td           timerdialog -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.TimerDialogSetTimeColorBJ(td, red, green, blue, transparency) end

---
---@param td              timerdialog -- *
---@param speedMultFactor real        -- *
function code.TimerDialogSetSpeedBJ(td, speedMultFactor) end

---
---@param show        boolean     -- *
---@param td          timerdialog -- *
---@param whichPlayer player      -- *
function code.TimerDialogDisplayForPlayerBJ(show, td, whichPlayer) end

---
---@param show boolean     -- *
---@param td   timerdialog -- *
function code.TimerDialogDisplayBJ(show, td) end

---
---@return timerdialog
function code.GetLastCreatedTimerDialogBJ() end

---
---@param lb leaderboard -- *
function code.LeaderboardResizeBJ(lb) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
---@param val         integer     -- *
function code.LeaderboardSetPlayerItemValueBJ(whichPlayer, lb, val) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
---@param val         string      -- *
function code.LeaderboardSetPlayerItemLabelBJ(whichPlayer, lb, val) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
---@param showLabel   boolean     -- *
---@param showValue   boolean     -- *
---@param showIcon    boolean     -- *
function code.LeaderboardSetPlayerItemStyleBJ(whichPlayer, lb, showLabel, showValue, showIcon) end

---
---@param whichPlayer  player      -- *
---@param lb           leaderboard -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.LeaderboardSetPlayerItemLabelColorBJ(whichPlayer, lb, red, green, blue, transparency) end

---
---@param whichPlayer  player      -- *
---@param lb           leaderboard -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.LeaderboardSetPlayerItemValueColorBJ(whichPlayer, lb, red, green, blue, transparency) end

---
---@param lb           leaderboard -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.LeaderboardSetLabelColorBJ(lb, red, green, blue, transparency) end

---
---@param lb           leaderboard -- *
---@param red          real        -- *
---@param green        real        -- *
---@param blue         real        -- *
---@param transparency real        -- *
function code.LeaderboardSetValueColorBJ(lb, red, green, blue, transparency) end

---
---@param lb    leaderboard -- *
---@param label string      -- *
function code.LeaderboardSetLabelBJ(lb, label) end

---
---@param lb         leaderboard -- *
---@param showLabel  boolean     -- *
---@param showNames  boolean     -- *
---@param showValues boolean     -- *
---@param showIcons  boolean     -- *
function code.LeaderboardSetStyleBJ(lb, showLabel, showNames, showValues, showIcons) end

---
---@param lb leaderboard -- *
---@return integer
function code.LeaderboardGetItemCountBJ(lb) end

---
---@param lb          leaderboard -- *
---@param whichPlayer player      -- *
---@return boolean
function code.LeaderboardHasPlayerItemBJ(lb, whichPlayer) end

---
---@param lb      leaderboard -- *
---@param toForce force       -- *
function code.ForceSetLeaderboardBJ(lb, toForce) end

---
---@param toForce force  -- *
---@param label   string -- *
---@return leaderboard
function code.CreateLeaderboardBJ(toForce, label) end

---
---@param lb leaderboard -- *
function code.DestroyLeaderboardBJ(lb) end

---
---@param show boolean     -- *
---@param lb   leaderboard -- *
function code.LeaderboardDisplayBJ(show, lb) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
---@param label       string      -- *
---@param value       integer     -- *
function code.LeaderboardAddItemBJ(whichPlayer, lb, label, value) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
function code.LeaderboardRemovePlayerItemBJ(whichPlayer, lb) end

---
---@param lb        leaderboard -- *
---@param sortType  integer     -- *
---@param ascending boolean     -- *
function code.LeaderboardSortItemsBJ(lb, sortType, ascending) end

---
---@param lb        leaderboard -- *
---@param ascending boolean     -- *
function code.LeaderboardSortItemsByPlayerBJ(lb, ascending) end

---
---@param lb        leaderboard -- *
---@param ascending boolean     -- *
function code.LeaderboardSortItemsByLabelBJ(lb, ascending) end

---
---@param whichPlayer player      -- *
---@param lb          leaderboard -- *
---@return integer
function code.LeaderboardGetPlayerIndexBJ(whichPlayer, lb) end

---
---@param position integer     -- *
---@param lb       leaderboard -- *
---@return player
function code.LeaderboardGetIndexedPlayerBJ(position, lb) end

---
---@param whichPlayer player -- *
---@return leaderboard
function code.PlayerGetLeaderboardBJ(whichPlayer) end

---
---@return leaderboard
function code.GetLastCreatedLeaderboard() end

---
---@param cols  integer -- *
---@param rows  integer -- *
---@param title string  -- *
---@return multiboard
function code.CreateMultiboardBJ(cols, rows, title) end

---
---@param mb multiboard -- *
function code.DestroyMultiboardBJ(mb) end

---
---@return multiboard
function code.GetLastCreatedMultiboard() end

---
---@param show boolean    -- *
---@param mb   multiboard -- *
function code.MultiboardDisplayBJ(show, mb) end

---
---@param minimize boolean    -- *
---@param mb       multiboard -- *
function code.MultiboardMinimizeBJ(minimize, mb) end

---
---@param mb           multiboard -- *
---@param red          real       -- *
---@param green        real       -- *
---@param blue         real       -- *
---@param transparency real       -- *
function code.MultiboardSetTitleTextColorBJ(mb, red, green, blue, transparency) end

---
---@param flag boolean -- *
function code.MultiboardAllowDisplayBJ(flag) end

---
---@param mb        multiboard -- *
---@param col       integer    -- *
---@param row       integer    -- *
---@param showValue boolean    -- *
---@param showIcon  boolean    -- *
function code.MultiboardSetItemStyleBJ(mb, col, row, showValue, showIcon) end

---
---@param mb  multiboard -- *
---@param col integer    -- *
---@param row integer    -- *
---@param val string     -- *
function code.MultiboardSetItemValueBJ(mb, col, row, val) end

---
---@param mb           multiboard -- *
---@param col          integer    -- *
---@param row          integer    -- *
---@param red          real       -- *
---@param green        real       -- *
---@param blue         real       -- *
---@param transparency real       -- *
function code.MultiboardSetItemColorBJ(mb, col, row, red, green, blue, transparency) end

---
---@param mb    multiboard -- *
---@param col   integer    -- *
---@param row   integer    -- *
---@param width real       -- *
function code.MultiboardSetItemWidthBJ(mb, col, row, width) end

---
---@param mb           multiboard -- *
---@param col          integer    -- *
---@param row          integer    -- *
---@param iconFileName string     -- *
function code.MultiboardSetItemIconBJ(mb, col, row, iconFileName) end

---
---@param size real -- *
---@return real
function code.TextTagSize2Height(size) end

---
---@param speed real -- *
---@return real
function code.TextTagSpeed2Velocity(speed) end

---
---@param tt           texttag -- *
---@param red          real    -- *
---@param green        real    -- *
---@param blue         real    -- *
---@param transparency real    -- *
function code.SetTextTagColorBJ(tt, red, green, blue, transparency) end

---
---@param tt    texttag -- *
---@param speed real    -- *
---@param angle real    -- *
function code.SetTextTagVelocityBJ(tt, speed, angle) end

---
---@param tt   texttag -- *
---@param s    string  -- *
---@param size real    -- *
function code.SetTextTagTextBJ(tt, s, size) end

---
---@param tt      texttag  -- *
---@param loc     location -- *
---@param zOffset real     -- *
function code.SetTextTagPosBJ(tt, loc, zOffset) end

---
---@param tt        texttag -- *
---@param whichUnit unit    -- *
---@param zOffset   real    -- *
function code.SetTextTagPosUnitBJ(tt, whichUnit, zOffset) end

---
---@param tt   texttag -- *
---@param flag boolean -- *
function code.SetTextTagSuspendedBJ(tt, flag) end

---
---@param tt   texttag -- *
---@param flag boolean -- *
function code.SetTextTagPermanentBJ(tt, flag) end

---
---@param tt  texttag -- *
---@param age real    -- *
function code.SetTextTagAgeBJ(tt, age) end

---
---@param tt       texttag -- *
---@param lifespan real    -- *
function code.SetTextTagLifespanBJ(tt, lifespan) end

---
---@param tt        texttag -- *
---@param fadepoint real    -- *
function code.SetTextTagFadepointBJ(tt, fadepoint) end

---
---@param s            string   -- *
---@param loc          location -- *
---@param zOffset      real     -- *
---@param size         real     -- *
---@param red          real     -- *
---@param green        real     -- *
---@param blue         real     -- *
---@param transparency real     -- *
---@return texttag
function code.CreateTextTagLocBJ(s, loc, zOffset, size, red, green, blue, transparency) end

---
---@param s            string -- *
---@param whichUnit    unit   -- *
---@param zOffset      real   -- *
---@param size         real   -- *
---@param red          real   -- *
---@param green        real   -- *
---@param blue         real   -- *
---@param transparency real   -- *
---@return texttag
function code.CreateTextTagUnitBJ(s, whichUnit, zOffset, size, red, green, blue, transparency) end

---
---@param tt texttag -- *
function code.DestroyTextTagBJ(tt) end

---
---@param show       boolean -- *
---@param tt         texttag -- *
---@param whichForce force   -- *
function code.ShowTextTagForceBJ(show, tt, whichForce) end

---
---@return texttag
function code.GetLastCreatedTextTag() end

---
function code.PauseGameOn() end

---
function code.PauseGameOff() end

---
---@param whichForce force -- *
function code.SetUserControlForceOn(whichForce) end

---
---@param whichForce force -- *
function code.SetUserControlForceOff(whichForce) end

---
---@param whichForce   force -- *
---@param fadeDuration real  -- *
function code.ShowInterfaceForceOn(whichForce, fadeDuration) end

---
---@param whichForce   force -- *
---@param fadeDuration real  -- *
function code.ShowInterfaceForceOff(whichForce, fadeDuration) end

---
---@param whichForce force -- *
---@param x          real  -- *
---@param y          real  -- *
---@param duration   real  -- *
function code.PingMinimapForForce(whichForce, x, y, duration) end

---
---@param whichForce force    -- *
---@param loc        location -- *
---@param duration   real     -- *
function code.PingMinimapLocForForce(whichForce, loc, duration) end

---
---@param whichPlayer player -- *
---@param x           real   -- *
---@param y           real   -- *
---@param duration    real   -- *
function code.PingMinimapForPlayer(whichPlayer, x, y, duration) end

---
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param duration    real     -- *
function code.PingMinimapLocForPlayer(whichPlayer, loc, duration) end

---
---@param whichForce force   -- *
---@param x          real    -- *
---@param y          real    -- *
---@param duration   real    -- *
---@param style      integer -- *
---@param red        real    -- *
---@param green      real    -- *
---@param blue       real    -- *
function code.PingMinimapForForceEx(whichForce, x, y, duration, style, red, green, blue) end

---
---@param whichForce force    -- *
---@param loc        location -- *
---@param duration   real     -- *
---@param style      integer  -- *
---@param red        real     -- *
---@param green      real     -- *
---@param blue       real     -- *
function code.PingMinimapLocForForceEx(whichForce, loc, duration, style, red, green, blue) end

---
---@param enable boolean -- *
---@param f      force   -- *
function code.EnableWorldFogBoundaryBJ(enable, f) end

---
---@param enable boolean -- *
---@param f      force   -- *
function code.EnableOcclusionBJ(enable, f) end

---
function code.CancelCineSceneBJ() end

---
function code.TryInitCinematicBehaviorBJ() end

---
---@param soundHandle       sound       -- *
---@param portraitUnitId    integer     -- *
---@param color             playercolor -- *
---@param speakerTitle      string      -- *
---@param text              string      -- *
---@param sceneDuration     real        -- *
---@param voiceoverDuration real        -- *
function code.SetCinematicSceneBJ(soundHandle, portraitUnitId, color, speakerTitle, text, sceneDuration, voiceoverDuration) end

---
---@param soundHandle sound   -- *
---@param timeType    integer -- *
---@param timeVal     real    -- *
---@return real
function code.GetTransmissionDuration(soundHandle, timeType, timeVal) end

---
---@param soundHandle sound   -- *
---@param timeType    integer -- *
---@param timeVal     real    -- *
function code.WaitTransmissionDuration(soundHandle, timeType, timeVal) end

---
---@param unitId      integer     -- *
---@param color       playercolor -- *
---@param x           real        -- *
---@param y           real        -- *
---@param soundHandle sound       -- *
---@param unitName    string      -- *
---@param message     string      -- *
---@param duration    real        -- *
function code.DoTransmissionBasicsXYBJ(unitId, color, x, y, soundHandle, unitName, message, duration) end

---
---@param toForce     force   -- *
---@param whichUnit   unit    -- *
---@param unitName    string  -- *
---@param soundHandle sound   -- *
---@param message     string  -- *
---@param timeType    integer -- *
---@param timeVal     real    -- *
---@param wait        boolean -- *
function code.TransmissionFromUnitWithNameBJ(toForce, whichUnit, unitName, soundHandle, message, timeType, timeVal, wait) end

---
---@param toForce     force    -- *
---@param fromPlayer  player   -- *
---@param unitId      integer  -- *
---@param unitName    string   -- *
---@param loc         location -- *
---@param soundHandle sound    -- *
---@param message     string   -- *
---@param timeType    integer  -- *
---@param timeVal     real     -- *
---@param wait        boolean  -- *
function code.TransmissionFromUnitTypeWithNameBJ(toForce, fromPlayer, unitId, unitName, loc, soundHandle, message, timeType, timeVal, wait) end

---
---@return real
function code.GetLastTransmissionDurationBJ() end

---
---@param flag boolean -- *
function code.ForceCinematicSubtitlesBJ(flag) end

---
---@param cineMode          boolean -- *
---@param forForce          force   -- *
---@param interfaceFadeTime real    -- *
function code.CinematicModeExBJ(cineMode, forForce, interfaceFadeTime) end

---
---@param cineMode boolean -- *
---@param forForce force   -- *
function code.CinematicModeBJ(cineMode, forForce) end

---
---@param flag boolean -- *
function code.DisplayCineFilterBJ(flag) end

---
---@param red        real   -- *
---@param green      real   -- *
---@param blue       real   -- *
---@param duration   real   -- *
---@param tex        string -- *
---@param startTrans real   -- *
---@param endTrans   real   -- *
function code.CinematicFadeCommonBJ(red, green, blue, duration, tex, startTrans, endTrans) end

---
function code.FinishCinematicFadeBJ() end

---
---@param duration real -- *
function code.FinishCinematicFadeAfterBJ(duration) end

---
function code.ContinueCinematicFadeBJ() end

---
---@param duration real   -- *
---@param red      real   -- *
---@param green    real   -- *
---@param blue     real   -- *
---@param trans    real   -- *
---@param tex      string -- *
function code.ContinueCinematicFadeAfterBJ(duration, red, green, blue, trans, tex) end

---
function code.AbortCinematicFadeBJ() end

---
---@param fadetype integer -- *
---@param duration real    -- *
---@param tex      string  -- *
---@param red      real    -- *
---@param green    real    -- *
---@param blue     real    -- *
---@param trans    real    -- *
function code.CinematicFadeBJ(fadetype, duration, tex, red, green, blue, trans) end

---
---@param duration real      -- *
---@param bmode    blendmode -- *
---@param tex      string    -- *
---@param red0     real      -- *
---@param green0   real      -- *
---@param blue0    real      -- *
---@param trans0   real      -- *
---@param red1     real      -- *
---@param green1   real      -- *
---@param blue1    real      -- *
---@param trans1   real      -- *
function code.CinematicFilterGenericBJ(duration, bmode, tex, red0, green0, blue0, trans0, red1, green1, blue1, trans1) end

---
---@param whichUnit   unit    -- *
---@param rescuer     player  -- *
---@param changeColor boolean -- *
function code.RescueUnitBJ(whichUnit, rescuer, changeColor) end

---
function code.TriggerActionUnitRescuedBJ() end

---
function code.TryInitRescuableTriggersBJ() end

---
---@param changeColor boolean -- *
function code.SetRescueUnitColorChangeBJ(changeColor) end

---
---@param changeColor boolean -- *
function code.SetRescueBuildingColorChangeBJ(changeColor) end

---
function code.MakeUnitRescuableToForceBJEnum() end

---
---@param whichUnit   unit    -- *
---@param isRescuable boolean -- *
---@param whichForce  force   -- *
function code.MakeUnitRescuableToForceBJ(whichUnit, isRescuable, whichForce) end

---
function code.InitRescuableBehaviorBJ() end

---
---@param techid      integer -- *
---@param levels      integer -- *
---@param whichPlayer player  -- *
function code.SetPlayerTechResearchedSwap(techid, levels, whichPlayer) end

---
---@param techid      integer -- *
---@param maximum     integer -- *
---@param whichPlayer player  -- *
function code.SetPlayerTechMaxAllowedSwap(techid, maximum, whichPlayer) end

---
---@param maximum     integer -- *
---@param whichPlayer player  -- *
function code.SetPlayerMaxHeroesAllowed(maximum, whichPlayer) end

---
---@param techid      integer -- *
---@param whichPlayer player  -- *
---@return integer
function code.GetPlayerTechCountSimple(techid, whichPlayer) end

---
---@param techid      integer -- *
---@param whichPlayer player  -- *
---@return integer
function code.GetPlayerTechMaxAllowedSwap(techid, whichPlayer) end

---
---@param avail       boolean -- *
---@param abilid      integer -- *
---@param whichPlayer player  -- *
function code.SetPlayerAbilityAvailableBJ(avail, abilid, whichPlayer) end

---
---@param campaignNumber integer -- *
function code.SetCampaignMenuRaceBJ(campaignNumber) end

---
---@param available    boolean -- *
---@param missionIndex integer -- *
function code.SetMissionAvailableBJ(available, missionIndex) end

---
---@param available      boolean -- *
---@param campaignNumber integer -- *
function code.SetCampaignAvailableBJ(available, campaignNumber) end

---
---@param available      boolean -- *
---@param cinematicIndex integer -- *
function code.SetCinematicAvailableBJ(available, cinematicIndex) end

---
---@param campaignFile string -- *
---@return gamecache
function code.InitGameCacheBJ(campaignFile) end

---
---@param cache gamecache -- *
---@return boolean
function code.SaveGameCacheBJ(cache) end

---
---@return gamecache
function code.GetLastCreatedGameCacheBJ() end

---
---@return hashtable
function code.InitHashtableBJ() end

---
---@return hashtable
function code.GetLastCreatedHashtableBJ() end

---
---@param value      real      -- *
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
function code.StoreRealBJ(value, key, missionKey, cache) end

---
---@param value      integer   -- *
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
function code.StoreIntegerBJ(value, key, missionKey, cache) end

---
---@param value      boolean   -- *
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
function code.StoreBooleanBJ(value, key, missionKey, cache) end

---
---@param value      string    -- *
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return boolean
function code.StoreStringBJ(value, key, missionKey, cache) end

---
---@param whichUnit  unit      -- *
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return boolean
function code.StoreUnitBJ(whichUnit, key, missionKey, cache) end

---
---@param value      real      -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
function code.SaveRealBJ(value, key, missionKey, table) end

---
---@param value      integer   -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
function code.SaveIntegerBJ(value, key, missionKey, table) end

---
---@param value      boolean   -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
function code.SaveBooleanBJ(value, key, missionKey, table) end

---
---@param value      string    -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveStringBJ(value, key, missionKey, table) end

---
---@param whichPlayer player    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SavePlayerHandleBJ(whichPlayer, key, missionKey, table) end

---
---@param whichWidget widget    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SaveWidgetHandleBJ(whichWidget, key, missionKey, table) end

---
---@param whichDestructable destructable -- *
---@param key               integer      -- *
---@param missionKey        integer      -- *
---@param table             hashtable    -- *
---@return boolean
function code.SaveDestructableHandleBJ(whichDestructable, key, missionKey, table) end

---
---@param whichItem  item      -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveItemHandleBJ(whichItem, key, missionKey, table) end

---
---@param whichUnit  unit      -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveUnitHandleBJ(whichUnit, key, missionKey, table) end

---
---@param whichAbility ability   -- *
---@param key          integer   -- *
---@param missionKey   integer   -- *
---@param table        hashtable -- *
---@return boolean
function code.SaveAbilityHandleBJ(whichAbility, key, missionKey, table) end

---
---@param whichTimer timer     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveTimerHandleBJ(whichTimer, key, missionKey, table) end

---
---@param whichTrigger trigger   -- *
---@param key          integer   -- *
---@param missionKey   integer   -- *
---@param table        hashtable -- *
---@return boolean
function code.SaveTriggerHandleBJ(whichTrigger, key, missionKey, table) end

---
---@param whichTriggercondition triggercondition -- *
---@param key                   integer          -- *
---@param missionKey            integer          -- *
---@param table                 hashtable        -- *
---@return boolean
function code.SaveTriggerConditionHandleBJ(whichTriggercondition, key, missionKey, table) end

---
---@param whichTriggeraction triggeraction -- *
---@param key                integer       -- *
---@param missionKey         integer       -- *
---@param table              hashtable     -- *
---@return boolean
function code.SaveTriggerActionHandleBJ(whichTriggeraction, key, missionKey, table) end

---
---@param whichEvent event     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveTriggerEventHandleBJ(whichEvent, key, missionKey, table) end

---
---@param whichForce force     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveForceHandleBJ(whichForce, key, missionKey, table) end

---
---@param whichGroup group     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveGroupHandleBJ(whichGroup, key, missionKey, table) end

---
---@param whichLocation location  -- *
---@param key           integer   -- *
---@param missionKey    integer   -- *
---@param table         hashtable -- *
---@return boolean
function code.SaveLocationHandleBJ(whichLocation, key, missionKey, table) end

---
---@param whichRect  rect      -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveRectHandleBJ(whichRect, key, missionKey, table) end

---
---@param whichBoolexpr boolexpr  -- *
---@param key           integer   -- *
---@param missionKey    integer   -- *
---@param table         hashtable -- *
---@return boolean
function code.SaveBooleanExprHandleBJ(whichBoolexpr, key, missionKey, table) end

---
---@param whichSound sound     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveSoundHandleBJ(whichSound, key, missionKey, table) end

---
---@param whichEffect effect    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SaveEffectHandleBJ(whichEffect, key, missionKey, table) end

---
---@param whichUnitpool unitpool  -- *
---@param key           integer   -- *
---@param missionKey    integer   -- *
---@param table         hashtable -- *
---@return boolean
function code.SaveUnitPoolHandleBJ(whichUnitpool, key, missionKey, table) end

---
---@param whichItempool itempool  -- *
---@param key           integer   -- *
---@param missionKey    integer   -- *
---@param table         hashtable -- *
---@return boolean
function code.SaveItemPoolHandleBJ(whichItempool, key, missionKey, table) end

---
---@param whichQuest quest     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveQuestHandleBJ(whichQuest, key, missionKey, table) end

---
---@param whichQuestitem questitem -- *
---@param key            integer   -- *
---@param missionKey     integer   -- *
---@param table          hashtable -- *
---@return boolean
function code.SaveQuestItemHandleBJ(whichQuestitem, key, missionKey, table) end

---
---@param whichDefeatcondition defeatcondition -- *
---@param key                  integer         -- *
---@param missionKey           integer         -- *
---@param table                hashtable       -- *
---@return boolean
function code.SaveDefeatConditionHandleBJ(whichDefeatcondition, key, missionKey, table) end

---
---@param whichTimerdialog timerdialog -- *
---@param key              integer     -- *
---@param missionKey       integer     -- *
---@param table            hashtable   -- *
---@return boolean
function code.SaveTimerDialogHandleBJ(whichTimerdialog, key, missionKey, table) end

---
---@param whichLeaderboard leaderboard -- *
---@param key              integer     -- *
---@param missionKey       integer     -- *
---@param table            hashtable   -- *
---@return boolean
function code.SaveLeaderboardHandleBJ(whichLeaderboard, key, missionKey, table) end

---
---@param whichMultiboard multiboard -- *
---@param key             integer    -- *
---@param missionKey      integer    -- *
---@param table           hashtable  -- *
---@return boolean
function code.SaveMultiboardHandleBJ(whichMultiboard, key, missionKey, table) end

---
---@param whichMultiboarditem multiboarditem -- *
---@param key                 integer        -- *
---@param missionKey          integer        -- *
---@param table               hashtable      -- *
---@return boolean
function code.SaveMultiboardItemHandleBJ(whichMultiboarditem, key, missionKey, table) end

---
---@param whichTrackable trackable -- *
---@param key            integer   -- *
---@param missionKey     integer   -- *
---@param table          hashtable -- *
---@return boolean
function code.SaveTrackableHandleBJ(whichTrackable, key, missionKey, table) end

---
---@param whichDialog dialog    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SaveDialogHandleBJ(whichDialog, key, missionKey, table) end

---
---@param whichButton button    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SaveButtonHandleBJ(whichButton, key, missionKey, table) end

---
---@param whichTexttag texttag   -- *
---@param key          integer   -- *
---@param missionKey   integer   -- *
---@param table        hashtable -- *
---@return boolean
function code.SaveTextTagHandleBJ(whichTexttag, key, missionKey, table) end

---
---@param whichLightning lightning -- *
---@param key            integer   -- *
---@param missionKey     integer   -- *
---@param table          hashtable -- *
---@return boolean
function code.SaveLightningHandleBJ(whichLightning, key, missionKey, table) end

---
---@param whichImage image     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveImageHandleBJ(whichImage, key, missionKey, table) end

---
---@param whichUbersplat ubersplat -- *
---@param key            integer   -- *
---@param missionKey     integer   -- *
---@param table          hashtable -- *
---@return boolean
function code.SaveUbersplatHandleBJ(whichUbersplat, key, missionKey, table) end

---
---@param whichRegion region    -- *
---@param key         integer   -- *
---@param missionKey  integer   -- *
---@param table       hashtable -- *
---@return boolean
function code.SaveRegionHandleBJ(whichRegion, key, missionKey, table) end

---
---@param whichFogState fogstate  -- *
---@param key           integer   -- *
---@param missionKey    integer   -- *
---@param table         hashtable -- *
---@return boolean
function code.SaveFogStateHandleBJ(whichFogState, key, missionKey, table) end

---
---@param whichFogModifier fogmodifier -- *
---@param key              integer     -- *
---@param missionKey       integer     -- *
---@param table            hashtable   -- *
---@return boolean
function code.SaveFogModifierHandleBJ(whichFogModifier, key, missionKey, table) end

---
---@param whichAgent agent     -- *
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.SaveAgentHandleBJ(whichAgent, key, missionKey, table) end

---
---@param whichHashtable hashtable -- *
---@param key            integer   -- *
---@param missionKey     integer   -- *
---@param table          hashtable -- *
---@return boolean
function code.SaveHashtableHandleBJ(whichHashtable, key, missionKey, table) end

---
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return real
function code.GetStoredRealBJ(key, missionKey, cache) end

---
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return integer
function code.GetStoredIntegerBJ(key, missionKey, cache) end

---
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return boolean
function code.GetStoredBooleanBJ(key, missionKey, cache) end

---
---@param key        string    -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return string
function code.GetStoredStringBJ(key, missionKey, cache) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return real
function code.LoadRealBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return integer
function code.LoadIntegerBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.LoadBooleanBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return string
function code.LoadStringBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return player
function code.LoadPlayerHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return widget
function code.LoadWidgetHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return destructable
function code.LoadDestructableHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return item
function code.LoadItemHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return unit
function code.LoadUnitHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return ability
function code.LoadAbilityHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return timer
function code.LoadTimerHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return trigger
function code.LoadTriggerHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return triggercondition
function code.LoadTriggerConditionHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return triggeraction
function code.LoadTriggerActionHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return event
function code.LoadTriggerEventHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return force
function code.LoadForceHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return group
function code.LoadGroupHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return location
function code.LoadLocationHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return rect
function code.LoadRectHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolexpr
function code.LoadBooleanExprHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return sound
function code.LoadSoundHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return effect
function code.LoadEffectHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return unitpool
function code.LoadUnitPoolHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return itempool
function code.LoadItemPoolHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return quest
function code.LoadQuestHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return questitem
function code.LoadQuestItemHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return defeatcondition
function code.LoadDefeatConditionHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return timerdialog
function code.LoadTimerDialogHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return leaderboard
function code.LoadLeaderboardHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return multiboard
function code.LoadMultiboardHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return multiboarditem
function code.LoadMultiboardItemHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return trackable
function code.LoadTrackableHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return dialog
function code.LoadDialogHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return button
function code.LoadButtonHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return texttag
function code.LoadTextTagHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return lightning
function code.LoadLightningHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return image
function code.LoadImageHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return ubersplat
function code.LoadUbersplatHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return region
function code.LoadRegionHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return fogstate
function code.LoadFogStateHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return fogmodifier
function code.LoadFogModifierHandleBJ(key, missionKey, table) end

---
---@param key        integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return hashtable
function code.LoadHashtableHandleBJ(key, missionKey, table) end

---
---@param key            string    -- *
---@param missionKey     string    -- *
---@param cache          gamecache -- *
---@param forWhichPlayer player    -- *
---@param loc            location  -- *
---@param facing         real      -- *
---@return unit
function code.RestoreUnitLocFacingAngleBJ(key, missionKey, cache, forWhichPlayer, loc, facing) end

---
---@param key            string    -- *
---@param missionKey     string    -- *
---@param cache          gamecache -- *
---@param forWhichPlayer player    -- *
---@param loc            location  -- *
---@param lookAt         location  -- *
---@return unit
function code.RestoreUnitLocFacingPointBJ(key, missionKey, cache, forWhichPlayer, loc, lookAt) end

---
---@return unit
function code.GetLastRestoredUnitBJ() end

---
---@param cache gamecache -- *
function code.FlushGameCacheBJ(cache) end

---
---@param missionKey string    -- *
---@param cache      gamecache -- *
function code.FlushStoredMissionBJ(missionKey, cache) end

---
---@param table hashtable -- *
function code.FlushParentHashtableBJ(table) end

---
---@param missionKey integer   -- *
---@param table      hashtable -- *
function code.FlushChildHashtableBJ(missionKey, table) end

---
---@param key        string    -- *
---@param valueType  integer   -- *
---@param missionKey string    -- *
---@param cache      gamecache -- *
---@return boolean
function code.HaveStoredValue(key, valueType, missionKey, cache) end

---
---@param key        integer   -- *
---@param valueType  integer   -- *
---@param missionKey integer   -- *
---@param table      hashtable -- *
---@return boolean
function code.HaveSavedValue(key, valueType, missionKey, table) end

---
---@param show        boolean -- *
---@param whichButton integer -- *
function code.ShowCustomCampaignButton(show, whichButton) end

---
---@param whichButton integer -- *
---@return boolean
function code.IsCustomCampaignButtonVisibile(whichButton) end

---
---@param loadFileName  string  -- *
---@param doScoreScreen boolean -- *
function code.LoadGameBJ(loadFileName, doScoreScreen) end

---
---@param saveFileName  string  -- *
---@param newLevel      string  -- *
---@param doScoreScreen boolean -- *
function code.SaveAndChangeLevelBJ(saveFileName, newLevel, doScoreScreen) end

---
---@param saveFileName  string  -- *
---@param loadFileName  string  -- *
---@param doScoreScreen boolean -- *
function code.SaveAndLoadGameBJ(saveFileName, loadFileName, doScoreScreen) end

---
---@param sourceDirName string -- *
---@param destDirName   string -- *
---@return boolean
function code.RenameSaveDirectoryBJ(sourceDirName, destDirName) end

---
---@param sourceDirName string -- *
---@return boolean
function code.RemoveSaveDirectoryBJ(sourceDirName) end

---
---@param sourceSaveName string -- *
---@param destSaveName   string -- *
---@return boolean
function code.CopySaveGameBJ(sourceSaveName, destSaveName) end

---
---@param whichPlayer player -- *
---@return real
function code.GetPlayerStartLocationX(whichPlayer) end

---
---@param whichPlayer player -- *
---@return real
function code.GetPlayerStartLocationY(whichPlayer) end

---
---@param whichPlayer player -- *
---@return location
function code.GetPlayerStartLocationLoc(whichPlayer) end

---
---@param whichRect rect -- *
---@return location
function code.GetRectCenter(whichRect) end

---
---@param whichPlayer player          -- *
---@param whichState  playerslotstate -- *
---@return boolean
function code.IsPlayerSlotState(whichPlayer, whichState) end

---
---@param seconds real -- *
---@return integer
function code.GetFadeFromSeconds(seconds) end

---
---@param seconds real -- *
---@return real
function code.GetFadeFromSecondsAsReal(seconds) end

---
---@param whichPlayer      player      -- *
---@param whichPlayerState playerstate -- *
---@param delta            integer     -- *
function code.AdjustPlayerStateSimpleBJ(whichPlayer, whichPlayerState, delta) end

---
---@param delta            integer     -- *
---@param whichPlayer      player      -- *
---@param whichPlayerState playerstate -- *
function code.AdjustPlayerStateBJ(delta, whichPlayer, whichPlayerState) end

---
---@param whichPlayer      player      -- *
---@param whichPlayerState playerstate -- *
---@param value            integer     -- *
function code.SetPlayerStateBJ(whichPlayer, whichPlayerState, value) end

---
---@param whichPlayerFlag playerstate -- *
---@param flag            boolean     -- *
---@param whichPlayer     player      -- *
function code.SetPlayerFlagBJ(whichPlayerFlag, flag, whichPlayer) end

---
---@param rate          integer     -- *
---@param whichResource playerstate -- *
---@param sourcePlayer  player      -- *
---@param otherPlayer   player      -- *
function code.SetPlayerTaxRateBJ(rate, whichResource, sourcePlayer, otherPlayer) end

---
---@param whichResource playerstate -- *
---@param sourcePlayer  player      -- *
---@param otherPlayer   player      -- *
---@return integer
function code.GetPlayerTaxRateBJ(whichResource, sourcePlayer, otherPlayer) end

---
---@param whichPlayerFlag playerstate -- *
---@param whichPlayer     player      -- *
---@return boolean
function code.IsPlayerFlagSetBJ(whichPlayerFlag, whichPlayer) end

---
---@param delta     integer -- *
---@param whichUnit unit    -- *
function code.AddResourceAmountBJ(delta, whichUnit) end

---
---@param whichPlayer player -- *
---@return integer
function code.GetConvertedPlayerId(whichPlayer) end

---
---@param convertedPlayerId integer -- *
---@return player
function code.ConvertedPlayer(convertedPlayerId) end

---
---@param r rect -- *
---@return real
function code.GetRectWidthBJ(r) end

---
---@param r rect -- *
---@return real
function code.GetRectHeightBJ(r) end

---
---@param goldMine    unit   -- *
---@param whichPlayer player -- *
---@return unit
function code.BlightGoldMineForPlayerBJ(goldMine, whichPlayer) end

---
---@param goldMine    unit   -- *
---@param whichPlayer player -- *
---@return unit
function code.BlightGoldMineForPlayer(goldMine, whichPlayer) end

---
---@return unit
function code.GetLastHauntedGoldMine() end

---
---@param where location -- *
---@return boolean
function code.IsPointBlightedBJ(where) end

---
function code.SetPlayerColorBJEnum() end

---
---@param whichPlayer    player      -- *
---@param color          playercolor -- *
---@param changeExisting boolean     -- *
function code.SetPlayerColorBJ(whichPlayer, color, changeExisting) end

---
---@param unitId      integer -- *
---@param allowed     boolean -- *
---@param whichPlayer player  -- *
function code.SetPlayerUnitAvailableBJ(unitId, allowed, whichPlayer) end

---
function code.LockGameSpeedBJ() end

---
function code.UnlockGameSpeedBJ() end

---
---@param whichUnit    unit   -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.IssueTargetOrderBJ(whichUnit, order, targetWidget) end

---
---@param whichUnit     unit     -- *
---@param order         string   -- *
---@param whichLocation location -- *
---@return boolean
function code.IssuePointOrderLocBJ(whichUnit, order, whichLocation) end

---
---@param whichUnit    unit   -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.IssueTargetDestructableOrder(whichUnit, order, targetWidget) end

---
---@param whichUnit    unit   -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.IssueTargetItemOrder(whichUnit, order, targetWidget) end

---
---@param whichUnit unit   -- *
---@param order     string -- *
---@return boolean
function code.IssueImmediateOrderBJ(whichUnit, order) end

---
---@param whichGroup   group  -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.GroupTargetOrderBJ(whichGroup, order, targetWidget) end

---
---@param whichGroup    group    -- *
---@param order         string   -- *
---@param whichLocation location -- *
---@return boolean
function code.GroupPointOrderLocBJ(whichGroup, order, whichLocation) end

---
---@param whichGroup group  -- *
---@param order      string -- *
---@return boolean
function code.GroupImmediateOrderBJ(whichGroup, order) end

---
---@param whichGroup   group  -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.GroupTargetDestructableOrder(whichGroup, order, targetWidget) end

---
---@param whichGroup   group  -- *
---@param order        string -- *
---@param targetWidget widget -- *
---@return boolean
function code.GroupTargetItemOrder(whichGroup, order, targetWidget) end

---
---@return destructable
function code.GetDyingDestructable() end

---
---@param whichUnit unit     -- *
---@param targPos   location -- *
function code.SetUnitRallyPoint(whichUnit, targPos) end

---
---@param whichUnit unit -- *
---@param targUnit  unit -- *
function code.SetUnitRallyUnit(whichUnit, targUnit) end

---
---@param whichUnit unit         -- *
---@param targDest  destructable -- *
function code.SetUnitRallyDestructable(whichUnit, targDest) end

---
function code.SaveDyingWidget() end

---
---@param addBlight   boolean -- *
---@param whichPlayer player  -- *
---@param r           rect    -- *
function code.SetBlightRectBJ(addBlight, whichPlayer, r) end

---
---@param addBlight   boolean  -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param radius      real     -- *
function code.SetBlightRadiusLocBJ(addBlight, whichPlayer, loc, radius) end

---
---@param abilcode integer -- *
---@return string
function code.GetAbilityName(abilcode) end

---
function code.MeleeStartingVisibility() end

---
function code.MeleeStartingResources() end

---
---@param whichPlayer player  -- *
---@param techId      integer -- *
---@param limit       integer -- *
function code.ReducePlayerTechMaxAllowed(whichPlayer, techId, limit) end

---
function code.MeleeStartingHeroLimit() end

---
---@return boolean
function code.MeleeTrainedUnitIsHeroBJFilter() end

---
---@param whichUnit unit -- *
function code.MeleeGrantItemsToHero(whichUnit) end

---
function code.MeleeGrantItemsToTrainedHero() end

---
function code.MeleeGrantItemsToHiredHero() end

---
function code.MeleeGrantHeroItems() end

---
function code.MeleeClearExcessUnit() end

---
---@param x     real -- *
---@param y     real -- *
---@param range real -- *
function code.MeleeClearNearbyUnits(x, y, range) end

---
function code.MeleeClearExcessUnits() end

---
function code.MeleeEnumFindNearestMine() end

---
---@param src   location -- *
---@param range real     -- *
---@return unit
function code.MeleeFindNearestMine(src, range) end

---
---@param p   player   -- *
---@param id1 integer  -- *
---@param id2 integer  -- *
---@param id3 integer  -- *
---@param id4 integer  -- *
---@param loc location -- *
---@return unit
function code.MeleeRandomHeroLoc(p, id1, id2, id3, id4, loc) end

---
---@param src        location -- *
---@param targ       location -- *
---@param distance   real     -- *
---@param deltaAngle real     -- *
---@return location
function code.MeleeGetProjectedLoc(src, targ, distance, deltaAngle) end

---
---@param val    real -- *
---@param minVal real -- *
---@param maxVal real -- *
---@return real
function code.MeleeGetNearestValueWithin(val, minVal, maxVal) end

---
---@param src location -- *
---@param r   rect     -- *
---@return location
function code.MeleeGetLocWithinRect(src, r) end

---
---@param whichPlayer player   -- *
---@param startLoc    location -- *
---@param doHeroes    boolean  -- *
---@param doCamera    boolean  -- *
---@param doPreload   boolean  -- *
function code.MeleeStartingUnitsHuman(whichPlayer, startLoc, doHeroes, doCamera, doPreload) end

---
---@param whichPlayer player   -- *
---@param startLoc    location -- *
---@param doHeroes    boolean  -- *
---@param doCamera    boolean  -- *
---@param doPreload   boolean  -- *
function code.MeleeStartingUnitsOrc(whichPlayer, startLoc, doHeroes, doCamera, doPreload) end

---
---@param whichPlayer player   -- *
---@param startLoc    location -- *
---@param doHeroes    boolean  -- *
---@param doCamera    boolean  -- *
---@param doPreload   boolean  -- *
function code.MeleeStartingUnitsUndead(whichPlayer, startLoc, doHeroes, doCamera, doPreload) end

---
---@param whichPlayer player   -- *
---@param startLoc    location -- *
---@param doHeroes    boolean  -- *
---@param doCamera    boolean  -- *
---@param doPreload   boolean  -- *
function code.MeleeStartingUnitsNightElf(whichPlayer, startLoc, doHeroes, doCamera, doPreload) end

---
---@param whichPlayer player   -- *
---@param startLoc    location -- *
---@param doHeroes    boolean  -- *
---@param doCamera    boolean  -- *
---@param doPreload   boolean  -- *
function code.MeleeStartingUnitsUnknownRace(whichPlayer, startLoc, doHeroes, doCamera, doPreload) end

---
function code.MeleeStartingUnits() end

---
---@param whichRace   race     -- *
---@param whichPlayer player   -- *
---@param loc         location -- *
---@param doHeroes    boolean  -- *
function code.MeleeStartingUnitsForPlayer(whichRace, whichPlayer, loc, doHeroes) end

---
---@param num player -- *
---@param s1  string -- *
---@param s2  string -- *
---@param s3  string -- *
function code.PickMeleeAI(num, s1, s2, s3) end

---
function code.MeleeStartingAI() end

---
---@param targ unit -- *
function code.LockGuardPosition(targ) end

---
---@param playerIndex   integer -- *
---@param opponentIndex integer -- *
---@return boolean
function code.MeleePlayerIsOpponent(playerIndex, opponentIndex) end

---
---@param whichPlayer player -- *
---@return integer
function code.MeleeGetAllyStructureCount(whichPlayer) end

---
---@param whichPlayer player -- *
---@return integer
function code.MeleeGetAllyCount(whichPlayer) end

---
---@param whichPlayer player -- *
---@return integer
function code.MeleeGetAllyKeyStructureCount(whichPlayer) end

---
function code.MeleeDoDrawEnum() end

---
function code.MeleeDoVictoryEnum() end

---
---@param whichPlayer player -- *
function code.MeleeDoDefeat(whichPlayer) end

---
function code.MeleeDoDefeatEnum() end

---
---@param whichPlayer player -- *
function code.MeleeDoLeave(whichPlayer) end

---
function code.MeleeRemoveObservers() end

---
---@return force
function code.MeleeCheckForVictors() end

---
function code.MeleeCheckForLosersAndVictors() end

---
---@param whichPlayer player -- *
---@return string
function code.MeleeGetCrippledWarningMessage(whichPlayer) end

---
---@param whichPlayer player -- *
---@return string
function code.MeleeGetCrippledTimerMessage(whichPlayer) end

---
---@param whichPlayer player -- *
---@return string
function code.MeleeGetCrippledRevealedMessage(whichPlayer) end

---
---@param whichPlayer player  -- *
---@param expose      boolean -- *
function code.MeleeExposePlayer(whichPlayer, expose) end

---
function code.MeleeExposeAllPlayers() end

---
function code.MeleeCrippledPlayerTimeout() end

---
---@param whichPlayer player -- *
---@return boolean
function code.MeleePlayerIsCrippled(whichPlayer) end

---
function code.MeleeCheckForCrippledPlayers() end

---
---@param lostUnit unit -- *
function code.MeleeCheckLostUnit(lostUnit) end

---
---@param addedUnit unit -- *
function code.MeleeCheckAddedUnit(addedUnit) end

---
function code.MeleeTriggerActionConstructCancel() end

---
function code.MeleeTriggerActionUnitDeath() end

---
function code.MeleeTriggerActionUnitConstructionStart() end

---
function code.MeleeTriggerActionPlayerDefeated() end

---
function code.MeleeTriggerActionPlayerLeft() end

---
function code.MeleeTriggerActionAllianceChange() end

---
function code.MeleeTriggerTournamentFinishSoon() end

---
---@param whichPlayer player -- *
---@return boolean
function code.MeleeWasUserPlayer(whichPlayer) end

---
---@param multiplier integer -- *
function code.MeleeTournamentFinishNowRuleA(multiplier) end

---
function code.MeleeTriggerTournamentFinishNow() end

---
function code.MeleeInitVictoryDefeat() end

---
function code.CheckInitPlayerSlotAvailability() end

---
---@param whichPlayer player     -- *
---@param control     mapcontrol -- *
function code.SetPlayerSlotAvailable(whichPlayer, control) end

---
---@param teamCount integer -- *
function code.TeamInitPlayerSlots(teamCount) end

---
function code.MeleeInitPlayerSlots() end

---
function code.FFAInitPlayerSlots() end

---
function code.OneOnOneInitPlayerSlots() end

---
function code.InitGenericPlayerSlots() end

---
function code.SetDNCSoundsDawn() end

---
function code.SetDNCSoundsDusk() end

---
function code.SetDNCSoundsDay() end

---
function code.SetDNCSoundsNight() end

---
function code.InitDNCSounds() end

---
function code.InitBlizzardGlobals() end

---
function code.InitQueuedTriggers() end

---
function code.InitMapRects() end

---
function code.InitSummonableCaps() end

---
---@param whichItem item -- *
function code.UpdateStockAvailability(whichItem) end

---
function code.UpdateEachStockBuildingEnum() end

---
---@param iType  itemtype -- *
---@param iLevel integer  -- *
function code.UpdateEachStockBuilding(iType, iLevel) end

---
function code.PerformStockUpdates() end

---
function code.StartStockUpdates() end

---
function code.RemovePurchasedItem() end

---
function code.InitNeutralBuildings() end

---
function code.MarkGameStarted() end

---
function code.DetectGameStarted() end

---
function code.InitBlizzard() end

---
function code.RandomDistReset() end

---
---@param inID     integer -- *
---@param inChance integer -- *
function code.RandomDistAddItem(inID, inChance) end

---
---@return integer
function code.RandomDistChoose() end

---
---@param inUnit   unit    -- *
---@param inItemID integer -- *
---@return item
function code.UnitDropItem(inUnit, inItemID) end

---
---@param inWidget widget  -- *
---@param inItemID integer -- *
---@return item
function code.WidgetDropItem(inWidget, inItemID) end

return code
