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
