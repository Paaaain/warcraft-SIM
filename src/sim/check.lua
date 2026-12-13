-- sim/check.lua — native 参数校验助手
--
-- 目标是“报错要能定位到脚本行、说清楚期望什么”，而不是让模拟器崩在内部。
local H = {}

local function fmt_value(v)
    local t = type(v)
    if t == 'string' then return string.format('%q', v) end
    if t == 'table' and getmetatable(v) and getmetatable(v).__tostring then
        local ok, s = pcall(tostring, v)
        if ok then return s end
    end
    return tostring(v)
end

local function fail(where, expected, got)
    error(string.format('%s: 参数类型错误，期望 %s，实际 %s', where or 'native', expected, got), 3)
end

H.fail = fail

--- 要求非空句柄对象
function H.handle(ctx, value, type_name, where)
    if value == nil or value == 0 then
        fail(where, type_name .. ' 句柄', 'null/nil')
    end
    local proxy = ctx.handle:expect(value, type_name, where)
    if proxy == nil then
        fail(where, type_name .. ' 句柄', 'null/nil')
    end
    return proxy
end

--- 允许 null 的句柄对象
function H.opt_handle(ctx, value, type_name, where)
    if value == nil or value == 0 then return nil end
    return ctx.handle:expect(value, type_name, where)
end

--- 任意对象句柄（不检查具体类型）
function H.any_handle(ctx, value, where)
    if value == nil or value == 0 then
        fail(where, 'handle', 'null/nil')
    end
    local rec = ctx.handle:rec_of(value)
    if not rec then fail(where, 'handle', type(value) .. ' ' .. fmt_value(value)) end
    if rec.destroyed then
        ctx.handle:record_use_after_destroy(rec, where)
        error(string.format('%s: 使用已销毁的句柄 %s:%#x', where or 'native', rec.type, rec.id), 3)
    end
    return value
end

--- 取句柄状态表
function H.state(ctx, value, type_name, where)
    local proxy = H.handle(ctx, value, type_name, where)
    local state = ctx.handle:state(proxy, where)
    return state, proxy
end

function H.number(value, where, default)
    if value == nil then return default or 0.0 end
    local n = tonumber(value)
    if not n then fail(where, 'number', type(value) .. ' ' .. fmt_value(value)) end
    return n
end

function H.real(value, where, default)
    return H.number(value, where, default)
end

function H.integer(value, where, default)
    if value == nil then return default or 0 end
    local n = tonumber(value)
    if not n then fail(where, 'integer', type(value) .. ' ' .. fmt_value(value)) end
    local i = math.tointeger(n)
    if i then return i end
    -- 脚本里偶尔用 3.0 这种浮点表示整数
    if n == math.floor(n) then return math.floor(n) end
    error(string.format('%s: 参数应为整数，实际 %s', where or 'native', tostring(n)), 3)
end

function H.boolean(value, where, default)
    if value == nil then return default or false end
    if type(value) == 'boolean' then return value end
    if value == 0 then return false end
    if value == 1 then return true end
    fail(where, 'boolean', type(value) .. ' ' .. fmt_value(value))
end

function H.string(value, where, default)
    if value == nil then return default or '' end
    local t = type(value)
    if t == 'string' then return value end
    if t == 'number' then return tostring(value) end
    fail(where, 'string', t .. ' ' .. fmt_value(value))
end

--- code 参数：函数，或带回调的 boolexpr/filterfunc
function H.code(ctx, value, where)
    if type(value) == 'function' then return value end
    if ctx.handle:rec_of(value) then
        local state = ctx.handle:state(value, where)
        if type(state) == 'table' and state.fn then return state.fn end
    end
    if value == nil then return nil end
    fail(where, 'code(function)', type(value) .. ' ' .. fmt_value(value))
end

--- 取代码回调，允许 nil（表示取消）
function H.opt_code(ctx, value, where)
    if value == nil or value == 0 then return nil end
    return H.code(ctx, value, where)
end

--- boolexpr / conditionfunc / filterfunc：既接受句柄也接受裸函数
function H.boolexpr(ctx, value, where)
    if value == nil then return nil end
    if type(value) == 'function' then return { fn = value, kind = 'function' } end
    local rec = ctx.handle:rec_of(value)
    if rec then
        if rec.destroyed then
            ctx.handle:record_use_after_destroy(rec, where)
            error(string.format('%s: 使用已销毁的 boolexpr', where or 'native'), 3)
        end
        return rec.state
    end
    fail(where, 'boolexpr', type(value) .. ' ' .. fmt_value(value))
end

--- 数值格式化成 jass 风格的 4CC（错误信息友好）
function H.fourcc_str(value)
    if type(value) ~= 'number' then return tostring(value) end
    local ok, s = pcall(string.pack, '>i4', value)
    if ok and #s == 4 then
        local printable = true
        for i = 1, 4 do
            local b = s:byte(i)
            if b < 32 or b > 126 then
                printable = false
                break
            end
        end
        if printable then return s end
    end
    return string.format('%#x', value)
end

return H
