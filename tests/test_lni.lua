-- tests/test_lni.lua — 原生 LNI（actboy168/lni）解析器回归
local function define(h)
    local function native(rt)
        local lni = package.loaded['jass.lni']
        h.truthy(lni, 'jass.lni 模块应已装载')
        h.eq(type(lni), 'function')
        h.eq(rt.ctx.lni_backend, 'native', '应使用 bin/lni.dll 原生解析器')
        h.match(tostring(rt.ctx.lni_path):gsub('\\', '/'), 'bin/lni%.dll$')
        return lni
    end

    h.test('LNI: 原生解析器已加载，支持类型/数组/嵌套/长字符串', function()
        local rt = h.runtime()
        local lni = native(rt)
        local r = lni([==[
[A]
a = 'Hello'
b = 1.5
c = {'1', '2', '3'}
'd' = { x = 2, y = 4, 5 = 5 }
e = true
f = nil
10 = [[hello]]
]==], 'types.ini')
        h.eq(r.A.a, 'Hello')
        h.near(r.A.b, 1.5)
        h.eq(r.A.c[1], '1')
        h.eq(r.A.c[2], '2')
        h.eq(r.A.c[3], '3')
        h.eq(r.A.d.x, 2)
        h.eq(r.A.d.y, 4)
        h.eq(r.A.d[5], 5)
        h.truthy(r.A.e)
        h.eq(r.A.f, nil)
        h.match(r.A[10], 'hello')
    end)

    h.test('LNI: <default> / 继承 / 嵌套 section 与真实 LNI 语义一致', function()
        local rt = h.runtime()
        local lni = native(rt)
        local d = lni([==[
<default>
a = 1
b = 2
[A]
b = 11
[B]
a = 10
]==], 'default.ini')
        h.eq(d.A.a, 1)
        h.eq(d.A.b, 11)
        h.eq(d.B.a, 10)
        h.eq(d.B.b, 2)

        local inh = lni([==[
[A]
a = 1
b = 2
[B:A]
c = 3
]==], 'inherit.ini')
        h.eq(inh.B.a, 1)
        h.eq(inh.B.b, 2)
        h.eq(inh.B.c, 3)

        local nested = lni([==[
[A]
a = 1
[.B]
c = 2
[..C]
d = 3
]==], 'nested.ini')
        h.eq(nested.A.B.c, 2)
        h.eq(nested.A.B.C.d, 3)
    end)

    h.test('LNI: env 继承参数、[[A]] 数组与带文件名/行号的解析错误', function()
        local rt = h.runtime()
        local lni = native(rt)

        local env = { { first = 1 } }
        local merged = lni('[second]\nx = 2\n', 'merge.ini', env)
        h.truthy(merged == env[1], '第三参数 env[1] 应作为 root 复用')
        h.eq(merged.first, 1, '合并时保留 env 已有字段')
        h.eq(merged.second.x, 2)

        local split = lni([==[
[[A]]
a = 1
````````
b = 2
[B]
c = 3
]==], 'split.ini')
        h.eq(split.A[1].a, 1)
        h.eq(split.A[2].b, 2)
        h.eq(split.B.c, 3)

        local ok, err = pcall(lni, '[A]\nx = ', 'bad.ini')
        h.falsy(ok, '非法 LNI 应抛错')
        h.match(tostring(err), 'bad%.ini', '错误信息包含文件名')
        h.match(tostring(err), '2', '错误信息包含行号')
    end)

    h.test('LNI: 可解析 Lua-Frame / w3x2lni 风格的 [[.args]] 配置', function()
        local rt = h.runtime()
        local lni = native(rt)
        local root = lni([==[
[root]
[[.args]]
type = string
[[.args]]
type = unit
]==], 'config[root].ini')
        h.eq(type(root.root), 'table')
        h.eq(type(root.root.args), 'table')
        h.eq(root.root.args[1].type, 'unit')

        local colors = lni([==[
[color]
black = "#000000"
blue = "#0000FF"
]==], 'config[color].ini')
        h.eq(colors.color.black, '#000000')
        h.eq(colors.color.blue, '#0000FF')
    end)
end

return define
