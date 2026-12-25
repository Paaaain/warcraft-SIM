#![allow(unsafe_code)]

//! State and host bridge behind the `jass_vm` Lua module.
//!
//! Lua owns a userdata containing one [`Bridge`]. Calls from JASS natives
//! go back into Lua through a hook function stored in the Lua registry;
//! the adapter can therefore forward SIM natives and turn JASS `code`
//! values into Lua callbacks.

use std::cell::{Cell, RefCell};
use std::collections::{BTreeMap, HashMap, HashSet};
use std::ffi::{c_int, c_void};
use std::rc::Rc;

use jass_vm::{Engine, HandleAllocator, Rng, SourceFile, Value};
use ow3_jass::ast::{
    BinaryOperator, Call, Declaration, Expression, ExpressionKind, Function, Native, Script,
    Statement, StatementKind, UnaryOperator,
};
use ow3_jass::check::Program;
use ow3_jass::vm::RuntimeError;

use crate::ffi::*;

const RESERVED_NATIVES: &[&str] = &["ExecuteFunc", "TriggerSleepAction"];
const MUSIC_STATE_ID: u32 = 0xFFFF_0001;
const CINE_FILTER_STATE_ID: u32 = 0xFFFF_0002;
const MULTIBOARD_SUPPRESS_ID: u32 = 0xFFFF_0003;
const START_LOC_STATE_ID: u32 = 0xFFFF_0004;
const META_STATE_ID: u32 = 0xFFFF_0005;
const CAMPAIGN_STATE_ID: u32 = 0xFFFF_0006;
const META_UI_STATE_ID: u32 = 0xFFFF_0007;
const WORLD_STATE_ID: u32 = 0xFFFF_0008;
const GAME_SETTINGS_ID: u32 = 0xFFFF_0009;
const CAMERA_STATE_ID: u32 = 0xFFFF_000A;
const PLAYER_STATE_ID: u32 = 0xFFFF_000B;
const CAMERA_SETUP_STATE_ID: u32 = 0xFFFF_000C;
const PING_STATE_ID: u32 = 0xFFFF_000D;
const BRIDGE_STATEFUL_NATIVES: &[&str] = &[
    "SetRandomSeed",
    "GetRandomInt",
    "GetRandomReal",
    "GetGameSpeed",
    "SetGameSpeed",
    "GetGameDifficulty",
    "SetGameDifficulty",
    "PauseGame",
    "EndGame",
    "IsGameTypeSupported",
    "SetGameTypeSupported",
    "UnitPoolAddUnitType",
    "UnitPoolRemoveUnitType",
    "ItemPoolAddItemType",
    "ItemPoolRemoveItemType",
    "SaveGameExists",
    "LoadGame",
    "SaveGameCache",
    "ReloadGameCachesFromDisk",
    "ReloadGame",
    "GetGamePlacement",
    "SetGamePlacement",
    "GetTournamentFinishSoonTimeRemaining",
    "GetGameTypeSelected",
    "GetIntegerGameState",
    "GetFloatGameState",
    "GetTimeOfDayScale",
    "SuspendTimeOfDay",
    "SetIntegerGameState",
    "SetFloatGameState",
    "SetTimeOfDayScale",
    "GroupAddUnit",
    "GroupRemoveUnit",
    "GroupClear",
    "IsUnitInGroup",
    "ForceAddPlayer",
    "ForceRemovePlayer",
    "ForceClear",
    "IsPlayerInForce",
    "RegionAddCell",
    "RegionClearCell",
    "IsPointInRegion",
    "GetRectMinX",
    "GetRectMinY",
    "GetRectMaxX",
    "GetRectMaxY",
    "GetRectCenterX",
    "GetRectCenterY",
    "SetRect",
    "MoveRectTo",
    "RegionAddRect",
    "RegionClearRect",
    "GetLocationX",
    "GetLocationY",
    "GetLocationZ",
    "MoveLocation",
    "IsLocationInRegion",
    "RegionAddCellAtLoc",
    "RegionClearCellAtLoc",
    "MoveRectToLoc",
    "SetRectFromLoc",
    "TimerDialogSetTitle",
    "TimerDialogSetTitleColor",
    "TimerDialogSetTimeColor",
    "TimerDialogSetSpeed",
    "TimerDialogSetRealTimeRemaining",
    "TimerDialogDisplay",
    "IsTimerDialogDisplayed",
    "QuestSetTitle",
    "QuestSetDescription",
    "QuestSetIconPath",
    "QuestSetRequired",
    "QuestSetCompleted",
    "QuestSetFailed",
    "QuestSetDiscovered",
    "QuestSetEnabled",
    "IsQuestCompleted",
    "IsQuestFailed",
    "IsQuestDiscovered",
    "IsQuestEnabled",
    "IsQuestRequired",
    "QuestItemSetCompleted",
    "QuestItemSetDescription",
    "IsQuestItemCompleted",
    "DialogSetMessage",
    "DialogDisplay",
    "DefeatConditionSetDescription",
    "FogModifierStart",
    "FogModifierStop",
    "ShowImage",
    "SetImagePosition",
    "SetImageColor",
    "SetImageRender",
    "SetImageRenderAlways",
    "SetImageAboveWater",
    "SetImageType",
    "SetImageConstantHeight",
    "SetUbersplatRender",
    "SetUbersplatRenderAlways",
    "ShowUbersplat",
    "ResetUbersplat",
    "FinishUbersplat",
    "MoveLightning",
    "MoveLightningEx",
    "SetLightningColor",
    "GetLightningColorA",
    "GetLightningColorB",
    "GetLightningColorG",
    "GetLightningColorR",
    "IsLeaderboardDisplayed",
    "LeaderboardAddItem",
    "LeaderboardClear",
    "LeaderboardDisplay",
    "LeaderboardGetItemCount",
    "LeaderboardGetLabelText",
    "LeaderboardGetPlayerIndex",
    "LeaderboardHasPlayerItem",
    "LeaderboardRemoveItem",
    "LeaderboardRemovePlayerItem",
    "LeaderboardSetItemLabel",
    "LeaderboardSetItemLabelColor",
    "LeaderboardSetItemStyle",
    "LeaderboardSetItemValue",
    "LeaderboardSetItemValueColor",
    "LeaderboardSetLabel",
    "LeaderboardSetLabelColor",
    "LeaderboardSetSizeByItemCount",
    "LeaderboardSetStyle",
    "LeaderboardSetValueColor",
    "LeaderboardSortItemsByLabel",
    "LeaderboardSortItemsByPlayer",
    "LeaderboardSortItemsByValue",
    "SetTextTagText",
    "SetTextTagPos",
    "SetTextTagColor",
    "SetTextTagVelocity",
    "SetTextTagVisibility",
    "SetTextTagFadepoint",
    "EnableWeatherEffect",
    "PlayMusic",
    "PlayMusicEx",
    "StopMusic",
    "ResumeMusic",
    "SetMusicVolume",
    "SetMusicPlayPosition",
    "SetThematicMusicPlayPosition",
    "PlayThematicMusic",
    "PlayThematicMusicEx",
    "EndThematicMusic",
    "ClearMapMusic",
    "SetMapMusic",
    "DisplayCineFilter",
    "IsCineFilterDisplayed",
    "SetCineFilterTexture",
    "SetCineFilterBlendMode",
    "SetCineFilterTexMapFlags",
    "SetCineFilterDuration",
    "SetCineFilterStartColor",
    "SetCineFilterEndColor",
    "SetCineFilterStartUV",
    "SetCineFilterEndUV",
    "SetSoundVolume",
    "SetSoundChannel",
    "SetSoundPitch",
    "SetSoundPosition",
    "SetSoundDistances",
    "SetSoundDistanceCutoff",
    "SetSoundConeAngles",
    "SetSoundConeOrientation",
    "SetSoundVelocity",
    "SetSoundParamsFromLabel",
    "SetSoundDuration",
    "GetSoundDuration",
    "RegisterStackedSound",
    "UnregisterStackedSound",
    "AttachSoundToUnit",
    "GetSoundIsLoading",
    "GetSoundFileDuration",
    "MultiboardSetTitleText",
    "MultiboardSetTitleTextColor",
    "MultiboardGetRowCount",
    "MultiboardGetColumnCount",
    "MultiboardGetTitleText",
    "MultiboardDisplay",
    "IsMultiboardDisplayed",
    "MultiboardMinimize",
    "IsMultiboardMinimized",
    "MultiboardSetRowCount",
    "MultiboardSetColumnCount",
    "MultiboardClear",
    "MultiboardSetItemStyle",
    "MultiboardSetItemValue",
    "MultiboardSetItemIcon",
    "MultiboardSetItemWidth",
    "MultiboardSetItemValueColor",
    "MultiboardSetItemsStyle",
    "MultiboardSetItemsValue",
    "MultiboardSetItemsIcon",
    "MultiboardSetItemsWidth",
    "MultiboardSetItemsValueColor",
    "DefineStartLocation",
    "DefineStartLocationLoc",
    "GetStartLocationX",
    "GetStartLocationY",
    "SetStartLocPrioCount",
    "SetStartLocPrio",
    "GetStartLocPrioSlot",
    "GetStartLocPrio",
    "SetMapDescription",
    "SetTutorialCleared",
    "DisableRestartMission",
    "SetMapFlag",
    "IsMapFlagSet",
    "SetPlayers",
    "SetTeams",
    "GetPlayers",
    "GetTeams",
    "SetCampaignAvailable",
    "SetMissionAvailable",
    "SetCustomCampaignButtonVisible",
    "GetCustomCampaignButtonVisible",
    "SetCampaignMenuRace",
    "SetCampaignMenuRaceEx",
    "EnableOcclusion",
    "EnableUserControl",
    "EnableUserUI",
    "SetReservedLocalHeroButtons",
    "GetDefaultDifficulty",
    "SetDefaultDifficulty",
    "GetPlayerTaxRate",
    "SetPlayerTaxRate",
    "ShowInterface",
    "ForceUIKey",
    "ForceUICancel",
    "GetAllyColorFilterState",
    "SetAllyColorFilterState",
    "GetCreepCampFilterState",
    "SetCreepCampFilterState",
    "GetCreatureDensity",
    "SetCreatureDensity",
    "GetResourceDensity",
    "SetResourceDensity",
    "VolumeGroupReset",
    "VolumeGroupSetVolume",
    "SetDayNightModels",
    "SetSkyModel",
    "SetIntroShotModel",
    "SetWaterBaseColor",
    "SetWaterDeforms",
    "SetTerrainFogEx",
    "SetTerrainFog",
    "SetUnitFog",
    "ResetTerrainFog",
    "GetTerrainType",
    "GetTerrainVariance",
    "GetTerrainCliffLevel",
    "SetTerrainType",
    "SetTerrainPathable",
    "IsTerrainPathable",
    "CameraSetSourceNoise",
    "CameraSetSourceNoiseEx",
    "CameraSetTargetNoise",
    "CameraSetTargetNoiseEx",
    "IsPointBlighted",
    "SetBlight",
    "SetBlightPoint",
    "SetBlightLoc",
    "SetBlightRect",
    "SetFogStateRadius",
    "SetFogStateRadiusLoc",
    "SetFogStateRect",
    "FogEnable",
    "IsFogEnabled",
    "FogMaskEnable",
    "IsFogMaskEnabled",
    "SetDoodadAnimation",
    "SetDoodadAnimationRect",
    "GetCameraField",
    "SetCameraField",
    "AdjustCameraField",
    "SetCameraPosition",
    "PanCameraTo",
    "PanCameraToTimed",
    "PanCameraToWithZ",
    "PanCameraToTimedWithZ",
    "ResetToGameCamera",
    "GetCameraTargetPositionX",
    "GetCameraTargetPositionY",
    "GetCameraTargetPositionZ",
    "GetCameraEyePositionX",
    "GetCameraEyePositionY",
    "GetCameraEyePositionZ",
    "GetCameraBoundMinX",
    "GetCameraBoundMinY",
    "GetCameraBoundMaxX",
    "GetCameraBoundMaxY",
    "SetCameraBounds",
    "CameraSetSmoothingFactor",
    "EnableWorldFogBoundary",
    "SetAltMinimapIcon",
    "EnableMinimapFilterButtons",
    "SyncSelections",
    "EnableSelect",
    "EnablePreSelect",
    "EnableDragSelect",
    "SetCameraQuickPosition",
    "StopCamera",
    "SetCameraRotateMode",
    "SetCameraTargetController",
    "SetCameraOrientController",
    "SetCinematicCamera",
    "GetCameraMargin",
    "SetCinematicScene",
    "EndCinematicScene",
    "SetIntroShotText",
    "PlayCinematic",
    "PlayModelCinematic",
    "SetOpCinematicAvailable",
    "SetEdCinematicAvailable",
    "ForceCinematicSubtitles",
    "GetPlayerId",
    "GetPlayerName",
    "SetPlayerName",
    "GetPlayerColor",
    "SetPlayerColor",
    "GetPlayerController",
    "SetPlayerController",
    "GetPlayerSlotState",
    "GetPlayerRace",
    "SetPlayerRacePreference",
    "GetPlayerSelectable",
    "GetPlayerTeam",
    "SetPlayerTeam",
    "GetPlayerStartLocation",
    "SetPlayerStartLocation",
    "ForcePlayerStartLocation",
    "GetPlayerHandicap",
    "SetPlayerHandicap",
    "GetPlayerHandicapXP",
    "SetPlayerHandicapXP",
    "SetPlayerOnScoreScreen",
    "CameraSetupSetField",
    "CameraSetupGetField",
    "CameraSetupSetDestPosition",
    "CameraSetupGetDestPositionX",
    "CameraSetupGetDestPositionY",
    "CameraSetupApply",
    "CameraSetupApplyWithZ",
    "CameraSetupApplyForceDuration",
    "CameraSetupApplyForceDurationWithZ",
    "IsUnitVisible",
    "IsUnitFogged",
    "IsUnitMasked",
    "IsUnitDetected",
    "IsVisibleToPlayer",
    "IsLocationVisibleToPlayer",
    "IsLocationFoggedToPlayer",
    "IsLocationMaskedToPlayer",
    "IsFoggedToPlayer",
    "IsMaskedToPlayer",
    "GetPlayerStructureCount",
    "PingMinimap",
    "PingMinimapEx",
    "GetPlayerAlliance",
    "SetPlayerAlliance",
    "GetPlayerScore",
    "GetPlayerState",
    "SetPlayerState",
    "GetPlayerTechCount",
    "GetPlayerTechMaxAllowed",
    "GetPlayerTechResearched",
    "SetPlayerTechMaxAllowed",
    "SetPlayerTechResearched",
    "AddPlayerTechResearched",
    "SetPlayerAbilityAvailable",
    "IsPlayerAlly",
    "IsPlayerEnemy",
    "IsPlayerObserver",
    "IsPlayerRacePrefSet",
    "FlushGameCache",
    "FlushParentHashtable",
    "FlushChildHashtable",
    "NewSoundEnvironment",
    "Player",
    "GetLocalPlayer",
    "AddItemToStock",
    "AddUnitToStock",
    "RemoveItemFromStock",
    "RemoveUnitFromStock",
    "SetAllItemTypeSlots",
    "SetAllUnitTypeSlots",
    "SetPlayerRaceSelectable",
    "PlayerSetLeaderboard",
    "MultiboardSuppressDisplay",
    "UnitShareVision",
];

#[derive(Clone, Debug)]
pub enum CacheValue {
    Int(i64),
    Real(f64),
    Bool(bool),
    Str(String),
    Handle(u32),
}

#[derive(Clone, Debug)]
pub struct CacheEntry {
    pub kind: String,
    pub value: CacheValue,
}

#[derive(Clone, Debug)]
pub enum HashtableValue {
    Int(i64),
    Real(f64),
    Bool(bool),
    Str(String),
    Handle(u32),
}

#[derive(Clone, Debug)]
pub enum HashtableMeta {
    Int(i64),
    Str(String),
}

#[derive(Clone, Debug)]
pub struct HashtableEntry {
    pub kind: String,
    pub value: HashtableValue,
    pub handle_type: Option<HashtableMeta>,
}

pub type HashtableBuckets = HashMap<u32, HashMap<i32, HashMap<i32, HashtableEntry>>>;

#[derive(Clone, Debug)]
pub struct PoolEntry {
    pub type_id: i32,
    pub weight: f64,
}

#[derive(Default)]
pub struct GroupMembers {
    pub list: Vec<u32>,
    pub set: HashSet<u32>,
}

