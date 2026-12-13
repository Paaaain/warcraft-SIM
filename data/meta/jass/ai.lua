---@meta jass.ai

---@class jass.ai -- * common.ai
---@field ARCHMAGE                 integer @ 'Hamg'          -- *
---@field PALADIN                  integer @ 'Hpal'          -- *
---@field MTN_KING                 integer @ 'Hmkg'          -- *
---@field BLOOD_MAGE               integer @ 'Hblm'          -- *
---@field AVATAR                   integer @ 'AHav'          -- *
---@field BASH                     integer @ 'AHbh'          -- *
---@field THUNDER_BOLT             integer @ 'AHtb'          -- *
---@field THUNDER_CLAP             integer @ 'AHtc'          -- *
---@field DEVOTION_AURA            integer @ 'AHad'          -- *
---@field DIVINE_SHIELD            integer @ 'AHds'          -- *
---@field HOLY_BOLT                integer @ 'AHhb'          -- *
---@field RESURRECTION             integer @ 'AHre'          -- *
---@field BLIZZARD                 integer @ 'AHbz'          -- *
---@field BRILLIANCE_AURA          integer @ 'AHab'          -- *
---@field MASS_TELEPORT            integer @ 'AHmt'          -- *
---@field WATER_ELEMENTAL          integer @ 'AHwe'          -- *
---@field BANISH                   integer @ 'AHbn'          -- *
---@field FLAME_STRIKE             integer @ 'AHfs'          -- *
---@field SUMMON_PHOENIX           integer @ 'AHpx'          -- *
---@field SIPHON_MANA              integer @ 'AHdr'          -- *
---@field JAINA                    integer @ 'Hjai'          -- *
---@field MURADIN                  integer @ 'Hmbr'          -- *
---@field GARITHOS                 integer @ 'Hlgr'          -- *
---@field KAEL                     integer @ 'Hkal'          -- *
---@field COPTER                   integer @ 'hgyr'          -- *
---@field GYRO                     integer @ COPTER          -- *
---@field ELEMENTAL                integer @ 'hwat'          -- *
---@field FOOTMAN                  integer @ 'hfoo'          -- *
---@field FOOTMEN                  integer @ FOOTMAN         -- *
---@field GRYPHON                  integer @ 'hgry'          -- *
---@field KNIGHT                   integer @ 'hkni'          -- *
---@field MORTAR                   integer @ 'hmtm'          -- *
---@field PEASANT                  integer @ 'hpea'          -- *
---@field PRIEST                   integer @ 'hmpr'          -- *
---@field RIFLEMAN                 integer @ 'hrif'          -- *
---@field RIFLEMEN                 integer @ RIFLEMAN        -- *
---@field SORCERESS                integer @ 'hsor'          -- *
---@field TANK                     integer @ 'hmtt'          -- *
---@field STEAM_TANK               integer @ TANK            -- *
---@field ROCKET_TANK              integer @ 'hrtt'          -- *
---@field MILITIA                  integer @ 'hmil'          -- *
---@field SPELL_BREAKER            integer @ 'hspt'          -- *
---@field HUMAN_DRAGON_HAWK        integer @ 'hdhw'          -- *
---@field BLOOD_PRIEST             integer @ 'hbep'          -- *
---@field BLOOD_SORCERESS          integer @ 'hbes'          -- *
---@field BLOOD_PEASANT            integer @ 'nhew'          -- *
---@field AVIARY                   integer @ 'hgra'          -- *
---@field BARRACKS                 integer @ 'hbar'          -- *
---@field BLACKSMITH               integer @ 'hbla'          -- *
---@field CANNON_TOWER             integer @ 'hctw'          -- *
---@field CASTLE                   integer @ 'hcas'          -- *
---@field CHURCH                   integer @ 'htws'          -- *
---@field MAGE_TOWER               integer @ CHURCH          -- *
---@field GUARD_TOWER              integer @ 'hgtw'          -- *
---@field HOUSE                    integer @ 'hhou'          -- *
---@field HUMAN_ALTAR              integer @ 'halt'          -- *
---@field KEEP                     integer @ 'hkee'          -- *
---@field LUMBER_MILL              integer @ 'hlum'          -- *
---@field SANCTUM                  integer @ 'hars'          -- *
---@field ARCANE_SANCTUM           integer @ SANCTUM         -- *
---@field TOWN_HALL                integer @ 'htow'          -- *
---@field WATCH_TOWER              integer @ 'hwtw'          -- *
---@field WORKSHOP                 integer @ 'harm'          -- *
---@field ARCANE_VAULT             integer @ 'hvlt'          -- *
---@field ARCANE_TOWER             integer @ 'hatw'          -- *
---@field UPG_MELEE                integer @ 'Rhme'          -- *
---@field UPG_RANGED               integer @ 'Rhra'          -- *
---@field UPG_ARTILLERY            integer @ 'Rhaa'          -- *
---@field UPG_ARMOR                integer @ 'Rhar'          -- *
---@field UPG_GOLD                 integer @ 'Rhmi'          -- *
---@field UPG_MASONRY              integer @ 'Rhac'          -- *
---@field UPG_SIGHT                integer @ 'Rhss'          -- *
---@field UPG_DEFEND               integer @ 'Rhde'          -- *
---@field UPG_BREEDING             integer @ 'Rhan'          -- *
---@field UPG_PRAYING              integer @ 'Rhpt'          -- *
---@field UPG_SORCERY              integer @ 'Rhst'          -- *
---@field UPG_LEATHER              integer @ 'Rhla'          -- *
---@field UPG_GUN_RANGE            integer @ 'Rhri'          -- *
---@field UPG_WOOD                 integer @ 'Rhlh'          -- *
---@field UPG_SENTINEL             integer @ 'Rhse'          -- *
---@field UPG_SCATTER              integer @ 'Rhsr'          -- *
---@field UPG_BOMBS                integer @ 'Rhgb'          -- *
---@field UPG_HAMMERS              integer @ 'Rhhb'          -- *
---@field UPG_CONT_MAGIC           integer @ 'Rhss'          -- *
---@field UPG_FRAGS                integer @ 'Rhfs'          -- *
---@field UPG_TANK                 integer @ 'Rhrt'          -- *
---@field UPG_FLAK                 integer @ 'Rhfc'          -- *
---@field UPG_CLOUD                integer @ 'Rhcd'          -- *
---@field BLADE_MASTER             integer @ 'Obla'          -- *
---@field FAR_SEER                 integer @ 'Ofar'          -- *
---@field TAUREN_CHIEF             integer @ 'Otch'          -- *
---@field SHADOW_HUNTER            integer @ 'Oshd'          -- *
---@field GROM                     integer @ 'Ogrh'          -- *
---@field THRALL                   integer @ 'Othr'          -- *
---@field CRITICAL_STRIKE          integer @ 'AOcr'          -- *
---@field MIRROR_IMAGE             integer @ 'AOmi'          -- *
---@field BLADE_STORM              integer @ 'AOww'          -- *
---@field WIND_WALK                integer @ 'AOwk'          -- *
---@field CHAIN_LIGHTNING          integer @ 'AOcl'          -- *
---@field EARTHQUAKE               integer @ 'AOeq'          -- *
---@field FAR_SIGHT                integer @ 'AOfs'          -- *
---@field SPIRIT_WOLF              integer @ 'AOsf'          -- *
---@field ENDURANE_AURA            integer @ 'AOae'          -- *
---@field REINCARNATION            integer @ 'AOre'          -- *
---@field SHOCKWAVE                integer @ 'AOsh'          -- *
---@field WAR_STOMP                integer @ 'AOws'          -- *
---@field HEALING_WAVE             integer @ 'AOhw'          -- *
---@field HEX                      integer @ 'AOhx'          -- *
---@field SERPENT_WARD             integer @ 'AOsw'          -- *
---@field VOODOO                   integer @ 'AOvd'          -- *
---@field GUARDIAN                 integer @ 'oang'          -- *
---@field CATAPULT                 integer @ 'ocat'          -- *
---@field WITCH_DOCTOR             integer @ 'odoc'          -- *
---@field GRUNT                    integer @ 'ogru'          -- *
---@field HEAD_HUNTER              integer @ 'ohun'          -- *
---@field BERSERKER                integer @ 'otbk'          -- *
---@field KODO_BEAST               integer @ 'okod'          -- *
---@field PEON                     integer @ 'opeo'          -- *
---@field RAIDER                   integer @ 'orai'          -- *
---@field SHAMAN                   integer @ 'oshm'          -- *
---@field TAUREN                   integer @ 'otau'          -- *
---@field WYVERN                   integer @ 'owyv'          -- *
---@field BATRIDER                 integer @ 'otbr'          -- *
---@field SPIRIT_WALKER            integer @ 'ospw'          -- *
---@field SPIRIT_WALKER_M          integer @ 'ospm'          -- *
---@field ORC_ALTAR                integer @ 'oalt'          -- *
---@field ORC_BARRACKS             integer @ 'obar'          -- *
---@field BESTIARY                 integer @ 'obea'          -- *
---@field FORGE                    integer @ 'ofor'          -- *
---@field FORTRESS                 integer @ 'ofrt'          -- *
---@field GREAT_HALL               integer @ 'ogre'          -- *
---@field LODGE                    integer @ 'osld'          -- *
---@field STRONGHOLD               integer @ 'ostr'          -- *
---@field BURROW                   integer @ 'otrb'          -- *
---@field TOTEM                    integer @ 'otto'          -- *
---@field ORC_WATCH_TOWER          integer @ 'owtw'          -- *
---@field VOODOO_LOUNGE            integer @ 'ovln'          -- *
---@field UPG_ORC_MELEE            integer @ 'Rome'          -- *
---@field UPG_ORC_RANGED           integer @ 'Rora'          -- *
---@field UPG_ORC_ARTILLERY        integer @ 'Roaa'          -- *
---@field UPG_ORC_ARMOR            integer @ 'Roar'          -- *
---@field UPG_ORC_WAR_DRUMS        integer @ 'Rwdm'          -- *
---@field UPG_ORC_PILLAGE          integer @ 'Ropg'          -- *
---@field UPG_ORC_BERSERK          integer @ 'Robs'          -- *
---@field UPG_ORC_PULVERIZE        integer @ 'Rows'          -- *
---@field UPG_ORC_ENSNARE          integer @ 'Roen'          -- *
---@field UPG_ORC_VENOM            integer @ 'Rovs'          -- *
---@field UPG_ORC_DOCS             integer @ 'Rowd'          -- *
---@field UPG_ORC_SHAMAN           integer @ 'Rost'          -- *
---@field UPG_ORC_SPIKES           integer @ 'Rosp'          -- *
---@field UPG_ORC_BURROWS          integer @ 'Rorb'          -- *
---@field UPG_ORC_REGEN            integer @ 'Rotr'          -- *
---@field UPG_ORC_FIRE             integer @ 'Rolf'          -- *
---@field UPG_ORC_SWALKER          integer @ 'Rowt'          -- *
---@field UPG_ORC_BERSERKER        integer @ 'Robk'          -- *
---@field UPG_ORC_NAPTHA           integer @ 'Robf'          -- *
---@field UPG_ORC_CHAOS            integer @ 'Roch'          -- *
---@field OGRE_MAGI                integer @ 'nomg'          -- *
---@field ORC_DRAGON               integer @ 'nrwm'          -- *
---@field SAPPER                   integer @ 'ngsp'          -- *
---@field ZEPPLIN                  integer @ 'nzep'          -- *
---@field ZEPPELIN                 integer @ ZEPPLIN         -- *
---@field W2_WARLOCK               integer @ 'nw2w'          -- *
---@field PIG_FARM                 integer @ 'npgf'          -- *
---@field CHAOS_GRUNT              integer @ 'nchg'          -- *
---@field CHAOS_WARLOCK            integer @ 'nchw'          -- *
---@field CHAOS_RAIDER             integer @ 'nchr'          -- *
---@field CHAOS_PEON               integer @ 'ncpn'          -- *
---@field CHAOS_KODO               integer @ 'nckb'          -- *
---@field CHAOS_GROM               integer @ 'Opgh'          -- *
---@field CHAOS_BLADEMASTER        integer @ 'Nbbc'          -- *
---@field CHAOS_BURROW             integer @ 'ocbw'          -- *
---@field DEATH_KNIGHT             integer @ 'Udea'          -- *
---@field DREAD_LORD               integer @ 'Udre'          -- *
---@field LICH                     integer @ 'Ulic'          -- *
---@field CRYPT_LORD               integer @ 'Ucrl'          -- *
---@field MALGANIS                 integer @ 'Umal'          -- *
---@field TICHONDRIUS              integer @ 'Utic'          -- *
---@field PIT_LORD                 integer @ 'Npld'          -- *
---@field DETHEROC                 integer @ 'Udth'          -- *
---@field SLEEP                    integer @ 'AUsl'          -- *
---@field VAMP_AURA                integer @ 'AUav'          -- *
---@field CARRION_SWARM            integer @ 'AUcs'          -- *
---@field INFERNO                  integer @ 'AUin'          -- *
---@field DARK_RITUAL              integer @ 'AUdr'          -- *
---@field DEATH_DECAY              integer @ 'AUdd'          -- *
---@field FROST_ARMOR              integer @ 'AUfu'          -- *
---@field FROST_NOVA               integer @ 'AUfn'          -- *
---@field ANIM_DEAD                integer @ 'AUan'          -- *
---@field DEATH_COIL               integer @ 'AUdc'          -- *
---@field DEATH_PACT               integer @ 'AUdp'          -- *
---@field UNHOLY_AURA              integer @ 'AUau'          -- *
---@field CARRION_SCARAB           integer @ 'AUcb'          -- *
---@field IMPALE                   integer @ 'AUim'          -- *
---@field LOCUST_SWARM             integer @ 'AUls'          -- *
---@field THORNY_SHIELD            integer @ 'AUts'          -- *
---@field ABOMINATION              integer @ 'uabo'          -- *
---@field ACOLYTE                  integer @ 'uaco'          -- *
---@field BANSHEE                  integer @ 'uban'          -- *
---@field PIT_FIEND                integer @ 'ucry'          -- *
---@field CRYPT_FIEND              integer @ PIT_FIEND       -- *
---@field FROST_WYRM               integer @ 'ufro'          -- *
---@field GARGOYLE                 integer @ 'ugar'          -- *
---@field GARGOYLE_MORPH           integer @ 'ugrm'          -- *
---@field GHOUL                    integer @ 'ugho'          -- *
---@field MEAT_WAGON               integer @ 'umtw'          -- *
---@field NECRO                    integer @ 'unec'          -- *
---@field SKEL_WARRIOR             integer @ 'uske'          -- *
---@field SHADE                    integer @ 'ushd'          -- *
---@field UNDEAD_BARGE             integer @ 'uarb'          -- *
---@field OBSIDIAN_STATUE          integer @ 'uobs'          -- *
---@field OBS_STATUE               integer @ OBSIDIAN_STATUE -- *
---@field BLK_SPHINX               integer @ 'ubsp'          -- *
---@field UNDEAD_MINE              integer @ 'ugol'          -- *
---@field UNDEAD_ALTAR             integer @ 'uaod'          -- *
---@field BONEYARD                 integer @ 'ubon'          -- *
---@field GARG_SPIRE               integer @ 'ugsp'          -- *
---@field NECROPOLIS_1             integer @ 'unpl'          -- *
---@field NECROPOLIS_2             integer @ 'unp1'          -- *
---@field NECROPOLIS_3             integer @ 'unp2'          -- *
---@field SAC_PIT                  integer @ 'usap'          -- *
---@field CRYPT                    integer @ 'usep'          -- *
---@field SLAUGHTERHOUSE           integer @ 'uslh'          -- *
---@field DAMNED_TEMPLE            integer @ 'utod'          -- *
---@field ZIGGURAT_1               integer @ 'uzig'          -- *
---@field ZIGGURAT_2               integer @ 'uzg1'          -- *
---@field ZIGGURAT_FROST           integer @ 'uzg2'          -- *
---@field GRAVEYARD                integer @ 'ugrv'          -- *
---@field TOMB_OF_RELICS           integer @ 'utom'          -- *
---@field UPG_UNHOLY_STR           integer @ 'Rume'          -- *
---@field UPG_CR_ATTACK            integer @ 'Rura'          -- *
---@field UPG_UNHOLY_ARMOR         integer @ 'Ruar'          -- *
---@field UPG_CANNIBALIZE          integer @ 'Ruac'          -- *
---@field UPG_GHOUL_FRENZY         integer @ 'Rugf'          -- *
---@field UPG_FIEND_WEB            integer @ 'Ruwb'          -- *
---@field UPG_ABOM                 integer @ 'Ruab'          -- *
---@field UPG_STONE_FORM           integer @ 'Rusf'          -- *
---@field UPG_NECROS               integer @ 'Rune'          -- *
---@field UPG_BANSHEE              integer @ 'Ruba'          -- *
---@field UPG_MEAT_WAGON           integer @ 'Rump'          -- *
---@field UPG_WYRM_BREATH          integer @ 'Rufb'          -- *
---@field UPG_SKEL_LIFE            integer @ 'Rusl'          -- *
---@field UPG_SKEL_MASTERY         integer @ 'Rusm'          -- *
---@field UPG_EXHUME               integer @ 'Ruex'          -- *
---@field UPG_SACRIFICE            integer @ 'Rurs'          -- *
---@field UPG_ABOM_EXPL            integer @ 'Ruax'          -- *
---@field UPG_CR_ARMOR             integer @ 'Rucr'          -- *
---@field UPG_PLAGUE               integer @ 'Rupc'          -- *
---@field UPG_BLK_SPHINX           integer @ 'Rusp'          -- *
---@field UPG_BURROWING            integer @ 'Rubu'          -- *
---@field DEMON_HUNTER             integer @ 'Edem'          -- *
---@field DEMON_HUNTER_M           integer @ 'Edmm'          -- *
---@field KEEPER                   integer @ 'Ekee'          -- *
---@field MOON_CHICK               integer @ 'Emoo'          -- *
---@field MOON_BABE                integer @ MOON_CHICK      -- *
---@field MOON_HONEY               integer @ MOON_CHICK      -- *
---@field WARDEN                   integer @ 'Ewar'          -- *
---@field SYLVANUS                 integer @ 'Hvwd'          -- *
---@field CENARIUS                 integer @ 'Ecen'          -- *
---@field ILLIDAN                  integer @ 'Eevi'          -- *
---@field ILLIDAN_DEMON            integer @ 'Eevm'          -- *
---@field MAIEV                    integer @ 'Ewrd'          -- *
---@field FORCE_NATURE             integer @ 'AEfn'          -- *
---@field ENT_ROOTS                integer @ 'AEer'          -- *
---@field THORNS_AURA              integer @ 'AEah'          -- *
---@field TRANQUILITY              integer @ 'AEtq'          -- *
---@field EVASION                  integer @ 'AEev'          -- *
---@field IMMOLATION               integer @ 'AEim'          -- *
---@field MANA_BURN                integer @ 'AEmb'          -- *
---@field METAMORPHOSIS            integer @ 'AEme'          -- *
---@field SEARING_ARROWS           integer @ 'AHfa'          -- *
---@field SCOUT                    integer @ 'AEst'          -- *
---@field STARFALL                 integer @ 'AEsf'          -- *
---@field TRUESHOT                 integer @ 'AEar'          -- *
---@field BLINK                    integer @ 'AEbl'          -- *
---@field FAN_KNIVES               integer @ 'AEfk'          -- *
---@field SHADOW_TOUCH             integer @ 'AEsh'          -- *
---@field VENGEANCE                integer @ 'AEsv'          -- *
---@field WISP                     integer @ 'ewsp'          -- *
---@field ARCHER                   integer @ 'earc'          -- *
---@field DRUID_TALON              integer @ 'edot'          -- *
---@field DRUID_TALON_M            integer @ 'edtm'          -- *
---@field BALLISTA                 integer @ 'ebal'          -- *
---@field DRUID_CLAW               integer @ 'edoc'          -- *
---@field DRUID_CLAW_M             integer @ 'edcm'          -- *
---@field DRYAD                    integer @ 'edry'          -- *
---@field HIPPO                    integer @ 'ehip'          -- *
---@field HIPPO_RIDER              integer @ 'ehpr'          -- *
---@field HUNTRESS                 integer @ 'esen'          -- *
---@field CHIMAERA                 integer @ 'echm'          -- *
---@field ENT                      integer @ 'efon'          -- *
---@field MOUNTAIN_GIANT           integer @ 'emtg'          -- *
---@field FAERIE_DRAGON            integer @ 'efdr'          -- *
---@field HIGH_ARCHER              integer @ 'nhea'          -- *
---@field HIGH_FOOTMAN             integer @ 'hcth'          -- *
---@field HIGH_FOOTMEN             integer @ HIGH_FOOTMAN    -- *
---@field HIGH_SWORDMAN            integer @ 'hhes'          -- *
---@field DRAGON_HAWK              integer @ 'nws1'          -- *
---@field CORRUPT_TREANT           integer @ 'nenc'          -- *
---@field POISON_TREANT            integer @ 'nenp'          -- *
---@field PLAGUE_TREANT            integer @ 'nepl'          -- *
---@field SHANDRIS                 integer @ 'eshd'          -- *
---@field ANCIENT_LORE             integer @ 'eaoe'          -- *
---@field ANCIENT_WAR              integer @ 'eaom'          -- *
---@field ANCIENT_WIND             integer @ 'eaow'          -- *
---@field TREE_AGES                integer @ 'etoa'          -- *
---@field TREE_ETERNITY            integer @ 'etoe'          -- *
---@field TREE_LIFE                integer @ 'etol'          -- *
---@field ANCIENT_PROTECT          integer @ 'etrp'          -- *
---@field ELF_ALTAR                integer @ 'eate'          -- *
---@field BEAR_DEN                 integer @ 'edol'          -- *
---@field CHIMAERA_ROOST           integer @ 'edos'          -- *
---@field HUNTERS_HALL             integer @ 'edob'          -- *
---@field MOON_WELL                integer @ 'emow'          -- *
---@field ELF_MINE                 integer @ 'egol'          -- *
---@field DEN_OF_WONDERS           integer @ 'eden'          -- *
---@field ELF_FARM                 integer @ 'nefm'          -- *
---@field ELF_GUARD_TOWER          integer @ 'negt'          -- *
---@field HIGH_SKY                 integer @ 'negm'          -- *
---@field HIGH_EARTH               integer @ 'negf'          -- *
---@field HIGH_TOWER               integer @ 'negt'          -- *
---@field ELF_HIGH_BARRACKS        integer @ 'nheb'          -- *
---@field CORRUPT_LIFE             integer @ 'nctl'          -- *
---@field CORRUPT_WELL             integer @ 'ncmw'          -- *
---@field CORRUPT_PROTECTOR        integer @ 'ncap'          -- *
---@field CORRUPT_WAR              integer @ 'ncaw'          -- *
---@field UPG_STR_MOON             integer @ 'Resm'          -- *
---@field UPG_STR_WILD             integer @ 'Resw'          -- *
---@field UPG_MOON_ARMOR           integer @ 'Rema'          -- *
---@field UPG_HIDES                integer @ 'Rerh'          -- *
---@field UPG_ULTRAVISION          integer @ 'Reuv'          -- *
---@field UPG_BLESSING             integer @ 'Renb'          -- *
---@field UPG_SCOUT                integer @ 'Resc'          -- *
---@field UPG_GLAIVE               integer @ 'Remg'          -- *
---@field UPG_BOWS                 integer @ 'Reib'          -- *
---@field UPG_MARKSMAN             integer @ 'Remk'          -- *
---@field UPG_DRUID_TALON          integer @ 'Redt'          -- *
---@field UPG_DRUID_CLAW           integer @ 'Redc'          -- *
---@field UPG_ABOLISH              integer @ 'Resi'          -- *
---@field UPG_CHIM_ACID            integer @ 'Recb'          -- *
---@field UPG_HIPPO_TAME           integer @ 'Reht'          -- *
---@field UPG_BOLT                 integer @ 'Repd'          -- *
---@field UPG_MARK_CLAW            integer @ 'Reeb'          -- *
---@field UPG_MARK_TALON           integer @ 'Reec'          -- *
---@field UPG_HARD_SKIN            integer @ 'Rehs'          -- *
---@field UPG_RESIST_SKIN          integer @ 'Rers'          -- *
---@field UPG_WELL_SPRING          integer @ 'Rews'          -- *
---@field DEMON_GATE               integer @ 'ndmg'          -- *
---@field FELLHOUND                integer @ 'nfel'          -- *
---@field INFERNAL                 integer @ 'ninf'          -- *
---@field DOOMGUARD                integer @ 'nbal'          -- *
---@field SATYR                    integer @ 'nsty'          -- *
---@field TRICKSTER                integer @ 'nsat'          -- *
---@field SHADOWDANCER             integer @ 'nsts'          -- *
---@field SOULSTEALER              integer @ 'nstl'          -- *
---@field HELLCALLER               integer @ 'nsth'          -- *
---@field SKEL_ARCHER              integer @ 'nska'          -- *
---@field SKEL_MARKSMAN            integer @ 'nskm'          -- *
---@field SKEL_BURNING             integer @ 'nskf'          -- *
---@field SKEL_GIANT               integer @ 'nskg'          -- *
---@field FURBOLG                  integer @ 'nfrl'          -- *
---@field FURBOLG_TRACKER          integer @ 'nfrb'          -- *
---@field FURBOLG_SHAMAN           integer @ 'nfrs'          -- *
---@field FURBOLG_CHAMP            integer @ 'nfrg'          -- *
---@field FURBOLG_ELDER            integer @ 'nfre'          -- *
---@field NAGA_SORCERESS           integer @ 'Nngs'          -- *
---@field NAGA_VASHJ               integer @ 'Hvsh'          -- *
---@field NAGA_DRAGON              integer @ 'nsnp'          -- *
---@field NAGA_WITCH               integer @ 'nnsw'          -- *
---@field NAGA_SERPENT             integer @ 'nwgs'          -- *
---@field NAGA_HYDRA               integer @ 'nhyc'          -- *
---@field NAGA_SLAVE               integer @ 'nmpe'          -- *
---@field NAGA_SNAP_DRAGON         integer @ NAGA_DRAGON     -- *
---@field NAGA_COUATL              integer @ NAGA_SERPENT    -- *
---@field NAGA_SIREN               integer @ NAGA_WITCH      -- *
---@field NAGA_MYRMIDON            integer @ 'nmyr'          -- *
---@field NAGA_REAVER              integer @ 'nnmg'          -- *
---@field NAGA_TURTLE              integer @ NAGA_HYDRA      -- *
---@field NAGA_ROYAL               integer @ 'nnrg'          -- *
---@field NAGA_TEMPLE              integer @ 'nntt'          -- *
---@field NAGA_CORAL               integer @ 'nnfm'          -- *
---@field NAGA_SHRINE              integer @ 'nnsa'          -- *
---@field NAGA_SPAWNING            integer @ 'nnsg'          -- *
---@field NAGA_GUARDIAN            integer @ 'nntg'          -- *
---@field NAGA_ALTAR               integer @ 'nnad'          -- *
---@field UPG_NAGA_ARMOR           integer @ 'Rnam'          -- *
---@field UPG_NAGA_ATTACK          integer @ 'Rnat'          -- *
---@field UPG_NAGA_ABOLISH         integer @ 'Rnsi'          -- *
---@field UPG_SIREN                integer @ 'Rnsw'          -- *
---@field UPG_NAGA_ENSNARE         integer @ 'Rnen'          -- *
---@field M1                       integer @ 60              -- *
---@field M2                       integer @ 2*60            -- *
---@field M3                       integer @ 3*60            -- *
---@field M4                       integer @ 4*60            -- *
---@field M5                       integer @ 5*60            -- *
---@field M6                       integer @ 6*60            -- *
---@field M7                       integer @ 7*60            -- *
---@field M8                       integer @ 8*60            -- *
---@field M9                       integer @ 9*60            -- *
---@field M10                      integer @ 10*60           -- *
---@field M11                      integer @ 11*60           -- *
---@field M12                      integer @ 12*60           -- *
---@field M13                      integer @ 13*60           -- *
---@field M14                      integer @ 14*60           -- *
---@field M15                      integer @ 15*60           -- *
---@field EASY                     integer @ 1               -- *
---@field NORMAL                   integer @ 2               -- *
---@field HARD                     integer @ 3               -- *
---@field INSANE                   integer @ 4               -- *
---@field MELEE_NEWBIE             integer @ 1               -- *
---@field MELEE_NORMAL             integer @ 2               -- *
---@field MELEE_INSANE             integer @ 3               -- *
---@field ATTACK_CAPTAIN           integer @ 1               -- *
---@field DEFENSE_CAPTAIN          integer @ 2               -- *
---@field BOTH_CAPTAINS            integer @ 3               -- *
---@field BUILD_UNIT               integer @ 1               -- *
---@field BUILD_UPGRADE            integer @ 2               -- *
---@field BUILD_EXPAND             integer @ 3               -- *
---@field UPKEEP_TIER1             integer @ 50              -- *
---@field UPKEEP_TIER2             integer @ 80              -- *
---@field total_gold               integer @ 0               -- *
---@field total_wood               integer @ 0               -- *
---@field gold_buffer              integer @ 0               -- *
---@field difficulty               integer @ NORMAL          -- *
---@field exp_seen                 integer @ 0               -- *
---@field racial_farm              integer @ 'hhou'          -- *
---@field hero_id                  integer @ 'Hamg'          -- *
---@field hero_id2                 integer @ 'Hmkg'          -- *
---@field hero_id3                 integer @ 'Hpal'          -- *
---@field max_hero_level           integer @ 0               -- *
---@field harass_length            integer @ 0               -- *
---@field defense_length           integer @ 0               -- *
---@field build_length             integer @ 0               -- *
---@field campaign_gold_peons      integer @ 5               -- *
---@field campaign_wood_peons      integer @ 3               -- *
---@field campaign_basics_speed    integer @ 5               -- *
---@field min_creeps               integer @ -1              -- *
---@field max_creeps               integer @ -1              -- *
---@field harvest_town1            boolean @ true            -- *
---@field harvest_town2            boolean @ true            -- *
---@field harvest_town3            boolean @ true            -- *
---@field do_campaign_farms        boolean @ true            -- *
---@field two_heroes               boolean @ false           -- *
---@field allow_air_creeps         boolean @ false           -- *
---@field take_exp                 boolean @ false           -- *
---@field allow_signal_abort       boolean @ false           -- *
---@field ready_for_zeppelin       boolean @ true            -- *
---@field get_zeppelin             boolean @ false           -- *
---@field build_campaign_attackers boolean @ true            -- *
---@field do_debug_cheats          boolean @ false           -- *
---@field trace_on                 boolean @ true            -- *
---@field zep_next_wave            boolean @ false           -- *
---@field form_group_timeouts      boolean @ true            -- *
---@field skill                    integer[] @ null            -- *
---@field skills1                  integer[] @ null            -- *
---@field skills2                  integer[] @ null            -- *
---@field skills3                  integer[] @ null            -- *
---@field harass_qty               integer[] @ null            -- *
---@field harass_max               integer[] @ null            -- *
---@field harass_units             integer[] @ null            -- *
---@field defense_qty              integer[] @ null            -- *
---@field defense_units            integer[] @ null            -- *
---@field build_qty                integer[] @ null            -- *
---@field build_type               integer[] @ null            -- *
---@field build_item               integer[] @ null            -- *
---@field build_town               integer[] @ null            -- *
local ai = {}

