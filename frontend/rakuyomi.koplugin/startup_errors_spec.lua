package.preload['gettext+'] = function()
  return function(text) return text end
end

local StartupErrors = require('StartupErrors')

describe('StartupErrors', function()
  it('explains a newer library database without retry', function()
    local message, can_retry = StartupErrors.explain('was previously applied but is missing in the resolved migrations')

    assert.truthy(message:find('newer version', 1, true))
    assert.is_false(can_retry)
  end)

  it('recognises storage and lock failures as retryable', function()
    local storage_message, storage_retry = StartupErrors.explain('No space left on device')
    local sqlite_full_message, sqlite_full_retry = StartupErrors.explain('database or disk is full')
    local lock_message, lock_retry = StartupErrors.explain('database is locked')

    assert.truthy(storage_message:find('out of storage space', 1, true))
    assert.is_true(storage_retry)
    assert.truthy(sqlite_full_message:find('out of storage space', 1, true))
    assert.is_true(sqlite_full_retry)
    assert.truthy(lock_message:find('still using your library', 1, true))
    assert.is_true(lock_retry)
  end)

  it('falls back to a generic retryable message', function()
    local message, can_retry = StartupErrors.explain('unexpected failure')

    assert.truthy(message:find('could not start', 1, true))
    assert.is_true(can_retry)
  end)
end)
