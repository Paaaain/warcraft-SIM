-- tools/lint.lua — 检查项目内所有 .lua 文件的语法（不运行）
-- 用法: bin\lua53.exe tools\lint.lua
local ROOT     = (arg and arg[0] or ''):gsub('\\', '/'):match '^(.*)/tools/[^/]+$' or '.'

local dirs     = { 'src', 'tests', 'examples', 'tools' }
local listFile = ROOT .. '/tests/tmp/_lint_list.txt'

local function collect(dir)
    local out = {}
    os.execute('mkdir "' .. (ROOT .. '/tests/tmp'):gsub('/', '\\') .. '" >nul 2>nul')
    os.execute('dir /b /s "' .. (ROOT .. '/' .. dir):gsub('/', '\\') .. '" > "' ..
        listFile:gsub('/', '\\') .. '" 2>nul')
    local f = io.open(listFile, 'rb')
    if f then
        for line in f:lines() do
            line = line:gsub('\r$', '')
            if line:sub(-4):lower() == '.lua' then
                out[#out + 1] = line
            end
        end
        f:close()
    end
    return out
end

local files = {}
for _, dir in ipairs(dirs) do
    for _, path in ipairs(collect(dir)) do files[#files + 1] = path end
end
files[#files + 1] = ROOT .. '/run.lua'
table.sort(files)

local failed = 0
for _, path in ipairs(files) do
    local chunk, err = loadfile(path)
    if not chunk then
        failed = failed + 1
        io.write('[语法错误] ', path, '\n  ', tostring(err), '\n')
    end
end
os.remove(listFile)
print(('检查 %d 个文件，语法错误 %d 个'):format(#files, failed))
os.exit(failed == 0 and 0 or 1)
