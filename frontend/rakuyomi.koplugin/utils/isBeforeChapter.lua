local function isBeforeChapter(a, b)
  if a.volume_num ~= nil and b.volume_num ~= nil and a.volume_num ~= b.volume_num then
    return a.volume_num < b.volume_num
  end

  if a.chapter_num ~= nil and b.chapter_num ~= nil and a.chapter_num ~= b.chapter_num then
    return a.chapter_num < b.chapter_num
  end

  if a.last_updated ~= nil and b.last_updated ~= nil and a.last_updated ~= b.last_updated then
    return a.last_updated > b.last_updated
  end

  if a.index ~= nil and b.index ~= nil then
    return a.index < b.index
  end
  return false
end


return isBeforeChapter
