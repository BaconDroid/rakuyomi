local CustomDialog = require("CustomDialog")
local DialogMenuItem = require("widgets/DialogMenuItem")
local ButtonWidget = require("ui/widget/button")
local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local InputDialog = require("ui/widget/inputdialog")
local RightContainer = require("ui/widget/container/rightcontainer")
local Font = require("ui/font")
local Size = require("ui/size")
local Geom = require("ui/geometry")
local Device = require("device")
local UIManager = require("ui/uimanager")
local Trapper = require("ui/trapper")
local _ = require("gettext+")
local Icons = require("Icons")

local Backend = require("Backend")
local ErrorDialog = require("ErrorDialog")

local Screen = Device.screen

local BUTTON_FONT = Font:getFace("smallffont")

--- @class PlaylistDialog: CustomDialog
---@diagnostic disable-next-line: redundant-parameter
local PlaylistDialog = CustomDialog:extend {}

--- @private rename dialog
local function openRenameDialog(playlist, on_done)
  local dialog
  dialog = InputDialog:new {
    title = _("Rename Playlist"),
    input = playlist.name,
    buttons = {
      {
        { text = _("Cancel"), id = "close", callback = function() UIManager:close(dialog) end },
        { text = _("Save"), is_enter_default = true, callback = function()
          local name = dialog:getInputText()
          UIManager:close(dialog)
          if not name or name:match("^%s*$") then return end
          local r = Backend.renamePlaylist(playlist.id, name)
          if ErrorDialog:showIfError(r) then return end
          on_done()
        end
        },
      }
    }
  }
  UIManager:show(dialog)
  dialog:onShowKeyboard()
end

--- @private delete confirm
local function openDeleteConfirm(playlist, on_done)
  UIManager:show(ConfirmBox:new {
    text = _("Delete playlist") .. " \"" .. playlist.name .. "\"?",
    ok_text = _("Delete"),
    ok_callback = function()
      local r = Backend.deletePlaylist(playlist.id)
      if ErrorDialog:showIfError(r) then return end
      on_done()
    end
  })
end

--- Shows the playlist dialog.
--- @param on_select fun(playlist: Playlist)|nil Optional. If provided, tapping a playlist calls this instead of opening LibraryView.
function PlaylistDialog:fetchAndShow(on_select)
  Trapper:wrap(function()
    local response = Backend.getPlaylists()
    if ErrorDialog:showIfError(response) then return end
    PlaylistDialog:_buildAndShow(response.body, on_select)
  end)
end

--- @private
function PlaylistDialog:_buildAndShow(playlists, on_select_override)
  local current_dialog

  local function refresh()
    if current_dialog then UIManager:close(current_dialog) end
    Trapper:wrap(function()
      local r = Backend.getPlaylists()
      if ErrorDialog:showIfError(r) then return end
      PlaylistDialog:_buildAndShow(r.body, on_select_override)
    end)
  end

  local function on_select(playlist)
    if current_dialog then UIManager:close(current_dialog) end
    if on_select_override then
      on_select_override(playlist)
    else
      Trapper:wrap(function()
        local LibraryView = require("LibraryView")
        LibraryView:fetchAndShow(playlist)
      end)
    end
  end

  local function on_context(playlist)
    if current_dialog then UIManager:close(current_dialog) end
    local ctx
    ctx = ButtonDialog:new {
      title = playlist.name,
      buttons = {
        {
          { text = Icons.FA_BOOK .. " " .. _("Open"), callback = function()
            UIManager:close(ctx)
            on_select(playlist)
          end
          },
        },
        {
          { text = Icons.FA_PEN .. " " .. _("Rename"), callback = function()
            UIManager:close(ctx)
            openRenameDialog(playlist, refresh)
          end
          },
          { text = Icons.FA_TRASH .. " " .. _("Delete"), callback = function()
            UIManager:close(ctx)
            openDeleteConfirm(playlist, refresh)
          end
          },
        },
      },
      tap_close_callback = function()
        refresh()
      end
    }
    UIManager:show(ctx)
  end

  local function on_create()
    if current_dialog then UIManager:close(current_dialog) end
    local input
    input = InputDialog:new {
      title = _("New Playlist"),
      input_hint = _("Playlist name"),
      buttons = {
        {
          {
            text = _("Cancel"),
            id = "close",
            callback = function() UIManager:close(input) refresh() end
          },
          {
            text = _("Create"),
            is_enter_default = true,
            callback = function()
              local name = input:getInputText()
              UIManager:close(input)

              if not name or name:match("^%s*$") then return end

              local r = Backend.createPlaylist(name)
              if ErrorDialog:showIfError(r) then return end
              refresh()
            end
          },
        }
      },
      close_callback = function()
        refresh()
      end,
    }
    UIManager:show(input)
    input:onShowKeyboard()
  end

  -- Build options list
  local options = {}
  table.insert(options, { _type = "new_playlist" })

  if #playlists == 0 then
    table.insert(options, { _type = "empty" })
  else
    for __, p in ipairs(playlists) do
      table.insert(options, { _type = "playlist", playlist = p })
    end
  end

  local item_height = Screen:scaleBySize(50)

  ---@diagnostic disable-next-line: undefined-field
  current_dialog = PlaylistDialog:new {
    title = _("Playlists"),
    options = options,
    generate = function(option, max_width, _index)
      if option._type == "new_playlist" then
        -- "New playlist" create button at the top
        local btn = ButtonWidget:new {
          text = Icons.FA_PLUS .. "  " .. _("New Playlist"),
          face = Font:getFace("smallffont"),
          radius = Size.radius.button,
          bordersize = Size.border.button,
          padding = Size.padding.button,
          width = max_width - Size.padding.button * 2,
          callback = on_create,
        }
        btn.dimen = btn:getSize()
        return btn
      elseif option._type == "empty" then
        return DialogMenuItem.emptyText(_("No playlists yet."))
      else
        -- Proper MenuItem-style row with tap (open) and hold (context menu)
        local p = option.playlist
        local button_w = Screen:scaleBySize(30)
        local button_p = Screen:scaleBySize(4)
        local item
        item = DialogMenuItem:new {
          text = p.name,
          width = max_width,
          dimen = Geom:new {
            x = 0, y = 0,
            w = max_width,
            h = item_height,
          },
          trailing_width = button_w + button_p * 2,
          trailing_table = RightContainer:new {
            dimen = Geom:new {
              w = max_width - 2 * Size.padding.fullscreen,
              h = item_height,
            },
            ButtonWidget:new {
              text = Icons.FA_ELLIPSIS_VERTICAL,
              face = BUTTON_FONT,
              radius = 0,
              bordersize = 0,
              padding = button_p,
              width = button_w,
              callback = function() item.on_hold(p) end,
            },
          },
          on_tap = function() on_select(p) end,
          on_hold = function() on_context(p) end,
        }
        return item
      end
    end,
  }

  UIManager:show(current_dialog)
end

return PlaylistDialog
