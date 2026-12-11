---@meta _
--- 强化版本的 require
---
--- 可以处理相对路径的模块导入
---
--- 示例:
--- ```lua
--- import "moduleA"   -- require "moduleA"
--- import ".moduleB"  -- 从当前文件所在文件夹导入模块B
--- import "..moduleC" -- 从当前文件所在文件夹的上一级目录导入模块C
--- ```
---@param moduleName string
---@return           unknown
---@return           unknown loaderdata
function import(moduleName) end

--- 注册 JAPI 接口定义
--- 该函数用于向系统注册自定义的 JAPI 接口, 以便在 Lua 脚本中调用
---@param definition string
function register_japi(definition) end

--- 向指定 URL 发送消息
--- 该函数用于向系统发送 HTTP POST 请求
---@param url  string
---@param body string
function post_message(url, body) end

---Lua 脚本所在的文件夹
--- 该路径用于相对导入模块时的基准路径
--- 若是 Release 模式下的地图, 则该值为 ""(空)
---@string
_G.PATH        = ''

--- 日志文件所在的文件夹
--- 该路径用于存放日志文件
---@string
_G.LOGPATH     = ''

--- 当前地图版本
---@string
_G.MAPVERSION  = ''

--- 构建日期
---@string
_G.BUILDDATE   = ''

--- 是否为本地模式
--- true 表示本地模式, false 表示非本地模式
---@boolean
_G.LOCAL       = false

--- 当前地图名称
---@string
_G.MAPNAME     = ''

--- 当前地图名称（安全版本）
---@string
_G.SAFEMAPNAME = ''

--- 当前魔兽版本
---@string
_G.WARVERSION  = '1.27a'

---@alias Array<T>   {[integer]:T}
---@alias Object<T>  {[string]:T}
---@alias Record<T>  {[T]:boolean}
---@alias float      number
