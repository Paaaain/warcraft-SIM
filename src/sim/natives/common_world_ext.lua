-- sim/natives/common_world_ext.lua — common.j 世界 / 地形 / 环境 / 库存 / 预加载扩展
--
-- 本模块补齐 72 个 common.j native。项目没有 W3E/W3I/SLK 地图数据、没有渲染器，也不读写
-- 真实文件；因此这些接口统一建模为“可查询的本地状态”，全部保存在 ctx.game.world 的
-- 独立子表（懒初始化），Set 后 Get 一致：
--   * 坐标按 128×128 的图块量化（TILE=128，魔兽地形图块大小）；
--     tile_key = floor(x/128) .. ':' .. floor(y/128)；
--   * 默认值均为“没有地图数据/渲染器”时的保守默认，不代表真实地图表现；
--   * 不生成任何隐藏的占位句柄；唯一创建的句柄是 TerrainDeform* 的 terraindeformation
--     （transient，会按 duration 自动销毁，也可用 TerrainDeformStop / TerrainDeformStopAll 销毁）。
--
-- ctx.game.world 字段一览（测试可直接读取；调用对应 native 后才会出现）：
--   terrain            { default_type=0, default_variation=0, default_cliff=0,
--                        tiles={ [tile_key]={type=,variation=} },
--                        cliffs={ [tile_key]=n }, ops={...} }
--   pathing            { [tile_key]={ [pathingtype]=boolean } }   -- 未设置的类型默认 true
--   blight             { cells={ [tile_key]=true }, ops={...} }
--   fog                { terrain={style,zstart,zend,density,red,green,blue},
--                        legacy={a,b,c,d,e}|nil, unit={a,b,c,d,e}|nil }
--   fog_states         { [player_index]={ [tile_key]=fogstate } }；fog_state_ops={...}
--   environment        { sky_model, day_night_terrain, day_night_unit, intro_shot_model,
--                        water_color={red,green,blue,alpha}, water_deforms }
--   doodad_animations  { {mode='radius'|'rect', ...}, ... }（只保留最近 MAX_HISTORY 条）
--   camera_noise       { source={magnitude,velocity,vertical_only}, target=... }
--   filters            { ally_color_state=0, creep_camp_filter=true }
--   densities          { creature=MAP_DENSITY_MEDIUM, resource=MAP_DENSITY_MEDIUM }
--   volume             { [volumegroup]=scale }  -- 默认 1.0
--   preload            { buffer, history, started_at, gen_started_at, generated, preloaders,
--                        counts, last_timeout, last_action }
--   random             { creeps={[level]={id,...}}, items={[level]={id,...}},
--                        items_by_type={[itemtype]={[level]={id,...}}}, npc_buildings={id,...} }
--                        id 也可以写成 {id=, level=, type=} 记录；level=-1 表示任意等级。
--   stock              { items={ [itemId]={current=,max=} }, units={ [unitId]={...} },
--                        item_type_slots=11, unit_type_slots=11, by_unit={ [handle_id]=stock } }
--   ability_effects    { [abilityIdOrString]={ [effecttype]={ [index]=string } } }
--   ability_sounds     { [abilityIdOrString]={ [soundtype]=string } }
--   单位库存：ctx:unit_state(unit).stock = { items={...}, units={...} }（同一份表也在
--             world.stock.by_unit[句柄 id] 下）。
--
-- 与真实引擎的主要差异：
--   * 地形/路径/枯化/雾格都按 128 单位图块近似（真实引擎还有更细的寻路格与 W3E/W3I 数据）；
--   * 地形/水体/天空/光照/雾/doodad/镜头噪声只记录参数，不做渲染，也没有时间过渡动画；
--   * 库存只维护“当前/上限”表，不检查槽位容量，不实现补货计时；
--   * 随机选择只从 world.random 的池（或带标记的已注册单位类型）里抽，不读 SLK；
--   * Preload 系列不访问真实文件、不阻塞虚拟时间；Preloader 只记录文件名，不执行文件；
--   * SetTerrainFog / SetUnitFog 在真实引擎里是空操作（jassdoc），这里只把参数存下来便于断言。

local H = require 'sim.check'

local R = {}

local TILE = 128.0
-- 图块枚举的安全范围：[-512, 511]（±65536 世界单位），防止异常巨大的半径拖死模拟。
local TILE_MIN, TILE_MAX = -512, 511
local MAX_HISTORY = 512
local MAX_AREA_TILES = 128
local STOCK_DEFAULT_SLOTS = 11 -- Blizzard.j: bj_MAX_STOCK_ITEM_SLOTS / bj_MAX_STOCK_UNIT_SLOTS

local WORLD_STATE_ID = 0xFFFF0008
local WORLD_PROXIES = setmetatable({}, { __mode = 'k' })

