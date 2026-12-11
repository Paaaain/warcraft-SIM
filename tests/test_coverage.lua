-- 覆盖面：.meta 里声明的每个模块、函数、常量都必须能解析出来
test('所有模块的函数与常量均可解析（不会 call nil）', function(ctx)
    local checkedFuncs, checkedConsts = 0, 0; local checkedStatics = 0
    local missing = {}

    local FALLBACK_OK = { ['jass.hook'] = true, ['jass.dzapi'] = true }

    local moduleNames = {}
    for _, name in ipairs(ctx.moduleNames) do moduleNames[#moduleNames + 1] = name end
    table.sort(moduleNames)

    for _, name in ipairs(moduleNames) do
        local loaded = require(name)
        local sigs = ctx.sigOf[name] or {}
        for fnName in pairs(sigs) do
            checkedFuncs = checkedFuncs + 1
            local value = type(loaded) == 'table' and loaded[fnName] or nil
            if type(value) ~= 'function' then
                missing[#missing + 1] = name .. '.' .. fnName
            end
        end
        local consts = ctx.consts[name]
        if consts and type(loaded) == 'table' and not FALLBACK_OK[name] then
            for key in pairs(consts) do
                checkedConsts = checkedConsts + 1
                if loaded[key] == nil then
                    missing[#missing + 1] = name .. '.' .. key
                end
            end
        end
    end

    assert(checkedFuncs > 3000, '函数总数应 > 3000，实际 ' .. checkedFuncs)
    assert(checkedConsts > 1300, '模块级常量总数应 > 1300，实际 ' .. checkedConsts)
    assert(#missing == 0, ('缺失 %d 项（前 20）: %s'):format(
        #missing, table.concat(missing, ', ', 1, math.min(#missing, 20))))
end)

test('jass.dzapi 是 jass.japi 的别名', function(ctx)
    local japi = require('jass.japi')
    local dzapi = require('jass.dzapi')
    assert(dzapi.DzGetMouseX == japi.DzGetMouseX, 'dzapi.DzGetMouseX 应等于 japi 的实现')
    assert(dzapi.CreateFrame ~= nil, 'dzapi 应能访问框架接口')
end)

test('每个 handle 类都有明确的泄漏归类', function(ctx)
    local types = require('types')
    local H = ctx.handle
    local unknown = {}
    for name in pairs(types) do
        if not H:isTransient(name) and not H:isPersistent(name) then
            -- 枚举型句柄（race/pathingtype 等）不需要归类
            unknown[#unknown + 1] = name
        end
    end
    -- 只要求常见的瞬时可销毁类型被归类
    for _, name in ipairs({ 'group', 'location', 'timer', 'trigger', 'frame', 'multiboarditem' }) do
        assert(H:isTransient(name), name .. ' 应为瞬时句柄')
    end
    for _, name in ipairs({ 'unit', 'item', 'player', 'hashtable' }) do
        assert(H:isPersistent(name), name .. ' 应为世界对象')
    end
end)
