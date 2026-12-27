local compareChapterNumbers = require('chapters/compareChapterNumbers')
local allChaptersNumbered = require('chapters/allChaptersNumbered')

--- Reports the order of a chapter list, read from the list itself.
---
--- The positional fallback needs to know which way the list runs, and the order
--- comes from the backend rather than from any display setting.
---
--- @param chapters Chapter[] The chapter list as given.
--- @return boolean|nil is_desc `true` when numbered chapters decrease along the
--- list, `false` when they increase, `nil` when nothing in the list can tell.
--- @private
local function listIsDescending(chapters)
  -- Track the last numbered entry rather than the immediate predecessor, so a
  -- gap such as [1, ?, 2] still answers instead of giving up on the first pair.
  local previous = nil
  local compare_volumes = allChaptersNumbered(chapters)

  for _, chapter in ipairs(chapters) do
    if chapter.chapter_num ~= nil then
      if previous ~= nil then
        local order
        if compare_volumes then
          order = compareChapterNumbers(chapter, previous)
        elseif chapter.chapter_num == previous.chapter_num then
          order = 0
        else
          order = chapter.chapter_num < previous.chapter_num and -1 or 1
        end
        if order ~= 0 then
          return order < 0
        end
      end

      previous = chapter
    end
  end

  return nil
end

return listIsDescending
