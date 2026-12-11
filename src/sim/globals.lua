-- sim/src/sim/globals.lua — basic.lua 里的全局环境：PATH/import/register_japi/post_message
local U = require 'sim.util'
local JassSource = require 'sim.jass_source'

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

    -- 地图脚本按“句柄就是整数”的运行时编写，经常用 %d 格式化句柄。
    -- sim 的对象句柄是 table（为了 __gc 泄漏检测），这里在 string.format 里自动转成 id。
    if not package.__sim_format_wrapped then
        package.__sim_format_wrapped = true
        local raw_format = string.format
        local NUMERIC_SPEC = { d = true, i = true, o = true, u = true, x = true, X = true, c = true }
        string.format = function(fmt, ...)
            if type(fmt) ~= 'string' then return raw_format(fmt, ...) end
            -- LuaJIT/5.1 接受 C 的空格标志（如 % 7s），5.4 会报 invalid conversion
            fmt = fmt:gsub('%%([%-%+ #0]*)(%d*)', function(flags, width)
                if flags:find(' ', 1, true) then flags = flags:gsub(' ', '') end
                return '%' .. flags .. width
            end)
            local n = select('#', ...)
            if n == 0 then return raw_format(fmt) end
            local args = table.pack(...)
            local argIndex = 0
            local i = 1
            while i <= #fmt do
                local ch = fmt:sub(i, i)
                if ch == '%' then
                    local j = i + 1
                    if fmt:sub(j, j) == '%' then
                        i = j + 1
                    else
                        while j <= #fmt and fmt:sub(j, j):match '[%-%+ #0%d%.%$]' do j = j + 1 end
                        local spec = fmt:sub(j, j)
                        if spec ~= '' then
                            argIndex = argIndex + 1
                            local value = args[argIndex]
                            if NUMERIC_SPEC[spec] and type(value) == 'table' then
                                local rec = rawget(value, '__rec')
                                if rec then args[argIndex] = rec.id end
                            end
                        end
                        i = j + 1
                    end
                else
                    i = i + 1
                end
            end
            return raw_format(fmt, table.unpack(args, 1, args.n))
        end
    end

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
        local chunk, err = U.loadfile(path)
        if not chunk then
            error(('import: 加载失败 %s\n%s'):format(path, tostring(err)), 2)
        end
        local result = chunk()
        if result == nil then result = true end
        loaded[path] = result
        return result
    end)

    -- register_japi：解析 JASS 风格声明并注册到 jass.japi
    -- 与 Jass/Base、Jass/Japi 下的 .j 文件使用同一个解析器。
    rawset(_G, 'register_japi', function(definition)
        local declarations = JassSource.parse(definition)
        ctx.registeredJapi = ctx.registeredJapi or {}
        local count = 0
        for _, declaration in ipairs(declarations) do
            local name = declaration.name
            local sig = JassSource.toSig(declaration)
            ctx.sigOf['jass.japi'][name] = sig
            -- 已经实现过语义的接口保持真实行为（例如 DzGetMouseX / DzFrameSetText）
            if not ctx:has('jass.japi', name) then
                local rtype = sig.returns[1]
                local fallback = function(...)
                    if rtype == nil then return nil end
                    if rtype == 'integer' then return 0 end
                    if rtype == 'real' then return 0.0 end
                    if rtype == 'boolean' then return false end
                    if rtype == 'string' then return '' end
                    return nil
                end
                ctx:def('jass.japi', name, fallback)
                -- jass.common 里有同名实现时直接复用（如 UnitAlive）
                if ctx.sigOf['jass.common'][name] then
                    ctx.semantic['jass.japi'][name] = function(...) return ctx:common(name)(...) end
                end
            end
            ctx.api['jass.japi'][name] = nil
            ctx.registeredJapi[name] = sig
            count = count + 1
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
