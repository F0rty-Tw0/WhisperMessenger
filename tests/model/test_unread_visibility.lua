local UnreadVisibility = require("WhisperMessenger.Model.UnreadVisibility")

local KEYS = {
  WHISPER = "showUnreadWhispers",
  BN_WHISPER = "showUnreadWhispers",
  WOW = "showUnreadWhispers",
  BN = "showUnreadWhispers",
  GUILD = "showUnreadGuild",
  OFFICER = "showUnreadGuild",
  PARTY = "showUnreadGroups",
  RAID = "showUnreadGroups",
  INSTANCE_CHAT = "showUnreadGroups",
  BN_CONVERSATION = "showUnreadGroups",
  COMMUNITY = "showUnreadCommunities",
}

local ALL_OFF = {
  showUnreadWhispers = false,
  showUnreadGuild = false,
  showUnreadGroups = false,
  showUnreadCommunities = false,
}

return function()
  local guild = { channel = "GUILD", unreadCount = 3 }

  -- test_each_channel_follows_its_switch
  for channel, key in pairs(KEYS) do
    assert(UnreadVisibility.SettingKey(channel) == key, channel .. " follows " .. key)
  end
  assert(UnreadVisibility.SettingKey(nil) == "showUnreadWhispers", "no channel counts as a whisper")

  -- test_a_channel_chat_has_no_switch
  assert(UnreadVisibility.SettingKey("CHANNEL") == nil, "channel lines count only when they name the player")
  assert(UnreadVisibility.IsHidden({ channel = "CHANNEL", unreadCount = 1 }, ALL_OFF, false) == false, "channel chats stay shown")

  -- test_switched_off_type_is_hidden
  assert(UnreadVisibility.IsHidden(guild, { showUnreadGuild = false }, false) == true, "guild off hides guild")
  assert(UnreadVisibility.IsHidden({ unreadCount = 1 }, { showUnreadWhispers = false }, false) == true, "whispers off hides a legacy chat")

  -- test_other_switches_do_not_hide_it
  local othersOff = { showUnreadWhispers = false, showUnreadGroups = false, showUnreadCommunities = false }
  assert(UnreadVisibility.IsHidden(guild, othersOff, false) == false, "only the guild switch hides guild")

  -- test_unset_and_true_mean_shown
  assert(UnreadVisibility.IsHidden(guild, {}, false) == false, "unset means shown")
  assert(UnreadVisibility.IsHidden(guild, { showUnreadGuild = true }, false) == false, "true means shown")

  -- test_missing_settings_mean_shown
  assert(UnreadVisibility.IsHidden(guild, nil, false) == false, "no settings means shown")

  -- test_a_mention_breaks_through
  assert(UnreadVisibility.IsHidden({ channel = "GUILD", hasUnreadMention = true }, ALL_OFF, false) == false, "a mention always shows")

  -- test_a_message_request_is_never_hidden
  assert(UnreadVisibility.IsHidden({ channel = "WHISPER" }, ALL_OFF, true) == false, "requests keep their own counter")
end
