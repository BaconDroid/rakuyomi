local listIsDescending = require('chapters/listIsDescending')
local findChapterIndex = require('chapters/findChapterIndex')
local compareChapterNumbers = require('chapters/compareChapterNumbers')
local allChaptersNumbered = require('chapters/allChaptersNumbered')

local function findAdjacentChapter(chapters, current_chapter, is_desc, want_next)
  local best_numbered = nil
  local best_dated = nil
  local compare_volumes = allChaptersNumbered(chapters)

  local function compare_numbered(a, b)
    if compare_volumes then
      return compareChapterNumbers(a, b)
    end
    if a.chapter_num == b.chapter_num then
      return 0
    end
    return a.chapter_num < b.chapter_num and -1 or 1
  end

  for __, candidate in ipairs(chapters) do
    if candidate.chapter_num ~= nil and current_chapter.chapter_num ~= nil then
      local order = compare_numbered(candidate, current_chapter)
      if want_next and order <= 0 then
        goto continue
      elseif not want_next and order >= 0 then
        goto continue
      end

      if best_numbered == nil then
        best_numbered = candidate
      else
        local best_order = compare_numbered(candidate, best_numbered)
        if want_next and best_order < 0 then
          best_numbered = candidate
        elseif not want_next and best_order > 0 then
          best_numbered = candidate
        elseif best_order == 0
            and current_chapter.scanlator ~= nil
            and candidate.scanlator == current_chapter.scanlator then
          best_numbered = candidate
        end
      end

      goto continue
    end

    if candidate.last_updated ~= nil and current_chapter.last_updated ~= nil then
      if want_next and candidate.last_updated > current_chapter.last_updated then
        if best_dated == nil or candidate.last_updated < best_dated.last_updated then
          best_dated = candidate
        end
      elseif not want_next and candidate.last_updated < current_chapter.last_updated then
        if best_dated == nil or candidate.last_updated > best_dated.last_updated then
          best_dated = candidate
        end
      end
    end

    ::continue::
  end

  if best_numbered ~= nil then
    return best_numbered
  end
  if best_dated ~= nil then
    return best_dated
  end

  local index = findChapterIndex(chapters, current_chapter)
  if index == nil then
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
