-- sim/modules/runtime.lua — jass.runtime 的运行期配置与错误回调
--
-- 字段在元表上实现：version 只读；console 与 jass.console.enable 同步；
-- error_handle 与 YDWE 一致默认 nil；脚本设置函数后接到 sim/errors.lua，在每次错误捕获后调用
-- （去重计数更新时也会调用）。默认错误仍记录在 ctx.errors 中（不自动写日志）。
-- sleep 在 SIM 中只影响 can_sleep 报告；TriggerSleepAction 始终由调度器安全等待。
local M = {}

--- @param ctx table
--- @param api table
function M.new(ctx, api)
    local runtime = {}
    local state = {
        -- YDWE master YDWEVersion.h: 1.32.12；第 4 段是 YDWE 的日期 build。
        -- 对齐 YDWE `jass.runtime.version`，SIM 自己的 Lua 版本另见 lua_version。
        version = '1.32.12.261225',
        lua_version = 'Lua 5.3.5',
        handle_level = 2,
        console = false,
        sleep = false,
        catch_crash = true,
        debugger = 0,
        error_handle = nil,
        in_error_handler = false,
        started = os.clock(),
    }
    ctx.runtime_internal = state
    ctx.runtime = runtime

    function runtime.perftrace()
        local stats = ctx.stats or {}
        local elapsed = (os.clock() - state.started) * 1000
        local calls = api and api.calls or 0
        -- YDWE perf trace 的公开形状：total/call/event 三项，各带 count 与 time。
        local events = stats.events or 0
        return string.format(
            'total time[%.03fms], call count[%d] time[%.03fms], event count[%d] time[%.03fms]',
            elapsed, calls, elapsed, events, elapsed)
    end

    setmetatable(runtime, {
        __index = function(_, key)
            if key == 'version' then return state.version end
            if key == 'lua_version' then return state.lua_version end
            if key == 'error_handle' then return state.error_handle end
            if key == 'handle_level' then return state.handle_level end
            if key == 'console' then
                local console = ctx.console_state
                if console ~= nil then return console.enable == true end
                return state.console == true
            end
            if key == 'sleep' then return state.sleep end
            if key == 'catch_crash' then return state.catch_crash end
            if key == 'debugger' then return state.debugger end
            if key == 'can_sleep' then
                return state.sleep and ctx.sched ~= nil and ctx.sched.current_co ~= nil
            end
            return nil
        end,
        __newindex = function(t, key, value)
            if key == 'error_handle' then
                if value == nil or type(value) == 'function' then state.error_handle = value end
            elseif key == 'handle_level' then
                -- YDWE 使用 luaL_checkinteger：接受 int32 范围内的整数/可转整数数字，
                -- 不限制在 0..2；非数字类型（含 'bad'）抛出 Lua 错误。
                local number = type(value) == 'number' and value or tonumber(value)
                local level = number and math.tointeger(number)
                if level == nil then
                    error(('bad argument to handle_level (number expected, got %s)'):format(type(value)), 2)
                end
                state.handle_level = level
            elseif key == 'console' then
                local enabled = value == true
                state.console = enabled
                if ctx.console_state then ctx.console_state.enable = enabled end
            elseif key == 'sleep' then
                state.sleep = value == true
            elseif key == 'catch_crash' then
                state.catch_crash = value == true
            elseif key == 'debugger' then
                local port = math.tointeger(tonumber(value))
                if port ~= nil and port >= 0 then
                    state.debugger = port
                    local debugger = ctx.debugger_state
                    if debugger and type(debugger.set_port) == 'function' then
                        debugger:set_port(port)
                    end
                end
            elseif key == 'version' or key == 'lua_version' or key == 'can_sleep' then
                -- 只读属性：与真实平台一致，赋值被忽略。
            else
                rawset(t, key, value)
            end
        end,
        __metatable = false,
    })
    return runtime
end

M.notify = function(ctx, record)
    local state = ctx.runtime_internal
    if not state or type(state.error_handle) ~= 'function' or state.in_error_handler then return end
    local formatted = record and ctx.errors and ctx.errors:format(record, true) or tostring(record)
    state.in_error_handler = true
    local ok, err = xpcall(state.error_handle, function(e)
        return debug.traceback(tostring(e), 2)
    end, formatted)
    state.in_error_handler = false
    if not ok then
        ctx:log('error', '[runtime.error_handle] ' .. tostring(err))
    end
end

return M
