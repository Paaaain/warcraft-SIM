# 魔兽争霸 III（Warcraft III）UI 界面 FDF 完全学习指南

> **FDF** = **F**rame **D**efinition **F**ile（框架定义文件）
>
> - 适用版本：Warcraft III **1.31 及以后**（含 Reforged 1.32+）。FDF 文件本身自 RoC 起就存在，从 1.31 起地图才可以通过 Frame API（`Blz*Frame*` 原生函数）加载并创建自定义 FDF。
> - 资料依据：暴雪原版 FDF（`UI\FrameDef\...`）、`UI\war3skins.txt`、Tasyen 的 FDF 文档（tasyen.github.io/FDF）与 Hive Workshop 教程、社区实测经验。

---

## 标注说明

本文使用以下符号对知识点进行**标注**，方便你判断学习优先级：

| 标注 | 含义                                                      |
| ---- | --------------------------------------------------------- |
| 🟢   | **常用 / 必学**：做自定义 UI 几乎一定会用到               |
| 🔵   | **进阶**：理解后能实现更复杂的效果                        |
| 🟡   | **少用**：知道即可，需要时再查                            |
| ⚪   | **作用不明 / 社区尚未完全研究**：原版出现过，但效果不确定 |
| ⚠️   | **坑 / 注意事项**：容易出错、崩溃，或与直觉不符           |
| 💡   | **技巧 / 经验**                                           |
| 📌   | **原版出处**：可以去暴雪原版 FDF 中对照学习               |

> 代码块里的 `//` 注释都是本文添加的讲解标注。FDF 本身支持 `//` 和 `/* */` 注释，所以示例可以直接保存使用。

---

## 目录

