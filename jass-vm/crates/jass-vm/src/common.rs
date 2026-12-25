//! Warcraft `common.j` native functions implemented inside the VM.
//!
//! This is the first (pure) slice of the built-in common.j library. It has no
//! dependency on the SIM's Lua world state: conversions, math, string
//! operations, rawcode helpers and enum `Convert*` functions. Stateful
//! common.j natives (units, players, triggers, timers, UI, …) are still
//! registered through the VM's Lua native API until their state moves here.

use std::rc::Rc;

use ow3_jass::semantics::Value;
use ow3_jass::vm::{NativeFn, Natives, RuntimeError, Vm};

/// Built-in `common.j` declaration environment: all common.j handle types,
/// `jass.common` native declarations and enum/primitive constants, generated
/// from `data/api_db.lua` by `Prelude.build_common(db)`.
pub const COMMON_PRELUDE: &str = include_str!("common.j");

/// Host-level extensions that are not part of common.j (`Print`, `GetGameTime`).
/// Used by the CLI's default embedded prelude.
pub const HOST_EXTRAS: &str = include_str!("../../../prelude/host_extras.j");

/// `(name, return type)` of the `Convert*` enum helpers that are part of the
/// common.j surface. These are pure integer-to-handle wrappers.
const CONVERTS: &[(&str, &str)] = &[
    ("ConvertAIDifficulty", "aidifficulty"),
    ("ConvertAllianceType", "alliancetype"),
    ("ConvertAttackType", "attacktype"),
    ("ConvertBlendMode", "blendmode"),
    ("ConvertCameraField", "camerafield"),
    ("ConvertDamageType", "damagetype"),
    ("ConvertDialogEvent", "dialogevent"),
    ("ConvertEffectType", "effecttype"),
    ("ConvertFGameState", "fgamestate"),
    ("ConvertFogState", "fogstate"),
    ("ConvertGameDifficulty", "gamedifficulty"),
    ("ConvertGameEvent", "gameevent"),
    ("ConvertGameSpeed", "gamespeed"),
    ("ConvertGameType", "gametype"),
    ("ConvertIGameState", "igamestate"),
    ("ConvertItemType", "itemtype"),
    ("ConvertLimitOp", "limitop"),
    ("ConvertMapControl", "mapcontrol"),
    ("ConvertMapDensity", "mapdensity"),
    ("ConvertMapFlag", "mapflag"),
    ("ConvertMapSetting", "mapsetting"),
    ("ConvertMapVisibility", "mapvisibility"),
    ("ConvertPathingType", "pathingtype"),
    ("ConvertPlacement", "placement"),
    ("ConvertPlayerColor", "playercolor"),
    ("ConvertPlayerEvent", "playerevent"),
    ("ConvertPlayerGameResult", "playergameresult"),
    ("ConvertPlayerScore", "playerscore"),
    ("ConvertPlayerSlotState", "playerslotstate"),
    ("ConvertPlayerState", "playerstate"),
    ("ConvertPlayerUnitEvent", "playerunitevent"),
    ("ConvertRace", "race"),
    ("ConvertRacePref", "racepreference"),
    ("ConvertRarityControl", "raritycontrol"),
    ("ConvertSoundType", "soundtype"),
    ("ConvertStartLocPrio", "startlocprio"),
    ("ConvertTexMapFlags", "texmapflags"),
    ("ConvertUnitEvent", "unitevent"),
    ("ConvertUnitState", "unitstate"),
    ("ConvertUnitType", "unittype"),
    ("ConvertVersion", "version"),
    ("ConvertVolumeGroup", "volumegroup"),
    ("ConvertWeaponType", "weapontype"),
    ("ConvertWidgetEvent", "widgetevent"),
];

/// Native names implemented by this module. The Lua bridge leaves these to
/// the VM instead of overriding them with the generic host hook.
const SIMPLE_NAMES: &[&str] = &[
    "Deg2Rad",
    "Rad2Deg",
    "Sin",
    "Cos",
    "Tan",
    "Asin",
    "Acos",
    "Atan",
    "Atan2",
    "SquareRoot",
    "Pow",
    "I2R",
    "R2I",
    "I2S",
    "S2I",
    "R2S",
    "S2R",
    "R2SW",
    "StringLength",
    "SubString",
    "StringCase",
    "StringHash",
    "GetLocalizedString",
    "GetObjectName",
    "UnitId2String",
    "AbilityId2String",
    "OrderId2String",
    "UnitId",
    "AbilityId",
    "OrderId",
    "GetHandleId",
];

