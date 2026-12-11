-- 支撑模块：storm / lni / bignum / lpeg / yasio / ffi / snapshot / log / console / import / register_japi
local U = require('sim.util')

test('storm 读写文件', function(ctx)
    local storm = require('jass.storm')
    assert(storm.save('unit_test/hello.txt', 'hello sim'), 'save 应成功')
    assert(storm.load('unit_test/hello.txt') == 'hello sim', 'load 应读回')
    assert(storm.load('unit_test/not_exists.txt') == nil, '不存在返回 nil')
end)

test('lni 解析', function(ctx)
    local lni = require('jass.lni')
    local text = [[
// 注释
[hero]
name = "剑圣"
level = 10
tags = { "a", "b" }
[default]
hp = 100
]]
    local data, default, enum = lni(text)
    assert(data.hero.name == '剑圣', '字符串与 section')
    assert(data.hero.level == 10, '数字')
    assert(#data.hero.tags == 2 and data.hero.tags[1] == 'a', '数组')
    assert(default.hp == 100, 'default section')
end)

test('bignum: hex/bin/sha1/powmod', function(ctx)
    local bignum = require('jass.bignum')
    assert(bignum.hex(bignum.bin('1F2A')) == '1F2A', 'hex/bin 互逆')
    local digest = bignum.sha1('abc')
    local hex = {}
    for i = 1, #digest do hex[i] = string.format('%02x', digest:byte(i)) end
    assert(table.concat(hex) == 'a9993e364706816aba3e25717850c26c9cd0d89d', 'SHA-1 标准向量')
    local three = bignum.new('\3')
    local four = bignum.new('\4')
    local five = bignum.new('\5')
    assert(bignum.hex(tostring(three:powmod(four, five))) == '1', '3^4 mod 5 = 1')
    assert(#three == 1 and tostring(three) == '\3', '__len / __tostring')
end)

test('lpeglabel 子集', function(ctx)
    local lpeg = require('lpeglabel')
    local P, R, S, C = lpeg.P, lpeg.R, lpeg.S, lpeg.C
    local num = C(R('09') ^ 1)
    local pattern = P('value=') * num
    local captured = lpeg.match(pattern, 'value=1234')
    assert(captured == '1234', '捕获数字，实际 ' .. tostring(captured))
    assert(lpeg.match(P('abc'), 'abd') == nil, '不匹配返回 nil')
    assert(lpeg.match(P('abc') + P('xyz'), 'xyz') ~= nil, '选择分支')
    assert(lpeg.match(S('ab') ^ 2, 'abab'), '集合重复')
end)

test('yasio 流编解码', function(ctx)
    local yasio = require('yasio')
    local ob = yasio.obstream.new()
    ob:write_u8(7)
    ob:write_u32(0x12345678)
    ob:write_i16(-2)
    ob:write_bool(true)
    ob:write_bytes('ok')
    local ib = yasio.ibstream.new(ob:to_string())
    assert(ib:read_u8() == 7, 'u8')
    assert(ib:read_u32() == 0x12345678, 'u32（小端）')
    assert(ib:read_i16() == -2, 'i16')
    assert(ib:read_bool() == true, 'bool')
    assert(ib:read_bytes(2) == 'ok', 'bytes')
end)

test('yasio io_service 回环', function(ctx)
    local yasio = require('yasio')
    local svc = yasio.io_service.new({})
    local events = {}
    local packet = nil
    svc:start(function(ev)
        events[#events + 1] = ev:kind()
        if ev:kind() == yasio.YEK_ON_PACKET then
            packet = ev:packet():to_string()
        end
    end)
    svc:open(1, 0)
    local written = svc:write(1, 'hello')
    assert(written == 5, 'write 返回写入字节数')
    svc:dispatch(10)
    assert(packet == 'hello', '应收到回环数据')
    assert(#events >= 2, '应至少收到连接与数据事件')
end)

test('network 注册更新回调', function(ctx, sim)
    local network = require('network')
    local called = 0
    network.set_yasio_update_callback(function() called = called + 1 end)
    sim.tick(0.1)
    assert(called >= 1, '更新回调应被调用')
end)

test('ffi 桩：cdef/new/sizeof/load', function(ctx)
    local ffi = require('ffi')
    ffi.cdef('struct Point { int x; int y; };')
    local arr = ffi.new('int[?]', 4)
    assert(#arr == 4, '数组长度')
    assert(ffi.sizeof('int') == 4, 'sizeof(int)')
    assert(ffi.sizeof('char') == 1, 'sizeof(char)')
    local libc = ffi.load('libc')
    assert(libc.malloc(8) == 0, 'C 调用回退为 0')
    local cb = ffi.new_callback()
    cb:set(function() end)
    cb:free()
end)

test('snapshot 深拷贝', function(ctx)
    local snapshot = require('snapshot')
    local src = { a = 1, nested = { b = 2 } }
    local snap = snapshot(src)
    assert(snap.a == 1 and snap.nested.b == 2, '应复制内容')
    snap.nested.b = 99
    assert(src.nested.b == 2, '深拷贝后互不影响')
    assert(snap.handles and snap.handles.counts, '应带句柄快照')
end)

test('log 写入文件', function(ctx)
    local log = require('jass.log')
    local path = ctx.cfg.data_dir .. '/unit_test/log.txt'
    U.mkdir(ctx.cfg.data_dir .. '/unit_test')
    os.remove(path)
    log.path = 'unit_test/log.txt'
    log.level = 'info'
    log.debug('should be filtered')
    log.info('hello log')
    log.path = nil
    local content = U.read_file(path) or ''
    assert(content:match('hello log'), '应写入 info 日志')
    assert(not content:match('should be filtered'), 'debug 应被 level 过滤')
end)

test('console.read 回调', function(ctx, sim)
    local console = require('jass.console')
    local got = false
    console.read(function(text) got = true end)
    sim.tick(0.1)
    assert(got, 'console.read 应在下一帧回调')
end)

test('import 相对路径模块', function(ctx)
    local base = ctx.cfg.data_dir .. '/importcase'
    U.mkdir(base)
    U.write_file(base .. '/mod.lua', 'return { value = 42 }\n')
    U.write_file(base .. '/main.lua', [[
local m = import 'mod'
local m2 = import '.mod'
return m.value + m2.value
]])
    local chunk = assert(loadfile(base .. '/main.lua'))
    local result = chunk()
    assert(result == 84, 'import 应能加载同目录模块，实际 ' .. tostring(result))
end)

test('register_japi 动态注册平台函数', function(ctx)
    register_japi([[
native SimCustomFunc takes integer a, string b returns integer
function SimCustomBool takes nothing returns boolean
]])
    local japi = require('jass.japi')
    assert(type(japi.SimCustomFunc) == 'function', '应注册成功')
    assert(japi.SimCustomFunc(1, 'x') == 0, '默认返回 0')
    assert(japi.SimCustomBool() == false, '默认返回 false')
end)

test('post_message 记录请求', function(ctx)
    post_message('http://example.com/api', '{"a":1}')
    local msgs = ctx.messages
    local last = msgs[#msgs]
    assert(last.kind == 'post' and last.url == 'http://example.com/api', '应记录 HTTP 请求')
end)

test('register_unit_type 影响 IsUnitType / selector / 血量上限', function(ctx, sim)
    local C = require('jass.common')
    sim.register_unit_type(0x48616D67, { hero = true, max_life = 500.0, max_mana = 100.0, name = '英雄' })
    local u = C.CreateUnit(C.Player(0), 0x48616D67, 0.0, 0.0, 0)
    assert(C.IsUnitType(u, C.UNIT_TYPE_HERO), '应识别为英雄')
    assert(C.GetUnitState(u, C.UNIT_STATE_MAX_LIFE) == 500.0, '血量上限应来自类型元数据')
    assert(C.GetUnitName(u) == '英雄', '名称来自类型元数据')
    local heroes = require('jass.selector').hero()
    assert(#heroes == 1 and heroes[1] == u, 'selector.hero 应返回该英雄')
end)

test('jass.hook 替换 native 后立即生效，并可调用原函数', function(ctx)
    local C = require('jass.common')
    local hook = require('jass.hook')
    local u = C.CreateUnit(C.Player(0), 0x68706561, 10.0, 0.0, 0)
    local original = hook.GetUnitX
    hook.GetUnitX = function(h) return original(h) + 100.0 end
    assert(C.GetUnitX(u) == 110.0, 'jass.common 调用应走勾子')
    hook.GetUnitX = nil
    assert(C.GetUnitX(u) == 10.0, '取消勾子后恢复')
end)

test('jass.hook 中调用从 jass.common 捕获的原函数不会递归', function(ctx)
    local C = require('jass.common')
    local hook = require('jass.hook')
    local u = C.CreateUnit(C.Player(0), 0x68706561, 3.0, 0.0, 0)
    local original = C.GetUnitX
    hook.GetUnitX = function(h) return original(h) + 1.0 end
    assert(C.GetUnitX(u) == 4.0, '捕获的引用应保持原实现')
    hook.GetUnitX = nil
end)

test('register_japi 不覆盖已实现的平台语义', function(ctx)
    ctx.input.mouseX = 123
    register_japi('native DzGetMouseX takes nothing returns integer')
    local japi = require('jass.japi')
    assert(japi.DzGetMouseX() == 123, '应保留 DzGetMouseX 的真实实现')
end)

test('lni 支持数字键、嵌套 section 与内联表', function(ctx)
    local lni = require('jass.lni')
    local data = lni([[
[gameMode]
1 = { GameMode = "测试模式", GameDifficult = 1 }
[link.mallitem]
道具 = "i001"
]])
    assert(data.gameMode[1].GameMode == '测试模式', '数字键 + 内联表')
    assert(data.gameMode[1].GameDifficult == 1, '内联数字')
    assert(data.link.mallitem['道具'] == 'i001', '嵌套 section')
end)

test('UTF-8 路径的 loadfile（Windows ANSI 转换）', function(ctx)
    local path = ctx.cfg.data_dir .. '/unit_test/配置.lua'
    U.write_file(path, 'return 42')
    local chunk, err = U.loadfile(path)
    assert(chunk, '应能加载中文路径: ' .. tostring(err))
    assert(chunk() == 42)
end)

test('jass.japi 未声明函数回退到 jass.common', function(ctx)
    local C = require('jass.common')
    local japi = require('jass.japi')
    assert(type(japi.IsTerrainPathable) == 'function', 'japi 应能调用 common native')
    local u = C.CreateUnit(C.Player(0), 0x68706561, 0, 0, 0)
    local trig = C.CreateTrigger()
    C.TriggerRegisterUnitEvent(trig, u, C.EVENT_UNIT_DEATH)
    local seen
    C.TriggerAddAction(trig, function() seen = japi.GetTriggerUnit() end)
    C.KillUnit(u)
    assert(seen == u, 'japi.GetTriggerUnit 应返回事件单位')
    C.DestroyTrigger(trig)
end)

test('jass.globals 每次赋值都触发变量事件', function(ctx)
    local C = require('jass.common')
    local globals = require('jass.globals')
    local values = {}
    local t = C.CreateTrigger()
    C.TriggerRegisterVariableEvent(t, 'gg_test', C.GREATER_THAN, 0)
    C.TriggerAddAction(t, function() values[#values + 1] = globals.gg_test end)
    globals.gg_test = 5
    globals.gg_test = 20
    assert(#values == 2, '两次赋值都应触发，实际 ' .. #values)
    assert(values[2] == 20)
    C.DestroyTrigger(t)
end)
