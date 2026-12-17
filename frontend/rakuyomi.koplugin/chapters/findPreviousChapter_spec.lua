---@diagnostic disable: undefined-global, undefined-field
local findPreviousChapter = require('chapters/findPreviousChapter')

--- @return Chapter
local function makeChapter(fields)
  local chapter = {
    source_id = 'test',
    manga_id = 'test',
    downloaded = false,
    read = false,
    id = 'id-' .. (fields.volume_num or 'unknown') .. '-' .. (fields.chapter_num or 'unknown'),
    scanlator = 'test',
  }

  for key, value in pairs(fields) do
    chapter[key] = value
  end

  return chapter
end

describe('findPreviousChapter', function()
  it('steps back through an ascending list when the caller passes no direction', function()
    local unnumbered = makeChapter({ volume_num = 1, title = '?' })
    unnumbered.chapter_num = nil

    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      unnumbered,
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ volume_num = 1, chapter_num = 3 }),
    }

    -- The list climbs, so the chapter before the unnumbered entry is the one at
    -- the preceding index. Assuming "newest first" returned the following one.
    local previous_chapter = findPreviousChapter(chapters, unnumbered)

    assert.equal(chapters[1], previous_chapter)
  end)

  it('steps back through a descending list when the caller passes no direction', function()
    local unnumbered = makeChapter({ volume_num = 1, title = '?' })
    unnumbered.chapter_num = nil

    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 3 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      unnumbered,
      makeChapter({ volume_num = 1, chapter_num = 1 }),
    }

    -- Descending list, so the earlier chapter sits at the following index.
    local previous_chapter = findPreviousChapter(chapters, unnumbered)

    assert.equal(chapters[4], previous_chapter)
  end)
end)