-- World settings (filters/densities/volume/environment/fog) live in VM object
-- fields under a fixed state id; the world table is a proxy over a raw backing
-- table so all other world state (terrain/pathing/stock/fog_state/...) is
-- unchanged. Every nested proxy has the same defaults as the old Lua tables.
local function make_world_proxy(ctx, raw)
    local vm = ctx.handle.vm
    local id = WORLD_STATE_ID
    local filters = setmetatable({}, {
        __index = function(_, key)
            if key == 'ally_color_state' then
                local value = vm:obj_get_field(id, 'filters.ally_color_state')
                if value ~= nil then return value end
                return 0
            end
            if key == 'creep_camp_filter' then
                local value = vm:obj_get_field(id, 'filters.creep_camp_filter')
                if type(value) == 'boolean' then return value end
                return true
            end
            return nil
        end,
        __newindex = function(_, key, value)
            vm:obj_set_field(id, 'filters.' .. key, value)
        end,
    })
    local densities = setmetatable({}, {
        __index = function(_, key)
            local value = vm:obj_get_field(id, 'densities.' .. key)
            if value ~= nil then return value end
            return 2
        end,
        __newindex = function(_, key, value)
            vm:obj_set_field(id, 'densities.' .. key, value)
        end,
    })
    local volume = setmetatable({}, {
        __index = function(_, group)
            local value = vm:obj_get_field(id, 'volume:' .. tostring(group))
            if type(value) == 'number' then return value end
            return 1.0
        end,
        __newindex = function(_, group, value)
            vm:obj_set_field(id, 'volume:' .. tostring(group), value)
        end,
    })
    local water_color = setmetatable({}, {
        __index = function(_, key)
            return vm:obj_get_field(id, 'env:water_color:' .. key) or 255
        end,
        __newindex = function(_, key, value)
            vm:obj_set_field(id, 'env:water_color:' .. key, value)
        end,
    })
    local environment = setmetatable({}, {
        __index = function(_, key)
            if key == 'water_color' then return water_color end
            if key == 'sky_model' or key == 'day_night_terrain'
                or key == 'day_night_unit' or key == 'intro_shot_model' then
                local value = vm:obj_get_field(id, 'env:' .. key)
                if value ~= nil then return value end
                return ''
            end
            if key == 'water_deforms' then
                return vm:obj_get_field(id, 'env:water_deforms') == true
            end
            return nil
        end,
        __newindex = function(_, key, value)
            if key == 'water_color' then
                for _, channel in ipairs { 'red', 'green', 'blue', 'alpha' } do
                    vm:obj_set_field(id, 'env:water_color:' .. channel,
                        value[channel] or 255)
                end
                return
            end
            vm:obj_set_field(id, 'env:' .. key, value)
        end,
    })
    local terrain_fog = setmetatable({}, {
        __index = function(_, key)
            local value = vm:obj_get_field(id, 'fog:terrain:' .. key)
            if value ~= nil then return value end
            if key == 'style' then return 0 end
            return 0.0
        end,
        __newindex = function(_, key, value)
            vm:obj_set_field(id, 'fog:terrain:' .. key, value)
        end,
    })
    local function fog_tag(prefix)
        local entry = { exists = true }
        for _, channel in ipairs { 'a', 'b', 'c', 'd', 'e' } do
            entry[channel] = vm:obj_get_field(id, prefix .. channel) or 0.0
        end
        return entry
    end
    local fog = setmetatable({}, {
        __index = function(_, key)
            if key == 'terrain' then return terrain_fog end
            if key == 'legacy' or key == 'unit' then
                local prefix = 'fog:' .. key .. ':'
                if vm:obj_get_field(id, prefix .. 'exists') == true then
                    return fog_tag(prefix)
                end
                return nil
            end
            return nil
        end,
        __newindex = function(_, key, value)
            if key == 'terrain' then
                if type(value) == 'table' then
                    for k, v in pairs(value) do
                        vm:obj_set_field(id, 'fog:terrain:' .. k, v)
                    end
                end
                return
            end
            if key == 'legacy' or key == 'unit' then
                local prefix = 'fog:' .. key .. ':'
                if value == nil then
                    vm:obj_clear_prefix(id, prefix)
                    return
                end
                for _, channel in ipairs { 'a', 'b', 'c', 'd', 'e' } do
                    vm:obj_set_field(id, prefix .. channel, value[channel] or 0.0)
                end
                vm:obj_set_field(id, prefix .. 'exists', true)
                return
            end
        end,
    })
    local terrain_ops = {}
    local terrain_tiles = setmetatable({}, {
        __index = function(_, key)
            local prefix = 'terrain.tile:' .. tostring(key) .. ':'
            if vm:obj_get_field(id, prefix .. 'exists') ~= true then return nil end
            return {
                type = vm:obj_get_field(id, prefix .. 'type') or 0,
                variation = vm:obj_get_field(id, prefix .. 'variation') or 0,
            }
        end,
        __newindex = function(_, key, value)
            if value == nil then
                vm:obj_clear_prefix(id, 'terrain.tile:' .. tostring(key) .. ':')
                return
            end
            local prefix = 'terrain.tile:' .. tostring(key) .. ':'
            vm:obj_set_field(id, prefix .. 'exists', true)
            vm:obj_set_field(id, prefix .. 'type', value.type or 0)
            vm:obj_set_field(id, prefix .. 'variation', value.variation or 0)
        end,
    })
    local terrain_cliffs = setmetatable({}, {
        __index = function(_, key)
            return vm:obj_get_field(id, 'terrain.cliff:' .. tostring(key))
        end,
        __newindex = function(_, key, value)
            vm:obj_set_field(id, 'terrain.cliff:' .. tostring(key), value)
        end,
    })
    local terrain = setmetatable({}, {
        __index = function(_, key)
            if key == 'tiles' then return terrain_tiles end
            if key == 'cliffs' then return terrain_cliffs end
            if key == 'ops' then return terrain_ops end
            if key == 'default_type' or key == 'default_variation'
                or key == 'default_cliff' then
                local value = vm:obj_get_field(id, 'terrain.' .. key)
                if value ~= nil then return value end
                return 0
            end
            return nil
        end,
        __newindex = function(_, key, value)
            if key == 'tiles' or key == 'cliffs' or key == 'ops' then return end
            vm:obj_set_field(id, 'terrain.' .. key, value)
        end,
    })
    local pathing_rows = {}
    local pathing = setmetatable({}, {
        __index = function(_, key)
            local existing = pathing_rows[key]
            if existing then return existing end
            local row = setmetatable({}, {
                __index = function(_, path_type)
                    return vm:obj_get_field(id, 'pathing:' .. tostring(key)
                        .. ':' .. tostring(path_type))
                end,
                __newindex = function(_, path_type, value)
                    vm:obj_set_field(id, 'pathing:' .. tostring(key)
                        .. ':' .. tostring(path_type), value)
                end,
            })
            pathing_rows[key] = row
            return row
        end,
        __newindex = function(t, key, value)
            if type(value) == 'table' then
                for path_type, flag in pairs(value) do
                    vm:obj_set_field(id, 'pathing:' .. tostring(key)
                        .. ':' .. tostring(path_type), flag)
                end
            end
        end,
    })
    local function noise_side(side)
        return setmetatable({}, {
            __index = function(_, key)
                local value = vm:obj_get_field(id, 'camera_noise.' .. side .. '.' .. key)
                if value ~= nil then return value end
                if key == 'vertical_only' then return false end
                return 0.0
            end,
            __newindex = function(_, key, value)
                vm:obj_set_field(id, 'camera_noise.' .. side .. '.' .. key, value)
            end,
        })
    end
    local camera_noise = setmetatable({}, {
        __index = function(_, key)
            if key == 'source' then return noise_side('source') end
            if key == 'target' then return noise_side('target') end
            return nil
        end,
    })
    local OP_FIELDS = {
        'kind', 'player', 'state', 'shared', 'radius', 'x', 'y',
        'add', 'minx', 'miny', 'maxx', 'maxy', 'time',
        'mode', 'doodad_id', 'nearest_only', 'anim_name', 'anim_random',
    }
    local function make_op_list(count_key, prefix)
        return setmetatable({}, {
            __len = function()
                local count = vm:obj_get_field(id, count_key)
                if type(count) == 'number' then return count end
                return 0
            end,
            __index = function(_, index)
                if type(index) ~= 'number' then return nil end
                local field_prefix = prefix .. ':' .. index .. ':'
                local entry = {}
                local found = false
                for _, field in ipairs(OP_FIELDS) do
                    local value = vm:obj_get_field(id, field_prefix .. field)
                    if value ~= nil then
                        entry[field] = value
                        found = true
                    end
                end
                if not found then return nil end
                return entry
            end,
            __newindex = function(_, index, entry)
                if type(index) ~= 'number' then return end
                if entry == nil then return end
                local field_prefix = prefix .. ':' .. index .. ':'
                for _, field in ipairs(OP_FIELDS) do
                    if entry[field] ~= nil then
                        vm:obj_set_field(id, field_prefix .. field, entry[field])
                    end
                end
                local count = vm:obj_get_field(id, count_key)
                if type(count) ~= 'number' or count < index then
                    vm:obj_set_field(id, count_key, index)
                end
            end,
        })
    end
    local blight_cells = setmetatable({}, {
        __index = function(_, key)
            return vm:obj_get_field(id, 'blight:cell:' .. tostring(key))
        end,
        __newindex = function(_, key, value)
            if value then
                vm:obj_set_field(id, 'blight:cell:' .. tostring(key), true)
            else
                vm:obj_set_field(id, 'blight:cell:' .. tostring(key), nil)
            end
        end,
    })
    local blight_ops = make_op_list('blight_ops.count', 'blight_op')
    local blight = setmetatable({}, {
        __index = function(_, key)
            if key == 'cells' then return blight_cells end
            if key == 'ops' then return blight_ops end
            return nil
        end,
        __newindex = function() end,
    })
    local fog_state_rows = {}
    local fog_states = setmetatable({}, {
        __index = function(_, pid)
            if vm:obj_get_field(id, 'fog_state:' .. tostring(pid) .. ':exists') ~= true then
                return nil
            end
            local existing = fog_state_rows[pid]
            if existing then return existing end
            local row = setmetatable({}, {
                __index = function(_, key)
                    return vm:obj_get_field(id, 'fog_state:' .. tostring(pid)
                        .. ':' .. tostring(key))
                end,
                __newindex = function(_, key, value)
                    vm:obj_set_field(id, 'fog_state:' .. tostring(pid)
                        .. ':exists', true)
                    vm:obj_set_field(id, 'fog_state:' .. tostring(pid)
                        .. ':' .. tostring(key), value)
                end,
            })
            fog_state_rows[pid] = row
            return row
        end,
    })
    local fog_state_ops = make_op_list('fog_ops.count', 'fog_op')
    local doodad_animations = make_op_list('doodad.count', 'doodad')
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'filters' then return filters end
            if key == 'densities' then return densities end
            if key == 'volume' then return volume end
            if key == 'environment' then return environment end
            if key == 'fog' then return fog end
            if key == 'terrain' then return terrain end
            if key == 'pathing' then return pathing end
            if key == 'camera_noise' then return camera_noise end
            if key == 'blight' then return blight end
            if key == 'fog_states' then return fog_states end
            if key == 'fog_state_ops' then return fog_state_ops end
            if key == 'doodad_animations' then return doodad_animations end
            return raw[key]
        end,
        __newindex = function(_, key, value)
            raw[key] = value
        end,
    })
    WORLD_PROXIES[proxy] = true
    return proxy
end

local function world_of(ctx)
    local world = ctx.game.world
    if not world then
        world = {}
        ctx.game.world = world
    end
    if not WORLD_PROXIES[world] then
        world = make_world_proxy(ctx, world)
        ctx.game.world = world
    end
    return world
end

local function clamp(n, lo, hi)
    if n < lo then return lo end
    if n > hi then return hi end
    return n
end

local function key_of_tile(tx, ty)
    return tx .. ':' .. ty
end

local function tile_key(x, y)
    return key_of_tile(math.floor(x / TILE), math.floor(y / TILE))
end

