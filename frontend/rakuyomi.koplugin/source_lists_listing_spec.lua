---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_source_lists_listing(dialog, ui)
  local stubs = {
    ['ui/widget/buttondialog'] = {
      new = function(_, options)
        dialog.options = options
        return options
      end,
    },
    ['ui/widget/inputdialog'] = {},
    ['ui/uimanager'] = ui,
    ['gettext+'] = function(text) return text end,
    Backend = {},
    ErrorDialog = {},
    ['widgets/Listing'] = { extend = spec_helper.stub_extend },
  }

  return spec_helper.load_module('SourceListsListing', stubs)
end

describe('SourceListsListing.chooseSourceListType', function()
  it('lists source types in order and adds the selected type', function()
    local dialog = {}
    local closed = {}
    local events = {}
    local ui = {
      show = function() end,
      close = function(_, widget)
        table.insert(closed, widget)
        table.insert(events, 'close')
      end,
    }
    local SourceListsListing = load_source_lists_listing(dialog, ui)
    local added = {}
    local view = {
      addSourceList = function(_, url, source_type)
        table.insert(added, { url, source_type })
        table.insert(events, 'add')
      end,
    }

    SourceListsListing.chooseSourceListType(view, 'https://example.com/list.json')

    local row = dialog.options.buttons[1]
    assert.are.equal(4, #row)
    local labels = {}
    for _, button in ipairs(row) do
      labels[#labels + 1] = button.text
      button.callback()
      assert.are.equal(dialog.options, closed[#closed])
    end
    assert.are.same({ 'Aidoku', 'LNReader', 'MangaYomi', 'Keiyoushi' }, labels)
    local expected_types = { 'aidoku', 'lnreader', 'mangayomi', 'keiyoushi' }
    for i, source_type in ipairs(expected_types) do
      assert.are.same({ 'https://example.com/list.json', source_type }, added[i])
    end
    assert.are.same({ 'close', 'add', 'close', 'add', 'close', 'add', 'close', 'add' }, events)
  end)
end)
