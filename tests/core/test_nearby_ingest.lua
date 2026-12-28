local ChannelMessageStore = require("WhisperMessenger.Model.ChannelMessageStore")
local ConditionalFilters = require("WhisperMessenger.Core.Bootstrap.ChatFilters.ConditionalFilters")
local IgnoreList = require("WhisperMessenger.Model.Filters.IgnoreList")
local KeywordRules = require("WhisperMessenger.Model.Filters.KeywordRules")
local Localization = require("WhisperMessenger.Locale.Localization")
local NearbyIngest = require("WhisperMessenger.Core.Ingest.NearbyIngest")
local SentHistory = require("WhisperMessenger.Model.SentHistory")
local Store = require("WhisperMessenger.Model.ConversationStore")

-- Says and yells of players become lines of the character's Nearby chat.
local OWN_KEY = "channel::arthas-area52::nearby"
local SELF_GUID = "Player-1-SELF"

local nextLineID = 9300

local function newState()
  return {
    localProfileId = "arthas-area52",
    localPlayerGuid = SELF_GUID,
    store = Store.New({ maxMessagesPerConversation = 50 }),
    channelMessageStore = ChannelMessageStore.New(),
    accountState = {
      settings = { enabledChannels = { nearby = true } },
      filters = { ignored = {}, rules = {} },
    },
    collapseIndex = {},
    now = function()
      return 100
    end,
  }
end

local function line(text, fields)
  nextLineID = nextLineID + 1
  local payload = {
    text = text,
    playerName = "Jaina-Proudmoore",
    languageName = "",
    lineID = nextLineID,
    guid = "Player-1-JAINA",
  }
  for name, value in pairs(fields or {}) do
    payload[name] = value
  end
  return payload
end

local function say(state, text, fields)
  return NearbyIngest.HandleEvent(state, "CHAT_MSG_SAY", line(text, fields))
end

local function ownRow(state)
  return assert(state.store.conversations[OWN_KEY], "the line made the Nearby row")
end

-- The stored text of a say in languageName while the game's own language
-- function is languageApi (nil: this client has none).
local function storedText(languageName, languageApi)
  local saved = rawget(_G, "GetAlternativeDefaultLanguage")
  rawset(_G, "GetAlternativeDefaultLanguage", languageApi)
  local state = newState()
  local ok, err = pcall(say, state, "zug Arthas", { languageName = languageName })
  rawset(_G, "GetAlternativeDefaultLanguage", saved)
  assert(ok, err)
  local message = ownRow(state).messages[1]
  return message.text, message
end

local function returning(value)
  return function()
    return value
  end
end

-- Stands in for the game's secret check, which plain Lua does not have.
local function isSecretWord(value)
  return value == "secret"
end

