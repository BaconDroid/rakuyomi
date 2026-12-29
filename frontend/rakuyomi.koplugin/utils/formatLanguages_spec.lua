---@diagnostic disable: undefined-global, undefined-field
local formatLanguages = require('utils/formatLanguages')

describe('formatLanguages', function()
  it('should return nil for an empty list', function()
    assert.is_nil(formatLanguages(nil))
    assert.is_nil(formatLanguages({}))
  end)

  it('should normalise BCP-47 variants and display names', function()
    --- @type string[]
    local languages = { 'en', 'zh-Hans', 'pt-BR', 'zh-Hant', 'EN' }

    assert.equal('Chinese, English, Portuguese', formatLanguages(languages))
  end)

  it('should group full language names with their ISO codes', function()
    --- @type string[]
    local languages = { 'English', 'en-US', 'Portuguese', 'pt-BR', 'Japanese' }

    assert.equal('English, Japanese, Portuguese', formatLanguages(languages))
  end)

  it('should fall back to ISO 639-3 aliases for known two-letter languages', function()
    local languages = { 'eng', 'ger', 'deu', 'jpn', 'zho' }

    assert.equal('Chinese, English, German, Japanese', formatLanguages(languages))
    assert.equal('fil', formatLanguages({ 'fil' }))
    assert.equal('Chinese, cmn', formatLanguages({ 'zho', 'cmn' }))
  end)

  it('should include macro languages and group special language codes as multi', function()
    assert.equal('Baluchi, Serbo-Croatian', formatLanguages({ 'bal', 'hbs', 'Serbo-Croatian' }))
    assert.equal('Multi', formatLanguages({ 'all', 'mis', 'mul', 'multi', 'other', 'und', 'zxx' }))
  end)

  it('should sort the language names alphabetically', function()
    --- @type string[]
    local languages = { 'vi', 'de', 'fr' }

    assert.equal('French, German, Vietnamese', formatLanguages(languages))
  end)

  it('should cap the number of listed names at the default maximum', function()
    --- @type string[]
    local languages = { 'ar', 'de', 'en', 'fr', 'it', 'ja' }

    assert.equal('Arabic, English, French, German +2', formatLanguages(languages))
  end)

  it('should honour an explicit maximum', function()
    --- @type string[]
    local languages = { 'ar', 'de', 'en', 'fr', 'it', 'ja' }

    assert.equal('Arabic, English +4', formatLanguages(languages, 2))
  end)

  it('should keep the full list when it fits under the maximum', function()
    --- @type string[]
    local languages = { 'en', 'vi' }

    assert.equal('English, Vietnamese', formatLanguages(languages, 5))
  end)

  it('should keep very long lists short', function()
    local languages = {}
    for i = 1, 50 do
      languages[i] = string.format('c%02d', i)
    end

    assert.equal('c01, c02, c03, c04 +46', formatLanguages(languages))
  end)
end)
