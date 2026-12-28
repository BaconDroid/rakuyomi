local logger = require("logger")
local ltn12 = require("ltn12")
local socket_http = require("socket.http")

local PORT = 8787
local HOST = "127.0.0.1"
local BASE_URL = "http://" .. HOST .. ":" .. PORT

--- @class AndroidServer: Server
--- @field logBuffer string[]
local AndroidServer = {}

function AndroidServer:new(error_logs)
  return setmetatable({ logBuffer = error_logs or {} }, { __index = self })
end

function AndroidServer:request(request)
  local url = BASE_URL .. (request.path or "/")
  local method = request.method or "GET"
  local headers = {}

  if request.headers then
    for k, v in pairs(request.headers) do
      headers[k] = v
    end
  end

  local response = {}
  local request_table = {
    url = url,
    method = method,
    headers = headers,
    sink = ltn12.sink.table(response),
    timeout = request.timeout_seconds or 60,
  }

  if request.body then
    request_table.source = ltn12.source.string(request.body)
  end
  local ok, status = socket_http.request(request_table)

  if not ok then
    return {
      type = "ERROR",
      message = tostring(status or "connection refused"),
    }
  end

  return {
    type = "RESPONSE",
    status = status,
    body = table.concat(response),
  }
end

function AndroidServer:getLogBuffer()
  return self.logBuffer
end

function AndroidServer:stop()
  local android = require("android")
  android.openLink("rakuyomi_bridge://stop")

  return true
end

--- @class AndroidPlatform: Platform
local AndroidPlatform = {}
local BRIDGE_START_GRACE_SECONDS = 30
local bridge_started_at = nil

local function is_server_running(server, timeout)
  local success, resp = pcall(server.request, server, {
    path = "/health-check",
    timeout_seconds = timeout,
  })

  return success and resp and resp.type == "RESPONSE"
end

--- @return AndroidServer|nil server
--- @return "starting"|"unreachable"|nil problem
function AndroidPlatform:startServer()
  local server = AndroidServer:new()

  if is_server_running(server, 2) then
    bridge_started_at = nil
    logger.info("Successfully connected to Rakuyomi Bridge server at", BASE_URL)

    return server
  end

  if bridge_started_at ~= nil and os.time() - bridge_started_at >= BRIDGE_START_GRACE_SECONDS then
    bridge_started_at = nil
    logger.warn("Rakuyomi Bridge does not answer", BRIDGE_START_GRACE_SECONDS,
      "s after it was started")

    return nil, "unreachable"
  end

  if bridge_started_at == nil then
    logger.info("Rakuyomi Bridge does not answer at", BASE_URL, "- starting it")
    local android = require("android")
    android.openLink("rakuyomi_bridge://start")
    bridge_started_at = os.time()
  end

  return nil, "starting"
end

return AndroidPlatform
