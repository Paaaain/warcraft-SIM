-- tests/test_import.lua — import 相对路径 / require / 模块缓存
local function define(h)
    h.test('import: 相对路径与 init.lua', function()
        local main = h.write_tmp('importproj/main.lua', [[
            local mod = import '.mod'
            local sub = import '.sub'
            local engine = import 'engine'
            TEST = {
                mod = mod.value,
                sub = sub.value,
                engine = engine.value,
                same = (import '.mod') == mod,
            }
        ]])
        h.write_tmp('importproj/mod.lua', 'return { value = 42 }')
        h.write_tmp('importproj/sub/init.lua', 'return { value = 7 }')
        h.write_tmp('importproj/engine/init.lua', 'return { value = "engine" }')
        local rt = h.runtime()
        h.truthy(rt:load_script(main))
        local t = rawget(_G, 'TEST')
        h.eq(t.mod, 42)
        h.eq(t.sub, 7)
        h.eq(t.engine, 'engine')
        h.truthy(t.same, '重复 import 返回同一模块')
    end)

    h.test('import: 中文文件名', function()
        local main = h.write_tmp('importproj2/main.lua', [[
            local m = import '.模块'
            TEST = { value = m.value }
        ]])
        h.write_tmp('importproj2/模块.lua', 'return { value = "中文模块可用" }')
        local rt = h.runtime()
        h.truthy(rt:load_script(main))
        h.eq(rawget(_G, 'TEST').value, '中文模块可用')
    end)

    h.test('import: 找不到模块时报错带候选路径', function()
        local rt = h.runtime()
        local ok = rt:run_source([[
            local m = import '.不存在'
        ]], '=import_missing')
        h.falsy(ok)
        h.match(h.errors_text(rt), '找不到模块')
    end)

    h.test('require: jass 模块与全局常量', function()
        local rt = h.runtime()
        rt:run_source([[
            local common = require 'jass.common'
            TEST = {
                has_create = type(common.CreateUnit) == 'function',
                constant = RACE_HUMAN,
                aggregate = type(jass.CreateGroup) == 'function',
            }
        ]])
        local t = rawget(_G, 'TEST')
        h.truthy(t.has_create)
        h.eq(t.constant, 1)
        h.truthy(t.aggregate)
    end)
end

return define
