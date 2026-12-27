local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ConversationMerge = ns.ConversationMerge or require("WhisperMessenger.Model.ConversationMerge")
local StoreRetention = ns.ConversationStoreRetention or require("WhisperMessenger.Model.ConversationStore.StoreRetention")
local Identity = ns.Identity or require("WhisperMessenger.Model.Identity")
local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")

-- Resolves the conversation key a group channel line is stored under:
-- per-session for party/instance/raid when the party GUID is known,
-- account-wide per guild for GUILD, singleton otherwise.
local ConversationKey = {}

-- Contact key prefix per channel type (for singleton group channels)
local CHANNEL_CONTACT_KEY = {
  [ChannelType.PARTY] = "PARTY::",
  [ChannelType.INSTANCE_CHAT] = "INSTANCE::",
  [ChannelType.RAID] = "RAID::",
  [ChannelType.GUILD] = "GUILD::",
  [ChannelType.OFFICER] = "OFFICER::",
}

local GROUP_CONVERSATION_KEY_PREFIX = {
  [ChannelType.PARTY] = "party::",
  [ChannelType.INSTANCE_CHAT] = "instance::",
  [ChannelType.RAID] = "raid::",
}

function ConversationKey.RequiresSessionGuid(channel)
  return GROUP_CONVERSATION_KEY_PREFIX[channel] ~= nil
end

local function groupCategoryForChannel(channel)
  if channel == ChannelType.PARTY or channel == ChannelType.RAID then
    return type(_G.LE_PARTY_CATEGORY_HOME) == "number" and _G.LE_PARTY_CATEGORY_HOME or 1
  end
  if channel == ChannelType.INSTANCE_CHAT then
    return type(_G.LE_PARTY_CATEGORY_INSTANCE) == "number" and _G.LE_PARTY_CATEGORY_INSTANCE or 2
  end
  return nil
end

local function buildGroupSessionKey(state, channel)
  local prefix = GROUP_CONVERSATION_KEY_PREFIX[channel]
  local category = groupCategoryForChannel(channel)
  local partyGUIDs = state.groupPartyGUIDsByCategory
  local partyGUID = partyGUIDs and partyGUIDs[category]
  if prefix == nil or type(state.localProfileId) ~= "string" or state.localProfileId == "" or type(partyGUID) ~= "string" or partyGUID == "" then
    return nil
  end

  return prefix .. state.localProfileId .. "::" .. category .. "::" .. partyGUID, category, partyGUID
end

-- Returns conversationKey, groupCategory, partyGUID, guildName; nil for
-- channels outside ChannelType.ADDON_GROUP_CHANNELS.
function ConversationKey.Resolve(state, channel)
  if not ChannelType.ADDON_GROUP_CHANNELS[channel] then
    return nil
  end
  local contactKeyPrefix = CHANNEL_CONTACT_KEY[channel]
  local guildName = channel == ChannelType.GUILD and Identity.PlayerGuildName() or nil
  if guildName then
    contactKeyPrefix = "GUILD::" .. guildName
  end
  local conversationKey, groupCategory, partyGUID = buildGroupSessionKey(state, channel)
  if conversationKey == nil then
    conversationKey = Identity.BuildConversationKey(state.localProfileId, contactKeyPrefix)
  end
  return conversationKey, groupCategory, partyGUID, guildName
end

-- A guild line can arrive before GetGuildInfo resolves at login. Only a
-- fresh thread from this session is safe to move. Older per-character
-- history may belong to a different guild, even on the same character. A key
-- is given out once per session, also when its chat moved or was deleted: a
-- held card may still carry it. The fallback counts too, because a chat left
-- without a name moves back under it.
local function pendingKey(state, fallback)
  local store = state.store
  if store.pendingGuildKey then
    return store.pendingGuildKey
  end
  local used = state.usedGuildKeys or {}
  local key = fallback
  local index = 0
  while store.conversations[key] or used[key] do
    index = index + 1
    key = fallback .. "::pending" .. index
  end
  used[key], used[fallback] = true, true
  state.usedGuildKeys = used
  store.pendingGuildKey = key
  return key
end

local function finishPending(state, key, name)
  local store = state.store
  local oldKey = store.pendingGuildKey
  store.pendingGuildKey = nil
  local pending = store.conversations[oldKey]
  if not pending then
    return
  end
  ConversationMerge.Rekey(store.conversations, oldKey, key, store.config.maxMessagesPerConversation, store.messageRetentionAt)
  local guild = store.conversations[key]
  guild.hasUnreadMention = guild.hasUnreadMention or pending.hasUnreadMention
  -- The pending chat only exists since this login, so its draft is the newer one.
  guild.draft = pending.draft or guild.draft
  if name then
    guild.guildName = name
    guild.ownerProfileId = state.localProfileId
  end
  if oldKey ~= key then
    state.renamedGuildKeys = state.renamedGuildKeys or {}
    state.renamedGuildKeys[oldKey] = key
  end
  if state.activeConversationKey == oldKey then
    state.activeConversationKey = key
  end
  if state.characterState and state.characterState.activeConversationKey == oldKey then
    state.characterState.activeConversationKey = key
  end
  if state.unreadDivider and state.unreadDivider.conversationKey == oldKey then
    state.unreadDivider.conversationKey = key
  end
  StoreRetention.EvictOldest(store, key)
  return oldKey ~= key
end

-- The key a chat has now, for a caller that kept one from before the guild
-- name arrived. A chat stored under the key itself wins: lines of a guild left
-- before its name was known can move back under the character's own key.
function ConversationKey.Follow(state, key)
  local renamed = key ~= nil and state.renamedGuildKeys and state.renamedGuildKeys[key]
  if renamed and state.store.conversations[key] == nil then
    return renamed
  end
  return key
end

-- Whether key is the chat of the guild the character is in now. While the name
-- is unknown, only this login's own chat is known to be; without the name API
-- no guild chat ever gets a name.
function ConversationKey.IsLiveGuild(state, key)
  if state.store and key == state.store.pendingGuildKey then
    return true
  end
  local liveKey, _, _, name = ConversationKey.Resolve(state, ChannelType.GUILD)
  return key == liveKey and (name ~= nil or type(_G.GetGuildInfo) ~= "function")
end

-- On leave or logout keep any still-unidentified lines under the original
-- character key. A later guild must never claim them.
function ConversationKey.RefreshGuild(state, loggingOut)
  if not (state and state.store and state.store.pendingGuildKey) then
    return
  end
  local key, _, _, name = ConversationKey.Resolve(state, ChannelType.GUILD)
  if name or loggingOut or (type(_G.IsInGuild) == "function" and _G.IsInGuild() == false) then
    return finishPending(state, key, name)
  end
end

function ConversationKey.ForMessage(state, channel)
  local key, category, guid, name = ConversationKey.Resolve(state, channel)
  if channel == ChannelType.GUILD then
    if name and state.store.pendingGuildKey then
      finishPending(state, key, name)
    elseif not name and type(_G.GetGuildInfo) == "function" then
      key = pendingKey(state, key)
    end
  end
  return key, category, guid, name
end

ns.GroupChatIngestConversationKey = ConversationKey
return ConversationKey
