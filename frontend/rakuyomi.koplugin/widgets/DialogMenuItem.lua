local MenuItem = require("MenuItem")
local UnderlineContainer = require("ui/widget/container/underlinecontainer")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local OverlapGroup = require("ui/widget/overlapgroup")
local TextWidget = require("ui/widget/textwidget")
local LeftContainer = require("ui/widget/container/leftcontainer")
local GestureRange = require("ui/gesturerange")
local Font = require("ui/font")
local Size = require("ui/size")
local Geom = require("ui/geometry")
local Blitbuffer = require("ffi/blitbuffer")

--- @class DialogMenuItem: MenuItem
--- @field on_tap fun(): nil|nil
--- @field on_hold fun(): nil|nil
--- @field text string
--- @field trailing_table table|nil Widget shown on the right of the row
--- @field trailing_width number|nil Width reserved for trailing_table
local DialogMenuItem = MenuItem:extend {
  on_tap = nil,
  on_hold = nil,
}

function DialogMenuItem:init()
  local ges_events = {
    TapSelect = {
      GestureRange:new {
        ges = "tap",
        range = self.dimen,
      },
    },
    Pan = {
      GestureRange:new {
        ges = "pan",
        range = self.dimen,
      }
    },
  }
  if self.on_hold then
    ges_events.HoldSelect = {
      GestureRange:new {
        ges = "hold",
        range = self.dimen,
      },
    }
  end
  self.ges_events = ges_events

  local face = Font:getFace(self.font)
  self.content_width = self.dimen.w - 2 * Size.padding.fullscreen
  local text_width = self.content_width - (self.trailing_width or 0)

  self._underline_container = UnderlineContainer:new {
    color = self.line_color,
    linesize = self.linesize,
    vertical_align = "center",
    padding = 0,
    dimen = Geom:new {
      x = 0, y = 0,
      w = self.content_width,
      h = self.dimen.h
    },
    HorizontalGroup:new {
      align = "center",
      OverlapGroup:new {
        dimen = Geom:new { w = self.content_width, h = self.dimen.h },
        LeftContainer:new {
          dimen = Geom:new { w = self.content_width, h = self.dimen.h },
          TextWidget:new {
            text = self.text,
            face = face,
            max_width = text_width,
          },
        },
        self.trailing_table,
      },
    },
  }

  self[1] = self._underline_container
end

function DialogMenuItem:onTapSelect()
  if self.on_tap then self.on_tap() end
  return true
end

function DialogMenuItem:onHoldSelect()
  if self.on_hold then self.on_hold() end
  return true
end

--- Placeholder text for an empty options list.
--- @param text string
--- @return table
function DialogMenuItem.emptyText(text)
  local widget = TextWidget:new {
    text = text,
    face = Font:getFace("smallffont"),
    fgcolor = Blitbuffer.COLOR_DARK_GRAY,
  }
  widget.dimen = widget:getSize()
  return widget
end

return DialogMenuItem
