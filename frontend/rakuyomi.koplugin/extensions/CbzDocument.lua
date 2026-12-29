local PdfDocument = require('document/pdfdocument')
local logger = require("logger")
local rapidjson = require("rapidjson")
local Paths = require('Paths')
local Device = require("device")
local execute_binary_fast = require("utils/executeBinaryFast")

local CBZ_METADATA_READER_COMMAND_OVERRIDE = os.getenv('RAKUYOMI_CBZ_METADATA_READER_COMMAND_OVERRIDE')
local CBZ_METADATA_READER_COMMAND_WORKING_DIRECTORY = os.getenv('RAKUYOMI_CBZ_METADATA_READER_WORKING_DIRECTORY')

local chapter_by_file_path = {}


local function getString(metadata, key)
  local value = metadata[key]
  if type(value) == "string" then
    local trimmed = value:match("^%s*(.-)%s*$")
    return trimmed ~= "" and trimmed or nil
  end
  return nil
end

local function getNumber(metadata, key)
  local value = metadata[key]
  if type(value) == "number" then
    return value
  elseif type(value) == "string" then
    return tonumber(value)
  end
  return nil
end

local CbzDocument = PdfDocument:extend {
}

function CbzDocument:getDocumentProps()
  local base_props = PdfDocument.getDocumentProps(self)

  local json_content = self:_getComicBookInfoJSON()
  if not json_content then
    logger.warn("CbzDocument: No JSON content received from metadata source.")
    return base_props
  end

  local info = self:_parseMetadata(json_content)
  if not info then
    logger.warn("CbzDocument: Failed to parse JSON content.")
    return base_props
  end

  for key, value in pairs(info) do
    base_props[key] = value
  end

  return base_props
end

function CbzDocument:registerChapterFile(file_path, chapter)
  chapter_by_file_path[file_path] = chapter
end

function CbzDocument:_getComicBookInfoJSON()
  local chapter = chapter_by_file_path[self.file]
  if Device:isAndroid() and chapter then
    local json_content = self:_getComicBookInfoJSONFromServer(chapter)
    if json_content then
      return json_content
    end
  end

  return self:_getComicBookInfoJSONFromBinary()
end

function CbzDocument:_getComicBookInfoJSONFromServer(chapter)
  local Backend = require("Backend")
  local ok, response = pcall(Backend.getChapterMetadata, chapter.source_id,
      chapter.manga_id, chapter.id)
  if not ok or response == nil or response.type ~= 'SUCCESS' then
    logger.warn("CbzDocument: Server returned no metadata for", self.file,
        response and response.message or "")
    return nil
  end

  local json_content = rapidjson.encode(response.body)
  if json_content == "{}" then
    logger.dbg("CbzDocument: Server returned empty metadata for", self.file)
    return nil
  end

  logger.dbg("CbzDocument: Successfully received JSON from server for", self.file)
  return json_content
end

function CbzDocument:_getComicBookInfoJSONFromBinary()
  local file_path = self.file

  local command_path
  if CBZ_METADATA_READER_COMMAND_OVERRIDE then
    command_path = CBZ_METADATA_READER_COMMAND_OVERRIDE
    logger.dbg("CbzDocument: Using overridden command:", command_path)
  else
    command_path = Paths.getPluginDirectory() .. "/cbz_metadata_reader"
    logger.dbg("CbzDocument: Using default command path:", command_path)
  end

  logger.dbg("CbzDocument: Executing binary via FFI:", command_path, "with file:", file_path)

  local json_content, err = execute_binary_fast(command_path, file_path, CBZ_METADATA_READER_COMMAND_WORKING_DIRECTORY)

  if not json_content or json_content == "" or json_content == "{}" then
    if err then
      logger.warn("CbzDocument: Command execution failed:", err)
    else
      logger.dbg("CbzDocument: Rust binary returned no valid JSON metadata for", file_path)
    end
    return nil
  end

  logger.dbg("CbzDocument: Successfully received JSON from binary for", file_path)
  return json_content
end

function CbzDocument:_parseMetadata(json_content)
  if not rapidjson or not rapidjson.decode then
    logger.warn("CbzDocument: rapidjson library/decode function not available, cannot parse metadata JSON.")
    return
  end

  local ok, parsed_data = pcall(rapidjson.decode, json_content)

  if not ok or type(parsed_data) ~= "table" then
    logger.warn("CbzDocument: Failed to parse JSON with rapidjson or result is not a table:", parsed_data)
    return nil
  end

  local metadata = parsed_data
  local info = {}

  info.title = getString(metadata, "title")
  info.series = getString(metadata, "series")
  info.publisher = getString(metadata, "publisher")
  info.notes = getString(metadata, "notes")
  info.language = getString(metadata, "language")
  info.keywords = getString(metadata, "keywords")
  info.author = getString(metadata, "authors")
  info.series_index = getNumber(metadata, "series_index")

  local rating = getNumber(metadata, "rating")
  if rating and rating >= 0 then
    info.rating = rating
  end

  local pub_year = getNumber(metadata, "publication_year")
  if pub_year then
    info.publication_year = pub_year
  end

  return info
end

function CbzDocument:register(registry)
  if self.registered == registry then
    return
  end
  self.registered = registry
  registry:addProvider("cbz", "application/vnd.comicbook+zip", self, 110)
end

return CbzDocument
