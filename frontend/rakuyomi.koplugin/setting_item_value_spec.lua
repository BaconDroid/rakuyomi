---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_setting_item_value(dialog_state, ui)
  local stubs = {}
  for name in ([[
    ui/widget/checkmark ui/gesturerange ui/font ui/widget/pathchooser
    ui/widget/radiobuttonwidget ui/widget/spinwidget ui/widget/textboxwidget
    ui/widget/textwidget ui/widget/button ui/widget/confirmbox ui/trapper
    LoadingDialog Backend ErrorDialog ui/widget/infomessage CheckboxDialog Icons
  ]]):gmatch('%S+') do
    stubs[name] = {}
  end
  stubs['ui/widget/container/inputcontainer'] = {
    extend = spec_helper.stub_extend,
  }
  stubs['ui/widget/inputdialog'] = {
    new = function(_, options)
      dialog_state.dialog = options
      options.getInputText = function() return dialog_state.input_text end
      options.onShowKeyboard = function(dialog) dialog.keyboard_shown = true end
      return options
    end,
  }
  stubs['ui/uimanager'] = ui
  stubs['gettext+'] = function(text) return 'T:' .. text end

  return spec_helper.load_module('widgets/SettingItemValue', stubs)
end

local function make_ui(ui_state)
  return {
    show = function(_, dialog) ui_state.shown = dialog end,
    close = function(_, dialog) table.insert(ui_state.closed, dialog) end,
    nextTick = function(_, fn) table.insert(ui_state.ticks, fn) end,
  }
end

describe('SettingItemValue input dialogs', function()
  it('shows translated string labels and saves raw input', function()
    local dialog_state = { input_text = 'new value' }
    local ui_state = { closed = {}, ticks = {} }
    local SettingItemValue = load_setting_item_value(dialog_state, make_ui(ui_state))
    local updated = {}
    local view = {
      value_definition = { type = 'string', title = 'Title', placeholder = 'Hint' },
      getCurrentValue = function() return 'old value' end,
      updateCurrentValue = function(_, value) table.insert(updated, value) end,
    }

    SettingItemValue.onTap(view)

    local dialog = dialog_state.dialog
    assert.are.equal('Title', dialog.title)
    assert.are.equal('old value', dialog.input)
    assert.are.equal('Hint', dialog.input_hint)
    assert.are.equal('T:Cancel', dialog.buttons[1][1].text)
    assert.are.equal('T:Save', dialog.buttons[1][2].text)
    assert.is_true(dialog.deny_keyboard_hiding)
    assert.are.equal(dialog, ui_state.shown)
    assert.are.equal(1, #ui_state.ticks)

    ui_state.ticks[1]()
    assert.is_nil(dialog.deny_keyboard_hiding)
    assert.is_true(dialog.keyboard_shown)

    dialog.buttons[1][2].callback()
    assert.are.equal(dialog, ui_state.closed[1])
    assert.are.same({ 'new value' }, updated)
  end)

  it('uses translated list labels and splits saved input on newlines', function()
    local dialog_state = { input_text = 'one\ntwo' }
    local ui_state = { closed = {}, ticks = {} }
    local SettingItemValue = load_setting_item_value(dialog_state, make_ui(ui_state))
    local updated = {}
    local view = {
      value_definition = { type = 'list', title = 'List', placeholder = 'Lines' },
      getCurrentValue = function() return { 'alpha', 'beta' } end,
      updateCurrentValue = function(_, value) table.insert(updated, value) end,
    }

    SettingItemValue.onTap(view)

    local dialog = dialog_state.dialog
    assert.are.equal('alpha\nbeta', dialog.input)
    assert.are.equal('T:Cancel', dialog.buttons[1][1].text)
    assert.are.equal('T:Save', dialog.buttons[1][2].text)
    assert.is_true(dialog.deny_keyboard_hiding)

    dialog.buttons[1][1].callback()
    assert.are.equal(dialog, ui_state.closed[1])
    assert.are.same({}, updated)

    dialog.buttons[1][2].callback()
    assert.are.same({ { 'one', 'two' } }, updated)
  end)
end)
