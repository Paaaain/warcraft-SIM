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

    h.test('LNI: [root] 作为根对象，重复 [[.arg]] 追加为数组，其他 [*] 保持嵌套', function()
        local rt = h.runtime()
        local lni = native(rt)
        local root = lni([==[
[root]
GameMode = 'a'
[[.arg]]
type = 'string'
[[.arg]]
type = 'integer'

[orther]
Version = '1.0.0'
]==], 'config[root].ini')
        h.eq(root.GameMode, 'a')
        h.eq(root.root, nil, '[root] 不应在结果里留下同名嵌套表')
        h.eq(type(root.arg), 'table')
        h.eq(#root.arg, 2)
        h.eq(root.arg[1].type, 'string')
        h.eq(root.arg[2].type, 'integer')
        h.eq(type(root.orther), 'table')
        h.eq(root.orther.Version, '1.0.0')

        local colors = lni([==[
[color]
black = "#000000"
blue = "#0000FF"
]==], 'config[color].ini')
        h.eq(colors.color.black, '#000000')
        h.eq(colors.color.blue, '#0000FF')
        h.eq(colors.black, nil, '普通 [color] 节仍保持嵌套')
    end)

    h.test('LNI: 重复 [[...]] 数组、重复 [root] 与嵌套 [.root] 的兼容语义', function()
        local rt = h.runtime()
        local lni = native(rt)

        local arr = lni([==[
[[A]]
a = 1
[[A]]
b = 2
[B]
c = 3
]==], 'repeat-array.ini')
        h.eq(#arr.A, 2, '重复 [[A]] 头应追加数组元素')
        h.eq(arr.A[1].a, 1)
        h.eq(arr.A[2].b, 2)
        h.eq(arr.B.c, 3)

        local interleaved = lni([==[
[[A]]
a = 1
[B]
c = 3
[[A]]
b = 2
]==], 'interleaved-array.ini')
        h.eq(#interleaved.A, 2, '重复 [[A]] 被其他节隔开后仍应追加')
        h.eq(interleaved.A[1].a, 1)
        h.eq(interleaved.A[2].b, 2)
        h.eq(interleaved.B.c, 3)

        local nested = lni([==[
[root]
x = 1
[A]
y = 2
[root]
z = 3
[.child]
w = 4
]==], 'repeat-root.ini')
        h.eq(nested.x, 1, '重复 [root] 的字段应合并到根表')
        h.eq(nested.z, 3)
        h.eq(type(nested.A), 'table')
        h.eq(nested.A.y, 2)
        h.eq(type(nested.child), 'table')
        h.eq(nested.child.w, 4)
        h.eq(nested.root, nil)

        local childroot = lni([==[
[O]
v = 1
[.root]
q = 2
]==], 'nested-root.ini')
        h.eq(childroot.O.v, 1)
        h.eq(type(childroot.O.root), 'table', '[.root] 是普通嵌套节，不应被扁平化')
        h.eq(childroot.O.root.q, 2)
        h.eq(childroot.root, nil)

        local env = { { keep = 1 } }
        local merged = lni('[root]\nGameMode = "a"\n[orther]\nVersion = "1"\n', 'root-env.ini', env)
        h.truthy(merged == env[1], '[root] 的合并应复用 env[1]')
        h.eq(merged.keep, 1)
        h.eq(merged.GameMode, 'a')
        h.eq(merged.orther.Version, '1')
        h.eq(merged.root, nil)
    end)
end

return define
