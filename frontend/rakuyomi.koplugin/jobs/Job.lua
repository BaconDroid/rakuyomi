local ffiutil = require('ffi/util')

local Backend = require('Backend')

local JOB_POLLING_INTERVAL_SECONDS = 2


local Job = {}

function Job:extend()
  local o = {}
  setmetatable(o, self)
  self.__index = self

  return o
end

function Job:spawn(fields)
  setmetatable(fields, self)
  self.__index = self

  if not fields:start() then
    return nil
  end

  return fields
end

function Job:poll()
  if self.result ~= nil then
    return self.result
  end

  if self.job_id == nil then
    return { type = 'ERROR', message = 'job not started' }
  end

  local response = Backend.getJobDetails(self.job_id)
  if response.type == 'ERROR' then
    self.result = response

    return self.result
  end

  local details = response.body

  if details.type == 'PENDING' then
    return {
      type = 'PENDING',
      body = details.data,
    }
  elseif details.type == 'COMPLETED' then
    self.result = {
      type = 'SUCCESS',
      body = details.data
    }
  else
    self.result = {
      type = 'ERROR',
      message = details.data.message
    }
  end

  return self.result
end

function Job:requestCancellation()
  if self.job_id == nil then
    return false
  end

  local response = Backend.requestJobCancellation(self.job_id)
  if response.type == 'ERROR' then
    return false
  end

  return true
end

function Job:runUntilCompletion(onProgress)
  while true do
    local result = self:poll()

    if result.type == 'PENDING' and onProgress ~= nil then
      onProgress(result.body)
    end

    if result.type ~= 'PENDING' then
      return result
    end

    ffiutil.sleep(JOB_POLLING_INTERVAL_SECONDS)
  end
end

return Job