/// Whether `name` is implemented by the built-in pure common.j layer.
pub fn is_pure_native(name: &str) -> bool {
    SIMPLE_NAMES.contains(&name) || CONVERTS.iter().any(|(convert, _)| *convert == name)
}

/// Names implemented by the built-in pure common.j layer. The Lua bridge
/// exposes this list so SIM can forward Lua-side calls to the VM instead of
/// keeping a second implementation of the same pure functions.
pub fn pure_native_names() -> Vec<&'static str> {
    let mut names: Vec<&'static str> = CONVERTS.iter().map(|(name, _)| *name).collect();
    names.extend_from_slice(SIMPLE_NAMES);
    names
}

fn int_arg(args: &[Value], index: usize) -> i32 {
    match args.get(index) {
        Some(Value::Integer(value)) => *value,
        Some(Value::Real(bits)) => f32::from_bits(*bits) as i32,
        _ => 0,
    }
}

fn real_arg(args: &[Value], index: usize) -> u32 {
    match args.get(index) {
        Some(Value::Real(bits)) => *bits,
        Some(Value::Integer(value)) => (*value as f32).to_bits(),
        _ => 0,
    }
}

fn str_arg(args: &[Value], index: usize) -> Option<&str> {
    match args.get(index) {
        Some(Value::String(Some(text))) => Some(text.as_ref()),
        _ => None,
    }
}

fn bool_arg(args: &[Value], index: usize) -> bool {
    matches!(args.get(index), Some(Value::Boolean(true)))
}

fn real(value: u32) -> Option<Value> {
    Some(Value::Real(value))
}

fn string(value: impl Into<String>) -> Option<Value> {
    Some(Value::string(&value.into()))
}

fn fourcc_to_string(value: i32) -> String {
    let bytes = value.to_be_bytes();
    if bytes.iter().all(|byte| (32..=126).contains(byte)) {
        String::from_utf8_lossy(&bytes).into_owned()
    } else {
        String::new()
    }
}

fn string_to_fourcc(value: &str) -> i32 {
    let bytes = value.as_bytes();
    if bytes.len() != 4 {
        return 0;
    }
    i32::from_be_bytes([bytes[0], bytes[1], bytes[2], bytes[3]])
}

fn parse_s2i(text: &str) -> i32 {
    let text = text.trim_start_matches(' ');
    let (negative, digits) = match text.as_bytes().first() {
        Some(b'-') => (true, &text[1..]),
        Some(b'+') => (false, &text[1..]),
        _ => (false, text),
    };
    let mut value: i64 = 0;
    for byte in digits.bytes().take_while(u8::is_ascii_digit) {
        value = (value * 10 + i64::from(byte - b'0')).min(i64::from(i32::MAX) + 1);
    }
    let value = if negative { -value } else { value };
    value.clamp(i64::from(i32::MIN), i64::from(i32::MAX)) as i32
}

