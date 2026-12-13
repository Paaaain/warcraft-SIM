-- sim/object_types.lua — 句柄对象类型注册表（unit / ability / item / location …）
--
-- 背景：注解数据库里声明了每个函数“返回什么类型”，但本地不可能实现全部 3000+ native。
-- 通用层（sim/api.lua）遇到未实现函数时，会按注解返回类型走这里：
--   * transient / persistent 对象类型 → 生成一个“自动占位对象”并缓存，脚本可以继续往下跑；
--   * 枚举类句柄（race / playercolor / …）→ 返回 0；
--   * 数字/布尔/字符串 → 返回 0 / false / ""。
--
-- 每个类型可以有工厂函数（优先复用已实现的 Create* 原生函数，保证 state 结构一致），
-- 没有工厂时退化为“带空 state 的对应类型句柄”，所以新增类型不需要改通用层。
local U = require 'sim.util'

local M = {}

-----------------------------------------------------------------------------
-- 泄漏分类（唯一事实来源；sim/leak.lua 与 report 都从这里取）
-----------------------------------------------------------------------------
M.TRANSIENT = {
    location           = true,
    group              = true,
    force              = true,
    rect               = true,
    region             = true,
    boolexpr           = true,
    conditionfunc      = true,
    filterfunc         = true,
    trigger            = true,
    timer              = true,
    timerdialog        = true,
    dialog             = true,
    button             = true,
    quest              = true,
    questitem          = true,
    defeatcondition    = true,
    effect             = true,
    texttag            = true,
    sound              = true,
    lightning          = true,
    image              = true,
    ubersplat          = true,
    weathereffect      = true,
    trackable          = true,
    fogmodifier        = true,
    leaderboard        = true,
    multiboard         = true,
    multiboarditem     = true,
    terraindeformation = true,
    camerasetup        = true,
    unitpool           = true,
    itempool           = true,
    dzeffectgroup      = true,
    frame              = true,
    framehandle        = true,
    texture            = true,
    fontstring         = true,
    simpleframe        = true,
    commandbutton      = true,
}

M.PERSISTENT = {
    unit = true,
    item = true,
    destructable = true,
    player = true,
    ability = true,
    buff = true,
    hashtable = true,
    gamecache = true,
}

M.OWNED = {
    event = true, triggeraction = true, triggercondition = true,
}

function M.classify(type_name)
    if M.TRANSIENT[type_name] then return 'transient' end
    if M.PERSISTENT[type_name] then return 'persistent' end
    if M.OWNED[type_name] then return 'owned' end
    return 'other'
end

-----------------------------------------------------------------------------
-- 工厂
-----------------------------------------------------------------------------
-- type -> function(ctx, api) -> handle
M.FACTORIES = {}

local function factory(type_name, fn)
    M.FACTORIES[type_name] = fn
end

--- 注册/覆盖一个对象类型的工厂（地图工程可用来提供自己的默认对象）
---@param type_name string  注解中的类型名，如 'unit' / 'ability' / 'item'
---@param fn fun(ctx:table, api:table):table
function M.register(type_name, fn)
    M.FACTORIES[type_name] = fn
end

--- 调用已实现的 native 来创建对象（保证各模块 state 结构一致）
local function via_native(api, module, name, ...)
    local fn = api:impl_of(module, name)
    if not fn then return nil end
    local ok, result = pcall(fn, api.ctx, ...)
    if ok then return result end
    return nil
end

local function raw(ctx, type_name, state)
    return ctx.handle:create(type_name, state or {})
end

local GROUP_STATE = function() return { list = {}, set = {} } end
local TIMER_STATE = function()
    return {
        timeout = 0.0,
        periodic = false,
        running = false,
        paused = false,
        callback = nil,
        generation = 0
    }
end
local TRIGGER_STATE = function()
    return {
        conditions = {},
        actions = {},
        registrations = {},
        enabled = true,
        wait_on_sleeps = false,
        eval_count = 0,
        exec_count = 0
    }
end

