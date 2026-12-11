-- sim/src/sim/natives_ai.lua — jass.ai（common.ai）的实现
--
-- common.ai 主要被 AI 脚本使用；这里只实现会阻塞/会记录状态的函数，
-- 其余（创建单位、下达命令）由 generic 层按签名兜底。
local N = {}

function N.install(ctx)
    local M = {}
    local function d(name, fn) M[name] = fn end

    ctx.aiState = {}

    d('Sleep', function(timeout)
        ctx.sched:sleep(math.max(0, timeout or 0))
    end)
    d('SetState', function(key, value)
        ctx.aiState[key] = value
    end)
    d('GetState', function(key)
        return ctx.aiState[key]
    end)
    d('GetUnitCount', function(unitid)
        local n = 0
        for _, data in ipairs(ctx.units) do
            if data.typeId == unitid and not data.dead then n = n + 1 end
        end
        return n
    end)
    d('GetPlayerUnitTypeCount', function(p, unitid)
        local pid = ctx:playerId(p)
        local n = 0
        for _, data in ipairs(ctx.units) do
            if data.typeId == unitid and not data.dead and ctx:playerId(data.owner) == pid then
                n = n + 1
            end
        end
        return n
    end)
    d('GetUnitGoldCost', function() return 0 end)
    d('GetUnitWoodCost', function() return 0 end)
    d('GetMineGold', function() return 0 end)
    d('GetGoldOwned', function() return 0 end)
    d('GetUnitBuildTime', function() return 0 end)

    -- AI 命令记录
    d('Command', function() end)
    d('AttackMoveXY', function() end)
    d('AttackMoveKill', function() end)
    d('AttackMove', function() end)
    d('CaptainAttack', function() end)
    d('CaptainGoHome', function() end)
    d('CaptainInCombat', function() return false end)
    d('CaptainRetreating', function() return false end)

    ctx:defs('jass.ai', M)
end

return N
