# Class API

入口：`local Class = require("class")`。单文件版返回同一形状的 API。
安装方式与可运行示例见 [README](../README.md#可运行示例)。

### LuaLS 类型声明

所有 API、内部类型及函数说明统一维护在 [`class.d.lua`](../class.d.lua)，
使用 LuaLS 的 `---@meta`、`---@class`、`---@param`、`---@return`、
`---@generic` 和 `---@operator`。
实现文件只保留必要的 `---@type` 绑定，不再维护另一套声明。
声明文件只供编辑器分析，**不要 require，也不要加入游戏脚本或运行时打包列表**。

源码版直接将仓库放入 LuaLS 工作区即可。单文件版部署时，将根目录的
`class.d.lua` 与 `dist/class.lua` 一起复制到项目，或将声明文件所在目录加入
`Lua.workspace.library`。同一工作区只加载一份声明；源码和单文件版共用
`LuaClass` 命名空间，不再重复定义 `LuaClassBundle`。

`LuaClass.Type<T>` 表示接受 `T` 的运行时类型描述符；基础类型、
`optional`、`typeof`、`shared`、`field`、`factory`、`property` 及方法描述符
保留能够表达的泛型关系。`LuaClass.Class<T>` 的调用结果是 `T`：

```lua
---@class Counter: LuaClass.Instance
---@field value number

---@type LuaClass.Class<Counter>
local Counter = Class.define("Counter", {
    fields = { value = Class.field(0, { type = Class.types.number }) },
})

local counter = Counter() -- LuaLS 将实例识别为 Counter。
```

LuaLS 泛型不等同于 `Class.param` / `class:of` 的运行时泛型系统。
动态成员声明、任意长度的异构参数/返回值签名、开放类型引用及泛型具体化
不能完全自动推导；必要时为具体类补充 `---@class` / `---@type`。
声明不会取代运行时的名义类型、签名、约束和可实例化检查。

对于嵌套的属性和方法选项，LuaLS 不一定能从匿名表反推出泛型实参。
需要保留其精确类型时，先标注选项：

```lua
---@type LuaClass.PropertyOptions<number>
local propertyOptions = {
    type = Class.types.number,
    get = function(self) return self.value end,
}
local property = Class.property(propertyOptions) -- PropertyDescriptor<number>

---@type LuaClass.MethodOptions<fun(self: Counter): number>
local methodOptions = {
    body = function(self) return self.value end,
}
local method = Class.method(methodOptions) -- MethodDescriptor<fun(self: Counter): number>
```

## 0. 完整 API 速查

所有函数均通过 `Class` 表访问；类型通过 `Class.types` 访问。类定义完成后，类表本身可调用以创建实例。

| API                  | 签名                                                                 | 用途                                                        |
| -------------------- | -------------------------------------------------------------------- | ----------------------------------------------------------- |
| `Class.define`       | `define(name: string, definition?: table): Class`                    | 定义类；`definition` 省略时创建空类。                       |
| `Class.interface`    | `interface(name: string, definition?: table): Interface`             | 定义名义接口；接口不可实例化。                              |
| `Class.param`        | `param(name: string, constraints?: Type[]): Type`                    | 创建泛型参数；所有约束均须满足。                            |
| `Class.optional`     | `optional(type: Type): Type`                                         | 创建可接受 `nil` 的类型；`any` 和 `nil` 原样返回。          |
| `Class.typeof`       | `typeof(value: any): Type\|nil`                                      | 返回类实例的具体类或 Lua 内建值类型；未知宿主类型返回 nil。 |
| `Class.is`           | `is(value: any, expected: Type): boolean`                            | 检查内建类型、类继承或接口实现。                            |
| `Class.typearg`      | `typearg(instanceOrType, name: string): Type`                        | 查询实例/类型及其基类链上的泛型实参。                       |
| `Class.describe`     | `describe(classOrInterface): TypeDescription`                        | 返回类或接口的反射快照。                                    |
| `Class.super`        | `super(instance, declaringClass, name: string, ...): ...`            | 从声明类的直接基类调用方法或构造器。构造器名为 `"ctor"`。   |
| `Class.field`        | `field(defaultValue: any, options?: FieldOptions): FieldDescriptor`  | 声明字段。table 默认值须改用 `factory` 或 `shared`。        |
| `Class.factory`      | `factory(create: function, options?: FieldOptions): FieldDescriptor` | 声明由工厂创建的字段值。                                    |
| `Class.shared`       | `shared(value: any): SharedValue`                                    | 显式声明共享默认引用，不复制或释放该值。                    |
| `Class.method`       | `method(options: MethodOptions): MethodDescriptor`                   | 声明普通、签名或抽象方法。                                  |
| `Class.signature`    | `signature(params: Type[], returns?: Type[]): MethodDescriptor`      | 创建无实现的抽象方法签名，常用于接口。                      |
| `Class.overload`     | `overload(methods: MethodDescriptor[]): OverloadDescriptor`          | 将多个有签名的方法组成重载集。                              |
| `Class.property`     | `property(options: PropertyOptions): PropertyDescriptor`             | 声明实例或静态属性。                                        |
| `Class.event`        | `event(params?: Type[], options?: EventOptions): EventDescriptor`    | 声明同步事件；省略参数表示零参数事件。                      |
| `class:of(...)`      | `of(...typeArguments: Type[]): Class\|Interface\|Type`               | 以固定数量的类型实参具体化开放泛型。必须使用冒号调用。      |
| `instance:dispose()` | `dispose()`                                                          | 幂等地执行清理钩子并关闭实例事件；不返回值。                |

`Class.types` 是只读类型表，包含 `any`、`boolean`、`number`、`string`、`table`、`thread`、`userdata`、`cdata`、`["nil"]` 和 `["function"]`。`any` 接受所有值（包括 nil）；其他类型接受 nil 时使用 `Class.optional(T)`。`Class.typeof` 对不支持的宿主类型可返回 nil；`Class.is` 对错误类型描述符或开放泛型会抛错。

声明选项完整列表：

```text
-- Class.field / Class.factory
{ type = Type, readonly = boolean, visibility = "public" | "protected" | "private" }

-- Class.method
{
    params = Type[], returns = Type[], body = function,
    virtual = boolean, override = boolean, final = boolean,
    abstract = boolean, visibility = "public" | "protected" | "private",
}

-- Class.property（get/set 至少指定一个）
{
    type = Type, get = function | true, set = function | true,
    virtual = boolean, override = boolean, final = boolean,
    abstract = boolean, visibility = "public" | "protected" | "private",
}

-- Class.event
{ visibility = "public" | "protected" | "private" }
```

`Class.property` 中的 `get = true` / `set = true` 仅用于抽象接口/属性契约；实际属性必须提供函数访问器。`Class.method` 的 `body` 与 `abstract = true` 互斥。`Class.method` 若提供 `params`，则 `returns` 省略等同于空数组；不提供 `params` 时不能提供 `returns`。可见性字段只影响反射元数据，不实施访问控制。

类定义的顶层键为 `extends`、`implements`、`generics`、`fields`、`properties`、`methods`、`events`、`static`、`operators`、`ctor`、`dispose`、`abstract` 和 `sealed`。其中 `static` 只接受 `fields`、`properties`、`methods`、`events` 四个分组；接口使用 `extends` 声明一个或多个父接口，且不支持类专有声明。详细规则见下文对应章节。

## 1. 类与声明

`Class.define(name, definition)` 返回类，`MyClass(...)` 创建实例。

definition 支持：

| 键                    | 内容                                                      |
| --------------------- | --------------------------------------------------------- |
| `extends`             | 一个具体基类，泛型定义中也可使用含参数的泛型引用          |
| `implements`          | 接口数组                                                  |
| `generics`            | `Class.param` 参数数组                                    |
| `fields`              | 名称到 `Class.field` / `Class.factory` 的映射             |
| `properties`          | 名称到 `Class.property` 的映射                            |
| `methods`             | 名称到普通函数、`Class.method` 或 `Class.overload` 的映射 |
| `events`              | 名称到 `Class.event` 的映射                               |
| `static`              | 包含 fields/properties/methods/events 的表                |
| `ctor`                | 普通函数、方法描述符或重载描述符                          |
| `dispose`             | 实例清理函数，不放入 methods                              |
| `operators`           | Lua 元方法名称到函数的映射                                |
| `abstract` / `sealed` | 布尔值，默认 false                                        |

声明表在定义时快照，之后修改原表不改变类型。类型身份取决于对象，不是名字；两个同名定义不是同一类型。未知选项、重复成员、非法覆盖和跨实例/静态分组的同名冲突都会报错。类型表和描述符不支持普通赋值修改。

未声明实例字段允许动态添加；静态成员必须声明。实例不访问静态成员，类不访问实例成员。`ctor`、`dispose`、`of` 以及库控制的元方法名保留。

实例方法：`instance:method(...)`。静态方法：`MyClass.method(...)`，不自动传 self。实例方法的接收者遵循 Lua 冒号调用约定；不要将其他值作为 self。

## 2. 字段与属性

```lua
Class.field(defaultValue, {
    type = Class.types.number, -- 可省略，省略则不检查
    readonly = false,
    visibility = "public",
})
Class.factory(function(self) return {} end, { type = Class.types.table })
Class.field(Class.shared(externalTable))
```

- 标量、函数、userdata、cdata 默认值保持原值；table 默认值必须显式使用 factory 或 shared。
- factory 为每实例执行一次；静态 factory 为声明类/泛型具体类型执行一次，接收该类。
- 初始化按基类到派生类顺序，同一类字段按名字排序；所有实例事件先创建，再初始化字段，最后执行构造链。
- 类型化字段的默认值也必须合法。需要先放 nil 再在构造中赋值时，用 `Class.optional(T)`。
- readonly 字段在初始化和构造期间可写，此后每次写入都报错。静态 readonly 在类初始化后只读。
- 多个派生类共享基类声明的静态字段；通过派生类写入更新声明类的存储，不创建影子副本。
- factory 不应依赖尚未初始化的字段；它的错误直接传播，不产生替代默认值。

属性：

```lua
Class.property({
    type = Class.types.number,
    get = function(self) return self._value end,
    set = function(self, value) self._value = value end,
})
```

get/set 至少提供一个。省略 set 的属性始终只读，包括构造期间；省略 get 时不可读。显式 type 检查 getter 结果和 setter 输入。属性可以带 virtual/override/final/abstract/visibility。

静态属性的 self 为**声明属性的类**。访问器必须使用其他字段存储数据；在属性自身访问器中读写同一属性会形成 Lua 递归。

## 3. 构造、继承与 super

```lua
local Derived
Derived = Class.define("Derived", {
    extends = Base,
    ctor = function(self, value)
        Class.super(self, Derived, "ctor", value)
    end,
    methods = {
        run = Class.method({
            override = true,
            body = function(self)
                return Class.super(self, Derived, "run")
            end,
        }),
    },
})
```

必须先 `local Derived` 再赋值，否则初始化表达式中的函数可能捕获同名全局变量。super 显式接收**声明当前函数的类**，不会根据 self 的最终类型猜测起点。

- 未声明 ctor 时调用最近继承的 ctor。
- 自己声明 ctor 时，若基类链存在有效 ctor，必须通过 super 显式调用；遗漏和重复调用报错。
- `super(..., "ctor", ...)` 只能在该声明类的活动构造器中调用。
- 整条链没有 ctor 时，只允许零参数构造。
- 普通 ctor 的返回值不作为实例结果；签名 ctor 必须声明零返回值。
- 构造失败关闭已经创建的事件并传播原错误，不调用用户 dispose 钩子。外部资源的部分初始化回滚由构造器/调用者负责。
- 泛型方法闭包中的 super 可以传开放泛型定义，运行时沿实例继承链定位相应具体类。

## 4. 方法签名与修饰符

普通函数无额外参数/返回值检查，也不做逐调用包装；需要严格行为时：

```lua
Class.method({
    params = { Class.types.number },
    returns = { Class.types.string },
    virtual = true,
    body = function(self, value) return tostring(value) end,
})
```

params 不含实例 self。有 params 时，returns 默认 `{}`，表示必须真正返回零个值；`return nil` 是一个返回值，不等于零个。显式签名要求参数、返回值**数量与类型**都匹配；保留中间/末尾 nil 和多返回值。只填 returns 而不填 params 无效。

| 修饰符   | 行为                                   |
| -------- | -------------------------------------- |
| virtual  | 允许派生类覆盖，默认普通方法不可覆盖   |
| override | 必须有同签名、可覆盖的基类成员         |
| final    | 禁止后续派生类覆盖                     |
| abstract | 无实现体，具体类必须提供实现           |
| sealed   | 类不能被继承                           |
| readonly | 字段构造后不可写，或省略 setter 的属性 |

override 不改变参数/返回值类型；属性覆盖保留原有读写能力及类型。新增重载可以扩展继承重载集，同签名替换必须 override。非虚方法不允许通过重新声明同名同签名方法隐藏。

静态方法使用相同的重载和覆盖检查规则，但无隐式 self；调用基类静态方法直接写 `Base.method(...)`。构造器不支持 virtual/override/final/abstract。

可见性值为 public/protected/private。省略时 `_name` 推断为 protected、`__name` 推断为 private，其他为 public。**没有运行时访问限制**，不自动重命名。

## 5. 接口与抽象类

```lua
local T = Class.types
local I = Class.interface("I", {
    methods = { read = Class.signature({}, { T.number }) },
    properties = {
        name = Class.property({ type = T.string, abstract = true, get = true }),
    },
    events = { changed = Class.event({ T.number }) },
})
```

接口用 `extends = { Parent1, Parent2 }` 继承其他接口。不可实例化，不含字段、静态成员、构造器、清理钩子或运算符。方法必须提供抽象签名；抽象属性使用 `get = true` / `set = true` 表示读写要求。

接口是**名义契约**：类必须显式 implements；仅有同名方法不算实现。方法签名要求精确一致，不能用无签名函数满足类型化接口。属性需实现规定的访问器和类型，事件需匹配参数签名。

多个接口的不同方法重载合并；相同参数但不同返回值、不同属性类型、不同事件签名或成员种类冲突均报错。

`abstract = true` 的类可保留接口缺口或抽象成员，但不能实例化。具体派生类定义/泛型具体化时检查继承的全部契约。接口属性由属性实现，不以普通字段替代。

## 6. 类型与泛型

`Class.types` 包含只读内建类型：

`any`、`number`、`string`、`boolean`、`table`、`thread`、`userdata`、`cdata`，以及 `T["nil"]`、`T["function"]`。

- number 同时接受 Lua 整数与浮点数；没有自动字符串/数值转换。
- any 接受 nil；其他类型需要显式 `Class.optional(T)` 才接受 nil。
- 类实例也属于基础 table 类型，但类匹配比 table/any 更具体。
- cdata 仅匹配宿主 `type(value) == "cdata"`；标准 Lua 不产生该类型。不检查 ctypes、指针类型或内存有效性。
- `Class.typeof(value)` 返回实例具体类或基础类型描述符。
- `Class.is(value, type)` 检查基础类型、类继承或接口实现。无效类型描述符、开放泛型作为检查目标均报错，而非返回 false。

```lua
local T = Class.types
local P = Class.param("T")
local Box = Class.define("Box", {
    generics = { P },
    fields = { value = Class.field(nil, { type = Class.optional(P) }) },
})
local NumberBox = Box:of(T.number)
local box = NumberBox()
box.value = 10
assert(Box:of(T.number) == NumberBox)
```

`Class.param(name, { BaseClass, Interface1, Interface2 })` 表示所有约束同时满足；约束为具体类或接口，默认无限制。参数描述符必须列入 generics，名字不能重复。

具体化按定义与参数身份缓存；缓存随开放泛型定义存活，不自动淘汰。具体化失败不会留下成功缓存。开放泛型不能实例化或访问静态成员；`:of(...)` 参数数量固定，不做类型推断。

类型替换涵盖字段、属性、方法、事件、构造器、静态成员、基类与接口引用。例如在另一泛型中使用 `extends = Box:of(P)` 或 `Class.optional(Box:of(P))`。接口也可声明 generics。支持 `Box:of(Box:of(T.number))`。

每个具体泛型类型的自有静态存储独立；继承的静态存储仍属于具体基类。泛型不变：即使 Dog 派生自 Animal，`Box:of(Dog)` 也不属于 `Box:of(Animal)`。

`Class.typearg(instanceOrType, "T")` 查询具体类型参数，从最近派生层向基类查找同名参数；不存在时报错。

## 7. 同名方法重载

```lua
local T = Class.types
local format = Class.overload({
    Class.method({
        params = { T.number }, returns = { T.string },
        body = function(self, value) return tostring(value) end,
    }),
    Class.method({
        params = { T.string }, returns = { T.string },
        body = function(self, value) return value end,
    }),
})
```

将描述符放入 `methods.format`；也支持 static.methods 和 ctor。每个候选必须有显式签名。

1. 按**真实实参数量**与类型收集匹配候选，区分无参数与传入 nil。
2. 若 A 在每个参数位置都不比 B 宽泛，且至少一个位置严格更具体，则 A 优于 B。
3. 要求唯一不被其他候选支配的候选；否则报无匹配或歧义错误。

类派生与接口继承影响具体程度；类比所实现接口具体，不相关接口之间没有优先级。`(Base, Derived)` 与 `(Derived, Base)` 对两个 Derived 实参存在歧义。不会按声明顺序或类型距离求和“猜一个”。

返回值类型不参与分派；重复参数签名在定义/具体化时拒绝，包括替换泛型参数后出现的重复。

不支持签名默认参数、变参签名、命名参数、泛型方法、隐式数值转换；普通无签名 Lua 方法仍可使用原生 `...`。

## 8. 事件与 dispose

```lua
-- 在 events 中声明：changed = Class.event({ Class.types.number })
local cancel = instance.changed:subscribe(function(value) print(value) end)
instance.changed:emit(10)
cancel()
instance:dispose()
```

- 订阅顺序即同步调用顺序，同一回调可重复订阅。
- cancel 是幂等普通函数；不传 self。
- emit 首先校验事件签名，然后复制回调快照。本轮新增或取消只影响下一轮；嵌套 emit 获取新快照。
- 监听器异常原样传播并立即停止本轮，不吞错、不继续调用剩余回调。
- 外部代码可以 emit；可见性约定并非发布权限隔离。
- 实例事件独立，静态事件属于声明类。

`instance:dispose()` 先标记为已释放，再按派生到基类调用定义中的 dispose 钩子，最后关闭全部实例事件。钩子抛错仍继续其他清理并关闭事件：只有一个错误时保留原错误对象；多个错误时合并诊断字符串。重入/重复调用不再执行钩子。构造期间禁止 dispose。

dispose 后，订阅或新 emit 报错；已开始的快照继续按既定语义执行。cancel 仍安全。普通字段/方法不统一封锁，由资源封装自行检查有效性。实例 dispose 不影响静态事件；静态订阅需显式 cancel。

没有自动析构；GC 不等于 dispose。不隐式释放魔兽 handle 或 FFI 值。

## 9. 元方法与反射

operators 接受：

```text
__add __sub __mul __div __idiv __mod __pow __unm
__band __bor __bxor __bnot __shl __shr
__concat __eq __lt __le __len __tostring __call __pairs
```

每项是原生 Lua 函数，参数顺序与 Lua 一致，不自动转换为有 self 的普通方法。派生类继承元方法，可在 operators 显式替换。

`__index` / `__newindex` / `__metatable` 保留；不支持 `__gc` / `__close`。混合操作数、右操作数触发和相等比较遵循宿主 Lua 规则。部分 Lua 5.4 构建未开启 `<=` 回退到 `__lt`，需要大小比较时显式提供 `__le`。库不会模拟另一版本的比较规则。

`Class.describe(MyClassOrInterface)` 返回快照，包含：

- name、kind、base、interfaces、abstract、sealed。
- open、generic、parameters、arguments。
- members：名称、种类、声明 owner、static、type、visibility、修饰符。
- 方法的 overloads：参数/返回值类型、各候选声明来源与修饰符。
- 属性的 readable/writable/readonly；事件的 params；operators 名称列表。

具体类枚举有效继承成员；开放泛型枚举本身声明的成员及未绑定参数，继承解析在具体化后完成。快照中的数组/表可修改而不影响原类型；类型描述符仍保留身份。

默认实例表不保存托管字段键，因此默认 pairs/rawget 无法枚举/读取这些字段。需要遍历时实现 `__pairs`；不提供序列化内部状态的后门。

可运行示例：[元方法与反射](../examples/operators.lua)、[LuaLS 类型标注](../examples/luals.lua)。

## 10. 性能与错误边界

定义/具体化阶段预处理成员表与契约；无签名普通方法直接使用原函数。属性/托管字段访问有元表与内部存储开销，签名方法有类型检查开销，重载按候选关系选择，事件按快照复制回调。

没有宣称零开销或特定性能阈值。地图高频循环应在目标运行时测量，避免重复定义类或无界生成泛型类型。

运行时依赖标准基础函数及 table/string，不依赖 debug/io/os/package/load 或 FFI。开发源码使用 require，打包产物内置局部加载器。错误以 Lua error/assert 抛出；宿主负责日志/UI 呈现。

这是协作式类库而非沙箱：rawset、调试能力、替换内部模块或修改基础函数都不受防护。私有约定、readonly 和反射只保证正常 API 使用路径。
