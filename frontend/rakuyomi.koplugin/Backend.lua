local logger = require("logger")
local ffiutil = require("ffi/util")
local rapidjson = require("rapidjson")
local util = require("util")

local Device = require("device")
local Platform = require("Platform")
local ValueCache = require("utils/valueCache")

local device_is_slow = Device:isKobo()

local function manga_path(source_id, manga_id, suffix)
  return "/mangas/" .. util.urlEncode(source_id) .. "/" .. util.urlEncode(manga_id) .. (suffix or "")
end

local MAX_BACKEND_RESTART_FAILURES = 3
local backend_restart_failures = 0

local settings_cache = ValueCache:new()

local function invalidate_settings_cache()
  settings_cache:invalidate()
end

local start_problem = nil

local SERVER_STARTUP_TIMEOUT_SECONDS = tonumber(os.getenv('RAKUYOMI_SERVER_STARTUP_TIMEOUT') or
  (device_is_slow and 10 or 5))

local SERVER_STARTUP_ABSOLUTE_TIMEOUT_SECONDS = tonumber(os.getenv('RAKUYOMI_SERVER_STARTUP_ABSOLUTE_TIMEOUT') or 180)

local Backend = {}

local function replaceRapidJsonNullWithNilRecursively(maybeTable)
  if type(maybeTable) ~= "table" then
    return maybeTable
  end

  local t = maybeTable

  for key, value in pairs(t) do
    if value == rapidjson.null then
      t[key] = nil
    else
      t[key] = replaceRapidJsonNullWithNilRecursively(value)
    end
  end

  return t
end



local backendInitialized, logs

local is_worker_process = false
local backend_recovery_required = false
local backend_stop_incomplete = false

function Backend.mark_as_worker_process()
  is_worker_process = true
end

function Backend.clear_recovery_request()
  backend_recovery_required = false
end

function Backend.recovery_required()
  return backend_recovery_required
end

function Backend.restart()
  Backend.cleanup()
  local called, ok, init_logs = pcall(Backend.initialize)
  if not called then
    ok, init_logs = false, tostring(ok)
  end
  backendInitialized, logs = ok, init_logs

  return ok
end

local function is_request_replayable(request)
  local method = request.method or "GET"
  return method == "GET" or method == "HEAD"
end

local function replay_request(request)
  local retry_request = {}
  for k, v in pairs(request) do
    retry_request[k] = v
  end
  retry_request._backend_retried = true
  return Backend.requestJson(retry_request)
end

