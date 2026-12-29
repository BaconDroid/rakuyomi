local BasicJobDialog = require("BasicJobDialog")
local _ = require("gettext+")

local DownloadUnreadChaptersJobDialog = BasicJobDialog:extend {
  title = _("Downloading chapters, this will take a while…"),
  success_message = _('Download complete!'),
  error_prefix = _("An error occurred while downloading chapters"),
  cancel_message = _("Are you sure you want to cancel the download?"),
}

function DownloadUnreadChaptersJobDialog.format_progress(data)
  if not data or data.type == 'INITIALIZING' or data.downloaded == nil or data.total == nil then
    return nil
  end

  return data.downloaded .. ' / ' .. data.total
end

return DownloadUnreadChaptersJobDialog
