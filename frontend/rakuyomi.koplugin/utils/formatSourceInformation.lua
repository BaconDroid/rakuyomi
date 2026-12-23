local _ = require("gettext+")
local format_languages = require("utils/formatLanguages")

--- @param source_information SourceInformation
--- @return string text
--- @return string post_text
local function formatSourceInformation(source_information)
  local languages_text = format_languages(source_information.languages)
  local post_text = source_information.source_of_source
      and string.sub(source_information.source_of_source, 1, 6) .. "..." or
      _("Unknown")
  if languages_text then
    post_text = languages_text .. " · " .. post_text
  end

  local text = source_information.name .. " (" .. _("version") .. " " .. tostring(source_information.version) .. ")"

  return text, post_text
end

return formatSourceInformation
