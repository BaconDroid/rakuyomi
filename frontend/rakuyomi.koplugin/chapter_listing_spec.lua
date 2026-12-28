local spec_helper = require("spec_helper")

local function load_chapter_listing()
  local state = {
    errors = {},
    shown = {},
    lfs_attributes = function() return nil end,
    last_read = function() return nil end,
    next_chapter = function() return nil end,
  }
  local stubs = {
    ["ui/bidi"] = {},
    ["ui/widget/buttondialog"] = {},
    ["ui/widget/infomessage"] = {
      new = function(_, opts) return opts end,
    },
    ["ui/widget/inputdialog"] = {},
    ["ui/uimanager"] = {
      show = function(_, widget) state.shown[#state.shown + 1] = widget end,
      close = function() end,
      setDirty = function() end,
    },
    ["ui/widget/confirmbox"] = {},
    ["ui/trapper"] = {
      wrap = function(_, fn) return fn() end,
    },
    device = {
      screen = { scaleBySize = function(_, value) return value end },
    },
    logger = {
      info = function() end,
      dbg = function() end,
      warn = function() end,
    },
    LoadingDialog = {},
    ["ffi/util"] = {},
    ["gettext+"] = function(text) return text end,
    ["ui/widget/iconbutton"] = {},
    ["ui/widget/horizontalgroup"] = {},
    ["ui/widget/button"] = {},
    ["ffi/sha2"] = { md5 = function(text) return text end },
    datastorage = {},
    luasettings = {},
    ["ui/network/manager"] = {},
    ["libs/libkoreader-lfs"] = {
      attributes = function(path, attr) return state.lfs_attributes(path, attr) end,
    },
    Backend = {
      listCachedChapters = function() return { type = "ERROR", message = "offline" } end,
    },
    ["jobs/DownloadChapter"] = {
      new = function() return nil end,
    },
    ["jobs/DownloadUnreadChapters"] = {},
    ["jobs/DownloadSpecificChapters"] = {},
    DownloadUnreadChaptersJobDialog = {},
    Icons = {},
    ["widgets/Menu"] = { extend = spec_helper.stub_extend },
    ["widgets/Listing"] = { extend = spec_helper.stub_extend },
    ErrorDialog = {
      show = function(_, message) state.errors[#state.errors + 1] = message end,
      showIfError = function() return false end,
    },
    MangaReader = {},
    MangaInfoWidget = {},
    CheckboxDialog = {},
    ["widgets/TitleBarButtonHeight"] = {},
    testing = { emitEvent = function() end },
    ["utils/calcLastReadText"] = function() return "" end,
    ["utils/filterChaptersByLang"] = function(_, chapters) return chapters end,
    ["utils/findLastRead"] = function(chapters) return state.last_read(chapters) end,
    ["utils/getChapterDisplayName"] = function() return "chapter" end,
    ["utils/formatErrors"] = function() return "" end,
    ["utils/closeThen"] = function(_, fn) return fn() end,
    ["chapters/orderedChapters"] = {
      order = function(_, chapters) return chapters end,
    },
    TrackingMenu = {},
    ["chapters/findNextChapter"] = function(chapters, chapter)
      return state.next_chapter(chapters, chapter)
    end,
    ["chapters/findPreviousChapter"] = function() return nil end,
    ["ui/font"] = {
      getFace = function() return {} end,
    },
  }

  local old_defaults = rawget(_G, "G_defaults")
  _G.G_defaults = { readSetting = function() return 1 end }
  local ChapterListing = spec_helper.load_module("ChapterListing", stubs)
  _G.G_defaults = old_defaults
  return { ChapterListing = ChapterListing, state = state }
end

local function new_listing(loaded)
  return setmetatable({}, { __index = loaded.ChapterListing })
end

describe("ChapterListing validation", function()
  it("uses the ordered chapters when available", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    listing.chapters = { { id = "visible" } }
    assert.are.equal(listing.chapters, loaded.ChapterListing.visibleChapters(listing))
    listing._ordered_chapters = { { id = "ordered" } }
    assert.are.equal(listing._ordered_chapters, loaded.ChapterListing.visibleChapters(listing))
  end)

  it("keeps cached chapters when a forced refresh fails", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    listing.manga = { id = "m", source = { id = "s" } }
    listing.raw_chapters = { { id = "cached" } }
    listing._refresh_langs_selected = false
    listing.updateItems = function(self) self.updated = (self.updated or 0) + 1 end

    loaded.ChapterListing.updateChapterList(listing, true)

    assert.are.equal(1, #listing.raw_chapters)
    assert.are.equal("offline", loaded.state.errors[1])
    assert.are.equal(1, listing.updated)
  end)

  it("blocks locked chapters before downloading", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    listing.downloadChapter = function() error("download must not start") end

    loaded.ChapterListing.openChapterOnReader(listing, { locked = true })

    assert.are.equal("Chapter is locked", loaded.state.shown[1].text)
  end)

  it("re-downloads a chapter whose cached file is gone", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    local chapter = {
      source_id = "s",
      manga_id = "m",
      id = "c",
      chapter_num = 1,
      file = "/missing/chapter.cbz",
    }
    local callback_calls = 0

    loaded.ChapterListing.downloadChapter(listing, chapter, nil, function()
      callback_calls = callback_calls + 1
    end)

    assert.is_nil(chapter.file)
    assert.are.equal(0, callback_calls)
    assert.are.equal("Could not download chapter.", loaded.state.errors[1])
  end)

  it("opens the first chapter when continuing with nothing read", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    local first = { id = "first" }
    local second = { id = "second" }
    listing.chapters = { first, second }
    loaded.state.last_read = function() return first end
    loaded.state.next_chapter = function() error("must not advance") end
    local opened
    listing.openChapterOnReader = function(_, chapter) opened = chapter end
    local old_reader = rawget(_G, "G_reader_settings")
    _G.G_reader_settings = { isTrue = function() return true end }

    loaded.ChapterListing.readContinue(listing, true)
    _G.G_reader_settings = old_reader

    assert.are.equal(first, opened)
  end)

  it("advances after a read chapter when continuing", function()
    local loaded = load_chapter_listing()
    local listing = new_listing(loaded)
    local first = { id = "first", read = true }
    local second = { id = "second" }
    listing.chapters = { first, second }
    loaded.state.last_read = function() return first end
    loaded.state.next_chapter = function() return second end
    local opened
    listing.openChapterOnReader = function(_, chapter) opened = chapter end
    local old_reader = rawget(_G, "G_reader_settings")
    _G.G_reader_settings = { isTrue = function() return true end }

    loaded.ChapterListing.readContinue(listing, true)
    _G.G_reader_settings = old_reader

    assert.are.equal(second, opened)
  end)
end)