local function runTests()
  Localization.Configure({ language = "enUS" })

  -- test_a_say_is_stored_in_the_own_row
  do
    local state = newState()
    local handled, conversation, meta = say(state, "hello there")
    local row = ownRow(state)
    assert(handled == true and conversation == row, "handled, and the row returned")
    assert(meta == nil, "nothing to alert for")
    assert(#row.messages == 1, "one message")
    assert(row.messages[1].text == "hello there", "text kept")
    assert(row.messages[1].speech == "SAY", "marked as a say")
    assert(row.messages[1].channel == "CHANNEL", "a channel line")
    assert(row.messages[1].direction == "in", "from another player")
    assert(row.unreadCount == 0, "not unread")
  end

  -- test_a_yell_is_marked_and_keeps_the_chat_type
  do
    local state = newState()
    NearbyIngest.HandleEvent(state, "CHAT_MSG_YELL", line("HELP"))
    local row = ownRow(state)
    assert(row.messages[1].speech == "YELL", "marked as a yell")
    assert(row.channel == "CHANNEL", "still a channel chat")
    assert(row.displayName == "Nearby", "named Nearby, got " .. tostring(row.displayName))
  end

  -- test_other_events_are_not_handled
  do
    local state = newState()
    assert(NearbyIngest.HandleEvent(state, "CHAT_MSG_EMOTE", line("waves")) == false, "an emote is not speech")
    assert(next(state.store.conversations) == nil, "nothing stored")
  end

  -- test_the_players_name_counts_as_unread
  do
    local state = newState()
    local _, _, meta = say(state, "hey Arthas")
    local row = ownRow(state)
    assert(row.unreadCount == 1 and row.hasUnreadMention == true, "one unread mention")
    assert(meta and meta.mention == true, "the caller can alert")
  end

  -- test_the_players_name_in_the_open_chat_is_read
  do
    local state = newState()
    state.isConversationOpen = function(key)
      return key == OWN_KEY
    end
    local _, _, meta = say(state, "hey Arthas")
    assert(ownRow(state).unreadCount == 0, "the player is looking at it")
    assert(meta and meta.mention == true, "the alert still fires")
  end

  -- test_a_line_recreates_a_removed_row
  do
    local state = newState()
    say(state, "first")
    Store.Remove(state.store, OWN_KEY)
    say(state, "second")
    local row = ownRow(state)
    assert(#row.messages == 1, "a fresh row")
    assert(row.displayName == "Nearby", "named")
    assert(row.ownerProfileId == "arthas-area52", "owned")
    assert(row.conversationKey == OWN_KEY, "keyed")
  end

  -- test_repeated_lines_stay_separate
  do
    local state = newState()
    say(state, "yes")
    say(state, "yes")
    local messages = ownRow(state).messages
    assert(#messages == 2, "two rows, got " .. #messages)
    assert(messages[1].repeatCount == nil and messages[2].repeatCount == nil, "no repeat counter")
  end

  -- test_own_lines_are_outgoing
  do
    local state = newState()
    local _, _, meta = say(state, "I am Arthas", { playerName = "Arthas-Area52", guid = SELF_GUID })
    local row = ownRow(state)
    assert(row.messages[1].direction == "out", "sent by the player")
    assert(row.messages[1].speech == "SAY", "still marked as a say")
    assert(row.unreadCount == 0 and meta == nil, "never unread, never an alert")
  end

  -- test_ignored_players_are_hidden
  do
    local state = newState()
    assert(IgnoreList.Add(state.accountState.filters, "Jaina-Proudmoore", { now = 100 }), "ignored")
    say(state, "hello")
    assert(state.store.conversations[OWN_KEY] == nil, "nothing stored")
  end

  -- test_keyword_rules_hide_says_and_yells
  do
    local state = newState()
    KeywordRules.Add(state.accountState.filters, "boost")
    say(state, "cheap boost here")
    NearbyIngest.HandleEvent(state, "CHAT_MSG_YELL", line("cheap BOOST here"))
    assert(state.store.conversations[OWN_KEY] == nil, "nothing stored")
    say(state, "hello")
    assert(#ownRow(state).messages == 1, "a clean say is stored")
  end

  -- test_a_line_hidden_in_both_chats_counts_once
  do
    local state = newState()
    local rule = assert(KeywordRules.Add(state.accountState.filters, "boost"))
    local payload = line("cheap boost here")
    local text, name, id, guid = payload.text, payload.playerName, payload.lineID, payload.guid
    NearbyIngest.HandleEvent(state, "CHAT_MSG_YELL", payload)
    local gameChat = ConditionalFilters.New(state)
    assert(gameChat.Speech({}, "CHAT_MSG_YELL", text, name, "", "", "", "", 0, 0, "", 0, id, guid) == true, "hidden in the game's chat")
    assert(rule.blocked == 1, "one line, one count, got " .. rule.blocked)
  end

  -- test_secret_text_is_dropped
  do
    local state = newState()
    local realDetect = NearbyIngest._isSecretString
    NearbyIngest._isSecretString = isSecretWord
    local handled = say(state, "secret")
    NearbyIngest._isSecretString = realDetect
    assert(handled == false, "not handled")
    assert(state.store.conversations[OWN_KEY] == nil, "nothing stored")
  end

  -- test_a_secret_language_name_is_never_read
  do
    local realDetect = NearbyIngest._isSecretString
    NearbyIngest._isSecretString = isSecretWord
    local ok, text = pcall(storedText, "secret", returning("Common"))
    NearbyIngest._isSecretString = realDetect
    assert(ok, text)
    assert(text == "zug Arthas", "no tag from a secret name, got " .. tostring(text))
  end

  -- test_another_language_is_named_in_front
  do
    local text, message = storedText("Orcish", returning("Common"))
    assert(text == "[Orcish] zug Arthas", "tagged, got " .. tostring(text))
    assert(message.mention == true, "the name still counts")
  end

  -- test_own_line_in_another_language_recalls_the_plain_words
  do
    local state = newState()
    local saved = rawget(_G, "GetAlternativeDefaultLanguage")
    rawset(_G, "GetAlternativeDefaultLanguage", returning("Orcish"))
    say(state, "hello", { languageName = "Thalassian", playerName = "Arthas-Area52", guid = SELF_GUID })
    rawset(_G, "GetAlternativeDefaultLanguage", saved)
    local recalled = SentHistory.Build(state.store.conversations)[1]
    assert(recalled == "hello", "the Up key brings back what was typed, got " .. tostring(recalled))
  end

  -- test_a_language_named_like_the_player_is_no_mention
  do
    local state = newState()
    local saved = rawget(_G, "GetAlternativeDefaultLanguage")
    rawset(_G, "GetAlternativeDefaultLanguage", returning("Common"))
    say(state, "zug zug", { languageName = "Arthas" })
    rawset(_G, "GetAlternativeDefaultLanguage", saved)
    assert(ownRow(state).messages[1].mention == nil, "the tag is not what the player said")
  end

  -- test_no_tag_without_another_language
  do
    assert(storedText("Common", returning("Common")) == "zug Arthas", "the player's own language")
    assert(storedText("", returning("Common")) == "zug Arthas", "no language in the event")
    assert(storedText(nil, returning("Common")) == "zug Arthas", "language missing from the event")
    assert(storedText("Orcish", nil) == "zug Arthas", "a client without the function")
    assert(storedText("Orcish", returning(nil)) == "zug Arthas", "the game does not know yet")
    assert(storedText("Orcish", returning("")) == "zug Arthas", "the game returns an empty name")
  end

  -- test_speech_leaves_no_channel_context
  do
    local state = newState()
    say(state, "one")
    say(state, "two")
    assert(next(state.channelMessageStore.entries) == nil, "no whisper context")
    for _, message in ipairs(ownRow(state).messages) do
      assert(message.kind == "user", "no zone rows")
    end
  end
end

return function()
  local savedUnitName = _G.UnitName
  rawset(_G, "UnitName", returning("Arthas"))
  local ok, err = pcall(runTests)
  rawset(_G, "UnitName", savedUnitName)
  assert(ok, err)
end
