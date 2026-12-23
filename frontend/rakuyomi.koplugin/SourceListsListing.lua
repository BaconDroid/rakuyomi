local ButtonDialog = require("ui/widget/buttondialog")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local _ = require("gettext+")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local Listing = require("widgets/Listing")

--- @class SourceListsListing: { [any]: any }
--- @field settings Settings
--- @field on_return_callback fun(): nil
local SourceListsListing = Listing:extend {
  name = "source_lists_listing",
  title = _("Source lists"),

  settings = nil,
}

--- @type table<string, string>
local SOURCE_LIST_TYPE_LABELS = {
  aidoku = "Aidoku",
  lnreader = "LNReader",
  mangayomi = "MangaYomi",
  keiyoushi = "Keiyoushi",
}

local SOURCE_LIST_TYPES = { "aidoku", "lnreader", "mangayomi", "keiyoushi" }

function SourceListsListing:init()
  self.title_bar_left_icon = "plus"
  self.onLeftButtonTap = function()
    self:showAddSourceList()
  end

  self:initMenu()
  self:updateItems()
  self.paths = { 0 }
end

--- Updates the menu item contents with the source lists information.
--- @private
function SourceListsListing:updateItems()
  local source_lists = self.settings.source_lists or {}
  -- post_text (the list type) is only rendered on single-line items
  self:updateListingItems(self:generateItemTable(source_lists), self:generateEmptyViewItemTable())
end

--- @private
--- @param source_lists SourceList[]
--- @return table
function SourceListsListing:generateItemTable(source_lists)
  local item_table = {}
  for index, source_list in ipairs(source_lists) do
    table.insert(item_table, {
      source_list = source_list,
      index = index,
      text = source_list.url,
      post_text = SOURCE_LIST_TYPE_LABELS[source_list.type] or SOURCE_LIST_TYPE_LABELS.aidoku,
    })
  end

  return item_table
end

--- @private
function SourceListsListing:generateEmptyViewItemTable()
  return Listing.emptyItemTable(_("No source lists configured.") .. " " .. _("Tap the top-left button to add one."))
end

--- @private
function SourceListsListing:onPrimaryMenuChoice(item)
  Listing.showRemoveDialog(item.source_list.url, function()
    self:removeSourceList(item.index)
  end)
end

--- Opens the input dialog to add a new source list.
--- @private
function SourceListsListing:showAddSourceList()
  local input_dialog

  input_dialog = InputDialog:new {
    title = _("Add source list"),
    input_hint = _("URL of the source list (index.json or plugins index)"),
    description = _("For example:") .. "\n\n" ..
        "https://aidoku-community.github.io/sources/index.min.json\n" ..
        "https://github.com/lnreader/lnreader-plugins\n" ..
        "https://kodjodevf.github.io/mangayomi-extensions/index.json\n" ..
        "https://kodjodevf.github.io/mangayomi-extensions/novel_index.json\n" ..
        "https://github.com/keiyoushi/extensions",
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(input_dialog) end,
        },
        {
          text = _("Next"),
          is_enter_default = true,
          callback = function()
            local url = input_dialog:getInputText()
            UIManager:close(input_dialog)

            if url == '' then
              ErrorDialog:show(_("Please enter a source list URL."))

              return
            end

            self:chooseSourceListType(url)
          end,
        },
      }
    }
  }

  UIManager:show(input_dialog)
  input_dialog:onShowKeyboard()
end

--- Lets the user pick the index format of the new source list.
--- @private
--- @param url string
function SourceListsListing:chooseSourceListType(url)
  local dialog_context_menu
  local row = {}
  for _, source_type in ipairs(SOURCE_LIST_TYPES) do
    table.insert(row, {
      text = SOURCE_LIST_TYPE_LABELS[source_type],
      callback = function() UIManager:close(dialog_context_menu) self:addSourceList(url, source_type) end,
    })
  end

  dialog_context_menu = ButtonDialog:new {
    title = url,
    buttons = { row },
  }

  UIManager:show(dialog_context_menu)
end

--- @private
--- @param url string
--- @param source_type "aidoku"|"lnreader"|"mangayomi"|"keiyoushi"
function SourceListsListing:addSourceList(url, source_type)
  self.settings.source_lists = self.settings.source_lists or {}
  table.insert(self.settings.source_lists, {
    url = url,
    type = source_type,
  })

  self:persist()
end

--- @private
--- @param index number
function SourceListsListing:removeSourceList(index)
  table.remove(self.settings.source_lists, index)

  self:persist()
end

function SourceListsListing:persist()
  Listing.persistSettings(self)
end

--- Fetches the settings and shows the source lists.
--- @param onReturnCallback fun(): nil
function SourceListsListing:fetchAndShow(onReturnCallback)
  Listing.fetchAndShow(SourceListsListing, Backend.getSettings, function(body)
    return { settings = body }
  end, onReturnCallback, "source_lists_listing_shown")
end

return SourceListsListing
