-- tests/test_frame_handle.lua — frame 作为 handle 类型（不再是 integer）
local function define(h)
    h.test('frame 类型: 元数据把 frame 定义为 handle 并用于帧 API 签名', function()
        local rt = h.runtime()
        local db = rt.api.db
        h.truthy(db.types.frame, 'types.frame 应存在')
        h.eq(db.types.frame.super, 'handle')
        h.truthy(db.object_types.frame)
        h.eq(rt.api:value_kind('frame'), 'object')

        local F = db.modules['jass.japi'].functions
        local function sig(name) return F[name] end
        local function params(name)
            local out = {}
            for i, p in ipairs(sig(name).params) do out[i] = p[2] end
            return out
        end

        h.eq(params('CreateFrame')[2], 'frame', 'CreateFrame parent 应为 frame')
        h.eq(params('CreateFrame')[1], 'string', 'CreateFrame 第一个参数仍是控件类型字符串')
        h.eq(params('CreateFrame')[3], 'integer', 'CreateFrame id 仍是 integer')
        h.eq(sig('CreateFrame').returns[1], 'frame')

        -- 控件类型名 frame（字符串）不能被误改成句柄；parent 才是 frame
        h.eq(params('DzCreateFrame')[1], 'string')
        h.eq(params('DzCreateFrame')[2], 'frame')
        h.eq(params('DzCreateFrame')[3], 'integer')
        h.eq(sig('DzCreateFrame').returns[1], 'frame')
        h.eq(params('CreateFrameByTagName')[3], 'frame')
        h.eq(params('CreateSimpleFrame')[2], 'frame')

        -- 句柄参数 vs 枚举/数值参数混合
        local point = params('DzFrameSetPoint')
        h.eq(point[1], 'frame')
        h.eq(point[2], 'integer')
        h.eq(point[3], 'frame')
        h.eq(point[4], 'integer')
        h.eq(params('DzFrameSetParent')[1], 'frame')
        h.eq(params('DzFrameSetParent')[2], 'frame')
        h.eq(params('DzFrameSetEnable')[1], 'frame', '名字叫 name 的 frame 参数也应是 frame')
        h.eq(params('DzFrameSetModel')[1], 'frame')
        h.eq(params('DzFrameSetModel')[3], 'integer')

        h.eq(params('FrameSetText')[1], 'frame')
        h.eq(params('DzFrameSetText')[1], 'frame')
        h.eq(params('FrameGetParent')[1], 'frame')
        h.eq(sig('FrameGetParent').returns[1], 'frame')
        h.eq(params('FrameGetChilds')[1], 'frame')
        h.eq(params('FrameGetChilds')[2], 'frame')
        h.eq(sig('FrameGetChilds').returns[1], 'frame')
        h.eq(params('FrameGetAlpha')[1], 'frame')
        h.eq(sig('FrameGetAlpha').returns[1], 'integer')

        -- frame 返回但不叫 *Frame 的接口
        h.eq(sig('GetGameUI').returns[1], 'frame')
        h.eq(sig('DzGetGameUI').returns[1], 'frame')
        h.eq(sig('DzGetBuffBarButton').returns[1], 'frame')
        h.eq(sig('DzGetInventoryBarButton').returns[1], 'frame')
        h.eq(params('KKCommandButtonGetAbilityId')[1], 'frame')
        h.eq(sig('KKCommandButtonGetAbilityId').returns[1], 'integer')

        -- 不应误改：鼠标按键 / widget parent / 整数 ID / 颜色仍为 integer 或 widget
        h.eq(params('DzTriggerRegisterMouseEvent')[2], 'integer', '鼠标键不是 frame')
        h.eq(params('DzBindEffect')[1], 'widget', 'DzBindEffect 的 parent 是 widget')
        h.eq(params('DzFrameGetCommandBarButton')[1], 'integer')
        h.eq(sig('DzFrameGetCommandBarButton').returns[1], 'frame')
        h.eq(params('DzFrameSetTextColor')[2], 'integer')

        local param_count, return_count, function_count = 0, 0, 0
        for _, fn in pairs(F) do
            local used = false
            for _, p in ipairs(fn.params) do
                if p[2] == 'frame' then param_count = param_count + 1; used = true end
            end
            for _, r in ipairs(fn.returns) do
                if r == 'frame' then return_count = return_count + 1; used = true end
            end
            if used then function_count = function_count + 1 end
        end
        h.truthy(param_count >= 200, 'jass.japi 应有大量 frame 参数，实际 ' .. param_count)
        h.truthy(return_count >= 80, 'jass.japi 应有大量 frame 返回值，实际 ' .. return_count)
        h.truthy(function_count >= 250, '涉及 frame 的函数数量异常: ' .. function_count)
    end)

    h.test('frame 类型: 帧 API 使用 handle 对象，可读写、查找、父子关联并销毁', function()
        local rt = h.runtime()
        local ok = rt:run_source([==[
            TEST = {}
            local japi = require 'jass.japi'
            local gameui = japi.GetGameUI()
            TEST.gameui_type = sim.ctx.handle:type_of(gameui)
            TEST.gameui_table = type(gameui) == 'table'
            TEST.gameui_id = japi.DzFrameGetName(gameui) -- 仅确认句柄可用
            local a = japi.CreateFrame('FRAME', gameui, 0)
            local b = japi.CreateFrame('FRAME', gameui, 0)
            TEST.a, TEST.b, TEST.gameui = a, b, gameui
            TEST.a_type = sim.ctx.handle:type_of(a)
            TEST.a_table = type(a) == 'table'
            TEST.b_table = type(b) == 'table'
            japi.FrameSetText(a, '甲')
            japi.FrameSetText(b, '乙')
            TEST.text_a = japi.FrameGetText(a)
            TEST.text_b = japi.FrameGetText(b)
            TEST.parent_a = japi.FrameGetParent(a) == gameui
            TEST.parent_b = japi.FrameGetParent(b) == gameui
            TEST.child_a = japi.FrameGetChilds(gameui, 0) == a
            TEST.child_b = japi.FrameGetChilds(gameui, a) == b
            japi.DzFrameSetPoint(a, 0, gameui, 4, 0.25, -0.5)
            TEST.point_parent = japi.FrameGetParent(a) == gameui
            TEST.point_type = sim.ctx.handle:type_of(japi.FrameGetParent(a))
            local named = japi.CreateFrameByTagName('FRAME', '测试帧', gameui, '', 7)
            TEST.named = named
            TEST.named_type = sim.ctx.handle:type_of(named)
            TEST.found = japi.FrameFindByName('测试帧', 7) == named
            TEST.found_type = sim.ctx.handle:type_of(japi.FrameFindByName('测试帧', 7))
            TEST.name = japi.DzFrameGetName(named)
            japi.DestroyFrame(a)
            japi.DestroyFrame(b)
            japi.DestroyFrame(named)
            japi.DestroyFrame(gameui)
            TEST.a_invalid = not sim.ctx.handle:is_valid(a)
            TEST.b_invalid = not sim.ctx.handle:is_valid(b)
            TEST.gameui_invalid = not sim.ctx.handle:is_valid(gameui)
        ]==], '=frame_handles')
        h.truthy(ok, h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.eq(t.gameui_type, 'frame')
        h.truthy(t.gameui_table, 'frame 应是 handle 代理而非整数')
        h.eq(t.a_type, 'frame')
        h.truthy(t.a_table)
        h.truthy(t.b_table)
        h.eq(t.text_a, '甲')
        h.eq(t.text_b, '乙')
        h.truthy(t.parent_a)
        h.truthy(t.parent_b)
        h.truthy(t.child_a)
        h.truthy(t.child_b)
        h.truthy(t.point_parent)
        h.eq(t.point_type, 'frame')
        h.eq(t.named_type, 'frame')
        h.truthy(t.found, 'FrameFindByName 应返回传入时的同一 frame 句柄')
        h.eq(t.found_type, 'frame')
        h.eq(t.name, '测试帧')
        h.truthy(t.a_invalid)
        h.truthy(t.b_invalid)
        h.truthy(t.gameui_invalid)
    end)

    h.test('frame 类型: 命令按钮子控件缓存按 frame 句柄区分（不按整数 0 合并）', function()
        local rt = h.runtime()
        local ok = rt:run_source([==[
            TEST = {}
            local japi = require 'jass.japi'
            local b1 = japi.DzFrameGetCommandBarButton(0, 0)
            local b2 = japi.DzFrameGetCommandBarButton(0, 1)
            local c1 = japi.DzFrameGetCommandBarButtonAutoCastIndicator(b1)
            local c2 = japi.DzFrameGetCommandBarButtonAutoCastIndicator(b2)
            TEST.distinct = c1 ~= c2
            TEST.reuse = japi.DzFrameGetCommandBarButtonAutoCastIndicator(b1) == c1
            TEST.b1_type = sim.ctx.handle:type_of(b1)
            TEST.c1_type = sim.ctx.handle:type_of(c1)
            TEST.c2_type = sim.ctx.handle:type_of(c2)
            TEST.c1_parent = japi.FrameGetParent(c1) == japi.GetGameUI()
            TEST.c2_parent = japi.FrameGetParent(c2) == japi.GetGameUI()
        ]==], '=frame_cache')
        h.truthy(ok, h.errors_text(rt))
        local t = rawget(_G, 'TEST')
        h.truthy(t.distinct, '不同命令按钮的自动施法指示器应是不同 frame')
        h.truthy(t.reuse, '同一命令按钮应复用同一子 frame')
        h.eq(t.b1_type, 'frame')
        h.eq(t.c1_type, 'frame')
        h.eq(t.c2_type, 'frame')
        h.truthy(t.c1_parent)
        h.truthy(t.c2_parent)
    end)
end

return define
