-- sim/src/sim/frames.lua — japi / UI 框架的帧注册（用于泄漏检测）
local F = {}

function F.install(ctx)
    ctx.frameData = {}

    function ctx:newFrame(type_, parent, name, ctor)
        local id = self.handle:newValue(type_ or 'frame', ctor or 'CreateFrame')
        self.frameData[id] = {
            id = id,
            type = type_ or 'frame',
            parent = parent,
            name = name,
            children = {},
        }
        if parent and self.frameData[parent] then
            table.insert(self.frameData[parent].children, id)
        end
        return id
    end

    function ctx:frame(id)
        if type(id) ~= 'number' then
            local rec = self.handle:rec(id)
            id = rec and rec.id
        end
        return id and self.frameData[id] or nil
    end

    -- 销毁帧（子帧随父帧一起消失，与游戏一致）
    function ctx:destroyFrame(id)
        local rec = self.handle:rec(id)
        local key = rec and rec.id or id
        local data = self.frameData[key]
        if not data then return false end
        for _, child in ipairs(data.children) do
            if self.frameData[child] then self:destroyFrame(child) end
        end
        self.frameData[key] = nil
        return self.handle:destroy(key, { reason = 'DestroyFrame' })
    end
end

return F
