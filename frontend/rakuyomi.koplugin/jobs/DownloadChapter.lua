local logger = require('logger')

local Backend = require('Backend')
local Job = require('jobs/Job')

local DownloadChapter = Job:extend()

function DownloadChapter:new(source_id, manga_id, chapter_id, chapter_num, current_chapter_id)
  local o = {
    source_id = source_id,
    manga_id = manga_id,
    chapter_id = chapter_id,
    chapter_num = chapter_num,
    current_chapter_id = current_chapter_id,
    started = false,
  }
  setmetatable(o, self)
  self.__index = self

  return o
end

function DownloadChapter:start()
  if self.started == true then
    return self.start_result
  end

  self.started = true

  local response = Backend.createDownloadChapterJob(
    self.source_id, self.manga_id, self.chapter_id, self.chapter_num,
    self.current_chapter_id
  )
  if response.type == 'ERROR' then
    logger.warn('could not create download chapter job', response.message)
  else
    self.job_id = response.body
  end

  self.start_result = response

  return response
end

return DownloadChapter
