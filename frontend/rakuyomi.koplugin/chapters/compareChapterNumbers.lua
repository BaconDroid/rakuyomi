--- Compares two numbered chapters by volume, then by chapter number.
---
--- A missing volume sorts as 0, matching the backend's chapter list order.
---
--- @param a Chapter
--- @param b Chapter
--- @return integer -1 when `a` comes before `b`, 0 when equal, 1 when after.
local function compareChapterNumbers(a, b)
  local a_volume = a.volume_num or 0
  local b_volume = b.volume_num or 0
  if a_volume ~= b_volume then
    return a_volume < b_volume and -1 or 1
  end
  if a.chapter_num ~= b.chapter_num then
    return a.chapter_num < b.chapter_num and -1 or 1
  end
  return 0
end

return compareChapterNumbers
