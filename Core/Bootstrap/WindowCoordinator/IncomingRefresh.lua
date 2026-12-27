local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local PerfCounters = ns.PerfCounters or require("WhisperMessenger.Util.PerfCounters")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")
local GuildPreview = ns.BootstrapWindowRuntimeGuildPreview or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildPreview")

-- Coalesced window refreshes. Busy chats deliver several lines a second;
-- each line records its key and one timer refreshes the window once for all.
local IncomingRefresh = {}

IncomingRefresh.DELAY = 0.2

-- Returns schedule(key): records key (when not nil) and arms one timer that
-- calls onFlush(keys) with every key recorded since the last flush. While the
-- window is hidden only keys that the optional countsWhileClosed(key) accepts
-- are recorded and flushed; the next open refreshes the rest in full.
function IncomingRefresh.Debounce(cTimer, delay, isWindowVisible, onFlush, countsWhileClosed)
  local pending = {}
  local armed = false

  local function runsWhileHidden(key)
    return key ~= nil and countsWhileClosed ~= nil and countsWhileClosed(key) == true
  end

  local function flush()
    armed = false
    local keys = pending
    pending = {}
    if isWindowVisible() then
      onFlush(keys)
      return
    end
    local counted = {}
    for key in pairs(keys) do
      if runsWhileHidden(key) then
        counted[key] = true
      end
    end
    if next(counted) ~= nil then
      onFlush(counted)
    end
  end

  return function(key)
    if not isWindowVisible() and not runsWhileHidden(key) then
      return
    end
    if key ~= nil then
      pending[key] = true
    end
    if armed then
      return
    end
    armed = true
    if cTimer and type(cTimer.After) == "function" then
      cTimer.After(delay, flush)
    else
      flush()
    end
  end
end

-- A non-selected focus key makes the coordinator refresh contacts only, so
-- the open conversation wins whenever it is among the changed keys.
local function pickFocusKey(dirtyKeys, getSelectedKey)
  local selectedKey = getSelectedKey()
  if selectedKey ~= nil and dirtyKeys[selectedKey] then
    return selectedKey
  end
  return (next(dirtyKeys))
end

-- Whispers: every refresh asked for in one frame runs once on the next frame
-- (zero-delay timer), never later. It runs for every key while the window is
-- hidden too, since that refresh keeps the icon badges current. It
-- rebuilds only the contacts of the keys asked for: a contact snapshot never
-- reads messages, so expiring messages of other chats changes no card, and
-- chats the retention sweep removes are pruned from the cache. Without a
-- timer API each request refreshes at once, in full, still inside the
-- caller's event handler.
-- schedule(key, line): line is the chat line that asked, kept for the guard.
-- options: cTimer, refreshWindow(focusKey, dirtyKeys), getSelectedKey, and
-- optional guard(lines, run), which runs the deferred refresh for those lines
-- (the whisper failsafe, since the event handler has returned by then).
function IncomingRefresh.NextFrame(options)
  local cTimer = options.cTimer
  local refreshWindow = options.refreshWindow
  local getSelectedKey = options.getSelectedKey
  local guard = options.guard
  local pending = {}
  local pendingLines = {}
  local armed = false

  local function flush()
    armed = false
    local keys, lines = pending, pendingLines
    pending, pendingLines = {}, {}
    PerfCounters.Increment("refreshes")
    local focusKey = pickFocusKey(keys, getSelectedKey)
    if guard == nil then
      refreshWindow(focusKey, keys)
      return
    end
    guard(lines, function()
      refreshWindow(focusKey, keys)
    end)
  end

  return function(key, line)
    if not (cTimer and type(cTimer.After) == "function") then
      PerfCounters.Increment("refreshes")
      refreshWindow(key)
      return
    end
    pending[key] = true
    if line ~= nil then
      pendingLines[#pendingLines + 1] = line
    end
    if armed then
      return
    end
    armed = true
    cTimer.After(0, flush)
  end
end

-- Returns countsWhileClosed(key): true for a stored group chat that counts on
-- the icons or, as the player's guild, can show in the widget preview. Group
-- chats only: seen-level updates use this schedule with whisper keys, and
-- whispers refresh a closed window through NextFrame.
function IncomingRefresh.GroupChatCounts(runtime)
  return function(key)
    local store = runtime.store
    local conversation = store and store.conversations and store.conversations[key]
    if conversation == nil or not BadgeFilter.IsGroupChannel(conversation.channel) then
      return false
    end
    local settings = runtime.accountState and runtime.accountState.settings

    return UnreadVisibility.CountsOnIcons(conversation, settings) or GuildPreview.RefreshesWhileClosed(runtime, key, settings)
  end
end

-- options: cTimer, delay, isWindowVisible, refreshWindow(focusKey, dirtyKeys),
-- getSelectedKey, and optional countsWhileClosed(key) (see Debounce). A line
-- without a key forces a full rebuild, but only while the window is open.
function IncomingRefresh.Create(options)
  local refreshWindow = options.refreshWindow
  local getSelectedKey = options.getSelectedKey
  local countsWhileClosed = options.countsWhileClosed
  -- Stands in for the missing key, so a closing window drops it like any other.
  local fullKey = {}

  local function onFlush(dirtyKeys)
    PerfCounters.Increment("refreshes")
    if dirtyKeys[fullKey] then
      refreshWindow(nil, nil)
      return
    end
    refreshWindow(pickFocusKey(dirtyKeys, getSelectedKey), dirtyKeys)
  end

  -- The caller's check knows chat keys only, so it never sees the stand-in.
  local function countsChat(key)
    return key ~= fullKey and countsWhileClosed(key)
  end

  local delay = options.delay or IncomingRefresh.DELAY
  local schedule = IncomingRefresh.Debounce(options.cTimer, delay, options.isWindowVisible, onFlush, countsWhileClosed and countsChat)

  return {
    schedule = function(key)
      schedule(key == nil and fullKey or key)
    end,
  }
end

ns.BootstrapWindowCoordinatorIncomingRefresh = IncomingRefresh
return IncomingRefresh
