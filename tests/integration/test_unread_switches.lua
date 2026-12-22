local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local TabParts = require("tests.helpers.tab_toggle_parts")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")

-- The "Show unread counts for ..." switches, flipped in the real settings window.

local GUILD_KEY = "guild::knights"

local function openNotifications(runtime)
  runtime.window.setOptionsVisible(true)
  FindUI.click(FindUI.byLabel(runtime.window.optionsPanel, "Notifications"))
end

local function clickSwitch(runtime, label)
  FindUI.click(FindUI.toggle(runtime.window.optionsPanel, label))
end

-- Opens the messenger on the Groups tab with one unread guild line.
local function openWithGuildLine(runtime)
  runtime.toggle()
  EventBridge.RouteGroupEvent(runtime, "CHAT_MSG_GUILD", "hi", "Jaina-Area52", "", "", "", "", 0, 0, "", 0, 1, "Player-1-JAINA")
  runtime.window.setTabMode("groups")
  runtime.refreshWindow()
end

local function guildBadge(runtime)
  for _, row in ipairs(runtime.window.contacts.rows) do
    if row.item and row.item.conversationKey == GUILD_KEY then
      return row.unreadBadge
    end
  end
  error("no guild row")
end

local function groupsTabBadge(runtime)
  return TabParts.groups(runtime.window.tabToggle).badge
end

local function run(settings, body)
  settings.compactLayout = false
  CompactRuntime.Run(settings, body)
end

return function()
  local savedGetGuildInfo = rawget(_G, "GetGuildInfo")
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)

  -- test_switching_guild_off_and_on_updates_the_open_list
  run({}, function(runtime)
    openWithGuildLine(runtime)
    assert(guildBadge(runtime).frame.shown == true, "starts shown")
    assert(groupsTabBadge(runtime).shown == true, "the Groups tab counts it")
    openNotifications(runtime)

    clickSwitch(runtime, "Show unread counts for guild")
    assert(guildBadge(runtime).frame.shown == false, "hidden at once")
    assert(groupsTabBadge(runtime).shown == false, "the Groups tab number goes too")
    assert(runtime.store.conversations[GUILD_KEY].unreadCount == 1, "still tracked")

    clickSwitch(runtime, "Show unread counts for guild")
    local badge = guildBadge(runtime)
    assert(badge.frame.shown == true and badge.label.text == "1", "back at once")
    assert(groupsTabBadge(runtime).shown == true, "the Groups tab number returns")
  end)

  -- test_a_mention_shows_while_guild_is_off
  run({ showUnreadGuild = false }, function(runtime)
    openWithGuildLine(runtime)
    assert(guildBadge(runtime).frame.shown == false, "hidden without a mention")

    runtime.store.conversations[GUILD_KEY].hasUnreadMention = true
    runtime.refreshWindow()
    local badge = guildBadge(runtime)
    assert(badge.frame.shown == true and badge.label.text == "@", "a mention breaks through")
  end)

  -- test_whispers_off_keeps_the_widget_badge_away
  run({ showUnreadWhispers = false }, function(runtime)
    runtime.refreshWindow()
    assert(runtime.icon.badge.shown == false, "2 unread whispers, no number on the widget")
  end)

  -- test_flipping_whispers_off_while_closed_clears_the_widget
  run({}, function(runtime)
    runtime.toggle()
    openNotifications(runtime)
    runtime.toggle()
    assert(not runtime.isWindowVisible(), "messenger closed, settings still open")
    runtime.store.conversations[CompactRuntime.KEY].unreadCount = 2
    runtime.refreshWindow()
    assert(runtime.icon.badge.shown == true, "starts shown")

    clickSwitch(runtime, "Show unread counts for whispers")
    assert(runtime.icon.badge.shown == false, "cleared at once")
  end)

  rawset(_G, "GetGuildInfo", savedGetGuildInfo)
end
