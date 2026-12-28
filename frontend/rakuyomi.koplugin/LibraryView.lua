-- FIXME make class names have _some_ kind of logic
local ConfirmBox = require("ui/widget/confirmbox")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local Screen = require("device").screen
local Trapper = require("ui/trapper")
local _ = require("gettext+")
local Icons = require("Icons")
local ButtonDialog = require("ui/widget/buttondialog")
local InstalledSourcesListing = require("InstalledSourcesListing")
local SourceListsListing = require("SourceListsListing")
local LanguagesListing = require("LanguagesListing")
local IconButton = require("ui/widget/iconbutton")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local Button = require("ui/widget/button")
local Font = require("ui/font")
local InfoMessage = require("ui/widget/infomessage")
local addToPlaylist = require("handlers/addToPlaylist")
local setReadingStatus = require("handlers/setReadingStatus")
local NetworkMgr = require("ui/network/manager")
local logger = require("logger")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local ChapterListing = require("ChapterListing")
local MangaSearchResults = require("MangaSearchResults")
local Menu = require("widgets/Menu")
local Settings = require("Settings")
local TrackingSettings = require("TrackingSettings")
local TrackingMenu = require("TrackingMenu")
local Testing = require("testing")
local TaskManagerView = require("TaskManagerView")
local UpdateChecker = require("UpdateChecker")
local calcLastReadText = require("utils/calcLastReadText")
local findEntries = require("utils/findEntries")
local findLastRead = require("utils/findLastRead")
local getChapterDisplayName = require("utils/getChapterDisplayName")
local filterChaptersByLang = require("utils/filterChaptersByLang")
local md5 = require("ffi/sha2").md5
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local NotificationView = require("NotificationView")
local CookieSyncView = require("CookieSyncView")
local RadioButtonWidget = require("ui/widget/radiobuttonwidget")
local util = require("util")

local LoadingDialog = require("LoadingDialog")
local Listing = require("widgets/Listing")
local MangaInfoWidget = require("MangaInfoWidget")
local CheckboxDialog = require("CheckboxDialog")
local titleBarTextButtonHeight = require("widgets/TitleBarButtonHeight")

local RefreshLibrary = require("jobs/RefreshLibrary")
local BasicJobDialog = require("BasicJobDialog")

local MenuItemCover = require("patch/MenuItemCover")
local MenuItemGrid = require("patch/MenuItemGrid")
local MenuCustom = require("patch/MenuCustom")
local PlaylistDialog = require("PlaylistDialog")
local formatBytes = require("utils/formatBytes")
local closeThen = require("utils/closeThen")

local DGENERIC_ICON_SIZE = G_defaults:readSetting("DGENERIC_ICON_SIZE")
local SMALL_FONT_FACE = Font:getFace("smallffont")
local LibraryView = MenuCustom:extend {
  name = "library_view",
  is_enable_shortcut = false,
  is_popout = false,
  title = _("Library"),
  with_context_menu = true,

  -- list of mangas in your library
  mangas = nil,
}

function LibraryView:init()
  self.mangas = self.mangas or {}
  self.title_bar_left_icon = "appbar.menu"
  self.onLeftButtonTap = function()
    self:openMenu()
  end
  self.width = Screen:getWidth()
  self.height = Screen:getHeight()

  if self.current_playlist then
    self.title = self.current_playlist.name
  end
  local page = self.page
  Menu.init(self)
  MenuCustom.init(self)
  self.page = page

  self.mangas_raw = self.mangas
  self.favorite_search_keyword = nil
  self.active_status_filter = G_reader_settings:readSetting("rakuyomi_status_filter", {})
  self.count_notify = 0

  self:patchTitleBar(0)
  self:fetchCountNotification()

  -- fix bottom bar size
  self:updateItems()
end

--- @private
--- @param no_exit boolean
function LibraryView:onClose(no_exit)
  MenuCustom.onClose(self)

  if no_exit then
    return
  end

  -- if close from playlist view, do not stop server
  if self.current_playlist ~= nil then
    return
  end

  local delay = G_reader_settings:readSetting("rakuyomi_auto_kill_server_delay", "disabled")
  if delay == "immediate" then
    logger.info("Cleaning up server...")
    Backend.cleanup()
  elseif delay ~= "disabled" then
    local seconds = tonumber(delay)
    if seconds and seconds > 0 then
      self:scheduleServerKill(seconds)
    end
  end
end

function LibraryView:onReturn()
  self:onClose(false)
end

function LibraryView:returnCallback()
  local self_ref = self
  return function()
    self_ref:fetchAndShow(self_ref.current_playlist, nil, { hideTopClose = self_ref.hide_top_close })
  end
end

--- Schedule server kill after delay (cancelled if library view reopens)
function LibraryView:scheduleServerKill(seconds)
  -- Cancel any existing timer
  if LibraryView._kill_server_timer then
    UIManager:unschedule(LibraryView._kill_server_timer)
    LibraryView._kill_server_timer = nil
  end
  logger.info("Server will be killed in " .. seconds .. " seconds")
  local function kill_server()
    LibraryView._kill_server_timer = nil
    logger.info("Killing server...")
    Backend.cleanup()
  end
  LibraryView._kill_server_timer = kill_server
  UIManager:scheduleIn(seconds, kill_server)
end