---
---@param str string -- *
function ai.DebugS(str) end

---
---@param str string  -- *
---@param val integer -- *
function ai.DebugFI(str, val) end

---
---@param str string  -- *
---@param val integer -- *
function ai.DebugUnitID(str, val) end

---
---@param p   integer -- *
---@param str string  -- *
function ai.DisplayText(p, str) end

---
---@param p   integer -- *
---@param str string  -- *
---@param val integer -- *
function ai.DisplayTextI(p, str, val) end

---
---@param p   integer -- *
---@param str string  -- *
---@param v1  integer -- *
---@param v2  integer -- *
function ai.DisplayTextII(p, str, v1, v2) end

---
---@param p   integer -- *
---@param str string  -- *
---@param v1  integer -- *
---@param v2  integer -- *
---@param v3  integer -- *
function ai.DisplayTextIII(p, str, v1, v2, v3) end

---
---@return boolean
function ai.DoAiScriptDebug() end

---
---@return integer
function ai.GetAiPlayer() end

---
---@return integer
function ai.GetHeroId() end

---
---@return integer
function ai.GetHeroLevelAI() end

---
---@param unitid integer -- *
---@return integer
function ai.GetUnitCount(unitid) end

---
---@param p      player  -- *
---@param unitid integer -- *
---@return integer
function ai.GetPlayerUnitTypeCount(p, unitid) end