factory('unit', function(ctx) return ctx:create_unit(ctx:player(0), 0, 0.0, 0.0, 270.0) end)
factory('widget', function(ctx) return ctx:create_unit(ctx:player(0), 0, 0.0, 0.0, 270.0) end)
factory('item', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateItem', 0, 0.0, 0.0)
        or raw(ctx, 'item', {
            type_id = 0,
            x = 0.0,
            y = 0.0,
            charges = 1,
            level = 0,
            alive = true,
            visible = true,
            invulnerable = false,
            user_data = 0
        })
end)
factory('destructable', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateDestructable', 0, 0.0, 0.0, 270.0, 1.0, 0)
        or raw(ctx, 'destructable', {
            type_id = 0,
            x = 0.0,
            y = 0.0,
            z = 0.0,
            life = 100.0,
            max_life = 100.0,
            alive = true,
            invulnerable = false,
            occluder_height = 0.0,
            user_data = 0
        })
end)
factory('ability', function(ctx)
    return raw(ctx, 'ability', { id = 0, level = 1, permanent = false })
end)
factory('buff', function(ctx)
    return raw(ctx, 'buff', { id = 0, stacks = 1 })
end)
factory('player', function(ctx) return ctx:player(0) end)
factory('group', function(ctx, api) return via_native(api, 'jass.common', 'CreateGroup') or raw(ctx, 'group', GROUP_STATE()) end)
factory('force', function(ctx, api) return via_native(api, 'jass.common', 'CreateForce') or raw(ctx, 'force', GROUP_STATE()) end)
factory('trigger', function(ctx, api) return via_native(api, 'jass.common', 'CreateTrigger') or raw(ctx, 'trigger', TRIGGER_STATE()) end)
factory('timer', function(ctx, api) return via_native(api, 'jass.common', 'CreateTimer') or raw(ctx, 'timer', TIMER_STATE()) end)
factory('location', function(ctx, api) return via_native(api, 'jass.common', 'Location', 0.0, 0.0) or raw(ctx, 'location', { x = 0.0, y = 0.0, z = 0.0 }) end)
factory('rect',
    function(ctx, api) return via_native(api, 'jass.common', 'Rect', -64.0, -64.0, 64.0, 64.0) or raw(ctx, 'rect', { minx = -64.0, miny = -64.0, maxx = 64.0, maxy = 64.0 }) end)