function Backend.requestJson(request)
  if Backend.server == nil then
    if is_worker_process then
      backend_recovery_required = true
      return {
        type = 'ERROR',
        status = 0,
        message = "backend isn't running",
      }
    end

    if request.skip_recovery or not Backend.restart() then
      return {
        type = 'ERROR',
        status = 0,
        message = "backend isn't running",
      }
    end
  end

  local url = require("socket.url")

  local query_params = request.query_params or {}
  local parts = {}
  for name, value in pairs(query_params) do
    table.insert(parts, name .. "=" .. url.escape(value))
  end
  local built_query_params = table.concat(parts, "&")

  local path_and_query = request.path
  if built_query_params ~= "" then
    path_and_query = path_and_query .. "?" .. built_query_params
  end

  local headers = {}
  local serialized_body = nil
  if request.body ~= nil then
    serialized_body = rapidjson.encode(request.body)
    headers["Content-Type"] = "application/json"
    headers["Content-Length"] = tostring(serialized_body:len())
  end

  logger.info('Requesting to', path_and_query)

  local method = request.method or "GET"
  local response = Backend.server:request(
    {
      path = path_and_query,
      method = method,
      headers = headers,
      body = serialized_body,
      timeout_seconds = request.timeout,
    }
  )

  if response.type == 'ERROR' then
    local msg = response.message or ""
    local is_local_resource_error = msg:find("Too many open files")
        or msg:find("Too many open files in system")
        or msg:find("Cannot allocate memory")
        or msg:find("Permission denied")
    local is_socket_error = not is_local_resource_error and (
        msg:find("^connect%(%):") ~= nil
        or msg:find("^socket%(%):") ~= nil
        or msg:find("^write:") ~= nil
        or msg == "empty response from server"
        or msg == "malformed HTTP response"
        or msg:find("Connection reset by peer") ~= nil
        or msg == "connection refused"
        or msg == "Connection refused"
    )

    if is_socket_error and not request._backend_retried and not request.skip_recovery then
      if backend_restart_failures >= MAX_BACKEND_RESTART_FAILURES then
        logger.err("backend keeps failing to start, not restarting it again:",
          path_and_query, msg)

        return response
      end

      local replay_allowed = is_request_replayable(request)

      if is_worker_process then
        logger.warn("backend request failed (socket error), requesting restart from parent:",
          path_and_query, msg)
        backend_recovery_required = true
        return response
      end

      logger.warn("backend request failed (socket error), recovering:",
        path_and_query, msg)
      if (Backend.running() or Backend.restart()) and replay_allowed then
        return replay_request(request)
      end

      backend_restart_failures = backend_restart_failures + 1
    end

    local log_error = request.skip_recovery and logger.warn or logger.err
    log_error("backend request failed", path_and_query, msg)
    return response
  end

  local parsed_body, err = rapidjson.decode(response.body)
  if err then
    if not request.skip_recovery and not request._backend_retried then
      local replay_allowed = is_request_replayable(request)
      if not is_worker_process and not Backend.running()
          and Backend.restart() and replay_allowed then
        return replay_request(request)
      end
    end

    logger.err("Request returned a non-JSON body with status code", response.status, "and body",
      response.body)

    return {
      type = 'ERROR',
      status = response.status,
      message = tostring(response.body),
    }
  end

  if not (response.status and response.status >= 200 and response.status <= 299) then
    logger.err("Request failed with status code", response.status, "and body", parsed_body)
    local error_message = parsed_body.message
    if error_message == nil then
      error_message = (parsed_body.error or "Request failed (status: ") .. response.status .. ")"
    end

    return { type = 'ERROR', status = response.status, message = error_message }
  end

  if method ~= "GET" and method ~= "HEAD" then
    invalidate_settings_cache()
  end

  return { type = 'SUCCESS', body = replaceRapidJsonNullWithNilRecursively(parsed_body) }
end

local function get_json(path)
  return Backend.requestJson({ path = path })
end

local function request_json(method, path, body)
  return Backend.requestJson({ path = path, method = method, body = body })
end

local function post_json(path, body) return request_json("POST", path, body) end
local function put_json(path, body) return request_json("PUT", path, body) end
local function patch_json(path, body) return request_json("PATCH", path, body) end
local function delete_json(path) return request_json("DELETE", path) end

local function waitUntilHttpServerIsReady()
  local start_time = os.time()
  local patience_warned = false

  while true do
    local ok, response = pcall(function()
      return Backend.requestJson({
        path = '/health-check',
        timeout = 1,
        skip_recovery = true,
      })
    end)

    if ok and response.type == 'SUCCESS' then
      return true, type(response.body) == 'table' and response.body or nil
    end

    local elapsed = os.time() - start_time
    local deadline = device_is_slow and SERVER_STARTUP_ABSOLUTE_TIMEOUT_SECONDS
        or SERVER_STARTUP_TIMEOUT_SECONDS

    if elapsed >= deadline then
      return false
    end

    if device_is_slow
        and not patience_warned
        and elapsed >= SERVER_STARTUP_TIMEOUT_SECONDS then
      patience_warned = true
      logger.warn("Backend not ready after", SERVER_STARTUP_TIMEOUT_SECONDS,
        "s; continuing to wait (max", SERVER_STARTUP_ABSOLUTE_TIMEOUT_SECONDS, "s)")
    end

    ffiutil.sleep(1)
  end
end

