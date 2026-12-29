local PageOverlap = {}

PageOverlap.MAX_PERCENT = 50

function PageOverlap.computePixels(visible_height, percent)
  local value = tonumber(percent) or 0
  value = math.max(0, math.min(PageOverlap.MAX_PERCENT, value))
  return math.floor((visible_height or 0) * value / 100)
end

return PageOverlap
