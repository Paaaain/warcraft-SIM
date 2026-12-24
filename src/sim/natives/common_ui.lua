-- sim/natives/common_ui.lua — UI / 表现类 native
--
-- 覆盖 jass.common 里的“界面与表现”族：对话框、任务、排行榜、多面板、飘字、
-- 特效、贴图、音效/音乐、天气、闪电、雾、计时器窗口、文本输出、电影滤镜。
--
-- 模拟程度（每一族的具体差异写在对应小节的注释里）：
--   * 只维护句柄状态，不做渲染/音频输出；所有可销毁对象都能用 Destroy* 释放。
--   * 对话框没有真实鼠标输入：一次点击通过
--       ctx:fire_event('dialogevent', 对话框句柄id,
--                      { button = 按钮, dialog = 对话框, player = 玩家 })
--     模拟。TriggerRegisterDialogEvent / TriggerRegisterDialogButtonEvent 都按对话框
--     句柄 id 登记，因此一次派发会同时命中这两类触发器（真实魔兽也是同一次点击同时触发）。
--   * 文字标签按 lifespan 在虚拟时间到达时自动销毁（近似真实逻辑）；永久标签需手动销毁。
--   * 声音不真正播放。KillSoundWhenDone 用“估算时长”在虚拟时间到达后销毁句柄；
--     StopSound(snd, true, false) 立即销毁句柄。真实魔兽没有 DestroySound，
--     释放 sound 句柄只能靠这两个接口，因此本地照此实现。
--   * DisplayText* / DisplayTextToForce 用 ctx:message 记录；player 允许为 nil（本地宽容）。
local H = require 'sim.check'

local R = {}

-- 音效时长未知时 KillSoundWhenDone 的估算秒数（仅本地机使用）
local SOUND_KILL_ESTIMATE = 1.0
-- 文字标签默认生命周期：真实魔兽默认 100 秒（见 jassdoc SetTextTagLifespan）
local TEXT_TAG_DEFAULT_LIFESPAN = 100.0

-----------------------------------------------------------------------------
-- 通用小工具
-----------------------------------------------------------------------------
local function color_state(red, green, blue, alpha, where)
    return {
        r = H.integer(red, where, 255),
        g = H.integer(green, where, 255),
        b = H.integer(blue, where, 255),
        a = H.integer(alpha, where, 255),
    }
end

-- Timer-dialog state lives in the VM; field/timer/color access remains a
-- transparent proxy so tests and common_ui/code_ext/bj direct field reads work.
local function make_timerdialog_state(ctx, handle_id, timer)
    local vm = ctx.handle.vm
    local timer_id = timer and ctx.handle:id_of(timer) or 0
    vm:td_init(handle_id, timer_id, '剩余时间')
    local function get_color(which)
        local r, g, b, a = vm:td_get_color(handle_id, which)
        return { r = r, g = g, b = b, a = a }
    end
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'timer' then
                local id = vm:td_get_timer(handle_id)
                if id == 0 then return nil end
                local rec = ctx.handle:rec_of(id)
                return rec and ctx.handle:wrap(rec) or nil
            elseif key == 'title' then
                return vm:td_get_title(handle_id)
            elseif key == 'title_color' then
                return get_color(0)
            elseif key == 'time_color' then
                return get_color(1)
            elseif key == 'speed' then
                return vm:td_get_number(handle_id, 0)
            elseif key == 'real_time_remaining' then
                return vm:td_get_number(handle_id, 1)
            elseif key == 'decoupled' then
                return vm:td_get_bool(handle_id, 0)
            elseif key == 'shown' then
                return vm:td_get_bool(handle_id, 1)
            end
            return rawget(t, key)
        end,
        __newindex = function(t, key, value)
            if key == 'timer' then
                vm:td_set_timer(handle_id, value and ctx.handle:id_of(value) or 0)
            elseif key == 'title' then
                vm:td_set_title(handle_id, value)
            elseif key == 'title_color' or key == 'time_color' then
                local which = key == 'title_color' and 0 or 1
                vm:td_set_color(handle_id, which,
                    value.r or 255, value.g or 255, value.b or 255, value.a or 255)
            elseif key == 'speed' then
                vm:td_set_number(handle_id, 0, value)
            elseif key == 'real_time_remaining' then
                vm:td_set_number(handle_id, 1, value)
            elseif key == 'decoupled' then
                vm:td_set_bool(handle_id, 0, value and true or false)
            elseif key == 'shown' then
                vm:td_set_bool(handle_id, 1, value and true or false)
            else
                rawset(t, key, value)
            end
        end,
    })
end

