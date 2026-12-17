-- sim/natives/common_data_ext.lua — 哈希表句柄判断 / 游戏缓存任务清理 / 单位恢复
--
-- 现有 common_data.lua 只生成 Save*/Load*/HaveSaved*/RemoveSaved* 的标量/具体句柄后缀。
-- 这里补上“任意句柄”版本的 HaveSavedHandle / RemoveSavedHandle，以及 gamecache 的
-- 任务级清理和 RestoreUnit。
local H = require 'sim.check'

local R = {}

-- 这些 kind 是值而不是句柄；其余 kind（unit/ability/timer/...）都视为句柄存储。
local SCALAR_KINDS = {
    integer = true,
    real    = true,
    boolean = true,
    string  = true,
}

function R.install(ctx, api)
    local common = {}

    local function saved_entry(ht, parent, child, where)
        local st     = H.state(ctx, ht, 'hashtable', where)
        local p      = H.integer(parent, where)
        local c      = H.integer(child, where)
        local bucket = st.parents and st.parents[p]
        return bucket and bucket[c], bucket, p, c
    end

    -------------------------------------------------------------------
    -- 哈希表：任意句柄存在/删除
    -------------------------------------------------------------------
    common.HaveSavedHandle = function(_, ht, parent, child)
        local entry = saved_entry(ht, parent, child, 'HaveSavedHandle')
        if not entry then return false end
        return not SCALAR_KINDS[entry.kind]
    end

    common.RemoveSavedHandle = function(_, ht, parent, child)
        local entry, bucket, _, c = saved_entry(ht, parent, child, 'RemoveSavedHandle')
        if entry and not SCALAR_KINDS[entry.kind] then
            bucket[c] = nil
        end
    end

    -------------------------------------------------------------------
    -- 游戏缓存：按任务（missionKey）整组清理
    -------------------------------------------------------------------
    common.FlushStoredMission = function(_, cache, mission_key)
        local st = H.state(ctx, cache, 'gamecache', 'FlushStoredMission')
        local mission = H.string(mission_key, 'FlushStoredMission')
        local prefix = mission .. '\0'
        local n = #prefix
        for key in pairs(st.entries or {}) do
            if key:sub(1, n) == prefix then
                st.entries[key] = nil
            end
        end
    end

    -------------------------------------------------------------------
    -- RestoreUnit：按 gamecache 中保存的单位类型/属性，在新位置创建新单位
    --
    -- 真实魔兽会从存档恢复完整单位（装备、技能、冷却、buff 等）；本地没有完整
    -- 存档数据，只恢复可推断的单位类型、生命/魔法、等级/经验与基础属性。
    -- 找不到对应存档单位时返回 nil 并记一条警告日志（而不是生成占位对象）。
    -------------------------------------------------------------------
    common.RestoreUnit = function(_, cache, mission_key, key, player, x, y, facing)
        local st           = H.state(ctx, cache, 'gamecache', 'RestoreUnit')
        local mission      = H.string(mission_key, 'RestoreUnit')
        local which_key    = H.string(key, 'RestoreUnit')
        local player_proxy = H.handle(ctx, player, 'player', 'RestoreUnit')
        local px           = H.real(x, 'RestoreUnit')
        local py           = H.real(y, 'RestoreUnit')
        local pf           = H.real(facing, 'RestoreUnit')

        local entry        = st.entries and st.entries[mission .. '\0' .. which_key]
        if not entry or entry.kind ~= 'unit' or entry.value == nil then
            ctx:log('warn', string.format('[RestoreUnit] 未找到保存的单位: %s/%s', mission, which_key))
            return nil
        end
        local rec = ctx.handle:rec_of(entry.value)
        local old = rec and (rec.state or rec.state_backup)
        if not old then
            ctx:log('warn', string.format('[RestoreUnit] 保存的单位已失效: %s/%s', mission, which_key))
            return nil
        end

        local unit = ctx:create_unit(player_proxy, old.type_id or 0, px, py, pf)
        local ust  = ctx:unit_state(unit)
        if ust then
            -- 尽量恢复可推断的战斗状态；坐标/朝向/所有者用本次调用参数覆盖。
            if old.max_hp then ust.max_hp = old.max_hp end
            if old.hp then ust.hp = math.min(old.hp, ust.max_hp or old.hp) end
            if old.max_mana then ust.max_mana = old.max_mana end
            if old.mana then ust.mana = math.min(old.mana, ust.max_mana or old.mana) end
            if old.level then ust.level = old.level end
            if old.exp then ust.exp = old.exp end
            if old.hero ~= nil then ust.hero = old.hero end
            if old.name then ust.name = old.name end
            if old.attributes then
                ust.attributes = {
                    str = old.attributes.str or 0,
                    agi = old.attributes.agi or 0,
                    int = old.attributes.int or 0,
                }
            end
        end
        return unit
    end

    -- 注解数据库里多出一条零参 `string()`（Lua-Frame 注解产生的 JASS string 类型残留）。
    -- 它不是有效的 JASS native；显式返回空串，避免落到“未实现 native”统计里。
    common.string = function()
        return ''
    end

    api:impls_table('jass.common', common)
    return common
end

return R
