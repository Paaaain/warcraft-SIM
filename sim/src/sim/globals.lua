-- sim/src/sim/globals.lua — basic.lua 里的全局环境：PATH/import/register_japi/post_message
local U = require 'sim.util'

local G = {}

local TYPE_DEFAULTS = {
    boolean = false,
    integer = 0,
    real = 0.0,
    number = 0.0,
    string = '',
    handle = 0,
    unit = 0,
}

function G.install(ctx)
    local cfg = ctx.cfg

    -- 生成的全局变量
    for _, gv in ipairs(ctx.db.globalvars or {}) do
        local value = gv.value
        if value == nil then value = TYPE_DEFAULTS[gv.type or 'string'] end
        rawset(_G, gv.name, value)
    end

    rawset(_G, 'PATH', cfg.path ~= '' and cfg.path or '')
    rawset(_G, 'LOGPATH', cfg.log_path ~= '' and cfg.log_path or cfg.data_dir)
    rawset(_G, 'MAPVERSION', cfg.map_version or '')
    rawset(_G, 'BUILDDATE', cfg.build_date or '')
    rawset(_G, 'LOCAL', cfg.local_mode ~= false)
    rawset(_G, 'MAPNAME', cfg.map_name or 'SimMap')
    rawset(_G, 'SAFEMAPNAME', (cfg.map_name or 'SimMap'):gsub('[^%w_]', '_'))
    rawset(_G, 'WARVERSION', cfg.war_version or '1.27a')

    -- package.path：sim 源码 + 被测脚本目录
    local simSrc = cfg.sim_root .. '/src/?.lua;' .. cfg.sim_root .. '/src/?/init.lua'
    local scriptRoot = (cfg.path ~= '' and (cfg.path .. '/?.lua;' .. cfg.path .. '/?/init.lua')) or ''
    local parts = { simSrc }
    if scriptRoot ~= '' then parts[#parts + 1] = scriptRoot end
    parts[#parts + 1] = package.path
    package.path = table.concat(parts, ';')

    -- import：支持相对路径导入
    local loaded = {}
    local function resolveRelative(name, callerDir)
        local dots = name:match '^(%.*)' or ''
        local rest = name:sub(#dots + 1)
        local dir = callerDir
        local ups = #dots - 1
        for _ = 1, math.max(0, ups) do dir = U.dirname(dir) end
        local rel = rest:gsub('%.', '/') .. '.lua'
        return dir .. '/' .. rel
    end

    rawset(_G, 'import', function(moduleName)
        local name = tostring(moduleName or '')
        local info = debug.getinfo(2, 'S')
        local source = info and info.source or ''
        local callerDir = cfg.path ~= '' and cfg.path or '.'
        if source:sub(1, 1) == '@' then
            callerDir = U.dirname(source:sub(2))
        end

        if name:sub(1, 1) ~= '.' then
            local ok, result = pcall(require, name)
            if ok then return result end
            -- 再试脚本目录下的同名文件
            local cand = callerDir .. '/' .. name:gsub('%.', '/') .. '.lua'
            if U.file_exists(cand) then
                name = './' .. name
            else
                error(('import: 找不到模块 %q\n%s'):format(tostring(moduleName), tostring(result)), 2)
            end
        end

        local path = resolveRelative(name, callerDir)
        if loaded[path] ~= nil then return loaded[path] end
        local chunk, err = loadfile(path)
        if not chunk then
            error(('import: 加载失败 %s\n%s'):format(path, tostring(err)), 2)
        end
        local result = chunk()
        if result == nil then result = true end
        loaded[path] = result
        return result
    end)

    -- register_japi：解析 JASS 风格声明并注册到 jass.japi
    local function mapType(jassType)
        local t = (jassType or ''):lower()
        if t == 'integer' then return 'integer' end
        if t == 'real' then return 'real' end
        if t == 'boolean' then return 'boolean' end
        if t == 'string' then return 'string' end
        if t == 'nothing' or t == '' then return nil end
        if t == 'code' then return 'code' end
        if t == 'handle' then return 'handle' end
        if t == 'unit' then return 'unit' end
        if t == 'player' then return 'player' end
        if t == 'group' then return 'group' end
        if t == 'timer' then return 'timer' end
        if t == 'trigger' then return 'trigger' end
        if t == 'location' then return 'location' end
        if t == 'rect' then return 'rect' end
        if t == 'item' then return 'item' end
        if t == 'effect' then return 'effect' end
        return 'integer'
    end

    rawset(_G, 'register_japi', function(definition)
        local text = tostring(definition or '')
        ctx.registeredJapi = ctx.registeredJapi or {}
        local count = 0
        for line in (text .. '\n'):gmatch '([^\n]*)\n' do
            local kind, name, args, ret = line:match '^%s*(%a+)%s+([%w_]+)%s+takes%s+(.-)%s+returns%s+(%w+)'
            if name then
                local params = {}
                if args and args:lower() ~= 'nothing' and args ~= '' then
                    for _, token in ipairs(U.split(args, ',')) do
                        local typ, pname = token:match '^%s*(%w+)%s*([%w_]*)'
                        if typ then
                            params[#params + 1] = { pname ~= '' and pname or ('arg' .. (#params + 1)), mapType(typ) }
                        end
                    end
                end
                local rtype = mapType(ret)
                local sig = { name = name, params = params, returns = rtype and { rtype } or {} }
                ctx.sigOf['jass.japi'][name] = sig
                local fn = function(...)
                    if rtype == nil then return nil end
                    if rtype == 'integer' then return 0 end
                    if rtype == 'real' then return 0.0 end
                    if rtype == 'boolean' then return false end
                    if rtype == 'string' then return '' end
                    return nil
                end
                ctx:def('jass.japi', name, fn)
                ctx.api['jass.japi'][name] = fn
                ctx.registeredJapi[name] = sig
                count = count + 1
            end
        end
        return count
    end)

    -- post_message：记录到 ctx.messages（不真的联网）
    rawset(_G, 'post_message', function(url, body)
        ctx.messages[#ctx.messages + 1] = {
            kind = 'post', url = tostring(url or ''), body = tostring(body or ''), at = ctx.sched.now,
        }
    end)

    -- 常用调试入口（地图脚本里偶尔会用）
    rawset(_G, 'print', rawget(_G, 'print'))
end

return G
