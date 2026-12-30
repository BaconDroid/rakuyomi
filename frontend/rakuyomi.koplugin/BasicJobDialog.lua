local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local ErrorDialog = require("ErrorDialog")
local _ = require("gettext+")

local BasicJobDialog = {
    show_parent = nil,
    job = nil,
    cancellation_requested = false,
    dismiss_callback = nil,
    title = nil,
    success_message = nil,
    error_prefix = nil,
    format_progress = nil,
    widget = nil,
    widget_type = nil,
    is_finished = false,
    errors = {},
}

function BasicJobDialog:new(o)
    o = self:extend(o)
    o.errors = {}
    o.widget = nil
    o.widget_closed = false
    return o
end

function BasicJobDialog:extend(o)
    o = o or {}
    setmetatable(o, self)
    self.__index = self
    return o
end

local function overrideInfoMessageDismissHandler(widget, new_dismiss_handler)
    local originalOnTapClose = widget.onTapClose
    widget.onTapClose = function(messageSelf)
        new_dismiss_handler()
        if originalOnTapClose then
            originalOnTapClose(messageSelf)
        end
    end

    local originalOnAnyKeyPressed = widget.onAnyKeyPressed
    widget.onAnyKeyPressed = function(messageSelf)
        new_dismiss_handler()
        if originalOnAnyKeyPressed then
            originalOnAnyKeyPressed(messageSelf)
        end
    end
end

function BasicJobDialog:show()
    self:updateProgress()
end

function BasicJobDialog:updateProgress()
    if self.is_finished then
        return
    end
    UIManager:unschedule(self.updateProgress)

    local state = self.job:poll()

    if state.type == 'PENDING' then
        local data = state.body
        if not self.widget or self.widget_closed then
            self:createWidget(data)
        end

        self:updateWidget(data)

        if not self.is_finished then
            UIManager:scheduleIn(2, self.updateProgress, self)
        end
    else
        self.is_finished = true
        self:onJobFinished(state)
    end
end

function BasicJobDialog:createWidget(data)
    local title = self.title or _("Processing...")
    local progress = self.format_progress and self.format_progress(data)
    local text = progress and (title .. "\n\n" .. progress) or title
    if self.cancellation_requested then
        text = _("Waiting until cancelled...")
    end
    local widget
    widget = InfoMessage:new {
        modal = false,
        text = text,
        dismissable = true,
    }
    overrideInfoMessageDismissHandler(widget, function()
        self.widget_closed = true
        self:onCancellationRequested()
    end)
    self.widget = widget
    self.widget_closed = false
    self.widget_type = 'info'
    UIManager:show(widget)
end

local function setWidgetText(widget, text)
    if not widget then return end
    if widget.setText then
        widget:setText(text)
        return
    end
    if widget.setMessage then
        widget:setMessage(text)
        return
    end
    local center = widget[1]
    local movable = center and center[1]
    local frame = movable and movable[1]
    local group = frame and frame[1]
    local text_widget = group and group[3]
    if text_widget and text_widget.setText then
        text_widget:setText(text)
        local node = widget
        while node do
            if node.resetLayout then
                node:resetLayout()
            end
            node = node[1]
        end
        UIManager:setDirty(widget, "ui")
    end
end

function BasicJobDialog:updateWidget(data)
    if not self.widget then return end

    if self.cancellation_requested then
        setWidgetText(self.widget, _("Waiting until cancelled..."))
        return
    end

    if data and data.errors then
        for __, err in ipairs(data.errors) do
            local exists = false
            for __, existing_err in ipairs(self.errors) do
                if existing_err == err then
                    exists = true
                    break
                end
            end
            if not exists then
                table.insert(self.errors, err)
            end
        end
    end

    if self.format_progress then
        local progress_text = self.format_progress(data)
        if progress_text then
            setWidgetText(self.widget, (self.title or "") .. "\n\n" .. progress_text)
        end
    end
end

function BasicJobDialog:onJobFinished(state)
    if self.widget then
        UIManager:close(self.widget)
        self.widget = nil
    end
    self.widget_closed = false

    if state.type == 'SUCCESS' then
        if state.body and type(state.body) == 'table' then
            for __, err in ipairs(state.body) do
                table.insert(self.errors, err)
            end
        end

        if #self.errors > 0 then
            ErrorDialog:show(self.error_prefix .. "\n\n" .. table.concat(self.errors, "\n"))
        elseif not self.cancellation_requested then
            UIManager:show(InfoMessage:new {
                text = self.success_message or _("Complete!")
            })
        else
            UIManager:show(InfoMessage:new {
                text = _("Cancelled!")
            })
        end
    elseif state.type == 'ERROR' then
        ErrorDialog:show((self.error_prefix or _("Error")) .. ": " .. (state.message or _("Unknown error")))
    end

    self:onDismiss()
end

function BasicJobDialog:onCancellationRequested()
    self.job:requestCancellation()
    self.cancellation_requested = true

    UIManager:nextTick(function() self:updateProgress() end)
end

function BasicJobDialog:onDismiss()
    if self.dismiss_callback ~= nil then
        self.dismiss_callback()
    end
end

return BasicJobDialog
