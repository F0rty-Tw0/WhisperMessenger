local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")

-- Where a chat type shows its unread count: nowhere ("hidden"), in the chat
-- list ("list"), or in the list and on the widget and minimap icons
-- ("widget"). Hiding is display only; unread stays tracked.
local UnreadVisibility = {}

local HIDDEN = "hidden"
local LIST = "list"
local WIDGET = "widget"

local CHOICES = { [HIDDEN] = true, [LIST] = true, [WIDGET] = true }

local WHISPERS_KEY = "unreadCountWhispers"

local GROUP_KEYS = {
  [ChannelType.GUILD] = "unreadCountGuild",
  [ChannelType.OFFICER] = "unreadCountGuild",
  [ChannelType.PARTY] = "unreadCountGroups",
  [ChannelType.RAID] = "unreadCountGroups",
  [ChannelType.INSTANCE_CHAT] = "unreadCountGroups",
  [ChannelType.BN_CONVERSATION] = "unreadCountGroups",
  [ChannelType.COMMUNITY] = "unreadCountCommunities",
}

UnreadVisibility.DEFAULTS = {
  unreadCountWhispers = WIDGET,
  unreadCountGuild = LIST,
  unreadCountGroups = LIST,
  unreadCountCommunities = LIST,
}

-- nil for channel chats: their lines count as unread only when they name the
-- player, so they have no choice. Legacy or missing channels are whispers.
function UnreadVisibility.SettingKey(channel)
  if channel == ChannelType.CHANNEL then
    return nil
  end

  return channel ~= nil and GROUP_KEYS[channel] or WHISPERS_KEY
end

-- Unset and unknown values mean the default.
function UnreadVisibility.Choice(channel, settings)
  local key = UnreadVisibility.SettingKey(channel)
  if key == nil then
    return LIST
  end
  local value = type(settings) == "table" and settings[key]

  return CHOICES[value] and value or UnreadVisibility.DEFAULTS[key]
end

-- A mention breaks through, and a message request (isRequest) keeps its own
-- dim counter.
function UnreadVisibility.IsHidden(conversation, settings, isRequest)
  if isRequest or conversation.hasUnreadMention == true then
    return false
  end

  return UnreadVisibility.Choice(conversation.channel, settings) == HIDDEN
end

-- Group chats need the Groups tab to be read, so with group chats switched
-- off they stay off the icons. A mention does not add a chat to the icons.
function UnreadVisibility.CountsOnIcons(conversation, settings)
  local channel = conversation.channel
  if UnreadVisibility.Choice(channel, settings) ~= WIDGET then
    return false
  end
  local groupChatsOff = type(settings) == "table" and settings.showGroupChats == false

  return not (groupChatsOff and ChannelType.GROUP_CHANNELS[channel] == true)
end

ns.UnreadVisibility = UnreadVisibility
return UnreadVisibility