---
---@param unitid integer -- *
---@return integer
function ai.GetUnitCountDone(unitid) end

---
---@param id integer -- *
---@param tn integer -- *
---@param dn boolean -- *
---@return integer
function ai.GetTownUnitCount(id, tn, dn) end

---
---@param unitid integer -- *
---@return integer
function ai.GetUnitGoldCost(unitid) end

---
---@param unitid integer -- *
---@return integer
function ai.GetUnitWoodCost(unitid) end

---
---@param unitid integer -- *
---@return integer
function ai.GetUnitBuildTime(unitid) end

---
---@return integer
function ai.GetMinesOwned() end

---
---@return integer
function ai.GetGoldOwned() end

---
---@return integer
function ai.TownWithMine() end

---
---@param townid integer -- *
---@return boolean
function ai.TownHasMine(townid) end

---
---@param townid integer -- *
---@return boolean
function ai.TownHasHall(townid) end

---
---@param id integer -- *
---@return integer
function ai.GetUpgradeLevel(id) end

---
---@param id integer -- *
---@return integer
function ai.GetUpgradeGoldCost(id) end

---
---@param id integer -- *
---@return integer
function ai.GetUpgradeWoodCost(id) end

---
---@return integer
function ai.GetNextExpansion() end

---
---@return unit
function ai.GetMegaTarget() end

