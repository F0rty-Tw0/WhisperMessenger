local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BNetResolver = ns.BNetResolver or require("WhisperMessenger.Transport.BNetResolver")
local Constants = ns.Constants or require("WhisperMessenger.Core.Constants")
local Direction = ns.GroupChatIngestDirection or require("WhisperMessenger.Core.Ingest.GroupChatIngest.Direction")
local GroupChatIngest = ns.GroupChatIngest or require("WhisperMessenger.Core.Ingest.GroupChatIngest")
local IncomingAlerts = ns.BootstrapEventBridgeIncomingAlerts or require("WhisperMessenger.Core.Bootstrap.EventBridge.IncomingAlerts")
local IncomingFilter = ns.IncomingFilter or require("WhisperMessenger.Core.Ingest.IncomingFilter")
local PerfCounters = ns.PerfCounters or require("WhisperMessenger.Util.PerfCounters")
local SecretValue = ns.SecretValue or require("WhisperMessenger.Util.SecretValue")

local GroupRouter = {}

local GROUP_EVENTS = {}
for _, name in ipairs(Constants.GROUP_EVENT_NAMES) do
  GROUP_EVENTS[name] = true
end

-- True when the conversation's member list contains bnSenderID, false when
-- it provably does not, nil when the membership APIs are unavailable or
-- throw. The sender's presenceID can sit at different return positions
-- across client flavors, so every return value is compared.
local function conversationIncludesSender(conversationID, bnSenderID)
  local ok, matched = pcall(function()
    if type(_G.BNGetNumConversationMembers) ~= "function" or type(_G.BNGetConversationMemberInfo) ~= "function" then
      return nil
    end
    local numMembers = _G.BNGetNumConversationMembers(conversationID) or 0
    for memberIndex = 1, numMembers do
      local returns = { _G.BNGetConversationMemberInfo(conversationID, memberIndex) }
      for _, value in ipairs(returns) do
        if value == bnSenderID then
          return true
        end
      end
    end
    return false
  end)
  if not ok then
    return nil
  end
  return matched
end

-- Attempt to resolve a BN conversation ID by iterating known conversations
-- and matching on bnSenderID. Falls back to the first conversation when the
-- membership APIs can't answer (so the message is captured rather than
-- dropped); returns nil when no conversations are resolvable at all.
-- pcall-guarded: BNGetNumConversations may be absent on Classic flavors.
local function resolveBNConversationID(bnSenderID)
  if bnSenderID == nil then
    return nil
  end
  local ok, numConversations = pcall(function()
    return _G.BNGetNumConversations and _G.BNGetNumConversations() or 0
  end)
  if not ok or type(numConversations) ~= "number" or numConversations < 1 then
    return nil
  end
  local firstConversationID = nil
  local sawUnknownMembership = false
  for i = 1, numConversations do
    local convOk, conversationID = pcall(function()
      local id = _G.BNGetConversationInfo and _G.BNGetConversationInfo(i)
      return id
    end)
    if convOk and conversationID ~= nil then
      if firstConversationID == nil then
        firstConversationID = conversationID
      end
      local matched = conversationIncludesSender(conversationID, bnSenderID)
      if matched == true then
        return conversationID
      end
      if matched == nil then
        sawUnknownMembership = true
      end
    end
  end
  -- Fall back to the first conversation only when membership was UNKNOWN
  -- somewhere (API missing/throwing). When every conversation positively
  -- answered "not a member", filing the message into an arbitrary thread
  -- would corrupt histories — drop it instead.
  if sawUnknownMembership then
    return firstConversationID
  end
  return nil
end

-- Resolve (clubId, streamId, clubType) for the most recent community chat
-- line. Blizzard's API takes no args and returns info about the last message —
-- reliable inside a CHAT_MSG_COMMUNITIES_CHANNEL handler because the event
-- fires synchronously right after Blizzard records the line.
-- Returns nil, nil, nil when the API is absent or throws.
local function resolveCommunityChatSource()
  local clubApi = _G.C_Club
  if type(clubApi) ~= "table" or type(clubApi.GetInfoFromLastCommunityChatLine) ~= "function" then
    return nil, nil, nil
  end
  local ok, info = pcall(clubApi.GetInfoFromLastCommunityChatLine)
  if not ok or type(info) ~= "table" then
    return nil, nil, nil
  end
  return info.clubId, info.streamId, info.clubType
end

-- The community's own name, for "Community - Stream" labels. nil when the API
-- is absent, throws, or returns no usable name.
local function resolveClubName(clubId)
  local clubApi = _G.C_Club
  if type(clubApi) ~= "table" or type(clubApi.GetClubInfo) ~= "function" then
    return nil
  end
  local ok, info = pcall(clubApi.GetClubInfo, clubId)
  if not ok or type(info) ~= "table" then
    return nil
  end
  local name = info.name
  -- A secret name raises on the comparison below, so check it first.
  if type(name) ~= "string" or SecretValue.Is(name) or name == "" then
    return nil
  end
  return name
end