- [1. FDF 是什么](#1-fdf-是什么)
- [2. 推荐学习路线](#2-推荐学习路线)
- [3. 文件体系与加载流程（TOC → FDF → 创建）](#3-文件体系与加载流程toc--fdf--创建)
- [4. 词法与语法基础](#4-词法与语法基础)
- [5. 顶层动作](#5-顶层动作)
- [6. Frame 定义与继承（INHERITS / WITHCHILDREN）](#6-frame-定义与继承inherits--withchildren)
- [7. 两大家族：Frame 与 SimpleFrame](#7-两大家族frame-与-simpleframe)
- [8. 坐标系统与定位](#8-坐标系统与定位)
- [9. 父子关系](#9-父子关系)
- [10. 层级：FrameLevel、Layer、LayerStyle](#10-层级framelevellayerlayerstyle)
- [11. 通用字段](#11-通用字段)
- [12. 帧类型（FrameType）详解](#12-帧类型frametype详解)
- [13. 枚举值速查](#13-枚举值速查)
- [14. FDF 关键字总表（A–Z）](#14-fdf-关键字总表az)
- [15. DecorateFileNames、皮肤键与字体](#15-decoratefilenames皮肤键与字体)
- [16. StringList 与本地化字符串](#16-stringlist-与本地化字符串)
- [17. 脚本交互（JASS / Lua 原生函数）](#17-脚本交互jass--lua-原生函数)
- [18. 原版 UI 结构与内置 Frame 名称](#18-原版-ui-结构与内置-frame-名称)
- [19. 原版常用模板速查](#19-原版常用模板速查)
- [20. 完整实战示例](#20-完整实战示例)
- [21. 常见问题与坑（FAQ）](#21-常见问题与坑faq)
- [22. 附录：给 FDF 解析器作者的语法规范](#22-附录给-fdf-解析器作者的语法规范)
- [23. 参考资料](#23-参考资料)

---

## 1. FDF 是什么

FDF 是魔兽争霸 III 用来**以声明方式描述 UI** 的纯文本文件。一个 FDF 文件可以描述：

- 有哪些 **Frame（框架 / 控件）**，每个 Frame 是什么**类型**（按钮、文本、背景图、滑块……）
- Frame 的**大小、位置、贴图、字体、颜色**
- Frame 之间的**父子关系**与**继承（模板复用）**
- **StringList**：本地化字符串表

用 Web 前端类比：

| Web 前端                 | 魔兽 UI                                                      |
| ------------------------ | ------------------------------------------------------------ |
| HTML（结构）             | FDF 中 Frame 的嵌套层级                                      |
| CSS（样式）              | FDF 中的字段（`Width`、`FontColor`、`BackdropBackground`……） |
| CSS class 复用           | `INHERITS` 继承模板                                          |
| JavaScript（逻辑、事件） | JASS / Lua 中的 `Blz*Frame*` 原生函数                        |

> 💡 FDF 是《魔兽世界》FrameXML 的“前身”，`SetPoint`、`Layer "ARTWORK"`、`Texture` / `String`（对应 WoW 的 FontString）等概念一脉相承。有 WoW 插件经验的人会上手很快。

📌 原版 FDF 位置（用 CascView 等工具打开游戏资源即可看到）：

| 路径                               | 内容                                                                                                                 |
| ---------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `UI\FrameDef\FrameDef.toc`         | 原版 FDF 加载清单                                                                                                    |
| `UI\FrameDef\UI\*.fdf`             | 游戏内 UI：控制台 `ConsoleUI`、资源栏 `ResourceBar`、顶部按钮 `UpperButtonBar`、Esc 菜单、任务对话框、计时器对话框…… |
| `UI\FrameDef\Glue\*.fdf`           | 游戏外（Glue）界面：主菜单、战网、选项、通用模板 `StandardTemplates.fdf`                                             |
| `UI\FrameDef\GlobalStrings.fdf` 等 | 只包含 `StringList` 的本地化字符串文件                                                                               |
| `UI\war3skins.txt`                 | 皮肤键 → 实际文件路径的映射表（配合 `DecorateFileNames` 使用）                                                       |

---

## 2. 推荐学习路线

| 阶段       | 学什么                                                   | 对应章节      |
| ---------- | -------------------------------------------------------- | ------------- |
| ① 入门     | TOC → FDF → 脚本创建的完整流程                           | §3            |
| ② 语法     | 注释、字符串、逗号规则、Frame 定义、继承                 | §4 §5 §6      |
| ③ 布局     | 坐标系、`SetPoint`、`SetAllPoints`、`Anchor`、尺寸       | §8            |
| ④ 常用控件 | `BACKDROP`、`TEXT`、`GLUETEXTBUTTON`、`SIMPLEFRAME`      | §12           |
| ⑤ 交互     | 事件注册、获取/设置值、显示隐藏                          | §17           |
| ⑥ 进阶     | 两大家族差异、层级、CreateContext、模板复用、SimpleFrame | §7 §9 §10 §12 |
| ⑦ 实战     | 写一个完整面板                                           | §20           |

> 💡 最有效的学习方式：**对照原版 FDF**。本文多处标注了 📌 原版出处，建议边看边打开原文件对照。

---

## 3. 文件体系与加载流程（TOC → FDF → 创建）

### 3.1 整体流程

```text
┌────────────┐ BlzLoadTOCFile ┌────────────┐  解析   ┌──────────────────┐ BlzCreateFrame ┌──────────────┐
│ MyUI.toc   │ ─────────────▶ │ MyUI.fdf   │ ──────▶ │ Frame 模板（定义）│ ─────────────▶ │ 屏幕上的实例 │
│ (清单)     │                │ (定义)     │         │ 存在内存中        │  (脚本创建)    │ (可见、可交互)│
└────────────┘                └────────────┘         └──────────────────┘                └──────────────┘
```

> ⚠️ **加载 FDF 只是“注册模板”，不会显示任何东西**。必须在脚本中调用 `BlzCreateFrame` / `BlzCreateSimpleFrame` / `BlzCreateFrameByType` 才会真正创建出来。

### 3.2 地图中的文件组织

```text
你的地图.w3x
 ├─ war3mapImported\MyUI.toc     ← 清单：列出要加载的 fdf
 ├─ war3mapImported\MyUI.fdf     ← Frame 定义
 └─ war3map.lua / war3map.j      ← 脚本：BlzLoadTOCFile + BlzCreateFrame + 事件
```

在地图编辑器的“导入管理器”里导入 `.toc` 和 `.fdf`，路径可以用默认的 `war3mapImported\xxx`，也可以自定义（如 `UI\MyUI.fdf`），**TOC 中写的路径必须与导入路径一致**。

### 3.3 TOC 文件格式 🟢

TOC（Table Of Contents）就是一个**纯文本清单**，每行一个 FDF 路径（不区分大小写）：

```text
war3mapImported\MyUI.fdf
war3mapImported\MyTooltips.fdf


```

> ⚠️ **TOC 文件必须以 1～2 个空行结尾**，否则最后一行 FDF 不会被读取。这是最常见的“FDF 不生效”原因之一。

### 3.4 脚本加载与创建 🟢

```lua
-- Lua 示例（JASS 写法相同，只是语法不同）
-- 注意：Lua/JASS 字符串中的反斜杠要写成 "\\"，FDF 中只写一个 "\"
if not BlzLoadTOCFile("war3mapImported\\MyUI.toc") then
    print("TOC 没找到，检查导入路径！")
end

local gameUI = BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0)  -- 普通 Frame 的根
local panel  = BlzCreateFrame("MyPanel", gameUI, 0, 0)     -- 用 FDF 中定义的 "MyPanel" 模板创建实例
```

> ⚠️ `BlzLoadTOCFile` 的返回值只代表 **TOC 文件是否找到**，不代表 FDF 内容是否正确。FDF 写错时**游戏不会报任何错**，只会表现为 Frame 不显示、字段不生效。
>
> ⚠️ **存档不保存 Frame**。读档后需要重新 `BlzLoadTOCFile` 并重建所有自定义 Frame（可用 `TriggerRegisterGameEvent(t, EVENT_GAME_LOADED)` 监听读档）。
>
> 💡 游戏启动时已加载原版 `UI\FrameDef\FrameDef.toc`（其中 `UI\FrameDef\UI\*.fdf` 又会通过 `IncludeFile` 间接载入 `EscMenuTemplates.fdf` 等模板），所以很多原版 MainFrame 可以**不加载任何 TOC 直接创建**，例如 `"ScriptDialogButton"`、`"EscMenuEditBoxTemplate"`、`"QuestButtonBaseTemplate"`（具体以游戏版本为准）。

---

## 4. 词法与语法基础

### 4.1 一个标注了全部语法元素的例子

```fdf
// ① 行注释
/* ② 块注释
   可以跨越多行 */

IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",   // ③ 顶层动作，以逗号结束；路径只写单个反斜杠

StringList {                                          // ④ 开块动作：不写逗号，后接 { }
    MY_TITLE "我的标题",                               //    键  值,  ——每条以逗号结束
}

Frame "BACKDROP" "MyBox" {                            // ⑤ Frame "类型" "名字" { ... }
    Width 0.2, Height 0.1,                            // ⑥ 一行可以写多个动作
    SetPoint CENTER, "ConsoleUI", CENTER, 0.0, 0.0,   // ⑦ 逗号分隔的参数；CENTER 是裸标识符（不加引号）
    BackdropBackground "UI\Widgets\EscMenu\Human\editbox-background.blp",
    BackdropBackgroundInsets 0.005 0.005 0.005 0.005, // ⑧ 空格分隔的参数，末尾仍以逗号结束
    BackdropBlendAll,                                 // ⑨ 无参数的“开关”动作
}                                                     // ⑩ 块结束不需要逗号
```

### 4.2 语法规则清单

| #   | 规则                           | 说明                                                                                                 |
| --- | ------------------------------ | ---------------------------------------------------------------------------------------------------- |
| 1   | **动作（Action）+ 参数**       | FDF 内容本质上是一串“FDF 动作”，例如 `Width 0.1,`。社区统计约有 105 种动作                           |
| 2   | **非开块动作以 `,` 结束**      | `Width 0.1,` `SetAllPoints,`                                                                         |
| 3   | **开块动作用 `{ }`**           | 只有 `Frame`、`Texture`、`String`、`Layer`、`StringList`、`Backdrop` 开块                            |
| 4   | **顶层位置限制**               | `IncludeFile`、`StringList` 只能写在顶层；`Layer` 只能写在 SimpleFrame 内；其余动作必须写在块中      |
| 5   | **字符串用双引号**             | ⚠️ **不支持 `\` 转义**；路径直接写单个反斜杠 `"UI\Widgets\..."`                                      |
| 6   | **数字**                       | 浮点数 `0.01`、`-0.002`，可带 `f` 后缀（📌 `ScriptDialog.fdf` 中 `Width 0.288f,`）；整数 `-2`、`100` |
| 7   | **FrameType 必须大写并加引号** | `Frame "BACKDROP" ...`                                                                               |
| 8   | **裸标识符（不加引号）**       | 定位点 `TOPLEFT`…、对齐 `JUSTIFYLEFT`…、`ADDEND`、`INHERITS`、`WITHCHILDREN`、`NAMED`                |
| 9   | **颜色**                       | 0～1 浮点 RGBA，用空格分隔，alpha 通常可省略（默认 1.0）：`FontColor 1.0 0.8 0.0 1.0,`               |
| 10  | **单位**                       | 所有尺寸/坐标使用“屏幕单位”：屏幕高 0.6，4:3 区域宽 0.8（见 §8）                                     |

### 4.3 参数分隔风格 🔵

不同动作的参数分隔方式不同，**要按照原版写法来**：

| 风格                 | 代表动作                                                                                                                                | 示例                                      |
| -------------------- | --------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------- |
| 逗号分隔             | `SetPoint` `Anchor` `FrameFont` `Font` `TexCoord` `MenuItem` `ListBoxItem`                                                              | `SetPoint TOP, "A", BOTTOM, 0, -0.01,`    |
| 空格分隔             | 颜色类、`FontShadowOffset` `BackdropBackgroundInsets` `ButtonPushedTextOffset` `FontJustificationOffset` `EditTextOffset` `SpriteScale` | `FontShadowOffset 0.001 -0.001,`          |
| 空格分隔的两个字符串 | `NormalText` `DisabledText` `HighlightText`                                                                                             | `NormalText "TextTemplate" "KEY_QUESTS",` |
| 单个参数             | `Width` `Height` `Text` `File` `ControlStyle` …                                                                                         | `Text "Hello",`                           |
| 无参数（开关）       | `SetAllPoints` `DecorateFileNames` `BackdropTileBackground` `BackdropBlendAll` `UseActiveContext`                                       | `BackdropBlendAll,`                       |

> ⚠️ **游戏的 FDF 解析器非常宽松，但没有任何报错**。📌 原版 `SimpleInfoPanel.fdf` 里甚至有一行游离的模型路径、少逗号的语句，游戏照样能用。但对你自己的文件来说，一处笔误可能导致：字段不生效、Frame 不显示、甚至**后半个文件全部失效**。务必仔细检查。

---

## 5. 顶层动作

FDF 文件最外层只能出现以下内容：

| 动作                          | 是否开块 | 可出现位置                                 | 作用                                             | 标注 |
| ----------------------------- | -------- | ------------------------------------------ | ------------------------------------------------ | ---- |
| `IncludeFile "路径",`         | 否       | 仅顶层                                     | 引入另一个 FDF，使其中的 Frame 可以被 `INHERITS` | 🟢   |
| `StringList { ... }`          | 是       | 仅顶层                                     | 定义本地化字符串                                 | 🔵   |
| `Frame "TYPE" "Name" { ... }` | 是       | 顶层 / 块内                                | 定义 Frame（顶层的叫 **MainFrame**）             | 🟢   |
| `Texture "Name" { ... }`      | 是       | 顶层（模板）/ SimpleFrame 内               | SimpleFrame 的图片子元素                         | 🟢   |
| `String "Name" { ... }`       | 是       | 顶层（模板）/ SimpleFrame 内               | SimpleFrame 的文字子元素                         | 🟢   |
| `Backdrop "Name" { ... }`     | 是       | 顶层（配合 `UseBackdrop`）/ SimpleFrame 内 | SimpleFrame 的带边框背景                         | 🔵   |
| `Layer "ARTWORK" { ... }`     | 是       | **仅 SimpleFrame 内**                      | 组织 Texture/String 的绘制层                     | 🔵   |

### 5.1 IncludeFile 🟢

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",   // 引入 Esc 菜单模板（按钮、文本、滑块、勾选框……）
IncludeFile "UI\FrameDef\Glue\StandardTemplates.fdf", // 引入通用 Glue 模板
```

- 作用：**只有 include 之后，才能在 FDF 中 `INHERITS` 那个文件里的 Frame**。
- **递归**：被引入的文件若自身也 `IncludeFile` 了别的文件，会一起被引入。
- 可以写多行。Tasyen 建议按字母顺序排列（原因不明）。
- 💡 这只影响 **FDF 内部的继承**。在脚本里，只要某个 MainFrame 已被任意 TOC 加载，`BlzCreateFrame` / `BlzCreateFrameByType` 就能使用它。

---

## 6. Frame 定义与继承（INHERITS / WITHCHILDREN）

### 6.1 三种写法 🟢

```fdf
// 写法 1：普通定义
Frame "FRAMETYPE" "FrameName" {
}

// 写法 2：继承——复制 Base 的“字段（FDF 动作）”，不复制子 Frame
Frame "FRAMETYPE" "FrameName" INHERITS "BaseFrameName" {
}

// 写法 3：继承且带子 Frame——同时复制 Base 的所有子 Frame
Frame "FRAMETYPE" "FrameName" INHERITS WITHCHILDREN "BaseFrameName" {
}
```

### 6.2 MainFrame 与 ChildFrame

|                 | MainFrame（顶层 Frame）          | ChildFrame（块内 Frame）                |
| --------------- | -------------------------------- | --------------------------------------- |
| 位置            | 文件最外层                       | 写在另一个 Frame 的 `{ }` 内            |
| 能否被脚本创建  | ✅ `BlzCreateFrame("名字", ...)` | ❌ 随父级一起被创建                     |
| 能否被 INHERITS | ✅                               | ❌                                      |
| 名字要求        | ⚠️ **同一文件中必须唯一**        | 可以与兄弟、父级重名，甚至可以为空 `""` |

> ⚠️ 如果同一个 FDF 中出现了**同名 MainFrame**，解析器会**跳过该文件剩余的全部内容**。
>
> ⚠️ 名字可以为空 `""`，但**不能省略**：`Frame "TEXT" "" { }` 合法，`Frame "TEXT" { }` 不合法。（`Texture` / `String` 例外，它们可以不写名字。）

### 6.3 继承的语义

1. 先复制 Base 的全部 FDF 动作（字段）；
2. 再执行自己块内写的动作——**后写的覆盖先写的**（所以可以“继承后改尺寸”）；
3. `WITHCHILDREN` 时，Base 中的子 Frame 也会被复制。

```fdf
// 📌 原版 ScriptDialog.fdf（加注释）
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",

// 继承 Esc 菜单的按钮模板。必须 WITHCHILDREN，因为按钮的背景/高亮都是模板的子 Frame
Frame "GLUETEXTBUTTON" "ScriptDialogButton" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
    UseActiveContext,                                  // 内部引用按相同 CreateContext 查找（见 §8.7）
    ButtonText "ScriptDialogButtonText",               // 指定哪个子 Frame 用来显示按钮文字
    Frame "TEXT" "ScriptDialogButtonText" INHERITS "EscMenuButtonTextTemplate" {
        Text "",                                       // 继承文字样式，只覆盖初始文本
    }
}
```

> ⚠️ **最常见的错误之一**：继承按钮/勾选框/编辑框等模板时**忘写 `WITHCHILDREN`**。这些控件的背景、高亮全部是子 Frame，不带 `WITHCHILDREN` 的结果就是控件“隐形”（能点但看不见）。
>
> 💡 判断要不要 `WITHCHILDREN`：看 Base 里有没有 `Frame ... { }` 子块。`TEXT`、`BACKDROP`、`HIGHLIGHT` 模板通常没有子块，用 `INHERITS` 即可；`BUTTON`/`GLUETEXTBUTTON`/`CHECKBOX`/`EDITBOX`/`SLIDER`/`POPUPMENU` 等通常需要 `WITHCHILDREN`。

### 6.4 继承范围

- **FDF 内**：被继承的 Frame 必须在**同一文件**或**已 `IncludeFile` 的文件**中。
- **脚本中**：`BlzCreateFrameByType(type, name, parent, inherits, ctx)` 的 `inherits` 参数可以是任意已加载的 MainFrame。
- `Texture`、`String`、`Backdrop` 同样支持 `INHERITS`：

```fdf
Texture "MyIconTemplate" {                           // 顶层 Texture 模板
    Width 0.016, Height 0.016,
}
Frame "SIMPLEFRAME" "MyBar" {
    Texture INHERITS "MyIconTemplate" {              // 匿名 Texture 继承模板（📌 ResourceBar.fdf 写法）
        File "UI\Feedback\Resources\ResourceGold.blp",
        Anchor LEFT, 0.0, 0.0,
    }
}
```

---

## 7. 两大家族：Frame 与 SimpleFrame

所有 FrameType 分为两大家族。**这是理解 WC3 UI 最重要的概念之一**，两者在规则、能力和用法上差异很大。

| 对比项     | **Frame 家族**（普通 Frame）                                              | **SimpleFrame 家族**                                                                                |
| ---------- | ------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| 类型       | `FRAME` `BACKDROP` `TEXT` `BUTTON` `GLUETEXTBUTTON` `EDITBOX` `SLIDER` …… | `SIMPLEFRAME` `SIMPLEBUTTON` `SIMPLESTATUSBAR` `SIMPLECHECKBOX`，以及特殊子元素 `Texture`、`String` |
| 根祖先     | `ORIGIN_FRAME_GAME_UI`                                                    | `"ConsoleUI"`                                                                                       |
| 脚本创建   | `BlzCreateFrame`                                                          | `BlzCreateSimpleFrame`                                                                              |
| 显示图片   | 子 Frame `BACKDROP`                                                       | 子元素 `Texture`                                                                                    |
| 显示文字   | 子 Frame `TEXT`                                                           | 子元素 `String`                                                                                     |
| 渲染层次   | **整体在 SimpleFrame 之上**                                               | 整体在普通 Frame 之下                                                                               |
| 屏幕范围   | ⚠️ 默认不能超出 4:3 区域                                                  | 不受 4:3 限制                                                                                       |
| FrameLevel | 只与**兄弟**比较                                                          | **全局**比较                                                                                        |
| 事件       | 丰富（点击、悬停、滚轮、值变化……）                                        | 基本只有 `SIMPLEBUTTON` 的点击                                                                      |
| 原版用途   | 菜单、对话框、Esc 菜单、战网界面                                          | 底部控制台：资源栏、命令卡、单位信息面板                                                            |
| 性能       | 较重                                                                      | 较轻                                                                                                |

> ⚠️ **两大家族不能互为父子**。强行指定时，游戏会把它挂到别的父级上，表现与预期不符。
>
> 💡 选择建议：要交互、要输入、要弹窗 → **Frame 家族**；做血条、资源显示、大量简单图标、需要显示在宽屏两侧 → **SimpleFrame 家族**。

---

## 8. 坐标系统与定位

### 8.1 屏幕坐标系 🟢

魔兽最初是 4:3 游戏，UI 坐标是为 4:3 区域设计的，**与分辨率无关**：

```text
(0.0, 0.6) ┌─────────────────────────────────┐ (0.8, 0.6)
           │                                 │
           │                                 │
           │           (0.4, 0.3)            │      x 向右为正
           │              屏幕中心            │      y 向上为正
           │                                 │
           │                                 │
(0.0, 0.0) └─────────────────────────────────┘ (0.8, 0.0)
           ↑ 左下角（小地图附近）
```

- 尺寸（`Width`/`Height`）与坐标使用同一单位。
- **宽屏**：高度始终是 0.6，4:3 区域居中，两侧多出的区域 x 坐标为负数或大于 0.8：

  ```text
  总宽度 = 0.6 × 屏幕宽 / 屏幕高
  单侧额外宽度 = (总宽度 − 0.8) / 2
  16:9 时：总宽度 ≈ 1.0667，x 范围约为 −0.1333 ～ 0.9333
  ```

- 像素换算：`单位 = 像素 / 屏幕像素高 × 0.6`（例如 1080p 下 1 单位 ≈ 1800 像素，0.01 ≈ 18 像素）。

### 8.2 九个定位点（FramePoint） 🟢

```text
TOPLEFT ─────────── TOP ─────────── TOPRIGHT
   │                                    │
   │                                    │
 LEFT ───────────── CENTER ─────────── RIGHT
   │                                    │
   │                                    │
BOTTOMLEFT ──────── BOTTOM ──────── BOTTOMRIGHT
```

FDF 中直接写 `TOPLEFT` 等；脚本中对应 `FRAMEPOINT_TOPLEFT` 等。

### 8.3 SetPoint 🟢

```fdf
SetPoint 自己的点, "目标Frame名", 目标的点, x偏移, y偏移,
```

等价于脚本：`BlzFrameSetPoint(自己, 自己的点, BlzGetFrameByName("目标Frame名", 0), 目标的点, x, y)`

```fdf
// 让自己的 TOP 对齐 "TitleText" 的 BOTTOM，再向下 0.01
SetPoint TOP, "TitleText", BOTTOM, 0.0, -0.01,

// 相对整个屏幕定位：常用 "ConsoleUI" 作为参照物
SetPoint CENTER, "ConsoleUI", CENTER, 0.0, 0.0,
```

> ⚠️ **目标 Frame 必须在当前 Frame 之前已经被创建**：可以是父级、外部已存在的 Frame，或者写在当前 Frame **上方**的兄弟 Frame。
>
> ⚠️ 只设置一个点时，Frame 从该点向“允许的方向”展开：含 `LEFT` 的点只能向右长，含 `TOP` 的点只能向下长，依此类推。

**多个 SetPoint = 拉伸**：同时设置相对的两个点，尺寸会由两点距离决定：

```fdf
// 📌 原版 TimerDialog.fdf：标题的左右两端分别对齐，宽度自动计算
Frame "TEXT" "TimerDialogTitle" INHERITS "EscMenuLabelTextTemplate" {
    UseActiveContext,
    SetPoint RIGHT, "TimerDialogValue",    RIGHT, -0.01, 0.0,  // 右端
    SetPoint LEFT,  "TimerDialogBackdrop", LEFT,   0.01, 0.0,  // 左端
    FontJustificationH JUSTIFYLEFT,
    Text "DEFAULTTIMERDIALOGTEXT",
}
```

### 8.4 SetAllPoints 🟢

```fdf
SetAllPoints,   // 与父 Frame 完全重合（位置+尺寸），等价于 BlzFrameSetAllPoints(self, parent)
```

常用于背景、高亮等“铺满父级”的子 Frame。

### 8.5 Anchor（仅 Texture / String） 🟢

```fdf
Anchor TOPLEFT, 0.004, -0.001,   // 自己的 TOPLEFT 对齐 父级的 TOPLEFT，再偏移 (x, y)
```

等价于 `BlzFrameSetPoint(self, 点, parent, 同一个点, x, y)`。⚠️ 一个 Texture/String **只能有一个 Anchor**；需要更多点时改用 `SetPoint`。

### 8.6 4:3 限制 ⚠️

- **Frame 家族**在默认父级（`GAME_UI`）下**不能超出 4:3 区域**，超出部分会变形：`TEXT` 被截字，`BACKDROP` 被压缩……
- **SimpleFrame 家族没有此限制**。
- 解除办法：把 Frame 创建为以下 Frame 的子孙：
  - `BlzGetFrameByName("ConsoleUIBackdrop", 0)`（Reforged）——代价：会被放到 SimpleFrame **下方**；
  - `BlzGetFrameByName("Leaderboard", 0)` / `("Multiboard", 0)`——在 SimpleFrame 上方，但要先用排行榜/多面板 API 创建它们。

### 8.7 CreateContext 与 UseActiveContext 🔵

**CreateContext（创建上下文）** 是一个整数，用来区分**同一模板的多个实例**：

```lua
BlzCreateFrame(name, owner, priority, createContext)
BlzGetFrameByName(name, createContext)
```

- 创建时，该 Frame **及其所有 FDF 子 Frame** 都会以 `(名字, createContext)` 注册；
- 之后可以用 `BlzGetFrameByName("子Frame名", ctx)` 精确取到第 ctx 个实例的子 Frame。

**`UseActiveContext`** 让 `SetPoint`（以及 `ToolTip`）查找目标时使用**当前实例的 createContext**，而不是固定的 0：

```fdf
Frame "BACKDROP" "ItemSlot" {
    Width 0.04, Height 0.04,
    BackdropBackground "ReplaceableTextures\CommandButtons\BTNSelectHeroOn.blp",

    Frame "TEXT" "ItemSlotCount" {
        UseActiveContext,                                         // ★ 关键
        SetPoint BOTTOMRIGHT, "ItemSlot", BOTTOMRIGHT, -0.002, 0.002,
        FrameFont "MasterFont", 0.010, "",
        Text "0",
    }
}
```

```lua
for i = 1, 6 do
    local slot = BlzCreateFrame("ItemSlot", parent, 0, i)                 -- context = i
    BlzFrameSetAbsPoint(slot, FRAMEPOINT_TOPLEFT, 0.05 * i, 0.3)
    BlzFrameSetText(BlzGetFrameByName("ItemSlotCount", i), tostring(i))   -- 取第 i 个实例的子 Frame
end
```

> ⚠️ 如果不写 `UseActiveContext`，所有实例的 `ItemSlotCount` 都会去对齐 `("ItemSlot", 0)`——也就是全部挤在同一个位置。
>
> 💡 `Texture` / `String` 会从父 SimpleFrame 继承 `UseActiveContext`。

---

## 9. 父子关系

- 每个 Frame **只有一个父级**，但可以有任意数量的子级；所有创建函数都必须指定父级（owner）。
- **可见性**：父级隐藏 → 所有子孙都隐藏（`BlzFrameIsVisible` 也会检查父级）。
- **创建时复制**：新建的子 Frame 会复制父级的**缩放（Scale）**、**透明度（Alpha）**和 **FrameLevel**；之后单独设置子级即可与父级不同。
- 子级通常显示在父级之上，并优先获得鼠标事件。

### 9.1 两种子 Frame 🔵

|          | 功能性子 Frame（Functional）                                                               | 松散子 Frame（Loose）                                         |
| -------- | ------------------------------------------------------------------------------------------ | ------------------------------------------------------------- |
| 定义方式 | **只能在 FDF 中**，由父级的某个字段指定                                                    | FDF 或脚本中都可以                                            |
| 例子     | `ControlBackdrop "X"`、`ButtonText "X"`、`SliderThumbButtonFrame "X"`、`EditTextFrame "X"` | 写在块里的普通子 Frame，或 `BlzCreateFrame(..., parent, ...)` |
| 位置     | **自动处理**（通常与父级同矩形）                                                           | 默认与父级无关，需要自己 `SetPoint`                           |
| 状态     | 复制父级的启用/禁用状态                                                                    | 独立                                                          |

```fdf
Frame "GLUETEXTBUTTON" "MyButton" {
    ControlBackdrop "MyButtonBackdrop",               // ← 声明：哪个子 Frame 是“启用状态背景”
    Frame "BACKDROP" "MyButtonBackdrop" {             // ← 功能性子 Frame：位置自动铺满按钮
        BackdropBackground "UI\Widgets\EscMenu\Human\human-options-menu-background.blp",
    }
}
```

> 💡 把逻辑上属于一组的 Frame 都挂到同一个“容器 Frame”下，只需切换容器的可见性即可一键显示/隐藏整组。
>
> 💡 往原版 UI 里“注入”内容：把你的 Frame 创建为原版 Frame 的子级，就会自动跟随原版的显示/隐藏。例如作为 `("EscMenuMainPanel", 0)` 的子级出现在 Esc 菜单中；作为 `("SimpleInfoPanelUnitDetail", 0)` 的子级（必须是 SimpleFrame）出现在单位信息面板中。

---

## 10. 层级：FrameLevel、Layer、LayerStyle

### 10.1 FrameLevel 🔵

当多个 Frame 在屏幕上重叠时，FrameLevel 决定**谁显示在上面、谁接收鼠标**。脚本中用 `BlzFrameSetLevel(frame, level)` 设置。

|                   | Frame 家族                                                              | SimpleFrame 家族                                             |
| ----------------- | ----------------------------------------------------------------------- | ------------------------------------------------------------ |
| 比较范围          | **只与兄弟比较**；每个 Frame 为其子级开启一个新“层”，子级永远在父级之上 | **全局比较**：Level 最高者在最上面，与父子关系无关           |
| 创建时            | 与父级相同的 Level                                                      | 复制父级当前 Level（因此在父级之上）                         |
| 修改父级 Level 后 | 子级跟随父级                                                            | ⚠️ 子 SimpleFrame **不会**跟随，只有其 Texture/String 会跟随 |

> 💡 某些类型的 Frame 不支持高 Level：可以先创建一个 `BUTTON`（或 `FRAME`）设置好 Level，再把 `TEXT` 等创建为它的子级。

### 10.2 Layer（SimpleFrame 专用） 🔵

在 SimpleFrame 内部组织 `Texture` / `String` 的绘制顺序：

```fdf
Frame "SIMPLEFRAME" "MyIcon" {
    Width 0.04, Height 0.04,
    Layer "BACKGROUND" {                // 底层：背景
        Texture "MyIconBg" { File "UI\Widgets\Console\Human\human-inventory-slotfiller.blp", SetAllPoints, }
    }
    Layer "ARTWORK" {                   // 上层：图标
        Texture "MyIconArt" { File "ReplaceableTextures\CommandButtons\BTNFootman.blp", SetAllPoints, }
    }
}
```

| Layer 名            | 说明                            | 标注 |
| ------------------- | ------------------------------- | ---- |
| `"BACKGROUND"`      | 背景层（较低）                  | 🟢   |
| `"ARTWORK"`         | 作品层（较高），原版最常用      | 🟢   |
| `"ARTWORK_OVERLAY"` | Tasyen 文档列出，效果未详细验证 | ⚪   |

### 10.3 LayerStyle 🔵

```fdf
LayerStyle "IGNORETRACKEVENTS",            // 不接收鼠标事件，鼠标“穿透”到下面
LayerStyle "NOSHADING|IGNORETRACKEVENTS",  // 多个值用 | 连接
```

| 值                  | 作用                                                                                                   | 标注 |
| ------------------- | ------------------------------------------------------------------------------------------------------ | ---- |
| `IGNORETRACKEVENTS` | 不触发鼠标事件、不能被点击，鼠标会穿透到下方。💡 纯装饰的容器/背景强烈建议加上，避免挡住游戏世界的点击 | 🟢   |
| `SETSVIEWPORT`      | 把该 Frame 及子层的**画面裁剪**到自身矩形内（子级仍可交互，只是看不见）。可用来做滚动区域              | 🔵   |
| `NOSHADING`         | 原版模型类 Frame 常见，具体效果不明                                                                    | ⚪   |

---

## 11. 通用字段

以下字段几乎所有 FrameType 都可以使用：

| 字段                | 格式                               | 作用                                                                                    | 标注 |
| ------------------- | ---------------------------------- | --------------------------------------------------------------------------------------- | ---- |
| `Width`             | `Width 0.1,`                       | 初始宽度                                                                                | 🟢   |
| `Height`            | `Height 0.03,`                     | 初始高度                                                                                | 🟢   |
| `SetPoint`          | `SetPoint 点, "目标", 点, x, y,`   | 定位（见 §8.3）                                                                         | 🟢   |
| `SetAllPoints`      | `SetAllPoints,`                    | 与父级同矩形                                                                            | 🟢   |
| `DecorateFileNames` | `DecorateFileNames,`               | 本 Frame 中的文件名/字体名先当作**皮肤键**查表（见 §15）；Texture/String 从父级继承     | 🟢   |
| `UseActiveContext`  | `UseActiveContext,`                | SetPoint/ToolTip 按当前 createContext 查找目标（见 §8.7）                               | 🟢   |
| `LayerStyle`        | `LayerStyle "IGNORETRACKEVENTS",`  | 层样式（见 §10.3）                                                                      | 🔵   |
| `Alpha`             | `Alpha 128,`                       | 透明度 0～255，相当于 `BlzFrameSetAlpha`                                                | 🟡   |
| `ToolTip`           | `ToolTip "FrameName",`             | 创建后自动调用 `BlzFrameSetTooltip(self, 那个Frame)`；仅 Frame 家族；目标需写在更早的行 | 🔵   |
| `TabFocusPush`      | `TabFocusPush,`                    | 让子级按钮的 `ControlShortcutKey` 生效（用于 `FRAME`）                                  | 🟡   |
| `TabFocusDefault`   | `TabFocusDefault,`                 | 原版用于编辑框，表示默认 Tab 焦点                                                       | ⚪   |
| `TabFocusNext`      | `TabFocusNext "FrameName",`        | 按 Tab 时焦点移到哪个 Frame                                                             | 🟡   |
| `DoNotRegisterName` | `DoNotRegisterName,`               | 不注册名字，`BlzGetFrameByName` 取不到它                                                | 🟡   |
| `ID`                | `ID 0,`                            | 不明                                                                                    | ⚪   |
| `CursorSprite`      | `CursorSprite "UI\Cursor\...mdx",` | 鼠标在该 Frame 范围内时改变光标，实测效果有限                                           | ⚪   |

---

## 12. 帧类型（FrameType）详解

### 12.0 类型总览

| FrameType                                                                            | 家族   | 用途                                                                 | 标注 |
| ------------------------------------------------------------------------------------ | ------ | -------------------------------------------------------------------- | ---- |
| `FRAME`                                                                              | Frame  | 空容器，不显示任何东西；用于分组、做父级                             | 🟢   |
| `BACKDROP`                                                                           | Frame  | 显示图片（可带边框）                                                 | 🟢   |
| `TEXT`                                                                               | Frame  | 显示文字                                                             | 🟢   |
| `BUTTON`                                                                             | Frame  | 按钮（无文字功能）                                                   | 🟢   |
| `GLUEBUTTON`                                                                         | Frame  | 同 `BUTTON`，点击时有“重”音效                                        | 🟢   |
| `TEXTBUTTON`                                                                         | Frame  | 带文字的按钮                                                         | 🟢   |
| `GLUETEXTBUTTON`                                                                     | Frame  | 同 `TEXTBUTTON`，带点击音效；原版菜单按钮最常用                      | 🟢   |
| `HIGHLIGHT`                                                                          | Frame  | 高亮层（鼠标悬停/焦点/勾选时显示）                                   | 🟢   |
| `CHECKBOX` / `GLUECHECKBOX`                                                          | Frame  | 勾选框                                                               | 🔵   |
| `RADIOGROUP`                                                                         | Frame  | 单选组（让多个勾选框互斥）                                           | 🟡   |
| `EDITBOX` / `GLUEEDITBOX`                                                            | Frame  | 单行输入框                                                           | 🔵   |
| `SLIDER`                                                                             | Frame  | 滑块                                                                 | 🔵   |
| `SCROLLBAR`                                                                          | Frame  | 带上下按钮的滑块                                                     | 🔵   |
| `TEXTAREA`                                                                           | Frame  | 多行文本区域（自带滚动条）                                           | 🔵   |
| `LISTBOX` / `LISTBOXITEM`                                                            | Frame  | 列表框                                                               | 🟡   |
| `POPUPMENU` / `GLUEPOPUPMENU`                                                        | Frame  | 下拉菜单                                                             | 🔵   |
| `MENU`                                                                               | Frame  | 下拉菜单的选项列表                                                   | 🔵   |
| `DIALOG`                                                                             | Frame  | 带确认/取消按钮的对话框                                              | 🟡   |
| `MODEL`                                                                              | Frame  | 显示模型（mdx）                                                      | 🔵   |
| `SPRITE`                                                                             | Frame  | 显示模型并循环播放动画                                               | 🔵   |
| `STATUSBAR`                                                                          | Frame  | 根据数值控制模型动画进度的状态条                                     | 🟡   |
| `CONTROL`                                                                            | Frame  | 控件基类（主要作为功能性子 Frame 出现）                              | 🟡   |
| `CHATDISPLAY` / `SLASHCHATBOX`                                                       | Frame  | 原版聊天相关                                                         | 🟡   |
| `TIMERTEXT`                                                                          | Frame  | 原版计时器文字                                                       | 🟡   |
| `SIMPLEFRAME`                                                                        | Simple | SimpleFrame 容器，内含 Texture/String                                | 🟢   |
| `SIMPLEBUTTON`                                                                       | Simple | 简单按钮                                                             | 🔵   |
| `SIMPLESTATUSBAR`                                                                    | Simple | 简单进度条（血条、经验条）                                           | 🟢   |
| `SIMPLECHECKBOX`                                                                     | Simple | 简单勾选框，基本不可用                                               | ⚪   |
| `Texture`（子元素）                                                                  | Simple | SimpleFrame 内的图片                                                 | 🟢   |
| `String`（子元素）                                                                   | Simple | SimpleFrame 内的文字                                                 | 🟢   |
| `BASE` `LISTBUTTON` `MESSAGE` `SCROLL` `SIMPLEGRID` `SIMPLEMESSAGEFRAME` `SIMPLETOP` | —      | 社区尚未研究清楚（`SIMPLETOP` 与 SimpleFrame 的层级/可交互管理相关） | ⚪   |

> 💡 `GLUE*` 系列与对应的基础类型行为一致，只是点击时播放较“重”的按钮音效。
>
> ⚠️ 下面每个类型的“事件”指 `BlzTriggerRegisterFrameEvent` 可以注册到的 `FRAMEEVENT_*`。

---

### 12.1 FRAME 🟢

最基本的“空容器”。不渲染任何内容，常用于：

- 作为一组 Frame 的父级，统一显示/隐藏、统一缩放；
- 作为一个“不可见的定位参照物”；
- 配合 `TabFocusPush` 让子按钮快捷键生效。

```fdf
Frame "FRAME" "MyContainer" {
    Width 0.3, Height 0.2,
    LayerStyle "IGNORETRACKEVENTS",   // 纯容器：不挡鼠标
}
```

---

### 12.2 BACKDROP 🟢

显示图片的主力类型。可以是**一张简单的图**，也可以是**带 8 段边框 + 平铺背景**的面板。

| 字段                                                                                               | 格式                           | 作用                                                                    | 标注 |
| -------------------------------------------------------------------------------------------------- | ------------------------------ | ----------------------------------------------------------------------- | ---- |
| `BackdropBackground`                                                                               | `"文件或皮肤键"`               | 背景图                                                                  | 🟢   |
| `BackdropTileBackground`                                                                           | 开关                           | 背景平铺（否则拉伸）                                                    | 🟢   |
| `BackdropBackgroundSize`                                                                           | `0.128,`                       | 平铺时每一块的大小                                                      | 🟢   |
| `BackdropBackgroundInsets`                                                                         | `r t b l,`（空格分隔）         | 背景相对 Frame 边界向内缩进，避免背景从圆角边框外露出。负数=向外扩      | 🟢   |
| `BackdropEdgeFile`                                                                                 | `"文件或皮肤键"`               | 边框图（一张横向排列 8 段的图）                                         | 🟢   |
| `BackdropCornerFlags`                                                                              | `"UL\|UR\|BL\|BR\|T\|L\|B\|R"` | 使用边框的哪些部分                                                      | 🟢   |
| `BackdropCornerSize`                                                                               | `0.0125,`                      | 边框粗细/角大小                                                         | 🟢   |
| `BackdropBlendAll`                                                                                 | 开关                           | 启用 alpha 通道透明；带透明通道的图不加它会显示错误，且看不到下面的内容 | 🟢   |
| `BackdropMirrored`                                                                                 | 开关                           | 左右翻转（朝左的脸会变成朝右）                                          | 🟡   |
| `BackdropHalfSides`                                                                                | 开关                           | 不明                                                                    | ⚪   |
| `BackdropTopFile` `BackdropBottomFile` `BackdropLeftFile` `BackdropRightFile` `BackdropCornerFile` | `"文件"`                       | 分别指定各边/角的图片（替代 EdgeFile）                                  | 🟡   |

**边框图 `BackdropEdgeFile` 的结构**：一张宽是高 8 倍的图，从左到右依次是：

```text
┌────┬────┬────┬────┬────┬────┬────┬────┐
│ L  │ R  │ T  │ B  │ UL │ UR │ BL │ BR │
│左边│右边│上边│下边│左上│右上│左下│右下│
└────┴────┴────┴────┴────┴────┴────┴────┘
```

**BackdropCornerFlags 值**：`UL` 左上角、`UR` 右上角、`BL` 左下角、`BR` 右下角、`T` 上边、`L` 左边、`B` 下边、`R` 右边。

> ⚠️ 设置了 `BackdropCornerFlags` 却**没有** `BackdropEdgeFile`（或文件不存在）可能导致**游戏崩溃**。
>
> ⚠️ `BackdropBackgroundInsets` 四个值的顺序，Tasyen 文档记为“右 上 下 左”；原版几乎都写四个相同的值，💡 建议你也写成相同值以避免歧义。
>
> ⚠️ 对 BACKDROP 调用 `BlzFrameSetTexture` 会把它变成**无边框**的单图显示。要保留边框，就把边框和图标拆成两个 BACKDROP。

```fdf
// 例 1：最简单的图片
Frame "BACKDROP" "MyIcon" {
    Width 0.04, Height 0.04,
    BackdropBackground "ReplaceableTextures\CommandButtons\BTNHeroPaladin.blp",
}

// 例 2：Esc 菜单风格的面板（使用皮肤键，自动适配种族）
Frame "BACKDROP" "MyPanelBackdrop" {
    DecorateFileNames,                                   // 下面的字符串先查 war3skins.txt
    BackdropTileBackground,
    BackdropBackground       "EscMenuBackground",        // 皮肤键
    BackdropCornerFlags      "UL|UR|BL|BR|T|L|B|R",
    BackdropCornerSize       0.048,
    BackdropBackgroundSize   0.128,
    BackdropBackgroundInsets 0.01 0.01 0.01 0.01,
    BackdropEdgeFile         "EscMenuBorder",            // 皮肤键
    BackdropBlendAll,
}

// 例 3：💡 社区常用的 Tooltip 背景写法（Tasyen 教程中 BoxedText 的同款参数，使用原版 ToolTip 皮肤键）
Frame "BACKDROP" "MyTooltipBackdrop" {
    DecorateFileNames,
    BackdropTileBackground,
    BackdropBackground       "ToolTipBackground",
    BackdropCornerFlags      "UL|UR|BL|BR|T|L|B|R",
    BackdropCornerSize       0.008,
    BackdropBackgroundSize   0.036,
    BackdropBackgroundInsets 0.0025 0.0025 0.0025 0.0025,
    BackdropEdgeFile         "ToolTipBorder",
    BackdropBlendAll,
}
```

---

### 12.3 TEXT 🟢

显示文字。

| 字段                      | 格式                                             | 作用                                                               | 标注 |
| ------------------------- | ------------------------------------------------ | ------------------------------------------------------------------ | ---- |
| `Text`                    | `"文本或本地化键"`                               | 初始文字。若该字符串是 StringList 的键，则显示翻译后的值           | 🟢   |
| `FrameFont`               | `"字体", 大小, "标志",`                          | 字体文件（或皮肤键）、字号、标志（一般写 `""`）                    | 🟢   |
| `FontColor`               | `r g b a,`                                       | 普通颜色                                                           | 🟢   |
| `FontHighlightColor`      | `r g b a,`                                       | 获得焦点/高亮时的颜色（常见于按钮文字）；不写则用 FontColor 或白色 | 🔵   |
| `FontDisabledColor`       | `r g b a,`                                       | 禁用时颜色；不写则用 FontColor 或白色                              | 🔵   |
| `FontShadowColor`         | `r g b a,`                                       | 阴影颜色                                                           | 🔵   |
| `FontShadowOffset`        | `x y,`                                           | 阴影偏移，如 `0.001 -0.001`                                        | 🔵   |
| `FontJustificationH`      | `JUSTIFYLEFT` / `JUSTIFYCENTER` / `JUSTIFYRIGHT` | 水平对齐                                                           | 🟢   |
| `FontJustificationV`      | `JUSTIFYTOP` / `JUSTIFYMIDDLE` / `JUSTIFYBOTTOM` | 垂直对齐                                                           | 🟢   |
| `FontJustificationOffset` | `x y,`                                           | 对齐后的额外偏移                                                   | 🟡   |
| `FontFlags`               | `"标志\|标志"`                                   | 见 §13.4                                                           | 🔵   |
| `FontCharSpacing`         | `0.001,`                                         | 字间距                                                             | 🟡   |
| `FontHeight`              | `0.012,`                                         | 字高（不推荐，画质较差；用 FrameFont 的字号）                      | 🟡   |

事件：`FRAMEEVENT_CONTROL_CLICK`、`MOUSE_ENTER`、`MOUSE_LEAVE`、`MOUSE_UP`、`MOUSE_WHEEL`（需能接收鼠标）。

```fdf
Frame "TEXT" "MyTitle" {
    DecorateFileNames,                         // 让 "MasterFont" 当作皮肤键 → Fonts\FRIZQT__.TTF
    FrameFont "MasterFont", 0.015, "",
    FontJustificationH JUSTIFYCENTER,
    FontJustificationV JUSTIFYMIDDLE,
    FontColor 1.0 0.8 0.0 1.0,                 // 金色
    FontShadowColor 0.0 0.0 0.0 0.9,
    FontShadowOffset 0.001 -0.001,
    Text "MY_TITLE",                           // 若 StringList 有 MY_TITLE 则显示翻译值，否则显示原文
}
```

> 💡 **自动换行 + 自动高度**：设置 `Width` 而 `Height 0`（或脚本中 `BlzFrameSetSize(f, 0.2, 0)`），文字会在宽度内换行，高度自动适应内容。这是做 Tooltip 自适应高度的关键技巧。
>
> 💡 文本支持颜色码 `|cffRRGGBB文字|r` 和换行 `|n`。
>
> ⚠️ 没有设置宽度时，文字是单行无限延伸；超出 4:3 区域会被截断（§8.6）。

---

### 12.4 BUTTON / GLUEBUTTON 🟢

可点击的按钮，本身不显示任何东西，外观完全由功能性子 Frame 决定。

| 字段                                        | 作用                                                                        | 标注 |
| ------------------------------------------- | --------------------------------------------------------------------------- | ---- |
| `ControlStyle "标志\|标志"`                 | 控件行为，见 §13.3                                                          | 🟢   |
| `ControlBackdrop "子Frame名"`               | 启用状态背景                                                                | 🟢   |
| `ControlPushedBackdrop "子Frame名"`         | 按下状态背景                                                                | 🟢   |
| `ControlDisabledBackdrop "子Frame名"`       | 禁用状态背景                                                                | 🟢   |
| `ControlDisabledPushedBackdrop "子Frame名"` | 禁用+按下                                                                   | 🟡   |
| `ControlMouseOverHighlight "子Frame名"`     | 悬停高亮（需 `ControlStyle` 含 `HIGHLIGHTONMOUSEOVER`）                     | 🟢   |
| `ControlFocusHighlight "子Frame名"`         | 焦点高亮（需含 `HIGHLIGHTONFOCUS`）                                         | 🟡   |
| `ControlShortcutKey "键"`                   | 快捷键：取 StringList 键或字符串的**第一个字符**；需要父级有 `TabFocusPush` | 🟡   |

事件：`CONTROL_CLICK`、`MOUSE_ENTER`、`MOUSE_LEAVE`、`MOUSE_UP`、`MOUSE_WHEEL`。

```fdf
Frame "GLUEBUTTON" "MyIconButton" {
    Width 0.039, Height 0.039,
    ControlStyle "AUTOTRACK|HIGHLIGHTONMOUSEOVER",     // AUTOTRACK：点击不穿透到游戏世界

    ControlBackdrop "MyIconButtonBackdrop",
    Frame "BACKDROP" "MyIconButtonBackdrop" {
        BackdropBackground "ReplaceableTextures\CommandButtons\BTNHeroArchMage.blp",
    }

    ControlPushedBackdrop "MyIconButtonPushed",
    Frame "BACKDROP" "MyIconButtonPushed" {
        BackdropBackground  "ReplaceableTextures\CommandButtons\BTNHeroArchMage.blp",
        BackdropBackgroundInsets 0.002 0.002 0.002 0.002,   // 按下时缩小一点，产生“按下去”的感觉
    }

    ControlDisabledBackdrop "MyIconButtonDisabled",
    Frame "BACKDROP" "MyIconButtonDisabled" {
        BackdropBackground "ReplaceableTextures\CommandButtonsDisabled\DISBTNHeroArchMage.blp",
    }

    ControlMouseOverHighlight "MyIconButtonHighlight",
    Frame "HIGHLIGHT" "MyIconButtonHighlight" {
        HighlightType "FILETEXTURE",
        HighlightAlphaFile "UI\Glues\ScoreScreen\scorescreen-tab-hilight.blp",
        HighlightAlphaMode "ADD",
    }
}
```

> ⚠️ 点击按钮后按钮会**持有键盘焦点**，之后玩家按空格/回车等会再次“点击”它，并且影响游戏快捷键。💡 常用做法：在点击事件里对**触发玩家本地**执行 `BlzFrameSetEnable(f, false)` 再 `BlzFrameSetEnable(f, true)` 来释放焦点。

---

### 12.5 TEXTBUTTON / GLUETEXTBUTTON 🟢

在 BUTTON 基础上增加文字。

| 字段                          | 作用                                                                    | 标注 |
| ----------------------------- | ----------------------------------------------------------------------- | ---- |
| `ButtonText "子Frame名"`      | 指定显示按钮文字的 `TEXT` 子 Frame；`BlzFrameSetText(按钮, ...)` 会改它 | 🟢   |
| `ButtonPushedTextOffset x y,` | 按下时文字偏移，如 `0.001 -0.001`                                       | 🟡   |

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",

// 继承原版 Esc 菜单按钮（背景、按下、禁用、高亮全都有了）
Frame "GLUETEXTBUTTON" "MyMenuButton" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
    Width 0.15, Height 0.03,
    ButtonText "MyMenuButtonText",
    Frame "TEXT" "MyMenuButtonText" INHERITS "EscMenuButtonTextTemplate" {
        Text "确定",
    }
}
```

---

### 12.6 HIGHLIGHT 🟢

只在特定状态（鼠标悬停、焦点、勾选）时显示的高亮层，通常作为功能性子 Frame。

| 字段                     | 格式                        | 作用                                                                            | 标注 |
| ------------------------ | --------------------------- | ------------------------------------------------------------------------------- | ---- |
| `HighlightType`          | `"FILETEXTURE"` / `"SHADE"` | 图片高亮 / 纯色遮罩                                                             | 🟢   |
| `HighlightAlphaFile`     | `"文件或皮肤键"`            | FILETEXTURE 用的图片                                                            | 🟢   |
| `HighlightAlphaMode`     | `"ADD"` / `"BLEND"`         | 叠加方式                                                                        | 🟢   |
| `HighlightColor`         | `r g b a,`                  | SHADE 用的颜色                                                                  | 🟡   |
| `HighlightOutlineOffset` | `0.01,`                     | 扩大（正数）/缩小（负数）高亮显示的范围；💡 设为 `-边框粗细` 可避免高亮盖住边框 | 🟡   |

```fdf
// 📌 EscMenuTemplates.fdf 中 EscMenuButtonMouseOverHighlightTemplate 的写法
Frame "HIGHLIGHT" "MyHighlight" {
    DecorateFileNames,
    HighlightType "FILETEXTURE",
    HighlightAlphaFile "EscMenuButtonMouseOverHighlight",   // 皮肤键
    HighlightAlphaMode "ADD",
}

// 纯色半透明遮罩
Frame "HIGHLIGHT" "MyShade" {
    HighlightType "SHADE",
    HighlightColor 1.0 1.0 1.0 0.2,
}
```

> ⚠️ HIGHLIGHT 的图片在运行时**无法通过脚本更换**。
>
> ⚠️ 修改 HIGHLIGHT 的父级可能导致它“过曝”（亮度异常）。

---

### 12.7 CHECKBOX / GLUECHECKBOX 🔵

| 字段                                                                                                      | 作用                               | 标注 |
| --------------------------------------------------------------------------------------------------------- | ---------------------------------- | ---- |
| `ControlBackdrop` / `ControlPushedBackdrop` / `ControlDisabledBackdrop` / `ControlDisabledPushedBackdrop` | 同按钮                             | 🟢   |
| `CheckBoxCheckHighlight "子Frame名"`                                                                      | 勾选时显示的 HIGHLIGHT（打勾图标） | 🟢   |
| `CheckBoxDisabledCheckHighlight "子Frame名"`                                                              | 禁用时的勾                         | 🟡   |
| `Checked,`                                                                                                | 初始为勾选状态                     | 🟡   |

事件：`FRAMEEVENT_CHECKBOX_CHECKED`、`FRAMEEVENT_CHECKBOX_UNCHECKED`。

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",
Frame "GLUECHECKBOX" "MyCheckBox" INHERITS WITHCHILDREN "EscMenuCheckBoxTemplate" {
    // 原版模板已经包含背景和打勾高亮，直接用即可
}
```

> 💡 脚本中读取状态：没有直接的“是否勾选”函数，通常监听 CHECKED/UNCHECKED 事件自己记录；`BlzFrameSetValue(cb, 1)` 等方式在不同版本表现不一，建议实测。

---

### 12.8 RADIOGROUP 🟡

把多个勾选框组成互斥的单选组。

```fdf
// 参照 Tasyen 文档示例：先定义勾选框子 Frame，再用 RadioItem 把它们登记进组
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",
Frame "RADIOGROUP" "MyRadioGroup" {
    ControlStyle "EXCLUSIVE",          // 互斥：同一时间只能勾选一个
    Frame "GLUECHECKBOX" "MyRadioA" INHERITS WITHCHILDREN "EscMenuRadioButtonTemplate" {
        Width 0.012, Height 0.012,
        SetPoint CENTER, "ConsoleUI", CENTER, 0.0, 0.0,
    }
    Frame "GLUECHECKBOX" "MyRadioB" INHERITS WITHCHILDREN "EscMenuRadioButtonTemplate" {
        Width 0.012, Height 0.012,
        SetPoint LEFT, "MyRadioA", RIGHT, 0.05, 0.0,
    }
    RadioItem "MyRadioA",              // 登记组成员（子 Frame 名）
    RadioItem "MyRadioB",
}
```

> 💡 每个玩家可以有不同的选中项（UI 状态是本地的，事件会同步）。实际地图中，也有很多人用普通勾选框 + 脚本逻辑自行实现互斥，更可控。

---

### 12.9 EDITBOX / GLUEEDITBOX 🔵

单行文本输入框。

| 字段                   | 格式          | 作用                                                                                   | 标注 |
| ---------------------- | ------------- | -------------------------------------------------------------------------------------- | ---- |
| `EditTextFrame`        | `"子Frame名"` | 显示输入内容的 TEXT 子 Frame                                                           | 🟢   |
| `ControlBackdrop`      | `"子Frame名"` | 背景                                                                                   | 🟢   |
| `EditBorderSize`       | `0.009,`      | 文字与边框的距离                                                                       | 🟢   |
| `EditCursorColor`      | `r g b,`      | 光标颜色                                                                               | 🔵   |
| `EditTextColor`        | `r g b a,`    | 文字颜色                                                                               | 🔵   |
| `EditHighlightColor`   | `r g b a,`    | 选中文字的背景色                                                                       | 🔵   |
| `EditHighlightInitial` | 开关          | 初始文字处于选中状态（光标字号与文字字号不一致时只会选中一部分）                       | 🟡   |
| `EditMaxChars`         | `20,`         | 最大长度（⚠️ 按**字节**计算）                                                          | 🔵   |
| `EditSetFocus`         | 开关          | 创建后自动获得焦点；这种焦点很“强”，点地面、隐藏都不会失去，点击其他自定义 UI 才会转移 | 🟡   |
| `EditText`             | `"文本"`      | 初始文字                                                                               | 🟡   |
| `EditTextOffset`       | `x y,`        | 文字偏移                                                                               | 🟡   |
| `EditTextHeight`       | `0.01,`       | 文字高度                                                                               | 🟡   |
| `FrameFont`            | 同 TEXT       | 字体                                                                                   | 🟡   |

事件：`FRAMEEVENT_EDITBOX_TEXT_CHANGED`（每次输入变化）、`FRAMEEVENT_EDITBOX_ENTER`（按回车）。脚本中用 `BlzGetTriggerFrameText()` 获取文本。

```fdf
// 📌 原版 EscMenuSaveGamePanel.fdf 的保存文件名输入框（加注释）
Frame "EDITBOX" "SaveGameFileEditBox" INHERITS WITHCHILDREN "EscMenuEditBoxTemplate" {
    Width 0.362,
    Height 0.037,
    SetPoint BOTTOM, "SaveGameDeleteButton", TOP, 0.0, 0.005,
    TabFocusDefault,                                   // 默认 Tab 焦点
    TabFocusNext "SaveGameSaveButton",                 // 按 Tab 跳到“保存”按钮

    EditTextFrame "SaveGameFileEditBoxText",           // 指定文字子 Frame
    Frame "TEXT" "SaveGameFileEditBoxText" INHERITS "EscMenuEditBoxTextTemplate" {
    }
}
```

> ⚠️ **`EditMaxChars` 按字节计数**：英文 1 字节，**中文（UTF-8）一般 3 字节**。想限制 10 个汉字就要写 30。
>
> ⚠️ 输入框获得焦点时会吞掉玩家的键盘快捷键；输入完成后同样建议 `BlzFrameSetEnable` false/true 或 `BlzFrameSetFocus(f, false)` 释放焦点。
>
> ⚠️ `EDITBOX_TEXT_CHANGED` 会同步给所有玩家，打字过快时可能产生大量网络同步。

---

### 12.10 SLIDER / SCROLLBAR 🔵

| 字段                                              | 作用                  | 默认 | 标注 |
| ------------------------------------------------- | --------------------- | ---- | ---- |
| `SliderMinValue`                                  | 最小值                | 0    | 🟢   |
| `SliderMaxValue`                                  | 最大值                | 100  | 🟢   |
| `SliderInitialValue`                              | 初始值                | —    | 🟢   |
| `SliderStepSize`                                  | 步长                  | —    | 🟢   |
| `SliderLayoutHorizontal` / `SliderLayoutVertical` | 水平（默认）/ 垂直    | 水平 | 🟢   |
| `SliderThumbButtonFrame "子Frame名"`              | 拖动的滑块按钮        | —    | 🟢   |
| `ControlBackdrop "子Frame名"`                     | 滑轨背景              | —    | 🟢   |
| `ScrollBarIncButtonFrame "子Frame名"`             | （SCROLLBAR）增加按钮 | —    | 🔵   |
| `ScrollBarDecButtonFrame "子Frame名"`             | （SCROLLBAR）减少按钮 | —    | 🔵   |

事件：`FRAMEEVENT_SLIDER_VALUE_CHANGED`（脚本中 `BlzGetTriggerFrameValue()` 获取值）、`MOUSE_WHEEL`。

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",
Frame "SLIDER" "MyVolumeSlider" INHERITS WITHCHILDREN "EscMenuSliderTemplate" {
    Width 0.15,
    SliderMinValue 0,
    SliderMaxValue 10,
    SliderInitialValue 5,
    SliderStepSize 1,
}
```

```lua
-- 也可以不写 FDF，直接按类型创建并继承原版模板（Lua）
local slider = BlzCreateFrameByType("SLIDER", "MySlider", BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0), "QuestMainListScrollBar", 0)
BlzFrameSetAbsPoint(slider, FRAMEPOINT_CENTER, 0.4, 0.3)
BlzFrameSetMinMaxValue(slider, 0, 100)
BlzFrameSetStepSize(slider, 1)
```

> 💡 **竖直 SCROLLBAR + MOUSE_WHEEL** 是自制“可滚动列表”的常用组合：监听滚轮修改滑块值，再根据值刷新列表内容。

---

### 12.11 TEXTAREA 🔵

多行文本区域，内容过多时自动出现滚动条。适合任务说明、日志、聊天记录。

| 字段                            | 作用                   | 标注 |
| ------------------------------- | ---------------------- | ---- |
| `TextAreaLineHeight 0.011,`     | 行高                   | 🟢   |
| `TextAreaLineGap 0.0015,`       | 行间距                 | 🟢   |
| `TextAreaInset 0.03,`           | 内边距 ⚠️ 过小可能崩溃 | 🟢   |
| `TextAreaMaxLines 128,`         | 最多保留行数           | 🟡   |
| `TextAreaScrollBar "子Frame名"` | 滚动条子 Frame         | 🟢   |
| `ControlBackdrop "子Frame名"`   | 背景                   | 🟢   |
| `FrameFont`                     | 字体                   | 🟢   |

脚本：`BlzFrameSetText` 覆盖全部内容，`BlzFrameAddText` 追加一行。

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",
Frame "TEXTAREA" "MyLogArea" INHERITS WITHCHILDREN "EscMenuTextAreaTemplate" {
    Width 0.3, Height 0.2,
}
```

---

### 12.12 LISTBOX / LISTBOXITEM 🟡

| 字段                               | 作用                                               | 标注 |
| ---------------------------------- | -------------------------------------------------- | ---- |
| `ListBoxScrollBar "子Frame名"`     | 滚动条                                             | 🟡   |
| `ListBoxBorder 0.01,`              | 边距                                               | 🟡   |
| `ListBoxItemHeight 0.02,`          | 每项高度                                           | 🟡   |
| `ListBoxItem ADDEND, "FrameName",` | 添加项：`ADDEND` 加到末尾、`ADDBEGINNING` 加到开头 | 🟡   |
| `ListBoxStyle`                     | 不明                                               | ⚪   |
| （LISTBOXITEM）`Text "..."`        | 项文字                                             | 🟡   |

> ⚠️ 通过 `ListBoxItem` 加入的子 Frame 会**失去名字**（取不到）。脚本 API 对 LISTBOX 支持很弱，实用价值低；💡 多数人用 `BUTTON` 列表 + `SCROLLBAR` 自己实现。

---

### 12.13 POPUPMENU / MENU 🔵

下拉选择框（例如“选择难度”）。

**POPUPMENU 字段**

| 字段                                          | 作用               | 标注 |
| --------------------------------------------- | ------------------ | ---- |
| `PopupTitleFrame "子Frame名"`                 | 显示当前选择的按钮 | 🔵   |
| `PopupArrowFrame "子Frame名"`                 | 右侧箭头           | 🔵   |
| `PopupMenuFrame "子Frame名"`                  | 弹出的 MENU        | 🔵   |
| `PopupButtonInset 0.01,`                      | 内缩               | 🟡   |
| `ControlBackdrop` / `ControlDisabledBackdrop` | 背景               | 🔵   |

**MENU 字段**

| 字段                              | 作用                                                              | 标注 |
| --------------------------------- | ----------------------------------------------------------------- | ---- |
| `MenuItem "文字", -2,`            | 添加选项。`-2` 加到末尾，`-1` 加到最前；⚠️ 0 以上的值可能导致崩溃 | 🔵   |
| `MenuItemHeight 0.014,`           | 每项高度                                                          | 🔵   |
| `MenuBorder 0.009,`               | 边距                                                              | 🔵   |
| `MenuTextHighlightColor r g b a,` | 悬停文字颜色                                                      | 🟡   |
| `FrameFont`                       | 字体                                                              | 🔵   |

事件：`FRAMEEVENT_POPUPMENU_ITEM_CHANGED`，`BlzGetTriggerFrameValue()` 返回选中项索引（从 0 开始）。

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",
Frame "POPUPMENU" "MyDifficultyPopup" INHERITS WITHCHILDREN "EscMenuPopupMenuTemplate" {
    Width 0.2,
    PopupMenuFrame "MyDifficultyMenu",
    Frame "MENU" "MyDifficultyMenu" INHERITS WITHCHILDREN "EscMenuPopupMenuMenuTemplate" {
        MenuItem "简单", -2,     // 索引 0
        MenuItem "普通", -2,     // 索引 1
        MenuItem "困难", -2,     // 索引 2
    }
}
```

> ⚠️ 1.31 版本在非 4:3 分辨率下，下拉出的选项可能不显示。

---

### 12.14 DIALOG 🟡

带“确定/取消”按钮的对话框，按钮必须是 FDF 中直接定义的子 Frame。

| 字段                             | 作用                       |
| -------------------------------- | -------------------------- |
| `DialogBackdrop "子Frame名"`     | 对话框背景                 |
| `DialogOkButton "子Frame名"`     | 确定按钮（GLUETEXTBUTTON） |
| `DialogCancelButton "子Frame名"` | 取消按钮（GLUETEXTBUTTON） |

事件：`FRAMEEVENT_DIALOG_ACCEPT`、`FRAMEEVENT_DIALOG_CANCEL`。

```fdf
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",

Frame "DIALOG" "MyConfirmDialog" {
    Width 0.3, Height 0.15,

    DialogBackdrop "MyConfirmDialogBackdrop",
    Frame "BACKDROP" "MyConfirmDialogBackdrop" {
        DecorateFileNames,
        SetAllPoints,
        BackdropTileBackground,
        BackdropBackground "EscMenuBackground",
        BackdropCornerFlags "UL|UR|BL|BR|T|L|B|R",
        BackdropCornerSize 0.048,
        BackdropBackgroundSize 0.128,
        BackdropBackgroundInsets 0.01 0.01 0.01 0.01,
        BackdropEdgeFile "EscMenuBorder",
        BackdropBlendAll,
    }

    Frame "TEXT" "MyConfirmDialogText" INHERITS "EscMenuInfoTextTemplate" {
        SetPoint TOP, "MyConfirmDialog", TOP, 0.0, -0.03,
        Text "确定要这样做吗？",
    }

    DialogOkButton "MyConfirmDialogOk",
    Frame "GLUETEXTBUTTON" "MyConfirmDialogOk" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
        Width 0.1,
        SetPoint BOTTOMRIGHT, "MyConfirmDialog", BOTTOM, -0.005, 0.025,
        ButtonText "MyConfirmDialogOkText",
        Frame "TEXT" "MyConfirmDialogOkText" INHERITS "EscMenuButtonTextTemplate" { Text "KEY_OK", }
    }

    DialogCancelButton "MyConfirmDialogCancel",
    Frame "GLUETEXTBUTTON" "MyConfirmDialogCancel" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
        Width 0.1,
        SetPoint BOTTOMLEFT, "MyConfirmDialog", BOTTOM, 0.005, 0.025,
        ButtonText "MyConfirmDialogCancelText",
        Frame "TEXT" "MyConfirmDialogCancelText" INHERITS "EscMenuButtonTextTemplate" { Text "KEY_CANCEL", }
    }
}
```

> 💡 `KEY_OK`、`KEY_CANCEL` 是原版 StringList 中的键，会自动显示为当前语言的“确定 / 取消”。

---

### 12.15 MODEL / SPRITE / STATUSBAR 🔵

在 UI 中显示 `.mdx` 模型。

| 字段                                        | 作用                                                                    | 标注 |
| ------------------------------------------- | ----------------------------------------------------------------------- | ---- |
| `BackgroundArt "模型路径"`                  | 要显示的模型（MODEL / SPRITE）                                          | 🟢   |
| `SpriteScale x y z,`                        | 模型缩放（如 `SpriteScale 0.5 0 0,`，只有第一个值有效，后两个是“假的”） | 🔵   |
| `SpriteCamera 0,`                           | 推测为使用模型的第几个摄像机                                            | ⚪   |
| `LayerStyle "NOSHADING\|IGNORETRACKEVENTS"` | 原版模型 Frame 常见写法                                                 | 🔵   |
| `StatusBarSprite "模型",`                   | STATUSBAR 使用的模型，例：`"ui/feedback/XpBar/XpBarConsole.mdx"`        | 🟡   |

| 类型        | 行为                                                                                                                         |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `MODEL`     | 显示模型；`BlzFrameSetModel(f, "路径", 相机索引)` 可在脚本中替换                                                             |
| `SPRITE`    | 循环播放动画，可用 `BlzFrameSetSpriteAnimate(f, 动画索引, 标志)` 切换动画（birth=0, death=1, stand=2, morph=3, alternate=4） |
| `STATUSBAR` | 由 `BlzFrameSetValue` 控制模型动画进度（模型动画通常设计为 1 秒长）；原版用于“进度条”模型                                    |

```fdf
Frame "SPRITE" "MyGlowEffect" {
    Width 0.04, Height 0.04,
    BackgroundArt "UI\Feedback\Autocast\UI-ModalButtonOn.mdl",   // 自动施法边框的旋转光效
    LayerStyle "IGNORETRACKEVENTS",
}
```

> 💡 经验：SPRITE 中模型的原点通常位于 Frame 的**左下角（BOTTOMLEFT）**；若模型偏移，可调整 Frame 位置或使用专门为 UI 制作的模型。（社区经验，未见官方说明）
>
> 💡 事件 `FRAMEEVENT_SPRITE_ANIM_UPDATE` 在动画更新时触发。
>
> ⚠️ 游戏运行中修改 SPRITE 的父级可能出 bug（动画播放变快）；游戏暂停时 SPRITE 动画不会停止。

---

### 12.16 SIMPLEFRAME 🟢

SimpleFrame 家族的容器。本身不显示，内部用 `Texture`、`String`、`Layer`、`Backdrop` 显示内容。

```fdf
// 📌 参照 ResourceBar.fdf 的写法
Frame "SIMPLEFRAME" "MyGoldDisplay" {
    Width 0.1, Height 0.02,
    DecorateFileNames,                                     // 子 Texture/String 继承此设置

    Texture "MyGoldIcon" {
        File "GoldIcon",                                   // 皮肤键 → UI\Feedback\Resources\ResourceGold.blp
        Width 0.016, Height 0.016,
        Anchor LEFT, 0.0, 0.0,
    }
    String "MyGoldText" {
        Font "InfoPanelTextFont", 0.011,                   // ⚠️ String 必须指定字体，否则不显示
        FontColor 1.0 1.0 1.0 1.0,
        FontJustificationH JUSTIFYLEFT,
        SetPoint LEFT, "MyGoldIcon", RIGHT, 0.004, 0.0,
        Text "0",
    }
}
```

```lua
-- 创建 SimpleFrame：父级一般用 "ConsoleUI"
local gold = BlzCreateSimpleFrame("MyGoldDisplay", BlzGetFrameByName("ConsoleUI", 0), 0)
BlzFrameSetAbsPoint(gold, FRAMEPOINT_TOPLEFT, 0.0, 0.55)
BlzFrameSetText(BlzGetFrameByName("MyGoldText", 0), "1000")          -- String 可以按名字取到
BlzFrameSetTexture(BlzGetFrameByName("MyGoldIcon", 0), "UI\\Feedback\\Resources\\ResourceLumber.blp", 0, true)
```

---

### 12.17 Texture（SimpleFrame 子元素） 🟢

| 字段                                   | 格式                                                       | 作用                                             | 标注 |
| -------------------------------------- | ---------------------------------------------------------- | ------------------------------------------------ | ---- |
| `File`                                 | `"文件或皮肤键",`                                          | 图片                                             | 🟢   |
| `Width` / `Height`                     |                                                            | 尺寸                                             | 🟢   |
| `Anchor` / `SetPoint` / `SetAllPoints` |                                                            | 定位（不写则默认铺满父级）                       | 🟢   |
| `TexCoord`                             | `left, right, top, bottom,`                                | 纹理坐标（0～1 截取图片的一部分；大于 1 时平铺） | 🔵   |
| `AlphaMode`                            | `"BLEND"` / `"ADD"` / `"ALPHAKEY"` / `"MOD"` / `"DISABLE"` | 混合模式                                         | 🔵   |

```fdf
// 截取图片右半部分
Texture "MyHalfTex" {
    File "UI\Widgets\Console\Human\human-console-buttonstates2.blp",
    TexCoord 0.5, 1.0, 0.0, 1.0,     // 左, 右, 上, 下
    AlphaMode "BLEND",
}
```

### 12.18 String（SimpleFrame 子元素） 🟢

| 字段                                                                    | 作用                                                                            | 标注 |
| ----------------------------------------------------------------------- | ------------------------------------------------------------------------------- | ---- |
| `Font "字体", 大小,`                                                    | 字体（⚠️ **没有默认字体，必须写**）                                             | 🟢   |
| `Text "..."`                                                            | 文字                                                                            | 🟢   |
| `FontColor` / `FontShadowColor` / `FontShadowOffset`                    | 颜色与阴影                                                                      | 🟢   |
| `FontJustificationH` / `FontJustificationV` / `FontJustificationOffset` | 对齐                                                                            | 🟢   |
| `Anchor` / `SetPoint` / `Width` / `Height`                              | 定位与尺寸                                                                      | 🟢   |
| `TextLength 8,`                                                         | 📌 原版 `ResourceBar.fdf` 的 `ResourceBarTextTemplate` 使用，推测为预留的字符数 | ⚪   |

> 💡 `Texture` / `String` 可以写在 SimpleFrame 的 `Layer` 块中，也可以直接写在 SimpleFrame 块中。
>
> 💡 `Texture`/`String` 的名字可以用 `BlzGetFrameByName` 取到，并可调用 `BlzFrameSetText`、`BlzFrameSetTexture`、`BlzFrameSetPoint`、`BlzFrameSetVisible` 等。

### 12.19 Backdrop / UseBackdrop（SimpleFrame 用） 🔵

SimpleFrame 也可以有带边框的背景：

```fdf
Backdrop "MySimpleBackdropTemplate" {                  // 顶层模板（注意首字母大写的 Backdrop，不是 Frame "BACKDROP"）
    DecorateFileNames,
    BackdropTileBackground,
    BackdropBackground  "ToolTipBackground",
    BackdropCornerFlags "UL|UR|BL|BR|T|L|B|R",
    BackdropCornerSize  0.008,
    BackdropBackgroundSize 0.036,
    BackdropBackgroundInsets 0.0025 0.0025 0.0025 0.0025,
    BackdropEdgeFile    "ToolTipBorder",
}

Frame "SIMPLEFRAME" "MySimplePanel" {
    Width 0.2, Height 0.1,
    UseBackdrop "MySimpleBackdropTemplate",            // 引用模板
}
```

> ⚠️ SimpleFrame 的 Backdrop **总是**启用 BlendAll，并且**无法通过名字获取**。

---

### 12.20 SIMPLEBUTTON 🔵

| 字段                                            | 格式                                                                                                         | 作用           |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------------------ | -------------- |
| `NormalTexture`                                 | `"Texture模板名",`（原版写法）／`"文件",`／`"ADD","文件",`（带 AlphaMode）／`NAMED "名字", "Texture模板名",` | 普通状态贴图   |
| `PushedTexture`                                 | 同上                                                                                                         | 按下           |
| `DisabledTexture`                               | 同上                                                                                                         | 禁用           |
| `UseHighlight`                                  | `"Texture模板名",`                                                                                           | 悬停高亮贴图   |
| `NormalText` / `DisabledText` / `HighlightText` | `"String模板名" "文字",`（空格分隔两个字符串）                                                               | 各状态文字     |
| `ButtonPushedTextOffset`                        | `x y,`                                                                                                       | 按下时文字偏移 |

```fdf
// 📌 原版 UpperButtonBar.fdf 的结构（加注释）：先定义 Texture/String 模板，再由按钮引用
Texture "MyBtnNormal" {
    File "UpperMenuButtonTexture",                 // 皮肤键：一张图里竖排了 4 种状态
    TexCoord 0.0, 0.6640625, 0.0, 0.171875,        // 截取第 1 段：普通
}
Texture "MyBtnPushed" {
    File "UpperMenuButtonTexture",
    TexCoord 0.0, 0.6640625, 0.25, 0.421875,       // 第 2 段：按下
}
Texture "MyBtnDisabled" {
    File "UpperMenuButtonTexture",
    TexCoord 0.0, 0.6640625, 0.5, 0.671875,        // 第 3 段：禁用
}
Texture "MyBtnHighlight" {
    File "UpperMenuButtonTexture",
    TexCoord 0.0, 0.6640625, 0.75, 0.921875,       // 第 4 段：高亮
    AlphaMode "ADD",                               // 叠加发光
}

String "MyBtnText" {
    Font "MasterFont", 0.01,                       // ⚠️ String 必须有字体
    FontColor 1.0 1.0 1.0,
}
String "MyBtnHighlightText" INHERITS "MyBtnText" {
    FontColor 1.0 0.83 0.07,                       // 悬停时变金色
}

Frame "SIMPLEBUTTON" "MySimpleButton" {
    DecorateFileNames,                             // 让上面的 "UpperMenuButtonTexture"/"MasterFont" 按皮肤键解析
    Width 0.085, Height 0.022,
    ButtonPushedTextOffset 0.001 -0.001,
    NormalTexture   "MyBtnNormal",                 // 引用 Texture 模板
    PushedTexture   "MyBtnPushed",
    DisabledTexture "MyBtnDisabled",
    UseHighlight    "MyBtnHighlight",
    NormalText      "MyBtnText"          "KEY_MENU",   // String 模板 + 文字（KEY_MENU 是原版本地化键）
    HighlightText   "MyBtnHighlightText" "KEY_MENU",
}
```

```fdf
// NAMED：给按钮的功能性贴图起名，以便脚本 BlzGetFrameByName("MyIconA", 0) 后修改
Texture "MyIconTextureTemplate" {}
Frame "SIMPLEBUTTON" "MyNamedButton" {
    Width 0.04, Height 0.04,
    NormalTexture NAMED "MyIconA", "MyIconTextureTemplate",
}
```

> ⚠️ SIMPLEBUTTON 只支持 `FRAMEEVENT_CONTROL_CLICK`；⚠️ **同一个 SIMPLEBUTTON 只有最后注册的那个事件会触发**（多次注册不同触发器时只有最后一个生效）。
>
> 💡 SIMPLEBUTTON 点击后**不会保留焦点**，不影响玩家快捷键——这是它比 BUTTON 方便的地方。

---

### 12.21 SIMPLESTATUSBAR 🟢

进度条：根据 `当前值 / 最大值` 从左到右显示 `BarTexture`（贴图被拉伸）。

```fdf
Frame "SIMPLESTATUSBAR" "MyHPBar" {
    Width 0.2, Height 0.012,
    BarTexture "Replaceabletextures\Teamcolor\Teamcolor00.blp",   // 红色
    Layer "BACKGROUND" {
        Texture "MyHPBarBg" {
            File "Replaceabletextures\Teamcolor\Teamcolor20.blp",  // 背景色：煤灰色（任意纯色贴图均可）
            SetAllPoints,
        }
    }
    Frame "SIMPLEFRAME" "MyHPBarTextHolder" {                      // 让文字显示在进度条贴图之上
        SetAllPoints,
        String "MyHPBarText" {
            Font "Fonts\FRIZQT__.TTF", 0.009,
            Anchor CENTER, 0.0, 0.0,
            Text "100 / 100",
        }
    }
}
```

```lua
local bar = BlzCreateSimpleFrame("MyHPBar", BlzGetFrameByName("ConsoleUI", 0), 0)
BlzFrameSetAbsPoint(bar, FRAMEPOINT_TOP, 0.4, 0.58)
BlzFrameSetMinMaxValue(bar, 0, 100)    -- 💡 建议总是显式设置范围
BlzFrameSetValue(bar, 75)              -- 75%
BlzFrameSetVertexColor(bar, BlzConvertColor(255, 0, 255, 0))   -- 也可以改颜色（ARGB）
```

### 12.22 SIMPLECHECKBOX ⚪

有 `CheckedTexture "ReplayCheckBoxCheck",` 字段（📌 录像界面使用），但实际几乎不可用，不推荐使用。

### 12.23 其他原版类型（CHATDISPLAY / SLASHCHATBOX / TIMERTEXT / CONTROL） 🟡

| 类型           | 说明                                                                                                                                                                                                     |
| -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `CHATDISPLAY`  | 输入框 + 文本区的组合，但**不会自动做任何事**。字段：`FrameFont`、`ChatDisplayBorderSize`、`ChatDisplayEditBox`、`ChatDisplayLineHeight`、`ChatDisplayScrollBar`。📌 示例见原版 `BattleNetTemplates.fdf` |
| `SLASHCHATBOX` | 与 EDITBOX 类似（可用 `EditBorderSize`），区别不明                                                                                                                                                       |
| `TIMERTEXT`    | 原版计时器用的文字，与 TEXT 区别不明                                                                                                                                                                     |
| `CONTROL`      | 控件基类，自身无特殊字段，常作为功能性子 Frame 类型出现                                                                                                                                                  |

---

## 13. 枚举值速查

### 13.1 定位点 FramePoint 🟢

| FDF 写法      | 脚本常量                 | 位置 |
| ------------- | ------------------------ | ---- |
| `TOPLEFT`     | `FRAMEPOINT_TOPLEFT`     | 左上 |
| `TOP`         | `FRAMEPOINT_TOP`         | 上中 |
| `TOPRIGHT`    | `FRAMEPOINT_TOPRIGHT`    | 右上 |
| `LEFT`        | `FRAMEPOINT_LEFT`        | 左中 |
| `CENTER`      | `FRAMEPOINT_CENTER`      | 中心 |
| `RIGHT`       | `FRAMEPOINT_RIGHT`       | 右中 |
| `BOTTOMLEFT`  | `FRAMEPOINT_BOTTOMLEFT`  | 左下 |
| `BOTTOM`      | `FRAMEPOINT_BOTTOM`      | 下中 |
| `BOTTOMRIGHT` | `FRAMEPOINT_BOTTOMRIGHT` | 右下 |

### 13.2 文字对齐 🟢

| FDF（裸标识符）                    | 脚本常量（`BlzFrameSetTextAlignment(f, 垂直, 水平)`） |
| ---------------------------------- | ----------------------------------------------------- |
| `FontJustificationH JUSTIFYLEFT`   | `TEXT_JUSTIFY_LEFT`                                   |
| `FontJustificationH JUSTIFYCENTER` | `TEXT_JUSTIFY_CENTER`                                 |
| `FontJustificationH JUSTIFYRIGHT`  | `TEXT_JUSTIFY_RIGHT`                                  |
| `FontJustificationV JUSTIFYTOP`    | `TEXT_JUSTIFY_TOP`                                    |
| `FontJustificationV JUSTIFYMIDDLE` | `TEXT_JUSTIFY_MIDDLE`                                 |
| `FontJustificationV JUSTIFYBOTTOM` | `TEXT_JUSTIFY_BOTTOM`                                 |

> ⚠️ `BlzFrameSetTextAlignment` 的参数顺序是**先垂直、后水平**。

### 13.3 ControlStyle（用 `|` 组合） 🟢

| 值                                                                           | 作用                                                          | 标注 |
| ---------------------------------------------------------------------------- | ------------------------------------------------------------- | ---- |
| `AUTOTRACK`                                                                  | 点击按钮**不会穿透**到下面的游戏世界（不会误选单位/误下命令） | 🟢   |
| `HIGHLIGHTONMOUSEOVER`                                                       | 启用 `ControlMouseOverHighlight`                              | 🟢   |
| `HIGHLIGHTONFOCUS`                                                           | 启用 `ControlFocusHighlight`                                  | 🔵   |
| `CLICKONMOUSEDOWN`                                                           | 鼠标**按下**时就触发点击事件和音效（默认是松开时）            | 🔵   |
| `EXCLUSIVE`                                                                  | RADIOGROUP：组内只能选中一个                                  | 🟡   |
| `ATLEASTONE` `SHIFTDESELECT` `DRAG` `RELEASENOTIFY` `AUTODOWN` `MULTISELECT` | 原版出现过，作用不明                                          | ⚪   |

### 13.4 FontFlags（TEXT，用 `|` 组合） 🔵

| 值                                              | 作用                                   | 标注 |
| ----------------------------------------------- | -------------------------------------- | ---- |
| `PASSWORDFIELD`                                 | 文字显示为 `*`                         | 🔵   |
| `IGNORECOLORCODES`                              | 不解析 `\|cffRRGGBB`，颜色码按原样显示 | 🔵   |
| `IGNORENEWLINES`                                | 不解析 `\|n` / `\n` 换行               | 🔵   |
| `NONPROPORTIONAL`                               | 等宽显示                               | 🟡   |
| `NOWRAP`                                        | 只显示第一行能容纳的文字               | 🔵   |
| `FIXEDSIZE` `FIXEDCOLOR` `HIGHLIGHTONMOUSEOVER` | 作用不明                               | ⚪   |

### 13.5 AlphaMode（Texture） 🔵

| 值           | 效果                                      |
| ------------ | ----------------------------------------- |
| `"BLEND"`    | 按透明通道正常混合（最常用）              |
| `"ADD"`      | 叠加发光（黑色变透明），常用于高亮        |
| `"ALPHAKEY"` | 透明通道作为“抠图”（完全透明/完全不透明） |
| `"MOD"`      | 相乘（变暗）                              |
| `"DISABLE"`  | 忽略透明通道                              |

> ⚠️ 运行时调用 `BlzFrameSetTexture` 会**覆盖** FDF 中的 AlphaMode（由其 `blend` 参数决定）。

### 13.6 HighlightType / HighlightAlphaMode

| 字段                 | 值                                         |
| -------------------- | ------------------------------------------ |
| `HighlightType`      | `"FILETEXTURE"`（图片）、`"SHADE"`（纯色） |
| `HighlightAlphaMode` | `"ADD"`、`"BLEND"`                         |

### 13.7 LayerStyle / Layer

| 字段         | 值                                                                       |
| ------------ | ------------------------------------------------------------------------ |
| `LayerStyle` | `"IGNORETRACKEVENTS"`、`"SETSVIEWPORT"`、`"NOSHADING"`（可用 `\|` 组合） |
| `Layer`      | `"BACKGROUND"`、`"ARTWORK"`、`"ARTWORK_OVERLAY"`⚪                       |

### 13.8 BackdropCornerFlags

`"UL|UR|BL|BR|T|L|B|R"` —— UL 左上、UR 右上、BL 左下、BR 右下、T 上、L 左、B 下、R 右。

### 13.9 其他裸标识符

| 标识符                    | 用于                                                            | 含义                               |
| ------------------------- | --------------------------------------------------------------- | ---------------------------------- |
| `INHERITS`                | `Frame`/`Texture`/`String`/`Backdrop`                           | 继承                               |
| `WITHCHILDREN`            | `INHERITS WITHCHILDREN`                                         | 继承时一并复制子 Frame             |
| `NAMED`                   | `NormalTexture`/`PushedTexture`/`DisabledTexture`/`NormalText`… | 给 SIMPLEBUTTON 的功能性子元素命名 |
| `ADDEND` / `ADDBEGINNING` | `ListBoxItem`                                                   | 加到列表末尾 / 开头                |

---

## 14. FDF 关键字总表（A–Z）

> 依据 Tasyen 文档收录的 134 个关键字 + `RadioItem`。“适用”列：**F** = Frame 家族通用，**S** = SimpleFrame 家族，或写出具体类型。

| 关键字                           | 格式                      | 作用                                   | 适用                              | 标注 |
| -------------------------------- | ------------------------- | -------------------------------------- | --------------------------------- | ---- |
| `Alpha`                          | `Alpha 0~255,`            | 透明度，等价 `BlzFrameSetAlpha`        | 全部                              | 🟡   |
| `AlphaMode`                      | `AlphaMode "BLEND",`      | 贴图混合模式（§13.5）                  | Texture                           | 🔵   |
| `Anchor`                         | `Anchor 点, x, y,`        | 对齐父级同名点                         | Texture/String                    | 🟢   |
| `Backdrop`                       | `Backdrop "名" { }`       | SimpleFrame 的边框背景块               | S                                 | 🔵   |
| `BackdropBackground`             | `"文件"`                  | 背景图                                 | BACKDROP                          | 🟢   |
| `BackdropBackgroundInsets`       | `r t b l,`                | 背景内缩                               | BACKDROP                          | 🟢   |
| `BackdropBackgroundSize`         | `real,`                   | 平铺块大小                             | BACKDROP                          | 🟢   |
| `BackdropBlendAll`               | 开关                      | 启用透明通道                           | BACKDROP                          | 🟢   |
| `BackdropBottomFile`             | `"文件"`                  | 下边图                                 | BACKDROP                          | 🟡   |
| `BackdropCornerFile`             | `"文件"`                  | 角图                                   | BACKDROP                          | 🟡   |
| `BackdropCornerFlags`            | `"UL\|UR\|…"`             | 使用哪些边/角                          | BACKDROP                          | 🟢   |
| `BackdropCornerSize`             | `real,`                   | 边框大小                               | BACKDROP                          | 🟢   |
| `BackdropEdgeFile`               | `"文件"`                  | 8 段式边框图                           | BACKDROP                          | 🟢   |
| `BackdropHalfSides`              | 开关                      | 不明                                   | BACKDROP                          | ⚪   |
| `BackdropLeftFile`               | `"文件"`                  | 左边图                                 | BACKDROP                          | 🟡   |
| `BackdropMirrored`               | 开关                      | 左右翻转                               | BACKDROP                          | 🟡   |
| `BackdropRightFile`              | `"文件"`                  | 右边图                                 | BACKDROP                          | 🟡   |
| `BackdropTileBackground`         | 开关                      | 背景平铺                               | BACKDROP                          | 🟢   |
| `BackdropTopFile`                | `"文件"`                  | 上边图                                 | BACKDROP                          | 🟡   |
| `BackgroundArt`                  | `"模型"`                  | 显示的模型                             | MODEL/SPRITE/STATUSBAR            | 🔵   |
| `BarTexture`                     | `"文件"`                  | 进度条贴图                             | SIMPLESTATUSBAR                   | 🟢   |
| `ButtonPushedTextOffset`         | `x y,`                    | 按下时文字偏移                         | 文字按钮/SIMPLEBUTTON             | 🟡   |
| `ButtonText`                     | `"子Frame"`               | 按钮文字 TEXT                          | TEXTBUTTON/GLUETEXTBUTTON         | 🟢   |
| `ChatDisplayBorderSize`          | `real,`                   | 不明                                   | CHATDISPLAY                       | ⚪   |
| `ChatDisplayEditBox`             | `"子Frame"`               | 聊天输入框                             | CHATDISPLAY                       | ⚪   |
| `ChatDisplayLineHeight`          | `real,`                   | 行高                                   | CHATDISPLAY                       | ⚪   |
| `ChatDisplayScrollBar`           | `"子Frame"`               | 滚动条                                 | CHATDISPLAY                       | ⚪   |
| `CheckBoxCheckHighlight`         | `"子Frame"`               | 勾选标记                               | CHECKBOX                          | 🟢   |
| `CheckBoxDisabledCheckHighlight` | `"子Frame"`               | 禁用时勾选标记                         | CHECKBOX                          | 🟡   |
| `Checked`                        | 开关                      | 初始勾选                               | CHECKBOX                          | 🟡   |
| `CheckedTexture`                 | `"文件"`                  | 勾选贴图                               | SIMPLECHECKBOX                    | ⚪   |
| `ControlBackdrop`                | `"子Frame"`               | 普通状态背景                           | 按钮/勾选框/编辑框/滑块/弹出菜单… | 🟢   |
| `ControlDisabledBackdrop`        | `"子Frame"`               | 禁用背景                               | 同上                              | 🟢   |
| `ControlDisabledPushedBackdrop`  | `"子Frame"`               | 禁用+按下背景                          | 同上                              | 🟡   |
| `ControlFocusHighlight`          | `"子Frame"`               | 焦点高亮                               | 按钮类                            | 🟡   |
| `ControlMouseOverHighlight`      | `"子Frame"`               | 悬停高亮                               | 按钮类                            | 🟢   |
| `ControlPushedBackdrop`          | `"子Frame"`               | 按下背景                               | 按钮类                            | 🟢   |
| `ControlShortcutKey`             | `"键"`                    | 快捷键（首字符）                       | 按钮类                            | 🟡   |
| `ControlStyle`                   | `"A\|B"`                  | 控件行为（§13.3）                      | 按钮类/RADIOGROUP                 | 🟢   |
| `CursorSprite`                   | `"模型"`                  | 悬停时光标                             | F                                 | ⚪   |
| `DecorateFileNames`              | 开关                      | 字符串先当皮肤键查                     | 全部                              | 🟢   |
| `DialogBackdrop`                 | `"子Frame"`               | 对话框背景                             | DIALOG                            | 🟡   |
| `DialogCancelButton`             | `"子Frame"`               | 取消按钮                               | DIALOG                            | 🟡   |
| `DialogOkButton`                 | `"子Frame"`               | 确定按钮                               | DIALOG                            | 🟡   |
| `DisabledText`                   | `"String模板" "文字",`    | 禁用文字                               | SIMPLEBUTTON                      | 🔵   |
| `DisabledTexture`                | `"Texture模板/文件",`     | 禁用贴图                               | SIMPLEBUTTON                      | 🔵   |
| `DoNotRegisterName`              | 开关                      | 不能用名字取到                         | F                                 | 🟡   |
| `EditBorderSize`                 | `real,`                   | 文字距边框距离                         | EDITBOX                           | 🟢   |
| `EditCursorColor`                | `r g b,`                  | 光标颜色                               | EDITBOX                           | 🔵   |
| `EditHighlightColor`             | `r g b a,`                | 选中背景色                             | EDITBOX                           | 🔵   |
| `EditHighlightInitial`           | 开关                      | 初始文字选中                           | EDITBOX                           | 🟡   |
| `EditMaxChars`                   | `int,`                    | 最大字节数                             | EDITBOX                           | 🔵   |
| `EditSetFocus`                   | 开关                      | 创建即获得焦点                         | EDITBOX                           | 🟡   |
| `EditText`                       | `"文字"`                  | 初始文字                               | EDITBOX                           | 🟡   |
| `EditTextColor`                  | `r g b a,`                | 文字颜色                               | EDITBOX                           | 🔵   |
| `EditTextFrame`                  | `"子Frame"`               | 文字 TEXT                              | EDITBOX                           | 🟢   |
| `EditTextHeight`                 | `real,`                   | 文字高度（画质差，光标不匹配，不推荐） | EDITBOX                           | 🟡   |
| `EditTextOffset`                 | `x y,`                    | 文字偏移                               | EDITBOX                           | 🟡   |
| `File`                           | `"文件"`                  | 图片                                   | Texture                           | 🟢   |
| `Font`                           | `"字体", 大小,`           | 字体（必填）                           | String                            | 🟢   |
| `FontCharSpacing`                | `real,`                   | 字间距                                 | TEXT                              | 🟡   |
| `FontColor`                      | `r g b a,`                | 文字颜色                               | TEXT/String                       | 🟢   |
| `FontDisabledColor`              | `r g b a,`                | 禁用颜色                               | TEXT                              | 🔵   |
| `FontFlags`                      | `"A\|B"`                  | 文字标志（§13.4）                      | TEXT                              | 🔵   |
| `FontHeight`                     | `real,`                   | 字高（画质差，不推荐）                 | TEXT                              | 🟡   |
| `FontHighlightColor`             | `r g b a,`                | 焦点颜色                               | TEXT                              | 🔵   |
| `FontJustificationH`             | `JUSTIFYLEFT…`            | 水平对齐                               | TEXT/String                       | 🟢   |
| `FontJustificationOffset`        | `x y,`                    | 对齐偏移                               | TEXT/String                       | 🟡   |
| `FontJustificationV`             | `JUSTIFYTOP…`             | 垂直对齐                               | TEXT/String                       | 🟢   |
| `FontShadowColor`                | `r g b a,`                | 阴影颜色                               | TEXT/String                       | 🔵   |
| `FontShadowOffset`               | `x y,`                    | 阴影偏移                               | TEXT/String                       | 🔵   |
| `Frame`                          | `Frame "TYPE" "名" { }`   | 定义 Frame                             | 顶层/块内                         | 🟢   |
| `FrameFont`                      | `"字体", 大小, "",`       | 字体                                   | TEXT/TEXTAREA/MENU/按钮/EDITBOX…  | 🟢   |
| `Height`                         | `real,`                   | 高度                                   | 全部                              | 🟢   |
| `HighlightAlphaFile`             | `"文件"`                  | 高亮图片                               | HIGHLIGHT                         | 🟢   |
| `HighlightAlphaMode`             | `"ADD"/"BLEND"`           | 高亮混合                               | HIGHLIGHT                         | 🟢   |
| `HighlightColor`                 | `r g b a,`                | SHADE 颜色                             | HIGHLIGHT                         | 🟡   |
| `HighlightOutlineOffset`         | `real,`                   | 扩大/缩小高亮范围                      | HIGHLIGHT                         | 🟡   |
| `HighlightText`                  | `"String模板" "文字",`    | 悬停文字                               | SIMPLEBUTTON                      | 🔵   |
| `HighlightType`                  | `"FILETEXTURE"/"SHADE"`   | 高亮类型                               | HIGHLIGHT                         | 🟢   |
| `ID`                             | `int,`                    | 不明                                   | —                                 | ⚪   |
| `IncludeFile`                    | `"路径",`                 | 引入 FDF                               | 顶层                              | 🟢   |
| `Layer`                          | `Layer "ARTWORK" { }`     | 绘制层                                 | S                                 | 🔵   |
| `LayerStyle`                     | `"A\|B"`                  | 层样式（§10.3）                        | 全部                              | 🔵   |
| `ListBoxBorder`                  | `real,`                   | 边距                                   | LISTBOX                           | 🟡   |
| `ListBoxItem`                    | `ADDEND, "名",`           | 添加项                                 | LISTBOX                           | 🟡   |
| `ListBoxItemHeight`              | `real,`                   | 项高                                   | LISTBOX                           | 🟡   |
| `ListBoxScrollBar`               | `"子Frame"`               | 滚动条                                 | LISTBOX                           | 🟡   |
| `ListBoxStyle`                   | `"",`                     | 不明                                   | LISTBOX                           | ⚪   |
| `MenuBorder`                     | `real,`                   | 边距                                   | MENU                              | 🔵   |
| `MenuItem`                       | `"文字", -2,`             | 添加选项                               | MENU                              | 🔵   |
| `MenuItemHeight`                 | `real,`                   | 选项高度                               | MENU                              | 🔵   |
| `MenuTextHighlightColor`         | `r g b a,`                | 悬停文字颜色                           | MENU                              | 🟡   |
| `NormalText`                     | `"String模板" "文字",`    | 普通文字                               | SIMPLEBUTTON                      | 🔵   |
| `NormalTexture`                  | `"Texture模板/文件",`     | 普通贴图                               | SIMPLEBUTTON                      | 🔵   |
| `PopupArrowFrame`                | `"子Frame"`               | 箭头                                   | POPUPMENU                         | 🔵   |
| `PopupButtonInset`               | `real,`                   | 内缩                                   | POPUPMENU                         | 🟡   |
| `PopupMenuFrame`                 | `"子Frame"`               | 弹出的 MENU                            | POPUPMENU                         | 🔵   |
| `PopupTitleFrame`                | `"子Frame"`               | 当前选项按钮                           | POPUPMENU                         | 🔵   |
| `PushedTexture`                  | `"Texture模板/文件",`     | 按下贴图                               | SIMPLEBUTTON                      | 🔵   |
| `RadioItem`                      | `"子Frame",`              | 单选组成员                             | RADIOGROUP                        | 🟡   |
| `ScrollBarDecButtonFrame`        | `"子Frame"`               | 减少按钮                               | SCROLLBAR                         | 🔵   |
| `ScrollBarIncButtonFrame`        | `"子Frame"`               | 增加按钮                               | SCROLLBAR                         | 🔵   |
| `SetAllPoints`                   | 开关                      | 与父级同矩形                           | 全部                              | 🟢   |
| `SetPoint`                       | `点, "目标", 点, x, y,`   | 定位                                   | 全部                              | 🟢   |
| `SliderInitialValue`             | `real,`                   | 初始值                                 | SLIDER                            | 🟢   |
| `SliderLayoutHorizontal`         | 开关                      | 水平（默认）                           | SLIDER                            | 🟢   |
| `SliderLayoutVertical`           | 开关                      | 垂直                                   | SLIDER                            | 🟢   |
| `SliderMaxValue`                 | `real,`                   | 最大值（默认 100）                     | SLIDER                            | 🟢   |
| `SliderMinValue`                 | `real,`                   | 最小值（默认 0）                       | SLIDER                            | 🟢   |
| `SliderStepSize`                 | `real,`                   | 步长                                   | SLIDER                            | 🟢   |
| `SliderThumbButtonFrame`         | `"子Frame"`               | 滑块按钮                               | SLIDER                            | 🟢   |
| `SpriteCamera`                   | `int,`                    | 推测为摄像机索引                       | MODEL/SPRITE/STATUSBAR            | ⚪   |
| `SpriteScale`                    | `x 0 0,`                  | 模型缩放                               | MODEL/SPRITE/STATUSBAR            | 🔵   |
| `StatusBarSprite`                | `"模型"`                  | 状态条模型                             | STATUSBAR                         | 🟡   |
| `String`                         | `String "名" { }`         | 文字子元素                             | S                                 | 🟢   |
| `StringList`                     | `StringList { 键 "值", }` | 本地化字符串                           | 顶层                              | 🔵   |
| `TabFocusDefault`                | 开关                      | 默认 Tab 焦点                          | F                                 | ⚪   |
| `TabFocusNext`                   | `"Frame名"`               | Tab 跳转目标                           | F                                 | 🟡   |
| `TabFocusPush`                   | 开关                      | 让子按钮快捷键生效                     | FRAME                             | 🟡   |
| `TexCoord`                       | `l, r, t, b,`             | 纹理坐标                               | Texture                           | 🔵   |
| `Text`                           | `"文字/键"`               | 初始文字                               | TEXT/String/LISTBOXITEM           | 🟢   |
| `TextAreaInset`                  | `real,`                   | 内边距                                 | TEXTAREA                          | 🟢   |
| `TextAreaLineGap`                | `real,`                   | 行间距                                 | TEXTAREA                          | 🟢   |
| `TextAreaLineHeight`             | `real,`                   | 行高                                   | TEXTAREA                          | 🟢   |
| `TextAreaMaxLines`               | `int,`                    | 最大行数                               | TEXTAREA                          | 🟡   |
| `TextAreaScrollBar`              | `"子Frame"`               | 滚动条                                 | TEXTAREA                          | 🟢   |
| `TextLength`                     | `int,`                    | 推测为预留字符数                       | String                            | ⚪   |
| `Texture`                        | `Texture "名" { }`        | 图片子元素                             | S                                 | 🟢   |
| `ToolTip`                        | `"Frame名"`               | 自动设置 Tooltip                       | F                                 | 🔵   |
| `UseActiveContext`               | 开关                      | 按当前 createContext 查找              | 全部                              | 🟢   |
| `UseBackdrop`                    | `"Backdrop模板"`          | 使用 Backdrop 模板                     | S                                 | 🔵   |
| `UseHighlight`                   | `"Texture模板"`           | 悬停高亮贴图                           | SIMPLEBUTTON                      | 🔵   |
| `Width`                          | `real,`                   | 宽度                                   | 全部                              | 🟢   |

---

## 15. DecorateFileNames、皮肤键与字体

### 15.1 原理 🟢

`DecorateFileNames,` 会让该 Frame（及其 Texture/String）中的**文件名、字体名先被当作“皮肤键（Skin Key）”**，到 `UI\war3skins.txt` 中查找真正的路径。

```text
FDF:  BackdropBackground "EscMenuBackground",   + DecorateFileNames
                │
                ▼  查 war3skins.txt
[Default]  EscMenuBackground=UI\Widgets\EscMenu\Human\human-options-menu-background.blp
[Orc]      EscMenuBackground=UI\Widgets\EscMenu\Orc\orc-options-menu-background.blp
[NightElf] ...       [Undead] ...
                │
                ▼
根据玩家种族自动选择对应贴图（种族段覆盖 [Default]）
```

> 💡 好处：**一份 FDF 自动适配四个种族**的 UI 风格。
>
> 💡 地图可以导入 `war3mapSkin.txt`，用同样的格式覆盖皮肤键。
>
> ⚠️ 没有 `DecorateFileNames` 时写皮肤键（如 `"EscMenuBackground"`）会被当作文件路径，图片显示不出来（常见为绿色/黑色方块）。反过来，开了 `DecorateFileNames` 再写真实路径时是否能自动回退，社区没有定论——💡 **建议：开了 DecorateFileNames 就只写皮肤键，写真实路径就不要开**。

### 15.2 常用皮肤键（`[Default]` 段的值，已核对 war3skins.txt） 🟢

| 皮肤键                                                           | 默认路径（人族）                                                            | 用途                       |
| ---------------------------------------------------------------- | --------------------------------------------------------------------------- | -------------------------- |
| `MasterFont`                                                     | `Fonts\FRIZQT__.TTF`                                                        | 主字体                     |
| `EscMenuTextFont`                                                | `Fonts\FRIZQT__.TTF`                                                        | Esc 菜单字体               |
| `InfoPanelTextFont`                                              | `Fonts\FRIZQT__.TTF`                                                        | 信息面板字体               |
| `ChatFont` / `TextTagFont`                                       | `Fonts\FRIZQT__.TTF`                                                        | 聊天 / 漂浮文字字体        |
| `EscMenuBackground`                                              | `UI\Widgets\EscMenu\Human\human-options-menu-background.blp`                | 菜单背景                   |
| `EscMenuBorder`                                                  | `UI\Widgets\EscMenu\Human\human-options-menu-border.blp`                    | 菜单边框                   |
| `EscMenuButtonBackground`                                        | `UI\Widgets\EscMenu\Human\human-options-menu-background.blp`                | 按钮背景                   |
| `EscMenuButtonDisabledBackground`                                | `...\human-options-button-background-disabled.blp`                          | 按钮禁用背景               |
| `EscMenuButtonBorder`                                            | `...\human-options-button-border-up.blp`                                    | 按钮边框                   |
| `EscMenuButtonMouseOverHighlight`                                | `...\human-options-button-highlight.blp`                                    | 按钮悬停高亮               |
| `EscMenuEditBoxBackground` / `EscMenuEditBoxBorder`              | `...\editbox-background.blp` / `...\editbox-border.blp`                     | 输入框                     |
| `EscMenuCheckBoxBackground` / `EscMenuCheckBoxCheckHighlight`    | `...\checkbox-background.blp` / `...\checkbox-check.blp`                    | 勾选框                     |
| `EscMenuSliderBackground`                                        | `...\slider-background.blp`                                                 | 滑轨                       |
| `EscMenuPopupMenuArrow`                                          | `UI\Widgets\Glues\GlueScreen-Pulldown-Arrow.blp`                            | 下拉箭头                   |
| `ToolTipBackground` / `ToolTipBorder`                            | `UI\Widgets\ToolTips\Human\human-tooltip-background.blp` / `...-border.blp` | 提示框                     |
| `QuestDialogNormalBackground` / `QuestDialogCompletedBackground` | `...\quest-normal-background.blp` / `...\quest-completed-background.blp`    | 任务按钮                   |
| `GoldIcon` / `LumberIcon` / `SupplyIcon`                         | `UI\Feedback\Resources\ResourceGold.blp` 等                                 | 资源图标                   |
| `UpperMenuButtonTexture`                                         | `UI\Widgets\Console\Human\human-console-buttonstates2.blp`                  | 顶部菜单按钮（4 状态竖排） |
| `ConsoleTexture01` ～ `04`                                       | `UI\Console\Human\HumanUITile01` ～ `04`                                    | 底部控制台贴图             |
| `ReplayCheckBoxCheck`                                            | `...\checkbox-check.blp`                                                    | 录像勾选                   |

> 💡 想找更多皮肤键：用 CascView 打开游戏，导出 `UI\war3skins.txt` 查看。

### 15.3 字体 🟢

| 写法                                                  | 说明                                                     |
| ----------------------------------------------------- | -------------------------------------------------------- |
| `FrameFont "MasterFont", 0.012, "",`                  | TEXT 等用 `FrameFont`；配合 `DecorateFileNames` 用皮肤键 |
| `FrameFont "Fonts\FRIZQT__.TTF", 0.012, "",`          | 不开 `DecorateFileNames` 时直接写字体文件                |
| `Font "InfoPanelTextFont", 0.009,`                    | String（SimpleFrame）用 `Font`，⚠️ **必填**              |
| `BlzFrameSetFont(f, "Fonts\\FRIZQT__.TTF", 0.012, 0)` | 脚本修改字体（第 4 个参数是标志，一般 0）                |

> 💡 中文客户端中 `FRIZQT__.TTF` 会被替换为支持中文的字体，所以直接用 `MasterFont` / `Fonts\FRIZQT__.TTF` 一般能正常显示中文。也可以导入自定义 `.ttf` 字体并写它的导入路径。
>
> 💡 常见字号：0.009～0.010（小字/说明）、0.011～0.013（正文/按钮）、0.015～0.020（标题）。

---

## 16. StringList 与本地化字符串

### 16.1 语法 🔵

```fdf
StringList {
    MY_PANEL_TITLE   "英雄属性",           // 键 "值",
    MY_PANEL_DESC    "这是一段很长的描述，
可以直接换行写",                            // 值可以跨行
    KeyMyButton1     "1",                  // 也可用作 ControlShortcutKey
}
```

- 只能写在**顶层**；一个文件可以有多个 StringList。
- 键遵循 JASS 标识符规则（字母开头，字母/数字/下划线）。
- ⚠️ 值中**没有转义**，不能包含 `"`。

### 16.2 使用方式

| 位置 | 用法                                                       |
| ---- | ---------------------------------------------------------- |
| FDF  | `Text "MY_PANEL_TITLE",`——如果键存在则显示值，否则原样显示 |
| FDF  | `ControlShortcutKey "KeyMyButton1",`                       |
| 脚本 | `GetLocalizedString("MY_PANEL_TITLE")`                     |

> 💡 原版大量使用 `KEY_OK`、`KEY_CANCEL`、`KEY_QUESTS`、`KEY_MENU`、`KEY_ALLIES` 等键（原版 GlobalStrings 等文件中定义），引用它们可以自动适配游戏语言。
>
> 💡 只包含 StringList 的 FDF 也需要通过 TOC 加载。

---

## 17. 脚本交互（JASS / Lua 原生函数）

> 下表使用 JASS 签名风格；Lua 中调用方式完全相同（Lua 的字符串反斜杠要写 `\\`）。`framehandle` 简写为 `frame`。

### 17.1 加载与创建 🟢

| 函数                                                                                            | 说明                                                                                                                                                                                  |
| ----------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `BlzLoadTOCFile(string toc) → boolean`                                                          | 加载 TOC；返回值只表示 TOC 是否找到                                                                                                                                                   |
| `BlzCreateFrame(string name, frame owner, int priority, int ctx) → frame`                       | 创建 Frame 家族的 MainFrame（含 FDF 子级）                                                                                                                                            |
| `BlzCreateSimpleFrame(string name, frame owner, int ctx) → frame`                               | 创建 SimpleFrame 家族的 MainFrame                                                                                                                                                     |
| `BlzCreateFrameByType(string type, string name, frame owner, string inherits, int ctx) → frame` | 按类型创建，可继承任意已加载 MainFrame（`inherits` 可为 `""`）。继承带子级的模板时，背景/文字等子 Frame 也会一起生成（例如继承 `"QuestMainListScrollBar"` 得到带 Esc 菜单贴图的滑块） |
| `BlzDestroyFrame(frame f)`                                                                      | 销毁。⚠️ 社区有报告某些情况下销毁会引发问题，很多人更倾向“隐藏 + 复用”                                                                                                                |
| `BlzGetFrameByName(string name, int ctx) → frame`                                               | 按名字取 Frame（同名同 ctx 时返回最新创建的）                                                                                                                                         |
| `BlzGetOriginFrame(originframetype t, int index) → frame`                                       | 取原版 UI 入口（§17.4）                                                                                                                                                               |

> 💡 `priority` 参数通常写 0。
>
> 💡 `owner` 选择：Frame 家族用 `BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0)`；SimpleFrame 家族用 `BlzGetFrameByName("ConsoleUI", 0)`。

### 17.2 布局与外观 🟢

| 函数                                                                        | 说明                                            |
| --------------------------------------------------------------------------- | ----------------------------------------------- |
| `BlzFrameSetPoint(f, point, relative, relPoint, x, y)`                      | 相对定位                                        |
| `BlzFrameSetAbsPoint(f, point, x, y)`                                       | 绝对坐标定位（屏幕坐标）                        |
| `BlzFrameClearAllPoints(f)`                                                 | 清除所有定位点（重新定位前通常要先清除）        |
| `BlzFrameSetAllPoints(f, relative)`                                         | 与目标同矩形                                    |
| `BlzFrameSetSize(f, w, h)` / `BlzFrameGetWidth(f)` / `BlzFrameGetHeight(f)` | 尺寸                                            |
| `BlzFrameSetVisible(f, bool)` / `BlzFrameIsVisible(f)`                      | 显示/隐藏                                       |
| `BlzFrameSetAlpha(f, 0~255)`                                                | 透明度                                          |
| `BlzFrameSetScale(f, real)`                                                 | 缩放（同时影响子级）                            |
| `BlzFrameSetLevel(f, int)`                                                  | 层级                                            |
| `BlzFrameSetParent(f, parent)` / `BlzFrameGetParent(f)`                     | 父级                                            |
| `BlzFrameSetTexture(f, file, flag, blend)`                                  | 换图（flag 一般写 0；blend 为 true 时启用透明） |
| `BlzFrameSetVertexColor(f, BlzConvertColor(a, r, g, b))`                    | 着色                                            |
| `BlzFrameSetModel(f, file, cameraIndex)`                                    | 换模型                                          |
| `BlzFrameSetSpriteAnimate(f, primaryProp, flags)`                           | 切换 SPRITE 动画                                |
| `BlzFrameSetTooltip(f, tooltipFrame)`                                       | 设置悬停提示（悬停时显示 tooltipFrame）         |

### 17.3 文本、数值、状态 🟢

| 函数                                                                            | 说明                                                 |
| ------------------------------------------------------------------------------- | ---------------------------------------------------- |
| `BlzFrameSetText(f, s)` / `BlzFrameGetText(f)`                                  | 文字（TEXT、按钮、EDITBOX、String、TEXTAREA）        |
| `BlzFrameAddText(f, s)`                                                         | 追加一行（TEXTAREA）                                 |
| `BlzFrameSetTextSizeLimit(f, n)`                                                | 输入长度限制                                         |
| `BlzFrameSetTextColor(f, color)`                                                | 文字颜色                                             |
| `BlzFrameSetFont(f, file, height, flags)`                                       | 字体                                                 |
| `BlzFrameSetTextAlignment(f, vert, horz)`                                       | 对齐（⚠️ 先垂直后水平）                              |
| `BlzFrameSetValue(f, v)` / `BlzFrameGetValue(f)`                                | 值（SLIDER、SIMPLESTATUSBAR、STATUSBAR、POPUPMENU…） |
| `BlzFrameSetMinMaxValue(f, min, max)` / `BlzFrameSetStepSize(f, step)`          | 范围/步长                                            |
| `BlzFrameSetEnable(f, bool)` / `BlzFrameGetEnable(f)`                           | 启用/禁用                                            |
| `BlzFrameSetFocus(f, bool)`                                                     | 焦点                                                 |
| `BlzFrameClick(f)`                                                              | 模拟点击                                             |
| `BlzFrameCageMouse(f, bool)`                                                    | 把鼠标限制在 Frame 范围内                            |
| `BlzFrameGetName(f)` / `BlzFrameGetChildrenCount(f)` / `BlzFrameGetChild(f, i)` | 遍历（较新版本才有，约 1.32.6+）                     |
| `BlzHideOriginFrames(bool)`                                                     | 隐藏原版 UI 大部分元素                               |
| `BlzEnableUIAutoPosition(bool)`                                                 | 关闭后原版 UI 不会自动复位（移动原版 Frame 前常用）  |
| `BlzGetLocalClientWidth()` / `BlzGetLocalClientHeight()`                        | 本地分辨率（⚠️ 异步值，只能用于本地 UI 计算）        |

### 17.4 ORIGIN_FRAME（原版入口） 🔵

| 常量                                                                                                | 说明                                        |
| --------------------------------------------------------------------------------------------------- | ------------------------------------------- |
| `ORIGIN_FRAME_GAME_UI`                                                                              | **Frame 家族根**，自定义 Frame 最常用的父级 |
| `ORIGIN_FRAME_WORLD_FRAME`                                                                          | 3D 游戏世界画面                             |
| `ORIGIN_FRAME_SIMPLE_UI_PARENT`                                                                     | SimpleFrame 相关父级                        |
| `ORIGIN_FRAME_COMMAND_BUTTON` (0～11)                                                               | 命令卡按钮                                  |
| `ORIGIN_FRAME_ITEM_BUTTON` (0～5)                                                                   | 物品栏按钮                                  |
| `ORIGIN_FRAME_HERO_BAR` / `HERO_BUTTON` / `HERO_HP_BAR` / `HERO_MANA_BAR` / `HERO_BUTTON_INDICATOR` | 左侧英雄栏                                  |
| `ORIGIN_FRAME_MINIMAP` / `MINIMAP_BUTTON` (0～4)                                                    | 小地图及其按钮                              |
| `ORIGIN_FRAME_SYSTEM_BUTTON` (0～3)                                                                 | 顶部菜单/任务/盟友/聊天按钮                 |
| `ORIGIN_FRAME_PORTRAIT` / `PORTRAIT_HP_TEXT` / `PORTRAIT_MANA_TEXT`                                 | 头像与生命/魔法文字                         |
| `ORIGIN_FRAME_TOOLTIP` / `ORIGIN_FRAME_UBERTOOLTIP`                                                 | 原版提示框                                  |
| `ORIGIN_FRAME_CHAT_MSG` / `UNIT_MSG` / `TOP_MSG`                                                    | 聊天、单位消息、顶部消息                    |
| `ORIGIN_FRAME_UNIT_PANEL_BUFF_BAR` / `UNIT_PANEL_BUFF_BAR_LABEL`                                    | 单位面板的 Buff 栏                          |

### 17.5 事件 FRAMEEVENT 🟢

| 常量                                                 | 触发时机                                               | 常见类型                   |
| ---------------------------------------------------- | ------------------------------------------------------ | -------------------------- |
| `FRAMEEVENT_CONTROL_CLICK`                           | 点击                                                   | 按钮类、SIMPLEBUTTON、TEXT |
| `FRAMEEVENT_MOUSE_ENTER` / `MOUSE_LEAVE`             | 鼠标进入/离开                                          | 大部分可交互 Frame         |
| `FRAMEEVENT_MOUSE_UP`                                | 鼠标松开                                               | 同上                       |
| `FRAMEEVENT_MOUSE_DOWN` / `MOUSE_DOUBLECLICK`        | ⚠️ 据报告基本不会触发                                  | —                          |
| `FRAMEEVENT_MOUSE_WHEEL`                             | 滚轮（`BlzGetTriggerFrameValue()` > 0 向上，< 0 向下） | 同上                       |
| `FRAMEEVENT_CHECKBOX_CHECKED` / `CHECKBOX_UNCHECKED` | 勾选/取消                                              | CHECKBOX                   |
| `FRAMEEVENT_EDITBOX_TEXT_CHANGED` / `EDITBOX_ENTER`  | 文字改变 / 回车                                        | EDITBOX                    |
| `FRAMEEVENT_POPUPMENU_ITEM_CHANGED`                  | 选项改变                                               | POPUPMENU                  |
| `FRAMEEVENT_SLIDER_VALUE_CHANGED`                    | 值改变                                                 | SLIDER                     |
| `FRAMEEVENT_SPRITE_ANIM_UPDATE`                      | 动画更新                                               | SPRITE                     |
| `FRAMEEVENT_DIALOG_ACCEPT` / `DIALOG_CANCEL`         | 确定/取消                                              | DIALOG                     |

事件回调中可用：`BlzGetTriggerFrame()`、`BlzGetTriggerFrameEvent()`、`BlzGetTriggerFrameValue()`、`BlzGetTriggerFrameText()`、`GetTriggerPlayer()`。

```lua
local t = CreateTrigger()
BlzTriggerRegisterFrameEvent(t, myButton, FRAMEEVENT_CONTROL_CLICK)
TriggerAddAction(t, function()
    local p = GetTriggerPlayer()            -- 谁点的
    local f = BlzGetTriggerFrame()          -- 点的哪个
    if GetLocalPlayer() == p then           -- 释放焦点（只对点击者本地执行）
        BlzFrameSetEnable(f, false)
        BlzFrameSetEnable(f, true)
    end
    print(GetPlayerName(p) .. " 点击了按钮")
end)
```

### 17.6 多人游戏要点 ⚠️

1. **为所有玩家创建 Frame**，不要在 `GetLocalPlayer()` 判断里创建（否则句柄不同步 → 掉线）。
2. 需要“只给某个玩家看”时，创建后用 `if GetLocalPlayer() == p then BlzFrameSetVisible(f, true) end`。
3. Frame 事件是**同步的**，事件回调里可以安全地改游戏状态；但 `BlzFrameGetText`、`BlzFrameGetValue` 等**读取到的是本地值**，不要直接用于同步逻辑——要用事件提供的 `BlzGetTriggerFrameText()` / `BlzGetTriggerFrameValue()`。
4. 修改 UI 外观（文字、贴图、可见性）可以在本地块中执行，不会导致不同步。

---

## 18. 原版 UI 结构与内置 Frame 名称

> 以下层级来自 Tasyen 的实测整理（`[n]` 为子级索引，不同版本可能不同；`"名字", ctx` 表示可用 `BlzGetFrameByName("名字", ctx)` 取到）。

### 18.1 ConsoleUI（SimpleFrame 家族的根） 🔵

```text
"ConsoleUI"                                    ← BlzGetFrameByName("ConsoleUI", 0)
 ├─ "ConsoleTopBar" / "ConsoleBottomBar"       ← 控制台上下贴图（Reforged）
 │    └─ "CommandBarFrame"                     ← 命令卡
 │         └─ "CommandButton_0" … "CommandButton_11"
 ├─ BottomCenter（单位信息区，按需切换面板）
 │    ├─ "SimpleInfoPanelUnitDetail"           ← 单个单位信息
 │    │    ├─ "SimpleNameValue"                ← 单位名称（String）
 │    │    ├─ "SimpleHeroLevelBar"             ← 英雄经验条
 │    │    ├─ "SimpleProgressIndicator"        ← 建造进度
 │    │    ├─ "SimpleUnitStatsPanel" → "SimpleClassValue"
 │    │    └─ "SimpleInfoPanelIconDamage"/"…Armor"/"…Rank"/"…Food"/"…Gold"/"…Hero"/"…Ally"
 │    │         └─ "InfoPanelIconValue", ctx / "InfoPanelIconLabel", ctx / "InfoPanelIconBackdrop", ctx
 │    ├─ "SimpleInfoPanelBuildingDetail"       ← 训练队列
 │    ├─ "SimpleInfoPanelCargoDetail"          ← 运输
 │    ├─ "SimpleInfoPanelItemDetail"           ← 地面物品
 │    ├─ "SimpleInventoryBar"
 │    │    └─ "InventoryButton_0" … "InventoryButton_5"
 │    └─ "SimpleInventoryCover"
 ├─ "ResourceBarFrame"                         ← 右上资源栏
 │    └─ "ResourceBarGoldText" / "ResourceBarLumberText" / "ResourceBarSupplyText" / "ResourceBarUpkeepText"
 ├─ "UpperButtonBarFrame"                      ← 左上菜单按钮
 │    └─ "UpperButtonBarQuestsButton" / "…MenuButton" / "…AlliesButton" / "…ChatButton"
 ├─ "MiniMapButtonBar"                         ← 小地图旁 5 个按钮
 └─ 英雄栏 / 闲置工人按钮 / 鼠标悬停信息框
```

### 18.2 GameUI（Frame 家族的根） 🔵

```text
ORIGIN_FRAME_GAME_UI
 ├─ ORIGIN_FRAME_WORLD_FRAME                   ← 游戏世界
 ├─ "ConsoleUIBackdrop"                        ← 底部控制台黑色背景（可作为“突破 4:3”的父级）
 ├─ ORIGIN_FRAME_PORTRAIT 的父级
 ├─ "MinimapFrame" 等
 ├─ "CinematicPanel"                           ← 电影模式（对话、头像）
 ├─ "ChatDialog" / "LogDialog"                 ← 聊天记录（F12）
 ├─ "AllianceDialog"                           ← 盟友（F11）
 ├─ "Leaderboard" / "Multiboard" / "TimerDialog" / "QuestDialog"（地图使用时才存在）
 └─ Esc 菜单（F10）
      └─ "EscMenuBackdrop"
           ├─ "EscMenuMainPanel" → "MainPanel" → "InsideMainPanel"
           │    └─ "PauseButton" "SaveGameButton" "LoadGameButton" "OptionsButton" "HelpButton" "TipsButton" "EndGameButton" "ReturnButton"
           └─ "EscMenuOptionsPanel" …
```

> 💡 自定义 Frame 以 priority 0 创建时会插入到 GameUI 的子级列表中，使其后原版 Frame 的索引后移——所以**不要依赖固定索引**取原版 Frame，优先用名字或 `ORIGIN_FRAME_*`。
>
> ⚠️ 很多原版 Frame 名字只有在该界面**至少显示过一次**后才能取到（例如物品栏、Esc 菜单的部分内容）。

---

## 19. 原版常用模板速查

### 19.1 `UI\FrameDef\UI\EscMenuTemplates.fdf`（游戏内风格，最常继承） 🟢

| 模板名                                                                                                                        | 类型            | 用途 / 继承方式                                                                         |
| ----------------------------------------------------------------------------------------------------------------------------- | --------------- | --------------------------------------------------------------------------------------- |
| `EscMenuButtonTemplate`                                                                                                       | GLUETEXTBUTTON  | 标准菜单按钮（0.228×0.035，`AUTOTRACK\|HIGHLIGHTONMOUSEOVER`）→ `INHERITS WITHCHILDREN` |
| `EscMenuButtonTextTemplate`                                                                                                   | TEXT            | 按钮文字 → `INHERITS`                                                                   |
| `EscMenuButtonBackdropTemplate` / `…PushedBackdropTemplate` / `…DisabledBackdropTemplate` / `…DisabledPushedBackdropTemplate` | BACKDROP        | 按钮各状态背景                                                                          |
| `EscMenuButtonMouseOverHighlightTemplate`                                                                                     | HIGHLIGHT       | 按钮悬停高亮                                                                            |
| `EscMenuControlBackdropTemplate`                                                                                              | BACKDROP        | 控件背景                                                                                |
| `EscMenuTitleTextTemplate`                                                                                                    | TEXT            | 标题文字（金色大字）                                                                    |
| `EscMenuLabelTextTemplate`                                                                                                    | TEXT            | 标签文字                                                                                |
| `EscMenuInfoTextTemplate`                                                                                                     | TEXT            | 说明文字                                                                                |
| `EscMenuCheckBoxTemplate`                                                                                                     | GLUECHECKBOX    | 勾选框 → `INHERITS WITHCHILDREN`                                                        |
| `EscMenuRadioButtonTemplate`                                                                                                  | GLUECHECKBOX    | 单选按钮外观                                                                            |
| `EscMenuEditBoxTemplate`                                                                                                      | EDITBOX         | 输入框 → `INHERITS WITHCHILDREN` + `EditTextFrame`                                      |
| `EscMenuEditBoxTextTemplate` / `EscMenuEditBoxBackdropTemplate`                                                               | TEXT / BACKDROP | 输入框文字 / 背景                                                                       |
| `EscMenuSliderTemplate`                                                                                                       | SLIDER          | 滑块                                                                                    |
| `EscMenuScrollBarTemplate`                                                                                                    | SCROLLBAR       | 滚动条                                                                                  |
| `EscMenuPopupMenuTemplate`                                                                                                    | POPUPMENU       | 下拉菜单                                                                                |
| `EscMenuPopupMenuMenuTemplate` / `…TitleTemplate` / `…ArrowTemplate`                                                          | MENU / …        | 下拉菜单组件                                                                            |
| `EscMenuTextAreaTemplate`                                                                                                     | TEXTAREA        | 多行文本                                                                                |

### 19.2 `UI\FrameDef\Glue\StandardTemplates.fdf`（游戏外 Glue 风格） 🔵

| 模板名                                                                                                                                                                    | 说明         |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------ |
| `StandardButtonTemplate` / `StandardBorderedButtonTemplate` / `StandardSmallButtonTemplate` / `StandardIconicButtonTemplate`                                              | 各种按钮     |
| `StandardButtonTextTemplate` / `StandardTitleTextTemplate` / `StandardLabelTextTemplate` / `StandardValueTextTemplate` / `StandardSmallTextTemplate`                      | 各种文字     |
| `StandardSliderTemplate` / `StandardScrollBarTemplate` / `StandardListBoxTemplate` / `StandardEditBoxTemplate` / `StandardPopupMenuTemplate` / `StandardCheckBoxTemplate` | 各种控件     |
| `StandardDialogTemplate` / `StandardFrameTemplate`                                                                                                                        | 对话框、框架 |
| `StandardHeavyBackdropTemplate` / `StandardMediumBackdropTemplate` / `StandardLightBackdropTemplate` / `StandardControlBackdropTemplate`                                  | 不同风格背景 |

> 💡 游戏内使用 Glue 模板时，稳妥做法是在自己的 FDF 中 `IncludeFile "UI\FrameDef\Glue\StandardTemplates.fdf",` 后再继承；游戏内能否直接用脚本创建它们请以实测为准。

### 19.3 其他可直接用的原版 MainFrame 🔵

| 名称                                                                                            | 出处                                   | 说明                                                                                                                  |
| ----------------------------------------------------------------------------------------------- | -------------------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| `ScriptDialogButton`                                                                            | `ScriptDialog.fdf`                     | 带文字的 Esc 风格按钮，**无需加载 TOC** 即可 `BlzCreateFrame("ScriptDialogButton", …)`，文字用 `BlzFrameSetText` 设置 |
| `QuestButtonBaseTemplate` / `QuestButtonBackdropTemplate` / `QuestButtonPushedBackdropTemplate` | `QuestDialog.fdf`                      | 任务风格的带边框背景，常用作面板/Tooltip 背景                                                                         |
| `EscMenuBackdrop` 风格                                                                          | `ScriptDialog.fdf` / `QuestDialog.fdf` | 菜单大背景参数：`CornerSize 0.048`、`BackgroundSize 0.128`（任务对话框为 0.256）、`Insets 0.01`                       |

```lua
-- 不写任何 FDF，直接用原版模板做一个按钮（Lua）
local btn = BlzCreateFrame("ScriptDialogButton", BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0), 0, 0)
BlzFrameSetAbsPoint(btn, FRAMEPOINT_CENTER, 0.4, 0.3)
BlzFrameSetSize(btn, 0.12, 0.035)
BlzFrameSetText(btn, "点我")

-- 用 BlzCreateFrameByType 继承原版背景
local bg = BlzCreateFrameByType("BACKDROP", "MyBg", BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0), "QuestButtonBaseTemplate", 0)
BlzFrameSetAbsPoint(bg, FRAMEPOINT_TOPLEFT, 0.6, 0.45)
BlzFrameSetSize(bg, 0.18, 0.1)
```

---

## 20. 完整实战示例

目标：做一个“英雄面板”，包含——Esc 菜单风格背景、标题、关闭按钮、名称输入框、难度滑块、确定按钮；以及一个 SimpleFrame 经验条。并处理多人游戏、焦点、读档等问题。

### 20.1 文件清单

| 导入路径                        | 内容             |
| ------------------------------- | ---------------- |
| `war3mapImported\HeroPanel.toc` | TOC 清单         |
| `war3mapImported\HeroPanel.fdf` | FDF 定义         |
| 地图脚本（Lua）                 | 加载、创建、事件 |

### 20.2 HeroPanel.toc

```text
war3mapImported\HeroPanel.fdf


```

> ⚠️ 结尾保留空行（见 §3.3）。

### 20.3 HeroPanel.fdf（逐行标注）

```fdf
// ================================================================
// HeroPanel.fdf —— 英雄面板示例
// ================================================================

// 引入原版 Esc 菜单模板，下面才能 INHERITS 它们
IncludeFile "UI\FrameDef\UI\EscMenuTemplates.fdf",

// 本地化字符串：Text "HP_TITLE" 会显示为 "英雄面板"
StringList {
    HP_TITLE       "英雄面板",
    HP_NAME_LABEL  "名称：",
    HP_LEVEL_LABEL "难度：",
    HP_OK          "确定",
    HP_CLOSE       "关闭",
}

// ----------------------------------------------------------------
// MainFrame 1：面板本体（Frame 家族）
// ----------------------------------------------------------------
Frame "BACKDROP" "HeroPanel" {
    Width  0.32,
    Height 0.22,
    SetPoint CENTER, "ConsoleUI", CENTER, 0.0, 0.05,   // 屏幕中心稍偏上；脚本中也可以重新定位

    // —— 背景：和原版 ScriptDialog 一样的参数，使用皮肤键（自动适配种族）——
    DecorateFileNames,
    BackdropTileBackground,
    BackdropBackground       "EscMenuBackground",
    BackdropCornerFlags      "UL|UR|BL|BR|T|L|B|R",
    BackdropCornerSize       0.048,
    BackdropBackgroundSize   0.128,
    BackdropBackgroundInsets 0.01 0.01 0.01 0.01,
    BackdropEdgeFile         "EscMenuBorder",
    BackdropBlendAll,

    // —— 标题：继承文字样式（TEXT 模板没有子级，不需要 WITHCHILDREN）——
    Frame "TEXT" "HeroPanelTitle" INHERITS "EscMenuTitleTextTemplate" {
        UseActiveContext,                                   // 多实例时按各自的 createContext 定位
        SetPoint TOP, "HeroPanel", TOP, 0.0, -0.028,
        Text "HP_TITLE",
    }

    // —— 关闭按钮：按钮模板有子级（背景/高亮），必须 WITHCHILDREN ——
    Frame "GLUETEXTBUTTON" "HeroPanelCloseButton" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
        UseActiveContext,
        Width  0.06,
        Height 0.028,
        SetPoint TOPRIGHT, "HeroPanel", TOPRIGHT, -0.022, -0.02,
        ButtonText "HeroPanelCloseButtonText",              // 功能性子 Frame：显示按钮文字
        Frame "TEXT" "HeroPanelCloseButtonText" INHERITS "EscMenuButtonTextTemplate" {
            Text "HP_CLOSE",
        }
    }

    // —— 名称：标签 + 输入框 ——
    Frame "TEXT" "HeroPanelNameLabel" INHERITS "EscMenuLabelTextTemplate" {
        UseActiveContext,
        SetPoint TOPLEFT, "HeroPanel", TOPLEFT, 0.03, -0.07,
        Text "HP_NAME_LABEL",
    }

    Frame "EDITBOX" "HeroPanelNameEdit" INHERITS WITHCHILDREN "EscMenuEditBoxTemplate" {
        UseActiveContext,
        Width  0.19,
        Height 0.032,
        SetPoint LEFT, "HeroPanelNameLabel", RIGHT, 0.01, 0.0,   // 目标写在上方 → 已创建 ✔
        EditMaxChars 36,                                         // ⚠️ 按字节：约 12 个汉字
        EditTextFrame "HeroPanelNameEditText",                   // 原版模板没有文字子级，需要自己补
        Frame "TEXT" "HeroPanelNameEditText" INHERITS "EscMenuEditBoxTextTemplate" {
            FrameFont "MasterFont", 0.012, "",                   // 覆盖模板字号
        }
    }

    // —— 难度：标签 + 滑块 + 数值 ——
    Frame "TEXT" "HeroPanelLevelLabel" INHERITS "EscMenuLabelTextTemplate" {
        UseActiveContext,
        SetPoint TOPLEFT, "HeroPanelNameLabel", BOTTOMLEFT, 0.0, -0.035,
        Text "HP_LEVEL_LABEL",
    }

    Frame "SLIDER" "HeroPanelLevelSlider" INHERITS WITHCHILDREN "EscMenuSliderTemplate" {
        UseActiveContext,
        Width 0.15,
        SetPoint LEFT, "HeroPanelLevelLabel", RIGHT, 0.01, 0.0,
        SliderMinValue     1,
        SliderMaxValue     3,
        SliderInitialValue 1,
        SliderStepSize     1,
    }

    Frame "TEXT" "HeroPanelLevelValue" INHERITS "EscMenuInfoTextTemplate" {
        UseActiveContext,
        SetPoint LEFT, "HeroPanelLevelSlider", RIGHT, 0.012, 0.0,
        Text "1",
    }

    // —— 确定按钮 ——
    Frame "GLUETEXTBUTTON" "HeroPanelOkButton" INHERITS WITHCHILDREN "EscMenuButtonTemplate" {
        UseActiveContext,
        Width  0.12,
        Height 0.035,
        SetPoint BOTTOM, "HeroPanel", BOTTOM, 0.0, 0.025,
        ButtonText "HeroPanelOkButtonText",
        Frame "TEXT" "HeroPanelOkButtonText" INHERITS "EscMenuButtonTextTemplate" {
            Text "HP_OK",
        }
    }
}

// ----------------------------------------------------------------
// MainFrame 2：经验条（SimpleFrame 家族，不受 4:3 限制，位于普通 Frame 之下）
// ----------------------------------------------------------------
Frame "SIMPLESTATUSBAR" "HeroExpBar" {
    Width  0.25,
    Height 0.012,
    BarTexture "Replaceabletextures\Teamcolor\Teamcolor04.blp",     // 黄色（玩家 5 的队伍色）

    Layer "BACKGROUND" {                                           // 底色
        Texture "HeroExpBarBackground" {
            File "Replaceabletextures\Teamcolor\Teamcolor20.blp",  // 煤灰色
            SetAllPoints,
        }
    }

    Frame "SIMPLEFRAME" "HeroExpBarTextFrame" {                    // 子 SimpleFrame：让文字盖在进度条上
        DecorateFileNames,                                         // 让下面的 "MasterFont" 按皮肤键解析（同原版 ResourceBar.fdf）
        SetAllPoints,
        String "HeroExpBarText" {
            Font "MasterFont", 0.009,                              // ⚠️ String 必须写字体
            FontColor 1.0 1.0 1.0 1.0,
            FontShadowColor 0.0 0.0 0.0 0.9,
            FontShadowOffset 0.001 -0.001,
            Anchor CENTER, 0.0, 0.0,
            Text "0 %",
        }
    }
}
```

> 💡 `String` 的字体使用皮肤键 `"MasterFont"`，因此所在的 `HeroExpBarTextFrame` 写了 `DecorateFileNames`（📌 原版 `ResourceBar.fdf` 也是这样做的）。不想用皮肤键时，也可以直接写真实路径 `"Fonts\FRIZQT__.TTF"`。

### 20.4 Lua 脚本（逐行标注）

```lua
HeroPanel = {}
HeroPanel.data = {}   -- 每个玩家的输入：data[玩家编号] = { name = "", level = 1 }

-- 释放焦点：只在点击者本地执行，避免按钮/输入框“吃掉”快捷键
local function ReleaseFocus(frame, player)
    if GetLocalPlayer() == player then
        BlzFrameSetEnable(frame, false)
        BlzFrameSetEnable(frame, true)
    end
end

-- 小工具：给 Frame 注册事件
local function OnFrameEvent(frame, eventType, callback)
    local t = CreateTrigger()
    BlzTriggerRegisterFrameEvent(t, frame, eventType)
    TriggerAddAction(t, callback)
    return t
end

-- 只对某个玩家显示/隐藏（创建是全员的，可见性是本地的）
local function SetVisibleFor(frame, player, flag)
    if GetLocalPlayer() == player then
        BlzFrameSetVisible(frame, flag)
    end
end

function HeroPanel.Create()
    -- ① 加载 TOC（注意 Lua 字符串里反斜杠写两个）
    if not BlzLoadTOCFile("war3mapImported\\HeroPanel.toc") then
        print("|cffff0000HeroPanel.toc 未找到，请检查导入路径|r")
        return
    end

    local gameUI    = BlzGetOriginFrame(ORIGIN_FRAME_GAME_UI, 0)
    local consoleUI = BlzGetFrameByName("ConsoleUI", 0)

    -- ② 创建主面板（所有玩家都创建！），默认隐藏
    HeroPanel.main = BlzCreateFrame("HeroPanel", gameUI, 0, 0)
    BlzFrameSetVisible(HeroPanel.main, false)

    -- ③ 用名字 + createContext(0) 取出 FDF 中的子 Frame
    HeroPanel.nameEdit    = BlzGetFrameByName("HeroPanelNameEdit", 0)
    HeroPanel.slider      = BlzGetFrameByName("HeroPanelLevelSlider", 0)
    HeroPanel.levelValue  = BlzGetFrameByName("HeroPanelLevelValue", 0)
    HeroPanel.okButton    = BlzGetFrameByName("HeroPanelOkButton", 0)
    HeroPanel.closeButton = BlzGetFrameByName("HeroPanelCloseButton", 0)

    -- ④ 打开面板的按钮：不用写 FDF，直接用原版 "ScriptDialogButton"
    HeroPanel.toggle = BlzCreateFrame("ScriptDialogButton", gameUI, 0, 0)
    BlzFrameSetSize(HeroPanel.toggle, 0.09, 0.03)
    BlzFrameSetAbsPoint(HeroPanel.toggle, FRAMEPOINT_TOPLEFT, 0.01, 0.55)
    BlzFrameSetText(HeroPanel.toggle, "英雄面板")

    -- ⑤ 经验条：SimpleFrame 用 BlzCreateSimpleFrame，父级用 "ConsoleUI"
    HeroPanel.expBar  = BlzCreateSimpleFrame("HeroExpBar", consoleUI, 0)
    HeroPanel.expText = BlzGetFrameByName("HeroExpBarText", 0)
    BlzFrameSetAbsPoint(HeroPanel.expBar, FRAMEPOINT_TOP, 0.4, 0.57)
    BlzFrameSetMinMaxValue(HeroPanel.expBar, 0, 100)
    HeroPanel.SetExp(0)

    HeroPanel.RegisterEvents()
end

function HeroPanel.SetExp(percent)
    BlzFrameSetValue(HeroPanel.expBar, percent)
    BlzFrameSetText(HeroPanel.expText, string.format("%d %%", percent))   -- %% 输出一个 %
end

function HeroPanel.GetData(p)
    local id = GetPlayerId(p)
    HeroPanel.data[id] = HeroPanel.data[id] or { name = "", level = 1 }
    return HeroPanel.data[id]
end

function HeroPanel.RegisterEvents()
    -- 打开/关闭切换
    OnFrameEvent(HeroPanel.toggle, FRAMEEVENT_CONTROL_CLICK, function()
        local p = GetTriggerPlayer()
        ReleaseFocus(HeroPanel.toggle, p)
        if GetLocalPlayer() == p then
            BlzFrameSetVisible(HeroPanel.main, not BlzFrameIsVisible(HeroPanel.main))
        end
    end)

    -- 关闭按钮
    OnFrameEvent(HeroPanel.closeButton, FRAMEEVENT_CONTROL_CLICK, function()
        local p = GetTriggerPlayer()
        ReleaseFocus(HeroPanel.closeButton, p)
        SetVisibleFor(HeroPanel.main, p, false)
    end)

    -- 输入框：文字变化时记录（用事件提供的同步值，而不是 BlzFrameGetText 的本地值）
    OnFrameEvent(HeroPanel.nameEdit, FRAMEEVENT_EDITBOX_TEXT_CHANGED, function()
        HeroPanel.GetData(GetTriggerPlayer()).name = BlzGetTriggerFrameText()
    end)

    -- 滑块：值变化时记录并刷新数值文字（只刷新该玩家本地的显示）
    OnFrameEvent(HeroPanel.slider, FRAMEEVENT_SLIDER_VALUE_CHANGED, function()
        local p = GetTriggerPlayer()
        local v = math.floor(BlzGetTriggerFrameValue() + 0.5)
        HeroPanel.GetData(p).level = v
        if GetLocalPlayer() == p then
            BlzFrameSetText(HeroPanel.levelValue, tostring(v))
        end
    end)

    -- 确定按钮：读取该玩家数据，执行同步逻辑
    OnFrameEvent(HeroPanel.okButton, FRAMEEVENT_CONTROL_CLICK, function()
        local p = GetTriggerPlayer()
        local d = HeroPanel.GetData(p)
        ReleaseFocus(HeroPanel.okButton, p)
        SetVisibleFor(HeroPanel.main, p, false)
        print(GetPlayerName(p) .. " 设置名称为 [" .. d.name .. "]，难度 " .. d.level)
    end)
end

-- ⑥ 启动：用 0 秒计时器延后到游戏开始后创建（比直接在地图初始化中创建更稳妥）
TimerStart(CreateTimer(), 0.0, false, function()
    DestroyTimer(GetExpiredTimer())
    HeroPanel.Create()
end)

-- ⑦ 读档后 Frame 会丢失：重新加载 TOC 并重建
local loadTrig = CreateTrigger()
TriggerRegisterGameEvent(loadTrig, EVENT_GAME_LOADED)
TriggerAddAction(loadTrig, HeroPanel.Create)
```

> 💡 如果地图在 Lua 中使用 Total Initialization 等初始化框架，把 `HeroPanel.Create` 挂到“游戏开始后”的阶段即可。

### 20.5 常见扩展

| 需求                           | 做法                                                                                                                     |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------ |
| 鼠标悬停显示提示               | 再定义一个 TEXT（或 BACKDROP+TEXT）作为 Tooltip，用 `BlzFrameSetTooltip(按钮, tooltip)`，或在 FDF 中写 `ToolTip "名字",` |
| 同一模板创建多个（如背包格子） | 循环 `BlzCreateFrame(name, parent, 0, i)`，子 Frame 加 `UseActiveContext`，用 `BlzGetFrameByName(子名, i)` 取            |
| 显示在宽屏两侧                 | 改用 SimpleFrame，或把 Frame 挂到 `"ConsoleUIBackdrop"` 下（§8.6）                                                       |
| 隐藏原版 UI 做全自定义界面     | `BlzHideOriginFrames(true)` + `BlzFrameSetVisible(BlzGetFrameByName("ConsoleUIBackdrop",0), false)` 等                   |
| 移动原版 Frame                 | 先 `BlzEnableUIAutoPosition(false)`，再 `BlzFrameClearAllPoints` + `BlzFrameSetAbsPoint`                                 |

---

## 21. 常见问题与坑（FAQ）

| #   | 现象                                                | 可能原因 / 解决方法                                                                                                                                                                   |
| --- | --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **什么都不显示**                                    | ① TOC 结尾没有空行；② TOC/导入路径不一致；③ FDF 语法错误（少逗号、少引号、括号不配对）；④ 同名 MainFrame 导致后续内容被跳过；⑤ 忘记 `BlzCreateFrame`；⑥ 父级不可见；⑦ 没设置尺寸/位置 |
| 2   | 按钮能点但看不见                                    | 继承按钮模板时忘了 `WITHCHILDREN`                                                                                                                                                     |
| 3   | 图片是绿色/黑色方块                                 | 路径错误；或写了皮肤键却没加 `DecorateFileNames`；或 BACKDROP 用了带透明通道的图却没加 `BackdropBlendAll`                                                                             |
| 4   | String 不显示                                       | SimpleFrame 的 `String` 没写 `Font`                                                                                                                                                   |
| 5   | 文字被截断、背景被压扁                              | Frame 超出 4:3 区域（§8.6）                                                                                                                                                           |
| 6   | 多个实例重叠在同一位置                              | 子 Frame 没加 `UseActiveContext`，或 createContext 都一样                                                                                                                             |
| 7   | 点按钮后，按空格/回车又触发了一次，或英雄快捷键失灵 | 按钮持有焦点 → `BlzFrameSetEnable(f,false)` + `(f,true)`                                                                                                                              |
| 8   | 联机掉线（不同步）                                  | 在 `GetLocalPlayer()` 块中**创建** Frame；或用本地读取的值（`BlzFrameGetText` 等）去改游戏状态                                                                                        |
| 9   | 读档后 UI 消失                                      | 存档不保存 Frame → 监听 `EVENT_GAME_LOADED` 重建                                                                                                                                      |
| 10  | 点击 UI 时选中了后面的单位                          | 按钮 `ControlStyle` 加 `AUTOTRACK`                                                                                                                                                    |
| 11  | 装饰性背景挡住了点击                                | 加 `LayerStyle "IGNORETRACKEVENTS",`                                                                                                                                                  |
| 12  | 设置 Corner 后游戏崩溃                              | `BackdropCornerFlags` 存在但没有有效的 `BackdropEdgeFile`                                                                                                                             |
| 13  | TEXTAREA 崩溃                                       | `TextAreaInset` 太小                                                                                                                                                                  |
| 14  | 下拉菜单崩溃                                        | `MenuItem` 的第二个参数用了 0 或正数（可能崩溃）→ 原版统一写 `-2`（追加到末尾），`-1` 为插到开头                                                                                      |
| 15  | 中文输入长度不对                                    | `EditMaxChars` 按字节计（中文约 3 字节/字）                                                                                                                                           |
| 16  | SIMPLEBUTTON 只有一个触发器生效                     | SIMPLEBUTTON 只保留最后注册的事件 → 用一个触发器分发                                                                                                                                  |
| 17  | 换图后边框没了                                      | 对 BACKDROP 调用了 `BlzFrameSetTexture` → 边框与图标拆成两个 Frame                                                                                                                    |
| 18  | `BlzGetFrameByName` 返回 nil                        | 名字拼错；Frame 尚未创建；用了 `DoNotRegisterName`；或该原版 Frame 还没显示过                                                                                                         |
| 19  | Frame 显示在 SimpleFrame 下面                       | 父级链上有 `"ConsoleUIBackdrop"`；或者你期望 SimpleFrame 在上——普通 Frame 永远在 SimpleFrame 之上                                                                                     |
| 20  | `SetPoint` 无效                                     | 目标 Frame 写在当前 Frame 的**下方**（还没创建）或名字拼错                                                                                                                            |
| 21  | 路径里的反斜杠出问题                                | FDF 中写 `\`；Lua/JASS 字符串中写 `\\`                                                                                                                                                |

---

## 22. 附录：给 FDF 解析器作者的语法规范

> 本节为想用 Lua（或其他语言）编写 FDF 解析器/格式化器/校验器的读者准备。规范根据原版文件与社区文档归纳，**不是官方规范**；游戏解析器非常宽松，你的解析器应在“严格模式”和“兼容模式”之间可选。

### 22.1 词法（Tokens）

| Token       | 规则（正则示意）            | 说明                                                                           |
| ----------- | --------------------------- | ------------------------------------------------------------------------------ |
| 空白        | `[ \t\r\n]+`                | 忽略；换行无语法意义                                                           |
| 行注释      | `//[^\n]*`                  | 忽略                                                                           |
| 块注释      | `/\*.*?\*/`（跨行，非贪婪） | 忽略；不嵌套                                                                   |
| 字符串      | `"[^"]*"`                   | **无转义**；可跨行（StringList 的值）；`\` 是普通字符                          |
| 数字        | `-?(\d+\.?\d*\|\.\d+)f?`    | 允许 `f` 后缀；`0.`、`.5` 视实现而定                                           |
| 标识符      | `[A-Za-z_][A-Za-z0-9_]*`    | 动作名、`INHERITS`、`WITHCHILDREN`、`NAMED`、FramePoint、`JUSTIFY*`、`ADDEND`… |
| `{` `}` `,` | 字面量                      | 块开始、块结束、语句结束/参数分隔                                              |

> ⚠️ 关键字/动作名大小写：原版统一使用固定大小写（如 `SetPoint`、`BackdropBlendAll`）。游戏是否区分大小写未有定论，建议解析器**不区分大小写**比较动作名，但格式化输出时使用规范写法。

### 22.2 语法（EBNF）

```ebnf
File            = { TopStatement } ;

TopStatement    = IncludeFile
                | StringList
                | FrameDef
                | TextureDef
                | StringDef
                | BackdropDef ;

IncludeFile     = "IncludeFile" STRING "," ;

StringList      = "StringList" "{" { IDENT STRING "," } "}" ;

FrameDef        = "Frame" STRING (* 类型 *) STRING (* 名字，可为 "" *)
                  [ Inherit ] Block ;

Inherit         = "INHERITS" [ "WITHCHILDREN" ] STRING ;

TextureDef      = "Texture" [ STRING ] [ Inherit ] Block ;   (* 名字可省略 *)
StringDef       = "String"  [ STRING ] [ Inherit ] Block ;
BackdropDef     = "Backdrop" [ STRING ] [ Inherit ] Block ;
LayerDef        = "Layer" STRING Block ;                      (* 仅 SimpleFrame 内 *)

Block           = "{" { BlockStatement } "}" ;

BlockStatement  = FrameDef | TextureDef | StringDef | BackdropDef | LayerDef
                | Property ;

Property        = IDENT [ ArgList ] "," ;                     (* 例：Width 0.1,  BackdropBlendAll, *)

ArgList         = Arg { [ "," ] Arg } ;                        (* 逗号或空白分隔，见 22.3 *)

Arg             = STRING | NUMBER | IDENT ;                    (* IDENT 如 TOPLEFT / JUSTIFYLEFT / NAMED / ADDEND *)
```

### 22.3 属性参数的歧义与处理

`Property` 以**最后一个逗号**结束，但逗号同时也是部分动作的参数分隔符。推荐策略：

1. 读到 IDENT（动作名）后，按**动作签名表**确定参数个数与类型，逐个读取，读完后期望一个 `,`；
2. 对未知动作（兼容模式）：持续读取参数，直到遇到“`,` 后面紧跟 IDENT 动作名 / `}` / `Frame` / `Texture` 等块关键字”为止。

参考签名表（`R`=实数，`I`=整数，`S`=字符串，`P`=FramePoint，`J`=对齐标识符，`,`=逗号分隔，空格=空白分隔）：

| 动作                                                                                                                                                                                                                                                                                                                                                                                                                         | 签名                                                                                                                 |
| ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `Width` `Height` `BackdropCornerSize` `BackdropBackgroundSize` `EditBorderSize` `MenuBorder` `MenuItemHeight` `ListBoxBorder` `ListBoxItemHeight` `TextAreaLineHeight` `TextAreaLineGap` `TextAreaInset` `SliderMinValue` `SliderMaxValue` `SliderInitialValue` `SliderStepSize` `FontHeight` `FontCharSpacing` `HighlightOutlineOffset` `PopupButtonInset` `EditTextHeight` `ChatDisplayBorderSize` `ChatDisplayLineHeight` | `R`                                                                                                                  |
| `Alpha` `EditMaxChars` `TextAreaMaxLines` `TextLength` `ID` `SpriteCamera`                                                                                                                                                                                                                                                                                                                                                   | `I`                                                                                                                  |
| `SetPoint`                                                                                                                                                                                                                                                                                                                                                                                                                   | `P , S , P , R , R`                                                                                                  |
| `Anchor`                                                                                                                                                                                                                                                                                                                                                                                                                     | `P , R , R`                                                                                                          |
| `FrameFont`                                                                                                                                                                                                                                                                                                                                                                                                                  | `S , R , S`                                                                                                          |
| `Font`                                                                                                                                                                                                                                                                                                                                                                                                                       | `S , R`                                                                                                              |
| `TexCoord`                                                                                                                                                                                                                                                                                                                                                                                                                   | `R , R , R , R`                                                                                                      |
| `MenuItem`                                                                                                                                                                                                                                                                                                                                                                                                                   | `S , I`                                                                                                              |
| `ListBoxItem`                                                                                                                                                                                                                                                                                                                                                                                                                | `IDENT , S`                                                                                                          |
| 颜色类（`FontColor` `FontHighlightColor` `FontDisabledColor` `FontShadowColor` `EditTextColor` `EditHighlightColor` `EditCursorColor` `HighlightColor` `MenuTextHighlightColor`）                                                                                                                                                                                                                                            | `R R R [R]`                                                                                                          |
| `FontShadowOffset` `FontJustificationOffset` `ButtonPushedTextOffset` `EditTextOffset`                                                                                                                                                                                                                                                                                                                                       | `R R`                                                                                                                |
| `BackdropBackgroundInsets`                                                                                                                                                                                                                                                                                                                                                                                                   | `R R R R`                                                                                                            |
| `SpriteScale`                                                                                                                                                                                                                                                                                                                                                                                                                | `R R R`                                                                                                              |
| `FontJustificationH` `FontJustificationV`                                                                                                                                                                                                                                                                                                                                                                                    | `J`                                                                                                                  |
| `NormalText` `DisabledText` `HighlightText`                                                                                                                                                                                                                                                                                                                                                                                  | `S S`（String 模板名 文本，📌 `NormalText "UpperButtonBarButtonTextTemplate" "KEY_QUESTS",`）；可加 `NAMED S ,` 前缀 |
| `NormalTexture` `PushedTexture` `DisabledTexture` `UseHighlight`                                                                                                                                                                                                                                                                                                                                                             | `S`（Texture 模板名或文件）或 `S , S`（AlphaMode, 文件）；可加 `NAMED S ,` 前缀                                      |
| 引用子 Frame / 模板 / 文件的动作（`ControlBackdrop` `ButtonText` `File` `BackdropBackground` `Text` `ControlStyle` `LayerStyle` `ToolTip` `UseBackdrop` `UseHighlight` `RadioItem` …）                                                                                                                                                                                                                                       | `S`                                                                                                                  |
| 开关（`SetAllPoints` `DecorateFileNames` `UseActiveContext` `BackdropTileBackground` `BackdropBlendAll` `BackdropMirrored` `BackdropHalfSides` `SliderLayoutHorizontal` `SliderLayoutVertical` `Checked` `EditSetFocus` `EditHighlightInitial` `TabFocusDefault` `TabFocusPush` `DoNotRegisterName`）                                                                                                                        | 无参数                                                                                                               |

### 22.4 兼容性要点（来自原版文件的“脏数据”）

| 情况                  | 原版实例                                                                                                          | 建议处理                                                    |
| --------------------- | ----------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| 行尾缺逗号            | 📌 `SimpleInfoPanel.fdf`：`FontJustificationH JUSTIFYCENTER,JUSTIFYMIDDLE` 后无逗号                               | 兼容模式：遇到新的动作名/`}` 时自动结束上一条语句并给出警告 |
| 游离内容              | 📌 `SimpleInfoPanel.fdf` 中有一行裸路径 `UI\Glues\BattleNet\ProgressBar\BattlenetProgressBar.mdl`                 | 词法层面无法识别时跳过到下一个 `,` / 换行 / `}`，记录警告   |
| 数字 `f` 后缀         | 📌 `ScriptDialog.fdf`：`Width  0.288f,`；📌 `StandardTemplates.fdf`：`ButtonPushedTextOffset -0.002f -0.003f,`    | 去掉 `f` 后按实数处理                                       |
| 颜色省略 alpha        | 📌 `UpperButtonBar.fdf`：`FontColor 1.0 1.0 1.0,`                                                                 | alpha 默认为 1.0                                            |
| 匿名 Texture          | 📌 `ConsoleUI.fdf`：`Texture { ... }`；📌 `ResourceBar.fdf`：`Texture INHERITS "ResourceBarIconTemplate" { ... }` | 名字为空                                                    |
| 注释掉的块            | 📌 `ResourceBar.fdf` 中有 `//    Texture INHERITS ...`                                                            | 正常按注释处理                                              |
| 制表符/空格混用、CRLF | 普遍                                                                                                              | 统一视为空白                                                |
| 文件编码              | 原版为 ASCII；中文 StringList 需 UTF-8                                                                            | 按 UTF-8 读取（可选去掉 BOM）                               |

### 22.5 语义处理建议

1. **MainFrame 表**：按文件建立 `name → FrameDef`；同一文件内重名时（模拟游戏行为）停止解析该文件并报错。
2. **IncludeFile**：递归解析，路径不区分大小写、统一 `\`；记录已访问集合防止循环引用。
3. **INHERITS 解析**：在“当前文件 + 已 include 文件”的 MainFrame 表（以及顶层 Texture/String/Backdrop 模板表）中查找；
   - 先深拷贝 Base 的属性列表，再追加自身属性（后写覆盖先写，同名可多次出现的如 `SetPoint`、`MenuItem` 需按“追加”处理）；
   - `WITHCHILDREN` 时拷贝 Base 的子 Frame 列表，再追加自身子 Frame。
4. **校验规则示例**：
   - FrameType 是否在已知列表中（§12.0）；
   - 属性是否适用于该 FrameType（§14 “适用”列）；
   - 功能性引用（`ControlBackdrop "X"` 等）指向的子 Frame 是否存在；
   - `SetPoint` 目标是否在当前位置之前定义（或属于外部已知 Frame，如 `"ConsoleUI"`）；
   - Frame 家族与 SimpleFrame 家族是否混合嵌套；
   - SimpleFrame 内的 `String` 是否有 `Font`；
   - `BackdropCornerFlags` 是否伴随 `BackdropEdgeFile`；
   - 继承按钮类模板时是否缺少 `WITHCHILDREN`（启发式警告）。
5. **TOC**：按行读取、去除首尾空白、跳过空行；提示用户“文件末尾需要空行”。

### 22.6 推荐的 AST 结构（Lua 表示意）

```lua
-- 解析结果示意
{
  kind = "File",
  path = "war3mapImported\\HeroPanel.fdf",
  includes = { "UI\\FrameDef\\UI\\EscMenuTemplates.fdf" },
  stringLists = { { HP_TITLE = "英雄面板", HP_OK = "确定" } },
  frames = {
    {
      kind = "Frame", frameType = "BACKDROP", name = "HeroPanel",
      inherits = nil, withChildren = false,
      props = {                                   -- 保持顺序的属性列表
        { name = "Width",  args = { 0.32 } },
        { name = "SetPoint", args = { "CENTER", "ConsoleUI", "CENTER", 0.0, 0.05 } },
        { name = "DecorateFileNames", args = {} },
      },
      children = {
        { kind = "Frame", frameType = "TEXT", name = "HeroPanelTitle",
          inherits = "EscMenuTitleTextTemplate", withChildren = false,
          props = { { name = "Text", args = { "HP_TITLE" } } }, children = {} },
      },
      line = 18,                                  -- 便于报错定位
    },
  },
  templates = { textures = {}, strings = {}, backdrops = {} },
  diagnostics = { },                              -- 警告/错误列表
}
```

---

## 23. 参考资料

| 资料                                                                                                                                                                                                    | 说明                                                                   |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| Tasyen：Warcraft 3 Frames FDF 文档 — `https://tasyen.github.io/FDF/`                                                                                                                                    | 本文主要依据：语法、134 个关键字、FrameType、原版层级                  |
| Hive Workshop：Tasyen 的 UI 教程系列（如 “UI: Reading a FDF”、“UI: toc-Files”、“UI - The concept of Parent-Frames”、“UI: FrameLevel”、“UI: Positionate Frames”、“[JASS/Lua] UI Frames starting guide”） | 入门到进阶的详细教程与示例                                             |
| 原版 FDF 文件 — 游戏资源 `UI\FrameDef\`（可用 CascView 导出）；GitHub 镜像 `hunzsig-warcraft3/FrameDef`                                                                                                 | 最好的学习材料，本文 📌 标注均可在此对照                               |
| 原版 `UI\war3skins.txt`                                                                                                                                                                                 | 皮肤键映射                                                             |
| `common.j`（1.31+）                                                                                                                                                                                     | 所有 `Blz*Frame*` 原生函数与 `FRAMEEVENT_*`、`ORIGIN_FRAME_*` 常量定义 |

---

> **学习建议**：先把 §20 的示例完整跑通，然后打开原版 `EscMenuTemplates.fdf`、`ScriptDialog.fdf`、`UpperButtonBar.fdf`、`ResourceBar.fdf` 逐行对照本文 §12 / §14 阅读——这四个文件涵盖了 Frame 家族与 SimpleFrame 家族的大部分常用写法。
