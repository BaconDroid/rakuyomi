---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_listing(ui_state)
  local stubs = {
    ['ui/widget/buttondialog'] = {},
    device = { screen = {} },
    ['ui/uimanager'] = {
      close = function(_, widget) ui_state.closed = widget end,
      show = function(_, widget) ui_state.shown = widget end,
    },
    ['gettext+'] = function(text) return text end,
    Backend = {},
    ErrorDialog = { showIfError = function() return false end },
    ['widgets/Menu'] = {
      extend = spec_helper.stub_extend,
    },
    testing = { emitEvent = function(_, event) ui_state.event = event end },
  }

  return spec_helper.load_module('widgets/Listing', stubs)
end

describe('Listing on_return_callback propagation', function()
  it('passes the callback through fetchAndShow and invokes it on close', function()
    local ui_state = {}
    local Listing = load_listing(ui_state)
    local Class = {
      new = function(_, fields)
        ui_state.created = fields
        return fields
      end,
    }
    local callback_calls = 0
    local callback = function() callback_calls = callback_calls + 1 end

    Listing.fetchAndShow(
      Class,
      function() return { type = 'SUCCESS', body = {} } end,
      function() return { value = 42 } end,
      callback,
      'listing_shown'
    )

    local created = ui_state.created
    assert.are.equal(42, created.value)
    assert.is_true(created.covers_fullscreen)
    assert.are.equal(callback, created.on_return_callback)
    assert.are.equal(created, ui_state.shown)
    assert.are.equal('listing_shown', ui_state.event)

    Listing.onClose(created)
    assert.are.equal(created, ui_state.closed)
    assert.are.equal(1, callback_calls)

    Listing.onClose(created, false)
    assert.are.equal(1, callback_calls)
  end)
end)
