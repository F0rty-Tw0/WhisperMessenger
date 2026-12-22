local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local BNetResolver = ns.BNetResolver or require("WhisperMessenger.Transport.BNetResolver")
local ConversationOpen = ns.IngestConversationOpen or require("WhisperMessenger.Core.Ingest.ConversationOpen")
local SecretString = ns.GroupChatIngestSecretString or require("WhisperMessenger.Core.Ingest.GroupChatIngest.SecretString")
local Direction = ns.GroupChatIngestDirection or require("WhisperMessenger.Core.Ingest.GroupChatIngest.Direction")
local IncomingFilter = ns.IncomingFilter or require("WhisperMessenger.Core.Ingest.IncomingFilter")
local ChannelMessage = ns.ChannelMessage or require("WhisperMessenger.Core.Ingest.ChannelMessage")
local NearbyChat = ns.NearbyChat or require("WhisperMessenger.Core.NearbyChat")

-- Stores what players say and yell in the current character's Nearby chat.
-- Repeats stay separate rows: collapsing has no time limit, so a second "yes"
-- would vanish into an old one.
local NearbyIngest = {}

local SPEECH_BY_EVENT = {
  CHAT_MSG_SAY = "SAY",
  CHAT_MSG_YELL = "YELL",
}

-- Tells the caller a mention arrived so it can alert. Read-only, shared.
local MENTION_META = { mention = true }

-- "[Orcish] " for a line in another game language, else "". The game's own
-- rule for say and yell. The name is checked for a secret before any compare.
local function languageTag(languageName)
  if NearbyIngest._isSecretString(languageName) or type(languageName) ~= "string" or languageName == "" then
    return ""
  end
  local getOwnLanguage = _G.GetAlternativeDefaultLanguage
  local ownLanguage = type(getOwnLanguage) == "function" and getOwnLanguage() or nil
  if ownLanguage == nil or ownLanguage == "" or ownLanguage == languageName then
    return ""
  end
  return "[" .. languageName .. "] "
end

local function append(state, key, message)
  if message.direction == "out" then
    Store.AppendOutgoing(state.store, key, message)
    return
  end
  -- Only a line naming the player counts as unread, as in the other channel
  -- chats.
  local skipUnread = not message.mention or ConversationOpen.Is(state, key)
  Store.AppendIncoming(state.store, key, message, skipUnread)
end

-- payload: { text, playerName, languageName, lineID, guid }.
-- Returns handled, conversation, meta.
function NearbyIngest.HandleEvent(state, eventName, payload)
  local speech = SPEECH_BY_EVENT[eventName]
  if speech == nil or SecretString.PayloadHasSecretFields(payload, NearbyIngest._isSecretString) then
    return false
  end

  -- Same kind and label as the game-chat filter: both share one decision per
  -- line, so "channel" here would let a keyword rule hide the say in the
  -- game's own chat too.
  local isSelf = Direction.IsLocalSender(eventName, payload.guid, nil, state)
  if IncomingFilter.Evaluate(state, "speech", payload.playerName, payload.text, payload.lineID, eventName, isSelf) ~= "pass" then
    return true, nil
  end

  local key = NearbyChat.Key(state)
  local sentAt = (state.now and state.now()) or 0
  local playerInfo = BNetResolver.ResolvePlayerInfo(state.playerInfoByGUID, payload.guid)
  local message = ChannelMessage.Build(payload, isSelf and "out" or "in", sentAt, playerInfo)
  message.speech = speech
  -- After Build, so the mention check reads only what the player said. Own
  -- lines get no tag: the Up key puts their text back in the text box.
  if not isSelf then
    message.text = languageTag(payload.languageName) .. message.text
  end
  append(state, key, message)

  local conversation = state.store.conversations[key]
  if conversation == nil then
    return true, nil
  end
  NearbyChat.Stamp(state, conversation, key)
  return true, conversation, message.mention and MENTION_META or nil
end

-- Exposed so tests can simulate 12.0 secret strings.
NearbyIngest._isSecretString = SecretString.IsSecretString

ns.NearbyIngest = NearbyIngest
return NearbyIngest
