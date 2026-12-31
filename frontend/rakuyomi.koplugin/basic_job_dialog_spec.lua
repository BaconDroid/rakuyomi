---@diagnostic disable: undefined-global
describe('BasicJobDialog', function()
  local STUBBED = {
    'gettext',
    'gettext+',
    'ui/widget/confirmbox',
    'ui/widget/infomessage',
    'ui/widget/progressbardialog',
    'ui/uimanager',
    'ErrorDialog',
    'BasicJobDialog',
    'DownloadUnreadChaptersJobDialog',
  }
  local shown
  local closed
  local next_ticks
  local dirty_widgets
  local reported_errors
  local job
  local BasicJobDialog

  local function new_widget_class(kind)
    return {
      new = function(_, fields)
        fields.kind = kind
        return fields
      end,
    }
  end

  -- Same nesting as KOReader's: frame > group > { title, subtitle, bar }
  local ProgressbarDialog = {
    new = function(_, fields)
      fields.kind = 'progress'
      fields.subtitle_widget = {
        text = fields.subtitle,
        setText = function(self, text) self.text = text end,
      }
      fields.progress_bar = {
        percentage = 0,
        setPercentage = function(self, percentage) self.percentage = percentage end,
      }
      local group = {
        {},
        fields.subtitle_widget,
        fields.progress_bar,
        resetLayout = function() end,
      }
      fields[1] = { group, dimen = {} }
      fields.show = function(self) shown[#shown + 1] = self end
      return fields
    end,
  }

  local function run_next_ticks()
    local pending = next_ticks
    next_ticks = {}
    for _, callback in ipairs(pending) do callback() end
  end

  local function last_shown()
    return shown[#shown]
  end

  local function setup()
    for _, name in ipairs(STUBBED) do
      package.loaded[name] = nil
    end

    shown = {}
    closed = {}
    next_ticks = {}
    dirty_widgets = {}
    reported_errors = {}

    package.loaded['gettext'] = function(msgid) return msgid end
    package.loaded['gettext+'] = function(msgid) return msgid end
    package.loaded['ui/widget/confirmbox'] = new_widget_class('confirm')
    package.loaded['ui/widget/infomessage'] = new_widget_class('info')
    package.loaded['ui/widget/progressbardialog'] = ProgressbarDialog
    package.loaded['ui/uimanager'] = {
      show = function(_, widget) shown[#shown + 1] = widget end,
      close = function(_, widget) closed[#closed + 1] = widget end,
      unschedule = function() end,
      scheduleIn = function() end,
      setDirty = function(_, widget) dirty_widgets[#dirty_widgets + 1] = widget or 'all' end,
      nextTick = function(_, callback) next_ticks[#next_ticks + 1] = callback end,
    }
    package.loaded['ErrorDialog'] = {
      show = function(_, message) reported_errors[#reported_errors + 1] = message end,
    }
    BasicJobDialog = require('BasicJobDialog')

    job = {
      state = { type = 'PENDING', body = { downloaded = 1, total = 4 } },
      polls = 0,
      cancellations = 0,
      accepts_cancellation = true,
    }
    function job:poll()
      self.polls = self.polls + 1
      return self.state
    end
    function job:requestCancellation()
      self.cancellations = self.cancellations + 1
      return self.accepts_cancellation
    end
  end

  it('shows the progress in a bar', function()
    setup()
    BasicJobDialog:new({ title = 'Downloading', job = job }):show()

    assert.are.equal(1, #shown)
    assert.are.equal('progress', shown[1].kind)
    assert.are.equal('Downloading', shown[1].title)
    assert.are.equal('1 / 4', shown[1].subtitle_widget.text)
    assert.are.equal(0.25, shown[1].progress_bar.percentage)
  end)

  it('updates the bar on later polls', function()
    setup()
    local dialog = BasicJobDialog:new({ title = 'Downloading', job = job })
    dialog:show()
    dirty_widgets = {}
    job.state = { type = 'PENDING', body = { downloaded = 3, total = 4 } }
    dialog:updateProgress()

    assert.are.equal(1, #shown)
    assert.are.equal('3 / 4', shown[1].subtitle_widget.text)
    assert.are.equal(0.75, shown[1].progress_bar.percentage)
    assert.are.same({ shown[1] }, dirty_widgets)
  end)

  it('follows the progress of library jobs with their own text', function()
    setup()
    job.state.body = { type = 'REFRESHING', current = 1, total = 2 }
    BasicJobDialog:new({
      job = job,
      format_progress = function(data) return 'Progress: ' .. data.current .. ' / ' .. data.total end,
    }):show()

    assert.are.equal('Progress: 1 / 2', shown[1].subtitle_widget.text)
    assert.are.equal(0.5, shown[1].progress_bar.percentage)
  end)

  it('shows the download count without a formatter', function()
    setup()
    local DownloadUnreadChaptersJobDialog = require('DownloadUnreadChaptersJobDialog')
    job.state.body = { type = 'INITIALIZING' }
    local dialog = DownloadUnreadChaptersJobDialog:new({ job = job })
    dialog:show()
    assert.are.equal('info', shown[1].kind)

    job.state.body = { type = 'PROGRESSING', downloaded = 0, total = 2 }
    dialog:updateProgress()
    assert.are.equal('progress', last_shown().kind)
    assert.are.equal('0 / 2', last_shown().subtitle_widget.text)
  end)

  it('replaces the message with a bar once the total is known', function()
    setup()
    job.state.body = nil
    local dialog = BasicJobDialog:new({ title = 'Downloading', job = job })
    dialog:show()
    assert.are.equal('info', shown[1].kind)
    assert.are.equal('Downloading', shown[1].text)

    job.state.body = { downloaded = 0, total = 4 }
    dialog:updateProgress()
    assert.are.same({ shown[1] }, closed)
    assert.are.equal('progress', shown[2].kind)
  end)

  it('keeps the waiting message on screen after cancelling from the bar', function()
    setup()
    local dialog = BasicJobDialog:new({ job = job })
    dialog:show()
    assert.are.equal('Cancel this operation?', shown[1].dismiss_text)
    shown[1].dismiss_callback()
    run_next_ticks()
    dialog:updateProgress()

    assert.are.equal(1, job.cancellations)
    assert.are.equal(2, #shown)
    assert.are.equal('Waiting until cancelled…', shown[2].text)
    assert.is_false(shown[2].dismissable)

    job.state = { type = 'SUCCESS' }
    dialog:updateProgress()
    assert.are.same({ shown[2] }, closed)
    assert.are.equal('Cancelled!', last_shown().text)
  end)

  it('asks before cancelling from the message', function()
    setup()
    job.state.body = nil
    local dialog = BasicJobDialog:new({ job = job })
    dialog:show()
    shown[1]:onTapClose()
    assert.are.equal('confirm', last_shown().kind)
    assert.are.equal(0, job.cancellations)

    last_shown().ok_callback()
    run_next_ticks()
    assert.are.equal(0, job.cancellations)
    assert.is_false(dialog.cancellation_requested)

    shown[1]:onTapClose()
    last_shown().cancel_callback()
    run_next_ticks()
    assert.are.equal(1, job.cancellations)
    assert.are.equal('Waiting until cancelled…', last_shown().text)
  end)

  it('keeps following the job when it could not be cancelled', function()
    setup()
    job.accepts_cancellation = false
    local dialog = BasicJobDialog:new({ job = job })
    dialog:show()
    shown[1].dismiss_callback()
    run_next_ticks()

    assert.are.equal(1, #reported_errors)
    assert.are.equal('progress', last_shown().kind)

    job.state = { type = 'SUCCESS' }
    dialog:updateProgress()
    assert.are.equal('Complete!', last_shown().text)
  end)

  it('does not report a job that already finished as cancelled', function()
    setup()
    BasicJobDialog:new({ job = job }):show()
    job.state = { type = 'SUCCESS' }
    shown[1].dismiss_callback()
    run_next_ticks()

    assert.are.equal(0, job.cancellations)
    assert.are.equal('Complete!', last_shown().text)
  end)

  it('ignores a queued progress callback after completion', function()
    setup()
    job.state = { type = 'SUCCESS' }
    local dialog = BasicJobDialog:new({ job = job })
    dialog:show()
    dialog:updateProgress()

    assert.are.equal(1, job.polls)
    assert.are.equal(1, #shown)
  end)
end)
