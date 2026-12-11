---@meta Log

---@class Log
local Log = {}

---Log an informational message
---@param fmt string The format string
---@param ... any Arguments to format
function Log.Info(fmt, ...) end

---Log a warning message
---@param fmt string The format string
---@param ... any Arguments to format
function Log.Warn(fmt, ...) end

---Log an error message
---@param fmt string The format string
---@param ... any Arguments to format
function Log.Error(fmt, ...) end

---Log a debug message
---@param fmt string The format string
---@param ... any Arguments to format
function Log.Debug(fmt, ...) end

_G.Log = Log

return Log
