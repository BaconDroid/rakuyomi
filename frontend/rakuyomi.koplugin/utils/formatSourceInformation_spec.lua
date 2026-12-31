---@diagnostic disable: undefined-global, undefined-field
package.preload['gettext+'] = function()
  return function(msgid) return msgid end
end

local formatSourceInformation = require('utils/formatSourceInformation')

describe('formatSourceInformation', function()
  it('shows the source name and version as the title', function()
    local text, post_text = formatSourceInformation({
      name = 'MangaDex',
      version = '1.2.3',
      languages = { 'en' },
      source_of_source = 'https://example.org/source',
    })

    assert.equal('MangaDex (version 1.2.3)', text)
    assert.equal('English · https:...', post_text)
  end)

  it('keeps the title format for a numeric version', function()
    local text = formatSourceInformation({ name = 'Source', version = 2 })

    assert.equal('Source (version 2)', text)
  end)

  it('omits the language list when the source lists no languages', function()
    local _, post_text = formatSourceInformation({
      name = 'Source',
      version = 1,
      languages = {},
      source_of_source = 'abcdefgh',
    })

    assert.equal('abcdef...', post_text)
  end)

  it('falls back to Unknown when the source origin is missing', function()
    local _, post_text = formatSourceInformation({ name = 'Source', version = 1 })

    assert.equal('Unknown', post_text)
  end)

  it('keeps the language list before Unknown', function()
    local _, post_text = formatSourceInformation({
      name = 'Source',
      version = 1,
      languages = { 'en', 'vi' },
    })

    assert.equal('English, Vietnamese · Unknown', post_text)
  end)
  it('keeps post_text bounded for an overlong language name', function()
    local _, post_text = formatSourceInformation({
      name = 'Source',
      version = 1,
      languages = { string.rep('x', 50) },
      source_of_source = 'https://example.org/source',
    })

    assert.equal(string.rep('x', 21) .. '... · https:...', post_text)
  end)

end)
