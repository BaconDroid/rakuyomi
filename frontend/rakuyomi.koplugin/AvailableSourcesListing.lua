local UIManager = require("ui/uimanager")
local Screen = require("device").screen
local Trapper = require("ui/trapper")
local Icons = require("Icons")
local Button = require("ui/widget/button")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local InfoMessage = require("ui/widget/infomessage")
local ConfirmBox = require("ui/widget/confirmbox")
local T = require("ffi/util").template

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local LoadingDialog = require("LoadingDialog")
local Listing = require("widgets/Listing")
local _ = require("gettext+")
local Testing = require("testing")
local CheckboxDialog = require("CheckboxDialog")
local titleBarTextButtonHeight = require("widgets/TitleBarButtonHeight")
local formatSourceInformation = require("utils/formatSourceInformation")
local langNames = require("utils/languageNames")
local retryOnOffline = require("utils/retryOnOffline")
local util = require("util")

local DGENERIC_ICON_SIZE = G_defaults:readSetting("DGENERIC_ICON_SIZE")

local Font = require("ui/font")
local SMALL_FONT_FACE = Font:getFace("smallffont")

local function version_less(a, b)
  local na, nb = tonumber(a), tonumber(b)
  if na ~= nil and nb ~= nil then
    return na < nb
  end

  local function parts(value)
    local result = {}
    for part in tostring(value):gmatch("%d+") do
      result[#result + 1] = tonumber(part)
    end
    return result
  end

  local pa, pb = parts(a), parts(b)
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then
      return x < y
    end
  end
  return false
end

local function source_list_key(url)
  local scheme, host, path = url:match("^([%w+.-]+)://([^/]+)(.*)$")
  if not scheme then
    host, path = url:match("^([^/]+)(.*)$")
  end
  if not host then
    host = url
  end
  host = host:gsub(":%d+$", ""):lower()
  if host == "github.com" or host == "raw.githubusercontent.com" then
    local owner, repo = (path or ""):match("^/([^/]+)/([^/]+)")
    if owner and repo then
      return owner .. "/" .. repo
    end
  end
  return host
end

local function sanitize_selection(current, options, transform)
  local valid = {}
  for __, option in ipairs(options) do
    valid[option.id] = true
  end

  local cleaned = {}
  local seen = {}
  for __, id in ipairs(current or {}) do
    local key = transform(id)
    if valid[key] and not seen[key] then
      seen[key] = true
      cleaned[#cleaned + 1] = key
    end
  end
  return cleaned
end

local AvailableSourcesListing = Listing:extend {
  name = "available_sources_listing",
  title = _("Available sources"),

  available_sources = nil,
  installed_sources = nil,
  settings = nil,
  langs = {},
  langs_selected = {},
  repos = {},
  repos_selected = {},
  filter_group = nil,
  on_return_callback = nil,
}

function AvailableSourcesListing:init()
  self.available_sources = self.available_sources or {}
  self.installed_sources = self.installed_sources or {}

  self:initMenu()
  self.paths = { 0 }

  self:extractAvailableLangs()
  self:extractAvailableRepos()
  self.langs_selected = sanitize_selection(self.langs_selected, self.langs, langNames.normalize)
  self.repos_selected = sanitize_selection(self.repos_selected, self.repos, function(id) return id end)
  self:patchTitleBar()

  self:updateItems()
end

function AvailableSourcesListing:updateItems()
  local available_sources = self:filterAvailableSources()
  self:updateListingItems(
    self:generateItemTableFromInstalledAndAvailableSources(self.installed_sources, available_sources),
    self:generateEmptyViewItemTable()
  )
end

function AvailableSourcesListing:extractAvailableLangs()
  local langs_set = {}
  local langs_list = {}

  for __, lang in ipairs(self.settings.languages or {}) do
    local key = langNames.normalize(lang)
    if not langs_set[key] then
      langs_set[key] = true
      table.insert(langs_list, key)
    end
  end
  for __, source_information in ipairs(self.available_sources) do
    for __, lang in ipairs(source_information.languages) do
      local key = langNames.normalize(lang)
      if not langs_set[key] then
        langs_set[key] = true
        table.insert(langs_list, key)
      end
    end
  end

  self.langs = {}
  for __, lang in ipairs(langs_list) do
    table.insert(self.langs, { id = lang, name = langNames.nameFor(lang) })
  end
  table.sort(self.langs, function(a, b)
    if a.name == b.name then
      return a.id < b.id
    end
    return a.name < b.name
  end)
end

function AvailableSourcesListing:extractAvailableRepos()
  local repos_list = {}
  for __, list in ipairs(self.settings.source_lists or {}) do
    local repo = source_list_key(list.url)
    if repo ~= "" then
      table.insert(repos_list, repo)
    end
  end

  table.sort(repos_list)

  self.repos = {}
  for __, repo in ipairs(repos_list) do
    table.insert(self.repos, { id = repo, name = repo })
  end
end

function AvailableSourcesListing:filterAvailableSources()
  local langs_set = {}
  for __, lang in ipairs(self.langs_selected) do
    langs_set[lang] = true
  end
  local repos_set = {}
  for __, repo in ipairs(self.repos_selected) do
    repos_set[repo] = true
  end

  local filtered = {}
  for __, source_information in ipairs(self.available_sources) do
    local lang_matches = #self.langs_selected == 0 or #source_information.languages == 0
    for __, lang in ipairs(source_information.languages) do
      if langs_set[langNames.normalize(lang)] then
        lang_matches = true
        break
      end
    end
    local repo = source_information.source_of_source or _("Unknown")
    local repo_matches = #self.repos_selected == 0 or repos_set[repo]
    if lang_matches and repo_matches then
      table.insert(filtered, source_information)
    end
  end

  return filtered
end

function AvailableSourcesListing:_showFilterDialog(setting_key, title, options, selected, field)
  local dialog = CheckboxDialog:new {
    title = title,
    current = selected,
    options = options,
    update_callback = function(value)
      self[field] = value
      G_reader_settings:saveSetting(setting_key, value)
      self:updateItems()
      self:patchTitleBar()
      UIManager:setDirty(self.show_parent, "ui", self.dimen)
    end,
  }

  UIManager:show(dialog)
end

function AvailableSourcesListing:showSelectLanguage()
  self:_showFilterDialog("rakuyomi_langs_selected", _("Languages"), self.langs, self.langs_selected, "langs_selected")
end

function AvailableSourcesListing:showSelectRepos()
  self:_showFilterDialog("rakuyomi_repos_selected", _("Repositories"), self.repos, self.repos_selected, "repos_selected")
end

function AvailableSourcesListing:patchTitleBar()
  local outdated_count = #self:findOutdatedSources()
  if #self.langs == 0 and #self.repos == 0 and outdated_count == 0 then
    return
  end

  local left_icon_size_ratio = self.title_bar.left_icon_size_ratio
  local left_icon_size = Screen:scaleBySize(DGENERIC_ICON_SIZE * left_icon_size_ratio)
  local button_padding = Screen:scaleBySize(11)
  local text_button_height = titleBarTextButtonHeight(self.title_bar, left_icon_size, button_padding)

  local buttons = {}
  local function addFilterButton(icon, count, visible, callback)
    if not visible then return end
    buttons[#buttons + 1] = Button:new {
      text = icon .. (count > 0 and " " .. count or ""),
      face = SMALL_FONT_FACE,
      bordersize = 0,
      enabled = true,
      height = text_button_height,
      padding = button_padding,
      text_font_bold = false,
      callback = callback,
    }
  end
  addFilterButton(Icons.LANG, #self.langs_selected, #self.langs > 0, function() self:showSelectLanguage() end)
  addFilterButton(Icons.REPO, #self.repos_selected, #self.repos > 0, function() self:showSelectRepos() end)
  addFilterButton(Icons.FA_ARROW_UP, outdated_count, outdated_count > 0, function() self:updateAllSources() end)

  buttons.align = "top"
  local filter_group = HorizontalGroup:new(buttons)
  if self.filter_group and self.title_bar[3] == self.filter_group then
    self.title_bar[3] = filter_group
  else
    table.insert(self.title_bar, 3, filter_group)
  end
  self.title_bar.left_button = filter_group
  self.filter_group = filter_group
end

function AvailableSourcesListing:makeItem(source_information, installed_info)
  local mandatory
  local callback = nil

  if installed_info then
    if version_less(installed_info.version, source_information.version) then
      mandatory = Icons.FA_ARROW_UP .. " " .. _("Update available!")
      callback = function() self:installSource(source_information) end
    else
      mandatory = Icons.FA_CHECK .. " " .. _("Latest version installed")
    end
  else
    mandatory = Icons.FA_DOWNLOAD .. " " .. _("Installable")
    callback = function() self:installSource(source_information) end
  end

  local text, post_text = formatSourceInformation(source_information)

  return {
    source_information = source_information,
    text = text,
    mandatory = mandatory,
    post_text = post_text,
    callback = callback,
  }
end

function AvailableSourcesListing:generateItemTableFromInstalledAndAvailableSources(installed_sources, available_sources)
  local installed_sources_by_key = {}
  for __, src in ipairs(installed_sources) do
    local key = src.id .. "@" .. (src.source_of_source or "")
    installed_sources_by_key[key] = src
  end

  local items_installed = {}
  local items_available = {}

  for __, source_information in ipairs(available_sources) do
    local key = source_information.id .. "@" .. (source_information.source_of_source or "")
    local installed_info = installed_sources_by_key[key]

    local item = self:makeItem(source_information, installed_info)

    if installed_info then
      table.insert(items_installed, item)
    else
      table.insert(items_available, item)
    end
  end

  local final = {}
  for __, v in ipairs(items_installed) do table.insert(final, v) end
  for __, v in ipairs(items_available) do table.insert(final, v) end

  return final
end

function AvailableSourcesListing:generateEmptyViewItemTable()
  return Listing.emptyItemTable(
    _("No available sources found.") .. " " .. _("Try adding some source lists by looking at our README!")
  )
end

function AvailableSourcesListing:installSource(source_information)
  self:installSourceWithLanguages(source_information, nil)
end

function AvailableSourcesListing:installSourceWithLanguages(source_information, languages)
  Trapper:wrap(function()
    local response = LoadingDialog:showAndRun(
      _("Installing source..."),
      function() return Backend.installSource(source_information.id, source_information.source_of_source, languages) end
    )

    if ErrorDialog:showIfError(response) then return end

    if response.body.type == 'selection_required' then
      self:showLanguageSelection(source_information, response.body)

      return
    end

    self:refreshAfterInstall(source_information)
  end)
end

function AvailableSourcesListing:findOutdatedSources()
  local installed_by_key = {}
  for __, src in ipairs(self.installed_sources or {}) do
    installed_by_key[src.id .. "@" .. (src.source_of_source or "")] = src
  end

  local outdated, seen = {}, {}
  for __, src in ipairs(self.available_sources or {}) do
    local key = src.id .. "@" .. (src.source_of_source or "")
    local installed = installed_by_key[key]
    if installed and not seen[key] and version_less(installed.version, src.version) then
      seen[key] = true
      outdated[#outdated + 1] = src
    end
  end
  return outdated
end

function AvailableSourcesListing:updateAllSources()
  Trapper:wrap(function()
    local outdated = self:findOutdatedSources()
    local updated, failed = 0, {}
    local needs_selection = {}
    local function package_of(src)
      return src.id:match("^[^:]+") .. "@" .. (src.source_of_source or "")
    end

    for i, src in ipairs(outdated) do
      if needs_selection[package_of(src)] then
        failed[#failed + 1] = src.name .. ": " .. _("tap it to choose languages")
        goto continue
      end
      local response = LoadingDialog:showAndRun(
        T(_("Updating %1 (%2/%3)..."), src.name, i, #outdated),
        function() return Backend.installSource(src.id, src.source_of_source, nil) end
      )

      if response.type == 'ERROR' then
        failed[#failed + 1] = src.name .. ": " .. tostring(response.message)
      elseif response.body.type == 'selection_required' then
        needs_selection[package_of(src)] = true
        failed[#failed + 1] = src.name .. ": " .. _("tap it to choose languages")
      else
        updated = updated + 1
      end
      ::continue::
    end

    local text = T(_("Updated %1 of %2 sources."), updated, #outdated)
    if #failed > 0 then
      text = text .. "\n\n" .. _("Not updated:") .. "\n" .. table.concat(failed, "\n")
    end
    self:refreshInstalledSources(text)
  end)
end

function AvailableSourcesListing:refreshInstalledSources(summary)
  local response = Backend.listInstalledSources()
  if response.type ~= 'ERROR' then
    self.installed_sources = response.body
    self:patchTitleBar()
    self:updateItems()
    UIManager:show(InfoMessage:new { text = summary })
    return
  end

  UIManager:show(ConfirmBox:new {
    text = summary .. "\n\n" .. _("Could not refresh the source list:") .. "\n" .. tostring(response.message),
    ok_text = _("Retry"),
    ok_callback = function()
      self:refreshInstalledSources(summary)
    end,
  })
end

function AvailableSourcesListing:showLanguageSelection(source_information, outcome)
  local name_counts = {}
  for __, lang in ipairs(outcome.languages) do
    local display = langNames.nameFor(lang)
    name_counts[display] = (name_counts[display] or 0) + 1
  end

  local options = {}
  for __, lang in ipairs(outcome.languages) do
    local display = langNames.nameFor(lang)
    if name_counts[display] > 1 then
      display = display .. " (" .. lang .. ")"
    end
    table.insert(options, {
      id = lang,
      name = display,
    })
  end

  local outcome_ids = {}
  for __, lang in ipairs(outcome.languages) do
    local key = langNames.normalize(lang)
    outcome_ids[key] = outcome_ids[key] or {}
    table.insert(outcome_ids[key], lang)
  end

  local current = {}
  local current_set = {}
  if source_information.languages then
    for __, lang in ipairs(source_information.languages) do
      for __, outcome_lang in ipairs(outcome_ids[langNames.normalize(lang)] or {}) do
        if not current_set[outcome_lang] then
          current_set[outcome_lang] = true
          table.insert(current, outcome_lang)
        end
      end
    end
  end
  if #current == 0 then
    current = util.tableDeepCopy(outcome.languages)
  end

  local selected = current
  local dialog = CheckboxDialog:new {
    title = _("Select languages to install") .. ": " .. outcome.name,
    current = current,
    options = options,
    update_callback = function(value)
      selected = value
    end,
    dismiss_callback = function()
      if #selected == 0 then
        self:showLanguageSelection(source_information, outcome)

        return
      end
      self:installSourceWithLanguages(source_information, selected)
    end,
  }

  UIManager:show(dialog)
end

function AvailableSourcesListing:refreshAfterInstall(source_information)
  local installed_sources_response = Backend.listInstalledSources()
  if ErrorDialog:showIfError(installed_sources_response) then return end

  self.installed_sources = installed_sources_response.body
  self:patchTitleBar()

  Testing:emitEvent("source_installed", {
    source = source_information
  })

  self:updateItems()
end

function AvailableSourcesListing:fetchAndShow(onReturnCallback, retried)
  Trapper:wrap(function()
    local installed_sources_response = Backend.listInstalledSources()
    if ErrorDialog:showIfError(installed_sources_response) then return end

    local installed_sources = installed_sources_response.body

    local available_sources_response = LoadingDialog:showAndRun("Fetching available sources...", function()
      return Backend.listAvailableSources()
    end)

    if available_sources_response.type == 'ERROR' then
      retryOnOffline(available_sources_response, retried, function()
        self:fetchAndShow(onReturnCallback, true)
      end)

      return
    end

    local available_sources = available_sources_response.body

    local settings_response = Backend.getSettings()
    if ErrorDialog:showIfError(settings_response) then return end
    local settings = settings_response.body

    local ui = AvailableSourcesListing:new {
      installed_sources = installed_sources,
      available_sources = available_sources,
      settings = settings,
      langs_selected = G_reader_settings:readSetting("rakuyomi_langs_selected", {}),
      repos_selected = G_reader_settings:readSetting("rakuyomi_repos_selected", {}),
      on_return_callback = onReturnCallback,
      covers_fullscreen = true,
    }
    UIManager:show(ui)

    Testing:emitEvent("available_sources_listing_shown")
  end)
end

return AvailableSourcesListing
