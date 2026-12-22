-- sim/gchash.lua — jass.debug.gchash 的本地实现
--
-- 真正的 Lua 表会按对象地址计算 table 键的哈希，地址在不同运行间变化，
-- 因而 pairs 的顺序不可复现。这里用弱键索引记录每张表绑定的 gchash，
-- 仅替换地图脚本可见的 pairs/next，让带标记的表按稳定顺序遍历：
--   * 标记表自身：按键的类型和内容排序；table 键优先使用它的 gchash；
--   * 其他表：只要含有标记 table 作为键，就对整张表使用同样的稳定顺序；
--   * 未涉及 gchash 的表：直接委托内置 pairs/next，保持原有行为。
local raw_pairs = pairs
local raw_next = next
local raw_get = rawget
local raw_rawequal = rawequal
local raw_type = type
local raw_tostring = tostring
local raw_pcall = pcall
local raw_setmetatable = setmetatable
local raw_getmetatable = (debug and debug.getmetatable) or getmetatable
local raw_getinfo = debug and debug.getinfo
local math_tointeger = math.tointeger
local format = string.format
local concat = table.concat
local sort = table.sort

local M = {}

local State = {}
State.__index = State

function M.new()
    return raw_setmetatable({
        marks = raw_setmetatable({}, { __mode = 'k' }),
        cache = raw_setmetatable({}, { __mode = 'k' }),
        next_seq = 0,
    }, State)
end

--- 给 table 绑定 gchash；同一个表重复绑定会更新哈希，保留首次绑定次序。
function State:bind(tbl, hash)
    if raw_type(tbl) ~= 'table' then
        error("bad argument #1 to 'gchash' (table expected, got " .. raw_type(tbl) .. ')', 3)
    end
    if raw_type(hash) ~= 'number' then
        error("bad argument #2 to 'gchash' (integer expected, got " .. raw_type(hash) .. ')', 3)
    end
    local value = math_tointeger(hash)
    if value == nil then
        error("bad argument #2 to 'gchash' (number has no integer representation)", 3)
    end
    value = value & 0xFFFFFFFF

    local mark = self.marks[tbl]
    if mark then
        mark.hash = value
    else
        self.next_seq = self.next_seq + 1
        self.marks[tbl] = { hash = value, seq = self.next_seq }
    end
end

local function other_tag(value)
    local ok, text = raw_pcall(raw_tostring, value)
    if not ok then return '?' end
    return (text:gsub('0x%x+', '0x'))
end

--- 为未绑定的对象生成尽量稳定的比较依据。只有内容完全相同的不同对象
--- （例如两个空 table）无法仅凭内容区分，最终才会回退到原始遍历次序。
local function value_tag(state, value, seen, depth)
    local kind = raw_type(value)
    if kind == 'nil' then
        return 'nil'
    elseif kind == 'boolean' then
        return value and 'boolean:true' or 'boolean:false'
    elseif kind == 'number' or kind == 'string' then
        return kind .. ':' .. (kind == 'string' and (#value .. ':' .. value) or raw_tostring(value))
    elseif kind == 'table' then
        local mark = state.marks[value]
        if mark then
            return 'marked:' .. format('%d:%d', mark.hash, mark.seq)
        end
        if depth >= 24 then return 'table:depth' end
        if seen[value] then return 'table:cycle' end
        seen[value] = true
        local parts = {}
        for k, v in raw_next, value do
            parts[#parts + 1] = value_tag(state, k, seen, depth + 1)
                .. '=' .. value_tag(state, v, seen, depth + 1)
        end
        seen[value] = nil
        sort(parts)
        return 'table{' .. concat(parts, ';') .. '}'
    elseif kind == 'function' and raw_getinfo then
        local info = raw_getinfo(value, 'S')
        if info then
            return 'function:' .. raw_tostring(info.what) .. ':'
                .. raw_tostring(info.source) .. ':' .. format('%d', info.linedefined or -1)
                .. ':' .. format('%d', info.lastlinedefined or -1)
        end
    end
    return kind .. ':' .. other_tag(value)
end

function State:describe(key)
    local kind = raw_type(key)
    if kind == 'number' then
        return 1, key, 0
    elseif kind == 'string' then
        return 2, key, 0
    elseif kind == 'boolean' then
        return 3, key and 1 or 0, 0
    elseif kind == 'table' then
        local mark = self.marks[key]
        if mark then
            -- gchash 作为 table 键的首要排序依据；同哈希按首次绑定次序打破平局。
            return 4, mark.hash, mark.seq
        end
        return 5, value_tag(self, key, {}, 0), 0
    end
    return 6, value_tag(self, key, {}, 0), 0
end

function State:ordered_keys(tbl)
    local entries = {}
    local n = 0
    for key in raw_next, tbl do
        n = n + 1
        local rank, value, seq = self:describe(key)
        entries[n] = {
            key = key,
            rank = rank,
            value = value,
            seq = seq,
            index = n,
        }
    end
    sort(entries, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.value ~= b.value then return a.value < b.value end
        if a.seq ~= b.seq then return a.seq < b.seq end
        return a.index < b.index
    end)
    local keys = {}
    for i = 1, n do keys[i] = entries[i].key end
    return keys
end

function State:needs_stable(tbl)
    if self.marks[tbl] then return true end
    for key in raw_next, tbl do
        if raw_type(key) == 'table' and self.marks[key] then return true end
    end
    return false
end

local function find_key(keys, key)
    for i = 1, #keys do
        if raw_rawequal(keys[i], key) then return i end
    end
    return nil
end

--- 安装地图脚本可见的 pairs/next 包装；通过 set_global 安装以便卸载时还原。
function M.install(state, set_global)
    set_global('pairs', function(tbl)
        if raw_type(tbl) == 'table' then
            local mt = raw_getmetatable and raw_getmetatable(tbl)
            if mt == nil or raw_get(mt, '__pairs') == nil then
                if state:needs_stable(tbl) then
                    local keys = state:ordered_keys(tbl)
                    local i, n = 0, #keys
                    return function(target)
                        while i < n do
                            i = i + 1
                            local key = keys[i]
                            local value = raw_get(target, key)
                            if value ~= nil then return key, value end
                        end
                    end, tbl, nil
                end
            end
        end
        return raw_pairs(tbl)
    end)

    set_global('next', function(tbl, key)
        if raw_type(tbl) ~= 'table' then return raw_next(tbl, key) end

        local record = state.cache[tbl]
        if not state:needs_stable(tbl) and record == nil then
            return raw_next(tbl, key)
        end

        local keys
        if key == nil then
            keys = state:ordered_keys(tbl)
        elseif record and find_key(record, key) then
            -- 使用遍历开始时的快照，允许脚本在遍历中删除当前键。
            keys = record
        else
            keys = state:ordered_keys(tbl)
            if not find_key(keys, key) then error("invalid key to 'next'", 2) end
        end
        state.cache[tbl] = keys

        local start = 1
        if key ~= nil then start = find_key(keys, key) + 1 end
        for i = start, #keys do
            local k = keys[i]
            local value = raw_get(tbl, k)
            if value ~= nil then return k, value end
        end
        state.cache[tbl] = nil
        return nil
    end)
end

return M
