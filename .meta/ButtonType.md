# Warcraft III 1.27 技能 ButtonType 完整清单

## 结论与范围

- 目标库：Warcraft III 1.27，32 位 `Game.dll`，ImageBase `0x6F000000`。
- 原生入口：`CAbilityButton` 虚表槽 `+0x30C`，即项目中的 `CAbilityButton::ButtonType`。
- 本文只统计 RTTI 继承链中真实包含 `CAbilityButton` 的技能类。
- 共导出 331 个原生技能类：328 个固定值，3 个动态值。
- 不继承 `CAbilityButton` 的光环、纯 Bonus、建造队列等 `CAbility` 类没有这个语义，已排除。
- rawcode 是原生技能模板 ID；自定义技能继承对应模板的实现，但动态模板还会读取该实例的数据或标志。
- `ButtonType` 是 `TOrderType` 位掩码，不是单一枚举序号；一个值通常由“基础目标类型 + 行为标志”组成。

## 基础目标类型

|    位值 | 名称                | 通俗含义             |
| ------: | ------------------- | -------------------- |
| `0x001` | `OT_INSTANT`        | 无目标，点下立即执行 |
| `0x002` | `OT_POINT`          | 点目标               |
| `0x004` | `OT_UNIT`           | 单位目标             |
| `0x008` | `OT_BUILD`          | 建造类型             |
| `0x010` | `OT_BUILD_ON`       | 在目标上建造         |
| `0x020` | `OT_SUBMENU`        | 子菜单               |
| `0x040` | `OT_PASSIVE`        | 被动按钮             |
| `0x080` | `OT_INSTANT_UNIT`   | 即时单位命令         |
| `0x100` | `OT_TARGET2`        | 第二目标类型         |
| `0x200` | `OT_TRANSIENT_UNIT` | 瞬态单位目标         |

## 行为标志

|         位值 | 名称                     | 通俗含义                   |
| -----------: | ------------------------ | -------------------------- |
| `0x00000400` | `OT_IGNORE_SUBGROUP`     | 忽略子组选中限制           |
| `0x00000800` | `OT_AUTOCAST`            | 自动施法命令               |
| `0x00001000` | `OT_ANIMATE`             | 播放命令动画               |
| `0x00002000` | `OT_RIGHT_CLICK`         | 支持右键切换               |
| `0x00004000` | `OT_FORCE_SOUND`         | 强制命令音效               |
| `0x00008000` | `OT_ALLOW_TREES`         | 允许树木目标               |
| `0x00010000` | `OT_ALLOW_CORPSE`        | 允许尸体目标               |
| `0x00020000` | `OT_PREFER_ENEMY`        | 优先敌方                   |
| `0x00040000` | `OT_PREFER_ALLY`         | 优先友方                   |
| `0x00080000` | `OT_CLOSE_ENOUGH`        | 接近即可                   |
| `0x00100000` | `OT_UNIQUE`              | 多选时只派发一次           |
| `0x00200000` | `OT_PREEMPT`             | 抢占/打断当前命令          |
| `0x00400000` | `OT_MODAL`               | 模态命令                   |
| `0x00800000` | `OT_TARG_3D`             | 三维目标                   |
| `0x01000000` | `OT_TARG_IMAGE`          | 显示目标选择圈/图像        |
| `0x02000000` | `OT_TRANSIENT`           | 瞬态命令，执行后恢复原命令 |
| `0x04000000` | `OT_ONLY_ONE_REQ`        | 只需一个单位满足条件       |
| `0x08000000` | `OT_AT_MOST_ONE`         | 最多一个单位执行           |
| `0x10000000` | `OT_HOMOGENOUS`          | 要求同类选择               |
| `0x20000000` | `OT_IGNORE_UNSELECTABLE` | 忽略不可选对象             |
| `0x40000000` | `OT_ALLOW_WALKABLES`     | 允许可行走对象             |
| `0x80000000` | `OT_REQUIRE_ALL`         | 要求全部单位满足条件       |

## 三个动态技能

### `ANcl` / `CAbilityChannel`

入口：`Game.dll + 0x49F230`。

它读取当前等级的 `DataB`（Button Type）和 `DataC`（UI Flags）：

- `DataB = 1`：基础值 `0x4`，单位目标。
- `DataB = 2`：基础值 `0x2`，点目标。
- `DataB = 3`：基础值 `0x6`，单位或点目标。
- 其他值：基础值 `0x1`，无目标即时。
- `DataC & 0x2`：再加 `0x01000000`（`OT_TARG_IMAGE`）。
- `DataC & 0x10`：再加 `0x00100000`（`OT_UNIQUE`）。

所以 Channel 没有唯一固定的 ButtonType，必须按实例当前等级的数据计算。

### `AIrg` / `CAbilityRegeneration`

入口：`Game.dll + 0x526DC0`。

- 当前等级 `DataD == 0.001`：返回 `0x00300004`。
- 其他情况：返回 `0x00200001`。

这是严格的运行时数据判断，不能只给 `AIrg` 写死一个值。

### `AHds` / `CAbilityDivineShield`

入口：`Game.dll + 0x5AB360`。

- 技能带 `CAbility::IsItemAbil` 标志（`m_flags & 0x20`）：返回 `0x00200001`。
- 普通单位技能：返回 `0x02000401`。

也就是说，作为物品技能的 `AHds` 与普通单位神圣护盾并不相同；物品形态与 `AIvu` 都是 `0x00200001`。

## 固定值分组

下表覆盖其余 328 个技能。`具体 Flag 作用` 已按位拆成游戏行为；竖线表示这些行为同时存在。