--- Cancel scheduled server kill (called when library view reopens)
function LibraryView:cancelServerKill()
  if LibraryView._kill_server_timer then
    UIManager:unschedule(LibraryView._kill_server_timer)
    LibraryView._kill_server_timer = nil
  end
end

--- @private
--- @param cleanup boolean|nil
function LibraryView:fetchMangas(cleanup)
  local response
  if self.current_playlist then
    response = Backend.getMangasInPlaylist(self.current_playlist.id)
  else
    local status_filter = self.active_status_filter
      or G_reader_settings:readSetting("rakuyomi_status_filter", {})
    if #status_filter > 0 then
      response = Backend.getMangasByStatus(status_filter)
    else
      response = Backend.getMangasInLibrary()
    end
  end

  if response.type == 'ERROR' then
    ErrorDialog:show(response.message, cleanup and function()
      Backend.cleanup()
      Backend.initialize()
    end or nil)
    return nil
  end

  return response.body
end

--- @private
--- @return LibraryViewMode
function LibraryView:getLibraryViewMode()
  return self.library_view_mode
end

--- @private
function LibraryView:fetchCountNotification()
  local response = Backend.getCountNotification()
  if ErrorDialog:showIfError(response) then return end

  local count_notify = response.body
  self.count_notify = count_notify
  self:patchTitleBar(count_notify)

  UIManager:setDirty(self.show_parent, "ui", self.dimen)
end