---
---@param p player -- *
---@return unit
function ai.GetBuilding(p) end

---
---@return integer
function ai.GetEnemyPower() end

---
---@param id unit -- *
function ai.SetAllianceTarget(id) end

---
---@return unit
function ai.GetAllianceTarget() end

---
---@param qty  integer -- *
---@param id   integer -- *
---@param town integer -- *
---@return boolean
function ai.SetProduce(qty, id, town) end

---
---@param unitid unit -- *
function ai.Unsummon(unitid) end

---
---@param peon unit    -- *
---@param id   integer -- *
---@return boolean
function ai.SetExpansion(peon, id) end

---
---@param id integer -- *
---@return boolean
function ai.SetUpgrade(id) end

---
---@param func code -- *
function ai.SetHeroLevels(func) end

---
---@param state boolean -- *
function ai.SetNewHeroes(state) end

---
function ai.PurchaseZeppelin() end

---
---@param qty  integer -- *
---@param a    integer -- *
---@param b    integer -- *
---@param make integer -- *
---@return boolean
function ai.MergeUnits(qty, a, b, make) end

---
---@param qty integer -- *
---@param id  integer -- *
---@return boolean
function ai.ConvertUnits(qty, id) end

---
function ai.SetCampaignAI() end

---
function ai.SetMeleeAI() end

