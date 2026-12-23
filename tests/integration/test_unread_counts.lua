local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local TabParts = require("tests.helpers.tab_toggle_parts")
local Rig = require("tests.helpers.unread_counts_rig")

-- The "Unread counts" rows, clicked in the real settings window, with lines
-- through the real event router and clicks on the real widget icon.

local GUILD_KEY = Rig.GUILD_KEY
local WHISPERS_ROW = "Whispers"
local GUILD_ROW = "Guild"
local HIDDEN, LIST, WIDGET = 1, 2, 3

local run = Rig.Run
local receive = Rig.Receive
local guildLine = Rig.GuildLine
local clickIcon = Rig.ClickIcon

local function openSettingsPage(runtime, page)
  runtime.window.setOptionsVisible(true)
  FindUI.click(FindUI.byLabel(runtime.window.optionsPanel, page))
end

-- Looks inside the table: other settings pages have a "Whispers" too.
local function choiceButtons(runtime, rowLabel)
  local unreadTable = FindUI.byLabel(runtime.window.optionsPanel, "Unread counts").parent
  return FindUI.selectorButtons(unreadTable, rowLabel)
end

local function choose(runtime, rowLabel, choice)
  openSettingsPage(runtime, "Notifications")
  FindUI.click(choiceButtons(runtime, rowLabel)[choice])
end

-- Opens the messenger, picks a choice in its settings and closes both.
local function chooseThenClose(runtime, rowLabel, choice)
  runtime.toggle()
  choose(runtime, rowLabel, choice)
  runtime.window.setOptionsVisible(false)
  runtime.toggle()
  assert(not runtime.isWindowVisible(), "the messenger should be closed")
end

-- Reads the two whispers the runtime boots with, so only group lines count.
local function readWhispers(runtime)
  runtime.store.conversations[CompactRuntime.KEY].unreadCount = 0
  runtime.refreshWindow()
end

local function iconNumber(runtime)
  return runtime.icon.badge.shown and runtime.icon.badgeLabel.text or nil
end

local function guildBadge(runtime)
  for _, row in ipairs(runtime.window.contacts.rows) do
    if row.item and row.item.conversationKey == GUILD_KEY then
      return row.unreadBadge
    end
  end
  error("no guild row")
end

local function tabNumber(segment)
  return segment.badge.shown and TabParts.badgeLabel(segment.badge).text or nil
end

local function groupsTabNumber(runtime)
  return tabNumber(TabParts.groups(runtime.window.tabToggle))
end

local function whispersTabNumber(runtime)
  return tabNumber(TabParts.whispers(runtime.window.tabToggle))
end

-- Opens the messenger on the Groups tab with one unread guild line.
local function openWithGuildLine(runtime)
  runtime.toggle()
  guildLine(runtime)
  runtime.window.setTabMode("groups")
  runtime.refreshWindow()
end

local function test_choosing_the_widget_counts_a_closed_guild_line()
  run({}, function(runtime)
    readWhispers(runtime)
    chooseThenClose(runtime, GUILD_ROW, WIDGET)
    assert(iconNumber(runtime) == nil, "nothing waits yet")

    guildLine(runtime)
    assert(iconNumber(runtime) == "1", "counted while closed")
  end)
end

local function test_a_click_lands_on_the_guild_chat()
  for _, compact in ipairs({ false, true }) do
    run({ compactLayout = compact }, function(runtime)
      readWhispers(runtime)
      chooseThenClose(runtime, GUILD_ROW, WIDGET)
      guildLine(runtime)

      clickIcon(runtime)
      assert(runtime.isWindowVisible(), "the messenger opens")
      assert(runtime.window.getTabMode() == "groups" and runtime.activeConversationKey == GUILD_KEY, "on the guild chat")
      assert(iconNumber(runtime) == nil, "read, so the number is gone")
    end)
  end
end

local function findChat(runtime, channel)
  for key, conversation in pairs(runtime.store.conversations) do
    if conversation.channel == channel then
      return key, conversation
    end
  end
  error("no " .. channel .. " chat")
end

-- Closed on the Groups tab, or on Whispers with the party chat as the one the
-- Groups tab would come back to.
local function test_a_click_leaves_the_party_chat_that_was_open_last_unread()
  for _, lastTab in ipairs({ "groups", "whispers" }) do
    run({ unreadCountGuild = "widget" }, function(runtime)
      readWhispers(runtime)
      receive(runtime, "CHAT_MSG_PARTY", "ready?")
      local partyKey, party = findChat(runtime, "PARTY")
      runtime.toggle()
      runtime.window.setTabMode("groups")
      assert(runtime.window.selectConversation(partyKey) and party.unreadCount == 0, "the party chat is open and read")
      runtime.window.setTabMode(lastTab)
      runtime.toggle()

      receive(runtime, "CHAT_MSG_PARTY", "pull in 5")
      assert(iconNumber(runtime) == nil, "party stays on the chat list")
      guildLine(runtime)
      assert(iconNumber(runtime) == "1", "only the guild line counts")

      clickIcon(runtime)
      assert(runtime.activeConversationKey == GUILD_KEY, lastTab .. ": on the guild chat")
      assert(runtime.store.conversations[GUILD_KEY].unreadCount == 0, lastTab .. ": the guild chat is read")
      assert(party.unreadCount == 1, lastTab .. ": the party line stays unread, got " .. party.unreadCount)
      assert(groupsTabNumber(runtime) == "1", lastTab .. ": the Groups tab still counts it")
    end)
  end
