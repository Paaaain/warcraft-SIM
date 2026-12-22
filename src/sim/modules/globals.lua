-- sim/modules/globals.lua — jass.globals：从 war3map.j 的 globals 块读取 JASS 全局变量
--
-- YDWE 的 jass.globals 直接访问 JASS 虚拟机的全局变量；离线 SIM 没有 JASS VM，因此改为
-- 解析地图脚本 war3map.j：
--   * 读取所有 `globals ... endglobals` 声明（常量、标量、数组、注释、字符串转义、初始化表达式）；
--   * 解析 `InitGlobals` 中顶层 `set 变量/数组元素 = 表达式`，在声明默认值之上应用；
--   * 标量支持读/写；数组为 0..8191 的代理表，未赋值元素返回 JASS 类型默认值
--     （integer/real=0、boolean=false、string=""、句柄=null）；
--   * `constant` 全局只读；`null` 句柄在 Lua 侧读作 nil；
--   * 简单初始化表达式（四则运算、取反、函数调用）可求值；可调用 jass.common/jass.japi 的
--     原生函数（例如常见的 `InitHashtable()`），自定义 JASS 函数/无法解析的表达式保留默认值。
--
-- 源文件查找顺序：显式 war3map_j/globals_file → --map 指向的工程（含 map/ 子目录）
-- → 脚本/--path 所在目录 → --data/--fixtures/--data-path → 当前目录。
local U = require 'sim.util'

local M = {}

local NULL = {}
local MAX_ARRAY_INDEX = 8191
local DEFAULT_VALUES = {
    integer = 0,
    real = 0.0,
    boolean = false,
    string = '',
}

M.NULL = NULL

local function line_at(text, pos)
    local _, count = text:sub(1, pos - 1):gsub('\n', '\n')
    return count + 1
end

local function is_ident_byte(b)
    return b == 95 or (b >= 48 and b <= 57) or (b >= 65 and b <= 90)
        or (b >= 97 and b <= 122) or b >= 128
end

local function is_ident_start(b)
    return b == 95 or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b >= 128
end

local function blank(segment)
    return (segment:gsub('[^\r\n]', ' '))
end

