---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_oauth_flow_view(backend)
  local stubs = {
    ['ffi/blitbuffer'] = { COLOR_WHITE = 0xFFFFFF },
    ['ui/widget/button'] = {},
    ['ui/widget/container/centercontainer'] = {},
    ['widgets/FocusManagerWithTopZone'] = {
      extend = spec_helper.stub_extend,
    },
    ['ui/font'] = {},
    ['ui/widget/container/framecontainer'] = {},
    ['ui/geometry'] = {},
    ['ui/widget/horizontalgroup'] = {},
    ['ui/widget/horizontalspan'] = {},
    ['ui/widget/infomessage'] = {},
    ['ui/widget/overlapgroup'] = {},
    ['ui/widget/qrwidget'] = {},
    ['device'] = { screen = {} },
    ['ui/widget/container/scrollablecontainer'] = {},
    ['ui/size'] = {},
    ['ui/widget/textwidget'] = {},
    ['ui/widget/textboxwidget'] = {},
    ['ui/widget/titlebar'] = {},
    ['ui/uimanager'] = {},
    ['ui/widget/verticalgroup'] = {},
    ['ui/widget/verticalspan'] = {},
    ['ui/trapper'] = {},
    ['gettext+'] = function(text) return text end,
    Backend = backend,
  }

  return spec_helper.load_module('OAuthFlowView', stubs)
end

describe('OAuthFlowView.saveTokens', function()
  local function run(service, tokens, existing)
    local saved_settings
    local backend = {
      getSettings = function() return { type = 'SUCCESS', body = existing } end,
      setSettings = function(settings) saved_settings = settings end,
    }
    local OAuthFlowView = load_oauth_flow_view(backend)
    local view = setmetatable({ service = service }, { __index = OAuthFlowView })
    local ok = view:saveTokens({ tokens = tokens })
    return ok, saved_settings
  end

  it('always stores access_token and drops unknown optional fields', function()
    local ok, settings = run('anilist', {
      access_token = 'a',
      refresh_token = 'r',
      client_id = 'c',
    }, { other = true })
    assert.is_true(ok)
    assert.are.same({ access_token = 'a' }, settings.anilist)
    assert.is_true(settings.other)
  end)

  it('stores refresh_token and client_id only when present and truthy', function()
    local ok, settings = run('myanimelist', { access_token = 'a', refresh_token = 'r', client_id = 'c' }, {})
    assert.is_true(ok)
    assert.are.same({ access_token = 'a', refresh_token = 'r', client_id = 'c' }, settings.myanimelist)

    ok, settings = run('myanimelist', { access_token = 'b' }, { myanimelist = { refresh_token = 'old' } })
    assert.is_true(ok)
    assert.are.same({ access_token = 'b', refresh_token = 'old' }, settings.myanimelist)
  end)

  it('stores refresh_token for shikimori and bangumi', function()
    local ok, settings = run('shikimori', { access_token = 'a', refresh_token = 'r' }, {})
    assert.is_true(ok)
    assert.are.same({ access_token = 'a', refresh_token = 'r' }, settings.shikimori)

    ok, settings = run('bangumi', { access_token = 'a', refresh_token = 'r' }, {})
    assert.is_true(ok)
    assert.are.same({ access_token = 'a', refresh_token = 'r' }, settings.bangumi)
  end)

  it('stores refresh_token and client_id for mangabaka', function()
    local ok, settings = run('mangabaka', { access_token = 'a', refresh_token = 'r', client_id = 'c' }, {})
    assert.is_true(ok)
    assert.are.same({ access_token = 'a', refresh_token = 'r', client_id = 'c' }, settings.mangabaka)
  end)

  it('returns false for unknown services or missing tokens', function()
    local ok = run('kavita', { access_token = 'a' }, {})
    assert.is_false(ok)

    ok = run('anilist', nil, {})
    assert.is_false(ok)
  end)

  it('returns false when settings cannot be read', function()
    local backend = {
      getSettings = function() return { type = 'ERROR', message = 'boom' } end,
      setSettings = function() error('should not save') end,
    }
    local OAuthFlowView = load_oauth_flow_view(backend)
    local view = setmetatable({ service = 'anilist' }, { __index = OAuthFlowView })
    assert.is_false(view:saveTokens({ tokens = { access_token = 'a' } }))
  end)
end)
