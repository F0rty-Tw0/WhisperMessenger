local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Identity = ns.Identity or require("WhisperMessenger.Model.Identity")
local MessageMetadata = ns.ConversationStoreMessageMetadata or require("WhisperMessenger.Model.ConversationStore.MessageMetadata")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")
local DisplayName = ns.DisplayName or require("WhisperMessenger.Util.DisplayName")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The guild line that may show in the widget preview: only the guild of the
-- character being played, and only while the player turned it on.
local GuildPreview = {}

local GUILD = "GUILD"

function GuildPreview.IsOn(settings)
  return type(settings) == "table" and settings.widgetPreviewGuild == true
end

local function canShow(settings)
  return GuildPreview.IsOn(settings) and settings.showWidgetMessagePreview ~= false and settings.showGroupChats ~= false
end

-- The chat of the guild the character is in now. Before the game names it,
-- only this login's own chat counts: older unnamed history may be another
-- guild's.
function GuildPreview.LiveKey(runtime)
  local store = runtime and runtime.store
  if store == nil then
    return nil
  end
  if Identity.PlayerGuildName() == nil then
    return store.pendingGuildKey
  end
  return (ConversationKey.Resolve(runtime, GUILD))
end

-- Remembers the live guild the icons are drawn for; true when it changed.
function GuildPreview.NoteLiveKey(runtime)
  local key = GuildPreview.LiveKey(runtime)
  if runtime == nil or runtime.iconGuildKey == key then
    return false
  end
  runtime.iconGuildKey = key
  return true
end

-- Whether a line in chat key redraws the icons while the messenger is closed.
function GuildPreview.RefreshesWhileClosed(runtime, key, settings)
  return canShow(settings) and key == GuildPreview.LiveKey(runtime)
end

local function newestIncoming(messages)
  for index = #messages, 1, -1 do
    if MessageMetadata.IsIncomingUser(messages[index]) then
      return messages[index]
    end
  end
  return nil
end

-- The newest line naming the player among the newest unreadCount incoming ones.
local function newestUnreadMention(messages, unreadCount)
  local left = unreadCount
  for index = #messages, 1, -1 do
    if left <= 0 then
      return nil
    end
    local message = messages[index]
    if MessageMetadata.IsIncomingUser(message) then
      if message.mention then
        return message
      end
      left = left - 1
    end
  end
  return nil
end

local function qualifyingLine(conversation, settings)
  local unreadCount = tonumber(conversation.unreadCount) or 0
  if not canShow(settings) or unreadCount <= 0 or UnreadVisibility.IsHidden(conversation, settings) then
    return nil
  end
  if conversation.muted == true then
    return newestUnreadMention(conversation.messages or {}, unreadCount)
  end
  return newestIncoming(conversation.messages or {})
end

local function isText(value)
  return type(value) == "string" and value ~= ""
end

-- The preview of the live guild's chat, or nil. includeQuiet: its newest
-- incoming line whatever the settings, mute or unread count say (used to
-- acknowledge).
function GuildPreview.Candidate(runtime, settings, includeQuiet)
  if not includeQuiet and not canShow(settings) then
    return nil
  end
  local key = GuildPreview.LiveKey(runtime)
  local conversation = key and runtime.store.conversations[key]
  if not conversation then
    return nil
  end
  local line
  if includeQuiet then
    line = newestIncoming(conversation.messages or {})
  else
    line = qualifyingLine(conversation, settings)
  end
  local sentAt = line and tonumber(line.sentAt)
  -- Sender and class are the line's: the chat's own follow its last line of
  -- any direction.
  if not (line and sentAt and isText(line.text) and isText(line.playerName)) then
    return nil
  end
  return {
    sentAt = sentAt,
    lineID = line.lineID,
    conversationKey = key,
    senderName = DisplayName.Format(line.playerName) .. " (" .. Localization.Text("Guild") .. ")",
    messageText = line.text,
    classTag = line.classTag,
    channel = GUILD,
  }
end

ns.BootstrapWindowRuntimeGuildPreview = GuildPreview
return GuildPreview
