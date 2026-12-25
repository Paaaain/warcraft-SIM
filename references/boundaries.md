# Warcraft SIM 能力边界（给 AI 的快速核对表）

SIM 是离线、确定性的 Lua 状态模拟器，不是 Warcraft III 引擎的替代品。
判断“能不能用 SIM 证明”的时候以本表为准；更精确的实现列表见仓库 `src/`。

| 领域 | SIM 能否做到 | AI 应如何表述 / 注意 |
| --- | --- | --- |
| 离线代码检查 | `--check` 递归检查项目 Lua 语法与字面量 `require` 目标；用 VM 内置 `common.j` + API 声明对 `war3map.j` 做不执行的 JASS 语法/类型/名称/参数/重复声明检查 | 不等于运行期检查：动态 `require`、条件加载、未定义全局、游戏行为与泄漏仍需 `--time`/定向断言 |
| Lua 语法/加载/初始化 | 能真实执行 `bin/lua53.exe`，捕获语法/加载/运行时错误 | 是真实 Lua 执行结果；但仍是 SIM 的 Lua 环境 |
| 计时器/触发器/调度 | 虚拟时钟、协程等待、常见事件派发 | 不保证真实帧时间、输入时序、引擎内部调度 |
| native 函数 | 3490/3490 注解函数有独立实现 | 许多是状态建模或安全默认，不等于真实引擎/平台行为 |
| 物编数据 | LNI `data/lni` 基础 + 地图 `table/*.ini` 覆盖 | 不读 MPQ/W3X；`libxl.excel` 旧 `excel_data.lua` 快照仍兼容，另用 Rust `bin/xlsx_reader.dll` 解析 `.xlsx/.xlsm`（共享字符串/富文本、样式/日期、公式缓存、合并、批注、超链接、数据验证、条件格式、超级表/ListObject、autoFilter/sortState、图表/图片、透视表/查询表）；加密 xlsx 与旧 OLE .xls/.xlsb 不支持 |
| JASS 初始化 | Rust JASS VM（`bin/jass_vm.dll`）执行 `war3map.j` 的 `globals` + `config`/`main` | 完整经典 JASS 语言，但游戏 native、事件/同步/引擎副作用仍由 SIM 近似；不是 vJASS 编译器 |
| common.j 内置 | VM 内置 `common.j` 类型、1162 个 native 声明、426 个常量、75 个纯函数、475 个状态型（RNG、游戏状态、游戏类型、gamecache、hashtable、pool、time/game state、core setter、group、force、region、rect、location、timerdialog、quest、dialog/defeat/fog、image、ubersplat/lightning、leaderboard、texttag/weather、music/cinefilter、sound、multiboard、start location/prio、map meta、campaign/UI/difficulty/tax、UI input/display、world settings、terrain/pathing/camera noise、blight/fog state、fog enable/doodad、camera、cinematic subtitles、player scalar state、camera setup、ping/alliance/score、player_state/tech/abilities、SetPlayerState hook、player relation/observer/race pref、hash flush/sound env、stock、race-select/leaderboard/suppress）与 44 个非状态桩（9 core + 21 空操作/查询 + 11 可见性/结构查询 + 2 Player handle 查询 + 1 UnitShareVision 空操作） | 除这 519 个外，common.j（单位/玩家/事件/UI/物编等）仍经 VM native API 由 Lua SIM 绑定；75 个纯函数由 VM 实现且 SIM Lua 不再复制（`common_core` 经 `vm:pure_natives`/`vm:call_name` 转发，`GetHandleId` 仍走 Lua 句柄适配）；已迁移状态不再走 Lua |
| JASS 原生 | 提供 JASS/Lua 桥接、JASS 回调的常见路径 | JASS 回调内的 `TriggerSleepAction` 暂未合并 SIM 调度；C 内存、真实平台、未注解扩展仍是兼容/占位 |
| 句柄/泄漏 | Rust VM 分配句柄 ID 并维护 created/destroyed/alive/max/counts；Lua 侧保留 state/代理与泄漏追踪 | 报告不等于真实引擎泄漏；初始化常驻句柄需基线/warmup 处理 |
| 战斗 | 基于 LNI 的简化护甲/攻防/骰子/攻速/射程 | 演示级模型，无寻路/弹道/闪避/暴击/技能成长 |
| UI/表现 | 状态建模、可查询状态、部分 frame API | 无渲染、无真实 UI 布局/音频/模型/贴图 |
| 网络/平台 | 本地记录、安全默认、部分状态 | 无真实 socket、HTTP、多人同步、反作弊/存档平台 |
| ffi/lpeglabel | 模拟 cdata/结构体与纯 Lua LPeg 子集 | 不是完整 LuaJIT FFI/LPEG；C 内存操作不能保证 |
| AI | `jass.ai` 状态层、脚本函数可运行 | 不是实际战术 AI；不要宣称 AI 对战结果可用于平衡结论 |
| 工程集成 | 任意目录运行、读取地图 LNI/JASS、生成报告 | 不打包、不修改 W3X、不保证替换原项目构建链 |

`jass.*` 模块与 YDWE master（`yd_lua_engine`）的行为对照（`jass.japi` 注册、`jass.common` 全局变量、`jass.runtime` 默认值、`jass.debug`/`jass.bignum` 等差异）见
[jass-ydwe-compat.md](jass-ydwe-compat.md)。该报告是静态源码 + SIM 探针结果，不是游戏内实测。

**必须避免的过度承诺**

- 改说“SIM 中通过”，不要说“游戏内实测通过/线上没问题”；
- 报告 `stubs=0` 只表示没有未实现注解函数被调用，不表示所有模拟行为等价；
- `leaks=0` 只在对应基线和忽略规则下有本地意义；
- 对地图特有平台 API，优先查看项目是否已有兼容桩（如 `release-sim` 的 `config.json`），
  不要为了让 SIM 通过而随意改被测源码。
