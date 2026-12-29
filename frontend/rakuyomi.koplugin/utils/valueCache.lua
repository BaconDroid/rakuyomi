local ValueCache = {}
ValueCache.__index = ValueCache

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

function ValueCache:new()
  return setmetatable({ value = nil }, ValueCache)
end

function ValueCache:get()
  if self.value == nil then
    return nil
  end
  return deep_copy(self.value)
end

function ValueCache:set(value)
  self.value = deep_copy(value)
end

function ValueCache:invalidate()
  self.value = nil
end

return ValueCache
