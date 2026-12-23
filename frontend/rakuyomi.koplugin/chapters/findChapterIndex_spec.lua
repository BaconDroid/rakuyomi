---@diagnostic disable: undefined-global, undefined-field
local findChapterIndex = require('chapters/findChapterIndex')
local makeChapter = require('chapters/chapterFixture')

describe('findChapterIndex', function()
  it('returns the position of the matching chapter', function()
    local target = makeChapter({ volume_num = 2, chapter_num = 5 })
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 2, chapter_num = 4 }),
      target,
    }

    assert.equal(3, findChapterIndex(chapters, target))
  end)

  it('matches a chapter with the same identity in another table', function()
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
    }

    assert.equal(2, findChapterIndex(chapters, makeChapter({ volume_num = 1, chapter_num = 2 })))
  end)

  it('returns nil when no chapter has the same identity', function()
    local chapters = {
      makeChapter({ volume_num = 1, chapter_num = 1 }),
      makeChapter({ volume_num = 1, chapter_num = 2 }),
    }

    assert.is_nil(findChapterIndex(chapters, makeChapter({ volume_num = 1, chapter_num = 3 })))
  end)

  it('returns nil when an identity field is missing on either side', function()
    local chapter = makeChapter({ volume_num = 1, chapter_num = 1 })
    local needle_without_id = makeChapter({ volume_num = 1, chapter_num = 1 })
    needle_without_id.id = nil

    assert.is_nil(findChapterIndex({ chapter }, needle_without_id))

    local chapter_without_source = makeChapter({ volume_num = 1, chapter_num = 1 })
    chapter_without_source.source_id = nil

    assert.is_nil(findChapterIndex({ chapter_without_source }, chapter))
  end)
end)
