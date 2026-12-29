---@diagnostic disable: undefined-global, undefined-field
local spec_helper = require('spec_helper')

local function load_chapter_languages(selected_by_key, state)
  local stubs = {
    ['ffi/sha2'] = { md5 = function(text) return 'md5(' .. text .. ')' end },
    datastorage = { getSettingsDir = function() return '/settings' end },
    luasettings = {
      open = function(_, path)
        state.opened = (state.opened or 0) + 1
        state.path = path
        return {
          readSetting = function(_, key, default)
            state.key = key
            return selected_by_key[key] or default
          end,
        }
      end,
    },
  }
  return spec_helper.load_module('utils/chapterLanguages', stubs)
end

describe('chapterLanguages', function()
  it('sorts languages, builds options and selects all by default', function()
    local state = {}
    local chapter_languages = load_chapter_languages({}, state)
    local chapters = {
      { id = 1, lang = 'ja' },
      { id = 2, lang = 'en' },
      { id = 3, lang = 'en' },
      { id = 4 },
    }

    local langs, selected, filtered = chapter_languages.load(chapters, 'src', 'manga')

    assert.are.equal('md5(src/manga)_lang', state.key)
    assert.are.equal('/settings/rakuyomi_lang.lua', state.path)
    assert.are.equal(1, state.opened)
    assert.are.same({
      { id = 'en', name = 'English' },
      { id = 'ja', name = 'Japanese' },
      { id = 'unknown', name = 'unknown' },
    }, langs)
    assert.are.same({ 'en', 'ja', 'unknown' }, selected)
    assert.are.same(chapters, filtered)
  end)

  it('filters chapters using the saved selection', function()
    local state = {}
    local chapter_languages = load_chapter_languages({
      ['md5(src/manga)_lang'] = { 'ja' },
    }, state)
    local chapters = {
      { id = 1, lang = 'ja' },
      { id = 2, lang = 'en' },
    }

    local langs, selected, filtered = chapter_languages.load(chapters, 'src', 'manga')

    assert.are.equal(2, #langs)
    assert.are.same({ 'ja' }, selected)
    assert.are.same({ chapters[1] }, filtered)
  end)

  it('treats an empty saved selection as all languages', function()
    local state = {}
    local chapter_languages = load_chapter_languages({
      ['md5(src/manga)_lang'] = {},
    }, state)
    local chapters = {
      { id = 1, lang = 'ja' },
      { id = 2, lang = 'en' },
    }

    local _, selected, filtered = chapter_languages.load(chapters, 'src', 'manga')

    assert.are.same({ 'en', 'ja' }, selected)
    assert.are.same(chapters, filtered)
  end)

  it('disables filtering without reading settings for a single language', function()
    local state = {}
    local chapter_languages = load_chapter_languages({}, state)
    local chapters = {
      { id = 1, lang = 'en' },
      { id = 2, lang = 'en' },
    }

    local langs, selected, filtered = chapter_languages.load(chapters, 'src', 'manga')

    assert.are.same({}, langs)
    assert.are.same({}, selected)
    assert.are.equal(chapters, filtered)
    assert.is_nil(state.opened)
    assert.is_nil(state.key)
  end)
end)
