---@diagnostic disable: undefined-global, undefined-field
local orderedChapters = require('chapters/orderedChapters')

local function makeChapter(id, chapter_num, scanlator)
  return {
    id = id,
    chapter_num = chapter_num,
    scanlator = scanlator,
  }
end

describe('orderedChapters.cacheKey', function()
  it('returns the same key for the same inputs', function()
    local key = orderedChapters.cacheKey('chapter_descending', 'Group A', { 'en', 'pt' })

    assert.are.equal(key, orderedChapters.cacheKey('chapter_descending', 'Group A', { 'en', 'pt' }))
  end)

  it('changes when the sort mode changes', function()
    assert.are_not.equal(
      orderedChapters.cacheKey('chapter_ascending', nil, { 'en' }),
      orderedChapters.cacheKey('chapter_descending', nil, { 'en' })
    )
  end)

  it('changes when the scanlator filter changes', function()
    assert.are_not.equal(
      orderedChapters.cacheKey('chapter_ascending', 'Group A', { 'en' }),
      orderedChapters.cacheKey('chapter_ascending', 'Group B', { 'en' })
    )
    assert.are_not.equal(
      orderedChapters.cacheKey('chapter_ascending', nil, { 'en' }),
      orderedChapters.cacheKey('chapter_ascending', 'Group A', { 'en' })
    )
  end)

  it('changes when the language selection changes', function()
    assert.are_not.equal(
      orderedChapters.cacheKey('chapter_ascending', nil, { 'en' }),
      orderedChapters.cacheKey('chapter_ascending', nil, { 'en', 'pt' })
    )
    assert.are_not.equal(
      orderedChapters.cacheKey('chapter_ascending', nil, { 'en' }),
      orderedChapters.cacheKey('chapter_ascending', nil, {})
    )
  end)
end)

describe('orderedChapters.order', function()
  it('filters chapters by the selected scanlator', function()
    local chapters = {
      makeChapter('a', 1, 'Group A'),
      makeChapter('b', 2, 'Group B'),
      makeChapter('c', 3, 'Group A'),
    }

    local ordered = orderedChapters.order(chapters, 'chapter_ascending', 'Group A', 'Unknown')

    assert.are.equal(2, #ordered)
    assert.are.equal('a', ordered[1].id)
    assert.are.equal('c', ordered[2].id)
  end)

  it('matches chapters without a scanlator against the unknown label', function()
    local chapters = {
      makeChapter('a', 1, nil),
      makeChapter('b', 2, 'Group B'),
    }

    local ordered = orderedChapters.order(chapters, 'chapter_ascending', 'Unknown', 'Unknown')

    assert.are.equal(1, #ordered)
    assert.are.equal('a', ordered[1].id)
  end)

  it('sorts chapters ascending for chapter_ascending', function()
    local chapters = {
      makeChapter('two', 2, nil),
      makeChapter('three', 3, nil),
      makeChapter('one', 1, nil),
    }

    local ordered = orderedChapters.order(chapters, 'chapter_ascending', nil, 'Unknown')

    assert.are.equal('one', ordered[1].id)
    assert.are.equal('two', ordered[2].id)
    assert.are.equal('three', ordered[3].id)
  end)

  it('sorts chapters descending for any other sort mode', function()
    local chapters = {
      makeChapter('two', 2, nil),
      makeChapter('one', 1, nil),
      makeChapter('three', 3, nil),
    }

    local ordered = orderedChapters.order(chapters, 'chapter_descending', nil, 'Unknown')

    assert.are.equal('three', ordered[1].id)
    assert.are.equal('two', ordered[2].id)
    assert.are.equal('one', ordered[3].id)
  end)

  it('keeps a long descending list in strict order', function()
    local chapters = {}
    for i = 1, 200 do
      chapters[i] = makeChapter('c' .. i, i, nil)
    end

    local ordered = orderedChapters.order(chapters, 'chapter_descending', nil, 'Unknown')

    assert.are.equal(200, #ordered)
    for i = 1, 200 do
      assert.are.equal('c' .. (201 - i), ordered[i].id)
    end
  end)
end)
