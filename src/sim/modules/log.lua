-- sim/modules/log.lua — jass.log 的级别过滤、控制台/输出捕获与文件落盘
local U = require 'sim.util'

local M = {}

local LEVELS = { trace = 1, debug = 2, info = 3, warn = 4, error = 5, fatal = 6 }
local LEVEL_NAMES = { 'trace', 'debug', 'info', 'warn', 'error', 'fatal' }

--- @param ctx table
--- @param format fun(...): string 与宿主模块共用的参数格式化函数
function M.new(ctx, format)
    local log = {}
    -- YDWE 的 jass.log 打开时就把 path 设为 log\log-YYYY-MM-DD-HH-MM-SS.log；
    -- 这里保持同样的默认落盘目标（目录不存在时由 append_file 创建）。
    local now = os.date('*t')
    local default_path = string.format('log\\log-%04d-%02d-%02d-%02d-%02d-%02d.log',
        now.year, now.month, now.day, now.hour, now.min, now.sec)
    local state = { level = 1, path = default_path }
    local levels = {}
    for name in pairs(LEVELS) do levels[#levels + 1] = name end
    table.sort(levels, function(a, b) return LEVELS[a] < LEVELS[b] end)

    local function timestamp()
        local now = os.date('*t')
        local ms = math.floor((os.clock() % 1) * 1000)
        if ms < 0 then ms = 0 end
        if ms > 999 then ms = 999 end
        return string.format('%04d-%02d-%02d %02d:%02d:%02d.%03d',
            now.year, now.month, now.day, now.hour, now.min, now.sec, ms)
    end

    local function append_file(path, line)
        local dir = U.dirname(path)
        if dir ~= '.' and dir ~= '' and not U.file_exists(dir) then U.mkdir(dir) end
        local file, err = io.open(path, 'ab')
        if not file then
            ctx:log('warn', '[jass.log] 无法写入日志文件 ' .. tostring(path) .. ': ' .. tostring(err))
            return false
        end
        local ok, write_err = file:write(line)
        file:close()
        if not ok then
            ctx:log('warn', '[jass.log] 写入日志文件失败 ' .. tostring(path) .. ': ' .. tostring(write_err))
            return false
        end
        return true
    end

    local function emit(level_name, ...)
        local number = LEVELS[level_name]
        if not number or number < state.level then return nil end
        local message = format(...)
        local line = timestamp() .. ' [' .. level_name .. ']: ' .. message .. '\n'
        ctx:log(level_name, message)
        if state.path then append_file(state.path, line) end
        return line
    end

    for _, name in ipairs(levels) do
        log[name] = function(...) return emit(name, ...) end
    end

    function log.set_level(level)
        local number = LEVELS[tostring(level):lower()]
        if number then state.level = number return true end
        return false
    end

    function log.close()
        state.path = nil
        return true
    end

    setmetatable(log, {
        __index = function(_, key)
            if key == 'level' then return LEVEL_NAMES[state.level] end
            if key == 'path' then return state.path end
            return nil
        end,
        __newindex = function(t, key, value)
            if key == 'level' then
                local number = LEVELS[tostring(value):lower()]
                if number then state.level = number end
            elseif key == 'path' then
                if value == nil or value == false or value == '' then
                    state.path = nil
                else
                    state.path = tostring(value)
                end
            else
                rawset(t, key, value)
            end
        end,
        __metatable = false,
    })

    return log
end

M.LEVELS = LEVELS

return M
