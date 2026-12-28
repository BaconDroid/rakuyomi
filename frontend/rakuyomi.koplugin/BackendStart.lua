local UIManager = require("ui/uimanager")
local ConfirmBox = require("ui/widget/confirmbox")
local logger = require("logger")
local _ = require("gettext+")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")

local START_CHECK_INTERVAL_SECONDS = 1
local start_dialog = nil

local BackendStart = {}

local function closeStartDialog()
  if start_dialog ~= nil then
    UIManager:close(start_dialog)
    start_dialog = nil
  end
end

local function startBackend()
  local error_message
  local ok = xpcall(Backend.getBackend, function(err)
    error_message = tostring(err)
    logger.err("starting Rakuyomi failed:", debug.traceback(error_message, 2))
  end)

  return ok, error_message
end

function BackendStart.showStartErrorDialog(on_ready)
  ErrorDialog:show(
    _("Oops!") .. _("Rakuyomi encountered an issue while starting up!") .. "\n" ..
    _("Here are some messages that might help identify the problem:") .. "\n\n" ..
    Backend.getLogs(),
    function()
      Backend.cleanup()
      BackendStart.whenReady(on_ready)
    end
  )
end

--- @param on_ready fun()
--- @return boolean
function BackendStart.whenReady(on_ready)
  if start_dialog ~= nil then
    return false
  end

  local wait_started_at = os.time()
  local cancelled = false

  local function check()
    if cancelled then
      return false
    end

    local ok, error_message = startBackend()
    if not ok then
      closeStartDialog()
      ErrorDialog:show(_("Rakuyomi could not start.") .. "\n\n" .. error_message)

      return false
    end

    if Backend.getInitialized() then
      if start_dialog ~= nil then
        logger.info("Rakuyomi server ready after", os.time() - wait_started_at, "s")
      end
      closeStartDialog()
      on_ready()

      return true
    end

    local problem = Backend.getStartProblem()
    if problem == "starting" then
      if start_dialog == nil then
        logger.info("Rakuyomi server is starting, waiting for it")
        start_dialog = ConfirmBox:new({
          text = _("Rakuyomi is starting..."),
          icon = "notice-info",
          no_ok_button = true,
          dismissable = false,
          cancel_callback = function()
            cancelled = true
            start_dialog = nil
            logger.info("Rakuyomi start cancelled after", os.time() - wait_started_at, "s")
          end,
        })
        UIManager:show(start_dialog)
      end
      UIManager:scheduleIn(START_CHECK_INTERVAL_SECONDS, check)

      return true
    end

    closeStartDialog()
    if problem == "unreachable" then
      ErrorDialog:show(_("Rakuyomi Bridge does not answer. Please open the Rakuyomi Bridge app."))
    else
      logger.err("Rakuyomi could not start:", Backend.getLogs())
      BackendStart.showStartErrorDialog(on_ready)
    end

    return false
  end

  return check()
end

return BackendStart
