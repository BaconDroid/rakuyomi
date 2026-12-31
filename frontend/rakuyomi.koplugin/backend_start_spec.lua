---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local stubs = {
  ['gettext+'] = function(text) return text end,
  logger = { info = function() end, err = function() end },
  ['ui/widget/confirmbox'] = { new = function(_, o) return o end },
  ['ui/widget/textviewer'] = { new = function(_, o) return o end },
}

describe('BackendStart', function()
  local function load(backend, shown)
    stubs.Backend = backend
    stubs['ui/uimanager'] = {
      show = function(_, widget) shown.widget = widget end,
      close = function() end,
      scheduleIn = function(_, _, callback) shown.scheduled = callback end,
    }
    stubs.ErrorDialog = {
      show = function(_, text, callback)
        shown.text = text
        shown.callback = callback
      end,
    }
    local ok, loaded = pcall(spec_helper.load_module, 'BackendStart', stubs)
    assert(ok, loaded)
    return loaded
  end

  it('runs on_ready when the backend is initialized', function()
    local ready = false
    local BackendStart = load({
      getBackend = function() end,
      getInitialized = function() return true end,
    }, {})
    local result = BackendStart.whenReady(function() ready = true end)
    assert.is_true(result)
    assert.is_true(ready)
  end)

  it('shows the start error when the backend is not initialized', function()
    local shown = {}
    local BackendStart = load({
      getBackend = function() end,
      getInitialized = function() return false end,
      getStartProblem = function() return nil end,
      getLogs = function() return 'logs' end,
      cleanup = function() end,
    }, shown)
    local ready = false
    local result = BackendStart.whenReady(function() ready = true end)
    assert.is_false(result)
    assert.is_false(ready)
    assert.truthy(shown.widget.text:find('could not start', 1, true))
    local details = shown.widget.other_buttons[1][1]
    details.callback()
    assert.equal('logs', shown.widget.text)
  end)

  it('waits with a cancelable dialog while sources are loading', function()
    local shown = {}
    local BackendStart = load({
      getBackend = function() end,
      getInitialized = function() return false end,
      getStartProblem = function() return 'starting' end,
    }, shown)
    local result = BackendStart.whenReady(function() end)
    assert.is_true(result)
    assert.is_truthy(shown.widget)
    assert.is_truthy(shown.scheduled)
  end)
end)
