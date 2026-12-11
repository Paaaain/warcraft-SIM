---@meta dznative.j

---@class jass.japi

local mt = {}
---@param dataType    integer
---@param whichPlayer player
---@param param1      string
---@param param2      string
---@param param3      boolean
---@param param4      integer
---@param param5      integer
---@param param6      integer
---@return integer
function mt.RequestExtraIntegerData(dataType, whichPlayer, param1, param2, param3, param4, param5, param6) end

---@param dataType    integer
---@param whichPlayer player
---@param param1      string
---@param param2      string
---@param param3      boolean
---@param param4      integer
---@param param5      integer
---@param param6      integer
---@return boolean
function mt.RequestExtraBooleanData(dataType, whichPlayer, param1, param2, param3, param4, param5, param6) end

---@param dataType    integer
---@param whichPlayer player
---@param param1      string
---@param param2      string
---@param param3      boolean
---@param param4      integer
---@param param5      integer
---@param param6      integer
---@return string
function mt.RequestExtraStringData(dataType, whichPlayer, param1, param2, param3, param4, param5, param6) end

---@param dataType    integer
---@param whichPlayer player
---@param param1      string
---@param param2      string
---@param param3      boolean
---@param param4      integer
---@param param5      integer
---@param param6      integer
---@return real
function mt.RequestExtraRealData(dataType, whichPlayer, param1, param2, param3, param4, param5, param6) end

return mt
