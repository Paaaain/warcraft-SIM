-- tools/gen_coverage.lua — 生成 docs/native-coverage.md（已实现 / 未实现 native 清单）
-- 用法: bin\lua53.exe tools\gen_coverage.lua
local ROOT = (arg and arg[0] or ''):gsub('\\', '/'):match '^(.*)/tools/[^/]+$' or '.'
rawset(_G, 'SIM_ROOT', ROOT)
package.path = ROOT .. '/src/?.lua;' .. ROOT .. '/src/?/init.lua;' .. package.path

local Runtime = require 'sim.runtime'
local rt = Runtime.new { script = 'coverage', sim_root = ROOT, quiet = true }
rt:boot()
local implemented, total, per = rt.api:coverage()

local order = { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' }
local lines = {}
local function add(s) lines[#lines + 1] = s end

add '# Native 覆盖情况'
add ''
add '> 自动生成：`bin\\lua53.exe tools\\gen_coverage.lua`'
add ''
add(('总计：已实现 **%d / %d**（%.0f%%）。未实现的函数由通用层兜底：对象类型（unit/ability/item/…）' ..
    '会按注解返回类型生成“自动占位对象”，其它类型返回 `0/false/空字符串/空数组`，' ..
    '并在运行时记入 `--stubs` 报告。'):format(implemented, total, implemented / total * 100))
add ''
add '| 模块 | 已实现 | 总数 | 覆盖率 |'
add '| --- | ---: | ---: | ---: |'
for _, mod in ipairs(order) do
    local v = per[mod]
    if v then
        add(('| `%s` | %d | %d | %.0f%% |'):format(mod, v.implemented, v.total,
            v.implemented / v.total * 100))
    end
end
add ''

for _, mod in ipairs(order) do
    local v = per[mod]
    if v then
        local impls = {}
        local missing = {}
        for name in pairs(rt.api.db.modules[mod].functions) do
            if rt.api:impl_of(mod, name) then
                impls[#impls + 1] = name
            else
                missing[#missing + 1] = name
            end
        end
        table.sort(impls)
        table.sort(missing)
        add(('## %s（%d / %d）'):format(mod, #impls, #impls + #missing))
        add ''
        if #impls > 0 then
            add '已实现：'
            add ''
            add '```'
            local buf, line = {}, ''
            for _, name in ipairs(impls) do
                if #line + #name > 96 then
                    buf[#buf + 1] = line:gsub('%s+$', '')
                    line = ''
                end
                line = line .. name .. ' '
            end
            if line ~= '' then buf[#buf + 1] = line:gsub('%s+$', '') end
            add(table.concat(buf, '\n'))
            add '```'
            add ''
        end
        if #missing > 0 then
            add(('未实现（%d）：'):format(#missing))
            add ''
            add '```'
            local buf, line = {}, ''
            for _, name in ipairs(missing) do
                if #line + #name > 96 then
                    buf[#buf + 1] = line:gsub('%s+$', '')
                    line = ''
                end
                line = line .. name .. ' '
            end
            if line ~= '' then buf[#buf + 1] = line:gsub('%s+$', '') end
            add(table.concat(buf, '\n'))
            add '```'
            add ''
        end
    end
end

add '## 说明'
add ''
add '- “已实现”只统计有独立实现的函数；由通用层兜底的函数列在“未实现”里。'
add '- `jass.code` 是 Blizzard.j 包装层，数量多但很多只是转发；按需补充即可。'
add '- 给 `docs/native-module-contract.md` 的模块新增实现后，重新运行本工具即可更新本页。'
add '- 剩余缺口的优先级与下一批可制作项见 [gap-audit.md](gap-audit.md)。'

local out = table.concat(lines, '\n') .. '\n'
local path = ROOT .. '/docs/native-coverage.md'
local f = assert(io.open(path, 'wb'))
f:write(out)
f:close()
io.write(('已生成 %s（%d 行）\n'):format(path, #lines))
rt:dispose()
