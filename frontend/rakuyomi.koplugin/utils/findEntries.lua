local function findEntries(definitions, key)
  for __, tuple in ipairs(definitions) do
    if tuple[1] == key then
      return tuple[2]
    end
  end
  return nil
end

return findEntries
