---@meta

---@class Timer
local Timer = {}

---延迟`delay`秒后，回调`callBack`
---@param delay    number
---@param callback function
function Timer.After(delay, callback) end

---循环`delay`秒后，回调`callBack`
---@param delay    number
---@param callback function
function Timer.NewTicker(delay, callback) end

_G.Timer = Timer

return Timer
