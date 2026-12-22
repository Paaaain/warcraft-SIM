# data/lni — Warcraft III LNI 物编基础数据

本目录是 w3x2lni 从 Warcraft III 原生 SLK 物编预转换得到的 LNI INI 数据。
`jass.slk` 按 YDWE 的原理直接读取 INI，不再解析或写入任何 `*.slk` 文件。

- `Custom/`：普通自定义地图使用的基础数据，模拟器默认读取这一套。
- `Melee/`：对战地图基础数据；可通过运行配置 `lni_data_dir = "<路径>/data/lni/Melee"` 选择。
- 两套目录均包含 `unit.ini`、`item.ini`、`ability.ini`、`buff.ini`、`upgrade.ini`、
  `destructable.ini`、`doodad.ini` 与 `misc.ini`。默认 `Custom` 计数为 836 单位、273 物品、
  799 技能、245 buff、89 科技、247 可破坏物、469 doodad。
- 原始键名保持 LNI 形式（小写字段、等级数组如 `cool={...}`、`dataa={...}` 与本地化 `name`）。
  `jass.slk` 同时提供旧驼峰访问兼容，例如 `rec.HP` 对应 `rec.hp`、`rec.Cool1` 对应
  `rec.cool[1]`、`misc.Misc.DefenseArmor` 对应 `misc.Misc.defensearmor`。
- 覆盖顺序（低→高）：`data/lni/Custom` → `--slk DIR` 的 INI → `--map DIR` 的地图
  `table/*.ini`；未被地图提供的字段继续沿用基础数据。
- `metadata.ini`、`keydata.ini`、`search.ini`、`slktitle.ini` 与 `txt.ini` 为 w3x2lni 的
  元数据/文本资源，当前 `jass.slk` 不解码这些内容。

数据版权归 Blizzard Entertainment 所有；详见仓库根目录 `THIRD_PARTY_NOTICES.md`。
