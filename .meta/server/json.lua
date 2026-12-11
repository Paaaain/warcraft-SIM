---@meta cjson

---Lua CJSON - Fast JSON encoding/parsing module for Lua
---@class cjson
local cjson = {}

---Module name
---@type string
cjson._NAME = 'cjson'

---Module version
---@type string
cjson._VERSION = '2.1devel'

---Represents JSON null value (lightuserdata NULL pointer)
---Can be used for comparison when decoding JSON null
---@type lightuserdata
cjson.null = nil

---Encode a Lua value into a JSON string
---@param value any The Lua value to encode (table, string, number, boolean, nil, lightuserdata NULL)
---@return string json_text The JSON string representation
---@throws error if value contains unsupported types (function, userdata, thread, non-NULL lightuserdata)
---@throws error if numbers are NaN or Infinity (when encode_invalid_numbers is false)
---@throws error if table nesting exceeds encode_max_depth
---@throws error if array is excessively sparse (when encode_sparse_array convert is false)
function cjson.encode(value) end

---Decode a JSON string into a Lua value
---@param json_text string The JSON string to decode (must be UTF-8)
---@return any value The decoded Lua value or table
---@throws error if JSON is malformed or invalid
---@throws error if nesting exceeds decode_max_depth
---@throws error if invalid numbers are encountered (when decode_invalid_numbers is false)
function cjson.decode(json_text) end

---Create a new independent instance of the Lua CJSON module
---The new instance has its own persistent encoding buffer and default settings
---@return cjson new_cjson A new cjson module instance
function cjson.new() end

---Configure handling of invalid numbers during encoding
---Invalid numbers are: Infinity, NaN, hexadecimal
---@param setting? boolean|"null" true: encode as Javascript values (NaN/Infinity), "null": encode as JSON null, false: throw error (default)
---@return boolean|string current_setting The current setting
function cjson.encode_invalid_numbers(setting) end

---Configure handling of invalid numbers during decoding
---Invalid numbers are: Infinity, NaN, hexadecimal
---@param setting? boolean true: accept and decode invalid numbers (default), false: throw error
---@return boolean current_setting The current setting
function cjson.decode_invalid_numbers(setting) end

---Configure whether to reuse the JSON encoding buffer for better performance
---@param keep? boolean true: reuse buffer (default), false: free buffer after each encode
---@return boolean current_setting The current setting
function cjson.encode_keep_buffer(keep) end

---Configure maximum nesting depth for encoding tables
---@param depth? integer Maximum table depth (default: 1000, min: 1)
---@return integer current_depth The current setting
function cjson.encode_max_depth(depth) end

---Configure maximum nesting depth for decoding JSON arrays/objects
---@param depth? integer Maximum nesting depth (default: 1000, min: 1)
---@return integer current_depth The current setting
function cjson.decode_max_depth(depth) end

---Configure handling of excessively sparse Lua arrays
---An array is sparse when at least 1 value is missing
---An array is excessively sparse when: ratio > 0 AND max_index > safe AND max_index > item_count * ratio
---@param convert? boolean true: convert excessively sparse arrays to objects, false: throw error (default)
---@param ratio? integer Ratio threshold for sparseness (default: 2, 0: always allow sparse, 1: never allow sparse)
---@param safe? integer Always use array when max index <= safe (default: 10)
---@return boolean current_convert Current convert setting
---@return integer current_ratio Current ratio setting
---@return integer current_safe Current safe setting
function cjson.encode_sparse_array(convert, ratio, safe) end

---Configure number precision (significant digits) when encoding numbers
---Lower precision can improve encoding performance by up to 50% for number-heavy data
---@param precision? integer Number of significant digits (default: 14, range: 1-14)
---@return integer current_precision The current setting
function cjson.encode_number_precision(precision) end

---@class cjson.safe : cjson
local cjson_safe = {}

---Encode a Lua value into a JSON string (safe version)
---Returns nil and error message instead of throwing error
---@param value any The Lua value to encode
---@return string|nil json_text The JSON string representation, or nil on error
---@return string|nil error_message Error message if encoding fails
function cjson_safe.encode(value) end

---Decode a JSON string into a Lua value (safe version)
---Returns nil and error message instead of throwing error
---@param json_text string The JSON string to decode
---@return any|nil value The decoded Lua value or table, or nil on error
---@return string|nil error_message Error message if decoding fails
function cjson_safe.decode(json_text) end

---Create a new independent instance of the safe Lua CJSON module
---@return cjson.safe new_cjson_safe A new cjson.safe module instance
function cjson_safe.new() end

_G.json = cjson_safe

return cjson
