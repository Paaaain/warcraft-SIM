-- tests/test_common_coverage.lua — jass.common 全量覆盖回归保护
local function define(h)
    h.test('覆盖: jass.common 全部 native 均有独立实现且扩展模块已装载', function()
        local rt = h.runtime()
        local total = 0
        local missing = {}
        for name in pairs(rt.api.db.modules['jass.common'].functions) do
            total = total + 1
            if not rt.api:impl_of('jass.common', name) then
                missing[#missing + 1] = name
            end
        end
        table.sort(missing)
        h.truthy(total >= 1160, 'jass.common 函数数量异常: ' .. total)
        h.eq(#missing, 0, '仍走通用层的 jass.common: ' .. table.concat(missing, ', '))

        local loaded = {}
        for _, name in ipairs(rt.ctx.native_modules or {}) do loaded[name] = true end
        for _, suffix in ipairs({ 'event_ext', 'world_ext', 'meta_ext', 'data_ext' }) do
            h.truthy(loaded['sim.natives.common_' .. suffix], suffix .. ' 模块未装载')
        end
    end)
end

return define