---
---@param state boolean -- *
function ai.SetTargetHeroes(state) end

---
---@param state boolean -- *
function ai.SetPeonsRepair(state) end

---
---@param state boolean -- *
function ai.SetRandomPaths(state) end

---
---@param state boolean -- *
function ai.SetDefendPlayer(state) end

---
---@param state boolean -- *
function ai.SetHeroesFlee(state) end

---
---@param state boolean -- *
function ai.SetHeroesBuyItems(state) end

---
---@param state boolean -- *
function ai.SetWatchMegaTargets(state) end

---
---@param state boolean -- *
function ai.SetIgnoreInjured(state) end

---
---@param state boolean -- *
function ai.SetHeroesTakeItems(state) end

---
---@param state boolean -- *
function ai.SetUnitsFlee(state) end

---
---@param state boolean -- *
function ai.SetGroupsFlee(state) end

---
---@param state boolean -- *
function ai.SetSlowChopping(state) end

---
---@param allow boolean -- *
function ai.SetCaptainChanges(allow) end

---
---@param state boolean -- *
function ai.SetSmartArtillery(state) end

---
---@param qty integer -- *
function ai.SetReplacementCount(qty) end

---
---@param allow boolean -- *
function ai.GroupTimedLife(allow) end

---
function ai.RemoveInjuries() end

