local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelType = ns.ChannelType or require("WhisperMessenger.Model.Identity.ChannelType")

local BadgeFilter = {}

-- Tells group chats from whispers. Only the known group channel values are
-- group chats; anything else is a whisper, the legacy "WOW" and "BN" included.
local function isGroupChannel(channel)
  return ChannelType.GROUP_CHANNELS[channel] == true
end

-- IsGroupChannel returns true for a group chat's channel and false for a
-- whisper's: nil, "WOW", "BN", WHISPER, BN_WHISPER.
function BadgeFilter.IsGroupChannel(channel)
  return isGroupChannel(channel)
end

-- Muted conversations and message requests keep their own row count but
-- never feed an aggregate badge. A mention breaks through mute. A chat type
-- hidden in settings (unreadHidden) shows no count anywhere.
local function badgeUnread(contact)
  if contact.isRequest == true or (contact.muted == true and contact.hasUnreadMention ~= true) then
    return 0
  end
  if contact.unreadHidden == true then
    return 0
  end
  return tonumber(contact.unreadCount) or 0
end

-- The unread count a contact adds to badges and "jump to unread".
BadgeFilter.BadgeUnread = badgeUnread

-- SumWhisperUnread returns the aggregate unread count across all contacts
-- that are NOT group conversations. Used for the Whispers tab label counter;
-- group conversations are intentionally excluded, they have their own tab.
-- Nil, unknown, or legacy channel values ("WOW", "BN") are treated as
-- whispers and DO count toward the total.
function BadgeFilter.SumWhisperUnread(contacts)
  local total = 0
  for _, contact in ipairs(contacts or {}) do
    if not isGroupChannel(contact.channel) then
      total = total + badgeUnread(contact)
    end
  end
  return total
end

-- SumGroupUnread returns the aggregate unread count across all group
-- conversations only. Used for the Groups tab label counter; channel chats
-- in the Channels tab count there instead.
function BadgeFilter.SumGroupUnread(contacts)
  local total = 0
  for _, contact in ipairs(contacts or {}) do
    if isGroupChannel(contact.channel) and contact.inChannelsTab ~= true then
      total = total + badgeUnread(contact)
    end
  end
  return total
end

-- SumChannelUnread feeds the Channels tab counter.
function BadgeFilter.SumChannelUnread(contacts)
  local total = 0
  for _, contact in ipairs(contacts or {}) do
    if contact.inChannelsTab == true then
      total = total + badgeUnread(contact)
    end
  end
  return total
end

-- SumRequestUnread feeds only the (dim) Requests tab counter.
function BadgeFilter.SumRequestUnread(contacts)
  local total = 0
  for _, contact in ipairs(contacts or {}) do
    if contact.isRequest == true then
      total = total + (tonumber(contact.unreadCount) or 0)
    end
  end
  return total
end

-- The unread count a contact adds to the widget and minimap icons. The setting
-- half of that rule is UnreadVisibility.CountsOnIcons (countsOnIcons here);
-- this adds what only the list item knows: mute, message requests, and groups
-- the player left or that belong to another character. The player cannot answer
-- in those groups, so their old lines must not keep the icons lit.
-- Takes list items only: a raw saved conversation carries ownerProfileId for
-- the player's own groups too, so they would count as another character's.
function BadgeFilter.IconUnread(contact)
  if contact.countsOnIcons ~= true then
    return 0
  end
  if isGroupChannel(contact.channel) and (contact.leftGroup == true or contact.ownerProfileId ~= nil) then
    return 0
  end

  return badgeUnread(contact)
end

local function sumIcon(contacts, wantGroups)
  local total = 0
  for _, contact in ipairs(contacts or {}) do
    if isGroupChannel(contact.channel) == wantGroups then
      total = total + BadgeFilter.IconUnread(contact)
    end
  end

  return total
end

function BadgeFilter.SumIconWhispers(contacts)
  return sumIcon(contacts, false)
end

function BadgeFilter.SumIconGroups(contacts)
  return sumIcon(contacts, true)
end

-- First counted chat in list order, or nil.
local function firstIconContact(contacts, wantGroups)
  for _, contact in ipairs(contacts or {}) do
    if isGroupChannel(contact.channel) == wantGroups and BadgeFilter.IconUnread(contact) > 0 then
      return contact
    end
  end

  return nil
end

function BadgeFilter.FirstIconGroupKey(contacts)
  local group = firstIconContact(contacts, true)
  return group and group.conversationKey
end

function BadgeFilter.FirstIconWhisper(contacts)
  return firstIconContact(contacts, false)
end

ns.ToggleIconBadgeFilter = BadgeFilter
return BadgeFilter
