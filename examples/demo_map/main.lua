-- examples/demo_map/main.lua — 模拟一个“多文件地图工程”的入口
--
--   run.cmd examples\demo_map\main.lua --time 2 --verbose
--
-- 展示：import 相对导入、单位创建/清理、计时器、模拟器助手 register_unit_type。
local config = import '.config'
local units = import '.units'
local sim = require 'sim'

-- 告诉模拟器单位类型元信息（血量/名字/是否英雄），影响 GetUnitState、selector.hero 等
sim.register_unit_type(fourCC('hfoo'), { hp = 420.0, max_hp = 420.0, name = '步兵' })

print(('demo: 启动地图 %s，玩家数 %d'):format(config.map_name, config.player_count or 2))

local army = units.spawn_army(jass.Player(1), config.max_units)
print(('demo: 创建了 %d 个单位'):format(#army))
print(('demo: 第一个单位血量 %.1f，名字 %s'):format(
    jass.GetUnitState(army[1], UNIT_STATE_LIFE),
    jass.GetUnitName(army[1])))

units.setup_cleanup(army)