---
function ai.RemoveSiege() end

---
function ai.InitAssault() end

---
---@param qty integer -- *
---@param id  integer -- *
---@return boolean
function ai.AddAssault(qty, id) end

---
---@param qty integer -- *
---@param id  integer -- *
---@return boolean
function ai.AddDefenders(qty, id) end

---
---@param min       integer -- *
---@param max       integer -- *
---@param flyers_ok boolean -- *
---@return unit
function ai.GetCreepCamp(min, max, flyers_ok) end

---
function ai.StartGetEnemyBase() end

---
---@return boolean
function ai.WaitGetEnemyBase() end

---
---@return unit
function ai.GetEnemyBase() end

---
---@return unit
function ai.GetExpansionFoe() end

---
---@return unit
function ai.GetEnemyExpansion() end

---
---@return integer
function ai.GetExpansionX() end

---
---@return integer
function ai.GetExpansionY() end

---
---@param x real -- *
---@param y real -- *
function ai.SetStagePoint(x, y) end

---
---@param target unit -- *
function ai.AttackMoveKill(target) end

---
---@param x integer -- *
---@param y integer -- *
function ai.AttackMoveXY(x, y) end

---
---@param x integer -- *
---@param y integer -- *
function ai.LoadZepWave(x, y) end

---
---@param id         player  -- *
---@param check_full boolean -- *
---@return boolean
function ai.SuicidePlayer(id, check_full) end

---
---@param id         player  -- *
---@param check_full boolean -- *
---@return boolean
function ai.SuicidePlayerUnits(id, check_full) end

---
---@param attack_captain boolean -- *
---@return boolean
function ai.CaptainInCombat(attack_captain) end

---
---@param target unit -- *
---@return boolean
function ai.IsTowered(target) end

---
function ai.ClearHarvestAI() end

---
---@param town  integer -- *
---@param peons integer -- *
function ai.HarvestGold(town, peons) end

---
---@param town  integer -- *
---@param peons integer -- *
function ai.HarvestWood(town, peons) end

---
---@return unit
function ai.GetExpansionPeon() end

---
function ai.StopGathering() end

---
---@param id integer -- *
---@param x  real    -- *
---@param y  real    -- *
function ai.AddGuardPost(id, x, y) end

---
function ai.FillGuardPosts() end

---
function ai.ReturnGuardPosts() end

---
function ai.CreateCaptains() end

---
---@param which integer -- *
---@param x     real    -- *
---@param y     real    -- *
function ai.SetCaptainHome(which, x, y) end

---
function ai.ResetCaptainLocs() end

---
---@param x real -- *
---@param y real -- *
function ai.ShiftTownSpot(x, y) end

---
---@param x real -- *
---@param y real -- *
function ai.TeleportCaptain(x, y) end

---
function ai.ClearCaptainTargets() end

---
---@param x real -- *
---@param y real -- *
function ai.CaptainAttack(x, y) end

---
---@param id player -- *
function ai.CaptainVsUnits(id) end

---
---@param id player -- *
function ai.CaptainVsPlayer(id) end

---
function ai.CaptainGoHome() end

---
---@return boolean
function ai.CaptainIsHome() end

---
---@return boolean
function ai.CaptainIsFull() end

---
---@return boolean
function ai.CaptainIsEmpty() end

---
---@return integer
function ai.CaptainGroupSize() end

---
---@return integer
function ai.CaptainReadiness() end

---
---@return boolean
function ai.CaptainRetreating() end

---
---@return integer
function ai.CaptainReadinessHP() end

---
---@return integer
function ai.CaptainReadinessMa() end

---
---@return boolean
function ai.CaptainAtGoal() end

