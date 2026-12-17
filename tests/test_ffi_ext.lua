-- tests/test_ffi_ext.lua — ffi 结构体数组与编码转换回归
local function define(h)
    h.test('FFI: 结构体数组 [0].field 可读写，fill 清空字段', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local ffi = require 'ffi'
            local arr = ffi.new('OVERLAPPED[1]')
            arr[0].hEvent = 12345
            arr[0].Internal = 7
            TEST.before = arr[0].hEvent
            TEST.internal = arr[0].Internal
            TEST.size = ffi.sizeof(arr)
            TEST.len = #arr
            ffi.fill(arr, ffi.sizeof(arr), 0)
            TEST.after = arr[0].hEvent
            TEST.after_internal = arr[0].Internal
            -- 标量数组仍走数值 buffer（filewatch 的 DWORD[1] 用法）
            local d = ffi.new('DWORD[1]', 0)
            d[0] = 42
            TEST.dword = d[0]
            TEST.dword2 = d[1]
            TEST.dword_type = type(d)
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.before, 12345)
        h.eq(t.internal, 7)
        h.eq(t.size, 32)
        h.eq(t.len, 1)
        h.eq(t.after, nil, 'fill 后结构体字段清空')
        h.eq(t.after_internal, nil)
        h.eq(t.dword, 42)
        h.eq(t.dword2, 0)
        h.eq(t.dword_type, 'table')
    end)

    h.test('FFI: UTF-8 ↔ UTF-16 编码转换缓冲仍正常', function()
        local rt = h.runtime()
        rt:run_source([[
            TEST = {}
            local ffi = require 'ffi'
            local text = '中文abc'
            local wide = ffi.new('wchar_t[?]', 16)
            local n = ffi.C.MultiByteToWideChar(65001, 0, text, #text, wide, 16)
            TEST.wlen = n
            local out = ffi.new('char[?]', 32)
            local m = ffi.C.WideCharToMultiByte(65001, 0, wide, n, out, 32, nil, nil)
            TEST.back = ffi.string(out, m)
            TEST.leak_safe = true
        ]])
        local t = rawget(_G, 'TEST')
        h.eq(t.wlen, 5, '中文 2 + abc 3 = 5 个 UTF-16 码元')
        h.eq(t.back, '中文abc')
    end)
end

return define
