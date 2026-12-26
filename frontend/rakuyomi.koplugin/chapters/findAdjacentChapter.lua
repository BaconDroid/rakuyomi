local listIsDescending = require('chapters/listIsDescending')
local findChapterIndex = require('chapters/findChapterIndex')
local compareChapterNumbers = require('chapters/compareChapterNumbers')

--- Finds the chapter adjacent to `current_chapter` in the given direction.
---
--- @param chapters Chapter[] The list of chapters of the manga.
--- @param current_chapter Chapter The current chapter.
--- @param is_desc boolean? Whether the chapter list is sorted newest first.
--- @param want_next boolean Whether to look for the next rather than previous chapter.
--- @param require_index boolean Whether a missing chapter index raises instead of returning nil.
--- @return Chapter|nil chapter The adjacent chapter, if found, or nil.
local function findAdjacentChapter(chapters, current_chapter, is_desc, want_next, require_index)
  local best_candidate = nil

  for __, candidate in ipairs(chapters) do
    if candidate.chapter_num ~= nil and current_chapter.chapter_num ~= nil then
      local order = compareChapterNumbers(candidate, current_chapter)
      if want_next and order <= 0 then
        goto continue
      elseif not want_next and order >= 0 then
        goto continue
      end

      local best_order = best_candidate ~= nil
          and compareChapterNumbers(candidate, best_candidate) or nil
      if best_candidate == nil then
        best_candidate = candidate
      elseif want_next and best_order < 0 then
        best_candidate = candidate
      elseif not want_next and best_order > 0 then
        best_candidate = candidate
      elseif best_order == 0
          and current_chapter.scanlator ~= nil
          and candidate.scanlator == current_chapter.scanlator then
        best_candidate = candidate
      end

      goto continue
    end

    if candidate.last_updated ~= nil and current_chapter.last_updated ~= nil then
      if want_next and candidate.last_updated > current_chapter.last_updated then
        if best_candidate == nil or candidate.last_updated < best_candidate.last_updated then
          best_candidate = candidate
        end
      elseif not want_next and candidate.last_updated < current_chapter.last_updated then
        if best_candidate == nil or candidate.last_updated > best_candidate.last_updated then
          best_candidate = candidate
        end
      end
    end

    ::continue::
  end

  if best_candidate ~= nil then
    return best_candidate
  end

  local index = findChapterIndex(chapters, current_chapter)
  if index == nil then
    if require_index then
      assert(index ~= nil)
    end

    return nil
  end

  if is_desc == nil then
    is_desc = listIsDescending(chapters)
  end

  local offset = (want_next == (is_desc == false)) and 1 or -1
  local target = index + offset
  if target >= 1 and target <= #chapters then
    return chapters[target]
  end

  return nil
end

return findAdjacentChapter
