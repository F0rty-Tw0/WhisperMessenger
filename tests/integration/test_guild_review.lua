local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local Lifecycle = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")

local GUILD = "guild::knights"
local pressGuildKey = CompactRuntime.PressGuildKey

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

local function receiveGroupLine(runtime, event, id)
  EventBridge.RouteGroupEvent(runtime, event, "Hello " .. id, "Jaina-Area52", "", "", "", "", 0, 0, "", 0, id, "Player-1-JAINA")
end

local function inCombat(body)
  local savedCombat = _G.InCombatLockdown
  rawset(_G, "InCombatLockdown", function()
    return true
  end)
  body()
  rawset(_G, "InCombatLockdown", savedCombat)
end

return function()
  local savedInfo = _G.GetGuildInfo
  ---@type string?
  local guildName = "Knights"
  rawset(_G, "GetGuildInfo", function()
    return guildName
  end)

  -- test_guild_key_closes_the_messenger_even_while_settings_hold_read_state
  CompactRuntime.Run(nil, function(runtime)
    pressGuildKey(runtime)
    runtime.window.setOptionsVisible(true)
    pressGuildKey(runtime)
    assert(not runtime.isWindowVisible(), "close Guild while settings are up")
    assert(runtime.window.optionsPanel:IsShown(), "leave the separate settings window open")
  end)

  -- test_the_guild_key_returns_to_guild_from_the_whispers_tab
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    pressGuildKey(runtime)
    runtime.window.setTabMode("whispers")
    pressGuildKey(runtime)
    assert(runtime.isWindowVisible() and runtime.window.getTabMode() == "groups", "Guild was not on screen, so the key opens it")
    assert(runtime.activeConversationKey == GUILD)
  end)

  -- test_opening_guild_with_the_key_clears_a_whisper_card_and_keeps_it_unread
  CompactRuntime.Run({ iconDock = false }, function(runtime)
    local card = receiveWhisper(runtime)
    pressGuildKey(runtime)
    assert(not card:IsShown(), "opening the messenger clears the card")
    pressGuildKey(runtime)
    runtime.updateIconSurfaces()
    assert(not card:IsShown(), "closing Guild brought the card back")
    assert(runtime.store.conversations[CompactRuntime.KEY].unreadCount == 3, "the whisper stays unread")
  end)

  -- test_the_window_docks_to_the_widget_after_the_guild_key
  for _, compact in ipairs({ true, false }) do
    CompactRuntime.Run({ compactLayout = compact }, function(runtime)
      pressGuildKey(runtime)
      assert(runtime.icon.isRiding(), "the widget docks on the window")
      pressGuildKey(runtime)
      assert(not runtime.icon.isRiding(), "closing sends the widget home")
    end)
  end

  -- test_read_whisper_does_not_return_after_switching_back_to_groups
  CompactRuntime.Run({ compactLayout = false, iconDock = false }, function(runtime)
    pressGuildKey(runtime)
    receiveWhisper(runtime)
    runtime.window.setTabMode("whispers")
    runtime.window.selectConversation(CompactRuntime.KEY)
    assert(runtime.store.conversations[CompactRuntime.KEY].unreadCount == 0)
    runtime.window.setTabMode("groups")
    assert(not runtime.icon.previewFrame:IsVisible(), "read card reappeared in Groups")
    runtime.toggle()
    runtime.updateIconSurfaces()
    assert(not runtime.icon.previewFrame:IsShown(), "already read whisper popped up again")
  end)

  -- test_widget_opens_the_waiting_whisper_after_guild_without_a_card
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ compactLayout = compact, showWidgetMessagePreview = false }, function(runtime)
      pressGuildKey(runtime)
      pressGuildKey(runtime)
      FindUI.click(runtime.icon.frame)
      assert(runtime.window.getTabMode() == "whispers" and runtime.activeConversationKey == CompactRuntime.KEY, "expected Arthas")
      assert(runtime.window.isConversationPaneShown())
    end)
  end

  -- test_dismissed_whisper_still_opens_after_using_the_guild_key
  CompactRuntime.Run(nil, function(runtime)
    local card = receiveWhisper(runtime)
    card:GetScript("OnMouseUp")(card, "RightButton")
    assert(not card:IsShown())
    pressGuildKey(runtime)
    pressGuildKey(runtime)
    FindUI.click(runtime.icon.frame)
    assert(runtime.activeConversationKey == CompactRuntime.KEY, "expected dismissed whisper")
  end)

  -- test_in_combat_the_widget_still_leaves_guild_for_an_unread_whisper
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ compactLayout = compact, showWidgetMessagePreview = false }, function(runtime)
      pressGuildKey(runtime)
      pressGuildKey(runtime)
      inCombat(function()
        FindUI.click(runtime.icon.frame)
      end)
      assert(runtime.activeConversationKey == CompactRuntime.KEY and runtime.window.isConversationPaneShown(), "expected a whisper in combat")
    end)
  end

  -- test_guild_key_opens_in_combat
  CompactRuntime.Run(nil, function(runtime)
    inCombat(function()
      pressGuildKey(runtime)
    end)
    assert(runtime.isWindowVisible() and runtime.activeConversationKey == GUILD, "open in combat")
  end)

  for _, restricted in ipairs({ "isCompetitiveContent", "isMythicLockdown" }) do
    local function restrict(runtime)
      runtime[restricted] = function()
        return true
      end
    end

    -- test_guild_key_opens_and_closes_guild_during_content_restrictions
    CompactRuntime.Run(nil, function(runtime)
      restrict(runtime)
      pressGuildKey(runtime)
      assert(runtime.isWindowVisible() and runtime.activeConversationKey == GUILD, "open in " .. restricted)
      pressGuildKey(runtime)
      assert(not runtime.isWindowVisible(), "close in " .. restricted)
    end)

    -- test_widget_leaves_guild_for_a_waiting_whisper_during_content_restrictions
    CompactRuntime.Run({ showWidgetMessagePreview = false }, function(runtime)
      restrict(runtime)
      pressGuildKey(runtime)
      pressGuildKey(runtime)
      FindUI.click(runtime.icon.frame)
      assert(runtime.activeConversationKey == CompactRuntime.KEY, "expected the waiting whisper in " .. restricted)
    end)
  end

  -- test_guild_key_does_nothing_without_a_guild
  guildName = nil
  CompactRuntime.Run(nil, function(runtime)
    pressGuildKey(runtime)
    assert(not runtime.isWindowVisible(), "no guild, nothing to open")
  end)
  guildName = "Knights"

  -- test_guild_key_does_nothing_with_group_chats_off
  CompactRuntime.Run({ showGroupChats = false }, function(runtime)
    pressGuildKey(runtime)
    assert(not runtime.isWindowVisible(), "group chats are off")
  end)

  -- test_guild_key_opens_the_new_guild_after_a_change
  CompactRuntime.Run(nil, function(runtime)
    receiveGroupLine(runtime, "CHAT_MSG_GUILD", 1)
    guildName = "Raiders"
    pressGuildKey(runtime)
    guildName = "Knights"
    assert(runtime.activeConversationKey == "guild::raiders", "open the new guild")
    assert(runtime.store.conversations[GUILD].unreadCount == 1, "the old guild stays unread")
  end)

  -- test_guild_key_does_not_read_the_group_chat_selected_before
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    receiveGroupLine(runtime, "CHAT_MSG_PARTY", 1)
    runtime.toggle()
    local window = runtime.window
    window.setTabMode("groups")
    assert(window.selectConversation("party::me"))
    window.setTabMode("whispers")
    assert(window.selectConversation(CompactRuntime.OTHER))
    receiveGroupLine(runtime, "CHAT_MSG_PARTY", 2)
    pressGuildKey(runtime)
    assert(window.isConversationPaneShown() and runtime.activeConversationKey == GUILD, "go straight to Guild")
    assert(runtime.store.conversations["party::me"].unreadCount == 1, "skip the last selected party chat")
  end)

  -- test_opening_an_empty_guild_does_not_evict_a_whisper_at_capacity
  CompactRuntime.Run({ maxConversations = 2 }, function(runtime)
    local saved = runtime.accountState.conversations
    saved[CompactRuntime.KEY].lastActivityAt = os.time() - 60
    pressGuildKey(runtime)
    assert(saved[CompactRuntime.KEY], "opening Guild must keep the oldest whisper")
    pressGuildKey(runtime)
    pressGuildKey(runtime)
    assert(saved[CompactRuntime.KEY], "opening it again must keep it too")
    runtime.store.lastRetentionSweepAt = runtime.now()
    receiveGroupLine(runtime, "CHAT_MSG_GUILD", 1)
    assert(saved[CompactRuntime.KEY] == nil and saved[CompactRuntime.OTHER], "the first real line enforces the limit")
  end)

  -- test_empty_guild_composer_has_an_owner_before_the_first_line
  CompactRuntime.Run(nil, function(runtime)
    pressGuildKey(runtime)
    local chat = runtime.store.conversations[GUILD]
    assert(chat.ownerProfileId == runtime.localProfileId, "missing owner")
    assert(chat.guildName == "Knights", "missing guild name")
  end)

  -- test_opening_an_empty_guild_does_not_leave_a_permanent_row
  CompactRuntime.Run(nil, function(runtime)
    pressGuildKey(runtime)
    Lifecycle.Handle({ runtime = runtime }, "PLAYER_LOGOUT", {})
    assert(not runtime.accountState.conversations[GUILD], "empty chat persisted")
  end)

  -- test_guild_drafts_and_preferences_survive_logout_before_first_message
  for _, field in ipairs({ "draft", "pinned", "muted", "note", "nickname" }) do
    CompactRuntime.Run(nil, function(runtime)
      pressGuildKey(runtime)
      local chat = runtime.store.conversations[GUILD]
      chat[field] = (field == "pinned" or field == "muted") or "Keep me"
      Lifecycle.Handle({ runtime = runtime }, "PLAYER_LOGOUT", {})
      assert(runtime.accountState.conversations[GUILD] == chat, field)
    end)
  end

  -- test_a_guild_chat_opened_by_key_is_not_claimed_for_the_live_guild
  CompactRuntime.Run(nil, function(runtime)
    receiveGroupLine(runtime, "CHAT_MSG_GUILD", 1)
    guildName = nil
    assert(runtime.guildChat.openGuildKey("guild::login"), "opens a guild chat whose name is not known yet")
    guildName = "Knights"
    local chat = runtime.store.conversations["guild::login"]
    assert(runtime.activeConversationKey == "guild::login" and runtime.guildChat.isGuildSelected(), "the given chat is open")
    assert(chat.guildName == nil and chat.ownerProfileId == nil, "only the live guild gets a name and an owner")
  end)

  rawset(_G, "GetGuildInfo", savedInfo)
end
