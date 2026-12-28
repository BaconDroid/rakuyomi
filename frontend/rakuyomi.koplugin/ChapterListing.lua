local BD = require("ui/bidi")
local ButtonDialog = require("ui/widget/buttondialog")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local ConfirmBox = require("ui/widget/confirmbox")
local Trapper = require("ui/trapper")
local Screen = require("device").screen
local logger = require("logger")
local LoadingDialog = require("LoadingDialog")
local ffiutil = require("ffi/util")
local _ = require("gettext+")
local IconButton = require("ui/widget/iconbutton")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local Button = require("ui/widget/button")
local md5 = require("ffi/sha2").md5
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local NetworkMgr = require("ui/network/manager")
local lfs = require("libs/libkoreader-lfs")

local Backend = require("Backend")
local DownloadChapter = require("jobs/DownloadChapter")
local DownloadUnreadChapters = require("jobs/DownloadUnreadChapters")
local DownloadSpecificChapters = require("jobs/DownloadSpecificChapters")
local DownloadUnreadChaptersJobDialog = require("DownloadUnreadChaptersJobDialog")
local Icons = require("Icons")
local Menu = require("widgets/Menu")
local Listing = require("widgets/Listing")
local ErrorDialog = require("ErrorDialog")
local MangaReader = require("MangaReader")
local MangaInfoWidget = require("MangaInfoWidget")
local CheckboxDialog = require("CheckboxDialog")
local titleBarTextButtonHeight = require("widgets/TitleBarButtonHeight")
local Testing = require("testing")
local calcLastReadText = require("utils/calcLastReadText")
local filterChaptersByLang = require("utils/filterChaptersByLang")
local findLastRead = require("utils/findLastRead")
local getChapterDisplayName = require("utils/getChapterDisplayName")
local formatErrors = require("utils/formatErrors")
local closeThen = require("utils/closeThen")
local OrderedChapters = require("chapters/orderedChapters")

local TrackingMenu = require("TrackingMenu")
local findNextChapter = require("chapters/findNextChapter")
local findPreviousChapter = require("chapters/findPreviousChapter")

local DGENERIC_ICON_SIZE = G_defaults:readSetting("DGENERIC_ICON_SIZE")
local Font = require("ui/font")
local SMALL_FONT_FACE = Font:getFace("smallffont")

--- @class ChapterListing : { [any]: any }
--- @field manga Manga
--- @field raw_chapters Chapter[]
--- @field chapters Chapter[]
--- @field langs BaseOption[]
--- @field chapter_sorting_mode ChapterSortingMode
--- @field preload_jobs {[string]: DownloadChapter}
local ChapterListing = Listing:extend {
  name = "chapter_listing",
  title = _("Chapter listing"),
  align_baselines = true,

  -- the manga we're listing
  manga = nil,
  -- list of chapters
  raw_chapters = {},
  chapters = {},
  langs = {},
  langs_selected = {},
  chapter_sorting_mode = nil,
  -- callback to be called when pressing the back button
  on_return_callback = nil,
  -- scanlator filtering
  selected_scanlator = nil,
  available_scanlators = {},
  -- keep track of preloads
  preload_count = 0,
  preload_jobs = nil,
}

function ChapterListing:init()
  self.title_bar_left_icon = "appbar.menu"
  self.onLeftButtonTap = function()
    self:openMenu()
  end

  -- `Menu.init` calls `updateItems()` before any chapters have been fetched, so
  -- that pass is skipped and the first real render happens in `updateChapterList`.
  self._chapters_loaded = false
  self:initMenu(true)

  self.paths = { 0 }

  -- we need to do this after updating
  self:updateChapterList()

  self.preload_jobs = {}
end

function ChapterListing:readSettings()
  if self.r_settings == nil then
    self.r_settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/rakuyomi_lang.lua")
  end

  return self.r_settings
end

