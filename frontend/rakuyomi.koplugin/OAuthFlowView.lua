local Blitbuffer = require("ffi/blitbuffer")
local Button = require("ui/widget/button")
local CenterContainer = require("ui/widget/container/centercontainer")
local FocusManager = require("widgets/FocusManagerWithTopZone")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InfoMessage = require("ui/widget/infomessage")
local OverlapGroup = require("ui/widget/overlapgroup")
local QRWidget = require("ui/widget/qrwidget")
local Screen = require("device").screen
local ScrollableContainer = require("ui/widget/container/scrollablecontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Trapper = require("ui/trapper")
local _ = require("gettext+")

local Backend = require("Backend")
local TrackingServices = require("TrackingServices")
local uiDialogs = require("utils/uiDialogs")

local TOKEN_FIELDS = {
  anilist = {},
  myanimelist = { "refresh_token", "client_id" },
  shikimori = { "refresh_token" },
  bangumi = { "refresh_token" },
  mangabaka = { "refresh_token", "client_id" },
}

local OAuthFlowView = FocusManager:extend {
  service = nil,
  session_id = nil,
  bridge_url = nil,
  on_return_callback = nil,
}

function OAuthFlowView:init()
  self.dimen = Geom:new {
    x = 0, y = 0,
    w = Screen:getWidth(),
    h = Screen:getHeight(),
  }

  if self.dimen.w == Screen:getWidth() and self.dimen.h == Screen:getHeight() then
    self.covers_fullscreen = true
  end

  local border_size = Size.border.window
  local padding = Size.padding.large
  self.inner_dimen = Geom:new {
    w = self.dimen.w - 2 * border_size,
    h = self.dimen.h - 2 * border_size,
  }

  local service_name = TrackingServices.getLabel(self.service)

  local title_bar = TitleBar:new {
    width = self.dimen.w,
    title = _("Sign in with ") .. service_name,
    with_bottom_line = true,
    left_icon = "chevron.left",
    left_icon_tap_callback = function()
      self:onReturn()
    end,
    close_callback = function()
      self:onClose()
    end,
  }

  local widgets = VerticalGroup:new { align = "left" }

  -- Instruction text
  table.insert(widgets, TextBoxWidget:new {
    text = _("Scan this QR code on your phone to sign in."),
    face = Font:getFace("cfont", 24),
    width = self.dimen.w - 2 * padding,
    alignment = "left",
  })
  table.insert(widgets, VerticalSpan:new { width = Size.padding.large })

  -- QR code — use QRWidget directly (QRMessage is modal and captures all taps)
  if self.bridge_url then
    local frame_padding = Size.padding.large
    local max_qr = Screen:scaleBySize(200)
    local qr_size = math.min(self.dimen.w - 2 * padding - 2 * frame_padding, max_qr)
    table.insert(widgets, CenterContainer:new {
      dimen = Geom:new { w = self.dimen.w - 2 * padding, h = qr_size + 2 * frame_padding },
      FrameContainer:new {
        background = Blitbuffer.COLOR_WHITE,
        padding = frame_padding,
        QRWidget:new {
          text = self.bridge_url,
          width = qr_size,
          height = qr_size,
        },
      },
    })
  else
    table.insert(widgets, TextWidget:new {
      text = _("Error: No bridge URL available."),
      face = Font:getFace("cfont", 20),
      width = self.dimen.w - 2 * padding,
    })
  end

  table.insert(widgets, VerticalSpan:new { width = Size.padding.large })

  -- Status text
  self.status_widget = TextBoxWidget:new {
    text = _("Scan the QR code, then check sign-in status."),
    face = Font:getFace("cfont", 20),
    width = self.dimen.w - 2 * padding,
    alignment = "left",
  }
  table.insert(widgets, self.status_widget)

  table.insert(widgets, VerticalSpan:new { width = Size.span.vertical_default })

  -- Manual check button
  table.insert(widgets, Button:new {
    text = _("Check sign-in status"),
    callback = function()
      self:doPoll()
    end,
    margin = Size.margin.button,
    bordersize = Size.border.button,
    width = self.dimen.w - 2 * padding - Size.border.button,
  })

  local scrollable = ScrollableContainer:new {
    dimen = Geom:new {
      w = self.dimen.w,
      h = self.dimen.h - title_bar.dimen.h,
    },
    ScrollThroughPages = true,
    padding = padding,
    widgets,
  }

  local content = OverlapGroup:new {
    allow_mirroring = false,
    dimen = self.inner_dimen:copy(),
    VerticalGroup:new {
      align = "left",
      title_bar,
      HorizontalGroup:new {
        HorizontalSpan:new { width = padding },
        scrollable,
      },
    },
  }

  self[1] = FrameContainer:new {
    show_parent = self,
    width = self.dimen.w,
    height = self.dimen.h,
    padding = 0,
    margin = 0,
    bordersize = border_size,
    focusable = true,
    background = Blitbuffer.COLOR_WHITE,
    content,
  }

  scrollable.show_parent = self

  UIManager:setDirty(self, "ui")
end

function OAuthFlowView:onClose()
  UIManager:close(self)
  if self.on_return_callback then
    self.on_return_callback()
  end
end

function OAuthFlowView:onReturn()
  self:onClose()
end

function OAuthFlowView:doPoll()
  if not self.session_id then return end

  self:updateStatus(_("Checking..."))

  Trapper:wrap(function()
    local resp = Backend.pollOAuthStatus(self.session_id)

    if resp.type == "ERROR" then
      self:updateStatus(_("Network error. Please try again."))
      return
    end

    local body = resp.body
    if type(body) ~= "table" or not body.status then
      self:updateStatus(_("Invalid response. Please try again."))
      return
    end

    if body.status == "pending" then
      self:updateStatus(_("Waiting for sign-in. Scan the QR code, then tap Check."))
    elseif body.status == "completed" then
      local success = self:saveTokens(body)
      if success then
        self:updateStatus(_("Sign-in successful!"))
        UIManager:scheduleIn(1.5, function()
          self:onClose()
        end)
      else
        self:updateStatus(_("Failed to save tokens. Please try again."))
      end
    elseif body.status == "error" then
      self:updateStatus(_("Error: ") .. (body.message or "unknown"))
    end
  end)
end

function OAuthFlowView:updateStatus(text)
  if self.status_widget then
    self.status_widget:setText(text)
    UIManager:setDirty(self, "ui")
  end
end

function OAuthFlowView:saveTokens(body)
  local settings = Backend.getSettings()
  if settings.type == "ERROR" then return false end

  local s = settings.body
  if not s then return false end

  if not body.tokens or not TOKEN_FIELDS[self.service] then return false end

  local fields = TOKEN_FIELDS[self.service]
  local target = s[self.service] or {}
  target.access_token = body.tokens.access_token
  for _, field in ipairs(fields) do
    if body.tokens[field] then
      target[field] = body.tokens[field]
    end
  end
  s[self.service] = target

  Backend.setSettings(s)
  return true
end

--- Start the OAuth flow for a given service.
--- @param service string "anilist" | "myanimelist" | "shikimori" | "bangumi" | "mangabaka"
--- @param on_return_callback function|nil
function OAuthFlowView:startFlow(service, on_return_callback)
  local resp = uiDialogs.withLoading(_("Creating sign-in session..."), function()
    return Backend.startOAuthSession(service)
  end)

  if resp.type == "ERROR" then
    uiDialogs.showErrorInfo(_("Failed to start sign-in: "), resp)
    return
  end

  if not resp.body or not resp.body.session_id then
    UIManager:show(InfoMessage:new {
      text = _("Invalid response from server. Please try again."),
    })
    return
  end

  local ui = OAuthFlowView:new {
    service = service,
    session_id = resp.body.session_id,
    bridge_url = resp.body.bridge_url,
    on_return_callback = on_return_callback,
  }
  UIManager:show(ui)
end

return OAuthFlowView
