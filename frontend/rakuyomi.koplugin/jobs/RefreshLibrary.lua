local logger = require('logger')
local Job = require('jobs/Job')

--- @class RefreshLibrary: Job
local RefreshLibrary = Job:extend()

--- Creates and starts a refresh-library job.
--- @param start fun(): SuccessfulResponse<string>|ErrorResponse Backend job creation call
--- @param kind string Log label for the failure message
--- @return self|nil job
function RefreshLibrary:new(start, kind)
  return self:spawn({
    start_backend = start,
    kind = kind,
  })
end

--- Starts the job.
--- @return boolean success
function RefreshLibrary:start()
  local response = self.start_backend()
  if response.type == 'ERROR' then
    logger.warn('could not create refresh library ' .. self.kind .. ' job', response.message)
    return false
  else
    self.job_id = response.body
  end

  return true
end

return RefreshLibrary
