---@meta jass.hook

--- 新定义则为 Hook 否则为原函数。给 hook.Foo 赋函数会拦截 jass.common/jass.code 及同名全局调用：
--- 回调最后一个参数是原函数；赋 nil 或其他非函数值卸载钩子。无效函数名会被忽略。
---@class jass.hook: jass.common
local hook = {}

return hook
