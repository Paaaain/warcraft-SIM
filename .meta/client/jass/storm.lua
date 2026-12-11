---@meta jass.storm

---@class jass.storm
local storm = {}

--- 加载文件内容
---@param path string  @文件路径
---@return     string? @ 文件内容
function storm.load(path) end

--- 保存数据到文件
---@param path string @ 文件路径
---@param data string @ 文件内容
---@return boolean    @ 是否保存成功
function storm.save(path, data) end

return storm