factory('region', function(ctx, api) return via_native(api, 'jass.common', 'CreateRegion') or raw(ctx, 'region', { rects = {}, cells = {} }) end)
factory('boolexpr', function(ctx) return raw(ctx, 'boolexpr', { fn = function() return true end, kind = 'auto' }) end)
factory('conditionfunc', function(ctx) return raw(ctx, 'conditionfunc', { fn = function() return true end, kind = 'condition' }) end)
factory('filterfunc', function(ctx) return raw(ctx, 'filterfunc', { fn = function() return true end, kind = 'filter' }) end)
factory('triggeraction', function(ctx) return raw(ctx, 'triggeraction', {}) end)
factory('triggercondition', function(ctx) return raw(ctx, 'triggercondition', {}) end)
factory('event', function(ctx) return raw(ctx, 'event', { family = 'unknown' }) end)
factory('dialog', function(ctx, api) return via_native(api, 'jass.common', 'DialogCreate') or raw(ctx, 'dialog', { message = '', buttons = {} }) end)
factory('button', function(ctx) return raw(ctx, 'button', { text = '', hotkey = 0, dialog = nil }) end)
factory('quest', function(ctx, api) return via_native(api, 'jass.common', 'CreateQuest') or raw(ctx, 'quest', { title = '', description = '', items = {} }) end)
factory('questitem', function(ctx) return raw(ctx, 'questitem', { description = '', completed = false }) end)
factory('defeatcondition', function(ctx) return raw(ctx, 'defeatcondition', { description = '' }) end)
factory('leaderboard', function(ctx, api) return via_native(api, 'jass.common', 'CreateLeaderboard') or raw(ctx, 'leaderboard', { items = {} }) end)
factory('multiboard', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateMultiboard')
        or raw(ctx, 'multiboard', { rows = 0, cols = 0, items = {}, title = '' })
end)
factory('multiboarditem', function(ctx)
    return raw(ctx, 'multiboarditem', { row = 1, col = 1, value = '', style = 0 })
end)
factory('texttag', function(ctx, api) return via_native(api, 'jass.common', 'CreateTextTag') or raw(ctx, 'texttag', { text = '', size = 0.0 }) end)
factory('effect', function(ctx, api)
    return via_native(api, 'jass.common', 'AddSpecialEffect', '', 0.0, 0.0)
        or raw(ctx, 'effect', { model = '', x = 0.0, y = 0.0, z = 0.0 })
end)
factory('sound', function(ctx)
    return raw(ctx, 'sound', {
        path = '',
        volume = 127,
        playing = false,
        looping = false,
        duration = 0.0,
        channel = 0,
        pitch = 1.0
    })
end)
factory('image', function(ctx)
    return raw(ctx, 'image', {
        path = '',
        x = 0.0,
        y = 0.0,
        z = 0.0,
        width = 0.0,
        height = 0.0,
        visible = true,
        color = nil
    })
end)
factory('ubersplat', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateUbersplat', 0.0, 0.0, '', 255, 255, 255, 255, false, false)
        or raw(ctx, 'ubersplat', { x = 0.0, y = 0.0, name = '' })
end)
factory('lightning', function(ctx, api)
    return via_native(api, 'jass.common', 'AddLightning', '', false, 0.0, 0.0, 0.0, 0.0)
        or raw(ctx, 'lightning', { code = '', x1 = 0.0, y1 = 0.0, x2 = 0.0, y2 = 0.0 })
end)
factory('weathereffect', function(ctx)
    return raw(ctx, 'weathereffect', { effect_id = 0, enabled = false })
end)
factory('fogmodifier', function(ctx)
    return raw(ctx, 'fogmodifier', { enabled = false })
end)
factory('timerdialog', function(ctx)
    return raw(ctx, 'timerdialog', { timer = nil, title = '', displayed = false })
end)
factory('trackable', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateTrackable', '', 0.0, 0.0, 0.0, 0.0)
        or raw(ctx, 'trackable', { model = '', x = 0.0, y = 0.0, z = 0.0, facing = 0.0 })
end)
factory('camerasetup', function(ctx, api)
    return via_native(api, 'jass.common', 'CreateCameraSetup')
        or raw(ctx, 'camerasetup', { fields = {}, x = 0.0, y = 0.0 })
end)
factory('hashtable', function(ctx, api) return via_native(api, 'jass.common', 'InitHashtable') or raw(ctx, 'hashtable', { parents = {} }) end)
factory('gamecache', function(ctx, api) return via_native(api, 'jass.common', 'InitGameCache', 'sim-auto') or raw(ctx, 'gamecache', { name = 'sim-auto', entries = {} }) end)
factory('unitpool', function(ctx, api) return via_native(api, 'jass.common', 'CreateUnitPool') or raw(ctx, 'unitpool', { types = {}, total_weight = 0.0 }) end)
factory('itempool', function(ctx, api) return via_native(api, 'jass.common', 'CreateItemPool') or raw(ctx, 'itempool', { types = {}, total_weight = 0.0 }) end)
factory('terraindeformation', function(ctx) return raw(ctx, 'terraindeformation', {}) end)
factory('dzeffectgroup', function(ctx) return raw(ctx, 'dzeffectgroup', { effects = {} }) end)
factory('commandbutton', function(ctx) return raw(ctx, 'commandbutton', {}) end)
factory('frame', function(ctx, api)
    return via_native(api, 'jass.japi', 'CreateFrame', 'FRAME', nil, 0)
        or raw(ctx, 'frame', { kind = 'FRAME', text = '', width = 0.0, height = 0.0, visible = true })
end)
factory('framehandle', function(ctx, api)
    return via_native(api, 'jass.japi', 'CreateFrame', 'FRAME', nil, 0)
        or raw(ctx, 'framehandle', { kind = 'FRAME', text = '', width = 0.0, height = 0.0, visible = true })
end)
factory('simpleframe', function(ctx, api)
    return via_native(api, 'jass.japi', 'CreateSimpleFrame', 'SIM', nil, 0)
        or raw(ctx, 'simpleframe', { kind = 'SIMPLEFRAME', text = '', visible = true })
end)

-----------------------------------------------------------------------------
-- 创建/缓存
-----------------------------------------------------------------------------
--- 创建一个自动占位对象并打上标记
---@param ctx table
---@param api table
---@param type_name string
---@param origin string  例如 "jass.common.GetUnitAbility"
function M.create(ctx, api, type_name, origin)
    local h
    local f = M.FACTORIES[type_name]
    if f then
        local ok, result = pcall(f, ctx, api)
        if ok then h = result end
    end
    if h == nil then
        -- 没有工厂或工厂失败：仍然返回对应类型的空对象，保证脚本能拿到句柄
        local ok, result = pcall(ctx.handle.create, ctx.handle, type_name, {})
        if ok then h = result end
    end
    if h == nil then return nil end
    local rec = ctx.handle:rec_of(h)
    if rec then
        rec.synthetic = true
        rec.synthetic_by = origin
        rec.synthetic_type = type_name
        rec.synthetic_at = ctx.sched and ctx.sched.now or 0
        if not rec.site then rec.site = U.callsite(3, ctx.simRoot) end
    end
    return h
end

return M
