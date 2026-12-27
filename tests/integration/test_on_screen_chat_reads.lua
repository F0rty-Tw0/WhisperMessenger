local LifecycleHandlers = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local GroupChatIngest = require("WhisperMessenger.Core.Ingest.GroupChatIngest")
local NearbyChat = require("WhisperMessenger.Core.NearbyChat")
local PublicApi = require("WhisperMessenger.Core.PublicApi")
local FindUI = require("tests.helpers.find_ui")
local SeenWorld = require("tests.helpers.seen_world")

-- A chat counts as read exactly when the player can see it: not while its tab
-- is left for one with no chat open, and at once when the window comes back.

local LAST = SeenWorld.LAST
local CLASSIC = { compactLayout = false }
local REQUESTS = { compactLayout = false, requestsInbox = true }
local HIDE_IN_COMBAT = { compactLayout = false, hideOnCombat = true }
local COMPACT_HIDE_IN_COMBAT = { compactLayout = true, hideOnCombat = true }

local LIFECYCLE_DEPS = {
  getNumChatWindows = function()
    return 0
  end,
  getEditBox = function()
    return nil
  end,
}

-- during() runs while combat hides the window.
local function fight(runtime, during)
  local bootstrap = { runtime = runtime }
  LifecycleHandlers.Handle(bootstrap, "PLAYER_REGEN_DISABLED", LIFECYCLE_DEPS)
  assert(not runtime.isWindowVisible(), "combat hides the window")
  during()
  LifecycleHandlers.Handle(bootstrap, "PLAYER_REGEN_ENABLED", LIFECYCLE_DEPS)
  assert(runtime.isWindowVisible(), "the window comes back")
end

local function openLast(runtime)
  runtime.toggle()
  SeenWorld.Select(runtime, LAST)
end

local function assertRead(runtime, seen)
  local unread = runtime.store.conversations[LAST].unreadCount
  local sent = table.concat(seen, ", ")
  assert(unread == 0 and sent == SeenWorld.LAST_SEEN, "sent [" .. sent .. "], Jaina unread " .. unread)
end

local function test_a_whisper_on_a_tab_with_no_chat_open_stays_unread_until_its_tab_returns()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    openLast(runtime)
    runtime.window.setTabMode("groups")
    SeenWorld.Receive(runtime, LAST)
    assert(runtime.isConversationOpen(LAST) == false, "the whisper is on the other tab")
    SeenWorld.AssertUnseen(runtime, seen, "")
    runtime.window.setTabMode("whispers")
    assertRead(runtime, seen)
  end)
end

local function test_a_group_chat_on_its_own_tab_counts_as_open()
  SeenWorld.Run(CLASSIC, function(runtime)
    runtime.toggle()
    local guildKey = SeenWorld.OpenGuild(runtime)
    assert(runtime.isConversationOpen(guildKey) == true, "the guild chat is on screen")
  end)
end

local function test_combat_end_reads_the_chat_it_brings_back()
  for _, settings in ipairs({ HIDE_IN_COMBAT, COMPACT_HIDE_IN_COMBAT }) do
    SeenWorld.Run(settings, function(runtime, seen)
      openLast(runtime)
      fight(runtime, function()
        SeenWorld.Receive(runtime, LAST)
        SeenWorld.AssertUnseen(runtime, seen, "")
      end)
      assertRead(runtime, seen)
      local divider = runtime.unreadDivider
      assert(divider and divider.conversationKey == LAST, "New messages marks the lines from the fight")
    end)
  end
end

local function test_combat_end_reads_the_guild_chat_it_brings_back()
  SeenWorld.Run(HIDE_IN_COMBAT, function(runtime)
    runtime.toggle()
    local guildKey = SeenWorld.OpenGuild(runtime)
    local guild = runtime.store.conversations[guildKey]
    fight(runtime, function()
      GroupChatIngest.HandleEvent(runtime, "CHAT_MSG_GUILD", {
        text = "Ready?",
        playerName = "Thrall-Area52",
        guid = "Player-1-THRALL",
        lineID = 2,
      })
      assert(guild.unreadCount == 1, "unread during the fight, got " .. guild.unreadCount)
    end)
    assert(guild.unreadCount == 0, "read once back on screen, got " .. guild.unreadCount)
  end)
end

local function test_the_end_of_a_mythic_key_reads_the_chat_it_brings_back()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    openLast(runtime)
    runtime.suspend()
    assert(not runtime.isWindowVisible(), "the key hides the window")
    SeenWorld.Receive(runtime, LAST)
    runtime.resume()
    assert(runtime.isWindowVisible(), "the window comes back")
    assertRead(runtime, seen)
  end)
end

local function test_combat_end_does_not_focus_the_text_box()
  SeenWorld.Run({ compactLayout = false, hideOnCombat = true, autoFocusComposer = true }, function(runtime)
    openLast(runtime)
    local focused = 0
    fight(runtime, function()
      SeenWorld.Receive(runtime, LAST)
      runtime.window.composer.input.SetFocus = function()
        focused = focused + 1
      end
    end)
    assert(focused == 0, "movement keys must not land in the text box")
  end)
