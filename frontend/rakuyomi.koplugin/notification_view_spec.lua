---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_notification_view(backend, dialog)
  local stubs = {
    ['ui/trapper'] = {},
    Backend = backend,
    ErrorDialog = {
      showIfError = function(_, response) return response.type == 'ERROR' end,
    },
    ['widgets/Menu'] = { init = function() end },
    ['ui/widget/confirmbox'] = {
      new = function(_, options)
        dialog.options = options
        return options
      end,
    },
    ['device'] = { screen = {} },
    ['ui/uimanager'] = {
      close = function() end,
      show = function() end,
    },
    ['gettext+'] = function(text) return text end,
    ChapterListing = {},
    ['widgets/Listing'] = { emptyItemTable = function() return {} end },
    ['ui/widget/infomessage'] = { new = function() return {} end },
    ['patch/MenuItemCover'] = {},
    ['patch/MenuCustom'] = {
      extend = spec_helper.stub_extend,
      updateItems = function(self)
        self.updated = true
      end,
    },
  }

  return spec_helper.load_module('NotificationView', stubs)
end

describe('NotificationView delete notification', function()
  it('refreshes notifications from the getNotifications response after deleting', function()
    local calls = {}
    local refreshed = {
      { manga_title = 'One', chapter_number = 1, chapter_title = 'Ch' },
    }
    local backend = {
      removeNotification = function(id)
        table.insert(calls, { 'remove', id })
        return { type = 'SUCCESS', body = nil }
      end,
      getNotifications = function()
        table.insert(calls, { 'list' })
        return { type = 'SUCCESS', body = refreshed }
      end,
    }
    local dialog = {}
    local NotificationView = load_notification_view(backend, dialog)
    local view = setmetatable({ notifications = {} }, { __index = NotificationView })

    assert.is_true(view:onMenuHold({ notify = { id = 42 } }))
    assert.is_function(dialog.options.ok_callback)
    dialog.options.ok_callback()

    assert.are.same({ 'remove', 42 }, calls[1])
    assert.are.same({ 'list' }, calls[2])
    assert.are.same(refreshed, view.notifications)
    assert.are.equal(1, #view.item_table)
    assert.are.equal('One', view.item_table[1].text)
    assert.is_true(view.updated)
  end)
end)
