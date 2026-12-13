---@meta jass.lni

---@alias lni.options { [1]: table , [2]: table? , [3]: table? }

--- `lni` 解析
---@param string   string
---@param name?    string
---@param options? lni.options
---@return table data    -- 总数据
---@return table default -- 默认数据
---@return table enum    -- 枚举数据
return function(string, name, options) end
