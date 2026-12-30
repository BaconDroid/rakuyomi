---@diagnostic disable: undefined-global
package.preload['gettext+'] = function() return function(msgid) return msgid end end

describe('BasicJobDialog', function()
  local shown
  local closed
  local next_ticks
  local dirty_widgets
  local text_widget
  local job
  local BasicJobDialog

  local function setup()
    package.loaded['ui/widget/infomessage'] = nil
    package.loaded['ui/uimanager'] = nil
    package.loaded['ErrorDialog'] = nil
    package.loaded['gettext+'] = function(msgid) return msgid end
    shown = {}
    closed = {}
    next_ticks = {}
    dirty_widgets = {}
    text_widget = {
      text = '',
      setText = function(self, text) self.text = text end,
    }
    local group = { [3] = text_widget }
    local frame = { [1] = group }
    local movable = { [1] = frame }
    local center = { [1] = movable }
    package.loaded['ui/widget/infomessage'] = {
      new = function(_, fields)
        local widget = {
          fields = fields,
          [1] = center,
        }
        function widget:onTapClose() end
        widget.onAnyKeyPressed = widget.onTapClose
        return widget
      end,
    }
    closed = {}
    package.loaded['ui/uimanager'] = {
      show = function(_, widget) shown[#shown + 1] = widget end,
      close = function(_, widget) closed[#closed + 1] = widget end,
      unschedule = function() end,
      scheduleIn = function() end,
      setDirty = function(_, widget) dirty_widgets[#dirty_widgets + 1] = widget end,
      nextTick = function(_, f) next_ticks[#next_ticks + 1] = f end,
    }
    package.loaded['ErrorDialog'] = { show = function() end }
    package.loaded['BasicJobDialog'] = nil
    BasicJobDialog = require('BasicJobDialog')
    job = {
      requestCancellation = function() end,
      poll = function()
        return {
          type = 'PENDING',
          body = { downloaded = 1, total = 2 },
        }
      end,
    }
  end

  it('shows progress text in the dialog', function()
    setup()
    local dialog = BasicJobDialog:new({
      title = 'Downloading',
      job = job,
      format_progress = function(data)
        return data.downloaded .. ' / ' .. data.total
      end,
    })
    dialog:show()
    assert.are.equal(1, #shown)
    assert.are.equal('Downloading\n\n1 / 2', shown[1].fields.text)
    assert.are.equal('Downloading\n\n1 / 2', text_widget.text)
  end)

  it('updates progress text on later polls', function()
    setup()
    local polls = 0
    job.poll = function()
      polls = polls + 1
      return {
        type = 'PENDING',
        body = { downloaded = polls, total = 2 },
      }
    end
    local dialog = BasicJobDialog:new({
      title = 'Downloading',
      job = job,
      format_progress = function(data)
        return data.downloaded .. ' / ' .. data.total
      end,
    })
    dialog:show()
    dialog:updateProgress()
    assert.are.equal(1, #shown)
    assert.are.equal('Downloading\n\n2 / 2', text_widget.text)
    assert.is_true(#dirty_widgets >= 1)
  end)
  it('recreates a closed dialog on the next poll after cancellation', function()
    setup()
    local dialog = BasicJobDialog:new({
      title = 'Downloading',
      job = job,
      format_progress = function(data)
        return data.downloaded .. ' / ' .. data.total
      end,
    })
    dialog:show()
    assert.are.equal(1, #shown)
    shown[1].onTapClose(shown[1])
    assert.is_true(dialog.cancellation_requested)
    assert.is_true(dialog.widget_closed)
    assert.are.equal(1, #next_ticks)
    next_ticks[1]()
    assert.are.equal(2, #shown)
    assert.are.equal('Waiting until cancelled...', text_widget.text)
  end)

  it('ignores a queued progress callback after completion', function()
    setup()
    local polls = 0
    job.poll = function()
      polls = polls + 1
      return { type = 'COMPLETED', body = {} }
    end
    local dialog = BasicJobDialog:new({ title = 'Downloading', job = job })
    dialog:show()
    dialog:updateProgress()
    dialog:updateProgress()
    assert.are.equal(1, polls)
  end)

end)
