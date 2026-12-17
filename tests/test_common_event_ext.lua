-- tests/test_common_event_ext.lua — 事件 / boolexpr 扩展
-- 覆盖：And/Or/Not、TriggerRegisterFilterUnitEvent、TriggerRegisterUnitInRange、
--       TriggerRegisterPlayerStateEvent、TriggerRegisterGameStateEvent、
--       TriggerRegisterVariableEvent、GetSpellAbilityId、GetSpellTargetLoc、ExecuteFunc
local function define(h)
    h.test('扩展: 11 个 native 全部真实注册（不经通用层）', function()
        local rt = h.runtime()
        local names = {
            'And', 'Or', 'Not',
            'TriggerRegisterFilterUnitEvent', 'TriggerRegisterGameStateEvent',
            'TriggerRegisterPlayerStateEvent', 'TriggerRegisterUnitInRange',
            'TriggerRegisterVariableEvent',
            'GetSpellAbilityId', 'GetSpellTargetLoc', 'ExecuteFunc',
        }
        for _, name in ipairs(names) do
            h.truthy(rt.api:impl_of('jass.common', name), '应已实现: ' .. name)
            h.truthy(type(rt.api.modules['jass.common'][name]) == 'function',
                'jass.common 包装应存在: ' .. name)
        end
        -- 直接调用不需要参数的读取函数，确认没有落进 stub 统计
        rt.api.modules['jass.common'].GetSpellAbilityId()
        rt.api.modules['jass.common'].GetEventPlayerState()
        for _, name in ipairs(names) do
            h.eq(rt.api.stub_stats['jass.common.' .. name], nil, '不应有 stub 记录: ' .. name)
        end
    end)

    h.test('扩展: And/Or/Not 真值表与 TriggerEvaluate', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { r = {} }
            local t = jass.Condition(function() return true end)
            local f = jass.Condition(function() return false end)
            local function ev(expr)
                local trig = jass.CreateTrigger()
                jass.TriggerAddCondition(trig, expr) -- 触发器接管组合 boolexpr 句柄
                local v = jass.TriggerEvaluate(trig)
                jass.DestroyTrigger(trig)
                return v
            end
            TEST.r.and_tt = ev(jass.And(t, t))
            TEST.r.and_tf = ev(jass.And(t, f))
            TEST.r.and_ff = ev(jass.And(f, f))
            TEST.r.or_tf = ev(jass.Or(t, f))
            TEST.r.or_ff = ev(jass.Or(f, f))
            TEST.r.not_t = ev(jass.Not(t))
            TEST.r.not_f = ev(jass.Not(f))
            jass.DestroyBoolExpr(t)
            jass.DestroyBoolExpr(f)
        ]])
        local r = rawget(_G, 'TEST').r
        h.eq(r.and_tt, true, 'And(true,true)')
        h.eq(r.and_tf, false, 'And(true,false)')
        h.eq(r.and_ff, false, 'And(false,false)')
        h.eq(r.or_tf, true, 'Or(true,false)')
        h.eq(r.or_ff, false, 'Or(false,false)')
        h.eq(r.not_t, false, 'Not(true)')
        h.eq(r.not_f, true, 'Not(false)')
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '操作数与触发器销毁后无泄漏')
    end)

    h.test('扩展: And/Or/Not 短路与嵌套', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { calls = {}, results = {} }
            local function rec(name, value)
                return jass.Condition(function()
                    local calls = TEST.calls
                    calls[#calls + 1] = name
                    return value
                end)
            end
            local a = rec('a', false)
            local b = rec('b', true)
            local orExpr = jass.Or(b, a)
            local andExpr = jass.And(a, orExpr)
            local notExpr = jass.Not(andExpr)
            local trig = jass.CreateTrigger()
            jass.TriggerAddCondition(trig, notExpr)
            TEST.results.not_and = jass.TriggerEvaluate(trig)
            TEST.results.calls1 = table.concat(TEST.calls, ',')

            TEST.calls = {}
            local trig2 = jass.CreateTrigger()
            jass.TriggerAddCondition(trig2, jass.And(b, a))
            TEST.results.and_ba = jass.TriggerEvaluate(trig2)
            TEST.results.calls2 = table.concat(TEST.calls, ',')

            TEST.calls = {}
            local orExpr2 = jass.Or(b, a)
            local notOr = jass.Not(orExpr2)
            local trig3 = jass.CreateTrigger()
            jass.TriggerAddCondition(trig3, notOr)
            TEST.results.not_or = jass.TriggerEvaluate(trig3)
            TEST.results.calls3 = table.concat(TEST.calls, ',')

            TEST.handles = {
                trig = trig, trig2 = trig2, trig3 = trig3,
                andExpr = andExpr, orExpr = orExpr, orExpr2 = orExpr2,
            }
            TEST.conds = { a, b }
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.results.not_and, true, 'Not(And(false, Or(true, ...))) 为真')
        h.eq(t.results.calls1, 'a', 'And 左侧为假，短路不求值 Or')
        h.eq(t.results.and_ba, false)
        h.eq(t.results.calls2, 'b,a', 'And 左侧为真时继续求值右侧')
        h.eq(t.results.not_or, false)
        h.eq(t.results.calls3, 'b', 'Or 左侧为真时短路，不求值 a')
        rt:run_source([[
            jass.DestroyTrigger(TEST.handles.trig)
            jass.DestroyTrigger(TEST.handles.trig2)
            jass.DestroyTrigger(TEST.handles.trig3)
            jass.DestroyBoolExpr(TEST.handles.andExpr)
            jass.DestroyBoolExpr(TEST.handles.orExpr)
            jass.DestroyBoolExpr(TEST.handles.orExpr2)
            jass.DestroyBoolExpr(TEST.conds[1])
            jass.DestroyBoolExpr(TEST.conds[2])
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '组合句柄与操作数都销毁后无泄漏')
    end)

    h.test('扩展: boolexpr 泄漏分类与 DestroyBoolExpr', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = {}
            local a = jass.Condition(function() return true end)
            local b = jass.Condition(function() return true end)
            local e = jass.And(a, b)
            jass.DestroyBoolExpr(a)
            jass.DestroyBoolExpr(b)
            TEST.expr = e
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 1, '未销毁的组合 boolexpr 计为 transient 泄漏')
        h.eq(rep.leak_by_type.boolexpr, 1, '泄漏类型是 boolexpr')
        rt:run_source([[jass.DestroyBoolExpr(TEST.expr)]])
        local rep2 = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep2.leak_count, 0, 'DestroyBoolExpr 后无泄漏')
        h.eq(rt.ctx.handle.usage.double_destroy, nil, '没有重复销毁')
    end)

    h.test('扩展: boolexpr 销毁边界与 use_after_destroy', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { calls = 0 }
            local a = jass.Condition(function() TEST.calls = TEST.calls + 1; return true end)
            local b = jass.Condition(function() return true end)
            local expr = jass.And(a, b)
            local trig = jass.CreateTrigger()
            jass.TriggerAddCondition(trig, expr)
            jass.DestroyBoolExpr(a) -- 只销毁操作数
            TEST.eval = jass.TriggerEvaluate(trig)
            local ok, err = pcall(jass.And, a, b)
            TEST.and_ok = ok
            TEST.and_err = tostring(err)
            local trig2 = jass.CreateTrigger()
            local ok2, err2 = pcall(jass.TriggerAddCondition, trig2, a)
            TEST.add_ok = ok2
            TEST.add_err = tostring(err2)
            -- 已挂到触发器上的组合句柄被销毁后，TriggerEvaluate 应发现并报错
            local c = jass.Condition(function() return true end)
            local d = jass.Condition(function() return true end)
            local expr2 = jass.And(c, d)
            local trig3 = jass.CreateTrigger()
            jass.TriggerAddCondition(trig3, expr2)
            jass.DestroyBoolExpr(expr2)
            TEST.eval2 = jass.TriggerEvaluate(trig3)
            TEST.trig, TEST.trig2, TEST.trig3, TEST.b = trig, trig2, trig3, b
            TEST.c, TEST.d = c, d
        ]])
        local t = rawget(_G, 'TEST')
        h.falsy(t.eval, '操作数销毁后条件求值应失败')
        h.eq(t.calls, 0, '已销毁的操作数不会被执行')
        h.falsy(t.and_ok, 'And 使用已销毁句柄应抛错')
        h.match(t.and_err, '销毁')
        h.falsy(t.add_ok, 'TriggerAddCondition 使用已销毁句柄应抛错')
        h.match(t.add_err, '销毁')
        h.falsy(t.eval2, '已销毁的已挂条件不继续执行旧闭包')
        h.truthy((rt.ctx.handle.usage.use_after_destroy or 0) >= 1, '记录 use_after_destroy')
        h.match(h.errors_text(rt), 'boolexpr', '条件求值的错误被错误系统捕获')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.DestroyTrigger(TEST.trig2)
            jass.DestroyTrigger(TEST.trig3)
            jass.DestroyBoolExpr(TEST.b)
            jass.DestroyBoolExpr(TEST.c)
            jass.DestroyBoolExpr(TEST.d)
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无 transient 泄漏')
    end)

    h.test('扩展: TriggerRegisterFilterUnitEvent 过滤回调与事件单位', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { hits = 0, hits2 = 0, f1 = 0, f2 = 0, unit_ok = false, filter_unit_ok = false }
            local target = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local other = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 500, 0, 270)
            -- SLK 示例里步兵满血 420；这里需要“受伤两次后低于 50”的过滤场景
            jass.SetUnitState(target, UNIT_STATE_LIFE, 100)
            local f1 = jass.Filter(function()
                TEST.f1 = TEST.f1 + 1
                TEST.unit_ok = (jass.GetTriggerUnit() == target)
                TEST.filter_unit_ok = (jass.GetFilterUnit() == target)
                return jass.GetUnitState(target, UNIT_STATE_LIFE) > 50.0
            end)
            local f2 = jass.Filter(function()
                TEST.f2 = TEST.f2 + 1
                return true
            end)
            local filter = jass.And(f1, f2)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterFilterUnitEvent(trig, target, EVENT_UNIT_DAMAGED, filter)
            jass.TriggerAddAction(trig, function() TEST.hits = TEST.hits + 1 end)
            -- null 过滤器等价于普通单位事件
            local trig2 = jass.CreateTrigger()
            jass.TriggerRegisterFilterUnitEvent(trig2, target, EVENT_UNIT_DAMAGED, nil)
            jass.TriggerAddAction(trig2, function() TEST.hits2 = TEST.hits2 + 1 end)
            TEST.target, TEST.other, TEST.trig, TEST.trig2 = target, other, trig, trig2
            TEST.hf1, TEST.hf2, TEST.hfilter = f1, f2, filter
            -- 未注册单位的伤害不触发
            jass.UnitDamageTarget(nil, other, 10.0, 0, false, 0, 0, 0)
            -- 第一次：HP=70，过滤通过
            jass.UnitDamageTarget(nil, target, 30.0, 0, false, 0, 0, 0)
            -- 第二次：HP=40，f1 返回 false，And 短路不再执行 f2
            jass.UnitDamageTarget(nil, target, 30.0, 0, false, 0, 0, 0)
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.hits, 1, '过滤通过的伤害触发 1 次')
        h.eq(t.f1, 2, 'f1 被两次伤害事件调用')
        h.eq(t.f2, 1, 'f1 为假时 And 短路，f2 只执行一次')
        h.truthy(t.unit_ok, '过滤回调里 GetTriggerUnit 是事件单位')
        h.truthy(t.filter_unit_ok, '过滤回调里 GetFilterUnit 是事件单位')
        h.eq(t.hits2, 2, 'nil 过滤器接受全部事件')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.DestroyTrigger(TEST.trig2)
            jass.DestroyBoolExpr(TEST.hfilter)
            jass.DestroyBoolExpr(TEST.hf1)
            jass.DestroyBoolExpr(TEST.hf2)
            jass.RemoveUnit(TEST.other)
            jass.RemoveUnit(TEST.target)
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterUnitInRange 进入/离开/边界/filter', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { enters = 0, filtered = 0, enters2 = 0 }
            local target = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local mover = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 500, 0, 270)
            local filter = jass.Filter(function()
                TEST.filtered = TEST.filtered + 1
                return jass.GetFilterUnit() == mover and jass.GetTriggerUnit() == mover
                    and jass.GetUnitX(mover) >= 0
            end)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterUnitInRange(trig, target, 200.0, filter)
            jass.TriggerAddAction(trig, function()
                TEST.enters = TEST.enters + 1
                TEST.last = jass.GetTriggerUnit()
            end)
            TEST.target, TEST.mover, TEST.trig, TEST.filter = target, mover, trig, filter
            jass.SetUnitPosition(mover, 400, 0) -- 范围外
            jass.SetUnitPosition(mover, 150, 0) -- 进入 #1
            jass.SetUnitPosition(mover, 100, 0) -- 范围内移动，不重复
            jass.SetUnitPosition(mover, 300, 0) -- 离开
            jass.SetUnitPosition(mover, 180, 0) -- 进入 #2
            jass.SetUnitPosition(mover, 300, 0) -- 离开
            jass.SetUnitPosition(mover, 200, 0) -- 恰好在边界（距离 == range）-> 进入 #3
            jass.SetUnitPosition(mover, 300, 0)
            jass.SetUnitX(mover, 150)           -- SetUnitX 也走同一移动钩子 -> 进入 #4
            jass.SetUnitPosition(mover, 300, 0)
            jass.SetUnitPosition(mover, -100, 0) -- 进入但 filter 返回 false -> 不计
            jass.SetUnitPosition(mover, 100, 0)  -- 仍在范围内，不重复评估
            jass.SetUnitPosition(mover, 300, 0)
            jass.SetUnitPosition(mover, 100, 0)  -- 重新进入，filter 通过 -> 进入 #5

            -- 注册时已在范围内的单位不会立即触发，离开后重新进入才触发
            local trig2 = jass.CreateTrigger()
            jass.TriggerRegisterUnitInRange(trig2, target, 200.0, nil)
            jass.TriggerAddAction(trig2, function() TEST.enters2 = TEST.enters2 + 1 end)
            TEST.trig2 = trig2
            TEST.enters2_after_register = TEST.enters2
            jass.SetUnitPosition(mover, 120, 0)  -- 范围内移动，仍不触发
            TEST.enters2_inside_move = TEST.enters2
            jass.SetUnitPosition(mover, 300, 0)  -- 离开
            jass.SetUnitPosition(mover, 100, 0)  -- 再进入：两个触发器都触发
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.enters, 6, '进入 6 次（150/180/200/SetUnitX 150/重新进入 100）')
        h.eq(t.filtered, 7, 'filter 被调用 7 次（含一次被拒绝的进入）')
        h.truthy(t.last == t.mover, 'GetTriggerUnit 返回进入范围的单位')
        h.eq(t.enters2_after_register, 0, '注册时已在范围内不立即触发')
        h.eq(t.enters2_inside_move, 0, '已在范围内移动不触发')
        h.eq(t.enters2, 1, '离开后重新进入触发')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.DestroyTrigger(TEST.trig2)
            jass.DestroyFilter(TEST.filter)
            jass.RemoveUnit(TEST.mover)
            jass.RemoveUnit(TEST.target)
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: 事件过滤回调抛错被错误系统捕获', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { hits = 0 }
            local target = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local trig = jass.CreateTrigger()
            -- 裸 Lua 函数也允许作为 filter（与现有 TriggerRegister* 的 filter 约定一致）
            jass.TriggerRegisterFilterUnitEvent(trig, target, EVENT_UNIT_DAMAGED, function()
                error('filter-boom')
            end)
            jass.TriggerAddAction(trig, function() TEST.hits = TEST.hits + 1 end)
            TEST.target, TEST.trig = target, trig
            jass.UnitDamageTarget(nil, target, 5.0, 0, false, 0, 0, 0)
            TEST.after = true
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.hits, 0, '过滤回调报错时不执行动作')
        h.truthy(t.after, '过滤回调报错不中断事件派发')
        h.match(h.errors_text(rt), 'filter%-boom', '过滤回调错误被捕获')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.RemoveUnit(TEST.target)
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterUnitInRange 中心移动/新建单位/移除目标', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { enters = 0 }
            local target = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local mover = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 500, 0, 270)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterUnitInRange(trig, target, 200.0, nil)
            jass.TriggerAddAction(trig, function()
                TEST.enters = TEST.enters + 1
                TEST.last = jass.GetTriggerUnit()
            end)
            TEST.target, TEST.mover, TEST.trig = target, mover, trig
            -- 中心单位移动到离 mover 100 的位置：mover 进入范围
            jass.SetUnitPosition(target, 400, 0)
            TEST.after_target_move = TEST.enters
            TEST.target_move_unit = TEST.last
            -- 新建单位直接落在范围内：算一次进入
            local spawned = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 400, 50, 270)
            TEST.spawned = spawned
            TEST.after_create = TEST.enters
            TEST.create_unit_seen = TEST.last
            jass.SetUnitPosition(spawned, 2000, 2000)
            jass.SetUnitPosition(target, 0, 0)
            -- 目标被移除后登记应失效：不触发、不报错
            jass.RemoveUnit(target)
            jass.SetUnitPosition(mover, 0, 0)
            jass.SetUnitPosition(spawned, 0, 100)
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.after_target_move, 1, '范围中心移动导致进入触发')
        h.truthy(t.target_move_unit == t.mover, '中心移动时 GetTriggerUnit 是进入者')
        h.eq(t.after_create, 2, '新建单位落在范围内触发')
        h.truthy(t.create_unit_seen == t.spawned, '新建单位事件里 GetTriggerUnit 是新单位')
        h.eq(t.enters, 2, '移除目标后不再触发')
        h.eq(#rt:errors(), 0, '移除目标后无运行期错误')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.RemoveUnit(TEST.mover)
            jass.RemoveUnit(TEST.spawned)
        ]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterPlayerStateEvent 写入比较与响应函数', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        local C = rt.api.modules['jass.common']
        rt:run_source([[
            TEST = { fired = 0, states = {}, players = {}, values = {} }
            local p = jass.Player(0)
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterPlayerStateEvent(trig, p, PLAYER_STATE_RESOURCE_GOLD,
                GREATER_THAN_OR_EQUAL, 1000.0)
            jass.TriggerAddAction(trig, function()
                TEST.fired = TEST.fired + 1
                TEST.states[#TEST.states + 1] = jass.GetEventPlayerState()
                TEST.players[#TEST.players + 1] = jass.GetTriggerPlayer()
                TEST.values[#TEST.values + 1] = jass.GetPlayerState(p, PLAYER_STATE_RESOURCE_GOLD)
                TEST.event_id = jass.GetTriggerEventId()
            end)
            TEST.p, TEST.trig = p, trig
        ]])
        local t = rawget(_G, 'TEST')
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 1500)]])
        rt:advance(0)
        h.eq(t.fired, 1, '写入 1500 >= 1000 触发')
        h.eq(t.states[1], C.PLAYER_STATE_RESOURCE_GOLD, 'GetEventPlayerState 返回状态枚举')
        h.truthy(t.players[1] == rt.ctx:player(0), 'GetTriggerPlayer 是注册的玩家')
        h.eq(t.values[1], 1500, '动作里读到新值')
        h.eq(t.event_id, C.EVENT_PLAYER_STATE_LIMIT, 'GetTriggerEventId 返回 EVENT_PLAYER_STATE_LIMIT')

        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 500)]])
        rt:advance(0)
        h.eq(t.fired, 1, '低于阈值不触发')
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 1000)]])
        rt:advance(0)
        h.eq(t.fired, 2, '边界 1000 触发')
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 1100)]])
        rt:advance(0)
        h.eq(t.fired, 3, '每次写入只要比较成立就触发')
        rt:run_source([[jass.SetPlayerState(jass.Player(1), PLAYER_STATE_RESOURCE_GOLD, 5000)]])
        rt:advance(0)
        h.eq(t.fired, 3, '其他玩家的状态写入不触发')

        rt:run_source([[jass.DisableTrigger(TEST.trig)]])
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 1200)]])
        rt:advance(0)
        h.eq(t.fired, 3, '禁用触发器不触发')
        rt:run_source([[jass.EnableTrigger(TEST.trig)]])
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 1201)]])
        rt:advance(0)
        h.eq(t.fired, 4, '重新启用后触发')

        -- Blizzard.j 包装（SetPlayerStateBJ -> AdjustPlayerStateBJ -> SetPlayerState）同样触发
        rt:run_source([[jass.SetPlayerStateBJ(jass.Player(0), PLAYER_STATE_RESOURCE_GOLD, 2000)]])
        rt:advance(0)
        h.eq(t.fired, 5, 'SetPlayerStateBJ 经由 SetPlayerState 触发')

        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
        rt:run_source([[jass.SetPlayerState(TEST.p, PLAYER_STATE_RESOURCE_GOLD, 3000)]])
        rt:advance(0)
        h.eq(t.fired, 5, 'DestroyTrigger 后不再触发')
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterPlayerStateEvent limitop 边界', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { r = {} }
            local p = jass.Player(2)
            local function trial(op, limit, value)
                local n = 0
                local trig = jass.CreateTrigger()
                jass.TriggerRegisterPlayerStateEvent(trig, p, PLAYER_STATE_RESOURCE_LUMBER, op, limit)
                jass.TriggerAddAction(trig, function() n = n + 1 end)
                jass.SetPlayerState(p, PLAYER_STATE_RESOURCE_LUMBER, value)
                jass.DestroyTrigger(trig)
                return n
            end
            local R = TEST.r
            R.lt_99 = trial(LESS_THAN, 100.0, 99)
            R.lt_100 = trial(LESS_THAN, 100.0, 100)
            R.le_100 = trial(LESS_THAN_OR_EQUAL, 100.0, 100)
            R.eq_100 = trial(EQUAL, 100.0, 100)
            R.eq_99 = trial(EQUAL, 100.0, 99)
            R.ge_100 = trial(GREATER_THAN_OR_EQUAL, 100.0, 100)
            R.gt_100 = trial(GREATER_THAN, 100.0, 100)
            R.gt_101 = trial(GREATER_THAN, 100.0, 101)
            R.ne_100 = trial(NOT_EQUAL, 100.0, 100)
            R.ne_99 = trial(NOT_EQUAL, 100.0, 99)
            local badtrig = jass.CreateTrigger()
            local ok, err = pcall(jass.TriggerRegisterPlayerStateEvent, badtrig, p,
                PLAYER_STATE_RESOURCE_LUMBER, 99, 1.0)
            jass.DestroyTrigger(badtrig)
            TEST.bad_op_ok = ok
            TEST.bad_op_err = tostring(err)
        ]])
        local r = rawget(_G, 'TEST').r
        h.eq(r.lt_99, 1, 'LESS_THAN: 99 < 100')
        h.eq(r.lt_100, 0, 'LESS_THAN: 100 不小于 100')
        h.eq(r.le_100, 1, 'LESS_THAN_OR_EQUAL: 100 <= 100')
        h.eq(r.eq_100, 1, 'EQUAL: 100')
        h.eq(r.eq_99, 0, 'EQUAL: 99')
        h.eq(r.ge_100, 1, 'GREATER_THAN_OR_EQUAL: 100 >= 100')
        h.eq(r.gt_100, 0, 'GREATER_THAN: 100 不大于 100')
        h.eq(r.gt_101, 1, 'GREATER_THAN: 101 > 100')
        h.eq(r.ne_100, 0, 'NOT_EQUAL: 100')
        h.eq(r.ne_99, 1, 'NOT_EQUAL: 99')
        h.falsy(rawget(_G, 'TEST').bad_op_ok, '无效 limitop 应报错')
        h.match(rawget(_G, 'TEST').bad_op_err, 'limitop')
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterGameStateEvent TIME_OF_DAY 设置与推进', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        local C = rt.api.modules['jass.common']
        rt:run_source([[
            TEST = { fired = 0, states = {}, times = {} }
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterGameStateEvent(trig, GAME_STATE_TIME_OF_DAY, GREATER_THAN_OR_EQUAL, 12.0)
            jass.TriggerAddAction(trig, function()
                TEST.fired = TEST.fired + 1
                TEST.states[#TEST.states + 1] = jass.GetEventGameState()
                TEST.times[#TEST.times + 1] = jass.GetTimeOfDay()
                TEST.event_id = jass.GetTriggerEventId()
            end)
            TEST.trig = trig
        ]])
        local t = rawget(_G, 'TEST')
        rt:advance(0)
        h.eq(t.fired, 0, '初始 08:00 未进入 >=12 区间，不触发')
        rt:run_source([[jass.SetTimeOfDay(13.0)]])
        rt:advance(0)
        h.eq(t.fired, 1, '显式 SetTimeOfDay 跨过阈值触发')
        h.eq(t.states[1], C.GAME_STATE_TIME_OF_DAY, 'GetEventGameState 返回 GAME_STATE_TIME_OF_DAY')
        h.eq(t.event_id, C.EVENT_GAME_STATE_LIMIT, 'GetTriggerEventId 返回 EVENT_GAME_STATE_LIMIT')
        h.near(t.times[1], 13.0, 1e-9)
        rt:run_source([[jass.SetTimeOfDay(14.0)]]); rt:advance(0)
        h.eq(t.fired, 1, '仍在区间内不重复触发（边沿）')
        rt:run_source([[jass.SetTimeOfDay(10.0)]]); rt:advance(0)
        h.eq(t.fired, 1, '退出区间不触发')
        rt:run_source([[jass.SetTimeOfDay(12.0)]]); rt:advance(0)
        h.eq(t.fired, 2, '恰好等于阈值再次进入触发')
        rt:run_source([[jass.SetTimeOfDay(8.0)]]); rt:advance(0)
        h.eq(t.fired, 2)

        -- 默认 480 秒一天：0.05 小时/秒；8 -> 10.5（50s）不触发，再到 13（100s）跨过 12
        rt:advance(50)
        h.near(rt.ctx.game.time_of_day, 10.5, 1e-6)
        h.eq(t.fired, 2, '推进到 10.5 未达阈值')
        rt:advance(50)
        h.near(rt.ctx.game.time_of_day, 13.0, 1e-6)
        h.eq(t.fired, 3, '时间推进跨过阈值触发一次')
        rt:advance(50)
        h.eq(t.fired, 3, '继续推进仍满足条件不重复触发')

        -- SetFloatGameState(GAME_STATE_TIME_OF_DAY) 也驱动真实时钟并触发事件
        rt:run_source([[jass.SetTimeOfDay(10.0)]]); rt:advance(0)
        rt:run_source([[jass.SetFloatGameState(GAME_STATE_TIME_OF_DAY, 13.5)]]); rt:advance(0)
        h.eq(t.fired, 4, 'SetFloatGameState 驱动 TIME_OF_DAY 触发')
        h.near(rt.ctx.game.time_of_day, 13.5, 1e-9)
        h.near(rt.api.modules['jass.common'].GetFloatGameState(C.GAME_STATE_TIME_OF_DAY), 13.5, 1e-9)

        rt:run_source([[jass.DestroyTrigger(TEST.trig)]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterGameStateEvent 整数状态', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        local C = rt.api.modules['jass.common']
        rt:run_source([[
            TEST = { dis = 0, divine = 0 }
            local t1 = jass.CreateTrigger()
            jass.TriggerRegisterGameStateEvent(t1, GAME_STATE_DISCONNECTED, EQUAL, 1.0)
            jass.TriggerAddAction(t1, function()
                TEST.dis = TEST.dis + 1
                TEST.dis_state = jass.GetEventGameState()
            end)
            local t2 = jass.CreateTrigger()
            jass.TriggerRegisterGameStateEvent(t2, GAME_STATE_DIVINE_INTERVENTION, GREATER_THAN, 0.0)
            jass.TriggerAddAction(t2, function()
                TEST.divine = TEST.divine + 1
                TEST.divine_state = jass.GetEventGameState()
            end)
            TEST.t1, TEST.t2 = t1, t2
        ]])
        local t = rawget(_G, 'TEST')
        rt:run_source([[jass.SetIntegerGameState(GAME_STATE_DISCONNECTED, 1)]]); rt:advance(0)
        h.eq(t.dis, 1, 'GAME_STATE_DISCONNECTED 0 -> 1 触发')
        h.eq(t.dis_state, C.GAME_STATE_DISCONNECTED)
        rt:run_source([[jass.SetIntegerGameState(GAME_STATE_DISCONNECTED, 1)]]); rt:advance(0)
        h.eq(t.dis, 1, '值未变化不重复触发')
        rt:run_source([[jass.SetIntegerGameState(GAME_STATE_DISCONNECTED, 0)]]); rt:advance(0)
        h.eq(t.dis, 1, '比较由真变假不触发')
        rt:run_source([[jass.SetIntegerGameState(GAME_STATE_DISCONNECTED, 1)]]); rt:advance(0)
        h.eq(t.dis, 2, '再次进入条件触发')
        rt:run_source([[jass.SetIntegerGameState(GAME_STATE_DIVINE_INTERVENTION, 1)]]); rt:advance(0)
        h.eq(t.divine, 1, 'GAME_STATE_DIVINE_INTERVENTION 0 -> 1 触发')
        h.eq(t.divine_state, C.GAME_STATE_DIVINE_INTERVENTION)
        rt:run_source([[jass.DestroyTrigger(TEST.t1); jass.DestroyTrigger(TEST.t2)]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: TriggerRegisterVariableEvent 全局变量轮询', function()
        rawset(_G, 'SIM_VAR_A', nil)
        rawset(_G, 'SIM_VAR_B', nil)
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        local C = rt.api.modules['jass.common']
        rt:run_source([[
            SIM_VAR_A = 0
            TEST = { fired = 0, stamps = {} }
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterVariableEvent(trig, 'SIM_VAR_A', GREATER_THAN_OR_EQUAL, 100.0)
            jass.TriggerAddAction(trig, function()
                TEST.fired = TEST.fired + 1
                TEST.stamps[#TEST.stamps + 1] = sim.now()
                TEST.event_id = jass.GetTriggerEventId()
            end)
            local trig2 = jass.CreateTrigger()
            jass.TriggerRegisterVariableEvent(trig2, 'SIM_VAR_B', EQUAL, 7.0)
            jass.TriggerAddAction(trig2, function() TEST.fired_b = (TEST.fired_b or 0) + 1 end)
            TEST.trig, TEST.trig2 = trig, trig2
        ]])
        rt:advance(0)
        local t = rawget(_G, 'TEST')
        h.eq(t.fired, 0, '初始值 0 不满足，不触发')
        rt:run_source([[SIM_VAR_A = 50]]); rt:advance(0)
        h.eq(t.fired, 0, '值变化但比较不成立，不触发')
        rt:run_source([[SIM_VAR_A = 150]]); rt:advance(0)
        h.eq(t.fired, 1, '设置全局变量后 tick 触发')
        h.eq(t.event_id, C.EVENT_GAME_VARIABLE_LIMIT, 'GetTriggerEventId 返回 EVENT_GAME_VARIABLE_LIMIT')
        h.near(t.stamps[1], 0.0, 1e-9)
        rt:run_source([[SIM_VAR_A = 200]]); rt:advance(0)
        h.eq(t.fired, 2, '再次变化且成立继续触发')
        rt:run_source([[SIM_VAR_A = 200]]); rt:advance(0)
        h.eq(t.fired, 2, '同一数值重复赋值轮询无法观测（已记录差异）')
        rt:run_source([[SIM_VAR_A = 50]]); rt:advance(0)
        h.eq(t.fired, 2, '降到阈值以下不触发')

        -- 计时器回调里赋值：同一时刻的事件派发后检查触发
        rt:run_source([[
            local timer = jass.CreateTimer()
            jass.TimerStart(timer, 0.5, false, function()
                SIM_VAR_A = 100
                jass.DestroyTimer(timer)
            end)
        ]])
        rt:advance(0.5)
        h.eq(t.fired, 3, '计时器回调里改全局变量，同一 tick 内触发')
        h.near(t.stamps[3], 0.5, 1e-9)

        -- 注册时不存在的全局变量，之后第一次赋值也能触发
        rt:run_source([[SIM_VAR_B = 7]]); rt:advance(0)
        h.eq(t.fired_b, 1, '注册时不存在、之后赋值的变量可触发')

        rt:run_source([[jass.DisableTrigger(TEST.trig)]]); rt:run_source([[SIM_VAR_A = 300]]); rt:advance(0)
        h.eq(t.fired, 3, '禁用后不触发')
        rt:run_source([[jass.EnableTrigger(TEST.trig)]]); rt:run_source([[SIM_VAR_A = 301]]); rt:advance(0)
        h.eq(t.fired, 4, '重新启用后触发')
        rt:run_source([[jass.DestroyTrigger(TEST.trig)]]); rt:run_source([[SIM_VAR_A = 400]]); rt:advance(0)
        h.eq(t.fired, 4, '销毁后不再触发')
        rt:run_source([[jass.DestroyTrigger(TEST.trig2)]])
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
        rawset(_G, 'SIM_VAR_A', nil)
        rawset(_G, 'SIM_VAR_B', nil)
    end)

    h.test('扩展: GetSpellAbilityId 与 GetSpellTargetLoc', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { ids = {}, locs = {}, x = {}, y = {}, same = false }
            local unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local ability1 = sim.ctx.handle:create('ability', { type_id = fourCC('AHbz'), level = 1 })
            local ability2 = sim.ctx.handle:create('ability', { ability_id = fourCC('AHtb') })
            local trig = jass.CreateTrigger()
            jass.TriggerRegisterUnitEvent(trig, unit, EVENT_UNIT_SPELL_EFFECT)
            jass.TriggerAddAction(trig, function()
                local n = #TEST.ids + 1
                TEST.ids[n] = jass.GetSpellAbilityId()
                local loc = jass.GetSpellTargetLoc()
                TEST.locs[n] = loc
                TEST.x[n] = jass.GetLocationX(loc)
                TEST.y[n] = jass.GetLocationY(loc)
                local loc2 = jass.GetSpellTargetLoc()
                TEST.same = TEST.same or (loc2 == loc)
                jass.RemoveLocation(loc2)
            end)
            TEST.unit, TEST.trig = unit, trig
            TEST.ability1, TEST.ability2 = ability1, ability2
            sim.ctx:fire_event('unitevent', EVENT_UNIT_SPELL_EFFECT, {
                unit = unit, source = unit, ability = ability1, x = 123.5, y = -45.25,
            })
            sim.ctx:fire_event('unitevent', EVENT_UNIT_SPELL_EFFECT, {
                unit = unit, source = unit, ability = ability2, x = 1.0, y = 2.0,
            })
            sim.ctx:fire_event('unitevent', EVENT_UNIT_SPELL_EFFECT, {
                unit = unit, source = unit, ability = fourCC('AHab'), x = 0.0, y = 0.0,
            })
            -- 事件外：返回 0 与 (0,0)，并且每次都是新的 location
            TEST.outside_id = jass.GetSpellAbilityId()
            local empty = jass.GetSpellTargetLoc()
            TEST.empty_x = jass.GetLocationX(empty)
            TEST.empty_y = jass.GetLocationY(empty)
            jass.RemoveLocation(empty)
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.ids[1], fourCC('AHbz'), 'ability.state.type_id')
        h.eq(t.ids[2], fourCC('AHtb'), 'ability.state.ability_id')
        h.eq(t.ids[3], fourCC('AHab'), 'data.ability 直接是 rawcode 整数')
        h.near(t.x[1], 123.5, 1e-9)
        h.near(t.y[1], -45.25, 1e-9)
        h.falsy(t.same, '每次 GetSpellTargetLoc 都是新句柄')
        h.eq(t.outside_id, 0, '事外 GetSpellAbilityId 返回 0')
        h.near(t.empty_x, 0.0, 1e-9)
        h.near(t.empty_y, 0.0, 1e-9)
        h.eq(rt.ctx.handle.counts.location, 3, '每次事件保留一个 location，临时句柄已移除')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            for i = 1, #TEST.locs do jass.RemoveLocation(TEST.locs[i]) end
            sim.ctx.handle:destroy(TEST.ability1)
            sim.ctx.handle:destroy(TEST.ability2)
            jass.RemoveUnit(TEST.unit)
        ]])
        h.eq(rt.ctx.handle.counts.location, 0, 'location 全部释放')
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '清理后无泄漏')
    end)

    h.test('扩展: ExecuteFunc 新线程、等待与错误捕获', function()
        local rt = h.runtime()
        local before = rt.ctx.leak:snapshot()
        rt:run_source([[
            TEST = { called = 0, log = {}, after = false }
            function EXT_FUNC_WAIT()
                TEST.called = TEST.called + 1
                TEST.log[#TEST.log + 1] = 'start'
                jass.TriggerSleepAction(0.25)
                TEST.log[#TEST.log + 1] = 'resume'
            end
            function EXT_FUNC_BOOM()
                error('boom-from-executefunc')
            end
            jass.ExecuteFunc('EXT_FUNC_WAIT')
            TEST.log_after_call = table.concat(TEST.log, ',')
            jass.ExecuteFunc('EXT_FUNC_BOOM')
            TEST.after = true
            jass.ExecuteFunc('EXT_FUNC_NOT_EXIST')
            TEST.after_missing = true
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.called, 1)
        h.eq(t.log_after_call, 'start', 'ExecuteFunc 立即执行到第一次等待')
        h.truthy(t.after, '被调用函数抛错不会中断调用方')
        h.truthy(t.after_missing, '找不到函数时调用方继续执行')
        rt:advance(0.3)
        h.eq(table.concat(t.log, ','), 'start,resume', '等待后恢复执行')
        local errs = h.errors_text(rt)
        h.match(errs, 'boom%-from%-executefunc', '函数内部错误被错误系统捕获')
        h.match(errs, 'EXT_FUNC_NOT_EXIST', '不存在的函数被记录为错误')
        h.match(errs, 'ExecuteFunc')
        rawset(_G, 'EXT_FUNC_WAIT', nil)
        rawset(_G, 'EXT_FUNC_BOOM', nil)
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '无句柄泄漏')
    end)

    h.test('扩展: 参数校验与 null 语义', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local trig = jass.CreateTrigger()
            local unit = sim.ctx:create_unit(sim.player(0), fourCC('hfoo'), 0, 0, 270)
            local cond = jass.Condition(function() return true end)
            TEST.trig, TEST.unit, TEST.cond = trig, unit, cond
            TEST.and_nil = (jass.And(nil, cond) == nil)
            TEST.or_nil = (jass.Or(cond, nil) == nil)
            TEST.not_nil = (jass.Not(nil) == nil)
            TEST.bad_handle = not pcall(jass.And, 123, cond)
            TEST.bad_filter = not pcall(jass.TriggerRegisterFilterUnitEvent, trig, unit,
                EVENT_UNIT_DEATH, 123)
            TEST.bad_op = not pcall(jass.TriggerRegisterGameStateEvent, trig,
                GAME_STATE_TIME_OF_DAY, 99, 1.0)
            TEST.bad_op2 = not pcall(jass.TriggerRegisterPlayerStateEvent, trig, jass.Player(0),
                PLAYER_STATE_RESOURCE_GOLD, 99, 1.0)
            TEST.bad_unit = not pcall(jass.TriggerRegisterUnitInRange, trig, 123, 100.0, nil)
            TEST.bad_var = not pcall(jass.TriggerRegisterVariableEvent, trig, '', GREATER_THAN, 0.0)
            TEST.bad_trig = not pcall(jass.TriggerRegisterGameStateEvent, nil,
                GAME_STATE_TIME_OF_DAY, EQUAL, 1.0)
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.and_nil, 'And(null, x) 返回 null boolexpr')
        h.truthy(t.or_nil, 'Or(x, null) 返回 null boolexpr')
        h.truthy(t.not_nil, 'Not(null) 返回 null boolexpr')
        h.truthy(t.bad_handle, 'And 的非句柄参数应报错')
        h.truthy(t.bad_filter, '过滤参数类型错误应报错')
        h.truthy(t.bad_op, 'GameStateEvent 无效 limitop 应报错')
        h.truthy(t.bad_op2, 'PlayerStateEvent 无效 limitop 应报错')
        h.truthy(t.bad_unit, 'UnitInRange 无效 unit 参数应报错')
        h.truthy(t.bad_var, 'VariableEvent 空变量名应报错')
        h.truthy(t.bad_trig, '空 trigger 参数应报错')
        rt:run_source([[
            jass.DestroyTrigger(TEST.trig)
            jass.DestroyBoolExpr(TEST.cond)
            jass.RemoveUnit(TEST.unit)
        ]])
    end)
end

return define
