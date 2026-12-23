--- @param fields table
--- @return Chapter
local function makeChapter(fields)
  local chapter = {
    source_id = 'test',
    manga_id = 'test',
    downloaded = false,
    read = false,
    id = 'id-' .. (fields.volume_num or 'unknown') .. '-' .. (fields.chapter_num or 'unknown'),
    scanlator = 'test',
  }

  for key, value in pairs(fields) do
    chapter[key] = value
  end

  return chapter
end

return makeChapter
