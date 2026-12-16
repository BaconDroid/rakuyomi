-- `ChapterListing` is a KOReader menu widget: requiring it runs 40+ UI module
-- loads before a single line of the widget is exercised. These stubs stand
-- them up so the spec can call `downloadChapter` directly.

local Stubs = {}

Stubs.events = {}
Stubs.captured_runnable = nil
Stubs.captured_on_cancel = nil
Stubs.force_no_response = false
Stubs.force_dialog_error = false

local function record(event)
  table.insert(Stubs.events, event)
end

Stubs.record = record

local function stub_module(name, module)
  package.preload[name] = function()
    return module
  end
end

local function permissive_stub()
  local cached = {}

  return setmetatable({}, {
    __index = function(_, key)
      if key == 'extend' then
        return function(self, fields)
          local instance = {}
          for k, v in pairs(fields or {}) do
            instance[k] = v
          end

          return setmetatable(instance, { __index = self })
        end
      end

      if cached[key] == nil then
        cached[key] = function()
          return {}
        end
      end

      return cached[key]
    end,
  })
end

local inert_modules = {
  'Backend',
  'DownloadUnreadChaptersJobDialog',
  'Icons',
  'MangaInfoWidget',
  'MangaReader',
  'TrackingMenu',
  'ffi/sha2',
  'jobs/DownloadChapter',
  'jobs/DownloadSpecificChapters',
  'jobs/DownloadUnreadChapters',
  'luasettings',
  'testing',
  'ui/bidi',
  'ui/widget/button',
  'ui/widget/buttondialog',
  'ui/widget/confirmbox',
  'ui/widget/horizontalgroup',
  'ui/widget/iconbutton',
  'ui/widget/infomessage',
  'ui/widget/inputdialog',
  'widgets/Menu',
  'widgets/TitleBarButtonHeight',
}

local function loading_dialog_stub()
  local function run(_, _, runnable, onCancel)
    record('dialog')
    Stubs.captured_runnable = runnable
    Stubs.captured_on_cancel = onCancel

    if Stubs.force_dialog_error then
      error('shared memory exhausted')
    end

    if Stubs.force_no_response then
      return nil, false
    end

    return runnable(function() end), false
  end

  return { showAndRunWithProgress = run, showAndRun = run }
end

local function passthrough()
  return function(value)
    return value
  end
end

local function nil_returning()
  return function()
    return nil
  end
end

local behaviour_modules = {
  ['CheckboxDialog'] = function() return { fetchAndShow = function() end } end,
  ['ErrorDialog'] = function()
    return {
      show = function(_, message)
        record('error:' .. tostring(message))
      end,
    }
  end,
  ['LoadingDialog'] = loading_dialog_stub,
  ['chapters/findNextChapter'] = nil_returning,
  ['chapters/findPreviousChapter'] = nil_returning,
  ['datastorage'] = function() return { getDataDir = function() return '/tmp' end } end,
  ['device'] = function() return { screen = permissive_stub() } end,
  ['ffi/util'] = function()
    return { realpath = passthrough(), sleep = function() end }
  end,
  ['gettext+'] = function() return passthrough() end,
  ['logger'] = function()
    return {
      info = function() end,
      warn = function() end,
      err = function() end,
      dbg = function() end,
    }
  end,
  ['ui/font'] = function() return { getFace = function() return {} end } end,
  ['ui/network/manager'] = function() return { isConnected = function() return true end } end,
  ['ui/time'] = function()
    return {
      now = function() return 0 end,
      since = function() return 0 end,
      to_ms = passthrough(),
    }
  end,
  ['ui/trapper'] = function()
    return {
      wrap = function(_, fn)
        return (fn or _)()
      end,
      isWrapped = function() return true end,
    }
  end,
  ['ui/uimanager'] = function()
    return {
      show = function() end,
      close = function() end,
      setDirty = function() end,
    }
  end,
  ['utils/calcLastReadText'] = function() return function() return '' end end,
  ['utils/filterChaptersByLang'] = function() return passthrough() end,
  ['utils/findLastRead'] = nil_returning,
  ['utils/getChapterDisplayName'] = function() return passthrough() end,
  ['utils/isBeforeChapter'] = function() return function() return false end end,
}

function Stubs.install()
  Stubs.events = {}
  Stubs.captured_runnable = nil
  Stubs.captured_on_cancel = nil
  Stubs.force_no_response = false
  Stubs.force_dialog_error = false

  _G.G_defaults = { readSetting = function() return 100 end }
  _G.G_reader_settings = {
    isTrue = function() return false end,
    readSetting = function() return nil end,
    nilOrReadSetting = function() return nil end,
  }

  for _, name in ipairs(inert_modules) do
    stub_module(name, permissive_stub())
  end

  for name, factory in pairs(behaviour_modules) do
    stub_module(name, factory())
  end
end

return Stubs