---@meta

--- Class 的 LuaLS 声明；仅供编辑器加载，不得 require 或打包执行。
--- T 表示描述符接受的 Lua 值类型，不是运行时泛型参数的名称。
--- 类型标识由类库管理，不能通过名称冒充其他类型。
---@class Class.Type<T>

--- 类实例支持动态字段；dispose 会按继承链清理资源和实例事件。
---@class Class.Instance
---@field dispose  fun(self: Class.Instance) 幂等地释放实例资源。
---@field [string] any

--- 类对象；开放泛型和抽象类不能直接实例化。
---@class Class.Base<T>: Class.Type<T>
---@field of       fun(self: Class.Base<T>, ...: Class.Type): Class.Base<T>|Class.Type<T> 具体化开放泛型；含未绑定参数时返回不可调用的类型引用。
---@field [string] any
---@operator call(...):T

--- 接口是名义契约，不能实例化。
---@class Class.Interface<T>: Class.Type<T>
---@field of fun(self: Class.Interface<T>, ...: Class.Type): Class.Interface<T>|Class.Type<T> 具体化开放泛型接口。

---@alias Class.Visibility        "public"|"protected"|"private"
---@alias Class.MethodDeclaration function|Class.MethodDescriptor|Class.OverloadDescriptor

--- 只读基础类型表；nil 和 function 使用方括号访问。
---@class Class.BuiltinTypes
---@field any          Class.Type<any>      # 接受任何值，包括 nil。
---@field boolean      Class.Type<boolean>  # 布尔值，true 或 false。
---@field number       Class.Type<number>   # 数值类型，包含 Lua 整数和浮点数。
---@field string       Class.Type<string>   # 字符串类型。
---@field table        Class.Type<table>    # 表类型。
---@field thread       Class.Type<thread>   # 线程类型。
---@field userdata     Class.Type<userdata> # 用户数据类型。
---@field cdata        Class.Type<any>      # 仅当宿主 type(value) 返回 cdata 时匹配；标准 LuaLS 没有对应的内建类型。
---@field ["nil"]      Class.Type<nil>      # nil 类型。
---@field ["function"] Class.Type<function> # 函数类型。

--- 字段的声明选项。
---@class Class.FieldOptions<T>
---@field type?       Class.Type<T>    # 不设置时不检查字段值的类型。
---@field readonly?   boolean          # 仅允许在初始化和构造期间赋值。
---@field visibility? Class.Visibility # 仅作为约定和反射元数据，不进行访问控制。

--- 方法描述选项；params 不包含实例 self。
---@class Class.MethodOptions<F>
---@field params?     Class.Type[] 显式参数类型；设置后 returns 默认表示零返回值。
---@field returns?    Class.Type[] 必须与实际返回值数量和类型一致。
---@field body?       F            普通或静态方法实现；abstract 方法不得提供实现。
---@field virtual?    boolean
---@field override?   boolean
---@field final?      boolean
---@field abstract?   boolean
---@field visibility? Class.Visibility

--- 属性声明选项；抽象属性用 true 声明需要的访问器。
---@class Class.PropertyOptions<T>
---@field type?       Class.Type<T>
---@field get?        (fun(self: Class.Instance|Class.Base): T)|true        # 属性读取函数，或抽象属性的 true。
---@field set?        (fun(self: Class.Instance|Class.Base, value: T))|true # 属性写入函数，或抽象属性的 true。
---@field virtual?    boolean
---@field override?   boolean
---@field final?      boolean
---@field abstract?   boolean
---@field visibility? Class.Visibility

---@class Class.EventOptions
---@field visibility? Class.Visibility

--- 下列描述符均为不暴露内部字段的声明值。
---@class Class.FieldDescriptor<T>

---@class Class.SharedValue<T>

---@class Class.MethodDescriptor<F>

---@class Class.OverloadDescriptor

---@class Class.PropertyDescriptor<T>

---@class Class.EventDescriptor

