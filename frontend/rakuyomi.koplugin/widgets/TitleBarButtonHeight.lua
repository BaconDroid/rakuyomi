local function titleBarTextButtonHeight(title_bar, icon_size, padding)
  local height = icon_size
  local filler_span
  if title_bar.with_bottom_line and title_bar[2] then
    filler_span = title_bar[2][1]
  end
  if filler_span and type(filler_span.width) == "number" then
    height = math.max(1, math.min(icon_size, filler_span.width - 2 * padding))
  end
  return height
end

return titleBarTextButtonHeight
