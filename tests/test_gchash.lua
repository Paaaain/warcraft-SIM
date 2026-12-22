-- tests/test_gchash.lua — jass.debug.gchash 的稳定 pairs/next 顺序
local system_pairs, system_next = pairs, next

local function define(h)
    h.test('gchash: 标记表自身的 pairs/next 顺序固定且不增加隐藏键', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local dbg = require 'jass.debug'
            local t = { z = 1, ['10'] = 2, a = 3, [2] = 4, [1] = 5, [true] = 6, [''] = 7 }
            dbg.gchash(t, 7)

            local function keys_with_pairs(tbl)
                local keys = {}
                for k in pairs(tbl) do keys[#keys + 1] = tostring(k) end
                return table.concat(keys, '|')
            end
            local function keys_with_next(tbl)
                local keys, k, v = {}, next(tbl)
                while k ~= nil do
                    keys[#keys + 1] = tostring(k)
                    k, v = next(tbl, k)
                end
                return table.concat(keys, '|')
            end

            TEST.order = keys_with_pairs(t)
            TEST.next_order = keys_with_next(t)
            TEST.repeat_order = keys_with_pairs(t)
            TEST.count = 0
            for _ in pairs(t) do TEST.count = TEST.count + 1 end
            TEST.hidden = rawget(t, 'gchash') ~= nil or rawget(t, '__gchash') ~= nil
        ]==], '=gchash_self')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        local expected = '1|2||10|a|z|true'
        h.eq(got.order, expected)
        h.eq(got.next_order, expected)
        h.eq(got.repeat_order, expected)
        h.eq(got.count, 7, 'pairs 得到的键数应与实际字段数一致')
        h.falsy(got.hidden, 'gchash 不应写入脚本可见字段')
    end)

    h.test('gchash: 其他表的 table 键按 gchash 排序，不受插入次序影响', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local dbg = require 'jass.debug'
            local names = { 'alpha', 'beta', 'gamma', 'delta' }
            local hashes = { alpha = 30, beta = 5, gamma = 100, delta = 7 }
            local keys = {}
            for i = 1, #names do
                local name = names[i]
                keys[name] = { id = name }
                dbg.gchash(keys[name], hashes[name])
            end

            local function id_order(tbl)
                local ids = {}
                for k in pairs(tbl) do ids[#ids + 1] = k.id end
                return table.concat(ids, ',')
            end
            local function next_order(tbl)
                local ids, k, v = {}, next(tbl)
                while k ~= nil do
                    ids[#ids + 1] = k.id
                    k, v = next(tbl, k)
                end
                return table.concat(ids, ',')
            end

            local forward, reverse = {}, {}
            for i = 1, #names do
                local k = keys[names[i]]
                forward[k] = i
                reverse[keys[names[#names - i + 1]]] = i * 10
            end
            TEST.forward = id_order(forward)
            TEST.reverse = id_order(reverse)
            TEST.next_order = next_order(reverse)
        ]==], '=gchash_container')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.forward, 'beta,delta,alpha,gamma')
        h.eq(got.reverse, got.forward, '相同键集合应得到相同顺序')
        h.eq(got.next_order, got.forward, 'next 与 pairs 的顺序应一致')
    end)

    h.test('gchash: 重复绑定、同哈希平局、负整数与遍历中删除键', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local dbg = require 'jass.debug'
            local k1, k2, k3 = { id = 'k1' }, { id = 'k2' }, { id = 'k3' }
            dbg.gchash(k1, 50)
            dbg.gchash(k2, 50)
            dbg.gchash(k3, 1)
            local holder = { [k1] = 1, [k2] = 2, [k3] = 3 }
            local function ids(tbl)
                local out = {}
                for k in pairs(tbl) do out[#out + 1] = k.id end
                return table.concat(out, ',')
            end
            TEST.tied = ids(holder)
            dbg.gchash(k2, 2)
            TEST.rebound = ids(holder)

            local a, b, c = { id = 'a' }, { id = 'b' }, { id = 'c' }
            dbg.gchash(a, -1)
            dbg.gchash(b, 4294967295)
            dbg.gchash(c, 0)
            local wrapped = { [a] = 1, [b] = 2, [c] = 3 }
            TEST.wrapped = ids(wrapped)

            local visited, k, v = {}, next(holder)
            while k ~= nil do
                visited[#visited + 1] = k.id
                local current = k
                k, v = next(holder, current)
                if current.id ~= 'k3' then holder[current] = nil end
            end
            TEST.visited = table.concat(visited, ',')
            TEST.remaining = ids(holder)
        ]==], '=gchash_rebind')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.tied, 'k3,k1,k2', '哈希升序，同哈希时按首次绑定次序')
        h.eq(got.rebound, 'k3,k2,k1', '重复绑定应更新排序位置')
        h.eq(got.wrapped, 'c,a,b', '-1 应规范化为无符号 32 位哈希')
        h.eq(got.visited, 'k3,k2,k1', 'next 遍历中删除当前键仍应访问全部键')
        h.eq(got.remaining, 'k3', '只应删除遍历时移除的键')
    end)

    h.test('gchash: 参数校验、普通表与 __pairs 兼容，卸载后还原全局函数', function()
        local rt = h.runtime()
        local dbg = package.loaded['jass.debug']
        h.truthy(pairs ~= system_pairs, '运行中的脚本应使用稳定迭代包装')
        h.truthy(next ~= system_next, '运行中的 next 应使用稳定迭代包装')

        local plain = { b = 1, a = 2 }
        h.truthy(pairs(plain) == system_pairs(plain), '未标记的普通表应直接使用原始 pairs')
        h.eq(system_next(plain), next(plain), '未标记的普通表 next 行为应保持不变')

        h.throws(function() dbg.gchash(1, 2) end, 'table expected', 'table 参数类型校验')
        h.throws(function() dbg.gchash({}, '2') end, 'integer expected', 'hash 参数类型校验')
        h.throws(function() dbg.gchash({}, 1.5) end, 'no integer representation', 'hash 必须为整数')
        h.throws(function() dbg.gchash({}) end, 'integer expected', '缺少 hash 参数应报错')

        local ok, err = rt:run_source([==[
            TEST = {}
            local dbg = require 'jass.debug'
            local function custom_pairs(tbl)
                local i = 0
                return function()
                    i = i + 1
                    if i == 1 then return 'first', 11 end
                    if i == 2 then return 'second', 22 end
                end, tbl, nil
            end
            local custom = setmetatable({ a = 1, b = 2 }, { __pairs = custom_pairs })
            dbg.gchash(custom, 3)
            local out = {}
            for k, v in pairs(custom) do out[#out + 1] = k .. '=' .. v end
            TEST.order = table.concat(out, ',')
            local ok_float = pcall(dbg.gchash, {}, 4.0)
            TEST.float_ok = ok_float
        ]==], '=gchash_meta')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.order, 'first=11,second=22', '已有 __pairs 元方法时应尊重自定义迭代')
        h.truthy(got.float_ok, '可精确转为整数的浮点 hash 应可接受')

        rt:dispose()
        h.truthy(pairs == system_pairs, '卸载后应还原原始 pairs')
        h.truthy(next == system_next, '卸载后应还原原始 next')
        local after = { b = 1, a = 2 }
        h.eq(next(after), system_next(after), '卸载后 next 应继续工作')
    end)
end

return define
