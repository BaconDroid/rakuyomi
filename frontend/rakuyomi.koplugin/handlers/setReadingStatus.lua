local StatusPickerDialog = require("StatusPickerDialog")

local function setReadingStatus(manga)
  StatusPickerDialog:fetchAndShow(manga)
end

return setReadingStatus
