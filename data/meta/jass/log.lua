---@meta jass.log

---@alias log.level
---| 'trace' -- @ 1 输出 `trace` 及以上的日志
---| 'debug' -- @ 2 输出 `debug` 及以上的日志
---| 'info'  -- @ 3 输出 `info` 及以上的日志
---| 'warn'  -- @ 4 输出 `warn` 及以上的日志
---| 'error' -- @ 5 输出 `error` 及以上的日志
---| 'fatal' -- @ 6 输出 `fatal` 及以上的日志

---@class jass.log
---@field path  string?   -- @ default: nil , 如果定义了则启动日志系统,并将日志保存到指定文件；赋 nil 关闭
local log = {}

--- 过滤级别；赋值未知字符串会被忽略。达到级别的日志函数返回完整格式化行（含时间戳）。
---@type log.level
log.level = 'trace'

---
---@vararg any
function log.trace(...) end

---
---@vararg any
function log.debug(...) end

---
---@vararg any
function log.info(...) end

---
---@vararg any
function log.warn(...) end

---
---@vararg any
function log.error(...) end

---
---@vararg any
function log.fatal(...) end

return log
