-- tests/helper.lua — 轻量测试框架 + 测试运行环境助手
local M = {}

local SIM_ROOT = rawget(_G, 'SIM_ROOT') or '.'

M.tests = {}

function M.test(name, fn)
    M.tests[#M.tests + 1] = { name = name, fn = fn }
end

local function fail(msg)
    error(msg, 3)
end

function M.eq(actual, expected, label)
    if actual ~= expected then
        fail(string.format('%s: 期望 %s，实际 %s', label or '的值', tostring(expected), tostring(actual)))
    end
    return actual
end

function M.neq(actual, unexpected, label)
    if actual == unexpected then
        fail(string.format('%s: 不应等于 %s', label or '的值', tostring(unexpected)))
    end
end

function M.near(actual, expected, eps, label)
    eps = eps or 1e-6
    if type(actual) ~= 'number' or math.abs(actual - expected) > eps then
        fail(string.format('%s: 期望约 %s，实际 %s', label or '的值', tostring(expected), tostring(actual)))
    end
end

function M.truthy(value, label)
    if not value then fail((label or '值') .. ' 应为真，实际为假/nil') end
    return value
end

function M.falsy(value, label)
    if value then fail((label or '值') .. ' 应为假，实际为 ' .. tostring(value)) end
end

function M.match(text, pattern, label)
    if type(text) ~= 'string' or not text:find(pattern) then
        fail(string.format('%s: 期望包含 %q，实际 %q', label or '内容', pattern, tostring(text)))
    end
end

--- 断言 fn 会抛错（返回错误信息）
function M.throws(fn, pattern, label)
    local ok, err = pcall(fn)
    if ok then
        fail((label or '调用') .. ': 期望抛错，但正常返回')
    end
    if pattern and not tostring(err):find(pattern) then
        fail(string.format('%s: 错误信息 %q 不匹配 %q', label or '调用', tostring(err), pattern))
    end
    return tostring(err)
end

function M.error_count(rt)
    return #(rt.ctx and rt.ctx.errors.list or {})
end

function M.errors_text(rt)
    local parts = {}
    for _, rec in ipairs(rt:errors()) do
        parts[#parts + 1] = rec.message
    end
    return table.concat(parts, '\n')
end

--- 词法辅助：把表里的 key 排序后返回（测试输出稳定）
function M.sorted_keys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return out
end

--- 写临时文件（tests/tmp/<name>），返回绝对路径；name 可带子目录
function M.write_tmp(name, content)
    local path = SIM_ROOT .. '/tests/tmp/' .. name
    local dir = path:gsub('\\', '/'):match('^(.*)/[^/]*$')
    if dir and dir ~= '' then
        os.execute('mkdir "' .. (dir:gsub('/', '\\')) .. '" >nul 2>nul')
    end
    local f = assert(io.open(path, 'wb'))
    f:write(content)
    f:close()
    return path
end

function M.remove_tmp(name)
    os.remove(SIM_ROOT .. '/tests/tmp/' .. name)
end

--- 开一个新的模拟环境；测试结束会自动 dispose
function M.runtime(opts)
    local Runtime = require 'sim.runtime'
    opts = opts or {}
    opts.sim_root = opts.sim_root or SIM_ROOT
    opts.quiet = true
    if opts.leak == nil then opts.leak = false end
    rawset(_G, 'TEST', nil)
    local rt = Runtime.new(opts)
    rt:boot()
    M.created[#M.created + 1] = rt
    return rt
end

M.created = {}

function M.dispose_all()
    -- 一个用例里可能 boot 多个 Runtime（它们会依次覆盖同一份 _G）。
    -- 全局环境的保存/恢复是栈式的，必须后进先出释放，否则较早 Runtime 的
    -- print/常量等会被“恢复”成已释放 Runtime 的包装函数。
    for i = #M.created, 1, -1 do
        pcall(function() M.created[i]:dispose() end)
    end
    M.created = {}
    rawset(_G, 'TEST', nil)
end

--- 读取 API 模块常量
function M.const(rt, name)
    return rt.api.modules['jass.common'][name]
end

return M
