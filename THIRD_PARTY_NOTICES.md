# 第三方组件与来源说明

## Lua 5.3.5 运行时（bin/lua53.exe、bin/lua53.dll）

- 来源：LuaBinaries 5.3.5（32 位 Windows 构建），复制自本机的 YDWE 工具目录以匹配魔兽 Lua 平台的版本。
- 版权：Lua.org / PUC-Rio，MIT License。
- 项目：https://www.lua.org/ 、https://luabinaries.sourceforge.net/

`setup.ps1` 在缺少运行时时会从 LuaBinaries 下载 5.3.6（同为 MIT 许可）。

## API 注解（data/meta/、data/api_db.lua）

- `data/meta/jass/*.lua`、`data/meta/native/*.lua` 是从作者本机的 `Lua-Frame/.meta` 复制而来的
  “纯注解定义”，用于描述 Warcraft III 的 common.j / Blizzard.j / 各对战平台 JAPI 的函数与常量。
- 函数名、常量名与 API 语义来自 Blizzard Entertainment 的 Warcraft III 及其对战平台文档；
  这些名称与 API 的版权归 Blizzard Entertainment / 对应平台方所有。
- `data/api_db.lua` 由 `tools/gen_api.lua` 从上述注解生成。

## 参考实现

- 项目内的 native 语义参考了魔兽 JASS/Lua 社区文档与公开资料，以及作者此前的
  `warcraft-SIM` 实验项目（同作者，未直接复制其代码）。
- 没有包含任何 Warcraft III 游戏资源文件（模型、贴图、音频、地图数据）。

