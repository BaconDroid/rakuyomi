local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")
local _ = require("gettext+")

local BackendStart = {}

function BackendStart.showStartErrorDialog()
  ErrorDialog:show(
    _("Oops!") .. _("Rakuyomi encountered an issue while starting up!") .. "\n" ..
    _("Here are some messages that might help identify the problem:") .. "\n\n" ..
    Backend.getLogs(),
    function()
      Backend.cleanup()
      Backend.getBackend()
    end
  )
end

--- @param on_ready fun()
function BackendStart.whenReady(on_ready)
  Backend.getBackend()
  if not Backend.getInitialized() then
    BackendStart.showStartErrorDialog()

    return
  end

  on_ready()
end

return BackendStart
