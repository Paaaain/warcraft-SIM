-- sim/src/sim/context.lua — 虚拟运行时上下文
--
-- 负责：加载生成的 API 数据、装配模块表、属性记忆、句柄/调度/泄漏子系统，
-- 并把各子系统的语义实现挂到 ctx.semantic[module][name] 上。
local U = require 'sim.util'
local Handle = require 'sim.handle'
local Sched = require 'sim.scheduler'
local Leak = require 'sim.leak'
local Generic = require 'sim.generic'

local Ctx = {}
Ctx.__index = Ctx

local VALUE_TYPES = {
    frame = true,
    texture = true,
    fontstring = true,
    sprite = true,
    region2d = true,
    commandbutton = true,
    video = true,
    model = true,
}

local CTOR_TYPES = {
    CreateFrame = 'frame',
    CreateFrameByTagName = 'frame',
    CreateSimpleFrame = 'frame',
    CreateSimpleRegion = 'frame',
    CreateSimpleTexture = 'texture',
    CreateSimpleFontString = 'fontstring',
    CreateSimpleSprite = 'sprite',
    CreateCommandButton = 'commandbutton',
    CreateVideo = 'video',
    CreateModel = 'model',
}

local DEFAULT_CFG = {
    trace = true,
    strict_use_after_destroy = false,
    seed = 0,
    war_version = '1.27a',
    map_name = 'SimMap',
    path = '',
    log_path = '',
    data_dir = 'sim/.data',
    handle_level = 2,
    verbose = false,
}

