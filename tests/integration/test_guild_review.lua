local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local Lifecycle = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")

local circle = FindUI.guildWidget

local function toggle(runtime, shortcut)
  if shortcut then
    assert(loadfile("Core/Bindings.lua"))("WhisperMessenger", { Bootstrap = { runtime = runtime } })
    _G.WhisperMessenger_ToggleGuild()
  else
    FindUI.click(circle())
  end
end

local function receiveWhisper(runtime)
  local savedTime = _G.time
  rawset(_G, "time", os.time)
  local route = EventBridge.RouteLiveEvent
  route(runtime, runtime.refreshWindow, "CHAT_MSG_WHISPER", "Hello!", "Arthas-Area52", "", "", "", "", 0, 0, "", 0, 42, "Player-1-0ABC")
  runtime.updateIconSurfaces()
  rawset(_G, "time", savedTime)
  assert(runtime.icon.previewFrame:IsVisible())
  return runtime.icon.previewFrame
end

return function()
  local savedInfo = _G.GetGuildInfo
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)

  -- test_guild_toggle_closes_the_messenger_even_while_settings_hold_read_state
  for _, shortcut in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
      toggle(runtime, shortcut)
      runtime.window.setOptionsVisible(true)
      toggle(runtime, shortcut)
      assert(not runtime.isWindowVisible(), "close Guild while settings are up")
      assert(runtime.window.optionsPanel:IsShown(), "leave the separate settings window open")
    end)
  end

  -- test_read_whisper_does_not_return_after_switching_back_to_groups
  CompactRuntime.Run({ showGuildWidget = true, compactLayout = false }, function(runtime)
    receiveWhisper(runtime)
    toggle(runtime)
    runtime.window.setTabMode("whispers")
    runtime.window.selectConversation(CompactRuntime.KEY)
    assert(runtime.store.conversations[CompactRuntime.KEY].unreadCount == 0)
    runtime.window.setTabMode("groups")
    assert(not runtime.icon.previewFrame:IsVisible(), "read card reappeared in Groups")
    runtime.toggle()
    runtime.updateIconSurfaces()
    assert(not runtime.icon.previewFrame:IsShown(), "already read whisper popped up again")
  end)

  -- test_whisper_button_opens_waiting_whisper_after_guild_without_a_card
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact, showWidgetMessagePreview = false }, function(runtime)
      toggle(runtime)
      toggle(runtime)
      FindUI.click(runtime.icon.frame)
      assert(runtime.window.getTabMode() == "whispers" and runtime.activeConversationKey == CompactRuntime.KEY, "expected Arthas")
      assert(runtime.window.isConversationPaneShown())
    end)
  end

  -- test_guild_opens_in_combat_from_both_controls
  for _, shortcut in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
      local savedCombat = _G.InCombatLockdown
      rawset(_G, "InCombatLockdown", function()
        return true
      end)
      toggle(runtime, shortcut)
      rawset(_G, "InCombatLockdown", savedCombat)
      assert(runtime.isWindowVisible() and runtime.activeConversationKey == "guild::knights", "open in combat")
    end)
  end

  for _, restricted in ipairs({ "isCompetitiveContent", "isMythicLockdown" }) do
    -- test_guild_controls_open_and_close_guild_during_content_restrictions
    for _, shortcut in ipairs({ false, true }) do
      CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
        runtime[restricted] = function()
          return true
        end
        toggle(runtime, shortcut)
        assert(runtime.isWindowVisible() and runtime.activeConversationKey == "guild::knights", "open in " .. restricted)
        toggle(runtime, shortcut)
        assert(not runtime.isWindowVisible(), "close in " .. restricted)
      end)
    end

    -- test_whisper_button_leaves_guild_for_a_waiting_whisper_during_content_restrictions
    CompactRuntime.Run({ showGuildWidget = true, showWidgetMessagePreview = false }, function(runtime)
      runtime[restricted] = function()
        return true
      end
      toggle(runtime)
      toggle(runtime)
      FindUI.click(runtime.icon.frame)
      assert(runtime.activeConversationKey == CompactRuntime.KEY, "expected the waiting whisper in " .. restricted)
    end)
  end

  -- test_empty_guild_composer_has_an_owner_before_the_first_line
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    toggle(runtime)
    assert(runtime.store.conversations["guild::knights"].ownerProfileId == runtime.localProfileId, "missing owner")
  end)

  -- test_opening_an_empty_guild_does_not_leave_a_permanent_row
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    toggle(runtime)
    Lifecycle.Handle({ runtime = runtime }, "PLAYER_LOGOUT", {})
    assert(not runtime.accountState.conversations["guild::knights"], "empty chat persisted")
  end)

  -- test_guild_drafts_and_preferences_survive_logout_before_first_message
  for _, field in ipairs({ "draft", "pinned", "muted", "note", "nickname" }) do
    CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
      toggle(runtime)
      local chat = runtime.store.conversations["guild::knights"]
      chat[field] = (field == "pinned" or field == "muted") or "Keep me"
      Lifecycle.Handle({ runtime = runtime }, "PLAYER_LOGOUT", {})
      assert(runtime.accountState.conversations["guild::knights"] == chat, field)
    end)
  end

  -- test_undragged_guild_circle_keeps_its_first_position_when_whispers_move
  for _, shared in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, shareWidgetPosition = shared }, function(runtime)
      local x, y = select(4, circle():GetPoint())
      local icon = runtime.icon.frame
      icon:ClearAllPoints()
      icon:SetPoint("CENTER", _G.UIParent, "CENTER", 221, -120)
      icon:GetScript("OnDragStop")(icon)
      runtime.guildWidget.applySavedSpot()
      local nextX, nextY = select(4, circle():GetPoint())
      assert(x == nextX and y == nextY, "restoring an undragged Guild circle followed the other button")
    end)
  end

  -- test_dismissed_whisper_still_opens_after_using_the_guild_shortcut_without_a_circle
  CompactRuntime.Run({ showGuildWidget = false }, function(runtime)
    local card = receiveWhisper(runtime)
    card:GetScript("OnMouseUp")(card, "RightButton")
    assert(not card:IsShown())
    toggle(runtime, true)
    toggle(runtime, true)
    FindUI.click(runtime.icon.frame)
    assert(runtime.activeConversationKey == CompactRuntime.KEY, "expected dismissed whisper")
  end)

  -- test_in_combat_the_whisper_button_still_leaves_guild_for_an_unread_whisper
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact, showWidgetMessagePreview = false }, function(runtime)
      toggle(runtime)
      toggle(runtime)
      local savedCombat = _G.InCombatLockdown
      rawset(_G, "InCombatLockdown", function()
        return true
      end)
      FindUI.click(runtime.icon.frame)
      rawset(_G, "InCombatLockdown", savedCombat)
      assert(runtime.activeConversationKey == CompactRuntime.KEY and runtime.window.isConversationPaneShown(), "expected a whisper in combat")
    end)
  end

  -- test_clicking_the_guild_card_never_closes_the_messenger
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact, iconDock = false }, function(runtime)
      toggle(runtime)
      CompactRuntime.FinishSlide(runtime)
      runtime.window.setOptionsVisible(true)
      EventBridge.RouteGroupEvent(runtime, "CHAT_MSG_GUILD", "Raid?", "Jaina-Area52", "", "", "", "", 0, 0, "", 0, 7, "Player-1-JAINA")
      local card = assert(FindUI.text(circle(), "Raid?"), "a guild line behind settings shows its card").parent
      assert(card:IsVisible())
      card:GetScript("OnMouseUp")(card, "LeftButton")
      assert(runtime.isWindowVisible(), "the card closed the messenger")
      assert(runtime.activeConversationKey == "guild::knights" and runtime.window.isConversationPaneShown(), "show Guild")
      assert(not card:IsShown(), "an opened card goes away")
    end)
  end

  rawset(_G, "GetGuildInfo", savedInfo)
end