#[derive(Clone, Debug)]
pub struct RegionRect {
    pub minx: f64,
    pub miny: f64,
    pub maxx: f64,
    pub maxy: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct RectCoords {
    pub minx: f64,
    pub miny: f64,
    pub maxx: f64,
    pub maxy: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct LocationCoords {
    pub x: f64,
    pub y: f64,
    pub z: f64,
}

#[derive(Clone, Debug)]
pub struct TimerDialogState {
    pub timer: u32,
    pub title: String,
    pub title_color: [i32; 4],
    pub time_color: [i32; 4],
    pub speed: f64,
    pub real_time_remaining: f64,
    pub decoupled: bool,
    pub shown: bool,
}

#[derive(Clone, Debug, PartialEq)]
pub enum FieldValue {
    Bool(bool),
    Int(i64),
    Real(f64),
    Str(String),
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LbColor {
    pub r: i32,
    pub g: i32,
    pub b: i32,
    pub a: i32,
}

#[derive(Clone, Copy, Debug)]
pub struct LbLabelStyle {
    pub label: bool,
    pub names: bool,
    pub values: bool,
    pub icons: bool,
}

#[derive(Clone, Copy, Debug)]
pub struct LbItemStyle {
    pub label: bool,
    pub value: bool,
    pub icon: bool,
}

#[derive(Clone, Debug)]
pub struct LeaderboardItem {
    pub label: String,
    pub value: i64,
    pub player_id: Option<i32>,
    pub label_color: LbColor,
    pub value_color: LbColor,
    pub style: LbItemStyle,
}

#[derive(Clone, Debug)]
pub struct LeaderboardState {
    pub label: String,
    pub label_color: LbColor,
    pub value_color: LbColor,
    pub style: LbLabelStyle,
    pub shown: bool,
    pub size: i64,
    pub items: Vec<LeaderboardItem>,
}

#[derive(Clone, Debug)]
pub struct MultiboardCell {
    pub value: String,
    pub icon: String,
    pub width: f64,
    pub show_value: bool,
    pub show_icon: bool,
    pub value_color: LbColor,
}

#[derive(Clone, Debug)]
pub struct MultiboardState {
    pub title: String,
    pub title_color: LbColor,
    pub rows: i64,
    pub cols: i64,
    pub shown: bool,
    pub minimized: bool,
    pub cells: HashMap<(i64, i64), MultiboardCell>,
}

pub struct Shared {
    pub lua: *mut c_void,
    pub hook_ref: Cell<i32>,
    /// Per-name Lua callbacks registered through `vm:register_native`.
    /// They take precedence over the generic native hook.
    pub native_refs: RefCell<HashMap<String, i32>>,
    pub warnings: RefCell<Vec<String>>,
    /// Per-runtime RNG state shared by JASS natives and the SIM Lua adapter.
    pub rng: Cell<Rng>,
    pub game_speed: Cell<i32>,
    pub game_difficulty: Cell<i32>,
    pub game_paused: Cell<bool>,
    pub game_ended: Cell<bool>,
    pub game_types: RefCell<HashMap<i32, bool>>,
    pub time_of_day: Cell<f64>,
    pub time_scale: Cell<f64>,
    pub tod_suspended: Cell<bool>,
    pub time_of_day_start: Cell<f64>,
    pub game_time: Cell<f64>,
    pub day_length: Cell<f64>,
    pub game_state_hook_ref: Cell<i32>,
    pub player_state_hook_ref: Cell<i32>,
    pub int_game_states: RefCell<HashMap<i32, i64>>,
    pub float_game_states: RefCell<HashMap<i32, f64>>,
    /// Per-runtime game-cache entries: cache handle -> `mission\0key` -> entry.
    pub caches: RefCell<HashMap<u32, HashMap<String, CacheEntry>>>,
    /// Per-runtime hashtable entries: handle -> parent -> child -> entry.
    pub hashtables: RefCell<HashtableBuckets>,
    /// Per-runtime unit/item pool entries: pool handle -> ordered weighted types.
    pub pools: RefCell<HashMap<u32, Vec<PoolEntry>>>,
    /// Per-runtime unit-group membership: group handle -> ordered units + set.
    pub groups: RefCell<HashMap<u32, GroupMembers>>,
    /// Player handle id -> SIM player index (used by force bridge natives).
    pub player_indices: RefCell<HashMap<u32, i32>>,
    /// SIM player index -> player handle id (used by Player/GetLocalPlayer bridge natives).
    pub player_handles: RefCell<HashMap<i32, u32>>,
    /// Per-runtime region rects: region handle -> ordered rect snapshots.
    pub regions: RefCell<HashMap<u32, Vec<RegionRect>>>,
    /// Per-runtime rect state: rect handle -> min/max coordinates.
    pub rects: RefCell<HashMap<u32, RectCoords>>,
    /// Per-runtime location state: location handle -> x/y/z.
    pub locations: RefCell<HashMap<u32, LocationCoords>>,
    /// Per-runtime timer-dialog state.
    pub timer_dialogs: RefCell<HashMap<u32, TimerDialogState>>,
    /// Generic per-handle scalar fields (quest/questitem and future simple states).
    pub object_fields: RefCell<HashMap<u32, HashMap<String, FieldValue>>>,
    /// Per-runtime leaderboard state.
    pub leaderboards: RefCell<HashMap<u32, LeaderboardState>>,
    /// Per-runtime multiboard state.
    pub multiboards: RefCell<HashMap<u32, MultiboardState>>,
}

impl Shared {
    pub fn new(lua: *mut c_void) -> Rc<Self> {
        Rc::new(Self {
            lua,
            hook_ref: Cell::new(-1),
            native_refs: RefCell::new(HashMap::new()),
            warnings: RefCell::new(Vec::new()),
            rng: Cell::new(Rng::new(None)),
            game_speed: Cell::new(2),
            game_difficulty: Cell::new(2),
            game_paused: Cell::new(false),
            game_ended: Cell::new(false),
            game_types: RefCell::new(HashMap::new()),
            time_of_day: Cell::new(8.0),
            time_scale: Cell::new(1.0),
            tod_suspended: Cell::new(false),
            time_of_day_start: Cell::new(8.0),
            game_time: Cell::new(0.0),
            day_length: Cell::new(480.0),
            game_state_hook_ref: Cell::new(-1),
            player_state_hook_ref: Cell::new(-1),
            int_game_states: RefCell::new(HashMap::new()),
            float_game_states: RefCell::new(HashMap::new()),
            caches: RefCell::new(HashMap::new()),
            hashtables: RefCell::new(HashMap::new()),
            pools: RefCell::new(HashMap::new()),
            groups: RefCell::new(HashMap::new()),
            player_indices: RefCell::new(HashMap::new()),
            player_handles: RefCell::new(HashMap::new()),
            regions: RefCell::new(HashMap::new()),
            rects: RefCell::new(HashMap::new()),
            locations: RefCell::new(HashMap::new()),
            timer_dialogs: RefCell::new(HashMap::new()),
            object_fields: RefCell::new(HashMap::new()),
            leaderboards: RefCell::new(HashMap::new()),
            multiboards: RefCell::new(HashMap::new()),
        })
    }

    pub fn seed_rng(&self, seed: Option<i64>) {
        let mut rng = self.rng.get();
        rng.seed(seed);
        self.rng.set(rng);
    }

    pub fn next_random_int(&self, min: i64, max: i64) -> i64 {
        let mut rng = self.rng.get();
        let value = rng.next_int(min, max);
        self.rng.set(rng);
        value
    }

    pub fn next_random_real(&self) -> f64 {
        let mut rng = self.rng.get();
        let value = rng.next_real();
        self.rng.set(rng);
        value
    }

    pub fn game_speed(&self) -> i32 {
        self.game_speed.get()
    }

    pub fn set_game_speed(&self, speed: i64) {
        self.game_speed.set(speed as i32);
    }

    pub fn game_difficulty(&self) -> i32 {
        self.game_difficulty.get()
    }

    pub fn set_game_difficulty(&self, difficulty: i64) {
        self.game_difficulty.set(difficulty as i32);
    }

    pub fn game_paused(&self) -> bool {
        self.game_paused.get()
    }

    pub fn set_game_paused(&self, paused: bool) {
        self.game_paused.set(paused);
    }

    pub fn game_ended(&self) -> bool {
        self.game_ended.get()
    }

    pub fn set_game_ended(&self, ended: bool) {
        self.game_ended.set(ended);
    }

    pub fn is_game_type_supported(&self, game_type: i32) -> bool {
        self.game_types
            .borrow()
            .get(&game_type)
            .copied()
            .unwrap_or(false)
    }

    pub fn set_game_type_supported(&self, game_type: i32, supported: bool) {
        self.game_types.borrow_mut().insert(game_type, supported);
    }

    pub fn time_of_day(&self) -> f64 {
        self.time_of_day.get()
    }

    pub fn set_time_of_day(&self, value: f64) {
        self.time_of_day.set(value);
    }

    pub fn time_scale(&self) -> f64 {
        self.time_scale.get()
    }

    pub fn set_time_scale(&self, value: f64) {
        self.time_scale.set(value);
    }

    pub fn tod_suspended(&self) -> bool {
        self.tod_suspended.get()
    }

    pub fn set_tod_suspended(&self, suspended: bool) {
        self.tod_suspended.set(suspended);
    }

    pub fn time_of_day_start(&self) -> f64 {
        self.time_of_day_start.get()
    }

    pub fn set_time_of_day_start(&self, value: f64) {
        self.time_of_day_start.set(value);
    }

    pub fn game_time(&self) -> f64 {
        self.game_time.get()
    }

    pub fn set_game_time(&self, value: f64) {
        self.game_time.set(value);
    }

    pub fn day_length(&self) -> f64 {
        self.day_length.get()
    }

    pub fn set_day_length(&self, value: f64) {
        self.day_length.set(value);
    }

    pub fn int_game_state(&self, state: i32) -> i64 {
        self.int_game_states
            .borrow()
            .get(&state)
            .copied()
            .unwrap_or(0)
    }

    pub fn set_int_game_state(&self, state: i32, value: i64) {
        self.int_game_states.borrow_mut().insert(state, value);
    }

    pub fn float_game_state(&self, state: i32) -> f64 {
        self.float_game_states
            .borrow()
            .get(&state)
            .copied()
            .unwrap_or(0.0)
    }

    pub fn set_float_game_state(&self, state: i32, value: f64) {
        self.float_game_states.borrow_mut().insert(state, value);
    }

    pub fn pool_add(&self, handle: u32, type_id: i32, weight: f64) {
        self.pools
            .borrow_mut()
            .entry(handle)
            .or_default()
            .push(PoolEntry {
                type_id,
                weight: weight.max(0.0),
            });
    }

    pub fn pool_remove(&self, handle: u32, type_id: i32) -> bool {
        let mut pools = self.pools.borrow_mut();
        let Some(entries) = pools.get_mut(&handle) else {
            return false;
        };
        if let Some(index) = entries.iter().position(|entry| entry.type_id == type_id) {
            entries.remove(index);
            true
        } else {
            false
        }
    }

    pub fn pool_clear(&self, handle: u32) {
        self.pools.borrow_mut().remove(&handle);
    }

    pub fn pool_pick(&self, handle: u32) -> Option<i32> {
        let pools = self.pools.borrow();
        let entries = pools.get(&handle)?;
        if entries.is_empty() {
            return None;
        }
        let total = entries.iter().map(|entry| entry.weight).sum::<f64>();
        let roll = self.next_random_real() * total.max(0.0001);
        let mut acc = 0.0;
        let mut chosen = entries.last().map(|entry| entry.type_id);
        for entry in entries {
            acc += entry.weight;
            if roll <= acc {
                chosen = Some(entry.type_id);
                break;
            }
        }
        chosen
    }

    pub fn group_add(&self, handle: u32, unit: u32) -> bool {
        let mut groups = self.groups.borrow_mut();
        let members = groups.entry(handle).or_default();
        if !members.set.insert(unit) {
            return false;
        }
        members.list.push(unit);
        true
    }

    pub fn group_remove(&self, handle: u32, unit: u32) -> bool {
        let mut groups = self.groups.borrow_mut();
        let Some(members) = groups.get_mut(&handle) else {
            return false;
        };
        if !members.set.remove(&unit) {
            return false;
        }
        if let Some(index) = members.list.iter().position(|entry| *entry == unit) {
            members.list.remove(index);
        }
        true
    }

    pub fn group_clear(&self, handle: u32) {
        self.groups.borrow_mut().remove(&handle);
    }

    pub fn group_contains(&self, handle: u32, unit: u32) -> bool {
        self.groups
            .borrow()
            .get(&handle)
            .is_some_and(|members| members.set.contains(&unit))
    }

    pub fn group_set_member(&self, handle: u32, unit: u32, member: bool) {
        let mut groups = self.groups.borrow_mut();
        let members = groups.entry(handle).or_default();
        if member {
            members.set.insert(unit);
        } else {
            members.set.remove(&unit);
        }
    }

    pub fn group_list_len(&self, handle: u32) -> usize {
        self.groups
            .borrow()
            .get(&handle)
            .map_or(0, |members| members.list.len())
    }

    pub fn group_list_get(&self, handle: u32, index: usize) -> Option<u32> {
        if index == 0 {
            return None;
        }
        self.groups
            .borrow()
            .get(&handle)
            .and_then(|members| members.list.get(index - 1).copied())
    }

    pub fn group_list_set(&self, handle: u32, index: usize, unit: u32) -> bool {
        if index == 0 {
            return false;
        }
        let mut groups = self.groups.borrow_mut();
        let members = groups.entry(handle).or_default();
        if index <= members.list.len() {
            members.list[index - 1] = unit;
            true
        } else if index == members.list.len() + 1 {
            members.list.push(unit);
            true
        } else {
            false
        }
    }

    pub fn group_list_remove(&self, handle: u32, index: usize) -> bool {
        if index == 0 {
            return false;
        }
        let mut groups = self.groups.borrow_mut();
        let Some(members) = groups.get_mut(&handle) else {
            return false;
        };
        if index <= members.list.len() {
            members.list.remove(index - 1);
            true
        } else {
            false
        }
    }

    pub fn set_player_index(&self, handle: u32, index: i32) {
        self.player_indices.borrow_mut().insert(handle, index);
        self.player_handles.borrow_mut().insert(index, handle);
    }

    pub fn player_index(&self, handle: u32) -> Option<i32> {
        self.player_indices.borrow().get(&handle).copied()
    }

    pub fn player_handle(&self, index: i32) -> Option<u32> {
        self.player_handles.borrow().get(&index).copied()
    }

    pub fn region_add(&self, handle: u32, rect: RegionRect) {
        self.regions
            .borrow_mut()
            .entry(handle)
            .or_default()
            .push(rect);
    }

    pub fn region_clear_cell(&self, handle: u32, minx: f64, miny: f64) -> bool {
        let mut regions = self.regions.borrow_mut();
        let Some(rects) = regions.get_mut(&handle) else {
            return false;
        };
        if let Some(index) = rects
            .iter()
            .position(|rect| rect.minx == minx && rect.miny == miny)
        {
            rects.remove(index);
            true
        } else {
            false
        }
    }

    pub fn region_clear(&self, handle: u32) {
        self.regions.borrow_mut().remove(&handle);
    }

    pub fn region_contains(&self, handle: u32, x: f64, y: f64) -> bool {
        self.regions.borrow().get(&handle).is_some_and(|rects| {
            rects
                .iter()
                .any(|rect| x >= rect.minx && x <= rect.maxx && y >= rect.miny && y <= rect.maxy)
        })
    }

    pub fn region_list_len(&self, handle: u32) -> usize {
        self.regions
            .borrow()
            .get(&handle)
            .map_or(0, |rects| rects.len())
    }

    pub fn region_list_get(&self, handle: u32, index: usize) -> Option<RegionRect> {
        if index == 0 {
            return None;
        }
        self.regions
            .borrow()
            .get(&handle)
            .and_then(|rects| rects.get(index - 1).cloned())
    }

    pub fn region_list_set(&self, handle: u32, index: usize, rect: RegionRect) -> bool {
        if index == 0 {
            return false;
        }
        let mut regions = self.regions.borrow_mut();
        let rects = regions.entry(handle).or_default();
        if index <= rects.len() {
            rects[index - 1] = rect;
            true
        } else if index == rects.len() + 1 {
            rects.push(rect);
            true
        } else {
            false
        }
    }

    pub fn region_list_remove(&self, handle: u32, index: usize) -> bool {
        if index == 0 {
            return false;
        }
        let mut regions = self.regions.borrow_mut();
        let Some(rects) = regions.get_mut(&handle) else {
            return false;
        };
        if index <= rects.len() {
            rects.remove(index - 1);
            true
        } else {
            false
        }
    }

    pub fn region_remove_rect(
        &self,
        handle: u32,
        minx: f64,
        miny: f64,
        maxx: f64,
        maxy: f64,
    ) -> bool {
        let mut regions = self.regions.borrow_mut();
        let Some(rects) = regions.get_mut(&handle) else {
            return false;
        };
        if let Some(index) = rects.iter().position(|rect| {
            rect.minx == minx && rect.miny == miny && rect.maxx == maxx && rect.maxy == maxy
        }) {
            rects.remove(index);
            true
        } else {
            false
        }
    }

    pub fn rect_set(&self, handle: u32, rect: RectCoords) {
        self.rects.borrow_mut().insert(handle, rect);
    }

    pub fn rect_get(&self, handle: u32) -> Option<RectCoords> {
        self.rects.borrow().get(&handle).copied()
    }

    pub fn rect_get_field(&self, handle: u32, field: usize) -> Option<f64> {
        let rect = self.rects.borrow().get(&handle).copied()?;
        match field {
            0 => Some(rect.minx),
            1 => Some(rect.miny),
            2 => Some(rect.maxx),
            3 => Some(rect.maxy),
            _ => None,
        }
    }

    pub fn rect_set_field(&self, handle: u32, field: usize, value: f64) -> bool {
        let mut rect = self
            .rects
            .borrow()
            .get(&handle)
            .copied()
            .unwrap_or(RectCoords {
                minx: 0.0,
                miny: 0.0,
                maxx: 0.0,
                maxy: 0.0,
            });
        match field {
            0 => rect.minx = value,
            1 => rect.miny = value,
            2 => rect.maxx = value,
            3 => rect.maxy = value,
            _ => return false,
        }
        self.rects.borrow_mut().insert(handle, rect);
        true
    }

    pub fn location_set_fields(&self, handle: u32, x: f64, y: f64, z: f64) {
        self.locations
            .borrow_mut()
            .insert(handle, LocationCoords { x, y, z });
    }

    pub fn location_get(&self, handle: u32) -> Option<LocationCoords> {
        self.locations.borrow().get(&handle).copied()
    }

    pub fn location_get_field(&self, handle: u32, field: usize) -> Option<f64> {
        let location = self.locations.borrow().get(&handle).copied()?;
        match field {
            0 => Some(location.x),
            1 => Some(location.y),
            2 => Some(location.z),
            _ => None,
        }
    }

    pub fn location_set_field(&self, handle: u32, field: usize, value: f64) -> bool {
        let mut location =
            self.locations
                .borrow()
                .get(&handle)
                .copied()
                .unwrap_or(LocationCoords {
                    x: 0.0,
                    y: 0.0,
                    z: 0.0,
                });
        match field {
            0 => location.x = value,
            1 => location.y = value,
            2 => location.z = value,
            _ => return false,
        }
        self.locations.borrow_mut().insert(handle, location);
        true
    }

    pub fn timerdialog_init(&self, handle: u32, timer: u32, title: &str) {
        self.timer_dialogs.borrow_mut().insert(
            handle,
            TimerDialogState {
                timer,
                title: title.to_owned(),
                title_color: [255, 255, 255, 255],
                time_color: [255, 255, 255, 255],
                speed: 1.0,
                real_time_remaining: 0.0,
                decoupled: false,
                shown: false,
            },
        );
    }

    pub fn timerdialog_title(&self, handle: u32) -> Option<String> {
        self.timer_dialogs
            .borrow()
            .get(&handle)
            .map(|state| state.title.clone())
    }

    pub fn set_timerdialog_title(&self, handle: u32, title: String) -> bool {
        if let Some(state) = self.timer_dialogs.borrow_mut().get_mut(&handle) {
            state.title = title;
            true
        } else {
            false
        }
    }

    pub fn timerdialog_timer(&self, handle: u32) -> Option<u32> {
        self.timer_dialogs
            .borrow()
            .get(&handle)
            .map(|state| state.timer)
    }

    pub fn set_timerdialog_timer(&self, handle: u32, timer: u32) -> bool {
        if let Some(state) = self.timer_dialogs.borrow_mut().get_mut(&handle) {
            state.timer = timer;
            true
        } else {
            false
        }
    }

    pub fn timerdialog_color(&self, handle: u32, which: usize) -> Option<[i32; 4]> {
        let dialogs = self.timer_dialogs.borrow();
        let state = dialogs.get(&handle)?;
        match which {
            0 => Some(state.title_color),
            1 => Some(state.time_color),
            _ => None,
        }
    }

    pub fn set_timerdialog_color(&self, handle: u32, which: usize, color: [i32; 4]) -> bool {
        let mut dialogs = self.timer_dialogs.borrow_mut();
        let Some(state) = dialogs.get_mut(&handle) else {
            return false;
        };
        match which {
            0 => state.title_color = color,
            1 => state.time_color = color,
            _ => return false,
        }
        true
    }

    pub fn timerdialog_number(&self, handle: u32, field: usize) -> Option<f64> {
        let dialogs = self.timer_dialogs.borrow();
        let state = dialogs.get(&handle)?;
        match field {
            0 => Some(state.speed),
            1 => Some(state.real_time_remaining),
            _ => None,
        }
    }

    pub fn set_timerdialog_number(&self, handle: u32, field: usize, value: f64) -> bool {
        let mut dialogs = self.timer_dialogs.borrow_mut();
        let Some(state) = dialogs.get_mut(&handle) else {
            return false;
        };
        match field {
            0 => state.speed = value,
            1 => state.real_time_remaining = value,
            _ => return false,
        }
        true
    }

    pub fn timerdialog_bool(&self, handle: u32, field: usize) -> Option<bool> {
        let dialogs = self.timer_dialogs.borrow();
        let state = dialogs.get(&handle)?;
        match field {
            0 => Some(state.decoupled),
            1 => Some(state.shown),
            _ => None,
        }
    }

    pub fn set_timerdialog_bool(&self, handle: u32, field: usize, value: bool) -> bool {
        let mut dialogs = self.timer_dialogs.borrow_mut();
        let Some(state) = dialogs.get_mut(&handle) else {
            return false;
        };
        match field {
            0 => state.decoupled = value,
            1 => state.shown = value,
            _ => return false,
        }
        true
    }

    pub fn object_field(&self, handle: u32, key: &str) -> Option<FieldValue> {
        self.object_fields.borrow().get(&handle)?.get(key).cloned()
    }

    pub fn set_object_bool(&self, handle: u32, key: &str, value: bool) {
        self.object_fields
            .borrow_mut()
            .entry(handle)
            .or_default()
            .insert(key.to_owned(), FieldValue::Bool(value));
    }

    pub fn set_object_int(&self, handle: u32, key: &str, value: i64) {
        self.object_fields
            .borrow_mut()
            .entry(handle)
            .or_default()
            .insert(key.to_owned(), FieldValue::Int(value));
    }

    pub fn set_object_str(&self, handle: u32, key: &str, value: &str) {
        self.object_fields
            .borrow_mut()
            .entry(handle)
            .or_default()
            .insert(key.to_owned(), FieldValue::Str(value.to_owned()));
    }

    pub fn set_object_real(&self, handle: u32, key: &str, value: f64) {
        self.object_fields
            .borrow_mut()
            .entry(handle)
            .or_default()
            .insert(key.to_owned(), FieldValue::Real(value));
    }

    pub fn clear_object_field(&self, handle: u32, key: &str) {
        if let Some(fields) = self.object_fields.borrow_mut().get_mut(&handle) {
            fields.remove(key);
        }
    }

    pub fn clear_object_prefix(&self, handle: u32, prefix: &str) {
        if let Some(fields) = self.object_fields.borrow_mut().get_mut(&handle) {
            fields.retain(|key, _| !key.starts_with(prefix));
        }
    }

    fn leaderboard_edit<F: FnOnce(&mut LeaderboardState)>(&self, handle: u32, edit: F) {
        if let Some(state) = self.leaderboards.borrow_mut().get_mut(&handle) {
            edit(state);
        }
    }

    pub fn leaderboard_init(&self, handle: u32) {
        let white = LbColor {
            r: 255,
            g: 255,
            b: 255,
            a: 255,
        };
        self.leaderboards.borrow_mut().insert(
            handle,
            LeaderboardState {
                label: String::new(),
                label_color: white,
                value_color: white,
                style: LbLabelStyle {
                    label: true,
                    names: true,
                    values: true,
                    icons: true,
                },
                shown: false,
                size: 0,
                items: Vec::new(),
            },
        );
    }

    pub fn leaderboard_add(&self, handle: u32, label: String, value: i64, player_id: Option<i32>) {
        let white = LbColor {
            r: 255,
            g: 255,
            b: 255,
            a: 255,
        };
        self.leaderboard_edit(handle, |state| {
            if let Some(pid) = player_id {
                state.items.retain(|item| item.player_id != Some(pid));
            }
            state.items.push(LeaderboardItem {
                label,
                value,
                player_id,
                label_color: white,
                value_color: white,
                style: LbItemStyle {
                    label: true,
                    value: true,
                    icon: true,
                },
            });
        });
    }

    pub fn leaderboard_remove(&self, handle: u32, index0: i64) {
        self.leaderboard_edit(handle, |state| {
            if index0 >= 0 && (index0 as usize) < state.items.len() {
                state.items.remove(index0 as usize);
            }
        });
    }

    pub fn leaderboard_remove_player(&self, handle: u32, player_id: i32) {
        self.leaderboard_edit(handle, |state| {
            state.items.retain(|item| item.player_id != Some(player_id));
        });
    }

    pub fn leaderboard_clear(&self, handle: u32) {
        self.leaderboard_edit(handle, |state| state.items.clear());
    }

    pub fn leaderboard_sort(&self, handle: u32, key: u8, ascending: bool) {
        self.leaderboard_edit(handle, |state| {
            state.items.sort_by(|a, b| {
                let ordering = match key {
                    0 => a.label.to_lowercase().cmp(&b.label.to_lowercase()),
                    1 => a.player_id.unwrap_or(16).cmp(&b.player_id.unwrap_or(16)),
                    _ => a.value.cmp(&b.value),
                };
                if ascending {
                    ordering
                } else {
                    ordering.reverse()
                }
            });
        });
    }

    pub fn leaderboard_set_item_label(&self, handle: u32, index0: i64, label: String) {
        self.leaderboard_edit(handle, |state| {
            if let Some(item) = leaderboard_item_at(state, index0) {
                item.label = label;
            }
        });
    }

    pub fn leaderboard_set_item_label_color(&self, handle: u32, index0: i64, color: LbColor) {
        self.leaderboard_edit(handle, |state| {
            if let Some(item) = leaderboard_item_at(state, index0) {
                item.label_color = color;
            }
        });
    }

    pub fn leaderboard_set_item_value(&self, handle: u32, index0: i64, value: i64) {
        self.leaderboard_edit(handle, |state| {
            if let Some(item) = leaderboard_item_at(state, index0) {
                item.value = value;
            }
        });
    }

    pub fn leaderboard_set_item_value_color(&self, handle: u32, index0: i64, color: LbColor) {
        self.leaderboard_edit(handle, |state| {
            if let Some(item) = leaderboard_item_at(state, index0) {
                item.value_color = color;
            }
        });
    }

    pub fn leaderboard_set_item_style(&self, handle: u32, index0: i64, style: LbItemStyle) {
        self.leaderboard_edit(handle, |state| {
            if let Some(item) = leaderboard_item_at(state, index0) {
                item.style = style;
            }
        });
    }

    pub fn leaderboard_set_label(&self, handle: u32, label: String) {
        self.leaderboard_edit(handle, |state| state.label = label);
    }

    pub fn leaderboard_set_label_color(&self, handle: u32, color: LbColor) {
        self.leaderboard_edit(handle, |state| state.label_color = color);
    }

    pub fn leaderboard_set_value_color(&self, handle: u32, color: LbColor) {
        self.leaderboard_edit(handle, |state| state.value_color = color);
    }

    pub fn leaderboard_set_style(&self, handle: u32, style: LbLabelStyle) {
        self.leaderboard_edit(handle, |state| state.style = style);
    }

    pub fn leaderboard_display(&self, handle: u32, shown: bool) {
        self.leaderboard_edit(handle, |state| state.shown = shown);
    }

    pub fn leaderboard_set_size(&self, handle: u32, size: i64) {
        self.leaderboard_edit(handle, |state| state.size = size);
    }

    pub fn leaderboard_shown(&self, handle: u32) -> bool {
        self.leaderboards
            .borrow()
            .get(&handle)
            .is_some_and(|state| state.shown)
    }

    pub fn leaderboard_label(&self, handle: u32) -> String {
        self.leaderboards
            .borrow()
            .get(&handle)
            .map(|state| state.label.clone())
            .unwrap_or_default()
    }

    pub fn leaderboard_item_count(&self, handle: u32) -> i64 {
        self.leaderboards
            .borrow()
            .get(&handle)
            .map(|state| state.items.len() as i64)
            .unwrap_or(0)
    }

    pub fn leaderboard_player_index(&self, handle: u32, player_id: i32) -> i64 {
        self.leaderboards
            .borrow()
            .get(&handle)
            .and_then(|state| {
                state
                    .items
                    .iter()
                    .position(|item| item.player_id == Some(player_id))
            })
            .map(|index| index as i64)
            .unwrap_or(-1)
    }

    pub fn leaderboard_has_player(&self, handle: u32, player_id: i32) -> bool {
        self.leaderboards
            .borrow()
            .get(&handle)
            .is_some_and(|state| {
                state
                    .items
                    .iter()
                    .any(|item| item.player_id == Some(player_id))
            })
    }

    pub fn leaderboard_snapshot(&self, handle: u32) -> Option<LeaderboardState> {
        self.leaderboards.borrow().get(&handle).cloned()
    }

    fn multiboard_edit<F: FnOnce(&mut MultiboardState)>(&self, handle: u32, edit: F) {
        if let Some(state) = self.multiboards.borrow_mut().get_mut(&handle) {
            edit(state);
        }
    }

    fn default_multiboard_cell() -> MultiboardCell {
        MultiboardCell {
            value: String::new(),
            icon: String::new(),
            width: 0.0,
            show_value: false,
            show_icon: false,
            value_color: LbColor {
                r: 255,
                g: 255,
                b: 255,
                a: 255,
            },
        }
    }

    pub fn multiboard_init(&self, handle: u32) {
        self.multiboards.borrow_mut().insert(
            handle,
            MultiboardState {
                title: String::new(),
                title_color: LbColor {
                    r: 255,
                    g: 255,
                    b: 255,
                    a: 255,
                },
                rows: 0,
                cols: 0,
                shown: false,
                minimized: false,
                cells: HashMap::new(),
            },
        );
    }

    pub fn multiboard_snapshot(&self, handle: u32) -> Option<MultiboardState> {
        self.multiboards.borrow().get(&handle).cloned()
    }

    pub fn multiboard_cell(&self, handle: u32, row: i64, col: i64) -> MultiboardCell {
        self.multiboards
            .borrow()
            .get(&handle)
            .and_then(|state| state.cells.get(&(row, col)))
            .cloned()
            .unwrap_or_else(Self::default_multiboard_cell)
    }

    pub fn multiboard_set_title(&self, handle: u32, title: String) {
        self.multiboard_edit(handle, |state| state.title = title);
    }

    pub fn multiboard_set_title_color(&self, handle: u32, color: LbColor) {
        self.multiboard_edit(handle, |state| state.title_color = color);
    }

    pub fn multiboard_display(&self, handle: u32, shown: bool) {
        self.multiboard_edit(handle, |state| state.shown = shown);
    }

    pub fn multiboard_minimize(&self, handle: u32, minimized: bool) {
        self.multiboard_edit(handle, |state| state.minimized = minimized);
    }

    pub fn multiboard_shown(&self, handle: u32) -> bool {
        self.multiboards
            .borrow()
            .get(&handle)
            .is_some_and(|state| state.shown)
    }

    pub fn multiboard_minimized(&self, handle: u32) -> bool {
        self.multiboards
            .borrow()
            .get(&handle)
            .is_some_and(|state| state.minimized)
    }

    pub fn multiboard_title(&self, handle: u32) -> String {
        self.multiboards
            .borrow()
            .get(&handle)
            .map(|state| state.title.clone())
            .unwrap_or_default()
    }

    pub fn multiboard_rows(&self, handle: u32) -> i64 {
        self.multiboards
            .borrow()
            .get(&handle)
            .map(|state| state.rows)
            .unwrap_or(0)
    }

    pub fn multiboard_cols(&self, handle: u32) -> i64 {
        self.multiboards
            .borrow()
            .get(&handle)
            .map(|state| state.cols)
            .unwrap_or(0)
    }

    pub fn multiboard_set_rows(&self, handle: u32, rows: i64) {
        let rows = rows.max(0);
        self.multiboard_edit(handle, |state| {
            state.rows = rows;
            state.cells.retain(|(row, _), _| *row < rows);
        });
    }

    pub fn multiboard_set_cols(&self, handle: u32, cols: i64) {
        let cols = cols.max(0);
        self.multiboard_edit(handle, |state| {
            state.cols = cols;
            state.cells.retain(|(_, col), _| *col < cols);
        });
    }

    pub fn multiboard_clear(&self, handle: u32) {
        self.multiboard_edit(handle, |state| {
            state.rows = 0;
            state.cols = 0;
            state.cells.clear();
        });
    }

    pub fn multiboard_clear_cells(&self, handle: u32) {
        self.multiboard_edit(handle, |state| state.cells.clear());
    }

    fn multiboard_cell_mut<F: FnOnce(&mut MultiboardCell)>(
        &self,
        handle: u32,
        row: i64,
        col: i64,
        edit: F,
    ) {
        self.multiboard_edit(handle, |state| {
            let cell = state
                .cells
                .entry((row, col))
                .or_insert_with(Self::default_multiboard_cell);
            edit(cell);
        });
    }

    pub fn multiboard_set_cell_value(&self, handle: u32, row: i64, col: i64, value: String) {
        self.multiboard_cell_mut(handle, row, col, |cell| cell.value = value);
    }

    pub fn multiboard_set_cell_icon(&self, handle: u32, row: i64, col: i64, icon: String) {
        self.multiboard_cell_mut(handle, row, col, |cell| cell.icon = icon);
    }

    pub fn multiboard_set_cell_width(&self, handle: u32, row: i64, col: i64, width: f64) {
        self.multiboard_cell_mut(handle, row, col, |cell| cell.width = width);
    }

    pub fn multiboard_set_cell_style(
        &self,
        handle: u32,
        row: i64,
        col: i64,
        show_value: bool,
        show_icon: bool,
    ) {
        self.multiboard_cell_mut(handle, row, col, |cell| {
            cell.show_value = show_value;
            cell.show_icon = show_icon;
        });
    }

    pub fn multiboard_set_cell_value_color(&self, handle: u32, row: i64, col: i64, color: LbColor) {
        self.multiboard_cell_mut(handle, row, col, |cell| cell.value_color = color);
    }

    fn multiboard_each_cell<F: Fn(&mut MultiboardCell, i64, i64)>(&self, handle: u32, edit: F) {
        self.multiboard_edit(handle, |state| {
            for row in 0..state.rows {
                for col in 0..state.cols {
                    let cell = state
                        .cells
                        .entry((row, col))
                        .or_insert_with(Self::default_multiboard_cell);
                    edit(cell, row, col);
                }
            }
        });
    }

    pub fn multiboard_set_items_value(&self, handle: u32, value: String) {
        self.multiboard_each_cell(handle, |cell, _, _| cell.value = value.clone());
    }

    pub fn multiboard_set_items_icon(&self, handle: u32, icon: String) {
        self.multiboard_each_cell(handle, |cell, _, _| cell.icon = icon.clone());
    }

    pub fn multiboard_set_items_width(&self, handle: u32, width: f64) {
        self.multiboard_each_cell(handle, |cell, _, _| cell.width = width);
    }

    pub fn multiboard_set_items_style(&self, handle: u32, show_value: bool, show_icon: bool) {
        self.multiboard_each_cell(handle, |cell, _, _| {
            cell.show_value = show_value;
            cell.show_icon = show_icon;
        });
    }

    pub fn multiboard_set_items_value_color(&self, handle: u32, color: LbColor) {
        self.multiboard_each_cell(handle, |cell, _, _| cell.value_color = color);
    }

    pub fn multiboard_suppressed(&self) -> bool {
        self.object_field(MULTIBOARD_SUPPRESS_ID, "suppressed") == Some(FieldValue::Bool(true))
    }

    pub fn start_loc_define(&self, index: i64, x: f64, y: f64) {
        self.set_object_real(START_LOC_STATE_ID, &format!("defined:{index}:x"), x);
        self.set_object_real(START_LOC_STATE_ID, &format!("defined:{index}:y"), y);
    }

    pub fn start_loc_defined(&self, index: i64) -> Option<(f64, f64)> {
        let x = match self.object_field(START_LOC_STATE_ID, &format!("defined:{index}:x")) {
            Some(FieldValue::Real(value)) => value,
            Some(FieldValue::Int(value)) => value as f64,
            _ => return None,
        };
        let y = match self.object_field(START_LOC_STATE_ID, &format!("defined:{index}:y")) {
            Some(FieldValue::Real(value)) => value,
            Some(FieldValue::Int(value)) => value as f64,
            _ => 0.0,
        };
        Some((x, y))
    }

    pub fn start_loc_prio_count(&self, index: i64) -> i64 {
        match self.object_field(START_LOC_STATE_ID, &format!("prio_count:{index}")) {
            Some(FieldValue::Int(value)) => value,
            Some(FieldValue::Real(value)) => value as i64,
            _ => 0,
        }
    }

    pub fn start_loc_set_prio_count(&self, index: i64, count: i64) {
        let count = count.max(0);
        let old_count = self.start_loc_prio_count(index);
        for slot in count..old_count {
            self.clear_object_field(START_LOC_STATE_ID, &format!("prio:{index}:{slot}:other"));
            self.clear_object_field(START_LOC_STATE_ID, &format!("prio:{index}:{slot}:prio"));
        }
        self.set_object_int(START_LOC_STATE_ID, &format!("prio_count:{index}"), count);
    }

    pub fn start_loc_set_prio(&self, index: i64, slot: i64, other: i64, prio: i64) {
        self.set_object_int(
            START_LOC_STATE_ID,
            &format!("prio:{index}:{slot}:other"),
            other,
        );
        self.set_object_int(
            START_LOC_STATE_ID,
            &format!("prio:{index}:{slot}:prio"),
            prio,
        );
        if slot >= 0 && self.start_loc_prio_count(index) <= slot {
            self.set_object_int(START_LOC_STATE_ID, &format!("prio_count:{index}"), slot + 1);
        }
    }

    pub fn start_loc_prio_slot(&self, index: i64, slot: i64) -> i64 {
        let count = self.start_loc_prio_count(index);
        if slot < 0 || slot >= count {
            return -1;
        }
        match self.object_field(START_LOC_STATE_ID, &format!("prio:{index}:{slot}:other")) {
            Some(FieldValue::Int(value)) => value,
            _ => -1,
        }
    }

    pub fn start_loc_prio(&self, index: i64, slot: i64) -> i64 {
        let count = self.start_loc_prio_count(index);
        if slot < 0 || slot >= count {
            return 2;
        }
        match self.object_field(START_LOC_STATE_ID, &format!("prio:{index}:{slot}:prio")) {
            Some(FieldValue::Int(value)) => value,
            _ => 2,
        }
    }

    pub fn cache_store(&self, handle: u32, key: String, kind: &str, value: CacheValue) {
        self.caches.borrow_mut().entry(handle).or_default().insert(
            key,
            CacheEntry {
                kind: kind.to_owned(),
                value,
            },
        );
    }

    pub fn cache_get(&self, handle: u32, key: &str, kind: &str) -> Option<CacheValue> {
        let caches = self.caches.borrow();
        let entry = caches.get(&handle)?.get(key)?;
        (entry.kind == kind).then(|| entry.value.clone())
    }

    pub fn cache_has(&self, handle: u32, key: &str, kind: &str) -> bool {
        self.caches
            .borrow()
            .get(&handle)
            .and_then(|entries| entries.get(key))
            .is_some_and(|entry| entry.kind == kind)
    }

    pub fn cache_remove(&self, handle: u32, key: &str, kind: &str) -> bool {
        let mut caches = self.caches.borrow_mut();
        let Some(entries) = caches.get_mut(&handle) else {
            return false;
        };
        let matches = entries.get(key).is_some_and(|entry| entry.kind == kind);
        if matches {
            entries.remove(key);
        }
        matches
    }

    pub fn cache_flush(&self, handle: u32) {
        self.caches.borrow_mut().remove(&handle);
    }

    pub fn cache_flush_prefix(&self, handle: u32, prefix: &str) {
        if let Some(entries) = self.caches.borrow_mut().get_mut(&handle) {
            entries.retain(|key, _| !key.starts_with(prefix));
        }
    }

    pub fn hashtable_set(&self, handle: u32, parent: i32, child: i32, entry: HashtableEntry) {
        self.hashtables
            .borrow_mut()
            .entry(handle)
            .or_default()
            .entry(parent)
            .or_default()
            .insert(child, entry);
    }

    pub fn hashtable_get(&self, handle: u32, parent: i32, child: i32) -> Option<HashtableEntry> {
        self.hashtables
            .borrow()
            .get(&handle)?
            .get(&parent)?
            .get(&child)
            .cloned()
    }

    pub fn hashtable_remove(
        &self,
        handle: u32,
        parent: i32,
        child: i32,
        expected_kind: Option<&str>,
    ) -> bool {
        let mut hashtables = self.hashtables.borrow_mut();
        let Some(entries) = hashtables.get_mut(&handle) else {
            return false;
        };
        let Some(bucket) = entries.get_mut(&parent) else {
            return false;
        };
        let matches = bucket
            .get(&child)
            .is_some_and(|entry| expected_kind.is_none_or(|kind| entry.kind == kind));
        if matches {
            bucket.remove(&child);
        }
        matches
    }

    pub fn hashtable_flush_child(&self, handle: u32, parent: i32) {
        if let Some(entries) = self.hashtables.borrow_mut().get_mut(&handle) {
            entries.remove(&parent);
        }
    }

    pub fn hashtable_flush(&self, handle: u32) {
        self.hashtables.borrow_mut().remove(&handle);
    }
}

#[derive(Clone, Debug)]
pub struct GlobalMeta {
    pub name: String,
    pub type_name: String,
    pub array: bool,
    pub constant: bool,
    pub line: u32,
    pub script: usize,
}

#[derive(Clone, Debug)]
pub struct FunctionMeta {
    pub name: String,
    pub script: usize,
}

#[derive(Clone)]
struct NativeSpec {
    name: String,
    params: Vec<String>,
    returns: String,
    declaration: String,
}

#[derive(Clone)]
struct FuncSig {
    params: Vec<String>,
    returns: String,
}

#[derive(Clone)]
struct SyntheticSpec {
    params: Vec<String>,
    returns: String,
}

pub struct Bridge {
    pub shared: Rc<Shared>,
    pub engine: Option<Engine>,
    /// Handle ids and all numeric handle counters are owned by the VM, even
    /// before a JASS script is loaded (players and boot handles exist first).
    pub handles: HandleAllocator,
    pub globals: Vec<GlobalMeta>,
    pub functions: Vec<FunctionMeta>,
    pub map_script_index: usize,
    pub array_size: usize,
}

fn parse_or_error(text: &str) -> Result<Script, String> {
    ow3_jass::parse(text).map_err(|error| {
        format!(
            "第 {} 行第 {} 列: {}",
            error.position.line, error.position.column, error.message
        )
    })
}

fn collect_metadata(
    script: &Script,
    script_index: usize,
    globals: &mut Vec<GlobalMeta>,
    functions: &mut Vec<FunctionMeta>,
) {
    for declaration in &script.declarations {
        if let Declaration::Globals(entries) = declaration {
            for entry in entries {
                let variable = &entry.variable;
                globals.push(GlobalMeta {
                    name: variable.name.clone(),
                    type_name: variable.type_name.clone(),
                    array: variable.array,
                    constant: entry.constant,
                    line: variable.position.line,
                    script: script_index,
                });
            }
        }
    }
    for function in &script.functions {
        functions.push(FunctionMeta {
            name: function.signature.name.clone(),
            script: script_index,
        });
    }
}

fn signature_parts(signature: &ow3_jass::ast::Signature) -> (Vec<String>, String) {
    let params = signature
        .parameters
        .iter()
        .map(|parameter| parameter.type_name.clone())
        .collect();
    let returns = signature
        .returns
        .clone()
        .unwrap_or_else(|| "nothing".to_string());
    (params, returns)
}

fn declaration_text(native: &Native) -> String {
    let (params, returns) = signature_parts(&native.signature);
    let parameters = params
        .iter()
        .enumerate()
        .map(|(index, ty)| format!("{ty} p{index}"))
        .collect::<Vec<_>>()
        .join(", ");
    let parameters = if parameters.is_empty() {
        "nothing".to_string()
    } else {
        parameters
    };
    format!(
        "native {} takes {} returns {}",
        native.signature.name, parameters, returns
    )
}

fn add_signatures(
    script: &Script,
    signatures: &mut HashMap<String, FuncSig>,
    globals: &mut HashMap<String, String>,
) {
    for declaration in &script.declarations {
        match declaration {
            Declaration::Globals(entries) => {
                for entry in entries {
                    globals.insert(
                        entry.variable.name.clone(),
                        entry.variable.type_name.clone(),
                    );
                }
            }
            Declaration::Native(native) => {
                let (params, returns) = signature_parts(&native.signature);
                signatures
                    .entry(native.signature.name.clone())
                    .or_insert(FuncSig { params, returns });
            }
            Declaration::Type(_) => {}
        }
    }
    for function in &script.functions {
        let (params, returns) = signature_parts(&function.signature);
        signatures
            .entry(function.signature.name.clone())
            .or_insert(FuncSig { params, returns });
    }
}

struct UnknownCollector<'a> {
    signatures: &'a HashMap<String, FuncSig>,
    globals: &'a HashMap<String, String>,
    synthetic: BTreeMap<String, SyntheticSpec>,
}

impl<'a> UnknownCollector<'a> {
    fn new(signatures: &'a HashMap<String, FuncSig>, globals: &'a HashMap<String, String>) -> Self {
        Self {
            signatures,
            globals,
            synthetic: BTreeMap::new(),
        }
    }

    fn collect(mut self, script: &Script) -> BTreeMap<String, SyntheticSpec> {
        for declaration in &script.declarations {
            if let Declaration::Globals(entries) = declaration {
                for entry in entries {
                    if let Some(initial) = &entry.variable.initial {
                        let mut scope = HashMap::new();
                        self.visit_expression(initial, Some(&entry.variable.type_name), &mut scope);
                    }
                }
            }
        }
        for function in &script.functions {
            self.visit_function(function);
        }
        self.synthetic
    }

    fn visit_function(&mut self, function: &Function) {
        let mut scope = HashMap::new();
        for parameter in &function.signature.parameters {
            scope.insert(parameter.name.clone(), parameter.type_name.clone());
        }
        for local in &function.locals {
            scope.insert(local.name.clone(), local.type_name.clone());
        }
        for local in &function.locals {
            if let Some(initial) = &local.initial {
                self.visit_expression(initial, Some(&local.type_name), &mut scope);
            }
        }
        let returns = function.signature.returns.clone();
        self.visit_statements(&function.body, &mut scope, returns.as_deref());
    }

    fn visit_statements(
        &mut self,
        statements: &[Statement],
        scope: &mut HashMap<String, String>,
        return_type: Option<&str>,
    ) {
        for statement in statements {
            match &statement.kind {
                StatementKind::Set { name, index, value } => {
                    if let Some(index) = index {
                        self.visit_expression(index, Some("integer"), scope);
                    }
                    let target_type = scope.get(name).or_else(|| self.globals.get(name)).cloned();
                    self.visit_expression(value, target_type.as_deref(), scope);
                }
                StatementKind::Call(call) => {
                    self.visit_call(call, Some("nothing"), scope);
                }
                StatementKind::If {
                    branches,
                    otherwise,
                } => {
                    for (condition, body) in branches {
                        self.visit_expression(condition, Some("boolean"), scope);
                        self.visit_statements(body, scope, return_type);
                    }
                    if let Some(body) = otherwise {
                        self.visit_statements(body, scope, return_type);
                    }
                }
                StatementKind::Loop(body) => {
                    self.visit_statements(body, scope, return_type);
                }
                StatementKind::ExitWhen(condition) => {
                    self.visit_expression(condition, Some("boolean"), scope);
                }
                StatementKind::Return(value) => {
                    if let Some(value) = value {
                        self.visit_expression(value, return_type, scope);
                    }
                }
            }
        }
    }

    fn visit_call(
        &mut self,
        call: &Call,
        expected: Option<&str>,
        scope: &mut HashMap<String, String>,
    ) {
        if let Some(signature) = self.signatures.get(&call.name) {
            for (index, argument) in call.arguments.iter().enumerate() {
                let expected_arg = signature.params.get(index).map(String::as_str);
                self.visit_expression(argument, expected_arg, scope);
            }
            return;
        }
        let mut param_types = Vec::with_capacity(call.arguments.len());
        for argument in &call.arguments {
            self.visit_expression(argument, None, scope);
            let inferred = self
                .infer_type(argument, scope)
                .filter(|name| name != "null" && name != "nothing" && !name.is_empty())
                .unwrap_or_else(|| "integer".to_string());
            param_types.push(inferred);
        }
        let returns = expected
            .filter(|name| !name.is_empty())
            .unwrap_or("integer")
            .to_string();
        self.synthetic
            .entry(call.name.clone())
            .or_insert(SyntheticSpec {
                params: param_types,
                returns,
            });
    }

    fn visit_expression(
        &mut self,
        expression: &Expression,
        expected: Option<&str>,
        scope: &mut HashMap<String, String>,
    ) {
        match &expression.kind {
            ExpressionKind::Call(call) => self.visit_call(call, expected, scope),
            ExpressionKind::Unary { operator, operand } => {
                let operand_expected = match operator {
                    UnaryOperator::Not => Some("boolean"),
                    UnaryOperator::Plus | UnaryOperator::Minus => expected,
                };
                self.visit_expression(operand, operand_expected, scope);
            }
            ExpressionKind::Binary {
                operator,
                left,
                right,
            } => match operator {
                BinaryOperator::And | BinaryOperator::Or => {
                    self.visit_expression(left, Some("boolean"), scope);
                    self.visit_expression(right, Some("boolean"), scope);
                }
                BinaryOperator::Equal
                | BinaryOperator::NotEqual
                | BinaryOperator::Less
                | BinaryOperator::LessEqual
                | BinaryOperator::Greater
                | BinaryOperator::GreaterEqual => {
                    self.visit_expression(left, None, scope);
                    self.visit_expression(right, None, scope);
                }
                BinaryOperator::Add => {
                    let passthrough = expected.filter(|name| {
                        name.starts_with("string") || *name == "real" || *name == "integer"
                    });
                    self.visit_expression(left, passthrough, scope);
                    self.visit_expression(right, passthrough, scope);
                }
                _ => {
                    let passthrough = expected.filter(|name| *name == "real" || *name == "integer");
                    self.visit_expression(left, passthrough, scope);
                    self.visit_expression(right, passthrough, scope);
                }
            },
            ExpressionKind::Index { index, .. } => {
                self.visit_expression(index, Some("integer"), scope);
            }
            ExpressionKind::Parenthesized(inner) => {
                self.visit_expression(inner, expected, scope);
            }
            ExpressionKind::Integer(_)
            | ExpressionKind::RawCode(_)
            | ExpressionKind::Real(_)
            | ExpressionKind::String(_)
            | ExpressionKind::Boolean(_)
            | ExpressionKind::Null
            | ExpressionKind::FunctionReference(_)
            | ExpressionKind::Variable(_) => {}
        }
    }

    fn infer_type(
        &self,
        expression: &Expression,
        scope: &HashMap<String, String>,
    ) -> Option<String> {
        match &expression.kind {
            ExpressionKind::Integer(_) | ExpressionKind::RawCode(_) => Some("integer".to_string()),
            ExpressionKind::Real(_) => Some("real".to_string()),
            ExpressionKind::String(_) => Some("string".to_string()),
            ExpressionKind::Boolean(_) => Some("boolean".to_string()),
            ExpressionKind::Null => Some("null".to_string()),
            ExpressionKind::FunctionReference(_) => Some("code".to_string()),
            ExpressionKind::Variable(name) => {
                scope.get(name).or_else(|| self.globals.get(name)).cloned()
            }
            ExpressionKind::Index { name, .. } => {
                scope.get(name).or_else(|| self.globals.get(name)).cloned()
            }
            ExpressionKind::Parenthesized(inner) => self.infer_type(inner, scope),
            ExpressionKind::Unary { operator, operand } => match operator {
                UnaryOperator::Not => Some("boolean".to_string()),
                UnaryOperator::Plus | UnaryOperator::Minus => self.infer_type(operand, scope),
            },
            ExpressionKind::Call(call) => self
                .signatures
                .get(&call.name)
                .map(|signature| signature.returns.clone())
                .filter(|name| name != "nothing"),
            ExpressionKind::Binary {
                operator,
                left,
                right,
            } => match operator {
                BinaryOperator::And
                | BinaryOperator::Or
                | BinaryOperator::Equal
                | BinaryOperator::NotEqual
                | BinaryOperator::Less
                | BinaryOperator::LessEqual
                | BinaryOperator::Greater
                | BinaryOperator::GreaterEqual => Some("boolean".to_string()),
                BinaryOperator::Add => {
                    let left = self.infer_type(left, scope);
                    let right = self.infer_type(right, scope);
                    if left.as_deref() == Some("string") || right.as_deref() == Some("string") {
                        Some("string".to_string())
                    } else if left.as_deref() == Some("real") || right.as_deref() == Some("real") {
                        Some("real".to_string())
                    } else {
                        Some("integer".to_string())
                    }
                }
                _ => {
                    let left = self.infer_type(left, scope);
                    let right = self.infer_type(right, scope);
                    if left.as_deref() == Some("real") || right.as_deref() == Some("real") {
                        Some("real".to_string())
                    } else {
                        Some("integer".to_string())
                    }
                }
            },
        }
    }
}

fn synthetic_prelude(synthetic: &BTreeMap<String, SyntheticSpec>) -> String {
    let mut text = String::new();
    for (name, spec) in synthetic {
        let parameters = spec
            .params
            .iter()
            .enumerate()
            .map(|(index, ty)| format!("{ty} p{index}"))
            .collect::<Vec<_>>()
            .join(", ");
        let parameters = if parameters.is_empty() {
            "nothing".to_string()
        } else {
            parameters
        };
        text.push_str(&format!(
            "native {} takes {} returns {}\n",
            name, parameters, spec.returns
        ));
    }
    text
}

pub fn push_value(state: *mut c_void, value: &Value) {
    unsafe {
        match value {
            Value::Integer(value) => lua_pushinteger(state, i64::from(*value)),
            Value::Real(bits) => lua_pushnumber(state, f32::from_bits(*bits) as f64),
            Value::Boolean(value) => lua_pushboolean(state, i32::from(*value)),
            Value::String(Some(value)) => push_str(state, value),
            Value::String(None) | Value::Null => lua_pushnil(state),
            Value::Handle(Some(id)) => lua_pushinteger(state, i64::from(*id)),
            Value::Handle(None) => lua_pushnil(state),
            Value::Code(Some(index)) => lua_pushinteger(state, *index as i64),
            Value::Code(None) => lua_pushnil(state),
        }
    }
}

fn value_from_lua(
    state: *mut c_void,
    index: c_int,
    type_name: &str,
) -> Result<Option<Value>, String> {
    let kind = unsafe { lua_type(state, index) };
    let result = match type_name {
        "nothing" | "" => return Ok(None),
        "integer" => {
            if kind == LUA_TNIL {
                Some(Value::Integer(0))
            } else {
                let value = unsafe { get_integer(state, index) }
                    .or_else(|| unsafe { get_number(state, index) }.map(|v| v as i64))
                    .ok_or_else(|| format!("expected integer, got Lua type {kind}"))?;
                Some(Value::Integer(value as i32))
            }
        }
        "real" => {
            if kind == LUA_TNIL {
                Some(Value::Real(0))
            } else {
                let value = unsafe { get_number(state, index) }
                    .ok_or_else(|| format!("expected real, got Lua type {kind}"))?;
                Some(Value::Real((value as f32).to_bits()))
            }
        }
        "boolean" => {
            if kind == LUA_TNIL {
                Some(Value::Boolean(false))
            } else {
                Some(Value::Boolean(unsafe { lua_toboolean(state, index) } != 0))
            }
        }
        "string" => {
            if kind == LUA_TNIL {
                Some(Value::String(None))
            } else if kind == LUA_TSTRING || kind == LUA_TNUMBER {
                Some(Value::String(
                    unsafe { get_string(state, index) }.map(Rc::from),
                ))
            } else {
                return Err(format!("expected string, got Lua type {kind}"));
            }
        }
        "code" => {
            if kind == LUA_TNIL {
                Some(Value::Code(None))
            } else {
                let value = unsafe { get_integer(state, index) }
                    .ok_or_else(|| format!("expected code index, got Lua type {kind}"))?;
                Some(Value::Code(Some(value.max(0) as usize)))
            }
        }
        _ => {
            if kind == LUA_TNIL {
                Some(Value::Handle(None))
            } else {
                let value = unsafe { get_integer(state, index) }
                    .or_else(|| unsafe { get_number(state, index) }.map(|v| v as i64))
                    .ok_or_else(|| format!("expected handle id, got Lua type {kind}"))?;
                Some(Value::Handle(Some(value.max(0) as u32)))
            }
        }
    };
    Ok(result)
}

fn invoke_hook(
    shared: &Shared,
    spec: &NativeSpec,
    arguments: &[Value],
) -> Result<Option<Value>, String> {
    let state = shared.lua;
    let binding = shared.native_refs.borrow().get(&spec.name).copied();
    let callback_ref = binding.unwrap_or_else(|| shared.hook_ref.get());
    if callback_ref < 0 {
        return Err(format!("native '{}' has no Lua hook", spec.name));
    }
    let base = unsafe { lua_gettop(state) };
    if unsafe { lua_checkstack(state, 24) } == 0 {
        return Err("Lua stack overflow in native hook".to_string());
    }
    unsafe {
        lua_rawgeti(state, LUA_REGISTRYINDEX, i64::from(callback_ref));
        push_str(state, &spec.name);
        lua_createtable(state, arguments.len() as c_int, 0);
        let args_table = lua_gettop(state);
        for (index, argument) in arguments.iter().enumerate() {
            push_value(state, argument);
            lua_rawseti(state, args_table, (index + 1) as i64);
        }
        lua_createtable(state, 0, 2);
        let info_table = lua_gettop(state);
        lua_createtable(state, spec.params.len() as c_int, 0);
        let params_table = lua_gettop(state);
        for (index, name) in spec.params.iter().enumerate() {
            push_str(state, name);
            lua_rawseti(state, params_table, (index + 1) as i64);
        }
        lua_setfield(state, info_table, b"params\0".as_ptr().cast());
        push_str(state, &spec.returns);
        lua_setfield(state, info_table, b"returns\0".as_ptr().cast());
    }
    let status = unsafe { lua_pcallk(state, 3, 2, 0, 0, std::ptr::null_mut()) };
    if status != 0 {
        let message =
            unsafe { get_string(state, -1) }.unwrap_or_else(|| "native hook error".into());
        unsafe { lua_settop(state, base) };
        return Err(message);
    }
    let warning_index = unsafe { lua_gettop(state) };
    if let Some(warning) = unsafe { get_string(state, warning_index) } {
        shared.warnings.borrow_mut().push(warning);
    }
    let result = value_from_lua(state, warning_index - 1, &spec.returns);
    unsafe { lua_settop(state, base) };
    result
}

/// Notify the SIM event layer when a JASS game-state write changes a value.
/// Lua direct calls go through the wrappers and trigger their own checks; this
/// hook keeps JASS bridge calls behaviourally equivalent.
fn notify_game_state(shared: &Shared, state: i32, old_value: f64, new_value: f64) {
    let callback = shared.game_state_hook_ref.get();
    if callback < 0 {
        return;
    }
    let state_ptr = shared.lua;
    let base = unsafe { lua_gettop(state_ptr) };
    if unsafe { lua_checkstack(state_ptr, 8) } == 0 {
        return;
    }
    unsafe {
        lua_rawgeti(state_ptr, LUA_REGISTRYINDEX, i64::from(callback));
        // The registry only roots a weak-value box; the owning Ctx keeps the
        // callback alive for as long as the runtime exists.
        lua_rawgeti(state_ptr, -1, 1);
        if lua_type(state_ptr, -1) != LUA_TFUNCTION {
            lua_settop(state_ptr, base);
            return;
        }
        lua_pushinteger(state_ptr, i64::from(state));
        lua_pushnumber(state_ptr, old_value);
        lua_pushnumber(state_ptr, new_value);
        let status = lua_pcallk(state_ptr, 3, 0, 0, 0, std::ptr::null_mut());
        if status != 0 {
            let message =
                get_string(state_ptr, -1).unwrap_or_else(|| "game-state hook error".to_string());
            shared
                .warnings
                .borrow_mut()
                .push(format!("game-state hook failed: {message}"));
        }
        lua_settop(state_ptr, base);
    }
}

/// Notify the SIM event layer when a JASS SetPlayerState changes a player value.
fn notify_player_state(shared: &Shared, pid: i32, state: i32, old_value: i64, new_value: i64) {
    let callback = shared.player_state_hook_ref.get();
    if callback < 0 {
        return;
    }
    let state_ptr = shared.lua;
    let base = unsafe { lua_gettop(state_ptr) };
    if unsafe { lua_checkstack(state_ptr, 8) } == 0 {
        return;
    }
    unsafe {
        lua_rawgeti(state_ptr, LUA_REGISTRYINDEX, i64::from(callback));
        lua_rawgeti(state_ptr, -1, 1);
        if lua_type(state_ptr, -1) != LUA_TFUNCTION {
            lua_settop(state_ptr, base);
            return;
        }
        lua_pushinteger(state_ptr, i64::from(pid));
        lua_pushinteger(state_ptr, i64::from(state));
        lua_pushinteger(state_ptr, old_value);
        lua_pushinteger(state_ptr, new_value);
        let status = lua_pcallk(state_ptr, 4, 0, 0, 0, std::ptr::null_mut());
        if status != 0 {
            let message =
                get_string(state_ptr, -1).unwrap_or_else(|| "player-state hook error".to_string());
            shared
                .warnings
                .borrow_mut()
                .push(format!("player-state hook failed: {message}"));
        }
        lua_settop(state_ptr, base);
    }
}

fn int_value(value: Option<&Value>) -> i64 {
    match value {
        Some(Value::Integer(value)) => i64::from(*value),
        Some(Value::Handle(Some(value))) => i64::from(*value),
        Some(Value::Real(bits)) => i64::from(f32::from_bits(*bits) as i32),
        _ => 0,
    }
}

fn string_value(value: Option<&Value>) -> String {
    match value {
        Some(Value::String(Some(text))) => text.to_string(),
        Some(Value::String(None)) => String::new(),
        _ => String::new(),
    }
}

fn handle_id_value(value: Option<&Value>) -> i64 {
    match value {
        Some(Value::Handle(Some(id))) => i64::from(*id),
        Some(Value::Integer(value)) => i64::from(*value),
        _ => 0,
    }
}

fn bool_value(value: Option<&Value>) -> bool {
    matches!(value, Some(Value::Boolean(true)))
}

fn real_value(value: Option<&Value>) -> f32 {
    match value {
        Some(Value::Real(bits)) => f32::from_bits(*bits),
        Some(Value::Integer(value)) => *value as f32,
        _ => 0.0,
    }
}

fn field_f64(value: Option<FieldValue>) -> f64 {
    match value {
        Some(FieldValue::Real(value)) => value,
        Some(FieldValue::Int(value)) => value as f64,
        _ => 0.0,
    }
}

fn leaderboard_item_at(state: &mut LeaderboardState, index0: i64) -> Option<&mut LeaderboardItem> {
    if index0 < 0 {
        return None;
    }
    state.items.get_mut(index0 as usize)
}

fn lb_color_from(args: &[Value], start: usize) -> LbColor {
    LbColor {
        r: int_value(args.get(start)) as i32,
        g: int_value(args.get(start + 1)) as i32,
        b: int_value(args.get(start + 2)) as i32,
        a: int_value(args.get(start + 3)) as i32,
    }
}

fn player_id_arg(shared: &Shared, value: Option<&Value>) -> Option<i32> {
    let handle = handle_id_value(value);
    if handle == 0 {
        None
    } else {
        shared.player_index(handle as u32)
    }
}

fn multiboard_item_coords(shared: &Shared, item: u32) -> Option<(u32, i64, i64)> {
    let board = match shared.object_field(item, "mb_board") {
        Some(FieldValue::Int(value)) => value as u32,
        _ => return None,
    };
    let row = match shared.object_field(item, "mb_row") {
        Some(FieldValue::Int(value)) => value,
        _ => return None,
    };
    let col = match shared.object_field(item, "mb_column") {
        Some(FieldValue::Int(value)) => value,
        _ => return None,
    };
    Some((board, row, col))
}

fn tile_coords(x: f64, y: f64) -> (i64, i64) {
    ((x / 128.0).floor() as i64, (y / 128.0).floor() as i64)
}

fn each_circle_tile(cx: f64, cy: f64, radius: f64, mut visit: impl FnMut(i64, i64)) {
    if radius.is_nan() {
        return;
    }
    let radius = radius.clamp(0.0, 128.0 * 1023.0);
    let tx1 = (((cx - radius) / 128.0).floor() as i64).clamp(-512, 511);
    let tx2 = (((cx + radius) / 128.0).floor() as i64).clamp(-512, 511);
    let ty1 = (((cy - radius) / 128.0).floor() as i64).clamp(-512, 511);
    let ty2 = (((cy + radius) / 128.0).floor() as i64).clamp(-512, 511);
    let r2 = radius * radius + 1e-6;
    for ty in ty1..=ty2 {
        let y0 = ty as f64 * 128.0;
        let y1 = y0 + 128.0;
        let ny = cy.clamp(y0, y1);
        for tx in tx1..=tx2 {
            let x0 = tx as f64 * 128.0;
            let x1 = x0 + 128.0;
            let nx = cx.clamp(x0, x1);
            let dx = cx - nx;
            let dy = cy - ny;
            if dx * dx + dy * dy <= r2 {
                visit(tx, ty);
            }
        }
    }
}

fn each_rect_tile(minx: f64, miny: f64, maxx: f64, maxy: f64, mut visit: impl FnMut(i64, i64)) {
    let (minx, maxx) = if minx > maxx {
        (maxx, minx)
    } else {
        (minx, maxx)
    };
    let (miny, maxy) = if miny > maxy {
        (maxy, miny)
    } else {
        (miny, maxy)
    };
    let rtx1 = (minx / 128.0).floor() as i64;
    let rtx2 = (maxx / 128.0).floor() as i64;
    let rty1 = (miny / 128.0).floor() as i64;
    let rty2 = (maxy / 128.0).floor() as i64;
    if rtx2 < -512 || rtx1 > 511 || rty2 < -512 || rty1 > 511 {
        return;
    }
    for ty in rty1.clamp(-512, 511)..=rty2.clamp(-512, 511) {
        for tx in rtx1.clamp(-512, 511)..=rtx2.clamp(-512, 511) {
            visit(tx, ty);
        }
    }
}

fn world_op_prefix(shared: &Shared, count_key: &str, prefix: &str) -> String {
    let count = match shared.object_field(WORLD_STATE_ID, count_key) {
        Some(FieldValue::Int(value)) => value,
        Some(FieldValue::Real(value)) => value as i64,
        _ => 0,
    } + 1;
    shared.set_object_int(WORLD_STATE_ID, count_key, count);
    format!("{prefix}:{count}:")
}

fn camera_number(shared: &Shared, key: &str, default: f64) -> f64 {
    match shared.object_field(CAMERA_STATE_ID, key) {
        Some(FieldValue::Real(value)) => value,
        Some(FieldValue::Int(value)) => value as f64,
        _ => default,
    }
}

fn player_key(pid: i64, field: &str) -> String {
    format!("player:{pid}:{field}")
}

fn player_int(shared: &Shared, pid: i64, field: &str, default: i64) -> i64 {
    match shared.object_field(PLAYER_STATE_ID, &player_key(pid, field)) {
        Some(FieldValue::Int(value)) => value,
        Some(FieldValue::Real(value)) => value as i64,
        _ => default,
    }
}

fn player_int_opt(shared: &Shared, pid: i64, field: &str) -> Option<i64> {
    match shared.object_field(PLAYER_STATE_ID, &player_key(pid, field)) {
        Some(FieldValue::Int(value)) => Some(value),
        Some(FieldValue::Real(value)) => Some(value as i64),
        _ => None,
    }
}

fn player_real(shared: &Shared, pid: i64, field: &str, default: f64) -> f64 {
    match shared.object_field(PLAYER_STATE_ID, &player_key(pid, field)) {
        Some(FieldValue::Real(value)) => value,
        Some(FieldValue::Int(value)) => value as f64,
        _ => default,
    }
}

fn player_bool(shared: &Shared, pid: i64, field: &str, default: bool) -> bool {
    match shared.object_field(PLAYER_STATE_ID, &player_key(pid, field)) {
        Some(FieldValue::Bool(value)) => value,
        _ => default,
    }
}

fn player_string(shared: &Shared, pid: i64, field: &str, default: &str) -> String {
    match shared.object_field(PLAYER_STATE_ID, &player_key(pid, field)) {
        Some(FieldValue::Str(value)) => value,
        _ => default.to_string(),
    }
}

fn setup_key(id: i64, field: &str) -> String {
    format!("setup:{id}:{field}")
}

fn setup_field_set(shared: &Shared, id: i64, field: i64, value: f64) {
    let key = setup_key(id, &format!("field:{field}"));
    if shared.object_field(CAMERA_SETUP_STATE_ID, &key).is_none() {
        let count = match shared.object_field(CAMERA_SETUP_STATE_ID, &setup_key(id, "fieldcount")) {
            Some(FieldValue::Int(value)) => value,
            _ => 0,
        } + 1;
        shared.set_object_int(CAMERA_SETUP_STATE_ID, &setup_key(id, "fieldcount"), count);
        shared.set_object_int(
            CAMERA_SETUP_STATE_ID,
            &setup_key(id, &format!("fieldkey:{count}")),
            field,
        );
    }
    shared.set_object_real(CAMERA_SETUP_STATE_ID, &key, value);
}

fn setup_number(shared: &Shared, id: i64, field: &str, default: f64) -> f64 {
    match shared.object_field(CAMERA_SETUP_STATE_ID, &setup_key(id, field)) {
        Some(FieldValue::Real(value)) => value,
        Some(FieldValue::Int(value)) => value as f64,
        _ => default,
    }
}

fn alliance_key(src: i64, dst: i64, field: &str) -> String {
    format!("alliance:{src}:{dst}:{field}")
}

fn set_alliance(shared: &Shared, src: i64, dst: i64, which: i64, value: bool) {
    let key = alliance_key(src, dst, &format!("flag:{which}"));
    if shared.object_field(PLAYER_STATE_ID, &key).is_none() {
        let count = match shared.object_field(PLAYER_STATE_ID, &alliance_key(src, dst, "count")) {
            Some(FieldValue::Int(value)) => value,
            _ => 0,
        } + 1;
        shared.set_object_int(PLAYER_STATE_ID, &alliance_key(src, dst, "count"), count);
        shared.set_object_int(
            PLAYER_STATE_ID,
            &alliance_key(src, dst, &format!("key:{count}")),
            which,
        );
    }
    shared.set_object_bool(PLAYER_STATE_ID, &key, value);
}

fn player_is_ally(shared: &Shared, src: i64, dst: i64) -> bool {
    if src < 0 || dst < 0 {
        return false;
    }
    if src == dst {
        return true;
    }
    let count = match shared.object_field(PLAYER_STATE_ID, &alliance_key(src, dst, "count")) {
        Some(FieldValue::Int(value)) => value,
        _ => 0,
    };
    for i in 1..=count {
        let Some(which) = (match shared.object_field(
            PLAYER_STATE_ID,
            &alliance_key(src, dst, &format!("key:{i}")),
        ) {
            Some(FieldValue::Int(value)) => Some(value),
            _ => None,
        }) else {
            continue;
        };
        if let Some(FieldValue::Bool(true)) = shared.object_field(
            PLAYER_STATE_ID,
            &alliance_key(src, dst, &format!("flag:{which}")),
        ) {
            return true;
        }
    }
    match (
        player_int_opt(shared, src, "team"),
        player_int_opt(shared, dst, "team"),
    ) {
        (Some(a), Some(b)) => a == b,
        _ => false,
    }
}

fn append_ping(shared: &Shared, x: f64, y: f64, duration: f64) {
    let count = match shared.object_field(PING_STATE_ID, "pings.count") {
        Some(FieldValue::Int(value)) => value,
        _ => 0,
    } + 1;
    shared.set_object_int(PING_STATE_ID, "pings.count", count);
    let prefix = format!("ping:{count}:");
    shared.set_object_real(PING_STATE_ID, &format!("{prefix}x"), x);
    shared.set_object_real(PING_STATE_ID, &format!("{prefix}y"), y);
    shared.set_object_real(PING_STATE_ID, &format!("{prefix}duration"), duration);
    shared.set_object_real(PING_STATE_ID, &format!("{prefix}time"), 0.0);
}

fn stock_unit_prefix(unit_id: i64) -> String {
    format!("stock:unit:{unit_id}:")
}

fn stock_set_entry(
    shared: &Shared,
    prefix: &str,
    kind: &str,
    type_id: i64,
    current: i64,
    maximum: i64,
) {
    let entry = format!("{prefix}{kind}:{type_id}:");
    shared.set_object_bool(WORLD_STATE_ID, &format!("{entry}exists"), true);
    shared.set_object_int(WORLD_STATE_ID, &format!("{entry}current"), current);
    shared.set_object_int(WORLD_STATE_ID, &format!("{entry}max"), maximum);
}

fn stock_clear_entry(shared: &Shared, prefix: &str, kind: &str, type_id: i64) {
    shared.clear_object_prefix(WORLD_STATE_ID, &format!("{prefix}{kind}:{type_id}:"));
}

/// `(operation, kind)` for game-cache natives that the VM serves directly.
fn cache_operation(name: &str) -> Option<(&'static str, &'static str)> {
    if name == "FlushGameCache" {
        return Some(("flush_cache", ""));
    }
    if name == "FlushStoredMission" {
        return Some(("flush_mission", ""));
    }
    let kind = if name.ends_with("Integer") {
        "integer"
    } else if name.ends_with("Real") {
        "real"
    } else if name.ends_with("Boolean") {
        "boolean"
    } else if name.ends_with("String") {
        "string"
    } else if name.ends_with("Unit") {
        "unit"
    } else {
        return None;
    };
    let operation = if name.starts_with("Store") {
        "store"
    } else if name.starts_with("GetStored") {
        "get"
    } else if name.starts_with("HaveStored") {
        "have"
    } else if name.starts_with("FlushStored") {
        "flush"
    } else if name.starts_with("SyncStored") {
        "sync"
    } else {
        return None;
    };
    Some((operation, kind))
}

fn cache_invoke(shared: &Shared, name: &str, args: &[Value]) -> Option<Value> {
    let (operation, kind) = cache_operation(name)?;
    let cache = handle_id_value(args.first()) as u32;
    if operation == "flush_cache" {
        shared.cache_flush(cache);
        return None;
    }
    let mission = string_value(args.get(1));
    if operation == "flush_mission" {
        shared.cache_flush_prefix(cache, &format!("{mission}\0"));
        return None;
    }
    let key = format!("{mission}\0{}", string_value(args.get(2)));
    match operation {
        "store" => {
            let value = match kind {
                "integer" => CacheValue::Int(int_value(args.get(3))),
                "real" => CacheValue::Real(f64::from(real_value(args.get(3)))),
                "boolean" => CacheValue::Bool(bool_value(args.get(3))),
                "string" => CacheValue::Str(string_value(args.get(3))),
                "unit" => CacheValue::Handle(handle_id_value(args.get(3)) as u32),
                _ => return None,
            };
            shared.cache_store(cache, key, kind, value);
            if kind == "string" || kind == "unit" {
                Some(Value::Boolean(true))
            } else {
                None
            }
        }
        "get" => match shared.cache_get(cache, &key, kind) {
            Some(CacheValue::Int(value)) => Some(Value::Integer(value as i32)),
            Some(CacheValue::Real(value)) => Some(Value::Real((value as f32).to_bits())),
            Some(CacheValue::Bool(value)) => Some(Value::Boolean(value)),
            Some(CacheValue::Str(value)) => Some(Value::string(&value)),
            Some(CacheValue::Handle(id)) if id != 0 => Some(Value::Handle(Some(id))),
            _ => match kind {
                "integer" => Some(Value::Integer(0)),
                "real" => Some(Value::Real(0)),
                "boolean" => Some(Value::Boolean(false)),
                "string" => Some(Value::string("")),
                _ => Some(Value::Handle(None)),
            },
        },
        "have" => Some(Value::Boolean(shared.cache_has(cache, &key, kind))),
        "flush" => {
            shared.cache_remove(cache, &key, kind);
            None
        }
        "sync" => None,
        _ => None,
    }
}

fn register_bridge_cache_native(
    table: &mut ow3_jass::vm::Natives,
    shared: &Rc<Shared>,
    declaration: &str,
    name: &str,
) {
    let shared = shared.clone();
    let name = name.to_owned();
    table.register(
        declaration,
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(cache_invoke(&shared, &name, args))
            },
        ),
    );
}

