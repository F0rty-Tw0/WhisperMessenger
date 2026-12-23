local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")
local ChannelKey = ns.ChannelChatIngestChannelKey or require("WhisperMessenger.Model.Identity.ChannelKey")
local ChannelIndex = ns.ChannelIndex or require("WhisperMessenger.Transport.ChannelIndex")

local Gateway = {}

-- ---------------------------------------------------------------------------
-- Sender resolvers
-- ---------------------------------------------------------------------------

-- Resolve a C_ChatInfo.SendChatMessage-compatible function.
-- Prefers injected api.SendChatMessage; falls back to _G.C_ChatInfo.SendChatMessage.
-- Returns nil if neither is available.
local function resolveChatSender(api)
  if type(api) == "table" and type(api.SendChatMessage) == "function" then
    return api.SendChatMessage
  end
  if type(_G.C_ChatInfo) == "table" and type(_G.C_ChatInfo.SendChatMessage) == "function" then
    return _G.C_ChatInfo.SendChatMessage
  end
  return nil
end

-- Resolve BNSendConversationMessage.
-- Prefers injected api.SendConversationMessage; falls back to _G.BNSendConversationMessage.
-- Returns nil if neither is available.
local function resolveConversationSender(api)
  if type(api) == "table" and type(api.SendConversationMessage) == "function" then
    return api.SendConversationMessage
  end
  if type(_G.BNSendConversationMessage) == "function" then
    return _G.BNSendConversationMessage
  end
  return nil
end

-- ---------------------------------------------------------------------------
-- Per-channel send functions
-- ---------------------------------------------------------------------------

-- Sends a BNet conversation message.
function Gateway.SendBattleNetConversation(api, conversationID, text)
  local sender = resolveConversationSender(api)
  if sender == nil then
    error("No Battle.net conversation sender available")
  end
  return sender(conversationID, text)
end

-- Sends to PARTY chat.
function Gateway.SendParty(api, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "PARTY")
end

-- Sends to RAID chat.
function Gateway.SendRaid(api, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "RAID")
end

-- Sends to INSTANCE_CHAT.
function Gateway.SendInstance(api, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "INSTANCE_CHAT")
end

-- Sends to GUILD chat.
function Gateway.SendGuild(api, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "GUILD")
end

-- Sends to OFFICER chat.
function Gateway.SendOfficer(api, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "OFFICER")
end

-- Sends to a numbered chat CHANNEL.
-- Caller is responsible for resolving channelIndex from a stable name at send time.
function Gateway.SendChannel(api, channelIndex, text)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, "CHANNEL", nil, channelIndex)
end

-- Says or yells to the players nearby. Anything but "YELL" is said.
function Gateway.SendSpeech(api, text, speech)
  local sender = resolveChatSender(api)
  if sender == nil then
    error("No chat sender available")
  end
  return sender(text, speech == "YELL" and "YELL" or "SAY")
end

-- ---------------------------------------------------------------------------
-- Dispatcher
-- ---------------------------------------------------------------------------

-- checkMembership(fn, ...) calls fn(...) inside pcall and returns the boolean
-- result. Returns false if fn errors or returns a non-true value.
local function checkMembership(fn, ...)
  local ok, result = pcall(fn, ...)
  return ok and result == true
end

