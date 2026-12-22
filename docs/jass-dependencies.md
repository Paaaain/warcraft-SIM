# jass 宿主库依赖审计（查漏补缺）

审计依据：YDWE/jass2lua `lua-engine.md` 的 12 个内置库、Lua-Frame `.meta/client` 的
宿主类型标注，以及本机 `Lua-Frame`、`绿色循环圈`、`重生之魔兽刷刷刷`、`newCore`
等实际工程脚本中的 `require`/宿主字段调用。

## 1. YDWE 12 个内置库

| 库 | 状态 | 说明 |
| --- | --- | --- |
| `jass.common` / `jass.code` / `jass.japi` / `jass.ai` | 已完成 | 注解 native 3490/3490 均有独立实现；`jass.debug.functiondef` 可查询这些包装器的签名 |
| `jass.log` / `jass.console` | 已完成 | 级别过滤、落盘、输出队列与异步输入轮询 |
| `jass.runtime` | 已完成 | 属性校验/同步、错误回调、`debugger` 端口状态联动 |
| `jass.hook` | 已完成 | native 表、全局函数和 `jass` 汇总代理统一钩子 |
| `jass.slk` | 已完成 | 按 YDWE 原理只读 `data/lni/Custom/*.ini`，地图 `table/*.ini` 最高优先 |
| `jass.globals` | 已完成 | 解析 `war3map.j` 并解释 `config`→`main` 初始化调用链（自定义函数/局部变量/分支/循环/数组/`ExecuteFunc`/触发器回调桥接） |
| `jass.message` | 已完成并补扩展 | 鼠标/键盘/投影/命令/钩子，另补 `create_list`、`list_add`、`list_remove`、`list_enum_range` 等扩展列表 API |
| `jass.debug` | 已完成 | 句柄计数/引用、h2i/i2h、gchash；`functiondef` 返回 `{返回类型, 参数类型...}`，`globaldef` 返回 `I/R/B/S/C/H` 及数组 `[]` 后缀（未知返回 nil） |
| `jass.bignum` | 已完成 | 任意精度模幂、SHA-1、十六进制转换 |

## 2. 额外宿主库与真实工程依赖

真实工程运行时实际 `require` 到的 `jass.*` 为：`common`、`code`、`japi`、`ai`、`debug`、
`slk`、`runtime`、`message`、`storm`、`hook`、`console`、`log`、`lni`、`bignum`；
非 `jass.*` 运行时依赖主要是 `ffi`、`lpeglabel`、`libxl.excel`。

本轮补齐：

- **`jass.japi` 平台兼容字段**：`GetUnitTargs` / `SetUnitTargs`（复用目标类型状态，默认值非 0）、
  `FixLocust`、`SetStatbarShow` / `GetStatbarShow`、`SetTextTagFont`。
- **`jass.message` 列表扩展**：`create_list` 返回独立列表 token，`list_add` 去重加入、
  `list_remove`、`list_enum_range` 按单位坐标过滤，另有 `list_contains` / `list_size` / `list_clear`。
- **`register_japi` 自动转发**：重声明到 `jass.japi` 的接口若已在 `jass.common` / `jass.code` /
  `jass.ai` 有真实实现，自动复用该实现，不再退化为 nil 占位。
- **`SetUnitUserData`**：除整数外也接受句柄代理（保存其整数句柄 id），兼容真实工程把单位句柄
  写入 user data 的 `handle_level=0` 习惯。
- **`basic` 全局函数**：已有 `import` / `register_japi`；新增 `post_message(url, body)`，
  离线记录到 `ctx.post_messages`（不发真实 HTTP）。
- **`libxl.excel` 回退**：注册在标准 Lua 文件 searcher 之后的 `package.searchers` 回退。
  工程自带的 `libxl/excel.lua` 仍优先；没有时自动从 `--data`（以及工程 `sim-data` /
  `build/sim-tmp/sim-data` 等候选目录）的 `excel_data.lua` 读取并 `load()`，每次加载重新读以支持热更新。
- **`network` / `debugger` / `snapshot`**：
  `network.set_yasio_update_callback` 保存回调并提供 `network.poll(...)`（异常计入 `ctx.errors`）；
  `runtime.debugger = port` 联动 `ctx.debugger_state` 的端口/启用状态；
  `require 'snapshot'` 返回可调用函数，深拷贝传入的普通表（句柄代理保持引用）。
- **`jass.dzapi`**：同名或 `Dz` 前缀接口命中 `jass.japi` 时直接复用，不再一律返回空函数。

## 3. 仍需真实平台能力（安全占位边界）

这些不是纯 Lua 能等价复刻的引擎/平台能力，当前只保证调用不崩、状态可查：

- `yasio` 没有真实 socket/事件循环；`network.poll` 需宿主/测试驱动，不自动连接服务器。
- `libxl.excel` 不做二进制 `.xlsx`/zip 解压，只读取已导出的 `excel_data.lua` 快照。
- `post_message` 不发真实 HTTP；`debugger` 不实现 VSCode 调试协议；`snapshot` 是本地深拷贝约定。
- `ffi` 是模拟 cdata/结构体与有限 Win32 能力，不是完整 LuaJIT FFI；`lpeglabel` 是纯 Lua 子集。
- `jass.storm` 面向本地文件系统/导出目录，不直接读 MPQ/W3X 压缩包。
- `jass.globals` 是静态 JASS 子集解释器而非完整 JASS VM：已覆盖常见 `config`/`main` 初始化链，
  不保证任意 JASSHelper/混淆语法、完整同步发消息语义或所有 native 的引擎内存副作用。
- `jass.debug.functiondef` 对注解 native 包装器与后注册包装器有效，纯 Lua 自定义函数返回 nil。

回归测试：`tests/test_host_dependencies.lua`（6 个用例）。
