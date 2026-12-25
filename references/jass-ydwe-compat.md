# `jass.*` 行为对照：YDWE master vs SIM

对照日期：2026-12-25  
YDWE 基线：[actboy168/YDWE](https://github.com/actboy168/YDWE) master `a69c315`（`YDWEVersion.h` = `1.32.12`，Lua 5.4 x86 + luaffi）  
SIM 基线：`feat/jass-vm-dll`（对照时 `e8b6c8c`；Lua 5.3.5，`test.cmd` 292/292）；第二轮修正见“修正后状态”

## 范围与限制

- 覆盖 SIM 暴露的 Lua 侧 `jass.*` **宿主模块接口与可观察行为**，不逐个对比 3490 个 JASS native 的游戏语义。
- YDWE 地图侧 Lua 引擎是 War3 进程内的 C++ 插件（`yd_lua_engine`）：直接从 MPQ 加载 `script\war3map.lua`、调用真实 JASS native、访问真实 JASS 全局表。该引擎无法脱离 War3 离线运行，因此 YDWE 侧结论来自源码；SIM 侧在本机用 `helper.runtime()` 实际执行探针。无法离线验证的细节在表中标注“需游戏内实测”。
- 第一轮只做源码审计、SIM 探针和本报告；第二轮按“除 `jass.japi` 外修正差异”修改了 `src/sim/modules/{runtime,common,hook,ai,log,console,bignum}` 相关行为、同步测试与 FFI bignum 包装；未新增 DLL、未新增 native/功能。
- 本机 YDWE 自带 Lua 5.4 + `ffi.dll`（luaffi）已用于验证独立 FFI 包（见 [ffi/README.md](../ffi/README.md)），但该 Lua 运行时本身不包含 `jass.*` 模块；`jass.*` 的 YDWE 行为仍是源码级结论。

## 总结

SIM 的模块命名和大多数公开函数表与 YDWE 对齐得不错，但有几处**可观察的行为差异**，其中三处最值得在看真实地图之前记住：

1. **`jass.japi` 缺少 YDWE 的“脚本内注册”调用形式**：YDWE 的 `jass.japi` 可调用（`jass.japi(name, def, fn)` 注册回调）；SIM 的 `jass.japi` 是纯表，直接调用会报 `attempt to call a table value`，只有宿主的 `api:register_japi`。若目标地图使用这种动态注册，会直接失败。
2. **`jass.common` 在 YDWE 是动态代理，能读 JASS 全局变量（含 Blizzard 常量/地图全局）；SIM 是静态表**：`jass.common.bj_MAX_PLAYERS` 在 SIM 为 nil，在 `jass.code.bj_MAX_PLAYERS` 才是 12；`jass.common.udg_*` 也读不到（SIM 走 `jass.globals`）。依赖 `jass.common.<global>` 的地图脚本不兼容。
3. **`jass.runtime` 的元数据/默认值差异**：SIM 的 `version` 是 `"Lua 5.3.5 / wc3sim"`，YDWE 返回 `"1.32.12.<build>"`；SIM 的 `error_handle` 默认是一个函数，YDWE 默认为 nil（错误退回 `printf`）；`handle_level` 的非法值和越界值处理也不同。

其余差异大多是 SIM 的有意扩展、旧行为保留或离线环境必然差异（见下表）。

**第二轮已按用户要求修正（除 `jass.japi`）；以下“对照表/重点差异”保留第一轮基线，实际状态以“修正后状态”为准。**

## 修正后状态（当前工作树，2026-12-25 第二轮）

按“除 `jass.japi` 外修正差异”的要求，**已经修改 SIM 实现与本地回归断言**：

- `jass.common`：增加 YDWE 风格动态代理——先查 common 原始表，再回退 `jass.code`（Blizzard 函数/常量），最后回退 `jass.globals`；`pairs(jass.common)` 只迭代函数（当前 1163 个，与 common.j 函数表一致）；未知名称赋值被忽略，已声明的 JASS 全局通过 `jass.globals` 写入。
- `jass.runtime`：`version` 对齐为 `1.32.12.261225`（YDWE 1.32.12 风格，另提供 `lua_version`）；`error_handle` 默认改为 nil；`handle_level` 按 `luaL_checkinteger` 语义接受任意整数、对非数字抛错；`perftrace()` 对齐 YDWE 的 total/call/event 形状。
- `jass.hook`：读取未 hook 名称返回 nil（不再返回原函数）；已安装 hook 的最后一个参数仍是原函数。
- `jass.ai`：普通赋值被忽略（只读动态代理语义）。
- `jass.log`：默认 `path` 为 `log\log-YYYY-MM-DD-HH-MM-SS.log`；保留 SIM 额外 `set_level`/`close`。
- `jass.console`：`read`/`write` 改为无返回值（YDWE 语义）；保留 `push_input/_inputs` 测试注入扩展。
- `jass.bignum`：`bin` 要求偶数长度、非法字符按 0、移除 `__eq`（值相等的新对象 `==` 为 false）；SIM 与 `ffi/bignum_*` 的 FFI 包装已同步。

**按用户要求明确不改**：`jass.japi`（脚本内可调用注册仍缺失）。

**仍未改（保留为 SIM 扩展/架构差异，或待游戏内实测）**：`jass.debug.gchash` 实际稳定排序效果、`currentpos` 的 Lua 文件行号语义、`handledef` 的 `type` 字符串、`jass.globals` 允许额外 overlay、`jass.slk` 的本地数据源、`jass.code` 拆分、`selector.unit_in_range`/`storm.exists`/message 扩展、`jass.log.set_level`/`close`、`console.push_input/_inputs`。其中 `gchash`、`currentpos`、`handledef` 是离线 SIM 的既有行为，删改会破坏现有 `test_gchash.lua` 等用例；如需“严格 YDWE 模式”可再单独开关处理。

## 模块对照表

图例：✅ 兼容/一致（至少 API 与已测行为）；⚠️ 有行为差异；❌ 缺少 YDWE 能力；➕ SIM 额外扩展；🧱 结构/数据源不同，不能直接比较。 
**本表是修正前的对照基线；上面“修正后状态”列出的项已经对齐。**

| 模块 | SIM 侧现状（探针/源码） | YDWE 侧行为（源码） | 判定与影响 |
| --- | --- | --- | --- |
| `jass.runtime` | 默认值 `handle_level=2`、`console=false`、`sleep=false`、`catch_crash=true`、`debugger=0`、`can_sleep=false`、`error_handle=function`；`version="Lua 5.3.5 / wc3sim"` | `handle_level=2`、`console=false`、`sleep=false`、`catch_crash=true`；`error_handle` 未设默认值（nil）；`version` = `YDWE_VERSION_MAJOR.MINOR.REVISED.BUILD`，当前 `1.32.12.<build>` | ⚠️ 重点差异，详见下文 |
| `jass.common` | 普通表，`getmetatable=nil`；`pairs` 约 1589 个键（含 native/常量）；`bj_MAX_PLAYERS=nil`；未知键赋值会写入 raw 表 | 带元表的动态代理：`__index` 先查 JASS 函数，再查 JASS 全局变量；`__newindex` 只写有效全局变量；`__pairs` 迭代 `jass_function`；另有 `TriggerSleepAction` 等 4 个 sleep 函数标记 | ⚠️/🧱 重点差异：全局变量读取和赋值、pairs 语义不同 |
| `jass.globals` | 动态代理，`__metatable=false`，未知键 nil；支持标量/字符串/数组代理（现有 8 个 `tests/test_globals.lua` 用例） | 直接访问真实 JASS 全局 hashtable；`__index` 返回真实值（数组返回 `jarray`）；`__newindex` 支持标量，数组分支在源码中为空操作；`__pairs` 遍历真实变量表 | 🧱 设计目标相同，数据源/数组表现不同；离线不可直接对等 |
| `jass.japi` | 普通表，`getmetatable=nil`，2768 个键；**不可调用**；未知键 nil；宿主的 `api:register_japi` 另走一套 | 带元表：`__index` 查 JAPI 函数；`__call(name, def, fn)` 注册 JAPI 回调；`__newindex` 无操作；`__pairs` 迭代 JAPI 函数表 | ❌ **缺少脚本内注册形式**；`jass.japi(...)` 报 `attempt to call a table value`。需确认目标地图是否使用 |
| `jass.ai` | 普通表，697 个键（含 AI 函数、常量）；未知键 nil；赋值会写入 raw 表 | 动态代理：`__index` 查 `jass::initialize_mapping("DebugS")` 的 AI 函数；`__newindex` 无操作；`__pairs` 迭代映射 | ⚠️ 读接口大体一致；`jass.ai.x = ...` 在 SIM 会保留，在 YDWE 被忽略；AI 游戏行为本来就不可离线等价 |
| `jass.hook` | 受保护元表；读未 hook 的已知函数返回**原函数**；安装/卸载、最后一个参数为原函数、未知名称赋值忽略；`hook.BJDebugMsg` 可拦截 `jass.code` | 元表拦截；读未 hook 的名称为 **nil**；`__newindex` 只接受有效 JASS 函数，函数则安装，nil 则卸载；回调收到原 native 参数 + 末尾一个“调用原函数”的闭包 | ⚠️ 安装/调用形式兼容；**读取未 hook 名称的返回值不同**（SIM 返回原函数，YDWE 返回 nil） |
| `jass.debug` | 11 个键，与 YDWE 名称一致：`currentpos,functiondef,gchash,globaldef,h2i,handle_ref,handle_unref,handlecount,handledef,handlemax,i2h`；`gchash` 实际做稳定排序；`currentpos` 返回 Lua 文件/行；`handledef(timer)` 返回 `{type="+tim",reference=...}` | 同样 11 个键；`gchash` 在 master 已是空实现（“已经没有用了”，返回 0 个值）；`currentpos` 返回当前 JASS 函数名 + opcode 偏移；`handledef` 返回 `{reference, type}`，`type` 是游戏对象类型四字节串，object 为 0 时无 `type` 字段 | ⚠️ 名称兼容，`gchash`/`currentpos`/`handledef` 语义不同；详见下文 |
| `jass.bignum` | `new/bin/hex/sha1` + `powmod`/`#`/`__tostring`/`__eq`；奇数长度十六进制自动补 0；非法十六进制报错；值为相等时 `==` 为 true | 同样 `new/bin/hex/sha1/powmod/__len/__tostring/__gc`；`bin` 要求偶数长度（源码 `assert(hexlen % 2 == 0)`），不校验非法字符（查表为 0）；**没有 `__eq`**，两个不同对象即使值相同 `==` 也为 false；底层调用 War3 `sbig` | ✅ 数学结果/SHA-1 一致；⚠️ 输入校验与 `==` 是 SIM 扩展/差异 |
| `jass.selector` | `hero`、`unit_in_range`；`hero()` 返回 table 数组，当前无单位时为 `{}` | 只有 `hero`；从 CGameUI 单位数组筛选真实单位/英雄，返回 handle 数组 | ✅ `hero` 接口/返回形状一致；➕ `unit_in_range` 为 SIM 扩展；真实结果需游戏内对照 |
| `jass.storm` | `exists,load,save`；本地文件系统 | YDWE 标记 deprecated；只有 `load/save` 两个函数，且是本地 `io.open` | ✅ 兼容超集；➕ `exists` |
| `jass.message` | 21 个键：`button,keyboard,mouse,order_enable_debug,order_immediate,order_point,order_target,selection` + SIM 扩展（`common_selector,create_list,list_*,load_window_infos,origin_load,screen_to_world,unit_overhead,world_to_screen`）；`hook` 为普通可写字段 | 基础函数表同为 `button,keyboard,mouse,order_enable_debug,order_immediate,order_point,order_target,selection`；`keyboard` 是键码常量表；`hook` 通过元表 `__index/__newindex` 读写 `_JASS_MESSAGE_HANDLE`；输入来自真实窗口消息过滤器 | ✅ 基础 API 兼容；➕ SIM 扩展；事件时序/窗口消息只能游戏内验证 |
| `jass.slk` | 9 组：`ability,buff,destructable,doodad,item,misc,miscsData,unit,upgrade`；数据来自 `data/lni/Custom` + 地图 `table/*.ini` | `jass.slk` 是 w3x2lni 沙箱包装，加载 `lni.dll/lml.dll/lpeglabel.dll/w3xparser.dll`，读取 YDWE data/share 与 MPQ；返回 w3x2lni 的 slk 库对象 | 🧱 数据源和实现完全不同；需固定同一数据版本才能比较数值 |
| `jass.log` | 8 个键：`trace,debug,info,warn,error,fatal,set_level,close`；默认 `path=nil`（不落盘）、`level="trace"`；级别名大小写不敏感；写日志返回格式化行 | `trace,debug,info,warn,error,fatal`；默认 `path` 指向 `log\log-YYYYMMDD-HHMMSS.log`；`level` 为字符串属性（只认小写名）；写日志返回格式化行；无 `set_level`/`close` | ⚠️ 默认落盘行为不同；SIM 扩展 `set_level/close`；返回格式基本一致 |
| `jass.console` | `enable,read,write,push_input,_inputs`；`read(callback)` 返回 `true/false`；`write(...)` 返回 true；`enable` 为普通字段 | `enable`（元表读写）；`read(callback)` 返回 0 个值；`write(...)` 返回 0 个值；真实 Win32 控制台异步输入 | ✅ 基本兼容；⚠️ `read/write` 返回值不同；➕ SIM 输入注入扩展 |
| `jass.code` | SIM 额外模块；含 1283 个键（Blizzard.j 函数/常量）；`bj_MAX_PLAYERS=12` | YDWE `open_lua_engine` 的 preload 列表中没有 `jass.code`；Blizzard 内容通过真实 JASS 引擎/`jass.common` 访问 | ➕/🧱 SIM 拆分方式不同；不能用 `jass.code` 在 YDWE 中直接 `require` 作为兼容性依据 |
| `jass.lni` / `jass.dzapi` | SIM 额外宿主模块（YDWE preload 列表没有） | YDWE 无对应 `jass.lni`/`jass.dzapi` 预注册模块 | ➕ SIM 扩展；不计入 YDWE 兼容面 |

说明：`open_lua_engine.cpp` 的 preload 列表为：`common, globals, japi, hook, runtime, slk, console, debug, message, bignum, log, ai, selector`；`storm` 被标为 deprecated 仍然注册。

## 重点差异详情

### 1. `jass.japi`：缺少脚本内注册

YDWE 的 `japi_call` 是 `jass.japi` 的 `__call`：

```lua
jass.japi('MyJapi', '(S)S', function(s) return s end)
```

注册后 `jass.japi.MyJapi` 按声明签名调用。SIM 的 `jass.japi` 没有元表，探针结果为：

```text
getmetatable(jass.japi) = nil
pcall(jass.japi, 'ProbeJapi', '(S)S', fn)
  -> false, "attempt to call a table value"
```

SIM 目前用宿主的 `api:register_japi` 完成等价能力（`tests/test_japi_*` 覆盖的是这一路径），但地图脚本里直接写 `jass.japi(...)` 的 YDWE 用法不兼容。

**建议**：先检查目标地图是否使用 `jass.japi(...)`；如果没有，可维持现状并记录为已知差异。若有，再给 `jass.japi` 增加 `__call` 兼容（不要改宿主 `register_japi`），并用一条 YDWE 风格脚本做回归。本轮不实现。

### 2. `jass.common`：YDWE 会回退读取 JASS 全局变量

YDWE `libs_common.cpp` 的 `__index` 顺序：

1. `jass::jass_func(name)` → 返回 native 包装；
2. 否则 `jass::global_variable gv(name)` → 返回 JASS 全局/常量值；
3. 否则 nil。

`__newindex` 也只对有效 `global_variable` 生效。因此 YDWE 中 `jass.common.bj_MAX_PLAYERS`、`jass.common.udg_xxx` 都可能读得到；SIM 的 `jass.common` 是普通静态表：

```text
getmetatable(jass.common) = nil
jass.common.bj_MAX_PLAYERS = nil
jass.code.bj_MAX_PLAYERS = 12        -- SIM 的拆分
jass.common.udg_x = nil              -- SIM 需走 jass.globals
jass.common.some_probe_global = 123  -- SIM 会写入 raw 表
```

同时 YDWE 的 `jass.common.__pairs` 迭代 JASS 函数映射；SIM 的 `pairs(jass.common)` 包含 1589 个 native/常量键。若地图依赖 `for k,v in pairs(jass.common)` 或通过 `jass.common.<global>` 读常量/变量，结果会不同。

**建议**：确认目标地图是否用 `jass.common.<JASS 全局>`；如果是，优先考虑给 `jass.common` 加兼容元表（先查本地静态表，再回退 `jass.code`/`jass.globals`，并让未知赋值走 JASS 全局写入）。这是兼容性修复，不是新功能；但会影响 `pairs` 语义，需单独回归。

### 3. `jass.runtime`：版本、错误回调默认值、`handle_level`

SIM 探针与 YDWE 源码对照：

| 项 | SIM | YDWE |
| --- | --- | --- |
| `version` | `Lua 5.3.5 / wc3sim` | `1.32.12.<build>`（YDWE 自己的版本号） |
| `error_handle` 默认值 | function（默认写 SIM 错误日志） | nil（未设默认；错误走 `printf`） |
| `handle_level = 3` | 忽略，保持 0/2 | `luaL_checkinteger` 接受任意整数 |
| `handle_level = -1` | 忽略 | 接受 |
| `handle_level = 'bad'` | 忽略（不抛错） | `luaL_checkinteger` 抛 Lua 错误 |
| `handle_level = 2.0` | 接受为 2 | 接受为 2 |
| `perftrace()` | 含 `condition count`/`action count` 字段 | 只有 `total time/call count/event count` |

已确认 SIM 现有 `tests/test_host_modules.lua` 对 `handle_level=3/-1/'bad'` 的“忽略”语义有断言，不能直接改成 YDWE 语义；若以 YDWE 兼容为目标，建议增加**兼容开关**或调整测试后再改。

### 4. `jass.debug`：`gchash`、`currentpos`、`handledef`

- **`gchash`**：YDWE master `libs_debug.cpp` 已改为空函数（注释表示不再需要，返回 0 个值）；SIM 仍实际绑定 gchash 并提供稳定 `pairs/next` 顺序，且有 `tests/test_gchash.lua` 覆盖。这是 SIM 旧行为/扩展，不要为了对齐 YDWE master 删除。
- **`currentpos`**：YDWE 返回 **JASS 函数名 + 当前 opcode 在函数内的偏移**；SIM 返回 **Lua 调用点的文件名 + 行号**。两者都可以用于定位，但脚本若把返回值当 JASS 位置解析会不兼容。
- **`handledef`**：YDWE 从真实 handle 表取 `reference` 和游戏对象类型四字节串（object 为 0 时不带 `type`）；SIM 返回 `{type="+"..记录类型前3字符, reference=...}`（探针 `timer` 为 `type="+tim", reference=1048633`）。具体 `type` 字符串需在游戏内采样比对。
- 名称表完全一致（11 个），`functiondef`/`globaldef`/`h2i`/`i2h`/`handlemax`/`handlecount` 等兼容；`functiondef` 在 SIM 额外支持传函数名，属于扩展。

### 5. `jass.bignum`：数学结果一致，输入校验/`==` 是差异

SIM 实测与 `tests/test_host_modules.lua`：

```text
bn.hex(bn.sha1('abc')) = 9DD8D09C6CC2507871253EBA6A810647363E99A9
bn.hex(tostring(5:powmod(0x75, 0x13))) = 01
```

差异：

| 项 | SIM | YDWE |
| --- | --- | --- |
| `bin('abc')`（奇数长度） | 自动补 0 → `0ABC` | `assert(hexlen % 2 == 0)` |
| `bin('zz')`（非法字符） | 抛 `invalid hexadecimal string` | 查表为 0，不校验 |
| 两个值相同但不同的 bignum 对象 `==` | `true`（有 `__eq`） | `false`（无 `__eq`） |
| 其它 | `powmod`/`__len`/`__tostring`/`sha1` 与测试向量一致 | 底层 `sbig`，公开 API 相同 |

若只是跑数值算法，SIM 与 YDWE 兼容；若脚本依赖 YDWE 的严格偶数长度/不抛错/对象身份比较，需注意这些差异。

### 6. 其它较小差异

- **`jass.hook`**：安装后 SIM `hook.CreateTimer` 返回函数、卸载后仍返回原函数；YDWE 安装后读 hook 函数、卸载后返回 nil。回调参数末尾都是原函数，install/uninstall 的主体行为一致。SIM 还支持 `hook.BJDebugMsg`（`jass.code` 函数），YDWE 只对已存在的 JASS 函数安装。
- **`jass.log`**：YDWE 默认创建 `log\log-*.log` 路径；SIM 默认 `path=nil`，只有脚本显式设置 `log.path` 才落盘。SIM 额外有 `set_level`/`close`。
- **`jass.console`**：YDWE `write`/`read` 无返回值；SIM 返回 `true/false`。SIM 的 `push_input/_inputs` 是测试注入扩展。
- **`jass.ai`**：SIM 是 697 键静态表；YDWE 是只读动态代理（赋值被忽略）。SIM 的 `jass.ai.x = 1` 会保留。
- **`jass.selector`**：`hero` 接口一致；SIM 额外 `unit_in_range`；真实单位选择结果需游戏内对照。
- **`jass.storm`**：YDWE 只有 `load/save`（已 deprecated）；SIM 额外 `exists`，加载路径为本地文件系统。
- **`jass.message`**：基础名称一致，SIM 有 21 个键（含大量测试/兼容扩展）；`hook` 在 SIM 是普通字段，YDWE 通过元表；真实鼠标/键盘/窗口消息回调时序必须在游戏内验证。

## 建议的后续顺序（仅建议，本轮未实施）

1. **先抽样真实目标地图脚本**，查以下用法出现频率，再决定修哪些：
   - `jass.japi(` 或 `jass.japi "..."`
   - `jass.common.<非函数名>`（常量/地图全局）
   - `jass.runtime.version` / `runtime.error_handle` / `runtime.handle_level`
   - `jass.hook.<name>` 的直接读取
   - `jass.log.path` 是否依赖默认值
2. 若抽样命中 `jass.japi(...)`：优先实现 `jass.japi` 的 `__call` 注册兼容，保持宿主 `register_japi` 不变，并加一条 YDWE 风格脚本测试。
3. 若命中 `jass.common` 全局：给 `jass.common` 增加只读/可写回退层（先本地静态表 → `jass.code`/`jass.globals`），并单独回归 `pairs` 行为。
4. `jass.runtime` 的版本/错误回调默认值/`handle_level` 校验收敛建议用显式兼容开关，不要直接改现有默认值而破坏现有 292 用例。
5. 保持并文档化以下**有意差异**：`gchash` 实际实现（YDWE master 已空）、`currentpos` 的 Lua 文件行号语义、`jass.slk` 的本地 LNI 数据源、SIM 的扩展模块/API。
6. 把本报告中的高优先级差异转成可重复的对照夹具；建议优先用真实地图代码，其次才用人工脚本。SIM 侧夹具可放 `tests/`（本地），YDWE 侧需要游戏内执行或人工抽样。

## 参考来源

- YDWE 仓库：[actboy168/YDWE](https://github.com/actboy168/YDWE)（master `a69c315`）
- 模块注册：`Development/Plugin/Warcraft3/yd_lua_engine/lua_engine/open_lua_engine.cpp`
- 运行时：`.../lua_engine/libs_runtime.cpp`
- `jass.common`/`globals`：`.../lua_engine/libs_common.cpp`、`.../libs_globals.cpp`
- `jass.japi`：`.../lua_engine/libs_japi.cpp`
- `jass.hook`：`.../lua_engine/libs_hook.cpp`
- `jass.debug`：`.../lua_engine/libs_debug.cpp`
- `jass.bignum`：`.../lua_engine/libs_bignum.cpp`
- `jass.selector`：`.../lua_engine/libs_selector.cpp`
- `jass.message`：`.../lua_engine/libs_message.cpp`
- `jass.log`：`.../lua_engine/libs_log.cpp`
- `jass.console`：`.../lua_engine/libs_console.cpp`
- `jass.storm`：`.../lua_engine/libs_storm.cpp`
- `jass.slk`：`.../lua_engine/libs_slk.cpp`
- 版本号：`Development/Core/YDWEVersion/YDWEVersion.h`
- YDWE Lua 5.4 + luaffi 构建与 FFI：`Build/lua/luabuild/`、`OpenSource/luaffi`、`yd_lua_engine.vcxproj`

SIM 侧探针使用 `tests/helper.lua` 的 `H.runtime()` 在本机执行；探针原始输出保存在本地临时目录（未提交）。与 YDWE 的 `jass.*` 行为对照不包含游戏内实测；涉及真实单位/窗口/同步/内存的结果需要后续在 War3 中确认。
