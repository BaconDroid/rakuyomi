---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function stub_extend(base, child)
  child = child or {}
  for key, value in pairs(base) do
    if child[key] == nil then child[key] = value end
  end
  return setmetatable(child, { __index = base })
end

local function any()
  return setmetatable({}, {
    __index = function(_, key)
      if key == 'md5' or key == 'new' then
        return function() end
      end
      return any()
    end,
    __call = function() return any() end,
  })
end

local stubs = {
  ['ui/widget/confirmbox'] = { new = function(_, o) return o end },
  ['ui/widget/buttondialog'] = { new = function(_, o) return o end },
  Icons = setmetatable({}, { __index = function() return '' end }),
  ['ui/uimanager'] = { show = function() end },
  ['device'] = { screen = {} },
  ['ui/trapper'] = { wrap = function(f) f() end },
  ['gettext+'] = function(text) return text end,
  ['ui/font'] = { getFace = function() return {} end },
  ['widgets/Menu'] = { extend = stub_extend },
  ErrorDialog = { showIfError = function(_, response) return response.type == 'ERROR' end },
  Backend = {},
  ['patch/MenuCustom'] = { extend = stub_extend },
}

for _, name in ipairs({
  'ui/widget/inputdialog',
  'InstalledSourcesListing',
  'SourceListsListing',
  'LanguagesListing',
  'ui/widget/iconbutton',
  'ui/widget/horizontalgroup',
  'ui/widget/horizontalspan',
  'ui/widget/button',
  'ui/widget/infomessage',
  'handlers/addToPlaylist',
  'handlers/setReadingStatus',
  'ui/network/manager',
  'logger',
  'ChapterListing',
  'MangaSearchResults',
  'Settings',
  'TrackingSettings',
  'TrackingMenu',
  'testing',
  'TaskManagerView',
  'UpdateChecker',
  'utils/calcLastReadText',
  'utils/findEntries',
  'utils/findLastRead',
  'utils/getChapterDisplayName',
  'utils/filterChaptersByLang',
  'ffi/sha2',
  'datastorage',
  'luasettings',
  'NotificationView',
  'CookieSyncView',
  'ui/widget/radiobuttonwidget',
  'util',
  'LoadingDialog',
  'widgets/Listing',
  'MangaInfoWidget',
  'CheckboxDialog',
  'widgets/TitleBarButtonHeight',
  'jobs/RefreshLibrary',
  'BasicJobDialog',
  'patch/MenuItemCover',
  'patch/MenuItemGrid',
  'PlaylistDialog',
  'utils/formatBytes',
}) do
  stubs[name] = any()
end

stubs['ui/trapper'].wrap = function(f) f() end

describe('LibraryView handlers', function()
  local function load_library_view(backends, shown)
    stubs.Backend = backends
    stubs['ui/uimanager'] = {
      show = function(_, widget) shown.value = widget end,
      close = function(_, widget)
        if shown.on_close then shown.on_close(widget) end
      end,
    }

    local previous_g_defaults = rawget(_G, 'G_defaults')
    _G.G_defaults = { readSetting = function() return 0 end }
    local ok, loaded = pcall(spec_helper.load_module, 'LibraryView', stubs)
    _G.G_defaults = previous_g_defaults
    assert(ok, loaded)
    return loaded
  end

  it('prompts for library removal and calls removeMangaFromLibrary', function()
    local shown = {}
    local calls, fetches, closes
    local backends = {
      removeMangaFromLibrary = function(source_id, manga_id)
        calls = { source_id, manga_id }
        return { type = 'SUCCESS' }
      end,
      removeMangaFromPlaylist = function() error('wrong backend call') end,
    }
    local LibraryView = load_library_view(backends, shown)
    local view = stub_extend(LibraryView, {
      fetchAndShow = function() fetches = true end,
      onClose = function() closes = true end,
    })

    view:_handleRemoveFromLibrary({ title = 'Manga', source = { id = 'src' }, id = 'manga' })

    assert.are.equal('Do you want to remove "Manga" from your library?', shown.value.text)
    assert.are.equal('Remove', shown.value.ok_text)

    shown.value.ok_callback()
    assert.are.same({ 'src', 'manga' }, calls)
    assert.is_true(fetches)
    assert.is_true(closes)
  end)

  it('prompts for playlist removal and calls removeMangaFromPlaylist', function()
    local shown = {}
    local calls, fetches, closes
    local backends = {
      removeMangaFromLibrary = function() error('wrong backend call') end,
      removeMangaFromPlaylist = function(playlist_id, source_id, manga_id)
        calls = { playlist_id, source_id, manga_id }
        return { type = 'SUCCESS' }
      end,
    }
    local LibraryView = load_library_view(backends, shown)
    local view = stub_extend(LibraryView, {
      current_playlist = { id = 'pl' },
      hide_top_close = true,
      fetchAndShow = function() fetches = true end,
      onClose = function() closes = true end,
    })

    view:_handleRemoveFromPlaylist({ title = 'Manga', source = { id = 'src' }, id = 'manga' })

    assert.are.equal('Do you want to remove "Manga" from your playlist?', shown.value.text)

    shown.value.ok_callback()
    assert.are.same({ 'pl', 'src', 'manga' }, calls)
    assert.is_true(fetches)
    assert.is_true(closes)
  end)

  it('closes the open menu before running the chosen action', function()
    local shown = {}
    local events = {}
    local LibraryView = stub_extend(load_library_view({}, shown))
    shown.on_close = function(widget)
      table.insert(events, widget == shown.value and 'close:dialog' or 'close:other')
    end
    LibraryView.openSettings = function()
      table.insert(events, 'openSettings')
    end

    LibraryView:openMenu()

    local settings_button
    for _, row in ipairs(shown.value.buttons) do
      for _, button in ipairs(row) do
        if button.text and button.text:find('Settings', 1, true) then
          settings_button = button
        end
      end
    end
    assert.is_not_nil(settings_button)
    settings_button.callback()
    assert.are.same({ 'close:dialog', 'openSettings' }, events)
  end)
  it('asks to resume reading with the last read chapter', function()
    local shown = {}
    local chapters = {
      { id = 'c2', chapter_num = 2, title = 'Two', read = true, last_read = 100 },
      { id = 'c1', chapter_num = 1, title = 'One' },
    }
    local backends = {
      listCachedChapters = function() return { type = 'SUCCESS', body = chapters } end,
    }
    stubs.LoadingDialog = {
      showAndRun = function(_, _, runnable) return runnable() end,
    }
    stubs['ui/trapper'] = {
      wrap = function(_, fn) return fn() end,
    }
    stubs['utils/findLastRead'] = function() return chapters[1] end
    stubs['utils/getChapterDisplayName'] = function() return 'Ch. 2' end

    local previous_reader_settings = rawget(_G, 'G_reader_settings')
    _G.G_reader_settings = { isTrue = function() return false end }
    local LibraryView = load_library_view(backends, shown)
    local view = stub_extend(LibraryView, { page = 1 })
    view:_handleContinueReading({ source = { id = 'src' }, id = 'manga' })
    _G.G_reader_settings = previous_reader_settings

    assert.are.equal('Resume reading with:\nCh. 2?', shown.value.text)
    assert.are.equal('Read', shown.value.ok_text)
  end)
end)