--- 追加一条历史记录，只保留最近 MAX_HISTORY 条，避免脚本循环调用导致内存无限增长
local function remember(list, entry)
    list[#list + 1] = entry
    if #list > MAX_HISTORY then table.remove(list, 1) end
end

--- 遍历与圆（或圆盘）相交的图块；半径按世界单位。空圆（radius=0）至少命中所在图块。
local function each_circle_tile(cx, cy, radius, fn)
    if radius ~= radius then return end -- NaN 安全
    radius = math.max(0.0, radius)
    local limit = TILE * (TILE_MAX - TILE_MIN)
    if radius > limit then radius = limit end
    local tx1 = clamp(math.floor((cx - radius) / TILE), TILE_MIN, TILE_MAX)
    local tx2 = clamp(math.floor((cx + radius) / TILE), TILE_MIN, TILE_MAX)
    local ty1 = clamp(math.floor((cy - radius) / TILE), TILE_MIN, TILE_MAX)
    local ty2 = clamp(math.floor((cy + radius) / TILE), TILE_MIN, TILE_MAX)
    local r2 = radius * radius + 1e-6
    for ty = ty1, ty2 do
        local y0, y1 = ty * TILE, (ty + 1) * TILE
        local ny = cy
        if ny < y0 then ny = y0 elseif ny > y1 then ny = y1 end
        for tx = tx1, tx2 do
            local x0, x1 = tx * TILE, (tx + 1) * TILE
            local nx = cx
            if nx < x0 then nx = x0 elseif nx > x1 then nx = x1 end
            local dx, dy = cx - nx, cy - ny
            if dx * dx + dy * dy <= r2 then fn(tx, ty) end
        end
    end
end

--- 遍历与矩形相交的图块（包含恰好贴在边界上的图块；矩形反向也会被纠正）
local function each_rect_tile(minx, miny, maxx, maxy, fn)
    if minx > maxx then minx, maxx = maxx, minx end
    if miny > maxy then miny, maxy = maxy, miny end
    local rtx1 = math.floor(minx / TILE)
    local rtx2 = math.floor(maxx / TILE)
    local rty1 = math.floor(miny / TILE)
    local rty2 = math.floor(maxy / TILE)
    if rtx2 < TILE_MIN or rtx1 > TILE_MAX or rty2 < TILE_MIN or rty1 > TILE_MAX then return end
    local tx1 = clamp(rtx1, TILE_MIN, TILE_MAX)
    local tx2 = clamp(rtx2, TILE_MIN, TILE_MAX)
    local ty1 = clamp(rty1, TILE_MIN, TILE_MAX)
    local ty2 = clamp(rty2, TILE_MIN, TILE_MAX)
    for ty = ty1, ty2 do
        for tx = tx1, tx2 do fn(tx, ty) end
    end
end

--- SetTerrainType 的面积：area 为图块半径，shape==0 为圆、其它为方；area 上限 128 图块。
local function each_area_tile(tx, ty, area, shape, fn)
    local r = area
    if r < 0 then r = 0 end
    if r > MAX_AREA_TILES then r = MAX_AREA_TILES end
    local circle = shape == 0
    for dy = -r, r do
        for dx = -r, r do
            if not circle or dx * dx + dy * dy <= r * r then
                fn(tx + dx, ty + dy)
            end
        end
    end
end

local function alive_units(ctx)
    local out = {}
    for unit in ctx.handle:iter_alive 'unit' do out[#out + 1] = unit end
    return out
end

-----------------------------------------------------------------------------
-- 各域状态表（懒初始化，并补齐缺失字段；不覆盖调用方预先注入的数据）
-----------------------------------------------------------------------------
local function terrain_of(ctx)
    local world = world_of(ctx)
    local t = world.terrain
    if not t then
        t = {}
        world.terrain = t
    end
    if t.default_type == nil then t.default_type = 0 end
    if t.default_variation == nil then t.default_variation = 0 end
    if t.default_cliff == nil then t.default_cliff = 0 end
    if not t.tiles then t.tiles = {} end
    if not t.cliffs then t.cliffs = {} end
    if not t.ops then t.ops = {} end
    return t
end

local function pathing_of(ctx)
    local world = world_of(ctx)
    local p = world.pathing
    if not p then
        p = {}
        world.pathing = p
    end
    return p
end

local function blight_of(ctx)
    local world = world_of(ctx)
    local b = world.blight
    if not b then
        b = {}
        world.blight = b
    end
    if not b.cells then b.cells = {} end
    if not b.ops then b.ops = {} end
    return b
end

local function fog_states_of(ctx)
    local world = world_of(ctx)
    local f = world.fog_states
    if not f then
        f = {}
        world.fog_states = f
    end
    return f
end

    local function fog_ops_of(ctx)
        local world = world_of(ctx)
        local ops = world.fog_state_ops
    if not ops then
        ops = {}
        world.fog_state_ops = ops
        end
        return ops
    end

    local function fog_cells(ctx, pid)
        local fs = world_of(ctx).fog_states
        local cells = fs[pid]
        if not cells then
            ctx.handle.vm:obj_set_field(WORLD_STATE_ID,
                'fog_state:' .. tostring(pid) .. ':exists', true)
            cells = fs[pid]
        end
        return cells
    end

local TERRAIN_FOG_DEFAULTS = {
    style = 0, zstart = 0.0, zend = 0.0, density = 0.0,
    red = 0.0, green = 0.0, blue = 0.0,
}

local function default_terrain_fog()
    return {
        style = 0, zstart = 0.0, zend = 0.0, density = 0.0,
        red = 0.0, green = 0.0, blue = 0.0,
    }
end

local function fog_of(ctx)
    local world = world_of(ctx)
    local f = world.fog
    if not f then
        f = {}
        world.fog = f
    end
    if not f.terrain then f.terrain = default_terrain_fog() end
    local t = f.terrain
    for k, v in pairs(TERRAIN_FOG_DEFAULTS) do
        if t[k] == nil then t[k] = v end
    end
    return f
end

local ENV_DEFAULTS = {
    sky_model = '',
    day_night_terrain = '',
    day_night_unit = '',
    intro_shot_model = '',
    water_deforms = false,
}

local function environment_of(ctx)
    local world = world_of(ctx)
    local e = world.environment
    if not e then
        e = {}
        world.environment = e
    end
    for k, v in pairs(ENV_DEFAULTS) do
        if e[k] == nil then e[k] = v end
    end
    if not e.water_color then
        e.water_color = { red = 255, green = 255, blue = 255, alpha = 255 }
    end
    local c = e.water_color
    if c.red == nil then c.red = 255 end
    if c.green == nil then c.green = 255 end
    if c.blue == nil then c.blue = 255 end
    if c.alpha == nil then c.alpha = 255 end
    return e
end

local function camera_noise_of(ctx)
    local world = world_of(ctx)
    local n = world.camera_noise
    if not n then
        n = {}
        world.camera_noise = n
    end
    if not n.source then
        n.source = { magnitude = 0.0, velocity = 0.0, vertical_only = false }
    end
    if not n.target then
        n.target = { magnitude = 0.0, velocity = 0.0, vertical_only = false }
    end
    for _, side in ipairs({ n.source, n.target }) do
        if side.magnitude == nil then side.magnitude = 0.0 end
        if side.velocity == nil then side.velocity = 0.0 end
        if side.vertical_only == nil then side.vertical_only = false end
    end
    return n
end

local function filters_of(ctx)
    local world = world_of(ctx)
    local f = world.filters
    if not f then
        f = {}
        world.filters = f
    end
    if f.ally_color_state == nil then f.ally_color_state = 0 end
    if f.creep_camp_filter == nil then f.creep_camp_filter = true end
    return f
end

-- Stock entries live in world VM fields:
--   stock:<global|unit:<id>>:item:<type>:current/max/exists
--   stock:<global|unit:<id>>:unit:<type>:current/max/exists
-- The Lua tables are live map/entry proxies so direct reads like
-- ust.stock.items[id].current and world.stock.by_unit[id] == ust.stock keep working.
local function make_stock_map(ctx, prefix, kind)
    local vm = ctx.handle.vm
    local entries = {}
    return setmetatable({}, {
        __index = function(_, type_id)
            local base = prefix .. kind .. ':' .. tostring(type_id) .. ':'
            if vm:obj_get_field(WORLD_STATE_ID, base .. 'exists') ~= true then
                return nil
            end
            local entry = entries[type_id]
            if entry then return entry end
            entry = setmetatable({}, {
                __index = function(_, field)
                    return vm:obj_get_field(WORLD_STATE_ID, base .. field)
                end,
                __newindex = function(_, field, value)
                    vm:obj_set_field(WORLD_STATE_ID, base .. field, value)
                end,
            })
            entries[type_id] = entry
            return entry
        end,
        __newindex = function(_, type_id, value)
            local base = prefix .. kind .. ':' .. tostring(type_id) .. ':'
            entries[type_id] = nil
            if value == nil then
                vm:obj_clear_prefix(WORLD_STATE_ID, base)
            elseif type(value) == 'table' then
                vm:obj_set_field(WORLD_STATE_ID, base .. 'exists', true)
                vm:obj_set_field(WORLD_STATE_ID, base .. 'current',
                    value.current or 0)
                vm:obj_set_field(WORLD_STATE_ID, base .. 'max',
                    value.max or 0)
            end
        end,
    })
end

local function unit_stock_proxy(ctx, unit_id)
    ctx.__unit_stock_cache = ctx.__unit_stock_cache or {}
    local cache = ctx.__unit_stock_cache
    local existing = cache[unit_id]
    if existing then return existing end
    local prefix = 'stock:unit:' .. tostring(unit_id) .. ':'
    local proxy = setmetatable({}, {
        __index = function(_, key)
            if key == 'items' then return make_stock_map(ctx, prefix, 'item') end
            if key == 'units' then return make_stock_map(ctx, prefix, 'unit') end
            return nil
        end,
        __newindex = function() end,
    })
    cache[unit_id] = proxy
    return proxy
end

local function stock_of(ctx)
    local world = world_of(ctx)
    local s = world.stock
    if s then return s end
    local vm = ctx.handle.vm
    local items = make_stock_map(ctx, 'stock:global:', 'item')
    local units = make_stock_map(ctx, 'stock:global:', 'unit')
    local by_unit = setmetatable({}, {
        __index = function(_, unit_id)
            return unit_stock_proxy(ctx, unit_id)
        end,
        __newindex = function() end,
    })
    s = setmetatable({}, {
        __index = function(_, key)
            if key == 'items' then return items end
            if key == 'units' then return units end
            if key == 'by_unit' then return by_unit end
            if key == 'item_type_slots' or key == 'unit_type_slots' then
                local value = vm:obj_get_field(WORLD_STATE_ID, 'stock:' .. key)
                if value ~= nil then return value end
                return STOCK_DEFAULT_SLOTS
            end
            return nil
        end,
        __newindex = function(_, key, value)
            if key == 'item_type_slots' or key == 'unit_type_slots' then
                vm:obj_set_field(WORLD_STATE_ID, 'stock:' .. key, value)
            end
        end,
    })
    world.stock = s
    return s
end

--- 取/建单位自己的库存表，并把引用挂到 world.stock.by_unit 方便断言
local function unit_stock(ctx, ust, unit)
    local unit_id = unit and ctx.handle:id_of(unit) or nil
    if not unit_id then
        return ust.stock or {}
    end
    local s = unit_stock_proxy(ctx, unit_id)
    if ust.stock ~= s then ust.stock = s end
    return s
end

local function for_each_unit_stock(ctx, fn)
    for _, unit in ipairs(alive_units(ctx)) do
        local rec = ctx.handle:rec_of(unit)
        if rec and not rec.destroyed and rec.type == 'unit' and type(rec.state) == 'table' then
            fn(unit, unit_stock(ctx, rec.state, unit))
        end
    end
end

local function preload_of(ctx)
    local world = world_of(ctx)
    local p = world.preload
    if not p then
        p = {}
        world.preload = p
    end
    if not p.buffer then p.buffer = {} end
    if not p.history then p.history = {} end
    if not p.generated then p.generated = {} end
    if not p.generated_by_name then p.generated_by_name = {} end
    if not p.preloaders then p.preloaders = {} end
    if not p.counts then p.counts = {} end
    local c = p.counts
    for _, key in ipairs({ 'preload', 'start', 'end', 'end_ex', 'refresh',
        'gen_start', 'gen_clear', 'gen_end', 'preloader' }) do
        if c[key] == nil then c[key] = 0 end
    end
    return p
end

local function player_index_of(ctx, player, where)
    local proxy = H.handle(ctx, player, 'player', where)
    local ps = ctx:player_state(proxy)
    if not ps then error(where .. ': 无效玩家句柄', 3) end
    return ps.index
end

local function copy_stock_entry(current, maximum)
    return { current = current, max = maximum }
end

-----------------------------------------------------------------------------
-- 随机选择用的类型池（world.random）
-----------------------------------------------------------------------------
local function entry_id(entry)
    if type(entry) == 'number' then return math.tointeger(entry) or entry end
    if type(entry) == 'table' then
        local id = entry.id
        if id == nil then id = entry.type_id end
        if id == nil then id = entry[1] end
        if type(id) == 'number' then return math.tointeger(id) or id end
    end
    return nil
end

--- 收集某个等级池的候选 id；pool 形状：[level] = { 条目... }；level=-1 汇总全部等级。
--- accept 可选，用于过滤条目（例如按物品类型过滤 {id=,type=} 记录）。
local function gather_level_pool(pool, level, accept)
    local out = {}
    if type(pool) ~= 'table' then return out end
    local function collect(list)
        if type(list) ~= 'table' then return end
        for _, entry in ipairs(list) do
            local ok = accept == nil or accept(entry) == true
            if ok then
                local id = entry_id(entry)
                if id ~= nil then out[#out + 1] = id end
            end
        end
    end
    if level == -1 then
        for _, list in pairs(pool) do collect(list) end
    else
        collect(pool[level])
    end
    table.sort(out)
    return out
end

local function gather_flat(pool)
    local out = {}
    if type(pool) ~= 'table' then return out end
    for _, entry in ipairs(pool) do
        local id = entry_id(entry)
        if id ~= nil then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

local function registered_type_ids(ctx, predicate)
    local out = {}
    for type_id, info in pairs(ctx.unit_types) do
        if type(info) == 'table' and predicate(info) then
            local id = math.tointeger(type_id) or type_id
            if type(id) == 'number' then out[#out + 1] = id end
        end
    end
    table.sort(out)
    return out
end

local function random_pick(ctx, candidates)
    local n = #candidates
    if n == 0 then return 0 end
    return candidates[ctx.rng:next_int(1, n)]
end

-----------------------------------------------------------------------------
-- 物编查询（GetAbilityEffect* / GetAbilitySound*）辅助
-----------------------------------------------------------------------------
local function fourcc_from_text(text)
    if type(text) ~= 'string' or #text ~= 4 then return nil end
    local a, b, c, d = text:byte(1, 4)
    local v = ((a * 256 + b) * 256 + c) * 256 + d
    if v > 0x7FFFFFFF then v = v - 0x100000000 end
    return v
end

local function fourcc_to_text(value)
    local n = math.tointeger(value)
    if not n then return '' end
    local ok, s = pcall(string.pack, '>i4', n)
    if not ok or #s ~= 4 then return '' end
    for i = 1, 4 do
        local b = s:byte(i)
        if b < 32 or b > 126 then return '' end
    end
    return s
end

--- 字符串与整数两种写法都试：调用方传字符串时按原串 + 4CC 整数找；ById 时按整数 + 可打印 4CC 找。
local function ability_lookup_keys(value, is_id)
    local keys = {}
    if is_id then
        keys[#keys + 1] = value
        local text = fourcc_to_text(value)
        if text ~= '' then keys[#keys + 1] = text end
    else
        keys[#keys + 1] = value
        local id = fourcc_from_text(value)
        if id ~= nil then keys[#keys + 1] = id end
    end
    return keys
end

local function lookup_ability_effect(world, keys, effect_type, index)
    local effects = world.ability_effects
    if type(effects) ~= 'table' then return '' end
    for _, key in ipairs(keys) do
        local per_type = effects[key]
        if type(per_type) == 'table' then
            local per_index = per_type[effect_type]
            if type(per_index) == 'table' then
                local value = per_index[index]
                if value ~= nil then return tostring(value) end
            end
        end
    end
    return ''
end

local function lookup_ability_sound(world, keys, sound_type)
    local sounds = world.ability_sounds
    if type(sounds) ~= 'table' then return '' end
    for _, key in ipairs(keys) do
        local per_type = sounds[key]
        if type(per_type) == 'table' then
            local value = per_type[sound_type]
            if value ~= nil then return tostring(value) end
        end
    end
    return ''
end

-----------------------------------------------------------------------------
-- 注册
-----------------------------------------------------------------------------
function R.install(ctx, api)
    local common = {}
    local C = api.modules['jass.common'] or {}

    ctx.ensure_unit_stock = function(state, unit_id)
        if state and unit_id and state.stock == nil then
            state.stock = unit_stock_proxy(ctx, unit_id)
        end
    end

    local DENSITY_MEDIUM = tonumber(C.MAP_DENSITY_MEDIUM) or 2

    -- 音量组默认值：从 jass.common 的 SOUND_VOLUMEGROUP_* 常量收集（当前 0..7，默认 1.0）
    local volume_defaults = {}
    for name, value in pairs(C) do
        if type(name) == 'string' and name:match '^SOUND_VOLUMEGROUP_' and type(value) == 'number' then
            volume_defaults[value] = 1.0
        end
    end

    local function volumes_of(ctx)
        local world = world_of(ctx)
        local v = world.volume
        if not v then
            v = {}
            world.volume = v
        end
        for group in pairs(volume_defaults) do
            if v[group] == nil then v[group] = 1.0 end
        end
        return v
    end

    local function densities_of(ctx)
        local world = world_of(ctx)
        local d = world.densities
        if not d then
            d = {}
            world.densities = d
        end
        if d.creature == nil then d.creature = DENSITY_MEDIUM end
        if d.resource == nil then d.resource = DENSITY_MEDIUM end
        return d
    end

    -- =================================================================
    -- 库存（10 个 native）
    -- 真实引擎：商店按单位维护商品/可售单位类型的当前数量与上限，另有"所有商店"级别
    -- 的添加与移除，以及全局类型槽位数。这里不做槽位上限裁剪，也不做自动补货。
    -- =================================================================
    common.AddItemToStock = function(_, whichUnit, itemId, currentStock, stockMax)
        local ust, unit = H.state(ctx, whichUnit, 'unit', 'AddItemToStock')
        local id = H.integer(itemId, 'AddItemToStock')
        local current = H.integer(currentStock, 'AddItemToStock')
        local maximum = H.integer(stockMax, 'AddItemToStock')
        unit_stock(ctx, ust, unit).items[id] = copy_stock_entry(current, maximum)
    end

    common.AddUnitToStock = function(_, whichUnit, unitId, currentStock, stockMax)
        local ust, unit = H.state(ctx, whichUnit, 'unit', 'AddUnitToStock')
        local id = H.integer(unitId, 'AddUnitToStock')
        local current = H.integer(currentStock, 'AddUnitToStock')
        local maximum = H.integer(stockMax, 'AddUnitToStock')
        unit_stock(ctx, ust, unit).units[id] = copy_stock_entry(current, maximum)
    end

    common.AddItemToAllStock = function(_, itemId, currentStock, stockMax)
        local id = H.integer(itemId, 'AddItemToAllStock')
        local current = H.integer(currentStock, 'AddItemToAllStock')
        local maximum = H.integer(stockMax, 'AddItemToAllStock')
        stock_of(ctx).items[id] = copy_stock_entry(current, maximum)
        for_each_unit_stock(ctx, function(_, us)
            us.items[id] = copy_stock_entry(current, maximum)
        end)
    end

    common.AddUnitToAllStock = function(_, unitId, currentStock, stockMax)
        local id = H.integer(unitId, 'AddUnitToAllStock')
        local current = H.integer(currentStock, 'AddUnitToAllStock')
        local maximum = H.integer(stockMax, 'AddUnitToAllStock')
        stock_of(ctx).units[id] = copy_stock_entry(current, maximum)
        for_each_unit_stock(ctx, function(_, us)
            us.units[id] = copy_stock_entry(current, maximum)
        end)
    end

    common.RemoveItemFromStock = function(_, whichUnit, itemId)
        local ust, unit = H.state(ctx, whichUnit, 'unit', 'RemoveItemFromStock')
        local id = H.integer(itemId, 'RemoveItemFromStock')
        unit_stock(ctx, ust, unit).items[id] = nil
    end

    common.RemoveUnitFromStock = function(_, whichUnit, unitId)
        local ust, unit = H.state(ctx, whichUnit, 'unit', 'RemoveUnitFromStock')
        local id = H.integer(unitId, 'RemoveUnitFromStock')
        unit_stock(ctx, ust, unit).units[id] = nil
    end

    common.RemoveItemFromAllStock = function(_, itemId)
        local id = H.integer(itemId, 'RemoveItemFromAllStock')
        stock_of(ctx).items[id] = nil
        for_each_unit_stock(ctx, function(_, us) us.items[id] = nil end)
    end

    common.RemoveUnitFromAllStock = function(_, unitId)
        local id = H.integer(unitId, 'RemoveUnitFromAllStock')
        stock_of(ctx).units[id] = nil
        for_each_unit_stock(ctx, function(_, us) us.units[id] = nil end)
    end

    common.SetAllItemTypeSlots = function(_, slots)
        local n = H.integer(slots, 'SetAllItemTypeSlots')
        stock_of(ctx).item_type_slots = math.max(0, n)
    end

    common.SetAllUnitTypeSlots = function(_, slots)
        local n = H.integer(slots, 'SetAllUnitTypeSlots')
        stock_of(ctx).unit_type_slots = math.max(0, n)
    end

    -- =================================================================
    -- 镜头噪声（4 个 native）
    -- 不加到 ctx.game.camera 上，单独存 world.camera_noise；无读回 native，测试直接查字段。
    -- 非 Ex 版本会把 vertical_only 复位为 false；magnitude=0 表示关闭噪声（这里只记录）。
    -- =================================================================
    common.CameraSetSourceNoise = function(_, mag, velocity)
        local n = camera_noise_of(ctx)
        n.source.magnitude = H.real(mag, 'CameraSetSourceNoise')
        n.source.velocity = H.real(velocity, 'CameraSetSourceNoise')
        n.source.vertical_only = false
    end

    common.CameraSetSourceNoiseEx = function(_, mag, velocity, vertOnly)
        local n = camera_noise_of(ctx)
        n.source.magnitude = H.real(mag, 'CameraSetSourceNoiseEx')
        n.source.velocity = H.real(velocity, 'CameraSetSourceNoiseEx')
        n.source.vertical_only = H.boolean(vertOnly, 'CameraSetSourceNoiseEx')
    end

    common.CameraSetTargetNoise = function(_, mag, velocity)
        local n = camera_noise_of(ctx)
        n.target.magnitude = H.real(mag, 'CameraSetTargetNoise')
        n.target.velocity = H.real(velocity, 'CameraSetTargetNoise')
        n.target.vertical_only = false
    end

    common.CameraSetTargetNoiseEx = function(_, mag, velocity, vertOnly)
        local n = camera_noise_of(ctx)
        n.target.magnitude = H.real(mag, 'CameraSetTargetNoiseEx')
        n.target.velocity = H.real(velocity, 'CameraSetTargetNoiseEx')
        n.target.vertical_only = H.boolean(vertOnly, 'CameraSetTargetNoiseEx')
    end

    -- =================================================================
    -- 随机选择（4 个 native）
    -- 候选来自 world.random 的类型池；没有池子时，Creep / NPBuilding 还会回退到
    -- sim.register_unit_type 注册的、带 creep=true / npc_building=true 标记的单位类型。
    -- level=-1 表示任意等级（jassdoc 语义）；没有候选时安全返回 0；抽取用 ctx.rng。
    -- =================================================================
    common.ChooseRandomCreep = function(_, level)
        level = H.integer(level, 'ChooseRandomCreep')
        local r = world_of(ctx).random
        local candidates = gather_level_pool(r and r.creeps, level, nil)
        if #candidates == 0 then
            candidates = registered_type_ids(ctx, function(info)
                return info.creep == true and (level == -1 or (tonumber(info.level) or 1) == level)
            end)
        end
        return random_pick(ctx, candidates)
    end

    common.ChooseRandomItem = function(_, level)
        level = H.integer(level, 'ChooseRandomItem')
        local r = world_of(ctx).random
        local candidates = gather_level_pool(r and r.items, level, nil)
        if #candidates == 0 and r and type(r.items_by_type) == 'table' then
            for _, per_type in pairs(r.items_by_type) do
                for _, id in ipairs(gather_level_pool(per_type, level, nil)) do
                    candidates[#candidates + 1] = id
                end
            end
            table.sort(candidates)
        end
        return random_pick(ctx, candidates)
    end

    common.ChooseRandomItemEx = function(_, whichType, level)
        local item_type = H.integer(whichType, 'ChooseRandomItemEx')
        level = H.integer(level, 'ChooseRandomItemEx')
        local r = world_of(ctx).random
        local candidates = {}
        if r then
            local by_type = r.items_by_type or r.item_types
            if type(by_type) == 'table' then
                candidates = gather_level_pool(by_type[item_type], level, nil)
            end
            if #candidates == 0 then
                candidates = gather_level_pool(r.items, level, function(entry)
                    return type(entry) == 'table' and entry.type == item_type
                end)
            end
        end
        return random_pick(ctx, candidates)
    end

    common.ChooseRandomNPBuilding = function()
        local r = world_of(ctx).random
        local candidates = gather_flat(r and r.npc_buildings)
        if #candidates == 0 then
            candidates = registered_type_ids(ctx, function(info)
                return info.npc_building == true
                    or (info.building == true and info.neutral_passive == true)
            end)
        end
        return random_pick(ctx, candidates)
    end

    -- =================================================================
    -- 物编效果 / 音效查询（4 个 native）
    -- 没有 SLK 数据，默认返回 ''；可向 world.ability_effects / world.ability_sounds 注入。
    -- 键可以是 4CC 整数，也可以是 4 字符字符串；两种入口（ByString / ById）都会互相换算尝试。
    -- =================================================================
    common.GetAbilityEffect = function(_, abilityString, t, index)
        local name = H.string(abilityString, 'GetAbilityEffect')
        local effect_type = H.integer(t, 'GetAbilityEffect')
        local idx = H.integer(index, 'GetAbilityEffect')
        local world = world_of(ctx)
        return lookup_ability_effect(world, ability_lookup_keys(name, false), effect_type, idx)
    end

    common.GetAbilityEffectById = function(_, abilityId, t, index)
        local id = H.integer(abilityId, 'GetAbilityEffectById')
        local effect_type = H.integer(t, 'GetAbilityEffectById')
        local idx = H.integer(index, 'GetAbilityEffectById')
        local world = world_of(ctx)
        return lookup_ability_effect(world, ability_lookup_keys(id, true), effect_type, idx)
    end

    common.GetAbilitySound = function(_, abilityString, t)
        local name = H.string(abilityString, 'GetAbilitySound')
        local sound_type = H.integer(t, 'GetAbilitySound')
        local world = world_of(ctx)
        return lookup_ability_sound(world, ability_lookup_keys(name, false), sound_type)
    end

    common.GetAbilitySoundById = function(_, abilityId, t)
        local id = H.integer(abilityId, 'GetAbilitySoundById')
        local sound_type = H.integer(t, 'GetAbilitySoundById')
        local world = world_of(ctx)
        return lookup_ability_sound(world, ability_lookup_keys(id, true), sound_type)
    end

    -- =================================================================
    -- 过滤 / 密度（8 个 native）
    -- 默认值：AllyColorFilterState=0；CreepCampFilterState=true（jassdoc：默认显示）；
    -- CreatureDensity / ResourceDensity=MAP_DENSITY_MEDIUM（没有 W3I 地图选项数据时的保守值）。
    -- =================================================================
    common.GetAllyColorFilterState = function()
        return filters_of(ctx).ally_color_state
    end

    common.SetAllyColorFilterState = function(_, state)
        -- jassdoc：只有 0/1/2 有意义；这里接受任意整数，仅原样保存（真实引擎也不报错）。
        filters_of(ctx).ally_color_state = H.integer(state, 'SetAllyColorFilterState')
    end

    common.GetCreepCampFilterState = function()
        return filters_of(ctx).creep_camp_filter == true
    end

    common.SetCreepCampFilterState = function(_, state)
        filters_of(ctx).creep_camp_filter = H.boolean(state, 'SetCreepCampFilterState')
    end

    common.GetCreatureDensity = function()
        return densities_of(ctx).creature
    end

    common.SetCreatureDensity = function(_, whichdensity)
        densities_of(ctx).creature = H.integer(whichdensity, 'SetCreatureDensity')
    end

    common.GetResourceDensity = function()
        return densities_of(ctx).resource
    end

    common.SetResourceDensity = function(_, whichdensity)
        densities_of(ctx).resource = H.integer(whichdensity, 'SetResourceDensity')
    end

    -- =================================================================
    -- 枯化（5 个 native）
    -- 按图块保存全局枯化格（IsPointBlighted 不带玩家参数）；whichPlayer 只做校验并记入 ops。
    -- 圆形区域取“与圆相交的图块”；SetBlightPoint / Loc(radius=0) 只影响所在图块。
    -- =================================================================
    local function apply_blight_circle(ctx, cx, cy, radius, add)
        local blight = blight_of(ctx)
        each_circle_tile(cx, cy, radius, function(tx, ty)
            local key = key_of_tile(tx, ty)
            if add then blight.cells[key] = true else blight.cells[key] = nil end
        end)
    end

    local function apply_blight_rect(ctx, minx, miny, maxx, maxy, add)
        local blight = blight_of(ctx)
        each_rect_tile(minx, miny, maxx, maxy, function(tx, ty)
            local key = key_of_tile(tx, ty)
            if add then blight.cells[key] = true else blight.cells[key] = nil end
        end)
    end

    common.SetBlight = function(_, whichPlayer, x, y, radius, addBlight)
        local pid = player_index_of(ctx, whichPlayer, 'SetBlight')
        local px = H.real(x, 'SetBlight')
        local py = H.real(y, 'SetBlight')
        local rad = H.real(radius, 'SetBlight')
        local add = H.boolean(addBlight, 'SetBlight')
        apply_blight_circle(ctx, px, py, rad, add)
        remember(blight_of(ctx).ops, {
            kind = 'circle', player = pid, x = px, y = py, radius = rad, add = add,
            time = ctx.sched.now,
        })
    end

    common.SetBlightPoint = function(_, whichPlayer, x, y, addBlight)
        local pid = player_index_of(ctx, whichPlayer, 'SetBlightPoint')
        local px = H.real(x, 'SetBlightPoint')
        local py = H.real(y, 'SetBlightPoint')
        local add = H.boolean(addBlight, 'SetBlightPoint')
        local blight = blight_of(ctx)
        local key = tile_key(px, py)
        if add then blight.cells[key] = true else blight.cells[key] = nil end
        remember(blight.ops, {
            kind = 'point', player = pid, x = px, y = py, add = add, time = ctx.sched.now,
        })
    end

    common.SetBlightLoc = function(_, whichPlayer, whichLocation, radius, addBlight)
        local pid = player_index_of(ctx, whichPlayer, 'SetBlightLoc')
        local ls = H.state(ctx, whichLocation, 'location', 'SetBlightLoc')
        local rad = H.real(radius, 'SetBlightLoc')
        local add = H.boolean(addBlight, 'SetBlightLoc')
        apply_blight_circle(ctx, ls.x, ls.y, rad, add)
        remember(blight_of(ctx).ops, {
            kind = 'loc', player = pid, x = ls.x, y = ls.y, radius = rad, add = add,
            time = ctx.sched.now,
        })
    end

    common.SetBlightRect = function(_, whichPlayer, r, addBlight)
        local pid = player_index_of(ctx, whichPlayer, 'SetBlightRect')
        local rs = H.state(ctx, r, 'rect', 'SetBlightRect')
        local add = H.boolean(addBlight, 'SetBlightRect')
        apply_blight_rect(ctx, rs.minx, rs.miny, rs.maxx, rs.maxy, add)
        remember(blight_of(ctx).ops, {
            kind = 'rect', player = pid, minx = rs.minx, miny = rs.miny,
            maxx = rs.maxx, maxy = rs.maxy, add = add, time = ctx.sched.now,
        })
    end

    common.IsPointBlighted = function(_, x, y)
        local px = H.real(x, 'IsPointBlighted')
        local py = H.real(y, 'IsPointBlighted')
        return blight_of(ctx).cells[tile_key(px, py)] == true
    end

    -- =================================================================
    -- 地形类型 / 变化 / 悬崖 / 可通行（6 个 native）
    -- 没有 W3E 数据：默认地形类型=0、变化=0、悬崖层=0；未设置的 pathingtype 默认 true。
    -- =================================================================
    common.GetTerrainType = function(_, x, y)
        local px = H.real(x, 'GetTerrainType')
        local py = H.real(y, 'GetTerrainType')
        local t = terrain_of(ctx)
        local tile = t.tiles[tile_key(px, py)]
        if tile and tile.type ~= nil then return tile.type end
        return t.default_type
    end

    common.GetTerrainVariance = function(_, x, y)
        local px = H.real(x, 'GetTerrainVariance')
        local py = H.real(y, 'GetTerrainVariance')
        local t = terrain_of(ctx)
        local tile = t.tiles[tile_key(px, py)]
        if tile and tile.variation ~= nil then return tile.variation end
        return t.default_variation
    end

    common.GetTerrainCliffLevel = function(_, x, y)
        local px = H.real(x, 'GetTerrainCliffLevel')
        local py = H.real(y, 'GetTerrainCliffLevel')
        local t = terrain_of(ctx)
        local level = t.cliffs[tile_key(px, py)]
        if level ~= nil then return level end
        return t.default_cliff
    end

    common.SetTerrainType = function(_, x, y, terrainType, variation, area, shape)
        local px = H.real(x, 'SetTerrainType')
        local py = H.real(y, 'SetTerrainType')
        local ttype = H.integer(terrainType, 'SetTerrainType')
        local tvar = H.integer(variation, 'SetTerrainType')
        local a = H.integer(area, 'SetTerrainType')
        local shp = H.integer(shape, 'SetTerrainType')
        local t = terrain_of(ctx)
        local tx, ty = math.floor(px / TILE), math.floor(py / TILE)
        each_area_tile(tx, ty, a, shp, function(ntx, nty)
            t.tiles[key_of_tile(ntx, nty)] = { type = ttype, variation = tvar }
        end)
        remember(t.ops, {
            x = px, y = py, terrain_type = ttype, variation = tvar,
            area = a, shape = shp, time = ctx.sched.now,
        })
    end

    common.SetTerrainPathable = function(_, x, y, t, flag)
        local px = H.real(x, 'SetTerrainPathable')
        local py = H.real(y, 'SetTerrainPathable')
        local path_type = H.integer(t, 'SetTerrainPathable')
        local passable = H.boolean(flag, 'SetTerrainPathable')
        local pathing = pathing_of(ctx)
        local key = tile_key(px, py)
        local cell = pathing[key]
        if not cell then
            cell = {}
            pathing[key] = cell
        end
        cell[path_type] = passable
    end

    common.IsTerrainPathable = function(_, x, y, t)
        local px = H.real(x, 'IsTerrainPathable')
        local py = H.real(y, 'IsTerrainPathable')
        local path_type = H.integer(t, 'IsTerrainPathable')
        local pathing = pathing_of(ctx)
        local cell = pathing[tile_key(px, py)]
        if cell and cell[path_type] ~= nil then return cell[path_type] == true end
        local world = world_of(ctx)
        if world.pathing_default ~= nil then return world.pathing_default == true end
        return true
    end

    -- =================================================================
    -- 玩家战争迷雾状态（3 个 native）
    -- 没有遮挡查询接口可读回，状态写入 world.fog_states[player_index][tile_key]。
    -- 单一状态值（FOG_OF_WAR_MASKED/FOGGED/VISIBLE 后写覆盖前写），不拆 visible/masked 两层。
    -- =================================================================
    common.SetFogStateRadius = function(_, forWhichPlayer, whichState, centerx, centerY,
        radius, useSharedVision)
        local pid = player_index_of(ctx, forWhichPlayer, 'SetFogStateRadius')
        local state = H.integer(whichState, 'SetFogStateRadius')
        local cx = H.real(centerx, 'SetFogStateRadius')
        local cy = H.real(centerY, 'SetFogStateRadius')
        local rad = H.real(radius, 'SetFogStateRadius')
        local shared = H.boolean(useSharedVision, 'SetFogStateRadius')
        local cells = fog_cells(ctx, pid)
        each_circle_tile(cx, cy, rad, function(tx, ty)
            cells[key_of_tile(tx, ty)] = state
        end)
        remember(fog_ops_of(ctx), {
            kind = 'radius', player = pid, state = state, x = cx, y = cy, radius = rad,
            shared = shared, time = ctx.sched.now,
        })
    end

    common.SetFogStateRadiusLoc = function(_, forWhichPlayer, whichState, center,
        radius, useSharedVision)
        local pid = player_index_of(ctx, forWhichPlayer, 'SetFogStateRadiusLoc')
        local state = H.integer(whichState, 'SetFogStateRadiusLoc')
        local ls = H.state(ctx, center, 'location', 'SetFogStateRadiusLoc')
        local rad = H.real(radius, 'SetFogStateRadiusLoc')
        local shared = H.boolean(useSharedVision, 'SetFogStateRadiusLoc')
        local cells = fog_cells(ctx, pid)
        each_circle_tile(ls.x, ls.y, rad, function(tx, ty)
            cells[key_of_tile(tx, ty)] = state
        end)
        remember(fog_ops_of(ctx), {
            kind = 'radius_loc', player = pid, state = state, x = ls.x, y = ls.y,
            radius = rad, shared = shared, time = ctx.sched.now,
        })
    end

    common.SetFogStateRect = function(_, forWhichPlayer, whichState, where, useSharedVision)
        local pid = player_index_of(ctx, forWhichPlayer, 'SetFogStateRect')
        local state = H.integer(whichState, 'SetFogStateRect')
        local rs = H.state(ctx, where, 'rect', 'SetFogStateRect')
        local shared = H.boolean(useSharedVision, 'SetFogStateRect')
        local cells = fog_cells(ctx, pid)
        each_rect_tile(rs.minx, rs.miny, rs.maxx, rs.maxy, function(tx, ty)
            cells[key_of_tile(tx, ty)] = state
        end)
        remember(fog_ops_of(ctx), {
            kind = 'rect', player = pid, state = state, minx = rs.minx, miny = rs.miny,
            maxx = rs.maxx, maxy = rs.maxy, shared = shared, time = ctx.sched.now,
        })
    end

    -- =================================================================
    -- 地形雾 / 单位雾（4 个 native）
    -- 默认：terrain 各字段 0（无雾）；legacy/unit 为 nil。
    -- ResetTerrainFog 重置 terrain 字段并清掉 legacy（不影响 unit）。
    -- =================================================================
    common.SetTerrainFogEx = function(_, style, zstart, zend, density, red, green, blue)
        local st = H.integer(style, 'SetTerrainFogEx')
        local zs = H.real(zstart, 'SetTerrainFogEx')
        local ze = H.real(zend, 'SetTerrainFogEx')
        local den = H.real(density, 'SetTerrainFogEx')
        local r = H.real(red, 'SetTerrainFogEx')
        local g = H.real(green, 'SetTerrainFogEx')
        local b = H.real(blue, 'SetTerrainFogEx')
        local t = fog_of(ctx).terrain
        t.style, t.zstart, t.zend, t.density = st, zs, ze, den
        t.red, t.green, t.blue = r, g, b
    end

    common.SetTerrainFog = function(_, a, b, c, d, e)
        local va = H.real(a, 'SetTerrainFog')
        local vb = H.real(b, 'SetTerrainFog')
        local vc = H.real(c, 'SetTerrainFog')
        local vd = H.real(d, 'SetTerrainFog')
        local ve = H.real(e, 'SetTerrainFog')
        fog_of(ctx).legacy = { a = va, b = vb, c = vc, d = vd, e = ve }
    end

    common.SetUnitFog = function(_, a, b, c, d, e)
        local va = H.real(a, 'SetUnitFog')
        local vb = H.real(b, 'SetUnitFog')
        local vc = H.real(c, 'SetUnitFog')
        local vd = H.real(d, 'SetUnitFog')
        local ve = H.real(e, 'SetUnitFog')
        fog_of(ctx).unit = { a = va, b = vb, c = vc, d = vd, e = ve }
    end

    common.ResetTerrainFog = function()
        local f = fog_of(ctx)
        f.terrain = default_terrain_fog()
        f.legacy = nil
    end

    -- =================================================================
    -- 天空 / 昼夜模型 / 入场模型 / 水体（5 个 native）
    -- 只记录参数；SetWaterBaseColor 按 jassdoc 对每个分量 mod 256；SetWaterDeforms 默认 false。
    -- =================================================================
    common.SetDayNightModels = function(_, terrainDNCFile, unitDNCFile)
        local terrain_file = H.string(terrainDNCFile, 'SetDayNightModels')
        local unit_file = H.string(unitDNCFile, 'SetDayNightModels')
        local e = environment_of(ctx)
        e.day_night_terrain = terrain_file
        e.day_night_unit = unit_file
    end

    common.SetSkyModel = function(_, skyModelFile)
        environment_of(ctx).sky_model = H.string(skyModelFile, 'SetSkyModel')
    end

    common.SetIntroShotModel = function(_, introModelPath)
        environment_of(ctx).intro_shot_model = H.string(introModelPath, 'SetIntroShotModel')
    end

    common.SetWaterBaseColor = function(_, red, green, blue, alpha)
        local r = H.integer(red, 'SetWaterBaseColor') & 0xFF
        local g = H.integer(green, 'SetWaterBaseColor') & 0xFF
        local b = H.integer(blue, 'SetWaterBaseColor') & 0xFF
        local a = H.integer(alpha, 'SetWaterBaseColor') & 0xFF
        local color = environment_of(ctx).water_color
        color.red, color.green, color.blue, color.alpha = r, g, b, a
    end

    common.SetWaterDeforms = function(_, val)
        environment_of(ctx).water_deforms = H.boolean(val, 'SetWaterDeforms')
    end

    -- =================================================================
    -- Doodad 动画（2 个 native）
    -- 没有 doodad 实例，只把请求记录到 world.doodad_animations（最近 512 条）。
    -- =================================================================
    common.SetDoodadAnimation = function(_, x, y, radius, doodadID, nearestOnly, animName,
        animRandom)
        local px = H.real(x, 'SetDoodadAnimation')
        local py = H.real(y, 'SetDoodadAnimation')
        local rad = H.real(radius, 'SetDoodadAnimation')
        local did = H.integer(doodadID, 'SetDoodadAnimation')
        local nearest = H.boolean(nearestOnly, 'SetDoodadAnimation')
        local anim = H.string(animName, 'SetDoodadAnimation')
        local random = H.boolean(animRandom, 'SetDoodadAnimation')
        local world = world_of(ctx)
        local list = world.doodad_animations
        if not list then
            list = {}
            world.doodad_animations = list
        end
        remember(list, {
            mode = 'radius', x = px, y = py, radius = rad, doodad_id = did,
            nearest_only = nearest, anim_name = anim, anim_random = random,
            time = ctx.sched.now,
        })
    end

    common.SetDoodadAnimationRect = function(_, r, doodadID, animName, animRandom)
        local rs = H.state(ctx, r, 'rect', 'SetDoodadAnimationRect')
        local did = H.integer(doodadID, 'SetDoodadAnimationRect')
        local anim = H.string(animName, 'SetDoodadAnimationRect')
        local random = H.boolean(animRandom, 'SetDoodadAnimationRect')
        local world = world_of(ctx)
        local list = world.doodad_animations
        if not list then
            list = {}
            world.doodad_animations = list
        end
        remember(list, {
            mode = 'rect', minx = rs.minx, miny = rs.miny, maxx = rs.maxx, maxy = rs.maxy,
            doodad_id = did, anim_name = anim, anim_random = random, time = ctx.sched.now,
        })
    end

    -- =================================================================
    -- 地形变形（6 个 native）
    -- 真实引擎 duration / trailTime 以毫秒为单位（Blizzard.j 的 BJ 包装会 *1000），这里同样按
    -- 毫秒换算成虚拟秒：duration_ms/1000。
    --   * Crater：permanent=true 时不自动过期；否则 duration_ms>0 到期自动销毁。
    --   * Ripple / Random：duration_ms>0 到期自动销毁。
    --   * Wave：没有 duration 参数，近似为「行进时间 distance/speed*1000 + trailTime」后过期。
    --   * duration<=0（且非永久）或 Wave 算出的寿命<=0：不自动过期，需 Stop / StopAll 清理。
    --   * TerrainDeformStop(deformation, duration)：进入淡出（stopping=true），duration 毫秒后
    --     销毁句柄；duration<=0 立即销毁。淡出期间句柄仍有效，可再次 Stop 改写时长。
    --   * TerrainDeformStopAll()：立即销毁所有存活的 terraindeformation。
    -- 状态字段：kind, x, y, radius, depth, duration_ms, permanent, started_at, active, stopping,
    --           lifetime_ms, expires_at, stop_started_at, stop_duration_ms, expire_seq + 各形态参数。
    -- =================================================================
    local function schedule_deform_destroy(deformation, st, delay)
        st.expire_seq = (st.expire_seq or 0) + 1
        local seq = st.expire_seq
        ctx.sched:delay(math.max(0.0, delay), function()
            local rec = ctx.handle:rec_of(deformation)
            if not rec or rec.destroyed then return end
            if st.expire_seq ~= seq then return end
            if st.removed then return end
            ctx.handle:destroy(deformation, 'TerrainDeform 持续时间结束')
        end, 'TerrainDeform 生命周期结束')
    end

    local function create_deformation(kind, st, duration_ms, permanent)
        st.kind = kind
        st.started_at = ctx.sched.now
        st.duration_ms = duration_ms
        st.permanent = permanent == true
        st.active = true
        st.stopping = false
        st.expire_seq = 0
        local deformation = ctx.handle:create('terraindeformation', st)
        local lifetime_ms = st.lifetime_ms
        if lifetime_ms == nil and not st.permanent and duration_ms ~= nil and duration_ms > 0 then
            lifetime_ms = duration_ms
        end
        if lifetime_ms ~= nil and lifetime_ms > 0 then
            st.lifetime_ms = lifetime_ms
            st.expires_at = ctx.sched.now + lifetime_ms / 1000.0
            schedule_deform_destroy(deformation, st, lifetime_ms / 1000.0)
        end
        return deformation
    end

    common.TerrainDeformCrater = function(_, x, y, radius, depth, duration, permanent)
        local px = H.real(x, 'TerrainDeformCrater')
        local py = H.real(y, 'TerrainDeformCrater')
        local rad = H.real(radius, 'TerrainDeformCrater')
        local dep = H.real(depth, 'TerrainDeformCrater')
        local dur = H.integer(duration, 'TerrainDeformCrater')
        local perm = H.boolean(permanent, 'TerrainDeformCrater')
        return create_deformation('crater', {
            x = px, y = py, radius = rad, depth = dep,
        }, dur, perm)
    end

    common.TerrainDeformRipple = function(_, x, y, radius, depth, duration, count,
        spaceWaves, timeWaves, radiusStartPct, limitNeg)
        local px = H.real(x, 'TerrainDeformRipple')
        local py = H.real(y, 'TerrainDeformRipple')
        local rad = H.real(radius, 'TerrainDeformRipple')
        local dep = H.real(depth, 'TerrainDeformRipple')
        local dur = H.integer(duration, 'TerrainDeformRipple')
        local cnt = H.integer(count, 'TerrainDeformRipple')
        local space = H.real(spaceWaves, 'TerrainDeformRipple')
        local tw = H.real(timeWaves, 'TerrainDeformRipple')
        local rsp = H.real(radiusStartPct, 'TerrainDeformRipple')
        local limit = H.boolean(limitNeg, 'TerrainDeformRipple')
        return create_deformation('ripple', {
            x = px, y = py, radius = rad, depth = dep, count = cnt,
            space_waves = space, time_waves = tw, radius_start_pct = rsp, limit_neg = limit,
        }, dur, false)
    end

    common.TerrainDeformWave = function(_, x, y, dirX, dirY, distance, speed, radius, depth,
        trailTime, count)
        local px = H.real(x, 'TerrainDeformWave')
        local py = H.real(y, 'TerrainDeformWave')
        local dx = H.real(dirX, 'TerrainDeformWave')
        local dy = H.real(dirY, 'TerrainDeformWave')
        local dist = H.real(distance, 'TerrainDeformWave')
        local spd = H.real(speed, 'TerrainDeformWave')
        local rad = H.real(radius, 'TerrainDeformWave')
        local dep = H.real(depth, 'TerrainDeformWave')
        local trail = H.integer(trailTime, 'TerrainDeformWave')
        local cnt = H.integer(count, 'TerrainDeformWave')
        local travel_ms = 0.0
        if spd > 0 then travel_ms = math.max(0.0, dist / spd * 1000.0) end
        local lifetime_ms = travel_ms + math.max(0, trail)
        return create_deformation('wave', {
            x = px, y = py, dir_x = dx, dir_y = dy, distance = dist, speed = spd,
            radius = rad, depth = dep, trail_time = trail, count = cnt,
            lifetime_ms = lifetime_ms,
        }, nil, false)
    end

    common.TerrainDeformRandom = function(_, x, y, radius, minDelta, maxDelta, duration,
        updateInterval)
        local px = H.real(x, 'TerrainDeformRandom')
        local py = H.real(y, 'TerrainDeformRandom')
        local rad = H.real(radius, 'TerrainDeformRandom')
        local min_delta = H.real(minDelta, 'TerrainDeformRandom')
        local max_delta = H.real(maxDelta, 'TerrainDeformRandom')
        local dur = H.integer(duration, 'TerrainDeformRandom')
        local interval = H.integer(updateInterval, 'TerrainDeformRandom')
        return create_deformation('random', {
            x = px, y = py, radius = rad, min_delta = min_delta, max_delta = max_delta,
            update_interval = interval,
        }, dur, false)
    end

    common.TerrainDeformStop = function(_, deformation, duration)
        local st = H.state(ctx, deformation, 'terraindeformation', 'TerrainDeformStop')
        local dur = H.integer(duration, 'TerrainDeformStop')
        st.stopping = true
        st.active = false
        st.stop_started_at = ctx.sched.now
        st.stop_duration_ms = dur
        if dur <= 0 then
            st.expire_seq = (st.expire_seq or 0) + 1
            ctx.handle:destroy(deformation, 'TerrainDeformStop')
            return
        end
        schedule_deform_destroy(deformation, st, dur / 1000.0)
    end

    common.TerrainDeformStopAll = function()
        local list = {}
        for deformation in ctx.handle:iter_alive 'terraindeformation' do
            list[#list + 1] = deformation
        end
        for _, deformation in ipairs(list) do
            local rec = ctx.handle:rec_of(deformation)
            if rec and not rec.destroyed then
                local st = rec.state
                if type(st) == 'table' then
                    st.stopping = true
                    st.active = false
                    st.removed = true
                    st.expire_seq = (st.expire_seq or 0) + 1
                end
                ctx.handle:destroy(deformation, 'TerrainDeformStopAll')
            end
        end
    end

    -- =================================================================
    -- 音量组（2 个 native）
    -- 默认所有 SOUND_VOLUMEGROUP_* 为 1.0；VolumeGroupReset 恢复默认并丢弃自定义组。
    -- =================================================================
    common.VolumeGroupSetVolume = function(_, vgroup, scale)
        local group = H.integer(vgroup, 'VolumeGroupSetVolume')
        local value = H.real(scale, 'VolumeGroupSetVolume')
        volumes_of(ctx)[group] = value
    end

    common.VolumeGroupReset = function()
        local v = volumes_of(ctx)
        for group in pairs(volume_defaults) do v[group] = 1.0 end
    end

    -- =================================================================
    -- Preload 系列（9 个 native）
    -- 只记录请求/状态，不访问真实文件、不阻塞虚拟时间、不执行 Preload 脚本。
    --   PreloadStart      清空 buffer、记录定时起点
    --   Preload           追加文件名到 buffer/history
    --   PreloadEnd        同 jassdoc：清空 buffer、记录 timeout 与定时起点
    --   PreloadEndEx / PreloadRefresh 真实引擎为空操作，这里只累计计数
    --   PreloadGenStart   记录生成定时起点（不清 buffer）
    --   PreloadGenClear   清空 buffer（不重置定时器）
    --   PreloadGenEnd     快照当前 buffer 到 generated（不清 buffer）；duration 为距生成起点秒数
    --   Preloader         只记录待执行文件名，并给同名已生成记录累计 preloaded 次数
    -- =================================================================
    common.PreloadStart = function()
        local p = preload_of(ctx)
        p.buffer = {}
        p.started_at = ctx.sched.now
        p.counts.start = p.counts.start + 1
        p.last_action = 'PreloadStart'
    end

    common.Preload = function(_, filename)
        local name = H.string(filename, 'Preload')
        local p = preload_of(ctx)
        p.buffer[#p.buffer + 1] = name
        remember(p.history, { filename = name, time = ctx.sched.now })
        p.counts.preload = p.counts.preload + 1
        p.last_action = 'Preload'
    end

    common.PreloadEnd = function(_, timeout)
        local value = H.real(timeout, 'PreloadEnd')
        local p = preload_of(ctx)
        p.buffer = {}
        p.started_at = ctx.sched.now
        p.last_timeout = value
        p.counts['end'] = p.counts['end'] + 1
        p.last_action = 'PreloadEnd'
    end

    common.PreloadEndEx = function()
        local p = preload_of(ctx)
        p.counts.end_ex = p.counts.end_ex + 1
        p.last_action = 'PreloadEndEx'
    end

    common.PreloadRefresh = function()
        local p = preload_of(ctx)
        p.counts.refresh = p.counts.refresh + 1
        p.last_action = 'PreloadRefresh'
    end

    common.PreloadGenStart = function()
        local p = preload_of(ctx)
        p.gen_started_at = ctx.sched.now
        p.counts.gen_start = p.counts.gen_start + 1
        p.last_action = 'PreloadGenStart'
    end

    common.PreloadGenClear = function()
        local p = preload_of(ctx)
        p.buffer = {}
        p.counts.gen_clear = p.counts.gen_clear + 1
        p.last_action = 'PreloadGenClear'
    end

    common.PreloadGenEnd = function(_, filename)
        local name = H.string(filename, 'PreloadGenEnd')
        local p = preload_of(ctx)
        local now = ctx.sched.now
        local timer_start = p.gen_started_at or p.started_at or now
        local lines = {}
        for i = 1, #p.buffer do lines[i] = p.buffer[i] end
        local rec = {
            filename = name,
            time = now,
            duration = now - timer_start,
            elapsed = p.started_at and (now - p.started_at) or nil,
            lines = lines,
            count = #lines,
            preloaded = 0,
        }
        remember(p.generated, rec)
        if name ~= '' then p.generated_by_name[name] = rec end
        p.counts.gen_end = p.counts.gen_end + 1
        p.last_generated = rec
        p.last_action = 'PreloadGenEnd'
    end

    common.Preloader = function(_, filename)
        local name = H.string(filename, 'Preloader')
        local p = preload_of(ctx)
        remember(p.preloaders, { filename = name, time = ctx.sched.now })
        p.counts.preloader = p.counts.preloader + 1
        local rec = p.generated_by_name[name]
        if rec then rec.preloaded = (rec.preloaded or 0) + 1 end
        p.last_action = 'Preloader'
    end

    -- 预初始化世界代理，兼容 JASS-first bridge 写 VM 后直接读取 ctx.game.world.*。
    world_of(ctx)
    stock_of(ctx)
    api:impls_table('jass.common', common)
    return common
end

return R
