local ENTITIES = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " " }
local ESCAPABLE = "[\\`*_{}%[%]()#+%-.!~>|]"
local MARK_OPEN, MARK_CLOSE = "\1", "\2"

local function restoreEscapes(text)
  return (text:gsub(MARK_OPEN .. "(%d+)" .. MARK_CLOSE, function(code)
    return string.char(tonumber(code))
  end))
end

local function plainMarkdown(text)
  if not text or text == "" then
    return nil
  end
  text = text:gsub("\r\n?", "\n")
  text = text:gsub("\\(" .. ESCAPABLE .. ")", function(char)
    return MARK_OPEN .. string.byte(char) .. MARK_CLOSE
  end)
  text = text:gsub("<[Bb][Rr]%s*/?>", "\n"):gsub("</?[Pp]>", "\n"):gsub("<[^>\n]+>", "")
  text = text:gsub("&#(%d+);", function(code)
    local n = tonumber(code)
    return n and n < 128 and string.char(n) or nil
  end)
  text = text:gsub("&(%a+);", function(name)
    return ENTITIES[name:lower()]
  end)
  text = text:gsub("!%[[^%]\n]*%]%([^)\n]*%)", "")
  text = text:gsub("%[([^%]\n]+)%]%([^)\n]*%)", "%1"):gsub("%[([^%]\n]+)%]%[[^%]\n]*%]", "%1")
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    if not line:match("^%s*[-*_=]%s*[-*_=]%s*[-*_=][-*_=%s]*$") then
      line = line:gsub("^%s*>+%s?", ""):gsub("^%s*#+%s*", ""):gsub("^(%s*)[-*+]%s+", "%1\3 ")
      lines[#lines + 1] = line
    end
  end
  text = table.concat(lines, "\n"):gsub("%*+", "")
  text = text:gsub("%f[%w_]_+([^_\n]-)_+%f[^%w_]", "%1"):gsub("~~([^~\n]-)~~", "%1"):gsub("`+([^`\n]-)`+", "%1")
  text = text:gsub("\3", "*")
  text = restoreEscapes(text)
  text = text:gsub("[ \t]+\n", "\n"):gsub("\n\n\n+", "\n\n"):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then
    return nil
  end
  return text
end

return plainMarkdown
