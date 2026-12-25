-- sim/modules/console.lua — jass.console 输出与可注入的异步输入队列
local M = {}

--- @param ctx table
--- @param format fun(...): string
function M.new(ctx, format)
    local console = {
        enable = false,
        _inputs = {},
    }

    function console.write(...)
        ctx:emit(format(...), 'console')
    end

    --- 模拟控制台输入一行；脚本下一次 console.read(callback) 会消费它。
    function console.push_input(first, second)
        local text = first == console and second or first
        console._inputs[#console._inputs + 1] = { value = text }
        return #console._inputs
    end

    --- 轮询控制台输入。没有待读取内容时不调用回调；有内容时投递给回调。
    --- 与 YDWE 一致不返回值（不是 true/false）；需要判断可按 _inputs 或自行在回调里记录。
    function console.read(callback)
        if type(callback) ~= 'function' or #console._inputs == 0 then return end
        local item = table.remove(console._inputs, 1)
        local ok, err = xpcall(function() return callback(item.value) end, function(e)
            return debug.traceback(tostring(e), 2)
        end)
        if not ok then
            ctx.errors:capture('runtime', err, { origin = 'jass.console.read' })
            return
        end
    end

    ctx.console_state = console
    return console
end

return M
