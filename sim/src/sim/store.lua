-- sim/src/sim/store.lua — 哈希表 / 游戏缓存（真实存储，支持类型化键）
local S = {}

local function keyOf(k)
    if k == nil then return 'nil' end
    local t = type(k)
    if t == 'string' then return 's:' .. k end
    if t == 'number' then return 'n:' .. tostring(math.tointeger(k) or k) end
    if t == 'boolean' then return 'b:' .. tostring(k) end
    if t == 'table' then
        local rec = rawget(k, '__rec')
        if rec then return 'h:' .. rec.id end
    end
    return 'x:' .. tostring(k)
end

S.keyOf = keyOf

function S.install(ctx)
    ctx.hashtableData = {}
    ctx.gameCaches = {}

    function ctx:newHashtable()
        local h = self.handle:new('hashtable', 'InitHashtable')
        self.hashtableData[self.handle:id(h)] = {
            parent = {}, -- parent -> { child -> { key -> {type=, value=} } }
            id = self.handle:id(h),
        }
        return h
    end

    function ctx:hashtable(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.hashtableData[rec.id]
    end

    function ctx:hashSet(h, parent, child, key, typeName, value)
        local ht = self:hashtable(h)
        if not ht then return false end
        local p = keyOf(parent)
        local c = keyOf(child)
        ht.parent[p] = ht.parent[p] or {}
        ht.parent[p][c] = ht.parent[p][c] or {}
        ht.parent[p][c][keyOf(key)] = { type = typeName, value = value }
        return true
    end

    function ctx:hashGet(h, parent, child, key)
        local ht = self:hashtable(h)
        if not ht then return nil end
        local p = ht.parent[keyOf(parent)]
        if not p then return nil end
        local c = p[keyOf(child)]
        if not c then return nil end
        local entry = c[keyOf(key)]
        return entry and entry.value, entry and entry.type
    end

    function ctx:hashRemove(h, parent, child, key)
        local ht = self:hashtable(h)
        if not ht then return false end
        local p = ht.parent[keyOf(parent)]
        local c = p and p[keyOf(child)]
        if not c then return false end
        c[keyOf(key)] = nil
        return true
    end

    function ctx:hashFlushChild(h, child)
        local ht = self:hashtable(h)
        if not ht then return end
        local c = keyOf(child)
        for _, children in pairs(ht.parent) do
            children[c] = nil
        end
    end

    function ctx:hashFlushParent(h)
        local ht = self:hashtable(h)
        if ht then ht.parent = {} end
    end

    -- 游戏缓存（按名字共享）
    function ctx:gameCache(name)
        local cache = self.gameCaches[name]
        if not cache then
            cache = { name = name, data = {} }
            self.gameCaches[name] = cache
        end
        return cache
    end

    function ctx:cacheSet(cache, mission, key, typeName, value)
        cache.data[mission] = cache.data[mission] or {}
        cache.data[mission][key] = { type = typeName, value = value }
    end

    function ctx:cacheGet(cache, mission, key, default)
        local m = cache.data[mission]
        local entry = m and m[key]
        if not entry then return default end
        return entry.value
    end
end

return S
