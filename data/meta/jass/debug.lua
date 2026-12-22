---@meta jass.debug

---@alias debug.typedef
---| 'B' @ boolean
---| 'H' @ handle
---| 'I' @ integer
---| 'V' @ nothing
---| 'S' @ string
---| 'R' @ real
---| 'C' @ code

---@alias debug.handletype
---| '+dlb' -- @ button
---| '+dlg' -- @ dialog
---| '+w3d' -- @ destructable
---| '+EIP' -- @ effect
---| '+EIm' -- @ effect
---| '+rev' -- @ event
---| '+flt' -- @ filter
---| '+fgm' -- @ fogmodifier
---| '+frc' -- @ force
---| '+grp' -- @ group
---| '+loc' -- @ location
---| '+mdb' -- @ multiboard
---| '+ply' -- @ player
---| '+rct' -- @ rect
---| '+agr' -- @ region
---| '+snd' -- @ sound
---| '+tmr' -- @ timer
---| '+tid' -- @ timerdialog
---| '+trg' -- @ trigger
---| '+tac' -- @ triggeraction
---| '+w3u' -- @ unit
---| 'alvt' -- @ event
---| 'bevt' -- @ event
---| 'devt' -- @ event
---| 'gevt' -- @ event
---| 'gfvt' -- @ event
---| 'pcvt' -- @ event
---| 'pevt' -- @ event
---| 'psvt' -- @ event
---| 'tmet' -- @ event
---| 'tmvt' -- @ event
---| 'uevt' -- @ event
---| 'ghth' -- @ hashtable
---| 'item' -- @ item
---| 'tcnd' -- @ triggercondition

---@class debug.handledef
---@field type      debug.handletype -- @ handle type
---@field reference integer          -- @ handle reference

---@meta

---@class jass.debug
local debug = {}

--- 获取函数定义
---@param code code
---@return debug.typedef[]
function debug.functiondef(code) end

--- 获取全局变量定义
---@param name string
---@return string -- @ 字符串格式 `valType` 如果是数组则是 `valType[]`
function debug.globaldef(name) end

--- 获取句柄定义
---@param handle handle
---@return debug.handledef
function debug.handledef(handle) end

--- 获取当前Jass函数位置
---@return string
---@return integer
function debug.currentpos() end

--- 获取当前已分配的最大句柄 ID（销毁句柄不会回退该值）
---@return integer
function debug.handlemax() end

--- 获取当前未销毁的句柄数量
---@return integer
function debug.handlecount() end

---当`runtime.handle_level ~= 0`时使用，将`handle`转为`integer`。
---无效句柄返回 0；`runtime.handle_level == 0` 时数字句柄按原值返回。
---@param handle handle
---@return integer
function debug.h2i(handle) end

---当`runtime.handle_level ~= 0`时使用，将`integer`转为`handle`。
---未知/空 id 返回 nil；`runtime.handle_level == 0` 时原样返回整数句柄。
---@param handle integer
---@return handle
function debug.i2h(handle) end

---当`runtime.handle_level == 0`时使用，将`handle`增加引用计数。
---无效句柄会被忽略；引用计数独立于泄漏检测，仍需正常销毁句柄。
---@param handle handle
function debug.handle_ref(handle) end

---当`runtime.handle_level == 0`时使用，将`handle`减少引用计数。
---引用计数不会低于 0；无效句柄会被忽略。
---@param handle handle
function debug.handle_unref(handle) end

---
--- 为 table 指定 gchash：它作为键出现在其他 table 中时，pairs/next 的顺序
--- 由 gchash 决定；被指定的 table 自身的 pairs/next 顺序也会固定，而不再
--- 依赖对象地址。未指定的普通 table 保持标准 Lua 的遍历行为。
---@param table table
---@param gchash integer
function debug.gchash(table, gchash) end

return debug
