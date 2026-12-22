-- sim/errors.lua — 收集运行期错误，可按“错误 + 来源”去重并生成报告
local U = require 'sim.util'

local Errors = {}
Errors.__index = Errors

--- 把任意 Lua 错误值转成可读字符串
local function describe(err)
    if type(err) == 'string' then return err end
    if type(err) == 'table' then
        local mt = getmetatable(err)
        if mt and mt.__tostring then
            local ok, s = pcall(tostring, err)
            if ok then return s end
        end
        if err.message then return tostring(err.message) end
    end
    return tostring(err)
end

Errors.describe = describe

function Errors.new(ctx)
    return setmetatable({
        ctx = ctx,
        list = {}, -- 去重后的错误记录（按第一次出现排序）
        dedupe = {},
        total = 0, -- 包含重复次数
        unique = 0,
        max = (ctx.cfg and ctx.cfg.max_errors) or 20,
        truncated = false,
    }, Errors)
end

--- 解析错误消息里的 source:line
function Errors.split_location(msg)
    local location, text = msg:match '^([^%s:][^:]*%.lua:%d+):%s*(.*)$'
    if location then return location, text end
    location, text = msg:match '^(%[string "[^"]*"%]:%d+):%s*(.*)$'
    if location then return location, text end
    location, text = msg:match '^([^:]+:%d+):%s*(.*)$'
    if location then return location, text end
    return nil, msg
end

--- 从 traceback 里提取第一段用户脚本帧
function Errors.first_frame(traceback)
    if not traceback then return nil end
    for line in traceback:gmatch '[^\n]+' do
        local file, lineno = line:match '([^%s:]-%.lua):(%d+):'
        if file then
            local lower = file:gsub('\\', '/'):lower()
            if not lower:find('src/sim/', 1, true) and not lower:find('src/natives/', 1, true)
                and not lower:find('/bin/', 1, true) then
                return file:gsub('\\', '/') .. ':' .. lineno
            end
        end
    end
    return nil
end

--- 过滤 traceback，只保留脚本帧，压缩内部帧
function Errors.clean_traceback(traceback, simRoot)
    local frames = {}
    local root = simRoot and simRoot:gsub('\\', '/'):lower() or ''
    for line in (traceback or ''):gmatch '[^\n]+' do
        local trimmed = U.trim(line)
        if trimmed ~= '' and not trimmed:find '^%[C%]' and not trimmed:find '^stack traceback:' then
            local norm = trimmed:gsub('\\', '/')
            local internal = false
            if root ~= '' then
                local low = norm:lower()
                if low:find('src/sim/', 1, true) or low:find('src/natives/', 1, true)
                    or low:find('/bin/', 1, true) or low:find('run.lua:', 1, true) then
                    internal = true
                elseif low:sub(1, #root) == root and low:find('/src/', 1, true) then
                    internal = true
                end
            end
            if not internal then
                frames[#frames + 1] = norm
            end
            if #frames >= 8 then break end
        end
    end
    return table.concat(frames, '\n')
end

--- 记录一个错误
---@param kind string  load|runtime|native|leak|runaway|custom
function Errors:capture(kind, message, opts)
    opts = opts or {}
    local msg = describe(message)
    -- 有的调用方把 debug.traceback 的结果拼进了错误消息里，这里拆出 traceback
    if not opts.traceback then
        local head, tb = msg:match '^(.-)\n(stack traceback:.*)$'
        if head then
            msg = head
            opts.traceback = tb
        end
    end
    local location, text = Errors.split_location(msg)
    local traceback_clean = opts.traceback and Errors.clean_traceback(opts.traceback, self.ctx.simRoot) or nil
    -- 错误消息自带的位置如果落在模拟器内部（如 check.lua:56），改用 traceback 里第一段脚本帧
    if location then
        local low = location:gsub('\\', '/'):lower()
        if low:find('src/sim/', 1, true) or low:find('src/natives/', 1, true) then
            location = traceback_clean and Errors.first_frame(traceback_clean) or nil
        end
    else
        location = traceback_clean and Errors.first_frame(traceback_clean) or nil
    end
    if not location and opts.site then location = opts.site end
    local origin = opts.origin or (self.ctx.current and self.ctx.current.origin) or ''
    local key = table.concat({ kind, text, location or '', origin }, '\0')
    local existing = self.dedupe[key]
    local now = self.ctx.sched and self.ctx.sched.now or 0

    if existing then
        existing.count = existing.count + 1
        existing.last_time = now
        self.total = self.total + 1
        require('sim.modules.runtime').notify(self.ctx, existing)
        return existing
    end

    local cleaned = traceback_clean
    local rec = {
        seq = self.unique + 1,
        kind = kind or 'runtime',
        message = text,
        raw_message = msg,
        location = opts.location or location,
        traceback = (cleaned and cleaned ~= '') and cleaned or nil,
        origin = origin,
        time = now,
        count = 1,
        last_time = now,
        first_site = opts.site,
        thread = opts.thread,
    }
    self.unique = self.unique + 1
    self.total = self.total + 1
    self.list[#self.list + 1] = rec
    self.dedupe[key] = rec
    require('sim.modules.runtime').notify(self.ctx, rec)

    if self.unique >= self.max and not self.truncated then
        self.truncated = true
        self.ctx:abort_after_errors('错误数量超过上限 ' .. tostring(self.max))
    end
    return rec
end

--- 从协程错误中记录（traceback 需要针对协程生成）
function Errors:capture_thread(co, err, origin)
    local msg = describe(err)
    local traceback = debug.traceback(co, msg)
    return self:capture('runtime', msg, {
        origin = origin,
        traceback = traceback,
    })
end

--- 从普通 pcall/xpcall 错误中记录
function Errors:capture_pcall(err, origin, extra)
    local msg = describe(err)
    local traceback = debug.traceback(msg, 2)
    return self:capture('runtime', msg, {
        origin = origin,
        traceback = traceback,
        site = extra and extra.site,
    })
end

--- 为错误记录生成一行摘要（控制台/报告共用）
function Errors:summary(rec)
    local where = rec.location and (' @ ' .. rec.location) or ''
    local head = string.format('[%s] %s%s', rec.kind, rec.message, where)
    if rec.origin and rec.origin ~= '' then
        head = head .. '  (' .. rec.origin .. ')'
    end
    return head
end

--- 生成完整的多行错误块
function Errors:format(rec, show_trace)
    local lines = {}
    lines[#lines + 1] = string.format('%s%s', rec.message, rec.location and ('  [' .. rec.location .. ']') or '')
    if rec.origin and rec.origin ~= '' then
        lines[#lines + 1] = '  触发: ' .. rec.origin .. (rec.count > 1 and string.format('（重复 %d 次）', rec.count) or '')
    else
        if rec.count > 1 then
            lines[#lines + 1] = string.format('  重复: %d 次', rec.count)
        end
    end
    if rec.first_site then lines[#lines + 1] = '  首次: ' .. rec.first_site end
    if show_trace and rec.traceback then
        for line in rec.traceback:gmatch '[^\n]+' do
            lines[#lines + 1] = '  ' .. line
        end
    end
    return table.concat(lines, '\n')
end

return Errors
