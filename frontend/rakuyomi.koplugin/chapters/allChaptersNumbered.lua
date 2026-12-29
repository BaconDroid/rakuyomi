local function allChaptersNumbered(chapters)
  for _, chapter in ipairs(chapters) do
    if chapter.chapter_num == nil then
      return false
    end
  end
  return true
end

return allChaptersNumbered