-- Map from ChannelType constant to a resolver function.
-- COMMUNITY is intentionally absent — it is receive-only. Whispers (WOW/BN)
-- go through WhisperGateway, never here.
local senderAvailability = {
  [ChannelType.BN_CONVERSATION] = function(api, conversation)
    if resolveConversationSender(api) == nil then
      return false
    end
    -- If BNGetConversationInfo is available, verify the conversation exists.
    if type(_G.BNGetConversationInfo) == "function" then
      local conversationID = type(conversation) == "table" and conversation.conversationID or nil
      local ok, info = pcall(_G.BNGetConversationInfo, conversationID)
      return ok and info ~= nil
    end
    return true
  end,
  [ChannelType.PARTY] = function(api)
    if resolveChatSender(api) == nil then
      return false
    end
    if type(_G.IsInGroup) == "function" then
      local category = type(_G.LE_PARTY_CATEGORY_HOME) == "number" and _G.LE_PARTY_CATEGORY_HOME or 1
      return checkMembership(_G.IsInGroup, category)
    end
    return true
  end,
  [ChannelType.RAID] = function(api)
    if resolveChatSender(api) == nil then
      return false
    end
    if type(_G.IsInRaid) == "function" then
      -- Home category only: instance raid groups (battlegrounds, LFR) speak
      -- INSTANCE_CHAT, not RAID — a bare IsInRaid() is true there too.
      local category = type(_G.LE_PARTY_CATEGORY_HOME) == "number" and _G.LE_PARTY_CATEGORY_HOME or 1
      return checkMembership(_G.IsInRaid, category)
    end
    return true
  end,
  [ChannelType.INSTANCE_CHAT] = function(api)
    if resolveChatSender(api) == nil then
      return false
    end
    if type(_G.IsInGroup) == "function" then
      local category = type(_G.LE_PARTY_CATEGORY_INSTANCE) == "number" and _G.LE_PARTY_CATEGORY_INSTANCE or 2
      return checkMembership(_G.IsInGroup, category)
    end
    return true
  end,
  [ChannelType.GUILD] = function(api)
    if resolveChatSender(api) == nil then
      return false
    end
    if type(_G.IsInGuild) == "function" then
      return checkMembership(_G.IsInGuild)
    end
    return true
  end,
  [ChannelType.OFFICER] = function(api)
    if resolveChatSender(api) == nil then
      return false
    end
    if type(_G.IsInGuild) == "function" then
      return checkMembership(_G.IsInGuild)
    end
    return true
  end,
  [ChannelType.CHANNEL] = function(api, conversation)
    if resolveChatSender(api) == nil then
      return false
    end
    -- Nearby is not a joined channel, so it has no number to look up.
    return ChannelKey.IsNearby(conversation.conversationKey) or ChannelIndex.Resolve(conversation.channelBaseName) ~= nil
  end,
}

-- CanSend returns true iff a send call for this conversation would succeed.
-- Never throws.
function Gateway.CanSend(api, conversation)
  if type(conversation) ~= "table" then
    return false
  end
  local channel = conversation.channel
  if channel == ChannelType.COMMUNITY then
    return false
  end
  local checker = senderAvailability[channel]
  if checker == nil then
    return false
  end
  local ok, result = pcall(checker, api, conversation)
  return ok and result == true
end

-- Send dispatches to the correct per-channel sender based on conversation.channel.
-- Throws when the channel is COMMUNITY (receive-only) or unknown.
function Gateway.Send(api, conversation, text)
  local channel = conversation and conversation.channel

  if channel == ChannelType.BN_CONVERSATION then
    return Gateway.SendBattleNetConversation(api, conversation.conversationID, text)
  elseif channel == ChannelType.PARTY then
    return Gateway.SendParty(api, text)
  elseif channel == ChannelType.RAID then
    return Gateway.SendRaid(api, text)
  elseif channel == ChannelType.INSTANCE_CHAT then
    return Gateway.SendInstance(api, text)
  elseif channel == ChannelType.GUILD then
    return Gateway.SendGuild(api, text)
  elseif channel == ChannelType.OFFICER then
    return Gateway.SendOfficer(api, text)
  elseif channel == ChannelType.CHANNEL then
    if ChannelKey.IsNearby(conversation.conversationKey) then
      return Gateway.SendSpeech(api, text, conversation.speech)
    end
    -- The stored number goes stale when channels renumber; resolve it live.
    local channelIndex = ChannelIndex.Resolve(conversation.channelBaseName)
    if channelIndex == nil then
      error("Not in channel: " .. tostring(conversation.channelBaseName))
    end
    return Gateway.SendChannel(api, channelIndex, text)
  elseif channel == ChannelType.COMMUNITY then
    error("COMMUNITY is receive-only: addon sends are blocked by Blizzard C_Club protection")
  else
    error("Unknown channel: " .. tostring(channel))
  end
end

ns.ChatGateway = Gateway

return Gateway
