local GuildPreview = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildPreview")

local KEY = "guild::knights"
local ON = { widgetPreviewGuild = true }

local function line(text, sentAt, fields)
  local message = {
    kind = "user",
    direction = "in",
    channel = "GUILD",
    text = text,
    playerName = "Jaina-Area52",
    classTag = "MAGE",
    sentAt = sentAt,
    lineID = sentAt * 10,
  }
  for key, value in pairs(fields or {}) do
    message[key] = value
  end
  return message
end

local function world(messages, fields)
  local conversation = { channel = "GUILD", classTag = "PRIEST", unreadCount = #messages, messages = messages }
  for key, value in pairs(fields or {}) do
    conversation[key] = value
  end
  return { localProfileId = "me", store = { conversations = { [KEY] = conversation } } }
end

local function text(runtime, settings, includeQuiet)
  local candidate = GuildPreview.Candidate(runtime, settings, includeQuiet)
  return candidate and candidate.messageText
end

local function on(overrides)
  local settings = { widgetPreviewGuild = true }
  for key, value in pairs(overrides) do
    settings[key] = value
  end
  return settings
end

local function runCases()
  -- test_the_switch_is_on_only_when_set_to_true
  assert(GuildPreview.IsOn(ON) == true, "on")
  assert(GuildPreview.IsOn({}) == false and GuildPreview.IsOn(nil) == false, "unset means off")

  -- test_a_missing_runtime_or_store_has_no_guild
  assert(GuildPreview.LiveKey(nil) == nil and GuildPreview.LiveKey({}) == nil, "no key")
  assert(GuildPreview.Candidate(nil, ON) == nil and GuildPreview.Candidate({}, ON, true) == nil, "no candidate")

  -- test_a_guild_without_a_chat_has_no_candidate
  assert(GuildPreview.Candidate({ localProfileId = "me", store = { conversations = {} } }, ON) == nil, "no guild line yet")

  -- test_the_candidate_describes_its_line_not_the_chat
  local candidate = GuildPreview.Candidate(world({ line("Raid at eight", 5) }), ON)
  local expected = {
    sentAt = 5,
    lineID = 50,
    conversationKey = KEY,
    senderName = "Jaina-Area52 (Guild)",
    messageText = "Raid at eight",
    classTag = "MAGE",
    channel = "GUILD",
  }
  for key, value in pairs(expected) do
    assert(candidate[key] == value, key .. ": expected " .. tostring(value) .. ", got " .. tostring(candidate[key]))
  end

  -- test_status_and_own_lines_are_skipped
  local mixed = { line("Theirs", 1), line("Mine", 2, { direction = "out" }), line("Offline", 3, { kind = "system" }) }
  assert(text(world(mixed), ON) == "Theirs", "only incoming player lines")
  assert(text(world({ mixed[2], mixed[3] }), ON) == nil, "none of them alone")

  -- test_a_line_without_text_or_sender_shows_nothing
  assert(text(world({ line("", 1) }), ON) == nil, "no text")
  assert(text(world({ line("Ghost", 1, { playerName = "" }) }), ON) == nil, "no sender")

  -- test_a_read_chat_is_no_candidate
  assert(text(world({ line("Read", 1) }, { unreadCount = 0 }), ON) == nil, "read")

  -- test_each_setting_that_hides_the_card
  local plain = world({ line("Raid at eight", 1) })
  for key, value in pairs({
    widgetPreviewGuild = false,
    showWidgetMessagePreview = false,
    showGroupChats = false,
    unreadCountGuild = "hidden",
  }) do
    assert(text(plain, on({ [key] = value })) == nil, key .. " hides the card")
    assert(text(plain, on({ [key] = value }), true) == "Raid at eight", key .. " still counts for a dismissal")
  end

  -- test_a_mention_shows_with_hidden_counts
  local mention = world({ line("Arthas?", 1, { mention = true }) }, { hasUnreadMention = true })
  assert(text(mention, on({ unreadCountGuild = "hidden" })) == "Arthas?", "a mention breaks through")

  -- test_a_muted_chat_shows_its_newest_unread_mention
  local lines = {
    line("Old mention", 1, { mention = true }),
    line("First", 2, { mention = true }),
    line("Second", 3, { mention = true }),
    line("Mine", 4, { direction = "out" }),
    line("Ordinary", 5),
  }
  assert(text(world(lines, { muted = true, unreadCount = 3 }), ON) == "Second", "newest unread mention")
  assert(text(world(lines, { muted = true, unreadCount = 1 }), ON) == nil, "a read mention does not count")
  assert(text(world(lines, { muted = true, unreadCount = 1 }), ON, true) == "Ordinary", "a dismissal covers the newest line")

  -- test_a_dismissal_covers_a_read_chat
  assert(text(world({ line("Read", 1) }, { unreadCount = 0 }), nil, true) == "Read", "whatever the unread count")

  -- test_a_closed_messenger_refreshes_for_the_live_guild_only_while_it_can_show
  local accepts = GuildPreview.RefreshesWhileClosed
  assert(accepts(plain, KEY, ON) == true, "the live guild")
  assert(accepts(plain, "guild::raiders", ON) == false, "another guild")
  assert(accepts(plain, KEY, {}) == false and accepts(plain, KEY, on({ showWidgetMessagePreview = false })) == false, "switched off")
end

return function()
  local savedInfo = rawget(_G, "GetGuildInfo")
  ---@type string?
  local guildName = "Knights"
  rawset(_G, "GetGuildInfo", function()
    return guildName
  end)

  local ok, err = pcall(runCases)

  -- test_without_a_guild_name_only_this_logins_pending_chat_counts
  guildName = nil
  local unnamed = { localProfileId = "me", store = { conversations = {}, pendingGuildKey = nil } }
  local withoutPending = GuildPreview.LiveKey(unnamed)
  unnamed.store.pendingGuildKey = "guild::me::pending1"
  local withPending = GuildPreview.LiveKey(unnamed)

  rawset(_G, "GetGuildInfo", savedInfo)
  assert(ok, err)
  assert(withoutPending == nil, "no name and no pending chat, got " .. tostring(withoutPending))
  assert(withPending == "guild::me::pending1", "the pending chat, got " .. tostring(withPending))
end