--- 实例事件或静态事件的只读端点。
---@class Class.EventEndpoint
---@field subscribe fun(self: Class.EventEndpoint, callback: function): fun() # 按顺序订阅，返回可重复调用的取消函数。
---@field emit      fun(self: Class.EventEndpoint, ...: any)                  # 同步按快照派发；监听器异常会中止并传播。

--- 类和静态成员支持的声明分组。
---@class Class.MemberGroups
---@field fields?     table<string, Class.FieldDescriptor>                            # 字段声明分组
---@field properties? table<string, Class.PropertyDescriptor>                         # 属性声明分组
---@field methods?    table<string, Class.MethodDescriptor|Class.OverloadDescriptor>  # 方法声明分组
---@field events?     table<string, Class.EventDescriptor>                            # 事件声明分组

--- 类定义；extends 为单一基类，implements 为接口数组。
---@class Class.Definition: Class.MemberGroups
---@field extends?    Class.Type                # 继承的基类
---@field implements? Class.Type[]              # 实现的接口列表
---@field generics?   Class.Type[]              # 泛型参数列表
---@field static?     Class.MemberGroups        # 静态成员分组
---@field operators?  table<string, function>   # Lua 元方法名称与实现。
---@field ctor?       Class.MethodDeclaration   # 构造函数声明
---@field dispose?    fun(self: Class.Instance) # 按派生类到基类的顺序调用。
---@field abstract?   boolean                   # 是否为抽象类
---@field sealed?     boolean                   # 是否为密封类

--- 接口声明不允许字段、静态成员、构造器、dispose 或运算符。
---@class Class.InterfaceDefinition
---@field extends?    Class.Type[]
---@field generics?   Class.Type[]
---@field properties? table<string, Class.PropertyDescriptor>
---@field methods?    table<string, Class.MethodDescriptor|Class.OverloadDescriptor>
---@field events?     table<string, Class.EventDescriptor>

--- 方法重载的反射快照。
---@class Class.OverloadDescription
---@field owner      Class.Type       # 方法所属的类
---@field params?    Class.Type[]     # 方法参数类型列表
---@field returns?   Class.Type[]     # 方法返回值类型列表
---@field virtual?   boolean          # 是否为虚方法
---@field override?  boolean          # 是否为重写方法
---@field final?     boolean          # 是否为最终方法
---@field abstract?  boolean          # 是否为抽象方法
---@field visibility Class.Visibility # 成员的可见性

--- 成员反射快照；不同成员种类只提供其适用的附加字段。
---@class Class.MemberDescription
---@field name       string                              # 成员名称
---@field kind       "field"|"property"|"method"|"event" # 成员的种类
---@field owner      Class.Type                          # 成员的所属
---@field static     boolean                             # 是否为静态
---@field type?      Class.Type                          # 成员类型
---@field visibility Class.Visibility                    # 成员的可见性
---@field readonly   boolean                             # 是否为只读
---@field virtual?   boolean                             # 是否为虚方法
---@field override?  boolean                             # 是否为重写方法
---@field final?     boolean                             # 是否为最终方法
---@field abstract?  boolean                             # 是否为抽象方法
---@field readable?  boolean                             # 仅属性提供，是否可读
---@field writable?  boolean                             # 仅属性提供，是否可写
---@field overloads? Class.OverloadDescription[]         # 仅方法提供，方法重载列表
---@field params?    Class.Type[]                        # 仅事件提供，事件参数类型列表

--- 类或接口的反射快照；修改快照不会修改原类型。
---@class Class.TypeDescription
---@field name string
---@field kind "class"|"interface"
---@field base? Class.Type
---@field interfaces Class.Type[]
---@field abstract boolean
---@field sealed boolean
---@field generic? Class.Type
---@field open boolean
---@field parameters Class.Type[]
---@field arguments Class.Type[]
---@field members Class.MemberDescription[]
---@field operators string[]

--- 打包后的实参数量与数值索引；保留中间和末尾的 nil。
---@class Class.Internal.Packed<T>
---@field n integer
---@field [integer] T

