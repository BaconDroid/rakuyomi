local rapidjson = require("rapidjson")
local ChapterListing = require("ChapterListing")
local LibraryView = require("LibraryView")
local BackendStart = require("BackendStart")
local Trapper = require("ui/trapper")

local Shared = {}

function Shared:getZipComment(filepath)
  local f, err = io.open(filepath, "rb")
  if not f then return nil, err end

  local size = f:seek("end")

  local read_size = math.min(size, 65535 + 22)

  f:seek("set", size - read_size)
  local data = f:read(read_size)
  f:close()

  if not data then return nil, "Cannot read file data" end

  for i = read_size - 21, 1, -1 do
    if data:sub(i, i + 3) == "\x50\x4b\x05\x06" then
      local len_low = data:byte(i + 20)
      local len_high = data:byte(i + 21)
      local comment_len = len_low + (len_high * 256)

      if i + 21 + comment_len == read_size then
        if comment_len > 0 then
          return data:sub(i + 22, i + 21 + comment_len)
        else
          return ""
        end
      end
    end
  end

  return nil, "Not found EOCD"
end

function Shared:getOrigin(filepath)
  local comment = Shared:getZipComment(filepath)
  if not comment or comment == "" then return nil end

  local ok, data = pcall(function()
    return rapidjson.decode(comment)
  end)

  if not ok then return nil end
  if type(data) ~= "table"
      or type(data.chapter_id) ~= "string"
      or type(data.manga_id) ~= "string"
      or type(data.source_id) ~= "string" then
    return nil
  end

  return {
    chapter_id = data.chapter_id,
    manga_id = {
      manga_id = data.manga_id,
      source_id = data.source_id,
    },
  }
end

function Shared:openChapterListingFromFile(filepath, hideTopClose)
  local origin = Shared:getOrigin(filepath)
  if not origin then return false end

  local manga = {
    id = origin.manga_id.manga_id,
    source = { id = origin.manga_id.source_id, name = "", version = 0, languages = {} },
    title = "",
    in_library = false,
    viewer = "DefaultViewer",
    state_viewer = false,
  }

  local focus_manga_id = origin.manga_id.manga_id
  local focus_manga_source_id = origin.manga_id.source_id

  return BackendStart.whenReady(function()
    Trapper:wrap(function()
      ChapterListing:fetchAndShow(manga, function()
        LibraryView:fetchAndShow(nil, nil, {
          hideTopClose = hideTopClose,
          focus_manga_id = focus_manga_id,
          focus_manga_source_id = focus_manga_source_id,
        })
      end, true, origin.chapter_id)
    end)
  end)
end

return Shared