---
---@return boolean
function ai.CreepsOnMap() end

---
---@param count  integer -- *
---@param unitid integer -- *
function ai.SuicideUnit(count, unitid) end

---
---@param ct  integer -- *
---@param uid integer -- *
---@param pid integer -- *
function ai.SuicideUnitEx(ct, uid, pid) end

---
---@param func code -- *
function ai.StartThread(func) end

---
---@param seconds real -- *
function ai.Sleep(seconds) end

---
---@param id unit -- *
---@return boolean
function ai.UnitAlive(id) end

---
---@param id unit -- *
---@return boolean
function ai.UnitInvis(id) end

---
---@param unitid integer -- *
---@return integer
function ai.IgnoredUnits(unitid) end

---
---@return boolean
function ai.TownThreatened() end

---
function ai.DisablePathing() end

---
function ai.SetAmphibious() end

---
---@return integer
function ai.CommandsWaiting() end

---
---@return integer
function ai.GetLastCommand() end

---
---@return integer
function ai.GetLastData() end

---
function ai.PopLastCommand() end

---
---@return integer
function ai.MeleeDifficulty() end

---
---@param slot integer -- *
---@return player
function ai.PlayerEx(slot) end

---
---@param message string -- *
function ai.Trace(message) end

---
---@param message string  -- *
---@param val     integer -- *
function ai.TraceI(message, val) end

---
---@param message string  -- *
---@param v1      integer -- *
---@param v2      integer -- *
function ai.TraceII(message, v1, v2) end

---
---@param message string  -- *
---@param v1      integer -- *
---@param v2      integer -- *
---@param v3      integer -- *
function ai.TraceIII(message, v1, v2, v3) end

---
function ai.InitAI() end

---
---@param heroes  code -- *
---@param peons   code -- *
---@param attacks code -- *
function ai.StandardAI(heroes, peons, attacks) end

---
---@param A integer -- *
---@param B integer -- *
---@return integer
function ai.Min(A, B) end

---
---@param A integer -- *
---@param B integer -- *
---@return integer
function ai.Max(A, B) end

---
function ai.SetZepNextWave() end

---
---@param seconds integer -- *
function ai.SuicideSleep(seconds) end

---
---@return integer
function ai.WaitForSignal() end

---
---@param count integer -- *
function ai.SetWoodPeons(count) end

---
---@param count integer -- *
function ai.SetGoldPeons(count) end

---
---@param harvest boolean -- *
function ai.SetHarvestLumber(harvest) end

---
---@param state boolean -- *
function ai.SetFormGroupTimeouts(state) end

---
---@param state boolean -- *
function ai.DoCampaignFarms(state) end

---
---@return unit
function ai.GetMinorCreep() end

---
---@return unit
function ai.GetMajorCreep() end

---
---@return integer
function ai.GetGold() end

---
---@return integer
function ai.GetWood() end

---
function ai.InitBuildArray() end

---
function ai.InitAssaultGroup() end

---
function ai.InitDefenseGroup() end

---
function ai.InitMeleeGroup() end

---
function ai.PrepFullSuicide() end

---
---@param easy integer -- *
---@param med  integer -- *
---@param hard integer -- *
function ai.SetReplacements(easy, med, hard) end

---
---@param func code -- *
function ai.StartTownBuilder(func) end

---
---@param t      integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
---@param town   integer -- *
function ai.SetBuildAll(t, qty, unitid, town) end

---
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SetBuildUnit(qty, unitid) end

---
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SetBuildNext(qty, unitid) end

---
---@param easy   integer -- *
---@param med    integer -- *
---@param hard   integer -- *
---@param unitid integer -- *
function ai.SetBuildUnitEx(easy, med, hard, unitid) end

---
---@param town   integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SecondaryTown(town, qty, unitid) end

---
---@param town   integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SecTown(town, qty, unitid) end

---
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SetBuildUpgr(qty, unitid) end

---
---@param easy   integer -- *
---@param med    integer -- *
---@param hard   integer -- *
---@param unitid integer -- *
function ai.SetBuildUpgrEx(easy, med, hard, unitid) end

---
---@param qty    integer -- *
---@param unitid integer -- *
function ai.SetBuildExpa(qty, unitid) end

---
---@param level integer -- *
---@param upgid integer -- *
---@return boolean
function ai.StartUpgrade(level, upgid) end

---
---@param unitid integer -- *
function ai.BuildFactory(unitid) end

---
---@param unitid integer -- *
---@return boolean
function ai.HallsCompleted(unitid) end

---
---@param townid integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
function ai.GuardSecondary(townid, qty, unitid) end

---
---@param unitid    integer -- *
---@param only_done boolean -- *
---@param townid    integer -- *
---@return integer
function ai.GetUnitCountEx(unitid, only_done, townid) end

---
---@param unitid    integer -- *
---@param only_done boolean -- *
---@param townid    integer -- *
---@return integer
function ai.TownCountEx(unitid, only_done, townid) end

---
---@param base integer -- *
---@return integer
function ai.TownCountDone(base) end

---
---@param base integer -- *
---@return integer
function ai.TownCount(base) end

---
---@param build_it boolean -- *
---@param unitid   integer -- *
function ai.BasicExpansion(build_it, unitid) end

---
---@param baseid integer -- *
---@param newid  integer -- *
function ai.UpgradeAll(baseid, newid) end

---
---@param base   integer -- *
---@param townid integer -- *
---@return integer
function ai.TownCountTown(base, townid) end

---
---@param food   integer -- *
---@param weak   boolean -- *
---@param id1    integer -- *
---@param use1   integer -- *
---@param strong boolean -- *
---@param id2    integer -- *
---@param use2   integer -- *
function ai.FoodPool(food, weak, id1, use1, strong, id2, use2) end

---
---@param townid integer -- *
---@param unitid integer -- *
function ai.MeleeTownHall(townid, unitid) end

---
---@param unitid integer -- *
---@param qty    integer -- *
function ai.WaitForUnits(unitid, qty) end

---
---@param ask_qty integer -- *
---@param unitid  integer -- *
---@param town    integer -- *
---@return boolean
function ai.StartUnit(ask_qty, unitid, town) end

---
---@param towns  integer -- *
---@param townid integer -- *
function ai.WaitForTown(towns, townid) end

---
---@param qty  integer -- *
---@param hall integer -- *
---@return boolean
function ai.StartExpansion(qty, hall) end

---
function ai.OneBuildLoop() end

---
---@param base   real -- *
---@param spread real -- *
function ai.StaggerSleep(base, spread) end

---
function ai.BuildLoop() end

---
function ai.StartBuildLoop() end

---
---@param seconds integer -- *
function ai.SetInitialWave(seconds) end

---
---@param seconds integer -- *
function ai.AddSleepSeconds(seconds) end

---
function ai.SleepForever() end

---
function ai.PlayGame() end

