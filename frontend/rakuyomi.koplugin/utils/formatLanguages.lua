--- Formats a list of language codes for display. BCP-47 regional variants are
--- normalised to their base ISO 639-1 code and mapped to display names (e.g.
--- `["en", "zh-Hans", "pt-BR"]` becomes `"Chinese, English, Portuguese"`).
--- Returns `nil` for an empty list so callers can skip the language suffix.
---
--- Only the first few names are listed; the remaining ones are collapsed into
--- a `+N` counter (e.g. `"Arabic, English, French +3"`). Keeping the text short
--- is important: KOReader's MenuItem subtracts the `post_text` width from the
--- item name and passes a non-positive `max_width` to the name TextWidget once
--- `post_text` is wider than the item, crashing the paint (see
--- koreader/koreader#13419, only fixed upstream after KOReader 2025.10). Full
--- language names are much wider than codes, so the default cap also
--- truncates or omits names to keep the joined names within
--- `DEFAULT_MAX_CHARS` before the `+N` and source suffixes. An explicit
--- `max_languages` limits only the count, for callers that do not put the
--- result in a menu `post_text`.
--- @param languages string[]|nil
--- @param max_languages number|nil maximum number of names to list; defaults to 4
--- @return string|nil
local langNames = require("utils/languageNames")

local DEFAULT_MAX_LANGUAGES = 4
local DEFAULT_MAX_CHARS = 24

return function(languages, max_languages)
  if not languages or #languages == 0 then
    return nil
  end
  local normalized = {}
  local seen = {}
  for __, lang in ipairs(languages) do
    local key = langNames.normalize(lang)
    if key ~= "" and not seen[key] then
      seen[key] = true
      normalized[#normalized + 1] = langNames.nameFor(key)
    end
  end
  table.sort(normalized, function(a, b)
    return a:lower() < b:lower()
  end)

  local max = max_languages or DEFAULT_MAX_LANGUAGES
  local shown = {}
  local shown_length = 0
  for i = 1, #normalized do
    if #shown >= max then
      break
    end
    local name = normalized[i]
    if max_languages == nil then
      if #shown == 0 and #name > DEFAULT_MAX_CHARS then
        name = string.sub(name, 1, DEFAULT_MAX_CHARS - 3) .. "..."
      elseif #shown > 0 and shown_length + 2 + #name > DEFAULT_MAX_CHARS then
        break
      end
    end
    local candidate = #shown == 0 and name or (", " .. name)
    shown_length = shown_length + #candidate
    shown[#shown + 1] = name
  end
  if #shown < #normalized then
    return table.concat(shown, ", ") .. " +" .. (#normalized - #shown)
  end
  return table.concat(shown, ", ")
end