--- 内部类型记录；不同类型种类只使用部分字段。
---@class Class.Internal.TypeInfo
---@field kind string
---@field name string
---@field value? Class.Type
---@field constraints? Class.Type[]
---@field base any 具体基类、开放类型引用或 nil。
---@field interfaces? Class.Type[]
---@field template? boolean
---@field generic? Class.Type
---@field args? Class.Type[]
---@field specialize? function
---@field [string] any

--- 内部成员描述记录，不属于公开反射结果。
---@class Class.Internal.MemberInfo
---@field kind string
---@field name? string
---@field owner? Class.Type
---@field type? Class.Type
---@field params? Class.Type[]
---@field returns? Class.Type[]
---@field body? function
---@field abstract? boolean
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field visibility? Class.Visibility
---@field [string] any

--- 使用弱键表保存的实例内部状态。
---@class Class.Internal.InstanceState
---@field class Class.Base
---@field values table<any, any>
---@field closers table<string, fun()>
---@field constructing boolean
---@field disposed? boolean
---@field called? table<Class.Base, boolean>
---@field activeCtor? Class.Base

--- 类库公开入口；静态注解不会取代运行时的类型与契约检查。
---@class Class.API
---@field types     Class.BuiltinTypes
local Class = {}

--- 创建泛型类型参数；所有基类或接口约束必须同时满足。
---@param name string 参数名称，同一泛型定义内不得重复。
---@param constraints? Class.Type[] 具体基类和接口约束。
---@return Class.Type parameter 泛型参数标识。
function Class.param(name, constraints) end

--- 检查值是否匹配基础类型、类或名义接口；开放类型不能作为检查目标。
---@param value any 待检查的值。
---@param expected Class.Type 已具体化的目标类型。
---@return boolean matches
function Class.is(value, expected) end

--- 从声明当前方法的类的直接基类开始调用方法或构造器。
--- 基类构造器必须在当前类的活动构造器中显式调用一次。
---@param instance Class.Instance 当前实例。
---@param declaring Class.Base 声明当前方法的类，可为开放泛型定义。
---@param name string 基类方法名；构造器使用 "ctor"。
---@param ... any 转发给基类方法或构造器的参数。
---@return any ... 基类方法的返回值；构造器不返回值。
function Class.super(instance, declaring, name, ...) end

--- 定义类；声明表会被快照，类对象通过调用语法创建实例。
---@generic T: Class.Instance
---@param name  `T`              类名，仅用于显示和诊断，不决定类型身份。
---@param spec? Class.Definition 类声明，省略时创建空类。
---@return Class.Base<T> class
function Class.define(name, spec) end

--- 定义不可实例化的名义接口，支持继承多个接口。
---@param name string 接口名，仅用于显示和诊断。
---@param spec? Class.InterfaceDefinition 接口声明。
---@return Class.Interface interface
function Class.interface(name, spec) end

--- 从具体类或实例向基类查找最近的同名泛型参数；找不到时抛错。
---@param value Class.Instance|Class.Base|Class.Interface 实例或具体类型。
---@param name string 泛型参数名。
---@return Class.Type argument 对应的实际类型。
function Class.typearg(value, name) end

--- 返回类或接口的反射快照，不暴露可修改的内部注册表。
---@param token Class.Base|Class.Interface 需要描述的类型。
---@return Class.TypeDescription description 成员、继承和泛型信息的快照。
function Class.describe(token) end

--- 创建字段描述；table 默认值须用 shared 包装或改用 factory。
---@generic T
---@param value Class.SharedValue<T>|T 默认值，或 Class.shared 返回的显式共享值。
---@param options? Class.FieldOptions<T>
---@return Class.FieldDescriptor<T> descriptor
function Class.field(value, options) end

--- 创建由工厂初始化的字段；函数接收实例或声明静态字段的类。
---@generic T
---@param fn fun(owner: Class.Instance|Class.Base): T
---@param options? Class.FieldOptions<T>
---@return Class.FieldDescriptor<T> descriptor
function Class.factory(fn, options) end

