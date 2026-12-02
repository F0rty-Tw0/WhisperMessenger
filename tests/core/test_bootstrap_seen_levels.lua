local FakeUI = require("tests.helpers.fake_ui")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local DisplayName = require("WhisperMessenger.Util.DisplayName")
local SeenLevelEvents = require("WhisperMessenger.Core.SeenLevelEvents")
local WhoLookup = require("WhisperMessenger.Transport.WhoLookup")
local RestrictionState = require("tests.helpers.restriction_state")
local Migrations = require("WhisperMessenger.Persistence.Migrations")

local function initialize(settings, schemaVersion)
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  local savedSuspended = RestrictionState.Suspended()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  RestrictionState.SetSuspended(false)
  SeenLevelEvents._reset()

  local ok, runtime = pcall(Bootstrap.Initialize, factory, {
    accountState = {
      schemaVersion = schemaVersion or Migrations.CURRENT_VERSION,
      conversations = {},
      settings = settings,
    },
    characterState = {
      window = { x = 0, y = 0, width = 900, height = 560 },
      icon = {},
    },
  })

  _G.UIParent = savedUIParent
  RestrictionState.SetSuspended(savedSuspended)
  assert(ok, runtime)
  return runtime
end

return function()
  -- test_saved_option_on_starts_recording_levels

  do
    local runtime = initialize({ showPlayerLevels = true })
    assert(runtime.seenLevelEvents == SeenLevelEvents, "the runtime exposes the level recorder")
    assert(runtime.seenLevelEvents.IsEnabled() == true, "a saved on choice turns level recording on")
    assert(SeenLevelEvents._frame:IsEventRegistered("PLAYER_TARGET_CHANGED") == true, "target changes are watched")
  end

  -- test_unset_option_turns_levels_on

  do
    DisplayName.Configure({ showPlayerLevels = false })
    local runtime = initialize({})
    assert(DisplayName.ShowPlayerLevels() == true, "an unset choice shows player levels")
    assert(runtime.seenLevelEvents.IsEnabled() == true, "an unset choice turns level recording on")
    assert(SeenLevelEvents._frame:IsEventRegistered("PLAYER_TARGET_CHANGED") == true, "target changes are watched")
  end

  -- test_saved_option_off_leaves_levels_off

  do
    DisplayName.Configure({ showPlayerLevels = true })
    local runtime = initialize({ showPlayerLevels = false })
    assert(DisplayName.ShowPlayerLevels() == false, "a saved off choice hides player levels")
    assert(runtime.seenLevelEvents.IsEnabled() == false, "a saved off choice keeps level recording off")
    assert(SeenLevelEvents._frame:IsEventRegistered("PLAYER_TARGET_CHANGED") == false, "target changes are not watched")
  end

  -- test_v6_save_with_levels_off_shows_levels_after_update

  do
    DisplayName.Configure({ showPlayerLevels = false })
    local settings = { showPlayerLevels = false }
    local runtime = initialize(settings, 6)
    assert(settings.showPlayerLevels == nil, "the old off choice is cleared from the save")
    assert(DisplayName.ShowPlayerLevels() == true, "levels show after the update")
    assert(runtime.seenLevelEvents.IsEnabled() == true, "level recording turns on after the update")
  end

  -- test_initialize_hooks_send_who

  do
    local savedHook = rawget(_G, "hooksecurefunc")
    local savedFriendList = rawget(_G, "C_FriendList")
    local hooks = {}
    local friendList = { SendWho = function() end }
    rawset(_G, "hooksecurefunc", function(target, method, hook)
      hooks[#hooks + 1] = { target = target, method = method, hook = hook }
    end)
    rawset(_G, "C_FriendList", friendList)
    WhoLookup._reset()
    local ok, err = pcall(initialize, { showPlayerLevels = true })
    rawset(_G, "hooksecurefunc", savedHook)
    rawset(_G, "C_FriendList", savedFriendList)
    WhoLookup._reset()
    assert(ok, err)
    local found = false
    for _, entry in ipairs(hooks) do
      if entry.target == friendList and entry.method == "SendWho" and type(entry.hook) == "function" then
        found = true
      end
    end
    assert(found, "Initialize should hook C_FriendList.SendWho")
  end

  -- test_missing_who_lookups_key_turns_lookups_on

  do
    WhoLookup.SetEnabled(false)
    initialize({})
    assert(WhoLookup.IsEnabled() == true, "existing players without the key get lookups")
  end

  -- test_saved_who_lookups_off_keeps_lookups_off

  do
    initialize({ showPlayerLevels = true, whoLookups = false })
    assert(WhoLookup.IsEnabled() == false, "a saved off choice keeps lookups off")
    WhoLookup._reset()
  end

  -- Mythic+ runs no addon code: a /who answer in flight is dropped.
  -- test_suspend_inside_who_window_drops_who_events

  do
    local savedSuspended = RestrictionState.Suspended()
    local realIsWindowOpen = WhoLookup.IsWindowOpen
    local runtime = initialize({ showPlayerLevels = true })
    rawset(WhoLookup, "IsWindowOpen", function()
      return true
    end)
    SeenLevelEvents.OpenWhoWindow()
    local ok, err = pcall(runtime.suspend)
    rawset(WhoLookup, "IsWindowOpen", realIsWindowOpen)
    RestrictionState.SetSuspended(savedSuspended)
    assert(ok, err)
    assert(SeenLevelEvents._frame:IsEventRegistered("WHO_LIST_UPDATE") == false, "WHO_LIST_UPDATE dropped on suspend")
    assert(SeenLevelEvents._frame:IsEventRegistered("CHAT_MSG_SYSTEM") == false, "CHAT_MSG_SYSTEM dropped on suspend")
  end

  SeenLevelEvents._reset()
  DisplayName.Configure({ showPlayerLevels = false })
end
