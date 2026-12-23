local NetworkMgr = require("ui/network/manager")

local function beforeWifi(callback)
  if NetworkMgr:isConnected() then
    callback()

    return
  end

  return NetworkMgr:beforeWifiAction(callback) ~= false
end

return beforeWifi