--- @private
--- @param count_notify number
function LibraryView:patchTitleBar(count_notify)
  -- custom
  local left_icon_size_ratio = self.title_bar.left_icon_size_ratio
  local right_icon_size_ratio = self.title_bar.right_icon_size_ratio
  local right_icon_rotation_angle = self.title_bar.right_icon_rotation_angle

  local left_icon_size = Screen:scaleBySize(DGENERIC_ICON_SIZE * left_icon_size_ratio)
  local right_icon_size = Screen:scaleBySize(DGENERIC_ICON_SIZE * right_icon_size_ratio)
  local button_padding = Screen:scaleBySize(11)

  local status_filter_count = (self.active_status_filter and #self.active_status_filter) or 0

  -- HorizontalGroup defaults to align="center", which would push a shorter child down by
  -- (tallest_child - own_height) / 2 and eat back into the margin we just carved out above.
  -- "top" pins every child to y = 0; the IconButtons are the tallest members, so they were
  -- already at y = 0 and do not move.
  self.title_bar.left_button = HorizontalGroup:new {
    align = "top",
    IconButton:new {
      icon = "appbar.settings",
      icon_rotation_angle = self.left_icon_rotation_angle,
      width = left_icon_size,
      height = left_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = self.title_bar.left_icon_tap_callback,
      hold_callback = self.title_bar.left_icon_hold_callback,
      allow_flash = self.title_bar.left_icon_allow_flash,
      show_parent = self.title_bar.show_parent,
    },
    IconButton:new {
      icon = "appbar.search",
      width = left_icon_size,
      height = left_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = function()
        self:openSearchMangasDialog()
      end,
      allow_flash = self.title_bar.left_icon_allow_flash,
      show_parent = self.title_bar.show_parent,
    },
    -- NOTE: `face` is not a Button field (Button builds its label from text_font_face /
    -- text_font_size), and `padding_bottom` is ignored by Button. The explicit
    -- `height` (via titleBarTextButtonHeight) is what pins the frame above the
    -- bottom line; the label box is then vertically centered inside the same
    -- band the icons occupy, so the glyphs stay aligned with them.
    Button:new {
      text = status_filter_count > 0 and (Icons.FA_FILTER .. status_filter_count) or Icons.FA_FILTER,
      face = SMALL_FONT_FACE,
      bordersize = 0,
      -- A playlist view always lists the playlist, whatever the saved filter
      -- says, so offering the filter there would only change the library.
      enabled = self.current_playlist == nil,
      height = titleBarTextButtonHeight(self.title_bar, left_icon_size, button_padding),
      padding = button_padding,
      text_font_bold = false,
      callback = function()
        self:openStatusFilterDialog()
      end
    },
    Button:new {
      text = Icons.FA_BELL .. count_notify,
      face = SMALL_FONT_FACE,
      bordersize = 0,
      enabled = true,
      height = titleBarTextButtonHeight(self.title_bar, left_icon_size, button_padding),
      padding = button_padding,
      text_font_bold = false,
      callback = function()
        self:_openTrappedView(NotificationView)
      end
    },
  }

  ---@type boolean
  local hide_top_close = self.hide_top_close or false
  local right_widgets = {
    HorizontalSpan:new {
      width = Screen:getWidth() - button_padding - right_icon_size - button_padding * 2 - right_icon_size - button_padding * 2 - (not hide_top_close and (right_icon_size + button_padding) or 0),
    },
    IconButton:new {
      icon = "align.center",
      width = right_icon_size,
      height = right_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = function()
        Trapper:wrap(function()
          local response = Backend.getSettings()
          if ErrorDialog:showIfError(response) then return end

          local settings = response.body

          local key = "library_sorting_mode"
          local tuple = findEntries(Settings.setting_value_definitions, key)

          local radio_buttons = {}
          for __, option in ipairs(tuple.options) do
            table.insert(radio_buttons, {
              {
                text = option.label,
                provider = option.value,
                checked = settings[key] == option.value,
              },
            })
          end

          local dialog
          dialog = RadioButtonWidget:new {
            title_text = tuple.title,
            radio_buttons = radio_buttons,
            callback = function(radio)
              UIManager:close(dialog)

              settings[key] = radio.provider

              local response_s = Backend.setSettings(settings)
              if ErrorDialog:showIfError(response_s) then return end

              local mangas = self:fetchMangas()
              if not mangas then
                return
              end

              self.mangas_raw = mangas
              self.favorite_search_keyword = nil
              self.mangas = mangas

              self:updateItems()

              UIManager:show(dialog)
            end
          }

          UIManager:show(dialog)
        end)
      end
    },
    IconButton:new {
      icon = "column.two",
      width = right_icon_size,
      height = right_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = function()
        self:openPlaylistDialog()
      end,
    },
  }
  if not hide_top_close then
    table.insert(right_widgets, IconButton:new {
      icon = "close",
      icon_rotation_angle = right_icon_rotation_angle,
      width = right_icon_size,
      height = right_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = self.title_bar.right_icon_tap_callback,
      hold_callback = self.title_bar.right_icon_hold_callback,
    })
  end

  self.title_bar.right_button = HorizontalGroup:new(right_widgets)

  --- [1] title
  --- [2] bottom line
  --- [3] left button
  --- [4] right button
  if self.title_bar[3] ~= nil then
    self.title_bar[3] = self.title_bar.left_button
  end
  if self.title_bar[4] ~= nil then
    self.title_bar[4] = self.title_bar.right_button
  end
end

--- @private
function LibraryView:updateItems()
  if #self.mangas > 0 then
    self.item_table = self:generateItemTableFromMangas(self.mangas)
    self.multilines_show_more_text = false
    self.single_line = true
    self.items_per_page = nil
  else
    self.item_table = Listing.emptyItemTable(
      _("No mangas found in library") .. ". " .. _("Try adding some by holding their name on the search results!")
    )
    self.multilines_show_more_text = true
    self.single_line = false
    self.items_per_page = 1
  end

  local mode = self:getLibraryViewMode()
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

--- @private
function LibraryView:_recalculateDimen(flag)
  if self:getLibraryViewMode() ~= "base" then
    MenuCustom._recalculateDimen(self, flag)
  else
    Menu._recalculateDimen(self, flag)
  end
end

--- @private
--- @param mangas Manga[]
function LibraryView:generateItemTableFromMangas(mangas)
  local item_table = {}
  local is_cover = self:getLibraryViewMode() == "cover"

  for __, manga in ipairs(mangas) do
    local mandatory_parts = {}

    if is_cover then
      table.insert(mandatory_parts, manga.source.name)
    end

    if manga.last_read then
      local text = calcLastReadText(manga.last_read, self:getLibraryViewMode() ~= "base")
      if not is_cover then
        text = text .. " "
      end
      table.insert(mandatory_parts, text)
    end

    if manga.unread_chapters_count ~= nil and manga.unread_chapters_count > 0 then
      local bell = Icons.FA_BELL
      if is_cover then
        bell = bell .. " "
      end
      table.insert(mandatory_parts, bell .. manga.unread_chapters_count)
    end

    local space = is_cover and "  " .. Icons.DOT .. "  " or ""
    local mandatory = table.concat(mandatory_parts, space)

    table.insert(item_table, {
      manga = manga,
      text = manga.title,
      post_text = self:getLibraryViewMode() == "cover" and mandatory or manga.source.name,
      manga_cover = manga.manga_cover,
      mandatory = self:getLibraryViewMode() ~= "cover" and mandatory or nil,
    })
  end

  return item_table
end

---@class FetchAndShowOptions
---@field playlist any? - Playlist to fetch mangas from
---@field on_after_open function? - Callback to execute after opening the library view
---@param options OpenOptions?
function LibraryView:fetchAndShow(playlist, on_after_open, options)
  local old = self.current_playlist
  self.current_playlist = playlist

  -- Cancel any pending server kill since user is reopening library view
  self:cancelServerKill()

  local settings = Backend.getSettings()

  if settings.type == 'ERROR' then
    ErrorDialog:show(settings.message, function()
      Backend.cleanup()
      Backend.initialize()
    end)

    return
  end

  local mangas = self:fetchMangas(true)
  if not mangas then
    return
  end

  local lv = LibraryView:new {
    mangas = mangas,
    covers_fullscreen = true, -- hint for UIManager:_repaint()
    page = self.page,
    library_view_mode = settings.body.library_view_mode,
    current_playlist = self.current_playlist,
    hide_top_close = options and options.hideTopClose,
  }
  UIManager:show(lv)

  if options and options.focus_manga_id then
    for i, item in ipairs(lv.mangas or {}) do
      if item.id == options.focus_manga_id
          and item.source and item.source.id == options.focus_manga_source_id then
        lv.itemnumber = i
        lv:switchItemTable(nil, nil, i)
        break
      end
    end
  end

  self.current_playlist = old
  if on_after_open then
    on_after_open()
  end

  Testing:emitEvent('library_view_shown')
end

--- @private
function LibraryView:onPrimaryMenuChoice(item)
  Trapper:wrap(function()
    --- @type Manga
    local manga = item.manga

    local tap_action = G_reader_settings:readSetting("rakuyomi_tap_manga_action", "chapter_list")

    if tap_action == "continue_reading" then
      self:_handleContinueReading(manga)
    else
      local onReturnCallback = self:returnCallback()

      if ChapterListing:fetchAndShow(manga, onReturnCallback, true) then
        self:onClose(true)
      end
    end
  end)
end

--- @private
function LibraryView:onContextMenuChoice(item)
  --- @type Manga
  local manga = item.manga
  if manga == nil then
    return
  end
  local dialog_context_menu

  -- most used first, removal last
  local first_row = {
    {
      text = Icons.FA_BOOK .. " " .. _("Continue Reading"),
      callback = function() return closeThen(dialog_context_menu, function() self:_handleContinueReading(manga) end) end,
    },
  }
  local tap_action = G_reader_settings:readSetting("rakuyomi_tap_manga_action", "chapter_list")
  if tap_action == "continue_reading" then
    -- tapping already continues reading, so offer the chapter list here
    table.insert(first_row, {
      text = Icons.FA_LIST .. " " .. _("List chapters"),
      callback = function()
        local onReturnCallback = self:returnCallback()

        Trapper:wrap(function()
          if ChapterListing:fetchAndShow(manga, onReturnCallback, true) then
            self:onClose(true)
          end
        end)
      end
    })
  end

  local context_menu_buttons = {
    first_row,
    {
      {
        text = Icons.INFO .. " " .. _("Details"),
        callback = function() return closeThen(dialog_context_menu, function()
          Trapper:wrap(function()
            local onReturnCallback = self:returnCallback()
            if MangaInfoWidget:fetchAndShow(manga, onReturnCallback) then
              UIManager:close(self)
            end
          end)
        end) end
      },
      {
        text = Icons.REFRESHING .. " " .. _("Refresh"),
        callback = function() return closeThen(dialog_context_menu, function()
          local response = self:_refreshManga(Backend.createCancelId(), manga)

          if response.type == 'ERROR' then
            UIManager:show(InfoMessage:new {
              text = response.message
            })
          else
            UIManager:show(InfoMessage:new {
              text = _("Refreshed manga")
            })
          end

          self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
          UIManager:close(self)
        end) end
      },
    },
    {
      {
        text = Icons.CHECK_ALL .. " " .. _("Mark read"),
        callback = function() return closeThen(dialog_context_menu, function()
          ChapterListing:openMarkDialog(manga, true, function(count)
            manga.unread_chapters_count = count
            self:updateItems()
          end)
        end) end
      },
      {
        text = Icons.CHECK_ALL .. " " .. _("Mark unread"),
        callback = function() return closeThen(dialog_context_menu, function()
          ChapterListing:openMarkDialog(manga, false, function(count)
            manga.unread_chapters_count = count
            self:updateItems()
          end)
        end) end
      },
    },
    {
      {
        text = Icons.SYNC .. " " .. _("Tracking"),
        callback = function() return closeThen(dialog_context_menu, function() TrackingMenu.openTrackingMenu(manga) end) end
      },
      {
        text = Icons.FA_PLUS .. " " .. _("Add to Playlist"),
        callback = function() return closeThen(dialog_context_menu, function() addToPlaylist(manga) end) end,
      },
    },
    {
      {
        text = _("Set reading status"),
        callback = function() return closeThen(dialog_context_menu, function() setReadingStatus(manga) end) end,
      },
      {
        text = Icons.SYNC .. " " .. _("Sync read chapters"),
        callback = function() return closeThen(dialog_context_menu, function()
          ChapterListing:syncReadState(manga, function()
            self:fetchAndShow(self.current_playlist, function()
              UIManager:close(self)
            end, { hideTopClose = self.hide_top_close })
          end)
        end) end,
      },
    },
  }

  if self.current_playlist == nil then
    table.insert(context_menu_buttons, {
      {
        text = Icons.FA_TRASH .. " " .. _("Remove from Library"),
        callback = function() return closeThen(dialog_context_menu, function() self:_handleRemoveFromLibrary(manga) end) end,
      },
    })
  else
    table.insert(context_menu_buttons, {
      {
        text = Icons.FA_TRASH .. " " .. _("Remove from Playlist"),
        callback = function() return closeThen(dialog_context_menu, function() self:_handleRemoveFromPlaylist(manga) end) end,
      },
    })
  end
  dialog_context_menu = ButtonDialog:new {
    title = manga.title .. "\n\n" .. manga.source.name,
    buttons = context_menu_buttons,
  }
  UIManager:show(dialog_context_menu)
end

--- @private
function LibraryView:onSwipe(arg, ges_ev)
  local BD = require("ui/bidi")
  local direction = BD.flipDirectionIfMirroredUILayout(ges_ev.direction)
  if direction == "south" then
    self:refreshAllChapters()
    return
  end

  Menu.onSwipe(self, arg, ges_ev)
end

--- Handles "Continue Reading" action
--- @private
--- @param manga Manga
function LibraryView:_handleContinueReading(manga)
  Trapper:wrap(function()
    local response = LoadingDialog:showAndRun(_("Finding next chapter..."), function()
      return Backend.listCachedChapters(manga.source.id, manga.id)
    end)

    if ErrorDialog:showIfError(response) then return end

    local chapter_results = response.body
    if #chapter_results == 0 then
      ErrorDialog:show(_("No chapters found for this manga."))
      return
    end

    local langs_set = {}
    local langs_list = {}
    for __, chapter in ipairs(chapter_results) do
      local lang = chapter.lang or "unknown"
      if not langs_set[lang] then
        langs_set[lang] = true
        table.insert(langs_list, lang)
      end
    end

    local chapters
    -- Load / initialize language preferences only when it matters (2+ langs)
    if #langs_list >= 2 then
      table.sort(langs_list)

      local key = md5(manga.source.id .. "/" .. manga.id) .. "_lang"
      local langs_selected = LuaSettings:open(DataStorage:getSettingsDir() .. "/rakuyomi_lang.lua"):readSetting(key, {})
      -- If no preferences are set, default to selecting all available languages
      if not langs_selected or #langs_selected == 0 then
        langs_selected = langs_list
      end

      chapters = filterChaptersByLang(chapter_results, langs_selected)
    else
      chapters = chapter_results
    end

    local chapter_to_open = findLastRead(chapters)
    if not chapter_to_open then
      UIManager:show(InfoMessage:new { text = _("Sadly, no next chapter available! :c") })
      return
    end

    local function openContinueReading()
      local response_s = Backend.getSettings()
      if ErrorDialog:showIfError(response_s) then return end

      local settings = response_s.body

      local onReturnCallback = self:returnCallback()
      local temp_listing = ChapterListing:new {
        manga = manga,
        chapter_sorting_mode = settings.chapter_sorting_mode,
        on_return_callback = onReturnCallback,
        covers_fullscreen = true,
        page = self.page,
        preload_count = settings.preload_chapters
      }
      temp_listing.chapters = chapters
      temp_listing:openChapterOnReader(chapter_to_open, nil, function()
        self:onClose(true)
      end)
    end

    if G_reader_settings:isTrue("rakuyomi_skip_resume_confirm") then
      openContinueReading()
    else
      local confirm_dialog
      confirm_dialog = ConfirmBox:new {
        text = _("Resume reading with:") .. "\n" .. getChapterDisplayName(chapter_to_open) .. "?",
        ok_text = _("Read"),
        cancel_text = _("Cancel"),
        ok_callback = function() UIManager:close(confirm_dialog) openContinueReading() end,
        cancel_callback = function() UIManager:close(confirm_dialog) end
      }
      UIManager:show(confirm_dialog)
    end
  end)
end

--- @private
--- @param manga Manga
--- @param suffix string
--- @param remove fun(): table
function LibraryView:_handleRemoveManga(manga, suffix, remove)
  UIManager:show(ConfirmBox:new {
    text = _("Do you want to remove") .. "\" " .. manga.title .. "\" " .. suffix,
    ok_text = _("Remove"),
    ok_callback = function()
      local response = remove()

      if ErrorDialog:showIfError(response) then return end
      self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
      self:onClose(true)
    end
  })
end

--- @private
function LibraryView:_handleRemoveFromLibrary(manga)
  self:_handleRemoveManga(manga, _("from your library?"), function()
    return Backend.removeMangaFromLibrary(manga.source.id, manga.id)
  end)
end

---@private
---@param manga Manga
function LibraryView:_handleRemoveFromPlaylist(manga)
  self:_handleRemoveManga(manga, _("from your playlist?"), function()
    return Backend.removeMangaFromPlaylist(self.current_playlist.id, manga.source.id, manga.id)
  end)
end

--- @private
function LibraryView:_syncDatabase(dialog, title, migrate, replace, success_message)
  local response = LoadingDialog:showAndRun(
    title,
    function() return Backend.syncDatabase(migrate, replace) end
  )

  if ErrorDialog:showIfError(response) then return end

  UIManager:show(InfoMessage:new {
    text = success_message
  })

  UIManager:close(self)
  UIManager:close(dialog)
  self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
end

--- @private
function LibraryView:openMenu()
  local dialog

  local buttons = {
    {
      {
        text = Icons.FA_MAGNIFYING_GLASS .. " " .. _("Search for mangas"),
        callback = function() return closeThen(dialog, function() self:openSearchMangasDialog() end) end
      },
    },
    {
      {
        text = "\u{E644}" .. " " .. _("Search favorites"),
        callback = function() return closeThen(dialog, function() self:openSearchFavoritesDialog() end) end
      }
    },
    {
      {
        text = Icons.FA_CLEANER .. " " .. _("Cleaner chapters"),
        callback = function() return closeThen(dialog, function() self:openCleanerDialog() end) end
      },
      {
        text = Icons.FA_LIST .. " " .. _("Playlists"),
        callback = function() return closeThen(dialog, function() self:openPlaylistDialog() end) end
      },
    },
    {
      {
        text = Icons.REFRESHING .. " " .. _("Refresh mangas"),
        callback = function() return closeThen(dialog, function() self:refreshAllChapters() end) end
      },
      {
        text = Icons.REFRESHING .. " " .. _("Refresh details"),
        callback = function() return closeThen(dialog, function() self:refreshAllDetails() end) end
      },
    },
    {
      {
        text = Icons.FA_PLUG .. " " .. _("Manage sources"),
        callback = function() return closeThen(dialog, function() self:openInstalledSourcesListing() end) end
      },
      {
        text = Icons.REPO .. " " .. _("Source lists"),
        callback = function() return closeThen(dialog, function()
          local onReturnCallback = self:returnCallback()
          SourceListsListing:fetchAndShow(onReturnCallback)
        end) end
      },
      {
        text = Icons.LANG .. " " .. _("Languages"),
        callback = function() return closeThen(dialog, function()
          local onReturnCallback = self:returnCallback()
          LanguagesListing:fetchAndShow(onReturnCallback)
        end) end
      },
    },
    {
      {
        text = Icons.FA_GEAR .. " " .. _("Settings"),
        callback = function() return closeThen(dialog, function() self:openSettings() end) end
      },
      {
        text = Icons.FA_BELL .. " " .. _("Tracking"),
        callback = function() return closeThen(dialog, function() self:openTrackingSettings() end) end
      },
    },
    { {
      text = Icons.SYNC .. " " .. _("Sync Database (Beta)"),
      callback = function()
        Trapper:wrap(function()
          local response = LoadingDialog:showAndRun(
            _("Sync to WebDAV..."),
            function() return Backend.syncDatabase(false, false) end
          )

          if ErrorDialog:showIfError(response) then return end

          if response.body == 'update_required' then
            UIManager:show(ConfirmBox:new {
              text = _("The remote database is newer than the local one.") .. "\n" .. _("Do you want to migrate your local database from the server?") .. "\n\n" .. _("This action cannot be undone."),
              ok_text = _("Migrate"),
              ok_callback = function()
                Trapper:wrap(function()
                  self:_syncDatabase(dialog, _("Migrating database..."), true, false,
                    _("Local database has been migrated from the server!"))
                end)
              end,
              other_buttons = {
                {
                  {
                    text = _("Replace Cloud"),
                    callback = function()
                      Trapper:wrap(function()
                        self:_syncDatabase(dialog, _("Replacing cloud..."), false, true,
                          _("Cloud database has been forcedly replaced with local one!"))
                      end)
                    end,
                  }
                }
              }
            })

            return
          end

          local msg
          if response.body == 'up_to_date' then
            msg = _("Database is already up to date!")
          elseif response.body == 'updated_to_server' then
            msg = _("Database has been synced to the server!")
          elseif response.body == 'updated' then
            msg = _("Local database has been migrated from the server!")
          else
            msg = _("Sync completed!")
          end

          UIManager:show(InfoMessage:new {
            text = msg
          })
        end)
      end
    } },
    {
      {
        text = Icons.SYNC .. " " .. _("Cookie Sync"),
        callback = function() return closeThen(dialog, function() self:openCookieSyncView() end) end
      },
      {
        text = Icons.REFRESHING .. " " .. _("Sync Cookies"),
        enabled_func = function()
          local resp = Backend.getCookieSyncStatus().body
          return resp and resp.paired
        end,
        callback = function() return closeThen(dialog, function() CookieSyncView.syncCookies() end) end
      },
    },
    {
      {
        text = Icons.INFO .. " " .. _("System resources"),
        callback = function() return closeThen(dialog, function()
          Trapper:wrap(function()
            local response = Backend.getSystemStats()

            if ErrorDialog:showIfError(response) then return end

            local s = response.body
            local parts = {}
            table.insert(parts, _("CPU") .. ": " .. s.cpu.model .. "\n"
              .. _("Cores") .. ": " .. s.cpu.cores .. " | "
              .. _("Usage") .. ": " .. string.format("%.1f", s.cpu.usage_percent) .. "%")
            table.insert(parts, _("Memory") .. ": "
              .. formatBytes(s.memory.used_bytes) .. " / " .. formatBytes(s.memory.total_bytes) .. " ("
              .. string.format("%.1f", s.memory.used_bytes / math.max(s.memory.total_bytes, 1) * 100) .. "%)")
            table.insert(parts, _("Storage") .. ": "
              .. formatBytes(s.storage.used_bytes) .. " / " .. formatBytes(s.storage.total_bytes) .. " ("
              .. string.format("%.1f", s.storage.used_bytes / math.max(s.storage.total_bytes, 1) * 100) .. "%)")
            if s.tmpfs then
              table.insert(parts, _("Tmpfs") .. ": "
                .. formatBytes(s.tmpfs.used_bytes) .. " / " .. formatBytes(s.tmpfs.total_bytes) .. " ("
                .. string.format("%.1f", s.tmpfs.used_bytes / math.max(s.tmpfs.total_bytes, 1) * 100) .. "%)")
            elseif s.tmpfs_mount_error then
              table.insert(parts, _("Tmpfs") .. ": " .. _("unavailable") .. "\n"
                .. s.tmpfs_mount_error)
            end
            table.insert(parts, _("Process RSS") .. ": " .. formatBytes(s.process.memory_rss_bytes)
              .. " | " .. _("Virtual") .. ": " .. formatBytes(s.process.memory_virtual_bytes))

            UIManager:show(InfoMessage:new {
              text = table.concat(parts, "\n\n"),
            })
          end)
        end) end
      },
      {
        text = Icons.FA_GAUGE .. " " .. _("Task manager"),
        callback = function() return closeThen(dialog, function()
          TaskManagerView:fetchAndShow(function()
            self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
          end)
        end) end
      },
      {
        text = Icons.FA_ARROW_UP .. " " .. _("Check for updates"),
        callback = function() return closeThen(dialog, function() UpdateChecker:checkForUpdates() end) end
      },
    },
  }

  dialog = ButtonDialog:new {
    buttons = buttons,
  }

  UIManager:show(dialog)

  Testing:emitEvent('library_view_menu_opened')
end

---@private
function LibraryView:openPlaylistDialog()
  PlaylistDialog:fetchAndShow(function(playlist)
    local need_close = self.current_playlist ~= nil
    LibraryView:fetchAndShow(playlist, function()
      if need_close then
        self:onClose(true)
      end
    end, { hideTopClose = self.hide_top_close })
  end)
end

--- @private
function LibraryView:openSearchMangasDialog()
  local dialog
  dialog = InputDialog:new {
    title = _("Manga search..."),
    input_hint = _("Houseki no Kuni"),
    description = _("Type the manga name to search for"),
    buttons = {
      {
        {
          text = _("Search"),
          is_enter_default = false,
          callback = function() UIManager:close(dialog) self:searchMangas(dialog:getInputText()) end,
        },
        {
          text = _("Search") .. "*",
          is_enter_default = true,
          callback = function()
            UIManager:close(dialog)
            self:searchMangas(dialog:getInputText(), G_reader_settings:readSetting(
              "exlucde_source_ids_select_search", {}
            ))
          end,
        },
      },
      {
        {
          text = _("Settings"),
          callback = function()
            self:openSettingsSearchDialog()
          end
        },
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(dialog) end,
        },
      }
    }
  }

  UIManager:show(dialog)
  dialog:onShowKeyboard()