function Backend.initialize()
  start_problem = nil

  if backend_stop_incomplete then
    Backend.cleanup()
    if backend_stop_incomplete then
      return false, "previous backend process is still shutting down"
    end
  end

  if not Backend.running() then
    local spawn_ok, server, problem = pcall(Platform.startServer, Platform)
    if not spawn_ok then
      logger.err("failed to start the rakuyomi backend:", server)
      Backend.server = nil

      return false, "failed to start the rakuyomi backend: " .. tostring(server)
    end

    Backend.server = server

    if server == nil then
      start_problem = problem or "unreachable"
      logger.warn("the rakuyomi server does not answer (" .. start_problem .. "), not opening Rakuyomi")

      return false, "the rakuyomi server does not answer"
    end
  end

  local server = Backend.server
  local ready, health = waitUntilHttpServerIsReady()
  if not ready then
    local logBuffer = server:getLogBuffer()
    if server:stop() ~= false then
      Backend.server = nil
    else
      backend_stop_incomplete = true
    end

    return false, table.concat(logBuffer, "\n")
  end

  if health ~= nil and health.sources == "loading" then
    start_problem = "starting"
    logger.info("the rakuyomi server is still loading its sources, not opening Rakuyomi")

    return false, "the rakuyomi server is still loading its sources"
  end

  backend_restart_failures = 0

  return true, nil
end

function Backend.getBackend()
  if backendInitialized and Backend.running() then return true, nil end
  backendInitialized, logs = Backend.initialize()
  if backendInitialized then
    local messages = Backend.drainStartupLog()
    if #messages > 0 then
      local UIManager = require('ui/uimanager')
      local InfoMessage = require('ui/widget/infomessage')

      UIManager:show(InfoMessage:new {
        text = table.concat(messages, "\n\n"),
      })
    end
  end
end

function Backend.getLogs()
  return logs or ""
end

function Backend.getInitialized()
  return backendInitialized
end

function Backend.getStartProblem()
  return start_problem
end

function Backend.drainStartupLog()
  local response = Backend.requestJson({
    path = '/system/startup-log',
    timeout = 5,
  })
  if response.type == 'SUCCESS' then
    return response.body.messages or {}
  end
  return {}
end

function Backend.running()
  if backend_stop_incomplete then
    return false
  end

  local server = Backend.server
  if server == nil then
    return false
  end

  if server.is_alive == nil then
    return true
  end

  return server:is_alive()
end











PublishingStatus = {
  Unknown      = 'Unknown',
  Ongoing      = 'Ongoing',
  Completed    = 'Completed',
  Cancelled    = 'Cancelled',
  Hiatus       = 'Hiatus',
  NotPublished = 'Not Published',
}

MangaContentRating = {
  Safe       = 'Safe',
  Suggestive = 'Suggestive',
  Nsfw       = 'NSFW',
}

MangaViewer = {
  DefaultViewer = 0,
  Rtl           = 1,
  Ltr           = 2,
  Vertical      = 3,
  Scroll        = 4,
}
local MangaViewerName = {}
for name, id in pairs(MangaViewer) do
  MangaViewerName[id] = name
end
Backend.MangaViewerName = MangaViewerName



function Backend.getMangasInLibrary()
  return get_json("/library")
end


function Backend.getStorageStats()
  return get_json("/storage-stats")
end

function Backend.findOrphanOrReadFiles(modeInvalid)
  return Backend.requestJson({
    path = "/find-orphan-or-read-files",
    query_params = { invalid = modeInvalid and "true" or "false" },
    timeout = 300,
  })
end

function Backend.removeFile(filename)
  return post_json("/delete-file", filename)
end

function Backend.getSystemStats()
  return get_json("/system/stats")
end

function Backend.syncDatabase(accept_migrate_local, accept_replace_remote)
  return post_json("/sync-database", { accept_migrate_local, accept_replace_remote })
end

function Backend.addMangaToLibrary(source_id, manga_id)
  return post_json(manga_path(source_id, manga_id, "/add-to-library"))
end

function Backend.removeMangaFromLibrary(source_id, manga_id)
  return post_json(manga_path(source_id, manga_id, "/remove-from-library"))
end


function Backend.searchMangas(cancel_id, search_text, exclude, page)
  return Backend.requestJson({
    path = "/mangas",
    query_params = {
      q = search_text,
      exclude = exclude and table.concat(exclude, ",") or nil,
      cancel_id = cancel_id,
      page = page,
    }
  })
end

function Backend.listCachedChapters(source_id, manga_id)
  return get_json(manga_path(source_id, manga_id, "/chapters"))
