# 第三方组件与来源说明

## Lua 5.3.5 运行时（bin/lua53.exe、bin/lua53.dll）

- 来源：LuaBinaries 5.3.5（32 位 Windows 构建），复制自本机的 YDWE 工具目录以匹配魔兽 Lua 平台的版本。
- 版权：Lua.org / PUC-Rio，MIT License。
- 项目：https://www.lua.org/ 、https://luabinaries.sourceforge.net/

`setup.ps1` 在缺少运行时时会从 LuaBinaries 下载 5.3.6（同为 MIT 许可）。

## LNI 原生 INI 解析器（bin/lni.dll、third_party/lni/）

- 来源：[actboy168/lni](https://github.com/actboy168/lni.git)，提交
  `8222dc4faa62183a594f44466ebcd39ab91632c7`。
- 版权：Copyright (c) 2016 actboy168，MIT License（见 `third_party/lni/LICENSE`）。
- `bin/lni.dll` 使用该提交的 `src/` 源码、以 MSVC x86 /MT 针对项目自带的
  `bin/lua53.dll`（Lua 5.3.5）编译，仅导出 `luaopen_lni`；构建与文件说明见
  `third_party/lni/README.md`。

## API 注解（data/meta/、data/api_db.lua）

- `data/meta/jass/*.lua`、`data/meta/native/*.lua` 是从作者本机的 `Lua-Frame/.meta` 复制而来的
  “纯注解定义”，用于描述 Warcraft III 的 common.j / Blizzard.j / 各对战平台 JAPI 的函数与常量。
- 函数名、常量名与 API 语义来自 Blizzard Entertainment 的 Warcraft III 及其对战平台文档；
  这些名称与 API 的版权归 Blizzard Entertainment / 对应平台方所有。
- `data/api_db.lua` 由 `tools/gen_api.lua` 从上述注解生成。

## 参考实现

- 项目内的 native 语义参考了魔兽 JASS/Lua 社区文档与公开资料，以及作者此前的
  `warcraft-SIM` 实验项目（同作者，未直接复制其代码）。
- 除 `data/lni/` 下按需求提供的 Warcraft III LNI 对象数据外，没有包含任何
  Warcraft III 模型、贴图、音频、地图等游戏资源文件。

## Rust JASS 虚拟机（jass-vm/crates/ow3-jass、jass-vm/crates/ow3-math）

- 来源：[NCrashed/openwar3](https://github.com/NCrashed/openwar3) 的 `ow3-jass` 与 `ow3-math`
  crate，提交 `95a6f26cb8ba56a80d85fbfd4ab0f96e0c8fd140`。
- 许可：MIT OR Apache-2.0；许可证副本见 `jass-vm/licenses/openwar3-LICENSE-MIT` 与
  `jass-vm/licenses/openwar3-LICENSE-APACHE`，原项目说明与许可归其作者所有。
- 语言与实数语义参考文档副本见 `jass-vm/specs/`。
- 本项目修改：`ow3-jass` 增加 1.29 风格整数 `%` 运算符；新增 `crates/jass-vm` 宿主/CLI、
  预置 prelude、示例、测试与触发器/计时器调度。其余代码保持上游语义。

## Warcraft III LNI 基础物编数据（data/lni/）

- 来源：w3x2lni 的 `data/lni` 预转换数据（`Custom/` 与 `Melee/` 下的 `unit.ini`、`item.ini`、
  `ability.ini`、`buff.ini`、`upgrade.ini`、`destructable.ini`、`doodad.ini`、`misc.ini` 等）。
  这些 INI 是 w3x2lni 对 Warcraft III 原生 SLK/物编元数据预转换的结果；本项目直接读取 INI，
  不包含也不运行 `*.slk` 解析器。
- 这些对象表/数值的版权归 Blizzard Entertainment 所有；仅用于本机模拟、测试与兼容性研究，
  **不适用本项目的 MIT 许可**。目录中不包含模型、贴图、音频或地图文件。
- 字段名与单位类型 ID 沿用 LNI/YDWE 物编表的约定；`--slk DIR` 可额外叠加一层 INI 覆盖，
  相关数据版权归其原权利人所有。
- `--map DIR` 读取的 w3x2lni LNI 模式 `table/*.ini` 是用户地图工程自己的物编数据，
  不随本仓库分发，版权归该地图作者/原权利人所有。