end

--- @private
function LibraryView:openSettingsSearchDialog()
  local response = Backend.listInstalledSources()
  if ErrorDialog:showIfError(response) then return end

  local key = "exlucde_source_ids_select_search"
  local options = {}
  local format_languages = require("utils/formatLanguages")
  for __, source_information in ipairs(response.body) do
    local name = source_information.name
    local languages_text = format_languages(source_information.languages)
    if languages_text then
      name = name .. " (" .. languages_text .. ")"
    end
    table.insert(options, {
      id = source_information.id,
      name = name,
    })
  end

  ---@diagnostic disable-next-line: redundant-parameter
  local dialog = CheckboxDialog:new {
    title = _("Exclude source search for") .. " \"" .. _("Search") .. "*\"",
    current = G_reader_settings:readSetting(key, {}),
    options = options,
    update_callback = function(value)
      G_reader_settings:saveSetting(key, value)
    end
  }

  UIManager:show(dialog)
end

--- @private
function LibraryView:openStatusFilterDialog()
  Trapper:wrap(function()
    local response = Backend.getReadingStatuses()
    if ErrorDialog:showIfError(response) then return end

    local options = {}
    for _, status in ipairs(response.body) do
      table.insert(options, {
        id = status.id,
        name = status.name,
      })
    end

    -- CheckboxDialog mutates its `current` table in place and hands that same
    -- reference to every callback, so the dialog gets a copy and each callback
    -- value gets another one: the live filter may only change once the fetch
    -- actually succeeded, otherwise a failure leaves the new filter active and
    -- persisted while the previous manga list is still on screen.
    local dialog = CheckboxDialog:new {
      title = _("Filter by reading status"),
      current = util.tableDeepCopy(self.active_status_filter),
      options = options,
      update_callback = function(value)
        local applied_status_filter = util.tableDeepCopy(value)
        local previous_status_filter = self.active_status_filter
        self.active_status_filter = applied_status_filter

        local mangas = self:fetchMangas()
        if not mangas then
          self.active_status_filter = previous_status_filter
          return
        end

        G_reader_settings:saveSetting("rakuyomi_status_filter", applied_status_filter)
        self.mangas_raw = mangas
        self.favorite_search_keyword = nil
        self.mangas = mangas

        self:updateItems()
        self:patchTitleBar(self.count_notify)
        UIManager:setDirty(self.show_parent, "ui", self.dimen)
      end,
    }

    UIManager:show(dialog)
  end)
