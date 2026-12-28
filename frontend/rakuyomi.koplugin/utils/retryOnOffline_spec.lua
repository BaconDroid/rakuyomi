---@diagnostic disable: undefined-global, undefined-field
local spec_helper = require('spec_helper')

local function load_offline_handler(network, errors)
  local stubs = {
    ['ui/network/manager'] = network,
    ErrorDialog = { show = function(_, message) errors[#errors + 1] = message end },
  }
  return spec_helper.load_module('utils/retryOnOffline', stubs)
end

describe('retryOnOffline', function()
  it('shows the error without retrying when online', function()
    local errors, retries = {}, 0
    local handle_error = load_offline_handler({
      isConnected = function() return true end,
      beforeWifiAction = function() error('must not ask for wifi') end,
    }, errors)

    handle_error({ message = 'offline' }, false, function() retries = retries + 1 end)

    assert.are.same({ 'offline' }, errors)
    assert.are.equal(0, retries)
  end)

  it('retries once through beforeWifiAction while offline', function()
    local errors = {}
    local retry_fn = function() end
    local before_calls = 0
    local handle_error = load_offline_handler({
      isConnected = function() return false end,
      beforeWifiAction = function(_, callback)
        before_calls = before_calls + 1
        assert.are.equal(retry_fn, callback)
        return true
      end,
    }, errors)

    handle_error({ message = 'offline' }, false, retry_fn)

    assert.are.equal(1, before_calls)
    assert.are.same({}, errors)
  end)

  it('shows the error when beforeWifiAction declines to reconnect', function()
    local errors = {}
    local handle_error = load_offline_handler({
      isConnected = function() return false end,
      beforeWifiAction = function() return false end,
    }, errors)

    handle_error({ message = 'offline' }, false, function() end)

    assert.are.same({ 'offline' }, errors)
  end)

  it('queues the retry when a connection attempt is pending', function()
    local errors = {}
    local scheduled
    local retry_fn = function() end
    local handle_error = load_offline_handler({
      isConnected = function() return false end,
      pending_connection = true,
      beforeWifiAction = function() return nil end,
      scheduleConnectivityCheck = function(_, callback) scheduled = callback end,
    }, errors)

    handle_error({ message = 'offline' }, false, retry_fn)

    assert.are.equal(retry_fn, scheduled)
    assert.are.same({}, errors)
  end)

  it('does not reconnect again after the retry failed offline', function()
    local errors = {}
    local handle_error = load_offline_handler({
      isConnected = function() return false end,
      beforeWifiAction = function() error('must not ask for wifi again') end,
    }, errors)

    handle_error({ message = 'still offline' }, true, function() end)

    assert.are.same({ 'still offline' }, errors)
  end)
end)
