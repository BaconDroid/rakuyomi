---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function passthrough_new()
  return { new = function(_, options) return options end }
end

local function load_dialog_menu_item()
  local stubs = {
    ["MenuItem"] = {
      extend = spec_helper.stub_extend,
      font = "smallinfofont",
    },
    ["ui/widget/container/underlinecontainer"] = passthrough_new(),
    ["ui/widget/horizontalgroup"] = passthrough_new(),
    ["ui/widget/overlapgroup"] = passthrough_new(),
    ["ui/widget/container/leftcontainer"] = passthrough_new(),
    ["ui/gesturerange"] = passthrough_new(),
    ["ui/font"] = {
      getFace = function(_, face) return "face:" .. tostring(face) end,
    },
    ["ui/size"] = { padding = { fullscreen = 10 } },
    ["ui/geometry"] = passthrough_new(),
    ["ffi/blitbuffer"] = { COLOR_DARK_GRAY = "dark_gray" },
    ["ui/widget/textwidget"] = {
      new = function(_, options)
        local widget = {
          text = options.text,
          face = options.face,
          fgcolor = options.fgcolor,
          max_width = options.max_width,
        }
        function widget:getSize() return { w = #options.text, h = 12 } end
        return widget
      end,
    },
  }
  return spec_helper.load_module("widgets/DialogMenuItem", stubs)
end

describe("DialogMenuItem", function()
  local DialogMenuItem = load_dialog_menu_item()

  local function new_item(options)
    local item = spec_helper.stub_extend(DialogMenuItem, options)
    item:init()
    return item
  end

  it("registers hold only when on_hold is set and dispatches row callbacks", function()
    local calls = {}
    local item = new_item {
      text = "Favorites",
      dimen = { x = 0, y = 0, w = 300, h = 50 },
      on_tap = function() calls.tap = true end,
      on_hold = function() calls.hold = true end,
    }

    assert.are.equal("tap", item.ges_events.TapSelect[1].ges)
    assert.are.equal("hold", item.ges_events.HoldSelect[1].ges)
    assert.are.equal("pan", item.ges_events.Pan[1].ges)
    assert.is_true(item:onTapSelect())
    assert.is_true(item:onHoldSelect())
    assert.is_true(calls.tap)
    assert.is_true(calls.hold)

    local tap_only = new_item {
      text = "Reading",
      dimen = { x = 0, y = 0, w = 300, h = 50 },
      on_tap = function() end,
    }
    assert.is_nil(tap_only.ges_events.HoldSelect)
    assert.are.not_nil(tap_only.ges_events.TapSelect)
  end)

  it("reserves trailing width for the row text and builds empty text", function()
    local item = new_item {
      text = "Favorites",
      dimen = { x = 0, y = 0, w = 300, h = 50 },
      trailing_table = { kind = "button" },
      trailing_width = 38,
      on_tap = function() end,
    }
    local overlap = item._underline_container[1][1]
    assert.are.equal(242, overlap[1][1].max_width)
    assert.are.equal(item.trailing_table, overlap[2])

    local widget = DialogMenuItem.emptyText("No playlists yet.")
    assert.are.equal("No playlists yet.", widget.text)
    assert.are.equal("face:smallffont", widget.face)
    assert.are.equal("dark_gray", widget.fgcolor)
    assert.are.same({ w = 17, h = 12 }, widget.dimen)
  end)
end)
