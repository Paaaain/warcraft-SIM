-- examples/demo_map/units.lua — 模拟地图工程里管理单位的模块
local config = import '.config'

local M = {}

--- 创建一支小队
function M.spawn_army(player, count)
    local units = {}
    for i = 1, count do
        local unit = jass.CreateUnit(player, fourCC('hfoo'), i * 80.0, 0.0, 270.0)
        units[i] = unit
    end
    return units
end

--- 延迟清理，保证示例结束时没有单位/计时器泄漏
function M.setup_cleanup(units)
    local timer = jass.CreateTimer()
    jass.TimerStart(timer, config.cleanup_delay, false, function()
        for _, unit in ipairs(units) do
            jass.RemoveUnit(unit)
        end
        jass.DestroyTimer(timer)
        print(('demo: %d 个单位已清理'):format(#units))
    end)
end

return M