| ButtonType | 数量 | 具体 Flag 作用                                                                                           | rawcode                                                                                                                                                                                                                                                                                      |
| ---------: | ---: | -------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0x00000001 |   15 | 瞬发｜无目标                                                                                             | AAbt AAns AAsp AEsf AEtq AIrd AIrv ANgl ANlg ANsp AOmi Aasp Abou Aret Atdp                                                                                                                                                                                                                   |
| 0x00000020 |    1 | 子菜单                                                                                                   | Aspb                                                                                                                                                                                                                                                                                         |
| 0x00000040 |   50 | 被动｜无目标                                                                                             | ACrn AEev AHbh AIcf AIdd ANca ANdb ANde ANeg ANfy ANic ANpi ANth AOcr AOre APas AUts Aamk Abdt Abof Acor Adet Adts Aetl Aexh Afbk Aflk Afra Afrz Afsh Agyb Agyv Aimp Aliq Amgl Amim Apig Apo2 Apoi Apts Apxf Aroc Arsk Asal Aspo Assk Asth Atru Aven Awar                                    |
| 0x00100001 |    1 | 瞬发｜无目标｜多选时只派发一次                                                                           | ANef                                                                                                                                                                                                                                                                                         |
| 0x00100002 |   10 | 点目标｜多选时只派发一次                                                                                 | AEbl AImo ANdp ANsy ANto AOfs AOwd Adta Aeye Andt                                                                                                                                                                                                                                            |
| 0x00100004 |   57 | 单位目标｜多选时只派发一次                                                                               | AAsm ACtb AEer AEmb AEsh AHbn AHdr AHtb AIco AIdc AIil AIri AIso AIte AIwb ANab ANbs ANch ANdc ANdh ANfb ANfd ANfl ANmr ANpr ANsa ANsl ANso ANtm AOcl AOhw AOhx AUdp AUdr AUfa AUfn AUsl Aabs Aams Acmg Acri Acyc Aens Aivs Alam Alsh Amls Aply Apos Aps2 Arej Ashs Aspl Atlp Atpi Auco Auns |
| 0x00100006 |    4 | 点目标｜单位目标｜多选时只派发一次                                                                       | AHmt AItp ANst AUim                                                                                                                                                                                                                                                                          |
| 0x00108004 |    5 | 单位目标｜允许树木目标｜多选时只派发一次                                                                 | AIlp Achd Aeat Agra Aprg                                                                                                                                                                                                                                                                     |
| 0x00120004 |    2 | 单位目标｜优先敌方｜多选时只派发一次                                                                     | ANdo Aste                                                                                                                                                                                                                                                                                    |
| 0x00120006 |    4 | 点目标｜单位目标｜优先敌方｜多选时只派发一次                                                             | ACbf ANbf AOsh AUcs                                                                                                                                                                                                                                                                          |
| 0x00140004 |    3 | 单位目标｜优先友方｜多选时只派发一次                                                                     | AHhb AUdc Auhf                                                                                                                                                                                                                                                                               |
| 0x00200001 |   29 | 瞬发｜无目标｜抢占当前命令                                                                               | AAcs AEfk AHav AIct AIda AIfc AIfd AIff AIfg AIfh AIfr AIfs AIfu AIgl AIha AIhe AIma AImr AIpv AIra AIre AItb AIvi AIvu AUls Aami Aast Acoi Adec                                                                                                                                             |
| 0x00200401 |   16 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                 | AEme ANcr ANrg ANsu Aave Abrf Abur Acan Acpf Aetf Amfl Amor Amou Aphx Arav Astn                                                                                                                                                                                                              |
| 0x00300001 |   27 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                             | ACad ACtc AEst AEsv AHpx AHre AHtc AHwe AIan AIrs AIsa AIsh AIsp ANbr ANht ANlm ANsg ANsq ANsw ANwm AOsf AOvd AOws AUan Amec Aroa Atau                                                                                                                                                       |
| 0x01000002 |    5 | 点目标｜显示目标选择圈                                                                                   | AIdm AIpm AIrt ANse AUds                                                                                                                                                                                                                                                                     |
| 0x01100002 |   24 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                 | AEfn AHbz AHfs AIca AIdi ANcs ANhs ANin ANmo ANrc ANrf ANsi ANvc AOeq AUdd AUin Ablp Aclf Adch Adis Adtn Advm Ahwd Asta                                                                                                                                                                      |
| 0x02000001 |   18 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                 | AIaa AIam AIem AIgo AIim AIlm AIlu AImi AImn AIrb AIsm AItm AIxm ANss AOwk AOww Absk Arng                                                                                                                                                                                                    |
| 0x02000401 |    4 | 瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令                                                   | AEim ANms Adef Amdf                                                                                                                                                                                                                                                                          |
| 0x02006C01 |   36 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令 | AAat AAms AEpa AHRa AHca AHfa ANba ANia ANpa AUcb AUfu Aadm Abar Ablo Acrs Afae Afak Afzy Ahea Ainf Ambt Amel Anhe Apsh Arai Aren Arep Arpb Arpl Arpm Arst Asds Aslo Asps Avng Aweb                                                                                                          |
| 0x02100002 |    1 | 点目标｜多选时只派发一次｜临时命令，执行后恢复原命令                                                     | AIta                                                                                                                                                                                                                                                                                         |
| 0x04000001 |    6 | 瞬发｜无目标｜只需一个单位满足条件                                                                       | Abtl Adri Ahid Amed Ashm Astd                                                                                                                                                                                                                                                                |
| 0x04000002 |    1 | 点目标｜只需一个单位满足条件                                                                             | Adro                                                                                                                                                                                                                                                                                         |
| 0x04100002 |    2 | 点目标｜多选时只派发一次｜只需一个单位满足条件                                                           | AIfa Afla                                                                                                                                                                                                                                                                                    |
| 0x04100006 |    3 | 点目标｜单位目标｜多选时只派发一次｜只需一个单位满足条件                                                 | ACdv Adev Aloa                                                                                                                                                                                                                                                                               |
| 0x04108004 |    1 | 单位目标｜允许树木目标｜多选时只派发一次｜只需一个单位满足条件                                           | Aesn                                                                                                                                                                                                                                                                                         |
| 0x08000004 |    1 | 单位目标｜最多一个单位执行                                                                               | Anei                                                                                                                                                                                                                                                                                         |
| 0x08000008 |    2 | 建造｜最多一个单位执行                                                                                   | AIbl Aroo                                                                                                                                                                                                                                                                                    |

