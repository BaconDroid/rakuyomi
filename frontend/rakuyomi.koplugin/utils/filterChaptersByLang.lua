local langNames = require("utils/languageNames")

local function filterChaptersByLang(raw_chapters, langs_selected)
  if not langs_selected or #langs_selected < 1 then
    return raw_chapters
  end

  local lang_map = {}
  for __, lang in ipairs(langs_selected) do
    lang_map[langNames.normalize(lang)] = true
  end

  local result = {}
  for __, chapter in ipairs(raw_chapters) do
    local lang = chapter.lang and langNames.normalize(chapter.lang) or "unknown"
    if lang == "" then
      lang = "unknown"
    end
    if lang_map[lang] then
      table.insert(result, chapter)
    end
  end

  return result
end


return filterChaptersByLang
