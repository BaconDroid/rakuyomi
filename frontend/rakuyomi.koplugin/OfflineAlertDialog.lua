local ConfirmBox = require("ui/widget/confirmbox")
local CheckButton = require("ui/widget/checkbutton")
local UIManager = require("ui/uimanager")
local NetworkMgr = require("ui/network/manager")
local logger = require("logger")
local _ = require("gettext+")
local beforeWifi = require("utils/beforeWifi")

local OfflineAlertDialog = {}

local SETTINGS_KEY = "rakuyomi_offline_alert_do_not_show_again"

function OfflineAlertDialog:showIfOffline(if_online_callback)
  beforeWifi(function()
    self:_showIfOffline(if_online_callback)
  end)
end

function OfflineAlertDialog:_showIfOffline(if_online_callback)
  if NetworkMgr:isConnected() then
    if if_online_callback ~= nil then
      if_online_callback()
    end

    return
  end

  if G_reader_settings:isTrue(SETTINGS_KEY) then
    logger.info("OfflineAlertDialog:showIfOffline() - Dialog skipped due to user preference")

    return
  end

  logger.info("OfflineAlertDialog:showIfOffline() - Showing offline alert dialog")

  local message =
      _("You appear to be offline") .. ". " .. _("Some features may be limited") .. ".\n\n" ..
      _("• You can still read any downloaded manga chapters") .. "\n" ..
      _("• Your library content will be available") .. "\n" ..
      _("• New content and updates require a connection")

  local do_not_show_again = false

  local dialog = ConfirmBox:new {
    icon = "notice-warning",
    text = message,
    cancel_text = _("Close"),
    no_ok_button = true,
    cancel_callback = function()
      if do_not_show_again then
        G_reader_settings:saveSetting(SETTINGS_KEY, true)
      end
    end,
  }

  local check_button = CheckButton:new {
    text = _("Do not show this message again"),
    callback = function()
      do_not_show_again = not do_not_show_again
    end,
    parent = dialog,
  }
  dialog:addWidget(check_button)

  UIManager:show(dialog)
end

return OfflineAlertDialog