fn hashtable_scalar_kind(kind: &str) -> bool {
    matches!(kind, "integer" | "real" | "boolean" | "string")
}

fn hashtable_handle_kind(type_name: &str) -> String {
    let kind = match type_name {
        "TriggerEvent" => "event",
        "TriggerAction" => "triggeraction",
        "TriggerCondition" => "triggercondition",
        "BooleanExpr" => "boolexpr",
        "Filter" => "filterfunc",
        "Condition" => "conditionfunc",
        "Ability" => "ability",
        "ItemPool" => "itempool",
        "UnitPool" => "unitpool",
        "FogState" => "fogstate",
        "Hashtable" => "hashtable",
        "GameCache" => "gamecache",
        "Agent" => "agent",
        "Widget" => "widget",
        other => {
            let mut chars = other.chars();
            return match chars.next() {
                Some(first) => {
                    let mut out = first.to_ascii_lowercase().to_string();
                    out.push_str(chars.as_str());
                    out.to_ascii_lowercase()
                }
                None => String::new(),
            };
        }
    };
    kind.to_owned()
}

fn hashtable_suffix_kind(suffix: &str) -> Option<String> {
    if let Some(type_name) = suffix.strip_suffix("Handle") {
        return Some(hashtable_handle_kind(type_name));
    }
    match suffix {
        "Integer" => Some("integer".to_owned()),
        "Real" => Some("real".to_owned()),
        "Boolean" => Some("boolean".to_owned()),
        "Str" | "String" => Some("string".to_owned()),
        _ => None,
    }
}