--- 显式声明共享默认引用；不会复制或释放该值。
---@generic T
---@param value T
---@return Class.SharedValue<T> shared
function Class.shared(value) end

--- 创建方法描述；有 params 时逐次检查参数和返回值数量与类型。
---@generic F: function
---@param options Class.MethodOptions<F>
---@return Class.MethodDescriptor<F> descriptor
function Class.method(options) end

--- 创建抽象方法签名，适用于接口或抽象类。
---@param params Class.Type[]
---@param returns? Class.Type[] 省略时表示零返回值。
---@return Class.MethodDescriptor<function> signature
function Class.signature(params, returns) end

--- 合并具备显式参数签名的方法；重复签名会报错。
---@param items Class.MethodDescriptor[] 非空重载候选数组。
---@return Class.OverloadDescriptor overload
function Class.overload(items) end

--- 创建属性描述；至少声明 getter 或 setter。
---@generic T
---@param options Class.PropertyOptions<T>
---@return Class.PropertyDescriptor<T> descriptor
function Class.property(options) end

--- 创建同步事件描述。
---@param params? Class.Type[] 事件实参类型，省略表示无参数。
---@param options? Class.EventOptions
---@return Class.EventDescriptor descriptor
function Class.event(params, options) end

--- 返回可接受 nil 的类型；相同参数复用同一标识。
---@generic T
---@param value Class.Type<T>
---@return Class.Type<T|nil> type
function Class.optional(value) end

--- 返回实例的具体类或原生值的基础类型。
---@generic T
---@param value T
---@return Class.Type<T>|nil type 未知宿主类型没有对应描述符。
function Class.typeof(value) end

do
    ---@class Class.Internal.Types
    local M = {}

    ---@type table<string, Class.Type>
    M.builtins = {}

    --- 按标识对象查找类型记录；普通值不会被当成类型。
    ---@param value any
    ---@return any info 已登记的 Class.Internal.TypeInfo；未知标识返回 nil。
    function M.info(value) end

    --- 将类或接口对象登记为名义类型。
    ---@generic T: table
    ---@param value T
    ---@param info Class.Internal.TypeInfo
    ---@return T token
    function M.register(value, info) end

    --- 创建不可通过普通赋值修改的类型标识。
    ---@param info Class.Internal.TypeInfo
    ---@return Class.Type token
    function M.token(info) end

    --- 验证值是本库登记的类型标识，失败时抛错。
    ---@param value any
    ---@return Class.Type type
    function M.requireType(value) end

    --- 返回类型显示名；未知值使用 Lua 的 tostring。
    ---@param value any
    ---@return string name
    function M.name(value) end

    M.optional = Class.optional

    --- 创建泛型参数；约束必须是具体类或接口。
    ---@param name string
    ---@param constraints? Class.Type[]
    ---@return Class.Type parameter
    function M.param(name, constraints) end

    --- 以实例身份关联内部状态，弱键不阻止实例被回收。
    ---@param instance Class.Instance
    ---@param state Class.Internal.InstanceState
    function M.bind(instance, state) end

    --- 查找实例内部状态；非本库实例返回 nil。
    ---@param instance any
    ---@return any state 已登记的 Class.Internal.InstanceState；未知实例返回 nil。
    function M.state(instance) end

    M.typeof = Class.typeof

    --- 判断类型是否包含尚未绑定的泛型参数。
    ---@param value Class.Type
    ---@return boolean open
    function M.open(value) end

    --- 判断名义类型包含关系；seen 防止继承和接口图重复遍历。
    ---@param actual any 类型标识；未知宿主类型可能为 nil。
    ---@param expected Class.Type
    ---@param seen? table<Class.Type, boolean>
    ---@return boolean matches
    function M.subtype(actual, expected, seen) end

    --- 判断值是否匹配已具体化的目标类型。
    ---@param value any
    ---@param expected Class.Type
    ---@return boolean matches
    function M.matches(value, expected) end

    --- 校验值并原样返回；未指定类型时不检查。
    ---@generic T
    ---@param value T
    ---@param expected Class.Type|nil
    ---@param context string 错误消息上下文。
    ---@return T value
    function M.check(value, expected, context) end

    --- 将泛型参数和嵌套类型引用替换为对应绑定。
    ---@param value any
    ---@param bindings table<Class.Type, Class.Type>
    ---@return any substituted
    function M.substitute(value, bindings) end

    --- 按长度及类型对象身份比较两个签名数组。
    ---@param a Class.Type[]|nil
    ---@param b Class.Type[]|nil
    ---@return boolean equal
    function M.sameList(a, b) end
