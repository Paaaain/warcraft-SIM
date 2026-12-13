---@meta lpeglabel

---@alias lpeglabel.Mul lpeglabel.Pattern|string|number|boolean
---@alias lpeglabel.Div lpeglabel.Pattern|function|table|string|number

--- 匹配模式类型；所有构造函数 (如 `P`, `R`, `S`) 均返回 `Pattern`。
---@class lpeglabel.Pattern
--- mul: 先尝试模式 A，再尝试模式 B（序列）；两者都需匹配才成功。
---@operator mul(lpeglabel.Mul):lpeglabel.Pattern
--- add: 如果模式 A 匹配失败，则尝试模式 B（选择）。
---@operator add(lpeglabel.Mul):lpeglabel.Pattern
--- pow: 重复匹配模式 A，整数 n>=0 表示匹配 n 次；n<0 表示最多 -n 次。
---@operator pow(integer):lpeglabel.Pattern
--- len: 前瞻且不消费输入，相当于 &A。
---@operator len:lpeglabel.Pattern
--- div: 替换/捕获，右侧可为模式、函数、表、字符串或数字。
---@operator div(lpeglabel.Div):lpeglabel.Pattern
--- unm: 取反谓词，不消费输入，相当于 !A。
---@operator unm:lpeglabel.Pattern
--- sub: 匹配 A 但排除 B，即 A 且非 B；若均为集合则作差集。
---@operator sub(lpeglabel.Mul):lpeglabel.Pattern
local Pattern = {}

--- 匹配给定字符串。
---
--- 参数：
--- - `s`：被匹配的字符串 (subject) 。
--- - `init`：起始位置 (1-based) ，省略时从 1 开始。
--- 返回：捕获结果或布尔/位置等具体实现返回值 (依捕获类型而定) 。
---@param s     string
---@param init? integer
---@param ...   any
---@return any
---@return string|integer label
---@return integer        position
function Pattern:match(s, init, ...) end

--- lpeglabel 模块主表。
---@class lpeglabel
local lpeglabel = {}

--- 版本号字符串。
---@return string
function lpeglabel.version() end

--- 设置本地化字符集 (如定义 `R`/`S` 的字符范围) 。
---@param t? table
---@return   table
function lpeglabel.locale(t) end

--- 设置最大栈深，避免过深递归导致栈溢出。
---@param n integer
---@return  integer
function lpeglabel.setmaxstack(n) end

--- 基础模式构造：
--- - 字符串：字面量匹配
--- - 整数：位置匹配 (如 `P(1)`)
--- - 布尔/表/Pattern：依实现转换为模式
---@overload fun(v:string):lpeglabel.Pattern
---@overload fun(v:integer):lpeglabel.Pattern
---@overload fun(v:boolean):lpeglabel.Pattern
---@overload fun(v:table):lpeglabel.Pattern
---@overload fun(v:lpeglabel.Pattern):lpeglabel.Pattern
---@param v  string|integer|boolean|table|lpeglabel.Pattern
---@return   lpeglabel.Pattern
function lpeglabel.P(v) end

--- 范围模式构造：接受一个或多个范围，如 `R("09")`、`R("az", "AZ")`。
---@param ... string|integer
---@return    lpeglabel.Pattern
function lpeglabel.R(...) end

--- 集合模式构造：字符串中的每个字符均为集合成员。
---@param s string
---@return  lpeglabel.Pattern
function lpeglabel.S(s) end

--- 命名模式引用：从语法表中按名称引用模式 (用于递归语法) 。
---@param name string
---@return     lpeglabel.Pattern
function lpeglabel.V(name) end

--- 环视 (不消费输入) ：`B(pat)` 在当前位置尝试模式但不前进。
---@param pat lpeglabel.Pattern|string
---@return    lpeglabel.Pattern
function lpeglabel.B(pat) end

--- 捕获为子串：返回与 `pat` 匹配的子串。
---@param pat lpeglabel.Pattern|string
---@return    lpeglabel.Pattern
function lpeglabel.C(pat) end

--- 参数捕获：把外部参数序号 `n` 捕获进结果序列。
---@param n integer
---@return  lpeglabel.Pattern
function lpeglabel.Carg(n) end

--- 后向命名捕获引用。
---@param name string
---@return     lpeglabel.Pattern
function lpeglabel.Cb(name) end

--- 常量捕获：把常量参数打包为捕获输出，常用于构造标记。
---@param ... any
---@return    lpeglabel.Pattern
function lpeglabel.Cc(...) end

--- 折叠捕获：用二元函数 `func(acc, val)` 对 `pat` 的连续捕获做左折叠。
---@param pat  lpeglabel.Pattern
---@param func fun(acc:any, val:any):any
---@return     lpeglabel.Pattern
function lpeglabel.Cf(pat, func) end

--- 命名捕获：将 `pat` 的捕获命名为 `name` (或按位置命名) 。
---@param pat   lpeglabel.Pattern
---@param name? string
---@return      lpeglabel.Pattern
function lpeglabel.Cg(pat, name) end

--- 匹配时回调：在匹配到 `pat` 时调用 `func(subject, i, ...)`。
--- 返回值：
--- - 若返回新位置 (整数) 则跳转；
--- - 返回布尔表示是否接受；
--- - 返回其他类型可作为捕获。
---@param pat  lpeglabel.Pattern|string
---@param func fun(subject:string, i:integer, ...):integer|boolean|any
---@return     lpeglabel.Pattern
function lpeglabel.Cmt(pat, func) end

--- 当前位置捕获：捕获当前索引 (位置) 。
---@return lpeglabel.Pattern
function lpeglabel.Cp() end

--- 子替换捕获：对 `pat` 成功部分进行替换并捕获结果字符串。
---@param pat lpeglabel.Pattern|string
---@return    lpeglabel.Pattern
function lpeglabel.Cs(pat) end

--- 表捕获：把连续捕获打包为表。
---@param pat lpeglabel.Pattern|string
---@return    lpeglabel.Pattern
function lpeglabel.Ct(pat) end

--- 标签失败：抛出带标签的失败，用于受控回溯与错误分派。
--- 标签可以是字符串或整数，具体处理由上层选择分支或 `Cmt` 回调决定。
---@param label string|integer
---@return      lpeglabel.Pattern
function lpeglabel.T(label) end

--- lpeglabel 值类型描述 (与 Lua 内置 `type` 不同) 。
---@param v any
---@return  string
function lpeglabel.type(v) end

--- 函数式匹配入口：等价于 `pat:match(s, init)`。
---@param pat   lpeglabel.Pattern
---@param s     string
---@param init? integer
---@return      any
function lpeglabel.match(pat, s, init) end

return lpeglabel
