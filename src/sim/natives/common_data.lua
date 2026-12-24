-- sim/natives/common_data.lua — 哈希表 / 游戏缓存 / 单位池 / 物品池
local H = require 'sim.check'
local U = require 'sim.util'

local R = {}

local function new_hashtable()
    return { parents = {} }
end

local HASHTABLE_SCALAR_KINDS = {
    integer = true,
    real = true,
    boolean = true,
    string = true,
}

-- Hashtable entries live in the VM. The old `state.parents[parent][child]`
-- layout is kept as a transparent Lua proxy for JAPI/common_data_ext/tests.
local function make_hashtable_parents(ctx, handle_id)
    local vm = ctx.handle.vm
    local buckets = {}

    local function entry_from_vm(parent, child)
        local kind, value, handle_type = vm:hashtable_get(handle_id, parent, child)
        if kind == nil then return nil end
        if not HASHTABLE_SCALAR_KINDS[kind] and type(value) == 'number' then
            if value == 0 then
                value = nil
            else
                local rec = ctx.handle:rec_of(value)
                if rec then value = ctx.handle:wrap(rec) end
            end
        end
        return { kind = kind, value = value, handle_type = handle_type }
    end

    local function bucket_for(parent)
        local bucket = buckets[parent]
        if bucket then return bucket end
        bucket = setmetatable({}, {
            __index = function(_, child)
                return entry_from_vm(parent, child)
            end,
            __newindex = function(_, child, entry)
                if entry == nil then
                    vm:hashtable_remove(handle_id, parent, child)
                    return
                end
                if type(entry) ~= 'table' then return end
                local kind = entry.kind
                if type(kind) ~= 'string' then return end
                local value = entry.value
                if not HASHTABLE_SCALAR_KINDS[kind] then
                    if value == nil then
                        value = 0
                    elseif type(value) == 'table' or type(value) == 'userdata' then
                        value = ctx.handle:id_of(value)
                    end
                end
                vm:hashtable_set(handle_id, parent, child, kind, value, entry.handle_type)
            end,
        })
        buckets[parent] = bucket
        return bucket
    end

    return setmetatable({}, {
        __index = function(_, parent)
            return bucket_for(parent)
        end,
        __newindex = function(_, parent, value)
            if value == nil then
                vm:hashtable_flush_child(handle_id, parent)
                return
            end
            if type(value) == 'table' then
                for child, entry in pairs(value) do
                    bucket_for(parent)[child] = entry
                end
            end
        end,
    })
end

local function new_cache(name)
    return { name = name or '', entries = {}, flushed = false }
end

local function lower_first(s)
    return s:sub(1, 1):lower() .. s:sub(2)
end

--- 把 SaveUnitHandle 之类的后缀映射成句柄类型名
local HANDLE_SUFFIX = {
    TriggerEvent     = 'event',
    TriggerAction    = 'triggeraction',
    TriggerCondition = 'triggercondition',
    BooleanExpr      = 'boolexpr',
    Filter           = 'filterfunc',
    Condition        = 'conditionfunc',
    Ability          = 'ability',
    ItemPool         = 'itempool',
    UnitPool         = 'unitpool',
    FogState         = 'fogstate',
    Hashtable        = 'hashtable',
    GameCache        = 'gamecache',
    Agent            = 'agent',
    Widget           = 'widget',
}

local function kind_of_suffix(suffix)
    if HANDLE_SUFFIX[suffix] then return HANDLE_SUFFIX[suffix] end
    -- 句柄 kind 一律小写：TextTag -> texttag、TimerDialog -> timerdialog、
    -- MultiboardItem -> multiboarditem（对象注册表/ H.opt_handle 用的都是全小写）。
    return lower_first(suffix):lower()
end

local VALUE_KIND = {
    Integer = 'integer',
    Boolean = 'boolean',
    Real    = 'real',
    Str     = 'string',
    String  = 'string',
}

