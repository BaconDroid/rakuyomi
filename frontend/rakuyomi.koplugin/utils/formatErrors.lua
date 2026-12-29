local _ = require("gettext+")

local MAX_ERRORS = 5

local function formatErrors(errors, format_error)
  if not errors or #errors == 0 then
    return _("No errors")
  end

  local lines = {}

  for i = 1, math.min(#errors, MAX_ERRORS) do
    table.insert(lines, format_error(errors[i]))
  end

  if #errors > MAX_ERRORS then
    table.insert(lines, string.format(_("… and %d more errors"), #errors - MAX_ERRORS))
  end

  return table.concat(lines, "\n")
end

return formatErrors
