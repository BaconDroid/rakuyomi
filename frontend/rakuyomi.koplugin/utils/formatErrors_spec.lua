---@diagnostic disable: undefined-global, undefined-field
package.preload['gettext+'] = function()
  return function(msgid) return msgid end
end

local formatErrors = require('utils/formatErrors')

describe('formatErrors', function()
  local function format_error(err)
    return string.format('%d | %s', err.code, err.reason)
  end

  it('returns the no errors message for a nil or empty list', function()
    assert.equal('No errors', formatErrors(nil, format_error))
    assert.equal('No errors', formatErrors({}, format_error))
  end)

  it('formats a single error', function()
    assert.equal('1 | first', formatErrors({ { code = 1, reason = 'first' } }, format_error))
  end)

  it('joins one line per error when there are at most five', function()
    local errors = {}
    for i = 1, 5 do
      errors[i] = { code = i, reason = 'r' .. i }
    end

    assert.equal('1 | r1\n2 | r2\n3 | r3\n4 | r4\n5 | r5', formatErrors(errors, format_error))
  end)

  it('collapses the errors past the fifth into a trailing count', function()
    local errors = {}
    for i = 1, 7 do
      errors[i] = { code = i, reason = 'r' .. i }
    end

    assert.equal(
      '1 | r1\n2 | r2\n3 | r3\n4 | r4\n5 | r5\n… and 2 more errors',
      formatErrors(errors, format_error)
    )
  end)
end)