/// Register the pure common.j functions on a VM native table. Existing Host
/// implementations (where present) are intentionally replaced so the VM uses
/// the same semantics as the SIM's common layer for these pure helpers.
pub fn register_pure_natives(natives: &mut Natives) {
    macro_rules! reg {
        ($decl:expr, |$args:ident| $body:expr) => {{
            natives.register(
                $decl,
                Rc::new(
                    move |_vm: &mut Vm, $args: &[Value]| -> Result<Option<Value>, RuntimeError> {
                        Ok($body)
                    },
                ) as NativeFn,
            );
        }};
    }

    for (name, return_type) in CONVERTS {
        let declaration = format!("native {name} takes integer i returns {return_type}");
        natives.register(
            &declaration,
            Rc::new(
                move |_vm: &mut Vm, args: &[Value]| -> Result<Option<Value>, RuntimeError> {
                    Ok(Some(Value::Handle(Some(int_arg(args, 0).max(0) as u32))))
                },
            ) as NativeFn,
        );
    }

    reg!("native I2S takes integer i returns string", |args| {
        string(int_arg(args, 0).to_string())
    });
    reg!("native I2R takes integer i returns real", |args| {
        real(ow3_math::i2r(int_arg(args, 0)))
    });
    reg!("native R2I takes real r returns integer", |args| {
        Some(Value::Integer(ow3_math::r2i(real_arg(args, 0))))
    });
    reg!("native S2I takes string s returns integer", |args| {
        Some(Value::Integer(parse_s2i(str_arg(args, 0).unwrap_or(""))))
    });
    reg!("native R2S takes real r returns string", |args| {
        string(ow3_math::r2sw(real_arg(args, 0), 0, 3))
    });
    reg!("native S2R takes string s returns real", |args| {
        real(ow3_math::s2r(str_arg(args, 0).unwrap_or("")))
    });
    reg!(
        "native R2SW takes real r, integer width, integer precision returns string",
        |args| {
            string(ow3_math::r2sw(
                real_arg(args, 0),
                int_arg(args, 1),
                int_arg(args, 2),
            ))
        }
    );

    reg!("native Deg2Rad takes real degrees returns real", |args| {
        real(ow3_math::natives::deg2rad(real_arg(args, 0)))
    });
    reg!("native Rad2Deg takes real radians returns real", |args| {
        real(ow3_math::natives::rad2deg(real_arg(args, 0)))
    });
    reg!("native Sin takes real radians returns real", |args| {
        real(ow3_math::natives::sin(real_arg(args, 0)))
    });
    reg!("native Cos takes real radians returns real", |args| {
        real(ow3_math::natives::cos(real_arg(args, 0)))
    });
    reg!("native Tan takes real radians returns real", |args| {
        real(ow3_math::natives::tan(real_arg(args, 0)))
    });
    reg!("native Asin takes real y returns real", |args| {
        real(ow3_math::natives::asin(real_arg(args, 0)))
    });
    reg!("native Acos takes real x returns real", |args| {
        real(ow3_math::natives::acos(real_arg(args, 0)))
    });
    reg!("native Atan takes real x returns real", |args| {
        real(ow3_math::natives::atan(real_arg(args, 0)))
    });
    reg!("native Atan2 takes real y, real x returns real", |args| {
        real(ow3_math::natives::atan2(
            real_arg(args, 0),
            real_arg(args, 1),
        ))
    });
    reg!("native SquareRoot takes real x returns real", |args| {
        real(ow3_math::natives::square_root(real_arg(args, 0)))
    });
    reg!("native Pow takes real x, real power returns real", |args| {
        real(ow3_math::natives::pow(real_arg(args, 0), real_arg(args, 1)))
    });

    reg!(
        "native StringLength takes string s returns integer",
        |args| { Some(Value::Integer(str_arg(args, 0).map_or(0, str::len) as i32)) }
    );
    reg!(
        "native SubString takes string source, integer start, integer stop returns string",
        |args| {
            let source = str_arg(args, 0).unwrap_or("");
            let bytes = source.as_bytes();
            let length = bytes.len();
            let start = int_arg(args, 1).max(0) as usize;
            if start >= length {
                string("")
            } else {
                let finish = int_arg(args, 2);
                let stop = if finish < start as i32 {
                    length
                } else {
                    (finish as usize).min(length)
                };
                string(String::from_utf8_lossy(&bytes[start..stop]).into_owned())
            }
        }
    );
    reg!(
        "native StringCase takes string source, boolean upper returns string",
        |args| {
            let source = str_arg(args, 0).unwrap_or("");
            let result = if bool_arg(args, 1) {
                source.to_ascii_uppercase()
            } else {
                source.to_ascii_lowercase()
            };
            string(result)
        }
    );
    reg!("native StringHash takes string s returns integer", |args| {
        let mut hash: u32 = 0;
        for byte in str_arg(args, 0).unwrap_or("").bytes() {
            hash = hash.wrapping_mul(31).wrapping_add(u32::from(byte));
        }
        Some(Value::Integer(hash as i32))
    });
    reg!(
        "native GetLocalizedString takes string source returns string",
        |args| string(str_arg(args, 0).unwrap_or(""))
    );
    reg!(
        "native GetObjectName takes integer objectId returns string",
        |args| string(fourcc_to_string(int_arg(args, 0)))
    );
    for declaration in [
        "native UnitId2String takes integer unitId returns string",
        "native AbilityId2String takes integer abilityId returns string",
        "native OrderId2String takes integer orderId returns string",
    ] {
        reg!(declaration, |args| {
            string(fourcc_to_string(int_arg(args, 0)))
        });
    }
    for declaration in [
        "native UnitId takes string unitIdString returns integer",
        "native AbilityId takes string abilityIdString returns integer",
        "native OrderId takes string orderIdString returns integer",
    ] {
        reg!(declaration, |args| {
            Some(Value::Integer(string_to_fourcc(
                str_arg(args, 0).unwrap_or(""),
            )))
        });
    }
    reg!(
        "native GetHandleId takes handle h returns integer",
        |args| {
            let id = match args.first() {
                Some(Value::Handle(Some(id))) => *id as i32,
                _ => 0,
            };
            Some(Value::Integer(id))
        }
    );
}
