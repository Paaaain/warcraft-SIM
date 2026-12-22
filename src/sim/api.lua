-- sim/api.lua — 根据 data/api_db.lua 构建 jass 模块函数表
--
-- 设计要点：
--   * 每个注解函数都生成一个 Lua 函数；第一步查实现表，找不到就落到“通用层”；
--   * 通用层按注解返回类型给默认值：
--       - 对象类型（unit/ability/item/location/...）→ 生成一个自动占位对象（见 sim/object_types.lua），
--         同一个函数的多次调用返回同一个占位对象，脚本可以像真实句柄一样使用/销毁它；
--       - 枚举类句柄（race/playercolor/...）→ 0；
--       - 数组 → 空 table；数字/布尔/字符串 → 0/false/""；
--   * 记录每个未实现 native 的调用位置与次数（--stubs 报告）。
local U = require 'sim.util'
local ObjectTypes = require 'sim.object_types'

local API = {}
API.__index = API

local function strip_nullable(t)
    t = t:gsub('%?$', '')
    local first = t:match '^([^|]+)'
    return first or t
end

API.strip_nullable = strip_nullable

function API.new(ctx, db)
    local self = setmetatable({
        ctx             = ctx,
        db              = db,
        modules         = {}, -- module -> table
        impls           = {}, -- module -> name -> fn
        stub_stats      = {}, -- "module.name" -> {count, site, time}
        call_counts     = {},
        calls           = 0,
        impl_calls      = 0,
        stub_calls      = 0,
        synthetic_cache = {}, -- "module.name#index" -> 自动占位对象
        synthetic_stats = {}, -- "module.name#index" -> {module,name,type,calls,created,site,object}
    }, API)

    for mod_name, mod in pairs(db.modules) do
        local t = {}
        self.modules[mod_name] = t
        for fname, sig in pairs(mod.functions) do
            t[fname] = self:make_wrapper(mod_name, fname, sig)
        end
        for cname, value in pairs(mod.constants) do
            t[cname] = value
        end
        self.impls[mod_name] = {}
    end

    self:build_aliases()
    return self
end

--- 把一个函数签名生成为可调用包装
function API:make_wrapper(mod_name, fname, sig)
    local api = self
    return function(...)
        api.calls = api.calls + 1
        local impls = api.impls[mod_name]
        local impl = impls and impls[fname]
        if impl then
            api.impl_calls = api.impl_calls + 1
            local key = mod_name .. '.' .. fname
            local cc = api.call_counts[key]
            if cc then cc.count = cc.count + 1 else api.call_counts[key] = { count = 1 } end
            return impl(api.ctx, ...)
        end
        return api:stub(mod_name, fname, sig, ...)
    end
end

