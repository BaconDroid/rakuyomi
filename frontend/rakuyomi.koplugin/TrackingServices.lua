local TrackingServices = {}

--- @enum TrackingServices.labels
TrackingServices.labels = {
  anilist = "AniList",
  myanimelist = "MyAnimeList",
  shikimori = "Shikimori",
  bangumi = "Bangumi",
  mangabaka = "MangaBaka",
  kavita = "Kavita",
  komga = "Komga",
  suwayomi = "Suwayomi",
}

function TrackingServices.getLabel(service)
  return TrackingServices.labels[service] or service
end

function TrackingServices.getKeys()
  local keys = {}
  for k in pairs(TrackingServices.labels) do
    table.insert(keys, k)
  end
  table.sort(keys)
  return keys
end

--- Checks whether a service has a stored access token or API key.
--- @param settings table|nil
--- @param service string
--- @return boolean
function TrackingServices.hasToken(settings, service)
  if settings == nil then return false end
  local svc = settings[service]
  if svc == nil then return false end
  return (svc.access_token ~= nil and svc.access_token ~= "")
      or (svc.api_key ~= nil and svc.api_key ~= "")
end

return TrackingServices
