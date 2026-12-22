local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChatReplyState = ns.ChatReplyState or require("WhisperMessenger.Util.ChatReplyState")
local LockdownReplay = ns.BootstrapLockdownReplay or require("WhisperMessenger.Core.Bootstrap.LockdownReplay")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local DisplayName = ns.DisplayName or require("WhisperMessenger.Util.DisplayName")
local RestrictedActions = ns.BootstrapRestrictedActions or require("WhisperMessenger.Core.Bootstrap.RestrictedActions")
local function L(key)
  return Localization.Text(key)
end

local MythicSuspendController = {}
local DEFAULT_MYTHIC_PAUSE_NOTICE_KEY = "Messages are paused in Mythic content and will resume after you leave."

function MythicSuspendController.Attach(runtime, deps)
  deps = deps or {}

  local Bootstrap = deps.Bootstrap or {}
  local isWindowVisible = deps.isWindowVisible or function()
    return false
  end
  local setWindowVisible = deps.setWindowVisible or function(...)
    local _ = ...
  end
  local refreshWindow = deps.refreshWindow or function(...)
    local _ = ...
  end
  local getNumChatWindows = deps.getNumChatWindows
  local getEditBox = deps.getEditBox
  local getWindow = deps.getWindow or function()
    return nil
  end

  -- Settings outlive a messenger hide, so close them here: their window and
  -- its mouse handler stay quiet for the whole key. Quiet = no uncover report.
  local function closeSettings()
    local window = getWindow()
    if window and window.setOptionsVisible then
      window.setOptionsVisible(false, true)
    end
  end

  runtime.suspend = function()
    runtime.messagingNotice = deps.mythicPauseNotice or L(DEFAULT_MYTHIC_PAUSE_NOTICE_KEY)
    Bootstrap._wasVisibleBeforeMythic = isWindowVisible()
    setWindowVisible(false)
    if Bootstrap.unregisterChatFilters then
      Bootstrap.unregisterChatFilters()
    end

    -- Unregister live AND non-essential lifecycle events so our OnEvent
    -- handler doesn't run at all during mythic content — any addon code
    -- in the event dispatch taints Blizzard's chat frame context.
    local EventBridge = deps.getEventBridge and deps.getEventBridge() or ns.BootstrapEventBridge
    if EventBridge and Bootstrap._loadFrame then
      EventBridge.UnregisterLiveEvents(Bootstrap._loadFrame)
      EventBridge.UnregisterSuspendableLifecycleEvents(Bootstrap._loadFrame)
    end

    -- Signal hooksecurefunc hooks (LinkHooks) to bail at their first line.
    -- Set before SetEnabled(false), which keeps an open /who window's events
    -- unless suspended.
    RestrictedActions.For(Bootstrap).setSuspended(true)

    local seenLevelEvents = runtime.seenLevelEvents
    if seenLevelEvents and seenLevelEvents.SetEnabled then
      seenLevelEvents.SetEnabled(false)
    end
    if runtime.nearbyEvents then
      runtime.nearbyEvents.SetEnabled(false)
    end

    -- Release our R-key override so Blizzard's default /r takes over in M+.
    -- Our messenger composer is disabled here anyway, so R on our button
    -- would accomplish nothing.
    if runtime.syncReplyKey then
      runtime.syncReplyKey()
    end

    -- Last, so an error while closing settings never skips the lockdown above.
    closeSettings()

    -- No chat print: printing to the game's chat taints its line fading.
    -- The window notice and the icon say messages are paused.
  end

  runtime.resume = function()
    runtime.messagingNotice = nil
    RestrictedActions.For(Bootstrap).setSuspended(false)

    local seenLevelEvents = runtime.seenLevelEvents
    if seenLevelEvents and seenLevelEvents.SetEnabled then
      seenLevelEvents.SetEnabled(DisplayName.ShowPlayerLevels())
    end
    -- After setSuspended(false): Refresh keeps the events off while suspended.
    if runtime.nearbyEvents then
      runtime.nearbyEvents.Refresh()
    end

    -- Clear our own stale reply key. We did NOT receive whispers during M+
    -- (LIVE_EVENTS were unregistered), so any value here is pre-M+ and not
    -- a valid reply target after resume.
    --
    -- IMPORTANT: do NOT call ChatEdit_SetLastTellTarget from here (even via
    -- securecall). Writing literal arguments from our stack still attributes
    -- caller taint to the upvalue slots inside Blizzard's chatEditLastTell,
    -- which then propagates taint into MessageEventHandler on the NEXT
    -- incoming whisper. Blizzard's tainted lastTell state after receiving
    -- whispers during M+ can only be cleared by /reload — document, don't
    -- scrub.
    runtime.lastIncomingWhisperKey = nil

    -- If Blizzard handled a whisper while we were suspended, its default chat
    -- edit box may still hold the latest reply target. Capture it into our own
    -- taint-safe reply state before scrubbing Blizzard's sticky attributes.
    local _, resolved = ChatReplyState.CaptureStaleWhisperReplyTarget(runtime, getNumChatWindows, getEditBox)
    local staleReplyResolved = resolved ~= false

    -- Scrub Blizzard's stale whisper sticky state on the default chat edit
    -- box. If the user replied via /r or R-key during M+ (Blizzard handled
    -- the whisper because we were suspended), chatType=WHISPER and
    -- tellTarget remain set. On the next Enter our auto-open poller would
    -- intercept that focused edit box and re-open the messenger to that
    -- conversation — even though the user has not asked for it.
    if staleReplyResolved then
      ChatReplyState.ClearStaleWhisperReplyState(getNumChatWindows, getEditBox)
    end

    local EventBridge = deps.getEventBridge and deps.getEventBridge() or ns.BootstrapEventBridge
    if EventBridge and Bootstrap._loadFrame then
      EventBridge.RegisterLiveEvents(Bootstrap._loadFrame)
      EventBridge.RegisterSuspendableLifecycleEvents(Bootstrap._loadFrame)
    end

    if Bootstrap.syncChatFilters then
      Bootstrap.syncChatFilters()
    elseif Bootstrap.registerChatFilters then
      Bootstrap.registerChatFilters()
    end

    -- Re-bind R → /wr now that we are out of M+ (if hide-whispers is on).
    if runtime.syncReplyKey then
      runtime.syncReplyKey()
    end
    if
      Bootstrap._wasVisibleBeforeMythic
      and not (runtime.accountState and runtime.accountState.settings and runtime.accountState.settings.hideOnCombat == true)
    then
      setWindowVisible(true)
    end
    refreshWindow()
    Bootstrap._wasVisibleBeforeMythic = nil
    LockdownReplay.Kick(runtime)
  end

  return runtime
end

ns.BootstrapMythicSuspendController = MythicSuspendController
return MythicSuspendController
