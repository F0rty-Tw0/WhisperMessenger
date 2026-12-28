local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local MessageRequests = ns.MessageRequests or require("WhisperMessenger.Model.MessageRequests")
local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")

local ConversationSnapshot = {}

-- The Channels tab shows while at least one channel is ticked on the Chats
-- settings page; with none ticked, old channel history stays in Groups.
function ConversationSnapshot.HasChannelsTab(settings)
  local enabled = type(settings) == "table" and settings.enabledChannels
  if type(enabled) ~= "table" then
    return false
  end
  for _, isEnabled in pairs(enabled) do
    if isEnabled == true then
      return true
    end
  end
  return false
end

-- settings: account settings; decides whether the conversation counts as a
-- message request (isRequest is only set while the Requests inbox is on),
-- whether a channel chat sits in the Channels tab (inChannelsTab), whether
-- its unread count is hidden (unreadHidden; unreadCount stays real) and
-- whether it counts on the widget and minimap icons (countsOnIcons).
function ConversationSnapshot.Build(conversationKey, conversation, settings)
  conversation = conversation or {}

  local displayName = conversation.displayName or conversation.contactDisplayName or conversationKey
  local lastPreview = conversation.lastPreview or ""
  local isRequest = MessageRequests.IsRequest(conversation, settings)
  local lastActivityAt = conversation.lastActivityAt or 0
  if lastActivityAt == 0 then
    -- A group chat nobody wrote in yet sorts by when it opened, not last.
    lastActivityAt = conversation.openedAt or 0
  end

  return {
    conversation = conversation,
    contactDisplayName = conversation.contactDisplayName,
    conversationKey = conversationKey,
    displayName = displayName,
    title = conversation.title,
    lastPreview = lastPreview,
    unreadCount = conversation.unreadCount or 0,
    lastActivityAt = lastActivityAt,
    leftGroup = conversation.leftGroup,
    channel = conversation.channel or "WOW",
    guid = conversation.guid,
    bnetAccountID = conversation.bnetAccountID,
    conversationID = conversation.conversationID,
    battleTag = conversation.battleTag,
    gameAccountName = conversation.gameAccountName,
    className = conversation.className,
    classTag = conversation.classTag,
    characterLevel = conversation.characterLevel,
    raceName = conversation.raceName,
    raceTag = conversation.raceTag,
    factionName = conversation.factionName,
    pinned = conversation.pinned or false,
    sortOrder = conversation.sortOrder or 0,
    guildName = conversation.guildName,
    instanceName = conversation.instanceName,
    clubName = conversation.clubName,
    draft = conversation.draft,
    muted = conversation.muted,
    nickname = conversation.nickname,
    note = conversation.note,
    notifyOnline = conversation.notifyOnline,
    notifyZone = conversation.notifyZone,
    hasUnreadMention = conversation.hasUnreadMention,
    isRequest = isRequest or nil,
    unreadHidden = UnreadVisibility.IsHidden(conversation, settings, isRequest) or nil,
    countsOnIcons = UnreadVisibility.CountsOnIcons(conversation, settings) or nil,
    inChannelsTab = (conversation.channel == ChannelType.CHANNEL and ConversationSnapshot.HasChannelsTab(settings)) or nil,
  }
end

-- The one send payload built from a contact snapshot. The composer, the
-- preview reply, invites and reactions add their own extras (replyTo,
-- reactionControl) on top, so every path routes to the same recipient.
function ConversationSnapshot.SendPayload(contact, text)
  return {
    conversationKey = contact.conversationKey,
    target = contact.displayName,
    displayName = contact.displayName,
    battleTag = contact.battleTag,
    channel = contact.channel,
    bnetAccountID = contact.bnetAccountID,
    conversationID = contact.conversationID,
    guid = contact.guid,
    gameAccountName = contact.gameAccountName,
    text = text,
  }
end

ns.ConversationSnapshot = ConversationSnapshot
return ConversationSnapshot
