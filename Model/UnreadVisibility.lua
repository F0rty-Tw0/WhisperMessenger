local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")

-- The "Show unread counts for ..." switches: which one a chat follows, and
-- whether its count is hidden. Hiding is display only; unread stays tracked.
local UnreadVisibility = {}

local WHISPERS_KEY = "showUnreadWhispers"

local GROUP_KEYS = {
  [ChannelType.GUILD] = "showUnreadGuild",
  [ChannelType.OFFICER] = "showUnreadGuild",
  [ChannelType.PARTY] = "showUnreadGroups",
  [ChannelType.RAID] = "showUnreadGroups",
  [ChannelType.INSTANCE_CHAT] = "showUnreadGroups",
  [ChannelType.BN_CONVERSATION] = "showUnreadGroups",
  [ChannelType.COMMUNITY] = "showUnreadCommunities",
}

-- nil for channel chats: their lines count as unread only when they name the
-- player, so they have no switch. Legacy or missing channels are whispers.
function UnreadVisibility.SettingKey(channel)
  if channel == ChannelType.CHANNEL then
    return nil
  end

  return channel ~= nil and GROUP_KEYS[channel] or WHISPERS_KEY
end

-- A mention breaks through, and a message request (isRequest) keeps its own
-- dim counter. An unset switch is on.
function UnreadVisibility.IsHidden(conversation, settings, isRequest)
  if type(settings) ~= "table" or isRequest or conversation.hasUnreadMention == true then
    return false
  end
  local key = UnreadVisibility.SettingKey(conversation.channel)

  return key ~= nil and settings[key] == false
end

ns.UnreadVisibility = UnreadVisibility
return UnreadVisibility
