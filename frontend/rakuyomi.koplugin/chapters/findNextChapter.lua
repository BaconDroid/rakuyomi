local findAdjacentChapter = require('chapters/findAdjacentChapter')

--- Attempts to find the next chapter from the given chapter, comparing by chapter number.
--- If multiple candidates are found, we'll attempt to pick a chapter belonging to
--- the same scanlation group.
--- If no candidate is found, the publish date is used, then the position in the
--- chapter list.
---
--- @param chapters Chapter[] The list of chapters of the manga.
--- @param current_chapter Chapter The current chapter.
--- @param is_desc boolean? Whether the chapter list is sorted newest first
--- (descending). Defaults to `true`, keeping the historical assumption that
--- the chapter list is ordered newest first.
--- @return Chapter|nil chapter The next chapter, if found, or nil.
local function findNextChapter(chapters, current_chapter, is_desc)
  return findAdjacentChapter(chapters, current_chapter, is_desc, true, true)
end

return findNextChapter