--- Fetches the cached chapter list from the backend and updates the menu items.
--- @param force boolean|nil fetch again even when chapters are loaded
function ChapterListing:updateChapterList(force)
  self._chapters_loaded = true

  if force or #self.raw_chapters < 1 then
    local response = Backend.listCachedChapters(self.manga.source.id, self.manga.id)

    if response.type == 'ERROR' then
      ErrorDialog:show(response.message)
      if #self.raw_chapters < 1 then
        self:updateItems()

        return
      end
    else
      self.raw_chapters = response.body
      self._refresh_langs_selected = true
    end
  end

  if self._refresh_langs_selected == true then
    local langs_set = {}
    local langs_list = {}
    for __, chapter in ipairs(self.raw_chapters) do
      local lang = chapter.lang or "unknown"
      if not langs_set[lang] then
        langs_set[lang] = true
        table.insert(langs_list, lang)
      end
    end

    -- Load / initialize language preferences only when it matters (2+ langs)
    if #langs_list >= 2 then
      table.sort(langs_list)
      self.langs = {}
      for __, lang in ipairs(langs_list) do
        table.insert(self.langs, { id = lang, name = lang })
      end
      local key = self:hashMangaId() .. "_lang"
      self.langs_selected = self:readSettings():readSetting(key, {})
      -- If no preferences are set, default to selecting all available languages
      if not self.langs_selected or #self.langs_selected == 0 then
        self.langs_selected = langs_list
      end
      self:patchTitleBar(#self.langs_selected)
      UIManager:setDirty(self.show_parent, "ui", self.dimen)
      self.chapters = filterChaptersByLang(self.raw_chapters, self.langs_selected)
    else
      -- Single-language manga: no language UI/filtering needed
      self.langs = {}
      self.langs_selected = {}
      self.chapters = self.raw_chapters
      self:patchTitleBar(0)
    end

    self:extractAvailableScanlators()
    self:loadSavedScanlatorPreference()
    self._refresh_langs_selected = false
  end

  self._item_table_cache = nil
  self:updateItems()
end

function ChapterListing:visibleChapters()
  return self._ordered_chapters or self.chapters
end

--- @private
--- @param count_lang number
function ChapterListing:patchTitleBar(count_lang)
  -- custom
  local left_icon_size_ratio = self.title_bar.left_icon_size_ratio

  local left_icon_size = Screen:scaleBySize(DGENERIC_ICON_SIZE * left_icon_size_ratio)
  local button_padding = Screen:scaleBySize(11)

  self.title_bar.left_button = HorizontalGroup:new {
    align = "top",
    IconButton:new {
      icon = "appbar.menu",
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
      icon = "cre.render.reload",
      width = left_icon_size,
      height = left_icon_size,
      padding = button_padding,
      padding_bottom = button_padding,
      callback = function()
        self:openTrackingMenu()
      end,
      allow_flash = self.title_bar.left_icon_allow_flash,
      show_parent = self.title_bar.show_parent,
    },
  }
  if count_lang >= 2 then
    table.insert(self.title_bar.left_button,
      Button:new {
        text = Icons.LANG .. " " .. count_lang,
        face = SMALL_FONT_FACE,
        bordersize = 0,
        enabled = true,
        height = titleBarTextButtonHeight(self.title_bar, left_icon_size, button_padding),
        padding = button_padding,
        text_font_bold = false,
        callback = function()
          self:showSelectLanguage()
        end
      })
  end

  --- [1] title
  --- [2] bottom line
  --- [3] left button
  --- [4] right button
  if self.title_bar[3] ~= nil then
    self.title_bar[3] = self.title_bar.left_button
  end
end

--- @private
function ChapterListing:hashMangaId()
  ---@type Manga
  local manga = self.manga
  local key = md5(manga.source.id .. "/" .. manga.id)

  return key
end

--- @private
function ChapterListing:showSelectLanguage()
  local key = self:hashMangaId() .. "_lang"
  ---@diagnostic disable-next-line: redundant-parameter
  local dialog = CheckboxDialog:new {
    title = _("Languages"),
    current = self.langs_selected,
    options = self.langs,
    update_callback = function(value)
      self.langs_selected = value
      self._refresh_langs_selected = true
      self:readSettings():saveSetting(key, value)
      self:readSettings():flush()

      self.chapters = filterChaptersByLang(self.raw_chapters, self.langs_selected)
      self:extractAvailableScanlators()
      self:loadSavedScanlatorPreference()
      self:updateItems()

      self:patchTitleBar(#self.langs_selected)
      UIManager:setDirty(self.show_parent, "ui", self.dimen)
    end
  }

  UIManager:show(dialog)
end

-- Load saved scanlator preference from backend
function ChapterListing:loadSavedScanlatorPreference()
  if self._scanlator_loaded then return end
  local response = Backend.getPreferredScanlator(self.manga.source.id, self.manga.id)

  self.selected_scanlator = nil
  self._scanlator_loaded = true

  if response.type == 'SUCCESS' and response.body then
    for __, available_scanlator in ipairs(self.available_scanlators) do
      if available_scanlator == response.body then
        self.selected_scanlator = response.body
        break
      end
    end
  end
end

-- Extract unique scanlators
function ChapterListing:extractAvailableScanlators()
  local scanlators = {}
  local scanlator_set = {}

  for __, chapter in ipairs(self.chapters) do
    local scanlator = chapter.scanlator or _("Unknown")
    if not scanlator_set[scanlator] then
      scanlator_set[scanlator] = true
      table.insert(scanlators, scanlator)
    end
  end

  table.sort(scanlators)

  self.available_scanlators = scanlators
  self._scanlator_loaded = false
end

--- Updates the menu item contents with the chapter information
--- @private
function ChapterListing:updateItems()
  if not self._chapters_loaded then
    self.item_table = Listing.emptyItemTable(
      _("No chapters found") .. ". " .. _("Try swiping down to refresh the chapter list.")
    )
    self.multilines_show_more_text = true
    self.items_per_page = 1
    Menu.updateItems(self)

    return
  end

  if #self.chapters > 0 then
    self:ensureItemTable()
    self.multilines_show_more_text = false
    self.items_per_page = nil
  else
    self.item_table = Listing.emptyItemTable(
      _("No chapters found") .. ". " .. _("Try swiping down to refresh the chapter list.")
    )
    self._item_table_cache = nil
    self.multilines_show_more_text = true
    self.items_per_page = 1
  end

  Menu.updateItems(self)
end

--- @private
--- @param chapter Chapter
function ChapterListing:createChapterItem(chapter)
  local item = ChapterListing.renderChapterItem(chapter, #self.langs >= 2, not self.selected_scanlator)
  item.chapter = chapter
  if self.with_context_menu then
    Menu.decorateItemForContextMenu(item)
  end

  return item
end

--- @private
function ChapterListing:generateItemTableFromChapters()
  local item_table = {}
  local index_by_chapter_id = {}

  for i, chapter in ipairs(self._ordered_chapters) do
    item_table[i] = self:createChapterItem(chapter)
    if chapter.id ~= nil then
      index_by_chapter_id[chapter.id] = i
    end
  end

  self._item_index_by_chapter_id = index_by_chapter_id

  return item_table
end

--- Rebuilds the sorted/filtered item table only when the sort mode, language
--- selection, scanlator filter or chapter data changed.
--- @private
function ChapterListing:ensureItemTable()
  local key = OrderedChapters.cacheKey(
    self.chapter_sorting_mode,
    self.selected_scanlator,
    self.langs_selected
  )
  local cache = self._item_table_cache
  if cache ~= nil
      and self.item_table == cache.item_table
      and cache.key == key
      and cache.source == self.chapters
      and cache.count == #self.chapters
      and cache.show_langs == (#self.langs >= 2) then
    return
  end

  self._ordered_chapters = OrderedChapters.order(
    self.chapters,
    self.chapter_sorting_mode,
    self.selected_scanlator,
    _("Unknown")
  )
  local item_table = self:generateItemTableFromChapters()
  self.item_table = item_table
  self._item_table_cache = {
    key = key,
    source = self.chapters,
    count = #self.chapters,
    show_langs = #self.langs >= 2,
    item_table = item_table,
  }
end

--- Updates the cached menu entry of `chapter` when the listing cache exists.
--- @private
--- @param chapter Chapter
function ChapterListing:refreshChapterItemCache(chapter)
  local cache = self._item_table_cache
  if cache == nil or self.item_table ~= cache.item_table or cache.source ~= self.chapters then
    return
  end

  local index = chapter.id ~= nil
      and self._item_index_by_chapter_id
      and self._item_index_by_chapter_id[chapter.id]
  if index == nil then
    return
  end

  cache.item_table[index] = self:createChapterItem(chapter)
end

--- Re-renders only the menu entry of `chapter`, for actions that only change
--- its read/download state and cannot reorder or filter the listing.
--- @private
--- @param chapter Chapter
function ChapterListing:updateChapterItem(chapter)
  if not self._chapters_loaded then
    self:updateItems()

    return
  end

  if #self.chapters > 0 then
    self:ensureItemTable()
  else
    self:updateItems()

    return
  end

  self:refreshChapterItemCache(chapter)

  Menu.updateItems(self)
end

---@param chapter Chapter
---@param show_langs boolean
---@param show_scanlator boolean
function ChapterListing.renderChapterItem(chapter, show_langs, show_scanlator)
  local text_parts = {}
  if chapter.volume_num ~= nil then
    if chapter.chapter_num ~= nil then
      table.insert(text_parts, _("Volume") .. " " .. chapter.volume_num .. ", ")
    else
      table.insert(text_parts, _("Volume") .. " " .. chapter.volume_num .. " - ")
    end
  end

  if chapter.chapter_num ~= nil then
    table.insert(text_parts, _("Chapter") .. " " .. chapter.chapter_num .. " - ")
  end

  table.insert(text_parts, chapter.title)

  -- Only show scanlator if not filtering by scanlator
  if chapter.scanlator ~= nil and show_scanlator then
    table.insert(text_parts, " (" .. chapter.scanlator .. ")")
  end

  -- The text that shows to the right of the menu item
  local mandatory_parts = {}
  if chapter.read then
    table.insert(mandatory_parts, Icons.FA_BOOK)
  end

  if chapter.last_read then
    table.insert(mandatory_parts, 1, " ")
    table.insert(mandatory_parts, 1, calcLastReadText(chapter.last_read))
  end

  if chapter.downloaded then
    table.insert(mandatory_parts, Icons.FA_DOWNLOAD)
  end

  local post_text = nil
  if chapter.locked then
    post_text = _("Locked")
  end
  if show_langs and chapter.lang then
    post_text = (post_text and post_text .. " " or "") .. "(" .. chapter.lang .. ")"
  end

  return {
    text = table.concat(text_parts),
    post_text = post_text,
    dim = chapter.locked,
    mandatory = chapter.locked and Icons.FA_LOCKED or table.concat(mandatory_parts),
  }
end

local function refreshChapters(manga, on_cancelled)
  local cancel_id = Backend.createCancelId()
  return LoadingDialog:showAndRun(
    _("Refreshing chapters..."),
    function() return Backend.refreshChapters(cancel_id, manga.source.id, manga.id) end,
    function()
      Backend.cancel(cancel_id)
      on_cancelled()
    end
  )
end

local function showCancelled()
  UIManager:show(InfoMessage:new { text = _("Cancelled.") })
end

--- Shows the chapter list for a given manga. Must be called from a function wrapped with `Trapper:wrap()`.
---
--- @param manga Manga
--- @param onReturnCallback fun(): nil
--- @param accept_cached_results? boolean If set, failing to refresh the list of chapters from the source
--- will not show an error. Defaults to false.
--- @param focus_chapter_id? string If set, the chapter listing will scroll to and highlight the chapter with this ID.
--- @return boolean
function ChapterListing:fetchAndShow(manga, onReturnCallback, accept_cached_results, focus_chapter_id)
  accept_cached_results = accept_cached_results or false

  if NetworkMgr:isConnected() then
    local refresh_chapters_response, cancelled = refreshChapters(manga, showCancelled)

    if cancelled then
      return false
    end

    if refresh_chapters_response.type == 'ERROR' then
      ErrorDialog:show(_("Refresh chapter error") .. "\n\n" .. refresh_chapters_response.message)

      if not accept_cached_results then
        return false
      end
    end
  end

  local response = Backend.getSettings()

  if ErrorDialog:showIfError(response) then return false end

  local settings = response.body

  local ui = ChapterListing:new {
    manga = manga,
    chapter_sorting_mode = settings.chapter_sorting_mode,
    accept_cached_results = accept_cached_results,
    on_return_callback = onReturnCallback,
    covers_fullscreen = true, -- hint for UIManager:_repaint()
    page = self.page,
    preload_count = settings.preload_chapters,
  }
  UIManager:show(ui)

  if focus_chapter_id and ui.item_table then
    for i, item in ipairs(ui.item_table) do
      if item.chapter and item.chapter.id == focus_chapter_id then
        ui.itemnumber = i
        ui:switchItemTable(nil, nil, i)
        break
      end
    end
  end

  Testing:emitEvent("chapter_listing_shown")

  return true
end

--- @private
function ChapterListing:onPrimaryMenuChoice(item)
  ---@type Chapter
  local chapter = item.chapter

  self:openChapterOnReader(chapter)
end

--- @private
function ChapterListing:onContextMenuChoice(item)
  ---@type Chapter
  local chapter = item.chapter


  local dialog_context_menu

  local context_menu_buttons = {
    {
      {
        text = Icons.FA_OPEN .. " " .. _("Open"),
        callback = function() return closeThen(dialog_context_menu, function() self:onPrimaryMenuChoice(item) end) end
      }
    },
    {
      {
        text = Icons.REFRESHING .. " " .. _("Refresh"),
        callback = function() return closeThen(dialog_context_menu, function()
          self:revokeChapter(chapter, false)
          self:downloadChapter(chapter, nil, function(__)
            UIManager:show(InfoMessage:new { text = _("Chapter refreshed") })
          end)
        end) end
      },
      {
        text_func = function()
          return Icons.CHECK_ALL .. " " .. _(chapter.read and "Mark unread" or "Mark read")
        end,
        callback = function() return closeThen(dialog_context_menu, function() self:markChapterAs(chapter, not chapter.read) end) end
      }
    },
    {
      {
        text_func = function()
          return Icons.FA_DOWNLOAD .. " " .. (chapter.downloaded and _("Remove") or _("Download"))
        end,
        callback = function() return closeThen(dialog_context_menu, function()
          if chapter.downloaded then
            self:revokeChapter(chapter)
          else
            self:downloadChapter(chapter, nil, function(__)
              UIManager:show(InfoMessage:new { text = _("Chapter downloaded") })
            end)
          end
        end) end
      }
    }
  }
  dialog_context_menu = ButtonDialog:new {
    title = item.text,
    buttons = context_menu_buttons,
  }
  UIManager:show(dialog_context_menu)
end

--- @private
--- @param chapter Chapter
function ChapterListing:revokeChapter(chapter, hide_notify)
  Trapper:wrap(function()
    local revoke_chapter_response = LoadingDialog:showAndRun(
      _("Revoke chapter..."),
      function()
        return Backend.revokeChapter(self.manga.source.id, self.manga.id, chapter.id)
      end
    )

    if ErrorDialog:showIfError(revoke_chapter_response) then return end

    if revoke_chapter_response then
      chapter.downloaded = false
      chapter.file = nil
      self:updateChapterItem(chapter)
    end

    if hide_notify ~= false then
      UIManager:show(InfoMessage:new { text = _("Removed chapter") })
    end
  end)
end

--- @private
--- @param chapter Chapter
--- @param value boolean
function ChapterListing:markChapterAs(chapter, value)
  Trapper:wrap(function()
    local toggle_mark_response = LoadingDialog:showAndRun(
      (value and _("Marking") or _("Un-marking")) .. " " .. _("chapter..."),
      function()
        return Backend.markChapterAsRead(self.manga.source.id, self.manga.id, chapter.id, value)
      end
    )

    if ErrorDialog:showIfError(toggle_mark_response) then return end

    -- Mirror the backend state (Database::mark_chapter_as_read): marking read
    -- writes last_read = now, marking unread clears it. Keeping the in-memory
    -- copy in sync matters because findLastRead picks the resume chapter from
    -- `chapter.last_read or chapter.read` and the chapter info line also reads
    -- `chapter.last_read`; otherwise a chapter just marked unread still counts
    -- as read until the next full chapter refresh.
    if value then
      chapter.read = true
      chapter.last_read = os.time()
    else
      chapter.read = false
      chapter.last_read = nil
    end
    self:updateChapterItem(chapter)
  end)
end

--- @private
function ChapterListing:onSwipe(arg, ges_ev)
  local direction = BD.flipDirectionIfMirroredUILayout(ges_ev.direction)
  if direction == "south" then
    self:refreshChapters()

    return
  end

  Menu.onSwipe(self, arg, ges_ev)
end

--- @private
function ChapterListing:refreshChapters()
  Trapper:wrap(function()
    if not NetworkMgr:isConnected() then
      UIManager:show(InfoMessage:new {
        text = _("Cannot refresh chapters while offline"),
      })

      return
    end

    local refresh_chapters_response, cancelled = refreshChapters(self.manga, showCancelled)

    if cancelled then
      return
    end

    if ErrorDialog:showIfError(refresh_chapters_response) then return end

    self:updateChapterList(true)
  end)
end

--- Synchronises the read state of `manga` with the other library entries from
--- a different source that have the same title, in both directions.
--- @param manga Manga
--- @param callback nil|function
function ChapterListing:syncReadState(manga, callback)
  Trapper:wrap(function()
    local response = LoadingDialog:showAndRun(
      _("Syncing read chapters..."),
      function()
        return Backend.syncReadState(manga.source.id, manga.id)
      end
    )

    if ErrorDialog:showIfError(response) then return end

    local marked = tonumber(response.body) or 0
    UIManager:show(InfoMessage:new {
      text = marked > 0
          and string.format(_("Synced %d chapters"), marked)
          or _("Nothing to sync"),
    })

    if callback ~= nil then
      callback()
    end
  end)
end

--- @param manga Manga
--- @param read boolean mode mark read or unread
--- @param callback nil|function(number)
function ChapterListing:openMarkDialog(manga, read, callback)
  local dialog
  dialog = InputDialog:new {
    title = read and _("Mark read") or _("Mark unread"),
    input_hint = _("1 - 10.5, 20 - 100"),
    description = _("Mark chapters as read or unread") .. "\n\n" .. _("Leaving blank will select all"),
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(dialog) end,
        },
        {
          text = _("Mark"),
          is_enter_default = true,
          callback = function()
            UIManager:close(dialog)
            local text = dialog:getInputText()


            Trapper:wrap(function()
              local response = LoadingDialog:showAndRun(
                _("Marking..."),
                function() return Backend.markChaptersAsRead(manga.source.id, manga.id, text, read) end
              )

              if ErrorDialog:showIfError(response) then return end

              UIManager:show(InfoMessage:new { text = _("Marked") })

              if callback ~= nil then
                callback(response.body)
              end
            end)
          end,
        },
      }
    }
  }

  UIManager:show(dialog)
  dialog:onShowKeyboard()
end

--- @param errors DownloadError[]
local function formatDownloadErrors(errors)
  return formatErrors(errors, function(err)
    return string.format(
      _("Page") .. " %d | %s (%d " .. _("attempts") .. ")",
      err.page_index,
      err.reason,
      err.attempts
    )
  end)
end

---@private
---@param chapter Chapter
---@param download_job DownloadChapter|nil
---@param callback fun(manga_path)
---@param retried boolean|nil Whether this call is the retry after a Wi-Fi reconnect.
function ChapterListing:downloadChapter(chapter, download_job, callback, retried)
  Trapper:wrap(function()
    if chapter.file ~= nil then
      if lfs.attributes(chapter.file, "mode") == "file" then
        return callback(chapter.file)
      end
      chapter.file = nil
    end
    -- If the download job we have is already invalid (internet problems, for example),
    -- spawn a new job before proceeding.
    if download_job == nil or (download_job.started and download_job:poll().type == 'ERROR') then
      download_job = DownloadChapter:new(chapter.source_id, chapter.manga_id, chapter.id, chapter.chapter_num)
    end

    if download_job == nil then
      ErrorDialog:show(_("Could not download chapter."))

      return
    end

    local time = require("ui/time")
    local start_time = time.now()

    local message = _(chapter.downloaded and "Loading chapter..." or "Downloading chapter...")
        .. '\nCh.' .. (chapter.chapter_num or _('unknown'))
        .. ' '
        .. (chapter.title or '')

    local runnable, onCancel, onConfirmCancel =
        function(onProgress)
          return download_job:runUntilCompletion(onProgress)
        end,
        function()
          download_job:requestCancellation()

          local cancelledMessage = InfoMessage:new {
            text = _("Download cancelled."),
          }
          UIManager:show(cancelledMessage)
        end,
        function(cancel)
          local confirm = ConfirmBox:new {
            text = _("Are you sure you want to cancel the download?"),
            ok_callback = cancel
          }
          UIManager:show(confirm)

          return confirm
        end

    local show_progress = G_reader_settings:isTrue("rakuyomi_show_download_progress", true)

    -- Created in the parent, not the worker: `onCancel` runs in the parent, and a
    -- job id created inside the runnable never leaves the worker's table.
    local start_response = download_job:start()
    if start_response.type == 'ERROR' then
      ErrorDialog:show(start_response.message or _("Could not download chapter."))

      return
    end

    local response, cancelled
    local dialog_ok, dialog_err = pcall(function()
      if show_progress then
        response, cancelled = LoadingDialog:showAndRunWithProgress(
          message, runnable, onCancel, onConfirmCancel)
      else
        response, cancelled = LoadingDialog:showAndRun(
          message, runnable, onCancel, onConfirmCancel)
      end
    end)

    if not dialog_ok then
      -- Dialog setup can raise before the worker exists, leaving the job
      -- started above unclaimed.
      download_job:requestCancellation()

      error(dialog_err, 0)
    end

    if cancelled then
      return
    end

    if response == nil then
      -- The worker died before returning, so `onCancel` never ran and the job
      -- this function started is still downloading.
      download_job:requestCancellation()

      return
    end

    if response.type == 'ERROR' then
      if not NetworkMgr:isConnected() then
        if retried then
          -- The reconnect retry also failed while offline: stop here.
          ErrorDialog:show(response.message)

          return
        end

        -- The download failed because we're offline. Try to get back online
        -- (honoring the "action when Wi-Fi is off" setting), then retry once.
        local connection_pending = NetworkMgr.pending_connection
        local wifi_enable = NetworkMgr:beforeWifiAction(function()
          self:downloadChapter(chapter, nil, callback, true)
        end)

        if wifi_enable == false then
          ErrorDialog:show(response.message)
        elseif wifi_enable == nil and connection_pending then
          -- beforeWifiAction dropped our retry callback (EBUSY) because a
          -- previous connection attempt is still ongoing. Queue the retry for
          -- when it finishes instead of silently giving up.
          NetworkMgr:scheduleConnectivityCheck(function()
            self:downloadChapter(chapter, nil, callback, true)
          end)
        end

        return
      end

      ErrorDialog:show(response.message)

      return
    end

    chapter.downloaded = true
    chapter.on_tmpfs = response.body[3]
    self:refreshChapterItemCache(chapter)

    if #response.body[2] > 0 then
      logger.err("Download job errors:", #response.body[2], "of the pages failed in chapter",
        chapter.id, "of", chapter.manga_id, "from", chapter.source_id)

      UIManager:show(InfoMessage:new {
        text = formatDownloadErrors(response.body[2])
      })
    end

    local manga_path = ffiutil.realpath(response.body[1])

    logger.info("Waited ", time.to_ms(time.since(start_time)), "ms for download job to finish.")

    callback(manga_path)
  end)
end

--- @private
--- @param chapter Chapter
function ChapterListing:preloadChapters(chapter)
  local current_chapter_id = chapter.id
  for _ = 1, self.preload_count do
    local preloadChapter = findNextChapter(self:visibleChapters(), chapter)
    if preloadChapter == nil then
      logger.info("No more chapters to preload.")
      break
    end

    if preloadChapter.downloaded or preloadChapter.locked then
      logger.info("Chapter already downloaded or locked, skipping preload: ", preloadChapter.id)
      chapter = preloadChapter
      goto continue
    end

    if self.preload_jobs[preloadChapter.id] ~= nil then
      logger.info("Chapter already being preloaded: ", preloadChapter.id)
    else
      logger.info("Preloading chapter: ", preloadChapter.id)
      local preload_job = DownloadChapter:new(
        preloadChapter.source_id,
        preloadChapter.manga_id,
        preloadChapter.id,
        preloadChapter.chapter_num,
        current_chapter_id -- current_chapter_id: chapter user is reading
      )

      local job_status = preload_job:start()
      if job_status.type == 'ERROR' then
        logger.err("Could not start preload job for chapter ", preloadChapter.id, ": ", job_status.message)
      else
        self.preload_jobs[preloadChapter.id] = preload_job
      end
    end

    chapter = preloadChapter
    ::continue::
  end
end

function ChapterListing:prunePreloadJobs()
  for chapter_id, job in pairs(self.preload_jobs) do
    ---@type SuccessfulResponse<DownloadChapterJobCompleted>|PendingResponse<unknown>|ErrorResponse
    local status = job:poll()
    if status.type == 'SUCCESS' or status.type == 'ERROR' then
      logger.info("Pruning finished preload job for chapter: ", chapter_id)
      self.preload_jobs[chapter_id] = nil

      if status.type == 'SUCCESS' then
        local body = status.body
        for __, chapter in ipairs(self.chapters) do
          if chapter.id == chapter_id then
            chapter.downloaded = true
            chapter.file = body[1]
            chapter.on_tmpfs = body[3]
            self:refreshChapterItemCache(chapter)
            break
          end
        end
      end
    end
  end
end

--- @private
--- @param chapter Chapter
--- @param download_job DownloadChapter|nil
--- @param on_opened nil|fun(on_return_callback)
function ChapterListing:openChapterOnReader(chapter, download_job, on_opened)
  if chapter.locked then
    UIManager:show(InfoMessage:new { text = _("Chapter is locked") })
    return
  end
  self:downloadChapter(chapter, download_job, function(manga_path)
    local onReturnCallback = function()
      self:updateChapterItem(chapter)
      self:prunePreloadJobs()

      UIManager:show(self)
    end

    ---@param nextChapter Chapter
    local openChapter = function(nextChapter)
      if chapter.on_tmpfs then
        Trapper:wrap(function()
          logger.info("revoking chapter", chapter.id)
          Backend.revokeChapter(chapter.source_id, chapter.manga_id, chapter.id, true)
        end)
      end

      local nextChapterDownloadJob = nextChapter and self.preload_jobs[nextChapter.id] or nil
      logger.info("opening next chapter", nextChapter)
      self:openChapterOnReader(nextChapter, nextChapterDownloadJob)
    end

    ---@param no_as_read boolean
    local onEndOfBookCallback = function(no_as_read)
      if not no_as_read then
        chapter.read = true -- good man
      end
      Trapper:wrap(function()
        if not no_as_read then
          Backend.markChapterAsRead(chapter.source_id, chapter.manga_id, chapter.id)
        end
        if chapter.on_tmpfs then
          logger.info("revoking chapter", chapter.id)
          Backend.revokeChapter(chapter.source_id, chapter.manga_id, chapter.id, true)
        end
      end)

      if #self.raw_chapters < 1 or self._refresh_langs_selected then
        self:updateChapterList()
      else
        self:updateChapterItem(chapter)
      end
      self:prunePreloadJobs()

      local nextChapter = findNextChapter(self:visibleChapters(), chapter)
      local nextChapterDownloadJob = nextChapter and self.preload_jobs[nextChapter.id] or nil

      if nextChapter ~= nil then
        logger.info("opening next chapter", nextChapter)
        self:openChapterOnReader(nextChapter, nextChapterDownloadJob)
      else
        MangaReader:closeReaderUi(function()
          UIManager:show(self)
        end)
      end
    end

    local onBeginningOfBookCallback = function()
      local prevChapter = findPreviousChapter(self:visibleChapters(), chapter)

      if prevChapter ~= nil then
        logger.info("opening previous chapter", prevChapter)
        local prevChapterDownloadJob = self.preload_jobs[prevChapter.id] or nil
        self:openChapterOnReader(prevChapter, prevChapterDownloadJob)
        return true
      end

      return false
    end

    Trapper:wrap(function()
      Backend.updateLastReadChapter(
        chapter.source_id,
        chapter.manga_id,
        chapter.id
      )
    end)

    --- Manga is shown to user here.
    MangaReader:show({
      path = manga_path,
      on_end_of_book_callback = onEndOfBookCallback,
      on_beginning_of_book_callback = onBeginningOfBookCallback,
      chapter = chapter,
      chapters = self:visibleChapters(),
      viewer = self.manga.viewer,
      state_viewer = self.manga.state_viewer,
      on_rtl_changed = function(viewer)
        self.manga.viewer, self.manga.state_viewer = Backend.MangaViewerName[viewer],
            true
      end,
      on_open_chapter = openChapter,
      on_close_book_callback = function(chapter_self)
        Trapper:wrap(function()
          Backend.updateLastReadChapter(
            chapter_self.source_id,
            chapter_self.manga_id,
            chapter_self.id
          )
        end)
      end,
      on_return_callback = onReturnCallback,
    })

    if self.preload_count > 0 then
      Trapper:wrap(function()
        self:preloadChapters(chapter)
      end)
    end

    self:onClose(false)

    if on_opened then
      on_opened(onReturnCallback)
    end
  end)
end

--- @private
function ChapterListing:openMenu()
  local dialog

  local buttons = {
    {
      {
        text = Icons.FA_BELL .. " " .. _("Add to Library"),
        callback = function() return closeThen(dialog, function() self:addToLibrary() end) end
      },
    },
    {
      {
        text = Icons.REFRESHING .. " " .. _("Refresh"),
        callback = function() return closeThen(dialog, function() self:refreshChapters() end) end
      },
      {
        text = Icons.INFO .. " " .. _("Details"),
        callback = function() return closeThen(dialog, function()
          Trapper:wrap(function()
            local onReturnCallback = function()
              Trapper:wrap(function()
                self:fetchAndShow(self.manga, self.on_return_callback, self.accept_cached_results)
              end)
            end
            if MangaInfoWidget:fetchAndShow(self.manga, onReturnCallback) then
              UIManager:close(self)
            end
          end)
        end) end
      }
    },
    {
      {
        text = Icons.SYNC .. " " .. _("Tracking"),
        callback = function() return closeThen(dialog, function() self:openTrackingMenu() end) end
      }
    },
    {
      {
        text = Icons.CHECK_ALL .. " " .. _("Mark read"),
        callback = function() return closeThen(dialog, function()
          ChapterListing:openMarkDialog(self.manga, true, function()
            self:updateChapterList(true)
          end)
        end) end
      },
      {
        text = Icons.CHECK_ALL .. " " .. _("Mark unread"),
        callback = function() return closeThen(dialog, function()
          ChapterListing:openMarkDialog(self.manga, false, function()
            self:updateChapterList(true)
          end)
        end) end
      }
    },
    {
      {
        text = Icons.SYNC .. " " .. _("Sync read chapters"),
        callback = function() return closeThen(dialog, function()
          ChapterListing:syncReadState(self.manga, function()
            self:updateChapterList(true)
          end)
        end) end
      }
    },
    {
      {
        text = Icons.RESTORE .. " " .. _("Resume"),
        callback = function() return closeThen(dialog, function() self:readContinue(false) end) end
      },
      {
        text = Icons.ANGLES_RIGHT .. " " .. _("Next Chapter"),
        callback = function() return closeThen(dialog, function() self:readContinue(true) end) end
      }
    },
    {
      {
        text = Icons.FA_DOWNLOAD .. " " .. _("Download unread chapters…"),
        callback = function() return closeThen(dialog, function() self:onDownloadUnreadChapters() end) end
      },
      {
        text = Icons.FA_DOWNLOAD .. " " .. _("Download specific chapters…"),
        callback = function() return closeThen(dialog, function() self:onDownloadSpecificChapters() end) end
      }
    }
  }

  if #self.langs >= 2 then
    table.insert(buttons, 2,
      {
        {
          text = Icons.LANG .. " " .. _("Languages"),
          callback = function() return closeThen(dialog, function() self:showSelectLanguage() end) end
        }
      })
  end

  -- Add scanlator filter button if multiple scanlators exist
  if #self.available_scanlators > 1 then
    local scanlator_text = self.selected_scanlator and
        (Icons.FA_FILTER .. " " .. _("Group") .. ": " .. self.selected_scanlator) or
        Icons.FA_FILTER .. " " .. _("Filter by Group")

    table.insert(buttons, {
      {
        text = scanlator_text,
        callback = function() return closeThen(dialog, function() self:showScanlatorDialog() end) end
      }
    })
  end

  dialog = ButtonDialog:new {
    buttons = buttons,
  }

  UIManager:show(dialog)
end

function ChapterListing:openTrackingMenu()
  TrackingMenu.openTrackingMenu(self.manga, function()
    self:updateChapterList(true)
  end)
end

function ChapterListing:addToLibrary()
  Trapper:wrap(function()
    local response = LoadingDialog:showAndRun(
      _("Adding to library..."),
      function()
        return Backend.addMangaToLibrary(self.manga.source.id, self.manga.id)
      end
    )

    if response.type == 'ERROR' then
      ErrorDialog:show(_("Failed to add to library") .. ": " .. response.message)
      return
    end

    UIManager:show(InfoMessage:new {
      text = _("Added to library."),
    })
  end)
end

function ChapterListing:readContinue(nextChapter)
  local chapter_to_open = findLastRead(self.chapters)

  if nextChapter and chapter_to_open ~= nil
      and (chapter_to_open.read or chapter_to_open.last_read ~= nil) then
    chapter_to_open = findNextChapter(self:visibleChapters(), chapter_to_open)
  end
  if not chapter_to_open then
    UIManager:show(InfoMessage:new { text = _("Sadly, no next chapter available! :c") })
    return
  end

  if G_reader_settings:isTrue("rakuyomi_skip_resume_confirm") then
    self:openChapterOnReader(chapter_to_open)
  else
    local confirm_dialog
    confirm_dialog = ConfirmBox:new {
      text = _(nextChapter and "Next" or "Resume") .. " " .. _("reading with") .. ":\n" .. getChapterDisplayName(chapter_to_open) .. "?",
      ok_text = _("Read"),
      cancel_text = _("Cancel"),
      ok_callback = function() UIManager:close(confirm_dialog) self:openChapterOnReader(chapter_to_open) end,
      cancel_callback = function() UIManager:close(confirm_dialog) end
    }
    UIManager:show(confirm_dialog)
  end
end

-- Scanlator selection dialog with persistence
function ChapterListing:showScanlatorDialog()
  local dialog
  local buttons = {}

  local function select_scanlator(scanlator, message)
    UIManager:close(dialog)
    self.selected_scanlator = scanlator

    Backend.setPreferredScanlator(self.manga.source.id, self.manga.id, scanlator)
    self._scanlator_loaded = false

    self:updateItems()
    UIManager:show(InfoMessage:new { text = message, timeout = 1 })
  end

  -- Show All option
  table.insert(buttons, {
    {
      text = self.selected_scanlator == nil and Icons.FA_CHECK .. " " .. _("Show All") or " " .. _("Show All"),
      callback = function()
        select_scanlator(nil, _("Showing all groups"))
      end
    }
  })

  -- Individual scanlators
  for __, scanlator in ipairs(self.available_scanlators) do
    local is_selected = self.selected_scanlator == scanlator
    local text = is_selected and (Icons.FA_CHECK .. " " .. scanlator) or scanlator

    table.insert(buttons, {
      {
        text = text,
        callback = function()
          select_scanlator(scanlator, _("Filtered to") .. ": " .. scanlator)
        end
      }
    })
  end

  dialog = ButtonDialog:new {
    title = _("Filter by Group"),
    buttons = buttons,
  }

  UIManager:show(dialog)
end

function ChapterListing:onDownloadUnreadChapters()
  local input_dialog
  input_dialog = InputDialog:new {
    title = _("Download unread chapters..."),
    input_type = "number",
    input_hint = _("Amount of unread chapters (default: all)"),
    description = self.selected_scanlator and
        (_("Will download from") .. ": " .. self.selected_scanlator .. "\n\n" .. _("Specify amount or leave empty for all.")) or
        _("Specify the amount of unread chapters to download") .. ", " .. _("or leave empty to download all of them."),
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(input_dialog) end,
        },
        {
          text = _("Download"),
          is_enter_default = true,
          callback = function()
            UIManager:close(input_dialog)
            local amount = nil
            if input_dialog:getInputText() ~= '' then
              amount = tonumber(input_dialog:getInputText())

              if amount == nil then
                ErrorDialog:show(_("Invalid amount of chapters!"))

                return
              end
            end

            self:_showDownloadJobDialog(
              self:createDownloadJob(amount),
              _("No unread chapters found for") .. " " .. (self.selected_scanlator or "this manga")
            )
          end,
        },
      }
    }
  }

  UIManager:show(input_dialog)
