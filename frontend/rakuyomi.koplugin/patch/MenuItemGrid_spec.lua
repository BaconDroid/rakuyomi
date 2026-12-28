---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_menu_item_grid()
  local stubs = {
    ["ui/gesturerange"] = {},
    ["ui/widget/verticalgroup"] = {},
    ["ui/widget/verticalspan"] = {},
    ["ui/size"] = {},
    ["ui/widget/textwidget"] = {},
    ["MenuItem"] = { extend = spec_helper.stub_extend },
    ["device"] = {
      screen = {
        scaleBySize = function(_, value) return value * 2 end,
      },
    },
    ["ui/font"] = {},
    ["ui/widget/container/framecontainer"] = {},
    ["ffi/blitbuffer"] = {},
    ["ui/widget/horizontalgroup"] = {},
    ["ui/widget/horizontalspan"] = {},
    ["patch/MenuItemCover"] = {},
  }
  return spec_helper.load_module("patch/MenuItemGrid", stubs)
end

describe("MenuItemGrid.getTextHeight", function()
  local MenuItemGrid = load_menu_item_grid()

  local function get_text_height(settings)
    local previous = rawget(_G, "G_reader_settings")
    _G.G_reader_settings = {
      readSetting = function(_, key, default)
        if settings[key] ~= nil then return settings[key] end
        return default
      end,
    }
    local ok, height = pcall(MenuItemGrid.getTextHeight, MenuItemGrid)
    _G.G_reader_settings = previous
    assert(ok, height)
    return height
  end

  it("reserves title, metadata or no height", function()
    assert.are.equal(88, get_text_height({}))
    assert.are.equal(40, get_text_height({
      rakuyomi_grid_show_title = false,
      rakuyomi_grid_show_metadata = true,
    }))
    assert.are.equal(0, get_text_height({
      rakuyomi_grid_show_title = false,
      rakuyomi_grid_show_metadata = false,
    }))
  end)
end)
