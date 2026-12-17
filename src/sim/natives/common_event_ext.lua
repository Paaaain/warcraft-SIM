-- sim/natives/common_event_ext.lua — 事件 / boolexpr 扩展
--
-- 补全 11 个 common.j native：
--   And / Or / Not
--   TriggerRegisterFilterUnitEvent / TriggerRegisterGameStateEvent /
--   TriggerRegisterPlayerStateEvent / TriggerRegisterUnitInRange /
--   TriggerRegisterVariableEvent
--   GetSpellAbilityId / GetSpellTargetLoc / ExecuteFunc
--
-- 与真实魔兽的主要差异（各实现旁也有对应注释）：
--   * And/Or/Not 生成的是普通 boolexpr 句柄（句柄类型 boolexpr，transient，需要
--     DestroyBoolExpr）；操作数句柄不会被组合句柄“吞掉”，调用方仍要单独销毁。
--     操作数被销毁后，再求值组合句柄会报运行期错误（由触发器条件求值 / 过滤回调的
--     xpcall 捕获并记入错误系统），而不是静默返回 false。
--   * TriggerRegisterFilterUnitEvent 的过滤回调在事件上下文里执行：GetTriggerUnit
--     / GetFilterUnit 指向事件单位，失败不会让模拟器崩溃，会记录为运行期错误。
--   * TriggerRegisterUnitInRange 是“进入”语义：注册时已经在范围内的单位被记为
--     inside，不立即触发；离开后再进入才会重新触发；新建单位若落在范围内算一次进入。
--     真实引擎在注册瞬间/单位创建时的细节没有公开文档，这里是按“进入”事件做的
--     合理近似。范围中心单位移动时，也会重新评估其他单位是否进入它的范围。
--   * TriggerRegisterPlayerStateEvent 在每次 SetPlayerState 之后，用新值按 limitop
--     比较，成立就触发（不要求由假变真；真实引擎里也常用 >=0 之类恒真比较当
--     “状态变化”事件）。SetPlayerStateBJ / AdjustPlayerState*BJ 最终都走 SetPlayerState。
--   * TriggerRegisterGameStateEvent 采用边沿触发（比较由假变真才触发）：GAME_STATE_TIME_OF_DAY
--     支持显式 SetTimeOfDay / SetFloatGameState 与时间推进；整数状态通过
--     SetIntegerGameState 写入。否则时间每 tick 变化都会重复触发（真实引擎的
--     limit 事件对 TIME_OF_DAY 也是进入区间时触发一次，参见 Blizzard.j 的 DNC 声音）。
--   * TriggerRegisterVariableEvent 无法拦截 Lua 全局赋值，改由 Sched:advance 在
--     事件派发后和推进结束时轮询 _G 中的同名变量：只有值发生变化且新数值满足
--     limitop 才触发；同一数值重复赋值不会被观测到（与真实引擎逐次赋值触发不同）。
--     变量必须在 _G 里以 flat 名字存在（JASS 全局变量在本地就是 Lua 全局）。
--   * GetSpellAbilityId 从当前事件 data.ability 的 state.type_id / ability_id（兼容
--     id 与直接的 rawcode 整数）读取；没有事件能力时返回 0。
--   * GetSpellTargetLoc 每次调用都新建 location 句柄，调用方负责 RemoveLocation；
--     不缓存，避免跨事件复用/泄漏。
--   * ExecuteFunc 用 spawn_now 启动新线程（立即执行到第一次 TriggerSleepAction）；
--     找不到同名全局函数时记录运行期错误而不是抛异常；被调用函数里抛出的错误由
--     调度器 run_thread 捕获进错误系统，不会中断调用方线程。
local H = require 'sim.check'

local R = {}

local BOOLEAN_HANDLE_TYPES = {
    boolexpr = true,
    conditionfunc = true,
    filterfunc = true,
}

--- 把条件返回值统一成 JASS 条件风格的 boolean（非 nil/false 即真）
local function truthy(value)
    return value and true or false
end