/// `(operation, kind)` for hashtable natives served by the VM.
fn hashtable_operation(name: &str) -> Option<(&'static str, Option<String>)> {
    match name {
        "FlushParentHashtable" => return Some(("flush_parent", None)),
        "FlushChildHashtable" => return Some(("flush_child", None)),
        "HaveSavedHandle" => return Some(("have_handle", None)),
        "RemoveSavedHandle" => return Some(("remove_handle", None)),
        _ => {}
    }
    if let Some(suffix) = name.strip_prefix("Save") {
        if let Some(kind) = hashtable_suffix_kind(suffix) {
            return Some(("save", Some(kind)));
        }
    } else if let Some(suffix) = name.strip_prefix("Load") {
        if let Some(kind) = hashtable_suffix_kind(suffix) {
            return Some(("load", Some(kind)));
        }
    } else if let Some(suffix) = name.strip_prefix("HaveSaved") {
        if let Some(kind) = hashtable_suffix_kind(suffix) {
            if hashtable_scalar_kind(&kind) {
                return Some(("have", Some(kind)));
            }
        }
    } else if let Some(suffix) = name.strip_prefix("RemoveSaved") {
        if let Some(kind) = hashtable_suffix_kind(suffix) {
            if hashtable_scalar_kind(&kind) {
                return Some(("remove", Some(kind)));
            }
        }
    }
    None
}

fn hashtable_invoke(shared: &Shared, name: &str, args: &[Value]) -> Option<Value> {
    let (operation, kind) = hashtable_operation(name)?;
    let handle = handle_id_value(args.first()) as u32;
    match operation {
        "flush_parent" => {
            shared.hashtable_flush(handle);
            None
        }
        "flush_child" => {
            shared.hashtable_flush_child(handle, int_value(args.get(1)) as i32);
            None
        }
        "have_handle" => {
            let entry = shared.hashtable_get(
                handle,
                int_value(args.get(1)) as i32,
                int_value(args.get(2)) as i32,
            );
            Some(Value::Boolean(
                entry.is_some_and(|entry| !hashtable_scalar_kind(&entry.kind)),
            ))
        }
        "remove_handle" => {
            let parent = int_value(args.get(1)) as i32;
            let child = int_value(args.get(2)) as i32;
            if let Some(entry) = shared.hashtable_get(handle, parent, child) {
                if !hashtable_scalar_kind(&entry.kind) {
                    shared.hashtable_remove(handle, parent, child, None);
                }
            }
            None
        }
        "save" => {
            let kind = kind?;
            let value = if kind == "integer" {
                HashtableValue::Int(int_value(args.get(3)))
            } else if kind == "real" {
                HashtableValue::Real(f64::from(real_value(args.get(3))))
            } else if kind == "boolean" {
                HashtableValue::Bool(bool_value(args.get(3)))
            } else if kind == "string" {
                HashtableValue::Str(string_value(args.get(3)))
            } else {
                HashtableValue::Handle(handle_id_value(args.get(3)) as u32)
            };
            shared.hashtable_set(
                handle,
                int_value(args.get(1)) as i32,
                int_value(args.get(2)) as i32,
                HashtableEntry {
                    kind: kind.clone(),
                    value,
                    handle_type: None,
                },
            );
            if kind == "string" || name.ends_with("Handle") {
                Some(Value::Boolean(true))
            } else {
                None
            }
        }
        "load" => {
            let kind = kind?;
            let entry = shared.hashtable_get(
                handle,
                int_value(args.get(1)) as i32,
                int_value(args.get(2)) as i32,
            );
            match entry {
                Some(entry) if entry.kind == kind => match entry.value {
                    HashtableValue::Int(value) => Some(Value::Integer(value as i32)),
                    HashtableValue::Real(value) => Some(Value::Real((value as f32).to_bits())),
                    HashtableValue::Bool(value) => Some(Value::Boolean(value)),
                    HashtableValue::Str(value) => Some(Value::string(&value)),
                    HashtableValue::Handle(id) if id != 0 => Some(Value::Handle(Some(id))),
                    HashtableValue::Handle(_) => Some(Value::Handle(None)),
                },
                _ => match kind.as_str() {
                    "integer" => Some(Value::Integer(0)),
                    "real" => Some(Value::Real(0)),
                    "boolean" => Some(Value::Boolean(false)),
                    "string" => Some(Value::string("")),
                    _ => Some(Value::Handle(None)),
                },
            }
        }
        "have" => {
            let kind = kind?;
            let entry = shared.hashtable_get(
                handle,
                int_value(args.get(1)) as i32,
                int_value(args.get(2)) as i32,
            );
            Some(Value::Boolean(
                entry.is_some_and(|entry| entry.kind == kind),
            ))
        }
        "remove" => {
            let kind = kind?;
            shared.hashtable_remove(
                handle,
                int_value(args.get(1)) as i32,
                int_value(args.get(2)) as i32,
                Some(&kind),
            );
            None
        }
        _ => None,
    }
}

fn register_bridge_hashtable_native(
    table: &mut ow3_jass::vm::Natives,
    shared: &Rc<Shared>,
    declaration: &str,
    name: &str,
) {
    let shared = shared.clone();
    let name = name.to_owned();
    table.register(
        declaration,
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(hashtable_invoke(&shared, &name, args))
            },
        ),
    );
}

