-- tests/test_debug.lua — jass.debug 的句柄计数、引用计数与整数转换
local function define(h)
    h.test('debug: handlemax/handlecount 随句柄创建与销毁变化', function()
        local rt = h.runtime()
        local ctx, dbg = rt.ctx, rt.api.modules['jass.debug']
        local base_max, base_count = dbg.handlemax(), dbg.handlecount()
        h.eq(base_count, ctx.handle.created_total - ctx.handle.destroyed_total)

        local a = ctx.handle:create('location', { x = 0, y = 0 })
        local id_a = ctx.handle:id_of(a)
        h.eq(dbg.handlemax(), base_max + 1, '每创建一个句柄最大值加一')
        h.eq(dbg.handlemax(), id_a, '最大值是最后分配的句柄 id')
        h.eq(dbg.handlecount(), base_count + 1, '存活句柄数量应包含新句柄')

        local b = ctx.handle:create('timer', {})
        local id_b = ctx.handle:id_of(b)
        h.eq(dbg.handlemax(), id_b)
        h.eq(dbg.handlecount(), base_count + 2)
        ctx.handle:destroy(b, 'debug-test')
        h.eq(dbg.handlecount(), base_count + 1, '销毁后当前句柄数量减少')
        h.eq(dbg.handlemax(), id_b, '销毁不回退已经分配的最大句柄 id')
        ctx.handle:destroy(a, 'debug-test')
        h.eq(dbg.handlecount(), base_count)
    end)

    h.test('debug: h2i/i2h 与非零 handle_level 的往返转换', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local dbg = require 'jass.debug'
            local runtime = require 'jass.runtime'
            TEST.default_level = runtime.handle_level

            local timer = jass.CreateTimer()
            local id = dbg.h2i(timer)
            TEST.id = id
            TEST.same_id = id == jass.GetHandleId(timer)
            TEST.id_type = type(id)
            TEST.same_back = dbg.i2h(id) == timer
            TEST.nil_id = dbg.i2h(0)
            TEST.unknown_id = dbg.i2h(0x7FFFFFFF)
            TEST.null_handle = dbg.h2i(nil)
            TEST.unknown_handle = dbg.h2i(0x7FFFFFFF)

            local loc = jass.Location(12.5, -3.0)
            local loc_id = dbg.h2i(loc)
            TEST.loc_roundtrip = dbg.i2h(loc_id) == loc
            TEST.ids_differ = loc_id ~= id
            TEST.destroyed_id = (function()
                jass.DestroyTimer(timer)
                return dbg.h2i(timer)
            end)()
            jass.RemoveLocation(loc)
        ]==], '=debug_h2i_i2h')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.default_level, 2)
        h.truthy(got.same_id, 'h2i 应与 GetHandleId 一致')
        h.eq(got.id_type, 'number', 'h2i 应返回整数')
        h.truthy(got.same_back, 'i2h(h2i(h)) 应还原同一个句柄代理')
        h.eq(got.nil_id, nil, 'i2h(0) 应为 nil')
        h.eq(got.unknown_id, nil, '未知 id 应为 nil')
        h.eq(got.null_handle, 0, 'h2i(nil) 应为 0')
        h.eq(got.unknown_handle, 0, '非零级别下无效数字不是句柄，应返回 0')
        h.truthy(got.loc_roundtrip, 'location 句柄也应可往返转换')
        h.truthy(got.ids_differ, '不同句柄应有不同 id')
        h.eq(got.destroyed_id, got.id, '已销毁代理仍可查询原 handle id')
    end)

    h.test('debug: handle_level=0 支持原始整数句柄转换', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local runtime = require 'jass.runtime'
            runtime.handle_level = 0
            local dbg = require 'jass.debug'

            local raw = 0x123456
            TEST.raw_h2i = dbg.h2i(raw)
            TEST.raw_i2h = dbg.i2h(raw)
            TEST.zero_i2h = dbg.i2h(0)

            local timer = jass.CreateTimer()
            local id = dbg.h2i(timer)
            TEST.known_roundtrip = dbg.i2h(id) == timer
            TEST.known_id = id == jass.GetHandleId(timer)
            jass.DestroyTimer(timer)
        ]==], '=debug_level0_convert')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.raw_h2i, 0x123456, 'level 0 的整数句柄 h2i 应原样返回')
        h.eq(got.raw_i2h, 0x123456, 'level 0 的 i2h 应保留原始整数')
        h.eq(got.zero_i2h, 0, 'level 0 的 0 也应作为整数返回')
        h.truthy(got.known_roundtrip, 'SIM 中仍然可往返已登记句柄')
        h.truthy(got.known_id)
    end)

    h.test('debug: handle_ref/handle_unref 增减显式引用计数', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local runtime = require 'jass.runtime'
            runtime.handle_level = 0
            local dbg = require 'jass.debug'
            local timer = jass.CreateTimer()
            local rec = sim.ctx.handle:rec_of(timer)
            local count_before = dbg.handlecount()
            local max_before = dbg.handlemax()

            TEST.initial = rec.refcount
            TEST.ret_ref = dbg.handle_ref(timer)
            TEST.after_one = rec.refcount
            dbg.handle_ref(timer)
            TEST.after_two = rec.refcount
            TEST.count_with_refs = dbg.handlecount()
            TEST.max_with_refs = dbg.handlemax()

            TEST.ret_unref = dbg.handle_unref(timer)
            TEST.after_unref = rec.refcount
            dbg.handle_unref(timer)
            TEST.at_zero = rec.refcount
            dbg.handle_unref(timer)
            TEST.after_extra_unref = rec.refcount
            TEST.unchanged_count = dbg.handlecount() == count_before
            TEST.unchanged_max = dbg.handlemax() == max_before

            dbg.handle_ref(rec.id)
            TEST.ref_by_id = rec.refcount
            dbg.handle_unref(timer)
            TEST.unref_by_proxy = rec.refcount

            dbg.handle_ref(nil)
            dbg.handle_unref(nil)
            dbg.handle_ref(0)
            dbg.handle_unref(0)
            dbg.handle_ref(0x7FFFFFFF)
            dbg.handle_unref(0x7FFFFFFF)
            TEST.invalid_safe = true

            dbg.handle_ref(timer)
            TEST.before_destroy = rec.refcount
            jass.DestroyTimer(timer)
            TEST.destroyed = rec.destroyed
            TEST.count_after_destroy = dbg.handlecount()
            dbg.handle_unref(timer)
            TEST.after_destroy_unref = rec.refcount
        ]==], '=debug_handle_ref')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.initial, 0, '新句柄的显式引用计数从 0 开始')
        h.eq(got.ret_ref, nil, 'handle_ref 不返回值')
        h.eq(got.after_one, 1)
        h.eq(got.after_two, 2)
        h.truthy(got.unchanged_count, '引用不应被当作新句柄计数')
        h.truthy(got.unchanged_max, '引用不应改变最大句柄 id')
        h.eq(got.ret_unref, nil, 'handle_unref 不返回值')
        h.eq(got.after_unref, 1)
        h.eq(got.at_zero, 0)
        h.eq(got.after_extra_unref, 0, '多余 unref 不应让计数变成负数')
        h.eq(got.ref_by_id, 1, '应接受整数句柄 id')
        h.eq(got.unref_by_proxy, 0)
        h.truthy(got.invalid_safe, '无效句柄应安全忽略')
        h.eq(got.before_destroy, 1)
        h.truthy(got.destroyed, '引用计数不阻止正常销毁')
        h.eq(got.after_destroy_unref, 0, '销毁后仍可释放之前增加的引用')
    end)

    h.test('debug: Handle 引用计数接口与 runtime 状态隔离', function()
        local rt = h.runtime()
        local proxy = rt.ctx.handle:create('location', { x = 0, y = 0 })
        h.eq(rt.ctx.handle:ref_count(proxy), 0)
        h.eq(rt.ctx.handle:ref(proxy), 1)
        h.eq(rt.ctx.handle:ref(proxy), 2)
        h.eq(rt.ctx.handle:unref(proxy), 1)
        h.eq(rt.ctx.handle:ref_count(proxy), 1)
        h.eq(rt.ctx.handle:ref(nil), nil)
        h.eq(rt.ctx.handle:unref(nil), nil)
        h.eq(rt.ctx.handle:ref_count(nil), nil)
        h.eq(rt.ctx.runtime, require('jass.runtime'), 'runtime 表应挂到本次上下文')
        rt.ctx.handle:destroy(proxy, 'debug-test')
        h.eq(rt.ctx.handle:unref(proxy), 0)
    end)
end

return define
