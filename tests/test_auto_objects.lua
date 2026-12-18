-- tests/test_auto_objects.lua — 通用层的“自动占位对象”
--
-- 规则：未实现的 native 按注解返回类型给默认值；
--   对象类型（unit/ability/item/...）→ 自动生成一个可用句柄（同一函数缓存复用）；
--   枚举类型 → 0；数组 → 空 table；数字/布尔/字符串 → 默认值。
local function define(h)
    local MODULE_ORDER = { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }
    --- 通用层对所有模块生效：优先用 common，其次在仍缺失的 code/japi/ai 里找。
    local function find_unimplemented(rt, want_type)
        for _, module in ipairs(MODULE_ORDER) do
            local names = {}
            for name in pairs(rt.api.db.modules[module].functions) do
                if not rt.api:impl_of(module, name) then names[#names + 1] = name end
            end
            table.sort(names)
            for _, name in ipairs(names) do
                local sig = rt.api.db.modules[module].functions[name]
                for _, r in ipairs(sig.returns) do
                    if r == want_type then return name, sig, module end
                end
            end
        end
        -- 四个模块都已 100% 覆盖后，用 jass.japi 的 register_japi 动态注册一个
        -- 仅测试用的未实现 native，继续验证通用层的自动占位对象逻辑。
        local name = 'SimAuto' .. (want_type:gsub('[^%w]', '_'))
        local existing = rt.api.modules['jass.japi'][name]
        if existing and not rt.api:impl_of('jass.japi', name) then
            local sig = rt.api.db.modules['jass.japi'].functions[name]
            if sig then return name, sig, 'jass.japi' end
        end
        rt.api:register_japi(('native %s takes nothing returns %s'):format(name, want_type))
        local sig = rt.api.db.modules['jass.japi'].functions[name]
        if sig then return name, sig, 'jass.japi' end
    end

    h.test('自动占位: 未实现 native 返回 unit 时得到可用的 unit 对象', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'unit')
        h.truthy(name, '数据库里应有未实现且返回 unit 的函数')
        local wrapper = rt.api.modules[module][name]
        local unit = wrapper()
        h.truthy(unit, '应返回对象')
        h.eq(rt.ctx.handle:type_of(unit), 'unit')
        h.truthy(rt.ctx.handle:is_valid(unit))
        local rec = rt.ctx.handle:rec_of(unit)
        h.truthy(rec.synthetic, '应标记为自动占位对象')
        h.match(tostring(rec.synthetic_by), name)
        -- 用已实现的 native 操作它
        h.eq(rt.api.modules['jass.common'].GetUnitX(unit), 0.0)
        h.truthy(rt.api.modules['jass.common'].GetHandleId(unit) > 0)
        h.eq(rt.api.modules['jass.common'].GetUnitName(unit), '')
    end)

    h.test('自动占位: 同一函数多次调用返回同一个对象', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'unit')
        local wrapper = rt.api.modules[module][name]
        local a = wrapper()
        local b = wrapper()
        h.eq(a, b, '缓存复用')
        local list = rt.api:synthetic_list(nil, true)
        local found
        for _, stat in ipairs(list) do
            if stat.name == name then found = stat end
        end
        h.truthy(found, '应记入合成对象统计')
        h.eq(found.calls, 2)
        h.eq(found.created, 1)
    end)

    h.test('自动占位: item / ability / location 等类型都能生成', function()
        local rt = h.runtime()
        local want = { 'item', 'ability', 'group', 'location', 'trigger', 'timer', 'effect' }
        for _, type_name in ipairs(want) do
            local name, _, module = find_unimplemented(rt, type_name)
            if name then
                local obj = rt.api.modules[module][name]()
                h.truthy(obj, type_name .. ' 应生成对象: ' .. name)
                h.eq(rt.ctx.handle:type_of(obj), type_name, type_name .. ' 类型')
                h.truthy(rt.ctx.handle:rec_of(obj).synthetic)
            end
        end
    end)

    h.test('自动占位: 生成的 location 可以正常销毁', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'location')
        local loc = rt.api.modules[module][name]()
        h.truthy(loc)
        rt.api.modules['jass.common'].RemoveLocation(loc)
        h.falsy(rt.ctx.handle:is_valid(loc))
        -- 销毁后再次调用会重新生成
        local loc2 = rt.api.modules[module][name]()
        h.truthy(loc2)
        h.neq(loc2, loc)
        rt.api.modules['jass.common'].RemoveLocation(loc2)
    end)

    h.test('自动占位: 枚举/数字/数组类型保持原默认值', function()
        local rt = h.runtime()
        local api = rt.api
        h.eq(api:default_value('race', 'jass.common', 'X', 1), 0, '枚举')
        h.eq(api:default_value('integer', 'jass.common', 'X', 1), 0, '整数')
        h.eq(api:default_value('boolean', 'jass.common', 'X', 1), false, '布尔')
        h.eq(api:default_value('string', 'jass.common', 'X', 1), '', '字符串')
        local arr = api:default_value('unit[]', 'jass.common', 'X', 1)
        h.eq(type(arr), 'table')
        h.eq(#arr, 0)
    end)

    h.test('自动占位: 不计入泄漏，但单独统计', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'location')
        local wrapper = rt.api.modules[module][name]
        local before = rt.ctx.leak:snapshot()
        wrapper()
        local rep = rt.ctx.leak:build(before, rt.ctx.leak:snapshot(), {})
        h.eq(rep.leak_count, 0, '自动占位对象不算泄漏')
        h.eq(rep.synthetic_count, 1)
        h.eq(rep.synthetic_by_type.location, 1)
    end)

    h.test('自动占位: 脚本里直接调用也能拿到对象', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'unit')
        local ok = rt:run_source(('TEST = {}; local lib = require(%q); local u = lib[%q](); TEST.type = type(u); TEST.x = jass.GetUnitX(u); TEST.id = jass.GetHandleId(u)'):format(module, name),
            '=auto_object')
        h.truthy(ok, h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.type, 'table')
        h.eq(t.x, 0.0)
        h.truthy(t.id > 0)
    end)

    h.test('自动占位: 缓存对象被脚本销毁后会重新生成', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'location')
        h.truthy(name, '需要有未实现且返回 location 的函数')
        local wrapper = rt.api.modules[module][name]
        local g = wrapper()
        rt.api.modules['jass.common'].RemoveLocation(g)
        local g2 = wrapper()
        h.truthy(g2)
        h.neq(g2, g)
        rt.api.modules['jass.common'].RemoveLocation(g2)
    end)

    h.test('自动占位: 报告/JSON 结构与 --count-synthetic 退出码', function()
        local rt = h.runtime({ count_synthetic = false })
        local unit_name, _, module = find_unimplemented(rt, 'unit')
        rt.api.modules[module][unit_name]()
        rt.baseline = rt.ctx.leak:snapshot()
        rt.final = rt.ctx.leak:snapshot()
        rt.report = rt.ctx.leak:build(rt.baseline, rt.final, {})
        local Report = require 'sim.report'
        local lines, code = Report.console(rt, true)
        h.eq(code, 0, '默认不计入退出码')
        h.match(table.concat(lines, '\n'), '自动占位对象')
        local data = Report.to_table(rt, true, code)
        h.truthy(data.synthetic, 'JSON 应包含 synthetic')
        h.truthy(data.synthetic.native_count >= 1)
        h.truthy(data.synthetic.alive_count >= 1)
        -- 打开 count_synthetic 后计入退出码
        rt.cfg.count_synthetic = true
        local _, code2 = Report.console(rt, true)
        h.eq(code2, 1)
    end)

    h.test('自动占位: 可以注册/覆盖类型工厂', function()
        local rt = h.runtime()
        local name, _, module = find_unimplemented(rt, 'unit')
        rt.ctx.helper.register_object_type('unit', function(ctx)
            return ctx:create_unit(ctx:player(2), 0x48666F6F, 100.0, 200.0, 90.0)
        end)
        local unit = rt.api.modules[module][name]()
        h.eq(rt.api.modules['jass.common'].GetUnitX(unit), 100.0)
        h.eq(rt.api.modules['jass.common'].GetUnitY(unit), 200.0)
    end)
end

return define
