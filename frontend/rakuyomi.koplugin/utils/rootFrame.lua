local Blitbuffer = require("ffi/blitbuffer")
local FrameContainer = require("ui/widget/container/framecontainer")

--- Builds the full-size white root frame shared by the fullscreen views.
--- @param owner table The view whose `dimen` sizes the frame and shows it.
--- @param border_size number Window border width, in pixels.
--- @param content table The frame's single child widget.
--- @return table
local function rootFrame(owner, border_size, content)
  return FrameContainer:new {
    show_parent = owner,
    width = owner.dimen.w,
    height = owner.dimen.h,
    padding = 0,
    margin = 0,
    bordersize = border_size,
    focusable = true,
    background = Blitbuffer.COLOR_WHITE,
    content,
  }
end

return rootFrame
