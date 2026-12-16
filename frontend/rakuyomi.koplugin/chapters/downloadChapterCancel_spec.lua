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

local function install_stubs()
  _G.G_defaults = { readSetting = function() return 100 end }
  _G.G_reader_settings = {
    isTrue = function() return false end,
    readSetting = function() return nil end,
    nilOrReadSetting = function() return nil end,
  }
  stub_module('Backend', permissive_stub())
  stub_module('CheckboxDialog', { fetchAndShow = function() end })
  stub_module('DownloadUnreadChaptersJobDialog', permissive_stub())
  stub_module('ErrorDialog', {
    show = function(_, message)
      record('error:' .. tostring(message))
    end,
  })
  stub_module('Icons', permissive_stub())
  stub_module('LoadingDialog', {
    showAndRunWithProgress = function(_, _, runnable)
      record('dialog')
      captured_runnable = runnable

      return runnable(function() end), false
    end,
    showAndRun = function(_, _, runnable)
      record('dialog')
      captured_runnable = runnable

      return runnable(function() end), false
    end,
  })
  stub_module('MangaInfoWidget', permissive_stub())
  stub_module('MangaReader', permissive_stub())
  stub_module('TrackingMenu', permissive_stub())
  stub_module('datastorage', { getDataDir = function() return '/tmp' end })
  stub_module('device', { screen = permissive_stub() })
  stub_module('ffi/sha2', permissive_stub())
  stub_module('ffi/util', { realpath = function(path) return path end, sleep = function() end })
  stub_module('gettext+', function(text) return text end)
  stub_module('jobs/DownloadChapter', permissive_stub())
  stub_module('jobs/DownloadSpecificChapters', permissive_stub())
  stub_module('jobs/DownloadUnreadChapters', permissive_stub())
  stub_module('logger', {
    info = function() end,
    warn = function() end,
    err = function() end,
    dbg = function() end,
  })
  stub_module('luasettings', permissive_stub())
  stub_module('testing', permissive_stub())
  stub_module('ui/bidi', permissive_stub())
  stub_module('ui/font', {
    getFace = function() return {} end,
  })
  stub_module('ui/network/manager', {
    isConnected = function() return true end,
  })
  stub_module('ui/time', {
    now = function() return 0 end,
    since = function() return 0 end,
    to_ms = function(value) return value end,
  })
  stub_module('ui/trapper', {
    wrap = function(_, fn)
      return (fn or _)()
    end,
    isWrapped = function() return true end,
  })
  stub_module('ui/uimanager', {
    show = function() end,
    close = function() end,
    setDirty = function() end,
  })
  stub_module('ui/widget/button', permissive_stub())
  stub_module('ui/widget/buttondialog', permissive_stub())
  stub_module('ui/widget/confirmbox', permissive_stub())
  stub_module('ui/widget/horizontalgroup', permissive_stub())
  stub_module('ui/widget/iconbutton', permissive_stub())
  stub_module('ui/widget/infomessage', permissive_stub())
  stub_module('ui/widget/inputdialog', permissive_stub())
  stub_module('utils/calcLastReadText', function() return '' end)
  stub_module('utils/filterChaptersByLang', function(chapters) return chapters end)
  stub_module('utils/findLastRead', function() return nil end)
  stub_module('utils/getChapterDisplayName', function(chapter) return chapter end)
  stub_module('utils/isBeforeChapter', function() return false end)
  stub_module('widgets/Menu', permissive_stub())
  stub_module('widgets/TitleBarButtonHeight', permissive_stub())
  stub_module('chapters/findNextChapter', function() return nil end)
  stub_module('chapters/findPreviousChapter', function() return nil end)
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