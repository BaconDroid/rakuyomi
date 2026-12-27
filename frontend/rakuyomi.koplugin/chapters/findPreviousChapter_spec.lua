---@diagnostic disable: undefined-global, undefined-field
local findPreviousChapter = require('chapters/findPreviousChapter')
local makeChapter = require('chapters/chapterFixture')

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

  it('steps back into the previous volume when chapter numbers restart', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1, scanlator = 'a' }),
      makeChapter({ volume_num = 1, chapter_num = 2, scanlator = 'a' }),
      makeChapter({ volume_num = 2, chapter_num = 1, scanlator = 'b' }),
      makeChapter({ volume_num = 2, chapter_num = 2, scanlator = 'b' }),
    }

    assert.equal(chapters[2], findPreviousChapter(chapters, chapters[3]))
    assert.equal(chapters[3], findPreviousChapter(chapters, chapters[4]))
  end)

  it('prefers the previous volume over a lower chapter number in another volume', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1, scanlator = 'x' }),
      makeChapter({ volume_num = 2, chapter_num = 1, scanlator = 'y' }),
      makeChapter({ volume_num = 2, chapter_num = 2, scanlator = 'x' }),
    }

    assert.equal(chapters[2], findPreviousChapter(chapters, chapters[3]))
  end)

  it('keeps the chapter-only order in a mixed list with some volumes', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ title = 'c3', id = 'c3' }),
      makeChapter({ volume_num = 1, chapter_num = 4 }),
      makeChapter({ title = 'Bonus', id = 'bonus' }),
    }
    chapters[3].chapter_num = 3

    assert.equal(chapters[3], findPreviousChapter(chapters, chapters[4]))
    assert.equal(chapters[2], findPreviousChapter(chapters, chapters[3]))
  end)
end)