local function evdata(ctx)
    local e = ctx.current_event
    return (e and e.data) or {}
end

--- 把 boolexpr 参数（句柄或裸 Lua 函数）规范化：
---   * 句柄类型必须是 boolexpr / conditionfunc / filterfunc；
---   * 句柄被销毁时报错并记录 use_after_destroy（H.any_handle 负责）；
---   * nil/0 在 allow_nil 时返回 nil（不过滤），否则参数错误。
local function boolean_operand(ctx, value, where, allow_nil)
    if value == nil or value == 0 then
        if allow_nil then return nil end
        H.fail(where, 'boolexpr 句柄', 'null/nil')
    end
    if type(value) == 'function' then
        return { fn = value, kind = 'function' }
    end
    H.any_handle(ctx, value, where)
    local rec = ctx.handle:rec_of(value)
    if not rec or not BOOLEAN_HANDLE_TYPES[rec.type] then
        H.fail(where, 'boolexpr 句柄',
            rec and (rec.type .. ':' .. string.format('%#x', rec.id)) or type(value))
    end
    local state = rec.state
    if type(state) ~= 'table' or type(state.fn) ~= 'function' then
        -- 例如已经被 DestroyBoolExpr 清空 fn 的旧句柄（被销毁的句柄在 H.any_handle 就会报错）
        error(where .. ': boolexpr 没有可执行的函数（可能已被销毁）', 3)
    end
    return { handle = value, state = state, kind = state.kind }
end

--- 过滤参数：允许 nil（不过滤），返回可以挂到 registration.filter 的状态表
local function filter_state(ctx, value, where)
    local operand = boolean_operand(ctx, value, where, true)
    if not operand then return nil end
    if operand.handle then return operand.state end
    return { fn = operand.fn, kind = 'function' }
end

--- 取操作数当前可执行函数。每次求值都重新检查句柄存活，这样创建 And/Or/Not
--- 之后销毁操作数也会被发现，而不是继续调用闭包里缓存的旧函数。
local function operand_fn(ctx, operand, where)
    if operand.handle then
        local rec = ctx.handle:rec_of(operand.handle)
        if not rec or rec.destroyed then
            if rec then ctx.handle:record_use_after_destroy(rec, where) end
            error(where .. ': boolexpr 操作数已被销毁', 0)
        end
        local fn = rec.state and rec.state.fn
        if type(fn) ~= 'function' then
            error(where .. ': boolexpr 操作数没有可执行的函数', 0)
        end
        return fn
    end
    return operand.fn
end

local function call_operand(ctx, operand, where)
    return operand_fn(ctx, operand, where)()
end

