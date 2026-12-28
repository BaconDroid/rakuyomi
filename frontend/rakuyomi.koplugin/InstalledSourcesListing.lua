local UIManager = require("ui/uimanager")
local ConfirmBox = require("ui/widget/confirmbox")
local Trapper = require("ui/trapper")
local _ = require("gettext+")

local AvailableSourcesListing = require("AvailableSourcesListing")
local Backend = require("Backend")
local Listing = require("widgets/Listing")
local ErrorDialog = require("ErrorDialog")
local SourceSettings = require("SourceSettings")
local formatSourceInformation = require("utils/formatSourceInformation")

--- @class InstalledSourcesListing: { [any]: any }
--- @field installed_sources SourceInformation[]
--- @field on_return_callback fun(): nil
local InstalledSourcesListing = Listing:extend {
  name = "installed_sources_listing",
  title = _("Installed sources"),
  with_context_menu = true,

  installed_sources = nil,
}

function InstalledSourcesListing:init()
  self.installed_sources = self.installed_sources or {}
  self.title_bar_left_icon = "plus"
  self.onLeftButtonTap = function()
    self:openAvailableSourcesListing()
  end

  self:initMenu(true)
  self.paths = { 0 }
end

--- Updates the menu item contents with the sources information
--- @private
function InstalledSourcesListing:updateItems()
  self:updateListingItems(
    self:generateItemTableFromInstalledSources(self.installed_sources),
    self:generateEmptyViewItemTable()
  )
end

--- Generates the item table for displaying the search results.
--- @private
--- @param installed_sources SourceInformation[]
--- @return table
function InstalledSourcesListing:generateItemTableFromInstalledSources(installed_sources)
  local item_table = {}
  for __,source_information in ipairs(installed_sources) do
    local text, post_text = formatSourceInformation(source_information)

    table.insert(item_table, {
      source_information = source_information,
      text = text,
      post_text = post_text,
    })
  end

  return item_table
end

--- @private
function InstalledSourcesListing:generateEmptyViewItemTable()
  return Listing.emptyItemTable(
    _("No installed sources found") .. ". " .. _("Try installing some by tapping") ..
    _("the top-left button to list the available sources.")
  )
end

--- @private
function InstalledSourcesListing:onPrimaryMenuChoice(item)
  --- @type SourceInformation
  local source_information = item.source_information

  local on_return_callback = function()
    self:fetchAndShow(self.on_return_callback)
  end

  SourceSettings:fetchAndShow(source_information.id, on_return_callback)

  UIManager:close(self)
end

--- @private
function InstalledSourcesListing:onContextMenuChoice(item)
  --- @type SourceInformation
  local source_information = item.source_information

  UIManager:show(ConfirmBox:new {
    text = _("Do you want to remove the") .. " \"" .. source_information.name .. "\" " .. _("source?"),
    ok_text = _("Remove"),
    ok_callback = function()
      local response = Backend.uninstallSource(source_information.id)

      if ErrorDialog:showIfError(response) then return end

      local response_s = Backend.listInstalledSources()

      if ErrorDialog:showIfError(response_s) then return end

      self.installed_sources = response_s.body

      self:updateItems()
    end
  })
end

--- @private
function InstalledSourcesListing:openAvailableSourcesListing()
  Trapper:wrap(function()
    local onReturnCallback = function()
      self:fetchAndShow(self.on_return_callback)
    end

    AvailableSourcesListing:fetchAndShow(onReturnCallback)

    UIManager:close(self)
  end)
end

--- Fetches and shows the installed sources.
--- @param onReturnCallback fun(): nil
function InstalledSourcesListing:fetchAndShow(onReturnCallback)
  local page = self.page
  Listing.fetchAndShow(InstalledSourcesListing, Backend.listInstalledSources, function(body)
    return { installed_sources = body, page = page }
  end, onReturnCallback, "installed_sources_listing_shown")
end

return InstalledSourcesListing
