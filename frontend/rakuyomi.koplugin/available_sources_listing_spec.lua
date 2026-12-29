---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_available_sources_listing(shown, buttons)
  local stubs = {
    ['ui/uimanager'] = {
      show = function(_, dialog)
        shown.dialog = dialog
        shown.show_count = (shown.show_count or 0) + 1
      end,
      setDirty = function() shown.dirty = true end,
    },
    device = { screen = { scaleBySize = function(_, value) return value end } },
    ['ui/trapper'] = { wrap = function(f) f() end },
    Icons = { LANG = 'LANG', REPO = 'REPO', FA_ARROW_UP = 'UP' },
    ['ui/widget/button'] = {
      new = function(_, options)
        table.insert(buttons, options)
        return options
      end,
    },
    ['ui/widget/horizontalgroup'] = { new = function(_, items) return items end },
    ['ui/widget/infomessage'] = { new = function(_, options) return options end },
    ['ui/widget/confirmbox'] = { new = function(_, options) return options end },
    ['ffi/util'] = { template = function(fmt) return fmt end },
    Backend = {},
    ErrorDialog = {},
    LoadingDialog = {},
    ['widgets/Listing'] = {
      extend = spec_helper.stub_extend,
    },
    ['ui/network/manager'] = {},
    ['gettext+'] = function(text) return text end,
    testing = {},
    CheckboxDialog = {
      new = function(_, options)
        shown.dialog = options
        return options
      end,
    },
    ['widgets/TitleBarButtonHeight'] = function() return 10 end,
    ['utils/formatSourceInformation'] = function() return '', '' end,
    ['utils/languageNames'] = {
      normalize = function(value) return value end,
      nameFor = function(value) return value end,
    },
    util = {},
    ['ui/font'] = { getFace = function() return {} end },
  }

  local previous_defaults = rawget(_G, 'G_defaults')
  _G.G_defaults = { readSetting = function() return 0 end }

  local ok, loaded = pcall(spec_helper.load_module, 'AvailableSourcesListing', stubs)
  _G.G_defaults = previous_defaults
  assert(ok, loaded)
  return loaded
end

describe('AvailableSourcesListing filters', function()
  it('persists language and repository selections under their filter keys', function()
    local shown = {}
    local AvailableSourcesListing = load_available_sources_listing(shown, {})
    local saved_settings = {}
    local previous_reader = rawget(_G, 'G_reader_settings')
    _G.G_reader_settings = {
      saveSetting = function(_, key, value) saved_settings[key] = value end,
    }
    local calls = {}
    local view = setmetatable({
      langs = { { id = 'en', name = 'English' } },
      langs_selected = { 'en' },
      repos = { { id = 'owner/repo', name = 'owner/repo' } },
      repos_selected = {},
      show_parent = {},
      dimen = {},
      updateItems = function() calls[#calls + 1] = 'update' end,
      patchTitleBar = function() calls[#calls + 1] = 'patch' end,
    }, { __index = AvailableSourcesListing })

    local ok, err = pcall(function()
      view:showSelectLanguage()
      assert.are.equal('Languages', shown.dialog.title)
      assert.are.same({ 'en' }, shown.dialog.current)
      assert.are.same(view.langs, shown.dialog.options)
      shown.dialog.update_callback({ 'fr' })
      assert.are.same({ 'fr' }, view.langs_selected)
      assert.are.same({ 'fr' }, saved_settings.rakuyomi_langs_selected)

      view:showSelectRepos()
      assert.are.equal('Repositories', shown.dialog.title)
      assert.are.same({}, shown.dialog.current)
      assert.are.same(view.repos, shown.dialog.options)
      shown.dialog.update_callback({ 'owner/repo' })
      assert.are.same({ 'owner/repo' }, view.repos_selected)
      assert.are.same({ 'owner/repo' }, saved_settings.rakuyomi_repos_selected)

      assert.are.same({ 'update', 'patch', 'update', 'patch' }, calls)
      assert.is_true(shown.dirty)
    end)
    _G.G_reader_settings = previous_reader
    if not ok then error(err) end
  end)

  it('adds filter buttons in language then repository order with count suffixes', function()
    local shown = {}
    local buttons = {}
    local AvailableSourcesListing = load_available_sources_listing(shown, buttons)
    local invoked = {}
    local view = setmetatable({
      langs = { 'a' },
      repos = { 'b' },
      langs_selected = { 'a' },
      repos_selected = { 'b', 'c' },
      installed_sources = {},
      available_sources = {},
      title_bar = { left_icon_size_ratio = 1 },
      showSelectLanguage = function() invoked[#invoked + 1] = 'language' end,
      showSelectRepos = function() invoked[#invoked + 1] = 'repository' end,
    }, { __index = AvailableSourcesListing })

    view:patchTitleBar()

    assert.are.equal(2, #buttons)
    assert.are.equal('LANG 1', buttons[1].text)
    assert.are.equal('REPO 2', buttons[2].text)
    assert.are.equal('top', view.filter_group.align)
    buttons[1].callback()
    buttons[2].callback()
    assert.are.same({ 'language', 'repository' }, invoked)

    local previous_group = view.filter_group
    view.title_bar[3] = previous_group
    view.langs_selected = {}
    view:patchTitleBar()
    assert.are.equal(view.filter_group, view.title_bar[3])
    assert.are.equal('LANG', buttons[3].text)
  end)

  it('shows an update-all button when installed sources are outdated', function()
    local shown = {}
    local buttons = {}
    local AvailableSourcesListing = load_available_sources_listing(shown, buttons)
    local invoked = false
    local view = setmetatable({
      langs = {},
      repos = {},
      langs_selected = {},
      repos_selected = {},
      installed_sources = {
        { id = 'src', source_of_source = 'repo', version = '1.0.0' },
      },
      available_sources = {
        { id = 'src', source_of_source = 'repo', version = '1.0.1' },
      },
      title_bar = { left_icon_size_ratio = 1 },
      updateAllSources = function() invoked = true end,
    }, { __index = AvailableSourcesListing })

    view:patchTitleBar()

    assert.are.equal(1, #buttons)
    assert.are.equal('UP 1', buttons[1].text)
    buttons[1].callback()
    assert.is_true(invoked)
  end)
end)
