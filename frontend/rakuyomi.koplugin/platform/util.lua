local bit = require('bit')
local ffi = require('ffi')
local C = ffi.C
local UIManager = require('ui/uimanager')
local util = {}

function util.must(operation, return_code)
  if return_code < 0 then
    error("failed to " .. operation .. ": " .. ffi.string(C.strerror(ffi.errno())))
  end

  return return_code
end

function util.must0(operation, return_code)
  if return_code ~= 0 then
    error("failed to " .. operation .. ": " .. ffi.string(C.strerror(return_code)))
  end

  return return_code
end

local F_SETFL = 4
local O_NONBLOCK = 0x4
local POLLHUP = 0x10

local SubprocessOutputCapturer = {}

local function close_fd(pipe, index)
  if pipe[index] >= 0 then
    C.close(pipe[index])
    pipe[index] = -1
  end
end

function SubprocessOutputCapturer:new()
  local obj = {
    stdout_pipe = ffi.new("int[2]"),
    stderr_pipe = ffi.new("int[2]"),
    stdoutEof = false,
    stderrEof = false,
  }
  setmetatable(obj, { __index = self })

  util.must("create stdout pipe", C.pipe(obj.stdout_pipe))
  util.must("create stderr pipe", C.pipe(obj.stderr_pipe))

  util.must("set stdout non-blocking", C.fcntl(obj.stdout_pipe[0], F_SETFL, O_NONBLOCK))
  util.must("set stderr non-blocking", C.fcntl(obj.stderr_pipe[0], F_SETFL, O_NONBLOCK))

  return obj
end

function SubprocessOutputCapturer:setupParentProcess()
  C.close(self.stdout_pipe[1])
  C.close(self.stderr_pipe[1])
end

function SubprocessOutputCapturer:periodicallyPipeOutput(onStdout, onStderr, onEof)
  self:cancel_periodic_pipe_output()

  local task
  task = function()
    self.pollTask = nil
    self:pipeOutput(onStdout, onStderr, onEof)

    if self.stdoutEof and self.stderrEof then
      return
    end
    self.pollTask = task
    UIManager:scheduleIn(0.5, task)
  end

  self.pollTask = task
  UIManager:scheduleIn(0.5, task)
end

function SubprocessOutputCapturer:cancel_periodic_pipe_output()
  if self.pollTask then
    UIManager:unschedule(self.pollTask)
    self.pollTask = nil
  end
end

function SubprocessOutputCapturer:close_pipes()
  close_fd(self.stdout_pipe, 0)
  close_fd(self.stderr_pipe, 0)
end

function SubprocessOutputCapturer:close_pipes_after_failed_spawn()
  close_fd(self.stdout_pipe, 0)
  close_fd(self.stderr_pipe, 0)
  close_fd(self.stdout_pipe, 1)
  close_fd(self.stderr_pipe, 1)
end

function SubprocessOutputCapturer:pipeOutput(onStdout, onStderr, onEof)
  local buffer = ffi.new("char[?]", 1024)
  local fds = ffi.new("struct pollfd[2]")
  local readableEvents = bit.bor(C.POLLIN, POLLHUP)
  local total_read = 0
  local streams = {
    { name = "stdout", pipe = self.stdout_pipe, fd = self.stdout_pipe[0], onData = onStdout, eofField = "stdoutEof" },
    { name = "stderr", pipe = self.stderr_pipe, fd = self.stderr_pipe[0], onData = onStderr, eofField = "stderrEof" },
  }

  for i, stream in ipairs(streams) do
    fds[i - 1].fd = stream.fd
    fds[i - 1].events = C.POLLIN
  end

  if C.poll(fds, 2, 0) <= 0 then
    return 0
  end

  for i, stream in ipairs(streams) do
    if bit.band(fds[i - 1].revents, readableEvents) ~= 0 then
      local bytes_read = C.read(stream.fd, buffer, 1024)
      if bytes_read > 0 then
        total_read = total_read + bytes_read
        stream.onData(ffi.string(buffer, bytes_read))
      elseif bytes_read == 0 then
        close_fd(stream.pipe, 0)
        if not self[stream.eofField] then
          self[stream.eofField] = true
          if onEof then
            onEof(stream.name)
          end
        end
      end
    end
  end

  return total_read
end

util.SubprocessOutputCapturer = SubprocessOutputCapturer

return util