end

function Backend.refreshChapters(cancel_id, source_id, manga_id)
  return post_json(manga_path(source_id, manga_id, "/refresh-chapters"), cancel_id)
end

function Backend.cachedMangaDetails(cancel_id, source_id, manga_id)
  return Backend.requestJson({
    path = manga_path(source_id, manga_id, "/details"),
    query_params = { cancel_id = cancel_id }
  })
end

function Backend.refreshMangaDetails(cancel_id, source_id, manga_id)
  return post_json(manga_path(source_id, manga_id, "/refresh-details"), cancel_id)
end

function Backend.markChaptersAsRead(source_id, manga_id, range, state)
  return post_json(manga_path(source_id, manga_id, "/mark-as-read"), {
    range = range,
    state = state
  })
end

function Backend.syncReadState(source_id, manga_id)
  return post_json(manga_path(source_id, manga_id, "/sync-read-state"))
end


function Backend.revokeChapter(source_id, manga_id, chapter_id, use_ram)
  local query_params = {}

  if use_ram ~= nil then
    query_params.use_ram = use_ram and "true" or "false"
  end

  return Backend.requestJson({
    path = manga_path(source_id, manga_id, "/chapters/" .. util.urlEncode(chapter_id) .. "/revoke"),
    query_params = query_params,
    method = "POST",
  })
end

function Backend.updateLastReadChapter(source_id, manga_id, chapter_id)
  return post_json(manga_path(source_id, manga_id, "/chapters/" .. util.urlEncode(chapter_id) .. "/update-last-read"))
end

function Backend.getChapterMetadata(source_id, manga_id, chapter_id)
  return get_json(manga_path(source_id, manga_id, "/chapters/" .. util.urlEncode(chapter_id) .. "/metadata"))
end

function Backend.markChapterAsRead(source_id, manga_id, chapter_id, value)
  return post_json(manga_path(source_id, manga_id, "/chapters/" .. util.urlEncode(chapter_id) .. "/mark-as-read"), { state = value })
end

function Backend.listInstalledSources()
  return get_json("/installed-sources")
end

function Backend.listAvailableSources()
  return get_json("/available-sources")
end


function Backend.installSource(source_id, source_of_source, languages)
  local body = {
    source_of_source = source_of_source,
  }
  if languages ~= nil then
    body.languages = languages
  end
  return Backend.requestJson({
    path = "/available-sources/" .. util.urlEncode(source_id) .. "/install",
    method = "POST",
    body = body,
  })
end

function Backend.uninstallSource(source_id)
  return delete_json("/installed-sources/" .. util.urlEncode(source_id))
end



function Backend.getSourceSettingDefinitions(source_id)
  return get_json("/installed-sources/" .. util.urlEncode(source_id) .. "/setting-definitions")
end

function Backend.getSourceStoredSettings(source_id)
  return get_json("/installed-sources/" .. util.urlEncode(source_id) .. "/stored-settings")
end

function Backend.setSourceStoredSettings(source_id, stored_settings)
  return post_json("/installed-sources/" .. util.urlEncode(source_id) .. "/stored-settings", stored_settings)
end


function Backend.getSourceUsages()
  return get_json("/installed-sources/usage")
end

function Backend.getPreferredScanlator(source_id, manga_id)
  return get_json(manga_path(source_id, manga_id, "/preferred-scanlator"))
end

function Backend.setPreferredScanlator(source_id, manga_id, preferred_scanlator)
  return post_json(manga_path(source_id, manga_id, "/preferred-scanlator"), {
    preferred_scanlator = preferred_scanlator
  })
end




function Backend.getTrackingBindings(source_id, manga_id)
  return get_json(manga_path(source_id, manga_id, "/tracking"))
end

function Backend.searchTrackingCandidates(source_id, manga_id, service, query)
  return post_json(manga_path(source_id, manga_id, "/tracking/search"), {
    service = service,
    query = query,
  })
end

function Backend.linkTrackingBinding(source_id, manga_id, candidate)
  return post_json(manga_path(source_id, manga_id, "/tracking/link"), candidate)
end

