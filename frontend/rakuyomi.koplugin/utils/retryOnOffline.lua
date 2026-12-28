local NetworkMgr = require("ui/network/manager")
local ErrorDialog = require("ErrorDialog")

--- Handles a failed network response, retrying once after Wi-Fi reconnects.
--- Shows the error when already online, when the retry also failed, or when
--- the Wi-Fi action setting prevents reconnecting.
--- @param response ErrorResponse
--- @param retried boolean|nil whether this call is the retry after a reconnect
--- @param retry fun() retry callback re-entering the failed operation
local function retryOnOffline(response, retried, retry)
  if not NetworkMgr:isConnected() then
    if retried then
      -- The reconnect retry also failed while offline: stop here.
      ErrorDialog:show(response.message)

      return
    end

    -- The operation failed because we're offline. Try to get back online
    -- (honoring the "action when Wi-Fi is off" setting), then retry once.
    local connection_pending = NetworkMgr.pending_connection
    local wifi_enable = NetworkMgr:beforeWifiAction(retry)

    if wifi_enable == false then
      ErrorDialog:show(response.message)
    elseif wifi_enable == nil and connection_pending then
      -- beforeWifiAction dropped our retry callback (EBUSY) because a
      -- previous connection attempt is still ongoing. Queue the retry for
      -- when it finishes instead of silently giving up.
      NetworkMgr:scheduleConnectivityCheck(retry)
    end

    return
  end

  ErrorDialog:show(response.message)
end

return retryOnOffline
