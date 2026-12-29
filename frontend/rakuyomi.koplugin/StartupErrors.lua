local _ = require("gettext+")

local KNOWN_ERRORS = {
  {
    needle = "was previously applied but is missing in the resolved migrations",
    can_retry = false,
    message = function()
      return _("Your library was saved by a newer version of Rakuyomi, so this version cannot open it.") .. "\n\n" ..
          _("Install the newer version again. Your library has not been changed.")
    end,
  },
  {
    needle = "No space left on device",
    alt = "database or disk is full",
    can_retry = true,
    message = function()
      return _("Your device is out of storage space.") .. "\n\n" ..
          _("Delete some books or downloaded chapters, then try again.")
    end,
  },
  {
    needle = "database is locked",
    can_retry = true,
    message = function()
      return _("Another copy of Rakuyomi is still using your library.") .. "\n\n" ..
          _("Restart KOReader, then try again.")
    end,
  },
  {
    needle = "Address already in use",
    can_retry = true,
    message = function()
      return _("Another copy of Rakuyomi is still running.") .. "\n\n" ..
          _("Restart KOReader, then try again.")
    end,
  },
}

local StartupErrors = {}

--- Explains a backend startup failure from its log output.
--- @param logs string
--- @return string message
--- @return boolean can_retry
function StartupErrors.explain(logs)
  for __, known in ipairs(KNOWN_ERRORS) do
    if logs:find(known.needle, 1, true)
        or (known.alt and logs:find(known.alt, 1, true)) then
      return known.message(), known.can_retry
    end
  end

  return _("Rakuyomi could not start.") .. "\n\n" ..
      _("Try again. If it keeps failing, tap Show details and include them when you report the problem."), true
end

return StartupErrors
