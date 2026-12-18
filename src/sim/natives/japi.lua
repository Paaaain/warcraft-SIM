-- sim/natives/japi.lua — jass.japi 平台接口：帧 / 简化帧 / 鼠标键盘 / 平台扩展
--
-- 真实魔兽里 jass.japi 由平台插件（11 平台、KK、DZ、Merkava 等）在 C 层实现：
--   * 帧 / 简化帧 / 命令按钮是游戏 UI 对象，元数据里是 `frame` 句柄类型；
--   * 大量 Set*/Get* 直接读写控件属性（文本、贴图、坐标、可见性、脚本回调）；
--   * 单位 / 技能 / 物品 / 特效扩展接口是内存数据编辑（EX* / Set*Field*）；
--   * 鼠标键盘火焰（DzGetMouseX / DzIsKeyDown 等）直接查询 Windows 输入状态。
--
-- 本地虚拟机没有渲染层、没有 C 内存，本模块的策略是：
--   1. 帧类句柄用 ctx.handle:create('frame', state) 建模，所有属性存在句柄 state 里，
--      Set 过之后 Get 能读回真实值（文本/尺寸/坐标/颜色/脚本回调/绑定的父控件等）；
--   2. 鼠标键盘/窗口/聊天按“可写输入状态”建模：宿主或测试可写 ctx.japi.input 注入输入，
--      Get 类接口返回注入值，默认 0 / false / 空字符串；
--   3. 技能/物品/单位/特效的数据编辑按“按 key 记忆”建模，Set 后 Get 可读回；
--   4. 无法离线实现的（网络、内存地址、BLP 裁剪、Excel、FPS 解锁等）注册为明确的
--      默认实现：返回合理默认值并在首次调用时 ctx:log('debug', ...) 记一笔，绝不 error。
--
-- 与真实平台的差异集中写在文件末尾。Lua 5.3（无 bit 库，使用位运算符）。

local R = {}

-------------------------------------------------------------------------------
-- 纯 Lua MD5（japi.md5 在热重载/文件校验里被大量调用）
--   只在模块加载时用 math.sin 生成 K 表；地图脚本改写 math.* 不影响这里。
-------------------------------------------------------------------------------
local MD5_S = {
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
}

local MD5_K = {}
do
    local sin, abs, floor = math.sin, math.abs, math.floor
    for i = 1, 64 do
        MD5_K[i] = floor(abs(sin(i)) * 0x100000000) & 0xFFFFFFFF
    end
end

local function md5_left_rotate(value, count)
    return ((value << count) | (value >> (32 - count))) & 0xFFFFFFFF
end

--- 计算字符串 MD5，返回 32 位小写十六进制（与真实 japi.md5 一致）
---@param text string
---@return string
local function md5_sum(text)
    text = tostring(text or '')
    local length = #text
    local bit_length = length * 8
    local padding = (55 - length % 64) % 64
    local message = text .. string.char(0x80) .. string.rep('\0', padding)
        .. string.pack('<I8', bit_length)

    local a0, b0, c0, d0 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476
    for chunk = 1, #message, 64 do
        local words = {}
        for index = 0, 15 do
            words[index] = string.unpack('<I4', message, chunk + index * 4)
        end
        local a, b, c, d = a0, b0, c0, d0
        for index = 0, 63 do
            local f, g
            if index < 16 then
                f = (b & c) | (~b & d)
                g = index
            elseif index < 32 then
                f = (d & b) | (~d & c)
                g = (5 * index + 1) % 16
            elseif index < 48 then
                f = b ~ c ~ d
                g = (3 * index + 5) % 16
            else
                f = c ~ (b | ~d)
                g = (7 * index) % 16
            end
            f = (f + a + MD5_K[index + 1] + words[g]) & 0xFFFFFFFF
            a = d
            d = c
            c = b
            b = (b + md5_left_rotate(f, MD5_S[index + 1])) & 0xFFFFFFFF
        end
        a0 = (a0 + a) & 0xFFFFFFFF
        b0 = (b0 + b) & 0xFFFFFFFF
        c0 = (c0 + c) & 0xFFFFFFFF
        d0 = (d0 + d) & 0xFFFFFFFF
    end

    local digest = {}
    for _, value in ipairs { a0, b0, c0, d0 } do
        digest[#digest + 1] = string.format('%02x%02x%02x%02x',
            value & 0xFF, (value >> 8) & 0xFF, (value >> 16) & 0xFF, (value >> 24) & 0xFF)
    end
    return table.concat(digest)
end

R.md5 = md5_sum

-------------------------------------------------------------------------------
-- 内建 UI 帧占位表
--   真实游戏里这些控件由 FDF / UI 系统预先生成。本地没有 UI 布局，按需创建占位句柄，
--   让脚本通过 SimpleFrameFindByName / SimpleFontStringFindByName 能拿到“存在的控件”。
--   注意 SimpleReplayPanel 不在此表：它在真实平台只有回放模式才存在，返回 0 更符合语义。
-------------------------------------------------------------------------------
local BUILTIN_FRAMES = {
    -- 简单帧（SIMPLEFRAME）
    ['ResourceBarFrame'] = 'SIMPLEFRAME',
    ['SimpleHeroLevelBar'] = 'SIMPLEFRAME',
    ['SimpleProgressIndicator'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelUnitDetail'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelItemDetail'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconHero'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconAlly'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconDamage'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconArmor'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconLevel'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconRank'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconGold'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconFood'] = 'SIMPLEFRAME',
    ['SimpleInfoPanelIconUpkeep'] = 'SIMPLEFRAME',
    ['SimpleTopCenterResourcesBar'] = 'SIMPLEFRAME',
    ['SimpleBuildTimeIndicator'] = 'SIMPLEFRAME',
    ['SimpleUnitDamageIndicator'] = 'SIMPLEFRAME',
    ['SimpleMessageFrame'] = 'SIMPLEFRAME',
    ['UpperButtonBarChatButton'] = 'SIMPLEFRAME',
    ['UpperButtonBarAlliesButton'] = 'SIMPLEFRAME',
    ['UpperButtonBarMenuButton'] = 'SIMPLEFRAME',
    ['UpperButtonBarQuestsButton'] = 'SIMPLEFRAME',
    -- 字体串（TEXT）
    ['SimpleClassValue'] = 'TEXT',
    ['SimpleNameValue'] = 'TEXT',
    ['ResourceBarGoldText'] = 'TEXT',
    ['ResourceBarLumberText'] = 'TEXT',
    ['ResourceBarSupplyText'] = 'TEXT',
    ['ResourceBarUpkeepText'] = 'TEXT',
    ['InfoPanelIconLabel'] = 'TEXT',
    ['InfoPanelIconValue'] = 'TEXT',
    ['InfoPanelIconHeroStrengthLabel'] = 'TEXT',
    ['InfoPanelIconHeroStrengthValue'] = 'TEXT',
    ['InfoPanelIconHeroAgilityLabel'] = 'TEXT',
    ['InfoPanelIconHeroAgilityValue'] = 'TEXT',
    ['InfoPanelIconHeroIntellectLabel'] = 'TEXT',
    ['InfoPanelIconHeroIntellectValue'] = 'TEXT',
    ['InfoPanelIconAllyTitle'] = 'TEXT',
    ['InfoPanelIconAllyUpkeep'] = 'TEXT',
    ['InfoPanelIconAllyGoldValue'] = 'TEXT',
    ['InfoPanelIconAllyWoodValue'] = 'TEXT',
    ['InfoPanelIconAllyFoodValue'] = 'TEXT',
    -- 贴图（TEXTURE）
    ['InfoPanelIconBackdrop'] = 'TEXTURE',
    ['InfoPanelIconAllyGoldIcon'] = 'TEXTURE',
    ['InfoPanelIconAllyWoodIcon'] = 'TEXTURE',
    ['InfoPanelIconAllyFoodIcon'] = 'TEXTURE',
}

-- 按控件类型自动补出的子控件（真实平台读取 FDF 模板时生成，脚本靠 FrameGetChildlist 遍历）
-- 结构：{ { 类型, children = { ... } }, ... }
local FRAME_CHILD_LAYOUT = {
    BUTTON = {
        { 'BACKDROP' }, { 'BACKDROP' }, { 'BACKDROP' },
    },
    TEXTBUTTON = {
        { 'BACKDROP' }, { 'BACKDROP' }, { 'BACKDROP' }, { 'TEXT' },
    },
    CHECKBOX = {
        { 'BACKDROP' }, { 'BACKDROP' }, { 'BACKDROP' }, { 'HIGHLIGHT' }, { 'HIGHLIGHT' },
    },
    SLIDER = {
        { 'BACKDROP' }, { 'BACKDROP' },
        { 'BUTTON',  children = { { 'BACKDROP' }, { 'BACKDROP' }, { 'HIGHLIGHT' } } },
    },
    EDITBOX = {
        {
            'FRAME',
            children = {
                { 'TEXT' }, { 'TEXT' }, { 'HIGHLIGHT' }, { 'TEXT' }, { 'HIGHLIGHT' },
            }
        },
        { 'TEXT' }, { 'HIGHLIGHT' }, { 'TEXT' },
    },
}