end

local function test_combat_end_leaves_a_whisper_on_another_tab_unread()
  SeenWorld.Run(HIDE_IN_COMBAT, function(runtime, seen)
    openLast(runtime)
    runtime.window.setTabMode("groups")
    fight(runtime, function()
      SeenWorld.Receive(runtime, LAST)
    end)
    assert(runtime.window.getTabMode() == "groups", "still on Groups")
    SeenWorld.AssertUnseen(runtime, seen, "")
  end)
end

local function test_combat_end_leaves_a_whisper_under_an_addon_page_unread()
  SeenWorld.Run(HIDE_IN_COMBAT, function(runtime, seen)
    openLast(runtime)
    local api = PublicApi.Build(runtime)
    api.RegisterPanel("page", { title = "Page", onShow = function() end })
    fight(runtime, function()
      SeenWorld.Receive(runtime, LAST)
      runtime.window.showPanel("page")
    end)
    SeenWorld.AssertUnseen(runtime, seen, "")
    runtime.window.hidePanel()
    assertRead(runtime, seen)
  end)
end

local function test_closing_settings_on_a_tab_with_no_chat_open_leaves_the_whisper_unread()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    openLast(runtime)
    runtime.window.setTabMode("groups")
    SeenWorld.Receive(runtime, LAST)
    runtime.window.setOptionsVisible(true)
    runtime.window.setOptionsVisible(false)
    SeenWorld.AssertUnseen(runtime, seen, "")
  end)
end

local function test_closing_an_addon_page_on_a_tab_with_no_chat_open_leaves_the_whisper_unread()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    openLast(runtime)
    runtime.window.setTabMode("groups")
    local api = PublicApi.Build(runtime)
    api.RegisterPanel("page", { title = "Page", onShow = function() end })
    assert(api.ShowPanel("page") == true)
    SeenWorld.Receive(runtime, LAST)
    runtime.window.hidePanel()
    assert(runtime.window.getTabMode() == "groups", "still on Groups")
    SeenWorld.AssertUnseen(runtime, seen, "")
  end)
end

-- Settings can sit over the chat. Turning off the open tab there moves to
-- Whispers, where the last whisper has a line the player has not seen.
local function turnOffOpenTab(settings, openTab, page, toggleLabel)
  SeenWorld.Run(settings, function(runtime, seen)
    openLast(runtime)
    openTab(runtime)
    SeenWorld.Receive(runtime, LAST)
    runtime.window.setOptionsVisible(true)
    local options = runtime.window.optionsPanel
    FindUI.click(FindUI.byLabel(options, page))
    FindUI.click(FindUI.toggle(options, toggleLabel))
    assert(runtime.window.getTabMode() == "whispers", "the tab that went away hands over to Whispers")
    SeenWorld.AssertUnseen(runtime, seen, "")
    runtime.window.setOptionsVisible(false)
    SeenWorld.AssertUnseen(runtime, seen, "")
    SeenWorld.Select(runtime, LAST)
    assertRead(runtime, seen)
  end)
end

local function test_turning_nearby_off_on_its_tab_leaves_the_last_whisper_unread()
  turnOffOpenTab(CLASSIC, function(runtime)
    runtime.window.setTabMode("channels")
    SeenWorld.Select(runtime, NearbyChat.Key(runtime))
  end, "Chats", "Nearby")
end

local function test_turning_group_chats_off_on_their_tab_leaves_the_last_whisper_unread()
  turnOffOpenTab(CLASSIC, SeenWorld.OpenGuild, "Chats", "Show group chats")
end

local function test_turning_requests_off_on_their_tab_leaves_the_last_whisper_unread()
  turnOffOpenTab(REQUESTS, function(runtime)
    runtime.store.conversations[SeenWorld.TARGET].request = true
    runtime.refreshWindow()
    runtime.window.setTabMode("requests")
    SeenWorld.Select(runtime, SeenWorld.TARGET)
    assert(runtime.window.getTabMode() == "requests", "the request is open on its own tab")
  end, "Whispers", "Put whispers from strangers in Requests")
end

return function()
  test_a_whisper_on_a_tab_with_no_chat_open_stays_unread_until_its_tab_returns()
  test_a_group_chat_on_its_own_tab_counts_as_open()
  test_combat_end_reads_the_chat_it_brings_back()
  test_combat_end_reads_the_guild_chat_it_brings_back()
  test_the_end_of_a_mythic_key_reads_the_chat_it_brings_back()
  test_combat_end_does_not_focus_the_text_box()
  test_combat_end_leaves_a_whisper_on_another_tab_unread()
  test_combat_end_leaves_a_whisper_under_an_addon_page_unread()
  test_closing_settings_on_a_tab_with_no_chat_open_leaves_the_whisper_unread()
  test_closing_an_addon_page_on_a_tab_with_no_chat_open_leaves_the_whisper_unread()
  test_turning_nearby_off_on_its_tab_leaves_the_last_whisper_unread()
  test_turning_group_chats_off_on_their_tab_leaves_the_last_whisper_unread()
  test_turning_requests_off_on_their_tab_leaves_the_last_whisper_unread()
end
