-- 本地调试桩：地图侧 Excel 数据读取库（libxl）不在仓库内。
-- 真实环境里 ac.excel 是“xlsx 路径 -> sheet -> 行”的只读数据；
-- 这里返回一个最小的 state.xlsx，让只存在于配置表里的成长属性也能注册，
-- 其余表返回 nil，地图代码会走“未找到数据表”分支。
local stateAttributes = {
    '攻击攻击', '攻击护甲', '攻击生命', '攻击魔法', '攻击魔法恢复',
    '攻击力量', '攻击敏捷', '攻击智力',
    '每秒攻击', '每秒护甲', '每秒生命', '每秒魔法', '每秒魔法恢复',
    '每秒力量', '每秒敏捷', '每秒智力',
    '杀敌力量', '杀敌敏捷', '杀敌智力',
}

local stateSheet = {}
for _, name in ipairs(stateAttributes) do
    stateSheet[name] = {
        isAttribute = 'true',
        readonly    = 'false',
        default     = 0,
        addDes      = name .. ' +1',
        subDes      = name .. ' -1',
    }
end

local excel = {}

function excel:load()
    return {
        ['excel\\state.xlsx'] = {
            ['属性'] = stateSheet,
        },
    }
end

return excel
