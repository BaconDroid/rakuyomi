---@diagnostic disable: undefined-global, undefined-field
local TrackingServices = require('TrackingServices')

describe('TrackingServices.hasToken', function()
  it('returns false without settings or a service entry', function()
    assert.is_false(TrackingServices.hasToken(nil, 'anilist'))
    assert.is_false(TrackingServices.hasToken({}, 'anilist'))
  end)

  it('requires a non-empty access token or API key', function()
    assert.is_false(TrackingServices.hasToken({ anilist = { access_token = '' } }, 'anilist'))
    assert.is_false(TrackingServices.hasToken({ kavita = { api_key = '' } }, 'kavita'))
    assert.is_true(TrackingServices.hasToken({ anilist = { access_token = 'token' } }, 'anilist'))
    assert.is_true(TrackingServices.hasToken({ kavita = { api_key = 'key' } }, 'kavita'))
  end)
end)
