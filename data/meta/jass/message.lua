---@meta jass.message

---@class message.keyboard
---@field SHIFT          0
---@field CTRL           1
---@field ALT            2
---@field SPACE          32
---@field ['0']          48
---@field ['1']          49
---@field ['2']          50
---@field ['3']          51
---@field ['4']          52
---@field ['5']          53
---@field ['6']          54
---@field ['7']          55
---@field ['8']          56
---@field ['9']          57
---@field A              65
---@field B              66
---@field C              67
---@field D              68
---@field E              69
---@field F              70
---@field G              71
---@field H              72
---@field I              73
---@field J              74
---@field K              75
---@field L              76
---@field M              77
---@field N              78
---@field O              79
---@field P              80
---@field Q              81
---@field R              82
---@field S              83
---@field T              84
---@field U              85
---@field V              86
---@field W              87
---@field X              88
---@field Y              89
---@field Z              90
---@field TILDE          256
---@field NUMPAD0        257
---@field NUMPAD1        258
---@field NUMPAD2        259
---@field NUMPAD3        260
---@field NUMPAD4        261
---@field NUMPAD5        262
---@field NUMPAD6        263
---@field NUMPAD7        264
---@field NUMPAD8        265
---@field NUMPAD9        266
---@field ADD            267
---@field SUBTRACT       268
---@field MULTIPLY       269
---@field DIVIDE         270
---@field DECIMAL        271
---@field OEM_PLUS       272
---@field OEM_MINUS      273
---@field OEM_OBRACKE    274
---@field OEM_CBRACKE    275
---@field OEM_BACKSLASH  276
---@field OEM_SEMICOLON  277
---@field OEM_SQUOTMARKS 278
---@field OEM_COMMA      279
---@field OEM_PERIOD     280
---@field OEM_SLASH      281
---@field ESC            512
---@field ENTER          513
---@field BACKSPACE      514
---@field TAB            515
---@field RIGHT          516
---@field UP             517
---@field LEFT           518
---@field DOWN           519
---@field INSERT         520
---@field DELETE         521
---@field HOME           522
---@field END            523
---@field PAGEUP         524
---@field PAGEDOWN       525
---@field CAPSLOCK       526
---@field NUMLOCK        527
---@field SCROLLLOCK     528
---@field PAUSE          529
---@field PRINTSCREEN    530
---@field F1             768
---@field F2             769
---@field F3             770
---@field F4             771
---@field F5             772
---@field F6             773
---@field F7             774
---@field F8             775
---@field F9             776
---@field F10            777
---@field F11            778
---@field F12            779

---@class message.hook
---@field type    "key_down"|"key_up"|"mouse_ability"|"mouse_item"|"mouse_down"|"mouse_up"|"select_unit"
---@field code    integer
---@field state   integer
---@field ability integer
---@field order   integer
---@field unit    handle

---@class message.orderhook
---@field [1] 'order_immediate'|'order_point'|'order_target'|'order_smart'|'order_discard'
---@field [integer] integer

---@class message.info
---@field title string
---@field class any?

---@class jass.message
---@field keyboard           message.keyboard
---@field order_enable_debug boolean
---@field hook               fun(msg:message.hook):boolean
---@field order_hook         fun(msg:message.orderhook):boolean
local message = {}

--- 获取鼠标在屏幕上的坐标
---@return number x
---@return number y
function message.mouse() end

--- 屏幕坐标转换为世界坐标
---@param x number
---@param y number
---@return number world_x
---@return number world_y
function message.screen_to_world(x, y) end

--- 世界坐标转换为屏幕坐标
---@param x number
---@param y number
---@param z number
---@return number screen_x
---@return number screen_y
function message.world_to_screen(x, y, z) end

--- 获取命令按钮的属性
---@param x 0|1|2|3
---@param y 0|1|2
---@return integer abilityID
---@return integer orderID
---@return integer flag
function message.button(x, y) end

--- 获取命令选择器的属性
---@return integer abilityID
---@return integer orderID
---@return integer state
function message.common_selector() end

--- 获取当前选中单位
---@return unit
function message.selection() end

--- 获取窗口信息
---@return message.info[]
function message.load_window_infos() end

--- 获取物体`overhead`附着点 z 坐标的偏移值
---@param handle handle
---@return       number overhead
function message.unit_overhead(handle) end

--- 本地无目标命令
---@param order integer
---@param state integer
---@param flags integer
function message.order_immediate(order, state, flags) end

--- 本地点目标命令
---@param order integer
---@param state integer
---@param x     number
---@param y     number
---@param flags integer
function message.order_point(order, state, x, y, flags) end

--- 本地物体目标命令
---@param order  integer
---@param state  integer
---@param x      number
---@param y      number
---@param widget handle
---@param flags  integer
function message.order_target(order, state, x, y, widget, flags) end

--- 获取地图内文件内容
---@param path string
---@return     string content
function message.origin_load(path) end

return message
