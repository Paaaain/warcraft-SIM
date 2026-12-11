---@meta network

---@class network
local network = {}

--- 设置 YASIO 更新回调。
---
--- 说明：
--- - 在主循环或框架的更新阶段被调用，用于驱动 `yasio.io_service:dispatch()`、
---   消费网络事件并将其转发到游戏层。
--- - 回调通常负责：读取 `io_event`、处理连接/断开、解包数据等。
---
--- 参数：
--- - `callback(ev?: any)`：用户提供的函数；不同项目可传入自定义事件对象。
---
--- 用法示例：
--- ```lua
--- network.set_yasio_update_callback(function()
---   -- 由你在此处调用 yasio 相关 service 的 dispatch
--- end)
--- ```
---@param callback function
function network.set_yasio_update_callback(callback) end

return network
