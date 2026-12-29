local isBeforeChapter = require('utils/isBeforeChapter')

local OrderedChapters = {}

function OrderedChapters.cacheKey(sorting_mode, selected_scanlator, langs_selected)
  return table.concat({
    tostring(sorting_mode or ''),
    tostring(selected_scanlator or ''),
    table.concat(langs_selected or {}, '\0'),
  }, '\0')
end

function OrderedChapters.order(chapters, sorting_mode, selected_scanlator, unknown_scanlator)
  local indexed = {}
  local index = 0
  for __, chapter in ipairs(chapters) do
    local chapter_scanlator = chapter.scanlator or unknown_scanlator
    if selected_scanlator == nil or chapter_scanlator == selected_scanlator then
      index = index + 1
      indexed[index] = {
        index = index,
        volume_num = chapter.volume_num,
        chapter_num = chapter.chapter_num,
        last_updated = chapter.last_updated,
        ch = chapter,
      }
    end
  end

  if sorting_mode == 'chapter_ascending' then
    table.sort(indexed, isBeforeChapter)
  else
    table.sort(indexed, function(a, b) return isBeforeChapter(b, a) end)
  end

  local ordered = {}
  for i, entry in ipairs(indexed) do
    ordered[i] = entry.ch
  end

  return ordered
end

return OrderedChapters
