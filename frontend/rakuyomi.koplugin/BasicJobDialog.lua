local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local ErrorDialog = require("ErrorDialog")
local _ = require("gettext+")

--- @class BasicJobDialog
--- @field job Job|nil
--- @field show_parent unknown|nil
--- @field cancellation_requested boolean
--- @field dismiss_callback fun()|nil
--- @field title string|nil
--- @field success_message string|nil
--- @field error_prefix string|nil
--- @field format_progress nil|fun(data: any):string|nil
--- @field extend any
--- @field new any
--- @field widget any
local BasicJobDialog = {
    show_parent = nil,
    -- The job.
    job = nil,
    -- If cancellation was requested.
    cancellation_requested = false,
    -- A callback to be called when dismissed.
    dismiss_callback = nil,
    title = nil,
    success_message = nil,
    error_prefix = nil,
    format_progress = nil,
    -- Current active widget (InfoMessage or ProgressbarDialog)
    widget = nil,
    widget_type = nil, -- 'info' or 'progress'
    is_finished = false,
    errors = {},
}

function BasicJobDialog:new(o)
    o = self:extend(o)
    o.errors = {}
    return o
end

function BasicJobDialog:extend(o)
    o = o or {}
    setmetatable(o, self)
    self.__index = self
    return o
end

local function overrideInfoMessageDismissHandler(widget, new_dismiss_handler)
    -- Override the default `onTapClose`/`onAnyKeyPressed` actions
    local originalOnTapClose = widget.onTapClose
    widget.onTapClose = function(messageSelf)
        new_dismiss_handler()

        originalOnTapClose(messageSelf)
    end

    local originalOnAnyKeyPressed = widget.onAnyKeyPressed
    widget.onAnyKeyPressed = function(messageSelf)
        new_dismiss_handler()

        originalOnAnyKeyPressed(messageSelf)
    end
end

--- @param data any
--- @return number|nil total The amount of work, or `nil` if it is not known (yet).
local function getTotal(data)
    local total = data and (data.total or data.progress_max)
    if type(total) == 'number' and total > 0 then
        return total
    end
end

--- @param data any
--- @return number|nil done Refresh jobs report `current`, chapter downloads report `downloaded`.
local function getDone(data)
    return data and (data.current or data.downloaded)
end

function BasicJobDialog:show()
    self:updateProgress()
end

function BasicJobDialog:updateProgress()
    -- Unschedule any remaining update calls we might have.
    UIManager:unschedule(self.updateProgress)

    local state = self.job:poll()

    if state.type == 'PENDING' then
        local data = state.body
        local wants_progress = getTotal(data) and not self.cancellation_requested
        local is_progress = self.widget_type == 'progress'

        if not self.widget or (wants_progress and not is_progress) then
            self:closeWidget()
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

--- Closes the current widget ourselves, i.e., without it counting as a cancellation.
--- @private
function BasicJobDialog:closeWidget()
    local widget = self.widget
    if not widget then return end

    self.widget = nil
    if self.widget_type == 'progress' then
        widget.dismiss_callback = nil
    end
    -- The progress dialog does not refresh the area it leaves by itself.
    UIManager:close(widget, "ui")
end

function BasicJobDialog:createWidget(data)
    if self.cancellation_requested then
        self.widget = InfoMessage:new {
            modal = false,
            text = _("Waiting until cancelled…"),
        }
        self.widget_type = 'info'
        UIManager:show(self.widget)
    elseif getTotal(data) then
        local ProgressbarDialog = require("ui/widget/progressbardialog")
        self.widget = ProgressbarDialog:new {
            title = self.title or _("Processing..."),
            subtitle = self:getProgressText(data),
            progress_max = getTotal(data),
            -- A tap anywhere dismisses this dialog: ask first, so a stray one doesn't cancel the job.
            dismiss_text = _("Cancel this operation?"),
            dismiss_callback = function()
                -- Already being closed, and it does not refresh the area it leaves by itself.
                self.widget = nil
                UIManager:setDirty(nil, "ui")
                self:onCancellationRequested()
            end
        }
        self.widget_type = 'progress'
        -- NOTE: Not `UIManager:show(widget)`, which would not request any screen refresh for it.
        self.widget:show()
    else
        self.widget = InfoMessage:new {
            modal = false,
            text = self.title or _("Processing..."),
            dismissable = true,
        }
        overrideInfoMessageDismissHandler(self.widget, function()
            self.widget = nil
            self:onCancellationRequested()
        end)
        self.widget_type = 'info'
        UIManager:show(self.widget)
    end
end

--- @private
--- @return string
function BasicJobDialog:getProgressText(data)
    return self.format_progress and self.format_progress(data)
        or (getDone(data) or 0) .. " / " .. getTotal(data)
end

--- @private
function BasicJobDialog:updateProgressbar(data)
    local widget = self.widget
    local done, total = getDone(data), getTotal(data)
    if not done or not total then return end

    local text = self:getProgressText(data)
    local percentage = math.min(done / total, 1)
    if widget.progress_bar.percentage == percentage and widget.subtitle == text then
        return
    end

    widget.progress_bar:setPercentage(percentage)
    -- ProgressbarDialog can't change its subtitle, so reach for it: frame > group > { title, subtitle, bar }
    local group = widget[1][1]
    group[2]:setText(text)
    group:resetLayout()
    widget.subtitle = text

    UIManager:setDirty(widget, function()
        return "ui", widget[1].dimen
    end)
end

function BasicJobDialog:updateWidget(data)
    if not self.widget then return end

    if self.cancellation_requested then return end

    if self.widget_type == 'progress' then
        self:updateProgressbar(data)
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
end

function BasicJobDialog:onJobFinished(state)
    self:closeWidget()

    if state.type == 'SUCCESS' then
        if state.body and type(state.body) == 'table' then
            -- Collect final errors if any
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

    UIManager:nextTick(self.updateProgress, self)
end

--- @private
function BasicJobDialog:onDismiss()
    if self.dismiss_callback ~= nil then
        self.dismiss_callback()
    end
end

return BasicJobDialog
