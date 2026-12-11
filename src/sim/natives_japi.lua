-- sim/src/sim/natives_japi.lua — jass.japi（11/KK/YY/DZ/Merkava/Blizzard 平台 UI 接口）
--
-- 帧/纹理等是“值句柄”（整数 id），参与泄漏检测；
-- 大量 Set*/Get* 由 generic 的属性记忆处理，这里只补真正需要建模的部分。
local N = {}

function N.install(ctx)
    local M = {}
    local function d(name, fn) M[name] = fn end
    local japi = function(n) return ctx.api['jass.japi'][n] end

    -- 平台插件里存在、但标准 .j 文件没有声明的接口：
    -- 签名由 Jass/Japi/*.j（含 SimCompat.j）提供，这里只挂语义。
    local function extra(name, fn)
        M[name] = fn
    end

    d('CreateFrame', function(kind, parent, layer)
        local name = kind and tostring(kind) or nil
        local id = ctx:newFrame('frame', parent, name, 'CreateFrame')
        ctx:setProp(id, 'FrameType', table.pack(kind))
        if layer ~= nil then ctx:setProp(id, 'DrawLayer', table.pack(layer)) end
        return id
    end)
    d('CreateFrameByTagName', function(kind, name, parent, layer)
        local id = ctx:newFrame('frame', parent, name, 'CreateFrameByTagName')
        ctx:setProp(id, 'FrameType', table.pack(kind))
        if layer ~= nil then ctx:setProp(id, 'DrawLayer', table.pack(layer)) end
        -- 原生控件自带子控件（贴图/文本），地图代码会通过 FrameGetChildlist 遍历它们
        local lower = tostring(kind or ''):lower()
        local function addChild(type_)
            return ctx:newFrame(type_, id, nil, 'FrameGetChilds')
        end
        if lower:find 'checkbox' then
            for _ = 1, 5 do addChild 'texture' end
        elseif lower:find 'editbox' then
            local scroll = addChild 'frame'
            for _ = 1, 4 do ctx:newFrame('fontstring', scroll, nil, 'FrameGetChilds') end
            for _ = 2, 4 do addChild 'fontstring' end
        elseif lower:find 'textbutton' then
            for _ = 1, 3 do addChild 'texture' end
            addChild 'fontstring'
        elseif lower:find 'slider' or lower:find 'slidebar' then
            addChild 'texture'
            addChild 'texture'
            local thumb = addChild 'frame'
            for _ = 1, 3 do ctx:newFrame('texture', thumb, nil, 'FrameGetChilds') end
        elseif lower:find 'button' then
            for _ = 1, 3 do addChild 'texture' end
        end
        return id
    end)
    d('CreateSimpleFrame', function(kind, parent, id)
        return ctx:newFrame('frame', parent, kind, 'CreateSimpleFrame')
    end)
    d('DestroyFrame', function(frame) return ctx:destroyFrame(frame) end)
    d('DestroySimpleFrame', function(frame) return ctx:destroyFrame(frame) end)

    d('CreateSimpleTexture', function(parent, layer, show)
        local id = ctx:newFrame('texture', parent, nil, 'CreateSimpleTexture')
        ctx:setProp(id, 'Visible', table.pack(show))
        return id
    end)
    d('DestroySimpleTexture', function(id)
        ctx.frameData[id] = nil
        return ctx.handle:destroy(id, { reason = 'DestroySimpleTexture' })
    end)
    d('CreateSimpleFontString', function(parent, layer, hide)
        local id = ctx:newFrame('fontstring', parent, nil, 'CreateSimpleFontString')
        ctx:setProp(id, 'Visible', table.pack(not hide))
        return id
    end)
    d('DestroySimpleFontString', function(id)
        ctx.frameData[id] = nil
        return ctx.handle:destroy(id, { reason = 'DestroySimpleFontString' })
    end)
    d('CreateSimpleSprite', function(parent, layer, show)
        return ctx:newFrame('sprite', parent, nil, 'CreateSimpleSprite')
    end)
    d('DestroySimpleSprite', function(id)
        ctx.frameData[id] = nil
        return ctx.handle:destroy(id, { reason = 'DestroySimpleSprite' })
    end)
    d('CreateCommandButton', function()
        return ctx:newFrame('commandbutton', nil, nil, 'CreateCommandButton')
    end)
    d('DestroyCommandButton', function(id)
        ctx.frameData[id] = nil
        return ctx.handle:destroy(id, { reason = 'DestroyCommandButton' })
    end)

    -- 鼠标 / 输入（由测试通过 sim.input 注入）
    ctx.input = ctx.input or { mouseX = 0, mouseY = 0, mouseZ = 0, overUI = false, keys = {}, buttons = {} }
    d('DzGetMouseX', function() return ctx.input.mouseX end)
    d('DzGetMouseY', function() return ctx.input.mouseY end)
    d('DzGetMouseXRelative', function() return ctx.input.mouseX end)
    d('DzGetMouseYRelative', function() return ctx.input.mouseY end)
    d('DzGetMouseTerrainX', function() return ctx.input.terrainX or 0.0 end)
    d('DzGetMouseTerrainY', function() return ctx.input.terrainY or 0.0 end)
    d('DzGetMouseTerrainZ', function() return ctx.input.terrainZ or 0.0 end)
    d('DzIsMouseOverUI', function() return ctx.input.overUI end)
    d('DzSetMousePos', function(x, y)
        ctx.input.mouseX, ctx.input.mouseY = x, y
    end)

    d('GetFrameType', function(frame)
        local data = ctx:frame(frame)
        return data and data.type or nil
    end)
    d('GetFrameName', function(frame)
        local data = ctx:frame(frame)
        return data and data.name or ''
    end)

    -- 原生 Frame 查询 ---------------------------------------------------
    local uiFrames = {}
    local function uiFrame(key, type_)
        local id = uiFrames[key]
        if not id then
            id = ctx:newFrame(type_ or 'frame', nil, key, 'GetGameUI')
            uiFrames[key] = id
        end
        return id
    end

    d('GetGameUI', function() return uiFrame('GameUI', 'frame') end)
    d('DzGetGameUI', function() return uiFrame('GameUI', 'frame') end)
    d('FrameGetItemBarButton', function(index) return uiFrame('ItemBar' .. tostring(index), 'button') end)
    d('FrameGetCommandBarButton', function(row, col)
        return uiFrame(('CommandBar%s_%s'):format(tostring(row), tostring(col)), 'button')
    end)
    d('FrameGetHeroBarButton', function(index) return uiFrame('HeroBar' .. tostring(index), 'button') end)
    d('FrameGetHeroHPBar', function(index) return uiFrame('HeroHP' .. tostring(index), 'frame') end)
    d('FrameGetHeroManaBar', function(index) return uiFrame('HeroMana' .. tostring(index), 'frame') end)
    d('FrameGetMinimapButton', function(index) return uiFrame('MinimapButton' .. tostring(index), 'button') end)
    extra('FrameGetUpperButtonBarButton', function(index)
        return uiFrame('UpperButton' .. tostring(index), 'button')
    end)
    d('FrameGetPortrait', function() return uiFrame('Portrait', 'frame') end)
    d('FrameGetMinimap', function() return uiFrame('Minimap', 'frame') end)
    d('FrameGetTooltip', function() return uiFrame('Tooltip', 'frame') end)
    d('FrameGetChatMessage', function() return uiFrame('ChatMessage', 'frame') end)
    d('FrameGetUnitMessage', function() return uiFrame('UnitMessage', 'frame') end)
    d('FrameGetTopMessage', function() return uiFrame('TopMessage', 'frame') end)
    local namedFrames = {}
    local function namedFrame(name, type_)
        local key = tostring(name or '') .. '\0' .. tostring(type_)
        local id = namedFrames[key]
        if not id then
            id = ctx:newFrame(type_ or 'frame', nil, tostring(name or ''), 'FrameFindByName')
            namedFrames[key] = id
        end
        return id
    end
    d('FrameFindByName', function(name) return namedFrame(name, 'frame') end)
    d('DzFrameFindByName', function(name) return namedFrame(name, 'frame') end)
    d('SimpleFrameFindByName', function(name) return namedFrame(name, 'frame') end)
    d('DzSimpleFrameFindByName', function(name) return namedFrame(name, 'frame') end)
    d('SimpleFontStringFindByName', function(name) return namedFrame(name, 'fontstring') end)
    d('DzSimpleFontStringFindByName', function(name) return namedFrame(name, 'fontstring') end)
    d('SimpleTextureFindByName', function(name) return namedFrame(name, 'texture') end)
    d('DzSimpleTextureFindByName', function(name) return namedFrame(name, 'texture') end)
    d('FrameGetChilds', function(frame, index)
        local data = ctx:frame(frame)
        if not data then return 0 end
        if index == nil or index == 0 then
            return data.children[1] or 0
        end
        for i, child in ipairs(data.children) do
            if child == index then return data.children[i + 1] or 0 end
        end
        return 0
    end)
    d('FrameGetParent', function(frame)
        local data = ctx:frame(frame)
        return data and data.parent or 0
    end)
    d('FrameGetType', function(frame)
        local data = ctx:frame(frame)
        return data and data.type or 'FRAME'
    end)
    d('FrameGetName', function(frame)
        local data = ctx:frame(frame)
        return data and data.name or ''
    end)

    -- 平台插件的触发器 / 单位扩展接口 -----------------------------------
    extra('TriggerRegisterPlayerUnitEvent', function(trigger_, player, eventid, filter)
        return ctx:common 'TriggerRegisterPlayerUnitEvent' (trigger_, player, eventid, filter)
    end)

    extra('TriggerRegisterUnitInRange', function(trigger_, whichUnit, range, filter, period)
        local eventHandle = ctx:common 'TriggerRegisterUnitInRange' (trigger_, whichUnit, range, filter)
        local internal = ctx:trigger(trigger_)
        local desc = internal and internal.events[#internal.events]
        if desc then
            desc.radius = range
            desc.period = period
        end
        return eventHandle
    end)

    extra('TriggerRemoveEvent', function(trigger_, eventHandle)
        return ctx:removeEvent(trigger_, eventHandle)
    end)

    extra('GetTriggerEvent', function()
        return (ctx:response() or {}).event or 0
    end)

    extra('GetTriggerTarget', function()
        local response = ctx:response() or {}
        return response.widget or response.unit or 0
    end)

    extra('UnitAlive', function(whichUnit)
        local data = ctx:unit(whichUnit)
        return data ~= nil and not data.dead and (data.life or 0) > 0
    end)

    -- 单位目标允许标志 ---------------------------------------------------
    extra('GetUnitTargs', function(whichUnit)
        local rec = ctx.handle:rec(whichUnit)
        local bag = rec and ctx.props[rec.id]
        return bag and bag.Targs and bag.Targs[1] or 0
    end)
    extra('SetUnitTargs', function(whichUnit, targetFlags)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'Targs', table.pack(targetFlags)) end
    end)

    extra('SetUnitInRangeEventRadius', function(eventHandle, radius)
        local rec = ctx.handle:rec(eventHandle)
        local data = rec and ctx.eventData and ctx.eventData[rec.id]
        if data and data.desc then data.desc.radius = radius end
    end)
    extra('SetUnitInRangeEventResend', function() end)

    -- 文本 / 模型 / 按钮外观 ---------------------------------------------
    extra('SetTextTagFont', function() end)
    extra('ChangeModel', function(whichHandle, model)
        local rec = ctx.handle:rec(whichHandle)
        if rec then ctx:setProp(rec.id, 'Model', table.pack(model)) end
        return true
    end)
    extra('GetANclButtonType', function(whichUnit, abilityId)
        local rec = ctx.handle:rec(whichUnit)
        local bag = rec and ctx.props[rec.id]
        local v = bag and bag['ANclButtonType' .. tostring(abilityId)]
        return v and v[1] or 0
    end)
    extra('SetANclButtonType', function(whichUnit, abilityId, buttonType)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'ANclButtonType' .. tostring(abilityId), table.pack(buttonType)) end
    end)
    extra('SetANclButtonPosition', function(whichUnit, abilityId, x, y)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'ANclButtonPos' .. tostring(abilityId), table.pack(x, y)) end
    end)
    extra('SetANclCost', function(_, _, cost)
        return (cost or 0) >= 0
    end)
    extra('SetANclIconPath', function(whichUnit, abilityId, iconPath)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'ANclIcon' .. tostring(abilityId), table.pack(iconPath)) end
    end)
    extra('SetAspbButtonPos', function(whichUnit, abilityId, x, y)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'AspbButtonPos' .. tostring(abilityId), table.pack(x, y)) end
    end)
    extra('SetStatbarShow', function(whichUnit, show)
        local rec = ctx.handle:rec(whichUnit)
        if rec then ctx:setProp(rec.id, 'StatbarShow', table.pack(show)) end
    end)

    -- 物品实例外观 -------------------------------------------------------
    extra('SetItemCooldown', function(whichItem, cooldown, duration)
        local rec = ctx.handle:rec(whichItem)
        if rec then ctx:setProp(rec.id, 'Cooldown', table.pack(cooldown, duration)) end
    end)
    extra('SetItemIconPath', function(whichItem, iconPath)
        local rec = ctx.handle:rec(whichItem)
        if rec then ctx:setProp(rec.id, 'Icon', table.pack(iconPath)) end
    end)
    extra('SetItemPreselectName', function(whichItem, preselectName)
        local rec = ctx.handle:rec(whichItem)
        if rec then ctx:setProp(rec.id, 'PreselectName', table.pack(preselectName)) end
    end)

    ctx:defs('jass.japi', M)
    -- dzapi 是 japi 的别名命名空间
    ctx.api['jass.dzapi'] = setmetatable({}, {
        __index = function(_, k) return ctx.api['jass.japi'][k] end,
    })
end

return N
