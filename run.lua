-- run.lua — 魔兽虚拟 Sim 命令行入口
--
--   bin\lua53.exe run.lua <脚本.lua> [选项]
--
-- 项目根目录由本文件位置推导，因此可以从任意工作目录运行。
local function dirname(p)
    local d = tostring(p):gsub('\\', '/'):match '^(.*)/[^/]*$'
    return d or '.'
end

local SIM_ROOT = dirname((arg and arg[0] or './run.lua'):gsub('\\', '/'))
if SIM_ROOT == '' then SIM_ROOT = '.' end
rawset(_G, 'SIM_ROOT', SIM_ROOT)

package.path = table.concat({
    SIM_ROOT .. '/src/?.lua',
    SIM_ROOT .. '/src/?/init.lua',
    SIM_ROOT .. '/data/?.lua',
    package.path,
}, ';')

local ok_cli, CLI = pcall(require, 'sim.cli')
if not ok_cli then
    io.stderr:write('无法加载 sim.cli: ' .. tostring(CLI) .. '\n')
    os.exit(2)
end

local opts, err = CLI.parse(arg)
if opts == nil then
    io.stderr:write('参数错误: ' .. tostring(err) .. '\n')
    os.exit(2)
end
if opts.help then
    io.write(CLI.USAGE, '\n')
    os.exit(0)
end
if opts.version then
    io.write('魔兽虚拟 Sim v' .. CLI.VERSION .. ' (Lua 5.3.5)\n')
    os.exit(0)
end
if err then
    io.stderr:write('参数错误:\n' .. err .. '\n\n')
    io.stderr:write(CLI.USAGE, '\n')
    os.exit(2)
end
if not opts.script then
    io.stderr:write('缺少脚本路径。\n\n' .. CLI.USAGE .. '\n')
    os.exit(2)
end

-- 离线检查：Lua 语法 + JASS 语法/类型/名称检查，不执行地图脚本
if opts.check_only then
    local ok_check, OfflineCheck = pcall(require, 'sim.offline_check')
    if not ok_check then
        io.stderr:write('无法加载离线检查模块: ' .. tostring(OfflineCheck) .. '\n')
        os.exit(2)
    end
    local code = OfflineCheck.run(opts, SIM_ROOT)
    os.exit(code)
end

local ok_runtime, Runtime = pcall(require, 'sim.runtime')
if not ok_runtime then
    io.stderr:write('无法加载 sim.runtime: ' .. tostring(Runtime) .. '\n')
    os.exit(2)
end

local ok, result = xpcall(function()
    local rt = Runtime.new(opts)
    local code = rt:run(opts.script)
    return code
end, function(e)
    return debug.traceback(tostring(e), 2)
end)

if not ok then
    io.stderr:write('模拟器内部错误:\n' .. tostring(result) .. '\n')
    os.exit(2)
end

os.exit(result)
