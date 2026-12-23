---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_error_dialog()
  local stubs = {
    ['ui/widget/infomessage'] = { new = function() return {} end },
    ['ui/widget/confirmbox'] = { new = function() return {} end },
    ['ui/uimanager'] = { show = function() end, close = function() end },
    ['gettext+'] = function(text) return text end,
  }
  return spec_helper.load_module('ErrorDialog', stubs)
end

describe('ErrorDialog.showIfError', function()
  it('returns false without showing a dialog on non-error responses', function()
    local ErrorDialog = load_error_dialog()
    local shown = 0
    ErrorDialog.show = function() shown = shown + 1 end

    assert.is_false(ErrorDialog:showIfError({ type = 'SUCCESS' }))
    assert.are.equal(0, shown)
  end)

  it('shows the error dialog and returns true on ERROR responses', function()
    local ErrorDialog = load_error_dialog()
    local shown_message
    ErrorDialog.show = function(_, message) shown_message = message end

    assert.is_true(ErrorDialog:showIfError({ type = 'ERROR', message = 'boom' }))
    assert.are.equal('boom', shown_message)
  end)
end)
