---@diagnostic disable: undefined-global
local spec_helper = require("spec_helper")

local function load_manga_search_results(backend, state)
  local stubs = {}
  for name in ([[
    ui/widget/buttondialog handlers/addToPlaylist handlers/setReadingStatus
    ui/network/manager widgets/Listing patch/MenuItemCover patch/MenuItemGrid
    ChapterListing Icons MangaInfoWidget ui/trapper
    utils/calcLastReadText utils/formatLanguages
  ]]):gmatch('%S+') do
    stubs[name] = {}
  end
  stubs['ui/uimanager'] = {
    show = function(_, widget) table.insert(state.shown, widget) end,
    close = function(_, widget) state.closed = widget end,
  }
  stubs['device'] = { screen = {} }
  stubs['ui/widget/infomessage'] = {
    new = function(_, options)
      table.insert(state.messages, options)
      return options
    end,
  }
  stubs['gettext+'] = function(text) return text end
  stubs['Backend'] = backend
  stubs['ErrorDialog'] = {
    showIfError = function(_, response) return response.type == 'ERROR' end,
  }
  stubs['widgets/Menu'] = {
    extend = spec_helper.stub_extend,
  }
  stubs['patch/MenuCustom'] = {
    extend = spec_helper.stub_extend,
  }
  stubs['ui/trapper'] = {
    wrap = function(_, fn) fn() end,
  }
  stubs['LoadingDialog'] = {
    showAndRun = function(_, message, runnable, _on_cancel)
      state.loading_message = message
      if state.cancelled then return nil, true end
      return runnable(), false
    end,
  }
  stubs['testing'] = {
    emitEvent = function(_, event) table.insert(state.events, event) end,
  }
  stubs['utils/formatErrors'] = function() return '' end
  stubs['utils/calcLastReadText'] = function() return '' end
  stubs['utils/formatLanguages'] = function() return nil end

  return spec_helper.load_module('MangaSearchResults', stubs)
end

describe('MangaSearchResults search and reopen helpers', function()
  local function new_state()
    return { shown = {}, messages = {}, events = {}, created = {} }
  end

  local function attach_new(MangaSearchResults, state)
    MangaSearchResults.new = function(_, fields)
      table.insert(state.created, fields)
      return fields
    end
  end

  it('shares pending next-page state across reopens and clears it for both views', function()
    local state = new_state()
    local MangaSearchResults = load_manga_search_results({}, state)
    attach_new(MangaSearchResults, state)
    local callback = function() end
    local loading_state = { loading = true }
    local view = {
      results = { 'result' },
      search_text = 'query',
      exclude = { 'excluded' },
      result_page = 2,
      has_next_page = true,
      _loading_state = loading_state,
      on_return_callback = callback,
      page = 3,
    }

    MangaSearchResults._reopen(view)

    assert.are.equal(1, #state.created)
    local fields = state.created[1]
    assert.are.same(view.results, fields.results)
    assert.are.equal('query', fields.search_text)
    assert.are.same(view.exclude, fields.exclude)
    assert.are.equal(2, fields.result_page)
    assert.is_true(fields.has_next_page)
    assert.are.equal(loading_state, fields._loading_state)
    assert.are.equal(callback, fields.on_return_callback)
    assert.are.equal(3, fields.page)
    assert.is_true(fields.covers_fullscreen)
    assert.are.equal(fields, state.shown[1])

    local fetches = 0
    fields.fetchNextPage = function() fetches = fetches + 1 end
    MangaSearchResults.loadNextPage(fields)
    assert.are.equal(0, fetches)

    loading_state.loading = false
    MangaSearchResults.loadNextPage(fields)
    assert.are.equal(1, fetches)
    assert.is_false(loading_state.loading)
  end)

  it('runs the search request and returns false on cancel or error', function()
    local state = new_state()
    local calls = {}
    local backend = {
      createCancelId = function() return 7 end,
      searchMangas = function(cancel_id, search_text, exclude, page)
        table.insert(calls, { cancel_id, search_text, exclude, page })
        return { type = 'SUCCESS', body = { { 'manga' }, {}, true } }
      end,
    }
    local MangaSearchResults = load_manga_search_results(backend, state)
    attach_new(MangaSearchResults, state)
    local callback = function() end

    assert.is_true(MangaSearchResults.searchAndShow({
      page = 4,
    }, 'query', { 'excluded' }, callback))

    assert.are.same({ { 7, 'query', { 'excluded' }, nil } }, calls)
    assert.are.equal('Searching for "query"', state.loading_message)
    assert.are.same({ 'manga_search_results_shown' }, state.events)
    local fields = state.created[1]
    assert.are.same({ 'manga' }, fields.results)
    assert.are.equal('query', fields.search_text)
    assert.are.same({ 'excluded' }, fields.exclude)
    assert.are.equal(1, fields.result_page)
    assert.is_true(fields.has_next_page)
    assert.are.equal(callback, fields.on_return_callback)
    assert.are.equal(4, fields.page)

    state.created = {}
    state.cancelled = true
    assert.is_false(MangaSearchResults.searchAndShow({ page = 4 }, 'query', {}, callback))
    assert.are.equal(0, #state.created)

    state.cancelled = false
    backend.searchMangas = function()
      return { type = 'ERROR', message = 'boom' }
    end
    assert.is_false(MangaSearchResults.searchAndShow({ page = 4 }, 'query', {}, callback))
    assert.are.equal(0, #state.created)
  end)
end)
