local MythicSuspendController = require("WhisperMessenger.Core.Bootstrap.MythicSuspendController")
local ChatReplyState = require("WhisperMessenger.Util.ChatReplyState")
local DisplayName = require("WhisperMessenger.Util.DisplayName")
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

return function()
  -- test_attach_installs_suspend_resume_and_preserves_mythic_flags

  do
    local calls = {}
    local runtime = {}
    local Bootstrap = {
      _loadFrame = {},
      unregisterChatFilters = function()
        calls[#calls + 1] = "unregisterChatFilters"
      end,
      registerChatFilters = function()
        calls[#calls + 1] = "registerChatFilters"
      end,
    }
    local EventBridge = {
      UnregisterLiveEvents = function(_frame)
        calls[#calls + 1] = "UnregisterLiveEvents"
      end,
      UnregisterSuspendableLifecycleEvents = function(_frame)
        calls[#calls + 1] = "UnregisterSuspendableLifecycleEvents"
      end,
      RegisterLiveEvents = function(_frame)
        calls[#calls + 1] = "RegisterLiveEvents"
      end,
      RegisterSuspendableLifecycleEvents = function(_frame)
        calls[#calls + 1] = "RegisterSuspendableLifecycleEvents"
      end,
    }
    local printed = {}
    local savedSuspended = RestrictionState.Suspended()

    MythicSuspendController.Attach(runtime, {
      Bootstrap = Bootstrap,
      mythicPauseNotice = "Messages are paused in Mythic content and will resume after you leave.",
      isWindowVisible = function()
        calls[#calls + 1] = "isWindowVisible"
        return true
      end,
      setWindowVisible = function(visible)
        calls[#calls + 1] = "setWindowVisible:" .. tostring(visible)
      end,
      refreshWindow = function()
        calls[#calls + 1] = "refreshWindow"
      end,
      getEventBridge = function()
        return EventBridge
      end,
      print = function(message)
        printed[#printed + 1] = message
      end,
    })

    assert(type(runtime.suspend) == "function", "Attach should assign runtime.suspend")
    assert(type(runtime.resume) == "function", "Attach should assign runtime.resume")

    runtime.suspend()

    assert(
      runtime.messagingNotice == "Messages are paused in Mythic content and will resume after you leave.",
      "suspend should set the mythic pause notice"
    )
    assert(Bootstrap._wasVisibleBeforeMythic == true, "suspend should capture previous window visibility")
    assert(RestrictionState.Suspended() == true, "suspend should set the addon-wide suspend")
    assert(
      table.concat(calls, ",")
        == "isWindowVisible,setWindowVisible:false,unregisterChatFilters,UnregisterLiveEvents,UnregisterSuspendableLifecycleEvents",
      "suspend should hide window, unregister chat filters, then unregister event bridge hooks"
    )
    -- Printing to the game's chat taints its line fading; the window notice
    -- and the icon already say messages are paused.
    assert(#printed == 0, "suspend prints nothing to the game's chat")

    calls = {}
    runtime.resume()

    assert(runtime.messagingNotice == nil, "resume should clear the mythic pause notice")
    assert(not RestrictionState.Suspended(), "resume should clear the addon-wide suspend")
    assert(Bootstrap._wasVisibleBeforeMythic == nil, "resume should clear the remembered visibility flag")
    assert(
      table.concat(calls, ",") == "RegisterLiveEvents,RegisterSuspendableLifecycleEvents,registerChatFilters,setWindowVisible:true,refreshWindow",
      "resume should restore event bridge hooks before chat filters, then show and refresh the window"
    )
    assert(#printed == 0, "resume prints nothing to the game's chat")

    RestrictionState.SetSuspended(savedSuspended)
  end

  -- test_resume_does_not_restore_visible_window_when_hide_on_combat_is_enabled
  do
    local calls = {}
    local visibilityCalls = {}
    local runtime = {
      accountState = {
        settings = {
          hideOnCombat = true,
        },
      },
      syncReplyKey = function()
        calls[#calls + 1] = "syncReplyKey"
      end,
    }
    local Bootstrap = {
      _loadFrame = {},
      registerChatFilters = function()
        calls[#calls + 1] = "registerChatFilters"
      end,
    }
    local EventBridge = {
      UnregisterLiveEvents = function() end,
      UnregisterSuspendableLifecycleEvents = function() end,
      RegisterLiveEvents = function()
        calls[#calls + 1] = "RegisterLiveEvents"
      end,
      RegisterSuspendableLifecycleEvents = function()
        calls[#calls + 1] = "RegisterSuspendableLifecycleEvents"
      end,
    }
    local savedCaptureStaleWhisperReplyTarget = ChatReplyState.CaptureStaleWhisperReplyTarget
    local savedClearStaleWhisperReplyState = ChatReplyState.ClearStaleWhisperReplyState
    local savedSuspended = RestrictionState.Suspended()
    local wasVisibleBeforeResume

    ChatReplyState.CaptureStaleWhisperReplyTarget = function()
      calls[#calls + 1] = "CaptureStaleWhisperReplyTarget"
    end
    ChatReplyState.ClearStaleWhisperReplyState = function()
      calls[#calls + 1] = "ClearStaleWhisperReplyState"
    end

    local lifecycleOk, lifecycleError = pcall(function()
      MythicSuspendController.Attach(runtime, {
        Bootstrap = Bootstrap,
        isWindowVisible = function()
          return true
        end,
        setWindowVisible = function(visible)
          visibilityCalls[#visibilityCalls + 1] = visible
          calls[#calls + 1] = "setWindowVisible:" .. tostring(visible)
        end,
        refreshWindow = function()
          calls[#calls + 1] = "refreshWindow"
        end,
        getEventBridge = function()
          return EventBridge
        end,
        print = function() end,
      })

      runtime.suspend()
      wasVisibleBeforeResume = Bootstrap._wasVisibleBeforeMythic
      calls = {}
      runtime.resume()
    end)

    ChatReplyState.CaptureStaleWhisperReplyTarget = savedCaptureStaleWhisperReplyTarget
    ChatReplyState.ClearStaleWhisperReplyState = savedClearStaleWhisperReplyState
    RestrictionState.SetSuspended(savedSuspended)

    assert(lifecycleOk, lifecycleError)
    assert(#visibilityCalls == 1 and visibilityCalls[1] == false, "suspend should hide a visible window")
    assert(wasVisibleBeforeResume == true, "suspend should remember that the window was visible")
    assert(#visibilityCalls == 1, "resume should not show the window when hideOnCombat is enabled")
    assert(
      table.concat(calls, ",")
        == "CaptureStaleWhisperReplyTarget,ClearStaleWhisperReplyState,RegisterLiveEvents,RegisterSuspendableLifecycleEvents,registerChatFilters,syncReplyKey,refreshWindow",
      "resume should clean stale reply state, restore event hooks and chat filters, sync the reply key, then refresh without showing the window"
    )
    assert(Bootstrap._wasVisibleBeforeMythic == nil, "resume should clear remembered visibility when hideOnCombat is enabled")
  end

  -- test_suspend_stops_and_resume_restarts_seen_level_events

  do
    local enabledCalls = {}
    local suspendedAtCall = {}
    local runtime = {
      seenLevelEvents = {
        SetEnabled = function(on)
          enabledCalls[#enabledCalls + 1] = on
          suspendedAtCall[#suspendedAtCall + 1] = not RestrictionState.Suspended()
        end,
      },
    }

    DisplayName.Configure({ showPlayerLevels = true })
    runWithoutReplyState(function()
      MythicSuspendController.Attach(runtime, {})
      runtime.suspend()
      runtime.resume()
    end)
    DisplayName.Configure({ showPlayerLevels = false })

    assert(#enabledCalls == 2, "suspend and resume each reach the level recorder")
    assert(enabledCalls[1] == false, "suspend stops recording levels")
    assert(enabledCalls[2] == true, "resume restarts recording when levels are shown")
    assert(suspendedAtCall[2] == true, "resume clears the suspended flag before restarting recording")
  end

  -- test_resume_keeps_seen_level_events_off_when_levels_are_hidden

  do
    local enabledCalls = {}
    local runtime = {
      seenLevelEvents = {
        SetEnabled = function(on)
          enabledCalls[#enabledCalls + 1] = on
        end,
      },
    }

    DisplayName.Configure({ showPlayerLevels = false })
    runWithoutReplyState(function()
      MythicSuspendController.Attach(runtime, {})
      runtime.resume()
    end)

    assert(enabledCalls[1] == false, "resume leaves recording off while levels are hidden")
  end

  -- test_suspend_and_resume_work_without_seen_level_events

  do
    runWithoutReplyState(function()
      local runtime = {}
      MythicSuspendController.Attach(runtime, {})
      runtime.suspend()
      runtime.resume()
    end)
  end

  -- test_suspend_closes_settings_quietly

  do
    local optionsCalls = {}
    local window = {
      setOptionsVisible = function(visible, quiet)
        optionsCalls[#optionsCalls + 1] = { visible = visible, quiet = quiet }
      end,
    }
    runWithoutReplyState(function()
      local runtime = {}
      MythicSuspendController.Attach(runtime, {
        getWindow = function()
          return window
        end,
      })
      runtime.suspend()
    end)

    assert(#optionsCalls == 1, "suspend should close the settings window once")
    assert(optionsCalls[1].visible == false, "suspend should hide the settings window")
    assert(optionsCalls[1].quiet == true, "suspend should hide the settings window quietly")
  end

  -- test_suspend_works_before_the_window_exists

  do
    runWithoutReplyState(function()
      local runtime = {}
      MythicSuspendController.Attach(runtime, {
        getWindow = function()
          return nil
        end,
      })
      runtime.suspend()
    end)
  end
end