function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}

    -------------------------------------------------------------------
    -- limitop：操作符数值从 jass.common 常量取，不硬编码数字
    -------------------------------------------------------------------
    local OP_FUNCS = {
        LESS_THAN           = function(a, b) return a < b end,
        LESS_THAN_OR_EQUAL  = function(a, b) return a <= b end,
        EQUAL               = function(a, b) return a == b end,
        GREATER_THAN_OR_EQUAL = function(a, b) return a >= b end,
        GREATER_THAN        = function(a, b) return a > b end,
        NOT_EQUAL           = function(a, b) return a ~= b end,
    }
    local LIMIT_OPS = {}
    for name, fn in pairs(OP_FUNCS) do
        local id = C[name]
        if type(id) == 'number' then
            LIMIT_OPS[id] = fn
        end
    end

    local function check_limit_op(op, where)
        if not LIMIT_OPS[op] then
            error(string.format('%s: 无效的 limitop 参数 %s', where, tostring(op)), 3)
        end
        return op
    end

    -- context 的 check_* 方法通过这个函数比较（context 自身不依赖常量表）
    ctx.limit_compare = function(op, value, limit, where)
        local fn = LIMIT_OPS[op]
        if not fn then
            error(string.format('%s: 无效的 limitop 参数 %s',
                where or 'limitop', tostring(op)), 0)
        end
        value = tonumber(value) or 0.0
        limit = tonumber(limit) or 0.0
        return fn(value, limit)
    end

    -------------------------------------------------------------------
    -- And / Or / Not：返回可传给 TriggerAddCondition / filter 的 boolexpr 句柄
    -------------------------------------------------------------------
    local function composite(ctx, kind, operands, fn)
        return ctx.handle:create('boolexpr', {
            kind = kind,
            composite = true,
            operands = operands,
            fn = fn,
        })
    end

    common.And = function(_, a, b)
        local A = boolean_operand(ctx, a, 'And', true)
        local B = boolean_operand(ctx, b, 'And', true)
        -- 任一侧为 null 时返回 null boolexpr（与真实引擎对空句柄的宽容行为一致），不创建句柄
        if not A or not B then return nil end
        return composite(ctx, 'and', { A, B }, function()
            -- 短路：A 为假时不再求值 B
            if not truthy(call_operand(ctx, A, 'And')) then return false end
            return truthy(call_operand(ctx, B, 'And'))
        end)
    end

    common.Or = function(_, a, b)
        local A = boolean_operand(ctx, a, 'Or', true)
        local B = boolean_operand(ctx, b, 'Or', true)
        if not A or not B then return nil end
        return composite(ctx, 'or', { A, B }, function()
            -- 短路：A 为真时不再求值 B
            if truthy(call_operand(ctx, A, 'Or')) then return true end
            return truthy(call_operand(ctx, B, 'Or'))
        end)
    end

    common.Not = function(_, operand)
        local A = boolean_operand(ctx, operand, 'Not', true)
        if not A then return nil end
        return composite(ctx, 'not', { A }, function()
            return not truthy(call_operand(ctx, A, 'Not'))
        end)
    end

    -------------------------------------------------------------------
    -- 事件登记：带过滤器的单位事件 / 状态事件 / 进入范围 / 全局变量
    -------------------------------------------------------------------
    common.TriggerRegisterFilterUnitEvent = function(_, trig, unit, event, filter)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterFilterUnitEvent')
        H.state(ctx, unit, 'unit', 'TriggerRegisterFilterUnitEvent')
        local fs = filter_state(ctx, filter, 'TriggerRegisterFilterUnitEvent')
        return ctx:register_event(trig, 'unitevent',
            H.integer(event, 'TriggerRegisterFilterUnitEvent'),
            { unit = unit, filter = fs })
    end

    common.TriggerRegisterPlayerStateEvent = function(_, trig, player, state, op, limit)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterPlayerStateEvent')
        local player_proxy = H.handle(ctx, player, 'player', 'TriggerRegisterPlayerStateEvent')
        local state_id = H.integer(state, 'TriggerRegisterPlayerStateEvent')
        local op_id = check_limit_op(H.integer(op, 'TriggerRegisterPlayerStateEvent'),
            'TriggerRegisterPlayerStateEvent')
        local limit_value = H.real(limit, 'TriggerRegisterPlayerStateEvent')
        local reg = ctx:register_event(trig, 'playerstateevent', state_id, { player = player_proxy })
        reg.op = op_id
        reg.limit = limit_value
        reg.trigger_event_id = C.EVENT_PLAYER_STATE_LIMIT
        return reg
    end

    common.TriggerRegisterGameStateEvent = function(_, trig, state, op, limit)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterGameStateEvent')
        local state_id = H.integer(state, 'TriggerRegisterGameStateEvent')
        local op_id = check_limit_op(H.integer(op, 'TriggerRegisterGameStateEvent'),
            'TriggerRegisterGameStateEvent')
        local limit_value = H.real(limit, 'TriggerRegisterGameStateEvent')
        local reg = ctx:register_event(trig, 'gamestateevent', state_id, {})
        reg.op = op_id
        reg.limit = limit_value
        reg.trigger_event_id = C.EVENT_GAME_STATE_LIMIT
        return reg
    end

    common.TriggerRegisterVariableEvent = function(_, trig, var_name, op, limit)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterVariableEvent')
        local name = H.string(var_name, 'TriggerRegisterVariableEvent')
        if name == '' then
            error('TriggerRegisterVariableEvent: varName 不能为空', 2)
        end
        local op_id = check_limit_op(H.integer(op, 'TriggerRegisterVariableEvent'),
            'TriggerRegisterVariableEvent')
        local limit_value = H.real(limit, 'TriggerRegisterVariableEvent')
        local reg = ctx:register_event(trig, 'variableevent', name, {})
        reg.op = op_id
        reg.limit = limit_value
        reg.trigger_event_id = C.EVENT_GAME_VARIABLE_LIMIT
        -- 注册时快照当前全局变量值：已有值不会立即触发，只有之后发生“变化”才评估
        reg.last_value = rawget(_G, name)
        return reg
    end

    common.TriggerRegisterUnitInRange = function(_, trig, unit, range, filter)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterUnitInRange')
        H.state(ctx, unit, 'unit', 'TriggerRegisterUnitInRange')
        local r = H.real(range, 'TriggerRegisterUnitInRange')
        -- 差异：真实引擎负范围基本等同于不触发；这里钳成 0（只对同坐标的进入者生效）
        if r < 0 then r = 0.0 end
        local fs = filter_state(ctx, filter, 'TriggerRegisterUnitInRange')
        return ctx:register_unit_in_range(trig, unit, r, fs)
    end

    -------------------------------------------------------------------
    -- 事件响应取值
    -------------------------------------------------------------------
    common.GetEventPlayerState = function()
        return evdata(ctx).player_state or 0
    end

    common.GetSpellAbilityId = function()
        local data = evdata(ctx)
        local ability = data.ability
        if ability == nil then
            -- 测试/脚本也可以用 data.ability_id 直接传 rawcode
            local n = tonumber(data.ability_id or data.spell_id)
            if n then return math.tointeger(n) or math.floor(n) end
            return 0
        end
        if type(ability) == 'number' then
            return math.tointeger(ability) or math.floor(ability)
        end
        local rec = ctx.handle:rec_of(ability)
        if rec and not rec.destroyed and type(rec.state) == 'table' then
            local st = rec.state
            -- 真实 ability 句柄通常带 type_id；扩展字段 ability_id / id 也兼容。
            -- type_id 为 0（未填写）时继续看 ability_id，避免只填了 ability_id 的句柄读成 0。
            local id = st.type_id
            if id == nil or id == 0 then id = st.ability_id end
            if id == nil or id == 0 then id = st.id end
            local n = tonumber(id)
            if n then return math.tointeger(n) or math.floor(n) end
        end
        return 0
    end

    common.GetSpellTargetLoc = function()
        local data = evdata(ctx)
        local x = tonumber(data.x) or 0.0
        local y = tonumber(data.y) or 0.0
        local z = tonumber(data.z) or 0.0
        -- 每次调用都新建 location：调用方负责 RemoveLocation（真实引擎同样如此），不做缓存
        return ctx.handle:create('location', { x = x + 0.0, y = y + 0.0, z = z + 0.0 })
    end

    -------------------------------------------------------------------
    -- ExecuteFunc：按名字调用 _G 中的 Lua 函数，新线程执行
    -------------------------------------------------------------------
    common.ExecuteFunc = function(_, func_name)
        local name = H.string(func_name, 'ExecuteFunc')
        local fn = rawget(_G, name)
        if type(fn) ~= 'function' then
            -- 真实引擎会让这个新线程以“函数不存在”错误终止；这里记录到错误系统，
            -- 不向调用方抛异常（调用方线程可以继续执行）
            ctx.errors:capture('runtime',
                string.format('ExecuteFunc: 找不到名为 %q 的全局函数', name),
                { origin = 'ExecuteFunc' })
            return
        end
        -- 新线程：立即执行到第一次 TriggerSleepAction；函数内部错误由 Sched:run_thread
        -- 捕获进 ctx.errors，不会让调用方崩溃
        ctx.sched:spawn_now(fn, string.format('ExecuteFunc(%s)', name))
    end

    api:impls_table('jass.common', common)
    return common
end

return R
