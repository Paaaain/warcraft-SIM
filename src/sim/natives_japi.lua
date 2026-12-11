-- sim/src/sim/natives_japi.lua — jass.japi（11/KK/YY/DZ/Merkava/Blizzard 平台 UI 接口）
--
-- 帧/纹理等是“值句柄”（整数 id），参与泄漏检测；
-- 大量 Set*/Get* 由 generic 的属性记忆处理，这里只补真正需要建模的部分。
local N = {}

function N.install(ctx)
    local M = {}
    local function d(name, fn) M[name] = fn end
    local japi = function(n) return ctx.api['jass.japi'][n] end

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

    ctx:defs('jass.japi', M)
    -- dzapi 是 japi 的别名命名空间
    ctx.api['jass.dzapi'] = setmetatable({}, {
        __index = function(_, k) return ctx.api['jass.japi'][k] end,
    })
end

return N
