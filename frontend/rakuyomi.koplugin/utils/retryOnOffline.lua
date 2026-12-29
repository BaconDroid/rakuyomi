local NetworkMgr = require("ui/network/manager")
local ErrorDialog = require("ErrorDialog")

local function retryOnOffline(response, retried, retry)
  if not NetworkMgr:isConnected() then
    if retried then
      ErrorDialog:show(response.message)

      return
    end

    local connection_pending = NetworkMgr.pending_connection
    local wifi_enable = NetworkMgr:beforeWifiAction(retry)

    if wifi_enable == false then
      ErrorDialog:show(response.message)
    elseif wifi_enable == nil and connection_pending then
      NetworkMgr:scheduleConnectivityCheck(retry)
    end

    return
  end

  ErrorDialog:show(response.message)
end

return retryOnOffline
