---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_cookie_sync_view(backend, events)
  local stubs = {}
  for name in ([[
    ffi/blitbuffer ui/widget/button ui/widget/confirmbox ui/font
    ui/widget/container/framecontainer ui/geometry ui/widget/horizontalgroup
    ui/widget/horizontalspan ui/widget/inputdialog ui/widget/overlapgroup device
    ui/widget/container/scrollablecontainer ui/size ui/widget/textboxwidget
    ui/widget/textwidget ui/widget/titlebar ui/widget/verticalgroup
    ui/widget/verticalspan
  ]]):gmatch('%S+') do
    stubs[name] = {}
  end
  stubs['widgets/FocusManagerWithTopZone'] = {
    extend = spec_helper.stub_extend,
  }
  stubs['ui/widget/infomessage'] = {
    new = function(_, options) return options end,
  }
  stubs['ui/uimanager'] = {
    show = function(_, widget)
      table.insert(events, { 'show', widget.text })
    end,
    close = function(_, widget)
      table.insert(events, { 'close', widget.text })
    end,
    forceRePaint = function()
      table.insert(events, { 'repaint' })
    end,
  }
  stubs['gettext+'] = function(text) return text end
  stubs['Backend'] = backend

  return spec_helper.load_module('CookieSyncView', stubs)
end

describe('CookieSyncView shared sync flow', function()
  it('shows loading, success and only calls on_success on success', function()
    local events = {}
    local on_success = 0
    local backend = {
      syncCookies = function()
        return { type = 'SUCCESS', body = { domains = { 'a', 'b' } } }
      end,
    }
    local CookieSyncView = load_cookie_sync_view(backend, events)
    CookieSyncView.syncCookies(function() on_success = on_success + 1 end)

    assert.are.equal(1, on_success)
    assert.are.same({
      { 'show', 'Syncing cookies...' },
      { 'repaint' },
      { 'close', 'Syncing cookies...' },
      { 'show', 'Synced cookies for 2 domain(s).' },
    }, events)
  end)

  it('reports errors without invoking on_success', function()
    local events = {}
    local on_success = 0
    local backend = {
      syncCookies = function()
        return { type = 'ERROR', message = 'boom' }
      end,
    }
    local CookieSyncView = load_cookie_sync_view(backend, events)
    CookieSyncView.syncCookies(function() on_success = on_success + 1 end)

    assert.are.equal(0, on_success)
    assert.are.same({
      { 'show', 'Syncing cookies...' },
      { 'repaint' },
      { 'close', 'Syncing cookies...' },
      { 'show', 'Failed to sync cookies: boom' },
    }, events)
  end)

  it('refreshes only after a successful doSync', function()
    local fetched = 0
    local success_view = load_cookie_sync_view({
      syncCookies = function() return { type = 'SUCCESS', body = { domains = {} } } end,
    }, {})
    success_view.doSync({
      fetchAndShow = function() fetched = fetched + 1 end,
    })
    assert.are.equal(1, fetched)

    local error_view = load_cookie_sync_view({
      syncCookies = function() return { type = 'ERROR', message = 'nope' } end,
    }, {})
    error_view.doSync({
      fetchAndShow = function() fetched = fetched + 1 end,
    })
    assert.are.equal(1, fetched)
  end)
end)
