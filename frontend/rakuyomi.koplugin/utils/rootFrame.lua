local Blitbuffer = require("ffi/blitbuffer")
local FrameContainer = require("ui/widget/container/framecontainer")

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