--- 把 SaveInteger / SaveUnitHandle / SaveStr 之类的后缀映射成存储类型
local function kind_for_suffix(suffix)
    if VALUE_KIND[suffix] then return VALUE_KIND[suffix] end
    local h = suffix:match '^(.+)Handle$'
    if h then return kind_of_suffix(h) end
    return nil
end

local function entry_of(ht, parent, child)
    local bucket = ht.parents[parent]
    return bucket and bucket[child]
end

local function set_entry(ht, parent, child, kind, value)
    local bucket = ht.parents[parent]
    if not bucket then
        bucket = {}
        ht.parents[parent] = bucket
    end
    bucket[child] = { kind = kind, value = value }
end

local function default_for_kind(kind)
    if kind == 'integer' then return 0 end
    if kind == 'real' then return 0.0 end
    if kind == 'boolean' then return false end
    if kind == 'string' then return '' end
    return nil
end

--- 校验/转换待存值
local function coerce_value(ctx, kind, value, where)
    if kind == 'integer' then
        return H.integer(value, where)
    elseif kind == 'real' then
        return H.real(value, where)
    elseif kind == 'boolean' then
        return H.boolean(value, where)
    elseif kind == 'string' then
        return H.string(value, where)
    end
    -- 句柄类：允许 null
    return H.opt_handle(ctx, value, kind, where)
end

