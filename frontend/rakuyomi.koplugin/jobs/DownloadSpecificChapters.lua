local logger = require('logger')

local Backend = require('Backend')
local Job = require('jobs/Job')

local DownloadSpecificChapters = Job:extend()

function DownloadSpecificChapters:new(params)
  return self:spawn({
    source_id = params.source_id,
    manga_id = params.manga_id,
    chapter_ranges = params.chapter_ranges,
    langs = params.langs,
  })
end

function DownloadSpecificChapters:start()
  local response = Backend.createDownloadSpecificChaptersJob(
    self.source_id,
    self.manga_id,
    self.chapter_ranges,
    self.langs
  )

  if response.type == 'ERROR' then
    logger.warn('could not create download specific chapters job', response.message)

    return false
  end

  self.job_id = response.body

  return true
end

return DownloadSpecificChapters
