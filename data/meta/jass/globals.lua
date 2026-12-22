---@meta jass.globals

---@class jass.globals: table
---@field [string] any
--- 动态字段来自 war3map.j 的 globals 块（标量/数组/常量）；支持读写与 pairs。
--- 初始化由内置 JASS 子集解释器从 config/main 执行；详见 src/sim/modules/globals.lua。
local globals = {}

return globals
