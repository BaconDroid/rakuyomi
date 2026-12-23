--- Finds the index of the given chapter on the chapter listing.
---
--- @param haystack Chapter[] The chapter listing.
--- @param needle Chapter The chapter being looked for.
--- @return number|nil The index of the chapter on the listing, or nil, if it could not be found.
local function findChapterIndex(haystack, needle)
  for i, chapter in ipairs(haystack) do
    if chapter.source_id == needle.source_id
        and chapter.manga_id == needle.manga_id
        and chapter.id == needle.id then
      return i
    end
  end

  return nil
end

return findChapterIndex
