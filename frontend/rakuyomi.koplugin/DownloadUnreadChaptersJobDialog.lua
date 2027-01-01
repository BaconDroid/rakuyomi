local BasicJobDialog = require("BasicJobDialog")
local _ = require("gettext+")

local DownloadUnreadChaptersJobDialog = BasicJobDialog:extend {
  title = _("Downloading chapters, this will take a while…"),
  success_message = _('Download complete!'),
  error_prefix = _("An error occurred while downloading chapters"),
  cancel_message = _("Are you sure you want to cancel the download?"),
}

return DownloadUnreadChaptersJobDialog