## 按 rawcode 的完整清单

中文名优先取自指定的 `ability.ini`；标记“补译”的 35 项在该文件中没有 section，名称按 1.27 原生类语义补充。

固定项直接写返回值；动态项写判断来源，详细公式见上文。RVA 是该类 `ButtonType` 槽实际指向的 1.27 函数入口。

| rawcode | 中文名                                       | 原生类                        |          ButtonType | 具体 Flag 作用                                                                                               | 实现 RVA |
| ------- | -------------------------------------------- | ----------------------------- | ------------------: | ------------------------------------------------------------------------------------------------------------ | -------: |
| AAat    | 自动选取目标法术（补译）                     | CAbilityAutoTargetSpell       |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AAbt    | 技能按钮基类（补译）                         | CAbilityButton                |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| AAcs    | 最近目标法术（补译）                         | CAbilityClosestTargetSpell    |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x3DBFF0 |
| AAms    | 模态法术（补译）                             | CAbilityModalSpell            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AAns    | 收费                                         | CAbilityNeutralSpell          |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| AAsm    | 简单法术基类（补译）                         | CAbilitySimpleSpell           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AAsp    | 法术基类（补译）                             | CAbilitySpell                 |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| ACad    | 操纵死尸                                     | CAbilityCreepAnimateDead      |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x49F1B0 |
| ACbf    | 霜冻闪电                                     | CAbilityBreathOfFrost         |          0x00120006 | 点目标｜单位目标｜优先敌方｜多选时只派发一次                                                                 | 0x4E4CB0 |
| ACdv    | 吞噬                                         | CAbilityCreepDevour           |          0x04100006 | 点目标｜单位目标｜多选时只派发一次｜只需一个单位满足条件                                                     | 0x5637B0 |
| ACrn    | 重生                                         | CAbilityCreepReincarnation    |          0x00000040 | 被动｜无目标                                                                                                 | 0x4E4D00 |
| ACtb    | 投石                                         | CAbilityCreepThunderBolt      |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ACtc    | 雷霆一击                                     | CAbilityCreepThunderClap      |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x5637F0 |
| AEbl    | 闪烁                                         | CAbilityBlink                 |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x49F1F0 |
| AEer    | 纠缠根须                                     | CAbilityEntanglingRoots       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AEev    | 闪避                                         | CAbilityEvasion               |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AEfk    | 刀阵旋风                                     | CAbilityFanOfKnives           |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB3F0 |
| AEfn    | 自然之力                                     | CAbilityForceOfNature         |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB430 |
| AEim    | 献祭                                         | CAbilityImmolation            |          0x02000401 | 瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令                                                       | 0x607400 |
| AEmb    | 法力燃烧                                     | CAbilityManaBurn              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AEme    | 变身                                         | CAbilityMetamorphosis         |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| AEpa    | 毒箭                                         | CAbilityPoisonArrows          |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AEsf    | 群星坠落                                     | CAbilityStarfall              |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| AEsh    | 暗影突袭                                     | CAbilityShadowStrike          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AEst    | 侦察                                         | CAbilityScout                 |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| AEsv    | 复仇之魂                                     | CAbilitySpiritOfVengeance     |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| AEtq    | 宁静                                         | CAbilityTranquility           |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| AHRa    | 游侠箭矢（补译）                             | CAbilityRangerArrow           |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AHav    | 天神下凡                                     | CAbilityAvatar                |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x49F1C0 |
| AHbh    | 重击                                         | CAbilityBash                  |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AHbn    | 驱散                                         | CAbilityBanish                |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AHbz    | 暴风雪                                       | CAbilityBlizzard              |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F200 |
| AHca    | 冰冻冷箭                                     | CAbilityColdArrows            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AHdr    | 魔法吸吮                                     | CAbilityDrain                 |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AHds    | 神圣护甲                                     | CAbilityDivineShield          |    动态：IsItemAbil | 动态：物品技能为瞬发｜无目标｜抢占当前命令；单位技能为瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令 | 0x5AB360 |
| AHfa    | 灼热之箭                                     | CAbilityFlamingArrows         |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AHfs    | 烈焰风暴                                     | CAbilityFlameStrike           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB410 |
| AHhb    | 神圣之光                                     | CAbilityHolyBolt              |          0x00140004 | 单位目标｜优先友方｜多选时只派发一次                                                                         | 0x5AB460 |
| AHmt    | 群体传送                                     | CAbilityMassTeleport          |          0x00100006 | 点目标｜单位目标｜多选时只派发一次                                                                           | 0x3DC060 |
| AHpx    | 火凤凰                                       | CAbilitySummonPhoenix         |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| AHre    | 复活                                         | CAbilityResurrection          |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x49F1B0 |
| AHtb    | 风暴之锤                                     | CAbilityThunderBolt           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AHtc    | 雷霆一击                                     | CAbilityThunderClap           |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x5637F0 |
| AHwe    | 召唤水元素                                   | CAbilityWaterElemental        |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| AIaa    | Item Permanent Damage Gain                   | CAbilityAttackMod             |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIam    | 能增加敏捷度的物品                           | CAbilityAgilityMod            |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526D00 |
| AIan    | 能操纵死尸的物品                             | CAbilityItemAnimateDead       |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x49F1B0 |
| AIbl    | 建造小型的城堡                               | CAbilityItemBuild             |          0x08000008 | 建造｜最多一个单位执行                                                                                       | 0x526D30 |
| AIca    | 物品范围治疗（补译）                         | CAbilityItemCureAoe           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x526D50 |
| AIcf    | 具有献祭效果的物品                           | CAbilityItemCloakOfFlames     |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AIco    | 命令物品                                     | CAbilityItemCommand           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIct    | 改变一天的时间                               | CAbilityItemChangeTOD         |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x526D40 |
| AIda    | 能暂时提高一定范围内所有单位护甲的物品       | CAbilityItemDefenseAoe        |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB480 |
| AIdc    | 带有锁链驱逐效果的物品                       | CAbilityItemDispelChain       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIdd    | 防御                                         | CAbilityPassiveDefense        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AIdi    | 具有驱逐魔法效果的物品                       | CAbilityItemDispelAoe         |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x526D20 |
| AIdm    | 能对范围内的树木/墙壁造成伤害的物品          | CAbilityItemDamageAoe         |          0x01000002 | 点目标｜显示目标选择圈                                                                                       | 0x5AB470 |
| AIem    | 能获取经验值的物品                           | CAbilityExperienceMod         |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIfa    | 信号枪                                       | CAbilityItemFlare             |          0x04100002 | 点目标｜多选时只派发一次｜只需一个单位满足条件                                                               | 0x5AB490 |
| AIfc    | 飞毯物品（补译）                             | CAbilityItemFlyingCarpet      |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x526D60 |
| AIfd    | 能召唤红龙的物品                             | CAbilityFigurineRedDrake      |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIff    | 能召唤熊怪的物品                             | CAbilityFigurineFurbolg       |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIfg    | 乌云技能                                     | CAbilityFigurine              |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIfh    | 能召唤地狱犬的物品                           | CAbilityFigurineFelHound      |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIfr    | 能召唤岩石傀儡的物品                         | CAbilityFigurineRockGolem     |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIfs    | 能召唤骷髅战士的物品                         | CAbilityFigurineSkeleton      |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIfu    | 能召唤毁灭守卫的物品                         | CAbilityFigurineDoomGuard     |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB400 |
| AIgl    | 雕文（补译）                                 | CAbilityGlyph                 |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x5AB440 |
| AIgo    | 金箱子                                       | CAbilityItemGiveGold          |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIha    | 能进行范围医疗的物品                         | CAbilityItemHealAoe           |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x526D80 |
| AIhe    | 物品治疗（补译）                             | CAbilityItemHeal              |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x526D70 |
| AIil    | 幻象物品                                     | CAbilityItemIllusion          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIim    | 能提高智力的物品                             | CAbilityIntelligenceMod       |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526D00 |
| AIlm    | 能提高等级的物品                             | CAbilityLevelMod              |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIlp    | 带有净化效果的物品                           | CAbilityLightningPurge        |          0x00108004 | 单位目标｜允许树木目标｜多选时只派发一次                                                                     | 0x526DB0 |
| AIlu    | 木材堆                                       | CAbilityItemGiveLumber        |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIma    | 物品魔法恢复（补译）                         | CAbilityItemManaRestore       |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x607450 |
| AImi    | 最大生命值修改（补译）                       | CAbilityMaxLifeMod            |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AImn    | 最大魔法值修改（补译）                       | CAbilityMaxManaMod            |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AImo    | 怪兽诱捕守卫                                 | CAbilityItemMonsterLure       |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x563830 |
| AImr    | 能提高一定范围内所有单位魔法值的物品         | CAbilityItemManaRestoreAoe    |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x607460 |
| AIpm    | 能置放地精地雷的物品                         | CAbilityItemPlaceMine         |          0x01000002 | 点目标｜显示目标选择圈                                                                                       | 0x607470 |
| AIpv    | 吸血药水                                     | CAbilityItemVampirePotion     |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x526DA0 |
| AIra    | 能提高一定范围内所有单位魔法值和生命值的物品 | CAbilityItemRestoreAoe        |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x4E4CE0 |
| AIrb    | 重生                                         | CAbilityRebirth               |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AIrd    | 复活死尸(物品)                               | CAbilityItemRaiseDead         |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x526D90 |
| AIre    | 能进行医疗和增加魔法值的单位                 | CAbilityItemRestore           |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x4E4CD0 |
| AIrg    | 生命恢复（补译）                             | CAbilityRegeneration          |         动态：DataD | 动态：DataD=0.001 时为单位目标｜多选时只派发一次｜抢占当前命令；否则为瞬发｜无目标｜抢占当前命令             | 0x526DC0 |
| AIri    | 随机物品                                     | CAbilityItemRandomItem        |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIrs    | 具有复活效果的物品                           | CAbilityItemResurrection      |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x49F1B0 |
| AIrt    | 召唤物品                                     | CAbilityItemRecall            |          0x01000002 | 点目标｜显示目标选择圈                                                                                       | 0x3DC040 |
| AIrv    | 能显示整个地图的物品                         | CAbilityItemRevealMap         |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| AIsa    | 加速卷轴                                     | CAbilityItemSpeedAoe          |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4CF0 |
| AIsh    | 召唤巨魔猎头者                               | CAbilitySpiritTroll           |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4D90 |
| AIsm    | 能增加力量的物品                             | CAbilityStrengthMod           |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526D00 |
| AIso    | 能盗取单位灵魂的物品                         | CAbilitySoulTrap              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIsp    | 能暂时加快移动速度的物品                     | CAbilityItemSpeed             |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4CF0 |
| AIta    | 能探测一定区域的物品                         | CAbilityItemDetectAoe         |          0x02100002 | 点目标｜多选时只派发一次｜临时命令，执行后恢复原命令                                                         | 0x3DC020 |
| AItb    | 尘土之影                                     | CAbilityItemDetectByBuff      |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x3DC030 |
| AIte    | 物品传送（补译）                             | CAbilityItemTeleport          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AItm    | 能提高智力的物品                             | CAbilityTome                  |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526DF0 |
| AItp    | 回城卷轴物品                                 | CAbilityItemTownPortal        |          0x00100006 | 点目标｜单位目标｜多选时只派发一次                                                                           | 0x3DC050 |
| AIvi    | 物品隐身（补译）                             | CAbilityItemInvis             |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x607430 |
| AIvu    | 能让单位暂时无敌的物品                       | CAbilityItemInvul             |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x607440 |
| AIwb    | 带有蛛网技能的物品                           | CAbilityItemWeb               |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AIxm    | 能提高英雄三个属性的物品                     | CAbilityAttributeMod          |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x526D00 |
| ANab    | 酸性炸弹                                     | CAbilityAcidBomb              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANba    | 黑暗之箭                                     | CAbilityBlackArrow            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| ANbf    | 火焰呼吸                                     | CAbilityBreathOfFire          |          0x00120006 | 点目标｜单位目标｜优先敌方｜多选时只派发一次                                                                 | 0x4E4CB0 |
| ANbr    | 战争咆哮                                     | CAbilityBattleRoar            |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4CA0 |
| ANbs    | 黑暗之球                                     | CAbilityBlackArrowSpell       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANca    | 分裂攻击                                     | CAbilityCleavingAttack        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANch    | 符咒                                         | CAbilityCharm                 |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANcl    | 通魔                                         | CAbilityChannel               | 动态：DataB / DataC | 动态：DataB 决定无目标、点目标或单位目标；DataC 可追加目标选择圈、多选只派发一次                             | 0x49F230 |
| ANcr    | 化学风暴                                     | CAbilityChemicalRage          |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| ANcs    | 火箭群                                       | CAbilityClusterRockets        |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F2C0 |
| ANdb    | 醉拳                                         | CAbilityDrunkenBrawler        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANdc    | 黑暗转换                                     | CAbilityDarkConversion        |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANde    | 粉碎                                         | CAbilityDemolish              |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANdh    | 醉酒云雾                                     | CAbilityDrunkenHaze           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x5AB390 |
| ANdo    | 魔鬼缠身                                     | CAbilityDoom                  |          0x00120004 | 单位目标｜优先敌方｜多选时只派发一次                                                                         | 0x5AB380 |
| ANdp    | 黑暗之门                                     | CAbilityDarkPortal            |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x49F2E0 |
| ANef    | 火土风暴                                     | CAbilityElementalFury         |          0x00100001 | 瞬发｜无目标｜多选时只派发一次                                                                               | 0x5AB3C0 |
| ANeg    | 工程升级                                     | CAbilityEngineeringUpgrade    |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANfb    | 霹雳闪电                                     | CAbilityFireBolt              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANfd    | 死亡之指                                     | CAbilityFingerOfDeath         |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANfl    | 叉状闪电                                     | CAbilityForkedLightning       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANfy    | 工厂                                         | CAbilityFactory               |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANgl    | 金币换木材（补译）                           | CAbilityNeutralG2L            |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| ANhs    | 医疗气雾                                     | CAbilityHealingSpray          |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F2C0 |
| ANht    | 恐怖嚎叫                                     | CAbilityHowlOfTerror          |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4D20 |
| ANia    | 燃灰                                         | CAbilityIncinerateArrow       |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| ANic    | 燃灰                                         | CAbilityIncinerate            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANin    | 地狱火                                       | CAbilityInferno               |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x607420 |
| ANlg    | 木材换金币（补译）                           | CAbilityNeutralL2G            |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| ANlm    | 召唤炎魔                                     | CAbilityLavaMonster           |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| ANmo    | 季风                                         | CAbilityMonsoon               |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5637C0 |
| ANmr    | 心灵腐烂                                     | CAbilityMindRot               |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANms    | 魔法护盾                                     | CAbilityManaShield            |          0x02000401 | 瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令                                                       | 0x6074A0 |
| ANpa    | 寄生虫                                       | CAbilityParasite              |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| ANpi    | 永久的献祭                                   | CAbilityPermImmolation        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANpr    | 保存权杖                                     | CAbilityPreservation          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANrc    | 混乱之雨                                     | CAbilityRainOfChaos           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F310 |
| ANrf    | 火焰雨                                       | CAbilityRainOfFire            |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F200 |
| ANrg    | 机器人地精                                   | CAbilityRoboGoblin            |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| ANsa    | 避难权杖                                     | CAbilitySanctuary             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANse    | 魔法护盾                                     | CAbilitySpellShieldAoe        |          0x01000002 | 点目标｜显示目标选择圈                                                                                       | 0x4E4D80 |
| ANsg    | 召唤熊                                       | CAbilitySummonGrizzly         |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| ANsi    | 沉默魔法                                     | CAbilitySilence               |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F320 |
| ANsl    | 灵魂保存                                     | CAbilitySoulPreservation      |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANso    | 灵魂燃烧                                     | CAbilitySoulBurn              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANsp    | 中立间谍（补译）                             | CAbilityNeutralSpies          |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| ANsq    | 召唤豪猪                                     | CAbilitySummonQuillbeast      |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| ANss    | 魔法护盾                                     | CAbilitySpellShield           |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x4E4D70 |
| ANst    | 惊吓                                         | CAbilityStampede              |          0x00100006 | 点目标｜单位目标｜多选时只派发一次                                                                           | 0x4E4DA0 |
| ANsu    | 潜水（补译）                                 | CAbilitySubmerge              |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| ANsw    | 召唤战鹰                                     | CAbilitySummonWarEagle        |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| ANsy    | 口袋工厂                                     | CAbilitySummonFactory         |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x5637D0 |
| ANth    | 尖刺外壳                                     | CAbilityThorns                |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| ANtm    | 点金术                                       | CAbilityTransmute             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| ANto    | 龙卷风                                       | CAbilityTornado               |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x563800 |
| ANvc    | 火山爆发                                     | CAbilityVolcano               |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB4B0 |
| ANwm    | 水奴                                         | CAbilityWateryMinion          |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| AOcl    | 闪电链                                       | CAbilityChainLightning        |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AOcr    | 致命一击                                     | CAbilityCriticalStrike        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AOeq    | 地震                                         | CAbilityEarthquake            |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB3A0 |
| AOfs    | 透视                                         | CAbilityFarSight              |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x3DC010 |
| AOhw    | 医疗波                                       | CAbilityHealingWave           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AOhx    | 妖术                                         | CAbilityHex                   |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AOmi    | 镜像                                         | CAbilityMirrorImage           |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x6074C0 |
| AOre    | 重生                                         | CAbilityReincarnation         |          0x00000040 | 被动｜无目标                                                                                                 | 0x4E4D00 |
| AOsf    | 野兽幽魂                                     | CAbilitySpiritWolf            |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4D90 |
| AOsh    | 震荡波                                       | CAbilityShockwave             |          0x00120006 | 点目标｜单位目标｜优先敌方｜多选时只派发一次                                                                 | 0x4E4CB0 |
| AOvd    | 巫毒                                         | CAbilityVoodoo                |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x563820 |
| AOwd    | 守卫（补译）                                 | CAbilityWard                  |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x563830 |
| AOwk    | 疾步风                                       | CAbilityWindWalk              |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x563850 |
| AOws    | 战争践踏                                     | CAbilityStomp                 |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x5637F0 |
| AOww    | 剑刃风暴                                     | CAbilityWhirlwind             |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x563840 |
| APas    | 被动技能（补译）                             | CAbilityPassive               |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| AUan    | 操纵死尸                                     | CAbilityAnimateDead           |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x49F1B0 |
| AUcb    | 腐尸甲虫                                     | CAbilityCarrionScarabs        |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AUcs    | 腐臭蜂群                                     | CAbilityCarrionSwarm          |          0x00120006 | 点目标｜单位目标｜优先敌方｜多选时只派发一次                                                                 | 0x4E4CB0 |
| AUdc    | 死亡缠绕                                     | CAbilityDeathCoil             |          0x00140004 | 单位目标｜优先友方｜多选时只派发一次                                                                         | 0x5AB330 |
| AUdd    | 死亡凋零                                     | CAbilityDeathAndDecay         |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB320 |
| AUdp    | 死亡契约                                     | CAbilityDeathPact             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AUdr    | 黑暗仪式                                     | CAbilityDarkRitual            |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AUds    | 黑暗召唤                                     | CAbilityDarkSummoning         |          0x01000002 | 点目标｜显示目标选择圈                                                                                       | 0x3DC000 |
| AUfa    | 霜冻护甲                                     | CAbilityFrostArmor            |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AUfn    | 霜冻新星                                     | CAbilityFrostNova             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AUfu    | 霜冻护甲                                     | CAbilityFrostArmorAuto        |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| AUim    | 穿刺                                         | CAbilityImpale                |          0x00100006 | 点目标｜单位目标｜多选时只派发一次                                                                           | 0x607410 |
| AUin    | 地狱火                                       | CAbilityDreadLordInferno      |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x607420 |
| AUls    | 蝗虫群                                       | CAbilityLocustSwarm           |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x607480 |
| AUsl    | 睡眠                                         | CAbilitySleep                 |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| AUts    | 尖刺外壳                                     | CAbilityThornyShield          |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aabs    | 吸收魔法                                     | CAbilityAbsorb                |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aadm    | 驱逐魔法                                     | CAbilityAutoDispelMagic       |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Aami    | 即时反魔法外壳（补译）                       | CAbilityAntiMagicShellInstant |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x6073E0 |
| Aamk    | 属性附加                                     | CAbilityAttributeModSkill     |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aams    | 反魔法外壳                                   | CAbilityAntiMagicShell        |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aasp    | 光环法术（补译）                             | CAbilityAuraSpell             |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| Aast    | 先祖幽灵                                     | CAbilityAncestralSpirit       |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x3DBFF0 |
| Aave    | 破坏者形态                                   | CAbilityAvengerForm           |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Abar    | 树皮术（补译）                               | CAbilityBarkskin              |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Abdt    | 地洞探测                                     | CAbilityBurrowDetector        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Ablo    | 嗜血术                                       | CAbilityBloodlust             |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Ablp    | 荒芜之地的置放                               | CAbilityBlightPlacement       |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x3DBFD0 |
| Abof    | 燃烧之油                                     | CAbilityBallsOfFire           |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Abou    | 弹射（补译）                                 | CAbilityBounce                |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| Abrf    | 变熊                                         | CAbilityBearForm              |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Absk    | 狂战士                                       | CAbilityBerserkerRage         |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x49F1E0 |
| Abtl    | 战斗位置                                     | CAbilityBattlestations        |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x49F1D0 |
| Abur    | 钻地                                         | CAbilityBurrow                |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Acan    | 吞食尸体                                     | CAbilityCannibalize           |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F210 |
| Achd    | 运输船保持原位                               | CAbilityCargoHoldDeath        |          0x00108004 | 单位目标｜允许树木目标｜多选时只派发一次                                                                     | 0x526DB0 |
| Aclf    | 乌云技能                                     | CAbilityCloudOfFog            |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x49F320 |
| Acmg    | 控制魔法                                     | CAbilityControlMagic          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Acoi    | 即时配对（补译）                             | CAbilityCoupleInstant         |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x49F2D0 |
| Acor    | 腐蚀喷吐                                     | CAbilityCorrosiveBreath       |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Acpf    | 灵肉形态                                     | CAbilityCorporealForm         |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Acri    | 残废                                         | CAbilityCripple               |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Acrs    | 诅咒                                         | CAbilityCurse                 |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Acyc    | 飓风                                         | CAbilityCyclone               |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Adch    | 消魔                                         | CAbilityDisenchant            |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x526D20 |
| Adec    | 卸载                                         | CAbilityDecouple              |          0x00200001 | 瞬发｜无目标｜抢占当前命令                                                                                   | 0x49F2F0 |
| Adef    | 防御                                         | CAbilityDefend                |          0x02000401 | 瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令                                                       | 0x5AB340 |
| Adet    | 探测（补译）                                 | CAbilityDetector              |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Adev    | 吞噬                                         | CAbilityDevour                |          0x04100006 | 点目标｜单位目标｜多选时只派发一次｜只需一个单位满足条件                                                     | 0x5637B0 |
| Adis    | 驱逐魔法                                     | CAbilityDispelMagic           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x526D20 |
| Adri    | 立刻卸载                                     | CAbilityCargoDropInstant      |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x49F220 |
| Adro    | 卸载                                         | CAbilityCargoDrop             |          0x04000002 | 点目标｜只需一个单位满足条件                                                                                 | 0x5637A0 |
| Adta    | 范围探测（补译）                             | CAbilityDetectAoe             |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x3DC010 |
| Adtn    | 爆炸                                         | CAbilityDetonate              |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x526D10 |
| Adts    | 魔法岗哨                                     | CAbilityMagicSentry           |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Advm    | 吞噬魔法                                     | CAbilityDevourMagic           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB350 |
| Aeat    | 吞食树木                                     | CAbilityEatTree               |          0x00108004 | 单位目标｜允许树木目标｜多选时只派发一次                                                                     | 0x5AB3B0 |
| Aens    | 诱捕                                         | CAbilityEnsnare               |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aesn    | 哨兵                                         | CAbilitySentinel              |          0x04108004 | 单位目标｜允许树木目标｜多选时只派发一次｜只需一个单位满足条件                                               | 0x4E4D40 |
| Aetf    | 虚无形态                                     | CAbilityEtherealForm          |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Aetl    | 虚无状态                                     | CAbilityEthereal              |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aexh    | 挖掘尸体                                     | CAbilityExhume                |          0x00000040 | 被动｜无目标                                                                                                 | 0x5AB3E0 |
| Aeye    | 岗哨守卫                                     | CAbilityEvilEye               |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x5AB3D0 |
| Afae    | 精灵之火                                     | CAbilityFaerieFire            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Afak    | 毁灭之球                                     | CAbilityFlamingAttack         |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Afbk    | 魔法回应                                     | CAbilityFeedback              |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Afla    | 照明弹                                       | CAbilityFlare                 |          0x04100002 | 点目标｜多选时只派发一次｜只需一个单位满足条件                                                               | 0x5AB420 |
| Aflk    | 高射炮火                                     | CAbilityFlakCannon            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Afra    | 霜之攻击                                     | CAbilityFrostAttack           |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Afrz    | 冰冻喷吐                                     | CAbilityFreezingBreath        |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Afsh    | 碎片攻击                                     | CAbilityFragShards            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Afzy    | 狂热                                         | CAbilityFrenzy                |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Agra    | 战棍                                         | CAbilityGrabTree              |          0x00108004 | 单位目标｜允许树木目标｜多选时只派发一次                                                                     | 0x5AB3B0 |
| Agyb    | 飞行机器炸弹                                 | CAbilityGyroBombs             |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Agyv    | 真实视域                                     | CAbilityGyroVision            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Ahea    | 医疗                                         | CAbilityHeal                  |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Ahid    | 影遁                                         | CAbilityHide                  |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x4E4CC0 |
| Ahwd    | 治疗守卫                                     | CAbilityHealingWard           |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x5AB450 |
| Aimp    | 穿刺剑刃                                     | CAbilityImpalingBolt          |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Ainf    | 心灵之火                                     | CAbilityInnerFire             |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Aivs    | 隐形术                                       | CAbilityInvisibility          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Alam    | 牺牲                                         | CAbilitySacrificialLamb       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aliq    | 液体炸弹                                     | CAbilityLiquidFire            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aloa    | 装载                                         | CAbilityCargoLoad             |          0x04100006 | 点目标｜单位目标｜多选时只派发一次｜只需一个单位满足条件                                                     | 0x5637B0 |
| Alsh    | 闪电护盾                                     | CAbilityLightningShield       |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Ambt    | 补充魔法和生命值                             | CAbilityManaBattery           |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Amdf    | 魔法防御                                     | CAbilityMagicDefense          |          0x02000401 | 瞬发｜无目标｜忽略子组限制｜临时命令，执行后恢复原命令                                                       | 0x5AB340 |
| Amec    | 机械类的小玩艺                               | CAbilityMechanicalCritter     |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4DC0 |
| Amed    | 卸载尸体                                     | CAbilityMeatDrop              |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x49F220 |
| Amel    | 得到尸体                                     | CAbilityMeatLoad              |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Amfl    | 魔力之焰                                     | CAbilityManaFlare             |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x607490 |
| Amgl    | 月刃                                         | CAbilityMoonGlaive            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Amim    | 魔法免疫                                     | CAbilityMagicImmunity         |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Amls    | 空中锁镣                                     | CAbilityMagicLeash            |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Amor    | 变形（补译）                                 | CAbilityMorph                 |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Amou    | 骑乘（补译）                                 | CAbilityMount                 |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Andt    | 显示                                         | CAbilityNeutralDetectAoe      |          0x00100002 | 点目标｜多选时只派发一次                                                                                     | 0x3DC080 |
| Anei    | 中立交互（补译）                             | CAbilityNeutralInteract       |          0x08000004 | 单位目标｜最多一个单位执行                                                                                   | 0x3DC090 |
| Anhe    | 医疗                                         | CAbilityNeutralHeal           |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Aphx    | 火凤凰变形(和凤凰蛋有关的)                   | CAbilityPhoenix               |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Apig    | 永久的献祭                                   | CAbilityPandaImmolation       |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aply    | 变形术                                       | CAbilityPolymorph             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Apo2    | 毒刺                                         | CAbilityPoisonDamage          |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Apoi    | 毒刺                                         | CAbilityPoisonAttack          |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Apos    | 占据                                         | CAbilityPossession            |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aprg    | 净化                                         | CAbilityPurge                 |          0x00108004 | 单位目标｜允许树木目标｜多选时只派发一次                                                                     | 0x526DB0 |
| Aps2    | 占据                                         | CAbilityPossessionTwo         |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Apsh    | 变相移动                                     | CAbilityPhaseShift            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Apts    | 疾病云雾                                     | CAbilityPlagueToss            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Apxf    | 凤凰火焰                                     | CAbilityPhoenixFire           |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Arai    | 复活死尸                                     | CAbilityRaiseDead             |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Arav    | 风暴之鸦                                     | CAbilityRavenForm             |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Arej    | 生命恢复                                     | CAbilityRejuvination          |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aren    | 更新                                         | CAbilityRenew                 |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Arep    | 修理                                         | CAbilityRepair                |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Aret    | 再训练之书                                   | CAbilityRetrain               |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| Arng    | 复仇                                         | CAbilityRevenge               |          0x02000001 | 瞬发｜无目标｜临时命令，执行后恢复原命令                                                                     | 0x4E4D10 |
| Aroa    | 咆哮                                         | CAbilityRoar                  |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x4E4D20 |
| Aroc    | 弹幕攻击                                     | CAbilityBarrage               |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aroo    | 扎根（补译）                                 | CAbilityRoot                  |          0x08000008 | 建造｜最多一个单位执行                                                                                       | 0x3DC0B0 |
| Arpb    | 补充魔法和生命值                             | CAbilityReplenish             |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Arpl    | 枯萎精髓                                     | CAbilityReplenishLife         |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Arpm    | 灵魂触摸                                     | CAbilityReplenishMana         |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Arsk    | 抗性皮肤                                     | CAbilityResistantSkin         |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Arst    | 恢复                                         | CAbilityRestoration           |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Asal    | 掠夺                                         | CAbilitySalvage               |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Asds    | 卡布恩                                       | CAbilitySelfDestruct          |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Ashm    | 影遁                                         | CAbilityShadowMeld            |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x4E4D50 |
| Ashs    | 影子权杖                                     | CAbilityShadowSight           |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aslo    | 减速                                         | CAbilitySlow                  |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Aspb    | 魔法书                                       | CAbilitySpellBook             |          0x00000020 | 子菜单                                                                                                       | 0x4E4D60 |
| Aspl    | 灵魂锁链                                     | CAbilitySpiritLink            |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aspo    | 慢性毒药                                     | CAbilitySlowPoison            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Asps    | 魔法盗取                                     | CAbilitySpellSteal            |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Assk    | 硬化皮肤                                     | CAbilityStoneSkin             |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Asta    | 静止陷阱                                     | CAbilityStasisTrap            |          0x01100002 | 点目标｜多选时只派发一次｜显示目标选择圈                                                                     | 0x4E4DB0 |
| Astd    | 卸载苦工                                     | CAbilityStandDown             |          0x04000001 | 瞬发｜无目标｜只需一个单位满足条件                                                                           | 0x49F220 |
| Aste    | 盗取                                         | CAbilitySteal                 |          0x00120004 | 单位目标｜优先敌方｜多选时只派发一次                                                                         | 0x5AB4A0 |
| Asth    | 风暴战锤                                     | CAbilityStormHammers          |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Astn    | 石像形态                                     | CAbilityStoneForm             |          0x00200401 | 瞬发｜无目标｜忽略子组限制｜抢占当前命令                                                                     | 0x49F300 |
| Atau    | 嘲讽                                         | CAbilityTaunt                 |          0x00300001 | 瞬发｜无目标｜多选时只派发一次｜抢占当前命令                                                                 | 0x5637E0 |
| Atdp    | 放下驾驶员                                   | CAbilityTankDropPilot         |          0x00000001 | 瞬发｜无目标                                                                                                 | 0x3DBFE0 |
| Atlp    | 装载驾驶员                                   | CAbilityTankLoadPilot         |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Atpi    | 坦克驾驶员（补译）                           | CAbilityTankPilot             |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Atru    | 真实视域                                     | CAbilityTrueSight             |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Auco    | 不稳定化合物                                 | CAbilityUnstableConcoction    |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Auhf    | 邪恶狂热                                     | CAbilityUnholyFrenzy          |          0x00140004 | 单位目标｜优先友方｜多选时只派发一次                                                                         | 0x563810 |
| Auns    | 反召唤建筑                                   | CAbilityUnsummon              |          0x00100004 | 单位目标｜多选时只派发一次                                                                                   | 0x3DC0C0 |
| Aven    | 浸毒武器                                     | CAbilityVenomSpear            |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Avng    | 复仇之魂                                     | CAbilityVengeance             |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |
| Awar    | 粉碎                                         | CAbilityWarStomp              |          0x00000040 | 被动｜无目标                                                                                                 | 0x3DC0A0 |
| Aweb    | 蛛网                                         | CAbilityWeb                   |          0x02006C01 | 瞬发｜无目标｜忽略子组限制｜具备自动施法命令｜支持右键开关｜强制播放命令音效｜临时命令，执行后恢复原命令     | 0x3DC070 |

## 核实方法

1. 在 1.27 `Game.dll` 中枚举返回四字符技能类型 ID 的 `Identity` 函数。
2. 通过 `Identity` 在虚表 `+0x1C` 的引用反推对应技能虚表。
3. 解析 MSVC RTTI 基类数组，只保留继承链中包含 `CAbilityButton` 的类。
4. 读取每个有效虚表的 `+0x30C` 槽，并核对该函数的机器码或反编译逻辑。
5. 固定返回函数直接导出常量；`ANcl`、`AIrg`、`AHds` 按 1.27 实际分支单列。
6. 最终数量复核：完整清单 331 行，其中固定 328 行、动态 3 行。

## 使用时要注意

- 查原生模板时直接按 rawcode 找本表。
- 自定义技能应按它继承的原生模板判断，不能按自定义 rawcode 在 `Game.dll` 中找独立类。
- 对 `ANcl`、`AIrg`、`AHds`，必须从具体技能实例取值，不能缓存成模板级固定常量。
- `ButtonType` 决定命令的派发与恢复等行为；只想改变 UI 时，不应随意复用带 `TRANSIENT`、`PREEMPT`、`UNIQUE` 等标志的值。
