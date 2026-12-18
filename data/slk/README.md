# data/slk — Warcraft III 1.27a 默认 SLK 基本库

本目录是 **Warcraft III 1.27.0（1.27a）默认对象数据**的本地基本库，已替代此前的 9 个单位手写示例。

## 来源

- 单位/物品/技能/科技/可破坏物/doodad 的 `.slk`：来自本机 w3x2lni 的
  `data/zhCN-1.27.0/mpq/Units/*.slk` 与 `mpq/Doodads/doodads.slk`（`zhCN` 1.27.0 数据）。
- `misc.slk`：Warcraft 的杂项数据本身不是原始 SLK，这里从同版本的
  `prebuilt/Melee/misc.ini`（与默认 `MiscData.txt` / `MiscGame.txt` 一致）整理为
  `section / key / value` 三列，再用原始 `MiscData.txt` / `MiscGame.txt` 的数值覆盖，并用
  `MiscMetaData.slk` 还原 CamelCase 键名
  （如 `Misc.DefenseArmor`、`Misc.DamageBonusNormal`、`InfoPanel.AttackAverage`）。
  `misc.Info` 是 `InfoPanel` 的兼容别名。
- 数据版权归 Blizzard Entertainment 所有，仅为本机模拟/测试使用，不适用项目 MIT 许可；
  详见仓库根目录 `THIRD_PARTY_NOTICES.md`。

## 内容与数量

| 类别     | 文件                                                                    | 记录数 |
| -------- | ----------------------------------------------------------------------- | ------ |
| 单位     | `unitbalance` / `unitui` / `unitweapons` / `unitdata` / `unitabilities` | 837    |
| 物品     | `itemdata.slk`                                                          | 273    |
| 技能     | `abilitydata.slk`                                                       | 799    |
| Buff     | `abilitybuffdata.slk`                                                   | 237    |
| 科技     | `upgradedata.slk`                                                       | 89     |
| 可破坏物 | `destructabledata.slk`                                                  | 247    |
| Doodad   | `doodads.slk`                                                           | 469    |
| 杂项     | `misc.slk`（section / key / value）                                     | 283    |

单位按 ID 合并以下表：`unitbalance`（HP/防御/速度/等级/费用/属性）、`unitui`（名称/模型/说明）、
`unitweapons`（射程/攻速/骰子/攻防类型）、`unitdata`（种族/碰撞/分数等）、`unitabilities`
（`abilList` / `heroAbilList`）。`jass.slk.unit` 可用 4CC 整数（`fourCC('hfoo')`）或 4 字符
字符串（`'hfoo'`）索引；未收录 ID 仍返回宽松占位记录。

说明：`unitui.slk` 的 `name` 是内部英文名（如 `hfoo → footman`、`Hpal → paladin`）；
中文显示名/提示来自 `*unitstrings.txt`，不属于 SLK 基本库，当前未加载。
`weapsOn` 是攻击栏位位掩码（0=不能攻击，1/3=有武器）；例如 `hhou` 房屋无攻击，`hpea` 农民有攻击。

## 战斗模拟用到的字段

- `def`、`defType`：护甲值与护甲类型（small/medium/large/fortified/normal/hero/divine/unarmored）；
- `atkType1`（normal/pierce/siege/magic/chaos/hero/spells）、`weapTp1`、`cool1`、`dice1`、
  `sides1`、`dmgplus1`、`avgdmg1`、`rangeN1`、`acquire`、`weapsOn`；
- `HP` / `realHP`（英雄取 `realHP`）、`manaN` / `realM`、`spd`、`level`、`fused`、`points`；
- `misc.slk`：`Misc.DefenseArmor`、`Misc.DamageBonus*`、`InfoPanel` 的攻速/移速展示档位。

## 叠加自己的数据

`--slk DIR` 会在默认基本库之后加载另一套数据并覆盖同名字段：

```bat
run.cmd F:\MyMap\scripts\main.lua --slk F:\MyMap\exported_slk --time 30
```

`DIR` 下使用相同相对路径，例如 `units/unitbalance.slk`、`units/unitweapons.slk`、`misc.slk`；
可以只提供需要覆盖的文件（只写要改的行和字段），未覆盖字段仍来自本目录。若 `DIR` 提供完整的
1.27a 导出表（含 `units/unitabilities.slk` 与 `doodads/doodads.slk`），也能直接工作。

如果工程是 **w3x2lni LNI 模式**（地图自定义物编在 `table/*.ini`），改用 `--map DIR`：
模拟器会读取 `table/unit.ini`、`ability.ini`、`item.ini`、`buff.ini`、`upgrade.ini`、
`destructable.ini`、`doodad.ini`、`misc.ini`，按 `_parent` 继承并覆盖本基本库，再重新注册单位。
`--slk` 与 `--map` 可以同时使用，前者先加载、后者后覆盖。详见根 README 的 LNI 模式章节。

数值列写裸数字（`420`、`1.35`）；文本写双引号；布尔写 `TRUE`/`FALSE`。`misc.slk` 用三列
`section / key / value`。修改后跑 `test.cmd`，`test_slk` 会核对默认记录数、关键字段与加载合并。
