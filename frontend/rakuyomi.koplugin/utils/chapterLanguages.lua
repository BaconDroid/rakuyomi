local md5 = require("ffi/sha2").md5
local DataStorage = require("datastorage")
local LuaSettings = require("luasettings")
local filterChaptersByLang = require("utils/filterChaptersByLang")

local chapterLanguages = {}

function chapterLanguages.key(source_id, manga_id)
  return md5(source_id .. "/" .. manga_id) .. "_lang"
end

function chapterLanguages.load(chapters, source_id, manga_id)
  local seen = {}
  local lang_ids = {}
  for __, chapter in ipairs(chapters) do
    local lang = chapter.lang or "unknown"
    if not seen[lang] then
      seen[lang] = true
      table.insert(lang_ids, lang)
    end
  end

  if #lang_ids < 2 then
    return {}, {}, chapters
  end

  table.sort(lang_ids)
  local langs = {}
  for __, lang in ipairs(lang_ids) do
    table.insert(langs, { id = lang, name = lang })
  end

  local settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/rakuyomi_lang.lua")
  local selected = settings:readSetting(chapterLanguages.key(source_id, manga_id), {})
  if not selected or #selected == 0 then
    selected = lang_ids
  end

  return langs, selected, filterChaptersByLang(chapters, selected)
end

return chapterLanguages
