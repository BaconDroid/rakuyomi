local findAdjacentChapter = require('chapters/findAdjacentChapter')

local function findNextChapter(chapters, current_chapter, is_desc)
  return findAdjacentChapter(chapters, current_chapter, is_desc, true)
end

return findNextChapter
