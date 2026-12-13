---@meta jass.console

---@class jass.console
---@field enable boolean -- * default: false
local console = {}

--- 控制台 输出
---@vararg any
function console.write(...) end

--- 控制台 读取
---@param callback fun(text?: string)
function console.read(callback) end

return console
