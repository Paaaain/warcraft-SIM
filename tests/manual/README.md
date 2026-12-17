# tests/manual — 各 native 模块的自测脚本

这些脚本由各模块的实现者编写，特点是“全量覆盖”：

- 逐个调用模块注册的 native，并核对返回值/状态；
- 用 `sim.leakcheck` / `sim.diff` 断言自己创建的句柄全部清理；
- 运行报告里不应该出现错误、泄漏和“未实现的 native”。

运行方式（在项目根目录）：

```bat
run.cmd tests\manual\units.lua --time 2
run.cmd tests\manual\ui.lua --time 2
run.cmd tests\manual\japi.lua --time 3
run.cmd tests\manual\bj.lua --time 3
```

`test.cmd` 里的 `test_integration.lua` 会把这些脚本再套一层自动跑一遍
（加载 → 推进时间 → 断言 0 错误 / 0 泄漏），所以日常回归用 `test.cmd` 即可。

写新的模块自测时，建议：

- 只用 `jass` / `japi` 全局 + `require 'sim'`；
- 每个小节用 `sim.leakcheck(fn)`，末尾 `sim.assert_no_leak(rep)`；
- 需要推进时间用 `sim.tick(秒)`；
- 测试脚本自己清理所有 UI/特效/计时器句柄。
