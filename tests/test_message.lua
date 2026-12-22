-- tests/test_message.lua — jass.message 的输入、投影、钩子与本地命令
local function define(h)
    h.test('message: keyboard 常量、按钮和公共选择器状态', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local state = sim.message
            TEST.is_table = type(msg) == 'table'
            TEST.default_hook = msg.hook
            TEST.default_order_hook = msg.order_hook
            TEST.default_debug = msg.order_enable_debug
            TEST.no_injection_on_public = msg.set_mouse == nil and msg.dispatch_hook == nil
            TEST.keys = {
                msg.keyboard.SHIFT, msg.keyboard.CTRL, msg.keyboard.ALT,
                msg.keyboard.A, msg.keyboard.Z, msg.keyboard['0'], msg.keyboard['9'],
                msg.keyboard.F12, msg.keyboard.ENTER,
            }

            local a, o, f = msg.button(0, 0)
            TEST.empty_button = { a, o, f }
            local invalid = { msg.button(4, 0) }
            TEST.invalid_button = invalid
            TEST.bad_set = state:set_button(-1, 0, 1, 2, 3)
            TEST.good_set = state:set_button(2, 1, 0x4162696C, 0x646D6F76, 3)
            TEST.button_1 = { msg.button(2, 1) }
            TEST.good_table_set = state:set_button(3, 2, { ability = 12, order = 34, flag = 5 })
            TEST.button_2 = { msg.button(3, 2) }
            state:clear_buttons()
            TEST.after_clear = { msg.button(2, 1) }

            state:set_common_selector(123, 456, 1)
            TEST.selector = { msg.common_selector() }
            TEST.public_selector_untouched = msg.common_selector() == 123
        ]==], '=message_buttons')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.is_table)
        h.eq(got.default_hook, nil, '默认没有输入 hook')
        h.eq(got.default_order_hook, nil, '默认没有命令 hook')
        h.eq(got.default_debug, false, '命令调试日志默认关闭')
        h.truthy(got.no_injection_on_public, '注入方法是 sim.message 的内部助手，不混入公共模块')
        local expected_keys = { 0, 1, 2, 65, 90, 48, 57, 779, 513 }
        for i = 1, #expected_keys do
            h.eq(got.keys[i], expected_keys[i], 'keyboard 常量 #' .. i)
        end
        h.eq(got.empty_button[1], 0)
        h.eq(got.empty_button[2], 0)
        h.eq(got.empty_button[3], 0)
        h.eq(got.invalid_button[1], 0, '越界按钮读取应返回 0')
        h.falsy(got.bad_set, '越界按钮注入应失败')
        h.truthy(got.good_set)
        h.eq(got.button_1[1], 0x4162696C)
        h.eq(got.button_1[2], 0x646D6F76)
        h.eq(got.button_1[3], 3)
        h.truthy(got.good_table_set, 'set_button 应接受表形式的按钮信息')
        h.eq(got.button_2[1], 12)
        h.eq(got.button_2[2], 34)
        h.eq(got.button_2[3], 5)
        h.eq(got.after_clear[1], 0, 'clear_buttons 后应恢复空按钮')
        h.eq(got.selector[1], 123)
        h.eq(got.selector[2], 456)
        h.eq(got.selector[3], 1)
        h.truthy(got.public_selector_untouched)
    end)

    h.test('message: selection 与 SelectUnit、japi 本地选择保持一致', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local jass = require 'jass.common'
            local japi = require 'jass.japi'
            local state = sim.ctx.japi
            local ctx = sim.ctx
            local p = ctx:player(0)
            local u1 = ctx:create_unit(p, 0x68706F74, 100, 100, 0)
            local u2 = ctx:create_unit(p, 0x68706F74, 300, 300, 0)
            TEST.none = msg.selection() == nil
            jass.SelectUnit(u1, true)
            TEST.selected = msg.selection() == u1
            jass.ClearSelection()
            TEST.cleared = msg.selection() == nil

            state.local_selected_units = { u2 }
            TEST.japi_list = msg.selection() == u2
            state.local_selected_units = {}
            TEST.japi_empty = msg.selection() == nil
            state.local_selected_units = nil

            state.input.select_unit = u2
            TEST.japi_fallback = msg.selection() == u2
            state.input.select_unit = nil
            TEST.done = true
        ]==], '=message_selection')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.none)
        h.truthy(got.selected, 'SelectUnit 选中的单位应可由 selection 读取')
        h.truthy(got.cleared, 'ClearSelection 后 selection 应为 nil')
        h.truthy(got.japi_list)
        h.truthy(got.japi_empty)
        h.truthy(got.japi_fallback)
    end)

    h.test('message: 坐标投影可逆，缩放与相机目标正确', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local jass = require 'jass.common'
            local state = sim.message
            local function near(a, b, eps)
                eps = eps or 1e-6
                assert(type(a) == 'number' and type(b) == 'number' and math.abs(a - b) <= eps,
                    tostring(a) .. ' ~= ' .. tostring(b))
            end
            local x, y, scale = msg.world_to_screen(0, 0, 0)
            near(x, 0.4); near(y, 0.3); near(scale, 1.0)
            local wx, wy = msg.screen_to_world(0.4, 0.3)
            near(wx, 0); near(wy, 0)

            jass.SetCameraPosition(100, -250)
            wx, wy = msg.screen_to_world(0.4, 0.3)
            near(wx, 100); near(wy, -250)
            local sx, sy, s = msg.world_to_screen(325, -125, 0)
            local bx, by = msg.screen_to_world(sx, sy)
            near(bx, 325); near(by, -125); near(s, 1.0)
            local hx, hy, hs = msg.world_to_screen(325, -125, 400)
            near(hx, sx); assert(hy < sy, '更高的 z 应在屏幕更上方'); assert(hs > s, '近大远小')

            local mx, my = state:set_mouse(0.2, 0.15)
            local rx, ry = state:set_mouse(0.2, 0.15)
            near(mx, rx); near(my, ry)
            local jx, jy = msg.mouse()
            near(jx, rx); near(jy, ry)
            local jxp, jyp = msg.screen_to_world(0.2, 0.15)
            near(jx, jxp); near(jy, jyp)
            local japi = require 'jass.japi'
            assert(japi.DzGetMouseX() == 480 and japi.DzGetMouseY() == 270, '像素坐标回写')

            state:set_mouse_pixel(1920, 1080)
            local cx, cy = msg.mouse()
            local ex, ey = msg.screen_to_world(0.8, 0.6)
            near(cx, ex); near(cy, ey)
            state:set_mouse(0.4, 0.3)
            local tx, ty = msg.mouse()
            near(tx, 100); near(ty, -250)
            TEST.done = true
        ]==], '=message_projection')
        h.truthy(ok, h.errors_text(rt))
        h.truthy(rawget(_G, 'TEST').done)
    end)

    h.test('message: mouse 同步外部 japi 鼠标/地形坐标注入', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local japi = require 'jass.japi'
            local input = sim.ctx.japi.input
            local function near(a, b, eps)
                eps = eps or 1e-5
                assert(type(a) == 'number' and math.abs(a - b) <= eps, tostring(a) .. ' ~= ' .. tostring(b))
            end
            input.terrain_x, input.terrain_y = 350.0, 450.0
            local x, y = msg.mouse()
            near(x, 350); near(y, 450)
            local sx, sy = msg.world_to_screen(350, 450, 0)
            local expected_px = math.floor(sx / 0.8 * 1920 + 0.5)
            local expected_py = math.floor(sy / 0.6 * 1080 + 0.5)
            assert(japi.DzGetMouseX() == expected_px and japi.DzGetMouseY() == expected_py,
                '按地形坐标回写像素坐标')

            input.terrain_x, input.terrain_y, input.terrain_z = 1000.0, -2000.0, 16.0
            local far_x, far_y = msg.mouse()
            near(far_x, 1000.0); near(far_y, -2000.0)

            input.mouse_x, input.mouse_y = 0, 0
            local x2, y2 = msg.mouse()
            local ex, ey = msg.screen_to_world(0, 0)
            near(x2, ex); near(y2, ey)
            local tx, ty = input.terrain_x, input.terrain_y
            near(tx, x2); near(ty, y2)
            TEST.done = true
        ]==], '=message_mouse_input')
        h.truthy(ok, h.errors_text(rt))
        h.truthy(rawget(_G, 'TEST').done)
    end)

    h.test('message: unit_overhead 读取显式高度、飞行高度和缩放', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local jass = require 'jass.common'
            local ctx = sim.ctx
            local p = ctx:player(0)
            local type_id = 0x68706F74
            local unit = ctx:create_unit(p, type_id, 0, 0, 0)
            local function near(a, b, eps)
                eps = eps or 1e-6
                assert(math.abs(a - b) <= eps, tostring(a) .. ' ~= ' .. tostring(b))
            end
            near(msg.unit_overhead(unit), 64.0)
            jass.SetUnitFlyHeight(unit, 35.5)
            near(msg.unit_overhead(unit), 99.5)
            sim.message:set_unit_overhead(unit, 120)
            near(msg.unit_overhead(unit), 155.5)
            jass.SetUnitScale(unit, 2.0, 2.0, 3.0)
            assert(sim.message:set_unit_overhead(unit, nil) == true)
            near(msg.unit_overhead(unit), 227.5)

            local meta_type = 0x74657374
            sim.register_unit_type(meta_type, { overhead_height = 180 })
            local u2 = ctx:create_unit(p, meta_type, 0, 0, 0)
            near(msg.unit_overhead(u2), 180.0)
            TEST.zero = msg.unit_overhead(nil)
            TEST.non_unit = msg.unit_overhead(p)
            TEST.done = true
        ]==], '=message_overhead')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.zero, 0.0)
        h.eq(got.non_unit, 0.0)
        h.truthy(got.done)
    end)

    h.test('message: hook 处理鼠标键盘与单位选择事件，支持屏蔽和改键', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local jass = require 'jass.common'
            local japi = require 'jass.japi'
            local state = sim.message
            local input = sim.ctx.japi.input
            local ctx = sim.ctx
            local unit = ctx:create_unit(ctx:player(0), 0x68706F74, 10, 20, 0)
            jass.SelectUnit(unit, true)

            function msg.hook(e)
                if e.type == 'key_down' then
                    e.code = e.code + 1
                    e.state = 4
                    return true
                elseif e.type == 'key_up' then
                    return false
                elseif e.type == 'mouse_down' then
                    return e.code == 1 or nil
                end
                return true
            end
            local allowed, event = state:dispatch_hook { type = 'key_down', code = 65, state = 2 }
            TEST.key_allowed = allowed
            TEST.key_code = event.code
            TEST.key_state = event.state
            TEST.key_down_remapped = japi.GetKeyState(66) == true
            TEST.original_key_free = japi.GetKeyState(65) == false
            TEST.trigger_key = japi.GetTriggerKey()

            local allowed_up = state:dispatch_hook { type = 'key_up', code = 66, state = 0 }
            TEST.key_up_blocked = allowed_up == false
            TEST.key_still_down = japi.GetKeyState(66) == true

            local allowed_mouse, mouse_event = state:dispatch_hook {
                type = 'mouse_down', code = 1, x = 100, y = 50,
            }
            TEST.mouse_allowed = allowed_mouse
            local mx, my = msg.mouse()
            TEST.mouse_x, TEST.mouse_y = mx, my
            local blocked_mouse = state:dispatch_hook { type = 'mouse_down', code = 4, x = 0, y = 0 }
            TEST.mouse_blocked = blocked_mouse == false
            local mx2, my2 = msg.mouse()
            TEST.mouse_not_moved = math.abs(mx2 - mx) < 1e-6 and math.abs(my2 - my) < 1e-6

            local _, select_event = state:dispatch_hook { type = 'select_unit' }
            TEST.select_unit = select_event.unit == unit
            local _, ability_event = state:dispatch_hook {
                type = 'mouse_ability', code = 3, ability = 0x4162696C, order = 0x646D6F76,
            }
            TEST.ability = ability_event.ability == 0x4162696C
            TEST.ability_order = ability_event.order == 0x646D6F76
            TEST.event_count = #state.events

            msg.hook = function() error('hook boom') end
            local error_allowed = state:dispatch_hook { type = 'mouse_up', code = 1 }
            TEST.error_blocks = error_allowed == false
            TEST.error_captured = #sim.errors() >= 1
            msg.hook = nil
            TEST.no_hook_allows = state:dispatch_hook { type = 'mouse_up', code = 1 } == true
            TEST.done = true
        ]==], '=message_hooks')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.key_allowed)
        h.eq(got.key_code, 66, 'hook 可以改写键码')
        h.eq(got.key_state, 4, 'hook 可以改写组合键状态')
        h.truthy(got.key_down_remapped)
        h.truthy(got.original_key_free)
        h.eq(got.trigger_key, 66)
        h.truthy(got.key_up_blocked)
        h.truthy(got.key_still_down, '被屏蔽的 key_up 不应更新按键状态')
        h.truthy(got.mouse_allowed)
        h.near(got.mouse_x, 100.0, 1e-5)
        h.near(got.mouse_y, 50.0, 1e-5)
        h.truthy(got.mouse_blocked)
        h.truthy(got.mouse_not_moved, '被屏蔽的鼠标事件不应移动光标')
        h.truthy(got.select_unit)
        h.truthy(got.ability)
        h.truthy(got.ability_order)
        h.eq(got.event_count, 6, '所有事件（包括被屏蔽和失败的）都应记录到 history')
        h.truthy(got.error_blocks)
        h.truthy(got.error_captured, 'hook 异常应进入模拟器错误记录')
        h.truthy(got.no_hook_allows)
    end)

    h.test('message: 本地命令受 order_hook 控制并可读回、记录和调试', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local jass = require 'jass.common'
            local ctx = sim.ctx
            local state = sim.message
            local p = ctx:player(0)
            local unit = ctx:create_unit(p, 0x68706F74, 100, 100, 0)
            local target = ctx:create_unit(p, 0x68706F74, 300, 300, 0)
            TEST.target_unit = target
            local seen = {}
            jass.SelectUnit(unit, true)

            function msg.order_hook(info)
                seen[#seen + 1] = info
                if info[1] == 'order_immediate' and info[2] == 99 then return false end
                if info[1] == 'order_immediate' and info[2] == 88 then info[2] = 77 end
                return true
            end

            local ID_MOVE, ID_STOP, ID_ATTACK = 0x6D6F7665, 0x73746F70, 0x6161746B
            TEST.immediate = msg.order_immediate(ID_STOP, 2, 5) == true
            TEST.unit_order_stop = jass.GetUnitCurrentOrder(unit) == ID_STOP
            local sa, so, ss = msg.common_selector()
            TEST.selector = { sa, so, ss }
            TEST.hook_immediate = { seen[1][1], seen[1][2], seen[1][3], seen[1][4] }

            TEST.blocked = msg.order_immediate(99, 0, 0) == false
            TEST.still_stop = jass.GetUnitCurrentOrder(unit) == ID_STOP
            TEST.blocked_record = state.history[#state.history]
            TEST.rewrite = msg.order_immediate(88, 0, 0) == true
            TEST.rewritten_order = state.history[#state.history].order
            TEST.rewritten_current = jass.GetUnitCurrentOrder(unit) == 77

            TEST.point = msg.order_point(ID_MOVE, 1, 12.5, -3.25, 1) == true
            TEST.current_point = jass.GetUnitCurrentOrder(unit) == ID_MOVE
            TEST.hook_point = { seen[#seen][1], seen[#seen][2], seen[#seen][3],
                seen[#seen][4], seen[#seen][5], seen[#seen][6] }
            TEST.point_record = state.history[#state.history]

            TEST.target = msg.order_target(ID_ATTACK, 0, 5, 6, target, 4) == true
            TEST.current_target = jass.GetUnitCurrentOrder(unit) == ID_ATTACK
            local last = seen[#seen]
            TEST.hook_target = { last[1], last[2], last[3], last[4], last[5], last[6], last[7] }
            TEST.ground = msg.order_target(ID_MOVE, 0, 7, 8, nil, 0) == true
            TEST.ground_widget = seen[#seen][6]

            local hook_count = #seen
            jass.ClearSelection()
            TEST.no_selection = msg.order_immediate(ID_STOP, 0, 0) == false
            TEST.no_hook_without_selection = #seen == hook_count
            TEST.no_selection_record = state.history[#state.history]

            jass.SelectUnit(unit, true)
            local logs_before = #sim.logs()
            msg.order_enable_debug = true
            msg.order_point(ID_MOVE, 0, 1, 2, 0)
            local found, found_blocked = false, false
            for i = logs_before + 1, #sim.logs() do
                local text = sim.logs()[i].text
                if text:find('[jass.message] order_point', 1, true)
                    and text:find('allowed=true applied=true', 1, true) then found = true end
            end
            msg.order_hook = function() return false end
            local logs_after_allowed = #sim.logs()
            msg.order_immediate(ID_STOP, 0, 0)
            for i = logs_after_allowed + 1, #sim.logs() do
                local text = sim.logs()[i].text
                if text:find('[jass.message] order_immediate', 1, true)
                    and text:find('allowed=false applied=false', 1, true) then found_blocked = true end
            end
            TEST.debug_logged = found
            TEST.debug_blocked = found_blocked
            TEST.history_count = #state.history

            msg.order_hook = function() error('order hook boom') end
            TEST.hook_error_blocks = msg.order_immediate(1, 0, 0) == false
            TEST.hook_error_reason = state.history[#state.history].reason == 'order_hook_error'
            TEST.done = true
        ]==], '=message_orders')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.immediate)
        h.truthy(got.unit_order_stop, '允许的本地命令应传给选中单位')
        h.eq(got.selector[1], 0)
        h.eq(got.selector[2], 0x73746F70, '命令成功后 common_selector 应记录最后一次命令')
        h.eq(got.selector[3], 1)
        h.eq(got.hook_immediate[1], 'order_immediate')
        h.eq(got.hook_immediate[2], 0x73746F70)
        h.eq(got.hook_immediate[3], 2)
        h.eq(got.hook_immediate[4], 5)
        h.truthy(got.blocked, 'order_hook 返回 false 应屏蔽命令')
        h.truthy(got.still_stop, '被屏蔽的命令不应改变单位当前命令')
        h.falsy(got.blocked_record.allowed)
        h.eq(got.blocked_record.reason, 'blocked_by_order_hook')
        h.truthy(got.rewrite, 'order_hook 可以改写命令 id')
        h.eq(got.rewritten_order, 77)
        h.truthy(got.rewritten_current)
        h.truthy(got.point)
        h.truthy(got.current_point)
        h.eq(got.hook_point[1], 'order_point')
        h.eq(got.hook_point[2], 0x6D6F7665)
        h.eq(got.hook_point[3], 1)
        h.near(got.hook_point[4], 12.5)
        h.near(got.hook_point[5], -3.25)
        h.eq(got.hook_point[6], 1)
        h.eq(got.point_record.x, 12.5)
        h.eq(got.point_record.y, -3.25)
        h.eq(got.point_record.flags, 1)
        h.truthy(got.target)
        h.truthy(got.current_target)
        h.eq(got.hook_target[1], 'order_target')
        h.eq(got.hook_target[2], 0x6161746B)
        h.eq(got.hook_target[6], got.target_unit, '目标字段应为单位句柄代理')
        h.eq(got.hook_target[7], 4)
        h.truthy(got.ground)
        h.eq(got.ground_widget, 0, '地面目标命令的 widget 应为 0')
        h.truthy(got.no_selection)
        h.truthy(got.no_hook_without_selection, '没有选中单位时不应调用 order_hook')
        h.eq(got.no_selection_record.reason, 'no_selection')
        h.truthy(got.debug_logged, 'order_enable_debug 应写命令日志')
        h.truthy(got.debug_blocked, '调试日志应记录被屏蔽命令')
        h.truthy(got.history_count >= 9)
        h.truthy(got.hook_error_blocks)
        h.truthy(got.hook_error_reason)
        h.truthy(got.done)
    end)

    h.test('message: load_window_infos 读取存活 frame，支持显式窗口信息和 origin_load', function()
        local rt = h.runtime({ data_dir = 'tests/tmp/message_data' })
        local ok, err = rt:run_source([==[
            TEST = {}
            local msg = require 'jass.message'
            local japi = require 'jass.japi'
            local state = sim.message
            local gameui = japi.GetGameUI()
            japi.FrameSetText(gameui, 'GameUI')
            local frame = japi.CreateFrame('FRAME', gameui, 0)
            japi.FrameSetText(frame, '背包')
            local button = japi.CreateFrame('COMMANDBUTTON', gameui, 0)
            japi.FrameSetText(button, '攻击')
            local infos = msg.load_window_infos()
            TEST.count = #infos
            local found = {}
            for i = 1, #infos do
                found[infos[i].title] = infos[i].class
                assert(type(infos[i].title) == 'string')
            end
            TEST.roundtrip = found
            infos[1].title = 'changed by caller'
            local again = msg.load_window_infos()
            TEST.fresh_copy = again[1].title ~= 'changed by caller'

            state:set_window_infos({ { title = '窗口A', class = 'Frame' }, '窗口B' })
            infos = msg.load_window_infos()
            TEST.explicit_count = #infos
            TEST.explicit_title = infos[1].title
            TEST.explicit_class = infos[1].class
            TEST.explicit_string = infos[2].title
            state:set_window_infos(nil)
            TEST.restored = #msg.load_window_infos() == TEST.count

            local storm = require 'jass.storm'
            storm.save('message_fixture.txt', 'hello-message')
            TEST.loaded = msg.origin_load('message_fixture.txt')
            TEST.missing = msg.origin_load('not_exists_message.txt') == nil
            TEST.done = true
        ]==], '=message_windows')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.count >= 3)
        h.eq(got.roundtrip.GameUI, 'FRAME')
        h.eq(got.roundtrip['背包'], 'FRAME')
        h.eq(got.roundtrip['攻击'], 'COMMANDBUTTON')
        h.truthy(got.fresh_copy, 'load_window_infos 应返回副本')
        h.eq(got.explicit_count, 2)
        h.eq(got.explicit_title, '窗口A')
        h.eq(got.explicit_class, 'Frame')
        h.eq(got.explicit_string, '窗口B')
        h.truthy(got.restored)
        h.eq(got.loaded, 'hello-message')
        h.truthy(got.missing)
        os.remove('tests/tmp/message_data/message_fixture.txt')
        os.remove('tests/tmp/message_data')
    end)
end

return define