function R.install(ctx, api)
    local common = {}
    local db = api.db.modules['jass.common'].functions

    -------------------------------------------------------------------
    -- 哈希表
    -------------------------------------------------------------------
    common.InitHashtable = function()
        local ht = ctx.handle:create('hashtable', new_hashtable())
        local rec = ctx.handle:rec_of(ht)
        rec.state.parents = make_hashtable_parents(ctx, rec.id)
        return ht
    end
    common.FlushParentHashtable = function(_, ht)
        local _, proxy = H.state(ctx, ht, 'hashtable', 'FlushParentHashtable')
        ctx.handle.vm:hashtable_flush(ctx.handle:id_of(proxy))
    end
    common.FlushChildHashtable = function(_, ht, parent)
        local _, proxy = H.state(ctx, ht, 'hashtable', 'FlushChildHashtable')
        ctx.handle.vm:hashtable_flush_child(
            ctx.handle:id_of(proxy), H.integer(parent, 'FlushChildHashtable'))
    end
    -- 部分平台扩展：DestroyHashtable
    common.DestroyHashtable = function(_, ht)
        if ht == nil then return end
        local _, proxy = H.state(ctx, ht, 'hashtable', 'DestroyHashtable')
        ctx.handle.vm:hashtable_flush(ctx.handle:id_of(proxy))
        ctx.handle:destroy(ht, 'DestroyHashtable')
    end

    -- 动态生成 SaveXxx / LoadXxx / HaveSavedXxx / RemoveSavedXxx
    for name, sig in pairs(db) do
        local suffix = name:match '^Save(.+)$'
        if suffix then
            local kind = kind_for_suffix(suffix)
            if kind then
                common[name] = function(_, ht, parent, child, value)
                    local st = H.state(ctx, ht, 'hashtable', name)
                    set_entry(st, H.integer(parent, name), H.integer(child, name), kind,
                        coerce_value(ctx, kind, value, name))
                    if kind == 'string' or name:match('Handle$') then return true end
                end
            end
        end
    end
    for name, sig in pairs(db) do
        local suffix = name:match '^Load(.+)$'
        if suffix then
            local kind = kind_for_suffix(suffix)
            if kind then
                common[name] = function(_, ht, parent, child)
                    local st = H.state(ctx, ht, 'hashtable', name)
                    local entry = entry_of(st, H.integer(parent, name), H.integer(child, name))
                    if entry and entry.kind == kind then
                        return entry.value
                    end
                    return default_for_kind(kind)
                end
            end
        end
    end
    for name, sig in pairs(db) do
        local suffix = name:match '^HaveSaved(.+)$'
        if suffix then
            local kind = kind_for_suffix(suffix)
            if kind then
                common[name] = function(_, ht, parent, child)
                    local st = H.state(ctx, ht, 'hashtable', name)
                    local entry = entry_of(st, H.integer(parent, name), H.integer(child, name))
                    return entry ~= nil and entry.kind == kind
                end
            end
        end
    end
    for name, sig in pairs(db) do
        local suffix = name:match '^RemoveSaved(.+)$'
        if suffix then
            local kind = kind_for_suffix(suffix)
            if kind then
                common[name] = function(_, ht, parent, child)
                    local st = H.state(ctx, ht, 'hashtable', name)
                    local p, c = H.integer(parent, name), H.integer(child, name)
                    local bucket = st.parents[p]
                    if bucket and bucket[c] and bucket[c].kind == kind then bucket[c] = nil end
                end
            end
        end
    end

    -------------------------------------------------------------------
    -- 游戏缓存
    -------------------------------------------------------------------
    common.InitGameCache = function(_, name)
        return ctx.handle:create('gamecache', new_cache(H.string(name, 'InitGameCache')))
    end
    local function cache_id_of(cache, where)
        local _, proxy = H.state(ctx, cache, 'gamecache', where)
        return ctx.handle:id_of(proxy)
    end
    common.FlushGameCache = function(_, cache)
        ctx.handle.vm:cache_flush(cache_id_of(cache, 'FlushGameCache'))
    end
    local GC_KIND = { Integer = 'integer', Boolean = 'boolean', Real = 'real', String = 'string', Unit = 'unit' }
    for name in pairs(db) do
        local suffix = name:match '^Store(.+)$'
        local kind = suffix and GC_KIND[suffix]
        if kind then
            common[name] = function(_, cache, category, key, value)
                local id = cache_id_of(cache, name)
                local k = H.string(category, name) .. '\0' .. H.string(key, name)
                local converted = coerce_value(ctx, kind, value, name)
                if kind == 'unit' then
                    converted = converted and ctx.handle:id_of(converted) or 0
                end
                ctx.handle.vm:cache_set(id, k, kind, converted)
                if kind == 'string' or kind == 'unit' then return true end
            end
        end
    end
    for name in pairs(db) do
        local suffix = name:match '^GetStored(.+)$'
        local kind = suffix and GC_KIND[suffix]
        if kind then
            common[name] = function(_, cache, category, key)
                local id = cache_id_of(cache, name)
                local k = H.string(category, name) .. '\0' .. H.string(key, name)
                local value = ctx.handle.vm:cache_get(id, k, kind)
                if kind == 'unit' then
                    if value == nil or value == 0 then return nil end
                    local rec = ctx.handle:rec_of(value)
                    return rec and ctx.handle:wrap(rec) or nil
                end
                if value ~= nil then return value end
                return default_for_kind(kind)
            end
        end
    end
    for name in pairs(db) do
        local suffix = name:match '^HaveStored(.+)$'
        local kind = suffix and GC_KIND[suffix]
        if kind then
            common[name] = function(_, cache, category, key)
                local id = cache_id_of(cache, name)
                local k = H.string(category, name) .. '\0' .. H.string(key, name)
                return ctx.handle.vm:cache_has(id, k, kind)
            end
        end
    end
    for name in pairs(db) do
        local suffix = name:match '^FlushStored(.+)$'
        local kind = suffix and GC_KIND[suffix]
        if kind then
            common[name] = function(_, cache, category, key)
                local id = cache_id_of(cache, name)
                local k = H.string(category, name) .. '\0' .. H.string(key, name)
                ctx.handle.vm:cache_remove(id, k, kind)
            end
        end
    end
    for name in pairs(db) do
        if name:match '^SyncStored' then
            common[name] = function() end
        end
    end
    common.SaveGameCache = function(_, cache) return false end
    common.ReloadGameCachesFromDisk = function() end
    common.GetStoredString = common.GetStoredString or function() return '' end

    -------------------------------------------------------------------
    -- 单位池 / 物品池
    -------------------------------------------------------------------
    common.CreateUnitPool = function()
        return ctx.handle:create('unitpool', { types = {}, total_weight = 0.0 })
    end
    common.DestroyUnitPool = function(_, pool)
        local st = H.state(ctx, pool, 'unitpool', 'DestroyUnitPool')
        st.types = {}
        ctx.handle:destroy(pool, 'DestroyUnitPool')
    end
    common.UnitPoolAddUnitType = function(_, pool, type_id, weight)
        local st = H.state(ctx, pool, 'unitpool', 'UnitPoolAddUnitType')
        local w = math.max(0.0, H.real(weight, 'UnitPoolAddUnitType'))
        st.types[#st.types + 1] = { type_id = H.integer(type_id, 'UnitPoolAddUnitType'), weight = w }
        st.total_weight = (st.total_weight or 0.0) + w
    end
    common.UnitPoolRemoveUnitType = function(_, pool, type_id)
        local st = H.state(ctx, pool, 'unitpool', 'UnitPoolRemoveUnitType')
        local id = H.integer(type_id, 'UnitPoolRemoveUnitType')
        for i, entry in ipairs(st.types) do
            if entry.type_id == id then
                st.total_weight = st.total_weight - entry.weight
                table.remove(st.types, i)
                return
            end
        end
    end
    common.PlaceRandomUnit = function(_, pool, player, x, y, facing)
        local st = H.state(ctx, pool, 'unitpool', 'PlaceRandomUnit')
        if #st.types == 0 then return nil end
        local roll = ctx.rng:next_real_range(0.0, math.max(st.total_weight, 0.0001))
        local acc = 0.0
        local chosen = st.types[#st.types].type_id
        for _, entry in ipairs(st.types) do
            acc = acc + entry.weight
            if roll <= acc then
                chosen = entry.type_id
                break
            end
        end
        return ctx:create_unit(player, chosen,
            H.real(x, 'PlaceRandomUnit'), H.real(y, 'PlaceRandomUnit'),
            H.real(facing, 'PlaceRandomUnit'))
    end

    common.CreateItemPool = function()
        return ctx.handle:create('itempool', { types = {}, total_weight = 0.0 })
    end
    common.DestroyItemPool = function(_, pool)
        local st = H.state(ctx, pool, 'itempool', 'DestroyItemPool')
        st.types = {}
        ctx.handle:destroy(pool, 'DestroyItemPool')
    end
    common.ItemPoolAddItemType = function(_, pool, type_id, weight)
        local st = H.state(ctx, pool, 'itempool', 'ItemPoolAddItemType')
        local w = math.max(0.0, H.real(weight, 'ItemPoolAddItemType'))
        st.types[#st.types + 1] = { type_id = H.integer(type_id, 'ItemPoolAddItemType'), weight = w }
        st.total_weight = (st.total_weight or 0.0) + w
    end
    common.ItemPoolRemoveItemType = function(_, pool, type_id)
        local st = H.state(ctx, pool, 'itempool', 'ItemPoolRemoveItemType')
        local id = H.integer(type_id, 'ItemPoolRemoveItemType')
        for i, entry in ipairs(st.types) do
            if entry.type_id == id then
                st.total_weight = st.total_weight - entry.weight
                table.remove(st.types, i)
                return
            end
        end
    end
    common.PlaceRandomItem = function(_, pool, x, y)
        local st = H.state(ctx, pool, 'itempool', 'PlaceRandomItem')
        if #st.types == 0 then return nil end
        local roll = ctx.rng:next_real_range(0.0, math.max(st.total_weight, 0.0001))
        local acc = 0.0
        local chosen = st.types[#st.types].type_id
        for _, entry in ipairs(st.types) do
            acc = acc + entry.weight
            if roll <= acc then
                chosen = entry.type_id
                break
            end
        end
        local impl = api:impl_of('jass.common', 'CreateItem')
        if impl then
            return impl(ctx, chosen, H.real(x, 'PlaceRandomItem'), H.real(y, 'PlaceRandomItem'))
        end
        return ctx.handle:create('item', {
            type_id = chosen,
            x = H.real(x, 'PlaceRandomItem'),
            y = H.real(y, 'PlaceRandomItem'),
            alive = true,
        })
    end

    api:impls_table('jass.common', common)
    return common
end

return R
