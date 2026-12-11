-- sim/src/sim/ui.lua — 对话框 / 任务 / 排行榜 / 多面板 / 计时器窗口
local UI = {}

function UI.install(ctx)
    ctx.dialogData = {}
    ctx.questData = {}
    ctx.leaderboardData = {}
    ctx.multiboardData = {}
    ctx.timerDialogData = {}

    -- 对话框 -------------------------------------------------------------
    function ctx:newDialog()
        local h = self.handle:new('dialog', 'DialogCreate')
        self.dialogData[self.handle:id(h)] = {
            handle = h, title = '', buttons = {}, visible = false,
        }
        return h
    end

    function ctx:dialog(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.dialogData[rec.id]
    end

    function ctx:dialogAddButton(dialogHandle, text, hotkey)
        local d = self:dialog(dialogHandle)
        if not d then return nil end
        local b = self.handle:new('button', 'DialogAddButton')
        local data = { handle = b, text = text or '', hotkey = hotkey or 0, dialog = dialogHandle }
        d.buttons[#d.buttons + 1] = data
        self.buttonData = self.buttonData or {}
        self.buttonData[self.handle:id(b)] = data
        return b
    end

    function ctx:button(h)
        self.buttonData = self.buttonData or {}
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.buttonData[rec.id]
    end

    -- 模拟点击（测试用）
    function ctx:clickDialogButton(dialogHandle, index)
        local d = self:dialog(dialogHandle)
        if not d then return false end
        local b = d.buttons[index or 1]
        if not b then return false end
        self:emit('dialog', { dialog = dialogHandle, button = b.handle })
        self:emit('dialogbutton', { button = b.handle, dialog = dialogHandle })
        return true
    end

    -- 任务 ---------------------------------------------------------------
    function ctx:newQuest()
        local h = self.handle:new('quest', 'CreateQuest')
        self.questData[self.handle:id(h)] = {
            handle = h,
            title = '',
            description = '',
            icon = '',
            required = false,
            completed = false,
            discovered = false,
            failed = false,
            items = {},
        }
        return h
    end

    function ctx:quest(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.questData[rec.id]
    end

    function ctx:newQuestItem(questHandle, description)
        local q = self:quest(questHandle)
        local h = self.handle:new('questitem', 'QuestCreateItem')
        local data = { handle = h, description = description or '', completed = false, quest = questHandle }
        if q then q.items[#q.items + 1] = data end
        self.questItemData = self.questItemData or {}
        self.questItemData[self.handle:id(h)] = data
        return h
    end

    function ctx:questItem(h)
        self.questItemData = self.questItemData or {}
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.questItemData[rec.id]
    end

    -- 排行榜 -------------------------------------------------------------
    function ctx:newLeaderboard()
        local h = self.handle:new('leaderboard', 'CreateLeaderboard')
        self.leaderboardData[self.handle:id(h)] = {
            handle = h, label = '', rows = {}, shown = false, sorted = true,
        }
        return h
    end

    function ctx:leaderboard(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.leaderboardData[rec.id]
    end

    -- 多面板 -------------------------------------------------------------
    function ctx:newMultiboard()
        local h = self.handle:new('multiboard', 'CreateMultiboard')
        self.multiboardData[self.handle:id(h)] = {
            handle = h,
            rows = 1,
            cols = 1,
            title = '',
            shown = false,
            minimized = false,
            values = {},
        }
        return h
    end

    function ctx:multiboard(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.multiboardData[rec.id]
    end

    -- 多面板项目是“借出型”句柄，必须 Release
    function ctx:multiboardItem(mbHandle, row, col)
        local mb = self:multiboard(mbHandle)
        if not mb then return nil end
        local h = self.handle:new('multiboarditem', 'MultiboardGetItem')
        local data = {
            handle = h,
            row = row,
            col = col,
            multiboard = mbHandle,
            value = '',
            style = '',
            width = 0.0,
            icon = '',
        }
        mb.values[(row or 1) .. ':' .. (col or 1)] = data
        self.mbItemData = self.mbItemData or {}
        self.mbItemData[self.handle:id(h)] = data
        return h
    end

    function ctx:mbItem(h)
        self.mbItemData = self.mbItemData or {}
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.mbItemData[rec.id]
    end

    -- 计时器窗口 ----------------------------------------------------------
    function ctx:newTimerDialog(timerHandle)
        local h = self.handle:new('timerdialog', 'CreateTimerDialog')
        self.timerDialogData[self.handle:id(h)] = {
            handle = h, timer = timerHandle, title = '', shown = false,
        }
        return h
    end

    function ctx:timerDialog(h)
        local rec = self.handle:rec(h)
        if not rec then return nil end
        return self.timerDialogData[rec.id]
    end
end

return UI