/// Stateful common.j natives implemented by the VM DLL before the Lua hook.
/// RNG state lives in [`Shared`] so `ctx.rng` in SIM and JASS see one sequence.
fn register_bridge_stateful_natives(table: &mut ow3_jass::vm::Natives, shared: &Rc<Shared>) {
    let seed_shared = shared.clone();
    table.register(
        "native SetRandomSeed takes integer seed returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                seed_shared.seed_rng(Some(int_value(args.first())));
                Ok(None)
            },
        ),
    );
    let int_shared = shared.clone();
    table.register(
        "native GetRandomInt takes integer lowBound, integer highBound returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let low = int_value(args.first());
                let high = int_value(args.get(1));
                Ok(Some(Value::Integer(
                    int_shared.next_random_int(low, high) as i32
                )))
            },
        ),
    );
    let real_shared = shared.clone();
    table.register(
        "native GetRandomReal takes real lowBound, real highBound returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let mut low = real_value(args.first());
                let mut high = real_value(args.get(1));
                if low > high {
                    std::mem::swap(&mut low, &mut high);
                }
                let unit = real_shared.next_random_real();
                let value = f64::from(low) + (f64::from(high) - f64::from(low)) * unit;
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let speed_get_shared = shared.clone();
    table.register(
        "native GetGameSpeed takes nothing returns gamespeed",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Handle(Some(
                    speed_get_shared.game_speed() as u32
                ))))
            },
        ),
    );
    let speed_set_shared = shared.clone();
    table.register(
        "native SetGameSpeed takes gamespeed speed returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                speed_set_shared.set_game_speed(handle_id_value(args.first()));
                Ok(None)
            },
        ),
    );
    let difficulty_get_shared = shared.clone();
    table.register(
        "native GetGameDifficulty takes nothing returns gamedifficulty",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Handle(Some(
                    difficulty_get_shared.game_difficulty() as u32,
                ))))
            },
        ),
    );
    let difficulty_set_shared = shared.clone();
    table.register(
        "native SetGameDifficulty takes gamedifficulty difficulty returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                difficulty_set_shared.set_game_difficulty(handle_id_value(args.first()));
                Ok(None)
            },
        ),
    );
    let pause_shared = shared.clone();
    table.register(
        "native PauseGame takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                pause_shared.set_game_paused(bool_value(args.first()));
                Ok(None)
            },
        ),
    );
    let ended_shared = shared.clone();
    table.register(
        "native EndGame takes boolean showScores returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ended_shared.set_game_ended(true);
                Ok(None)
            },
        ),
    );
    let game_type_get_shared = shared.clone();
    table.register(
        "native IsGameTypeSupported takes gametype gameType returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    game_type_get_shared
                        .is_game_type_supported(handle_id_value(args.first()) as i32),
                )))
            },
        ),
    );
    let game_type_set_shared = shared.clone();
    table.register(
        "native SetGameTypeSupported takes gametype gameType, boolean supported returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                game_type_set_shared.set_game_type_supported(
                    handle_id_value(args.first()) as i32,
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let unit_pool_add_shared = shared.clone();
    table.register(
        "native UnitPoolAddUnitType takes unitpool whichPool, integer unitId, real weight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                unit_pool_add_shared.pool_add(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)) as i32,
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let unit_pool_remove_shared = shared.clone();
    table.register(
        "native UnitPoolRemoveUnitType takes unitpool whichPool, integer unitId returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                unit_pool_remove_shared.pool_remove(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)) as i32,
                );
                Ok(None)
            },
        ),
    );
    let item_pool_add_shared = shared.clone();
    table.register(
        "native ItemPoolAddItemType takes itempool whichPool, integer itemId, real weight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                item_pool_add_shared.pool_add(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)) as i32,
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let item_pool_remove_shared = shared.clone();
    table.register(
        "native ItemPoolRemoveItemType takes itempool whichPool, integer itemId returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                item_pool_remove_shared.pool_remove(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)) as i32,
                );
                Ok(None)
            },
        ),
    );
    table.register(
        "native SaveGameExists takes string file returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(false)))
            },
        ),
    );
    table.register(
        "native LoadGame takes string name, boolean doScoreScreen returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> { Ok(None) },
        ),
    );
    table.register(
        "native SaveGameCache takes gamecache whichCache returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(false)))
            },
        ),
    );
    table.register(
        "native ReloadGameCachesFromDisk takes nothing returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(false)))
            },
        ),
    );
    table.register(
        "native ReloadGame takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> { Ok(None) },
        ),
    );
    table.register(
        "native GetGamePlacement takes nothing returns placement",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Handle(Some(0))))
            },
        ),
    );
    table.register(
        "native SetGamePlacement takes placement place returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> { Ok(None) },
        ),
    );
    table.register(
        "native GetTournamentFinishSoonTimeRemaining takes nothing returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> { Ok(Some(Value::Real(0))) },
        ),
    );
    table.register(
        "native GetGameTypeSelected takes nothing returns gametype",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Handle(Some(0))))
            },
        ),
    );
    let int_state_shared = shared.clone();
    table.register(
        "native GetIntegerGameState takes igamestate state returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    int_state_shared.int_game_state(handle_id_value(args.first()) as i32) as i32,
                )))
            },
        ),
    );
    let float_state_shared = shared.clone();
    table.register(
        "native GetFloatGameState takes fgamestate state returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let state = handle_id_value(args.first()) as i32;
                let value = if state == 2 {
                    float_state_shared.time_of_day()
                } else {
                    float_state_shared.float_game_state(state)
                };
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let time_scale_shared = shared.clone();
    table.register(
        "native GetTimeOfDayScale takes nothing returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Real(
                    (time_scale_shared.time_scale() as f32).to_bits(),
                )))
            },
        ),
    );
    let suspend_tod_shared = shared.clone();
    table.register(
        "native SuspendTimeOfDay takes boolean suspend returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                suspend_tod_shared.set_tod_suspended(bool_value(args.first()));
                Ok(None)
            },
        ),
    );
    let int_state_set_shared = shared.clone();
    table.register(
        "native SetIntegerGameState takes igamestate state, integer value returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let state = handle_id_value(args.first()) as i32;
                let new_value = int_value(args.get(1));
                let old_value = int_state_set_shared.int_game_state(state);
                int_state_set_shared.set_int_game_state(state, new_value);
                if new_value != old_value {
                    notify_game_state(
                        &int_state_set_shared,
                        state,
                        old_value as f64,
                        new_value as f64,
                    );
                }
                Ok(None)
            },
        ),
    );
    let float_state_set_shared = shared.clone();
    table.register(
        "native SetFloatGameState takes fgamestate state, real value returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let state = handle_id_value(args.first()) as i32;
                let value = f64::from(real_value(args.get(1)));
                if state == 2 {
                    let old_value = float_state_set_shared.time_of_day();
                    let day_length = float_state_set_shared.day_length();
                    let day_length = if day_length == 0.0 { 480.0 } else { day_length };
                    let start = (value
                        - float_state_set_shared.game_time() * float_state_set_shared.time_scale()
                            / day_length
                            * 24.0)
                        .rem_euclid(24.0);
                    float_state_set_shared.set_time_of_day_start(start);
                    let new_value = value.rem_euclid(24.0);
                    float_state_set_shared.set_time_of_day(new_value);
                    if new_value != old_value {
                        notify_game_state(&float_state_set_shared, state, old_value, new_value);
                    }
                } else {
                    let old_value = float_state_set_shared.float_game_state(state);
                    float_state_set_shared.set_float_game_state(state, value);
                    if value != old_value {
                        notify_game_state(&float_state_set_shared, state, old_value, value);
                    }
                }
                Ok(None)
            },
        ),
    );
    let time_scale_set_shared = shared.clone();
    table.register(
        "native SetTimeOfDayScale takes real scale returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let scale = f64::from(real_value(args.first()));
                let current = time_scale_set_shared.time_of_day();
                let day_length = time_scale_set_shared.day_length();
                let day_length = if day_length == 0.0 { 480.0 } else { day_length };
                let start = (current
                    - time_scale_set_shared.game_time() * scale / day_length * 24.0)
                    .rem_euclid(24.0);
                time_scale_set_shared.set_time_scale(scale);
                time_scale_set_shared.set_time_of_day_start(start);
                Ok(None)
            },
        ),
    );
    let group_add_shared = shared.clone();
    table.register(
        "native GroupAddUnit takes group whichGroup, unit whichUnit returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                group_add_shared.group_add(
                    handle_id_value(args.first()) as u32,
                    handle_id_value(args.get(1)) as u32,
                );
                Ok(None)
            },
        ),
    );
    let group_remove_shared = shared.clone();
    table.register(
        "native GroupRemoveUnit takes group whichGroup, unit whichUnit returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                group_remove_shared.group_remove(
                    handle_id_value(args.first()) as u32,
                    handle_id_value(args.get(1)) as u32,
                );
                Ok(None)
            },
        ),
    );
    let group_clear_shared = shared.clone();
    table.register(
        "native GroupClear takes group whichGroup returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                group_clear_shared.group_clear(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let group_contains_shared = shared.clone();
    table.register(
        "native IsUnitInGroup takes unit whichUnit, group whichGroup returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(group_contains_shared.group_contains(
                    handle_id_value(args.get(1)) as u32,
                    handle_id_value(args.first()) as u32,
                ))))
            },
        ),
    );
    let force_add_shared = shared.clone();
    table.register(
        "native ForceAddPlayer takes force whichForce, player whichPlayer returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let force = handle_id_value(args.first()) as u32;
                if let Some(index) =
                    force_add_shared.player_index(handle_id_value(args.get(1)) as u32)
                {
                    force_add_shared.group_add(force, index as u32);
                }
                Ok(None)
            },
        ),
    );
    let force_remove_shared = shared.clone();
    table.register(
        "native ForceRemovePlayer takes force whichForce, player whichPlayer returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let force = handle_id_value(args.first()) as u32;
                if let Some(index) =
                    force_remove_shared.player_index(handle_id_value(args.get(1)) as u32)
                {
                    force_remove_shared.group_remove(force, index as u32);
                }
                Ok(None)
            },
        ),
    );
    let force_clear_shared = shared.clone();
    table.register(
        "native ForceClear takes force whichForce returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                force_clear_shared.group_clear(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let force_contains_shared = shared.clone();
    table.register(
        "native IsPlayerInForce takes player whichPlayer, force whichForce returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let force = handle_id_value(args.get(1)) as u32;
                let member = force_contains_shared
                    .player_index(handle_id_value(args.first()) as u32)
                    .is_some_and(|index| force_contains_shared.group_contains(force, index as u32));
                Ok(Some(Value::Boolean(member)))
            },
        ),
    );
    let region_add_shared = shared.clone();
    table.register(
        "native RegionAddCell takes region whichRegion, real x, real y returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let x = f64::from(real_value(args.get(1)));
                let y = f64::from(real_value(args.get(2)));
                region_add_shared.region_add(
                    handle_id_value(args.first()) as u32,
                    RegionRect {
                        minx: x,
                        miny: y,
                        maxx: x + 128.0,
                        maxy: y + 128.0,
                    },
                );
                Ok(None)
            },
        ),
    );
    let region_clear_cell_shared = shared.clone();
    table.register(
        "native RegionClearCell takes region whichRegion, real x, real y returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                region_clear_cell_shared.region_clear_cell(
                    handle_id_value(args.first()) as u32,
                    f64::from(real_value(args.get(1))),
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let region_contains_shared = shared.clone();
    table.register(
        "native IsPointInRegion takes region whichRegion, real x, real y returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    region_contains_shared.region_contains(
                        handle_id_value(args.first()) as u32,
                        f64::from(real_value(args.get(1))),
                        f64::from(real_value(args.get(2))),
                    ),
                )))
            },
        ),
    );
    let rect_minx_shared = shared.clone();
    table.register(
        "native GetRectMinX takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_minx_shared
                    .rect_get_field(handle_id_value(args.first()) as u32, 0)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let rect_miny_shared = shared.clone();
    table.register(
        "native GetRectMinY takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_miny_shared
                    .rect_get_field(handle_id_value(args.first()) as u32, 1)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let rect_maxx_shared = shared.clone();
    table.register(
        "native GetRectMaxX takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_maxx_shared
                    .rect_get_field(handle_id_value(args.first()) as u32, 2)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let rect_maxy_shared = shared.clone();
    table.register(
        "native GetRectMaxY takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_maxy_shared
                    .rect_get_field(handle_id_value(args.first()) as u32, 3)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let rect_centerx_shared = shared.clone();
    table.register(
        "native GetRectCenterX takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_centerx_shared
                    .rect_get(handle_id_value(args.first()) as u32)
                    .map(|rect| (rect.minx + rect.maxx) / 2.0)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let rect_centery_shared = shared.clone();
    table.register(
        "native GetRectCenterY takes rect whichRect returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = rect_centery_shared
                    .rect_get(handle_id_value(args.first()) as u32)
                    .map(|rect| (rect.miny + rect.maxy) / 2.0)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let set_rect_shared = shared.clone();
    table.register(
        "native SetRect takes rect whichRect, real minx, real miny, real maxx, real maxy returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_rect_shared.rect_set(
                    handle_id_value(args.first()) as u32,
                    RectCoords {
                        minx: f64::from(real_value(args.get(1))),
                        miny: f64::from(real_value(args.get(2))),
                        maxx: f64::from(real_value(args.get(3))),
                        maxy: f64::from(real_value(args.get(4))),
                    },
                );
                Ok(None)
            },
        ),
    );
    let move_rect_shared = shared.clone();
    table.register(
        "native MoveRectTo takes rect whichRect, real newCenterX, real newCenterY returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                if let Some(rect) = move_rect_shared.rect_get(handle) {
                    let x = f64::from(real_value(args.get(1)));
                    let y = f64::from(real_value(args.get(2)));
                    let w = rect.maxx - rect.minx;
                    let h = rect.maxy - rect.miny;
                    move_rect_shared.rect_set(
                        handle,
                        RectCoords {
                            minx: x,
                            miny: y,
                            maxx: x + w,
                            maxy: y + h,
                        },
                    );
                }
                Ok(None)
            },
        ),
    );
    let region_add_rect_shared = shared.clone();
    table.register(
        "native RegionAddRect takes region whichRegion, rect whichRect returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some(rect) =
                    region_add_rect_shared.rect_get(handle_id_value(args.get(1)) as u32)
                {
                    region_add_rect_shared.region_add(
                        handle_id_value(args.first()) as u32,
                        RegionRect {
                            minx: rect.minx,
                            miny: rect.miny,
                            maxx: rect.maxx,
                            maxy: rect.maxy,
                        },
                    );
                }
                Ok(None)
            },
        ),
    );
    let region_clear_rect_shared = shared.clone();
    table.register(
        "native RegionClearRect takes region whichRegion, rect whichRect returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some(rect) =
                    region_clear_rect_shared.rect_get(handle_id_value(args.get(1)) as u32)
                {
                    region_clear_rect_shared.region_remove_rect(
                        handle_id_value(args.first()) as u32,
                        rect.minx,
                        rect.miny,
                        rect.maxx,
                        rect.maxy,
                    );
                }
                Ok(None)
            },
        ),
    );
    let location_x_shared = shared.clone();
    table.register(
        "native GetLocationX takes location whichLocation returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = location_x_shared
                    .location_get_field(handle_id_value(args.first()) as u32, 0)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let location_y_shared = shared.clone();
    table.register(
        "native GetLocationY takes location whichLocation returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = location_y_shared
                    .location_get_field(handle_id_value(args.first()) as u32, 1)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let location_z_shared = shared.clone();
    table.register(
        "native GetLocationZ takes location whichLocation returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = location_z_shared
                    .location_get_field(handle_id_value(args.first()) as u32, 2)
                    .unwrap_or(0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let move_location_shared = shared.clone();
    table.register(
        "native MoveLocation takes location whichLocation, real newX, real newY returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                move_location_shared.location_set_field(
                    handle,
                    0,
                    f64::from(real_value(args.get(1))),
                );
                move_location_shared.location_set_field(
                    handle,
                    1,
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let location_in_region_shared = shared.clone();
    table.register(
        "native IsLocationInRegion takes region whichRegion, location whichLocation returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let inside = location_in_region_shared
                    .location_get(handle_id_value(args.get(1)) as u32)
                    .is_some_and(|location| {
                        location_in_region_shared.region_contains(
                            handle_id_value(args.first()) as u32,
                            location.x,
                            location.y,
                        )
                    });
                Ok(Some(Value::Boolean(inside)))
            },
        ),
    );
    let region_add_cell_at_loc_shared = shared.clone();
    table.register(
        "native RegionAddCellAtLoc takes region whichRegion, location whichLocation returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some(location) = region_add_cell_at_loc_shared
                    .location_get(handle_id_value(args.get(1)) as u32)
                {
                    region_add_cell_at_loc_shared.region_add(
                        handle_id_value(args.first()) as u32,
                        RegionRect {
                            minx: location.x,
                            miny: location.y,
                            maxx: location.x + 128.0,
                            maxy: location.y + 128.0,
                        },
                    );
                }
                Ok(None)
            },
        ),
    );
    let region_clear_cell_at_loc_shared = shared.clone();
    table.register(
        "native RegionClearCellAtLoc takes region whichRegion, location whichLocation returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some(location) = region_clear_cell_at_loc_shared
                    .location_get(handle_id_value(args.get(1)) as u32)
                {
                    region_clear_cell_at_loc_shared.region_clear_cell(
                        handle_id_value(args.first()) as u32,
                        location.x,
                        location.y,
                    );
                }
                Ok(None)
            },
        ),
    );
    let move_rect_to_loc_shared = shared.clone();
    table.register(
        "native MoveRectToLoc takes rect whichRect, location newCenterLoc returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let rect_handle = handle_id_value(args.first()) as u32;
                if let (Some(rect), Some(location)) = (
                    move_rect_to_loc_shared.rect_get(rect_handle),
                    move_rect_to_loc_shared.location_get(handle_id_value(args.get(1)) as u32),
                ) {
                    let w = rect.maxx - rect.minx;
                    let h = rect.maxy - rect.miny;
                    move_rect_to_loc_shared.rect_set(
                        rect_handle,
                        RectCoords {
                            minx: location.x,
                            miny: location.y,
                            maxx: location.x + w,
                            maxy: location.y + h,
                        },
                    );
                }
                Ok(None)
            },
        ),
    );
    let set_rect_from_loc_shared = shared.clone();
    table.register(
        "native SetRectFromLoc takes rect whichRect, location minLoc, location maxLoc returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let (Some(min_loc), Some(max_loc)) = (
                    set_rect_from_loc_shared.location_get(handle_id_value(args.get(1)) as u32),
                    set_rect_from_loc_shared.location_get(handle_id_value(args.get(2)) as u32),
                ) {
                    set_rect_from_loc_shared.rect_set(
                        handle_id_value(args.first()) as u32,
                        RectCoords {
                            minx: min_loc.x,
                            miny: min_loc.y,
                            maxx: max_loc.x,
                            maxy: max_loc.y,
                        },
                    );
                }
                Ok(None)
            },
        ),
    );
    let td_title_shared = shared.clone();
    table.register(
        "native TimerDialogSetTitle takes timerdialog whichDialog, string title returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                td_title_shared.set_timerdialog_title(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let td_title_color_shared = shared.clone();
    table.register(
        "native TimerDialogSetTitleColor takes timerdialog whichDialog, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let color = [
                    int_value(args.get(1)) as i32,
                    int_value(args.get(2)) as i32,
                    int_value(args.get(3)) as i32,
                    int_value(args.get(4)) as i32,
                ];
                td_title_color_shared.set_timerdialog_color(
                    handle_id_value(args.first()) as u32,
                    0,
                    color,
                );
                Ok(None)
            },
        ),
    );
    let td_time_color_shared = shared.clone();
    table.register(
        "native TimerDialogSetTimeColor takes timerdialog whichDialog, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let color = [
                    int_value(args.get(1)) as i32,
                    int_value(args.get(2)) as i32,
                    int_value(args.get(3)) as i32,
                    int_value(args.get(4)) as i32,
                ];
                td_time_color_shared.set_timerdialog_color(
                    handle_id_value(args.first()) as u32,
                    1,
                    color,
                );
                Ok(None)
            },
        ),
    );
    let td_speed_shared = shared.clone();
    table.register(
        "native TimerDialogSetSpeed takes timerdialog whichDialog, real speedMultFactor returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                td_speed_shared.set_timerdialog_number(
                    handle_id_value(args.first()) as u32,
                    0,
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let td_remaining_shared = shared.clone();
    table.register(
        "native TimerDialogSetRealTimeRemaining takes timerdialog whichDialog, real timeRemaining returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let dialog = handle_id_value(args.first()) as u32;
                td_remaining_shared.set_timerdialog_number(
                    dialog,
                    1,
                    f64::from(real_value(args.get(1))),
                );
                td_remaining_shared.set_timerdialog_bool(dialog, 0, true);
                Ok(None)
            },
        ),
    );
    let td_display_shared = shared.clone();
    table.register(
        "native TimerDialogDisplay takes timerdialog whichDialog, boolean display returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                td_display_shared.set_timerdialog_bool(
                    handle_id_value(args.first()) as u32,
                    1,
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let td_displayed_shared = shared.clone();
    table.register(
        "native IsTimerDialogDisplayed takes timerdialog whichDialog returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    td_displayed_shared
                        .timerdialog_bool(handle_id_value(args.first()) as u32, 1)
                        .unwrap_or(false),
                )))
            },
        ),
    );
    let quest_title_shared = shared.clone();
    table.register(
        "native QuestSetTitle takes quest whichQuest, string title returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_title_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "title",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_description_shared = shared.clone();
    table.register(
        "native QuestSetDescription takes quest whichQuest, string description returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_description_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "description",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_icon_shared = shared.clone();
    table.register(
        "native QuestSetIconPath takes quest whichQuest, string iconPath returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_icon_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "icon",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_required_shared = shared.clone();
    table.register(
        "native QuestSetRequired takes quest whichQuest, boolean required returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_required_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "required",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_completed_shared = shared.clone();
    table.register(
        "native QuestSetCompleted takes quest whichQuest, boolean completed returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_completed_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "completed",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_failed_shared = shared.clone();
    table.register(
        "native QuestSetFailed takes quest whichQuest, boolean failed returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_failed_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "failed",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_discovered_shared = shared.clone();
    table.register(
        "native QuestSetDiscovered takes quest whichQuest, boolean discovered returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_discovered_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "discovered",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_enabled_shared = shared.clone();
    table.register(
        "native QuestSetEnabled takes quest whichQuest, boolean enabled returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_enabled_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "enabled",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_is_completed_shared = shared.clone();
    table.register(
        "native IsQuestCompleted takes quest whichQuest returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_is_completed_shared
                        .object_field(handle_id_value(args.first()) as u32, "completed")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let quest_is_failed_shared = shared.clone();
    table.register(
        "native IsQuestFailed takes quest whichQuest returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_is_failed_shared
                        .object_field(handle_id_value(args.first()) as u32, "failed")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let quest_is_discovered_shared = shared.clone();
    table.register(
        "native IsQuestDiscovered takes quest whichQuest returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_is_discovered_shared
                        .object_field(handle_id_value(args.first()) as u32, "discovered")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let quest_is_enabled_shared = shared.clone();
    table.register(
        "native IsQuestEnabled takes quest whichQuest returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_is_enabled_shared
                        .object_field(handle_id_value(args.first()) as u32, "enabled")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let quest_is_required_shared = shared.clone();
    table.register(
        "native IsQuestRequired takes quest whichQuest returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_is_required_shared
                        .object_field(handle_id_value(args.first()) as u32, "required")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let quest_item_completed_shared = shared.clone();
    table.register(
        "native QuestItemSetCompleted takes questitem whichItem, boolean completed returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_item_completed_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "completed",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_item_description_shared = shared.clone();
    table.register(
        "native QuestItemSetDescription takes questitem whichItem, string description returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                quest_item_description_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "description",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let quest_item_is_completed_shared = shared.clone();
    table.register(
        "native IsQuestItemCompleted takes questitem whichItem returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    quest_item_is_completed_shared
                        .object_field(handle_id_value(args.first()) as u32, "completed")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let dialog_message_shared = shared.clone();
    table.register(
        "native DialogSetMessage takes dialog whichDialog, string messageText returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                dialog_message_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "message",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let dialog_display_shared = shared.clone();
    table.register(
        "native DialogDisplay takes player whichPlayer, dialog whichDialog, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let player = handle_id_value(args.first()) as u32;
                let dialog = handle_id_value(args.get(1)) as u32;
                if let Some(index) = dialog_display_shared.player_index(player) {
                    dialog_display_shared.set_object_bool(
                        dialog,
                        &format!("shown:{index}"),
                        bool_value(args.get(2)),
                    );
                }
                Ok(None)
            },
        ),
    );
    let defeat_description_shared = shared.clone();
    table.register(
        "native DefeatConditionSetDescription takes defeatcondition whichCondition, string description returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                defeat_description_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "description",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let fog_start_shared = shared.clone();
    table.register(
        "native FogModifierStart takes fogmodifier whichFogModifier returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                fog_start_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "running",
                    true,
                );
                Ok(None)
            },
        ),
    );
    let fog_stop_shared = shared.clone();
    table.register(
        "native FogModifierStop takes fogmodifier whichFogModifier returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                fog_stop_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "running",
                    false,
                );
                Ok(None)
            },
        ),
    );
    let show_image_shared = shared.clone();
    table.register(
        "native ShowImage takes image whichImage, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                show_image_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "shown",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let image_position_shared = shared.clone();
    table.register(
        "native SetImagePosition takes image whichImage, real x, real y, real z returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                image_position_shared.set_object_real(
                    handle,
                    "pos_x",
                    f64::from(real_value(args.get(1))),
                );
                image_position_shared.set_object_real(
                    handle,
                    "pos_y",
                    f64::from(real_value(args.get(2))),
                );
                image_position_shared.set_object_real(
                    handle,
                    "pos_z",
                    f64::from(real_value(args.get(3))),
                );
                Ok(None)
            },
        ),
    );
    let image_color_shared = shared.clone();
    table.register(
        "native SetImageColor takes image whichImage, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                image_color_shared.set_object_int(handle, "color:r", int_value(args.get(1)));
                image_color_shared.set_object_int(handle, "color:g", int_value(args.get(2)));
                image_color_shared.set_object_int(handle, "color:b", int_value(args.get(3)));
                image_color_shared.set_object_int(handle, "color:a", int_value(args.get(4)));
                Ok(None)
            },
        ),
    );
    let image_render_shared = shared.clone();
    table.register(
        "native SetImageRender takes image whichImage, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                image_render_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "render",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let image_render_always_shared = shared.clone();
    table.register(
        "native SetImageRenderAlways takes image whichImage, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                image_render_always_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "render_always",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let image_above_water_shared = shared.clone();
    table.register(
        "native SetImageAboveWater takes image whichImage, boolean flag, boolean useWaterAlpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                image_above_water_shared.set_object_bool(
                    handle,
                    "above_water",
                    bool_value(args.get(1)),
                );
                image_above_water_shared.set_object_bool(
                    handle,
                    "water_alpha",
                    bool_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let image_type_shared = shared.clone();
    table.register(
        "native SetImageType takes image whichImage, integer imageType returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                image_type_shared.set_object_int(
                    handle_id_value(args.first()) as u32,
                    "image_type",
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let image_height_shared = shared.clone();
    table.register(
        "native SetImageConstantHeight takes image whichImage, boolean flag, real height returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                image_height_shared.set_object_bool(
                    handle,
                    "constant_height",
                    bool_value(args.get(1)),
                );
                image_height_shared.set_object_real(
                    handle,
                    "height",
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let ubersplat_render_shared = shared.clone();
    table.register(
        "native SetUbersplatRender takes ubersplat whichSplat, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ubersplat_render_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "render",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let ubersplat_render_always_shared = shared.clone();
    table.register(
        "native SetUbersplatRenderAlways takes ubersplat whichSplat, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ubersplat_render_always_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "render_always",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let ubersplat_show_shared = shared.clone();
    table.register(
        "native ShowUbersplat takes ubersplat whichSplat, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ubersplat_show_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "shown",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let ubersplat_reset_shared = shared.clone();
    table.register(
        "native ResetUbersplat takes ubersplat whichSplat returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                ubersplat_reset_shared.set_object_bool(handle, "finished", false);
                ubersplat_reset_shared.set_object_bool(handle, "shown", true);
                Ok(None)
            },
        ),
    );
    let ubersplat_finish_shared = shared.clone();
    table.register(
        "native FinishUbersplat takes ubersplat whichSplat returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ubersplat_finish_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "finished",
                    true,
                );
                Ok(None)
            },
        ),
    );
    let move_lightning_shared = shared.clone();
    table.register(
        "native MoveLightning takes lightning whichBolt, boolean checkVisibility, real x1, real y1, real x2, real y2 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                move_lightning_shared.set_object_bool(
                    handle,
                    "check_visibility",
                    bool_value(args.get(1)),
                );
                for (key, index) in [("x1", 2), ("y1", 3), ("x2", 4), ("y2", 5)] {
                    move_lightning_shared.set_object_real(
                        handle,
                        key,
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(Some(Value::Boolean(true)))
            },
        ),
    );
    let move_lightning_ex_shared = shared.clone();
    table.register(
        "native MoveLightningEx takes lightning whichBolt, boolean checkVisibility, real x1, real y1, real z1, real x2, real y2, real z2 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                move_lightning_ex_shared.set_object_bool(
                    handle,
                    "check_visibility",
                    bool_value(args.get(1)),
                );
                for (key, index) in [
                    ("x1", 2),
                    ("y1", 3),
                    ("z1", 4),
                    ("x2", 5),
                    ("y2", 6),
                    ("z2", 7),
                ] {
                    move_lightning_ex_shared.set_object_real(
                        handle,
                        key,
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(Some(Value::Boolean(true)))
            },
        ),
    );
    let lightning_color_shared = shared.clone();
    table.register(
        "native SetLightningColor takes lightning whichBolt, real r, real g, real b, real a returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                for (key, index) in [("color:r", 1), ("color:g", 2), ("color:b", 3), ("color:a", 4)] {
                    lightning_color_shared.set_object_real(
                        handle,
                        key,
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(Some(Value::Boolean(true)))
            },
        ),
    );
    for (name, key) in [
        ("GetLightningColorA", "color:a"),
        ("GetLightningColorB", "color:b"),
        ("GetLightningColorG", "color:g"),
        ("GetLightningColorR", "color:r"),
    ] {
        let lightning_get_shared = shared.clone();
        table.register(
            &format!("native {name} takes lightning whichBolt returns real"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let value = field_f64(
                        lightning_get_shared
                            .object_field(handle_id_value(args.first()) as u32, key),
                    );
                    Ok(Some(Value::Real((value as f32).to_bits())))
                },
            ),
        );
    }
    let lb_is_displayed_shared = shared.clone();
    table.register(
        "native IsLeaderboardDisplayed takes leaderboard p0 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    lb_is_displayed_shared.leaderboard_shown(handle_id_value(args.first()) as u32),
                )))
            },
        ),
    );
    let lb_add_shared = shared.clone();
    table.register(
        "native LeaderboardAddItem takes leaderboard p0, string p1, integer p2, player p3 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let player_id = player_id_arg(&lb_add_shared, args.get(3));
                lb_add_shared.leaderboard_add(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                    int_value(args.get(2)),
                    player_id,
                );
                Ok(None)
            },
        ),
    );
    let lb_clear_shared = shared.clone();
    table.register(
        "native LeaderboardClear takes leaderboard p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_clear_shared.leaderboard_clear(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let lb_display_shared = shared.clone();
    table.register(
        "native LeaderboardDisplay takes leaderboard p0, boolean p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_display_shared.leaderboard_display(
                    handle_id_value(args.first()) as u32,
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let lb_item_count_shared = shared.clone();
    table.register(
        "native LeaderboardGetItemCount takes leaderboard p0 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    lb_item_count_shared
                        .leaderboard_item_count(handle_id_value(args.first()) as u32)
                        as i32,
                )))
            },
        ),
    );
    let lb_label_text_shared = shared.clone();
    table.register(
        "native LeaderboardGetLabelText takes leaderboard p0 returns string",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::string(
                    &lb_label_text_shared.leaderboard_label(handle_id_value(args.first()) as u32),
                )))
            },
        ),
    );
    let lb_player_index_shared = shared.clone();
    table.register(
        "native LeaderboardGetPlayerIndex takes leaderboard p0, player p1 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = player_id_arg(&lb_player_index_shared, args.get(1)).unwrap_or(-1);
                Ok(Some(Value::Integer(
                    lb_player_index_shared
                        .leaderboard_player_index(handle_id_value(args.first()) as u32, pid)
                        as i32,
                )))
            },
        ),
    );
    let lb_has_player_shared = shared.clone();
    table.register(
        "native LeaderboardHasPlayerItem takes leaderboard p0, player p1 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = player_id_arg(&lb_has_player_shared, args.get(1)).unwrap_or(-1);
                Ok(Some(Value::Boolean(
                    lb_has_player_shared
                        .leaderboard_has_player(handle_id_value(args.first()) as u32, pid),
                )))
            },
        ),
    );
    let lb_remove_item_shared = shared.clone();
    table.register(
        "native LeaderboardRemoveItem takes leaderboard p0, integer p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_remove_item_shared.leaderboard_remove(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let lb_remove_player_shared = shared.clone();
    table.register(
        "native LeaderboardRemovePlayerItem takes leaderboard p0, player p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = player_id_arg(&lb_remove_player_shared, args.get(1)).unwrap_or(-1);
                lb_remove_player_shared
                    .leaderboard_remove_player(handle_id_value(args.first()) as u32, pid);
                Ok(None)
            },
        ),
    );
    let lb_item_label_shared = shared.clone();
    table.register(
        "native LeaderboardSetItemLabel takes leaderboard p0, integer p1, string p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_item_label_shared.leaderboard_set_item_label(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                    string_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let lb_item_label_color_shared = shared.clone();
    table.register(
        "native LeaderboardSetItemLabelColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4, integer p5 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_item_label_color_shared.leaderboard_set_item_label_color(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                    lb_color_from(args, 2),
                );
                Ok(None)
            },
        ),
    );
    let lb_item_style_shared = shared.clone();
    table.register(
        "native LeaderboardSetItemStyle takes leaderboard p0, integer p1, boolean p2, boolean p3, boolean p4 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_item_style_shared.leaderboard_set_item_style(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                    LbItemStyle {
                        label: bool_value(args.get(2)),
                        value: bool_value(args.get(3)),
                        icon: bool_value(args.get(4)),
                    },
                );
                Ok(None)
            },
        ),
    );
    let lb_item_value_shared = shared.clone();
    table.register(
        "native LeaderboardSetItemValue takes leaderboard p0, integer p1, integer p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_item_value_shared.leaderboard_set_item_value(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                    int_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let lb_item_value_color_shared = shared.clone();
    table.register(
        "native LeaderboardSetItemValueColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4, integer p5 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_item_value_color_shared.leaderboard_set_item_value_color(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                    lb_color_from(args, 2),
                );
                Ok(None)
            },
        ),
    );
    let lb_label_shared = shared.clone();
    table.register(
        "native LeaderboardSetLabel takes leaderboard p0, string p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_label_shared.leaderboard_set_label(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let lb_label_color_shared = shared.clone();
    table.register(
        "native LeaderboardSetLabelColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_label_color_shared.leaderboard_set_label_color(
                    handle_id_value(args.first()) as u32,
                    lb_color_from(args, 1),
                );
                Ok(None)
            },
        ),
    );
    let lb_size_shared = shared.clone();
    table.register(
        "native LeaderboardSetSizeByItemCount takes leaderboard p0, integer p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_size_shared.leaderboard_set_size(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let lb_style_shared = shared.clone();
    table.register(
        "native LeaderboardSetStyle takes leaderboard p0, boolean p1, boolean p2, boolean p3, boolean p4 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_style_shared.leaderboard_set_style(
                    handle_id_value(args.first()) as u32,
                    LbLabelStyle {
                        label: bool_value(args.get(1)),
                        names: bool_value(args.get(2)),
                        values: bool_value(args.get(3)),
                        icons: bool_value(args.get(4)),
                    },
                );
                Ok(None)
            },
        ),
    );
    let lb_value_color_shared = shared.clone();
    table.register(
        "native LeaderboardSetValueColor takes leaderboard p0, integer p1, integer p2, integer p3, integer p4 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                lb_value_color_shared.leaderboard_set_value_color(
                    handle_id_value(args.first()) as u32,
                    lb_color_from(args, 1),
                );
                Ok(None)
            },
        ),
    );
    for (name, key) in [
        ("LeaderboardSortItemsByLabel", 0u8),
        ("LeaderboardSortItemsByPlayer", 1u8),
        ("LeaderboardSortItemsByValue", 2u8),
    ] {
        let lb_sort_shared = shared.clone();
        table.register(
            &format!("native {name} takes leaderboard p0, boolean p1 returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    lb_sort_shared.leaderboard_sort(
                        handle_id_value(args.first()) as u32,
                        key,
                        bool_value(args.get(1)),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let texttag_text_shared = shared.clone();
    table.register(
        "native SetTextTagText takes texttag t, string s, real height returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                texttag_text_shared.set_object_str(handle, "text", &string_value(args.get(1)));
                texttag_text_shared.set_object_real(
                    handle,
                    "height",
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let texttag_pos_shared = shared.clone();
    table.register(
        "native SetTextTagPos takes texttag t, real x, real y, real heightOffset returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                texttag_pos_shared.set_object_real(handle, "x", f64::from(real_value(args.get(1))));
                texttag_pos_shared.set_object_real(handle, "y", f64::from(real_value(args.get(2))));
                texttag_pos_shared.set_object_real(handle, "z", f64::from(real_value(args.get(3))));
                texttag_pos_shared.clear_object_field(handle, "unit");
                Ok(None)
            },
        ),
    );
    let texttag_color_shared = shared.clone();
    table.register(
        "native SetTextTagColor takes texttag t, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                texttag_color_shared.set_object_int(handle, "color:r", int_value(args.get(1)));
                texttag_color_shared.set_object_int(handle, "color:g", int_value(args.get(2)));
                texttag_color_shared.set_object_int(handle, "color:b", int_value(args.get(3)));
                texttag_color_shared.set_object_int(handle, "color:a", int_value(args.get(4)));
                Ok(None)
            },
        ),
    );
    let texttag_velocity_shared = shared.clone();
    table.register(
        "native SetTextTagVelocity takes texttag t, real xvel, real yvel returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                texttag_velocity_shared.set_object_real(
                    handle,
                    "velocity_x",
                    f64::from(real_value(args.get(1))),
                );
                texttag_velocity_shared.set_object_real(
                    handle,
                    "velocity_y",
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let texttag_visibility_shared = shared.clone();
    table.register(
        "native SetTextTagVisibility takes texttag t, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                texttag_visibility_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "visible",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let texttag_fadepoint_shared = shared.clone();
    table.register(
        "native SetTextTagFadepoint takes texttag t, real fadepoint returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                texttag_fadepoint_shared.set_object_real(
                    handle_id_value(args.first()) as u32,
                    "fadepoint",
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let weather_enable_shared = shared.clone();
    table.register(
        "native EnableWeatherEffect takes weathereffect whichEffect, boolean enable returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                weather_enable_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "enabled",
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let play_music_shared = shared.clone();
    table.register(
        "native PlayMusic takes string musicName returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = MUSIC_STATE_ID;
                play_music_shared.set_object_str(id, "name", &string_value(args.first()));
                play_music_shared.set_object_bool(id, "playing", true);
                play_music_shared.set_object_bool(id, "thematic", false);
                play_music_shared.set_object_int(id, "position_ms", 0);
                play_music_shared.set_object_int(id, "from_ms", 0);
                Ok(None)
            },
        ),
    );
    let play_music_ex_shared = shared.clone();
    table.register(
        "native PlayMusicEx takes string musicName, integer fromMsecs, integer fadeInMsecs returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = MUSIC_STATE_ID;
                play_music_ex_shared.set_object_str(id, "name", &string_value(args.first()));
                play_music_ex_shared.set_object_bool(id, "playing", true);
                play_music_ex_shared.set_object_bool(id, "thematic", false);
                play_music_ex_shared.set_object_int(
                    id,
                    "from_ms",
                    int_value(args.get(1)),
                );
                play_music_ex_shared.set_object_int(
                    id,
                    "position_ms",
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let stop_music_shared = shared.clone();
    table.register(
        "native StopMusic takes boolean fadeOut returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let _ = bool_value(_args.first());
                stop_music_shared.set_object_bool(MUSIC_STATE_ID, "playing", false);
                Ok(None)
            },
        ),
    );
    let resume_music_shared = shared.clone();
    table.register(
        "native ResumeMusic takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                resume_music_shared.set_object_bool(MUSIC_STATE_ID, "playing", true);
                Ok(None)
            },
        ),
    );
    let music_volume_shared = shared.clone();
    table.register(
        "native SetMusicVolume takes integer volume returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                music_volume_shared.set_object_int(
                    MUSIC_STATE_ID,
                    "volume",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let music_position_shared = shared.clone();
    table.register(
        "native SetMusicPlayPosition takes integer millisecs returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                music_position_shared.set_object_int(
                    MUSIC_STATE_ID,
                    "position_ms",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let thematic_position_shared = shared.clone();
    table.register(
        "native SetThematicMusicPlayPosition takes integer millisecs returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                thematic_position_shared.set_object_int(
                    MUSIC_STATE_ID,
                    "position_ms",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let play_thematic_shared = shared.clone();
    table.register(
        "native PlayThematicMusic takes string musicFileName returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = MUSIC_STATE_ID;
                play_thematic_shared.set_object_str(id, "name", &string_value(args.first()));
                play_thematic_shared.set_object_bool(id, "playing", true);
                play_thematic_shared.set_object_bool(id, "thematic", true);
                play_thematic_shared.set_object_int(id, "from_ms", 0);
                play_thematic_shared.set_object_int(id, "position_ms", 0);
                Ok(None)
            },
        ),
    );
    let play_thematic_ex_shared = shared.clone();
    table.register(
        "native PlayThematicMusicEx takes string musicFileName, integer fromMsecs returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = MUSIC_STATE_ID;
                play_thematic_ex_shared.set_object_str(id, "name", &string_value(args.first()));
                play_thematic_ex_shared.set_object_bool(id, "playing", true);
                play_thematic_ex_shared.set_object_bool(id, "thematic", true);
                play_thematic_ex_shared.set_object_int(id, "from_ms", int_value(args.get(1)));
                play_thematic_ex_shared.set_object_int(id, "position_ms", int_value(args.get(1)));
                Ok(None)
            },
        ),
    );
    let end_thematic_shared = shared.clone();
    table.register(
        "native EndThematicMusic takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                end_thematic_shared.set_object_bool(MUSIC_STATE_ID, "thematic", false);
                end_thematic_shared.set_object_bool(MUSIC_STATE_ID, "playing", false);
                Ok(None)
            },
        ),
    );
    let clear_map_music_shared = shared.clone();
    table.register(
        "native ClearMapMusic takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                clear_map_music_shared.clear_object_prefix(MUSIC_STATE_ID, "map_music:");
                clear_map_music_shared.set_object_str(MUSIC_STATE_ID, "name", "");
                clear_map_music_shared.set_object_bool(MUSIC_STATE_ID, "playing", false);
                Ok(None)
            },
        ),
    );
    let set_map_music_shared = shared.clone();
    table.register(
        "native SetMapMusic takes string musicName, boolean random, integer index returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = MUSIC_STATE_ID;
                set_map_music_shared.set_object_str(
                    id,
                    "map_music:name",
                    &string_value(args.first()),
                );
                set_map_music_shared.set_object_bool(
                    id,
                    "map_music:random",
                    bool_value(args.get(1)),
                );
                set_map_music_shared.set_object_int(id, "map_music:index", int_value(args.get(2)));
                set_map_music_shared.set_object_bool(id, "map_music:exists", true);
                Ok(None)
            },
        ),
    );
    let display_cine_shared = shared.clone();
    table.register(
        "native DisplayCineFilter takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                display_cine_shared.set_object_bool(
                    CINE_FILTER_STATE_ID,
                    "shown",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let is_cine_shared = shared.clone();
    table.register(
        "native IsCineFilterDisplayed takes nothing returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    is_cine_shared.object_field(CINE_FILTER_STATE_ID, "shown")
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let cine_texture_shared = shared.clone();
    table.register(
        "native SetCineFilterTexture takes string filename returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cine_texture_shared.set_object_str(
                    CINE_FILTER_STATE_ID,
                    "texture",
                    &string_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let cine_blend_shared = shared.clone();
    table.register(
        "native SetCineFilterBlendMode takes blendmode whichMode returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cine_blend_shared.set_object_int(
                    CINE_FILTER_STATE_ID,
                    "blend_mode",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let cine_flags_shared = shared.clone();
    table.register(
        "native SetCineFilterTexMapFlags takes texmapflags whichFlags returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cine_flags_shared.set_object_int(
                    CINE_FILTER_STATE_ID,
                    "tex_flags",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let cine_duration_shared = shared.clone();
    table.register(
        "native SetCineFilterDuration takes real duration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cine_duration_shared.set_object_real(
                    CINE_FILTER_STATE_ID,
                    "duration",
                    f64::from(real_value(args.first())),
                );
                Ok(None)
            },
        ),
    );
    let cine_start_color_shared = shared.clone();
    table.register(
        "native SetCineFilterStartColor takes integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let color = lb_color_from(args, 0);
                let id = CINE_FILTER_STATE_ID;
                cine_start_color_shared.set_object_int(id, "start_color:r", i64::from(color.r));
                cine_start_color_shared.set_object_int(id, "start_color:g", i64::from(color.g));
                cine_start_color_shared.set_object_int(id, "start_color:b", i64::from(color.b));
                cine_start_color_shared.set_object_int(id, "start_color:a", i64::from(color.a));
                Ok(None)
            },
        ),
    );
    let cine_end_color_shared = shared.clone();
    table.register(
        "native SetCineFilterEndColor takes integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let color = lb_color_from(args, 0);
                let id = CINE_FILTER_STATE_ID;
                cine_end_color_shared.set_object_int(id, "end_color:r", i64::from(color.r));
                cine_end_color_shared.set_object_int(id, "end_color:g", i64::from(color.g));
                cine_end_color_shared.set_object_int(id, "end_color:b", i64::from(color.b));
                cine_end_color_shared.set_object_int(id, "end_color:a", i64::from(color.a));
                Ok(None)
            },
        ),
    );
    for (name, prefix) in [
        ("SetCineFilterStartUV", "uv_start:"),
        ("SetCineFilterEndUV", "uv_end:"),
    ] {
        let cine_uv_shared = shared.clone();
        table.register(
            &format!(
                "native {name} takes real minu, real minv, real maxu, real maxv returns nothing"
            ),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    for (index, suffix) in ["1", "2", "3", "4"].into_iter().enumerate() {
                        cine_uv_shared.set_object_real(
                            CINE_FILTER_STATE_ID,
                            &format!("{prefix}{suffix}"),
                            f64::from(real_value(args.get(index))),
                        );
                    }
                    Ok(None)
                },
            ),
        );
    }
    let sound_volume_shared = shared.clone();
    table.register(
        "native SetSoundVolume takes sound soundHandle, integer volume returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_volume_shared.set_object_int(
                    handle_id_value(args.first()) as u32,
                    "volume",
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let sound_channel_shared = shared.clone();
    table.register(
        "native SetSoundChannel takes sound soundHandle, integer channel returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_channel_shared.set_object_int(
                    handle_id_value(args.first()) as u32,
                    "channel",
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let sound_pitch_shared = shared.clone();
    table.register(
        "native SetSoundPitch takes sound soundHandle, real pitch returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_pitch_shared.set_object_real(
                    handle_id_value(args.first()) as u32,
                    "pitch",
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let sound_position_shared = shared.clone();
    table.register(
        "native SetSoundPosition takes sound soundHandle, real x, real y, real z returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                for (key, index) in [("x", 1), ("y", 2), ("z", 3)] {
                    sound_position_shared.set_object_real(
                        handle,
                        key,
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(None)
            },
        ),
    );
    let sound_distances_shared = shared.clone();
    table.register(
        "native SetSoundDistances takes sound soundHandle, real minDist, real maxDist returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                sound_distances_shared.set_object_real(
                    handle,
                    "min_dist",
                    f64::from(real_value(args.get(1))),
                );
                sound_distances_shared.set_object_real(
                    handle,
                    "max_dist",
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let sound_cutoff_shared = shared.clone();
    table.register(
        "native SetSoundDistanceCutoff takes sound soundHandle, real cutoff returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_cutoff_shared.set_object_real(
                    handle_id_value(args.first()) as u32,
                    "cutoff",
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let sound_cone_angles_shared = shared.clone();
    table.register(
        "native SetSoundConeAngles takes sound soundHandle, real inside, real outside, integer outsideVolume returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                sound_cone_angles_shared.set_object_real(
                    handle,
                    "cone_inside",
                    f64::from(real_value(args.get(1))),
                );
                sound_cone_angles_shared.set_object_real(
                    handle,
                    "cone_outside",
                    f64::from(real_value(args.get(2))),
                );
                sound_cone_angles_shared.set_object_int(
                    handle,
                    "cone_volume",
                    int_value(args.get(3)),
                );
                Ok(None)
            },
        ),
    );
    let sound_cone_orientation_shared = shared.clone();
    table.register(
        "native SetSoundConeOrientation takes sound soundHandle, real x, real y, real z returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                for (suffix, index) in [("1", 1), ("2", 2), ("3", 3)] {
                    sound_cone_orientation_shared.set_object_real(
                        handle,
                        &format!("cone_orientation:{suffix}"),
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(None)
            },
        ),
    );
    let sound_velocity_shared = shared.clone();
    table.register(
        "native SetSoundVelocity takes sound soundHandle, real x, real y, real z returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                for (suffix, index) in [("1", 1), ("2", 2), ("3", 3)] {
                    sound_velocity_shared.set_object_real(
                        handle,
                        &format!("velocity:{suffix}"),
                        f64::from(real_value(args.get(index))),
                    );
                }
                Ok(None)
            },
        ),
    );
    let sound_label_shared = shared.clone();
    table.register(
        "native SetSoundParamsFromLabel takes sound soundHandle, string soundLabel returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_label_shared.set_object_str(
                    handle_id_value(args.first()) as u32,
                    "label",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let sound_duration_shared = shared.clone();
    table.register(
        "native SetSoundDuration takes sound soundHandle, integer duration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_duration_shared.set_object_int(
                    handle_id_value(args.first()) as u32,
                    "duration_ms",
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let sound_get_duration_shared = shared.clone();
    table.register(
        "native GetSoundDuration takes sound soundHandle returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let duration = match sound_get_duration_shared
                    .object_field(handle_id_value(args.first()) as u32, "duration_ms")
                {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                };
                Ok(Some(Value::Integer(duration as i32)))
            },
        ),
    );
    let sound_register_stacked_shared = shared.clone();
    table.register(
        "native RegisterStackedSound takes sound soundHandle, boolean byPosition, real rectWidth, real rectHeight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let handle = handle_id_value(args.first()) as u32;
                sound_register_stacked_shared.set_object_bool(handle, "stacked", true);
                sound_register_stacked_shared.set_object_bool(
                    handle,
                    "stacked_by_position",
                    bool_value(args.get(1)),
                );
                sound_register_stacked_shared.set_object_real(
                    handle,
                    "stacked_rect_width",
                    f64::from(real_value(args.get(2))),
                );
                sound_register_stacked_shared.set_object_real(
                    handle,
                    "stacked_rect_height",
                    f64::from(real_value(args.get(3))),
                );
                Ok(None)
            },
        ),
    );
    let sound_unregister_stacked_shared = shared.clone();
    table.register(
        "native UnregisterStackedSound takes sound soundHandle, boolean byPosition, real rectWidth, real rectHeight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_unregister_stacked_shared.set_object_bool(
                    handle_id_value(args.first()) as u32,
                    "stacked",
                    false,
                );
                Ok(None)
            },
        ),
    );
    let sound_attach_shared = shared.clone();
    table.register(
        "native AttachSoundToUnit takes sound soundHandle, unit whichUnit returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_attach_shared.set_object_int(
                    handle_id_value(args.first()) as u32,
                    "unit",
                    i64::from(handle_id_value(args.get(1)) as u32),
                );
                Ok(None)
            },
        ),
    );
    let sound_loading_shared = shared.clone();
    table.register(
        "native GetSoundIsLoading takes sound soundHandle returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let _ =
                    sound_loading_shared.object_field(handle_id_value(args.first()) as u32, "file");
                Ok(Some(Value::Boolean(false)))
            },
        ),
    );
    let sound_file_duration_shared = shared.clone();
    table.register(
        "native GetSoundFileDuration takes string musicFileName returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let _ = sound_file_duration_shared;
                let _ = string_value(args.first());
                Ok(Some(Value::Integer(0)))
            },
        ),
    );
    let mb_title_shared = shared.clone();
    table.register(
        "native MultiboardSetTitleText takes multiboard lb, string label returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_title_shared.multiboard_set_title(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_title_color_shared = shared.clone();
    table.register(
        "native MultiboardSetTitleTextColor takes multiboard lb, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_title_color_shared.multiboard_set_title_color(
                    handle_id_value(args.first()) as u32,
                    lb_color_from(args, 1),
                );
                Ok(None)
            },
        ),
    );
    let mb_rows_shared = shared.clone();
    table.register(
        "native MultiboardGetRowCount takes multiboard lb returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    mb_rows_shared.multiboard_rows(handle_id_value(args.first()) as u32) as i32,
                )))
            },
        ),
    );
    let mb_cols_shared = shared.clone();
    table.register(
        "native MultiboardGetColumnCount takes multiboard lb returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    mb_cols_shared.multiboard_cols(handle_id_value(args.first()) as u32) as i32,
                )))
            },
        ),
    );
    let mb_get_title_shared = shared.clone();
    table.register(
        "native MultiboardGetTitleText takes multiboard lb returns string",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::string(
                    &mb_get_title_shared.multiboard_title(handle_id_value(args.first()) as u32),
                )))
            },
        ),
    );
    let mb_display_shared = shared.clone();
    table.register(
        "native MultiboardDisplay takes multiboard lb, boolean show returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_display_shared.multiboard_display(
                    handle_id_value(args.first()) as u32,
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_is_displayed_shared = shared.clone();
    table.register(
        "native IsMultiboardDisplayed takes multiboard lb returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    mb_is_displayed_shared.multiboard_shown(handle_id_value(args.first()) as u32)
                        && !mb_is_displayed_shared.multiboard_suppressed(),
                )))
            },
        ),
    );
    let mb_minimize_shared = shared.clone();
    table.register(
        "native MultiboardMinimize takes multiboard lb, boolean minimize returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_minimize_shared.multiboard_minimize(
                    handle_id_value(args.first()) as u32,
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_is_minimized_shared = shared.clone();
    table.register(
        "native IsMultiboardMinimized takes multiboard lb returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    mb_is_minimized_shared
                        .multiboard_minimized(handle_id_value(args.first()) as u32),
                )))
            },
        ),
    );
    let mb_set_rows_shared = shared.clone();
    table.register(
        "native MultiboardSetRowCount takes multiboard lb, integer count returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_set_rows_shared.multiboard_set_rows(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_set_cols_shared = shared.clone();
    table.register(
        "native MultiboardSetColumnCount takes multiboard lb, integer count returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_set_cols_shared.multiboard_set_cols(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_clear_shared = shared.clone();
    table.register(
        "native MultiboardClear takes multiboard lb returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_clear_shared.multiboard_clear(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let mb_item_style_shared = shared.clone();
    table.register(
        "native MultiboardSetItemStyle takes multiboarditem mbi, boolean showValue, boolean showIcon returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some((board, row, col)) =
                    multiboard_item_coords(&mb_item_style_shared, handle_id_value(args.first()) as u32)
                {
                    mb_item_style_shared.multiboard_set_cell_style(
                        board,
                        row,
                        col,
                        bool_value(args.get(1)),
                        bool_value(args.get(2)),
                    );
                }
                Ok(None)
            },
        ),
    );
    let mb_item_value_shared = shared.clone();
    table.register(
        "native MultiboardSetItemValue takes multiboarditem mbi, string val returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some((board, row, col)) = multiboard_item_coords(
                    &mb_item_value_shared,
                    handle_id_value(args.first()) as u32,
                ) {
                    mb_item_value_shared.multiboard_set_cell_value(
                        board,
                        row,
                        col,
                        string_value(args.get(1)),
                    );
                }
                Ok(None)
            },
        ),
    );
    let mb_item_icon_shared = shared.clone();
    table.register(
        "native MultiboardSetItemIcon takes multiboarditem mbi, string iconFileName returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some((board, row, col)) =
                    multiboard_item_coords(&mb_item_icon_shared, handle_id_value(args.first()) as u32)
                {
                    mb_item_icon_shared.multiboard_set_cell_icon(
                        board,
                        row,
                        col,
                        string_value(args.get(1)),
                    );
                }
                Ok(None)
            },
        ),
    );
    let mb_item_width_shared = shared.clone();
    table.register(
        "native MultiboardSetItemWidth takes multiboarditem mbi, real width returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some((board, row, col)) = multiboard_item_coords(
                    &mb_item_width_shared,
                    handle_id_value(args.first()) as u32,
                ) {
                    mb_item_width_shared.multiboard_set_cell_width(
                        board,
                        row,
                        col,
                        f64::from(real_value(args.get(1))),
                    );
                }
                Ok(None)
            },
        ),
    );
    let mb_item_color_shared = shared.clone();
    table.register(
        "native MultiboardSetItemValueColor takes multiboarditem mbi, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some((board, row, col)) =
                    multiboard_item_coords(&mb_item_color_shared, handle_id_value(args.first()) as u32)
                {
                    mb_item_color_shared.multiboard_set_cell_value_color(
                        board,
                        row,
                        col,
                        lb_color_from(args, 1),
                    );
                }
                Ok(None)
            },
        ),
    );
    let mb_items_style_shared = shared.clone();
    table.register(
        "native MultiboardSetItemsStyle takes multiboard lb, boolean showValues, boolean showIcons returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_items_style_shared.multiboard_set_items_style(
                    handle_id_value(args.first()) as u32,
                    bool_value(args.get(1)),
                    bool_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let mb_items_value_shared = shared.clone();
    table.register(
        "native MultiboardSetItemsValue takes multiboard lb, string value returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_items_value_shared.multiboard_set_items_value(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_items_icon_shared = shared.clone();
    table.register(
        "native MultiboardSetItemsIcon takes multiboard lb, string iconPath returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_items_icon_shared.multiboard_set_items_icon(
                    handle_id_value(args.first()) as u32,
                    string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_items_width_shared = shared.clone();
    table.register(
        "native MultiboardSetItemsWidth takes multiboard lb, real width returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_items_width_shared.multiboard_set_items_width(
                    handle_id_value(args.first()) as u32,
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let mb_items_color_shared = shared.clone();
    table.register(
        "native MultiboardSetItemsValueColor takes multiboard lb, integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_items_color_shared.multiboard_set_items_value_color(
                    handle_id_value(args.first()) as u32,
                    lb_color_from(args, 1),
                );
                Ok(None)
            },
        ),
    );
    let define_start_shared = shared.clone();
    table.register(
        "native DefineStartLocation takes integer whichStartLoc, real x, real y returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                define_start_shared.start_loc_define(
                    int_value(args.first()),
                    f64::from(real_value(args.get(1))),
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let define_start_loc_shared = shared.clone();
    table.register(
        "native DefineStartLocationLoc takes integer whichStartLoc, location whichLocation returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                if let Some(loc) =
                    define_start_loc_shared.location_get(handle_id_value(args.get(1)) as u32)
                {
                    define_start_loc_shared.start_loc_define(
                        int_value(args.first()),
                        loc.x,
                        loc.y,
                    );
                }
                Ok(None)
            },
        ),
    );
    let start_x_shared = shared.clone();
    table.register(
        "native GetStartLocationX takes integer whichStartLocation returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let index = int_value(args.first());
                let value = start_x_shared
                    .start_loc_defined(index)
                    .map(|(x, _)| x)
                    .unwrap_or_else(|| {
                        if (0..16).contains(&index) {
                            -3072.0 + (index % 4) as f64 * 2048.0
                        } else {
                            0.0
                        }
                    });
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let start_y_shared = shared.clone();
    table.register(
        "native GetStartLocationY takes integer whichStartLocation returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let index = int_value(args.first());
                let value = start_y_shared
                    .start_loc_defined(index)
                    .map(|(_, y)| y)
                    .unwrap_or_else(|| {
                        if (0..16).contains(&index) {
                            -3072.0 + (index / 4) as f64 * 2048.0
                        } else {
                            0.0
                        }
                    });
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let prio_count_shared = shared.clone();
    table.register(
        "native SetStartLocPrioCount takes integer whichStartLoc, integer prioSlotCount returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                prio_count_shared.start_loc_set_prio_count(
                    int_value(args.first()),
                    int_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let set_prio_shared = shared.clone();
    table.register(
        "native SetStartLocPrio takes integer whichStartLoc, integer prioSlotIndex, integer otherStartLocIndex, startlocprio priority returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_prio_shared.start_loc_set_prio(
                    int_value(args.first()),
                    int_value(args.get(1)),
                    int_value(args.get(2)),
                    int_value(args.get(3)),
                );
                Ok(None)
            },
        ),
    );
    let get_prio_slot_shared = shared.clone();
    table.register(
        "native GetStartLocPrioSlot takes integer whichStartLoc, integer prioSlotIndex returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    get_prio_slot_shared.start_loc_prio_slot(
                        int_value(args.first()),
                        int_value(args.get(1)),
                    ) as i32,
                )))
            },
        ),
    );
    let get_prio_shared = shared.clone();
    table.register(
        "native GetStartLocPrio takes integer whichStartLoc, integer prioSlotIndex returns startlocprio",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(
                    get_prio_shared.start_loc_prio(
                        int_value(args.first()),
                        int_value(args.get(1)),
                    ) as i32,
                )))
            },
        ),
    );
    let map_desc_shared = shared.clone();
    table.register(
        "native SetMapDescription takes string description returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                map_desc_shared.set_object_str(
                    META_STATE_ID,
                    "map_description",
                    &string_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let tutorial_shared = shared.clone();
    table.register(
        "native SetTutorialCleared takes boolean cleared returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                tutorial_shared.set_object_bool(
                    META_STATE_ID,
                    "tutorial_cleared",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let disable_restart_shared = shared.clone();
    table.register(
        "native DisableRestartMission takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                disable_restart_shared.set_object_bool(
                    META_STATE_ID,
                    "disable_restart_mission",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let set_map_flag_shared = shared.clone();
    table.register(
        "native SetMapFlag takes mapflag whichFlag, boolean value returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_map_flag_shared.set_object_bool(
                    META_STATE_ID,
                    &format!("map_flag:{}", int_value(args.first())),
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let is_map_flag_shared = shared.clone();
    table.register(
        "native IsMapFlagSet takes mapflag whichFlag returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    is_map_flag_shared.object_field(
                        META_STATE_ID,
                        &format!("map_flag:{}", int_value(args.first())),
                    ) == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let set_players_shared = shared.clone();
    table.register(
        "native SetPlayers takes integer count returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_players_shared.set_object_int(
                    META_STATE_ID,
                    "num_players",
                    int_value(args.first()).max(0),
                );
                Ok(None)
            },
        ),
    );
    let set_teams_shared = shared.clone();
    table.register(
        "native SetTeams takes integer count returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_teams_shared.set_object_int(
                    META_STATE_ID,
                    "num_teams",
                    int_value(args.first()).max(0),
                );
                Ok(None)
            },
        ),
    );
    let get_players_shared = shared.clone();
    table.register(
        "native GetPlayers takes nothing returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = match get_players_shared.object_field(META_STATE_ID, "num_players") {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => {
                        match get_players_shared.object_field(META_STATE_ID, "default_num_players")
                        {
                            Some(FieldValue::Int(value)) => value,
                            Some(FieldValue::Real(value)) => value as i64,
                            _ => 12,
                        }
                    }
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let get_teams_shared = shared.clone();
    table.register(
        "native GetTeams takes nothing returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = match get_teams_shared.object_field(META_STATE_ID, "num_teams") {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => match get_teams_shared.object_field(META_STATE_ID, "default_num_teams") {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 3,
                    },
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let campaign_available_shared = shared.clone();
    table.register(
        "native SetCampaignAvailable takes integer campaignNumber, boolean available returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                campaign_available_shared.set_object_bool(
                    CAMPAIGN_STATE_ID,
                    &format!("available:{}", int_value(args.first())),
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mission_available_shared = shared.clone();
    table.register(
        "native SetMissionAvailable takes integer campaignNumber, integer missionNumber, boolean available returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mission_available_shared.set_object_bool(
                    CAMPAIGN_STATE_ID,
                    &format!(
                        "mission:{}:{}",
                        int_value(args.first()),
                        int_value(args.get(1))
                    ),
                    bool_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let button_visible_shared = shared.clone();
    table.register(
        "native SetCustomCampaignButtonVisible takes integer whichButton, boolean visible returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                button_visible_shared.set_object_bool(
                    CAMPAIGN_STATE_ID,
                    &format!("button:{}", int_value(args.first())),
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let button_get_shared = shared.clone();
    table.register(
        "native GetCustomCampaignButtonVisible takes integer whichButton returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Boolean(
                    button_get_shared.object_field(
                        CAMPAIGN_STATE_ID,
                        &format!("button:{}", int_value(args.first())),
                    ) == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let campaign_race_shared = shared.clone();
    table.register(
        "native SetCampaignMenuRace takes race r returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                campaign_race_shared.set_object_int(
                    CAMPAIGN_STATE_ID,
                    "menu_race",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let campaign_race_ex_shared = shared.clone();
    table.register(
        "native SetCampaignMenuRaceEx takes integer campaignIndex returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                campaign_race_ex_shared.set_object_int(
                    CAMPAIGN_STATE_ID,
                    "menu_race_ex",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let enable_occlusion_shared = shared.clone();
    table.register(
        "native EnableOcclusion takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                enable_occlusion_shared.set_object_bool(
                    META_UI_STATE_ID,
                    "occlusion",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let enable_control_shared = shared.clone();
    table.register(
        "native EnableUserControl takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                enable_control_shared.set_object_bool(
                    META_UI_STATE_ID,
                    "user_control",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let enable_user_ui_shared = shared.clone();
    table.register(
        "native EnableUserUI takes boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                enable_user_ui_shared.set_object_bool(
                    META_UI_STATE_ID,
                    "user_ui",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let reserved_buttons_shared = shared.clone();
    table.register(
        "native SetReservedLocalHeroButtons takes integer reserved returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                reserved_buttons_shared.set_object_int(
                    META_UI_STATE_ID,
                    "reserved_local_hero_buttons",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let get_default_difficulty_shared = shared.clone();
    table.register(
        "native GetDefaultDifficulty takes nothing returns gamedifficulty",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = match get_default_difficulty_shared
                    .object_field(META_STATE_ID, "default_difficulty")
                {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => i64::from(get_default_difficulty_shared.game_difficulty()),
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let set_default_difficulty_shared = shared.clone();
    table.register(
        "native SetDefaultDifficulty takes gamedifficulty difficulty returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                set_default_difficulty_shared.set_object_int(
                    META_STATE_ID,
                    "default_difficulty",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let get_tax_shared = shared.clone();
    table.register(
        "native GetPlayerTaxRate takes player sourcePlayer, player otherPlayer, playerstate whichResource returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let src = player_id_arg(&get_tax_shared, args.first()).unwrap_or(-1);
                let other = player_id_arg(&get_tax_shared, args.get(1)).unwrap_or(-1);
                let res = int_value(args.get(2));
                let value = match get_tax_shared.object_field(
                    META_STATE_ID,
                    &format!("tax:{src}:{other}:{res}"),
                ) {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let set_tax_shared = shared.clone();
    table.register(
        "native SetPlayerTaxRate takes player sourcePlayer, player otherPlayer, playerstate whichResource, integer rate returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let src = player_id_arg(&set_tax_shared, args.first()).unwrap_or(-1);
                let other = player_id_arg(&set_tax_shared, args.get(1)).unwrap_or(-1);
                let res = int_value(args.get(2));
                set_tax_shared.set_object_int(
                    META_STATE_ID,
                    &format!("tax:{src}:{other}:{res}"),
                    int_value(args.get(3)),
                );
                Ok(None)
            },
        ),
    );
    let show_interface_shared = shared.clone();
    table.register(
        "native ShowInterface takes boolean flag, real fadeDuration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = META_UI_STATE_ID;
                let visible = bool_value(args.first());
                let fade = f64::from(real_value(args.get(1)));
                show_interface_shared.set_object_bool(id, "interface_visible", visible);
                show_interface_shared.set_object_real(id, "interface_fade", fade);
                show_interface_shared.set_object_bool(id, "interface_last:exists", true);
                show_interface_shared.set_object_bool(id, "interface_last:visible", visible);
                show_interface_shared.set_object_real(id, "interface_last:fade", fade);
                show_interface_shared.set_object_real(id, "interface_last:time", 0.0);
                Ok(None)
            },
        ),
    );
    let force_ui_key_shared = shared.clone();
    table.register(
        "native ForceUIKey takes string key returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = META_UI_STATE_ID;
                let key = string_value(args.first());
                let count = match force_ui_key_shared.object_field(id, "forced_keys_count") {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                } + 1;
                force_ui_key_shared.set_object_str(id, &format!("forced_key:{count}:key"), &key);
                force_ui_key_shared.set_object_real(id, &format!("forced_key:{count}:time"), 0.0);
                force_ui_key_shared.set_object_int(id, "forced_keys_count", count);
                force_ui_key_shared.set_object_str(id, "last_forced_key", &key);
                Ok(None)
            },
        ),
    );
    let force_ui_cancel_shared = shared.clone();
    table.register(
        "native ForceUICancel takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = META_UI_STATE_ID;
                let count = match force_ui_cancel_shared.object_field(id, "force_ui_cancel_count") {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                } + 1;
                force_ui_cancel_shared.set_object_int(id, "force_ui_cancel_count", count);
                force_ui_cancel_shared.set_object_real(id, "last_force_ui_cancel_at", 0.0);
                Ok(None)
            },
        ),
    );
    let ally_filter_get_shared = shared.clone();
    table.register(
        "native GetAllyColorFilterState takes nothing returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = match ally_filter_get_shared
                    .object_field(WORLD_STATE_ID, "filters.ally_color_state")
                {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let ally_filter_set_shared = shared.clone();
    table.register(
        "native SetAllyColorFilterState takes integer state returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                ally_filter_set_shared.set_object_int(
                    WORLD_STATE_ID,
                    "filters.ally_color_state",
                    int_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let creep_filter_get_shared = shared.clone();
    table.register(
        "native GetCreepCampFilterState takes nothing returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = match creep_filter_get_shared
                    .object_field(WORLD_STATE_ID, "filters.creep_camp_filter")
                {
                    Some(FieldValue::Bool(value)) => value,
                    _ => true,
                };
                Ok(Some(Value::Boolean(value)))
            },
        ),
    );
    let creep_filter_set_shared = shared.clone();
    table.register(
        "native SetCreepCampFilterState takes boolean state returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                creep_filter_set_shared.set_object_bool(
                    WORLD_STATE_ID,
                    "filters.creep_camp_filter",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    for (suffix, name) in [("creature", "Creature"), ("resource", "Resource")] {
        let density_get_shared = shared.clone();
        table.register(
            &format!("native Get{name}Density takes nothing returns mapdensity"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      _args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let value = match density_get_shared
                        .object_field(WORLD_STATE_ID, &format!("densities.{suffix}"))
                    {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 2,
                    };
                    Ok(Some(Value::Integer(value as i32)))
                },
            ),
        );
        let density_set_shared = shared.clone();
        table.register(
            &format!("native Set{name}Density takes mapdensity whichdensity returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    density_set_shared.set_object_int(
                        WORLD_STATE_ID,
                        &format!("densities.{suffix}"),
                        int_value(args.first()),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let volume_set_shared = shared.clone();
    table.register(
        "native VolumeGroupSetVolume takes volumegroup vgroup, real scale returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                volume_set_shared.set_object_real(
                    WORLD_STATE_ID,
                    &format!("volume:{}", int_value(args.first())),
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let volume_reset_shared = shared.clone();
    table.register(
        "native VolumeGroupReset takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                volume_reset_shared.clear_object_prefix(WORLD_STATE_ID, "volume:");
                Ok(None)
            },
        ),
    );
    let day_night_shared = shared.clone();
    table.register(
        "native SetDayNightModels takes string terrainDNCFile, string unitDNCFile returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                day_night_shared.set_object_str(
                    WORLD_STATE_ID,
                    "env:day_night_terrain",
                    &string_value(args.first()),
                );
                day_night_shared.set_object_str(
                    WORLD_STATE_ID,
                    "env:day_night_unit",
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let sky_model_shared = shared.clone();
    table.register(
        "native SetSkyModel takes string skyModelFile returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sky_model_shared.set_object_str(
                    WORLD_STATE_ID,
                    "env:sky_model",
                    &string_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let intro_model_shared = shared.clone();
    table.register(
        "native SetIntroShotModel takes string introModelPath returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                intro_model_shared.set_object_str(
                    WORLD_STATE_ID,
                    "env:intro_shot_model",
                    &string_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let water_color_shared = shared.clone();
    table.register(
        "native SetWaterBaseColor takes integer red, integer green, integer blue, integer alpha returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                for (index, channel) in ["red", "green", "blue", "alpha"].into_iter().enumerate() {
                    water_color_shared.set_object_int(
                        WORLD_STATE_ID,
                        &format!("env:water_color:{channel}"),
                        int_value(args.get(index)) & 0xFF,
                    );
                }
                Ok(None)
            },
        ),
    );
    let water_deforms_shared = shared.clone();
    table.register(
        "native SetWaterDeforms takes boolean val returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                water_deforms_shared.set_object_bool(
                    WORLD_STATE_ID,
                    "env:water_deforms",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let terrain_fog_shared = shared.clone();
    table.register(
        "native SetTerrainFogEx takes integer style, real zstart, real zend, real density, real red, real green, real blue returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                terrain_fog_shared.set_object_int(
                    WORLD_STATE_ID,
                    "fog:terrain:style",
                    int_value(args.first()),
                );
                for (index, key) in [
                    "zstart", "zend", "density", "red", "green", "blue",
                ]
                .into_iter()
                .enumerate()
                {
                    terrain_fog_shared.set_object_real(
                        WORLD_STATE_ID,
                        &format!("fog:terrain:{key}"),
                        f64::from(real_value(args.get(index + 1))),
                    );
                }
                Ok(None)
            },
        ),
    );
    for (name, prefix) in [
        ("SetTerrainFog", "fog:legacy:"),
        ("SetUnitFog", "fog:unit:"),
    ] {
        let legacy_fog_shared = shared.clone();
        table.register(
            &format!("native {name} takes real a, real b, real c, real d, real e returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    for (index, channel) in ["a", "b", "c", "d", "e"].into_iter().enumerate() {
                        legacy_fog_shared.set_object_real(
                            WORLD_STATE_ID,
                            &format!("{prefix}{channel}"),
                            f64::from(real_value(args.get(index))),
                        );
                    }
                    legacy_fog_shared.set_object_bool(
                        WORLD_STATE_ID,
                        &format!("{prefix}exists"),
                        true,
                    );
                    Ok(None)
                },
            ),
        );
    }
    let reset_fog_shared = shared.clone();
    table.register(
        "native ResetTerrainFog takes nothing returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                reset_fog_shared.clear_object_prefix(WORLD_STATE_ID, "fog:terrain:");
                reset_fog_shared.clear_object_prefix(WORLD_STATE_ID, "fog:legacy:");
                Ok(None)
            },
        ),
    );
    let terrain_type_shared = shared.clone();
    table.register(
        "native GetTerrainType takes real x, real y returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                let prefix = format!("terrain.tile:{tx}:{ty}:");
                let value = if terrain_type_shared
                    .object_field(WORLD_STATE_ID, &format!("{prefix}exists"))
                    == Some(FieldValue::Bool(true))
                {
                    match terrain_type_shared.object_field(WORLD_STATE_ID, &format!("{prefix}type"))
                    {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 0,
                    }
                } else {
                    match terrain_type_shared.object_field(WORLD_STATE_ID, "terrain.default_type") {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 0,
                    }
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let terrain_variance_shared = shared.clone();
    table.register(
        "native GetTerrainVariance takes real x, real y returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                let prefix = format!("terrain.tile:{tx}:{ty}:");
                let value = if terrain_variance_shared
                    .object_field(WORLD_STATE_ID, &format!("{prefix}exists"))
                    == Some(FieldValue::Bool(true))
                {
                    match terrain_variance_shared
                        .object_field(WORLD_STATE_ID, &format!("{prefix}variation"))
                    {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 0,
                    }
                } else {
                    match terrain_variance_shared
                        .object_field(WORLD_STATE_ID, "terrain.default_variation")
                    {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 0,
                    }
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let terrain_cliff_shared = shared.clone();
    table.register(
        "native GetTerrainCliffLevel takes real x, real y returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                let value = match terrain_cliff_shared
                    .object_field(WORLD_STATE_ID, &format!("terrain.cliff:{tx}:{ty}"))
                {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => match terrain_cliff_shared
                        .object_field(WORLD_STATE_ID, "terrain.default_cliff")
                    {
                        Some(FieldValue::Int(value)) => value,
                        Some(FieldValue::Real(value)) => value as i64,
                        _ => 0,
                    },
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let set_terrain_type_shared = shared.clone();
    table.register(
        "native SetTerrainType takes real x, real y, integer terrainType, integer variation, integer area, integer shape returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                let terrain_type = int_value(args.get(2));
                let variation = int_value(args.get(3));
                let area = int_value(args.get(4)).clamp(0, 128);
                let circle = int_value(args.get(5)) == 0;
                for dy in -area..=area {
                    for dx in -area..=area {
                        if circle && dx * dx + dy * dy > area * area {
                            continue;
                        }
                        let prefix = format!("terrain.tile:{}:{}:", tx + dx, ty + dy);
                        set_terrain_type_shared.set_object_bool(
                            WORLD_STATE_ID,
                            &format!("{prefix}exists"),
                            true,
                        );
                        set_terrain_type_shared.set_object_int(
                            WORLD_STATE_ID,
                            &format!("{prefix}type"),
                            terrain_type,
                        );
                        set_terrain_type_shared.set_object_int(
                            WORLD_STATE_ID,
                            &format!("{prefix}variation"),
                            variation,
                        );
                    }
                }
                Ok(None)
            },
        ),
    );
    let set_pathable_shared = shared.clone();
    table.register(
        "native SetTerrainPathable takes real x, real y, pathingtype t, boolean flag returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                set_pathable_shared.set_object_bool(
                    WORLD_STATE_ID,
                    &format!("pathing:{tx}:{ty}:{}", int_value(args.get(2))),
                    bool_value(args.get(3)),
                );
                Ok(None)
            },
        ),
    );
    let is_pathable_shared = shared.clone();
    table.register(
        "native IsTerrainPathable takes real x, real y, pathingtype t returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let tx = (f64::from(real_value(args.first())) / 128.0).floor() as i64;
                let ty = (f64::from(real_value(args.get(1))) / 128.0).floor() as i64;
                let value = match is_pathable_shared.object_field(
                    WORLD_STATE_ID,
                    &format!("pathing:{tx}:{ty}:{}", int_value(args.get(2))),
                ) {
                    Some(FieldValue::Bool(value)) => value,
                    _ => true,
                };
                Ok(Some(Value::Boolean(value)))
            },
        ),
    );
    for (name, side, extended) in [
        ("CameraSetSourceNoise", "source", false),
        ("CameraSetSourceNoiseEx", "source", true),
        ("CameraSetTargetNoise", "target", false),
        ("CameraSetTargetNoiseEx", "target", true),
    ] {
        let noise_shared = shared.clone();
        let declaration = if extended {
            format!(
                "native {name} takes real magnitude, real velocity, boolean verticalOnly returns nothing"
            )
        } else {
            format!("native {name} takes real magnitude, real velocity returns nothing")
        };
        table.register(
            &declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let prefix = format!("camera_noise.{side}.");
                    noise_shared.set_object_real(
                        WORLD_STATE_ID,
                        &format!("{prefix}magnitude"),
                        f64::from(real_value(args.first())),
                    );
                    noise_shared.set_object_real(
                        WORLD_STATE_ID,
                        &format!("{prefix}velocity"),
                        f64::from(real_value(args.get(1))),
                    );
                    noise_shared.set_object_bool(
                        WORLD_STATE_ID,
                        &format!("{prefix}vertical_only"),
                        if extended {
                            bool_value(args.get(2))
                        } else {
                            false
                        },
                    );
                    Ok(None)
                },
            ),
        );
    }
    let is_blighted_shared = shared.clone();
    table.register(
        "native IsPointBlighted takes real x, real y returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let (tx, ty) = tile_coords(
                    f64::from(real_value(args.first())),
                    f64::from(real_value(args.get(1))),
                );
                Ok(Some(Value::Boolean(
                    is_blighted_shared
                        .object_field(WORLD_STATE_ID, &format!("blight:cell:{tx}:{ty}"))
                        == Some(FieldValue::Bool(true)),
                )))
            },
        ),
    );
    let set_blight_shared = shared.clone();
    table.register(
        "native SetBlight takes player whichPlayer, real x, real y, real radius, boolean addBlight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&set_blight_shared, args.first()).unwrap_or(-1));
                let x = f64::from(real_value(args.get(1)));
                let y = f64::from(real_value(args.get(2)));
                let radius = f64::from(real_value(args.get(3)));
                let add = bool_value(args.get(4));
                each_circle_tile(x, y, radius, |tx, ty| {
                    let key = format!("blight:cell:{tx}:{ty}");
                    if add {
                        set_blight_shared.set_object_bool(WORLD_STATE_ID, &key, true);
                    } else {
                        set_blight_shared.clear_object_field(WORLD_STATE_ID, &key);
                    }
                });
                let prefix = world_op_prefix(
                    &set_blight_shared,
                    "blight_ops.count",
                    "blight_op",
                );
                set_blight_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "circle");
                set_blight_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                set_blight_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), x);
                set_blight_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), y);
                set_blight_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}radius"), radius);
                set_blight_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}add"), add);
                set_blight_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let set_blight_point_shared = shared.clone();
    table.register(
        "native SetBlightPoint takes player whichPlayer, real x, real y, boolean addBlight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&set_blight_point_shared, args.first()).unwrap_or(-1));
                let x = f64::from(real_value(args.get(1)));
                let y = f64::from(real_value(args.get(2)));
                let add = bool_value(args.get(3));
                let (tx, ty) = tile_coords(x, y);
                let key = format!("blight:cell:{tx}:{ty}");
                if add {
                    set_blight_point_shared.set_object_bool(WORLD_STATE_ID, &key, true);
                } else {
                    set_blight_point_shared.clear_object_field(WORLD_STATE_ID, &key);
                }
                let prefix = world_op_prefix(
                    &set_blight_point_shared,
                    "blight_ops.count",
                    "blight_op",
                );
                set_blight_point_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "point");
                set_blight_point_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                set_blight_point_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), x);
                set_blight_point_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), y);
                set_blight_point_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}add"), add);
                set_blight_point_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let set_blight_loc_shared = shared.clone();
    table.register(
        "native SetBlightLoc takes player whichPlayer, location whichLocation, real radius, boolean addBlight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&set_blight_loc_shared, args.first()).unwrap_or(-1));
                let Some(loc) = set_blight_loc_shared
                    .location_get(handle_id_value(args.get(1)) as u32)
                else {
                    return Ok(None);
                };
                let radius = f64::from(real_value(args.get(2)));
                let add = bool_value(args.get(3));
                each_circle_tile(loc.x, loc.y, radius, |tx, ty| {
                    let key = format!("blight:cell:{tx}:{ty}");
                    if add {
                        set_blight_loc_shared.set_object_bool(WORLD_STATE_ID, &key, true);
                    } else {
                        set_blight_loc_shared.clear_object_field(WORLD_STATE_ID, &key);
                    }
                });
                let prefix = world_op_prefix(
                    &set_blight_loc_shared,
                    "blight_ops.count",
                    "blight_op",
                );
                set_blight_loc_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "loc");
                set_blight_loc_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                set_blight_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), loc.x);
                set_blight_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), loc.y);
                set_blight_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}radius"), radius);
                set_blight_loc_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}add"), add);
                set_blight_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let set_blight_rect_shared = shared.clone();
    table.register(
        "native SetBlightRect takes player whichPlayer, rect whichRect, boolean addBlight returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&set_blight_rect_shared, args.first()).unwrap_or(-1));
                let Some(rect) = set_blight_rect_shared
                    .rect_get(handle_id_value(args.get(1)) as u32)
                else {
                    return Ok(None);
                };
                let add = bool_value(args.get(2));
                each_rect_tile(
                    rect.minx,
                    rect.miny,
                    rect.maxx,
                    rect.maxy,
                    |tx, ty| {
                        let key = format!("blight:cell:{tx}:{ty}");
                        if add {
                            set_blight_rect_shared.set_object_bool(WORLD_STATE_ID, &key, true);
                        } else {
                            set_blight_rect_shared.clear_object_field(WORLD_STATE_ID, &key);
                        }
                    },
                );
                let prefix = world_op_prefix(
                    &set_blight_rect_shared,
                    "blight_ops.count",
                    "blight_op",
                );
                set_blight_rect_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "rect");
                set_blight_rect_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                set_blight_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}minx"), rect.minx);
                set_blight_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}miny"), rect.miny);
                set_blight_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxx"), rect.maxx);
                set_blight_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxy"), rect.maxy);
                set_blight_rect_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}add"), add);
                set_blight_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let fog_radius_shared = shared.clone();
    table.register(
        "native SetFogStateRadius takes player forWhichPlayer, fogstate whichState, real centerx, real centerY, real radius, boolean useSharedVision returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&fog_radius_shared, args.first()).unwrap_or(-1));
                let state = int_value(args.get(1));
                let x = f64::from(real_value(args.get(2)));
                let y = f64::from(real_value(args.get(3)));
                let radius = f64::from(real_value(args.get(4)));
                let shared = bool_value(args.get(5));
                fog_radius_shared.set_object_bool(
                    WORLD_STATE_ID,
                    &format!("fog_state:{pid}:exists"),
                    true,
                );
                each_circle_tile(x, y, radius, |tx, ty| {
                    fog_radius_shared.set_object_int(
                        WORLD_STATE_ID,
                        &format!("fog_state:{pid}:{tx}:{ty}"),
                        state,
                    );
                });
                let prefix = world_op_prefix(&fog_radius_shared, "fog_ops.count", "fog_op");
                fog_radius_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "radius");
                fog_radius_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                fog_radius_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}state"), state);
                fog_radius_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), x);
                fog_radius_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), y);
                fog_radius_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}radius"), radius);
                fog_radius_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}shared"), shared);
                fog_radius_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let fog_radius_loc_shared = shared.clone();
    table.register(
        "native SetFogStateRadiusLoc takes player forWhichPlayer, fogstate whichState, location center, real radius, boolean useSharedVision returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&fog_radius_loc_shared, args.first()).unwrap_or(-1));
                let state = int_value(args.get(1));
                let Some(loc) = fog_radius_loc_shared
                    .location_get(handle_id_value(args.get(2)) as u32)
                else {
                    return Ok(None);
                };
                let radius = f64::from(real_value(args.get(3)));
                let shared = bool_value(args.get(4));
                fog_radius_loc_shared.set_object_bool(
                    WORLD_STATE_ID,
                    &format!("fog_state:{pid}:exists"),
                    true,
                );
                each_circle_tile(loc.x, loc.y, radius, |tx, ty| {
                    fog_radius_loc_shared.set_object_int(
                        WORLD_STATE_ID,
                        &format!("fog_state:{pid}:{tx}:{ty}"),
                        state,
                    );
                });
                let prefix = world_op_prefix(&fog_radius_loc_shared, "fog_ops.count", "fog_op");
                fog_radius_loc_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "radius_loc");
                fog_radius_loc_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                fog_radius_loc_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}state"), state);
                fog_radius_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), loc.x);
                fog_radius_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), loc.y);
                fog_radius_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}radius"), radius);
                fog_radius_loc_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}shared"), shared);
                fog_radius_loc_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let fog_rect_shared = shared.clone();
    table.register(
        "native SetFogStateRect takes player forWhichPlayer, fogstate whichState, rect where, boolean useSharedVision returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&fog_rect_shared, args.first()).unwrap_or(-1));
                let state = int_value(args.get(1));
                let Some(rect) = fog_rect_shared.rect_get(handle_id_value(args.get(2)) as u32)
                else {
                    return Ok(None);
                };
                let shared = bool_value(args.get(3));
                fog_rect_shared.set_object_bool(
                    WORLD_STATE_ID,
                    &format!("fog_state:{pid}:exists"),
                    true,
                );
                each_rect_tile(rect.minx, rect.miny, rect.maxx, rect.maxy, |tx, ty| {
                    fog_rect_shared.set_object_int(
                        WORLD_STATE_ID,
                        &format!("fog_state:{pid}:{tx}:{ty}"),
                        state,
                    );
                });
                let prefix = world_op_prefix(&fog_rect_shared, "fog_ops.count", "fog_op");
                fog_rect_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}kind"), "rect");
                fog_rect_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}player"), pid);
                fog_rect_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}state"), state);
                fog_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}minx"), rect.minx);
                fog_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}miny"), rect.miny);
                fog_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxx"), rect.maxx);
                fog_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxy"), rect.maxy);
                fog_rect_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}shared"), shared);
                fog_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    for (name, key) in [
        ("FogEnable", "fog_enabled"),
        ("FogMaskEnable", "fog_mask_enabled"),
    ] {
        let fog_enable_shared = shared.clone();
        table.register(
            &format!("native {name} takes boolean flag returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    fog_enable_shared.set_object_bool(
                        GAME_SETTINGS_ID,
                        key,
                        bool_value(args.first()),
                    );
                    Ok(None)
                },
            ),
        );
    }
    for (name, key) in [
        ("IsFogEnabled", "fog_enabled"),
        ("IsFogMaskEnabled", "fog_mask_enabled"),
    ] {
        let fog_is_shared = shared.clone();
        table.register(
            &format!("native {name} takes nothing returns boolean"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      _args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let value = match fog_is_shared.object_field(GAME_SETTINGS_ID, key) {
                        Some(FieldValue::Bool(value)) => value,
                        _ => true,
                    };
                    Ok(Some(Value::Boolean(value)))
                },
            ),
        );
    }
    let doodad_circle_shared = shared.clone();
    table.register(
        "native SetDoodadAnimation takes real x, real y, real radius, integer doodadID, boolean nearestOnly, string animName, boolean animRandom returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let prefix = world_op_prefix(&doodad_circle_shared, "doodad.count", "doodad");
                doodad_circle_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}mode"), "radius");
                doodad_circle_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}x"), f64::from(real_value(args.first())));
                doodad_circle_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}y"), f64::from(real_value(args.get(1))));
                doodad_circle_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}radius"), f64::from(real_value(args.get(2))));
                doodad_circle_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}doodad_id"), int_value(args.get(3)));
                doodad_circle_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}nearest_only"), bool_value(args.get(4)));
                doodad_circle_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}anim_name"), &string_value(args.get(5)));
                doodad_circle_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}anim_random"), bool_value(args.get(6)));
                doodad_circle_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let doodad_rect_shared = shared.clone();
    table.register(
        "native SetDoodadAnimationRect takes rect r, integer doodadID, string animName, boolean animRandom returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let Some(rect) = doodad_rect_shared.rect_get(handle_id_value(args.first()) as u32)
                else {
                    return Ok(None);
                };
                let prefix = world_op_prefix(&doodad_rect_shared, "doodad.count", "doodad");
                doodad_rect_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}mode"), "rect");
                doodad_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}minx"), rect.minx);
                doodad_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}miny"), rect.miny);
                doodad_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxx"), rect.maxx);
                doodad_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}maxy"), rect.maxy);
                doodad_rect_shared.set_object_int(WORLD_STATE_ID, &format!("{prefix}doodad_id"), int_value(args.get(1)));
                doodad_rect_shared.set_object_str(WORLD_STATE_ID, &format!("{prefix}anim_name"), &string_value(args.get(2)));
                doodad_rect_shared.set_object_bool(WORLD_STATE_ID, &format!("{prefix}anim_random"), bool_value(args.get(3)));
                doodad_rect_shared.set_object_real(WORLD_STATE_ID, &format!("{prefix}time"), 0.0);
                Ok(None)
            },
        ),
    );
    let cam_field_get_shared = shared.clone();
    table.register(
        "native GetCameraField takes camerafield whichField returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let id = int_value(args.first());
                let value = camera_number(&cam_field_get_shared, &format!("field:{id}"), 0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let cam_field_set_shared = shared.clone();
    table.register(
        "native SetCameraField takes camerafield whichField, real value, real duration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cam_field_set_shared.set_object_real(
                    CAMERA_STATE_ID,
                    &format!("field:{}", int_value(args.first())),
                    f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    let cam_field_adjust_shared = shared.clone();
    table.register(
        "native AdjustCameraField takes camerafield whichField, real offset, real duration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let key = format!("field:{}", int_value(args.first()));
                let current = camera_number(&cam_field_adjust_shared, &key, 0.0);
                cam_field_adjust_shared.set_object_real(
                    CAMERA_STATE_ID,
                    &key,
                    current + f64::from(real_value(args.get(1))),
                );
                Ok(None)
            },
        ),
    );
    for name in ["SetCameraPosition", "PanCameraTo", "PanCameraToTimed"] {
        let cam_set_shared = shared.clone();
        let declaration = if name == "PanCameraToTimed" {
            format!("native {name} takes real x, real y, real duration returns nothing")
        } else {
            format!("native {name} takes real x, real y returns nothing")
        };
        table.register(
            &declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    cam_set_shared.set_object_real(
                        CAMERA_STATE_ID,
                        "x",
                        f64::from(real_value(args.first())),
                    );
                    cam_set_shared.set_object_real(
                        CAMERA_STATE_ID,
                        "y",
                        f64::from(real_value(args.get(1))),
                    );
                    Ok(None)
                },
            ),
        );
    }
    for name in ["PanCameraToWithZ", "PanCameraToTimedWithZ"] {
        let cam_set_z_shared = shared.clone();
        let declaration = if name == "PanCameraToTimedWithZ" {
            format!("native {name} takes real x, real y, real z, real duration returns nothing")
        } else {
            format!("native {name} takes real x, real y, real z returns nothing")
        };
        table.register(
            &declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    cam_set_z_shared.set_object_real(
                        CAMERA_STATE_ID,
                        "x",
                        f64::from(real_value(args.first())),
                    );
                    cam_set_z_shared.set_object_real(
                        CAMERA_STATE_ID,
                        "y",
                        f64::from(real_value(args.get(1))),
                    );
                    cam_set_z_shared.set_object_real(
                        CAMERA_STATE_ID,
                        "z",
                        f64::from(real_value(args.get(2))),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let cam_reset_shared = shared.clone();
    table.register(
        "native ResetToGameCamera takes real duration returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cam_reset_shared.set_object_real(CAMERA_STATE_ID, "x", 0.0);
                cam_reset_shared.set_object_real(CAMERA_STATE_ID, "y", 0.0);
                cam_reset_shared.set_object_real(CAMERA_STATE_ID, "z", 0.0);
                Ok(None)
            },
        ),
    );
    for (name, key, default) in [
        ("GetCameraTargetPositionX", "x", 0.0),
        ("GetCameraTargetPositionY", "y", 0.0),
        ("GetCameraTargetPositionZ", "z", 0.0),
        ("GetCameraEyePositionX", "x", 0.0),
        ("GetCameraEyePositionY", "y", 0.0),
        ("GetCameraBoundMinX", "bounds:1", -16384.0),
        ("GetCameraBoundMinY", "bounds:2", -16384.0),
        ("GetCameraBoundMaxX", "bounds:3", 16384.0),
        ("GetCameraBoundMaxY", "bounds:4", 16384.0),
    ] {
        let cam_get_shared = shared.clone();
        table.register(
            &format!("native {name} takes nothing returns real"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      _args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let value = camera_number(&cam_get_shared, key, default);
                    Ok(Some(Value::Real((value as f32).to_bits())))
                },
            ),
        );
    }
    let cam_eye_z_shared = shared.clone();
    table.register(
        "native GetCameraEyePositionZ takes nothing returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let value = camera_number(&cam_eye_z_shared, "z", 0.0)
                    + camera_number(&cam_eye_z_shared, "far_z", 5000.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let cam_bounds_shared = shared.clone();
    table.register(
        "native SetCameraBounds takes real x1, real y1, real x2, real y2, real x3, real y3, real x4, real y4 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let mut xs = [0.0f64; 4];
                let mut ys = [0.0f64; 4];
                for i in 0..4 {
                    xs[i] = f64::from(real_value(args.get(i * 2)));
                    ys[i] = f64::from(real_value(args.get(i * 2 + 1)));
                }
                let minx = xs.iter().copied().fold(f64::INFINITY, f64::min);
                let maxx = xs.iter().copied().fold(f64::NEG_INFINITY, f64::max);
                let miny = ys.iter().copied().fold(f64::INFINITY, f64::min);
                let maxy = ys.iter().copied().fold(f64::NEG_INFINITY, f64::max);
                cam_bounds_shared.set_object_real(CAMERA_STATE_ID, "bounds:1", minx);
                cam_bounds_shared.set_object_real(CAMERA_STATE_ID, "bounds:2", miny);
                cam_bounds_shared.set_object_real(CAMERA_STATE_ID, "bounds:3", maxx);
                cam_bounds_shared.set_object_real(CAMERA_STATE_ID, "bounds:4", maxy);
                Ok(None)
            },
        ),
    );
    let cam_smooth_shared = shared.clone();
    table.register(
        "native CameraSetSmoothingFactor takes real factor returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cam_smooth_shared.set_object_real(
                    CAMERA_STATE_ID,
                    "smoothing_factor",
                    f64::from(real_value(args.first())),
                );
                Ok(None)
            },
        ),
    );
    for declaration in [
        "native EnableDragSelect takes boolean p0, boolean p1 returns nothing",
        "native EnableMinimapFilterButtons takes boolean p0, boolean p1 returns nothing",
        "native EnablePreSelect takes boolean p0, boolean p1 returns nothing",
        "native EnableSelect takes boolean p0, boolean p1 returns nothing",
        "native EnableWorldFogBoundary takes boolean p0 returns nothing",
        "native EndCinematicScene takes nothing returns nothing",
        "native PlayCinematic takes string p0 returns nothing",
        "native PlayModelCinematic takes string p0 returns nothing",
        "native SetAltMinimapIcon takes string p0 returns nothing",
        "native SetCameraOrientController takes unit p0, real p1, real p2 returns nothing",
        "native SetCameraQuickPosition takes real p0, real p1 returns nothing",
        "native SetCameraRotateMode takes real p0, real p1, real p2, real p3 returns nothing",
        "native SetCameraTargetController takes unit p0, real p1, real p2, boolean p3 returns nothing",
        "native SetCinematicCamera takes string p0 returns nothing",
        "native SetCinematicScene takes integer p0, playercolor p1, string p2, string p3, real p4, real p5 returns nothing",
        "native SetEdCinematicAvailable takes integer p0, boolean p1 returns nothing",
        "native SetIntroShotText takes string p0 returns nothing",
        "native SetOpCinematicAvailable takes integer p0, boolean p1 returns nothing",
        "native StopCamera takes nothing returns nothing",
        "native SyncSelections takes nothing returns nothing",
    ] {
        table.register(
            declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      _args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> { Ok(None) },
            ),
        );
    }
    table.register(
        "native GetCameraMargin takes integer p0 returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Real(0.0f32.to_bits())))
            },
        ),
    );
    let cinematic_subtitles_shared = shared.clone();
    table.register(
        "native ForceCinematicSubtitles takes boolean p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                cinematic_subtitles_shared.set_object_bool(
                    GAME_SETTINGS_ID,
                    "cinematic_subtitles",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    for (name, field, default) in [
        ("GetPlayerTeam", "team", 0),
        ("GetPlayerStartLocation", "start_location", 0),
    ] {
        let player_get_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0 returns integer"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let pid =
                        i64::from(player_id_arg(&player_get_shared, args.first()).unwrap_or(-1));
                    Ok(Some(Value::Integer(
                        player_int(&player_get_shared, pid, field, default) as i32,
                    )))
                },
            ),
        );
    }
    let player_id_shared = shared.clone();
    table.register(
        "native GetPlayerId takes player p0 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = player_id_arg(&player_id_shared, args.first()).unwrap_or(-1);
                Ok(Some(Value::Integer(pid)))
            },
        ),
    );
    let player_name_shared = shared.clone();
    table.register(
        "native GetPlayerName takes player p0 returns string",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&player_name_shared, args.first()).unwrap_or(-1));
                Ok(Some(Value::String(Some(Rc::from(player_string(
                    &player_name_shared,
                    pid,
                    "name",
                    "",
                ))))))
            },
        ),
    );
    for (name, field, default, return_type) in [
        ("GetPlayerController", "controller", 1, "mapcontrol"),
        ("GetPlayerSlotState", "slot_state", 1, "playerslotstate"),
        ("GetPlayerRace", "race", 1, "race"),
    ] {
        let player_enum_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0 returns {return_type}"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let pid =
                        i64::from(player_id_arg(&player_enum_shared, args.first()).unwrap_or(-1));
                    let value = player_int(&player_enum_shared, pid, field, default);
                    Ok(Some(Value::Handle(Some(value.max(0) as u32))))
                },
            ),
        );
    }
    let player_color_shared = shared.clone();
    table.register(
        "native GetPlayerColor takes player p0 returns playercolor",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_color_shared, args.first()).unwrap_or(-1));
                let value = player_int(&player_color_shared, pid, "color", pid);
                Ok(Some(Value::Handle(Some(value.max(0) as u32))))
            },
        ),
    );
    let player_selectable_shared = shared.clone();
    table.register(
        "native GetPlayerSelectable takes player p0 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_selectable_shared, args.first()).unwrap_or(-1));
                Ok(Some(Value::Boolean(player_bool(
                    &player_selectable_shared,
                    pid,
                    "selectable",
                    true,
                ))))
            },
        ),
    );
    for (name, field, default) in [
        ("GetPlayerHandicap", "handicap", 100.0),
        ("GetPlayerHandicapXP", "handicap_xp", 1.0),
    ] {
        let player_real_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0 returns real"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let pid =
                        i64::from(player_id_arg(&player_real_shared, args.first()).unwrap_or(-1));
                    let value = player_real(&player_real_shared, pid, field, default);
                    Ok(Some(Value::Real((value as f32).to_bits())))
                },
            ),
        );
    }
    let player_set_name_shared = shared.clone();
    table.register(
        "native SetPlayerName takes player p0, string p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_set_name_shared, args.first()).unwrap_or(-1));
                player_set_name_shared.set_object_str(
                    PLAYER_STATE_ID,
                    &player_key(pid, "name"),
                    &string_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    for (name, field, arg_type) in [
        ("SetPlayerColor", "color", "playercolor"),
        ("SetPlayerController", "controller", "mapcontrol"),
        ("SetPlayerRacePreference", "race", "racepreference"),
        ("SetPlayerTeam", "team", "integer"),
        ("SetPlayerStartLocation", "start_location", "integer"),
        ("ForcePlayerStartLocation", "start_location", "integer"),
    ] {
        let player_set_int_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0, {arg_type} p1 returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let pid = i64::from(
                        player_id_arg(&player_set_int_shared, args.first()).unwrap_or(-1),
                    );
                    player_set_int_shared.set_object_int(
                        PLAYER_STATE_ID,
                        &player_key(pid, field),
                        int_value(args.get(1)),
                    );
                    Ok(None)
                },
            ),
        );
    }
    for (name, field) in [
        ("SetPlayerHandicap", "handicap"),
        ("SetPlayerHandicapXP", "handicap_xp"),
    ] {
        let player_set_real_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0, real p1 returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let pid = i64::from(
                        player_id_arg(&player_set_real_shared, args.first()).unwrap_or(-1),
                    );
                    player_set_real_shared.set_object_real(
                        PLAYER_STATE_ID,
                        &player_key(pid, field),
                        f64::from(real_value(args.get(1))),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let player_score_screen_shared = shared.clone();
    table.register(
        "native SetPlayerOnScoreScreen takes player p0, boolean p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(
                    player_id_arg(&player_score_screen_shared, args.first()).unwrap_or(-1),
                );
                player_score_screen_shared.set_object_bool(
                    PLAYER_STATE_ID,
                    &player_key(pid, "on_score_screen"),
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let setup_set_field_shared = shared.clone();
    table.register(
        "native CameraSetupSetField takes camerasetup p0, camerafield p1, real p2, real p3 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let sid = handle_id_value(args.first());
                setup_field_set(
                    &setup_set_field_shared,
                    sid,
                    int_value(args.get(1)),
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    let setup_get_field_shared = shared.clone();
    table.register(
        "native CameraSetupGetField takes camerasetup p0, camerafield p1 returns real",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let sid = handle_id_value(args.first());
                let field = int_value(args.get(1));
                let value =
                    setup_number(&setup_get_field_shared, sid, &format!("field:{field}"), 0.0);
                Ok(Some(Value::Real((value as f32).to_bits())))
            },
        ),
    );
    let setup_set_dest_shared = shared.clone();
    table.register(
        "native CameraSetupSetDestPosition takes camerasetup p0, real p1, real p2, real p3 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let sid = handle_id_value(args.first());
                setup_set_dest_shared.set_object_real(
                    CAMERA_SETUP_STATE_ID,
                    &setup_key(sid, "x"),
                    f64::from(real_value(args.get(1))),
                );
                setup_set_dest_shared.set_object_real(
                    CAMERA_SETUP_STATE_ID,
                    &setup_key(sid, "y"),
                    f64::from(real_value(args.get(2))),
                );
                Ok(None)
            },
        ),
    );
    for (name, field) in [
        ("CameraSetupGetDestPositionX", "x"),
        ("CameraSetupGetDestPositionY", "y"),
    ] {
        let setup_get_dest_shared = shared.clone();
        table.register(
            &format!("native {name} takes camerasetup p0 returns real"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let sid = handle_id_value(args.first());
                    let value = setup_number(&setup_get_dest_shared, sid, field, 0.0);
                    Ok(Some(Value::Real((value as f32).to_bits())))
                },
            ),
        );
    }
    for declaration in [
        "native CameraSetupApply takes camerasetup p0, boolean p1, boolean p2 returns nothing",
        "native CameraSetupApplyWithZ takes camerasetup p0, real p1 returns nothing",
        "native CameraSetupApplyForceDuration takes camerasetup p0, boolean p1, real p2 returns nothing",
        "native CameraSetupApplyForceDurationWithZ takes camerasetup p0, real p1, real p2 returns nothing",
    ] {
        let setup_apply_shared = shared.clone();
        table.register(
            declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let sid = handle_id_value(args.first());
                    let x = setup_number(&setup_apply_shared, sid, "x", 0.0);
                    let y = setup_number(&setup_apply_shared, sid, "y", 0.0);
                    setup_apply_shared.set_object_real(CAMERA_STATE_ID, "x", x);
                    setup_apply_shared.set_object_real(CAMERA_STATE_ID, "y", y);
                    Ok(None)
                },
            ),
        );
    }
    for (name, value) in [
        ("IsUnitVisible", true),
        ("IsUnitFogged", false),
        ("IsUnitMasked", false),
        ("IsUnitDetected", true),
        ("IsVisibleToPlayer", true),
        ("IsLocationVisibleToPlayer", true),
        ("IsLocationFoggedToPlayer", false),
        ("IsLocationMaskedToPlayer", false),
        ("IsFoggedToPlayer", false),
        ("IsMaskedToPlayer", false),
    ] {
        let declaration = if name == "IsUnitVisible"
            || name == "IsUnitFogged"
            || name == "IsUnitMasked"
            || name == "IsUnitDetected"
        {
            format!("native {name} takes unit p0, player p1 returns boolean")
        } else if name == "IsLocationVisibleToPlayer"
            || name == "IsLocationFoggedToPlayer"
            || name == "IsLocationMaskedToPlayer"
        {
            format!("native {name} takes location p0, player p1 returns boolean")
        } else {
            format!("native {name} takes real p0, real p1, player p2 returns boolean")
        };
        table.register(
            &declaration,
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      _args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    Ok(Some(Value::Boolean(value)))
                },
            ),
        );
    }
    table.register(
        "native GetPlayerStructureCount takes player p0, boolean p1 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(Value::Integer(0)))
            },
        ),
    );
    for (name, declared_args, extended) in [
        (
            "PingMinimap",
            "takes real p0, real p1, real p2 returns nothing",
            false,
        ),
        (
            "PingMinimapEx",
            "takes real p0, real p1, real p2, integer p3, integer p4, integer p5, boolean p6 returns nothing",
            true,
        ),
    ] {
        let ping_shared = shared.clone();
        table.register(
            &format!("native {name} {declared_args}"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let _ = extended;
                    append_ping(
                        &ping_shared,
                        f64::from(real_value(args.first())),
                        f64::from(real_value(args.get(1))),
                        f64::from(real_value(args.get(2))),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let player_score_shared = shared.clone();
    table.register(
        "native GetPlayerScore takes player p0, playerscore p1 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_score_shared, args.first()).unwrap_or(-1));
                let which = int_value(args.get(1));
                let value = match player_score_shared
                    .object_field(PLAYER_STATE_ID, &player_key(pid, &format!("score:{which}")))
                {
                    Some(FieldValue::Int(value)) => value,
                    Some(FieldValue::Real(value)) => value as i64,
                    _ => 0,
                };
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let player_alliance_get_shared = shared.clone();
    table.register(
        "native GetPlayerAlliance takes player p0, player p1, alliancetype p2 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let src = i64::from(
                    player_id_arg(&player_alliance_get_shared, args.first()).unwrap_or(-1),
                );
                let dst = i64::from(
                    player_id_arg(&player_alliance_get_shared, args.get(1)).unwrap_or(-1),
                );
                let which = int_value(args.get(2));
                let value = match player_alliance_get_shared.object_field(
                    PLAYER_STATE_ID,
                    &alliance_key(src, dst, &format!("flag:{which}")),
                ) {
                    Some(FieldValue::Bool(value)) => value,
                    _ => false,
                };
                Ok(Some(Value::Boolean(value)))
            },
        ),
    );
    let player_alliance_set_shared = shared.clone();
    table.register(
        "native SetPlayerAlliance takes player p0, player p1, alliancetype p2, boolean p3 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let src = i64::from(
                    player_id_arg(&player_alliance_set_shared, args.first()).unwrap_or(-1),
                );
                let dst = i64::from(
                    player_id_arg(&player_alliance_set_shared, args.get(1)).unwrap_or(-1),
                );
                set_alliance(
                    &player_alliance_set_shared,
                    src,
                    dst,
                    int_value(args.get(2)),
                    bool_value(args.get(3)),
                );
                Ok(None)
            },
        ),
    );
    let player_state_get_shared = shared.clone();
    table.register(
        "native GetPlayerState takes player p0, playerstate p1 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_state_get_shared, args.first()).unwrap_or(-1));
                let field = format!("state:{}", int_value(args.get(1)));
                Ok(Some(Value::Integer(
                    player_int(&player_state_get_shared, pid, &field, 0) as i32,
                )))
            },
        ),
    );
    let player_state_set_shared = shared.clone();
    table.register(
        "native SetPlayerState takes player p0, playerstate p1, integer p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_state_set_shared, args.first()).unwrap_or(-1));
                let state = int_value(args.get(1));
                let field = format!("state:{state}");
                let old_value = player_int_opt(&player_state_set_shared, pid, &field).unwrap_or(0);
                let new_value = int_value(args.get(2));
                player_state_set_shared.set_object_int(
                    PLAYER_STATE_ID,
                    &player_key(pid, &field),
                    new_value,
                );
                notify_player_state(
                    &player_state_set_shared,
                    pid as i32,
                    state as i32,
                    old_value,
                    new_value,
                );
                Ok(None)
            },
        ),
    );
    let tech_count_shared = shared.clone();
    table.register(
        "native GetPlayerTechCount takes player p0, integer p1, boolean p2 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&tech_count_shared, args.first()).unwrap_or(-1));
                let tech = int_value(args.get(1));
                let value = player_int_opt(&tech_count_shared, pid, &format!("tech:{tech}"))
                    .or_else(|| {
                        player_int_opt(&tech_count_shared, pid, &format!("techcount:{tech}"))
                    })
                    .unwrap_or(0);
                Ok(Some(Value::Integer(value as i32)))
            },
        ),
    );
    let tech_max_get_shared = shared.clone();
    table.register(
        "native GetPlayerTechMaxAllowed takes player p0, integer p1 returns integer",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&tech_max_get_shared, args.first()).unwrap_or(-1));
                let tech = int_value(args.get(1));
                Ok(Some(Value::Integer(player_int(
                    &tech_max_get_shared,
                    pid,
                    &format!("techmax:{tech}"),
                    -1,
                ) as i32)))
            },
        ),
    );
    let tech_researched_get_shared = shared.clone();
    table.register(
        "native GetPlayerTechResearched takes player p0, integer p1, boolean p2 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(
                    player_id_arg(&tech_researched_get_shared, args.first()).unwrap_or(-1),
                );
                let tech = int_value(args.get(1));
                let value =
                    player_int_opt(&tech_researched_get_shared, pid, &format!("tech:{tech}"))
                        .unwrap_or(0);
                Ok(Some(Value::Boolean(value > 0)))
            },
        ),
    );
    let tech_max_set_shared = shared.clone();
    table.register(
        "native SetPlayerTechMaxAllowed takes player p0, integer p1, integer p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&tech_max_set_shared, args.first()).unwrap_or(-1));
                tech_max_set_shared.set_object_int(
                    PLAYER_STATE_ID,
                    &player_key(pid, &format!("techmax:{}", int_value(args.get(1)))),
                    int_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let tech_set_shared = shared.clone();
    table.register(
        "native SetPlayerTechResearched takes player p0, integer p1, integer p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&tech_set_shared, args.first()).unwrap_or(-1));
                tech_set_shared.set_object_int(
                    PLAYER_STATE_ID,
                    &player_key(pid, &format!("tech:{}", int_value(args.get(1)))),
                    int_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let tech_add_shared = shared.clone();
    table.register(
        "native AddPlayerTechResearched takes player p0, integer p1, integer p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&tech_add_shared, args.first()).unwrap_or(-1));
                let field = format!("tech:{}", int_value(args.get(1)));
                let current = player_int_opt(&tech_add_shared, pid, &field).unwrap_or(0);
                tech_add_shared.set_object_int(
                    PLAYER_STATE_ID,
                    &player_key(pid, &field),
                    current + int_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    let ability_avail_shared = shared.clone();
    table.register(
        "native SetPlayerAbilityAvailable takes player p0, integer p1, boolean p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&ability_avail_shared, args.first()).unwrap_or(-1));
                ability_avail_shared.set_object_bool(
                    PLAYER_STATE_ID,
                    &player_key(pid, &format!("ability:{}", int_value(args.get(1)))),
                    bool_value(args.get(2)),
                );
                Ok(None)
            },
        ),
    );
    for (name, negate) in [("IsPlayerAlly", false), ("IsPlayerEnemy", true)] {
        let ally_shared = shared.clone();
        table.register(
            &format!("native {name} takes player p0, player p1 returns boolean"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let src = i64::from(player_id_arg(&ally_shared, args.first()).unwrap_or(-1));
                    let dst = i64::from(player_id_arg(&ally_shared, args.get(1)).unwrap_or(-1));
                    let mut value = player_is_ally(&ally_shared, src, dst);
                    if negate {
                        value = !value;
                    }
                    Ok(Some(Value::Boolean(value)))
                },
            ),
        );
    }
    let observer_shared = shared.clone();
    table.register(
        "native IsPlayerObserver takes player p0 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&observer_shared, args.first()).unwrap_or(-1));
                let observer = player_int(&observer_shared, pid, "state:11", 0) != 0;
                let on_death = player_int(&observer_shared, pid, "state:10", 0) != 0;
                Ok(Some(Value::Boolean(observer || on_death)))
            },
        ),
    );
    let race_pref_shared = shared.clone();
    table.register(
        "native IsPlayerRacePrefSet takes player p0, racepreference p1 returns boolean",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid = i64::from(player_id_arg(&race_pref_shared, args.first()).unwrap_or(-1));
                let pref = int_value(args.get(1));
                let value = if pref == 64 {
                    player_bool(&race_pref_shared, pid, "race_selectable", true)
                } else {
                    let mask = player_int(&race_pref_shared, pid, "race", 1);
                    (mask & pref) != 0
                };
                Ok(Some(Value::Boolean(value)))
            },
        ),
    );
    let flush_cache_shared = shared.clone();
    table.register(
        "native FlushGameCache takes gamecache p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                flush_cache_shared.cache_flush(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let flush_parent_shared = shared.clone();
    table.register(
        "native FlushParentHashtable takes hashtable p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                flush_parent_shared.hashtable_flush(handle_id_value(args.first()) as u32);
                Ok(None)
            },
        ),
    );
    let flush_child_shared = shared.clone();
    table.register(
        "native FlushChildHashtable takes hashtable p0, integer p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                flush_child_shared.hashtable_flush_child(
                    handle_id_value(args.first()) as u32,
                    int_value(args.get(1)) as i32,
                );
                Ok(None)
            },
        ),
    );
    let sound_env_shared = shared.clone();
    table.register(
        "native NewSoundEnvironment takes string p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                sound_env_shared.set_object_str(
                    GAME_SETTINGS_ID,
                    "sound_environment",
                    &string_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    let player_get_shared = shared.clone();
    table.register(
        "native Player takes integer p0 returns player",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let index = int_value(args.first()).clamp(0, 15) as i32;
                Ok(Some(match player_get_shared.player_handle(index) {
                    Some(handle) => Value::Handle(Some(handle)),
                    None => Value::Handle(None),
                }))
            },
        ),
    );
    let local_player_shared = shared.clone();
    table.register(
        "native GetLocalPlayer takes nothing returns player",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                Ok(Some(match local_player_shared.player_handle(0) {
                    Some(handle) => Value::Handle(Some(handle)),
                    None => Value::Handle(None),
                }))
            },
        ),
    );
    for (name, kind) in [("AddItemToStock", "item"), ("AddUnitToStock", "unit")] {
        let stock_add_shared = shared.clone();
        table.register(
            &format!(
                "native {name} takes unit p0, integer p1, integer p2, integer p3 returns nothing"
            ),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let prefix = stock_unit_prefix(handle_id_value(args.first()));
                    stock_set_entry(
                        &stock_add_shared,
                        &prefix,
                        kind,
                        int_value(args.get(1)),
                        int_value(args.get(2)),
                        int_value(args.get(3)),
                    );
                    Ok(None)
                },
            ),
        );
    }
    for (name, kind) in [
        ("RemoveItemFromStock", "item"),
        ("RemoveUnitFromStock", "unit"),
    ] {
        let stock_remove_shared = shared.clone();
        table.register(
            &format!("native {name} takes unit p0, integer p1 returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    let prefix = stock_unit_prefix(handle_id_value(args.first()));
                    stock_clear_entry(&stock_remove_shared, &prefix, kind, int_value(args.get(1)));
                    Ok(None)
                },
            ),
        );
    }
    for (name, field) in [
        ("SetAllItemTypeSlots", "stock:item_type_slots"),
        ("SetAllUnitTypeSlots", "stock:unit_type_slots"),
    ] {
        let stock_slots_shared = shared.clone();
        table.register(
            &format!("native {name} takes integer p0 returns nothing"),
            Rc::new(
                move |_vm: &mut ow3_jass::vm::Vm,
                      args: &[Value]|
                      -> Result<Option<Value>, RuntimeError> {
                    stock_slots_shared.set_object_int(
                        WORLD_STATE_ID,
                        field,
                        int_value(args.first()).max(0),
                    );
                    Ok(None)
                },
            ),
        );
    }
    let race_selectable_shared = shared.clone();
    table.register(
        "native SetPlayerRaceSelectable takes player p0, boolean p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&race_selectable_shared, args.first()).unwrap_or(-1));
                race_selectable_shared.set_object_bool(
                    PLAYER_STATE_ID,
                    &player_key(pid, "race_selectable"),
                    bool_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let player_lb_set_shared = shared.clone();
    table.register(
        "native PlayerSetLeaderboard takes player p0, leaderboard p1 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                let pid =
                    i64::from(player_id_arg(&player_lb_set_shared, args.first()).unwrap_or(-1));
                player_lb_set_shared.set_object_int(
                    PLAYER_STATE_ID,
                    &player_key(pid, "leaderboard"),
                    handle_id_value(args.get(1)),
                );
                Ok(None)
            },
        ),
    );
    let mb_suppress_shared = shared.clone();
    table.register(
        "native MultiboardSuppressDisplay takes boolean p0 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> {
                mb_suppress_shared.set_object_bool(
                    MULTIBOARD_SUPPRESS_ID,
                    "suppressed",
                    bool_value(args.first()),
                );
                Ok(None)
            },
        ),
    );
    table.register(
        "native UnitShareVision takes unit p0, player p1, boolean p2 returns nothing",
        Rc::new(
            move |_vm: &mut ow3_jass::vm::Vm,
                  _args: &[Value]|
                  -> Result<Option<Value>, RuntimeError> { Ok(None) },
        ),
    );
}