-------------------------------------------------------------------------------
-- 帧子系统
-------------------------------------------------------------------------------
local function install_frames(ctx, api, S, impls)
    local handle = ctx.handle

    local function c_int(v)
        if v == nil then return 0 end
        local n = tonumber(v)
        if not n then return 0 end
        return math.tointeger(n) or math.floor(n)
    end
    local function c_real(v)
        if v == nil then return 0.0 end
        local n = tonumber(v)
        if not n then return 0.0 end
        return n + 0.0
    end
    local function c_bool(v)
        return v == true or v == 1
    end
    local function c_str(v)
        if v == nil then return '' end
        return tostring(v)
    end
    local function id_key(id)
        local n = tonumber(id)
        if not n then return nil end
        local i = math.tointeger(n)
        return i and tostring(i) or tostring(n)
    end

    --- 帧句柄的唯一缓存键。frame 现在是 handle（table 代理），不能再 tonumber(frame)；
    --- 用句柄 id 区分，空值/旧整数入参仍回退到数值键。
    local function frame_key(value)
        local rec = handle:rec_of(value)
        if rec then return tostring(rec.id) end
        return tostring(c_int(value))
    end

    local function log_once(key, text, level)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log(level or 'debug', text)
    end

    --- 取帧 state；null / 已销毁 / 非帧句柄都返回 nil（清理阶段脚本继续操作也不会崩）
    local function frame_state(value, where)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec then
            log_once('bad:' .. where, ('[japi] %s: 参数不是有效句柄，已按空帧处理'):format(where))
            return nil
        end
        if rec.type ~= 'frame' then
            log_once('type:' .. where, ('[japi] %s: 期望 frame 句柄，实际 %s，已按空帧处理'):format(where, rec.type))
            return nil
        end
        if rec.destroyed then
            handle:record_use_after_destroy(rec, where)
            return nil
        end
        return rec.state
    end

    local function frame_of(value, where)
        return frame_state(value, where), value
    end

    --- 建帧：state 保存全部可读写属性；parent 可以是 nil/0
    local function new_frame(kind, parent, name, id, opts)
        opts = opts or {}
        kind = tostring(kind or 'FRAME'):upper()
        local st = {
            kind            = kind,
            name            = (name ~= nil and tostring(name) ~= '') and tostring(name) or nil,
            id              = tonumber(id) and (math.tointeger(tonumber(id)) or tonumber(id)) or 0,
            parent          = nil,
            children        = {},
            named_keys      = {},
            visible         = opts.visible == true,
            enabled         = true,
            focused         = false,
            checked         = false,
            alpha           = 255,
            text            = '',
            texture         = '',
            text_color      = 0xFFFFFFFF,
            vertex_color    = 0xFFFFFFFF,
            width           = 0.0,
            height          = 0.0,
            scale           = 1.0,
            points          = {},
            scripts         = {},
            value           = 0.0,
            min_value       = 0.0,
            max_value       = 100.0,
            step_value      = 1.0,
            text_size_limit = 0,
            align           = 0,
            priority        = 0,
            level           = 1,
            font            = { file = '', height = 0.0, flags = 0 },
            model           = {
                file       = '',
                size       = 0.0,
                speed      = 1.0,
                x          = 0.0,
                y          = 0.0,
                z          = 0.0,
                color      = 0xFFFFFFFF,
                scale      = 1.0,
                animations = {},
            },
            simple          = opts.simple == true,
            messages        = {},
            bound_widget    = nil,
            simple_parent   = nil,
        }
        local h = handle:create('frame', st)
        if parent ~= nil and parent ~= 0 then
            local pst = frame_state(parent, 'CreateFrame:parent')
            if pst then
                st.parent = parent
                pst.children[#pst.children + 1] = h
            end
        end
        if st.name then
            local key = st.name
            S.named[key] = h
            st.named_keys[#st.named_keys + 1] = key
            local kid = id_key(st.id)
            if kid then
                local key2 = st.name .. '#' .. kid
                S.named[key2] = h
                st.named_keys[#st.named_keys + 1] = key2
            end
        end
        return h, st
    end

    local function add_children(parent_h, layout)
        if not layout then return end
        for _, spec in ipairs(layout) do
            local child_h = new_frame(spec[1], parent_h, nil, 0)
            if spec.children then add_children(child_h, spec.children) end
        end
    end

    --- 销毁帧（连同子控件；真实 DestroyFrame 也是这个语义）
    local function destroy_frame_tree(frame_h, where)
        local st = frame_state(frame_h, where)
        if not st then return end
        -- 1) 先销毁子控件（复制列表，避免边迭代边改）
        local children = {}
        for i, child in ipairs(st.children) do children[i] = child end
        st.children = {}
        for _, child in ipairs(children) do destroy_frame_tree(child, where) end
        -- 2) 从父控件列表移除
        if st.parent ~= nil then
            local pst = frame_state(st.parent, where)
            if pst then
                for i = #pst.children, 1, -1 do
                    if pst.children[i] == frame_h then table.remove(pst.children, i) end
                end
            end
        end
        -- 3) 清理名字索引 / UI 缓存
        for _, key in ipairs(st.named_keys or {}) do
            if S.named[key] == frame_h then S.named[key] = nil end
        end
        for key, h in pairs(S.ui) do
            if h == frame_h then S.ui[key] = nil end
        end
        -- 4) 丢弃回调，避免悬挂引用
        st.scripts = {}
        st.messages = {}
        handle:destroy(frame_h, where)
    end

    --- 内建 / 缓存 UI 帧：key 相同就复用
    local function ui_frame(key, kind, parent)
        local existing = S.ui[key]
        if existing ~= nil and handle:is_valid(existing) then return existing end
        local h = new_frame(kind or 'FRAME', parent, key, 0, { visible = true })
        S.ui[key] = h
        return h
    end

    local function game_ui()
        return ui_frame('GameUI', 'FRAME', nil)
    end

    local function ui_indexed(prefix, index, kind)
        return ui_frame(prefix .. '#' .. tostring(c_int(index)), kind or 'FRAME', game_ui())
    end

    local function find_frame(name, id)
        name = tostring(name or '')
        if name == '' then return 0 end
        local h
        local kid = id_key(id)
        if kid then h = S.named[name .. '#' .. kid] end
        h = h or S.named[name]
        if h ~= nil and handle:is_valid(h) then return h end
        return 0
    end

    --- 查找内建 UI 控件；第一次访问时创建占位句柄
    local function builtin_find(name, id)
        name = tostring(name or '')
        local h = find_frame(name, id)
        if h ~= 0 then return h end
        local kind = BUILTIN_FRAMES[name]
        if not kind then return 0 end
        h = new_frame(kind, game_ui(), name, id, { visible = true })
        return h
    end

    local function create_frame(kind, parent, name, id, populate)
        local h, st = new_frame(kind, parent, name, id)
        if populate then add_children(h, FRAME_CHILD_LAYOUT[st.kind]) end
        return h
    end

    ---------------------------------------------------------------------------
    -- create / destroy / find
    ---------------------------------------------------------------------------
    impls.CreateFrame = function(_, frame_type, parent, id)
        return create_frame(frame_type, parent, nil, id, true)
    end
    impls.CreateFrameByTagName = function(_, frame_type, name, parent, template, id)
        -- template（FDF 模板名）本地不解析，只按控件类型补出真实平台会自带的子控件
        return create_frame(frame_type, parent, name, id, true)
    end
    impls.CreateSimpleFrame = function(_, class_name, parent, id)
        local kid = id_key(id) or '0'
        local h = new_frame('SIMPLEFRAME', parent, class_name, id, { simple = true, visible = true })
        -- 真实平台会在 simple frame 下生成一个背景 BACKDROP，脚本通过
        -- FrameFindByName('simpleBackdrop(N)') 取它来设置贴图/大小
        new_frame('BACKDROP', h, 'simpleBackdrop(' .. kid .. ')', id)
        return h
    end
    impls.CreateCommandButton = function()
        return create_frame('COMMANDBUTTON', nil, nil, 0, true)
    end
    impls.DzCreateCommandButton = function(_, parent, icon, name, desc)
        local h = create_frame('COMMANDBUTTON', parent, nil, 0, true)
        local st = frame_state(h, 'DzCreateCommandButton')
        if st then
            st.texture = c_str(icon)
            st.text = c_str(name)
            st.tooltip_text = c_str(desc)
        end
        return h
    end
    impls.DestroyFrame = function(_, frame)
        destroy_frame_tree(frame, 'DestroyFrame')
    end
    impls.DestroySimpleFrame = function(_, frame)
        destroy_frame_tree(frame, 'DestroySimpleFrame')
    end
    impls.DestroyCommandButton = function(_, frame)
        destroy_frame_tree(frame, 'DestroyCommandButton')
    end
    -- CommandButton 系列（KK / Dz 两套命名）：按钮外观属性记忆，点击只记录不派发
    impls.CommandButtonClick = function(_, button, mouse_type)
        log_once('command_button_click',
            '[japi] CommandButtonClick: 本地只记录点击，不派发命令按钮事件')
        S.last_command_button_click = { button = button, mouse_type = c_int(mouse_type) }
    end
    impls.KKCommandButtonClick = impls.CommandButtonClick
    impls.KKCreateCommandButton = function()
        return create_frame('COMMANDBUTTON', nil, nil, 0, true)
    end
    impls.KKDestroyCommandButton = function(_, frame)
        destroy_frame_tree(frame, 'KKDestroyCommandButton')
    end
    impls.KKCommandButtonGetAbilityId = function() return 0 end
    impls.KKCommandButtonGetOrderId = function() return 0 end
    impls.KKCommandGetCooldownModel = function() return 0 end
    impls.KKCommandSetCooldownModelSize = function(_, frame, size) end
    impls.KKCommandSetCooldownModelSize2 = function(_, frame, width, height) end
    impls.KKCommandTargetClick = function() return false end
    impls.KKCommandTerrainClick = function() return false end
    impls.KKSetCommandUnitAbility = function() end
    impls.SetCommandUnitAbility = function() end
    impls.DzSetCommandButtonHotkeyBackground = function(_, path)
        S.command_button_hotkey_bg = c_str(path)
    end
    impls.DzSetCommandButtonShowCooldown = function(_, show_ability, show_item)
        S.command_button_show_cooldown = { c_bool(show_ability), c_bool(show_item) }
    end
    impls.DzSetCommandButtonShowHotkey = function(_, show_ability, show_item)
        S.command_button_show_hotkey = { c_bool(show_ability), c_bool(show_item) }
    end
    impls.FrameFindByName = function(_, name, id)
        return find_frame(name, id)
    end
    impls.SimpleFrameFindByName = function(_, name, id)
        return builtin_find(name, id)
    end
    impls.SimpleFontStringFindByName = function(_, name, id)
        return builtin_find(name, id)
    end
    impls.SimpleTextureFindByName = function(_, name, id)
        return builtin_find(name, id)
    end
    impls.DzSimpleFrameFindByName = impls.SimpleFrameFindByName
    impls.DzSimpleFontStringFindByName = impls.SimpleFontStringFindByName
    impls.DzSimpleTextureFindByName = impls.SimpleTextureFindByName

    ---------------------------------------------------------------------------
    -- 子控件 / 父子关系
    ---------------------------------------------------------------------------
    impls.FrameGetChilds = function(_, frame, child)
        local st = frame_state(frame, 'FrameGetChilds')
        if not st then return 0 end
        local children = st.children
        if child == nil or child == 0 then
            return children[1] or 0
        end
        for i = 1, #children do
            if children[i] == child then return children[i + 1] or 0 end
        end
        return 0
    end
    impls.DzFrameGetChild = function(_, frame, index)
        local st = frame_state(frame, 'DzFrameGetChild')
        if not st then return 0 end
        return st.children[c_int(index) + 1] or 0
    end
    impls.DzFrameGetChildrenCount = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetChildrenCount')
        if not st then return 0 end
        return #st.children
    end
    impls.FrameGetParent = function(_, frame)
        local st = frame_state(frame, 'FrameGetParent')
        if not st or st.parent == nil then return 0 end
        if not handle:is_valid(st.parent) then return 0 end
        return st.parent
    end
    local function reparent(frame, parent, where)
        local st = frame_state(frame, where)
        if not st then return end
        if parent == frame then return end -- 防止把控件设为自己的父控件
        local new_parent = nil
        if parent ~= nil and parent ~= 0 then
            if frame_state(parent, where) then new_parent = parent end
        end
        if st.parent ~= nil then
            local old = frame_state(st.parent, where)
            if old then
                for i = #old.children, 1, -1 do
                    if old.children[i] == frame then table.remove(old.children, i) end
                end
            end
        end
        st.parent = new_parent
        if new_parent ~= nil then
            local pst = frame_state(new_parent, where)
            if pst then pst.children[#pst.children + 1] = frame end
        end
    end
    impls.FrameSetParent = function(_, frame, parent) reparent(frame, parent, 'FrameSetParent') end
    impls.FrameSetSimpleParent = function(_, frame, parent)
        local st = frame_state(frame, 'FrameSetSimpleParent')
        if not st then return end
        st.simple_parent = (parent ~= nil and parent ~= 0) and parent or nil
    end
    impls.FrameGetSimpleParent = function(_, frame)
        local st = frame_state(frame, 'FrameGetSimpleParent')
        return st and st.simple_parent or 0
    end
    impls.FrameSimpleBindFrame = function(_, frame, target)
        local st = frame_state(frame, 'FrameSimpleBindFrame')
        if not st then return 0 end
        if target ~= nil and target ~= 0 and frame_state(target, 'FrameSimpleBindFrame') then
            st.simple_parent = target
            return target
        end
        return 0
    end
    impls.FrameSimpleUnBindFrame = function(_, frame)
        local st = frame_state(frame, 'FrameSimpleUnBindFrame')
        if not st then return 0 end
        local old = st.simple_parent
        st.simple_parent = nil
        return old or 0
    end
    impls.DzFrameSetNameContext = function(_, frame, name, context)
        local st = frame_state(frame, 'DzFrameSetNameContext')
        if not st then return end
        if name ~= nil then st.name = c_str(name) end
        st.context = c_int(context)
    end
    impls.DzFrameGetContext = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetContext')
        return st and st.context or 0
    end

    ---------------------------------------------------------------------------
    -- 位置 / 尺寸 / 显示
    ---------------------------------------------------------------------------
    impls.FrameSetPoint = function(_, frame, point, relative_frame, relative_point, x, y)
        local st = frame_state(frame, 'FrameSetPoint')
        if not st then return end
        st.points[#st.points + 1] = {
            point = c_int(point),
            relative_frame = (relative_frame ~= nil and relative_frame ~= 0) and relative_frame or nil,
            relative_point = c_int(relative_point),
            x = c_real(x),
            y = c_real(y),
        }
        st.point = st.points[#st.points]
    end
    impls.FrameSetAbsolutePoint = function(_, frame, point, x, y)
        local st = frame_state(frame, 'FrameSetAbsolutePoint')
        if not st then return end
        st.points[#st.points + 1] = { point = c_int(point), x = c_real(x), y = c_real(y), absolute = true }
        st.point = st.points[#st.points]
    end
    impls.FrameSetAllPoints = function(_, frame, relative_frame)
        local st = frame_state(frame, 'FrameSetAllPoints')
        if not st then return end
        st.points = { { all_points = true, relative_frame = relative_frame } }
        st.point = st.points[1]
    end
    impls.DzFrameSetAllPoints = function(_, frame, relative_frame)
        impls.FrameSetAllPoints(_, frame, relative_frame)
        return true
    end
    impls.FrameClearAllPoints = function(_, frame)
        local st = frame_state(frame, 'FrameClearAllPoints')
        if not st then return end
        st.points = {}
        st.point = nil
    end
    impls.FrameSetSize = function(_, frame, w, h)
        local st = frame_state(frame, 'FrameSetSize')
        if not st then return end
        st.width = c_real(w)
        st.height = c_real(h)
    end
    impls.FrameSetWidth = function(_, frame, w)
        local st = frame_state(frame, 'FrameSetWidth')
        if st then st.width = c_real(w) end
    end
    impls.FrameSetHeight = function(_, frame, h)
        local st = frame_state(frame, 'FrameSetHeight')
        if st then st.height = c_real(h) end
    end
    impls.FrameSetScale = function(_, frame, scale)
        local st = frame_state(frame, 'FrameSetScale')
        if st then st.scale = c_real(scale) end
    end
    impls.FrameSetLevel = function(_, frame, level)
        local st = frame_state(frame, 'FrameSetLevel')
        if st then st.level = c_int(level) end
    end
    impls.DzFrameSetPriority = function(_, frame, priority)
        local st = frame_state(frame, 'DzFrameSetPriority')
        if st then st.priority = c_int(priority) end
    end
    impls.FrameShow = function(_, frame, show)
        local st = frame_state(frame, 'FrameShow')
        if st then st.visible = c_bool(show) end
    end
    impls.DzSimpleFrameShow = function(_, frame, show)
        local st = frame_state(frame, 'DzSimpleFrameShow')
        if st then st.visible = c_bool(show) end
    end
    impls.DzClickFrame = function(_, frame)
        local st = frame_state(frame, 'DzClickFrame')
        if not st then return end
        -- 真实平台会向控件派发点击事件；本地没有事件循环，只记一笔，不主动回调脚本
        log_once('click:' .. frame_key(frame), '[japi] DzClickFrame: 已记录点击（本地不派发 UI 事件）')
    end
    impls.FrameEditBlackBorders = function(_, upper, bottom)
        S.black_borders = { upper = c_real(upper), bottom = c_real(bottom) }
    end
    impls.FrameHideInterface = function()
        S.interface_hidden = true
    end
    impls.FrameShowInterface = function()
        S.interface_hidden = false
    end
    impls.DzFrameUnlockMouseRectLimit = function(_, unlock)
        S.mouse_rect_limit_unlocked = c_bool(unlock)
    end
    impls.DzOriginalUIAutoResetPoint = function(_, enable)
        S.original_ui_auto_reset = c_bool(enable)
    end
    impls.DzEnableWideScreen = function(_, enable)
        S.wide_screen = c_bool(enable)
    end
    impls.DzSetCustomFovFix = function(_, value)
        S.custom_fov_fix = c_real(value)
    end
    impls.LoadToc = function(_, path)
        S.toc_loaded = S.toc_loaded or {}
        S.toc_loaded[c_str(path)] = true
        log_once('toc', '[japi] LoadToc: 本地不会解析 TOC/FDF 布局，仅记录路径')
    end
    impls.DzLoadToc = impls.LoadToc

    ---------------------------------------------------------------------------
    -- 文本 / 颜色 / 字体 / 贴图
    ---------------------------------------------------------------------------
    impls.FrameSetText = function(_, frame, text)
        local st = frame_state(frame, 'FrameSetText')
        if st then st.text = c_str(text) end
    end
    impls.DzFrameAddText = function(_, frame, text)
        local st = frame_state(frame, 'DzFrameAddText')
        if not st then return end
        st.text = (st.text or '') .. c_str(text)
    end
    local function text_of(frame, where)
        local st = frame_state(frame, where)
        return st and (st.text or '') or ''
    end
    impls.FrameGetText = function(_, frame) return text_of(frame, 'FrameGetText') end
    impls.FrameGetTextColor = function(_, frame)
        local st = frame_state(frame, 'FrameGetTextColor')
        return st and st.text_color or 0xFFFFFFFF
    end
    impls.FrameSetTextColor = function(_, frame, color)
        local st = frame_state(frame, 'FrameSetTextColor')
        if st then st.text_color = c_int(color) end
    end
    impls.FrameSetTextFont = function(_, frame, file, height)
        local st = frame_state(frame, 'FrameSetTextFont')
        if not st then return end
        st.font = { file = c_str(file), height = c_real(height), flags = st.font and st.font.flags or 0 }
    end
    impls.DzFrameSetFont = function(_, frame, file, height, flag)
        local st = frame_state(frame, 'DzFrameSetFont')
        if not st then return end
        st.font = { file = c_str(file), height = c_real(height), flags = c_int(flag) }
    end
    impls.FrameSetTextFontSpacing = function(_, frame, spacing)
        local st = frame_state(frame, 'FrameSetTextFontSpacing')
        if st then st.font_spacing = c_real(spacing) end
    end
    impls.DzFrameSetTextFontSpacing = impls.FrameSetTextFontSpacing
    impls.FrameSetTextSizeLimit = function(_, frame, size)
        local st = frame_state(frame, 'FrameSetTextSizeLimit')
        if st then st.text_size_limit = c_int(size) end
    end
    impls.DzFrameGetTextSizeLimit = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetTextSizeLimit')
        return st and st.text_size_limit or 0
    end
    impls.FrameSetTextAlignment = function(_, frame, align)
        local st = frame_state(frame, 'FrameSetTextAlignment')
        if st then st.align = c_int(align) end
    end
    impls.DzFrameSetTextAlignment = impls.FrameSetTextAlignment
    impls.FrameGetTextHeight = function(_, frame)
        local st = frame_state(frame, 'FrameGetTextHeight')
        if not st then return 0.0 end
        return (st.font and st.font.height or 0.0)
    end
    impls.FrameGetTextWidth = function(_, frame)
        local st = frame_state(frame, 'FrameGetTextWidth')
        if not st then return 0.0 end
        -- 近似：等宽估算（真实平台按字体排版测量）
        local height = (st.font and st.font.height) or 0.0
        if height <= 0 then height = 0.01 end
        return #tostring(st.text or '') * height * 0.5
    end
    impls.FrameSetTexture = function(_, frame, texture, flag)
        local st = frame_state(frame, 'FrameSetTexture')
        if not st then return end
        st.texture = c_str(texture)
        st.texture_flag = c_int(flag)
    end
    impls.FrameSetAlpha = function(_, frame, alpha)
        local st = frame_state(frame, 'FrameSetAlpha')
        if not st then return end
        local a = c_int(alpha)
        if a < 0 then a = 0 end
        if a > 255 then a = 255 end
        st.alpha = a
    end
    impls.FrameSetVertexColor = function(_, frame, color)
        local st = frame_state(frame, 'FrameSetVertexColor')
        if st then st.vertex_color = c_int(color) end
    end
    impls.FrameSetTexCoord = function(_, frame, l, t, r, b)
        local st = frame_state(frame, 'FrameSetTexCoord')
        if st then st.tex_coord = { c_real(l), c_real(t), c_real(r), c_real(b) } end
    end
    impls.FrameSetOriginButtonTexture = function(_, frame, texture)
        local st = frame_state(frame, 'FrameSetOriginButtonTexture')
        if st then st.origin_texture = c_str(texture) end
    end
    impls.FrameGetOriginButtonTexture = function(_, frame)
        local st = frame_state(frame, 'FrameGetOriginButtonTexture')
        return st and st.origin_texture or ''
    end
    impls.FrameSetButtonCooldownModelSize = function(_, frame, size)
        local st = frame_state(frame, 'FrameSetButtonCooldownModelSize')
        if st then st.cooldown_model_size = c_real(size) end
    end
    impls.FrameSetViewPort = function(_, frame, enable)
        local st = frame_state(frame, 'FrameSetViewPort')
        if st then st.view_port = c_bool(enable) end
    end
    impls.FrameSetIgnoreTrackEvents = function(_, frame, ignore)
        local st = frame_state(frame, 'FrameSetIgnoreTrackEvents')
        if st then st.track_events_ignored = c_bool(ignore) end
    end
    impls.FrameSetEnable = function(_, frame, enable)
        local st = frame_state(frame, 'FrameSetEnable')
        if st then st.enabled = c_bool(enable) end
    end
    impls.FrameGetEnable = function(_, frame)
        local st = frame_state(frame, 'FrameGetEnable')
        return st and st.enabled or false
    end
    impls.DzFrameGetEnable = impls.FrameGetEnable
    impls.FrameSetEditFocus = function(_, frame, enable)
        local st = frame_state(frame, 'FrameSetEditFocus')
        if st then st.edit_focus = c_bool(enable) end
    end
    impls.DzFrameSetEditBoxActive = function(_, frame, active)
        local st = frame_state(frame, 'DzFrameSetEditBoxActive')
        if st then st.edit_active = c_bool(active) end
    end
    impls.DzFrameSetEditBoxDisableIme = function(_, frame, disable)
        local st = frame_state(frame, 'DzFrameSetEditBoxDisableIme')
        if st then st.edit_disable_ime = c_bool(disable) end
    end
    impls.DzFrameSetCheckBoxState = function(_, frame, checked)
        local st = frame_state(frame, 'DzFrameSetCheckBoxState')
        if st then st.checked = c_bool(checked) end
    end
    impls.DzFrameGetCheckBoxState = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetCheckBoxState')
        return st and st.checked or false
    end
    impls.DzFrameSetEnable = function(_, frame, enable)
        local st = frame_state(frame, 'DzFrameSetEnable')
        if st then st.enabled = c_bool(enable) end
    end
    impls.FrameCageMouse = function(_, frame, enable)
        local st = frame_state(frame, 'FrameCageMouse')
        if st then st.cage_mouse = c_bool(enable) end
    end
    impls.DzFrameSetClip = function(_, frame, enable)
        local st = frame_state(frame, 'DzFrameSetClip')
        if st then st.clip = c_bool(enable) end
    end
    impls.FrameSetFocus = function(_, frame, enable)
        local st = frame_state(frame, 'FrameSetFocus')
        if st then st.focused = c_bool(enable) end
    end
    impls.DzFrameSetFocus = function(_, frame, enable)
        local st = frame_state(frame, 'DzFrameSetFocus')
        if not st then return false end
        st.focused = c_bool(enable)
        return st.focused
    end
    impls.DzFrameIsFocus = function(_, frame)
        local st = frame_state(frame, 'DzFrameIsFocus')
        return st and st.focused or false
    end
    impls.FrameIsShow = function(_, frame)
        local st = frame_state(frame, 'FrameIsShow')
        return st and st.visible or false
    end
    impls.DzFrameIsVisible = impls.FrameIsShow
    impls.FrameGetAlpha = function(_, frame)
        local st = frame_state(frame, 'FrameGetAlpha')
        return st and st.alpha or 255
    end
    impls.FrameGetType = function(_, frame)
        local st = frame_state(frame, 'FrameGetType')
        return st and st.kind or ''
    end
    impls.FrameGetName = function(_, frame)
        local st = frame_state(frame, 'FrameGetName')
        if not st then return '' end
        return st.name or ''
    end
    impls.FrameGetHeight = function(_, frame)
        local st = frame_state(frame, 'FrameGetHeight')
        return st and st.height or 0.0
    end
    impls.FrameGetWidth = function(_, frame)
        local st = frame_state(frame, 'FrameGetWidth')
        return st and st.width or 0.0
    end
    impls.DzFrameGetRealWidth = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetRealWidth')
        if not st then return 0.0 end
        return (st.width or 0.0) * (st.scale or 1.0)
    end
    impls.DzFrameGetRealHeight = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetRealHeight')
        if not st then return 0.0 end
        return (st.height or 0.0) * (st.scale or 1.0)
    end
    impls.DzFrameSetMinMaxValue = function(_, frame, min_value, max_value)
        local st = frame_state(frame, 'DzFrameSetMinMaxValue')
        if not st then return end
        st.min_value = c_real(min_value)
        st.max_value = c_real(max_value)
    end
    impls.DzFrameSetValue = function(_, frame, value)
        local st = frame_state(frame, 'DzFrameSetValue')
        if st then st.value = c_real(value) end
    end
    impls.DzFrameGetValue = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetValue')
        return st and st.value or 0.0
    end
    impls.DzFrameSetStepValue = function(_, frame, step)
        local st = frame_state(frame, 'DzFrameSetStepValue')
        if st then st.step_value = c_real(step) end
    end
    impls.FrameSetTooltip = function(_, frame, tooltip)
        local st = frame_state(frame, 'FrameSetTooltip')
        if st then st.tooltip = (tooltip ~= nil and tooltip ~= 0) and tooltip or nil end
    end
    impls.DzFrameSetTooltip = impls.FrameSetTooltip
    impls.FrameGetTooltip = function(_, frame)
        local st = frame_state(frame, 'FrameGetTooltip')
        if not st or st.tooltip == nil then return 0 end
        return st.tooltip
    end

    ---------------------------------------------------------------------------
    -- 脚本回调（只保存，不在没有事件时主动调用）
    ---------------------------------------------------------------------------
    impls.RegisterFrameEvent = function(_, frame)
        local st = frame_state(frame, 'RegisterFrameEvent')
        if st then st.registered = true end
        return true
    end
    impls.DzFrameSetScript = function(_, frame, event_id, func, sync)
        local st = frame_state(frame, 'DzFrameSetScript')
        if not st then return end
        st.scripts[c_int(event_id)] = {
            func = (func ~= nil) and tostring(func) or nil,
            sync = c_bool(sync),
        }
    end
    impls.DzFrameSetScriptAsync = function(_, frame, event_id, func)
        local st = frame_state(frame, 'DzFrameSetScriptAsync')
        if not st then return end
        st.scripts[c_int(event_id)] = { func = (func ~= nil) and tostring(func) or nil, async = true }
    end
    impls.DzFrameSetScriptBlock = function(_, frame, event_id, func, sync)
        local st = frame_state(frame, 'DzFrameSetScriptBlock')
        if not st then return end
        st.scripts[c_int(event_id)] = { code = func, sync = c_bool(sync), block = true }
    end
    impls.DzFrameSetScriptBlockAsync = function(_, frame, event_id, func)
        local st = frame_state(frame, 'DzFrameSetScriptBlockAsync')
        if not st then return end
        st.scripts[c_int(event_id)] = { code = func, async = true, block = true }
    end
    impls.DzFrameSetScriptByCode = function(_, frame, event_id, func, sync)
        local st = frame_state(frame, 'DzFrameSetScriptByCode')
        if not st then return end
        st.scripts[c_int(event_id)] = { code = func, sync = c_bool(sync), by_code = true }
    end
    impls.DzFrameSetScriptByCodeAsync = function(_, frame, event_id, func)
        local st = frame_state(frame, 'DzFrameSetScriptByCodeAsync')
        if not st then return end
        st.scripts[c_int(event_id)] = { code = func, async = true, by_code = true }
    end
    impls.DzFrameSetUpdateCallback = function(_, func)
        S.update_callback = (func ~= nil) and tostring(func) or nil
    end
    impls.DzFrameSetUpdateCallbackByCode = function(_, func)
        S.update_callback_code = func
    end

    ---------------------------------------------------------------------------
    -- 模型帧（FrameAddModel / FrameSetModel*）
    ---------------------------------------------------------------------------
    impls.FrameAddModel = function(_, parent_frame)
        local h, st = new_frame('MODEL', parent_frame, nil, 0)
        if frame_state(parent_frame, 'FrameAddModel') == nil then
            -- 父帧无效时仍返回模型帧，避免脚本拿到 nil 后崩溃
        end
        return h
    end
    impls.FrameAddModelEffect = function(_, model_frame, attach_point, model_file)
        local h, st = new_frame('MODEL', model_frame, nil, 0)
        st.attach_point = c_str(attach_point)
        st.model = st.model or {}
        st.model.file = c_str(model_file)
        return h
    end
    impls.DzFrameAddModel = impls.FrameAddModel
    impls.DzFrameAddModelEffect = impls.FrameAddModelEffect
    impls.FrameRemoveModelEffect = function(_, model_frame, effect_frame)
        local st = frame_state(model_frame, 'FrameRemoveModelEffect')
        if not st then return 0 end
        local removed = false
        for i = #st.children, 1, -1 do
            if st.children[i] == effect_frame then
                st.children[i] = nil
                removed = true
            end
        end
        if removed then destroy_frame_tree(effect_frame, 'FrameRemoveModelEffect') end
        return removed and 1 or 0
    end
    impls.DzFrameRemoveModelEffect = impls.FrameRemoveModelEffect
    impls.FramePlayAnimation = function(_, frame, anim, flag)
        local st = frame_state(frame, 'FramePlayAnimation')
        if st then st.playing_animation = c_str(anim) end
        return 0
    end
    impls.FrameSetModel = function(_, frame, model_file, model_type, flag)
        local st = frame_state(frame, 'FrameSetModel')
        if not st then return end
        st.model = st.model or {}
        st.model.file = c_str(model_file)
        st.model.type = c_int(model_type)
        st.model.flag = c_int(flag)
    end
    impls.FrameSetModel2 = function(_, frame, model_file, team_color)
        local st = frame_state(frame, 'FrameSetModel2')
        if not st then return end
        st.model = st.model or {}
        st.model.file = c_str(model_file)
        st.model.team_color = c_int(team_color)
    end
    local function model_set(field, convert)
        return function(_, frame, value)
            local st = frame_state(frame, 'FrameSetModel:' .. field)
            if not st then return end
            st.model = st.model or {}
            st.model[field] = convert(value)
        end
    end
    impls.FrameSetModelX = model_set('x', c_real)
    impls.FrameSetModelY = model_set('y', c_real)
    impls.FrameSetModelZ = model_set('z', c_real)
    impls.FrameSetModelSize = model_set('size', c_real)
    impls.FrameSetModelSpeed = model_set('speed', c_real)
    impls.FrameSetModelColor = model_set('color', c_int)
    impls.FrameSetModelRotateX = model_set('rotate_x', c_real)
    impls.FrameSetModelRotateY = model_set('rotate_y', c_real)
    impls.FrameSetModelRotateZ = model_set('rotate_z', c_real)
    impls.FrameSetModelTexture = model_set('texture', c_str)
    impls.FrameSetModelAnimation = model_set('animation', c_str)
    impls.FrameSetModelAnimationByIndex = model_set('animation_index', c_int)
    impls.FrameSetModelParticle2Size = model_set('particle2_size', c_real)
    impls.FrameSetModelCameraSource = function(_, frame, x, y, z)
        local st = frame_state(frame, 'FrameSetModelCameraSource')
        if not st then return end
        st.model = st.model or {}
        st.model.camera_source = { c_real(x), c_real(y), c_real(z) }
    end
    impls.DzFrameSetModelPosition = function(_, frame, x, y, z)
        local st = frame_state(frame, 'DzFrameSetModelPosition')
        if not st then return end
        st.model = st.model or {}
        st.model.x, st.model.y, st.model.z = c_real(x), c_real(y), c_real(z)
    end
    impls.FrameSetModelCameraTarget = function(_, frame, x, y, z)
        local st = frame_state(frame, 'FrameSetModelCameraTarget')
        if not st then return end
        st.model = st.model or {}
        st.model.camera_target = { c_real(x), c_real(y), c_real(z) }
    end
    impls.FrameSetModelScale = function(_, frame, x, y, z)
        local st = frame_state(frame, 'FrameSetModelScale')
        if not st then return end
        st.model = st.model or {}
        st.model.scale = { c_real(x), c_real(y), c_real(z) }
    end
    impls.FrameSetModelXY = function(_, frame, x, y)
        local st = frame_state(frame, 'FrameSetModelXY')
        if not st then return end
        st.model = st.model or {}
        st.model.x = c_real(x)
        st.model.y = c_real(y)
    end
    impls.FrameSetModelMatReset = function(_, frame)
        local st = frame_state(frame, 'FrameSetModelMatReset')
        if not st then return end
        st.model = st.model or {}
        st.model.scale = { 1.0, 1.0, 1.0 }
        st.model.rotate_x, st.model.rotate_y, st.model.rotate_z = 0.0, 0.0, 0.0
    end
    impls.FrameSetModelEnableWideScreen = function(_, frame, enable)
        local st = frame_state(frame, 'FrameSetModelEnableWideScreen')
        if st then st.model_enable_wide_screen = c_bool(enable) end
    end
    impls.FrameSetAnimate = function(_, frame, anim_id, autocast)
        local st = frame_state(frame, 'FrameSetAnimate')
        if not st then return end
        st.animate = c_int(anim_id)
        st.animate_autocast = c_bool(autocast)
    end
    impls.FrameSetAnimateByIndex = function(_, frame, index, flag)
        local st = frame_state(frame, 'FrameSetAnimateByIndex')
        if not st then return end
        st.animate = c_int(index)
        st.animate_flag = c_int(flag)
    end
    impls.FrameSetAnimateOffset = function(_, frame, offset)
        local st = frame_state(frame, 'FrameSetAnimateOffset')
        if st then st.animate_offset = c_real(offset) end
    end
    impls.FrameSetAnimationByIndex = function(_, frame, index)
        local st = frame_state(frame, 'FrameSetAnimationByIndex')
        if st then st.animate = c_int(index) end
    end
    impls.FrameGetModelX = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelX')
        return st and st.model and st.model.x or 0.0
    end
    impls.FrameGetModelY = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelY')
        return st and st.model and st.model.y or 0.0
    end
    impls.FrameGetModelZ = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelZ')
        return st and st.model and st.model.z or 0.0
    end
    impls.FrameGetModelSize = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelSize')
        return st and st.model and st.model.size or 0.0
    end
    impls.FrameGetModelSpeed = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelSpeed')
        return st and st.model and st.model.speed or 1.0
    end
    impls.DzFrameGetModelColor = function(_, frame)
        local st = frame_state(frame, 'DzFrameGetModelColor')
        return st and st.model and st.model.color or 0xFFFFFFFF
    end
    impls.FrameGetModelAnimationCount = function(_, frame)
        local st = frame_state(frame, 'FrameGetModelAnimationCount')
        if not st or not st.model then return 0 end
        return #st.model.animations
    end
    impls.FrameGetModelAnimationName = function(_, frame, index)
        local st = frame_state(frame, 'FrameGetModelAnimationName')
        if not st or not st.model then return '' end
        local anims = st.model.animations
        return anims[c_int(index) + 1] or ''
    end
    impls.FrameGetModelAnimationTime = function(_, frame, index)
        local st = frame_state(frame, 'FrameGetModelAnimationTime')
        if not st or not st.model then return 0 end
        local times = st.model.animation_times
        return times and times[c_int(index) + 1] or 0
    end
    impls.DzFrameSetAttachedModelScale = function(_, frame, x, y, z)
        local st = frame_state(frame, 'DzFrameSetAttachedModelScale')
        if not st then return true end
        st.attached_scale = { c_real(x), c_real(y), c_real(z) }
        return true
    end
    impls.FrameSetModelPariticle2Size = impls.FrameSetModelParticle2Size

    ---------------------------------------------------------------------------
    -- 绑定 / 阴影 / 消息框等纯视觉接口
    ---------------------------------------------------------------------------
    impls.DzFrameBindAddHideRect = function(_, frame, left, bottom, right, top, width, height)
        local st = frame_state(frame, 'DzFrameBindAddHideRect')
        if st then st.hide_rect = { c_real(left), c_real(bottom), c_real(right), c_real(top), c_real(width), c_real(height) } end
    end
    impls.DzFrameBindWidget = function(_, frame, widget, wx, wy, wz, sx, sy, fog, unit_visible, dead_visible)
        local st = frame_state(frame, 'DzFrameBindWidget')
        if not st then return end
        st.bound_widget = widget
        st.bound_widget_pos = { c_real(wx), c_real(wy), c_real(wz), c_real(sx), c_real(sy) }
        st.bound_widget_visible = { c_bool(fog), c_bool(unit_visible), c_bool(dead_visible) }
    end
    impls.DzFrameBindWorldPos = function(_, frame, wx, wy, wz, sx, sy, fog)
        local st = frame_state(frame, 'DzFrameBindWorldPos')
        if not st then return end
        st.bound_world_pos = { c_real(wx), c_real(wy), c_real(wz), c_real(sx), c_real(sy) }
        st.bound_fog_visible = c_bool(fog)
    end
    impls.DzFrameUnBind = function(_, frame)
        local st = frame_state(frame, 'DzFrameUnBind')
        if not st then return end
        st.bound_widget = nil
        st.bound_world_pos = nil
    end
    impls.DzFrameAddTextShadow = function(_, frame, offset_x, offset_y, color)
        local st = frame_state(frame, 'DzFrameAddTextShadow')
        if not st then return false end
        st.text_shadow = { offset_x = c_real(offset_x), offset_y = c_real(offset_y), color = c_int(color) }
        return true
    end
    impls.DzFrameDuplicateTextShadow = function(_, frame, count)
        local st = frame_state(frame, 'DzFrameDuplicateTextShadow')
        if not st then return false end
        st.text_shadow_count = c_int(count)
        return true
    end
    impls.DzFrameEnableClipRect = function(_, enable)
        S.clip_rect_enabled = c_bool(enable)
    end
    impls.DzSimpleMessageFrameAddMessage = function(_, frame, text, color, duration, permanent)
        local st = frame_state(frame, 'DzSimpleMessageFrameAddMessage')
        if not st then return end
        st.messages[#st.messages + 1] = {
            text = c_str(text),
            color = c_int(color),
            duration = c_real(duration),
            permanent = c_bool(permanent),
        }
    end
    impls.DzSimpleMessageFrameClear = function(_, frame)
        local st = frame_state(frame, 'DzSimpleMessageFrameClear')
        if st then st.messages = {} end
    end
    impls.KKSimpleFrameIsVisible = function(_, frame)
        local st = frame_state(frame, 'KKSimpleFrameIsVisible')
        return st and st.visible or false
    end
    impls.DzFrameWorldToMinimapPosX = function(_, x, y)
        -- 真实平台按地形/小地图比例换算；本地无地形边界，返回 0
        return 0.0
    end
    impls.DzFrameWorldToMinimapPosY = function(_, x, y)
        return 0.0
    end
    -- 多面板 / 计时器窗口对应的 UI 帧（真实平台返回底层 frame handle，本地给占位控件）
    impls.DzMultiboardGetFrame = function(_, multiboard)
        return ui_frame('MultiboardFrame#' .. tostring(handle:id_of(multiboard)), 'FRAME', game_ui())
    end
    impls.DzTimerDialogGetFrame = function(_, timer_dialog)
        return ui_frame('TimerDialogFrame#' .. tostring(handle:id_of(timer_dialog)), 'FRAME', game_ui())
    end
    impls.SetFrameLimitScreen = function(_, enable)
        S.frame_limit_screen = c_bool(enable)
    end
    impls.DzGetColor = function(_, r, g, b, a)
        -- 与真实平台一致：返回 0xAARRGGBB 形式的整数颜色
        return (c_int(a) & 0xFF) << 24 | (c_int(r) & 0xFF) << 16
            | (c_int(g) & 0xFF) << 8 | (c_int(b) & 0xFF)
    end

    ---------------------------------------------------------------------------
    -- 内建 UI 控件 getter（真实平台直接返回已有控件句柄）
    ---------------------------------------------------------------------------
    local function ui_get(name, key, kind)
        impls[name] = function()
            return ui_frame(key, kind or 'FRAME', game_ui())
        end
    end
    ui_get('FrameGetPortrait', 'Portrait')
    ui_get('FrameGetMinimap', 'Minimap')
    ui_get('FrameGetTooltip', 'Tooltip')
    ui_get('FrameGetChatMessage', 'ChatMessage')
    ui_get('FrameGetUnitMessage', 'UnitMessage')
    ui_get('FrameGetTopMessage', 'TopMessage')
    ui_get('FrameGetItemBackground', 'ItemBackground')
    ui_get('FrameGetItemBackgroundTexture', 'ItemBackgroundTexture', 'TEXTURE')
    ui_get('FrameGetItemBar', 'ItemBar')
    ui_get('FrameGetMouseBorders', 'MouseBorders')
    ui_get('FrameGetSimpleConsole', 'SimpleConsole')
    ui_get('FrameGetSimpleConsole2', 'SimpleConsole2')
    ui_get('FrameGetUnitButton', 'UnitButton')
    ui_get('DzFrameGetChatEditBar', 'ChatEditBar')
    ui_get('DzFrameGetWorldFrameMessage', 'WorldFrameMessage')
    ui_get('DzFrameGetLowerLevelFrame', 'LowerLevelFrame')
    ui_get('DzFrameGetPeonBar', 'PeonBar')
    ui_get('DzGetBuffBar', 'BuffBar')
    ui_get('GetGameUI', 'GameUI')
    impls.DzGetGameUI = impls.GetGameUI
    impls.GetGlueUI = function()
        -- 游戏内 GlueUI 不存在，返回 0 表示“不在界面层”（真实平台同此语义）
        return 0
    end
    impls.DzGetGlueUI = impls.GetGlueUI
    impls.FrameGetMouse = function() return 0 end
    impls.DzFrameGetMouse = function()
        local focus = S.input and S.input.focus_frame
        return focus or 0
    end
    -- 鼠标悬停的 UI 控件（宿主/测试写 ctx.japi.input.focus_frame 注入）
    impls.GetMouseFocus = function()
        local focus = S.input and S.input.focus_frame
        return focus or 0
    end
    impls.DzGetMouseFocus = impls.GetMouseFocus
    ui_get('DzFrameGetChatMessage', 'ChatMessage')
    ui_get('DzFrameGetUnitMessage', 'UnitMessage')
    ui_get('DzFrameGetTopMessage', 'TopMessage')
    ui_get('DzFrameGetTooltip', 'Tooltip')
    ui_get('DzFrameGetMinimap', 'Minimap')
    ui_get('DzFrameGetPortrait', 'Portrait')

    local function ui_indexed_get(name, prefix, kind)
        impls[name] = function(_, index)
            return ui_indexed(prefix, index, kind)
        end
    end
    ui_indexed_get('FrameGetItemBarButton', 'ItemBarButton', 'BUTTON')
    ui_indexed_get('FrameGetHeroBarButton', 'HeroBarButton', 'BUTTON')
    ui_indexed_get('FrameGetHeroHPBar', 'HeroHPBar')
    ui_indexed_get('FrameGetHeroManaBar', 'HeroManaBar')
    ui_indexed_get('FrameGetMinimapButton', 'MinimapButton', 'BUTTON')
    ui_indexed_get('FrameGetInfoSelectButton', 'InfoSelectButton', 'BUTTON')
    ui_indexed_get('FrameGetBuffButton', 'BuffButton', 'BUTTON')
    ui_indexed_get('DzFrameGetInfoPanelBuffButton', 'InfoPanelBuffButton', 'BUTTON')
    ui_indexed_get('DzFrameGetInfoPanelSelectButton', 'InfoPanelSelectButton', 'BUTTON')
    ui_indexed_get('DzFrameGetUpperButtonBarButton', 'UpperButtonBarButton', 'BUTTON')
    ui_indexed_get('DzGetBuffBarButton', 'BuffBarButton', 'BUTTON')
    ui_indexed_get('DzGetInventoryBarButton', 'InventoryBarButton', 'BUTTON')
    impls.FrameGetCommandBarButton = function(_, row, col)
        return ui_frame(('CommandBarButton#%d_%d'):format(c_int(row), c_int(col)), 'BUTTON', game_ui())
    end
    impls.DzFrameGetCommandBarButton = impls.FrameGetCommandBarButton
    impls.DzFrameGetCommandBarButtonAutoCastIndicator = function(_, frame)
        return ui_frame('CommandBarAutoCast#' .. frame_key(frame), 'TEXTURE', game_ui())
    end
    impls.DzFrameGetCommandBarButtonCooldownIndicator = function(_, frame)
        return ui_frame('CommandBarCooldown#' .. frame_key(frame), 'TEXTURE', game_ui())
    end
    impls.DzFrameGetCommandBarButtonNumberOverlay = function(_, frame)
        return ui_frame('CommandBarNumberOverlay#' .. frame_key(frame), 'TEXT', game_ui())
    end
    impls.DzFrameGetCommandBarButtonNumberText = function(_, frame)
        return ui_frame('CommandBarNumberText#' .. frame_key(frame), 'TEXT', game_ui())
    end
    local function ui_child_get(name, prefix, kind)
        impls[name] = function(_, frame)
            return ui_frame(prefix .. '#' .. frame_key(frame), kind or 'FRAME', game_ui())
        end
    end
    ui_child_get('FrameGetButtonCooldownModel', 'ButtonCooldownModel', 'MODEL')
    ui_child_get('FrameGetButtonSimpleFrame', 'ButtonSimpleFrame')
    ui_child_get('FrameGetButtonSimpleString', 'ButtonSimpleString', 'TEXT')

    -- 供其它子模块/测试使用
    S.frame_state = frame_state
    S.new_frame = new_frame
    S.destroy_frame = destroy_frame_tree
    S.ui_frame = ui_frame
    S.game_ui = game_ui
    S.ui_indexed = ui_indexed
    S.find_frame = find_frame
end

-------------------------------------------------------------------------------
-- 数值/句柄转换小工具（各安装函数共用）
-------------------------------------------------------------------------------
local function num_int(v)
    if v == nil then return 0 end
    local n = tonumber(v)
    if not n then return 0 end
    return math.tointeger(n) or math.floor(n)
end

local function num_real(v)
    if v == nil then return 0.0 end
    local n = tonumber(v)
    if not n then return 0.0 end
    return n + 0.0
end

local function to_bool(v)
    return v == true or v == 1
end

local function to_str(v)
    if v == nil then return '' end
    return tostring(v)
end

-------------------------------------------------------------------------------
-- 鼠标 / 键盘 / 窗口 / 聊天 / 运行环境查询
--
-- 本地没有 Windows 输入与渲染窗口，统一读 S.input。宿主/测试可以直接写：
--   ctx.japi.input.mouse_x / terrain_x / key_down[VK] / window_w ...
-- 说明：真实平台里这些是可读不可写的查询接口，本地开放为可写状态以便驱动测试。
-------------------------------------------------------------------------------
local function install_input(ctx, api, S, impls)
    local input = S.input

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    local function unit_under_mouse()
        local best, best_d2 = nil, 128.0 * 128.0
        local x, y = num_real(input.terrain_x), num_real(input.terrain_y)
        for unit, rec in ctx.handle:iter_alive 'unit' do
            local st = rec.state
            local dx = (st.x or 0.0) - x
            local dy = (st.y or 0.0) - y
            local d2 = dx * dx + dy * dy
            if d2 <= best_d2 then best, best_d2 = unit, d2 end
        end
        return best
    end

    ---------------------------------------------------------------------------
    -- 鼠标
    ---------------------------------------------------------------------------
    impls.DzGetMouseX = function() return num_int(input.mouse_x) end
    impls.DzGetMouseY = function() return num_int(input.mouse_y) end
    -- 相对移动量：本地模拟一帧内位移为 0（可由宿主写入）
    impls.DzGetMouseXRelative = function() return num_int(input.mouse_dx) end
    impls.DzGetMouseYRelative = function() return num_int(input.mouse_dy) end
    impls.DzGetMouseTerrainX = function() return num_real(input.terrain_x) end
    impls.DzGetMouseTerrainY = function() return num_real(input.terrain_y) end
    impls.DzGetMouseTerrainZ = function() return num_real(input.terrain_z) end
    impls.DzIsMouseOverUI = function() return to_bool(input.over_ui) end
    impls.DzSetMousePos = function(_, x, y)
        input.mouse_x, input.mouse_y = num_int(x), num_int(y)
    end
    -- 老版本 API：GetMouseX/GetMouseY 返回浮点屏幕坐标
    impls.GetMouseX = function() return num_real(input.mouse_x) end
    impls.GetMouseY = function() return num_real(input.mouse_y) end
    impls.GetMouseVectorX = function() return num_real(input.mouse_vector_x) end
    impls.GetMouseVectorY = function() return num_real(input.mouse_vector_y) end
    impls.GetWheelDelta = function() return num_real(input.wheel) end
    impls.DzGetWheelDelta = function() return num_int(input.wheel) end
    -- 鼠标下的单位：按鼠标地形坐标取 128 码内最近的单位（真实平台是引擎拾取）
    impls.DzGetUnitUnderMouse = function() return unit_under_mouse() end
    impls.GetTargetObject = function() return unit_under_mouse() end

    ---------------------------------------------------------------------------
    -- 键盘
    ---------------------------------------------------------------------------
    impls.GetKeyState = function(_, key) return input.key_down[num_int(key)] == true end
    impls.DzIsKeyDown = function(_, key) return input.key_down[num_int(key)] == true end
    impls.SetKeyboard = function(_, key, down) input.key_down[num_int(key)] = to_bool(down) end
    impls.GetTriggerKey = function() return num_int(input.trigger_key) end
    impls.DzGetTriggerKey = function() return num_int(input.trigger_key) end
    impls.DzGetTriggerKeyPlayer = function() return input.trigger_key_player end
    impls.DzGetTriggerUIEventFrame = function() return input.trigger_ui_frame or 0 end
    impls.DzGetTriggerUIEventPlayer = function() return input.trigger_ui_player end
    impls.DzSendKeyboard = function(_, player, key, down)
        input.key_down[num_int(key)] = to_bool(down)
        log_once('send_keyboard', '[japi] DzSendKeyboard: 本地只更新按键状态，不向游戏窗口发送真实输入')
    end
    impls.DzForceUiKeyboard = function(_, player, key, down)
        input.key_down[num_int(key)] = to_bool(down)
    end
    impls.DzDisableWindowKeyboard = function(_, player, key)
        input.disabled_keys = input.disabled_keys or {}
        input.disabled_keys[num_int(key)] = true
    end
    impls.DzDisableGameUIKeyboard = impls.DzDisableWindowKeyboard

    -- 硬件事件注册：真实平台用触发器 + 回调名；本地没有 Windows 消息循环，注册即空实现
    local function event_register_noop(name)
        impls[name] = function()
            log_once('event:' .. name, ('[japi] %s: 本地没有 Windows 输入事件循环，注册为空实现（不会触发）'):format(name))
        end
    end
    for _, name in ipairs {
        'DzTriggerRegisterMouseEvent', 'DzTriggerRegisterMouseEventByCode',
        'DzTriggerRegisterMouseMoveEvent', 'DzTriggerRegisterMouseMoveEventByCode',
        'DzTriggerRegisterMouseWheelEvent', 'DzTriggerRegisterMouseWheelEventByCode',
        'DzTriggerRegisterKeyEvent', 'DzTriggerRegisterKeyEventByCode',
        'DzTriggerRegisterWindowResizeEvent', 'DzTriggerRegisterWindowResizeEventByCode',
        'DzTriggerRegisterPlayerUnitSwapItemSlotEvent',
        'DzRegisterOnBuildLocal', 'DzRegisterOnTargetLocal',
    } do
        event_register_noop(name)
    end

    ---------------------------------------------------------------------------
    -- 窗口 / 显示
    ---------------------------------------------------------------------------
    impls.DzGetWindowWidth = function() return num_int(input.window_w) end
    impls.DzGetWindowHeight = function() return num_int(input.window_h) end
    impls.GetWindowWidth = function() return num_int(input.window_w) end
    impls.GetWindowHeight = function() return num_int(input.window_h) end
    impls.DzGetClientWidth = function() return num_int(input.client_w) end
    impls.DzGetClientHeight = function() return num_int(input.client_h) end
    impls.DzGetSystemMetricsWidth = function() return num_int(input.screen_w) end
    impls.DzGetSystemMetricsHeight = function() return num_int(input.screen_h) end
    impls.DzGetWindowX = function() return num_int(input.window_x) end
    impls.DzGetWindowY = function() return num_int(input.window_y) end
    impls.GetWindowX = function() return num_int(input.window_x) end
    impls.GetWindowY = function() return num_int(input.window_y) end
    impls.GetWindowMouseX = function() return 0 end
    impls.GetWindowMouseY = function() return 0 end
    impls.DzIsWindowActive = function() return to_bool(input.active) end
    impls.IsWindowActive = function() return to_bool(input.active) end
    impls.DzIsWindowMode = function() return to_bool(input.window_mode) end
    impls.IsWindowMode = function() return to_bool(input.window_mode) end
    impls.DzIsChatBoxOpen = function() return to_bool(input.chat_open) end
    impls.GetChatState = function() return to_bool(input.chat_open) end
    impls.DzChangeWindowSize = function(_, w, h)
        input.window_w, input.window_h = num_int(w), num_int(h)
        return true
    end
    impls.DzWindowSetSize = function(_, w, h)
        input.window_w, input.window_h = num_int(w), num_int(h)
    end
    impls.DzWindowSetPoint = function(_, x, y)
        input.window_x, input.window_y = num_int(x), num_int(y)
    end
    impls.SetWindowSize = function(_, w, h)
        input.window_w, input.window_h = num_int(w), num_int(h)
    end
    impls.SetWindowPos = function(_, x, y, w, h)
        -- 参数：x, y, w, h, anchor, flags（本地只记忆位置与尺寸）
        if x ~= nil then input.window_x = num_int(x) end
        if y ~= nil then input.window_y = num_int(y) end
        if w ~= nil and h ~= nil and num_int(w) > 0 and num_int(h) > 0 then
            input.window_w, input.window_h = num_int(w), num_int(h)
        end
    end
    impls.DzGetLocale = function() return to_str(input.locale) end
    impls.GetPluginVersion = function() return to_str(input.plugin_version) end
    impls.GetGameVersion = function() return num_int(input.game_version) end
    impls.GetWar3Path = function() return to_str(input.war3_path) end
    impls.GetMapName = function()
        return to_str(ctx.cfg and ctx.cfg.map_name) ~= '' and to_str(ctx.cfg.map_name) or 'SimMap'
    end
    impls.GetMapPath = function() return to_str(input.map_path) end
    impls.GetUserId = function() return num_int(input.user_id) end
    impls.GetUserIdEx = function() return to_str(input.user_id_ex) end
    impls.GetUsedMemory = function() return num_int(input.used_memory) end
    impls.GetFps = function() return num_real(input.fps) end
    impls.DzGetFPS = function() return num_int(input.fps) end
    impls.SetFps = function(_, fps) input.fps = num_int(fps) end
    impls.DzSetMaxFps = function(_, fps) input.max_fps = num_int(fps) end
    impls.ShowFpsText = function(_, show) input.show_fps = to_bool(show) end
    impls.ToggleFPS = function()
        input.show_fps = not to_bool(input.show_fps)
        return input.show_fps
    end
    impls.UnlockFps = function(_, unlock)
        log_once('unlock_fps', '[japi] UnlockFps: 本地无渲染帧率，忽略')
    end

    ---------------------------------------------------------------------------
    -- 内存 / 文件缓存（C 层能力，本地只记录）
    ---------------------------------------------------------------------------
    S.memory_cache = S.memory_cache or ''
    impls.DzGetMemoryCache = function() return S.memory_cache end
    impls.DzSaveMemoryCache = function(_, cache)
        S.memory_cache = to_str(cache)
        log_once('save_memory_cache', '[japi] DzSaveMemoryCache: 本地只把内容存在内存，不写盘')
    end
    impls.DzSetMemory = function(_, address, value)
        log_once('set_memory', '[japi] DzSetMemory: 本地没有进程内存，忽略写内存请求')
    end
    impls.VirtualMpqRegisterPath = function(_, path)
        S.virtual_mpq = S.virtual_mpq or {}
        S.virtual_mpq[to_str(path)] = true
    end
    impls.UnlockBlpSize = function(_, unlock)
        log_once('unlock_blp', '[japi] UnlockBlpSize: 本地无贴图尺寸限制，忽略')
    end
    impls.SetWar3MapMap = function(_, path)
        S.war3map_map = to_str(path)
    end
    impls.DzSetWar3MapMap = impls.SetWar3MapMap

    ---------------------------------------------------------------------------
    -- 聊天 / 消息 / 控制台
    ---------------------------------------------------------------------------
    impls.EXDisplayChat = function(_, who, channel, text)
        local player = nil
        local rec = ctx.handle:rec_of(who)
        if rec and rec.type == 'player' then player = who end
        local message = to_str(text)
        if message == '' then message = to_str(channel) end
        ctx:message('chat', player, message, { channel = num_int(channel) })
    end
    impls.SendMessage = function(_, kind, to_player, text)
        ctx:message('send', ctx:player(num_int(to_player)), to_str(text), { kind = num_int(kind) })
        log_once('send_message', '[japi] SendMessage: 本地只记录消息，不发送到平台')
    end
    impls.SendCustomMessage = function(_, data)
        S.custom_messages = S.custom_messages or {}
        S.custom_messages[#S.custom_messages + 1] = to_str(data)
        log_once('send_custom_message', '[japi] SendCustomMessage: 本地只记录，不发送到平台')
    end
    impls.RegisterMessageEvent = function(_, handle)
        S.message_event_handle = handle
        return true
    end
    impls.GetMessagePlayer = function()
        local ev = ctx.current_event
        if ev and ev.player then return ev.player end
        return nil
    end
    impls.GetTriggerMessage = function()
        local ev = ctx.current_event
        if ev and ev.data and ev.data.message ~= nil then return to_str(ev.data.message) end
        return ''
    end
    -- 剪贴板（japi 的 set_copy_str / get_copy_str）
    impls.set_copy_str = function(_, text)
        S.clipboard = to_str(text)
    end
    impls.get_copy_str = function()
        return to_str(S.clipboard)
    end
end

-------------------------------------------------------------------------------
-- 网络同步（DzSyncData / SyncStored*）
--
-- 真实平台把数据发给平台服务器/其他玩家；本地没有网络，数据只落在 S.sync 里供测试查询。
-- 同步触发器注册为空实现（不会触发）。
-------------------------------------------------------------------------------
local function install_sync(ctx, api, S, impls)
    S.sync = { entries = {}, registrations = {}, current = nil }
    local sync = S.sync

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    local function record(prefix, data)
        prefix, data = to_str(prefix), to_str(data)
        sync.entries[#sync.entries + 1] = { prefix = prefix, data = data, time = ctx.sched.now }
        if #sync.entries > 512 then table.remove(sync.entries, 1) end
    end

    impls.DzSyncData = function(_, prefix, data) record(prefix, data) end
    impls.DzSyncDataImmediately = impls.DzSyncData
    impls.DzSyncBuffer = function(_, prefix, data, flag) record(prefix, data) end
    impls.DzTriggerRegisterSyncData = function(_, trigger, prefix, server)
        sync.registrations[#sync.registrations + 1] = {
            trigger = trigger,
            prefix = to_str(prefix),
            server = to_bool(server),
        }
        log_once('sync_register', '[japi] DzTriggerRegisterSyncData: 本地没有网络同步事件，注册为空实现')
    end
    impls.EXTriggerRegisterSyncData = function(_, trigger, prefix)
        sync.registrations[#sync.registrations + 1] = { trigger = trigger, prefix = to_str(prefix) }
    end
    impls.DzGetTriggerSyncData = function()
        return sync.current and sync.current.data or ''
    end
    impls.DzGetTriggerSyncPlayer = function()
        return sync.current and sync.current.player or nil
    end
    impls.DzGetTriggerSyncPrefix = function()
        return sync.current and sync.current.prefix or ''
    end
    impls.EXGetTriggerSyncData = impls.DzGetTriggerSyncData
    impls.EXGetTriggerSyncPlayer = impls.DzGetTriggerSyncPlayer
    -- gamecache 同步：真正的存储由 common 模块的 Store*/GetStored* 负责，这里只要不报错
    local function sync_stored(kind)
        return function(_, cache, mission_key, key)
            S.sync.stored_requests = S.sync.stored_requests or {}
            local list = S.sync.stored_requests
            list[#list + 1] = {
                kind = kind, mission = to_str(mission_key), key = to_str(key),
            }
            -- 地图可能高频同步，只保留最近 256 条，避免本地内存无限增长
            if #list > 256 then table.remove(list, 1) end
            log_once('sync_stored', '[japi] SyncStored*: 本地没有网络同步，忽略（gamecache 数值仍在本地）')
        end
    end
    impls.SyncStoredInteger = sync_stored 'integer'
    impls.SyncStoredReal = sync_stored 'real'
    impls.SyncStoredBoolean = sync_stored 'boolean'
    impls.SyncStoredString = sync_stored 'string'
end

-------------------------------------------------------------------------------
-- 装饰物（doodad）：CreateDoodad / DzDoodad* / GetDoodad* / SetDoodad*
--
-- 真实平台 doodad 是独立于 destructable 的场景对象（无碰撞、可播放动画）。
-- 本地不参与寻路/渲染，只保存位置、缩放、颜色、动画等属性，删除用 DzDoodadRemove。
-- 句柄类型用 'doodad'（leak.lua 未收录该类型，会按 other 统计；测试里要记得销毁）。
-------------------------------------------------------------------------------
local function install_doodad(ctx, api, S, impls)
    local handle = ctx.handle
    S.doodads = {}

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    local function doodad_state(value, where)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec then return nil end
        if rec.type ~= 'doodad' then
            log_once('doodad_type:' .. where, ('[japi] %s: 期望 doodad 句柄，实际 %s'):format(where, rec.type))
            return nil
        end
        if rec.destroyed then
            handle:record_use_after_destroy(rec, where)
            return nil
        end
        return rec.state
    end

    local function new_doodad(type_id, variation, x, y, z, rotation, scale)
        local st = {
            type_id = num_int(type_id),
            variation = num_int(variation),
            x = num_real(x),
            y = num_real(y),
            z = num_real(z),
            rotation = num_real(rotation),
            scale = (scale ~= nil) and num_real(scale) or 1.0,
            visible = true,
            color = 0xFFFFFFFF,
            team_color = 0,
            time_scale = 1.0,
            animation = '',
            animation_index = 0,
            animations = {},
            fields_int = {},
            fields_real = {},
            fields_str = {},
        }
        local h = handle:create('doodad', st)
        S.doodads[#S.doodads + 1] = h
        return h
    end

    impls.CreateDoodad = function(_, type_id, variation, x, y, z, rotation, scale)
        return new_doodad(type_id, variation, x, y, z, rotation, scale)
    end
    impls.DzDoodadCreate = impls.CreateDoodad
    impls.DzDoodadRemove = function(_, doodad)
        local st = doodad_state(doodad, 'DzDoodadRemove')
        if not st then return end
        for i = #S.doodads, 1, -1 do
            if S.doodads[i] == doodad then table.remove(S.doodads, i) end
        end
        handle:destroy(doodad, 'DzDoodadRemove')
    end
    impls.DzGetDoodadsCount = function()
        local n = 0
        for _ in handle:iter_alive 'doodad' do n = n + 1 end
        return n
    end
    impls.GetDoodadCount = impls.DzGetDoodadsCount
    impls.GetDoodadAddress = function(_, doodad)
        log_once('doodad_address', '[japi] GetDoodadAddress: 本地没有进程内存地址，返回 0')
        return 0
    end

    local function dget_xy(field, default)
        return function(_, doodad)
            local st = doodad_state(doodad, 'GetDoodad:' .. field)
            return st and st[field] or default
        end
    end
    impls.GetDoodadX = dget_xy('x', 0.0)
    impls.GetDoodadY = dget_xy('y', 0.0)
    impls.GetDoodadZ = dget_xy('z', 0.0)
    impls.GetDoodadTypeId = function(_, doodad)
        local st = doodad_state(doodad, 'GetDoodadTypeId')
        return st and st.type_id or 0
    end
    impls.GetDoodadSpeed = function(_, doodad)
        local st = doodad_state(doodad, 'GetDoodadSpeed')
        return st and st.time_scale or 1.0
    end
    impls.GetDoodadAnimationCount = function(_, doodad)
        local st = doodad_state(doodad, 'GetDoodadAnimationCount')
        if not st then return 0 end
        return #st.animations
    end
    impls.GetDoodadAnimationTime = function(_, doodad, index)
        local st = doodad_state(doodad, 'GetDoodadAnimationTime')
        if not st then return 0 end
        return num_int(index) * 1000
    end
    impls.GetDoodadAnimationnName = function(_, doodad, index)
        local st = doodad_state(doodad, 'GetDoodadAnimationnName')
        if not st then return '' end
        return st.animations[num_int(index) + 1] or ''
    end
    impls.GetDoodadCurrentAnimationIndex = function(_, doodad)
        local st = doodad_state(doodad, 'GetDoodadCurrentAnimationIndex')
        return st and st.animation_index or 0
    end

    impls.DzDoodadGetX = impls.GetDoodadX
    impls.DzDoodadGetY = impls.GetDoodadY
    impls.DzDoodadGetZ = impls.GetDoodadZ
    impls.DzDoodadGetTypeId = impls.GetDoodadTypeId
    impls.DzDoodadGetTimeScale = impls.GetDoodadSpeed
    impls.DzDoodadGetAnimationCount = impls.GetDoodadAnimationCount
    impls.DzDoodadGetAnimationTime = impls.GetDoodadAnimationTime
    impls.DzDoodadGetCurrentAnimationIndex = impls.GetDoodadCurrentAnimationIndex
    impls.DzDoodadGetAnimationName = function(_, doodad, index)
        local st = doodad_state(doodad, 'DzDoodadGetAnimationName')
        if not st then return '' end
        return st.animations[num_int(index) + 1] or ''
    end

    local function dset(field, convert)
        return function(_, doodad, value)
            local st = doodad_state(doodad, 'SetDoodad:' .. field)
            if st then st[field] = convert(value) end
        end
    end
    impls.SetDoodadVisible = dset('visible', to_bool)
    impls.SetDoodadModel = dset('model', to_str)
    impls.SetDoodadColor = dset('color', num_int)
    impls.SetDoodadTeamColor = dset('team_color', num_int)
    impls.SetDoodadSpeed = dset('time_scale', num_real)
    impls.SetDoodadPosition = function(_, doodad, x, y, z)
        local st = doodad_state(doodad, 'SetDoodadPosition')
        if not st then return end
        st.x, st.y, st.z = num_real(x), num_real(y), num_real(z)
    end
    impls.SetDoodadAnimation = function(_, doodad, anim_name, random)
        local st = doodad_state(doodad, 'SetDoodadAnimation')
        if not st then return 0 end
        st.animation = to_str(anim_name)
        st.animations[#st.animations + 1] = st.animation
        st.animation_index = #st.animations - 1
        return st.animation_index
    end
    impls.SetDoodadMatResize = function(_, doodad)
        local st = doodad_state(doodad, 'SetDoodadMatResize')
        if st then st.matrix_resize = true end
    end
    local function dmat(convert)
        return function(_, doodad, ...)
            local st = doodad_state(doodad, 'SetDoodadMat')
            if not st then return end
            st.matrix = st.matrix or {}
            for i = 1, select('#', ...) do st.matrix[i] = convert((select(i, ...))) end
        end
    end
    impls.SetDoodadMatRotateX = dmat(num_real)
    impls.SetDoodadMatRotateY = dmat(num_real)
    impls.SetDoodadMatRotateZ = dmat(num_real)
    impls.SetDoodadMatScale = dmat(num_real)
    impls.DzDoodadSetVisible = impls.SetDoodadVisible
    impls.DzDoodadSetModel = impls.SetDoodadModel
    impls.DzDoodadSetColor = impls.SetDoodadColor
    impls.DzDoodadSetTeamColor = impls.SetDoodadTeamColor
    impls.DzDoodadSetTimeScale = impls.SetDoodadSpeed
    impls.DzDoodadSetPosition = impls.SetDoodadPosition
    impls.DzDoodadSetAnimation = function(_, doodad, anim_name, random)
        impls.SetDoodadAnimation(_, doodad, anim_name, random)
    end
    impls.DzDoodadSetOrientMatrixResize = function(_, doodad)
        local st = doodad_state(doodad, 'DzDoodadSetOrientMatrixResize')
        if st then st.orient_matrix_resize = true end
    end
    impls.DzDoodadSetOrientMatrixRotate = function(_, doodad, angle, ax, ay, az)
        local st = doodad_state(doodad, 'DzDoodadSetOrientMatrixRotate')
        if not st then return end
        st.orient_matrix_rotate = { num_real(angle), num_real(ax), num_real(ay), num_real(az) }
    end
    impls.DzDoodadSetOrientMatrixScale = function(_, doodad, x, y, z)
        local st = doodad_state(doodad, 'DzDoodadSetOrientMatrixScale')
        if not st then return end
        st.orient_matrix_scale = { num_real(x), num_real(y), num_real(z) }
    end
    impls.DzSetDoodadsMatReset = function(_, doodad)
        local st = doodad_state(doodad, 'DzSetDoodadsMatReset')
        if st then st.matrix = {} end
    end
    local function dsmat(convert)
        return function(_, doodad, ...)
            local st = doodad_state(doodad, 'DzSetDoodadsMat')
            if not st then return end
            st.matrix = st.matrix or {}
            for i = 1, select('#', ...) do st.matrix[i] = convert((select(i, ...))) end
        end
    end
    impls.DzSetDoodadsMatRotateX = dsmat(num_real)
    impls.DzSetDoodadsMatRotateY = dsmat(num_real)
    impls.DzSetDoodadsMatRotateZ = dsmat(num_real)
    impls.DzSetDoodadsMatScale = dsmat(num_real)
    -- SetDoodadField*：真实平台是对象数据编辑器，本地按 (doodad, field, value) 记忆
    impls.SetDoodadFieldInteger = function(_, doodad, field, value, flag)
        local st = doodad_state(doodad, 'SetDoodadFieldInteger')
        if not st then return false end
        st.fields_int[num_int(field)] = num_int(value)
        return true
    end
    impls.SetDoodadFieldReal = function(_, doodad, field, value, flag)
        local st = doodad_state(doodad, 'SetDoodadFieldReal')
        if not st then return false end
        st.fields_real[num_int(field)] = num_real(value)
        return true
    end
    impls.SetDoodadFieldString = function(_, doodad, field, value, flag)
        local st = doodad_state(doodad, 'SetDoodadFieldString')
        if not st then return false end
        st.fields_str[num_int(field)] = to_str(value)
        return true
    end
end

-------------------------------------------------------------------------------
-- 特效扩展（EX*Effect* / BindEffect / BLP 裁剪）
--
-- 特效句柄本身由 common.j 的 AddSpecialEffect 系列创建（另一个 native 模块负责），
-- 这里只读写特效 state 上的扩展属性；常见于地图给特效改颜色/大小/可见性。
-------------------------------------------------------------------------------
local function install_effects(ctx, api, S, impls)
    local handle = ctx.handle
    S.effect_props = S.effect_props or {}

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    --- 取任意“effect 类”句柄的 state（特效可能由 common.j 创建，类型名可能不同）
    local function widget_state(value, where)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec then return nil end
        if rec.destroyed then
            handle:record_use_after_destroy(rec, where)
            return nil
        end
        if type(rec.state) ~= 'table' then return nil end
        return rec.state
    end

    local function props(value, where)
        local st = widget_state(value, where)
        if not st then return nil end
        st.japi_effect = st.japi_effect or {
            x = 0.0,
            y = 0.0,
            z = 0.0,
            size = 1.0,
            color = 0xFFFFFFFF,
            visible = true,
            fog_visible = true,
            mask_visible = true,
            speed = 1.0,
            matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 },
        }
        return st.japi_effect
    end

    impls.EXSetEffectVisible = function(_, effect, visible)
        local p = props(effect, 'EXSetEffectVisible')
        if p then p.visible = to_bool(visible) end
    end
    impls.EXSetEffectFogVisible = function(_, effect, visible)
        local p = props(effect, 'EXSetEffectFogVisible')
        if p then p.fog_visible = to_bool(visible) end
    end
    impls.EXSetEffectMaskVisible = function(_, effect, visible)
        local p = props(effect, 'EXSetEffectMaskVisible')
        if p then p.mask_visible = to_bool(visible) end
    end
    impls.EXSetEffectColor = function(_, effect, color)
        local p = props(effect, 'EXSetEffectColor')
        if p then p.color = num_int(color) end
    end
    impls.EXSetEffectSize = function(_, effect, size)
        local p = props(effect, 'EXSetEffectSize')
        if p then p.size = num_real(size) end
    end
    impls.EXSetEffectZ = function(_, effect, z)
        local p = props(effect, 'EXSetEffectZ')
        if p then p.z = num_real(z) end
    end
    impls.EXSetEffectXY = function(_, effect, x, y)
        local p = props(effect, 'EXSetEffectXY')
        if not p then return end
        p.x, p.y = num_real(x), num_real(y)
    end
    impls.EXSetEffectSpeed = function(_, effect, speed)
        local p = props(effect, 'EXSetEffectSpeed')
        if p then p.speed = num_real(speed) end
    end
    impls.EXSetEffectAnimation = function(_, effect, anim)
        local p = props(effect, 'EXSetEffectAnimation')
        if p then p.animation = num_int(anim) end
    end
    impls.EXSetEffectAlwaysRender = function(_, effect, always)
        local p = props(effect, 'EXSetEffectAlwaysRender')
        if p then p.always_render = to_bool(always) end
    end
    impls.EXGetEffectX = function(_, effect)
        local p = props(effect, 'EXGetEffectX')
        return p and p.x or 0.0
    end
    impls.EXGetEffectY = function(_, effect)
        local p = props(effect, 'EXGetEffectY')
        return p and p.y or 0.0
    end
    impls.EXGetEffectZ = function(_, effect)
        local p = props(effect, 'EXGetEffectZ')
        return p and p.z or 0.0
    end
    impls.EXGetEffectSize = function(_, effect)
        local p = props(effect, 'EXGetEffectSize')
        return p and p.size or 1.0
    end
    impls.EXGetEffectColor = function(_, effect)
        local p = props(effect, 'EXGetEffectColor')
        return p and p.color or 0xFFFFFFFF
    end
    impls.EXEffectMatReset = function(_, effect)
        local p = props(effect, 'EXEffectMatReset')
        if p then p.matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 } end
    end
    impls.EXEffectMatRotateX = function(_, effect, angle)
        local p = props(effect, 'EXEffectMatRotateX')
        if p then p.matrix[4] = num_real(angle) end
    end
    impls.EXEffectMatRotateY = function(_, effect, angle)
        local p = props(effect, 'EXEffectMatRotateY')
        if p then p.matrix[5] = num_real(angle) end
    end
    impls.EXEffectMatRotateZ = function(_, effect, angle)
        local p = props(effect, 'EXEffectMatRotateZ')
        if p then p.matrix[6] = num_real(angle) end
    end
    impls.EXEffectMatScale = function(_, effect, x, y, z)
        local p = props(effect, 'EXEffectMatScale')
        if not p then return end
        p.matrix[1], p.matrix[2], p.matrix[3] = num_real(x), num_real(y), num_real(z)
    end
    impls.EXPlayEffectAnimation = function(_, effect, anim, flag)
        local p = props(effect, 'EXPlayEffectAnimation')
        if p then p.animation = to_str(anim) end
        return 0
    end
    impls.EXEffectReplayBirth = function(_, effect)
        local p = props(effect, 'EXEffectReplayBirth')
        if p then p.replayed = true end
    end
    -- 特效绑定（挂在单位/物品等 widget 的挂点上）
    impls.BindEffect = function(_, widget, attach_point, effect)
        local p = props(effect, 'BindEffect')
        if not p then return end
        p.bound_to = widget
        p.attach_point = to_str(attach_point)
    end
    impls.DzBindEffect = impls.BindEffect
    impls.UnBindEffect = function(_, effect)
        local p = props(effect, 'UnBindEffect')
        if not p then return end
        p.bound_to = nil
        p.attach_point = nil
    end
    impls.DzUnbindEffect = impls.UnBindEffect
    impls.DzRemoveEffect = function(_, effect)
        -- 真正的销毁交给 common.j DestroyEffect；这里只清理扩展属性
        local st = widget_state(effect, 'DzRemoveEffect')
        if st then st.japi_effect = nil end
    end
    impls.DzRemoveEffectTimed = function(_, effect, seconds)
        ctx.sched:delay(math.max(0.0, num_real(seconds)), function()
            local st = widget_state(effect, 'DzRemoveEffectTimed')
            if st then st.japi_effect = nil end
        end, 'DzRemoveEffectTimed')
    end
    -- BLP 图片处理 / 按钮图标混合：C 层图像处理，本地无文件输出，返回成功占位
    local function image_noop(name)
        impls[name] = function()
            log_once('image:' .. name, ('[japi] %s: 本地没有 BLP 图像处理能力，返回成功占位（不会生成文件）'):format(name))
            return true
        end
    end
    image_noop 'EXBlpRect'
    image_noop 'EXBlpSector'
    image_noop 'EXBlendButtonIcon'
    impls.EXDclareButtonIcon = function(_, path)
        S.button_icons = S.button_icons or {}
        S.button_icons[to_str(path)] = true
    end
end

-------------------------------------------------------------------------------
-- 单位 / 技能 / 物品 / Buff 数据扩展 + 平台通用查询
--
-- 真实平台这些函数编辑的是游戏对象数据（内存里的 CUnit/CAbility/CSlkObject…）。
-- 本地没有游戏内存，改为按“对象句柄 + 数据 id”记忆：
--   * EXSet*/EXGet* 成对出现（Set 后 Get 能读回），未 Set 过的返回类型默认值；
--   * 单位类型（fourcc）级数据按 type_id 记忆，模拟对象编辑器修改；
--   * 技能句柄由 EXGetUnitAbility 惰性创建，关联到单位上。
-------------------------------------------------------------------------------
local function install_gameplay(ctx, api, S, impls)
    local handle = ctx.handle
    S.unit_type_data = {}
    S.ability_type_data = {}
    S.item_type_data = {}
    S.buff_data = {}
    S.ability_cache = {}
    S.item_ability_cache = {}
    S.misc = S.misc or {}
    S.extra = S.extra or {}

    local function log_once(key, text)
        if S.logged[key] then return end
        S.logged[key] = true
        ctx:log('debug', text)
    end

    local function any_state(value, where)
        if value == nil or value == 0 then return nil end
        local rec = handle:rec_of(value)
        if not rec then
            log_once('any_bad:' .. where, ('[japi] %s: 参数不是有效句柄，已忽略'):format(where))
            return nil
        end
        if rec.destroyed then
            handle:record_use_after_destroy(rec, where)
            return nil
        end
        if type(rec.state) ~= 'table' then return nil end
        return rec.state, rec
    end

    local function unit_state(value, where)
        local st, rec = any_state(value, where)
        if not st then return nil end
        if rec.type ~= 'unit' then return nil end
        return st, rec
    end

    local function unit_bag(st)
        st.japi = st.japi or {}
        return st.japi
    end

    ---------------------------------------------------------------------------
    -- 单位类型（FourCC）数据：EXSetUnitInteger/EXSetUnitArrayString ...
    ---------------------------------------------------------------------------
    local function type_bag(store, type_id)
        local key = num_int(type_id)
        local bag = store[key]
        if not bag then
            bag = { ints = {}, reals = {}, strs = {}, arrays = {} }
            store[key] = bag
        end
        return bag
    end
    local function type_bag_find(store, type_id)
        return store[num_int(type_id)]
    end

    impls.EXSetUnitInteger = function(_, type_id, index, value)
        type_bag(S.unit_type_data, type_id).ints[num_int(index)] = num_int(value)
        return true
    end
    impls.EXGetUnitInteger = function(_, type_id, index)
        local bag = type_bag_find(S.unit_type_data, type_id)
        return bag and bag.ints[num_int(index)] or 0
    end
    impls.EXSetUnitReal = function(_, type_id, index, value)
        type_bag(S.unit_type_data, type_id).reals[num_int(index)] = num_real(value)
        return true
    end
    impls.EXGetUnitReal = function(_, type_id, index)
        local bag = type_bag_find(S.unit_type_data, type_id)
        return bag and bag.reals[num_int(index)] or 0.0
    end
    impls.EXSetUnitString = function(_, type_id, index, value)
        type_bag(S.unit_type_data, type_id).strs[num_int(index)] = to_str(value)
        return true
    end
    impls.EXGetUnitString = function(_, type_id, index)
        local bag = type_bag_find(S.unit_type_data, type_id)
        return bag and bag.strs[num_int(index)] or ''
    end
    impls.EXSetUnitArrayString = function(_, type_id, index, array_index, value)
        local bag = type_bag(S.unit_type_data, type_id)
        local slot = bag.arrays[num_int(index)]
        if not slot then
            slot = {}; bag.arrays[num_int(index)] = slot
        end
        slot[num_int(array_index)] = to_str(value)
        return true
    end
    impls.EXGetUnitArrayString = function(_, type_id, index, array_index)
        local bag = type_bag_find(S.unit_type_data, type_id)
        local slot = bag and bag.arrays[num_int(index)]
        return slot and slot[num_int(array_index)] or ''
    end

    ---------------------------------------------------------------------------
    -- 物品类型 / Buff 数据
    ---------------------------------------------------------------------------
    impls.EXSetItemDataString = function(_, type_id, index, value)
        local bag = type_bag(S.item_type_data, type_id)
        bag.strs[num_int(index)] = to_str(value)
        return true
    end
    impls.EXGetItemDataString = function(_, type_id, index)
        local bag = type_bag_find(S.item_type_data, type_id)
        return bag and bag.strs[num_int(index)] or ''
    end
    impls.EXSetBuffDataString = function(_, buff_id, index, value)
        local bag = type_bag(S.buff_data, buff_id)
        bag.strs[num_int(index)] = to_str(value)
        return true
    end
    impls.EXGetBuffDataString = function(_, buff_id, index)
        local bag = type_bag_find(S.buff_data, buff_id)
        return bag and bag.strs[num_int(index)] or ''
    end

    ---------------------------------------------------------------------------
    -- 技能句柄与技能数据
    ---------------------------------------------------------------------------
    local function new_ability(owner_kind, owner_id, ability_id)
        local st = {
            ability_id = num_int(ability_id),
            level = 1,
            data = {},
            states = {},
            fields = {},
            owner_kind = owner_kind,
            owner_id = owner_id,
        }
        return handle:create('ability', st)
    end

    local function ability_state(value, where)
        local st, rec = any_state(value, where)
        if not rec then return nil end
        if rec.type ~= 'ability' then
            log_once('ability_type:' .. where,
                ('[japi] %s: 期望 ability 句柄，实际 %s，已忽略'):format(where, rec.type))
            return nil
        end
        return st
    end

    local function get_ability(unit, ability_id)
        local st, rec = unit_state(unit, 'EXGetUnitAbility')
        if not st or not rec then
            -- 单位无效（可能传的是整数句柄地址）：返回独立技能句柄，避免脚本拿到 nil 后崩
            return new_ability('orphan', 0, ability_id)
        end
        local key = tostring(rec.id) .. ':' .. tostring(num_int(ability_id))
        local cached = S.ability_cache[key]
        if cached ~= nil and handle:is_valid(cached) then return cached end
        local h = new_ability('unit', rec.id, ability_id)
        S.ability_cache[key] = h
        local bag = unit_bag(st)
        bag.abilities = bag.abilities or {}
        bag.abilities[num_int(ability_id)] = h
        bag.ability_order = bag.ability_order or {}
        bag.ability_order[#bag.ability_order + 1] = h
        return h
    end

    impls.EXGetUnitAbility = function(_, unit, ability_id)
        return get_ability(unit, ability_id)
    end
    impls.EXGetUnitAbilityByIndex = function(_, unit, index)
        local st = unit_state(unit, 'EXGetUnitAbilityByIndex')
        if not st or not st.japi or not st.japi.ability_order then return nil end
        local h = st.japi.ability_order[num_int(index) + 1]
        if h ~= nil and handle:is_valid(h) then return h end
        return nil
    end
    impls.EXGetUnitAbilityLevel = function(_, ability)
        local st = ability_state(ability, 'EXGetUnitAbilityLevel')
        return st and st.level or 1
    end
    impls.EXGetAbilityId = function(_, ability)
        local st = ability_state(ability, 'EXGetAbilityId')
        return st and st.ability_id or 0
    end

    local function ability_slot(st, level, create)
        level = num_int(level)
        if level < 1 then level = 1 end
        local slot = st.data[level]
        if not slot and create then
            slot = {}; st.data[level] = slot
        end
        return slot
    end
    local function ability_set(name, convert)
        return function(_, ability, level, data_id, value)
            local st = ability_state(ability, name)
            if not st then return false end
            ability_slot(st, level, true)[num_int(data_id)] = convert(value)
            return true
        end
    end
    local function ability_get(name, default)
        return function(_, ability, level, data_id)
            local st = ability_state(ability, name)
            if not st then return default end
            local slot = ability_slot(st, level, false)
            if not slot then return default end
            local v = slot[num_int(data_id)]
            if v == nil then return default end
            return v
        end
    end
    impls.EXSetAbilityDataInteger = ability_set('EXSetAbilityDataInteger', num_int)
    impls.EXSetAbilityDataReal = ability_set('EXSetAbilityDataReal', num_real)
    impls.EXSetAbilityDataString = ability_set('EXSetAbilityDataString', to_str)
    impls.EXGetAbilityDataInteger = ability_get('EXGetAbilityDataInteger', 0)
    impls.EXGetAbilityDataReal = ability_get('EXGetAbilityDataReal', 0.0)
    impls.EXGetAbilityDataString = ability_get('EXGetAbilityDataString', '')

    impls.EXSetAbilityState = function(_, ability, state, value)
        local st = ability_state(ability, 'EXSetAbilityState')
        if not st then return false end
        st.states[num_int(state)] = num_real(value)
        return true
    end
    impls.EXGetAbilityState = function(_, ability, state)
        local st = ability_state(ability, 'EXGetAbilityState')
        if not st then return 0.0 end
        return st.states[num_int(state)] or 0.0
    end
    impls.EXSetAbilityAEmeDataA = function(_, ability, value)
        local st = ability_state(ability, 'EXSetAbilityAEmeDataA')
        if not st then return false end
        st.fields.aeme_data_a = num_int(value)
        return true
    end
    -- 技能“按类型 id”的数据（不同 API 命名），与句柄数据分开存
    local function ability_type_slot(ability_id, level)
        local bag = type_bag(S.ability_type_data, ability_id)
        local lv = num_int(level)
        if lv < 1 then lv = 1 end
        bag.arrays[lv] = bag.arrays[lv] or {}
        return bag.arrays[lv]
    end
    impls.EXSetAbilityString = function(_, ability_id, level, data_id, value)
        ability_type_slot(ability_id, level)[num_int(data_id)] = to_str(value)
        return true
    end
    impls.EXGetAbilityString = function(_, ability_id, level, data_id)
        local bag = type_bag_find(S.ability_type_data, ability_id)
        local slot = bag and bag.arrays[num_int(level)]
        return slot and slot[num_int(data_id)] or ''
    end

    ---------------------------------------------------------------------------
    -- 单位句柄上的扩展属性（模型/贴图/名字/导弹/碰撞……）
    ---------------------------------------------------------------------------
    local function unit_set(field, convert)
        return function(_, unit, value)
            local st = unit_state(unit, 'SetUnit:' .. field)
            if not st then return end
            unit_bag(st)[field] = convert(value)
        end
    end
    local function unit_get(field, default)
        return function(_, unit)
            local st = unit_state(unit, 'GetUnit:' .. field)
            if not st then return default end
            local bag = st.japi
            if bag and bag[field] ~= nil then return bag[field] end
            return default
        end
    end

    impls.SetUnitModel = function(_, unit, model)
        local st = unit_state(unit, 'SetUnitModel')
        if st then st.model = to_str(model) end
    end
    impls.DzSetUnitModel = impls.SetUnitModel
    impls.SetUnitName = function(_, unit, name)
        local st = unit_state(unit, 'SetUnitName')
        if st then st.name = to_str(name) end
    end
    impls.SetUnitProperName = unit_set('proper_name', to_str)
    impls.SetUnitPortrait = function(_, unit, portrait)
        local st = unit_state(unit, 'SetUnitPortrait')
        if st then st.portrait = to_str(portrait) end
    end
    impls.SetUnitTexture = function(_, unit, path, texture_id)
        local st = unit_state(unit, 'SetUnitTexture')
        if st then unit_bag(st).texture = to_str(path) end
    end
    impls.DzSetUnitTexture = impls.SetUnitTexture
    impls.DzSetUnitID = function(_, unit, type_id)
        local st = unit_state(unit, 'DzSetUnitID')
        if st then st.type_id = num_int(type_id) end
    end
    impls.SetUnitPermInvis = function(_, unit, permanent, opacity)
        local st = unit_state(unit, 'SetUnitPermInvis')
        if not st then return end
        local bag = unit_bag(st)
        bag.permanent_invisible = to_bool(permanent)
        bag.invisible_opacity = num_real(opacity)
    end
    impls.SetUnitAllowTurningOnly = unit_set('allow_turning_only', to_bool)
    impls.SetUnitPressUIVisible = unit_set('press_ui_visible', to_bool)
    impls.SetUnitDeathDestroy = unit_set('death_destroy', to_bool)
    impls.SetUnitCollisionSize = unit_set('collision_size', num_real)
    impls.SetUnitAttackSpeed = unit_set('attack_speed', num_real)
    impls.SetUnitSubAnim = function(_, unit, index, flag)
        local st = unit_state(unit, 'SetUnitSubAnim')
        if not st then return false end
        unit_bag(st).sub_anim = { index = num_int(index), flag = to_bool(flag) }
        return true
    end
    impls.SetUnitPrimaryAnim = function(_, unit, a, b, flag)
        local st = unit_state(unit, 'SetUnitPrimaryAnim')
        if not st then return 0 end
        unit_bag(st).primary_anim = { a = num_int(a), b = num_int(b), flag = to_bool(flag) }
        return num_int(a)
    end
    local function unit_missile(field, convert)
        return function(_, unit, value)
            local st = unit_state(unit, 'SetUnitMissile:' .. field)
            if not st then return end
            local bag = unit_bag(st)
            bag.missile = bag.missile or {}
            bag.missile[field] = convert(value)
        end
    end
    impls.SetUnitMissileModel = unit_missile('model', to_str)
    impls.SetUnitMissileArc = unit_missile('arc', num_real)
    impls.SetUnitMissileHoming = unit_missile('homing', to_bool)
    impls.SetUnitMissileSpeed = unit_missile('speed', num_real)
    impls.SetPariticle2Size = unit_set('particle2_size', num_real)
    impls.SetUnitMoveType = unit_set('move_type_name', to_str)
    impls.EXSetUnitMoveType = function(_, unit, move_type)
        local st = unit_state(unit, 'EXSetUnitMoveType')
        if st then unit_bag(st).move_type = num_int(move_type) end
    end
    impls.EXSetUnitFacing = function(_, unit, facing)
        local st = unit_state(unit, 'EXSetUnitFacing')
        if st then st.facing = num_real(facing) end
    end
    impls.EXSetUnitCollisionType = function(_, flag, unit, collision_type)
        local st = unit_state(unit, 'EXSetUnitCollisionType')
        if not st then return end
        local bag = unit_bag(st)
        bag.collision_type = num_int(collision_type)
        bag.collision_type_flag = to_bool(flag)
    end
    impls.EXSetUnitAttack1TargetType = unit_set('attack1_target_type', num_int)
    impls.EXSetUnitAttack2TargetType = unit_set('attack2_target_type', num_int)
    impls.EXGetUnitAttack1TargetType = unit_get('attack1_target_type', 0)
    impls.EXGetUnitAttack2TargetType = unit_get('attack2_target_type', 0)
    impls.SetUnitAatkTargs = function(_, unit, index, targs)
        local st = unit_state(unit, 'SetUnitAatkTargs')
        if not st then return end
        local bag = unit_bag(st)
        bag.aatk_targs = bag.aatk_targs or {}
        bag.aatk_targs[num_int(index)] = num_int(targs)
    end
    impls.GetUnitAatkTargs = function(_, unit, index)
        local st = unit_state(unit, 'GetUnitAatkTargs')
        if not st or not st.japi or not st.japi.aatk_targs then return 0 end
        return st.japi.aatk_targs[num_int(index)] or 0
    end
    impls.GetWidgetTargetFlags = function(_, widget)
        local st = any_state(widget, 'GetWidgetTargetFlags')
        if not st then return 0 end
        return (st.japi and st.japi.target_flags) or 0
    end
    impls.EXPauseUnit = function(_, unit, paused)
        local st = unit_state(unit, 'EXPauseUnit')
        if st then st.paused = to_bool(paused) end
    end
    impls.ResetUnitAttackCooldown = function(_, unit)
        local st = unit_state(unit, 'ResetUnitAttackCooldown')
        if st then unit_bag(st).attack_cooldown_reset_at = ctx.sched.now end
    end
    impls.UnitHasAbility = function(_, unit, ability_id)
        local st = unit_state(unit, 'UnitHasAbility')
        if not st or not st.japi or not st.japi.abilities then return false end
        return st.japi.abilities[num_int(ability_id)] ~= nil
    end
    impls.UnitShareDetectable = function(_, unit, player, flag)
        local st = unit_state(unit, 'UnitShareDetectable')
        if not st then return end
        local bag = unit_bag(st)
        bag.shared_detectable = bag.shared_detectable or {}
        bag.shared_detectable[ctx.handle:id_of(player)] = to_bool(flag)
    end
    impls.TestBlinkPlace = function(_, unit, location)
        local st = unit_state(unit, 'TestBlinkPlace')
        if not st then return false end
        -- 本地没有寻路网格，默认认为落点合法
        return true
    end

    -- 单位状态（SetUnitState/GetUnitState）
    local UNIT_STATE_FIELDS = { [0] = 'hp', [1] = 'max_hp', [2] = 'mana', [3] = 'max_mana' }
    impls.SetUnitState = function(_, unit, state, value)
        local st = unit_state(unit, 'SetUnitState')
        if not st then return end
        local index = num_int(state)
        local field = UNIT_STATE_FIELDS[index]
        local v = num_real(value)
        if field then
            st[field] = v
            if field == 'max_hp' then st.max_life = v end
            if field == 'hp' and st.max_hp and v > st.max_hp then st.hp = st.max_hp end
            return
        end
        local bag = unit_bag(st)
        bag.unit_state = bag.unit_state or {}
        bag.unit_state[index] = v
    end
    impls.GetUnitState = function(_, unit, state)
        local st = unit_state(unit, 'GetUnitState')
        if not st then return 0.0 end
        local index = num_int(state)
        local field = UNIT_STATE_FIELDS[index]
        if field and st[field] ~= nil then return num_real(st[field]) end
        if st.japi and st.japi.unit_state then return st.japi.unit_state[index] or 0.0 end
        return 0.0
    end

    -- 单位位置 / 复活
    impls.DzSetUnitPosition = function(_, unit, x, y)
        local st = unit_state(unit, 'DzSetUnitPosition')
        if not st then return end
        local ox, oy = st.x or 0.0, st.y or 0.0
        st.x, st.y = num_real(x), num_real(y)
        ctx:check_regions(unit, ox, oy, st.x, st.y)
    end
    impls.DzDestructablePosition = function(_, destructable, x, y)
        local st, rec = any_state(destructable, 'DzDestructablePosition')
        if not st then return end
        if rec.type ~= 'destructable' then
            log_once('destructable_type', '[japi] DzDestructablePosition: 参数不是 destructable，已忽略')
        end
        st.x, st.y = num_real(x), num_real(y)
    end
    impls.GetUnitAddress = function(_, unit)
        log_once('unit_address', '[japi] GetUnitAddress: 本地没有进程内存地址，返回 0')
        return 0
    end
    impls.DzGetUnitZ = function(_, unit)
        local st = unit_state(unit, 'DzGetUnitZ')
        return st and num_real(st.z) or 0.0
    end
    impls.DzGetTerrainZ = function(_, x, y)
        return 0.0
    end
    impls.DzGetUnitPojectileLaunchX = function(_, unit)
        local st = unit_state(unit, 'DzGetUnitPojectileLaunchX')
        return st and num_real(st.x) or 0.0
    end
    impls.DzGetUnitNeededXP = function(_, unit, level)
        -- 真实平台读“英雄升级经验表”；本地用线性近似
        local lv = num_int(level)
        if lv < 1 then lv = 1 end
        return lv * 100
    end
    local function revive_unit(unit, x, y, facing)
        local st = unit_state(unit, 'ReviveUnit')
        if not st then return end
        st.alive = true
        st.hp = st.max_hp or st.hp or 0.0
        if x ~= nil then st.x = num_real(x) end
        if y ~= nil then st.y = num_real(y) end
        if facing ~= nil then st.facing = num_real(facing) end
        if st.japi then st.japi.death_destroy = false end
    end
    impls.ReviveUnit = function(_, unit, hero, x, y, facing, flag)
        revive_unit(unit, x, y, facing)
    end
    impls.DzReviveUnit = function(_, unit, player, x, y, facing, flag)
        revive_unit(unit, x, y, facing)
    end

    -- 模型
    impls.ChangeModel = function(_, widget, model_path, notify)
        local st = any_state(widget, 'ChangeModel')
        if st then st.model = to_str(model_path) end
        return true
    end
    impls.GetModelFile = function(_, widget)
        local st = any_state(widget, 'GetModelFile')
        return st and to_str(st.model) or ''
    end
    impls.ReleaseAllModel = function()
        S.model_cache = {}
    end
    impls.GetCacheModelCount = function() return 0 end
    impls.GetCacheStringCount = function() return 0 end

    ---------------------------------------------------------------------------
    -- 单位/物品技能按钮数据（SetUnitAbility*）
    ---------------------------------------------------------------------------
    local function ability_bag(unit, where)
        local st = unit_state(unit, where)
        if not st then return nil end
        local bag = unit_bag(st)
        bag.unit_ability_fields = bag.unit_ability_fields or {}
        return bag.unit_ability_fields
    end
    local function ability_fields(unit, ability_id, where)
        local fields = ability_bag(unit, where)
        if not fields then return nil end
        local key = num_int(ability_id)
        fields[key] = fields[key] or {}
        return fields[key]
    end
    impls.SetUnitAbilityCool = function(_, unit, ability_id, cool, base_cool)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityCool')
        if not f then return false end
        f.cool, f.base_cool = num_real(cool), num_real(base_cool)
        return true
    end
    impls.GetUnitAbilityCool = function(_, unit, ability_id)
        local fields = ability_bag(unit, 'GetUnitAbilityCool')
        local f = fields and fields[num_int(ability_id)]
        return f and f.cool or 0.0
    end
    impls.GetUnitAbilityMaxCool = function(_, unit, ability_id)
        local fields = ability_bag(unit, 'GetUnitAbilityMaxCool')
        local f = fields and fields[num_int(ability_id)]
        return f and f.base_cool or 0.0
    end
    impls.SetUnitAbilityButtonShow = function(_, unit, ability_id, show)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityButtonShow')
        if not f then return false end
        f.button_show = to_bool(show)
        return true
    end
    impls.SetUnitAbilityHotkey = function(_, unit, ability_id, hotkey)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityHotkey')
        if not f then return false end
        f.hotkey = to_str(hotkey)
        return true
    end
    impls.SetUnitAbilityCost = function(_, unit, ability_id, cost)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityCost')
        if not f then return false end
        f.cost = num_int(cost)
        return true
    end
    impls.SetUnitAbilityDataA = function(_, unit, ability_id, value)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityDataA')
        if not f then return false end
        f.data_a = num_real(value)
        return true
    end
    impls.SetUnitAbilityRange = function(_, unit, ability_id, value)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityRange')
        if not f then return false end
        f.range = num_real(value)
        return true
    end
    impls.SetUnitAbilityReqLevel = function(_, unit, ability_id, level)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityReqLevel')
        if not f then return false end
        f.req_level = num_int(level)
        return true
    end
    impls.SetUnitAbilitySpellBookDataA = function(_, unit, ability_id, value)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilitySpellBookDataA')
        if not f then return false end
        f.spellbook_data_a = to_str(value)
        return true
    end
    impls.SetUnitAbilityUnitId = function(_, unit, ability_id, unit_id)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityUnitId')
        if not f then return false end
        f.unit_id = num_int(unit_id)
        return true
    end
    impls.SetUnitAbilityButtonPos = function(_, unit, ability_id, x, y)
        local f = ability_fields(unit, ability_id, 'SetUnitAbilityButtonPos')
        if not f then return false end
        f.button_pos = { num_int(x), num_int(y) }
        return true
    end
    impls.GetUnitSpellAbility = function(_, unit, ability_id)
        return get_ability(unit, ability_id)
    end
    impls.GetItemAbility = function(_, item, index)
        local rec = handle:rec_of(item)
        if not rec then return nil end
        local key = tostring(rec.id) .. ':' .. tostring(num_int(index))
        local cached = S.item_ability_cache[key]
        if cached ~= nil and handle:is_valid(cached) then return cached end
        local h = new_ability('item', rec.id, 0)
        S.item_ability_cache[key] = h
        return h
    end

    ---------------------------------------------------------------------------
    -- 物品扩展（材质矩阵 / 尺寸 / 颜色）
    ---------------------------------------------------------------------------
    local function item_bag(value, where)
        local st, rec = any_state(value, where)
        if not st then return nil end
        if rec.type ~= 'item' then
            log_once('item_type:' .. where,
                ('[japi] %s: 期望 item 句柄，实际 %s，已忽略'):format(where, rec.type))
            return nil
        end
        st.japi = st.japi or {}
        st.japi.matrix = st.japi.matrix or { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 }
        return st.japi
    end
    impls.EXItemMatReset = function(_, item)
        local bag = item_bag(item, 'EXItemMatReset')
        if bag then bag.matrix = { 1.0, 1.0, 1.0, 0.0, 0.0, 0.0 } end
    end
    local function item_mat_set(index, where)
        return function(_, item, value)
            local bag = item_bag(item, where)
            if bag then bag.matrix[index] = num_real(value) end
        end
    end
    impls.EXItemMatRotateX = item_mat_set(4, 'EXItemMatRotateX')
    impls.EXItemMatRotateY = item_mat_set(5, 'EXItemMatRotateY')
    impls.EXItemMatRotateZ = item_mat_set(6, 'EXItemMatRotateZ')
    impls.EXItemMatScale = function(_, item, x, y, z)
        local bag = item_bag(item, 'EXItemMatScale')
        if not bag then return end
        bag.matrix[1], bag.matrix[2], bag.matrix[3] = num_real(x), num_real(y), num_real(z)
    end
    impls.EXSetItemSize = function(_, item, size)
        local bag = item_bag(item, 'EXSetItemSize')
        if bag then bag.size = num_real(size) end
    end
    impls.EXSetItemColor = function(_, item, color)
        local bag = item_bag(item, 'EXSetItemColor')
        if bag then bag.color = num_int(color) end
    end
    impls.EXGetItemSize = function(_, item)
        local bag = item_bag(item, 'EXGetItemSize')
        return bag and bag.size or 0.0
    end

    ---------------------------------------------------------------------------
    -- 事件伤害 / 平台日志 / 杂项
    ---------------------------------------------------------------------------
    impls.EXGetEventDamageData = function(_, data_type)
        local ev = ctx.current_event
        if not ev or not ev.data then return 0 end
        if num_int(data_type) == 0 and ev.data.damage ~= nil then
            return num_int(ev.data.damage)
        end
        return 0
    end
    impls.EXSetEventDamage = function(_, damage)
        local ev = ctx.current_event
        if not ev then return false end
        ev.data = ev.data or {}
        ev.data.damage = num_real(damage)
        return true
    end
    impls.EXGetPlayerRealName = function(_, player)
        local st = ctx:player_state(player)
        return st and to_str(st.name) or ''
    end
    impls.EXGetGamePlaySecs = function(_, player)
        return math.floor(ctx.sched.now)
    end
    impls.EXTranslateString = function(_, text)
        return to_str(text)
    end
    impls.EXSetLanguage = function(_, language)
        local old = S.language or 1
        S.language = num_int(language)
        return old
    end
    impls.EXExecuteScript = function(_, script)
        -- 真实平台执行 JASS 脚本片段；本地不能解析 JASS，记录后返回空串
        log_once('execute_script', '[japi] EXExecuteScript: 本地不能执行 JASS 脚本片段，返回空字符串')
        S.executed_scripts = S.executed_scripts or {}
        S.executed_scripts[#S.executed_scripts + 1] = to_str(script)
        return ''
    end
    impls.DzExecuteFunc = function(_, func_name)
        -- 真实平台按名字调用 JASS 函数；本地尝试调用同名 Lua 全局函数（存在才调用）
        local fn = rawget(_G, to_str(func_name))
        if type(fn) == 'function' then
            fn()
            return
        end
        log_once('execute_func', '[japi] DzExecuteFunc: 找不到同名 Lua 全局函数，忽略调用')
    end
    impls.EXInitGameLog = function(_, path)
        S.game_log_path = to_str(path)
    end
    impls.EXWriteGameLog = function(_, kind, text)
        S.game_logs = S.game_logs or {}
        S.game_logs[#S.game_logs + 1] = to_str(text)
    end
    impls.EXAppealRandomSeed = function()
        S.random_seed_appealed = true
    end
    impls.EXDestoryRandomSeed = function()
        S.random_seed_appealed = false
    end
    impls.EXIsRandomSeedPrepared = function()
        return S.random_seed_appealed == true
    end
    impls.EXIsOversea = function()
        return false
    end

    ---------------------------------------------------------------------------
    -- 平台数据查询：GetMisc* / RequestExtra*
    ---------------------------------------------------------------------------
    local function misc_value(section, key)
        local sec = S.misc[to_str(section)]
        if not sec then return nil end
        return sec[to_str(key)]
    end
    impls.GetMiscBoolean = function(_, section, key, index)
        local v = misc_value(section, key)
        if type(v) == 'table' then v = v[num_int(index) + 1] end
        if v == nil then return false end
        return to_bool(v)
    end
    impls.GetMiscInteger = function(_, section, key, index)
        local v = misc_value(section, key)
        if type(v) == 'table' then v = v[num_int(index) + 1] end
        if v == nil then return 0 end
        return num_int(v)
    end
    impls.GetMiscReal = function(_, section, key, index)
        local v = misc_value(section, key)
        if type(v) == 'table' then v = v[num_int(index) + 1] end
        if v == nil then return 0.0 end
        return num_real(v)
    end
    impls.GetMiscString = function(_, section, key, index)
        local v = misc_value(section, key)
        if type(v) == 'table' then v = v[num_int(index) + 1] end
        if v == nil then return '' end
        return to_str(v)
    end
    impls.GetMiscNumValues = function(_, section, key)
        local v = misc_value(section, key)
        if type(v) == 'table' then return #v end
        if v == nil then return 0 end
        return 1
    end
    local function extra_value(data_type)
        return S.extra[num_int(data_type)]
    end
    impls.RequestExtraBooleanData = function(_, data_type, player, p1, p2, p3, p4, p5, p6)
        local v = extra_value(data_type)
        if v == nil then return false end
        return to_bool(v)
    end
    impls.RequestExtraIntegerData = function(_, data_type, player, p1, p2, p3, p4, p5, p6)
        local v = extra_value(data_type)
        if v == nil then return 0 end
        return num_int(v)
    end
    impls.RequestExtraRealData = function(_, data_type, player, p1, p2, p3, p4, p5, p6)
        local v = extra_value(data_type)
        if v == nil then return 0.0 end
        return num_real(v)
    end
    impls.RequestExtraStringData = function(_, data_type, player, p1, p2, p3, p4, p5, p6)
        local v = extra_value(data_type)
        if v == nil then return '' end
        return to_str(v)
    end

    ---------------------------------------------------------------------------
    -- 平台网络扩展（EXNet*）：本地单机，全部按“没有网络”返回安全默认值
    ---------------------------------------------------------------------------
    impls.EXNetGetTime = function() return '0' end
    impls.EXNetConsume = function() return false end
    impls.EXNetCommonConsume = function() return false end
    impls.EXNetUseItem = function() return false end
    impls.EXNetSaveRemoteData = function() return false end
    impls.EXNetLoadRemoteData = function() return false end
    impls.EXNetStatRemoteData = function() return false end
    impls.EXNetIsYYHighLadder = function() return false end
    impls.EXNetGetYYAssistantValue = function() return 0 end
    impls.EXNetBit32And = function(_, a, b) return num_int(a) & num_int(b) end
    impls.EXNetBit32Or = function(_, a, b) return num_int(a) | num_int(b) end
    impls.EXNetGetGlobalSav = function() return '' end
    impls.EXNetCheckRandSavExist = function() return false end
    impls.EXNetGetRandSavData = function() return 0 end
    impls.EXNetGetRandSavTimestamp = function() return 0 end
    impls.EXNetGetRandSavGroupId = function() return '' end
    impls.EXNetGetRandSavTriggerLimit = function() return 0 end
    impls.EXNetGetStdSavTriggerLimit = function() return 0 end
    impls.EXIsOversea = function() return false end
    impls.EXNetCommonBuyQueryCost = function() return 0 end
    impls.EXNetCommonBuyQueryItemCount = function() return 0 end
    impls.EXNetCommonBuyQueryItem = function() return '' end
    impls.EXNetCommonBuyQueryName = function() return '' end
    impls.EXNetCommonBuyQueryStatus = function() return '' end
    impls.EXNetCommonBuyQueryType = function() return 0 end

    ---------------------------------------------------------------------------
    -- 选择 / 目标 / 计时器窗口
    ---------------------------------------------------------------------------
    impls.GetRealSelectUnit = function() return S.input and S.input.select_unit or nil end
    impls.GetRealSelectItem = function() return nil end
    impls.GetSelectItem = function(_, handle_value) return nil end
    impls.GetStoreTarget = function(_, unit, player) return nil end
    impls.TimerDialogSetRemainingSeconds = function(_, dialog, seconds)
        local st = any_state(dialog, 'TimerDialogSetRemainingSeconds')
        if st then st.remaining_seconds = num_real(seconds) end
    end

    -- md5
    impls.md5 = function(_, text)
        return md5_sum(text)
    end

    ---------------------------------------------------------------------------
    -- 平台插件常见、但标准 j 文件没声明的接口（地图脚本用 register_japi 声明后即可调用）
    -- 这里提前注册实现：register_japi 之后创建的同名包装器会直接找到这些实现。
    ---------------------------------------------------------------------------
    impls.UnitAlive = function(_, unit)
        local st = unit_state(unit, 'UnitAlive')
        if not st then return false end
        return st.alive ~= false and num_real(st.hp or st.max_hp or 0.0) > 0.0
    end
    impls.GetTriggerEvent = function()
        local ev = ctx.current_event
        if not ev then return 0 end
        return num_int(ev.id)
    end
    impls.GetTriggerTarget = function()
        local ev = ctx.current_event
        if not ev then return nil end
        return ev.widget or ev.unit or nil
    end
    -- 平台服务器 / 存档 / VIP 接口：本地单机没有平台后台，返回安全默认值
    local DZAPI_DEFAULTS = {
        DzAPI_Map_SaveServerValue = { false },
        DzAPI_Map_GetServerValue = { '' },
        DzAPI_Map_Ladder_SetStat = {},
        DzAPI_Map_IsRPGLadder = { false },
        DzAPI_Map_GetGameStartTime = { 0 },
        DzAPI_Map_Stat_SetStat = {},
        DzAPI_Map_GetMatchType = { 0 },
        DzAPI_Map_Ladder_SetPlayerStat = {},
        DzAPI_Map_GetServerValueErrorCode = { 0 },
        DzAPI_Map_GetLadderLevel = { 0 },
        DzAPI_Map_IsRedVIP = { false },
        DzAPI_Map_IsBlueVIP = { false },
        DzAPI_Map_GetLadderRank = { 0 },
        DzAPI_Map_GetMapLevelRank = { 0 },
        DzAPI_Map_GetGuildName = { '' },
        DzAPI_Map_GetGuildRole = { 0 },
        DzAPI_Map_IsRPGLobby = { false },
        DzAPI_Map_GetMapLevel = { 0 },
        DzAPI_Map_MissionComplete = {},
        DzAPI_Map_GetActivityData = { '' },
        DzAPI_Map_GetMapConfig = { '' },
        DzAPI_Map_HasMallItem = { false },
        DzAPI_Map_SavePublicArchive = { false },
        DzAPI_Map_GetPublicArchive = { '' },
        DzAPI_Map_UseConsumablesItem = {},
        DzAPI_Map_OrpgTrigger = {},
        DzAPI_Map_GetServerArchiveDrop = { '' },
        DzAPI_Map_GetServerArchiveEquip = { 0 },
        DzAPI_Map_GetPlatformVIP = { 0 },
        DzGetGamePhase = { 0 },
    }
    for name, values in pairs(DZAPI_DEFAULTS) do
        impls[name] = function()
            local n = (S.fallback_calls[name] or 0) + 1
            S.fallback_calls[name] = n
            if n == 1 then
                ctx:log('debug', ('[japi] %s: 本地没有平台后台数据，返回默认值'):format(name))
            end
            return table.unpack(values, 1, #values)
        end
    end
end

-------------------------------------------------------------------------------
-- 真实地图/框架里出现过、但本地无法完整建模的 jass.japi 函数
--
-- 这些名字来自对 Green-TD / 新-火影 / map-project01 / Lua-Frame 等真实地图工程
-- 的 japi.xxx 调用扫描。统一注册为“默认实现”：按 data/api_db.lua 的返回类型
-- 返回 0 / false / '' / nil，并在首次调用时 ctx:log('debug') 记一笔。
-- 这样地图脚本不会因为缺少平台函数直接崩溃，也不会落进通用层（--stubs 报告）。
-------------------------------------------------------------------------------
local JAPI_PLATFORM_DEFAULTS = {
    'EXSetAbilityDataReal', 'EXSetAbilityDataInteger', 'EXSetAbilityDataString',
    'EXSetAbilityState', 'EXGetAbilityDataReal', 'EXGetAbilityDataInteger',
    'EXGetUnitAbility', 'RequestExtraBooleanData', 'RequestExtraIntegerData',
    'EXEffectMatReset', 'EXEffectMatRotateX', 'EXEffectMatRotateY',
    'EXEffectMatRotateZ', 'EXEffectMatScale', 'EXItemMatReset',
    'EXItemMatRotateX', 'EXItemMatRotateY', 'EXItemMatRotateZ', 'EXItemMatScale',
    'EXSetEffectVisible', 'EXSetEffectColor', 'EXSetEffectSize', 'EXSetEffectZ',
    'EXSetEffectXY', 'EXSetEffectFogVisible', 'EXSetEffectMaskVisible',
    'EXSetEffectSpeed', 'EXSetEffectAnimation', 'EXGetEffectSize',
    'EXGetEffectX', 'EXGetEffectY', 'EXGetEffectZ', 'EXGetEffectColor',
    'EXPlayEffectAnimation', 'EXSetUnitArrayString', 'EXSetUnitInteger',
    'EXBlendButtonIcon', 'EXBlpRect', 'EXBlpSector', 'EXDclareButtonIcon',
    'EXNetGetTime', 'EXNetSaveRemoteData', 'EXNetUseItem', 'EXGetUnitArrayString',
    'EXGetAbilityState', 'EXGetEventDamageData', 'EXSetEventDamage',
    'EXSetUnitMoveType', 'EXSetUnitFacing', 'EXSetUnitCollisionType',
    'SetUnitAbilityCool', 'SetUnitAbilityButtonShow', 'SetUnitAbilityDataA',
    'SetUnitAbilityHotkey', 'SetUnitAbilitySpellBookDataA', 'SetUnitAbilityUnitId',
    'SetUnitAbilityRange', 'SetUnitAbilityReqLevel', 'SetUnitMissileModel',
    'SetUnitMissileArc', 'SetUnitMissileHoming', 'SetUnitMissileSpeed',
    'SetPariticle2Size', 'SetUnitPermInvis', 'SetUnitAllowTurningOnly',
    'SetUnitPressUIVisible', 'SetUnitProperName', 'SetUnitDeathDestroy',
    'SetUnitCollisionSize', 'SetUnitAttackSpeed', 'SetUnitPrimaryAnim',
    'SetUnitSubAnim', 'SetUnitMoveType', 'ResetUnitAttackCooldown',
    'GetUnitAbilityCool', 'GetUnitAbilityMaxCool', 'GetUnitSpellAbility',
    'GetItemAbility', 'GetWidgetTargetFlags', 'GetUnitAddress', 'GetStoreTarget',
    'GetCacheModelCount', 'GetCacheStringCount', 'GetUsedMemory',
    'GetRealSelectUnit', 'GetRealSelectItem', 'GetSelectItem', 'GetModelFile',
    'GetTargetObject', 'GetKeyState', 'GetTriggerKey', 'GetWheelDelta',
    'GetMessagePlayer', 'GetTriggerMessage', 'GetMiscReal', 'GetMiscInteger',
    'GetMiscBoolean', 'GetMiscString', 'GetMiscNumValues', 'GetFps',
    'ChangeModel', 'ReleaseAllModel', 'BindEffect', 'UnBindEffect',
    'TestBlinkPlace', 'TimerDialogSetRemainingSeconds', 'UnitHasAbility',
    'UnitShareDetectable', 'ReviveUnit', 'GetPluginVersion', 'GetGameVersion',
    'GetWar3Path', 'GetMapName', 'GetMapPath', 'GetUserId', 'GetUserIdEx',
    'LoadToc', 'RegisterMessageEvent', 'SendMessage', 'SendCustomMessage',
    'SyncStoredInteger', 'SyncStoredReal', 'SyncStoredBoolean', 'SyncStoredString',
    'DzTriggerRegisterSyncData', 'DzSyncData', 'DzGetTriggerSyncData',
    'DzGetTriggerSyncPlayer', 'DzGetTriggerSyncPrefix', 'DzClickFrame',
    'DzGetUnitUnderMouse', 'DzSetUnitID', 'DzSetUnitModel', 'DzReviveUnit',
    'DzGetUnitNeededXP', 'DzGetMouseTerrainX', 'DzGetMouseTerrainY',
    'DzGetMouseTerrainZ', 'DzIsWindowActive', 'DzGetWindowWidth',
    'DzGetWindowHeight', 'GetChatState', 'SetKeyboard',
    'TriggerRegisterPlayerUnitEvent', 'TriggerRegisterPlayerEvent',
    'TriggerRegisterGameEvent', 'TriggerRemoveEvent',
    'EXSetAbilityAEmeDataA', 'EXSetEventDamage',
}

local function install_platform_defaults(ctx, api, S, impls)
    local db_functions = api.db.modules['jass.japi'].functions
    local defaults = {}
    for _, name in ipairs(JAPI_PLATFORM_DEFAULTS) do
        if impls[name] == nil and db_functions[name] then
            local sig = db_functions[name]
            local returns = sig.returns or {}
            local values = {}
            for i, return_type in ipairs(returns) do
                values[i] = api:default_value(return_type)
            end
            local n_returns = #returns
            impls[name] = function()
                local n = (S.fallback_calls[name] or 0) + 1
                S.fallback_calls[name] = n
                if n == 1 then
                    ctx:log('debug', ('[japi] %s: 真实平台是 C 层实现，本地返回占位默认值，不报错'):format(name))
                end
                return table.unpack(values, 1, n_returns)
            end
            defaults[#defaults + 1] = name
        end
    end
    S.platform_default_names = defaults
    S.platform_default_count = #defaults
end

-------------------------------------------------------------------------------
-- 安装
-------------------------------------------------------------------------------
function R.install(ctx, api)
    local S = {
        logged = {},
        fallback_calls = {},
        named = {}, -- "name" / "name#id" -> 帧句柄
        ui = {},    -- 内建/缓存 UI 帧
        misc = {},  -- GetMisc* 数据（宿主可写 ctx.japi.misc）
        extra = {}, -- RequestExtra* 数据
        input = {
            mouse_x = 0,
            mouse_y = 0,
            mouse_dx = 0,
            mouse_dy = 0,
            mouse_vector_x = 0.0,
            mouse_vector_y = 0.0,
            terrain_x = 0.0,
            terrain_y = 0.0,
            terrain_z = 0.0,
            over_ui = false,
            wheel = 0,
            key_down = {},
            disabled_keys = {},
            trigger_key = 0,
            trigger_key_player = nil,
            trigger_ui_frame = 0,
            trigger_ui_player = nil,
            window_w = 1920,
            window_h = 1080,
            client_w = 1920,
            client_h = 1080,
            screen_w = 1920,
            screen_h = 1080,
            window_x = 0,
            window_y = 0,
            active = true,
            window_mode = true,
            chat_open = false,
            fps = 60,
            max_fps = 60,
            show_fps = false,
            locale = 'zhCN',
            plugin_version = '1.0.0-sim',
            game_version = 127,
            war3_path = 'C:\\Warcraft III\\',
            map_path = '',
            user_id = 0,
            user_id_ex = '',
            used_memory = 0,
            focus_frame = 0,
            select_unit = nil,
        },
    }
    -- 宿主/测试可直接注入输入与平台数据：ctx.japi.input / ctx.japi.misc
    ctx.japi = S

    local impls = {}

    install_frames(ctx, api, S, impls)
    install_input(ctx, api, S, impls)
    install_sync(ctx, api, S, impls)
    install_doodad(ctx, api, S, impls)
    install_effects(ctx, api, S, impls)
    install_gameplay(ctx, api, S, impls)

    -- 触发器注册：jass.japi 里的这几个名字就是 common.j 同名接口的平台版本，
    -- 直接委托给 jass.common 模块（事件登记/触发行为与 common 保持一致）。
    local common = api.modules['jass.common']
    local function common_impl(name)
        return function(_, ...)
            local fn = common and common[name]
            if type(fn) == 'function' then return fn(...) end
        end
    end
    impls.TriggerRegisterGameEvent = common_impl 'TriggerRegisterGameEvent'
    impls.TriggerRegisterPlayerEvent = common_impl 'TriggerRegisterPlayerEvent'
    impls.TriggerRegisterPlayerUnitEvent = function(_, trig, player, event, filter)
        -- 平台版签名与 common.j 一致；部分脚本用 0 表示“没有过滤函数”，这里归一化成 nil
        if filter == 0 then filter = nil end
        if common and type(common.TriggerRegisterPlayerUnitEvent) == 'function' then
            return common.TriggerRegisterPlayerUnitEvent(trig, player, event, filter)
        end
    end
    impls.TriggerRemoveEvent = function(_, trigger, event_handle)
        -- new 版事件对象是 ctx:register_event 返回的登记表；置为失效即可
        if type(event_handle) == 'table' and event_handle.active ~= nil then
            event_handle.active = false
            return
        end
        -- 兼容旧式 eventid 整数：把该触发器上对应事件全部置为失效
        local rec = ctx.handle:rec_of(trigger)
        if rec and rec.state and rec.state.registrations then
            for _, registration in ipairs(rec.state.registrations) do
                if registration.event == event_handle then registration.active = false end
            end
        end
    end

    install_platform_defaults(ctx, api, S, impls)

    -- Frame* / DzFrame* 双写法：数据库里成对存在的名字共用同一个实现
    local db_functions = api.db.modules['jass.japi'].functions
    local names = {}
    for name in pairs(impls) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        local fn = impls[name]
        local short = name:match '^Dz(.+)$'
        if short and db_functions[short] and impls[short] == nil then
            impls[short] = fn
        end
        local long = 'Dz' .. name
        if long ~= name and db_functions[long] and impls[long] == nil then
            impls[long] = fn
        end
    end

    local implemented = 0
    for _ in pairs(impls) do implemented = implemented + 1 end
    S.implemented_count = implemented
    S.default_count = S.platform_default_count

    api:impls_table('jass.japi', impls)
    return impls
end

return R