end

function ChapterListing:createDownloadJob(amount)
  return DownloadUnreadChapters:new({
    source_id = self.manga.source.id,
    manga_id = self.manga.id,
    amount = amount,
    scanlator = self.selected_scanlator,
    langs = self.langs_selected,
  })
end

--- @private
function ChapterListing:_showDownloadJobDialog(job, fallback_message)
  if not job then
    UIManager:show(InfoMessage:new {
      text = fallback_message,
      timeout = 2,
    })

    return
  end

  ---@diagnostic disable-next-line: undefined-field
  local dialog = DownloadUnreadChaptersJobDialog:new({
    show_parent = self,
    job = job,
    dismiss_callback = function()
      self:updateChapterList(true)
    end
  })

  dialog:show()
end

--- Opens the dialog for downloading specific chapters by number or range (e.g. "1-4, 10, 12").
--- @return nil
function ChapterListing:onDownloadSpecificChapters()
  local input_dialog
  input_dialog = InputDialog:new {
    title = _("Download specific chapters..."),
    input_type = "text",
    input_hint = _("1-4, 10, 12"),
    description = _("Download the chapters matching the given numbers or ranges, separated by commas.") ..
        "\n\n" .. _("Example: 1-4, 10, 12") .. "\n\n" ..
        _("Only chapters of the currently selected language are downloaded."),
    buttons = {
      {
        {
          text = _("Cancel"),
          id = "close",
          callback = function() UIManager:close(input_dialog) end,
        },
        {
          text = _("Download"),
          is_enter_default = true,
          callback = function()
            UIManager:close(input_dialog)
            local chapter_ranges = input_dialog:getInputText()
            if chapter_ranges == nil or chapter_ranges:match("^%s*$") then
              ErrorDialog:show(_("Enter at least one chapter number or range!"))

              return
            end

            local job = DownloadSpecificChapters:new({
              source_id = self.manga.source.id,
              manga_id = self.manga.id,
              chapter_ranges = chapter_ranges,
              langs = self.langs_selected,
            })
            self:_showDownloadJobDialog(
              job,
              _("Failed to start download. Check the chapter numbers or ranges.")
            )
          end,
        },
      }
    }
  }

  UIManager:show(input_dialog)
end

return ChapterListing
