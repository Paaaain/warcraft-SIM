-- tests/test_skill.lua — 通用 AI Skill 包装的清单与边界回归
local function define(h)
    local ROOT = rawget(_G, 'SIM_ROOT') or '.'

    local function read(rel)
        local f = io.open(ROOT .. '/' .. rel, 'rb')
        if not f then return nil end
        local data = f:read 'a'
        f:close()
        return data
    end

    local function exists(rel)
        local f = io.open(ROOT .. '/' .. rel, 'rb')
        if f then f:close() return true end
        return false
    end

    h.test('AI Skill: SKILL.md 有合法名称/描述、可解析资料链接且不绑定具体工程', function()
        local skill = read 'SKILL.md'
        h.truthy(skill, 'SKILL.md 应存在于项目根')
        local front = skill:match '^%-%-%-%s*\r?\n(.-)\r?\n%-%-%-%s*\r?\n'
        h.truthy(front, 'SKILL.md 应有 YAML frontmatter')
        h.truthy(front:match 'name:%s*warcraft%-sim', 'name 应为 warcraft-sim')
        local desc = front:match 'description:%s*(.-)%s*\r?\n'
        h.truthy(desc and #desc > 30, 'description 应说明触发场景')
        h.truthy(skill:find('不是 Warcraft III 引擎', 1, true))
        h.truthy(skill:find('MPQ/W3X', 1, true))
        h.truthy(skill:find('不保证', 1, true))
        h.truthy(skill:find('run.cmd', 1, true))
        h.truthy(skill:find('--check', 1, true))
        h.truthy(skill:find('install_skill.ps1', 1, true))

        local missing = {}
        for target in skill:gmatch '%]%(([^)]+)%)' do
            if not target:match '^https?://' and not target:match '^#' then
                local path = target:gsub('#.*$', ''):gsub('^<', ''):gsub('>$', '')
                if not exists(path) then missing[#missing + 1] = path end
            end
        end
        h.eq(#missing, 0, 'SKILL.md 中的本地资料链接应存在: ' .. table.concat(missing, ', '))

        for _, rel in ipairs { 'SKILL.md', 'references/boundaries.md', 'references/recipes.md' } do
            local text = read(rel)
            h.truthy(text, '缺少 ' .. rel)
            for _, forbidden in ipairs { '绿色循环圈', '重生之魔兽', 'E:\\Warcraft III' } do
                h.eq(text:find(forbidden, 1, true), nil, rel .. ' 不应硬编码具体工程路径/名称')
            end
        end
    end)

    h.test('AI Skill: 运行资料与安装器清单自包含', function()
        for _, rel in ipairs {
            'README.md', 'LICENSE', 'run.cmd', 'run.lua', 'setup.cmd', 'setup.ps1',
            'bin/lua53.exe', 'bin/lua53.dll', 'src/sim/runtime.lua',
            'data/lni/Custom/unit.ini', 'docs/jass-dependencies.md',
            'references/boundaries.md', 'references/recipes.md', 'tools/install_skill.ps1',
        } do
            h.truthy(exists(rel), 'Skill 运行必需文件缺失: ' .. rel)
        end

        local installer = read 'tools/install_skill.ps1'
        h.truthy(installer)
        for _, needle in ipairs {
            'TargetProject', '.github\\skills', 'SKILL.md', 'run.cmd', 'Copy-Item', 'bin\\lua53.exe',
        } do
            h.truthy(installer:find(needle, 1, true), '安装器应包含: ' .. needle)
        end
        local boundaries = read 'references/boundaries.md'
        h.truthy(boundaries:find('不是 Warcraft III 引擎', 1, true))
        local recipes = read 'references/recipes.md'
        h.truthy(recipes:find('sim.leakcheck', 1, true))
        h.truthy(recipes:find('fourCC', 1, true))
    end)
end

return define
