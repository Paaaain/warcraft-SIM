-- sim/src/sim/geometry.lua — 点 / 矩形 / 区域 + 进入离开事件
local G = {}

function G.install(ctx)
    local C = ctx.consts['jass.common'] or {}

    ctx.locData = {}
    ctx.rectData = {}
    ctx.regionData = {}

    function ctx:location(x, y)
        local h = ctx.handle:new('location', 'CreateLocation')
        self.locData[self.handle:id(h)] = { x = x or 0.0, y = y or 0.0 }
        return h
    end

    function ctx:loc(h)
        local rec = self.handle:check(h, 'location')
        if not rec then return nil end
        return self.locData[rec.id]
    end

    function ctx:removeLocation(h)
        local rec = self.handle:rec(h)
        if not rec then return false end
        self.locData[rec.id] = nil
        return self.handle:destroy(h, { reason = 'RemoveLocation' })
    end

    function ctx:rect(x, y, x2, y2)
        local h = ctx.handle:new('rect', 'Rect')
        local data = {
            minx = math.min(x, x2),
            maxx = math.max(x, x2),
            miny = math.min(y, y2),
            maxy = math.max(y, y2),
        }
        self.rectData[self.handle:id(h)] = data
        return h
    end

    function ctx:rectOf(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.rectData[rec.id]
    end

    function ctx:removeRect(h)
        local rec = self.handle:rec(h)
        if not rec then return false end
        self.rectData[rec.id] = nil
        return self.handle:destroy(h, { reason = 'RemoveRect' })
    end

    function ctx:region()
        local h = ctx.handle:new('region', 'CreateRegion')
        local data = {
            handle = h,
            rects = {},
            triggerEnter = {},
            triggerLeave = {},
            cells = {},
        }
        self.regionData[self.handle:id(h)] = data
        self.regions[#self.regions + 1] = data
        return h
    end

    function ctx:regionOf(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.regionData[rec.id]
    end

    function ctx:removeRegion(h)
        local data = self:regionOf(h)
        if not data then return false end
        for i = #self.regions, 1, -1 do
            if self.regions[i] == data then table.remove(self.regions, i) end
        end
        self.regionData[self.handle:id(h)] = nil
        return self.handle:destroy(h, { reason = 'RemoveRegion' })
    end

    function ctx:rectContains(rect, x, y)
        return x >= rect.minx and x <= rect.maxx and y >= rect.miny and y <= rect.maxy
    end

    function ctx:regionContains(region, x, y)
        for _, r in ipairs(region.rects) do
            if self:rectContains(r, x, y) then return true end
        end
        return false
    end

    function ctx:pointInRegion(regionHandle, x, y)
        local region = self:regionOf(regionHandle)
        if not region then return false end
        return self:regionContains(region, x, y)
    end

    -- 单位移动后检查区域进出（真实的“进入/离开区域”事件来源）
    function ctx:updateRegions(unitHandle, x0, y0, x1, y1)
        local data = self:unit(unitHandle)
        if not data then return end
        for _, region in ipairs(self.regions) do
            local regionHandle = region.handle
            if not regionHandle then
                for rid, r in pairs(self.regionData) do
                    if r == region then regionHandle = self.handle:handle(rid) end
                end
                region.handle = regionHandle
            end
            local was = data.regions[self.handle:id(regionHandle)] == true
            local now = self:regionContains(region, x1, y1)
            if now and not was then
                data.regions[self.handle:id(regionHandle)] = true
                self:emit('regionenter', {
                    region = regionHandle,
                    unit = unitHandle,
                    playerid = self:unitOwnerId(unitHandle),
                })
            elseif was and not now then
                data.regions[self.handle:id(regionHandle)] = nil
                self:emit('regionleave', {
                    region = regionHandle,
                    unit = unitHandle,
                    playerid = self:unitOwnerId(unitHandle),
                })
            end
        end
    end

    function ctx:moveUnit(unitHandle, x, y)
        local data = self:unit(unitHandle)
        if not data then return end
        local x0, y0 = data.x, data.y
        data.x, data.y = x, y
        self:updateRegions(unitHandle, x0, y0, x, y)
        if self.checkInRange then self:checkInRange(unitHandle) end
    end
end

return G
