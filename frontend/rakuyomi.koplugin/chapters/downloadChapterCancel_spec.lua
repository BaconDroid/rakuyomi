---@diagnostic disable: undefined-global, undefined-field

local events
local captured_runnable

local function record(event)
  table.insert(events, event)
end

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

local function loading_dialog_stub()
  local function run(_, _, runnable)
    record('dialog')
    captured_runnable = runnable

    return runnable(function() end), false
  end

  return { showAndRunWithProgress = run, showAndRun = run }
end

local inert_modules = {
  'Backend',
  'DownloadUnreadChaptersJobDialog',
  'Icons',
  'MangaInfoWidget',
  'MangaReader',
  'TrackingMenu',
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
  ['datastorage'] = function() return { getDataDir = function() return '/tmp' end } end,
  ['device'] = function() return { screen = permissive_stub() } end,
  ['ffi/sha2'] = permissive_stub,
  ['ffi/util'] = function()
    return { realpath = function(path) return path end, sleep = function() end }
  end,
  ['gettext+'] = function() return function(text) return text end end,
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
      to_ms = function(value) return value end,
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
  ['utils/filterChaptersByLang'] = function() return function(chapters) return chapters end end,
  ['utils/findLastRead'] = function() return function() return nil end end,
  ['utils/getChapterDisplayName'] = function() return function(chapter) return chapter end end,
  ['utils/isBeforeChapter'] = function() return function() return false end end,
  ['chapters/findNextChapter'] = function() return function() return nil end end,
  ['chapters/findPreviousChapter'] = function() return function() return nil end end,
}

local function install_stubs()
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

local function make_job(start_result)
  local job = {
    started = false,
    job_id = nil,
  }

  function job:start()
    self.started = true
    record('start')
    if start_result.type == 'ERROR' then
      return start_result
    end
    self.job_id = 'job-1'

    return start_result
  end

  function job:poll()
    return { type = 'SUCCESS', body = { '/tmp/chapter.cbz', {}, false } }
  end

  function job:runUntilCompletion()
    record('poll')

    return { type = 'SUCCESS', body = { '/tmp/chapter.cbz', {}, false } }
  end

  function job:requestCancellation()
    record('cancel:' .. tostring(self.job_id))

    return self.job_id ~= nil
  end

  return job
end

local function loadChapterListing()
  events = {}
  captured_runnable = nil
  install_stubs()
  package.loaded['ChapterListing'] = nil

  return require('ChapterListing')
end

local function make_listing()
  return setmetatable({}, { __index = loadChapterListing() })
end

describe('ChapterListing:downloadChapter', function()
  it('creates the job before opening the dialog so the parent owns the id', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    listing:downloadChapter({ id = 'ch-1', chapter_num = 1, title = 'One' }, job, function() end)

    assert.are.same({ 'start', 'dialog', 'poll' }, events)
    assert.are.equal('job-1', job.job_id)
  end)

  it('does not open the dialog when the job cannot be created', function()
    local listing = make_listing()
    local job = make_job({ type = 'ERROR', message = 'backend is down' })

    listing:downloadChapter({ id = 'ch-1', chapter_num = 1, title = 'One' }, job, function() end)

    assert.are.same({ 'start', 'error:backend is down' }, events)
    assert.is_nil(captured_runnable)
  end)

  it('lets the cancel callback reach the job id from the parent', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    listing:downloadChapter({ id = 'ch-1', chapter_num = 1, title = 'One' }, job, function() end)
    job:requestCancellation()

    assert.are.equal('cancel:job-1', events[#events])
  end)
end)