--- 把注释、字符串和 rawcode 替换成空格（保持偏移与换行），方便定位关键字。
local function mask_source(src)
    local out, i, n = {}, 1, #src
    while i <= n do
        local b = src:byte(i)
        if b == 47 and i < n then
            local b2 = src:byte(i + 1)
            if b2 == 47 then
                local nl = src:find('\n', i + 2, true)
                local stop = nl and nl - 1 or n
                out[#out + 1] = blank(src:sub(i, stop))
                i = stop + 1
            elseif b2 == 42 then
                local close = src:find('*/', i + 2, true)
                local stop = close and (close + 1) or n
                out[#out + 1] = blank(src:sub(i, stop))
                i = stop + 1
            else
                out[#out + 1] = src:sub(i, i)
                i = i + 1
            end
        elseif b == 34 or b == 39 then
            local quote = b
            local start = i
            i = i + 1
            while i <= n do
                local c = src:byte(i)
                if c == 92 then
                    i = i + 2
                elseif c == quote then
                    i = i + 1
                    break
                else
                    i = i + 1
                end
            end
            out[#out + 1] = blank(src:sub(start, math.min(i - 1, n)))
        else
            out[#out + 1] = src:sub(i, i)
            i = i + 1
        end
    end
    return table.concat(out)
end

local STRING_ESCAPES = {
    a = '\a', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t', v = '\v',
    ['\\'] = '\\', ['"'] = '"', ["'"] = "'", ['?'] = '?',
}

local function fourcc_value(s)
    local value = 0
    for i = 1, #s do value = value * 256 + s:byte(i) end
    if value > 0x7FFFFFFF then value = value - 0x100000000 end
    return value
end

--- 把 JASS 片段切成 token；line_offset 用于报错时给出 war3map.j 的实际行号。
function M.tokenize(src, line_offset)
    local tokens = {}
    local i, n = 1, #src
    local line = line_offset or 1
    local function push(kind, value, start_line, text)
        tokens[#tokens + 1] = { kind = kind, value = value, line = start_line, text = text }
    end
    local function fail(message)
        error(string.format('第 %d 行: %s', line, message), 0)
    end
    while i <= n do
        local b = src:byte(i)
        if b == 10 then
            line = line + 1
            i = i + 1
        elseif b == 13 or b == 32 or b == 9 or b == 11 or b == 12 then
            i = i + 1
        elseif b == 47 and i < n then
            local b2 = src:byte(i + 1)
            if b2 == 47 then
                local nl = src:find('\n', i + 2, true)
                i = nl or (n + 1)
            elseif b2 == 42 then
                local close = src:find('*/', i + 2, true)
                if not close then fail('块注释没有闭合 */') end
                local segment = src:sub(i, close + 1)
                local _, newlines = segment:gsub('\n', '\n')
                line = line + newlines
                i = close + 2
            else
                push('op', '/', line, '/')
                i = i + 1
            end
        elseif b == 34 then
            local start_line = line
            i = i + 1
            local buf = {}
            local closed = false
            while i <= n do
                local c = src:byte(i)
                if c == 34 then
                    i = i + 1
                    closed = true
                    break
                elseif c == 92 then
                    i = i + 1
                    if i > n then fail('字符串转义没有结束') end
                    local e = src:sub(i, i)
                    if e == '\n' then
                        line = line + 1
                        i = i + 1
                    elseif e == '\r' then
                        if src:byte(i + 1) == 10 then i = i + 1; line = line + 1 end
                        i = i + 1
                    elseif e == 'x' then
                        local hex = src:sub(i + 1, i + 2)
                        if hex:match '^%x%x$' then
                            buf[#buf + 1] = string.char(tonumber(hex, 16))
                            i = i + 3
                        else
                            buf[#buf + 1] = 'x'
                            i = i + 1
                        end
                    elseif STRING_ESCAPES[e] then
                        buf[#buf + 1] = STRING_ESCAPES[e]
                        i = i + 1
                    elseif e:match '%d' then
                        local digits = src:sub(i):match '^%d%d?%d?'
                        buf[#buf + 1] = string.char(tonumber(digits, 10) % 256)
                        i = i + #digits
                    else
                        buf[#buf + 1] = e
                        i = i + 1
                    end
                elseif c == 10 then
                    buf[#buf + 1] = '\n'
                    line = line + 1
                    i = i + 1
                elseif c == 13 then
                    if src:byte(i + 1) == 10 then i = i + 1 end
                    buf[#buf + 1] = '\n'
                    line = line + 1
                    i = i + 1
                else
                    buf[#buf + 1] = src:sub(i, i)
                    i = i + 1
                end
            end
            if not closed then fail('字符串没有闭合 "') end
            push('string', table.concat(buf), start_line)
        elseif b == 39 then
            local start_line = line
            i = i + 1
            local buf = {}
            local closed = false
            while i <= n do
                local c = src:byte(i)
                if c == 39 then
                    i = i + 1
                    closed = true
                    break
                elseif c == 92 then
                    local e = src:sub(i + 1, i + 1)
                    if e == '\n' then line = line + 1 end
                    buf[#buf + 1] = STRING_ESCAPES[e] or e
                    i = i + 2
                elseif c == 10 then
                    line = line + 1
                    buf[#buf + 1] = '\n'
                    i = i + 1
                else
                    buf[#buf + 1] = src:sub(i, i)
                    i = i + 1
                end
            end
            if not closed then fail("rawcode 没有闭合 '") end
            local code = table.concat(buf)
            if #code ~= 4 and #code ~= 1 then
                fail('rawcode 必须是 4 个字符或单个字符')
            end
            push('number', fourcc_value(code), start_line, code)
        elseif b == 36 then
            -- JASSHelper/YDWE 常见的 $4C526161 十六进制常量写法。
            local text = src:match('^%$%x+', i)
            if not text then fail('非法 $ 常量') end
            local value = tonumber(text:sub(2), 16)
            if value == nil then fail('无法解析十六进制常量 ' .. text) end
            push('number', value, line, text)
            i = i + #text
        elseif (b >= 48 and b <= 57) or (b == 46 and i < n and src:byte(i + 1) >= 48
            and src:byte(i + 1) <= 57) then
            local text
            if b == 48 and (src:byte(i + 1) == 120 or src:byte(i + 1) == 88) then
                text = src:match('^0[xX]%x+', i)
            else
                text = src:match('^%d+%.?%d*[eE][%+%-]?%d+', i)
                    or src:match('^%d+%.?%d*', i)
                    or src:match('^%.%d+[eE][%+%-]?%d+', i)
                    or src:match('^%.%d+', i)
            end
            if not text then fail('非法数字') end
            local value = tonumber(text)
            if value == nil then fail('无法解析数字 ' .. text) end
            push('number', value, line, text)
            i = i + #text
        elseif is_ident_start(b) then
            local start = i
            i = i + 1
            while i <= n and is_ident_byte(src:byte(i)) do i = i + 1 end
            local text = src:sub(start, i - 1)
            push('name', text, line, text)
        else
            local two = src:sub(i, i + 1)
            if two == '==' or two == '!=' or two == '<=' or two == '>='
                or two == '&&' or two == '||' then
                push('op', two, line, two)
                i = i + 2
            else
                push('op', src:sub(i, i), line, src:sub(i, i))
                i = i + 1
            end
        end
    end
    return tokens
end

local Parser = {}
Parser.__index = Parser

function Parser.new(tokens, start)
    return setmetatable({ tokens = tokens, pos = start or 1 }, Parser)
end

function Parser:eof()
    return self.pos > #self.tokens
end

function Parser:peek(offset)
    return self.tokens[self.pos + (offset or 0)]
end

function Parser:fail(message)
    local tok = self.tokens[self.pos] or self.tokens[self.pos - 1]
    error(string.format('第 %d 行: %s', tok and tok.line or 0, message), 0)
end

function Parser:accept_name(value)
    local tok = self:peek()
    if tok and tok.kind == 'name' and tok.value == value then
        self.pos = self.pos + 1
        return true
    end
    return false
end

function Parser:accept_op(value)
    local tok = self:peek()
    if tok and tok.kind == 'op' and tok.value == value then
        self.pos = self.pos + 1
        return true
    end
    return false
end

function Parser:expect_name(what)
    local tok = self:peek()
    if not tok or tok.kind ~= 'name' then self:fail('期望' .. what) end
    self.pos = self.pos + 1
    return tok.value, tok
end

function Parser:expect_op(value)
    if not self:accept_op(value) then self:fail('期望 ' .. value) end
end

function Parser:parse_primary()
    local tok = self:peek()
    if not tok then self:fail('表达式不完整') end
    local node
    if tok.kind == 'number' or tok.kind == 'string' then
        self.pos = self.pos + 1
        node = { kind = 'literal', value = tok.value, line = tok.line }
    elseif tok.kind == 'name' then
        self.pos = self.pos + 1
        if tok.value == 'true' then
            node = { kind = 'literal', value = true, line = tok.line }
        elseif tok.value == 'false' then
            node = { kind = 'literal', value = false, line = tok.line }
        elseif tok.value == 'null' then
            node = { kind = 'literal', value = nil, line = tok.line }
        elseif tok.value == 'function' then
            -- TriggerAddAction(..., function SomeFunc) 之类的函数引用：离线环境无法解析自定义
            -- JASS 函数，但不让整份 war3map.j 因此解析失败。
            local name_tok = self:peek()
            if name_tok and name_tok.kind == 'name' then
                self.pos = self.pos + 1
                node = { kind = 'func', name = name_tok.value, line = tok.line }
            else
                node = { kind = 'literal', value = nil, line = tok.line }
            end
        elseif self:accept_op('(') then
            local args = {}
            if not self:accept_op(')') then
                repeat
                    args[#args + 1] = self:parse_expression()
                until not self:accept_op(',')
                self:expect_op(')')
            end
            node = { kind = 'call', name = tok.value, args = args, line = tok.line }
        else
            node = { kind = 'var', name = tok.value, line = tok.line }
        end
    elseif self:accept_op('(') then
        node = self:parse_expression()
        self:expect_op(')')
    else
        self:fail('无法解析表达式')
    end
    while self:accept_op('[') do
        local index = self:parse_expression()
        self:expect_op(']')
        node = { kind = 'index', base = node, index = index, line = tok.line }
    end
    return node
end

local BINARY_LEVELS = {
    { ['or'] = true, ['||'] = true },
    { ['and'] = true, ['&&'] = true },
    { ['=='] = true, ['!='] = true, ['<'] = true, ['>'] = true, ['<='] = true, ['>='] = true },
    { ['+'] = true, ['-'] = true },
    { ['*'] = true, ['/'] = true, ['%'] = true },
}

function Parser:parse_unary()
    local tok = self:peek()
    if tok and ((tok.kind == 'op' and (tok.value == '-' or tok.value == '+'))
        or (tok.kind == 'name' and tok.value == 'not')) then
        self.pos = self.pos + 1
        return {
            kind = 'unary', op = tok.value, expr = self:parse_unary(), line = tok.line,
        }
    end
    return self:parse_primary()
end

function Parser:parse_binary(level)
    if level > #BINARY_LEVELS then return self:parse_unary() end
    local left = self:parse_binary(level + 1)
    local ops = BINARY_LEVELS[level]
    while true do
        local tok = self:peek()
        if not tok or (tok.kind ~= 'op' and tok.kind ~= 'name') or not ops[tok.value] then break end
        self.pos = self.pos + 1
        local right = self:parse_binary(level + 1)
        left = { kind = 'binary', op = tok.value, left = left, right = right, line = tok.line }
    end
    return left
end

function Parser:parse_expression()
    return self:parse_binary(1)
end

function Parser:parse_declarations()
    local defs = {}
    while not self:eof() do
        if self:accept_op(';') then
            -- 容忍分号
        else
            local constant = self:accept_name('constant')
            local type_name, type_tok = self:expect_name('变量类型')
            local is_array = self:accept_name('array')
            local name, name_tok = self:expect_name('变量名')
            local initializer = nil
            if self:accept_op('=') then initializer = self:parse_expression() end
            defs[#defs + 1] = {
                name = name,
                type = type_name,
                array = is_array,
                constant = constant,
                initializer = initializer,
                line = name_tok.line or type_tok.line,
            }
        end
    end
    return defs
end

function Parser:skip_block(opener, closer)
    local depth = 1
    self.pos = self.pos + 1
    while not self:eof() and depth > 0 do
        local tok = self:peek()
        self.pos = self.pos + 1
        if tok.kind == 'name' then
            if tok.value == opener then
                depth = depth + 1
            elseif tok.value == closer then
                depth = depth - 1
            end
        end
    end
end

function Parser:parse_init_body()
    local statements = {}
    while not self:eof() do
        local tok = self:peek()
        if tok.kind == 'name' and tok.value == 'set' then
            self.pos = self.pos + 1
            local target = self:parse_expression()
            local valid = target.kind == 'var'
                or (target.kind == 'index' and target.base.kind == 'var')
            if not valid then self:fail('set 的左值必须是全局变量或数组元素') end
            self:expect_op('=')
            statements[#statements + 1] = {
                kind = 'set',
                target = target,
                expr = self:parse_expression(),
                line = tok.line,
            }
        elseif tok.kind == 'name' and tok.value == 'call' then
            self.pos = self.pos + 1
            statements[#statements + 1] = {
                kind = 'call',
                expr = self:parse_expression(),
                line = tok.line,
            }
        elseif tok.kind == 'name' and tok.value == 'if' then
            self:skip_block('if', 'endif')
        elseif tok.kind == 'name' and tok.value == 'loop' then
            self:skip_block('loop', 'endloop')
        elseif tok.kind == 'name' and tok.value == 'local' then
            self.pos = self.pos + 1
            self:expect_name('local 变量类型')
            self:accept_name('array')
            self:expect_name('local 变量名')
            if self:accept_op('=') then self:parse_expression() end
        elseif tok.kind == 'name' and tok.value == 'return' then
            self.pos = self.pos + 1
            if not self:eof() then self:parse_expression() end
        elseif tok.kind == 'name' and tok.value == 'debug' then
            self.pos = self.pos + 1
        else
            self.pos = self.pos + 1
        end
    end
    return statements
end

local STATEMENT_KEYWORDS = {
    ['set'] = true, ['call'] = true, ['if'] = true, ['loop'] = true, ['local'] = true,
    ['return'] = true, ['exitwhen'] = true, ['debug'] = true, ['endif'] = true,
    ['else'] = true, ['elseif'] = true, ['endloop'] = true, ['endfunction'] = true,
}

function Parser:parse_statement()
    local tok = self:peek()
    if not tok then return nil end
    if tok.kind ~= 'name' then
        self.pos = self.pos + 1
        return nil
    end
    local keyword = tok.value
    if keyword == 'debug' then
        self.pos = self.pos + 1
        return self:parse_statement()
    elseif keyword == 'set' then
        self.pos = self.pos + 1
        local target = self:parse_expression()
        local valid = target.kind == 'var'
            or (target.kind == 'index' and target.base.kind == 'var')
        if not valid then self:fail('set 的左值必须是全局/局部变量或数组元素') end
        self:expect_op('=')
        return {
            kind = 'set', target = target, expr = self:parse_expression(), line = tok.line,
        }
    elseif keyword == 'call' then
        self.pos = self.pos + 1
        return { kind = 'call', expr = self:parse_expression(), line = tok.line }
    elseif keyword == 'local' then
        self.pos = self.pos + 1
        local type_name = self:expect_name('local 变量类型')
        local is_array = self:accept_name('array')
        local name, name_tok = self:expect_name('local 变量名')
        local initializer = nil
        if self:accept_op('=') then initializer = self:parse_expression() end
        return {
            kind = 'local', type = type_name, array = is_array, name = name,
            initializer = initializer, line = name_tok.line or tok.line,
        }
    elseif keyword == 'if' then
        local branches = {}
        self.pos = self.pos + 1
        local condition = self:parse_expression()
        self:expect_name('then')
        branches[1] = {
            condition = condition,
            body = self:parse_statements { ['elseif'] = true, ['else'] = true, ['endif'] = true },
        }
        while self:accept_name('elseif') do
            local cond = self:parse_expression()
            self:expect_name('then')
            branches[#branches + 1] = {
                condition = cond,
                body = self:parse_statements { ['elseif'] = true, ['else'] = true, ['endif'] = true },
            }
        end
        local else_body
        if self:accept_name('else') then
            else_body = self:parse_statements { ['endif'] = true }
        end
        self:expect_name('endif')
        return { kind = 'if', branches = branches, else_body = else_body, line = tok.line }
    elseif keyword == 'loop' then
        self.pos = self.pos + 1
        local body = self:parse_statements { ['endloop'] = true }
        self:expect_name('endloop')
        return { kind = 'loop', body = body, line = tok.line }
    elseif keyword == 'exitwhen' then
        self.pos = self.pos + 1
        return { kind = 'exitwhen', expr = self:parse_expression(), line = tok.line }
    elseif keyword == 'return' then
        self.pos = self.pos + 1
        local next_tok = self:peek()
        local expr = nil
        if next_tok and not (next_tok.kind == 'name' and STATEMENT_KEYWORDS[next_tok.value]) then
            expr = self:parse_expression()
        end
        return { kind = 'return', expr = expr, line = tok.line }
    end
    self.pos = self.pos + 1
    return nil
end

function Parser:parse_statements(stops)
    stops = stops or {}
    local statements = {}
    while not self:eof() do
        local tok = self:peek()
        if tok.kind == 'name' and stops[tok.value] then break end
        local statement = self:parse_statement()
        if statement then statements[#statements + 1] = statement end
    end
    return statements
end

function Parser:parse_function()
    local start_tok = self:peek()
    self:expect_name('function')
    local name = self:expect_name('函数名')
    self:expect_name('takes')
    local params = {}
    if not self:accept_name('nothing') then
        repeat
            local type_name = self:expect_name('参数类型')
            local is_array = self:accept_name('array')
            local param_name = self:expect_name('参数名')
            params[#params + 1] = { type = type_name, array = is_array, name = param_name }
        until not self:accept_op(',')
    end
    self:expect_name('returns')
    local return_type = self:expect_name('返回类型')
    local body = self:parse_statements { ['endfunction'] = true }
    self:expect_name('endfunction')
    return {
        name = name, params = params, returns = return_type, body = body,
        line = start_tok and start_tok.line or 0,
    }
end

--- 结构化解析 war3map.j（只关心 globals 块和 InitGlobals 函数）。
function M.parse(text)
    if text:sub(1, 3) == '\239\187\191' then text = text:sub(4) end
    local masked = mask_source(text)
    local definitions, init_globals = {}, {}

    local pos = 1
    while true do
        local start_pos, keyword_end = masked:find('%f[%w_]globals%f[^%w_]', pos)
        if not start_pos then break end
        local end_pos, end_keyword = masked:find('%f[%w_]endglobals%f[^%w_]', keyword_end + 1)
        if not end_pos then
            error(string.format('第 %d 行: globals 块缺少 endglobals', line_at(text, start_pos)), 0)
        end
        local block = text:sub(keyword_end + 1, end_pos - 1)
        local tokens = M.tokenize(block, line_at(text, keyword_end + 1))
        local parser = Parser.new(tokens)
        local defs = parser:parse_declarations()
        for _, def in ipairs(defs) do definitions[#definitions + 1] = def end
        pos = end_keyword + 1
    end

    local search = 1
    while true do
        local function_start, name_end = masked:find(
            '%f[%w_]function%f[^%w_]%s+InitGlobals%f[^%w_]', search)
        if not function_start then break end
        local function_end = masked:find('%f[%w_]endfunction%f[^%w_]', name_end + 1)
        if not function_end then
            error(string.format('第 %d 行: InitGlobals 缺少 endfunction',
                line_at(text, function_start)), 0)
        end
        local segment = text:sub(function_start, function_end - 1)
        local tokens = M.tokenize(segment, line_at(text, function_start))
        local returns_at
        for i, tok in ipairs(tokens) do
            if tok.kind == 'name' and tok.value == 'returns' then returns_at = i; break end
        end
        local body_start = returns_at and (returns_at + 2) or 1
        local parser = Parser.new(tokens, body_start)
        local assignments = parser:parse_init_body()
        for _, assignment in ipairs(assignments) do
            init_globals[#init_globals + 1] = assignment
        end
        search = function_end + 1
    end

    -- 记录所有函数定义的源码区间；运行时从 main 开始按需解析和解释（惰性，避免大脚本全量建 AST）。
    local functions = {}
    local function_search = 1
    while true do
        local function_start, name_end, function_name = masked:find(
            '%f[%w_]function%f[^%w_]%s+([%w_]+)%s+takes%f[^%w_]', function_search)
        if not function_start then break end
        local function_end, function_end_last = masked:find(
            '%f[%w_]endfunction%f[^%w_]', name_end + 1)
        if not function_end then break end
        functions[function_name] = { start_pos = function_start, end_pos = function_end_last }
        function_search = function_end_last + 1
    end

    return {
        text = text,
        definitions = definitions,
        init_globals = init_globals,
        functions = functions,
    }
end

local function add_search_dir(dirs, seen, path)
    if type(path) ~= 'string' or path == '' then return end
    local norm = U.normpath(path):gsub('^%./', '')
    if norm == '' or seen[norm] then return end
    seen[norm] = true
    dirs[#dirs + 1] = norm
end

--- 仅在 --map 指向的工程中查找 war3map.j（也支持直接传 war3map.j 文件）。
function M.find_map_source(map_dir)
    if type(map_dir) ~= 'string' or map_dir == '' then return nil end
    local direct = U.normpath(map_dir)
    if U.file_exists(direct) then return direct:gsub('^%./', '') end
    local dirs, seen = {}, {}
    local dir = U.normpath(map_dir):gsub('^%./', '')
    add_search_dir(dirs, seen, dir)
    add_search_dir(dirs, seen, U.joinpath(dir, 'map'))
    local parent = U.dirname(dir)
    if parent ~= '.' and parent ~= dir then
        add_search_dir(dirs, seen, parent)
        add_search_dir(dirs, seen, U.joinpath(parent, 'map'))
    end
    for _, candidate in ipairs(dirs) do
        local path = U.joinpath(candidate, 'war3map.j')
        if U.file_exists(path) then return path end
    end
    return nil
end

--- 找到要读取的 war3map.j；找不到返回 nil（不视为错误）。
function M.find_source(ctx)
    local cfg = ctx and ctx.cfg or {}
    local function existing(path)
        if type(path) ~= 'string' or path == '' then return nil end
        local norm = U.normpath(path)
        if U.file_exists(norm) then return norm end
        return nil
    end
    for _, key in ipairs { 'war3map_j', 'globals_file', 'jass_globals' } do
        local path = existing(cfg[key])
        if path then return path end
    end

    local dirs, seen = {}, {}
    local function add_with_map(path)
        if type(path) ~= 'string' or path == '' then return end
        local dir = U.normpath(path):gsub('^%./', '')
        add_search_dir(dirs, seen, dir)
        add_search_dir(dirs, seen, U.joinpath(dir, 'map'))
        local parent = U.dirname(dir)
        if parent ~= '.' and parent ~= dir then
            add_search_dir(dirs, seen, parent)
            add_search_dir(dirs, seen, U.joinpath(parent, 'map'))
        end
    end

    local map_source = M.find_map_source(cfg.map_dir)
    if map_source then return map_source end
    if type(cfg.script) == 'string' and cfg.script ~= '' then
        add_with_map(U.dirname(cfg.script))
    end
    if type(cfg.path) == 'string' and cfg.path ~= '' then add_with_map(cfg.path) end
    for _, path in ipairs(cfg.paths or {}) do add_with_map(path) end
    for _, key in ipairs { 'data_dir', 'fixtures' } do
        if type(cfg[key]) == 'string' and cfg[key] ~= '' then add_with_map(cfg[key]) end
    end
    for _, path in ipairs(cfg.data_paths or {}) do add_with_map(path) end
    add_with_map('.')

    for _, dir in ipairs(dirs) do
        local path = U.joinpath(dir, 'war3map.j')
        if U.file_exists(path) then return path end
    end
    return nil
end

local function default_for(type_name)
    return DEFAULT_VALUES[tostring(type_name or ''):lower()]
end

local function make_array(type_name)
    local default = default_for(type_name)
    local values = {}
    local proxy = {}
    local index_meta = {
        __index = function(_, key)
            if type(key) ~= 'number' or key ~= math.floor(key)
                or key < 0 or key > MAX_ARRAY_INDEX then
                return nil
            end
            local value = rawget(values, key)
            if value ~= nil then return value end
            return default
        end,
        __newindex = function(_, key, value)
            if type(key) ~= 'number' or key ~= math.floor(key) then
                error('JASS 数组下标必须是整数', 2)
            end
            if key < 0 or key > MAX_ARRAY_INDEX then
                error(('JASS 数组下标越界: %s（允许 0..%d）'):format(tostring(key), MAX_ARRAY_INDEX), 2)
            end
            if value == nil then rawset(values, key, nil) else rawset(values, key, value) end
        end,
        __pairs = function()
            return next, values, nil
        end,
        __metatable = false,
    }
    return setmetatable(proxy, index_meta)
end

local function main_module_lookup(api, name)
    if not api or type(api.modules) ~= 'table' then return nil end
    for _, module_name in ipairs { 'jass.common', 'jass.code', 'jass.japi', 'jass.ai' } do
        local module = api.modules[module_name]
        if type(module) == 'table' then
            local value = module[name]
            if value ~= nil then return value end
        end
    end
    return nil
end

local function make_environment(ctx, api, state, vm)
    local env = {}
    function env.get(name)
        local def = state.defs[name]
        if def then
            local value = state.values[name]
            if value == NULL then return nil, true end
            return value, true
        end
        if vm and vm.functions[name] then return vm:get_func_ref(name), true end
        local value = main_module_lookup(api, name)
        if value ~= nil then return value, true end
        value = rawget(_G, name)
        if value ~= nil then return value, true end
        return nil, false
    end
    function env.call(name, args, argc)
        if vm then return vm:invoke(name, args, argc) end
        local fn = main_module_lookup(api, name)
        if type(fn) ~= 'function' then
            local fallback = rawget(_G, name)
            if type(fallback) == 'function' then fn = fallback end
        end
        if type(fn) ~= 'function' then
            state.warnings[#state.warnings + 1] = ('未知函数 %s()，初始化表达式按未解析处理'):format(name)
            return nil, false
        end
        local ok, result = pcall(function()
            if argc == 0 then return fn() end
            return fn(table.unpack(args, 1, argc))
        end)
        if not ok then
            state.warnings[#state.warnings + 1] =
                ('函数 %s() 执行失败: %s'):format(name, tostring(result))
            return nil, false
        end
        return result, true
    end
    function env.get_func(name)
        if vm then return vm:get_func_ref(name), true end
        local value = rawget(_G, name)
        if type(value) == 'function' then return value, true end
        return nil, false
    end
    return env
end

local function evaluate(ast, env)
    if not ast then return nil, true end
    local kind = ast.kind
    if kind == 'literal' then
        return ast.value, true
    elseif kind == 'var' then
        return env.get(ast.name)
    elseif kind == 'func' then
        if env.get_func then return env.get_func(ast.name) end
        local value = rawget(_G, ast.name)
        if type(value) == 'function' then return value, true end
        return nil, false
    elseif kind == 'index' then
        local base, ok = evaluate(ast.base, env)
        if not ok or type(base) ~= 'table' then return nil, false end
        local index, index_ok = evaluate(ast.index, env)
        if not index_ok or type(index) ~= 'number' then return nil, false end
        local call_ok, value = pcall(function() return base[index] end)
        if not call_ok then return nil, false end
        return value, true
    elseif kind == 'call' then
        local args, argc = {}, #ast.args
        for i = 1, argc do
            local value, ok = evaluate(ast.args[i], env)
            if not ok then return nil, false end
            args[i] = value
        end
        return env.call(ast.name, args, argc)
    elseif kind == 'unary' then
        local value, ok = evaluate(ast.expr, env)
        if not ok then return nil, false end
        if ast.op == 'not' then return not value, true end
        if type(value) ~= 'number' then return nil, false end
        if ast.op == '-' then return -value, true end
        if ast.op == '+' then return value, true end
        return nil, false
    elseif kind == 'binary' then
        local op = ast.op
        local left, ok_left = evaluate(ast.left, env)
        if not ok_left then return nil, false end
        if op == 'and' or op == '&&' then
            if not (left and left ~= false) then return left, true end
            return evaluate(ast.right, env)
        elseif op == 'or' or op == '||' then
            if left and left ~= false then return left, true end
            return evaluate(ast.right, env)
        end
        local right, ok_right = evaluate(ast.right, env)
        if not ok_right then return nil, false end
        if op == '==' then return left == right, true end
        if op == '!=' then return left ~= right, true end
        if op == 'and' then return left and right, true end
        if op == 'or' then return left or right, true end
        if op == '+' and type(left) == 'string' and type(right) == 'string' then
            return left .. right, true
        end
        if type(left) ~= 'number' or type(right) ~= 'number' then return nil, false end
        if op == '+' then return left + right, true end
        if op == '-' then return left - right, true end
        if op == '*' then return left * right, true end
        if op == '/' then
            if right == 0 then return nil, false end
            return left / right, true
        end
        if op == '%' then
            if right == 0 then return nil, false end
            return left % right, true
        end
        if op == '<' then return left < right, true end
        if op == '>' then return left > right, true end
        if op == '<=' then return left <= right, true end
        if op == '>=' then return left >= right, true end
    end
    return nil, false
end

local VM = {}
VM.__index = VM

local MAX_VM_STEPS = 500000
local MAX_VM_DEPTH = 64
local MAX_VM_WARNINGS = 300

function VM.new(ctx, api, state, text, parsed)
    local self = setmetatable({
        ctx = ctx,
        api = api,
        state = state,
        text = text,
        function_index = parsed.functions or {},
        functions = parsed.functions or {},
        ast_cache = {},
        func_refs = {},
        steps = 0,
        depth = 0,
        stats = { assignments = 0, calls = 0 },
    }, VM)
    self.global_env = make_environment(ctx, api, state, self)
    return self
end

function VM:warn(message)
    local warnings = self.state.warnings
    if #warnings < MAX_VM_WARNINGS then warnings[#warnings + 1] = message end
end

function VM:step()
    self.steps = self.steps + 1
    if self.steps > MAX_VM_STEPS then
        error(('JASS 初始化执行步数超过上限 %d，已停止继续执行'):format(MAX_VM_STEPS), 0)
    end
end

function VM:get_function(name)
    local cached = self.ast_cache[name]
    if cached ~= nil then
        if cached == false then return nil end
        return cached
    end
    local location = self.function_index[name]
    if not location then
        self.ast_cache[name] = false
        return nil
    end
    local ok, result = pcall(function()
        local segment = self.text:sub(location.start_pos, location.end_pos)
        local tokens = M.tokenize(segment, line_at(self.text, location.start_pos))
        return Parser.new(tokens):parse_function()
    end)
    if not ok then
        self.ast_cache[name] = false
        self:warn(('解析函数 %s 失败: %s'):format(name, tostring(result)))
        return nil
    end
    self.ast_cache[name] = result
    return result
end

function VM:get_func_ref(name)
    local refs = self.func_refs
    if refs[name] then return refs[name] end
    local vm = self
    local reference = function(...)
        local argc = select('#', ...)
        local args = { ... }
        local value = vm:invoke(name, args, argc)
        return value
    end
    refs[name] = reference
    return reference
end

function VM:invoke_native(name, args, argc)
    local fn = main_module_lookup(self.api, name)
    if type(fn) ~= 'function' then
        local fallback = rawget(_G, name)
        if type(fallback) == 'function' then fn = fallback end
    end
    if type(fn) ~= 'function' then
        self:warn(('未知函数 %s()，初始化表达式按未解析处理'):format(name))
        return nil, false
    end
    local ok, result = pcall(function()
        if argc == 0 then return fn() end
        return fn(table.unpack(args, 1, argc))
    end)
    if not ok then
        self:warn(('函数 %s() 执行失败: %s'):format(name, tostring(result)))
        return nil, false
    end
    return result, true
end

function VM:invoke(name, args, argc)
    -- ExecuteFunc("CustomFunction") 是 JASS 地图常见的初始化入口跳转；直接解释目标函数。
    if name == 'ExecuteFunc' and argc >= 1 and type(args[1]) == 'string' then
        local target = self:get_function(args[1])
        if target then return self:execute_function(target, {}, 0), true end
    end
    local custom = self:get_function(name)
    if custom then return self:execute_function(custom, args, argc), true end
    return self:invoke_native(name, args, argc)
end

function VM:new_frame(ast, args, argc)
    local vm = self
    local frame = { declared = {}, locals = {}, vm = self }
    for index, param in ipairs(ast.params) do
        local value = index <= argc and args[index] or nil
        frame.declared[param.name] = true
        frame.locals[param.name] = (value == nil) and NULL or value
    end
    function frame.get(name)
        if frame.declared[name] then
            local value = frame.locals[name]
            if value == NULL then return nil, true end
            return value, true
        end
        return vm.global_env.get(name)
    end
    function frame.get_func(name)
        return vm:get_func_ref(name), true
    end
    function frame.call(name, call_args, call_argc)
        return vm:invoke(name, call_args, call_argc)
    end
    return frame
end

function VM:execute_function(ast, args, argc)
    if self.depth == 0 then self.steps = 0 end
    if self.depth >= MAX_VM_DEPTH then
        error(('JASS 函数调用层数超过上限 %d（%s）'):format(MAX_VM_DEPTH, tostring(ast.name)), 0)
    end
    self.depth = self.depth + 1
    local frame = self:new_frame(ast, args or {}, argc or 0)
    local ok, signal = pcall(function() return self:exec_block(ast.body, frame) end)
    self.depth = self.depth - 1
    if not ok then error(signal, 0) end
    if signal and signal.kind == 'return' then return signal.value end
    return nil
end

function VM:assign(target, expr, frame)
    local value, resolved = evaluate(expr, frame)
    if target.kind == 'var' then
        local name = target.name
        if frame.declared and frame.declared[name] then
            if resolved then frame.locals[name] = (value == nil) and NULL or value end
        elseif self.state.defs[name] then
            if not self.state.defs[name].constant and resolved then
                self.state.values[name] = (value == nil) and NULL or value
            end
        elseif resolved then
            self.state.values[name] = (value == nil) and NULL or value
            if not self.state.extra_set[name] then
                self.state.extra_set[name] = true
                self.state.extra_order[#self.state.extra_order + 1] = name
            end
        end
    else
        local array, base_ok = evaluate(target.base, frame)
        local index, index_ok = evaluate(target.index, frame)
        if base_ok and index_ok and type(array) == 'table' and type(index) == 'number' then
            local ok = pcall(function() array[index] = value end)
            if not ok then
                self:warn(('数组赋值失败 %s[%s]: %s'):format(
                    tostring(target.base.name), tostring(index), '下标或类型不合法'))
            end
        end
    end
end

function VM:exec_statement(statement, frame)
    local kind = statement.kind
    if kind == 'set' then
        self.stats.assignments = self.stats.assignments + 1
        self:assign(statement.target, statement.expr, frame)
    elseif kind == 'call' then
        self.stats.calls = self.stats.calls + 1
        local warning_count = #self.state.warnings
        local _, resolved = evaluate(statement.expr, frame)
        if not resolved and #self.state.warnings == warning_count then
            self:warn(('第 %d 行: 初始化调用无法求值'):format(statement.line or 0))
        end
    elseif kind == 'local' then
        local value
        if statement.array then
            value = make_array(statement.type)
        elseif statement.initializer then
            local resolved
            value, resolved = evaluate(statement.initializer, frame)
            if not resolved then value = nil end
        else
            value = nil
        end
        frame.declared[statement.name] = true
        frame.locals[statement.name] = (value == nil) and NULL or value
    elseif kind == 'if' then
        local chosen = false
        for _, branch in ipairs(statement.branches) do
            local condition, resolved = evaluate(branch.condition, frame)
            local truthy = resolved and condition ~= nil and condition ~= false and condition ~= 0
            if truthy then
                chosen = true
                local signal = self:exec_block(branch.body, frame)
                if signal then return signal end
                break
            end
        end
        if not chosen and statement.else_body then
            local signal = self:exec_block(statement.else_body, frame)
            if signal then return signal end
        end
    elseif kind == 'loop' then
        while true do
            local signal = self:exec_block(statement.body, frame)
            if signal then
                if signal.kind == 'exitwhen' then break end
                return signal
            end
        end
    elseif kind == 'exitwhen' then
        local condition, resolved = evaluate(statement.expr, frame)
        if resolved and condition ~= nil and condition ~= false and condition ~= 0 then
            return { kind = 'exitwhen' }
        end
    elseif kind == 'return' then
        local value = nil
        if statement.expr then value = evaluate(statement.expr, frame) end
        return { kind = 'return', value = value }
    end
    return nil
end

function VM:exec_block(statements, frame)
    for _, statement in ipairs(statements) do
        self:step()
        local signal = self:exec_statement(statement, frame)
        if signal then return signal end
    end
    return nil
end

local function make_global_table(state)
    local globals = {}
    local meta = {
        __index = function(_, key)
            if type(key) ~= 'string' then return nil end
            local value = state.values[key]
            if value == nil or value == NULL then return nil end
            return value
        end,
        __newindex = function(_, key, value)
            if type(key) ~= 'string' then rawset(globals, key, value); return end
            local def = state.defs[key]
            if def and def.constant then return end -- JASS constant 只读
            if def and def.array and value == nil then return end
            if value == nil then
                state.values[key] = NULL
            else
                state.values[key] = value
            end
            if not def and not state.extra_set[key] then
                state.extra_set[key] = true
                state.extra_order[#state.extra_order + 1] = key
            end
        end,
        __pairs = function()
            local index = 0
            return function()
                index = index + 1
                local name
                if index <= #state.order then
                    name = state.order[index]
                else
                    local extra_index = index - #state.order
                    if extra_index > #state.extra_order then return nil end
                    name = state.extra_order[extra_index]
                end
                local value = state.values[name]
                if value == NULL then value = nil end
                return name, value
            end
        end,
        __metatable = false,
    }
    return setmetatable(globals, meta)
end

local function capture(ctx, message)
    ctx.errors:capture('load', message, { origin = '加载 war3map.j 全局变量' })
    ctx:log('error', message)
end

--- 创建 jass.globals 实例。
function M.new(ctx, api)
    local state = {
        defs = {},
        values = {},
        order = {},
        extra_set = {},
        extra_order = {},
        warnings = {},
    }
    local info = {
        loaded = false,
        finalized = false,
        source = nil,
        path = nil,
        definitions = {},
        assignments = 0,
        calls = 0,
        errors = {},
        warnings = state.warnings,
    }
    ctx.globals_info = info
    local globals = make_global_table(state)
    ctx.globals = globals

    local path = M.find_source(ctx)
    if not path then
        local cfg = ctx.cfg or {}
        local explicit = cfg.war3map_j or cfg.globals_file or cfg.jass_globals
        if type(explicit) == 'string' and explicit ~= '' then
            local msg = ('[globals] 找不到指定的 war3map.j: %s'):format(explicit)
            info.errors[#info.errors + 1] = msg
            capture(ctx, msg)
        end
        return globals
    end
    info.source, info.path = path, path
    local text, read_error = U.readfile(path)
    if not text then
        local msg = ('[globals] 无法读取 %s: %s'):format(path, tostring(read_error))
        info.errors[#info.errors + 1] = msg
        capture(ctx, msg)
        return globals
    end
    local ok, parsed = pcall(M.parse, text)
    if not ok then
        local msg = ('[globals] 解析 %s 失败: %s'):format(path, tostring(parsed))
        info.errors[#info.errors + 1] = msg
        capture(ctx, msg)
        return globals
    end
    info.loaded = true
    local source_text = parsed.text or text
    local vm = VM.new(ctx, api, state, source_text, parsed)
    info.config_found = parsed.functions.config ~= nil
    info.main_found = parsed.functions.main ~= nil
    info.functions = {}
    for name in pairs(parsed.functions) do info.functions[#info.functions + 1] = name end
    table.sort(info.functions)
    info.entries = {}

    local finalized = false
    local function initialize()
        if finalized then return end
        finalized = true
        local env = vm.global_env

        -- 声明初值可能调用 CreateUnit/InitHashtable 等函数；必须等玩家槽位初始化完成后再执行，
        -- 否则 Player(0) 会生成与 ctx.players 不同的临时句柄。
        for _, def in ipairs(parsed.definitions) do
            local value, resolved
            if def.array then
                value, resolved = make_array(def.type), true
            elseif def.initializer then
                value, resolved = evaluate(def.initializer, env)
                if not resolved then
                    value, resolved = default_for(def.type), true
                    vm:warn(
                        ('第 %d 行: 无法解析 %s 的初始化表达式，使用类型默认值'):format(def.line, def.name)
                    )
                end
            else
                value, resolved = default_for(def.type), true
            end
            if not state.defs[def.name] then state.order[#state.order + 1] = def.name end
            state.defs[def.name] = def
            state.values[def.name] = (value == nil) and NULL or value
        end

        local function run_entry(name)
            local ast = vm:get_function(name)
            if not ast then
                vm:warn(('找不到入口函数 %s()'):format(name))
                return
            end
            info.entries[#info.entries + 1] = name
            local depth_before = vm.depth
            local ok, err = xpcall(function()
                return vm:execute_function(ast, {}, 0)
            end, function(e)
                return debug.traceback(tostring(e), 2)
            end)
            vm.depth = depth_before
            if not ok then
                vm:warn(('执行 %s() 初始化失败: %s'):format(name, tostring(err)))
                ctx:log('warn', ('[globals] 执行 %s() 初始化失败: %s'):format(name, tostring(err)))
            end
        end

        -- 真实引擎先调用 config 配置玩家/队伍/出生点，再调用 main。
        -- 无 main 的简化脚本退回直接执行 InitGlobals（兼容上一版静态初始化行为）。
        if parsed.functions.config then run_entry('config') end
        if parsed.functions.main then
            run_entry('main')
        elseif parsed.functions.InitGlobals then
            run_entry('InitGlobals')
        end

        info.assignments = vm.stats.assignments
        info.calls = vm.stats.calls
        info.vm_steps = vm.steps

        info.definitions = {}
        for _, name in ipairs(state.order) do
            local def = state.defs[name]
            local current = state.values[name]
            if current == NULL then current = nil end
            info.definitions[#info.definitions + 1] = {
                name = name,
                type = def.type,
                array = def.array,
                constant = def.constant,
                line = def.line,
                value = current,
            }
        end
        info.definition_map = state.defs
        info.values = state.values
        info.finalized = true
        ctx.globals_finalize = nil
    end

    if ctx.players_initialized then
        initialize()
    else
        ctx.globals_finalize = initialize
    end
    return globals
end

return M
