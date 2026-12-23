local isBeforeChapter = require('utils/isBeforeChapter')

--- Ordering and filtering helpers for the chapter listing.
local OrderedChapters = {}

--- Builds the cache key for the inputs that change the membership or order of
--- the chapter listing: the sort mode, the scanlator filter and the selected
--- languages. The chapter data itself is tracked separately by the caller, so a
--- data change always invalidates the cache.
--- @param sorting_mode string|nil
--- @param selected_scanlator string|nil
--- @param langs_selected string[]|nil
--- @return string
function OrderedChapters.cacheKey(sorting_mode, selected_scanlator, langs_selected)
  return table.concat({
    tostring(sorting_mode or ''),
    tostring(selected_scanlator or ''),
    table.concat(langs_selected or {}, '\0'),
  }, '\0')
end

--- Filters `chapters` by the selected scanlator and returns the chapters in
--- display order for `sorting_mode`.
--- @param chapters Chapter[]
--- @param sorting_mode string|nil
--- @param selected_scanlator string|nil
--- @param unknown_scanlator string Label used for chapters without a scanlator.
--- @return Chapter[]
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
