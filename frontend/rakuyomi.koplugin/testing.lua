local C = require("ffi").C
local ffi = require("ffi")
require("ffi/posix_h")
local serpent = require("ffi/serpent")
local rapidjson = require("rapidjson")

local UIManager = require("ui/uimanager")
local logger = require("logger")

local NullTesting = {
  init = function() end,
  dumpVisibleUI = function() end,
  emitEvent = function(__, _) end
}

local Testing = {}

local function logErrno(context)
  local errno = ffi.errno()
  logger.warn(context, ffi.string(C.strerror(errno)), " (errno: ", errno, ")")
end

local function closeSocket(testing)
  C.close(testing.socket_fd)
  testing.socket_fd = nil
end

local function describeCurrentUI()
  local visible_windows = {}
  local stack_indices = {}
  for index in pairs(UIManager._window_stack) do
    if type(index) == "number" then
      stack_indices[#stack_indices + 1] = index
    end
  end
  table.sort(stack_indices, function(a, b) return a > b end)
  for _, index in ipairs(stack_indices) do
    local window = UIManager._window_stack[index]
    if window and window.widget then
      visible_windows[#visible_windows + 1] = window

      if window.widget.covers_fullscreen then
        break
      end
    end
  end

  print("Got " .. #visible_windows .. " visible windows")

  local ignored_keys = {
    key_events = true,
    ges_events = true,
    _xshaping = true,
    face = true,
    koptinterface = true,
    deinflector = true,
    item_table = true,
    ftsize = true,
  }

  local keyignore = {}
  local metatable = {}
  metatable.__index = function(__, key)
    if ignored_keys[key] then
      return true
    end

    if string.sub(key, 1, 1) == "_" then
      return true
    end

    return nil
  end

  setmetatable(keyignore, metatable)

  return serpent.block(visible_windows, {
    maxlevel = 15,
    indent = "  ",
    nocode = true,
    comment = false,
    keyignore = keyignore,
  })
end

function Testing:init()
  if self.initialized then
    return
  end

  self:setupIPC()
  self:hookOntoKeyPresses()
  self:periodicallyReadIPC()

  self.initialized = true
  logger.info("Testing hooks initialized!")
end

function Testing:setupIPC()
  local AF_UNIX = 1
  local SOCK_STREAM = 1

  pcall(ffi.cdef, [[
    struct sockaddr_un {
      unsigned short sun_family;
      char sun_path[108];
    };
    int connect(int sockfd, const struct sockaddr *addr, unsigned int addrlen);
  ]])

  self.socket_fd = C.socket(AF_UNIX, SOCK_STREAM, 0)
  if self.socket_fd < 0 then
    logErrno("Socket creation error: ")
    return
  end

  local addr = ffi.new("struct sockaddr_un")
  addr.sun_family = AF_UNIX
  local socket_path = "/tmp/rakuyomi_testing_ipc.sock"
  ffi.copy(addr.sun_path, socket_path)

  local addr_size = ffi.sizeof("struct sockaddr_un")
  if C.connect(self.socket_fd, ffi.cast("struct sockaddr *", addr), addr_size) < 0 then
    logger.warn("Failed to connect to socket at " .. socket_path)
    closeSocket(self)
    return
  end

  logger.info("Connected to IPC socket at " .. socket_path)
end

function Testing:periodicallyReadIPC()
  UIManager:scheduleIn(0.1, function()
    self.ipc_buffer = self.ipc_buffer or ""
    self.ipc_buffer = self.ipc_buffer .. (self:_readNonBlockingFromIPC() or "")
    while true do
      local newline = self.ipc_buffer:find("\n", 1, true)
      if not newline then
        break
      end
      local data = self.ipc_buffer:sub(1, newline - 1)
      self.ipc_buffer = self.ipc_buffer:sub(newline + 1)
      self:_handleIPCData(data)
    end
    self:periodicallyReadIPC()
  end)
end

function Testing:_handleIPCData(data)
  local success, decoded = pcall(rapidjson.decode, data)
  if success and decoded then
    if type(decoded) ~= "table" or type(decoded.type) ~= "string" then
      logger.warn("Invalid IPC message format")
      return
    end

    local commands = {
          dump_ui = function() self:dumpVisibleUI() end,
          set_offline = function()
            local NetworkMgr = require("ui/network/manager")
            if not self._network_originals then
              self._network_originals = {
                isConnected = NetworkMgr.isConnected,
                beforeWifiAction = NetworkMgr.beforeWifiAction,
              }
            end
            NetworkMgr.isConnected = function() return false end
            NetworkMgr.beforeWifiAction = function(_, callback) callback() return false end
          end,
          set_online = function()
            local NetworkMgr = require("ui/network/manager")
            if self._network_originals then
              NetworkMgr.isConnected = self._network_originals.isConnected
              NetworkMgr.beforeWifiAction = self._network_originals.beforeWifiAction
              self._network_originals = nil
            end
          end,
          open_reader_config = function()
            local ReaderUI = require("apps/reader/readerui")
            local Event = require("ui/event")
            if not ReaderUI.instance then
              logger.warn("open_reader_config: no ReaderUI instance")
              self:emitEvent("reader_config_shown", { ok = false })
              return
            end
            ReaderUI.instance:handleEvent(Event:new("ShowConfigMenu"))
            self:emitEvent("reader_config_shown", { ok = true })
          end,
          install_source = function()
            local Backend = require("Backend")
            local source_id = decoded.params.source_id
            local languages = decoded.params.languages
            local source_of_source = decoded.params.source_of_source

            if not source_of_source or source_of_source == "" then
              local available = Backend.listAvailableSources()
              if available.type == 'ERROR' then
                logger.warn("Failed to list sources:", available.message)

                return
              end
              local matches = 0
              for _, source in ipairs(available.body or {}) do
                if source.id == source_id then
                  source_of_source = source.source_of_source or ""
                  matches = matches + 1
                end
              end
              if matches ~= 1 then
                logger.warn("Cannot resolve unique source_of_source for", source_id, "matches:", matches)

                return
              end
            end

            local response = Backend.installSource(source_id, source_of_source or "", languages)
            if response.type == 'ERROR' then
              logger.warn("Failed to install source:", response.message)

              return
            end

            if response.body.type == "selection_required" then
              logger.warn(
                "Source installation requires a language selection; pass `languages` via IPC params",
                response.body.name)

              return
            end

            self:emitEvent("source_installed", {
              source_id = source_id,
            })
          end,
        }

        local handler = commands[decoded.type]
        if handler then
          local ok, err = pcall(handler)
          if not ok then
            logger.warn("Error handling command", decoded.type, err)
          end
        else
          logger.warn("Unknown command type:", decoded.type)
        end
    else
      logger.warn("Failed to decode IPC message:", data)
    end
end

function Testing:_readNonBlockingFromIPC()
  if not self.socket_fd then
    return nil
  end

  local pfd = ffi.new("struct pollfd")
  pfd.fd = self.socket_fd
  pfd.events = C.POLLIN

  local ret = C.poll(pfd, 1, 0)

  if ret < 0 then
    logErrno("Poll error: ")
    closeSocket(self)
    return nil
  elseif ret == 0 then
    return nil
  end

  local buffer = ffi.new("char[?]", 1024)
  local bytes_read = C.read(self.socket_fd, buffer, 1024)

  if bytes_read <= 0 then
    if bytes_read < 0 then
      logErrno("Socket read error: ")
    else
      logger.info("IPC connection closed by peer")
    end
    closeSocket(self)
    return nil
  end

  return ffi.string(buffer, bytes_read)
end

function Testing:dumpVisibleUI()
  logger.info("Dumping visible UI")
  UIManager:forceRePaint()

  local ui_contents = describeCurrentUI()

  self:emitEvent('ui_contents', {
    contents = ui_contents
  })
end

function Testing:emitEvent(name, params)
  if not self.socket_fd then
    logger.warn("No socket connection available. Cannot emit event.")
    return
  end

  local json_message = {
    type = name,
    params = params,
  }
  local message = rapidjson.encode(json_message)

  C.write(self.socket_fd, message .. '\n', #message + 1)
end

function Testing:hookOntoKeyPresses()
  local oldSendEvent = UIManager.sendEvent
  UIManager.sendEvent = function(newSelf, event)
    if event.handler == "onKeyPress" then
      if self:onKeyPress(event.args[1]) then
        return
      end
    end

    oldSendEvent(newSelf, event)
  end
end

function Testing:onKeyPress(key)
  if key.Shift and key.F8 then
    self:dumpVisibleUI()

    return true
  elseif key.Shift and key.F9 then
    local LibraryView = require("LibraryView")

    LibraryView:fetchAndShow()

    return true
  end
end

return os.getenv('RAKUYOMI_IS_TESTING') == '1' and Testing or NullTesting