fn lua_value_to_jass(state: *mut c_void, index: c_int, type_name: &str) -> Result<Value, String> {
    value_from_lua(state, index, type_name).map(|value| value.unwrap_or(Value::Null))
}

fn push_jass_value(state: *mut c_void, value: &Value) {
    push_value(state, value);
}

fn function_types(program: &Program, name: &str) -> Option<(Vec<String>, Option<String>)> {
    let function = program.function(name)?;
    let params = function
        .parameters
        .iter()
        .map(|ty| program.type_name(*ty).to_string())
        .collect();
    let returns = function.returns.map(|ty| program.type_name(ty).to_string());
    Some((params, returns))
}

impl Bridge {
    pub fn new(lua: *mut c_void) -> Self {
        Self {
            shared: Shared::new(lua),
            engine: None,
            handles: HandleAllocator::new(),
            globals: Vec::new(),
            functions: Vec::new(),
            map_script_index: 0,
            array_size: 8192,
        }
    }

    /// Whether a script (common-only or common + map) is currently loaded.
    pub fn is_loaded(&self) -> bool {
        self.engine.is_some()
    }

    pub fn set_hook(&mut self, state: *mut c_void) -> Result<(), String> {
        let top = unsafe { lua_gettop(state) };
        if top < 2 {
            return Err("set_native_hook expects a function".to_string());
        }
        let kind = unsafe { lua_type(state, 2) };
        if kind != LUA_TFUNCTION && kind != LUA_TNIL {
            return Err("native hook must be a function".to_string());
        }
        let old = self.shared.hook_ref.get();
        if old >= 0 {
            unsafe { luaL_unref(state, LUA_REGISTRYINDEX, old) };
        }
        if kind == LUA_TNIL {
            self.shared.hook_ref.set(-1);
        } else {
            unsafe { lua_pushvalue(state, 2) };
            let reference = unsafe { luaL_ref(state, LUA_REGISTRYINDEX) };
            self.shared.hook_ref.set(reference);
        }
        Ok(())
    }

