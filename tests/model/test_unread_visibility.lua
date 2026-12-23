local UnreadVisibility = require("WhisperMessenger.Model.UnreadVisibility")

local KEYS = {
  WHISPER = "unreadCountWhispers",
  BN_WHISPER = "unreadCountWhispers",
  WOW = "unreadCountWhispers",
  BN = "unreadCountWhispers",
  GUILD = "unreadCountGuild",
  OFFICER = "unreadCountGuild",
  PARTY = "unreadCountGroups",
  RAID = "unreadCountGroups",
  INSTANCE_CHAT = "unreadCountGroups",
  BN_CONVERSATION = "unreadCountGroups",
  COMMUNITY = "unreadCountCommunities",
}

local HIDDEN = { unreadCountGuild = "hidden" }

return function()
  -- test_each_channel_follows_its_key
  for channel, key in pairs(KEYS) do
    assert(UnreadVisibility.SettingKey(channel) == key, channel .. " follows " .. key)
  end
  assert(UnreadVisibility.SettingKey(nil) == "unreadCountWhispers", "no channel counts as a whisper")

  -- test_defaults_put_only_whispers_on_the_icons
  assert(UnreadVisibility.Choice("WOW", {}) == "widget" and UnreadVisibility.Choice("BN", nil) == "widget", "whispers")
  for _, channel in ipairs({ "GUILD", "OFFICER", "PARTY", "RAID", "INSTANCE_CHAT", "BN_CONVERSATION", "COMMUNITY" }) do
    assert(UnreadVisibility.Choice(channel, {}) == "list", channel)
  end

  -- test_each_type_follows_its_own_key
  assert(UnreadVisibility.Choice("OFFICER", { unreadCountGuild = "widget" }) == "widget", "officer follows guild")
  assert(UnreadVisibility.Choice("PARTY", { unreadCountGuild = "widget" }) == "list", "party does not")

  -- test_broken_values_mean_the_default
  for _, bad in ipairs({ true, false, "", "on", 1, {} }) do
    assert(UnreadVisibility.Choice("WOW", { unreadCountWhispers = bad }) == "widget", tostring(bad))
    assert(UnreadVisibility.Choice("GUILD", { unreadCountGuild = bad }) == "list", tostring(bad))
  end

  -- test_channel_chats_have_no_choice
  assert(UnreadVisibility.SettingKey("CHANNEL") == nil and UnreadVisibility.Choice("CHANNEL", {}) == "list", "list, never the icons")

  -- test_only_hidden_hides_and_a_mention_breaks_through
  assert(UnreadVisibility.IsHidden({ channel = "GUILD" }, HIDDEN) == true, "hidden")
  assert(UnreadVisibility.IsHidden({ channel = "GUILD", hasUnreadMention = true }, HIDDEN) == false, "a mention shows")
  assert(UnreadVisibility.IsHidden({ channel = "GUILD" }, { unreadCountGuild = "list" }) == false, "list shows")
  assert(UnreadVisibility.IsHidden({ channel = "GUILD" }, nil) == false, "no settings means shown")
  assert(UnreadVisibility.IsHidden({ channel = "WOW" }, { unreadCountWhispers = "hidden" }, true) == false, "requests keep their counter")

  -- test_counts_on_icons_needs_the_third_choice
  assert(UnreadVisibility.CountsOnIcons({ channel = "GUILD" }, { unreadCountGuild = "widget" }) == true, "widget")
  assert(UnreadVisibility.CountsOnIcons({ channel = "GUILD", hasUnreadMention = true }, HIDDEN) == false, "a mention is no ticket")
  assert(UnreadVisibility.CountsOnIcons({ channel = "GUILD", hasUnreadMention = true }, {}) == false, "nor in the list")

  -- test_group_chats_switched_off_leave_the_icons
  local groupsOff = { unreadCountGuild = "widget", showGroupChats = false }
  assert(UnreadVisibility.CountsOnIcons({ channel = "GUILD" }, groupsOff) == false, "no Groups tab to read it on")
  assert(UnreadVisibility.CountsOnIcons({ channel = "WOW" }, groupsOff) == true, "whispers stay")
end
