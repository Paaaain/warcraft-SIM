-- tests/test_common_coverage.lua — jass.common/code/japi/ai 全量覆盖回归保护
local function define(h)
    h.test('覆盖: jass.common/code/japi/ai 全部 native 均有独立实现', function()
        local rt = h.runtime()
        local expected = {
            ['jass.common'] = 1163,
            ['jass.code'] = 925,
            ['jass.japi'] = 1159,
            ['jass.ai'] = 243,
        }
        for _, module in ipairs({ 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }) do
            local total = 0
            local missing = {}
            for name in pairs(rt.api.db.modules[module].functions) do
                total = total + 1
                if not rt.api:impl_of(module, name) then
                    missing[#missing + 1] = name
                end
            end
            table.sort(missing)
            h.eq(total, expected[module], module .. ' 函数数量异常: ' .. total)
            h.eq(#missing, 0, '仍走通用层的 ' .. module .. ': ' .. table.concat(missing, ', '))
        end
        local implemented, total = rt.api:coverage()
        h.eq(total, 3490)
        h.eq(implemented, total, '所有注解 native 都应脱离通用层')

        local loaded = {}
        for _, name in ipairs(rt.ctx.native_modules or {}) do loaded[name] = true end
        for _, suffix in ipairs({ 'event_ext', 'world_ext', 'meta_ext', 'data_ext' }) do
            h.truthy(loaded['sim.natives.common_' .. suffix], suffix .. ' 模块未装载')
        end
        for _, name in ipairs({
            'sim.natives.code_ext_a', 'sim.natives.code_ext_b',
            'sim.natives.japi_unit_ext', 'sim.natives.japi_misc_ext', 'sim.natives.ai',
        }) do
            h.truthy(loaded[name], name .. ' 模块未装载')
        end
    end)
end

return define