function Ctx.new(opts)
    local self = setmetatable({}, Ctx)
    opts = opts or {}
    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do cfg[k] = v end
    for k, v in pairs(opts) do cfg[k] = v end
    self.cfg = cfg

    -- 生成数据
    self.db = require 'api_db'
    self.consts = require 'constants'
    self.types = require 'types'

    -- 子系统
    self.handle = Handle.create(cfg)
    self.sched = Sched.new { on_error = function(err) self:onRuntimeError(err) end }
    self.handle:setClock(function() return self.sched.now end)
    self.leak = Leak.new(self.handle, { ignore = cfg.ignore_types })
    self.generic = Generic.new(self)

    -- 模块索引
    self.sigOf = {}
    self.moduleNames = {}
    self.seenModule = {}
    local function addModule(name)
        if name == '_G' then return end
        if self.seenModule[name] then return end
        self.seenModule[name] = true
        self.moduleNames[#self.moduleNames + 1] = name
        self.sigOf[name] = {}
    end
    for name, m in pairs(self.db.modules) do
        addModule(name)
        for _, fn in ipairs(m.functions or {}) do
            self.sigOf[name][fn.name] = fn
        end
    end
    for class in pairs(self.consts) do
        if class:match '^jass%.' then addModule(class) end
    end
    table.sort(self.moduleNames)

    self.semantic = {}
    self.api = {}
    self.props = {}
    self.stub = { calls = {}, order = {}, total = 0 }
    self.errors = {}
    self.messages = {}
    self.printed = {}
    self.lastCreated = setmetatable({}, { __mode = 'v' })
    self.hookOverrides = {}
    self.baseCommon = {}
    self.handle.onCreate = function(rec, obj)
        self.lastCreated[rec.type] = obj or rec.id
        if self.bootstrapping then rec.leakIgnore = true end
    end

    self.stub.record = function(module, name)
        local key = module .. '.' .. name
        local rec = self.stub.calls[key]
        if rec then
            rec.count = rec.count + 1
        else
            self.stub.calls[key] = { count = 1 }
            self.stub.order[#self.stub.order + 1] = key
        end
        self.stub.total = self.stub.total + 1
    end

    -- 世界状态
    self.players = {}
    self.units = {}
    self.items = {}
    self.destructables = {}
    self.regions = {}
    self.triggers = {}
    self.timers = {}
    self.unitTypes = {}
    self.responses = {}
    self.extraModules = {}

    -- 子系统
    require 'sim.world'.install(self)
    require 'sim.geometry'.install(self)
    require 'sim.events'.install(self)
    require 'sim.store'.install(self)
    require 'sim.ui'.install(self)
    require 'sim.frames'.install(self)

    -- 模块表
    self:buildModules()

    -- 语义实现
    require 'sim.natives_common'.install(self)
    require 'sim.natives_bj'.install(self)
    require 'sim.natives_ai'.install(self)
    require 'sim.natives_japi'.install(self)
    require 'sim.extras'.install(self)

    -- 常量初始化表达式（如 bj_lastCreatedGroup = CreateGroup()）
    self:resolveConstantInits()

    -- 全局环境
    require 'sim.globals'.install(self)
    return self
end

function Ctx:isValueHandleType(t)
    return VALUE_TYPES[t] == true
end

function Ctx:valueTypeForCtor(name)
    local t = CTOR_TYPES[name]
    if t then return t end
    local base = name:gsub('^Create', ''):gsub('^Simple', ''):gsub('ByTagName$', '')
    if base == '' then return nil end
    local cand = base:gsub('^(%u)', string.lower)
    if VALUE_TYPES[cand] then return cand end
    return nil
end

function Ctx:onRuntimeError(err)
    self.errors[#self.errors + 1] = { message = tostring(err), at = self.sched.now }
end

function Ctx:setProp(id, key, packed)
    local bag = self.props[id]
    if not bag then
        bag = {}
        self.props[id] = bag
    end
    bag[key] = packed
end

function Ctx:getProp(id, key)
    local bag = self.props[id]
    return bag and bag[key]
end

function Ctx:clearProps(id)
    self.props[id] = nil
end

-- 嵌套常量表：jass.message.keyboard 之类
function Ctx:nestedFor(module)
    local simple = module:match '^jass%.(.+)$' or module
    local nested = {}
    for class, values in pairs(self.consts) do
        local owner, sub = class:match '^([%w_]+)%.([%w_]+)$'
        if owner == simple and sub then
            nested[sub] = nested[sub] or {}
            for k, v in pairs(values) do nested[sub][k] = v end
        end
    end
    return nested
end

function Ctx:buildModules()
    for _, name in ipairs(self.moduleNames) do
        local consts = self.consts[name]
        local sigs = self.sigOf[name] or {}
        local nested = self:nestedFor(name)
        local self_ = self

        local tbl = {}
        local mt = {}
        mt.__index = function(t, key)
            local cv = consts and consts[key]
            if cv ~= nil then
                if type(cv) == 'table' and cv.init then
                    local v = self_:evalInit(cv.init)
                    consts[key] = v
                    rawset(t, key, v)
                    return v
                end
                rawset(t, key, cv)
                return cv
            end
            local sig = sigs[key]
            if sig then
                if name == 'jass.common' then
                    -- 勾子（jass.hook）在调用时生效，允许替换后立即影响 jass.common 调用
                    local hook = self_.hookOverrides[key]
                    if hook ~= nil then return hook end
                    local base = self_.semantic[name] and self_.semantic[name][key]
                    base = base or self_.generic:make(name, key, sig)
                    self_.baseCommon[key] = base
                    local wrapper = function(...)
                        local override = self_.hookOverrides[key]
                        if override ~= nil then return override(...) end
                        return base(...)
                    end
                    rawset(t, key, wrapper)
                    return wrapper
                end
                local sem = self_.semantic[name] and self_.semantic[name][key]
                local fn = sem or self_.generic:make(name, key, sig)
                rawset(t, key, fn)
                return fn
            end
            local sub = nested[key]
            if sub then
                rawset(t, key, sub)
                return sub
            end
            return nil
        end
        setmetatable(tbl, mt)
        self.api[name] = tbl
    end
end

function Ctx:evalInit(expr)
    local env = setmetatable({}, {
        __index = function(_, k)
            for _, mod in ipairs { 'jass.common', 'jass.code', 'jass.ai', 'jass.japi' } do
                local api = self.api[mod]
                local v = api and api[k]
                if v ~= nil then return v end
            end
            error('未知初始化标识符: ' .. tostring(k), 0)
        end,
    })
    local chunk, err = load('return ' .. expr, '=init', 't', env)
    if not chunk then
        self.errors[#self.errors + 1] = { message = '常量初始化失败: ' .. tostring(err), at = 0 }
        return nil
    end
    local ok, value = pcall(chunk)
    if not ok then
        self.errors[#self.errors + 1] = { message = '常量初始化失败: ' .. tostring(value), at = 0 }
        return nil
    end
    return value
end

function Ctx:resolveConstantInits()
    -- 这些是 .meta 里等价于 bj_ 全局变量的引擎对象（如 bj_lastCreatedGroup），
    -- 不该被算进脚本的泄漏统计
    self.bootstrapping = true
    for class, values in pairs(self.consts) do
        for k, v in pairs(values) do
            if type(v) == 'table' and v.init then
                values[k] = self:evalInit(v.init)
            end
        end
    end
    self.bootstrapping = false
end

-- 常用语义入口
function Ctx:def(module, name, fn)
    self.semantic[module] = self.semantic[module] or {}
    self.semantic[module][name] = fn
end

function Ctx:defs(module, table_)
    for name, fn in pairs(table_) do self:def(module, name, fn) end
end

function Ctx:has(module, name)
    return self.semantic[module] ~= nil and self.semantic[module][name] ~= nil
end

-- 取 native 函数（延迟绑定，避免安装顺序问题）
function Ctx:native(module, name)
    local api = self.api[module]
    return api and api[name]
end

function Ctx:common(name) return self.api['jass.common'][name] end

function Ctx:bj(name) return self.api['jass.code'][name] end

function Ctx:ai(name) return self.api['jass.ai'][name] end

function Ctx:japi(name) return self.api['jass.japi'][name] end

-- 访问 .meta 外的自定义模块（ffi/lpeglabel/...）
function Ctx:module(name)
    return self.api[name]
end

return Ctx
