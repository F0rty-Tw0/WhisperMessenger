local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Identity = ns.Identity or require("WhisperMessenger.Model.Identity")
local ChannelKey = ns.ChannelChatIngestChannelKey or require("WhisperMessenger.Model.Identity.ChannelKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local ConversationDrafts = ns.ConversationDrafts or require("WhisperMessenger.Model.ConversationDrafts")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The Nearby chat: one channel chat per character for what players around it
-- say and yell. This module owns its tick, its key and its row.
local NearbyChat = {}

local CHANNEL = "CHANNEL"
local CONTACT_KEY = "CHANNEL::" .. ChannelKey.NEARBY

local ipairs = ipairs
local pairs = pairs

function NearbyChat.IsTicked(runtime)
  local settings = runtime.accountState and runtime.accountState.settings
  local enabled = settings and settings.enabledChannels
  return type(enabled) == "table" and enabled[ChannelKey.NEARBY] == true
end

-- The conversation key of the current character's Nearby row.
function NearbyChat.Key(runtime)
  return Identity.BuildConversationKey(runtime.localProfileId, CONTACT_KEY)
end

-- Marks a conversation as the current character's Nearby row. Without an owner
-- it would read as another character's and refuse to send.
function NearbyChat.Stamp(runtime, conversation, key)
  conversation.conversationKey = key
  conversation.channel = CHANNEL
  conversation.displayName = Localization.Text("Nearby")
  conversation.ownerProfileId = runtime.localProfileId
end

local function ensureOwnRow(runtime, key)
  local conversations = runtime.store.conversations
  if conversations[key] ~= nil then
    return
  end
  -- Stored directly: at the chat limit Store.EnsureConversation would delete
  -- the player's oldest chat to make room for an empty row.
  local conversation = Store.NewRecord(key)
  NearbyChat.Stamp(runtime, conversation, key)
  conversations[key] = conversation
end

-- Nothing the player would miss: no messages, no draft, not pinned or muted.
local function isEmpty(store, key, conversation)
  local messages = conversation.messages
  return (messages == nil or #messages == 0)
    and ConversationDrafts.Get(store, key) == nil
    and conversation.pinned ~= true
    and conversation.muted ~= true
end

-- Brings the Nearby rows in line with the tick and the language: a ticked
-- Nearby has its own row to speak in, no other Nearby row stays empty, and all
-- of them carry the translated name.
function NearbyChat.Sync(runtime)
  local store = runtime.store
  if runtime.localProfileId == nil or store == nil or store.conversations == nil then
    return
  end

  local wantedKey = NearbyChat.IsTicked(runtime) and NearbyChat.Key(runtime) or nil
  if wantedKey ~= nil then
    ensureOwnRow(runtime, wantedKey)
  end

  local name = Localization.Text("Nearby")
  -- Removed after the walk: Store.Remove changes the table being walked.
  local emptyKeys = {}
  for key, conversation in pairs(store.conversations) do
    if ChannelKey.IsNearby(key) then
      conversation.displayName = name
      if key ~= wantedKey and isEmpty(store, key, conversation) then
        emptyKeys[#emptyKeys + 1] = key
      end
    end
  end
  for _, key in ipairs(emptyKeys) do
    Store.Remove(store, key)
  end
end

ns.NearbyChat = NearbyChat
return NearbyChat
