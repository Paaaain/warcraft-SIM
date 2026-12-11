-- sim/src/sim/extras.lua — jass.debug/log/console/storm/lni/slk/selector/hook/globals/message
--                         以及 ffi / lpeglabel / yasio / network / snapshot / debugger
local U      = require 'sim.util'
local Bignum = require 'sim.bignum'
local Lpeg   = require 'sim.lpeg_sim'
local Yasio  = require 'sim.yasio_sim'

local E      = {}

-- ---------------------------------------------------------------------------
-- LNI 解析（简化版：section + key=value + 数组 + [default]/[enum]）
-- ---------------------------------------------------------------------------
local function parseLni(text)
    local data, default, enum = {}, {}, {}
    local section = data
    local sectionName = nil
    local lines = {}
    for line in (text .. '\n'):gmatch '([^\n]*)\n' do
        lines[#lines + 1] = line:gsub('\r$', ''):gsub('//.*$', '')
    end

    local i = 1
    local function parseValue(token)
        token = U.trim(token)
        local quoted = token:match '^"(.*)"$' or token:match "^'(.*)'$"
        if quoted then
            return (quoted:gsub('\\(.)', function(c)
                local map = { n = '\n', t = '\t', r = '\r' }
                return map[c] or c
            end))
        end
        if token:match '^%{' then
            local body = token:match '^{(.*)}$' or ''
            local arr = {}
            -- 先按顶层逗号切分（忽略 {} 内部的逗号）
            local parts, depth, start = {}, 0, 1
            for i = 1, #body do
                local ch = body:sub(i, i)
                if ch == '{' then
                    depth = depth + 1
                elseif ch == '}' then
                    depth = depth - 1
                elseif ch == ',' and depth == 0 then
                    parts[#parts + 1] = body:sub(start, i - 1)
                    start = i + 1
                end
            end
            parts[#parts + 1] = body:sub(start)
            for _, part in ipairs(parts) do
                local k, v = part:match '^%s*([^=]-)%s*=%s*(.+)$'
                if k and k ~= '' then
                    arr[U.trim(k)] = parseValue(v)
                else
                    local v2 = parseValue(part)
                    if v2 ~= nil then arr[#arr + 1] = v2 end
                end
            end
            return arr
        end
        local num = tonumber(token)
        if num then return num end
        if token == 'true' then return true end
        if token == 'false' then return false end
        if token == '' then return nil end
        return token
    end

    while i <= #lines do
        local line = U.trim(lines[i])
        i = i + 1
        if line == '' then
            -- skip
        elseif line:match '^%[.*%]$' then
            local name = line:match '^%[(.*)%]$'
            if name == 'default' then
                section = default
            elseif name == 'enum' then
                section = enum
            else
                -- 支持 [link.mallitem] 这样的嵌套 section
                local cur = data
                for part in name:gmatch '[^%.]+' do
                    if type(cur[part]) ~= 'table' then cur[part] = {} end
                    cur = cur[part]
                end
                section = cur
            end
            sectionName = name
        else
            local key, rest = line:match '^([^=]-)%s*=%s*(.*)$'
            if key and key ~= '' then
                key = U.trim(key)
                local numKey = tonumber(key)
                if numKey and math.type(numKey) == 'integer' then key = numKey end
                -- 支持跨行数组
                if rest:match '^%{' and not rest:match '%}' then
                    while i <= #lines do
                        rest = rest .. ' ' .. U.trim(lines[i])
                        i = i + 1
                        if rest:match '%}' then break end
                    end
                end
                section[key] = parseValue(rest)
            end
        end
    end

    return data, default, enum
end

-- ---------------------------------------------------------------------------
-- FFI 支持（声明记录 + 安全桩，不执行真实 C 调用）
-- ---------------------------------------------------------------------------
local function makeFfi(ctx)
    local ffi = {
        os = 'Windows',
        arch = 'x64',
        C = setmetatable({}, {
            __index = function()
                return setmetatable({}, {
                    __call = function() return 0 end,
                    __index = function() return 0 end,
                })
            end,
        }),
    }
    ffi.abi = function() return false end
    ffi.cdef = function(defs) ffi._decls = (ffi._decls or '') .. '\n' .. tostring(defs or '') end
    ffi.load = function(name)
        return setmetatable({}, {
            __index = function()
                return function(...)
                    if ctx.cfg.ffi_strict then
                        error(('ffi(sim): 不能真实调用 C 函数（%s）'):format(tostring(name)), 2)
                    end
                    return 0
                end
            end,
        })
    end

    local CDATA = {}
    CDATA.__index = function(t, k)
        local data = rawget(t, '_data')
        return data[k]
    end
    CDATA.__newindex = function(t, k, v)
        rawget(t, '_data')[k] = v
    end
    CDATA.__len = function(t) return #rawget(t, '_data') end
    CDATA.__tostring = function(t) return 'cdata(sim)' end

    local function newCdata(nelem)
        local data = {}
        if nelem then
            for i = 1, nelem do data[i] = 0 end
        end
        return setmetatable({ _data = data }, CDATA)
    end

    ffi.new = function(ct, nelem, ...)
        if type(ct) == 'string' and ct:match '%[%]' then
            return newCdata(math.tointeger(nelem) or 1)
        end
        return newCdata(nelem and math.tointeger(nelem) or nil)
    end
    ffi.typeof = function(ct) return ct end
    ffi.cast = function(ct, v)
        local cdata = newCdata(nil)
        cdata[0] = v
        return cdata
    end
    ffi.metatype = function(ct, mt) return ct end
    ffi.gc = function(cdata, finalizer) return cdata end
    ffi.sizeof = function(ct, nelem)
        local sizes = { int = 4, unsigned = 4, char = 1, short = 2, long = 8, float = 4, double = 8, bool = 1, ['void*'] = 8 }
        if type(ct) == 'string' then
            local base = ct:match '^([%w_]+)'
            return (sizes[base] or 4) * (math.tointeger(nelem) or 1)
        end
        return 4 * (math.tointeger(nelem) or 1)
    end
    ffi.alignof = function(ct) return 4 end
    ffi.offsetof = function(ct, field) return 0 end
    ffi.istype = function(ct, obj) return true end
    ffi.errno = function(newerr) return 0 end
    ffi.string = function(ptr, len)
        if type(ptr) == 'string' then return ptr end
        return ''
    end
    ffi.copy = function() end
    ffi.fill = function() end

    -- ffi.cb 的 set/free
    local cbMethods = {}
    function cbMethods.set(self, f) rawset(self, '_fn', f) end

    function cbMethods.free(self) rawset(self, '_fn', nil) end

    ffi._cbMethods = cbMethods
    return ffi
end

-- ---------------------------------------------------------------------------
-- 安装
-- ---------------------------------------------------------------------------
function E.install(ctx)
    local cfg = ctx.cfg
    local consts = ctx.consts

    -- jass.runtime ------------------------------------------------------
    local rt = ctx.api['jass.runtime']
    rt.console = false
    rt.version = _VERSION
    rt.handle_level = cfg.handle_level or 2
    rt.sleep = false
    rt.catch_crash = true
    rt.debugger = 0
    rt.error_handle = function(err)
        local ok, msg = pcall(tostring, err)
        if not ok then msg = 'error' end
        local ok2, tb = pcall(debug.traceback, msg, 2)
        return ok2 and tb or msg
    end

    -- jass.debug --------------------------------------------------------
    local dbg = ctx.api['jass.debug']
    dbg.functiondef = function(code) return {} end
    dbg.globaldef = function(name)
        return ctx.globalTypes and ctx.globalTypes[name] or 'integer'
    end
    dbg.handledef = function(h)
        local rec = ctx.handle:rec(h)
        if not rec then return { type = nil, reference = 0 } end
        return { type = rec.type, reference = rec.refs }
    end
    dbg.currentpos = function() return '', 0 end
    dbg.handlemax = function() return ctx.handle:maxID() end
    dbg.handlecount = function() return ctx.handle:count() end
    dbg.h2i = function(h)
        if h == nil then return 0 end
        return ctx.handle:id(h) or 0
    end
    dbg.i2h = function(id)
        return ctx.handle:handle(math.tointeger(id) or 0)
    end
    dbg.handle_ref = function(h) ctx.handle:ref(h) end
    dbg.handle_unref = function(h) ctx.handle:unref(h) end
    dbg.gchash = function() end

    -- jass.log ----------------------------------------------------------
    local log = ctx.api['jass.log']
    local levels = { trace = 1, debug = 2, info = 3, warn = 4, error = 5, fatal = 6 }
    log.level = 'trace'
    log.path = nil
    ctx.logs = {}
    local function logAt(level, ...)
        local cur = levels[log.level] or 1
        if levels[level] < cur then return end
        local text = U.nowrap(...)
        ctx.logs[#ctx.logs + 1] = { level = level, text = text, at = ctx.sched.now }
        if log.path then
            local path = log.path
            if path:sub(1, 1) ~= '/' and not path:match '^%a:' then
                path = (cfg.log_path ~= '' and cfg.log_path or cfg.data_dir) .. '/' .. path
            end
            local f = io.open(U.ansi(path), 'ab')
            if f then
                f:write(('[%8.3f][%s] %s\n'):format(ctx.sched.now, level, text))
                f:close()
            end
        end
        if cfg.verbose then
            io.write(('[log:%s] %s\n'):format(level, text))
        end
    end
    log.trace = function(...) logAt('trace', ...) end
    log.debug = function(...) logAt('debug', ...) end
    log.info = function(...) logAt('info', ...) end
    log.warn = function(...) logAt('warn', ...) end
    log.error = function(...) logAt('error', ...) end
    log.fatal = function(...) logAt('fatal', ...) end

    -- jass.console ------------------------------------------------------
    local console = ctx.api['jass.console']
    console.enable = false
    console.write = function(...) io.write(U.nowrap(...), '\n') end
    console.read = function(callback)
        ctx.sched:schedule(ctx.sched.now, function()
            if callback then callback(nil) end
        end, 'console-read')
    end

    -- jass.storm --------------------------------------------------------
    local storm = ctx.api['jass.storm']
    local function resolvePath(path)
        path = tostring(path or '')
        if path:sub(1, 1) == '/' or path:match '^%a:' then return path end
        return cfg.data_dir .. '/' .. path
    end
    storm.load = function(path)
        local data = U.read_file(resolvePath(path))
        if data == nil and cfg.fixtures_dir ~= '' then
            local p = tostring(path or '')
            if p:sub(1, 1) ~= '/' and not p:match '^%a:' then
                data = U.read_file(cfg.fixtures_dir .. '/' .. p)
            end
        end
        return data
    end
    storm.save = function(path, data)
        local p = resolvePath(path)
        local dir = U.dirname(p)
        U.mkdir(dir)
        local ok, err = pcall(U.write_file, p, tostring(data or ''))
        if not ok then
            ctx.errors[#ctx.errors + 1] = { message = tostring(err), at = ctx.sched.now }
            return false
        end
        return true
    end

    -- jass.lni ----------------------------------------------------------
    local lniParse = function(text, name, options)
        local ok, a, b, c = pcall(parseLni, tostring(text or ''))
        if not ok then
            ctx.errors[#ctx.errors + 1] = { message = 'LNI 解析失败: ' .. tostring(a) }
            return {}, {}, {}
        end
        return a, b, c
    end
    ctx.api['jass.lni'] = lniParse

    -- jass.slk ----------------------------------------------------------
    local slk = ctx.api['jass.slk']
    slk.misc = {}
    slk.miscsData = {}
    for class, values in pairs(consts) do
        local sub = class:match '^misc%.([%w_]+)$'
        if sub then
            slk.misc[sub] = values
            slk.miscsData[sub] = values
        end
    end
    -- 没有真实 SLK 数据时，按需生成空记录（地图里大量 slk.xxx[id].field 读取）
    local function autoRecord()
        local mt = {}
        mt.__index = function(t, k)
            if k == nil then return nil end
            -- 技能记录至少要有 Order（地图用它作为 play_skills 的键）
            local v = { Order = k }
            rawset(t, k, v)
            return v
        end
        return setmetatable({}, mt)
    end
    for _, name in ipairs { 'unit', 'item', 'destructable', 'doodad', 'ability', 'buff', 'upgrade' } do
        slk[name] = autoRecord()
    end

    -- jass.selector -----------------------------------------------------
    local selector = ctx.api['jass.selector']
    selector.hero = function()
        local heroes = {}
        for _, data in ipairs(ctx.units) do
            if data.hero and not data.dead then heroes[#heroes + 1] = data.handle end
        end
        return heroes
    end

    -- jass.hook ---------------------------------------------------------
    local hook = setmetatable({}, {
        __index = function(_, k)
            local o = ctx.hookOverrides[k]
            if o ~= nil then return o end
            local base = ctx.baseCommon[k]
            if base == nil then
                -- 按需构造基础实现（访问 common 模块会填充 baseCommon）
                local value = ctx.api['jass.common'][k]
                base = ctx.baseCommon[k]
                if base == nil then return value end
            end
            return base
        end,
        __newindex = function(_, k, v)
            local common = ctx.api['jass.common']
            if v == nil then
                ctx.hookOverrides[k] = nil
                local base = ctx.baseCommon[k]
                if base ~= nil then rawset(common, k, base) end
            else
                -- 先确保原实现已缓存（hook.CreateUnit 里通常会调用捕获的原函数）
                if ctx.baseCommon[k] == nil and ctx.hookOverrides[k] == nil then
                    local _ = common[k]
                end
                ctx.hookOverrides[k] = v
                rawset(common, k, v)
            end
        end,
    })
    ctx.api['jass.hook'] = hook

    -- jass.globals ------------------------------------------------------
    -- 用代理表 + 独立存储，保证每次赋值都会触发变量事件
    local storage = {}
    local globals = setmetatable({}, {
        __index = function(_, k) return storage[k] end,
        __newindex = function(_, k, v)
            storage[k] = v
            if ctx.globals then
                ctx:emit('variable', { name = k, value = v })
            end
        end,
        __pairs = function()
            return next, storage, nil
        end,
    })
    ctx.api['jass.globals'] = globals
    ctx.globals = globals

    -- jass.message ------------------------------------------------------
    local msg = ctx.api['jass.message']
    msg.order_enable_debug = false
    msg.hook = function(m) return false end
    msg.order_hook = function(m) return false end
    msg.mouse = function() return ctx.input.mouseX, ctx.input.mouseY end
    msg.screen_to_world = function(x, y) return x, y end
    msg.world_to_screen = function(x, y, z) return x, y end
    msg.button = function(x, y)
        local b = ctx.input.buttons[(x or 0) .. ',' .. (y or 0)]
        if not b then return 0, 0, 0 end
        return b.ability or 0, b.order or 0, b.flag or 0
    end
    msg.common_selector = function() return 0, 0, 0 end
    msg.selection = function()
        return ctx.api['jass.common'].GetSelectedUnit()
    end
    msg.load_window_infos = function() return {} end
    msg.unit_overhead = function() return 0.0 end
    msg.order_immediate = function(order, state, flags)
        local u = ctx.api['jass.common'].GetSelectedUnit()
        if u then return ctx.api['jass.common'].IssueImmediateOrder(u, order) end
        return false
    end
    msg.order_point = function(order, state, x, y, flags)
        local u = ctx.api['jass.common'].GetSelectedUnit()
        if u then return ctx.api['jass.common'].IssuePointOrder(u, order, x, y) end
        return false
    end
    msg.order_target = function(order, state, x, y, widget, flags)
        local u = ctx.api['jass.common'].GetSelectedUnit()
        if u then return ctx.api['jass.common'].IssueTargetOrder(u, order, widget) end
        return false
    end
    msg.origin_load = function(path)
        local p = tostring(path or '')
        if p:sub(1, 1) ~= '/' and not p:match '^%a:' then
            p = (cfg.path ~= '' and cfg.path or cfg.data_dir) .. '/' .. p
        end
        return U.read_file(p) or ''
    end
    -- 原生列表（handle 列表）；地图只用 create_list / 枚举，用普通表足以模拟
    msg.create_list = function() return {} end
    msg.list_add = function(list, handle)
        if type(list) == 'table' then list[#list + 1] = handle end
    end
    msg.list_remove = function(list, handle)
        if type(list) ~= 'table' then return end
        for i = #list, 1, -1 do
            if list[i] == handle then table.remove(list, i) end
        end
    end
    msg.list_enum_range = function(list, x, y, range)
        local out = {}
        local r2 = (range or 0.0) * (range or 0.0)
        for _, handle in ipairs(list or {}) do
            local u = ctx:unit(handle)
            if u then
                local dx, dy = u.x - (x or 0.0), u.y - (y or 0.0)
                if dx * dx + dy * dy <= r2 then out[#out + 1] = handle end
            end
        end
        return out
    end

    -- jass.bignum -------------------------------------------------------
    local bn = ctx.api['jass.bignum']
    bn.new = Bignum.new
    bn.hex = Bignum.hex
    bn.bin = Bignum.bin
    bn.sha1 = Bignum.sha1

    -- snapshot / debugger ----------------------------------------------
    local snapshotFn = function(...)
        local n = select('#', ...)
        if n <= 1 then
            local v = ...
            if type(v) == 'table' then
                local copy = U.deepcopy(v)
                copy.handles = ctx.handle:snapshot()
                copy.time = ctx.sched.now
                return copy
            end
            return v
        end
        local values = table.pack(...)
        local out = {}
        for i = 1, n do out[i] = U.deepcopy(values[i]) end
        out.handles = ctx.handle:snapshot()
        out.time = ctx.sched.now
        return out
    end
    ctx.api['snapshot'] = snapshotFn
    ctx.api['debugger'] = true

    -- ffi ---------------------------------------------------------------
    local ffi = makeFfi(ctx)
    -- 给 ffi.cb 的对象挂上 set/free
    local cbMt = {}
    cbMt.__index = ffi._cbMethods
    ffi.new_callback = function()
        return setmetatable({ _fn = nil }, cbMt)
    end
    ctx.api['ffi'] = ffi

    -- lpeglabel ---------------------------------------------------------
    local lpeg = {}
    for k, v in pairs(Lpeg) do lpeg[k] = v end
    lpeg.Pattern = Lpeg.P ''
    ctx.api['lpeglabel'] = lpeg

    -- yasio / network ---------------------------------------------------
    local yasio = Yasio.new(ctx)
    yasio.cb = function() return setmetatable({ _fn = nil }, ffi._cbMethods) end
    ctx.api['yasio'] = yasio
    local network = ctx.api['network']
    network.set_yasio_update_callback = function(callback)
        ctx.networkCallback = callback
        ctx.sched:schedule(ctx.sched.now, function()
            if ctx.networkCallback then pcall(ctx.networkCallback) end
        end, 'network-update')
    end
    network.dispatch = function()
        if ctx.networkCallback then return ctx.networkCallback() end
    end
    network.yasio = yasio

    -- require 支持 -------------------------------------------------------
    local special = { ['jass.lni'] = true, snapshot = true, debugger = true }
    for name, value in pairs(ctx.api) do
        package.preload[name] = function() return value end
    end
    -- jass.japi 的别名
    package.preload['jass.blizzard'] = function() return ctx.api['jass.japi'] end
end

return E
