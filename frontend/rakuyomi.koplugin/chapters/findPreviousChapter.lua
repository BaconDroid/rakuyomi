local findAdjacentChapter = require('chapters/findAdjacentChapter')

local function findPreviousChapter(chapters, current_chapter, is_desc)
  return findAdjacentChapter(chapters, current_chapter, is_desc, false)
end

return findPreviousChapter
