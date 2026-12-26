local BadgeFilter = require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")

local function guild(extra)
  local contact = { channel = "GUILD", conversationKey = "g", unreadCount = 3, countsOnIcons = true }
  for key, value in pairs(extra or {}) do
    contact[key] = value
  end
  return contact
end

-- What the widget and minimap badges count.
return function()
  -- test_icon_unread_rules
  assert(BadgeFilter.IconUnread(guild()) == 3, "counts")
  assert(BadgeFilter.IconUnread(guild({ countsOnIcons = false })) == 0, "not chosen")
  assert(BadgeFilter.IconUnread(guild({ muted = true })) == 0, "muted")
  assert(BadgeFilter.IconUnread(guild({ muted = true, hasUnreadMention = true })) == 3, "a mention breaks through mute")
  assert(BadgeFilter.IconUnread(guild({ leftGroup = true })) == 0, "a group the player left")
  assert(BadgeFilter.IconUnread(guild({ ownerProfileId = "other-realm" })) == 0, "another character's")
  assert(BadgeFilter.IconUnread({ channel = "WOW", unreadCount = 2, countsOnIcons = true, isRequest = true }) == 0, "a request")

  local contacts = {
    { channel = "WOW", unreadCount = 2, countsOnIcons = true },
    { channel = "BN", unreadCount = 1, countsOnIcons = true },
    guild(),
    { channel = "COMMUNITY", unreadCount = 4, countsOnIcons = true },
    { channel = "PARTY", unreadCount = 9 },
  }

  -- test_sums_split_whispers_and_groups
  assert(BadgeFilter.SumIconWhispers(contacts) == 3, "got " .. BadgeFilter.SumIconWhispers(contacts))
  assert(BadgeFilter.SumIconGroups(contacts) == 7, "got " .. BadgeFilter.SumIconGroups(contacts))

  -- test_tab_sums_ignore_the_choice
  assert(BadgeFilter.SumWhisperUnread(contacts) == 3, "got " .. BadgeFilter.SumWhisperUnread(contacts))
  assert(BadgeFilter.SumGroupUnread(contacts) == 16, "got " .. BadgeFilter.SumGroupUnread(contacts))

  -- test_first_icon_group_key_is_the_first_waiting_one
  local waiting = {
    guild({ conversationKey = "a", unreadCount = 0 }),
    guild({ conversationKey = "left", channel = "PARTY", unreadCount = 5, leftGroup = true }),
    guild({ conversationKey = "muted", channel = "COMMUNITY", unreadCount = 2, muted = true }),
    guild({ conversationKey = "b", unreadCount = 1 }),
    guild({ conversationKey = "c", channel = "PARTY", unreadCount = 9 }),
  }
  assert(BadgeFilter.FirstIconGroupKey(waiting) == "b", "got " .. tostring(BadgeFilter.FirstIconGroupKey(waiting)))
  assert(BadgeFilter.FirstIconGroupKey({}) == nil, "nothing waits")

  -- test_first_icon_group_key_skips_whispers
  assert(BadgeFilter.FirstIconGroupKey({ contacts[1], guild() }) == "g", "a whisper is not a group chat")

  -- test_first_icon_whisper_skips_groups_and_whispers_that_do_not_count
  local whisper = { channel = "BN", conversationKey = "bn::jaina", unreadCount = 1, countsOnIcons = true }
  local mixed = {
    guild(),
    { channel = "WOW", unreadCount = 3, countsOnIcons = false },
    { channel = "WOW", unreadCount = 2, countsOnIcons = true, muted = true },
    whisper,
    { channel = "WOW", conversationKey = "wow::arthas", unreadCount = 4, countsOnIcons = true },
  }
  assert(BadgeFilter.FirstIconWhisper(mixed) == whisper, "open the first counted whisper in list order")
end
