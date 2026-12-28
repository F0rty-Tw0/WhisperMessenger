local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local StoreRetention = ns.ConversationStoreRetention or require("WhisperMessenger.Model.ConversationStore.StoreRetention")

-- The chat of the party, raid or instance group the player is in now: it
-- opens on joining, so the player can write first, and goes away with the
-- group when nobody used it.
local CurrentGroupChat = {}

local ipairs = ipairs

local function homeCategory()
  return type(_G.LE_PARTY_CATEGORY_HOME) == "number" and _G.LE_PARTY_CATEGORY_HOME or 1
end

local function instanceCategory()
  return type(_G.LE_PARTY_CATEGORY_INSTANCE) == "number" and _G.LE_PARTY_CATEGORY_INSTANCE or 2
end

local function canHoldChats(runtime)
  return runtime ~= nil
    and runtime.store ~= nil
    and runtime.store.conversations ~= nil
    and type(runtime.localProfileId) == "string"
    and runtime.localProfileId ~= ""
end

local function areGroupChatsOff(runtime)
  local settings = runtime.accountState and runtime.accountState.settings
  return settings ~= nil and settings.showGroupChats == false
end

-- The channel a group of this category talks in, or nil for an unknown one.
local function channelFor(category)
  if category == instanceCategory() then
    return ChannelType.INSTANCE_CHAT
  end
  if category ~= homeCategory() then
    return nil
  end
  -- Asked with the category: a bare IsInRaid is also true in a battleground.
  local isRaid = type(_G.IsInRaid) == "function" and _G.IsInRaid(category)
  return isRaid and ChannelType.RAID or ChannelType.PARTY
end

-- Chats of the current groups that were in the list this session. One that is
-- gone was deleted by the player, so only the next join opens it again.
local function seenKeys(runtime)
  runtime.seenGroupChats = runtime.seenGroupChats or {}
  return runtime.seenGroupChats
end

local function ensureChat(runtime, channel)
  local key, groupCategory, partyGUID = ConversationKey.Resolve(runtime, channel)
  local conversations = runtime.store.conversations
  if key == nil or areGroupChatsOff(runtime) then
    return false
  end
  seenKeys(runtime)[key] = true
  if conversations[key] ~= nil then
    return false
  end
  -- Stored directly: at the chat limit Store.EnsureConversation would delete
  -- the player's oldest chat to make room for an empty row.
  local conversation = Store.NewRecord(key, { channel = channel })
  conversation.ownerProfileId = runtime.localProfileId
  conversation.groupCategory = groupCategory
  conversation.partyGUID = partyGUID
  conversation.openedAt = type(_G.time) == "function" and _G.time() or 0
  conversations[key] = conversation
  return true
end

-- Opens the chat of a group the player just joined. Returns true when the
-- list changed.
function CurrentGroupChat.Open(runtime, category)
  local channel = canHoldChats(runtime) and channelFor(category)
  return channel and ensureChat(runtime, channel) or false
end

-- Brings the chats in line with the groups the player is in: after a reload,
-- which reports no join, and when a party turns into a raid. Returns true
-- when the list changed.
function CurrentGroupChat.Sync(runtime)
  if not canHoldChats(runtime) or type(_G.IsInGroup) ~= "function" then
    return false
  end

  local home = _G.IsInGroup(homeCategory()) and channelFor(homeCategory())
  local instance = _G.IsInGroup(instanceCategory()) and ChannelType.INSTANCE_CHAT
  local seen = seenKeys(runtime)
  local changed = false
  for _, channel in ipairs({ ChannelType.PARTY, ChannelType.RAID, ChannelType.INSTANCE_CHAT }) do
    local key, _, partyGUID = ConversationKey.Resolve(runtime, channel)
    if channel ~= home and channel ~= instance then
      seen[key] = nil
      changed = StoreRetention.RemoveUnused(runtime.store, key) or changed
    elseif partyGUID and not seen[key] then
      -- Without a GUID the join is still on its way (or already gone), and a
      -- chat opened now would stand next to the one the join opens.
      changed = ensureChat(runtime, channel) or changed
    end
  end
  return changed
end

ns.CurrentGroupChat = CurrentGroupChat
return CurrentGroupChat
