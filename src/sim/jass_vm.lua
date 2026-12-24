-- sim/jass_vm.lua — 每个 SIM 运行时共享的 Rust JASS 虚拟机实例
--
-- 句柄 ID 与计数由 Rust VM（crates/jass-vm-lua 的 Bridge::handles）维护：
-- Handle.new 在初始化上下文时先取得同一个 VM 实例，之后 jass.globals 在
-- 玩家/句柄初始化完成后把生成的 prelude 与 war3map.j 加载进该实例。
-- 这样从第一个 player 句柄开始，created/destroyed/alive/max/counts 都由 VM
-- 分配与统计；Lua 只保留句柄状态、代理对象和泄漏记录。
local U = require 'sim.util'

local M = {}

local vm_module

local function load_vm_module(root, configured)
    if vm_module then return vm_module end
    local candidates = {}
    local explicit = configured
    if type(explicit) ~= 'string' or explicit == '' then
        explicit = rawget(_G, 'JASS_VM_DLL')
    end
    if type(explicit) == 'string' and explicit ~= '' then candidates[#candidates + 1] = explicit end
    candidates[#candidates + 1] = U.joinpath(root or rawget(_G, 'SIM_ROOT') or '.', 'bin', 'jass_vm.dll')
    local errors = {}
    for _, path in ipairs(candidates) do
        local loader, err = package.loadlib(path, 'luaopen_jass_vm')
        if loader then
            local ok, mod = pcall(loader)
            if ok and type(mod) == 'table' then
                vm_module = mod
                return mod
            end
            errors[#errors + 1] = tostring(mod)
        else
            errors[#errors + 1] = tostring(err)
        end
    end
    return nil, ('无法加载 Rust JASS VM DLL（jass_vm.dll）: %s'):format(table.concat(errors, '; '))
end

--- 取得（必要时创建）当前 ctx 的 JASS VM 实例。
---@param ctx table
---@return table|nil vm
---@return string|nil error
function M.get(ctx)
    if not ctx then return nil, 'JASS VM requires a SIM context' end
    if ctx.jass_vm then return ctx.jass_vm end
    local cfg = ctx.cfg or {}
    local dll, load_error = load_vm_module(ctx.simRoot, cfg.jass_vm_dll)
    if not dll then return nil, load_error end
    local vm = dll.new()
    ctx.jass_vm = vm
    return vm
end

--- 供诊断/测试查询已加载的 DLL 模块（不创建 VM 实例）。
function M.loaded()
    return vm_module
end

return M
