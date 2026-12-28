local function stub_extend(base, child)
  return setmetatable(child or {}, { __index = base })
end

local function load_module(name, stubs)
  local before = {}
  for module_name in pairs(package.loaded) do
    before[module_name] = true
  end

  local saved = {}
  for module_name, module in pairs(stubs) do
    saved[module_name] = { loaded = package.loaded[module_name], preload = package.preload[module_name] }
    package.loaded[module_name] = nil
    package.preload[module_name] = function() return module end
  end

  package.loaded[name] = nil
  local ok, loaded = pcall(require, name)

  for module_name, value in pairs(saved) do
    package.loaded[module_name] = value.loaded
    package.preload[module_name] = value.preload
  end
  package.loaded[name] = nil
  for module_name in pairs(package.loaded) do
    if not before[module_name] and not stubs[module_name] then
      package.loaded[module_name] = nil
    end
  end
  assert(ok, loaded)
  return loaded
end

return {
  load_module = load_module,
  stub_extend = stub_extend,
}
