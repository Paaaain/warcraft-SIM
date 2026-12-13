-- examples/hello.lua — 最小可运行示例
--   run.cmd examples\hello.lua
-- 全局 jass 汇总表依次查 jass.common / jass.code / jass.japi，直接使用即可\nlocal japi = require 'jass.japi'
local code = require 'jass.code'

print('hello, 魔兽虚拟 Sim')
print('Lua 版本:', _VERSION)
print('RACE_HUMAN =', RACE_HUMAN)
print('jass.CreateGroup =', jass.CreateGroup)

-- 一个不会泄漏的局部句柄：创建后销毁
local loc = jass.Location(1.0, 2.0)
print('位置:', jass.GetLocationX(loc), jass.GetLocationY(loc))
jass.RemoveLocation(loc)

-- 未实现的 native 会走通用层，返回类型默认值并计入 --stubs 报告
local t = jass.CreateTimer()
jass.DestroyTimer(t)
print('示例结束')

