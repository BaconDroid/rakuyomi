local logger = require('logger')
local Job = require('jobs/Job')

local RefreshLibrary = Job:extend()

function RefreshLibrary:new(start, kind)
  return self:spawn({
    start_backend = start,
    kind = kind,
  })
end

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
