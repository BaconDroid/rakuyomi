--- Reports whether every chapter in the list has a chapter number.
---
--- The backend only sorts a list by volume and chapter when every chapter is
--- numbered; otherwise it keeps the source order reversed, so mixed lists must
--- not be compared by volume.
---
--- @param chapters Chapter[]
--- @return boolean
local function allChaptersNumbered(chapters)
  for _, chapter in ipairs(chapters) do
    if chapter.chapter_num == nil then
      return false
    end
  end
  return true
end

return allChaptersNumbered
