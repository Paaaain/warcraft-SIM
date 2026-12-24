// Minimal JASS 1.27b-compatible prelude for the embedded host.
//
// It declares the common.j handle hierarchy plus the natives implemented by
// jass-vm's built-in host. For real map scripts, load the game's full
// common.j and Blizzard.j with --prelude instead; then this file is not used
// automatically.

type agent extends handle
type event extends agent
type player extends agent
type widget extends agent
type unit extends widget
type destructable extends widget
type item extends widget
type ability extends agent
type buff extends ability
type force extends agent
type group extends agent
type trigger extends agent
type triggercondition extends agent
type triggeraction extends handle
type timer extends agent
type location extends agent
type region extends agent
type rect extends agent
type boolexpr extends agent
type sound extends agent
type conditionfunc extends boolexpr
type filterfunc extends boolexpr
type unitpool extends handle
type itempool extends handle
type race extends handle
type alliancetype extends handle
type racepreference extends handle
type gamestate extends handle
type igamestate extends gamestate
type fgamestate extends gamestate
type playerstate extends handle
type playerscore extends handle
type playergameresult extends handle
type unitstate extends handle
type aidifficulty extends handle
type eventid extends handle
type gameevent extends eventid
type playerevent extends eventid
type playerunitevent extends eventid
type unitevent extends eventid
type limitop extends eventid
type widgetevent extends eventid
type dialogevent extends eventid
type unittype extends handle
type gamespeed extends handle
type gamedifficulty extends handle
type gametype extends handle
type mapflag extends handle
type mapvisibility extends handle
type mapsetting extends handle
type mapdensity extends handle
type mapcontrol extends handle
type playerslotstate extends handle
type volumegroup extends handle
type camerafield extends handle
type camerasetup extends handle
type playercolor extends handle
type placement extends handle
type startlocprio extends handle
type raritycontrol extends handle
type blendmode extends handle
type texmapflags extends handle
type effect extends agent
type effecttype extends handle
type weathereffect extends handle
type terraindeformation extends handle
type fogstate extends handle
type fogmodifier extends agent
type dialog extends agent
type button extends agent
type quest extends agent
type questitem extends agent
type defeatcondition extends agent
type timerdialog extends agent
type leaderboard extends agent
type multiboard extends agent
type multiboarditem extends agent
type trackable extends agent
type gamecache extends agent
type version extends handle
type itemtype extends handle
type texttag extends handle
type attacktype extends handle
type damagetype extends handle
type weapontype extends handle
type soundtype extends handle
type lightning extends handle
type pathingtype extends handle
type image extends handle
type ubersplat extends handle
type hashtable extends agent

globals
    constant integer JASS_MAX_ARRAY_SIZE = 8192
endglobals

// Console/debug convenience extension (not part of common.j).
native Print takes string s returns nothing
native GetGameTime takes nothing returns real

// Handles and players.
native GetHandleId takes handle h returns integer
constant native Player takes integer number returns player
constant native GetLocalPlayer takes nothing returns player
constant native GetPlayerId takes player whichPlayer returns integer
native GetPlayerName takes player whichPlayer returns string

// Conversions.
native I2S takes integer i returns string
native S2I takes string s returns integer
native R2S takes real r returns string
native S2R takes string s returns real
native I2R takes integer i returns real
native R2I takes real r returns integer
native R2SW takes real r, integer width, integer precision returns string

// Strings.
native StringLength takes string s returns integer
native SubString takes string source, integer start, integer end returns string
native StringCase takes string source, boolean upper returns string
native StringHash takes string s returns integer

// Deterministic math.
native Sin takes real radians returns real
native Cos takes real radians returns real
native Tan takes real radians returns real
native Asin takes real y returns real
native Acos takes real x returns real
native Atan takes real x returns real
native Atan2 takes real y, real x returns real
native SquareRoot takes real x returns real
native Pow takes real x, real power returns real
native Deg2Rad takes real degrees returns real
native Rad2Deg takes real radians returns real

// Random.
native SetRandomSeed takes integer seed returns nothing
native GetRandomInt takes integer lowBound, integer highBound returns integer
native GetRandomReal takes real lowBound, real highBound returns real

// Output.
native DisplayTextToPlayer takes player toPlayer, real x, real y, string message returns nothing
native DisplayTimedTextToPlayer takes player toPlayer, real x, real y, real duration, string message returns nothing

// Timers.
native CreateTimer takes nothing returns timer
native DestroyTimer takes timer whichTimer returns nothing
native TimerStart takes timer whichTimer, real timeout, boolean periodic, code handlerFunc returns nothing
native TimerGetRemaining takes timer whichTimer returns real
native TimerGetElapsed takes timer whichTimer returns real
native TimerGetTimeout takes timer whichTimer returns real
native PauseTimer takes timer whichTimer returns nothing
native ResumeTimer takes timer whichTimer returns nothing
native TriggerSleepAction takes real timeout returns nothing

// Triggers and callbacks.
native CreateTrigger takes nothing returns trigger
native DestroyTrigger takes trigger whichTrigger returns nothing
native TriggerAddAction takes trigger whichTrigger, code actionFunc returns triggeraction
native TriggerAddCondition takes trigger whichTrigger, boolexpr condition returns triggercondition
native Condition takes code func returns conditionfunc
native Filter takes code func returns filterfunc
native TriggerRegisterTimerEvent takes trigger whichTrigger, real timeout, boolean periodic returns event
native TriggerExecute takes trigger whichTrigger returns nothing
native TriggerEvaluate takes trigger whichTrigger returns boolean
constant native GetTriggeringTrigger takes nothing returns trigger
constant native GetTriggerEventId takes nothing returns eventid
native EnableTrigger takes trigger whichTrigger returns nothing
native DisableTrigger takes trigger whichTrigger returns nothing
native IsTriggerEnabled takes trigger whichTrigger returns boolean
native ExecuteFunc takes string funcName returns nothing
