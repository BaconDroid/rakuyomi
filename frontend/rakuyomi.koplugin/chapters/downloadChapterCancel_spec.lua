---@diagnostic disable: undefined-global, undefined-field

local Stubs = require('chapters/support/downloadChapterStubs')

local function make_job(start_result)
  local job = {
    started = false,
    job_id = nil,
  }

  function job:start()
    self.started = true
    Stubs.record('start')
    if start_result.type == 'ERROR' then
      return start_result
    end
    self.job_id = 'job-1'

    return start_result
  end

  function job:poll()
    return { type = 'SUCCESS', body = { '/tmp/chapter.cbz', {}, false } }
  end

  function job:runUntilCompletion()
    Stubs.record('poll')

    return { type = 'SUCCESS', body = { '/tmp/chapter.cbz', {}, false } }
  end

  function job:requestCancellation()
    Stubs.record('cancel:' .. tostring(self.job_id))

    return self.job_id ~= nil
  end

  return job
end

local function make_listing()
  Stubs.install()
  package.loaded['ChapterListing'] = nil

  return setmetatable({}, { __index = require('ChapterListing') })
end

local chapter = { id = 'ch-1', chapter_num = 1, title = 'One' }

describe('ChapterListing:downloadChapter', function()
  it('creates the job before opening the dialog so the parent owns the id', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    listing:downloadChapter(chapter, job, function() end)

    assert.are.same({ 'start', 'dialog', 'poll' }, Stubs.events)
    assert.are.equal('job-1', job.job_id)
  end)

  it('does not open the dialog or retry when the job cannot be created', function()
    local listing = make_listing()
    local job = make_job({ type = 'ERROR', message = 'backend is down' })

    listing:downloadChapter(chapter, job, function() end)

    assert.are.same({ 'start', 'error:backend is down' }, Stubs.events)
    assert.is_nil(Stubs.captured_runnable)
  end)

  it('cancels the started job through the dialog cancel callback', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    listing:downloadChapter(chapter, job, function() end)
    Stubs.captured_on_cancel()

    assert.are.equal('cancel:job-1', Stubs.events[#Stubs.events])
  end)

  it('cancels the started job when the worker returns no response', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    Stubs.force_no_response = true
    listing:downloadChapter(chapter, job, function() end)

    assert.are.equal('cancel:job-1', Stubs.events[#Stubs.events])
  end)

  it('cancels the started job when dialog setup raises', function()
    local listing = make_listing()
    local job = make_job({ type = 'SUCCESS', body = 'job-1' })

    Stubs.force_dialog_error = true
    assert.has_error(function()
      listing:downloadChapter(chapter, job, function() end)
    end, 'shared memory exhausted')

    assert.are.equal('cancel:job-1', Stubs.events[#Stubs.events])
  end)
end)