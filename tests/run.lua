-- tests/run.lua — 测试入口
--
--   bin\lua53.exe tests\run.lua [过滤关键字]
--
-- 每个 test_*.lua 返回一个函数，在其中用 helper.test(name, fn) 注册用例。
local function dirname(p)
    local d = tostring(p):gsub('\\', '/'):match('^(.*)/[^/]*$')
    return d or '.'
end

local TESTS_DIR = dirname((arg and arg[0] or './tests/run.lua'):gsub('\\', '/'))
local SIM_ROOT = dirname(TESTS_DIR)
rawset(_G, 'SIM_ROOT', SIM_ROOT)

package.path = table.concat({
    SIM_ROOT .. '/src/?.lua',
    SIM_ROOT .. '/src/?/init.lua',
    SIM_ROOT .. '/tests/?.lua',
    package.path,
}, ';')

local H = require 'helper'

local TEST_FILES = {
    'test_handles',
    'test_scheduler',
    'test_events',
    'test_groups',
    'test_game',
    'test_data',
    'test_leak',
    'test_errors',
    'test_import',
    'test_auto_objects',
    'test_integration',
    'test_common_event_ext',
    'test_common_world_ext',
    'test_common_meta_ext',
    'test_common_data_ext',
    'test_common_coverage',
    'test_ffi_ext',
    'test_lni',
    'test_slk',
    'test_lni_objects',
    'test_combat',
    'test_code_ext_a',
    'test_code_ext_b',
    'test_ai',
    'test_japi_unit_ext',
    'test_japi_misc_ext',
    'test_frame_handle',
    'test_gchash',
    'test_debug',
    'test_message',
    'test_host_modules',
    'test_lni_base',
    'test_globals',
    'test_host_dependencies',
    'test_skill',
}

local filter = arg and arg[1] or nil
local load_failures = {}

print('魔兽虚拟 Sim 测试')
print(string.rep('=', 50))

for _, name in ipairs(TEST_FILES) do
    local ok, mod = pcall(require, name)
    if not ok then
        if tostring(mod):find("module '" .. name .. "' not found", 1, true) then
            -- 文件不存在（对应模块还没实现）→ 跳过
        else
            load_failures[#load_failures + 1] = { name = name, err = tostring(mod) }
            print(string.format('[加载失败] %s: %s', name, tostring(mod)))
        end
    elseif type(mod) == 'function' then
        local ok2, err = pcall(mod, H)
        if not ok2 then
            load_failures[#load_failures + 1] = { name = name, err = tostring(err) }
            print(string.format('[加载失败] %s: %s', name, tostring(err)))
        end
    end
end

local total, passed, failed = 0, 0, 0
local failures = {}
for _, case in ipairs(H.tests) do
    if not filter or case.name:find(filter, 1, true) then
        total = total + 1
        local ok, err = pcall(case.fn, H)
        if ok then
            passed = passed + 1
            io.write('  [PASS] ', case.name, '\n')
        else
            failed = failed + 1
            io.write('  [FAIL] ', case.name, '\n         ', tostring(err):gsub('\n', '\n         '), '\n')
            failures[#failures + 1] = { name = case.name, err = tostring(err) }
        end
    end
    pcall(H.dispose_all)
end
pcall(H.dispose_all)

for _, item in ipairs(load_failures) do
    total = total + 1
    failed = failed + 1
    failures[#failures + 1] = item
end

print(string.rep('=', 50))
print(string.format('通过 %d / %d，失败 %d', passed, total, failed))
if failed > 0 then
    print('失败用例:')
    for _, item in ipairs(failures) do
        print('  - ' .. item.name .. ': ' .. tostring(item.err):gsub('\n', ' '):sub(1, 240))
    end
end
os.exit(failed == 0 and 0 or 1)
