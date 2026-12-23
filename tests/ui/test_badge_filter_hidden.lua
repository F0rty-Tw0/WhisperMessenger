local BadgeFilter = require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")

-- Chats whose type is switched off add nothing to any counter.
return function()
  local contacts = {
    { channel = "WOW", unreadCount = 2 },
    { channel = "WOW", unreadCount = 5, unreadHidden = true },
    { channel = "PARTY", unreadCount = 3 },
    { channel = "GUILD", unreadCount = 4, unreadHidden = true },
    { channel = "CHANNEL", inChannelsTab = true, unreadCount = 1 },
    { channel = "CHANNEL", inChannelsTab = true, unreadCount = 6, unreadHidden = true },
  }

  -- test_hidden_whisper_is_excluded
  assert(BadgeFilter.SumWhisperUnread(contacts) == 2, "got " .. BadgeFilter.SumWhisperUnread(contacts))

  -- test_hidden_group_is_excluded
  assert(BadgeFilter.SumGroupUnread(contacts) == 3, "got " .. BadgeFilter.SumGroupUnread(contacts))

  -- test_hidden_channel_is_excluded
  assert(BadgeFilter.SumChannelUnread(contacts) == 1, "got " .. BadgeFilter.SumChannelUnread(contacts))

  -- test_jump_to_unread_skips_a_hidden_chat
  assert(BadgeFilter.BadgeUnread(contacts[2]) == 0, "a hidden count is 0 to jump to unread")
end
