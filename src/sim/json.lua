-- sim/json.lua — 极简 JSON 编码（只用于导出报告）
local Json = {}

local ESCAPES = {
    ['"'] = '\\"',
    ['\\'] = '\\\\',
    ['\b'] = '\\b',
    ['\f'] = '\\f',
    ['\n'] = '\\n',
    ['\r'] = '\\r',
    ['\t'] = '\\t',
}

local function escape(s)
    return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
        return ESCAPES[c] or string.format('\\u%04X', c:byte())
    end) .. '"'
end

local function encode_value(value, out, depth, seen)
    local t = type(value)
    if value == nil then
        out[#out + 1] = 'null'
    elseif t == 'boolean' then
        out[#out + 1] = value and 'true' or 'false'
    elseif t == 'number' then
        if math.type(value) == 'integer' then
            out[#out + 1] = string.format('%d', value)
        else
            if value ~= value or value == math.huge or value == -math.huge then
                out[#out + 1] = 'null'
            else
                out[#out + 1] = string.format('%.17g', value)
            end
        end
    elseif t == 'string' then
        out[#out + 1] = escape(value)
    elseif t == 'table' then
        if seen[value] then
            out[#out + 1] = 'null'
            return
        end
        seen[value] = true
        local is_array = true
        local n = #value
        for k in pairs(value) do
            if math.type(k) ~= 'integer' or k < 1 or k > n then
                is_array = false
                break
            end
        end
        if is_array then
            out[#out + 1] = '['
            for i = 1, n do
                if i > 1 then out[#out + 1] = ',' end
                encode_value(value[i], out, depth + 1, seen)
            end
            out[#out + 1] = ']'
        else
            out[#out + 1] = '{'
            local keys = {}
            for k in pairs(value) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b)
                if type(a) == type(b) and (type(a) == 'string' or type(a) == 'number') then
                    return a < b
                end
                return tostring(a) < tostring(b)
            end)
            for i, k in ipairs(keys) do
                if i > 1 then out[#out + 1] = ',' end
                out[#out + 1] = escape(tostring(k))
                out[#out + 1] = ':'
                encode_value(value[k], out, depth + 1, seen)
            end
            out[#out + 1] = '}'
        end
        seen[value] = nil
    else
        out[#out + 1] = escape(tostring(value))
    end
end

function Json.encode(value)
    local out = {}
    encode_value(value, out, 0, {})
    return table.concat(out)
end

return Json
