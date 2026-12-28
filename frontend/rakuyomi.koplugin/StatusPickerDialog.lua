local CustomDialog = require("CustomDialog")
local DialogMenuItem = require("widgets/DialogMenuItem")
local Geom = require("ui/geometry")
local Device = require("device")
local UIManager = require("ui/uimanager")
local Trapper = require("ui/trapper")
local _ = require("gettext+")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local InfoMessage = require("ui/widget/infomessage")

local Screen = Device.screen

--- @class StatusPickerDialog: CustomDialog
---@diagnostic disable-next-line: redundant-parameter
local StatusPickerDialog = CustomDialog:extend {}

--- @param manga Manga The manga to assign a reading status to.
function StatusPickerDialog:fetchAndShow(manga)
  Trapper:wrap(function()
    local response = Backend.getReadingStatuses()
    if ErrorDialog:showIfError(response) then return end
    StatusPickerDialog:_buildAndShow(response.body, manga)
  end)
end

--- @private
function StatusPickerDialog:_buildAndShow(statuses, manga)
  local current_dialog

  local function on_select_status(status)
    if current_dialog then UIManager:close(current_dialog) end
    Trapper:wrap(function()
      local r = Backend.setMangaStatus(manga.source.id, manga.id, status.id)
      if ErrorDialog:showIfError(r) then return end
      UIManager:show(InfoMessage:new {
        text = _("Status set to") .. " \"" .. status.name .. "\""
      })
    end)
  end

  local options = {}

  if #statuses == 0 then
    table.insert(options, { _type = "empty" })
  else
    for _, s in ipairs(statuses) do
      table.insert(options, { _type = "status", status = s })
    end
  end

  local item_height = Screen:scaleBySize(50)

  ---@diagnostic disable-next-line: undefined-field
  current_dialog = StatusPickerDialog:new {
    title = _("Reading Status"),
    options = options,
    generate = function(option, max_width, _index)
      if option._type == "empty" then
        return DialogMenuItem.emptyText(_("No statuses available."))
      else
        local s = option.status
        local item = DialogMenuItem:new {
          text = s.name,
          width = max_width,
          dimen = Geom:new {
            x = 0, y = 0,
            w = max_width,
            h = item_height,
          },
          on_tap = function() on_select_status(s) end,
        }
        return item
      end
    end,
  }

  UIManager:show(current_dialog)
end

return StatusPickerDialog