---
---@param unitid integer -- *
function ai.ConvertNeeds(unitid) end

---
---@param desire integer -- *
---@param unitid integer -- *
function ai.Conversions(desire, unitid) end

---
---@param qty    integer -- *
---@param max    integer -- *
---@param unitid integer -- *
function ai.SetAssaultGroup(qty, max, unitid) end

---
---@param e1 integer -- *
---@param m1 integer -- *
---@param h1 integer -- *
---@param u1 integer -- *
---@param e2 integer -- *
---@param m2 integer -- *
---@param h2 integer -- *
---@param u2 integer -- *
---@param e3 integer -- *
---@param m3 integer -- *
---@param h3 integer -- *
---@param u3 integer -- *
function ai.Interleave3(e1, m1, h1, u1, e2, m2, h2, u2, e3, m3, h3, u3) end

---
---@param unitid integer -- *
function ai.SetMeleeGroup(unitid) end

---
---@param level  integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
function ai.CampaignDefender(level, qty, unitid) end

---
---@param easy   integer -- *
---@param med    integer -- *
---@param hard   integer -- *
---@param unitid integer -- *
function ai.CampaignDefenderEx(easy, med, hard, unitid) end

---
---@param level  integer -- *
---@param qty    integer -- *
---@param unitid integer -- *
function ai.CampaignAttacker(level, qty, unitid) end

---
---@param easy   integer -- *
---@param med    integer -- *
---@param hard   integer -- *
---@param unitid integer -- *
function ai.CampaignAttackerEx(easy, med, hard, unitid) end

---
---@param seconds   integer -- *
---@param testReady boolean -- *
function ai.FormGroup(seconds, testReady) end

---
---@param unitid integer -- *
---@return integer
function ai.WavePrepare(unitid) end

---
---@return integer
function ai.PrepTime() end

---
---@param seconds integer -- *
---@return boolean
function ai.PrepSuicideOnPlayer(seconds) end

---
function ai.SleepUntilAtGoal() end

---
function ai.SleepInCombat() end

---
---@param x integer -- *
---@param y integer -- *
function ai.AttackMoveXYA(x, y) end

---
function ai.SuicideOnPlayerWave() end

---
---@param standard boolean -- *
---@param bldgs    boolean -- *
---@param seconds  integer -- *
---@param p        player  -- *
---@param x        integer -- *
---@param y        integer -- *
function ai.CommonSuicideOnPlayer(standard, bldgs, seconds, p, x, y) end

---
---@param seconds integer -- *
---@param p       player  -- *
function ai.SuicideOnPlayer(seconds, p) end

---
---@param seconds integer -- *
---@param p       player  -- *
function ai.SuicideOnUnits(seconds, p) end

---
---@param seconds integer -- *
---@param p       player  -- *
---@param x       integer -- *
---@param y       integer -- *
function ai.SuicideOnPoint(seconds, p, x, y) end

---
---@param seconds integer -- *
---@param p       player  -- *
function ai.SuicideUntilSignal(seconds, p) end

---
---@param easy   integer -- *
---@param med    integer -- *
---@param hard   integer -- *
---@param unitid integer -- *
function ai.SuicideOnce(easy, med, hard, unitid) end

---
---@param unitid integer -- *
function ai.SuicideUnitA(unitid) end

---
---@param unitid   integer -- *
---@param playerid integer -- *
function ai.SuicideUnitB(unitid, playerid) end

---
---@param u1 integer -- *
---@param u2 integer -- *
---@param u3 integer -- *
---@param u4 integer -- *
---@param u5 integer -- *
---@param u6 integer -- *
---@param u7 integer -- *
---@param u8 integer -- *
---@param u9 integer -- *
---@param uA integer -- *
function ai.SuicideUnits(u1, u2, u3, u4, u5, u6, u7, u8, u9, uA) end

---
---@param playerid integer -- *
---@param u1       integer -- *
---@param u2       integer -- *
---@param u3       integer -- *
---@param u4       integer -- *
---@param u5       integer -- *
---@param u6       integer -- *
---@param u7       integer -- *
---@param u8       integer -- *
---@param u9       integer -- *
---@param uA       integer -- *
function ai.SuicideUnitsEx(playerid, u1, u2, u3, u4, u5, u6, u7, u8, u9, uA) end

---
---@param easy integer -- *
---@param med  integer -- *
---@param hard integer -- *
---@param p    player  -- *
function ai.SuicideOnPlayerEx(easy, med, hard, p) end

---
---@param easy integer -- *
---@param med  integer -- *
---@param hard integer -- *
---@param p    player  -- *
function ai.SuicideOnUnitsEx(easy, med, hard, p) end

---
---@param easy integer -- *
---@param med  integer -- *
---@param hard integer -- *
---@param p    player  -- *
---@param x    integer -- *
---@param y    integer -- *
function ai.SuicideOnPointEx(easy, med, hard, p, x, y) end

---
---@param seconds integer -- *
---@param p       player  -- *
function ai.ForeverSuicideOnPlayer(seconds, p) end

---
---@param target unit    -- *
---@param reform boolean -- *
function ai.CommonSleepUntilTargetDead(target, reform) end

---
---@param target unit -- *
function ai.SleepUntilTargetDead(target) end

---
---@param target unit -- *
function ai.ReformUntilTargetDead(target) end

---
---@param target unit -- *
function ai.AttackMoveKillA(target) end

---
function ai.MinorCreepAttack() end

---
function ai.MajorCreepAttack() end

---
function ai.CreepAttackEx() end

---
function ai.AnyPlayerAttack() end

---
function ai.ExpansionAttack() end

---
function ai.AddSiege() end

---
---@param whichPlayer player -- *
---@return integer
function ai.GetAllyCount(whichPlayer) end

---
---@param needs_exp boolean -- *
---@param has_siege boolean -- *
---@param major_ok  boolean -- *
---@param air_units boolean -- *
function ai.SingleMeleeAttack(needs_exp, has_siege, major_ok, air_units) end

---
function ai.GetZeppelin() end

---
---@return integer
function ai.FoodUsed() end

---
---@return integer
function ai.FoodCap() end

---
---@return integer
function ai.FoodSpace() end

---
---@param base integer -- *
---@return integer
function ai.FoodAvail(base) end

---
function ai.BuildAttackers() end

---
function ai.BuildDefenders() end

---
function ai.CampaignBasicsA() end

---
function ai.CampaignBasics() end

---
---@param farms  integer -- *
---@param heroes code    -- *
function ai.CampaignAI(farms, heroes) end

---
function ai.UnsummonAll() end

---
---@return integer
function ai.SkillArrays() end

---
---@param index integer -- *
---@param id    integer -- *
function ai.SetSkillArray(index, id) end

---
function ai.AwaitMeleeHeroes() end

---
---@param raceid race -- *
---@return integer
function ai.PickMeleeHero(raceid) end

return ai
