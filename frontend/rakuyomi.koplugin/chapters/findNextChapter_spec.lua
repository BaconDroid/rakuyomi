---@diagnostic disable: undefined-global, undefined-field
local findNextChapter = require('chapters/findNextChapter')
local makeChapter = require('chapters/chapterFixture')

describe('findNextChapter', function()
  it('should be nil when there is a single chapter', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
    }
    local current_chapter = chapters[1]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.is_nil(next_chapter)
  end)

  it('should be nil when current chapter is the last one', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 3 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ volume_num = 1, chapter_num = 1 }),
    }
    local current_chapter = chapters[1]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.is_nil(next_chapter)
  end)

  it('should find chapter with the closest chapter number after the current one when it exists', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1.5 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ volume_num = 1, chapter_num = 1 }),
    }
    local current_chapter = chapters[3]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.is_not_nil(next_chapter)
    ---@diagnostic disable-next-line: need-check-nil
    assert.equal(1.5, next_chapter.chapter_num)
  end)

  it('should prefer chapters belonging to the same scanlation group', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 2, scanlator = 'cool scans' }),
      makeChapter({ volume_num = 1, chapter_num = 2, scanlator = 'fine scans' }),
      makeChapter({ volume_num = 1, chapter_num = 1, scanlator = 'cool scans' }),
    }
    local current_chapter = chapters[3]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.is_not_nil(next_chapter)
    ---@diagnostic disable-next-line: need-check-nil
    assert.equal('cool scans', next_chapter.scanlator)
  end)

  it('should fallback to source order when chapter has no chapter number', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, title = 'Prologue' }),
    }
    local current_chapter = chapters[3]
    local expected_next_chapter = chapters[2]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.equal(expected_next_chapter, next_chapter)
  end)

  it('should use the chapter right after the current one with ascending order', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, title = 'Prologue' }),
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
    }
    local current_chapter = chapters[1]
    local expected_next_chapter = chapters[2]

    local next_chapter = findNextChapter(chapters, current_chapter, false)

    assert.equal(expected_next_chapter, next_chapter)
  end)

  it('reads the direction from an ascending list when the caller passes none', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
      makeChapter({ volume_num = 1, chapter_num = 3 }),
    }

    -- Only an unnumbered chapter exercises the positional fallback, so put one
    -- in and nothing else the number/date logic can use.
    local unnumbered = makeChapter({ volume_num = 1, title = '?' })
    unnumbered.chapter_num = nil
    table.insert(chapters, 2, unnumbered)

    -- The list climbs 1, ?, 2, 3: ascending, so the chapter after the
    -- unnumbered entry is the one at the following index.
    local next_chapter = findNextChapter(chapters, chapters[2])

    assert.equal(chapters[3], next_chapter)
  end)

  it('continues into the next volume when chapter numbers restart', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1, scanlator = 'a' }),
      makeChapter({ volume_num = 1, chapter_num = 2, scanlator = 'a' }),
      makeChapter({ volume_num = 2, chapter_num = 1, scanlator = 'c' }),
      makeChapter({ volume_num = 2, chapter_num = 2, scanlator = 'b' }),
    }

    assert.equal(chapters[3], findNextChapter(chapters, chapters[2]))
    assert.equal(chapters[4], findNextChapter(chapters, chapters[3]))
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

    assert.equal(chapters[3], findNextChapter(chapters, chapters[2]))
    assert.equal(chapters[4], findNextChapter(chapters, chapters[3]))
  end)

  it('keeps date candidates separate from numbered candidates', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 2, last_updated = 100 }),
      makeChapter({ volume_num = 2, last_updated = 200 }),
      makeChapter({ volume_num = 2, chapter_num = 1, last_updated = 300 }),
    }

    assert.equal(chapters[2], findNextChapter(chapters, chapters[1]))
  end)

  it('returns nil when the current chapter is not in the list', function()
    local chapters = { makeChapter({ chapter_num = 1 }) }
    local missing = makeChapter({ volume_num = 9, chapter_num = 9 })
    missing.chapter_num = nil

    assert.is_nil(findNextChapter(chapters, missing))
  end)

  it('should pick the closest chapter published after the current one when numbers are unknown', function()
    --- @type Chapter[]
    local chapters = {
      makeChapter({ volume_num = 1, title = 'A', last_updated = 300 }),
      makeChapter({ volume_num = 1, title = 'B', last_updated = 100 }),
      makeChapter({ volume_num = 1, title = 'C', last_updated = 200 }),
    }
    local current_chapter = chapters[2]

    local next_chapter = findNextChapter(chapters, current_chapter)

    assert.is_not_nil(next_chapter)
    ---@diagnostic disable-next-line: need-check-nil
    assert.equal('C', next_chapter.title)
  end)
end)
