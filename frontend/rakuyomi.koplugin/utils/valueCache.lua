--- Stores one value and hands out deep copies of it, so callers mutating a
--- returned table cannot corrupt the cached copy. An empty cache is represented
--- by a `nil` value.
--- @class ValueCache
local ValueCache = {}
ValueCache.__index = ValueCache

--- @param value table
--- @return table
local function deep_copy(value)
  local copy = {}
  for key, item in pairs(value) do
    if type(item) == 'table' then
      copy[key] = deep_copy(item)
    else
      copy[key] = item
    end
  end
  return copy
end

--- @return ValueCache
function ValueCache:new()
  return setmetatable({ value = nil }, ValueCache)
end

--- @return table|nil A deep copy of the cached value, or `nil` when empty.
function ValueCache:get()
  if self.value == nil then
    return nil
  end
  return deep_copy(self.value)
end

--- @param value table
--- @return nil
function ValueCache:set(value)
  self.value = deep_copy(value)
end

--- @return nil
function ValueCache:invalidate()
  self.value = nil
end

return ValueCache
