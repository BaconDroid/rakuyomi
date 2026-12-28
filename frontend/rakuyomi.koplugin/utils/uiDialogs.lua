local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")

local function withLoading(message, fn)
  local loading = InfoMessage:new { text = message, dismissable = false }
  UIManager:show(loading)
  UIManager:forceRePaint()
  local response = fn()
  UIManager:close(loading)
  return response
end

local function showErrorInfo(prefix, response)
  UIManager:show(InfoMessage:new { text = prefix .. (response.message or "unknown error") })
end

return { withLoading = withLoading, showErrorInfo = showErrorInfo }
