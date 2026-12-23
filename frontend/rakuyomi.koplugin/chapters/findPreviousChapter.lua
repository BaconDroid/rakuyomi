local findAdjacentChapter = require('chapters/findAdjacentChapter')

--- Finds the previous chapter (earlier in story) from the given chapter.
--- This mirrors findNextChapter but in the opposite direction.
---
--- @param chapters Chapter[] The list of chapters of the manga.
--- @param current_chapter Chapter The current chapter.
--- @param is_desc boolean? Whether the chapter list is sorted newest first
--- (descending). Defaults to `true`, keeping the historical assumption that
--- the chapter list is ordered newest first.
--- @return Chapter|nil chapter The previous chapter, if found, or nil.
local function findPreviousChapter(chapters, current_chapter, is_desc)
  return findAdjacentChapter(chapters, current_chapter, is_desc, false, false)
end

return findPreviousChapter
