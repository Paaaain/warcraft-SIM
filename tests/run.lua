-- sim/tests/run.lua — 自测入口
--
--   lua54.exe sim\tests\run.lua            运行全部
--   lua54.exe sim\tests\run.lua test_x.lua 只运行指定文件
local function dirname(p) return (tostring(p):gsub('[\\/][^\\/]*$', '')) end

local testsDir = dirname((arg and arg[0] or 'run.lua'):gsub('\\', '/'))
local simRoot  = dirname(testsDir)

package.path   = table.concat({
    simRoot .. '/src/?.lua',
    simRoot .. '/src/?/init.lua',
    simRoot .. '/gen/?.lua',
    package.path,
}, ';')

local Sim      = require 'sim.init'

local files    = {}
for i = 1, #arg do files[#files + 1] = arg[i] end
if #files == 0 then
    local p = io.popen('dir /b "' .. testsDir:gsub('/', '\\') .. '\\test_*.lua" 2>nul')
    if p then
        for line in p:lines() do
            if line:match '%.lua$' then files[#files + 1] = testsDir .. '/' .. line end
        end
        p:close()
    end
end
table.sort(files)

if #files == 0 then
    io.stderr:write '没有找到测试文件\n'
    os.exit(2)
end

local total, passed, failures = 0, 0, {}

for _, file in ipairs(files) do
    local cases = {}
    local registered = function(name, fn) cases[#cases + 1] = { name = name, fn = fn } end
    _G.test = registered

    local chunk, err = loadfile(file)
    if not chunk then
        failures[#failures + 1] = { file = file, name = '(load)', err = tostring(err) }
        total = total + 1
    else
        local ok, loadErr = pcall(chunk)
        if not ok then
            failures[#failures + 1] = { file = file, name = '(chunk)', err = tostring(loadErr) }
            total = total + 1
        else
            for _, case in ipairs(cases) do
                total = total + 1
                local ctx, helper = Sim.boot {
                    sim_root = simRoot,
                    data_dir = simRoot .. '/.data',
                    trace = true,
                    seed = 12345,
                }
                local okCase, errCase = pcall(case.fn, ctx, helper)
                if okCase then
                    if ctx.errors and #ctx.errors > 0 and not case.allowErrors then
                        local msgs = {}
                        for i, e in ipairs(ctx.errors) do msgs[i] = e.message end
                        failures[#failures + 1] = {
                            file = file,
                            name = case.name,
                            err = '运行期错误: ' .. table.concat(msgs, ' | '),
                        }
                    else
                        passed = passed + 1
                    end
                else
                    failures[#failures + 1] = { file = file, name = case.name, err = tostring(errCase) }
                end
            end
        end
    end
end

print ''
if #failures == 0 then
    print(('全部通过: %d/%d'):format(passed, total))
    os.exit(0)
end

print(('失败 %d / %d:'):format(#failures, total))
for _, f in ipairs(failures) do
    print(('  [%s] %s'):format(f.file:match '[^/\\]+$', f.name))
    local msg = tostring(f.err):gsub('\n', '\n      ')
    print('      ' .. msg)
end
os.exit(1)