end

do
    ---@class Class.Internal.Descriptors
    local M = {}

    --- 校验声明选项，拒绝未知键。
    ---@param value table
    ---@param allowed table<string, boolean>
    ---@param context string
    function M.keys(value, allowed, context) end

    --- 复制密集数组，并可对各项应用转换。
    ---@overload fun(value: any, context: string, transform?: function): any[]
    ---@generic T, U
    ---@param value T[] 非数组值会被拒绝。
    ---@param context string
    ---@param transform? fun(value: T): U 转换结果为 nil 或 false 时保留原项。
    ---@return (T|U)[] copy
    function M.list(value, context, transform) end

    --- 创建不暴露内部记录的不可变描述符。
    ---@param info Class.Internal.MemberInfo
    ---@return table descriptor
    local function make(info) end

    --- 查找描述符的内部记录。
    ---@overload fun(value: Class.FieldDescriptor|Class.SharedValue|Class.MethodDescriptor|Class.OverloadDescriptor|Class.PropertyDescriptor|Class.EventDescriptor): Class.Internal.MemberInfo
    ---@param value any
    ---@return Class.Internal.MemberInfo|nil info
    function M.info(value) end

    --- 验证并记录成员修饰符；访问权限仅作元数据。
    ---@param options table
    ---@param result Class.Internal.MemberInfo
    ---@return Class.Internal.MemberInfo result
    local function flags(options, result) end

    M.field     = Class.field

    M.shared    = Class.shared

    M.factory   = Class.factory

    M.method    = Class.method

    M.signature = Class.signature

    M.overload  = Class.overload

    M.property  = Class.property

    M.event     = Class.event

    --- 将普通函数或方法描述转换为内部记录。
    ---@param value Class.MethodDeclaration
    ---@return Class.Internal.MemberInfo info
    function M.methodInfo(value) end

    --- 复制声明树并替换泛型类型；字段默认值和共享外部值保持身份。
    ---@generic T
    ---@param value T
    ---@param bindings? table<Class.Type, Class.Type>
    ---@param seen? table<table, any>
    ---@return T snapshot
    function M.snapshot(value, bindings, seen) end
end

do
    ---@class Class.Internal.Dispatch
    local M = {}

    --- 精确校验打包值的数量和类型，包括尾随 nil。
    ---@param values Class.Internal.Packed
    ---@param signature Class.Type[]
    ---@param context string 错误消息上下文。
    function M.checkArgs(values, signature, context) end

    --- 展开普通方法或重载描述符，得到内部候选列表。
    ---@param descriptor Class.MethodDeclaration
    ---@return Class.Internal.MemberInfo[] candidates
    function M.candidates(descriptor) end

    --- 检查候选是否接受实参；未签名方法不限制参数。
    ---@param candidate Class.Internal.MemberInfo
    ---@param args Class.Internal.Packed
    ---@return boolean accepts
    local function accepts(candidate, args) end

    --- 判断 a 是否在全部参数位置不宽于 b，且至少一处更具体。
    ---@param a Class.Internal.MemberInfo
    ---@param b Class.Internal.MemberInfo
    ---@return boolean dominates
    local function dominates(a, b) end

    --- 选择唯一不被其他匹配候选支配的方法；无匹配或歧义时抛错。
    ---@param candidates Class.Internal.MemberInfo[]
    ---@param args Class.Internal.Packed
    ---@param context string
    ---@return Class.Internal.MemberInfo candidate
    function M.select(candidates, args, context) end

    --- 构造分派函数；单个未签名的普通方法直接返回原函数。
    ---@param candidates Class.Internal.MemberInfo[]
    ---@param context string
    ---@param instanceMethod boolean 是否从参数中分离实例 self。
    ---@return function callable
    function M.compile(candidates, context, instanceMethod) end