    pub fn load(&mut self, prelude: &str, script: &str) -> Result<(), String> {
        self.shared.warnings.borrow_mut().clear();
        self.engine = None;
        self.globals.clear();
        self.functions.clear();

        let script_ast = parse_or_error(script)?;
        // common.j is owned by the VM. The Lua prelude passed to `load` only
        // contains non-common declarations (jass.code / jass.japi / jass.ai).
        let mut prelude_combined = String::from(jass_vm::common::COMMON_PRELUDE);
        if !prelude_combined.ends_with('\n') {
            prelude_combined.push('\n');
        }
        if !prelude.trim().is_empty() {
            prelude_combined.push_str(prelude);
            if !prelude_combined.ends_with('\n') {
                prelude_combined.push('\n');
            }
        }
        let prelude_ast = parse_or_error(&prelude_combined)?;

        let mut signatures = HashMap::new();
        let mut global_types = HashMap::new();
        add_signatures(&prelude_ast, &mut signatures, &mut global_types);
        add_signatures(&script_ast, &mut signatures, &mut global_types);

        let synthetic = UnknownCollector::new(&signatures, &global_types).collect(&script_ast);
        let synthetic_text = synthetic_prelude(&synthetic);

        if !synthetic_text.is_empty() {
            if !prelude_combined.ends_with('\n') {
                prelude_combined.push('\n');
            }
            prelude_combined.push_str(&synthetic_text);
        }

        // The built-in common.j prelude is always present, so the user script
        // is always source index 1.
        let map_script_index = 1;
        let sources = vec![
            SourceFile::new("<prelude>", prelude_combined),
            SourceFile::new("<script>", script),
        ];

        let mut globals = Vec::new();
        let mut functions = Vec::new();
        collect_metadata(&prelude_ast, 0, &mut globals, &mut functions);
        collect_metadata(&script_ast, map_script_index, &mut globals, &mut functions);

        let mut natives: BTreeMap<String, NativeSpec> = BTreeMap::new();
        for declaration in &prelude_ast.declarations {
            if let Declaration::Native(native) = declaration {
                let (params, returns) = signature_parts(&native.signature);
                natives.insert(
                    native.signature.name.clone(),
                    NativeSpec {
                        name: native.signature.name.clone(),
                        params,
                        returns,
                        declaration: declaration_text(native),
                    },
                );
            }
        }
        for declaration in &script_ast.declarations {
            if let Declaration::Native(native) = declaration {
                let (params, returns) = signature_parts(&native.signature);
                natives.insert(
                    native.signature.name.clone(),
                    NativeSpec {
                        name: native.signature.name.clone(),
                        params,
                        returns,
                        declaration: declaration_text(native),
                    },
                );
            }
        }
        for (name, spec) in &synthetic {
            let parameters = spec
                .params
                .iter()
                .enumerate()
                .map(|(index, ty)| format!("{ty} p{index}"))
                .collect::<Vec<_>>()
                .join(", ");
            let parameters = if parameters.is_empty() {
                "nothing".to_string()
            } else {
                parameters
            };
            natives.insert(
                name.clone(),
                NativeSpec {
                    name: name.clone(),
                    params: spec.params.clone(),
                    returns: spec.returns.clone(),
                    declaration: format!(
                        "native {} takes {} returns {}",
                        name, parameters, spec.returns
                    ),
                },
            );
        }
        let native_specs: Vec<NativeSpec> = natives.into_values().collect();

        let shared = self.shared.clone();
        let hook_enabled = shared.hook_ref.get() >= 0;
        let engine = Engine::load_with_natives(&sources, false, |_host, table| {
            register_bridge_stateful_natives(table, &shared);
            for spec in &native_specs {
                if cache_operation(&spec.name).is_some() {
                    register_bridge_cache_native(table, &shared, &spec.declaration, &spec.name);
                }
                if hashtable_operation(&spec.name).is_some() {
                    register_bridge_hashtable_native(table, &shared, &spec.declaration, &spec.name);
                }
            }
            if !hook_enabled {
                return;
            }
            for spec in &native_specs {
                if jass_vm::common::is_pure_native(&spec.name) {
                    continue;
                }
                if BRIDGE_STATEFUL_NATIVES.contains(&spec.name.as_str()) {
                    continue;
                }
                if cache_operation(&spec.name).is_some() {
                    continue;
                }
                if hashtable_operation(&spec.name).is_some() {
                    continue;
                }
                if RESERVED_NATIVES.contains(&spec.name.as_str()) {
                    continue;
                }
                let shared = shared.clone();
                let spec = spec.clone();
                let declaration = spec.declaration.clone();
                table.register(
                    &declaration,
                    Rc::new(move |vm: &mut ow3_jass::vm::Vm, args: &[Value]| {
                        match invoke_hook(&shared, &spec, args) {
                            Ok(value) => Ok(value),
                            Err(message) => Err(vm.fail(format!(
                                "JASS native '{}' bridge failed: {message}",
                                spec.name
                            )) as RuntimeError),
                        }
                    }) as jass_vm::NativeFn,
                );
            }
        })
        .map_err(|error| error.to_string())?;

        if hook_enabled {
            let stubs: Vec<String> = engine
                .vm()
                .stub_calls()
                .map(|(name, _)| name.to_string())
                .collect();
            for name in stubs {
                shared
                    .warnings
                    .borrow_mut()
                    .push(format!("未知函数 {name}()，按默认值处理"));
            }
        }

        self.array_size = engine.array_size();
        self.globals = globals;
        self.functions = functions;
        self.map_script_index = map_script_index;
        self.engine = Some(engine);
        Ok(())
    }

