-- Starting a Mythic+ key closes the settings window, which outlives a
-- messenger hide, without putting the rest of the lockdown at risk.
local MythicSuspendController = require("WhisperMessenger.Core.Bootstrap.MythicSuspendController")
local ChatReplyState = require("WhisperMessenger.Util.ChatReplyState")
local RestrictionState = require("tests.helpers.restriction_state")

local function noop() end

-- Runs fn with reply-state cleanup stubbed out, restoring globals after.
local function runWithoutReplyState(fn)
  local savedCapture = ChatReplyState.CaptureStaleWhisperReplyTarget
  local savedClear = ChatReplyState.ClearStaleWhisperReplyState
  local savedSuspended = RestrictionState.Suspended()
  ChatReplyState.CaptureStaleWhisperReplyTarget = noop
  ChatReplyState.ClearStaleWhisperReplyState = noop
  local ok, err = pcall(fn)
  ChatReplyState.CaptureStaleWhisperReplyTarget = savedCapture
  ChatReplyState.ClearStaleWhisperReplyState = savedClear
  RestrictionState.SetSuspended(savedSuspended)
  assert(ok, err)
end

local function attachWithWindow(window, extra)
  local runtime = {}
  local deps = {
    getWindow = function()
      return window
    end,
  }
  for key, value in pairs(extra or {}) do
    deps[key] = value
  end
  MythicSuspendController.Attach(runtime, deps)

  return runtime
end

return function()
  -- test_suspend_closes_settings_quietly
  do
    local optionsCalls = {}
    local window = {
      setOptionsVisible = function(visible, quiet)
        optionsCalls[#optionsCalls + 1] = { visible = visible, quiet = quiet }
      end,
    }
    runWithoutReplyState(function()
      attachWithWindow(window).suspend()
    end)

    assert(#optionsCalls == 1, "suspend should close the settings window once")
    assert(optionsCalls[1].visible == false, "suspend should hide the settings window")
    assert(optionsCalls[1].quiet == true, "suspend should hide the settings window quietly")
  end

  -- test_suspend_works_before_the_window_exists
  do
    runWithoutReplyState(function()
      attachWithWindow(nil).suspend()
    end)
  end

  -- test_settings_close_error_leaves_the_lockdown_done
  do
    local unregistered = false
    local window = {
      setOptionsVisible = function()
        error("settings close failed")
      end,
    }
    local EventBridge = {
      UnregisterLiveEvents = function()
        unregistered = true
      end,
      UnregisterSuspendableLifecycleEvents = noop,
    }
    runWithoutReplyState(function()
      local runtime = attachWithWindow(window, {
        Bootstrap = { _loadFrame = {} },
        getEventBridge = function()
          return EventBridge
        end,
      })
      local ok = pcall(runtime.suspend)
      assert(not ok, "test_settings_close_error_leaves_the_lockdown_done: the error still surfaces")
      assert(unregistered, "test_settings_close_error_leaves_the_lockdown_done: live events unregistered")
      assert(RestrictionState.Suspended(), "test_settings_close_error_leaves_the_lockdown_done: hooks suspended")
    end)
  end
end