function GroupRouter.RouteGroupEvent(runtime, eventName, ...)
  if runtime == nil or not GROUP_EVENTS[eventName] then
    return false
  end

  -- Pull only the fields we use out of the 17-arg Blizzard group chat
  -- signature (text, sender, _, channel, _, _, _, _, channelBaseName, _,
  -- lineID, guid, bnSenderID, ...).
  local args = { ... }
  local text = args[1]
  local playerName = args[2]
  local channelName = args[4]
  local channelBaseName = args[9]
  local lineID = args[11]
  local guid = args[12]
  local bnSenderID = args[13]

  local conversationID = nil
  if eventName == "CHAT_MSG_BN_CONVERSATION" then
    conversationID = resolveBNConversationID(bnSenderID)
  end

  -- Community chat resolution. Skip guild-type clubs because they also fire
  -- CHAT_MSG_GUILD / CHAT_MSG_OFFICER which are already handled, and we do
  -- not want duplicate threads or messages.
  local clubId, streamId, streamName, clubName = nil, nil, nil, nil
  if eventName == "CHAT_MSG_COMMUNITIES_CHANNEL" then
    local cId, sId, clubType = resolveCommunityChatSource()
    if cId == nil or sId == nil then
      return false
    end
    -- Enum.ClubType.Guild == 2. Deduped with CHAT_MSG_GUILD / CHAT_MSG_OFFICER.
    if clubType == 2 then
      return false
    end
    clubId = tostring(cId)
    streamId = tostring(sId)
    clubName = resolveClubName(cId)
    -- Prefer the bare stream base name over the full "Club: Stream" channelName.
    if type(channelBaseName) == "string" and channelBaseName ~= "" then
      streamName = channelBaseName
    elseif type(channelName) == "string" and channelName ~= "" then
      streamName = channelName
    end
  end

  -- Ignored senders and keyword-blocked lines are handled by dropping them;
  -- the player's own lines are never filtered.
  local isSelf = Direction.IsLocalSender(eventName, guid, bnSenderID, runtime)
  if IncomingFilter.Evaluate(runtime, "group", playerName, text, lineID, eventName, isSelf) ~= "pass" then
    return true
  end

  -- "Show group chats" off: store nothing and alert nothing. Checked after
  -- the filters so the Filters page still counts blocked group lines.
  local settings = runtime.accountState and runtime.accountState.settings
  if settings and settings.showGroupChats == false then
    return true
  end

  -- Resolve sender class/race/faction from guid so the chat bubble can
  -- render a class icon and class-colored name. BN_CONVERSATION events
  -- don't carry a guid (BNet identity instead) — skip for that surface.
  local playerInfo = nil
  if guid and eventName ~= "CHAT_MSG_BN_CONVERSATION" then
    playerInfo = BNetResolver.ResolvePlayerInfo(runtime and runtime.playerInfoByGUID or nil, guid)
  end

  local payload = {
    text = text,
    playerName = playerName,
    lineID = lineID,
    guid = guid,
    bnSenderID = bnSenderID,
    conversationID = conversationID,
    clubId = clubId,
    streamId = streamId,
    streamName = streamName,
    clubName = clubName,
    playerInfo = playerInfo,
  }

  runtime.onGroupReactionFallbackDegraded = function(conversation)
    pcall(function()
      if conversation and conversation.channel == "GUILD" and runtime.guildWidget then
        runtime.guildWidget.refresh()
      end
      if conversation == nil then
        return
      end
      if type(runtime.isWindowVisible) == "function" and runtime.isWindowVisible() then
        if type(runtime.refreshWindow) == "function" then
          runtime.refreshWindow()
        end
      elseif conversation.conversationKey ~= nil and type(runtime.scheduleIncomingRefresh) == "function" then
        runtime.scheduleIncomingRefresh(conversation.conversationKey)
      end
    end)
  end

  local pendingGuild = eventName == "CHAT_MSG_GUILD" and runtime.store and runtime.store.pendingGuildKey
  local handled, conv, meta, incoming = GroupChatIngest.HandleEvent(runtime, eventName, payload)
  if meta and meta.mention then
    IncomingAlerts.Notify(settings, "mention")
  end
  if eventName == "CHAT_MSG_GUILD" and incoming and conv and not conv.muted then
    IncomingAlerts.PlayGuildSound(settings, incoming)
  end
  -- Coalesced: a busy chat must not rebuild the window per line. The
  -- scheduler ignores lines while the window is hidden, except for chats that
  -- count on the icons.
  if handled then
    PerfCounters.Increment("groupLines")
    -- The normal group refresh sleeps while hidden. Read just the guild record.
    if eventName == "CHAT_MSG_GUILD" and runtime.guildWidget then
      runtime.guildWidget.refresh(conv and conv.conversationKey, incoming)
    end
    -- A named line may arrive before the roster event. Rebind the composer
    -- immediately when its old key has gone away.
    if pendingGuild and not runtime.store.pendingGuildKey and runtime.isWindowVisible and runtime.isWindowVisible() then
      runtime.refreshWindow()
    elseif type(runtime.scheduleIncomingRefresh) == "function" then
      runtime.scheduleIncomingRefresh(conv and conv.conversationKey)
    end
  end
  return handled
end

ns.BootstrapEventBridgeGroupRouter = GroupRouter

return GroupRouter
