local logger = require('logger')

local Backend = require('Backend')
local Job = require('jobs/Job')

local DownloadUnreadChapters = Job:extend()


function DownloadUnreadChapters:new(params)
  return self:spawn({
    source_id = params.source_id,
    manga_id = params.manga_id,
    amount = params.amount,
    scanlator = params.scanlator,
    langs = params.langs,
  })
end

function DownloadUnreadChapters:start()
  local response

  if self.scanlator then
    response = Backend.createDownloadScanlatorChaptersJob(
      self.source_id,
      self.manga_id,
      self.scanlator,
      self.amount,
      self.langs
    )
  else
    response = Backend.createDownloadUnreadChaptersJob(
      self.source_id,
      self.manga_id,
      self.amount,
      self.langs
    )
  end

  if response.type == 'ERROR' then
    logger.warn('could not create download job', response.message)

    return false
  end

  self.job_id = response.body

  return true
end

return DownloadUnreadChapters