end

--- @private
function LibraryView:openSearchFavoritesDialog()
  local dialog
  dialog = InputDialog:new {
    title = _("Favorite search..."),
    input = self.favorite_search_keyword,
    input_hint = _("Tonikaku Kawaii"),
    description = _("Type the manga name to search for"),
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(dialog) end,
        },
        {
          text = _("Search"),
          is_enter_default = true,
          callback = function()
            UIManager:close(dialog)
            local query = dialog:getInputText()

            query = query and query:match("^%s*(.-)%s*$"):lower()

            local mangas = {}

            if query and query ~= "" then
              for __, manga in ipairs(self.mangas_raw) do
                -- convert manga title to lowercase for comparison
                local title = (manga.title or ""):lower()
                if title:find(query, 1, true) then
                  table.insert(mangas, manga)
                end
              end
            else
              mangas = self.mangas_raw
            end

            self.mangas = mangas
            self.favorite_search_keyword = dialog:getInputText()

            self:updateItems()
          end,
        },
      }
    }
  }

  UIManager:show(dialog)
  dialog:onShowKeyboard()
end

function LibraryView:startCleaner(modeInvalid)
  Trapper:wrap(function()
    local response = LoadingDialog:showAndRun(
      _("Scaning files..."),
      function() return Backend.findOrphanOrReadFiles(modeInvalid) end
    )

    if ErrorDialog:showIfError(response) then return end

    local filenames = response.body.filenames or {}
    local total_size = response.body.total_text

    local confirm = ConfirmBox:new {
      text = string.format(
        _("Found %d files.") .. "\n\n" ..
        _("Total size %s.") .. "\n\n" ..
        _("RendOnly file .cbz and .epub scan."),
        #filenames,
        total_size
      ),
      ok_text = _("Clean"),
      ok_callback = function()
        local ProgressbarDialog = require("ui/widget/progressbardialog")

        local progressbar_dialog = ProgressbarDialog:new {
          title = _("Deleting..."),
          progress_max = #filenames
        }
        UIManager:show(progressbar_dialog)

        local failed = {}
        for i, filename in ipairs(filenames) do
          local response_f = Backend.removeFile(filename)
          if response_f.type == 'ERROR' then
            table.insert(failed, response_f.message)
          end
          progressbar_dialog:reportProgress(i)
          progressbar_dialog:redrawProgressbarIfNeeded()
        end

        progressbar_dialog:close()
        if #failed > 0 then
          ErrorDialog:show(table.concat(failed, "\n"))

          return
        end

        UIManager:show(InfoMessage:new {
          text = string.format(_("Cleaned free %s storage"), total_size)
        })
      end
    }

    UIManager:show(confirm)
  end
  )
