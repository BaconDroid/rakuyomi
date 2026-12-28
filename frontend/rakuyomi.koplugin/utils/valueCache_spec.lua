---@diagnostic disable: undefined-global, undefined-field
local ValueCache = require('utils/valueCache')

describe('ValueCache', function()
  it('returns nil before anything is cached', function()
    local cache = ValueCache:new()

    assert.is_nil(cache:get())
  end)

  it('returns the cached value', function()
    local cache = ValueCache:new()
    cache:set({ type = 'SUCCESS', body = { chapter_sorting_mode = 'chapter_descending' } })

    local value = cache:get()

    assert.are.equal('SUCCESS', value.type)
    assert.are.equal('chapter_descending', value.body.chapter_sorting_mode)
  end)

  it('returns a copy so callers cannot mutate the cached value', function()
    local cache = ValueCache:new()
    cache:set({ type = 'SUCCESS', body = { languages = { 'en' } } })

    local value = cache:get()
    value.body.languages[1] = 'pt'
    value.body.storage_size_limit = '10 GB'

    local fresh = cache:get()
    assert.are.equal('en', fresh.body.languages[1])
    assert.is_nil(fresh.body.storage_size_limit)
  end)

  it('keeps the cached value independent from the table passed to set', function()
    local cache = ValueCache:new()
    local settings = { type = 'SUCCESS', body = { languages = { 'en' } } }
    cache:set(settings)

    settings.body.languages[1] = 'pt'

    assert.are.equal('en', cache:get().body.languages[1])
  end)

  it('returns nil after invalidation', function()
    local cache = ValueCache:new()
    cache:set({ type = 'SUCCESS', body = {} })
    cache:invalidate()

    assert.is_nil(cache:get())
  end)
end)