    fn require_engine(&self) -> Result<&Engine, String> {
        self.engine
            .as_ref()
            .ok_or_else(|| "JASS VM is not loaded".to_string())
    }

    fn require_engine_mut(&mut self) -> Result<&mut Engine, String> {
        self.engine
            .as_mut()
            .ok_or_else(|| "JASS VM is not loaded".to_string())
    }

    pub fn call_name(&mut self, state: *mut c_void, name: &str) -> Result<Option<Value>, String> {
        let types = {
            let engine = self.require_engine()?;
            function_types(engine.vm().program(), name)
                .ok_or_else(|| format!("unknown JASS function '{name}'"))?
        };
        let (param_types, _returns) = types;
        let top = unsafe { lua_gettop(state) };
        let provided = (top - 2).max(0) as usize;
        let mut args = Vec::with_capacity(param_types.len());
        for (index, type_name) in param_types.iter().enumerate() {
            if index < provided {
                args.push(lua_value_to_jass(state, (index + 3) as c_int, type_name)?);
            } else {
                args.push(Value::default_of(if type_name == "integer" {
                    ow3_jass::check::Type::Integer
                } else {
                    // Missing arguments are rejected below by the VM;
                    // just let it report the arity mismatch.
                    ow3_jass::check::Type::Null
                }));
            }
        }
        self.require_engine_mut()?.call_name(name, args)
    }

    pub fn call_index(
        &mut self,
        state: *mut c_void,
        index: usize,
    ) -> Result<Option<Value>, String> {
        let types = {
            let engine = self.require_engine()?;
            let program = engine.vm().program();
            let function = program
                .functions
                .get(index)
                .ok_or_else(|| format!("unknown JASS function index {index}"))?;
            function
                .parameters
                .iter()
                .map(|ty| program.type_name(*ty).to_string())
                .collect::<Vec<_>>()
        };
        let top = unsafe { lua_gettop(state) };
        let provided = (top - 2).max(0) as usize;
        let mut args = Vec::with_capacity(types.len());
        for (index, type_name) in types.iter().enumerate() {
            if index < provided {
                args.push(lua_value_to_jass(state, (index + 3) as c_int, type_name)?);
            } else {
                return Err(format!(
                    "JASS function index {index} expects {} arguments, got {provided}",
                    types.len()
                ));
            }
        }
        self.require_engine_mut()?.call_index(index, args)
    }

    pub fn push_global(&self, state: *mut c_void, name: &str) -> Result<(), String> {
        let engine = self.require_engine()?;
        let program = engine.vm().program();
        let global = program
            .global(name)
            .ok_or_else(|| format!("unknown JASS global '{name}'"))?;
        if global.array {
            unsafe { lua_pushnil(state) };
            return Ok(());
        }
        match engine.vm().global(name) {
            Some(value) => push_jass_value(state, value),
            None => unsafe { lua_pushnil(state) },
        }
        Ok(())
    }

    pub fn set_global(&mut self, state: *mut c_void, name: &str) -> Result<(), String> {
        let type_name = {
            let engine = self.require_engine()?;
            let program = engine.vm().program();
            let global = program
                .global(name)
                .ok_or_else(|| format!("unknown JASS global '{name}'"))?;
            if global.array {
                return Err(format!("global '{name}' is an array"));
            }
            program.type_name(global.value_type).to_string()
        };
        let value = lua_value_to_jass(state, 3, &type_name)?;
        self.require_engine_mut()?.set_global(name, value)
    }

    pub fn get_array(&self, state: *mut c_void, name: &str, index: i32) -> Result<(), String> {
        let engine = self.require_engine()?;
        let value = engine.get_array(name, index)?;
        push_jass_value(state, &value);
        Ok(())
    }

    pub fn set_array(&mut self, state: *mut c_void, name: &str, index: i32) -> Result<(), String> {
        let type_name = {
            let engine = self.require_engine()?;
            let program = engine.vm().program();
            let global = program
                .global(name)
                .ok_or_else(|| format!("unknown JASS global '{name}'"))?;
            if !global.array {
                return Err(format!("global '{name}' is not an array"));
            }
            program.type_name(global.value_type).to_string()
        };
        let value = lua_value_to_jass(state, 4, &type_name)?;
        self.require_engine_mut()?.set_array(name, index, value)
    }
}