end

--- @private
--- @param cancel_id number
--- @param manga Manga
function LibraryView:_refreshManga(cancel_id, manga)
  if not NetworkMgr:isConnected() then
    return { type = 'ERROR', message = _("Cannot refresh while offline") }
  end

  local response = Backend.refreshChapters(cancel_id, manga.source.id, manga.id)
  return response
end

--- @private
function LibraryView:_refreshAll(start, kind, title, success_msg, error_prefix)
  if not NetworkMgr:isConnected() then
    UIManager:show(InfoMessage:new {
      text = _("Cannot refresh while offline"),
    })

    return
  end

  local job = RefreshLibrary:new(start, kind)
  if job then
    self:_runLibraryJob(job, title, success_msg, error_prefix)
  end
end

--- @private
function LibraryView:refreshAllChapters()
  self:_refreshAll(
    Backend.refreshLibraryChaptersJob,
    "chapters",
    _("Refresh mangas..."),
    _("All chapters manga updated!"),
    _("Some manga updates fail:")
  )
end

--- @private
function LibraryView:refreshAllDetails()
  self:_refreshAll(
    Backend.refreshLibraryDetailsJob,
    "details",
    _("Refresh manga details..."),
    _("All manga details refresh!"),
    _("Some manga details refresh fail:")
  )
