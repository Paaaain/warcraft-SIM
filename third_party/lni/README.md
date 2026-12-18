# LNI（actboy168/lni，vendored）

`*.ini` / `*.lni` 的解析使用 [actboy168/lni](https://github.com/actboy168/lni.git) 原生 C++ 解析器，
不再依赖手写的 LNI 语法模拟。

- 上游提交：`8222dc4faa62183a594f44466ebcd39ab91632c7`（2019-11-19）
- 许可证：MIT（见同目录 `LICENSE`；原始 README 见 `README.upstream.md`）
- `src/` 基于上游 `src/main.cpp`、`lni_handler.h`、`lni_parser.h`；`lni_handler.h` 与
  `lni_parser.h` 含下面的本地兼容补丁，`main.cpp` 与上游一致。
- 运行时二进制：`bin/lni.dll`（Windows x86，Lua 5.3 ABI），导出的入口为 `luaopen_lni`；
  与项目自带的 `bin/lua53.dll`（32 位 Lua 5.3.5）配套。
- 依赖：仅 `lua53.dll`、`KERNEL32.dll`（C/C++ 运行库用 `/MT` 静态链接，不需要额外 VC runtime DLL）。

## 本地兼容补丁（相对上游 8222dc4）

真实地图仍在使用旧版 w3x2lni / YDWE 的 LNI 写法，因此在本项目 vendored 的 C 解析器中补了两点
（不改语法本身，只改节对象的挂载方式）：

1. **顶层 `[root]` 是根对象**：它里面直接写的字段会提升到结果根表，而不是生成 `root = {...}`；
   重复出现的 `[root]` 会合并字段；嵌套 `[.root]` 及其他 `[section]` 仍是普通嵌套表。
2. **重复的 `[[section]]` 头追加数组元素**：例如
   ```ini
   [root]
   [[.arg]]
   type = 'string'
   [[.arg]]
   type = 'integer'
   ```
   应得到 `{ arg = { { type = 'string' }, { type = 'integer' } } }`，而不是只保留最后一个元素。
   现代写法中单个 `[[section]]` 内用反引号分隔元素仍保持支持。

`bin/lni.dll` 已按本目录带补丁的源码重新编译；`src/sim/modules/init.lua` 的纯 Lua fallback
也同步了 `[root]` 与重复 `[[section]]` 的基本兼容行为。

## 重新构建

`bin/lni.dll` 由以下工具/方式构建（仅维护者需要，普通运行不需要编译器）：

1. 用 Visual Studio Build Tools（x86）的 `vcvarsall.bat x86` 进入环境。
2. 由 `bin/lua53.dll` 的导出表生成 Lua 5.3 导入库 `lua53.lib`（`dumpbin /exports` → `.def` → `lib /machine:x86`）。
3. 准备 Lua 5.3 头文件（`lua.h`、`lua.hpp`、`luaconf.h`、`lualib.h`、`lauxlib.h`）。
4. 编译：

   ```bat
   cl /nologo /O2 /EHsc /std:c++17 /MT /LD /DLUA_BUILD_AS_DLL ^
      /I <lua53-headers> src\main.cpp /Fe:..\..\bin\lni.dll ^
      /link lua53.lib /OUT:..\..\bin\lni.dll
   ```

运行时由 `src/sim/modules/init.lua` 通过 `package.loadlib(simRoot .. '/bin/lni.dll', 'luaopen_lni')`
加载；若 DLL 缺失/加载失败，会退回旧的简化解析器并记一条 warning。当前实现直接使用 LNI 的现代 API：
`lni(text[, filename[, env]]) -> root[, default]`，支持 `<default>`、`A:B` 继承、`[.B]`/`[..C]`
嵌套节、`[[A]]` 数组与反引号分隔、长字符串、带文件名与行号的报错等完整语义。
