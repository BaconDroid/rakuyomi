local Menu = require("widgets/Menu")
local MenuCustom = require("patch/MenuCustom")
local MenuItemCover = require("patch/MenuItemCover")
local MenuItemGrid = require("patch/MenuItemGrid")

local MenuListing = {}

function MenuListing.updateItems(self, mode, has_items)
  if has_items then
    self.multilines_show_more_text = false
    self.single_line = true
    self.items_per_page = nil
  else
    self.multilines_show_more_text = true
    self.single_line = false
    self.items_per_page = 1
  end

  local MenuItemChoice = MenuItemCover
  if mode == "grid" then
    MenuItemChoice = MenuItemGrid
    self.grid_columns = G_reader_settings:readSetting("rakuyomi_grid_columns") or 3
  else
    self.grid_columns = nil
  end

  if mode ~= "base" then
    MenuCustom.updateItems(self, MenuItemChoice)
  else
    Menu.updateItems(self)
  end
end

function MenuListing.recalculateDimen(self, mode, flag)
  if mode ~= "base" then
    MenuCustom._recalculateDimen(self, flag)
  else
    Menu._recalculateDimen(self, flag)
  end
end

return MenuListing
