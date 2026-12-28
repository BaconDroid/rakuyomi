local ENTITIES = {
  amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " ",
  lsquo = "\226\128\152", rsquo = "\226\128\153",
  ldquo = "\226\128\156", rdquo = "\226\128\157",
  ndash = "\226\128\147", mdash = "\226\128\148", hellip = "\226\128\166",
  laquo = "\194\171", raquo = "\194\187",
}
local ESCAPABLE = "[\\`*_{}%[%]()#+%-.!~>|]"
local MARK_OPEN, MARK_CLOSE = "\1", "\2"

local function utf8Char(code)
  if code < 0x80 then
    return string.char(code)
  elseif code < 0x800 then
    return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
  elseif code < 0x10000 then
    if code >= 0xD800 and code <= 0xDFFF then
      return nil
    end
    return string.char(
      0xE0 + math.floor(code / 0x1000),
      0x80 + math.floor(code / 0x40) % 0x40,
      0x80 + code % 0x40
    )
  elseif code < 0x110000 then
    return string.char(
      0xF0 + math.floor(code / 0x40000),
      0x80 + math.floor(code / 0x1000) % 0x40,
      0x80 + math.floor(code / 0x40) % 0x40,
      0x80 + code % 0x40
    )
  end
  return nil
end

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
  text = text:gsub("<([%a][%w+.-]*://[^>\n]+)>", "%1")
  text = text:gsub("<([%w.+-]+@[%w.-]+%.[%a]+)>", "%1")
  text = text:gsub("<[Bb][Rr]%s*/?>", "\n"):gsub("</?[Pp]>", "\n")
  text = text:gsub("<[/%a][^>\n]*>", "")
  text = text:gsub("&#[xX](%x+);", function(code)
    local n = tonumber(code, 16)
    return n and utf8Char(n) or nil
  end)
  text = text:gsub("&#(%d+);", function(code)
    local n = tonumber(code)
    return n and utf8Char(n) or nil
  end)
  text = text:gsub("&(%a+);", function(name)
    return ENTITIES[name:lower()]
  end)
  text = text:gsub("!%[[^%]\n]*%]%([^)\n]*%)", "")
  text = text:gsub("%[([^%]\n]+)%]%([^)\n]*%)", "%1"):gsub("%[([^%]\n]+)%]%[[^%]\n]*%]", "%1")
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    if not line:match("^%s*[-*_=]%s*[-*_=]%s*[-*_=][-*_=%s]*$") then
      line = line:gsub("^%s*>+%s?", "")
      local heading = line:match("^%s*#+%s*")
      if heading ~= nil then
        line = line:sub(#heading + 1):gsub("%s+#+%s*$", "")
      end
      line = line:gsub("^(%s*)[-*+]%s+", "%1\3 ")
      lines[#lines + 1] = line
    end
  end
  text = table.concat(lines, "\n"):gsub("%*+([^%*\n]+)%*+", "%1")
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