end

local function test_the_default_leaves_the_icon_alone()
  run({}, function(runtime)
    readWhispers(runtime)
    guildLine(runtime)
    assert(iconNumber(runtime) == nil, "guild shows in the chat list only")

    runtime.toggle()
    assert(groupsTabNumber(runtime) == "1", "the Groups tab counts it")
  end)
end

local function test_moving_guild_back_to_the_list_clears_the_icon_at_once_and_keeps_the_tab_number()
  run({ unreadCountGuild = "widget" }, function(runtime)
    readWhispers(runtime)
    openWithGuildLine(runtime)
    assert(iconNumber(runtime) == "1", "starts on the icon")

    choose(runtime, GUILD_ROW, LIST)
    assert(iconNumber(runtime) == nil, "off the icon at once")
    assert(groupsTabNumber(runtime) == "1", "still on the Groups tab")
  end)
end

local function test_hiding_guild_clears_row_and_tab_and_a_mention_still_shows()
  run({}, function(runtime)
    openWithGuildLine(runtime)
    assert(guildBadge(runtime).frame.shown == true, "starts shown")
    assert(groupsTabNumber(runtime) == "1", "the Groups tab counts it")

    choose(runtime, GUILD_ROW, HIDDEN)
    assert(guildBadge(runtime).frame.shown == false, "hidden at once")
    assert(groupsTabNumber(runtime) == nil, "the Groups tab number goes too")
    assert(runtime.store.conversations[GUILD_KEY].unreadCount == 1, "still tracked")

    runtime.store.conversations[GUILD_KEY].hasUnreadMention = true
    runtime.refreshWindow()
    local badge = guildBadge(runtime)
    assert(badge.frame.shown == true and badge.label.text == "@", "a mention breaks through")
  end)
end

local function test_whispers_on_chat_list_leave_the_icon_and_keep_the_tab_number()
  run({ unreadCountWhispers = "list" }, function(runtime)
    runtime.refreshWindow()
    assert(iconNumber(runtime) == nil, "2 unread whispers, no number on the icon")

    runtime.toggle()
    runtime.window.setTabMode("groups")
    runtime.store.conversations[CompactRuntime.KEY].unreadCount = 2
    runtime.refreshWindow()
    assert(whispersTabNumber(runtime) == "2", "the Whispers tab counts them")
    assert(iconNumber(runtime) == nil, "still no number on the icon")
  end)
end

local function test_flipping_whispers_while_the_messenger_is_closed_updates_the_icon_at_once()
  run({}, function(runtime)
    runtime.toggle()
    openSettingsPage(runtime, "Notifications")
    runtime.toggle()
    assert(not runtime.isWindowVisible(), "messenger closed, settings still open")
    runtime.store.conversations[CompactRuntime.KEY].unreadCount = 2
    runtime.refreshWindow()
    assert(iconNumber(runtime) == "2", "starts shown")

    local buttons = choiceButtons(runtime, WHISPERS_ROW)
    FindUI.click(buttons[LIST])
    assert(iconNumber(runtime) == nil, "cleared at once")
    FindUI.click(buttons[WIDGET])
    assert(iconNumber(runtime) == "2", "back at once")
  end)
end

local function test_show_group_chats_off_takes_guild_off_the_icon()
  run({ unreadCountGuild = "widget" }, function(runtime)
    readWhispers(runtime)
    openWithGuildLine(runtime)
    assert(iconNumber(runtime) == "1", "starts on the icon")

    openSettingsPage(runtime, "Chats")
    FindUI.click(FindUI.toggle(runtime.window.optionsPanel, "Show group chats"))
    assert(iconNumber(runtime) == nil, "no Groups tab to read it on, so no number")
  end)
end

return function()
  test_choosing_the_widget_counts_a_closed_guild_line()
  test_a_click_lands_on_the_guild_chat()
  test_a_click_leaves_the_party_chat_that_was_open_last_unread()
  test_the_default_leaves_the_icon_alone()
  test_moving_guild_back_to_the_list_clears_the_icon_at_once_and_keeps_the_tab_number()
  test_hiding_guild_clears_row_and_tab_and_a_mention_still_shows()
  test_whispers_on_chat_list_leave_the_icon_and_keep_the_tab_number()
  test_flipping_whispers_while_the_messenger_is_closed_updates_the_icon_at_once()
  test_show_group_chats_off_takes_guild_off_the_icon()
end
