local langNames = require("utils/languageNames")

local DEFAULT_MAX_LANGUAGES = 4

return function(languages, max_languages)
  if not languages or #languages == 0 then
    return nil
  end
  local normalized = {}
  local seen = {}
  for __, lang in ipairs(languages) do
    local key = langNames.normalize(lang)
    if not seen[key] then
      seen[key] = true
      normalized[#normalized + 1] = key
    end
  end
  table.sort(normalized)

  local max = max_languages or DEFAULT_MAX_LANGUAGES
  if #normalized > max then
    local shown = {}
    for i = 1, max do
      shown[i] = normalized[i]
    end
    return table.concat(shown, ", ") .. " +" .. (#normalized - max)
  end
  return table.concat(normalized, ", ")
end
