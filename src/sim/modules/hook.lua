-- sim/modules/hook.lua — 可在本地 Lua 调用路径上生效的 jass.hook
--
-- 用法与真实平台一致：给 hook.<native名> 赋一个函数即安装钩子，回调最后一个参数
-- 是原函数；赋 nil/其他非函数值可卸载。SIM 没有独立的 JASS VM，因此同时替换
-- jass.common / jass.code 模块函数与同名全局函数，使 Lua 侧调用也能被拦截。
local M = {}

function M.new(ctx, api)
    local hook = {}
    local active = {}

    local function find_original(name)
        for _, mod_name in ipairs { 'jass.common', 'jass.code' } do
            local module = api.modules[mod_name]
            local fn = module and module[name]
            if type(fn) == 'function' then return fn, module end
        end
        return nil, nil
    end

    local function uninstall(name)
        local entry = active[name]
        if not entry then return false end
        active[name] = nil
        if entry.module[name] == entry.dispatcher then
            entry.module[name] = entry.real
        end
        if entry.replaced_global and rawget(_G, name) == entry.dispatcher then
            rawset(_G, name, entry.global_original)
        end
        return true
    end

    local function install(name, fn)
        local existing = active[name]
        if existing then
            existing.fn = fn
            return true
        end
        local original, module = find_original(name)
        if not original then return false end

        local entry
        local function dispatcher(...)
            local current = active[name]
            if current and type(current.fn) == 'function' then
                local count = select('#', ...)
                local args = table.pack(...)
                args[count + 1] = current.real
                return current.fn(table.unpack(args, 1, count + 1))
            end
            return original(...)
        end
        local global_original = rawget(_G, name)
        local replaced_global = global_original == original
        if replaced_global then rawset(_G, name, dispatcher) end
        module[name] = dispatcher
        entry = {
            name = name,
            fn = fn,
            real = original,
            module = module,
            original = original,
            global_original = global_original,
            replaced_global = replaced_global,
            dispatcher = dispatcher,
        }
        active[name] = entry
        return true
    end

    setmetatable(hook, {
        __index = function(_, key)
            local entry = active[key]
            if entry then return entry.fn end
            -- 与 YDWE 一致：未安装 hook 的名称读取为 nil；原函数由
            -- 已安装 hook 的最后一个参数提供。安装前的原函数可从 jass.common/
            -- jass.code 模块直接获取。
            return nil
        end,
        __newindex = function(_, key, value)
            if type(key) ~= 'string' then return end
            if type(value) == 'function' then
                install(key, value)
            else
                uninstall(key)
            end
        end,
        __metatable = false,
    })
    return hook
end

return M
