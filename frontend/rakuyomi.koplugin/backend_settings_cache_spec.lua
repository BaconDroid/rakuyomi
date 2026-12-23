---@diagnostic disable: undefined-global, undefined-field
local function install_stubs()
  package.preload['logger'] = function()
    return { info = function() end, warn = function() end, err = function() end }
  end
  package.preload['ffi/util'] = function()
    return { sleep = function() end }
  end
  package.preload['rapidjson'] = function()
    return {
      null = {},
      encode = function(value) return tostring(value) end,
      decode = function(body) return body, nil end,
    }
  end
  package.preload['util'] = function()
    return { urlEncode = function(value) return tostring(value) end }
  end
  package.preload['device'] = function()
    return { isKobo = function() return false end }
  end
  package.preload['Platform'] = function()
    return {}
  end
  package.preload['socket.url'] = function()
    return { escape = function(value) return tostring(value) end }
  end
end

describe('Backend settings cache', function()
  it('caches getSettings and invalidates on settings mutations', function()
    install_stubs()
    package.loaded['Backend'] = nil
    local Backend = require('Backend')

    local requests = {}
    Backend.server = {
      request = function(_, request)
        table.insert(requests, request)
        if request.method == 'PUT' then
          return { status = 200, body = { ok = true } }
        end
        return { status = 200, body = { library_view_mode = 'cover' } }
      end,
    }

    local first = Backend.getSettings()
    assert.are.equal('SUCCESS', first.type)
    assert.are.equal(1, #requests)

    local second = Backend.getSettings()
    assert.are.equal('SUCCESS', second.type)
    assert.are.equal(1, #requests)

    Backend.setSettings({ library_view_mode = 'base' })
    assert.are.equal(2, #requests)

    Backend.getSettings()
    assert.are.equal(3, #requests)

    Backend.markChapterAsRead('source', 'manga', 'chapter', true)
    assert.are.equal(4, #requests)

    Backend.getSettings()
    assert.are.equal(5, #requests)
  end)

  it('invalidates settings cache on successful non-GET requests only', function()
    install_stubs()
    package.loaded['Backend'] = nil
    local Backend = require('Backend')

    local requests = {}
    local fail_mutations = false
    Backend.server = {
      request = function(_, request)
        table.insert(requests, request)
        if request.method ~= 'GET' and fail_mutations then
          return { status = 500, body = { message = 'boom' } }
        end
        return { status = 200, body = { ok = true } }
      end,
    }

    Backend.getSettings()
    assert.are.equal(1, #requests)

    Backend.getMangasInLibrary()
    assert.are.equal(2, #requests)

    Backend.getSettings()
    assert.are.equal(2, #requests)

    fail_mutations = true
    local failed = Backend.addMangaToLibrary('source', 'manga')
    assert.are.equal('ERROR', failed.type)
    assert.are.equal(3, #requests)

    Backend.getSettings()
    assert.are.equal(3, #requests)

    fail_mutations = false
    local added = Backend.addMangaToLibrary('source', 'manga')
    assert.are.equal('SUCCESS', added.type)
    assert.are.equal(4, #requests)

    Backend.getSettings()
    assert.are.equal(5, #requests)

    Backend.getTrackingUser('mal')
    assert.are.equal(6, #requests)
    Backend.getSettings()
    assert.are.equal(7, #requests)
  end)

  it('sends expected method, path and body for every simple helper-backed wrapper', function()
    install_stubs()
    package.loaded['Backend'] = nil
    local Backend = require('Backend')

    local requests = {}
    Backend.requestJson = function(request)
      table.insert(requests, request)
      return { type = 'SUCCESS', body = {} }
    end

    local cases = {
      { 'getMangasInLibrary', {}, 'GET', '/library' },
      { 'getStorageStats', {}, 'GET', '/storage-stats' },
      { 'getSystemStats', {}, 'GET', '/system/stats' },
      { 'listCachedChapters', { 'src', 'manga' }, 'GET', '/mangas/src/manga/chapters' },
      { 'getChapterMetadata', { 'src', 'manga', 'ch' }, 'GET', '/mangas/src/manga/chapters/ch/metadata' },
      { 'listInstalledSources', {}, 'GET', '/installed-sources' },
      { 'listAvailableSources', {}, 'GET', '/available-sources' },
      { 'getSourceSettingDefinitions', { 'src' }, 'GET', '/installed-sources/src/setting-definitions' },
      { 'getSourceStoredSettings', { 'src' }, 'GET', '/installed-sources/src/stored-settings' },
      { 'getSourceUsages', {}, 'GET', '/installed-sources/usage' },
      { 'getPreferredScanlator', { 'src', 'manga' }, 'GET', '/mangas/src/manga/preferred-scanlator' },
      { 'getTrackingBindings', { 'src', 'manga' }, 'GET', '/mangas/src/manga/tracking' },
      { 'checkForUpdates', {}, 'GET', '/update/check' },
      { 'getCountNotification', {}, 'GET', '/count-notifications' },
      { 'getNotifications', {}, 'GET', '/notifications' },
      { 'getPlaylists', {}, 'GET', '/playlists' },
      { 'getMangasInPlaylist', { 7 }, 'GET', '/playlists/7/mangas' },
      { 'getReadingStatuses', {}, 'GET', '/reading-statuses' },
      { 'getCookieSyncStatus', {}, 'GET', '/cookie-sync/status' },
      { 'listCookies', {}, 'GET', '/cookie-sync/cookies' },

      { 'removeFile', { 'file.txt' }, 'POST', '/delete-file', 'file.txt' },
      { 'syncDatabase', { true, false }, 'POST', '/sync-database', { true, false } },
      { 'addMangaToLibrary', { 'src', 'manga' }, 'POST', '/mangas/src/manga/add-to-library' },
      { 'removeMangaFromLibrary', { 'src', 'manga' }, 'POST', '/mangas/src/manga/remove-from-library' },
      { 'refreshChapters', { 11, 'src', 'manga' }, 'POST', '/mangas/src/manga/refresh-chapters', 11 },
      { 'refreshMangaDetails', { 12, 'src', 'manga' }, 'POST', '/mangas/src/manga/refresh-details', 12 },
      { 'markChaptersAsRead', { 'src', 'manga', { 1, 2 }, true }, 'POST', '/mangas/src/manga/mark-as-read', { range = { 1, 2 }, state = true } },
      { 'syncReadState', { 'src', 'manga' }, 'POST', '/mangas/src/manga/sync-read-state' },
      { 'updateLastReadChapter', { 'src', 'manga', 'ch' }, 'POST', '/mangas/src/manga/chapters/ch/update-last-read' },
      { 'markChapterAsRead', { 'src', 'manga', 'ch', true }, 'POST', '/mangas/src/manga/chapters/ch/mark-as-read', { state = true } },
      { 'setSourceStoredSettings', { 'src', { theme = 'dark' } }, 'POST', '/installed-sources/src/stored-settings', { theme = 'dark' } },
      { 'setPreferredScanlator', { 'src', 'manga', 'Group' }, 'POST', '/mangas/src/manga/preferred-scanlator', { preferred_scanlator = 'Group' } },
      { 'searchTrackingCandidates', { 'src', 'manga', 'mal', 'q' }, 'POST', '/mangas/src/manga/tracking/search', { service = 'mal', query = 'q' } },
      { 'linkTrackingBinding', { 'src', 'manga', { remote_media_id = 5 } }, 'POST', '/mangas/src/manga/tracking/link', { remote_media_id = 5 } },
      { 'syncTrackingBindings', { 'src', 'manga', 'mal', 'pull' }, 'POST', '/mangas/src/manga/tracking/sync', { service = 'mal', direction = 'pull' } },
      { 'validateTrackingSettings', { 'mal' }, 'POST', '/settings/tracking/validate', { service = 'mal' } },
      { 'setViewer', { 'src', 'manga', 2 }, 'POST', '/mangas/src/manga/viewer', { viewer = 2 } },
      { 'mountFS', { { enabled = true, ram_storage_size_mb = 64 } }, 'POST', '/settings/mount-tmpfs', { enabled = true, ram_storage_size_mb = 64 } },
      { 'createDownloadChapterJob', { 'src', 'manga', 'ch', 5, 'cur' }, 'POST', '/jobs/download-chapter', { source_id = 'src', manga_id = 'manga', chapter_id = 'ch', chapter_num = 5, current_chapter_id = 'cur' } },
      { 'createDownloadUnreadChaptersJob', { 'src', 'manga', 3, {} }, 'POST', '/jobs/download-unread-chapters', { source_id = 'src', manga_id = 'manga', amount = 3 } },
      { 'createDownloadUnreadChaptersJob', { 'src', 'manga', 3, { 'en' } }, 'POST', '/jobs/download-unread-chapters', { source_id = 'src', manga_id = 'manga', amount = 3, langs = { 'en' } } },
      { 'createDownloadSpecificChaptersJob', { 'src', 'manga', '1-4', {} }, 'POST', '/jobs/download-specific-chapters', { source_id = 'src', manga_id = 'manga', chapter_ranges = '1-4' } },
      { 'createDownloadSpecificChaptersJob', { 'src', 'manga', '1-4', { 'en' } }, 'POST', '/jobs/download-specific-chapters', { source_id = 'src', manga_id = 'manga', chapter_ranges = '1-4', langs = { 'en' } } },
      { 'createDownloadScanlatorChaptersJob', { 'src', 'manga', 'Scan', 3, {} }, 'POST', '/jobs/download-scanlator-chapters', { source_id = 'src', manga_id = 'manga', scanlator = 'Scan', amount = 3 } },
      { 'createDownloadScanlatorChaptersJob', { 'src', 'manga', 'Scan', 3, { 'en' } }, 'POST', '/jobs/download-scanlator-chapters', { source_id = 'src', manga_id = 'manga', scanlator = 'Scan', amount = 3, langs = { 'en' } } },
      { 'refreshLibraryChaptersJob', {}, 'POST', '/jobs/refresh-library-chapters' },
      { 'refreshLibraryDetailsJob', {}, 'POST', '/jobs/refresh-library-details' },
      { 'clearNotifications', {}, 'POST', '/clear-notifications' },
      { 'cancel', { 9 }, 'POST', '/cancel-request', 9 },
      { 'createPlaylist', { 'Fav' }, 'POST', '/playlists', { name = 'Fav' } },
      { 'addMangaToPlaylist', { 3, 'src', 'manga' }, 'POST', '/playlists/3/mangas', { source_id = 'src', manga_id = 'manga' } },

      { 'uninstallSource', { 'src' }, 'DELETE', '/installed-sources/src' },
      { 'unlinkTrackingBinding', { 'src', 'manga', 'mal' }, 'DELETE', '/mangas/src/manga/tracking/mal' },
      { 'requestJobCancellation', { 9 }, 'DELETE', '/jobs/9' },
      { 'removeNotification', { 9 }, 'DELETE', '/notifications/9' },
      { 'deletePlaylist', { 3 }, 'DELETE', '/playlists/3' },
      { 'removeMangaFromPlaylist', { 3, 'src', 'manga' }, 'DELETE', '/playlists/3/mangas/src/manga' },

      { 'setSettings', { { library_view_mode = 'base' } }, 'PUT', '/settings', { library_view_mode = 'base' } },
      { 'renamePlaylist', { 3, 'Renamed' }, 'PUT', '/playlists/3', { name = 'Renamed' } },
      { 'setMangaStatus', { 'src', 'manga', 4 }, 'PUT', '/mangas/src/manga/status', { status_id = 4 } },

      { 'setTrackingDates', { 'src', 'manga', 'mal', 10, 20 }, 'PATCH', '/mangas/src/manga/tracking/mal/dates', { started_at = 10, completed_at = 20 } },
    }

    for _, case in ipairs(cases) do
      local name, args, method, path, body = unpack(case)
      local before = #requests
      local returned = Backend[name](unpack(args))
      assert.are.equal(before + 1, #requests, name)
      assert.are.equal('SUCCESS', returned.type, name)
      local request = requests[#requests]
      assert.are.equal(path, request.path, name)
      assert.are.equal(method, request.method or 'GET', name)
      if body == nil then
        assert.is_nil(request.body, name)
      else
        assert.are.same(body, request.body, name)
      end
    end
  end)

  it('omits the HTTP body and content headers when a wrapper passes no body', function()
    install_stubs()
    package.loaded['Backend'] = nil
    local Backend = require('Backend')

    local requests = {}
    Backend.server = {
      request = function(_, request)
        table.insert(requests, request)
        return { status = 200, body = { ok = true } }
      end,
    }

    local response = Backend.addMangaToLibrary('source', 'manga')
    assert.are.equal('SUCCESS', response.type)
    assert.are.equal(1, #requests)
    assert.are.equal('POST', requests[1].method)
    assert.are.equal('/mangas/source/manga/add-to-library', requests[1].path)
    assert.is_nil(requests[1].body)
    assert.is_nil(requests[1].headers['Content-Type'])
  end)
end)
