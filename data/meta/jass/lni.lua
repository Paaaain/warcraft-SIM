---@meta jass.lni

---@alias lni.options { [1]: table , [2]: table? , [3]: table? }

--- `lni` 解析
--- 兼容经典 LNI：顶层 [root] 为根对象（字段提升到返回的根表），重复 [[section]]
--- 头追加为数组元素；普通 [section] 保持嵌套，同时继续支持 <default>/继承/反引号数组。
---@param string   string
---@param name?    string
---@param options? lni.options
---@return table data    -- 总数据
---@return table default -- 默认数据
---@return table enum    -- 枚举数据
return function(string, name, options) end