--- 通用层：没有实现时按注解返回默认值，并记录调用
function API:stub(mod_name, fname, sig, ...)
    local key = mod_name .. '.' .. fname
    local rec = self.stub_stats[key]
    if not rec then
        rec = {
            module = mod_name,
            name = fname,
            count = 0,
            site = U.callsite(2, self.ctx.simRoot),
            time = self.ctx.sched and self.ctx.sched.now or 0,
            params = sig.params,
            returns = sig.returns,
        }
        self.stub_stats[key] = rec
        if self.ctx.cfg and self.ctx.cfg.warn_stubs then
            self.ctx:emit(('warning: 未实现的 native %s（首次调用于 %s）'):format(key, rec.site or '?'), 'warn')
        end
    end
    rec.count = rec.count + 1
    self.stub_calls = self.stub_calls + 1

    local returns = sig.returns
    if #returns == 0 then
        return
    end
    local values = {}
    for i = 1, #returns do
        values[i] = self:default_value(returns[i], mod_name, fname, i)
    end
    return table.unpack(values, 1, #returns)
end

--- 注解返回类型分类
---@return string kind  boolean|number|string|array|object|enum|any
---@return string|nil base_type 去掉 [] / ? / 联合类型后的类型名
function API:value_kind(type_name)
    local t = strip_nullable(type_name)
    if t:sub(-2) == '[]' then return 'array', t:sub(1, -3) end
    if t == 'boolean' then return 'boolean', t end
    if t == 'string' then return 'string', t end
    if t == 'integer' or t == 'real' or t == 'number' or t == 'float' then return 'number', t end
    if t == 'any' or t == 'unknown' or t == 'table' or t == 'nil' then return 'any', t end
    if self.db.object_types[t] then return 'object', t end
    if self.db.types[t] then return 'enum', t end
    return 'any', t
end

--- 注解返回类型 -> 默认值
---@param type_name string
---@param mod_name string? 用于记录自动占位对象来源
---@param fname string?
---@param index integer? 返回值序号（多返回值时每个返回值单独缓存）
function API:default_value(type_name, mod_name, fname, index)
    local kind, base = self:value_kind(type_name)
    if kind == 'boolean' then return false end
    if kind == 'string' then return '' end
    if kind == 'number' then return 0 end
    if kind == 'array' then
        -- 返回类型是数组（如 unit[]）：给空数组，保证 for/ipairs 不炸
        return {}
    end
    if kind == 'object' then
        if mod_name and fname then
            return self:synthetic_object(mod_name, fname, index or 1, base)
        end
        -- 没有调用上下文时只给类型化空对象，不进入缓存
        return ObjectTypes.create(self.ctx, self, base, 'sim.api')
    end
    if kind == 'enum' then
        -- handle 系的枚举类型（race/playercolor/...）用整数表示
        return 0
    end
    return nil
end

--- 获取/创建一个“自动占位对象”：未实现 native 的返回类型是 unit/ability/item 等时使用。
--- 同一个 native 的同一个返回值位置始终返回同一个对象（脚本可以比较引用、放进单位组、销毁）。
function API:synthetic_object(mod_name, fname, index, type_name)
    local origin = mod_name .. '.' .. fname
    local key = origin .. '#' .. tostring(index)
    local cached = self.synthetic_cache[key]
    if cached then
        local rec = self.ctx.handle:rec_of(cached)
        if rec and not rec.destroyed then
            local stat = self.synthetic_stats[key]
            if stat then stat.calls = stat.calls + 1 end
            return cached
        end
        self.synthetic_cache[key] = nil
    end

    local obj = ObjectTypes.create(self.ctx, self, type_name, origin)
    if obj == nil then return nil end
    self.synthetic_cache[key] = obj

    local stat = self.synthetic_stats[key]
    if not stat then
        stat = {
            module = mod_name,
            name = fname,
            type = type_name,
            calls = 0,
            created = 0,
            site = U.callsite(3, self.ctx.simRoot),
            object = obj,
        }
        self.synthetic_stats[key] = stat
    end
    stat.calls = stat.calls + 1
    stat.created = stat.created + 1
    stat.object = obj
    return obj
end

--- 按调用次数排序的自动占位对象统计
function API:synthetic_list(limit, sort_by_calls)
    local list = {}
    for _, stat in pairs(self.synthetic_stats) do
        list[#list + 1] = stat
    end
    table.sort(list, function(a, b)
        if sort_by_calls and a.calls ~= b.calls then return a.calls > b.calls end
        if a.name ~= b.name then return a.name < b.name end
        return a.type < b.type
    end)
    if limit and limit > 0 and #list > limit then
        local out = {}
        for i = 1, limit do out[i] = list[i] end
        return out, #list
    end
    return list, #list
end

--- 注册一个 native 实现
function API:impl(mod_name, fname, fn)
    self.impls[mod_name] = self.impls[mod_name] or {}
    self.impls[mod_name][fname] = fn
end

--- 批量注册：api:impls_table('jass.common', { CreateUnit = fn, ... })
function API:impls_table(mod_name, tbl)
    for name, fn in pairs(tbl) do
        self:impl(mod_name, name, fn)
    end
end

function API:impl_of(mod_name, fname)
    local t = self.impls[mod_name]
    return t and t[fname]
end

--- 平台接口 DzXxx / Xxx 双写法
function API:build_aliases()
    local japi = self.modules['jass.japi']
    if not japi then return end
    local dbmod = self.db.modules['jass.japi']
    if not dbmod then return end
    local added = {}
    for fname, sig in pairs(dbmod.functions) do
        local short = fname:match '^Dz(.+)$'
        if short and japi[short] == nil then
            japi[short] = self:make_wrapper('jass.japi', short, sig)
            local impl = self:impl_of('jass.japi', fname)
            if impl then self:impl('jass.japi', short, impl) end
            added[#added + 1] = short
        end
        local long = 'Dz' .. fname
        if japi[long] == nil and dbmod.functions[long] == nil then
            japi[long] = self:make_wrapper('jass.japi', long, sig)
            local impl = self:impl_of('jass.japi', fname)
            if impl then self:impl('jass.japi', long, impl) end
        end
    end
    self.alias_count = #added
end

--- 注册脚本里 register_japi("native Xxx takes ... returns ...") 声明的接口
---@param definition string
function API:register_japi(definition)
    local japi = self.modules['jass.japi']
    if not japi then return end
    local count = 0
    local text = tostring(definition or '')
    -- 支持一行或多行 native 声明
    for line in text:gmatch '[^\r\n]+' do
        local name, takes, returns = line:match
            '^%s*constant%s+native%s+([%w_]+)%s+takes%s+([%w_%s_,]+)%s+returns%s+([%w_%s_]+)%s*$'
        if not name then
            name, takes, returns = line:match
                '^%s*native%s+([%w_]+)%s+takes%s+([%w_%s_,]+)%s+returns%s+([%w_%s_]+)%s*$'
        end
        if not name then
            -- 也接受 `返回类型 名称(参数类型...)` 这种简化写法
            local ret, fname, arglist = line:match '^%s*([%w_]+)[%s%*]+([%w_]+)%s*%((.*)%)%s*$'
            if ret and fname then
                name, returns, takes = fname, ret, arglist
            end
        end
        if name then
            local params = {}
            for ptype in tostring(takes or ''):gmatch '[^,%s]+' do
                if ptype ~= 'nothing' then
                    params[#params + 1] = { name = 'arg' .. (#params + 1), type = ptype }
                end
            end
            local rets = {}
            local rtype = U.trim(tostring(returns or ''))
            if rtype ~= '' and rtype ~= 'nothing' then
                for rt in rtype:gmatch '[^,%s]+' do rets[#rets + 1] = rt end
            end
            local sig = { params = params, returns = rets }
            local existing_impl = self:impl_of('jass.japi', name)
            local forward_from, forward_impl
            if not existing_impl then
                for _, mod_name in ipairs { 'jass.common', 'jass.code', 'jass.ai' } do
                    local impl = self:impl_of(mod_name, name)
                    if impl then
                        forward_from, forward_impl = mod_name, impl
                        break
                    end
                end
            end
            local wrapper = self:make_wrapper('jass.japi', name, sig)
            japi[name] = wrapper
            self.db.modules['jass.japi'].functions[name] = sig
            if not existing_impl and forward_impl then
                -- 有些项目用 register_japi 把已在 common/code/ai 实现的 native 重新声明到 jass.japi；
                -- 这里自动转发已有实现，避免它退化成通用占位/返回 nil。
                self:impl('jass.japi', name, function(ctx, ...)
                    return forward_impl(ctx, ...)
                end)
            end
            count = count + 1
        end
    end
    return count
end

--- 常量安装到全局
function API:install_constants(env)
    local installed, skipped = 0, 0
    for _, mod in pairs(self.db.modules) do
        for name, value in pairs(mod.constants) do
            if value ~= nil and rawget(env, name) == nil then
                rawset(env, name, value)
                installed = installed + 1
            elseif value == nil then
                skipped = skipped + 1
            end
        end
    end
    return installed, skipped
end

--- 覆盖统计
function API:coverage()
    local total, implemented = 0, 0
    local per_module = {}
    for mod_name, mod in pairs(self.db.modules) do
        local n, imp = 0, 0
        for fname in pairs(mod.functions) do
            n = n + 1
            if self:impl_of(mod_name, fname) then imp = imp + 1 end
        end
        per_module[mod_name] = { total = n, implemented = imp }
        total = total + n
        implemented = implemented + imp
    end
    return implemented, total, per_module
end

--- 按调用次数排序的未实现 native 列表
function API:stub_list(limit, sort_by_count)
    local list = {}
    for _, rec in pairs(self.stub_stats) do
        list[#list + 1] = rec
    end
    table.sort(list, function(a, b)
        if sort_by_count and a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    if limit and limit > 0 then
        local out = {}
        for i = 1, math.min(#list, limit) do out[i] = list[i] end
        return out, #list
    end
    return list, #list
end

return API