end

--- @private
function LibraryView:_runLibraryJob(job, title, success_msg, error_prefix)
  Trapper:wrap(function()
    local dialog = BasicJobDialog:new({
      show_parent = self,
      job = job,
      title = title,
      success_message = success_msg,
      error_prefix = error_prefix,
      format_progress = function(data)
        if data and data.type == 'REFRESHING' then
          return _("Progress") .. ": " .. (data.current or 0) .. " / " .. (data.total or #self.mangas_raw)
        end
        return nil
      end,
      dismiss_callback = function()
        self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
        UIManager:close(self)
      end
    })
    dialog:show()
  end)
end

--- @private
function LibraryView:openCleanerDialog()
  local dialog

  dialog = ConfirmBox:new {
    text = _("Cleaner") .. "\n\n" ..
        _("Normal") .. ": " .. _("Find and delete invalid files including files from deleted sources") .. "\n\n" ..
        _("Chapter read done") .. ": " .. _("Find and delete chapters that have been read") .. "\n\n" ..
        _("IMPORTANT: Meta files (bookmark, history) not keep!"),
    ok_text = _("Normal"),
    ok_callback = function()
      self:startCleaner(true)
    end,
    other_buttons = { {
      {
        text = _("Chapter read done"),
        callback = function()
          self:startCleaner(false)
        end
      }
    }
    } }

  UIManager:show(dialog)
end

--- @private
function LibraryView:searchMangas(search_text, exclude)
  Trapper:wrap(function()
    local onReturnCallback = self:returnCallback()

    if MangaSearchResults:searchAndShow(search_text, exclude, onReturnCallback) then
      self:onClose(true)
    end
  end)
end

--- @private
--- @param view { fetchAndShow: fun(self: any, on_return_callback: fun()) }
function LibraryView:_openTrappedView(view)
  Trapper:wrap(function()
    view:fetchAndShow(self:returnCallback())
    self:onClose(true)
  end)
end

--- @private
function LibraryView:openInstalledSourcesListing()
  self:_openTrappedView(InstalledSourcesListing)
end

--- @private
function LibraryView:openSettings()
  self:_openTrappedView(Settings)
end

--- @private
function LibraryView:openTrackingSettings()
  self:_openTrappedView(TrackingSettings)
end

function LibraryView:openCookieSyncView()
  Trapper:wrap(function()
    local playlist = self.current_playlist
    local hide_top = self.hide_top_close
    CookieSyncView:new {
      on_return_callback = function()
        LibraryView:new {}:fetchAndShow(playlist, nil, { hideTopClose = hide_top })
      end,
    }:fetchAndShow()
    self:onClose(true)
  end)
end

return LibraryView
