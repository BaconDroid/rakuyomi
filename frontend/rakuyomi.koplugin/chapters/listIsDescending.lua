local compareChapterNumbers = require('chapters/compareChapterNumbers')
local allChaptersNumbered = require('chapters/allChaptersNumbered')

local function listIsDescending(chapters)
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