function Backend.syncTrackingBindings(source_id, manga_id, service, direction)
  return post_json(manga_path(source_id, manga_id, "/tracking/sync"), {
    service = service,
    direction = direction,
  })
end

function Backend.unlinkTrackingBinding(source_id, manga_id, service)
  return delete_json(manga_path(source_id, manga_id, "/tracking/" .. service))
end

function Backend.validateTrackingSettings(service)
  return post_json("/settings/tracking/validate", {
    service = service,
  })
end

function Backend.getTrackingUser(service)
  local response = Backend.requestJson({
    path = "/settings/tracking/user/" .. service,
  })
  invalidate_settings_cache()

  return response
end

function Backend.setTrackingDates(source_id, manga_id, service, started_at, completed_at)
  return patch_json(manga_path(source_id, manga_id, "/tracking/" .. service .. "/dates"), {
    started_at = started_at,
    completed_at = completed_at,
  })
end

function Backend.setViewer(source_id, manga_id, viewer)
  return post_json(manga_path(source_id, manga_id, "/viewer"), {
    viewer = viewer
  })
end




function Backend.getSettings()
  local cached = settings_cache:get()
  if cached ~= nil then
    return cached
  end

  local response = Backend.requestJson({
    path = "/settings"
  })
  if response.type == 'SUCCESS' then
    settings_cache:set(response)
  end

  return response
end

function Backend.setSettings(settings)
  return put_json("/settings", settings)
end

function Backend.testProxy(proxy_url)
  return Backend.requestJson({
    path = "/settings/test-proxy",
    method = 'POST',
    body = { proxy_url = proxy_url },
    timeout = 20,
  })
end

function Backend.mountFS(config)
  return post_json("/settings/mount-tmpfs", config)
end

function Backend.createDownloadChapterJob(source_id, manga_id, chapter_id, chapter_num, current_chapter_id)
  return post_json("/jobs/download-chapter", {
    source_id = source_id,
    manga_id = manga_id,
    chapter_id = chapter_id,
    chapter_num = chapter_num,
    current_chapter_id = current_chapter_id,
  })
end

function Backend.createDownloadUnreadChaptersJob(source_id, manga_id, amount, langs)
  return post_json("/jobs/download-unread-chapters", {
    source_id = source_id,
    manga_id = manga_id,
    amount = amount,
    langs = #langs > 0 and langs or nil,
  })
end

function Backend.createDownloadSpecificChaptersJob(source_id, manga_id, chapter_ranges, langs)
  return post_json("/jobs/download-specific-chapters", {
    source_id = source_id,
    manga_id = manga_id,
    chapter_ranges = chapter_ranges,
    langs = #langs > 0 and langs or nil,
  })
end

function Backend.createDownloadScanlatorChaptersJob(source_id, manga_id, scanlator, amount, langs)
  local body = {
    source_id = source_id,
    manga_id = manga_id,
    scanlator = scanlator,
    amount = amount,
    langs = #langs > 0 and langs or nil,
  }

  return post_json("/jobs/download-scanlator-chapters", body)
end

function Backend.refreshLibraryChaptersJob()
  return post_json("/jobs/refresh-library-chapters")
end

function Backend.refreshLibraryDetailsJob()
  return post_json("/jobs/refresh-library-details")
end




function Backend.getJobDetails(id)
  if id == nil then
    return { type = 'ERROR', message = 'job id is nil' }
  end
  return get_json("/jobs/" .. id)
end

function Backend.requestJobCancellation(id)
  return delete_json("/jobs/" .. id)
end


function Backend.checkForUpdates()
  return get_json("/update/check")
end

function Backend.installUpdate(version)
  return Backend.requestJson({
    path = "/update/install",
    method = "POST",
    body = {
      version = version,
    },
    timeout = 120,
  })
end

function Backend.cleanup()
  invalidate_settings_cache()
  if Backend.server ~= nil then
    local stop_ok, stop_result = pcall(Backend.server.stop, Backend.server)
    if not stop_ok then
      logger.warn("stopping the backend raised:", stop_result)
    end

    if not stop_ok or stop_result ~= false then
      Backend.server = nil
      backendInitialized, logs = nil, nil
      backend_stop_incomplete = false
    else
      backend_stop_incomplete = true
    end
  end
