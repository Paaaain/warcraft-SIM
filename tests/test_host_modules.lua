-- tests/test_host_modules.lua — jass.log / jass.console / jass.bignum / jass.hook
local function define(h)
    h.test('宿主模块: jass.log 级别过滤、格式化返回值与文件落盘', function()
        local path = 'tests/tmp/jass_host_log.txt'
        os.remove(path)
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local log = require 'jass.log'
            TEST.initial_level = log.level
            TEST.initial_path = log.path
            log.path = 'tests/tmp/jass_host_log.txt'
            TEST.path_value = log.path
            local before = #sim.logs()
            log.level = 'warn'
            TEST.level_warn = log.level
            TEST.filtered_trace = log.trace('trace-hidden')
            TEST.filtered_debug = log.debug('debug-hidden')
            local line = log.warn('warn-visible', 42)
            TEST.line = line
            TEST.error_line = log.error('error-visible')
            log.level = 'fatal'
            TEST.filtered_info = log.info('info-hidden')
            log.level = 'not-a-level'
            TEST.invalid_level_kept = log.level
            TEST.set_unknown = log.set_level('bogus')
            TEST.set_known = log.set_level('error')
            TEST.level_error = log.level
            TEST.error_again = log.error('error-again')
            log.level = 'warn'
            log.warn('file-warn')
            log.error('file-error')
            log.close()
            TEST.closed_path = log.path
            TEST.log_count = #sim.logs() - before
            TEST.messages = {}
            for i = before + 1, #sim.logs() do
                TEST.messages[#TEST.messages + 1] = sim.logs()[i].text
            end
        ]==], '=host_log')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.initial_level, 'trace')
        h.eq(got.initial_path, nil)
        h.eq(got.level_warn, 'warn')
        h.eq(got.filtered_trace, nil)
        h.eq(got.filtered_debug, nil)
        h.truthy(type(got.line) == 'string' and got.line:find('%[warn%]') and got.line:find('warn%-visible'))
        h.match(got.error_line, '%[error%]')
        h.eq(got.filtered_info, nil)
        h.eq(got.invalid_level_kept, 'fatal', '无效级别赋值不应改变当前过滤级别')
        h.falsy(got.set_unknown)
        h.truthy(got.set_known)
        h.eq(got.level_error, 'error')
        h.truthy(type(got.error_again) == 'string')
        h.eq(got.log_count, 5, '只有达到级别的五次日志进入 ctx.logs')
        h.eq(table.concat(got.messages, ','),
            'warn-visible 42,error-visible,error-again,file-warn,file-error',
            '记录到的文本应只是原始消息')
        h.eq(got.path_value, path)
        h.eq(got.closed_path, nil)

        local file = io.open(path, 'rb')
        h.truthy(file, '日志文件应已创建')
        local content = file:read 'a'
        file:close()
        h.match(content, '%[warn%]%: file%-warn')
        h.match(content, '%[error%]%: file%-error')
        h.match(content, 'error%-visible')
        h.falsy(content:find('trace-hidden', 1, true), '低于级别的日志不应落盘')
        h.falsy(content:find('info-hidden', 1, true))
        local _, count = content:gsub('\n', '\n')
        h.eq(count, 5, '落盘的应是所有达到级别的日志')
        os.remove(path)
    end)

    h.test('宿主模块: jass.console 输出与可注入的异步输入队列', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local console = require 'jass.console'
            TEST.default_enabled = console.enable
            console.enable = true
            TEST.enabled = console.enable
            local before = #sim.output()
            TEST.written = console.write('hello', 3)
            local last = sim.output()[#sim.output()]
            TEST.output = { last.text, last.level }
            TEST.output_added = #sim.output() - before

            local got = {}
            local called = 0
            TEST.read_empty = console.read(function(text) called = called + 1; got[#got + 1] = text end)
            TEST.no_callback_without_input = called == 0

            sim.console:push_input('first')
            console.push_input('second')
            TEST.read_one = console.read(function(text) called = called + 1; got[#got + 1] = text end)
            TEST.read_two = console.read(function(text) called = called + 1; got[#got + 1] = text end)
            TEST.read_three = console.read(function(text) called = called + 1; got[#got + 1] = text end)
            TEST.got = table.concat(got, '|')
            TEST.calls = called

            console.push_input(nil)
            local nil_called = false
            TEST.nil_delivered = console.read(function(text) nil_called = text == nil end) and nil_called
            TEST.bad_callback = console.read('not-a-function') == false

            console.push_input('boom')
            TEST.read_error = console.read(function() error('console callback error') end)
            TEST.errors = #sim.errors()
            TEST.done = true
        ]==], '=host_console')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.default_enabled, false, 'console.enable 默认 false')
        h.truthy(got.enabled)
        h.truthy(got.written)
        h.eq(got.output[1], 'hello 3')
        h.eq(got.output[2], 'console')
        h.eq(got.output_added, 1)
        h.falsy(got.read_empty)
        h.truthy(got.no_callback_without_input, '没有输入时不应以 nil 轮询回调')
        h.truthy(got.read_one)
        h.truthy(got.read_two)
        h.falsy(got.read_three)
        h.eq(got.got, 'first|second')
        h.eq(got.calls, 2)
        h.truthy(got.nil_delivered, '显式注入 nil 可作为一次读取结果投递')
        h.truthy(got.bad_callback)
        h.falsy(got.read_error, '回调抛错时 read 应返回 false')
        h.truthy(got.errors >= 1, '控制台回调异常应进入错误记录')
        h.truthy(got.done)
    end)

    h.test('宿主模块: jass.bignum 小端序列化、十六进制与 SHA-1', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local bn = require 'jass.bignum'
            local function forward_hex(s)
                local out = {}
                for i = 1, #s do out[#out + 1] = string.format('%02x', s:byte(i)) end
                return table.concat(out)
            end
            local abc = bn.sha1('abc')
            local empty = bn.sha1('')
            local long = bn.sha1(string.rep('message digest', 8))
            TEST.sha1_abc = forward_hex(abc)
            TEST.sha1_empty = forward_hex(empty)
            TEST.sha1_len = #abc
            TEST.sha1_long_prefix = forward_hex(long):sub(1, 16)
            TEST.sha1_long_len = #long
            TEST.raw_hex_reverse = bn.hex(abc):sub(1, 8)

            TEST.bin = bn.bin('0102')
            TEST.bin_out = string.byte(TEST.bin, 1) .. ',' .. string.byte(TEST.bin, 2)
            TEST.hex = bn.hex('\2\1')
            TEST.bin_odd = string.byte(bn.bin('f'), 1)
            TEST.bin_space = bn.bin(' 0a 0B ')
            TEST.empty_hex = bn.hex('')
            TEST.empty_bin = bn.bin('')

            local value = bn.new('\1\0\0')
            TEST.normalized_len = #value
            TEST.normalized_bytes = tostring(value)
            TEST.normalized_hex = bn.hex(tostring(value))
            local zero = bn.new('')
            TEST.zero_len = #zero
            TEST.zero_bytes = tostring(zero)
            TEST.zero_hex = bn.hex(tostring(zero))
            TEST.roundtrip = bn.hex(tostring(bn.new(bn.bin('010000'))))
            TEST.bad_hex = pcall(bn.bin, 'zz')
            TEST.done = true
        ]==], '=host_bignum_serialization')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.sha1_abc, 'a9993e364706816aba3e25717850c26c9cd0d89d')
        h.eq(got.sha1_empty, 'da39a3ee5e6b4b0d3255bfef95601890afd80709')
        h.eq(got.sha1_len, 20)
        h.eq(got.sha1_long_len, 20)
        h.eq(got.sha1_long_prefix, '4cad138d7451ef46')
        h.eq(got.raw_hex_reverse, '9DD8D09C')
        h.eq(got.bin_out, '2,1')
        h.eq(got.hex, '0102')
        h.eq(got.bin_odd, 15)
        h.eq(got.bin_space, '\11\n')
        h.eq(got.empty_hex, '')
        h.eq(got.empty_bin, '')
        h.eq(got.normalized_len, 1)
        h.eq(got.normalized_bytes, '\1')
        h.eq(got.normalized_hex, '01')
        h.eq(got.zero_len, 0)
        h.eq(got.zero_bytes, '')
        h.eq(got.zero_hex, '')
        h.eq(got.roundtrip, '010000')
        h.falsy(got.bad_hex, '非法十六进制输入应报错')
    end)

    h.test('宿主模块: jass.bignum 大整数模幂与边界条件', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local bn = require 'jass.bignum'
            local function big(hex) return bn.new(bn.bin(hex)) end
            local function check(base, exponent, modulus, expected)
                local a, e, m = big(base), big(exponent), big(modulus)
                local before = tostring(a)
                local r = a:powmod(e, m)
                assert(type(r) == 'table' and not rawequal(r, a) and tostring(a) == before,
                    'powmod 不应修改原值')
                TEST.last = bn.hex(tostring(r))
                local want = expected:gsub('^0+', '')
                if #want % 2 == 1 then want = '0' .. want end
                assert(TEST.last == want, TEST.last .. ' != ' .. want)
            end
            check('00000002', '00000003', '0000000D', '08')
            check('00000005', '00000075', '00000013', '01')
            check('00000000', '00000005', '0000000D', '00')
            check('00000005', '00000000', '0000000D', '01')
            check('936F675CC81E74EF5E8E25D940ED904759531985D5D9DC9F81818E811892F902B',
                '11E20B8F6B0D549B6F03675A1600A35A',
                'D23F0824128B2F330C5C7FD0A6A3A4506513270E269E0D37F2A74DE452E6B439',
                '148B9714C22AAEDCFD4181B738B820A27F2591B3BAC74DD7E5BE158CCE1A1922')
            local mod1 = big('000001'):powmod(big('000000'), big('000001'))
            TEST.mod_one = #mod1 == 0 and tostring(mod1) == ''
            TEST.zero_mod = pcall(function() return big('02'):powmod(big('03'), big('00')) end)
            TEST.bad_exp = pcall(function() return big('02'):powmod('3', big('0D')) end)
            TEST.bad_mod = pcall(function() return big('02'):powmod(big('03'), {}) end)
            local eq = bn.new(bn.bin('2A')) == bn.new('\42')
            TEST.eq = eq
            local a = bn.new('\1')
            TEST.neq = a ~= bn.new('\2')
            TEST.done = true
        ]==], '=host_bignum_powmod')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.last, '148B9714C22AAEDCFD4181B738B820A27F2591B3BAC74DD7E5BE158CCE1A1922')
        h.truthy(got.mod_one)
        h.falsy(got.zero_mod, '模 0 应报错')
        h.falsy(got.bad_exp, '非 jbignum_t 指数应报错')
        h.falsy(got.bad_mod, '非 jbignum_t 模数应报错')
        h.truthy(got.eq)
        h.truthy(got.neq)
        h.truthy(got.done)
    end)

    h.test('宿主模块: jass.hook 拦截模块、全局和 jass 代理调用', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local hook = require 'jass.hook'
            local common = require 'jass.common'
            local jass = require 'jass'
            local original = common.CreateTimer
            local original_global = CreateTimer
            local calls = {}
            function hook.CreateTimer(real)
                calls[#calls + 1] = 'first'
                TEST.real_is_function = type(real) == 'function'
                return real()
            end
            TEST.hook_value = hook.CreateTimer ~= original
            TEST.timer_module = common.CreateTimer() ~= nil
            TEST.timer_proxy = jass.CreateTimer() ~= nil
            TEST.timer_global = CreateTimer() ~= nil
            TEST.calls_after_three = table.concat(calls, ',')

            function hook.CreateTimer(real)
                calls[#calls + 1] = 'second'
                return real()
            end
            common.CreateTimer()
            TEST.latest_hook = calls[#calls]

            local orig_random = common.GetRandomInt
            function hook.GetRandomInt(low, high, real)
                if TEST.random_args == nil then
                    TEST.random_args = low .. ',' .. high .. ',' .. type(real)
                end
                return 777
            end
            TEST.random_hooked = common.GetRandomInt(10, 20) == 777
            TEST.random_global_hooked = GetRandomInt(3, 4) == 777
            assert(orig_random ~= nil)

            hook.CreateTimer = nil
            hook.GetRandomInt = false
            TEST.module_restored = common.CreateTimer == original
            TEST.global_restored = CreateTimer == original_global
            TEST.random_restored = common.GetRandomInt == orig_random
            TEST.after_restore_calls = #calls
            common.CreateTimer()
            TEST.no_hook_after_restore = #calls == TEST.after_restore_calls
            hook.NotARealFunction = function() end
            TEST.invalid_ignored = hook.NotARealFunction == nil
            TEST.code_fallback = type(hook.BJDebugMsg) == 'function'
            TEST.done = true
        ]==], '=host_hook')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.truthy(got.real_is_function, 'hook 最后一个参数应为原函数')
        h.truthy(got.hook_value)
        h.truthy(got.timer_module)
        h.truthy(got.timer_proxy)
        h.truthy(got.timer_global)
        h.eq(got.calls_after_three, 'first,first,first')
        h.eq(got.latest_hook, 'second', '重新赋值应更新已有钩子')
        h.truthy(got.random_hooked)
        h.eq(got.random_args, '10,20,function', '参数应原样转发，原函数在末尾')
        h.truthy(got.random_global_hooked)
        h.truthy(got.module_restored)
        h.truthy(got.global_restored)
        h.truthy(got.random_restored)
        h.truthy(got.no_hook_after_restore)
        h.truthy(got.invalid_ignored, '不存在的 native 名不应被注册为 hook')
        h.truthy(got.code_fallback)
        h.truthy(got.done)
    end)

    h.test('宿主模块: jass.runtime 配置属性、只读字段与 console 同步', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = {}
            local runtime = require 'jass.runtime'
            local console = require 'jass.console'
            TEST.version = runtime.version
            TEST.defaults = {
                runtime.handle_level, runtime.console, runtime.sleep,
                runtime.catch_crash, runtime.debugger, runtime.can_sleep,
            }
            TEST.handler_type = type(runtime.error_handle)
            runtime.console = true
            TEST.console_on = console.enable == true and runtime.console == true
            console.enable = false
            TEST.console_off_direct = runtime.console == false
            console.enable = true
            TEST.console_on_direct = runtime.console == true
            runtime.console = false
            TEST.console_off = console.enable == false and runtime.console == false

            runtime.handle_level = 0
            TEST.level_zero = runtime.handle_level
            runtime.handle_level = 3
            TEST.level_invalid_high = runtime.handle_level
            runtime.handle_level = -1
            TEST.level_invalid_low = runtime.handle_level
            runtime.handle_level = 'bad'
            TEST.level_invalid_type = runtime.handle_level
            runtime.handle_level = 2.0
            TEST.level_two = runtime.handle_level

            runtime.sleep = true
            TEST.sleep = runtime.sleep
            TEST.can_sleep_outside = runtime.can_sleep
            runtime.sleep = false
            runtime.catch_crash = false
            TEST.catch_crash = runtime.catch_crash
            runtime.debugger = 4279
            TEST.debugger = runtime.debugger
            runtime.version = 'changed'
            TEST.version_still = runtime.version
            runtime.can_sleep = true
            TEST.can_sleep_still = runtime.can_sleep
            TEST.perftrace = runtime.perftrace()

            runtime.error_handle = function(message) return 'handled:' .. message end
            TEST.handler_set = type(runtime.error_handle) == 'function'
            runtime.error_handle = 123
            TEST.handler_invalid_ignored = type(runtime.error_handle) == 'function'
            runtime.error_handle = nil
            TEST.handler_cleared = runtime.error_handle == nil
            TEST.done = true
        ]==], '=host_runtime_fields')
        h.truthy(ok, h.errors_text(rt))
        local got = rawget(_G, 'TEST')
        h.eq(got.version, 'Lua 5.3.5 / wc3sim')
        h.eq(got.defaults[1], 2)
        h.eq(got.defaults[2], false)
        h.eq(got.defaults[3], false)
        h.eq(got.defaults[4], true)
        h.eq(got.defaults[5], 0)
        h.eq(got.defaults[6], false)
        h.eq(got.handler_type, 'function')
        h.truthy(got.console_on, 'runtime.console=true 应同步 jass.console.enable')
        h.truthy(got.console_off_direct, '直接关闭 console.enable 后 runtime.console 应读回 false')
        h.truthy(got.console_on_direct)
        h.truthy(got.console_off)
        h.eq(got.level_zero, 0)
        h.eq(got.level_invalid_high, 0, '非法 handle_level 赋值应被忽略')
        h.eq(got.level_invalid_low, 0)
        h.eq(got.level_invalid_type, 0)
        h.eq(got.level_two, 2)
        h.truthy(got.sleep)
        h.falsy(got.can_sleep_outside, '非回调线程 can_sleep 应为 false')
        h.eq(got.catch_crash, false)
        h.eq(got.debugger, 4279)
        h.eq(got.version_still, 'Lua 5.3.5 / wc3sim', 'version 应只读')
        h.eq(got.can_sleep_still, false, 'can_sleep 应只读')
        h.match(got.perftrace, 'call count%[%d+%]')
        h.truthy(got.handler_set)
        h.truthy(got.handler_invalid_ignored)
        h.truthy(got.handler_cleared)
    end)

    h.test('宿主模块: jass.runtime.error_handle 接收错误，can_sleep 反映回调状态', function()
        local rt = h.runtime()
        local ok, err = rt:run_source([==[
            TEST = { handled = {} }
            local runtime = require 'jass.runtime'
            TEST.default_handler = runtime.error_handle
            function runtime.error_handle(message)
                TEST.handled[#TEST.handled + 1] = message
                return 'handled'
            end
            local timer = jass.CreateTimer()
            jass.TimerStart(timer, 0.1, true, function()
                runtime.sleep = false
                TEST.can_sleep_off = runtime.can_sleep == false
                runtime.sleep = true
                TEST.can_sleep_on = runtime.can_sleep == true
                error('runtime-handled-error')
            end)
            TEST.timer = timer
        ]==], '=host_runtime_handler')
        h.truthy(ok, h.errors_text(rt))
        rt:advance(0.25)
        local got = rawget(_G, 'TEST')
        h.eq(#rt:errors(), 1, '常规错误仍应去重为一条记录')
        h.eq(rt:errors()[1].count, 2, '回调应被调用两次')
        h.eq(#got.handled, 2, 'error_handle 每次捕获都应收到消息')
        h.match(got.handled[1], 'runtime%-handled%-error')
        h.truthy(got.can_sleep_off, 'sleep=false 时回调内 can_sleep 应为 false')
        h.truthy(got.can_sleep_on, 'sleep=true 且在回调线程内 can_sleep 应为 true')
        rt:run_source([[jass.DestroyTimer(TEST.timer)]])
        local default_ok = rt:run_source([[require('jass.runtime').error_handle = TEST.default_handler]])
        h.truthy(default_ok, h.errors_text(rt))
        local log_before = #rt.ctx.logs
        local error_ok = rt:run_source([[error('default-handled-error')]], '=host_default_error')
        h.falsy(error_ok)
        h.eq(#rt:errors(), 2)
        h.truthy(#rt.ctx.logs > log_before, '默认 error_handle 应把错误写入日志')
        h.match(rt.ctx.logs[#rt.ctx.logs].text, 'default%-handled%-error')
    end)
end

return define
