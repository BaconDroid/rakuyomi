local ButtonDialog = require("ui/widget/buttondialog")
local Screen = require("device").screen
local UIManager = require("ui/uimanager")
local _ = require("gettext+")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local Menu = require("widgets/Menu")
local Testing = require("testing")

--- @class Listing: { [any]: any }
--- @field on_return_callback fun(): nil
local Listing = Menu:extend {
  is_enable_shortcut = false,
  is_popout = false,
  on_return_callback = nil,
}

--- @param preserve_page boolean|nil
function Listing:initMenu(preserve_page)
  self.width = Screen:getWidth()
  self.height = Screen:getHeight()
  local page = self.page
  Menu.init(self)
  if preserve_page then
    self.page = page
  end
end

function Listing:onClose(call_return)
  UIManager:close(self)
  if self.on_return_callback and call_return ~= false then
    self.on_return_callback()
  end
end

function Listing:onReturn()
  table.remove(self.paths)
  self:onClose()
end

--- @param item_table table
--- @param empty_item_table table
function Listing:updateListingItems(item_table, empty_item_table)
  if #item_table > 0 then
    self.item_table = item_table
    self.multilines_show_more_text = false
    self.items_per_page = nil
    self.single_line = true
  else
    self.item_table = empty_item_table
    self.multilines_show_more_text = true
    self.items_per_page = 1
    self.single_line = false
  end

  Menu.updateItems(self)
end

--- @param text string
--- @return table
function Listing.emptyItemTable(text)
  return {
    {
      text = text,
      dim = true,
      select_enabled = false,
    }
  }
end

--- @param self table
--- @param on_error (fun()|nil)
function Listing.persistSettings(self, on_error)
  local response = Backend.setSettings(self.settings)
  if response.type == 'ERROR' then
    if on_error then
      on_error()
    end
    ErrorDialog:show(response.message)

    return
  end

  self:updateItems()
end

--- @param title string
--- @param on_remove fun()
function Listing.showRemoveDialog(title, on_remove)
  local dialog
  dialog = ButtonDialog:new {
    title = title,
    buttons = {
      {
        {
          text = _("Remove"),
          callback = function() UIManager:close(dialog) on_remove() end
        },
        {
          text = _("Cancel"),
          callback = function() UIManager:close(dialog) end
        }
      }
    }
  }
  UIManager:show(dialog)
end

--- @param class table
--- @param fetch fun(): table
--- @param build_fields fun(body: any): table
--- @param on_return_callback fun(): nil
--- @param event string
function Listing.fetchAndShow(class, fetch, build_fields, on_return_callback, event)
  local response = fetch()
  if ErrorDialog:showIfError(response) then return end

  local fields = build_fields(response.body)
  fields.on_return_callback = on_return_callback
  fields.covers_fullscreen = true
  local ui = class:new(fields)
  UIManager:show(ui)

  Testing:emitEvent(event)
end

return Listing
