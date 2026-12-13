---@meta jass.runtime

---@class jass.runtime
---@field console      boolean                       -- * default: false
---@field version      string                        -- * Lua引擎版本
---@field error_handle fun(error_message:string)     -- * 注意:注册此函数后 lua 脚本的效率会降低 (即使并没有发生错误)
-- * lua 引擎处理的 handle 的安全等级 等级越高，效率越低，安全性越高
-- * `0`: `handle` 直接使用 `number`，`jass`无法了解你在 lua 中对这个`handle`的引用情况，也不会通过增加引用计数来保护这个 `handle`
-- * `1`: `handle` 封装在   `lightuserdata` 中，Lua中使用不会计入引用计数
-- * `2`: `handle` 封装在   `userdata` 中, Lua中使用会计入引用计数，也会自动释放计数
---@field handle_level 0|1|2
---@field sleep        boolean                       -- * default: false
---@field catch_crash  boolean                       -- * default: true
---@field debugger     integer                       -- * 调试器端口号
local runtime = {}

return runtime
