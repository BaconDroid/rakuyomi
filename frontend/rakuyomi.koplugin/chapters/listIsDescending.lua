--- Reports the order of a chapter list, read from the list itself.
---
--- The positional fallback needs to know which way the list runs, and the order
--- comes from the backend rather than from any display setting.
---
--- @param chapters Chapter[] The chapter list as given.
--- @return boolean|nil is_desc `true` when numbered chapters decrease along the
--- list, `false` when they increase, `nil` when nothing in the list can tell.
--- @private
local function listIsDescending(chapters)
  for i = 2, #chapters do
    local previous = chapters[i - 1].chapter_num
    local current = chapters[i].chapter_num

    if previous ~= nil and current ~= nil and previous ~= current then
      return previous > current
    end
  end

  return nil
end

return listIsDescending
