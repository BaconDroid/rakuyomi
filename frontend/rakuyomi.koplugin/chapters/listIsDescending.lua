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
  -- Track the last numbered entry rather than the immediate predecessor, so a
  -- gap such as [1, ?, 2] still answers instead of giving up on the first pair.
  local previous = nil

  for _, chapter in ipairs(chapters) do
    local current = chapter.chapter_num
    if current ~= nil then
      if previous ~= nil and current ~= previous then
        return current < previous
      end

      previous = current
    end
  end

  return nil
end

return listIsDescending
