local ConfirmBox = require("ui/widget/confirmbox")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local ErrorDialog = require("ErrorDialog")
local _ = require("gettext+")
-- KOReader's own translations, for the buttons its dialogs have as well.
local koreader_gettext = require("gettext")

--- @class BasicJobDialog
--- @field job Job|nil
--- @field show_parent unknown|nil
--- @field cancellation_requested boolean
--- @field dismiss_callback fun()|nil
--- @field title string|nil
--- @field success_message string|nil
--- @field error_prefix string|nil
--- @field cancel_message string|nil Asked before cancelling.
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
    cancel_message = nil,
    format_progress = nil,
    -- Current active widget (InfoMessage or ProgressbarDialog)
    widget = nil,
    widget_type = nil, -- 'info' or 'progress'
    -- The confirmation asked by the InfoMessage, if open (ProgressbarDialog handles its own).
    confirm_box = nil,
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

--- @param data any
--- @return number|nil total The amount of work, or `nil` if it is not known (yet).
local function get_total(data)
    local total = data and (data.total or data.progress_max)
    if type(total) == 'number' and total > 0 then
        return total
    end
end

--- @param data any
--- @return number|nil done Refresh jobs report `current`, chapter downloads report `downloaded`.
local function get_done(data)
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
        local wants_progress = get_total(data) and not self.cancellation_requested
        local is_progress = self.widget_type == 'progress'

        -- Leave the message alone while it is asking for a confirmation.
        if not self.widget or (wants_progress and not is_progress and not self.confirm_box) then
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
    elseif get_total(data) then
        local ProgressbarDialog = require("ui/widget/progressbardialog")
        self.widget = ProgressbarDialog:new {
            title = self.title or _("Processing..."),
            subtitle = self:getProgressText(data),
            progress_max = get_total(data),
            -- A tap anywhere dismisses this dialog: ask first, so a stray one doesn't cancel the job.
            dismiss_text = self:getCancelMessage(),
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
        -- Ask first here as well, instead of closing right away.
        local function confirm_cancellation()
            self:confirmCancellation()
            return true
        end
        self.widget.onTapClose = confirm_cancellation
        self.widget.onAnyKeyPressed = confirm_cancellation
        self.widget_type = 'info'
        UIManager:show(self.widget)
    end
end

--- @private
--- @return string
function BasicJobDialog:getCancelMessage()
    return self.cancel_message or _("Cancel this operation?")
end

--- Same question and buttons as the ones of ProgressbarDialog.
--- @private
function BasicJobDialog:confirmCancellation()
    if self.confirm_box then return end

    self.confirm_box = ConfirmBox:new {
        text = self:getCancelMessage(),
        cancel_text = koreader_gettext("Cancel"),
        cancel_callback = function()
            self.confirm_box = nil
            self:closeWidget()
            self:onCancellationRequested()
        end,
        ok_text = koreader_gettext("Continue"),
        ok_callback = function()
            self.confirm_box = nil
        end,
        dismissable = false,
    }
    UIManager:show(self.confirm_box)
end

--- @private
--- @return string
function BasicJobDialog:getProgressText(data)
    return self.format_progress and self.format_progress(data)
        or (get_done(data) or 0) .. " / " .. get_total(data)
end

--- @private
function BasicJobDialog:updateProgressbar(data)
    local widget = self.widget
    local done, total = get_done(data), get_total(data)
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
    if self.confirm_box then
        UIManager:close(self.confirm_box)
        self.confirm_box = nil
    end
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
    -- It may have finished since the last poll, in which case there is nothing left to cancel.
    local is_pending = self.job:poll().type == 'PENDING'
    self.cancellation_requested = is_pending and self.job:requestCancellation()
    local has_failed = is_pending and not self.cancellation_requested

    UIManager:nextTick(function()
        self:updateProgress()
        if has_failed and not self.is_finished then
            ErrorDialog:show(_("Could not cancel, the operation is still running."))
        end
    end)
end

--- @private
function BasicJobDialog:onDismiss()
    if self.dismiss_callback ~= nil then
        self.dismiss_callback()
    end
end

return BasicJobDialog
