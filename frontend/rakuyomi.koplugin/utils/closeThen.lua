local UIManager = require("ui/uimanager")

local function closeThen(dialog, fn)
  UIManager:close(dialog)
  return fn()
end

return closeThen