-- Quest/questitem scalar fields live in the VM's generic object-field store.
-- Quest items stay an ordered handle list (shared VM group-list storage with
-- a proxy view), so DestroyQuest/QuestCreateItem and direct field reads keep
-- working while bridge closures share the same state.
local function make_quest_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local items_proxy = setmetatable({}, {
        __len = function()
            return vm:group_list_len(handle_id)
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            local item_id = vm:group_list_get(handle_id, index)
            if item_id == nil then return nil end
            local rec = ctx.handle:rec_of(item_id)
            return rec and ctx.handle:wrap(rec) or nil
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:group_list_remove(handle_id, index)
                return
            end
            local item_id = ctx.handle:id_of(value)
            if item_id and item_id ~= 0 then
                vm:group_list_set(handle_id, index, item_id)
            end
        end,
    })
    local state = setmetatable({}, {
        __index = function(t, key)
            if key == 'items' then return items_proxy end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'items' then
                vm:group_clear(handle_id)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
    state.title = ''
    state.description = ''
    state.icon = ''
    state.required = false
    state.completed = false
    state.failed = false
    state.discovered = false
    state.enabled = true
    return state
end

local function make_questitem_state(ctx, handle_id, quest)
    local vm = ctx.handle.vm
    local state = setmetatable({}, {
        __index = function(t, key)
            if key == 'quest' then
                local id = vm:obj_get_field(handle_id, 'quest')
                if id == nil or id == 0 then return nil end
                local rec = ctx.handle:rec_of(id)
                return rec and ctx.handle:wrap(rec) or nil
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'quest' then
                vm:obj_set_field(handle_id, 'quest',
                    value and ctx.handle:id_of(value) or 0)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
    state.quest = quest
    state.description = ''
    state.completed = false
    return state
end

-- Dialog/button state: message and per-player shown flags live in the generic
-- object-field store, buttons are an ordered handle list (VM list storage).
local function make_dialog_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local buttons_proxy = setmetatable({}, {
        __len = function()
            return vm:group_list_len(handle_id)
        end,
        __index = function(_, index)
            if type(index) ~= 'number' then return nil end
            local button_id = vm:group_list_get(handle_id, index)
            if button_id == nil then return nil end
            local rec = ctx.handle:rec_of(button_id)
            return rec and ctx.handle:wrap(rec) or nil
        end,
        __newindex = function(_, index, value)
            if type(index) ~= 'number' then return end
            if value == nil then
                vm:group_list_remove(handle_id, index)
                return
            end
            local button_id = ctx.handle:id_of(value)
            if button_id and button_id ~= 0 then
                vm:group_list_set(handle_id, index, button_id)
            end
        end,
    })
    local shown_proxy = setmetatable({}, {
        __index = function(_, index)
            return vm:obj_get_field(handle_id, 'shown:' .. tostring(index)) == true
        end,
        __newindex = function(_, index, value)
            vm:obj_set_field(handle_id, 'shown:' .. tostring(index), value and true or false)
        end,
    })
    local state = setmetatable({}, {
        __index = function(t, key)
            if key == 'buttons' then return buttons_proxy end
            if key == 'shown' then return shown_proxy end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'buttons' then
                vm:group_clear(handle_id)
                return
            end
            if key == 'shown' then
                vm:obj_clear_prefix(handle_id, 'shown:')
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
    state.message = ''
    return state
end

local function make_button_state(ctx, handle_id)
    local vm = ctx.handle.vm
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'dialog' then
                local id = vm:obj_get_field(handle_id, 'dialog')
                if id == nil or id == 0 then return nil end
                local rec = ctx.handle:rec_of(id)
                return rec and ctx.handle:wrap(rec) or nil
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'dialog' then
                vm:obj_set_field(handle_id, 'dialog',
                    value and ctx.handle:id_of(value) or 0)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
end

-- Image scalar fields live in the generic object-field store; color is stored
-- as four integer fields and exposed as a {r,g,b,a} snapshot table.
local function make_image_state(ctx, handle_id)
    local vm = ctx.handle.vm
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'color' then
                return {
                    r = vm:obj_get_field(handle_id, 'color:r') or 255,
                    g = vm:obj_get_field(handle_id, 'color:g') or 255,
                    b = vm:obj_get_field(handle_id, 'color:b') or 255,
                    a = vm:obj_get_field(handle_id, 'color:a') or 255,
                }
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'color' then
                vm:obj_set_field(handle_id, 'color:r', value.r or 255)
                vm:obj_set_field(handle_id, 'color:g', value.g or 255)
                vm:obj_set_field(handle_id, 'color:b', value.b or 255)
                vm:obj_set_field(handle_id, 'color:a', value.a or 255)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
end

local function make_color_fields_state(ctx, handle_id, default_color)
    local vm = ctx.handle.vm
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'color' then
                return {
                    r = vm:obj_get_field(handle_id, 'color:r') or default_color,
                    g = vm:obj_get_field(handle_id, 'color:g') or default_color,
                    b = vm:obj_get_field(handle_id, 'color:b') or default_color,
                    a = vm:obj_get_field(handle_id, 'color:a') or default_color,
                }
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'color' then
                vm:obj_set_field(handle_id, 'color:r', value.r or default_color)
                vm:obj_set_field(handle_id, 'color:g', value.g or default_color)
                vm:obj_set_field(handle_id, 'color:b', value.b or default_color)
                vm:obj_set_field(handle_id, 'color:a', value.a or default_color)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
end

-- Leaderboard state is typed in the VM; the SIM state is a read-only snapshot
-- view (tests read size/items/style/colors directly, all writes go through the
-- rewritten common_ui wrappers and VM bridge closures).
local function make_leaderboard_state(ctx, handle_id)
    local vm = ctx.handle.vm
    return setmetatable({}, {
        __index = function(t, key)
            local snapshot = vm:lb_snapshot(handle_id)
            return snapshot[key]
        end,
        __newindex = function(t, key, value)
            rawset(t, key, value)
        end,
    })
end

-- TextTag fields live in the generic object-field store; scheduling fields
-- (age_base/age_time/lifespan/suspended/permanent/expire_seq) are also VM
-- fields read/written by the Lua scheduler through this proxy, so JASS/Lua
-- property writes stay shared while expiry logic continues to run in Lua.
local function make_texttag_state(ctx, handle_id)
    local vm = ctx.handle.vm
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'color' then
                return {
                    r = vm:obj_get_field(handle_id, 'color:r') or 255,
                    g = vm:obj_get_field(handle_id, 'color:g') or 255,
                    b = vm:obj_get_field(handle_id, 'color:b') or 255,
                    a = vm:obj_get_field(handle_id, 'color:a') or 255,
                }
            end
            if key == 'unit' then
                local id = vm:obj_get_field(handle_id, 'unit')
                if id == nil or id == 0 then return nil end
                local rec = ctx.handle:rec_of(id)
                return rec and ctx.handle:wrap(rec) or nil
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'color' then
                vm:obj_set_field(handle_id, 'color:r', value.r or 255)
                vm:obj_set_field(handle_id, 'color:g', value.g or 255)
                vm:obj_set_field(handle_id, 'color:b', value.b or 255)
                vm:obj_set_field(handle_id, 'color:a', value.a or 255)
                return
            end
            if key == 'unit' then
                vm:obj_set_field(handle_id, 'unit',
                    value and ctx.handle:id_of(value) or nil)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
end

local MUSIC_STATE_ID = 0xFFFF0001
local CINE_FILTER_STATE_ID = 0xFFFF0002

local function make_music_state_proxy(ctx)
    local vm = ctx.handle.vm
    local id = MUSIC_STATE_ID
    local state = setmetatable({}, {
        __index = function(t, key)
            if key == 'map_music' then
                if vm:obj_get_field(id, 'map_music:exists') ~= true then return nil end
                return {
                    name = vm:obj_get_field(id, 'map_music:name') or '',
                    random = vm:obj_get_field(id, 'map_music:random') or false,
                    index = vm:obj_get_field(id, 'map_music:index') or 0,
                }
            end
            return vm:obj_get_field(id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'map_music' then
                if value == nil then
                    vm:obj_clear_prefix(id, 'map_music:')
                    return
                end
                vm:obj_set_field(id, 'map_music:exists', true)
                vm:obj_set_field(id, 'map_music:name', value.name or '')
                vm:obj_set_field(id, 'map_music:random', value.random and true or false)
                vm:obj_set_field(id, 'map_music:index', value.index or 0)
                return
            end
            vm:obj_set_field(id, key, value)
        end,
    })
    state.name = ''
    state.playing = false
    state.thematic = false
    state.from_ms = 0
    state.position_ms = 0
    state.volume = 127
    return state
end

local function make_cine_filter_state_proxy(ctx)
    local vm = ctx.handle.vm
    local id = CINE_FILTER_STATE_ID
    local function color_of(prefix)
        return {
            r = vm:obj_get_field(id, prefix .. ':r') or 0,
            g = vm:obj_get_field(id, prefix .. ':g') or 0,
            b = vm:obj_get_field(id, prefix .. ':b') or 0,
            a = vm:obj_get_field(id, prefix .. ':a') or 0,
        }
    end
    local function uv_of(prefix)
        return {
            vm:obj_get_field(id, prefix .. '1') or 0.0,
            vm:obj_get_field(id, prefix .. '2') or 0.0,
            vm:obj_get_field(id, prefix .. '3') or 0.0,
            vm:obj_get_field(id, prefix .. '4') or 0.0,
        }
    end
    local state = setmetatable({}, {
        __index = function(t, key)
            if key == 'start_color' then return color_of('start_color') end
            if key == 'end_color' then return color_of('end_color') end
            if key == 'start_uv' then return uv_of('uv_start:') end
            if key == 'end_uv' then return uv_of('uv_end:') end
            return vm:obj_get_field(id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'start_color' or key == 'end_color' then
                vm:obj_set_field(id, key .. ':r', value.r or 0)
                vm:obj_set_field(id, key .. ':g', value.g or 0)
                vm:obj_set_field(id, key .. ':b', value.b or 0)
                vm:obj_set_field(id, key .. ':a', value.a or 0)
                return
            end
            if key == 'start_uv' or key == 'end_uv' then
                local prefix = key == 'start_uv' and 'uv_start:' or 'uv_end:'
                for i = 1, 4 do
                    vm:obj_set_field(id, prefix .. i, value[i] or 0.0)
                end
                return
            end
            vm:obj_set_field(id, key, value)
        end,
    })
    state.shown = false
    state.texture = ''
    state.blend_mode = 0
    state.duration = 0.0
    state.start_color = color_state(0, 0, 0, 0, 'SetCineFilterStartColor')
    state.end_color = color_state(0, 0, 0, 0, 'SetCineFilterEndColor')
    state.start_uv = { 0.0, 0.0, 1.0, 1.0 }
    state.end_uv = { 0.0, 0.0, 1.0, 1.0 }
    state.tex_flags = 0
    return state
end

-- Sound state lives in the generic object-field store. Scheduling fields
-- (playing/started_at/position_ms/duration_ms/kill_seq) are read/written by
-- the Lua scheduler through this proxy; simple property setters are bridged.
local function make_sound_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local function vector_get(prefix)
        return {
            vm:obj_get_field(handle_id, prefix .. '1') or 0.0,
            vm:obj_get_field(handle_id, prefix .. '2') or 0.0,
            vm:obj_get_field(handle_id, prefix .. '3') or 0.0,
        }
    end
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'cone_orientation' then return vector_get('cone_orientation:') end
            if key == 'velocity' then return vector_get('velocity:') end
            if key == 'unit' then
                local id = vm:obj_get_field(handle_id, 'unit')
                if id == nil or id == 0 then return nil end
                local rec = ctx.handle:rec_of(id)
                return rec and ctx.handle:wrap(rec) or nil
            end
            return vm:obj_get_field(handle_id, key)
        end,
        __newindex = function(t, key, value)
            if key == 'cone_orientation' or key == 'velocity' then
                local prefix = key == 'cone_orientation' and 'cone_orientation:'
                    or 'velocity:'
                for i = 1, 3 do
                    vm:obj_set_field(handle_id, prefix .. i, value[i] or 0.0)
                end
                return
            end
            if key == 'unit' then
                vm:obj_set_field(handle_id, 'unit',
                    value and ctx.handle:id_of(value) or nil)
                return
            end
            vm:obj_set_field(handle_id, key, value)
        end,
    })
end

local MULTIBOARD_SUPPRESS_ID = 0xFFFF0003

-- Multiboard meta + cells live in typed VM state. The SIM state exposes live
-- items/row/cell proxies so existing wrappers and tests can read/write cells
-- exactly like the old Lua table while all writes land in VM state.
local function make_multiboard_state(ctx, handle_id)
    local vm = ctx.handle.vm
    local item_handles = {}
    local row_proxies = {}
    local cell_proxies = {}
    local function cell_proxy(row, col)
        local cache_key = tostring(row) .. ':' .. tostring(col)
        local existing = cell_proxies[cache_key]
        if existing then return existing end
        local proxy = setmetatable({}, {
            __index = function(t, key)
                local cell = vm:mb_get_cell(handle_id, row, col)
                return cell[key]
            end,
            __newindex = function(t, key, value)
                if key == 'value' then
                    vm:mb_op('set_cell_value', handle_id, row, col, value)
                elseif key == 'icon' then
                    vm:mb_op('set_cell_icon', handle_id, row, col, value)
                elseif key == 'width' then
                    vm:mb_op('set_cell_width', handle_id, row, col, value)
                elseif key == 'show_value' or key == 'show_icon' then
                    local cell = vm:mb_get_cell(handle_id, row, col)
                    local show_value = cell.show_value
                    local show_icon = cell.show_icon
                    if key == 'show_value' then
                        show_value = value
                    else
                        show_icon = value
                    end
                    vm:mb_op('set_cell_style', handle_id, row, col,
                        show_value and true or false, show_icon and true or false)
                elseif key == 'value_color' then
                    vm:mb_op('set_cell_value_color', handle_id, row, col,
                        value.r or 255, value.g or 255, value.b or 255, value.a or 255)
                else
                    rawset(t, key, value)
                end
            end,
        })
        cell_proxies[cache_key] = proxy
        return proxy
    end
    local function row_proxy(row)
        local existing = row_proxies[row]
        if existing then return existing end
        local proxy = setmetatable({}, {
            __index = function(_, col) return cell_proxy(row, col) end,
        })
        row_proxies[row] = proxy
        return proxy
    end
    local items_proxy = setmetatable({}, {
        __index = function(_, row) return row_proxy(row) end,
        __len = function() return vm:mb_snapshot(handle_id).rows end,
    })
    return setmetatable({}, {
        __index = function(t, key)
            if key == 'items' then return items_proxy end
            if key == 'item_handles' then return item_handles end
            return vm:mb_snapshot(handle_id)[key]
        end,
        __newindex = function(t, key, value)
            if key == 'title' then
                vm:mb_op('set_title', handle_id, value)
            elseif key == 'title_color' then
                vm:mb_op('set_title_color', handle_id,
                    value.r or 255, value.g or 255, value.b or 255, value.a or 255)
            elseif key == 'shown' then
                vm:mb_op('display', handle_id, value and true or false)
            elseif key == 'minimized' then
                vm:mb_op('minimize', handle_id, value and true or false)
            elseif key == 'rows' then
                vm:mb_op('set_rows', handle_id, value)
            elseif key == 'cols' then
                vm:mb_op('set_cols', handle_id, value)
            elseif key == 'items' then
                vm:mb_op('clear_cells', handle_id)
            elseif key == 'item_handles' then
                item_handles = value
            else
                rawset(t, key, value)
            end
        end,
    })
end

--- 销毁“由父对象拥有”的子句柄；已销毁/为 nil 时安全跳过
local function destroy_child(ctx, child)
    if child == nil then return end
    if ctx.handle:is_valid(child) then
        ctx.handle:destroy(child, '父对象销毁')
    end
end

local function player_state_of(ctx, player, where)
    local proxy = H.handle(ctx, player, 'player', where)
    local state = ctx:player_state(proxy)
    if not state then error(where .. ': 无效玩家', 3) end
    return state, proxy
end

--- 取 widget（unit/item/destructable）的世界坐标，用于特效/飘字挂接
local function widget_position(ctx, widget)
    local rec = ctx.handle:rec_of(widget)
    if rec and rec.state and rec.state.x then
        return rec.state.x, rec.state.y, rec.state.z or 0.0
    end
    return 0.0, 0.0, 0.0
end

local function remove_from_list(list, value)
    for i = #list, 1, -1 do
        if list[i] == value then table.remove(list, i) end
    end
end

--- 读取玩家组的成员索引（0..15）。
--- 兼容 common_game.lua 的 { list = {索引...}, set = {[索引]=true} }
--- 以及其它实现可能采用的 { players = ... } / 直接以玩家为元素的写法。
local function force_player_indices(ctx, force)
    local rec = ctx.handle:rec_of(force)
    if not rec or rec.destroyed then return nil end
    local st = rec.state
    if type(st) ~= 'table' then return {} end

    local seen, list = {}, {}
    local function add(pid)
        pid = tonumber(pid)
        if not pid then return end
        pid = math.tointeger(pid) or math.floor(pid)
        if pid >= 0 and pid <= 15 and not seen[pid] then
            seen[pid] = true
            list[#list + 1] = pid
        end
    end
    local function add_entry(value)
        if type(value) == 'table' then
            local r = ctx.handle:rec_of(value)
            if r and r.type == 'player' and r.state then
                add(r.state.index)
            end
        else
            add(value)
        end
    end

    if type(st.list) == 'table' then
        for _, value in ipairs(st.list) do add_entry(value) end
    end
    if type(st.players) == 'table' then
        for key, value in pairs(st.players) do
            if value == true then
                add(key)
            else
                add_entry(value)
            end
        end
    end
    if type(st.set) == 'table' then
        for key, value in pairs(st.set) do
            if value and type(value) ~= 'table' then add(key) end
        end
    end
    -- 也容忍“force 状态本身就是玩家数组/集合”的简单实现
    for key, value in pairs(st) do
        if key ~= 'list' and key ~= 'set' and key ~= 'players' then
            if value == true and type(key) == 'number' then
                add(key)
            end
        end
    end

    table.sort(list)
    return list
end

-----------------------------------------------------------------------------
function R.install(ctx, api)
    local common = {}

    -------------------------------------------------------------------
    -- 对话框（dialog / button）
    --
    -- 真实魔兽：对话框对象里存标题（message）与按钮列表；DialogDisplay 对单个玩家
    -- 打开/关闭；点击按钮触发 dialogevent。本机只保存状态：
    --   dialog = { message, buttons, shown = { [玩家索引] = true } }
    --   button = { dialog, text, hotkey, quit, score_screen }
    -- 真实 DialogClear 会连标题一起清空（jassdoc），这里照做。
    -------------------------------------------------------------------
    local function new_dialog()
        return { message = '', buttons = {}, shown = {} }
    end

    common.DialogCreate = function()
        local dialog = ctx.handle:create('dialog', {})
        local rec = ctx.handle:rec_of(dialog)
        rec.state = make_dialog_state(ctx, rec.id)
        return dialog
    end
    common.DialogDestroy = function(_, dialog)
        local st = H.state(ctx, dialog, 'dialog', 'DialogDestroy')
        for _, button in ipairs(st.buttons) do destroy_child(ctx, button) end
        st.buttons = {}
        st.shown = {}
        ctx.handle:destroy(dialog, 'DialogDestroy')
    end
    local function add_dialog_button(dialog, button_text, hotkey, quit, do_score_screen, where)
        local st = H.state(ctx, dialog, 'dialog', where)
        local button = ctx.handle:create('button', {})
        local rec = ctx.handle:rec_of(button)
        local button_state = make_button_state(ctx, rec.id)
        rec.state = button_state
        button_state.dialog = dialog
        button_state.text = H.string(button_text, where)
        button_state.hotkey = H.integer(hotkey, where, 0)
        button_state.quit = quit
        button_state.score_screen = do_score_screen
        st.buttons[#st.buttons + 1] = button
        return button
    end
    common.DialogAddButton = function(_, dialog, button_text, hotkey)
        return add_dialog_button(dialog, button_text, hotkey, false, false, 'DialogAddButton')
    end
    common.DialogAddQuitButton = function(_, dialog, do_score_screen, button_text, hotkey)
        return add_dialog_button(dialog, button_text, hotkey, true,
            H.boolean(do_score_screen, 'DialogAddQuitButton'), 'DialogAddQuitButton')
    end
    common.DialogSetMessage = function(_, dialog, message_text)
        local st = H.state(ctx, dialog, 'dialog', 'DialogSetMessage')
        st.message = H.string(message_text, 'DialogSetMessage')
    end
    common.DialogDisplay = function(_, player, dialog, flag)
        local pst = player_state_of(ctx, player, 'DialogDisplay')
        local st = H.state(ctx, dialog, 'dialog', 'DialogDisplay')
        if H.boolean(flag, 'DialogDisplay') then
            st.shown[pst.index] = true
        else
            st.shown[pst.index] = nil
        end
    end
    common.DialogClear = function(_, dialog)
        local st = H.state(ctx, dialog, 'dialog', 'DialogClear')
        for _, button in ipairs(st.buttons) do destroy_child(ctx, button) end
        st.buttons = {}
        st.message = ''
    end

    -------------------------------------------------------------------
    -- 对话框事件登记
    -- 本地约定：dialogevent 的 event_id 用“对话框句柄 id”。模拟点击示例：
    --   local dlg = DialogCreate()
    --   local btn = DialogAddButton(dlg, "确定", 0)
    --   sim.fire_event('dialogevent', jass.GetHandleId(dlg),
    --                  { button = btn, dialog = dlg, player = jass.Player(0) })
    -------------------------------------------------------------------
    common.TriggerRegisterDialogEvent = function(_, trig, dialog)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterDialogEvent')
        H.state(ctx, dialog, 'dialog', 'TriggerRegisterDialogEvent')
        return ctx:register_event(trig, 'dialogevent', ctx.handle:id_of(dialog), { dialog = dialog })
    end
    common.TriggerRegisterDialogButtonEvent = function(_, trig, button)
        H.state(ctx, trig, 'trigger', 'TriggerRegisterDialogButtonEvent')
        local bst = H.state(ctx, button, 'button', 'TriggerRegisterDialogButtonEvent')
        local dialog = bst.dialog
        if not ctx.handle:is_valid(dialog) then
            error('TriggerRegisterDialogButtonEvent: 按钮所属的对话框已被销毁', 2)
        end
        -- 与 TriggerRegisterDialogEvent 登记在同一个 key（对话框 id）上：
        -- 本机一次点击派发会同时命中两类登记（真实魔兽行为），无法再按单个按钮过滤。
        local registration = ctx:register_event(trig, 'dialogevent', ctx.handle:id_of(dialog),
            { dialog = dialog })
        registration.button = button
        return registration
    end

    -------------------------------------------------------------------
    -- 任务（quest / questitem）
    -- 真实魔兽：任务条目由 CreateQuest 创建、QuestCreateItem 生成子条目，
    -- 没有单独销毁 questitem 的 native —— DestroyQuest 会连同子条目一起释放。
    -------------------------------------------------------------------
    local function new_quest()
        return {
            title = '',
            description = '',
            icon = '',
            required = false,
            completed = false,
            failed = false,
            discovered = false,
            enabled = true, -- 真实魔兽任务默认启用
            items = {},
        }
    end

    common.CreateQuest = function()
        local quest = ctx.handle:create('quest', {})
        local rec = ctx.handle:rec_of(quest)
        rec.state = make_quest_state(ctx, rec.id)
        return quest
    end
    common.DestroyQuest = function(_, quest)
        local st = H.state(ctx, quest, 'quest', 'DestroyQuest')
        for _, item in ipairs(st.items) do destroy_child(ctx, item) end
        st.items = {}
        ctx.handle:destroy(quest, 'DestroyQuest')
    end
    common.QuestSetTitle = function(_, quest, title)
        H.state(ctx, quest, 'quest', 'QuestSetTitle').title = H.string(title, 'QuestSetTitle')
    end
    common.QuestSetDescription = function(_, quest, description)
        H.state(ctx, quest, 'quest', 'QuestSetDescription').description =
            H.string(description, 'QuestSetDescription')
    end
    common.QuestSetIconPath = function(_, quest, icon_path)
        H.state(ctx, quest, 'quest', 'QuestSetIconPath').icon = H.string(icon_path, 'QuestSetIconPath')
    end
    common.QuestSetRequired = function(_, quest, required)
        H.state(ctx, quest, 'quest', 'QuestSetRequired').required = H.boolean(required, 'QuestSetRequired')
    end
    common.QuestSetCompleted = function(_, quest, completed)
        H.state(ctx, quest, 'quest', 'QuestSetCompleted').completed = H.boolean(completed, 'QuestSetCompleted')
    end
    common.QuestSetFailed = function(_, quest, failed)
        H.state(ctx, quest, 'quest', 'QuestSetFailed').failed = H.boolean(failed, 'QuestSetFailed')
    end
    common.QuestSetDiscovered = function(_, quest, discovered)
        H.state(ctx, quest, 'quest', 'QuestSetDiscovered').discovered =
            H.boolean(discovered, 'QuestSetDiscovered')
    end
    common.QuestSetEnabled = function(_, quest, enabled)
        H.state(ctx, quest, 'quest', 'QuestSetEnabled').enabled = H.boolean(enabled, 'QuestSetEnabled')
    end
    common.IsQuestCompleted = function(_, quest)
        return H.state(ctx, quest, 'quest', 'IsQuestCompleted').completed
    end
    common.IsQuestFailed = function(_, quest)
        return H.state(ctx, quest, 'quest', 'IsQuestFailed').failed
    end
    common.IsQuestDiscovered = function(_, quest)
        return H.state(ctx, quest, 'quest', 'IsQuestDiscovered').discovered
    end
    common.IsQuestEnabled = function(_, quest)
        return H.state(ctx, quest, 'quest', 'IsQuestEnabled').enabled
    end
    common.IsQuestRequired = function(_, quest)
        return H.state(ctx, quest, 'quest', 'IsQuestRequired').required
    end
    common.QuestCreateItem = function(_, quest)
        local st = H.state(ctx, quest, 'quest', 'QuestCreateItem')
        local item = ctx.handle:create('questitem', {})
        local rec = ctx.handle:rec_of(item)
        rec.state = make_questitem_state(ctx, rec.id, quest)
        st.items[#st.items + 1] = item
        return item
    end
    common.QuestItemSetCompleted = function(_, quest_item, completed)
        H.state(ctx, quest_item, 'questitem', 'QuestItemSetCompleted').completed =
            H.boolean(completed, 'QuestItemSetCompleted')
    end
    common.QuestItemSetDescription = function(_, quest_item, description)
        H.state(ctx, quest_item, 'questitem', 'QuestItemSetDescription').description =
            H.string(description, 'QuestItemSetDescription')
    end
    common.IsQuestItemCompleted = function(_, quest_item)
        return H.state(ctx, quest_item, 'questitem', 'IsQuestItemCompleted').completed
    end
    -- 任务面板的“闪一下 / 强制刷新”在本地不渲染界面，只记录状态与日志
    common.FlashQuestDialogButton = function()
        ctx.game.quest_flash_at = ctx.sched.now
        ctx:message('ui', nil, '任务面板按钮闪烁（本地虚拟机不渲染界面）')
    end
    common.ForceQuestDialogUpdate = function()
        ctx.game.quest_force_update_at = ctx.sched.now
        ctx:log('info', '[ui] ForceQuestDialogUpdate：强制刷新任务面板（本地无界面）')
    end

    -------------------------------------------------------------------
    -- 排行榜（leaderboard）
    -- 真实魔兽：条目下标从 0 开始（LeaderboardGetPlayerIndex 返回 0 基下标，
    -- 不在榜上返回 -1）；同一玩家重复 AddItem 在 Blizzard.j 里会先移除旧条目，这里照做。
    -- 排序只影响条目顺序，不改变条目内容；排序使用稳定比较（原顺序作次关键字）。
    -------------------------------------------------------------------
    local function new_leaderboard()
        return {
            label = '',
            items = {},
            shown = false,
            size = 0,
            style = { label = true, names = true, values = true, icons = true },
            label_color = color_state(255, 255, 255, 255, 'CreateLeaderboard'),
            value_color = color_state(255, 255, 255, 255, 'CreateLeaderboard'),
        }
    end

    local function leaderboard_item(st, index, where)
        index = H.integer(index, where)
        -- 0 基下标，越界时按真实魔兽的“无效操作”忽略
        return st.items[index + 1]
    end

    local function leaderboard_sort(st, ascending, key_fn, where)
        local asc = H.boolean(ascending, where, true)
        for i, item in ipairs(st.items) do item._order = i end
        table.sort(st.items, function(a, b)
            local ka, kb = key_fn(a), key_fn(b)
            if ka ~= kb then
                if asc then return ka < kb else return ka > kb end
            end
            return a._order < b._order
        end)
        for _, item in ipairs(st.items) do item._order = nil end
    end

    common.CreateLeaderboard = function()
        return ctx.handle:create('leaderboard', new_leaderboard())
    end
    common.DestroyLeaderboard = function(_, lb)
        local st = H.state(ctx, lb, 'leaderboard', 'DestroyLeaderboard')
        st.items = {}
        ctx.handle:destroy(lb, 'DestroyLeaderboard')
    end
    common.LeaderboardAddItem = function(_, lb, label, value, player)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardAddItem')
        local player_proxy = H.opt_handle(ctx, player, 'player', 'LeaderboardAddItem')
        local label_text = H.string(label, 'LeaderboardAddItem')
        local val = H.integer(value, 'LeaderboardAddItem')
        local pid
        if player_proxy then
            pid = player_state_of(ctx, player_proxy, 'LeaderboardAddItem').index
        end
        if pid then
            -- 与 Blizzard.j 的 LeaderboardAddItemBJ 一致：同玩家先移除旧条目再加
            for i = #st.items, 1, -1 do
                if st.items[i].player_id == pid then table.remove(st.items, i) end
            end
        end
        st.items[#st.items + 1] = {
            label = label_text,
            value = val,
            player = player_proxy,
            player_id = pid,
            label_color = color_state(255, 255, 255, 255, 'LeaderboardAddItem'),
            value_color = color_state(255, 255, 255, 255, 'LeaderboardAddItem'),
            style = { label = true, value = true, icon = true },
        }
    end
    common.LeaderboardRemoveItem = function(_, lb, index)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardRemoveItem')
        index = H.integer(index, 'LeaderboardRemoveItem')
        if st.items[index + 1] then table.remove(st.items, index + 1) end
    end
    common.LeaderboardRemovePlayerItem = function(_, lb, player)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardRemovePlayerItem')
        local pid = player_state_of(ctx, player, 'LeaderboardRemovePlayerItem').index
        for i = #st.items, 1, -1 do
            if st.items[i].player_id == pid then table.remove(st.items, i) end
        end
    end
    common.LeaderboardClear = function(_, lb)
        H.state(ctx, lb, 'leaderboard', 'LeaderboardClear').items = {}
    end
    common.LeaderboardSortItemsByLabel = function(_, lb, ascending)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSortItemsByLabel')
        leaderboard_sort(st, ascending, function(item) return item.label:lower() end,
            'LeaderboardSortItemsByLabel')
    end
    common.LeaderboardSortItemsByPlayer = function(_, lb, ascending)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSortItemsByPlayer')
        -- 没有玩家的条目排在最后（升序时索引 16 兜底）
        leaderboard_sort(st, ascending, function(item) return item.player_id or 16 end,
            'LeaderboardSortItemsByPlayer')
    end
    common.LeaderboardSortItemsByValue = function(_, lb, ascending)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSortItemsByValue')
        leaderboard_sort(st, ascending, function(item) return item.value end,
            'LeaderboardSortItemsByValue')
    end
    common.LeaderboardSetItemLabel = function(_, lb, index, val)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetItemLabel')
        local item = leaderboard_item(st, index, 'LeaderboardSetItemLabel')
        if item then item.label = H.string(val, 'LeaderboardSetItemLabel') end
    end
    common.LeaderboardSetItemLabelColor = function(_, lb, index, red, green, blue, alpha)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetItemLabelColor')
        local item = leaderboard_item(st, index, 'LeaderboardSetItemLabelColor')
        if item then item.label_color = color_state(red, green, blue, alpha, 'LeaderboardSetItemLabelColor') end
    end
    common.LeaderboardSetItemStyle = function(_, lb, index, show_label, show_value, show_icon)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetItemStyle')
        local item = leaderboard_item(st, index, 'LeaderboardSetItemStyle')
        if item then
            item.style.label = H.boolean(show_label, 'LeaderboardSetItemStyle')
            item.style.value = H.boolean(show_value, 'LeaderboardSetItemStyle')
            item.style.icon = H.boolean(show_icon, 'LeaderboardSetItemStyle')
        end
    end
    common.LeaderboardSetItemValue = function(_, lb, index, val)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetItemValue')
        local item = leaderboard_item(st, index, 'LeaderboardSetItemValue')
        if item then item.value = H.integer(val, 'LeaderboardSetItemValue') end
    end
    common.LeaderboardSetItemValueColor = function(_, lb, index, red, green, blue, alpha)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetItemValueColor')
        local item = leaderboard_item(st, index, 'LeaderboardSetItemValueColor')
        if item then item.value_color = color_state(red, green, blue, alpha, 'LeaderboardSetItemValueColor') end
    end
    common.LeaderboardSetLabel = function(_, lb, label)
        H.state(ctx, lb, 'leaderboard', 'LeaderboardSetLabel').label = H.string(label, 'LeaderboardSetLabel')
    end
    common.LeaderboardSetLabelColor = function(_, lb, red, green, blue, alpha)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetLabelColor')
        st.label_color = color_state(red, green, blue, alpha, 'LeaderboardSetLabelColor')
    end
    common.LeaderboardSetStyle = function(_, lb, show_label, show_names, show_values, show_icons)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetStyle')
        st.style.label = H.boolean(show_label, 'LeaderboardSetStyle')
        st.style.names = H.boolean(show_names, 'LeaderboardSetStyle')
        st.style.values = H.boolean(show_values, 'LeaderboardSetStyle')
        st.style.icons = H.boolean(show_icons, 'LeaderboardSetStyle')
    end
    common.LeaderboardSetValueColor = function(_, lb, red, green, blue, alpha)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardSetValueColor')
        st.value_color = color_state(red, green, blue, alpha, 'LeaderboardSetValueColor')
    end
    common.LeaderboardDisplay = function(_, lb, show)
        H.state(ctx, lb, 'leaderboard', 'LeaderboardDisplay').shown = H.boolean(show, 'LeaderboardDisplay')
    end
    common.IsLeaderboardDisplayed = function(_, lb)
        return H.state(ctx, lb, 'leaderboard', 'IsLeaderboardDisplayed').shown
    end
    common.LeaderboardGetItemCount = function(_, lb)
        return #H.state(ctx, lb, 'leaderboard', 'LeaderboardGetItemCount').items
    end
    common.LeaderboardGetLabelText = function(_, lb)
        return H.state(ctx, lb, 'leaderboard', 'LeaderboardGetLabelText').label
    end
    common.LeaderboardGetPlayerIndex = function(_, lb, player)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardGetPlayerIndex')
        local pid = player_state_of(ctx, player, 'LeaderboardGetPlayerIndex').index
        for i, item in ipairs(st.items) do
            if item.player_id == pid then return i - 1 end -- 0 基下标
        end
        return -1
    end
    common.LeaderboardHasPlayerItem = function(_, lb, player)
        local st = H.state(ctx, lb, 'leaderboard', 'LeaderboardHasPlayerItem')
        local pid = player_state_of(ctx, player, 'LeaderboardHasPlayerItem').index
        for _, item in ipairs(st.items) do
            if item.player_id == pid then return true end
        end
        return false
    end
    common.LeaderboardSetSizeByItemCount = function(_, lb, count)
        H.state(ctx, lb, 'leaderboard', 'LeaderboardSetSizeByItemCount').size =
            H.integer(count, 'LeaderboardSetSizeByItemCount')
    end
    common.PlayerSetLeaderboard = function(_, to_player, lb)
        local pst = player_state_of(ctx, to_player, 'PlayerSetLeaderboard')
        local handle = H.opt_handle(ctx, lb, 'leaderboard', 'PlayerSetLeaderboard')
        pst.leaderboard = handle and ctx.handle:id_of(handle) or nil
    end
    common.PlayerGetLeaderboard = function(_, to_player)
        local pst = player_state_of(ctx, to_player, 'PlayerGetLeaderboard')
        local id = pst.leaderboard
        if type(id) == 'table' then id = ctx.handle:id_of(id) end
        if type(id) == 'number' and id ~= 0 then
            local rec = ctx.handle:rec_of(id)
            if rec and rec.type == 'leaderboard' and not rec.destroyed then
                return ctx.handle:wrap(rec)
            end
        end
        return nil
    end

    -------------------------------------------------------------------
    -- Leaderboard VM 实现（覆盖上方旧 Lua 版）：全部状态在 Rust VM，
    -- SIM 只保留只读快照视图供测试/调试字段读取。
    -------------------------------------------------------------------
    local function leaderboard_vm(lb, where)
        H.state(ctx, lb, 'leaderboard', where)
        return ctx.handle:id_of(lb), ctx.handle.vm
    end

    local function leaderboard_args_color(red, green, blue, alpha, where)
        return H.integer(red, where), H.integer(green, where),
            H.integer(blue, where), H.integer(alpha, where)
    end

    common.CreateLeaderboard = function()
        local lb = ctx.handle:create('leaderboard', {})
        local rec = ctx.handle:rec_of(lb)
        rec.state = make_leaderboard_state(ctx, rec.id)
        ctx.handle.vm:lb_op('init', rec.id)
        return lb
    end
    common.DestroyLeaderboard = function(_, lb)
        leaderboard_vm(lb, 'DestroyLeaderboard')
        ctx.handle:destroy(lb, 'DestroyLeaderboard')
    end
    common.LeaderboardAddItem = function(_, lb, label, value, player)
        local id, vm = leaderboard_vm(lb, 'LeaderboardAddItem')
        local player_proxy = H.opt_handle(ctx, player, 'player', 'LeaderboardAddItem')
        local pid = -1
        if player_proxy then
            pid = player_state_of(ctx, player_proxy, 'LeaderboardAddItem').index
        end
        vm:lb_op('add', id, H.string(label, 'LeaderboardAddItem'),
            H.integer(value, 'LeaderboardAddItem'), pid)
    end
    common.LeaderboardRemoveItem = function(_, lb, index)
        local id, vm = leaderboard_vm(lb, 'LeaderboardRemoveItem')
        vm:lb_op('remove', id, H.integer(index, 'LeaderboardRemoveItem'))
    end
    common.LeaderboardRemovePlayerItem = function(_, lb, player)
        local id, vm = leaderboard_vm(lb, 'LeaderboardRemovePlayerItem')
        local pid = player_state_of(ctx, player, 'LeaderboardRemovePlayerItem').index
        vm:lb_op('remove_player', id, pid)
    end
    common.LeaderboardClear = function(_, lb)
        local id, vm = leaderboard_vm(lb, 'LeaderboardClear')
        vm:lb_op('clear', id)
    end
    common.LeaderboardSortItemsByLabel = function(_, lb, ascending)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSortItemsByLabel')
        vm:lb_op('sort', id, 0, H.boolean(ascending, 'LeaderboardSortItemsByLabel', true))
    end
    common.LeaderboardSortItemsByPlayer = function(_, lb, ascending)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSortItemsByPlayer')
        vm:lb_op('sort', id, 1, H.boolean(ascending, 'LeaderboardSortItemsByPlayer', true))
    end
    common.LeaderboardSortItemsByValue = function(_, lb, ascending)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSortItemsByValue')
        vm:lb_op('sort', id, 2, H.boolean(ascending, 'LeaderboardSortItemsByValue', true))
    end
    common.LeaderboardSetItemLabel = function(_, lb, index, val)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetItemLabel')
        vm:lb_op('set_item_label', id, H.integer(index, 'LeaderboardSetItemLabel'),
            H.string(val, 'LeaderboardSetItemLabel'))
    end
    common.LeaderboardSetItemLabelColor = function(_, lb, index, red, green, blue, alpha)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetItemLabelColor')
        local r, g, b, a = leaderboard_args_color(red, green, blue, alpha,
            'LeaderboardSetItemLabelColor')
        vm:lb_op('set_item_label_color', id,
            H.integer(index, 'LeaderboardSetItemLabelColor'), r, g, b, a)
    end
    common.LeaderboardSetItemStyle = function(_, lb, index, show_label, show_value, show_icon)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetItemStyle')
        vm:lb_op('set_item_style', id, H.integer(index, 'LeaderboardSetItemStyle'),
            H.boolean(show_label, 'LeaderboardSetItemStyle'),
            H.boolean(show_value, 'LeaderboardSetItemStyle'),
            H.boolean(show_icon, 'LeaderboardSetItemStyle'))
    end
    common.LeaderboardSetItemValue = function(_, lb, index, val)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetItemValue')
        vm:lb_op('set_item_value', id, H.integer(index, 'LeaderboardSetItemValue'),
            H.integer(val, 'LeaderboardSetItemValue'))
    end
    common.LeaderboardSetItemValueColor = function(_, lb, index, red, green, blue, alpha)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetItemValueColor')
        local r, g, b, a = leaderboard_args_color(red, green, blue, alpha,
            'LeaderboardSetItemValueColor')
        vm:lb_op('set_item_value_color', id,
            H.integer(index, 'LeaderboardSetItemValueColor'), r, g, b, a)
    end
    common.LeaderboardSetLabel = function(_, lb, label)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetLabel')
        vm:lb_op('set_label', id, H.string(label, 'LeaderboardSetLabel'))
    end
    common.LeaderboardSetLabelColor = function(_, lb, red, green, blue, alpha)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetLabelColor')
        local r, g, b, a = leaderboard_args_color(red, green, blue, alpha,
            'LeaderboardSetLabelColor')
        vm:lb_op('set_label_color', id, r, g, b, a)
    end
    common.LeaderboardSetStyle = function(_, lb, show_label, show_names, show_values, show_icons)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetStyle')
        vm:lb_op('set_style', id,
            H.boolean(show_label, 'LeaderboardSetStyle'),
            H.boolean(show_names, 'LeaderboardSetStyle'),
            H.boolean(show_values, 'LeaderboardSetStyle'),
            H.boolean(show_icons, 'LeaderboardSetStyle'))
    end
    common.LeaderboardSetValueColor = function(_, lb, red, green, blue, alpha)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetValueColor')
        local r, g, b, a = leaderboard_args_color(red, green, blue, alpha,
            'LeaderboardSetValueColor')
        vm:lb_op('set_value_color', id, r, g, b, a)
    end
    common.LeaderboardDisplay = function(_, lb, show)
        local id, vm = leaderboard_vm(lb, 'LeaderboardDisplay')
        vm:lb_op('display', id, H.boolean(show, 'LeaderboardDisplay'))
    end
    common.IsLeaderboardDisplayed = function(_, lb)
        local id, vm = leaderboard_vm(lb, 'IsLeaderboardDisplayed')
        return vm:lb_op('is_displayed', id)
    end
    common.LeaderboardGetItemCount = function(_, lb)
        local id, vm = leaderboard_vm(lb, 'LeaderboardGetItemCount')
        return vm:lb_op('item_count', id)
    end
    common.LeaderboardGetLabelText = function(_, lb)
        local id, vm = leaderboard_vm(lb, 'LeaderboardGetLabelText')
        return vm:lb_op('get_label', id)
    end
    common.LeaderboardGetPlayerIndex = function(_, lb, player)
        local id, vm = leaderboard_vm(lb, 'LeaderboardGetPlayerIndex')
        local pid = player_state_of(ctx, player, 'LeaderboardGetPlayerIndex').index
        return vm:lb_op('player_index', id, pid)
    end
    common.LeaderboardHasPlayerItem = function(_, lb, player)
        local id, vm = leaderboard_vm(lb, 'LeaderboardHasPlayerItem')
        local pid = player_state_of(ctx, player, 'LeaderboardHasPlayerItem').index
        return vm:lb_op('has_player', id, pid)
    end
    common.LeaderboardSetSizeByItemCount = function(_, lb, count)
        local id, vm = leaderboard_vm(lb, 'LeaderboardSetSizeByItemCount')
        vm:lb_op('set_size', id, H.integer(count, 'LeaderboardSetSizeByItemCount'))
    end

    -------------------------------------------------------------------
    -- 多面板（multiboard / multiboarditem）
    -- 真实魔兽：CreateMultiboard 默认 0 行 0 列、无标题、不显示、不最小化；
    -- MultiboardGetRowCount/ColumnCount 是 0 基坐标（row/column 从 0 开始，
    -- 范围 0..count-1）；每次 MultiboardGetItem 都新建一个 multiboarditem 句柄，
    -- 用完必须 MultiboardReleaseItem。MultiboardClear 清空全部单元格并把行列数归零，
    -- 但不会让已取出的 item 句柄失效（本次实现按 jassdoc 说明保留句柄）。
    -------------------------------------------------------------------
    local function new_multiboard()
        return {
            title = '',
            rows = 0,
            cols = 0,
            shown = false,
            minimized = false,
            title_color = color_state(255, 255, 255, 255, 'CreateMultiboard'),
            items = {},        -- items[row][col]
            item_handles = {}, -- 已取出、尚未 Release 的 multiboarditem
        }
    end

    local function board_cell(st, row, col, create)
        local row_table = st.items[row]
        if not row_table then
            if not create then return nil end
            row_table = {}
            st.items[row] = row_table
        end
        local cell = row_table[col]
        if not cell then
            if not create then return nil end
            cell = {
                value = '',
                icon = '',
                width = 0.0,
                show_value = false,
                show_icon = false,
                value_color = color_state(255, 255, 255, 255, 'MultiboardGetItem'),
            }
            row_table[col] = cell
        end
        return cell
    end

    local function for_each_board_cell(st, fn)
        for row = 0, st.rows - 1 do
            for col = 0, st.cols - 1 do
                fn(board_cell(st, row, col, true), row, col)
            end
        end
    end

    --- 取出 multiboarditem 句柄 -> (所在单元格数据, item 状态)
    local function multiboard_item_cell(mbi, where)
        local ist = H.state(ctx, mbi, 'multiboarditem', where)
        local board_state = H.state(ctx, ist.board, 'multiboard', where)
        return board_cell(board_state, ist.row, ist.column, true), ist
    end

    common.CreateMultiboard = function()
        local mb = ctx.handle:create('multiboard', {})
        local rec = ctx.handle:rec_of(mb)
        rec.state = make_multiboard_state(ctx, rec.id)
        ctx.handle.vm:mb_op('init', rec.id)
        return mb
    end
    common.DestroyMultiboard = function(_, lb)
        local st = H.state(ctx, lb, 'multiboard', 'DestroyMultiboard')
        -- 释放尚未 Release 的单元格句柄，避免句柄泄漏
        local pending = st.item_handles
        st.item_handles = {}
        for _, item in ipairs(pending) do destroy_child(ctx, item) end
        st.items = {}
        ctx.handle:destroy(lb, 'DestroyMultiboard')
    end
    common.MultiboardSetTitleText = function(_, lb, label)
        H.state(ctx, lb, 'multiboard', 'MultiboardSetTitleText').title =
            H.string(label, 'MultiboardSetTitleText')
    end
    common.MultiboardSetTitleTextColor = function(_, lb, red, green, blue, alpha)
        H.state(ctx, lb, 'multiboard', 'MultiboardSetTitleTextColor').title_color =
            color_state(red, green, blue, alpha, 'MultiboardSetTitleTextColor')
    end
    local function resize_multiboard(st, count, where)
        count = H.integer(count, where)
        if count < 0 then count = 0 end
        return count
    end
    common.MultiboardSetRowCount = function(_, lb, count)
        H.state(ctx, lb, 'multiboard', 'MultiboardSetRowCount')
        local rows = resize_multiboard(nil, count, 'MultiboardSetRowCount')
        ctx.handle.vm:mb_op('set_rows', ctx.handle:id_of(lb), rows)
    end
    common.MultiboardSetColumnCount = function(_, lb, count)
        H.state(ctx, lb, 'multiboard', 'MultiboardSetColumnCount')
        local cols = resize_multiboard(nil, count, 'MultiboardSetColumnCount')
        ctx.handle.vm:mb_op('set_cols', ctx.handle:id_of(lb), cols)
    end
    common.MultiboardGetRowCount = function(_, lb)
        return H.state(ctx, lb, 'multiboard', 'MultiboardGetRowCount').rows
    end
    common.MultiboardGetColumnCount = function(_, lb)
        return H.state(ctx, lb, 'multiboard', 'MultiboardGetColumnCount').cols
    end
    common.MultiboardGetTitleText = function(_, lb)
        return H.state(ctx, lb, 'multiboard', 'MultiboardGetTitleText').title
    end
    common.MultiboardDisplay = function(_, lb, show)
        H.state(ctx, lb, 'multiboard', 'MultiboardDisplay').shown = H.boolean(show, 'MultiboardDisplay')
    end
    common.IsMultiboardDisplayed = function(_, lb)
        local st = H.state(ctx, lb, 'multiboard', 'IsMultiboardDisplayed')
        -- MultiboardSuppressDisplay(true) 会让所有多面板暂时不显示
        return st.shown and not ctx.game.multiboard_suppressed
    end
    common.MultiboardMinimize = function(_, lb, minimize)
        H.state(ctx, lb, 'multiboard', 'MultiboardMinimize').minimized =
            H.boolean(minimize, 'MultiboardMinimize')
    end
    common.IsMultiboardMinimized = function(_, lb)
        return H.state(ctx, lb, 'multiboard', 'IsMultiboardMinimized').minimized
    end
    common.MultiboardSuppressDisplay = function(_, flag)
        local suppressed = H.boolean(flag, 'MultiboardSuppressDisplay')
        ctx.game.multiboard_suppressed = suppressed
        ctx.handle.vm:obj_set_field(MULTIBOARD_SUPPRESS_ID, 'suppressed', suppressed)
    end
    common.MultiboardGetItem = function(_, lb, row, column)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardGetItem')
        row = H.integer(row, 'MultiboardGetItem')
        column = H.integer(column, 'MultiboardGetItem')
        if row < 0 or row >= st.rows or column < 0 or column >= st.cols then
            -- 越界时真实魔兽返回 null 句柄；本地用 nil 表示
            return nil
        end
        local item = ctx.handle:create('multiboarditem', {
            board = lb,
            row = row,
            column = column,
        })
        local rec = ctx.handle:rec_of(item)
        local vm = ctx.handle.vm
        vm:obj_set_field(rec.id, 'mb_board', ctx.handle:id_of(lb))
        vm:obj_set_field(rec.id, 'mb_row', row)
        vm:obj_set_field(rec.id, 'mb_column', column)
        st.item_handles[#st.item_handles + 1] = item
        return item
    end
    common.MultiboardReleaseItem = function(_, mbi)
        local ist = H.state(ctx, mbi, 'multiboarditem', 'MultiboardReleaseItem')
        local board_state = H.state(ctx, ist.board, 'multiboard', 'MultiboardReleaseItem')
        remove_from_list(board_state.item_handles, mbi)
        ctx.handle:destroy(mbi, 'MultiboardReleaseItem')
    end
    common.MultiboardSetItemStyle = function(_, mbi, show_value, show_icon)
        local cell = multiboard_item_cell(mbi, 'MultiboardSetItemStyle')
        cell.show_value = H.boolean(show_value, 'MultiboardSetItemStyle')
        cell.show_icon = H.boolean(show_icon, 'MultiboardSetItemStyle')
    end
    common.MultiboardSetItemValue = function(_, mbi, val)
        multiboard_item_cell(mbi, 'MultiboardSetItemValue').value = H.string(val, 'MultiboardSetItemValue')
    end
    common.MultiboardSetItemIcon = function(_, mbi, icon_file_name)
        multiboard_item_cell(mbi, 'MultiboardSetItemIcon').icon =
            H.string(icon_file_name, 'MultiboardSetItemIcon')
    end
    common.MultiboardSetItemWidth = function(_, mbi, width)
        multiboard_item_cell(mbi, 'MultiboardSetItemWidth').width = H.real(width, 'MultiboardSetItemWidth')
    end
    common.MultiboardSetItemValueColor = function(_, mbi, red, green, blue, alpha)
        local cell = multiboard_item_cell(mbi, 'MultiboardSetItemValueColor')
        cell.value_color = color_state(red, green, blue, alpha, 'MultiboardSetItemValueColor')
    end
    -- 批量版本：作用于所有单元格（真实魔兽的 MultiboardSetItems* 没有 count 参数）
    common.MultiboardSetItemsStyle = function(_, lb, show_values, show_icons)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardSetItemsStyle')
        local sv = H.boolean(show_values, 'MultiboardSetItemsStyle')
        local si = H.boolean(show_icons, 'MultiboardSetItemsStyle')
        for_each_board_cell(st, function(cell)
            cell.show_value = sv
            cell.show_icon = si
        end)
    end
    common.MultiboardSetItemsValue = function(_, lb, value)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardSetItemsValue')
        local text = H.string(value, 'MultiboardSetItemsValue')
        for_each_board_cell(st, function(cell) cell.value = text end)
    end
    common.MultiboardSetItemsIcon = function(_, lb, icon_path)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardSetItemsIcon')
        local text = H.string(icon_path, 'MultiboardSetItemsIcon')
        for_each_board_cell(st, function(cell) cell.icon = text end)
    end
    common.MultiboardSetItemsWidth = function(_, lb, width)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardSetItemsWidth')
        local w = H.real(width, 'MultiboardSetItemsWidth')
        for_each_board_cell(st, function(cell) cell.width = w end)
    end
    common.MultiboardSetItemsValueColor = function(_, lb, red, green, blue, alpha)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardSetItemsValueColor')
        local color = color_state(red, green, blue, alpha, 'MultiboardSetItemsValueColor')
        for_each_board_cell(st, function(cell)
            cell.value_color = {
                r = color.r, g = color.g, b = color.b, a = color.a,
            }
        end)
    end
    common.MultiboardClear = function(_, lb)
        local st = H.state(ctx, lb, 'multiboard', 'MultiboardClear')
        -- 按 jassdoc：清空所有条目并把行列数归零，标题保留；已取出的 item 句柄不失效
        st.rows = 0
        st.cols = 0
        st.items = {}
    end

    -------------------------------------------------------------------
    -- 飘字（texttag）
    -- 真实魔兽：CreateTextTag 默认位置 (0,0,0)、默认 lifespan 100 秒，
    -- 非永久标签在 age 到达 lifespan 时由游戏自动销毁。本地按虚拟时间模拟：
    -- 到期时销毁句柄；挂起（Suspended）期间不推进 age，也不会排到期事件。
    -------------------------------------------------------------------
    local function tag_effective_age(st)
        if st.suspended then return st.age_base end
        return st.age_base + (ctx.sched.now - st.age_time)
    end

    local function tag_schedule_expiry(tag, st)
        st.expire_seq = (st.expire_seq or 0) + 1
        local seq = st.expire_seq
        if st.permanent or st.suspended then return end
        local remain = st.lifespan - tag_effective_age(st)
        if remain < 0 then remain = 0 end
        ctx.sched:delay(remain, function()
            local rec = ctx.handle:rec_of(tag)
            if not rec or rec.destroyed then return end
            if st.expire_seq ~= seq or st.permanent then return end
            if tag_effective_age(st) + 1e-9 < st.lifespan then
                -- 期间被挂起或改过 age：重新排一次
                tag_schedule_expiry(tag, st)
                return
            end
            ctx.handle:destroy(tag, '飘字生命周期结束')
        end, '飘字到期')
    end

    common.CreateTextTag = function()
        local tag = ctx.handle:create('texttag', {})
        local rec = ctx.handle:rec_of(tag)
        local st = make_texttag_state(ctx, rec.id)
        rec.state = st
        st.text = ''
        st.height = 0.0
        st.x = 0.0
        st.y = 0.0
        st.z = 0.0
        st.color = color_state(255, 255, 255, 255, 'CreateTextTag')
        st.velocity_x = 0.0
        st.velocity_y = 0.0
        st.visible = true
        st.suspended = false
        st.permanent = false
        st.age_base = 0.0
        st.age_time = ctx.sched.now
        st.lifespan = TEXT_TAG_DEFAULT_LIFESPAN
        st.fadepoint = 0.0
        st.expire_seq = 0
        st.unit = nil
        tag_schedule_expiry(tag, st)
        return tag
    end
    common.DestroyTextTag = function(_, tag)
        local st = H.state(ctx, tag, 'texttag', 'DestroyTextTag')
        st.expire_seq = (st.expire_seq or 0) + 1 -- 使已排的到期事件失效
        ctx.handle:destroy(tag, 'DestroyTextTag')
    end
    common.SetTextTagText = function(_, tag, s, height)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagText')
        st.text = H.string(s, 'SetTextTagText')
        st.height = H.real(height, 'SetTextTagText')
    end
    common.SetTextTagPos = function(_, tag, x, y, height_offset)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagPos')
        st.x = H.real(x, 'SetTextTagPos')
        st.y = H.real(y, 'SetTextTagPos')
        st.z = H.real(height_offset, 'SetTextTagPos')
        st.unit = nil
    end
    common.SetTextTagPosUnit = function(_, tag, unit, height_offset)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagPosUnit')
        local unit_state = H.state(ctx, unit, 'unit', 'SetTextTagPosUnit')
        st.x = unit_state.x + 0.0
        st.y = unit_state.y + 0.0
        st.z = (unit_state.z or 0.0) + H.real(height_offset, 'SetTextTagPosUnit')
        st.unit = unit
    end
    common.SetTextTagColor = function(_, tag, red, green, blue, alpha)
        H.state(ctx, tag, 'texttag', 'SetTextTagColor').color =
            color_state(red, green, blue, alpha, 'SetTextTagColor')
    end
    common.SetTextTagVelocity = function(_, tag, xvel, yvel)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagVelocity')
        st.velocity_x = H.real(xvel, 'SetTextTagVelocity')
        st.velocity_y = H.real(yvel, 'SetTextTagVelocity')
    end
    common.SetTextTagVisibility = function(_, tag, flag)
        H.state(ctx, tag, 'texttag', 'SetTextTagVisibility').visible =
            H.boolean(flag, 'SetTextTagVisibility')
    end
    common.SetTextTagSuspended = function(_, tag, flag)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagSuspended')
        local suspended = H.boolean(flag, 'SetTextTagSuspended')
        if suspended == st.suspended then return end
        -- 切换挂起前先把已经流逝的时间结算进 age_base
        st.age_base = tag_effective_age(st)
        st.age_time = ctx.sched.now
        st.suspended = suspended
        tag_schedule_expiry(tag, st)
    end
    common.SetTextTagPermanent = function(_, tag, flag)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagPermanent')
        st.permanent = H.boolean(flag, 'SetTextTagPermanent')
        tag_schedule_expiry(tag, st)
    end
    common.SetTextTagAge = function(_, tag, age)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagAge')
        st.age_base = H.real(age, 'SetTextTagAge')
        st.age_time = ctx.sched.now
        tag_schedule_expiry(tag, st)
    end
    common.SetTextTagLifespan = function(_, tag, lifespan)
        local st = H.state(ctx, tag, 'texttag', 'SetTextTagLifespan')
        st.lifespan = H.real(lifespan, 'SetTextTagLifespan')
        tag_schedule_expiry(tag, st)
    end
    common.SetTextTagFadepoint = function(_, tag, fadepoint)
        H.state(ctx, tag, 'texttag', 'SetTextTagFadepoint').fadepoint =
            H.real(fadepoint, 'SetTextTagFadepoint')
    end

    -------------------------------------------------------------------
    -- 特效 / 技能特效（effect）
    -- 真实魔兽：effect 只有 DestroyEffect 一种释放方式；挂在 unit 上的特效不会
    -- 自动随单位销毁，需要脚本自己管理（本地同样不自动销毁，便于泄漏检查）。
    -------------------------------------------------------------------
    local function new_effect(model, x, y, z, target, attach, effect_type, is_spell)
        return {
            model = model,
            x = x + 0.0,
            y = y + 0.0,
            z = z + 0.0,
            target = target,
            attach = attach,
            effect_type = effect_type,
            is_spell = is_spell,
        }
    end

    common.AddSpecialEffect = function(_, model_name, x, y)
        return ctx.handle:create('effect', new_effect(H.string(model_name, 'AddSpecialEffect'),
            H.real(x, 'AddSpecialEffect'), H.real(y, 'AddSpecialEffect'), 0.0,
            nil, '', nil, false))
    end
    common.AddSpecialEffectLoc = function(_, model_name, where)
        local loc = H.state(ctx, where, 'location', 'AddSpecialEffectLoc')
        return ctx.handle:create('effect', new_effect(H.string(model_name, 'AddSpecialEffectLoc'),
            loc.x, loc.y, loc.z or 0.0, nil, '', nil, false))
    end
    common.AddSpecialEffectTarget = function(_, model_name, target_widget, attach_point_name)
        local wx, wy, wz = widget_position(ctx, H.handle(ctx, target_widget, 'widget',
            'AddSpecialEffectTarget'))
        return ctx.handle:create('effect', new_effect(H.string(model_name, 'AddSpecialEffectTarget'),
            wx, wy, wz, target_widget, H.string(attach_point_name, 'AddSpecialEffectTarget'),
            nil, false))
    end
    common.AddSpellEffect = function(_, ability_string, t, x, y)
        return ctx.handle:create('effect', new_effect(H.string(ability_string, 'AddSpellEffect'),
            H.real(x, 'AddSpellEffect'), H.real(y, 'AddSpellEffect'), 0.0,
            nil, '', H.integer(t, 'AddSpellEffect'), true))
    end
    common.AddSpellEffectLoc = function(_, ability_string, t, where)
        local loc = H.state(ctx, where, 'location', 'AddSpellEffectLoc')
        return ctx.handle:create('effect', new_effect(H.string(ability_string, 'AddSpellEffectLoc'),
            loc.x, loc.y, loc.z or 0.0, nil, '', H.integer(t, 'AddSpellEffectLoc'), true))
    end
    common.AddSpellEffectById = function(_, ability_id, t, x, y)
        return ctx.handle:create('effect', new_effect('',
            H.real(x, 'AddSpellEffectById'), H.real(y, 'AddSpellEffectById'), 0.0,
            nil, '', H.integer(t, 'AddSpellEffectById'), true))
    end
    common.AddSpellEffectByIdLoc = function(_, ability_id, t, where)
        local loc = H.state(ctx, where, 'location', 'AddSpellEffectByIdLoc')
        return ctx.handle:create('effect', new_effect('',
            loc.x, loc.y, loc.z or 0.0, nil, '', H.integer(t, 'AddSpellEffectByIdLoc'), true))
    end
    common.AddSpellEffectTarget = function(_, model_name, t, target_widget, attach_point)
        local wx, wy, wz = widget_position(ctx, H.handle(ctx, target_widget, 'widget',
            'AddSpellEffectTarget'))
        return ctx.handle:create('effect', new_effect(H.string(model_name, 'AddSpellEffectTarget'),
            wx, wy, wz, target_widget, H.string(attach_point, 'AddSpellEffectTarget'),
            H.integer(t, 'AddSpellEffectTarget'), true))
    end
    common.AddSpellEffectTargetById = function(_, ability_id, t, target_widget, attach_point)
        local wx, wy, wz = widget_position(ctx, H.handle(ctx, target_widget, 'widget',
            'AddSpellEffectTargetById'))
        return ctx.handle:create('effect', new_effect('',
            wx, wy, wz, target_widget, H.string(attach_point, 'AddSpellEffectTargetById'),
            H.integer(t, 'AddSpellEffectTargetById'), true))
    end
    common.DestroyEffect = function(_, which_effect)
        H.state(ctx, which_effect, 'effect', 'DestroyEffect')
        ctx.handle:destroy(which_effect, 'DestroyEffect')
    end

    -------------------------------------------------------------------
    -- 贴图（image）
    -- 真实魔兽：CreateImage 后默认不显示，要 ShowImage(image, true)；
    -- 图像类型 1..4 决定绘制层级，本地只保存 imageType。
    -------------------------------------------------------------------
    common.CreateImage = function(_, file, size_x, size_y, size_z, pos_x, pos_y, pos_z,
                                  origin_x, origin_y, origin_z, image_type)
        local image = ctx.handle:create('image', {})
        local rec = ctx.handle:rec_of(image)
        local st = make_image_state(ctx, rec.id)
        rec.state = st
        st.file = H.string(file, 'CreateImage')
        st.size_x = H.real(size_x, 'CreateImage')
        st.size_y = H.real(size_y, 'CreateImage')
        st.size_z = H.real(size_z, 'CreateImage')
        st.pos_x = H.real(pos_x, 'CreateImage')
        st.pos_y = H.real(pos_y, 'CreateImage')
        st.pos_z = H.real(pos_z, 'CreateImage')
        st.origin_x = H.real(origin_x, 'CreateImage')
        st.origin_y = H.real(origin_y, 'CreateImage')
        st.origin_z = H.real(origin_z, 'CreateImage')
        st.image_type = H.integer(image_type, 'CreateImage')
        st.shown = false
        st.render = true
        st.render_always = false
        st.above_water = false
        st.water_alpha = false
        st.constant_height = false
        st.height = 0.0
        st.color = color_state(255, 255, 255, 255, 'CreateImage')
        return image
    end
    common.ShowImage = function(_, which_image, flag)
        H.state(ctx, which_image, 'image', 'ShowImage').shown = H.boolean(flag, 'ShowImage')
    end
    common.DestroyImage = function(_, which_image)
        H.state(ctx, which_image, 'image', 'DestroyImage')
        ctx.handle:destroy(which_image, 'DestroyImage')
    end
    common.SetImagePosition = function(_, which_image, x, y, z)
        local st = H.state(ctx, which_image, 'image', 'SetImagePosition')
        st.pos_x = H.real(x, 'SetImagePosition')
        st.pos_y = H.real(y, 'SetImagePosition')
        st.pos_z = H.real(z, 'SetImagePosition')
    end
    common.SetImageColor = function(_, which_image, red, green, blue, alpha)
        H.state(ctx, which_image, 'image', 'SetImageColor').color =
            color_state(red, green, blue, alpha, 'SetImageColor')
    end
    common.SetImageRender = function(_, which_image, flag)
        H.state(ctx, which_image, 'image', 'SetImageRender').render = H.boolean(flag, 'SetImageRender')
    end
    common.SetImageRenderAlways = function(_, which_image, flag)
        H.state(ctx, which_image, 'image', 'SetImageRenderAlways').render_always =
            H.boolean(flag, 'SetImageRenderAlways')
    end
    common.SetImageAboveWater = function(_, which_image, flag, use_water_alpha)
        local st = H.state(ctx, which_image, 'image', 'SetImageAboveWater')
        st.above_water = H.boolean(flag, 'SetImageAboveWater')
        st.water_alpha = H.boolean(use_water_alpha, 'SetImageAboveWater')
    end
    common.SetImageType = function(_, which_image, image_type)
        H.state(ctx, which_image, 'image', 'SetImageType').image_type =
            H.integer(image_type, 'SetImageType')
    end
    common.SetImageConstantHeight = function(_, which_image, flag, height)
        local st = H.state(ctx, which_image, 'image', 'SetImageConstantHeight')
        st.constant_height = H.boolean(flag, 'SetImageConstantHeight')
        st.height = H.real(height, 'SetImageConstantHeight')
    end

    -------------------------------------------------------------------
    -- 音效（sound）
    -- 真实魔兽没有 DestroySound：句柄要么由 StopSound(snd, true, ...) 释放，
    -- 要么由 KillSoundWhenDone 在播放完成后自动释放。本地机：
    --   * StartSound 只置播放状态，GetSoundIsPlaying 按时长/流逝时间推算；
    --   * StopSound(killWhenDone=true) 立即销毁句柄；
    --   * KillSoundWhenDone 在“估算剩余时长”后由调度器销毁句柄
    --     （时长未知时按 1 秒估算，因此调用后需要推进虚拟时间）。
    -------------------------------------------------------------------
    local function new_sound(fields)
        local sound = ctx.handle:create('sound', {})
        local rec = ctx.handle:rec_of(sound)
        local st = make_sound_state(ctx, rec.id)
        rec.state = st
        st.volume = 127
        st.channel = 0
        st.pitch = 1.0
        st.x, st.y, st.z = 0.0, 0.0, 0.0
        st.min_dist, st.max_dist, st.cutoff = 0.0, 0.0, 0.0
        st.cone_inside, st.cone_outside, st.cone_volume = 0.0, 0.0, 0
        st.cone_orientation = { 0.0, 0.0, 0.0 }
        st.velocity = { 0.0, 0.0, 0.0 }
        st.playing = false
        st.started_at = nil
        st.position_ms = 0
        st.play_count = 0
        st.kill_when_done = false
        st.kill_seq = 0
        st.duration_ms = 0
        st.unit = nil
        st.stacked = false
        st.stacked_by_position = false
        st.stacked_rect_width = 0.0
        st.stacked_rect_height = 0.0
        for key, value in pairs(fields) do st[key] = value end
        return sound
    end

    local function sound_remaining(st)
        -- 返回剩余播放秒数；未播放或时长未知时返回 nil
        if not st.playing then return nil end
        if not st.duration_ms or st.duration_ms <= 0 then return nil end
        local elapsed = ctx.sched.now - (st.started_at or ctx.sched.now)
        local remain = (st.duration_ms - (st.position_ms or 0)) / 1000.0 - elapsed
        if remain < 0 then remain = 0 end
        return remain
    end

    local function schedule_sound_kill(sound, st, wait)
        st.kill_seq = (st.kill_seq or 0) + 1
        local seq = st.kill_seq
        ctx.sched:delay(wait, function()
            local rec = ctx.handle:rec_of(sound)
            if not rec or rec.destroyed then return end
            if st.kill_seq ~= seq then return end
            ctx.handle:destroy(sound, 'KillSoundWhenDone')
        end, 'KillSoundWhenDone 延迟释放')
    end

    common.CreateSound = function(_, file_name, looping, is_3d, stop_when_out_of_range,
                                  fade_in_rate, fade_out_rate, eax_setting)
        return new_sound {
            file = H.string(file_name, 'CreateSound'),
            label = '',
            looping = H.boolean(looping, 'CreateSound'),
            is_3d = H.boolean(is_3d, 'CreateSound'),
            stop_when_out_of_range = H.boolean(stop_when_out_of_range, 'CreateSound'),
            fade_in_rate = H.integer(fade_in_rate, 'CreateSound'),
            fade_out_rate = H.integer(fade_out_rate, 'CreateSound'),
            eax = H.string(eax_setting, 'CreateSound'),
        }
    end
    common.CreateSoundFilenameWithLabel = function(_, file_name, looping, is_3d, stop_when_out_of_range,
                                                   fade_in_rate, fade_out_rate, slk_entry_name)
        return new_sound {
            file = H.string(file_name, 'CreateSoundFilenameWithLabel'),
            label = H.string(slk_entry_name, 'CreateSoundFilenameWithLabel'),
            looping = H.boolean(looping, 'CreateSoundFilenameWithLabel'),
            is_3d = H.boolean(is_3d, 'CreateSoundFilenameWithLabel'),
            stop_when_out_of_range = H.boolean(stop_when_out_of_range, 'CreateSoundFilenameWithLabel'),
            fade_in_rate = H.integer(fade_in_rate, 'CreateSoundFilenameWithLabel'),
            fade_out_rate = H.integer(fade_out_rate, 'CreateSoundFilenameWithLabel'),
            eax = '',
        }
    end
    common.CreateSoundFromLabel = function(_, sound_label, looping, is_3d, stop_when_out_of_range,
                                           fade_in_rate, fade_out_rate)
        return new_sound {
            file = '',
            label = H.string(sound_label, 'CreateSoundFromLabel'),
            looping = H.boolean(looping, 'CreateSoundFromLabel'),
            is_3d = H.boolean(is_3d, 'CreateSoundFromLabel'),
            stop_when_out_of_range = H.boolean(stop_when_out_of_range, 'CreateSoundFromLabel'),
            fade_in_rate = H.integer(fade_in_rate, 'CreateSoundFromLabel'),
            fade_out_rate = H.integer(fade_out_rate, 'CreateSoundFromLabel'),
            eax = '',
        }
    end
    common.CreateMIDISound = function(_, sound_label, fade_in_rate, fade_out_rate)
        return new_sound {
            file = '',
            label = H.string(sound_label, 'CreateMIDISound'),
            midi = true,
            looping = false,
            is_3d = false,
            stop_when_out_of_range = false,
            fade_in_rate = H.integer(fade_in_rate, 'CreateMIDISound'),
            fade_out_rate = H.integer(fade_out_rate, 'CreateMIDISound'),
            eax = '',
        }
    end
    common.StartSound = function(_, sound)
        local st = H.state(ctx, sound, 'sound', 'StartSound')
        st.playing = true
        st.started_at = ctx.sched.now
        st.play_count = (st.play_count or 0) + 1
    end
    common.StopSound = function(_, sound, kill_when_done, fade_out)
        local st = H.state(ctx, sound, 'sound', 'StopSound')
        st.playing = false
        H.boolean(fade_out, 'StopSound', false)
        if H.boolean(kill_when_done, 'StopSound') then
            st.kill_seq = (st.kill_seq or 0) + 1 -- 让已排的延迟释放失效
            ctx.handle:destroy(sound, 'StopSound')
        end
    end
    common.KillSoundWhenDone = function(_, sound)
        local st = H.state(ctx, sound, 'sound', 'KillSoundWhenDone')
        st.kill_when_done = true
        schedule_sound_kill(sound, st, sound_remaining(st) or SOUND_KILL_ESTIMATE)
    end
    common.SetSoundVolume = function(_, sound, volume)
        H.state(ctx, sound, 'sound', 'SetSoundVolume').volume =
            H.integer(volume, 'SetSoundVolume')
    end
    common.SetSoundChannel = function(_, sound, channel)
        H.state(ctx, sound, 'sound', 'SetSoundChannel').channel =
            H.integer(channel, 'SetSoundChannel')
    end
    common.SetSoundPitch = function(_, sound, pitch)
        H.state(ctx, sound, 'sound', 'SetSoundPitch').pitch = H.real(pitch, 'SetSoundPitch')
    end
    common.SetSoundPosition = function(_, sound, x, y, z)
        local st = H.state(ctx, sound, 'sound', 'SetSoundPosition')
        st.x = H.real(x, 'SetSoundPosition')
        st.y = H.real(y, 'SetSoundPosition')
        st.z = H.real(z, 'SetSoundPosition')
    end
    common.SetSoundDistances = function(_, sound, min_dist, max_dist)
        local st = H.state(ctx, sound, 'sound', 'SetSoundDistances')
        st.min_dist = H.real(min_dist, 'SetSoundDistances')
        st.max_dist = H.real(max_dist, 'SetSoundDistances')
    end
    common.SetSoundDistanceCutoff = function(_, sound, cutoff)
        H.state(ctx, sound, 'sound', 'SetSoundDistanceCutoff').cutoff =
            H.real(cutoff, 'SetSoundDistanceCutoff')
    end
    common.SetSoundConeAngles = function(_, sound, inside, outside, outside_volume)
        local st = H.state(ctx, sound, 'sound', 'SetSoundConeAngles')
        st.cone_inside = H.real(inside, 'SetSoundConeAngles')
        st.cone_outside = H.real(outside, 'SetSoundConeAngles')
        st.cone_volume = H.integer(outside_volume, 'SetSoundConeAngles')
    end
    common.SetSoundConeOrientation = function(_, sound, x, y, z)
        local st = H.state(ctx, sound, 'sound', 'SetSoundConeOrientation')
        st.cone_orientation = {
            H.real(x, 'SetSoundConeOrientation'),
            H.real(y, 'SetSoundConeOrientation'),
            H.real(z, 'SetSoundConeOrientation'),
        }
    end
    common.SetSoundVelocity = function(_, sound, x, y, z)
        local st = H.state(ctx, sound, 'sound', 'SetSoundVelocity')
        st.velocity = {
            H.real(x, 'SetSoundVelocity'),
            H.real(y, 'SetSoundVelocity'),
            H.real(z, 'SetSoundVelocity'),
        }
    end
    common.AttachSoundToUnit = function(_, sound, which_unit)
        local st = H.state(ctx, sound, 'sound', 'AttachSoundToUnit')
        H.state(ctx, which_unit, 'unit', 'AttachSoundToUnit')
        st.unit = which_unit
    end
    common.SetSoundParamsFromLabel = function(_, sound, sound_label)
        H.state(ctx, sound, 'sound', 'SetSoundParamsFromLabel').label =
            H.string(sound_label, 'SetSoundParamsFromLabel')
    end
    common.SetSoundPlayPosition = function(_, sound, millisecs)
        local st = H.state(ctx, sound, 'sound', 'SetSoundPlayPosition')
        st.position_ms = H.integer(millisecs, 'SetSoundPlayPosition')
        if st.playing then st.started_at = ctx.sched.now end
    end
    common.SetSoundDuration = function(_, sound, duration)
        H.state(ctx, sound, 'sound', 'SetSoundDuration').duration_ms =
            H.integer(duration, 'SetSoundDuration')
    end
    common.GetSoundDuration = function(_, sound)
        return H.state(ctx, sound, 'sound', 'GetSoundDuration').duration_ms or 0
    end
    common.GetSoundFileDuration = function(_, music_file_name)
        -- 本地没有游戏音频文件，无法读取真实时长；返回 0（真实魔兽为毫秒）
        H.string(music_file_name, 'GetSoundFileDuration')
        return 0
    end
    common.GetSoundIsPlaying = function(_, sound)
        local st = H.state(ctx, sound, 'sound', 'GetSoundIsPlaying')
        if not st.playing then return false end
        if st.duration_ms and st.duration_ms > 0 then
            local elapsed_ms = (ctx.sched.now - (st.started_at or ctx.sched.now)) * 1000.0
            if (st.position_ms or 0) + elapsed_ms >= st.duration_ms then
                st.playing = false
                return false
            end
        end
        return true
    end
    common.GetSoundIsLoading = function(_, sound)
        H.state(ctx, sound, 'sound', 'GetSoundIsLoading')
        -- 本地没有异步解码流程
        return false
    end
    common.RegisterStackedSound = function(_, sound, by_position, rect_width, rect_height)
        local st = H.state(ctx, sound, 'sound', 'RegisterStackedSound')
        st.stacked = true
        st.stacked_by_position = H.boolean(by_position, 'RegisterStackedSound')
        st.stacked_rect_width = H.real(rect_width, 'RegisterStackedSound')
        st.stacked_rect_height = H.real(rect_height, 'RegisterStackedSound')
    end
    common.UnregisterStackedSound = function(_, sound, by_position, rect_width, rect_height)
        local st = H.state(ctx, sound, 'sound', 'UnregisterStackedSound')
        st.stacked = false
        H.boolean(by_position, 'UnregisterStackedSound', false)
        H.real(rect_width, 'UnregisterStackedSound', 0.0)
        H.real(rect_height, 'UnregisterStackedSound', 0.0)
    end
    common.NewSoundEnvironment = function(_, environment_name)
        local value = H.string(environment_name, 'NewSoundEnvironment')
        ctx.game.sound_environment = value
        ctx.handle.vm:obj_set_field(0xFFFF0009, 'sound_environment', value)
    end
    common.TriggerWaitForSound = function(_, sound, offset)
        local st = H.state(ctx, sound, 'sound', 'TriggerWaitForSound')
        local remain = sound_remaining(st)
        if not remain then return end
        remain = remain - H.real(offset, 'TriggerWaitForSound')
        if remain > 0 then
            -- 与 TriggerSleepAction 一样只能在回调线程里等待
            ctx.sched:wait(remain)
        end
        local rec = ctx.handle:rec_of(sound)
        if rec and not rec.destroyed then
            st.playing = false
            st.position_ms = st.duration_ms
        end
    end

    -------------------------------------------------------------------
    -- 音乐（全局状态，无句柄）
    -- 真实魔兽音乐在独立通道播放；本地只记录“当前在放什么、从第几毫秒开始”。
    -------------------------------------------------------------------
    local function music_state()
        local g = ctx.game
        if not g.music then
            g.music = make_music_state_proxy(ctx)
        end
        return g.music
    end

    common.PlayMusic = function(_, music_name)
        local st = music_state()
        st.name = H.string(music_name, 'PlayMusic')
        st.playing = true
        st.thematic = false
        st.position_ms = 0
        st.from_ms = 0
    end
    common.PlayMusicEx = function(_, music_name, from_msecs, fadein_msecs)
        local st = music_state()
        st.name = H.string(music_name, 'PlayMusicEx')
        st.playing = true
        st.thematic = false
        st.from_ms = H.integer(from_msecs, 'PlayMusicEx')
        st.position_ms = st.from_ms
        H.integer(fadein_msecs, 'PlayMusicEx')
    end
    common.StopMusic = function(_, fade_out)
        local st = music_state()
        st.playing = false
        H.boolean(fade_out, 'StopMusic', false)
    end
    common.ResumeMusic = function()
        music_state().playing = true
    end
    common.SetMusicVolume = function(_, volume)
        music_state().volume = H.integer(volume, 'SetMusicVolume')
    end
    common.SetMusicPlayPosition = function(_, millisecs)
        local st = music_state()
        st.position_ms = H.integer(millisecs, 'SetMusicPlayPosition')
    end
    common.SetThematicMusicPlayPosition = function(_, millisecs)
        local st = music_state()
        st.position_ms = H.integer(millisecs, 'SetThematicMusicPlayPosition')
    end
    common.PlayThematicMusic = function(_, music_file_name)
        local st = music_state()
        st.name = H.string(music_file_name, 'PlayThematicMusic')
        st.playing = true
        st.thematic = true
        st.from_ms = 0
        st.position_ms = 0
    end
    common.PlayThematicMusicEx = function(_, music_file_name, from_msecs)
        local st = music_state()
        st.name = H.string(music_file_name, 'PlayThematicMusicEx')
        st.playing = true
        st.thematic = true
        st.from_ms = H.integer(from_msecs, 'PlayThematicMusicEx')
        st.position_ms = st.from_ms
    end
    common.EndThematicMusic = function()
        local st = music_state()
        st.thematic = false
        st.playing = false
    end
    common.ClearMapMusic = function()
        local st = music_state()
        st.map_music = nil
        st.name = ''
        st.playing = false
    end
    common.SetMapMusic = function(_, music_name, random, index)
        local st = music_state()
        st.map_music = {
            name = H.string(music_name, 'SetMapMusic'),
            random = H.boolean(random, 'SetMapMusic'),
            index = H.integer(index, 'SetMapMusic'),
        }
    end

    -------------------------------------------------------------------
    -- 地面纹理（ubersplat）
    -------------------------------------------------------------------
    common.CreateUbersplat = function(_, x, y, name, red, green, blue, alpha,
                                      force_paused, no_birth_time)
        local splat = ctx.handle:create('ubersplat', {})
        local rec = ctx.handle:rec_of(splat)
        local st = make_color_fields_state(ctx, rec.id, 255)
        rec.state = st
        st.x = H.real(x, 'CreateUbersplat')
        st.y = H.real(y, 'CreateUbersplat')
        st.name = H.string(name, 'CreateUbersplat')
        st.color = color_state(red, green, blue, alpha, 'CreateUbersplat')
        st.paused = H.boolean(force_paused, 'CreateUbersplat')
        st.no_birth_time = H.boolean(no_birth_time, 'CreateUbersplat')
        st.shown = true
        st.render = true
        st.render_always = false
        st.finished = false
        return splat
    end
    common.DestroyUbersplat = function(_, which_splat)
        H.state(ctx, which_splat, 'ubersplat', 'DestroyUbersplat')
        ctx.handle:destroy(which_splat, 'DestroyUbersplat')
    end
    common.SetUbersplatRender = function(_, which_splat, flag)
        H.state(ctx, which_splat, 'ubersplat', 'SetUbersplatRender').render =
            H.boolean(flag, 'SetUbersplatRender')
    end
    common.SetUbersplatRenderAlways = function(_, which_splat, flag)
        H.state(ctx, which_splat, 'ubersplat', 'SetUbersplatRenderAlways').render_always =
            H.boolean(flag, 'SetUbersplatRenderAlways')
    end
    common.ShowUbersplat = function(_, which_splat, flag)
        H.state(ctx, which_splat, 'ubersplat', 'ShowUbersplat').shown =
            H.boolean(flag, 'ShowUbersplat')
    end
    common.ResetUbersplat = function(_, which_splat)
        local st = H.state(ctx, which_splat, 'ubersplat', 'ResetUbersplat')
        st.finished = false
        st.shown = true
    end
    common.FinishUbersplat = function(_, which_splat)
        H.state(ctx, which_splat, 'ubersplat', 'FinishUbersplat').finished = true
    end

    -------------------------------------------------------------------
    -- 闪电（lightning）
    -- 颜色分量为 0.0..1.0 的浮点数；默认白色不透明。
    -------------------------------------------------------------------
    local function lightning_color(r, g, b, a)
        return { r = r, g = g, b = b, a = a }
    end
    common.AddLightning = function(_, code_name, check_visibility, x1, y1, x2, y2)
        local bolt = ctx.handle:create('lightning', {})
        local rec = ctx.handle:rec_of(bolt)
        local st = make_color_fields_state(ctx, rec.id, 1.0)
        rec.state = st
        st.code = H.string(code_name, 'AddLightning')
        st.check_visibility = H.boolean(check_visibility, 'AddLightning')
        st.x1 = H.real(x1, 'AddLightning')
        st.y1 = H.real(y1, 'AddLightning')
        st.z1 = 0.0
        st.x2 = H.real(x2, 'AddLightning')
        st.y2 = H.real(y2, 'AddLightning')
        st.z2 = 0.0
        st.color = lightning_color(1.0, 1.0, 1.0, 1.0)
        return bolt
    end
    common.AddLightningEx = function(_, code_name, check_visibility, x1, y1, z1, x2, y2, z2)
        local bolt = ctx.handle:create('lightning', {})
        local rec = ctx.handle:rec_of(bolt)
        local st = make_color_fields_state(ctx, rec.id, 1.0)
        rec.state = st
        st.code = H.string(code_name, 'AddLightningEx')
        st.check_visibility = H.boolean(check_visibility, 'AddLightningEx')
        st.x1 = H.real(x1, 'AddLightningEx')
        st.y1 = H.real(y1, 'AddLightningEx')
        st.z1 = H.real(z1, 'AddLightningEx')
        st.x2 = H.real(x2, 'AddLightningEx')
        st.y2 = H.real(y2, 'AddLightningEx')
        st.z2 = H.real(z2, 'AddLightningEx')
        st.color = lightning_color(1.0, 1.0, 1.0, 1.0)
        return bolt
    end
    common.MoveLightning = function(_, which_bolt, check_visibility, x1, y1, x2, y2)
        local st = H.state(ctx, which_bolt, 'lightning', 'MoveLightning')
        st.check_visibility = H.boolean(check_visibility, 'MoveLightning')
        st.x1 = H.real(x1, 'MoveLightning')
        st.y1 = H.real(y1, 'MoveLightning')
        st.x2 = H.real(x2, 'MoveLightning')
        st.y2 = H.real(y2, 'MoveLightning')
        return true
    end
    common.MoveLightningEx = function(_, which_bolt, check_visibility, x1, y1, z1, x2, y2, z2)
        local st = H.state(ctx, which_bolt, 'lightning', 'MoveLightningEx')
        st.check_visibility = H.boolean(check_visibility, 'MoveLightningEx')
        st.x1 = H.real(x1, 'MoveLightningEx')
        st.y1 = H.real(y1, 'MoveLightningEx')
        st.z1 = H.real(z1, 'MoveLightningEx')
        st.x2 = H.real(x2, 'MoveLightningEx')
        st.y2 = H.real(y2, 'MoveLightningEx')
        st.z2 = H.real(z2, 'MoveLightningEx')
        return true
    end
    common.SetLightningColor = function(_, which_bolt, r, g, b, a)
        local st = H.state(ctx, which_bolt, 'lightning', 'SetLightningColor')
        st.color = lightning_color(H.real(r, 'SetLightningColor'), H.real(g, 'SetLightningColor'),
            H.real(b, 'SetLightningColor'), H.real(a, 'SetLightningColor'))
        return true
    end
    common.GetLightningColorA = function(_, which_bolt)
        return H.state(ctx, which_bolt, 'lightning', 'GetLightningColorA').color.a
    end
    common.GetLightningColorB = function(_, which_bolt)
        return H.state(ctx, which_bolt, 'lightning', 'GetLightningColorB').color.b
    end
    common.GetLightningColorG = function(_, which_bolt)
        return H.state(ctx, which_bolt, 'lightning', 'GetLightningColorG').color.g
    end
    common.GetLightningColorR = function(_, which_bolt)
        return H.state(ctx, which_bolt, 'lightning', 'GetLightningColorR').color.r
    end
    common.DestroyLightning = function(_, which_bolt)
        H.state(ctx, which_bolt, 'lightning', 'DestroyLightning')
        ctx.handle:destroy(which_bolt, 'DestroyLightning')
        return true
    end

    -------------------------------------------------------------------
    -- 天气（weathereffect）
    -- 真实魔兽创建时默认关闭，需要 EnableWeatherEffect(effect, true)；
    -- 区域用 rect 的拷贝保存，之后可以 RemoveRect 而不影响天气效果状态。
    -------------------------------------------------------------------
    common.AddWeatherEffect = function(_, where, effect_id)
        local rect_state = H.state(ctx, where, 'rect', 'AddWeatherEffect')
        local effect = ctx.handle:create('weathereffect', {
            rect = where,
            bounds = {
                minx = rect_state.minx,
                miny = rect_state.miny,
                maxx = rect_state.maxx,
                maxy = rect_state.maxy,
            },
            effect_id = H.integer(effect_id, 'AddWeatherEffect'),
        })
        local rec = ctx.handle:rec_of(effect)
        local vm = ctx.handle.vm
        local state = rec.state
        vm:obj_set_field(rec.id, 'enabled', false)
        setmetatable(state, {
            __index = function(t, key)
                if key == 'enabled' then return vm:obj_get_field(rec.id, 'enabled') end
                return rawget(t, key)
            end,
            __newindex = function(t, key, value)
                if key == 'enabled' then
                    vm:obj_set_field(rec.id, 'enabled', value and true or false)
                    return
                end
                rawset(t, key, value)
            end,
        })
        return effect
    end
    common.RemoveWeatherEffect = function(_, which_effect)
        H.state(ctx, which_effect, 'weathereffect', 'RemoveWeatherEffect')
        ctx.handle:destroy(which_effect, 'RemoveWeatherEffect')
    end
    common.EnableWeatherEffect = function(_, which_effect, enable)
        H.state(ctx, which_effect, 'weathereffect', 'EnableWeatherEffect').enabled =
            H.boolean(enable, 'EnableWeatherEffect')
    end

    -------------------------------------------------------------------
    -- 雾（fogmodifier）
    -- 真实魔兽：CreateFogModifier* 创建后需要 FogModifierStart 才生效；
    -- 本地只保存“是否正在运行”，不改变 IsLocationFoggedToPlayer 等查询结果。
    -------------------------------------------------------------------
    local function new_fog_modifier(player, fog_state, kind, fields, where)
        local pst = player_state_of(ctx, player, where)
        fields.player = player
        fields.player_id = pst.index
        fields.fog_state = H.integer(fog_state, where)
        fields.kind = kind
        local modifier = ctx.handle:create('fogmodifier', fields)
        local rec = ctx.handle:rec_of(modifier)
        local vm = ctx.handle.vm
        local state = rec.state
        vm:obj_set_field(rec.id, 'running', false)
        setmetatable(state, {
            __index = function(t, key)
                if key == 'running' then return vm:obj_get_field(rec.id, 'running') end
                return rawget(t, key)
            end,
            __newindex = function(t, key, value)
                if key == 'running' then
                    vm:obj_set_field(rec.id, 'running', value and true or false)
                    return
                end
                rawset(t, key, value)
            end,
        })
        return modifier
    end
    common.CreateFogModifierRect = function(_, for_which_player, which_state, where,
                                            use_shared_vision, after_units)
        local rect_state = H.state(ctx, where, 'rect', 'CreateFogModifierRect')
        return new_fog_modifier(for_which_player, which_state, 'rect', {
            bounds = {
                minx = rect_state.minx,
                miny = rect_state.miny,
                maxx = rect_state.maxx,
                maxy = rect_state.maxy,
            },
            use_shared_vision = H.boolean(use_shared_vision, 'CreateFogModifierRect'),
            after_units = H.boolean(after_units, 'CreateFogModifierRect'),
        }, 'CreateFogModifierRect')
    end
    common.CreateFogModifierRadius = function(_, for_which_player, which_state, centerx,
                                              center_y, radius, use_shared_vision, after_units)
        return new_fog_modifier(for_which_player, which_state, 'radius', {
            x = H.real(centerx, 'CreateFogModifierRadius'),
            y = H.real(center_y, 'CreateFogModifierRadius'),
            radius = H.real(radius, 'CreateFogModifierRadius'),
            use_shared_vision = H.boolean(use_shared_vision, 'CreateFogModifierRadius'),
            after_units = H.boolean(after_units, 'CreateFogModifierRadius'),
        }, 'CreateFogModifierRadius')
    end
    common.CreateFogModifierRadiusLoc = function(_, for_which_player, which_state, center,
                                                 radius, use_shared_vision, after_units)
        local loc = H.state(ctx, center, 'location', 'CreateFogModifierRadiusLoc')
        return new_fog_modifier(for_which_player, which_state, 'radiusloc', {
            x = loc.x,
            y = loc.y,
            radius = H.real(radius, 'CreateFogModifierRadiusLoc'),
            use_shared_vision = H.boolean(use_shared_vision, 'CreateFogModifierRadiusLoc'),
            after_units = H.boolean(after_units, 'CreateFogModifierRadiusLoc'),
        }, 'CreateFogModifierRadiusLoc')
    end
    common.DestroyFogModifier = function(_, which_fog_modifier)
        H.state(ctx, which_fog_modifier, 'fogmodifier', 'DestroyFogModifier')
        ctx.handle:destroy(which_fog_modifier, 'DestroyFogModifier')
    end
    common.FogModifierStart = function(_, which_fog_modifier)
        H.state(ctx, which_fog_modifier, 'fogmodifier', 'FogModifierStart').running = true
    end
    common.FogModifierStop = function(_, which_fog_modifier)
        H.state(ctx, which_fog_modifier, 'fogmodifier', 'FogModifierStop').running = false
    end

    -------------------------------------------------------------------
    -- 计时器窗口（timerdialog）
    -- 真实魔兽：CreateTimerDialog 创建的窗口默认隐藏、标题为“剩余时间”，
    -- timer 传 nil 也能创建（但永远不显示时间）；SetRealTimeRemaining 之后
    -- 计时器窗口与 timer 解耦。本地照此保存状态。
    -------------------------------------------------------------------
    common.CreateTimerDialog = function(_, timer)
        local timer_proxy = H.opt_handle(ctx, timer, 'timer', 'CreateTimerDialog')
        local dialog = ctx.handle:create('timerdialog', {})
        local rec = ctx.handle:rec_of(dialog)
        rec.state = make_timerdialog_state(ctx, rec.id, timer_proxy)
        return dialog
    end
    common.DestroyTimerDialog = function(_, which_dialog)
        H.state(ctx, which_dialog, 'timerdialog', 'DestroyTimerDialog')
        ctx.handle:destroy(which_dialog, 'DestroyTimerDialog')
    end
    common.TimerDialogSetTitle = function(_, which_dialog, title)
        H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogSetTitle').title =
            H.string(title, 'TimerDialogSetTitle')
    end
    common.TimerDialogSetTitleColor = function(_, which_dialog, red, green, blue, alpha)
        H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogSetTitleColor').title_color =
            color_state(red, green, blue, alpha, 'TimerDialogSetTitleColor')
    end
    common.TimerDialogSetTimeColor = function(_, which_dialog, red, green, blue, alpha)
        H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogSetTimeColor').time_color =
            color_state(red, green, blue, alpha, 'TimerDialogSetTimeColor')
    end
    common.TimerDialogSetSpeed = function(_, which_dialog, speed_mult_factor)
        H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogSetSpeed').speed =
            H.real(speed_mult_factor, 'TimerDialogSetSpeed')
    end
    common.TimerDialogSetRealTimeRemaining = function(_, which_dialog, time_remaining)
        local st = H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogSetRealTimeRemaining')
        st.real_time_remaining = H.real(time_remaining, 'TimerDialogSetRealTimeRemaining')
        st.decoupled = true
    end
    common.TimerDialogDisplay = function(_, which_dialog, display)
        H.state(ctx, which_dialog, 'timerdialog', 'TimerDialogDisplay').shown =
            H.boolean(display, 'TimerDialogDisplay')
    end
    common.IsTimerDialogDisplayed = function(_, which_dialog)
        return H.state(ctx, which_dialog, 'timerdialog', 'IsTimerDialogDisplayed').shown
    end

    -------------------------------------------------------------------
    -- 文本输出
    -- 本地不画在屏幕上，用 ctx:message 记录（报告中可通过 ctx.messages 查看）：
    --   DisplayTextToPlayer        -> kind = 'display'
    --   DisplayTimedTextToPlayer   -> kind = 'display'（extra.duration）
    --   DisplayTimedTextFromPlayer -> kind = 'display'（把第一个 %s 换成玩家名）
    --   DisplayTextToForce         -> kind = 'force_display'（force 里每个玩家一条）
    --   player 允许为 nil（本地宽容处理，只记录一次）。
    -------------------------------------------------------------------
    common.DisplayTextToPlayer = function(_, to_player, x, y, message)
        local player = H.opt_handle(ctx, to_player, 'player', 'DisplayTextToPlayer')
        ctx:message('display', player, H.string(message, 'DisplayTextToPlayer'), {
            x = H.real(x, 'DisplayTextToPlayer'),
            y = H.real(y, 'DisplayTextToPlayer'),
        })
    end
    common.DisplayTimedTextToPlayer = function(_, to_player, x, y, duration, message)
        local player = H.opt_handle(ctx, to_player, 'player', 'DisplayTimedTextToPlayer')
        ctx:message('display', player, H.string(message, 'DisplayTimedTextToPlayer'), {
            x = H.real(x, 'DisplayTimedTextToPlayer'),
            y = H.real(y, 'DisplayTimedTextToPlayer'),
            duration = H.real(duration, 'DisplayTimedTextToPlayer'),
        })
    end
    common.DisplayTimedTextFromPlayer = function(_, to_player, x, y, duration, message)
        local player = H.opt_handle(ctx, to_player, 'player', 'DisplayTimedTextFromPlayer')
        local text = H.string(message, 'DisplayTimedTextFromPlayer')
        local player_name
        if player then
            local pst = ctx:player_state(player)
            player_name = pst and pst.name
        end
        if player_name then
            -- 真实魔兽只替换第一个 %s，其余 %s 行为未定义；本地只替换第一个
            text = text:gsub('%%s', function() return player_name end, 1)
        end
        ctx:message('display', nil, text, {
            from = player,
            x = H.real(x, 'DisplayTimedTextFromPlayer'),
            y = H.real(y, 'DisplayTimedTextFromPlayer'),
            duration = H.real(duration, 'DisplayTimedTextFromPlayer'),
        })
    end
    common.ClearTextMessages = function()
        -- 真实魔兽清掉的是屏幕上的触发消息，消息历史仍保留。
        -- 本地的 ctx.messages 相当于消息历史，因此只记录“清屏时间”，不删除记录。
        ctx.game.text_messages_cleared = ctx.sched.now
    end
    common.DisplayLoadDialog = function()
        ctx.game.load_dialog_requested = true
        ctx:message('ui', nil, '显示读取进度对话框（本地虚拟机不渲染界面）')
    end

    -------------------------------------------------------------------
    -- 电影滤镜（cinefilter）
    -- 真实魔兽：DisplayCineFilter(true) 全屏显示最近一次设置的滤镜；
    -- 本地只把参数记录到 ctx.game.cine_filter。
    -------------------------------------------------------------------
    local function cine_filter_state()
        local g = ctx.game
        if not g.cine_filter then
            g.cine_filter = make_cine_filter_state_proxy(ctx)
        end
        return g.cine_filter
    end

    common.DisplayCineFilter = function(_, flag)
        cine_filter_state().shown = H.boolean(flag, 'DisplayCineFilter')
    end
    common.IsCineFilterDisplayed = function()
        return cine_filter_state().shown
    end
    common.SetCineFilterTexture = function(_, filename)
        cine_filter_state().texture = H.string(filename, 'SetCineFilterTexture')
    end
    common.SetCineFilterBlendMode = function(_, which_mode)
        cine_filter_state().blend_mode = H.integer(which_mode, 'SetCineFilterBlendMode')
    end
    common.SetCineFilterTexMapFlags = function(_, which_flags)
        cine_filter_state().tex_flags = H.integer(which_flags, 'SetCineFilterTexMapFlags')
    end
    common.SetCineFilterDuration = function(_, duration)
        cine_filter_state().duration = H.real(duration, 'SetCineFilterDuration')
    end
    common.SetCineFilterStartColor = function(_, red, green, blue, alpha)
        cine_filter_state().start_color = color_state(red, green, blue, alpha,
            'SetCineFilterStartColor')
    end
    common.SetCineFilterEndColor = function(_, red, green, blue, alpha)
        cine_filter_state().end_color = color_state(red, green, blue, alpha,
            'SetCineFilterEndColor')
    end
    common.SetCineFilterStartUV = function(_, minu, minv, maxu, maxv)
        cine_filter_state().start_uv = {
            H.real(minu, 'SetCineFilterStartUV'),
            H.real(minv, 'SetCineFilterStartUV'),
            H.real(maxu, 'SetCineFilterStartUV'),
            H.real(maxv, 'SetCineFilterStartUV'),
        }
    end
    common.SetCineFilterEndUV = function(_, minu, minv, maxu, maxv)
        cine_filter_state().end_uv = {
            H.real(minu, 'SetCineFilterEndUV'),
            H.real(minv, 'SetCineFilterEndUV'),
            H.real(maxu, 'SetCineFilterEndUV'),
            H.real(maxv, 'SetCineFilterEndUV'),
        }
    end
    common.ForceCinematicSubtitles = function(_, flag)
        local value = H.boolean(flag, 'ForceCinematicSubtitles')
        ctx.game.cinematic_subtitles = value
        ctx.handle.vm:obj_set_field(0xFFFF0009, 'cinematic_subtitles', value)
    end

    -------------------------------------------------------------------
    -- 注册
    -------------------------------------------------------------------
    -- DisplayTextToForce / DisplayTimedTextToForce 在 data/api_db.lua 里归到 jass.code
    -- （真实魔兽里它们是 common.j 原生函数，本项目的数据库把这两个名字放进了 jass.code，
    --  按契约“只注册数据库里真实存在的名字”，这里注册到 jass.code）。
    local code_extra = {
        DisplayTextToForce = function(_, which_force, message)
            local text = H.string(message, 'DisplayTextToForce')
            local players = force_player_indices(ctx, which_force)
            if not players or #players == 0 then
                -- force 为空/无效（例如 CreateForce 未实现返回 nil）：记录一次，避免消息静默丢失
                ctx:message('force_display', nil, text)
                return
            end
            for _, index in ipairs(players) do
                ctx:message('force_display', ctx:player(index), text)
            end
        end,
        DisplayTimedTextToForce = function(_, which_force, duration, message)
            local text = H.string(message, 'DisplayTimedTextToForce')
            local duration_value = H.real(duration, 'DisplayTimedTextToForce')
            local players = force_player_indices(ctx, which_force)
            if not players or #players == 0 then
                ctx:message('force_display', nil, text, { duration = duration_value })
                return
            end
            for _, index in ipairs(players) do
                ctx:message('force_display', ctx:player(index), text, { duration = duration_value })
            end
        end,
    }

    api:impls_table('jass.common', common)
    api:impls_table('jass.code', code_extra)

    -- 导出本模块实际注册的函数名（供自测脚本核对覆盖范围；不参与运行时逻辑）
    local names = {}
    for name in pairs(common) do names[#names + 1] = name end
    for name in pairs(code_extra) do names[#names + 1] = name end
    table.sort(names)
    R.names = names
    R.names_by_module = {}
    for name in pairs(common) do R.names_by_module[name] = 'jass.common' end
    for name in pairs(code_extra) do R.names_by_module[name] = 'jass.code' end
    -- 全局 UI 状态（音乐/电影滤镜）使用固定状态 id；在安装时就创建代理，
    -- 这样 JASS bridge 直接写 VM 字段后，ctx.game.music / cine_filter 也能立即读取。
    if not ctx.game.music then ctx.game.music = make_music_state_proxy(ctx) end
    if not ctx.game.cine_filter then ctx.game.cine_filter = make_cine_filter_state_proxy(ctx) end
    ctx.handle.vm:obj_set_field(MULTIBOARD_SUPPRESS_ID, 'suppressed', false)
    return common
end

return R
