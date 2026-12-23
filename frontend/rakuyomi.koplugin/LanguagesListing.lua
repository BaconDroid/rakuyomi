local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local _ = require("gettext+")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local Listing = require("widgets/Listing")
local shallow_clone = require("utils/shallowClone")

--- @class LanguagesListing: { [any]: any }
--- @field settings Settings
--- @field on_return_callback fun(): nil
local LanguagesListing = Listing:extend {
  name = "languages_listing",
  title = _("Languages"),

  settings = nil,
}

function LanguagesListing:init()
  self.title_bar_left_icon = "plus"
  self.onLeftButtonTap = function()
    self:showAddLanguage()
  end

  self:initMenu()
  self:updateItems()
  self.paths = { 0 }
end

--- Updates the menu item contents with the configured languages.
--- @private
function LanguagesListing:updateItems()
  local languages = self.settings.languages or {}
  self:updateListingItems(self:generateItemTable(languages), self:generateEmptyViewItemTable())
end

--- @private
--- @param languages string[]
--- @return table
function LanguagesListing:generateItemTable(languages)
  local item_table = {}
  for index, language in ipairs(languages) do
    table.insert(item_table, {
      language = language,
      index = index,
      text = language,
    })
  end

  return item_table
end

--- @private
function LanguagesListing:generateEmptyViewItemTable()
  return Listing.emptyItemTable(_("No languages configured.") .. " " .. _("Tap the top-left button to add one."))
end

--- @private
function LanguagesListing:onPrimaryMenuChoice(item)
  Listing.showRemoveDialog(item.language, function()
    self:removeLanguage(item.index)
  end)
end

--- Opens the input dialog to add a new language code.
--- @private
function LanguagesListing:showAddLanguage()
  local input_dialog

  input_dialog = InputDialog:new {
    title = _("Add language"),
    input_hint = _("Language code (e.g. en, vi, ja)"),
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(input_dialog) end,
        },
        {
          text = _("Add"),
          is_enter_default = true,
          callback = function()
            local code = input_dialog:getInputText()
            code = code:match("^%s*(.-)%s*$"):lower()
            UIManager:close(input_dialog)

            if code == '' then
              ErrorDialog:show(_("Please enter a language code."))

              return
            end

            self:addLanguage(code)
          end,
        },
      }
    }
  }

  UIManager:show(input_dialog)
  input_dialog:onShowKeyboard()
end

--- @private
--- @param code string
function LanguagesListing:addLanguage(code)
  local languages = self.settings.languages or {}
  for __, existing in ipairs(languages) do
    if existing == code then
      ErrorDialog:show(_("This language is already in the list."))

      return
    end
  end

  local previous_languages = shallow_clone(languages)

  table.insert(languages, code)
  table.sort(languages)
  self.settings.languages = languages

  self:persist(previous_languages)
end

--- @private
--- @param index number
function LanguagesListing:removeLanguage(index)
  local languages = self.settings.languages or {}

  local previous_languages = shallow_clone(languages)

  table.remove(languages, index)
  self.settings.languages = languages

  self:persist(previous_languages)
end

--- Saves the settings and refreshes the listing.
--- @private
--- @param previous_languages string[]|nil
function LanguagesListing:persist(previous_languages)
  Listing.persistSettings(self, function()
    self.settings.languages = previous_languages
  end)
end

--- Fetches the settings and shows the languages listing.
--- @param onReturnCallback fun(): nil
function LanguagesListing:fetchAndShow(onReturnCallback)
  Listing.fetchAndShow(LanguagesListing, Backend.getSettings, function(body)
    return { settings = body }
  end, onReturnCallback, "languages_listing_shown")
end

return LanguagesListing