end

do
    ---@class Class.Internal.Events
    local M = {}
    local methods = {}

    --- 创建事件端点及其关闭函数；关闭后拒绝订阅和新的派发。
    ---@param signature Class.Type[] 事件参数签名。
    ---@param context string 错误消息上下文。
    ---@return Class.EventEndpoint endpoint
    ---@return fun() close
    function M.new(signature, context) end

    --- 注册同步监听器；取消函数可重复调用，不影响已创建的派发快照。
    ---@param callback function
    ---@return fun() cancel
    function methods:subscribe(callback) end

    --- 先校验参数，再按快照顺序同步调用；异常原样传播并中断本轮派发。
    ---@param ... any
    function methods:emit(...) end

    --- 关闭端点并释放监听器引用。
    local function close() end
end

do
    --- 以下局部函数声明记录实现细节，不属于 Class 的公开 API。
    --- 浅复制映射；不复制被引用的值。
    ---@generic K, V
    ---@param source table<K, V>|nil
    ---@return table<K, V> copy
    local function copy(source) end

    --- 返回排序后的成员名，并拒绝非字符串名称。
    ---@param source table
    ---@return string[] keys
    local function sortedKeys(source) end

    --- 验证并安装允许的 Lua 元方法。
    ---@param meta Class.Internal.TypeInfo
    ---@param declarations? table<string, function>
    local function addOperators(meta, declarations) end

    --- 验证类型是指定种类且不含未绑定的泛型参数。
    ---@param value any
    ---@param kind "class"|"interface"
    ---@param context string
    ---@return Class.Internal.TypeInfo info
    local function requireClosed(value, kind, context) end

    --- 检查可选类型描述符是否已具体化。
    ---@param value Class.Type|nil
    ---@param context string
    local function validateType(value, context) end

    --- 检查方法或事件签名中的所有类型是否已具体化。
    ---@param info Class.Internal.MemberInfo
    ---@param context string
    local function validateSignature(info, context) end

    --- 对比两个方法的参数和返回值签名。
    ---@param a Class.Internal.MemberInfo
    ---@param b Class.Internal.MemberInfo
    ---@return boolean compatible
    local function compatible(a, b) end

    --- 检查 override 是否对应可覆盖且非 final 的基类成员。
    ---@param current Class.Internal.MemberInfo
    ---@param previous Class.Internal.MemberInfo
    ---@param context string
    local function checkOverride(current, previous, context) end

    --- 合并继承重载和当前声明，并编译有效方法。
    ---@param value Class.MethodDeclaration
    ---@param inherited Class.Internal.MemberInfo|nil
    ---@param owner Class.Type
    ---@param name string
    ---@param isStatic boolean
    ---@param isInterface boolean
    ---@return Class.Internal.MemberInfo member
    local function methodMember(value, inherited, owner, name, isStatic, isInterface) end

    --- 验证成员分组、继承冲突和修饰符，记录字段初始化顺序。
    ---@param meta Class.Internal.TypeInfo
    ---@param declarations Class.MemberGroups|nil
    ---@param isStatic boolean
    ---@param isInterface boolean
    local function addMembers(meta, declarations, isStatic, isInterface) end

    --- 合并多接口契约；相同签名的冲突不会静默覆盖。
    ---@param destination table<string, Class.Internal.MemberInfo>
    ---@param source table<string, Class.Internal.MemberInfo>
    ---@param context string
    local function mergeContract(destination, source, context) end

    --- 检查成员是否完整实现接口要求。
    ---@param implementation Class.Internal.MemberInfo|nil
    ---@param requirement Class.Internal.MemberInfo
    ---@return boolean satisfies
    local function satisfies(implementation, requirement) end

    --- 判断成员或其重载集中是否仍有抽象实现。
    ---@param member Class.Internal.MemberInfo
    ---@return boolean|nil abstract
    local function hasAbstract(member) end

    --- 读取方法、属性或内部存储中的成员值。
    ---@param member Class.Internal.MemberInfo
    ---@param receiver Class.Instance|Class.Type
    ---@param values table
    ---@return any value
    local function readMember(member, receiver, values) end

    --- 对每次字段或属性写入执行 readonly 和类型检查。
    ---@param member Class.Internal.MemberInfo
    ---@param receiver Class.Instance|Class.Type
    ---@param values table
    ---@param value any
    ---@param initializing boolean
    local function writeMember(member, receiver, values, value, initializing) end

    --- 解析类对象的静态成员和泛型具体化入口。
    ---@param token Class.Base|Class.Interface
    ---@param key any
    ---@return any value
    local function classIndex(token, key) end

    --- 静态赋值始终写入成员声明类的存储。
    ---@param token Class.Base|Class.Interface
    ---@param key any
    ---@param value any
    local function classNewIndex(token, key, value) end

    --- 幂等清理派生类到基类的钩子，并在错误时仍关闭全部实例事件。
    ---@param instance Class.Instance
    local function dispose(instance) end

    --- 读取受管理成员或动态实例字段。
    ---@param instance Class.Instance
    ---@param key any
    ---@return any value
    local function instanceIndex(instance, key) end

    --- 写入受管理成员或动态字段，禁止通过实例访问静态成员。
    ---@param instance Class.Instance
    ---@param key any
    ---@param value any
    local function instanceNewIndex(instance, key, value) end

    --- 查找当前类及其基类链上最近声明的构造器。
    ---@param token Class.Type|nil
    ---@return Class.Type|nil owner
    local function nearestCtor(token) end

    --- 调用最近的构造器，并检测缺失或重复的基类构造调用。
    ---@param instance Class.Instance
    ---@param token Class.Type|nil
    ---@param ... any
    local function invokeCtor(instance, token, ...) end

    --- 初始化实例事件和字段，随后执行构造链；失败时关闭内部事件。
    ---@param token Class.Base|Class.Interface
    ---@param ... any 构造参数。
    ---@return Class.Instance instance
    local function instantiate(token, ...) end

    --- 验证类或接口的顶层声明选项。
    ---@param spec table
    ---@param isInterface boolean
    local function validateDefinition(spec, isInterface) end

    --- 拒绝重复、未声明或不属于此定义的泛型参数。
    ---@param spec table
    ---@param parameters Class.Type[]
    local function validateParameters(spec, parameters) end

    ---@param value any
    local function walk(value) end

    --- 创建开放类型或具体类型，解析继承、成员与接口契约。
    ---@overload fun(name: string, original: any, isInterface: false, generic?: Class.Type, arguments?: Class.Type[]): Class.Base
    ---@overload fun(name: string, original: any, isInterface: true, generic?: Class.Type, arguments?: Class.Type[]): Class.Interface
    ---@param name string
    ---@param original any
    ---@param isInterface boolean
    ---@param generic? Class.Type
    ---@param arguments? Class.Type[]
    ---@return Class.Base|Class.Interface type
    local function define(name, original, isInterface, generic, arguments) end

    --- 按类型身份缓存泛型具体化结果；失败时清理进行中的标记。
    ---@param generic Class.Base|Class.Interface
    ---@param ... Class.Type 实际类型或尚未绑定的类型参数。
    ---@return Class.Type specialized 具体类型或含未绑定参数的类型引用。
    local function specialize(generic, ...) end

    --- 根据显式元数据或下划线命名约定推断可见性。
    ---@param name string
    ---@param explicit? Class.Visibility
    ---@return Class.Visibility visibility
    local function visibility(name, explicit) end
end

return Class