end

function Backend.getCountNotification()
  return get_json("/count-notifications")
end




function Backend.getNotifications()
  return get_json("/notifications")
end

function Backend.removeNotification(id)
  return delete_json("/notifications/" .. id)
end

function Backend.clearNotifications()
  return post_json("/clear-notifications")
end

local idx = 0
function Backend.createCancelId()
  idx = idx + 1
  return idx
end

function Backend.cancel(cancel_id)
  return post_json("/cancel-request", cancel_id)
end

function Backend.handleSourceNotification(cancel_id, source_id, key)
  return Backend.requestJson({
    path         = "/" .. util.urlEncode(source_id) .. "/handle-source-notification/" .. key,
    query_params = { cancel_id = cancel_id },
    method       = 'POST'
  })
end


function Backend.getPlaylists()
  return get_json("/playlists")
end

function Backend.createPlaylist(name)
  return post_json("/playlists", { name = name })
end

function Backend.deletePlaylist(id)
  return delete_json("/playlists/" .. id)
end

function Backend.renamePlaylist(id, name)
  return put_json("/playlists/" .. id, { name = name })
end

function Backend.getMangasInPlaylist(id)
  return get_json("/playlists/" .. id .. "/mangas")
end

function Backend.addMangaToPlaylist(playlist_id, source_id, manga_id)
  return post_json("/playlists/" .. playlist_id .. "/mangas", {
    source_id = source_id,
    manga_id = manga_id,
  })
end

function Backend.removeMangaFromPlaylist(playlist_id, source_id, manga_id)
  return delete_json("/playlists/" .. playlist_id .. "/mangas/" .. util.urlEncode(source_id) .. "/" .. util.urlEncode(manga_id))
end


function Backend.getReadingStatuses()
  return get_json("/reading-statuses")
end

function Backend.setMangaStatus(source_id, manga_id, status_id)
  return put_json(manga_path(source_id, manga_id, "/status"), { status_id = status_id })
end

function Backend.getMangasByStatus(status_ids)
  local query_parts = {}
  for _, id in ipairs(status_ids) do
    table.insert(query_parts, "status=" .. id)
  end
  local query_string = table.concat(query_parts, "&")
  return Backend.requestJson({
    path = "/mangas/by-status?" .. query_string,
  })
end


function Backend.getCookieSyncStatus()
  return get_json("/cookie-sync/status")
end


function Backend.generatePairingCode(server_url)
  return Backend.requestJson({
    path = "/cookie-sync/generate-code",
    method = "POST",
    body = { server_url = server_url },
    timeout = 15,
  })
end


function Backend.pollPairingStatus(server_url, pairing_code)
  return Backend.requestJson({
    path = "/cookie-sync/poll-pairing",
    method = "POST",
    body = {
      server_url = server_url,
      pairing_code = pairing_code,
    },
    timeout = 15,
  })
end


function Backend.syncCookies()
  return Backend.requestJson({
    path = "/cookie-sync/sync",
    method = "POST",
    timeout = 30,
  })
end

function Backend.unpairDevice()
  return Backend.requestJson({
    path = "/cookie-sync/unpair",
    method = "POST",
  })
end


function Backend.listCookies()
  return get_json("/cookie-sync/cookies")
end



function Backend.startOAuthSession(service)
  return Backend.requestJson({
    path = "/settings/oauth/start",
    method = "POST",
    body = { service = service },
    timeout = 15,
  })
end



function Backend.pollOAuthStatus(session_id)
  local response = Backend.requestJson({
    path = "/settings/oauth/status/" .. session_id,
    timeout = 10,
  })
  invalidate_settings_cache()

  return response
end

if _VERSION == "Lua 5.1" then
  logger.info("setting up __gc proxy")
  local proxy = newproxy(true)
  local proxyMeta = getmetatable(proxy)

  proxyMeta.__gc = function()
    Backend.cleanup()
  end

  rawset(Backend, '__proxy', proxy)
else
  setmetatable(Backend, {
    __gc = function()
      Backend.cleanup()
    end
  })
end

return Backend
