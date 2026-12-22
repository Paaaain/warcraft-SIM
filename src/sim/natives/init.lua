-- sim/natives/init.lua — native 实现模块注册表
--
-- 每个模块返回 { install = function(ctx, api) ... end }，内部用
-- api:impls_table('jass.common', { Name = function(ctx, ...) ... end }) 注册实现。
-- 没注册的函数由 sim/api.lua 的通用层兜底（返回类型默认值 + 计入 --stubs 报告）。
local M = {}

local MODULES = {
    'sim.natives.common_core',
    'sim.natives.common_event',
    'sim.natives.common_group',
    'sim.natives.common_game',
    'sim.natives.common_unit',
    'sim.natives.common_ui',
    'sim.natives.common_data',
    'sim.natives.common_event_ext',
    'sim.natives.common_world_ext',
    'sim.natives.common_meta_ext',
    'sim.natives.common_data_ext',
    'sim.natives.japi',
    'sim.natives.bj',
    'sim.natives.japi_unit_ext',
    'sim.natives.japi_misc_ext',
    'sim.natives.japi_compat_ext',
    'sim.natives.code_ext_a',
    'sim.natives.code_ext_b',
    'sim.natives.ai',
}

function M.install(ctx, api)
    local installed = {}
    for _, name in ipairs(MODULES) do
        local ok, mod = pcall(require, name)
        if ok and type(mod) == 'table' and type(mod.install) == 'function' then
            local ok2, err = pcall(mod.install, ctx, api)
            if not ok2 then
                error(string.format('native 模块 %s 安装失败: %s', name, tostring(err)), 0)
            end
            installed[#installed + 1] = name
        elseif not ok then
            -- 模块文件缺失时给出明确提示，而不是静默忽略
            error(string.format('无法加载 native 模块 %s: %s', name, tostring(mod)), 0)
        end
    end
    ctx.native_modules = installed
end

return M
