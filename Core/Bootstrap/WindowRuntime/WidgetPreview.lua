local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local AlertPolicy = ns.AlertPolicy or require("WhisperMessenger.Model.AlertPolicy")
local DisplayName = ns.DisplayName or require("WhisperMessenger.Util.DisplayName")
local AddonGreetingText = ns.ChatBubbleAddonGreetingText or require("WhisperMessenger.UI.ChatBubble.AddonGreetingText")
local GuildPreview = ns.BootstrapWindowRuntimeGuildPreview or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildPreview")

local WidgetPreview = {}

-- Within the same second the higher line ID is the newer line; a line without
-- one counts as the older.
local function isNewer(preview, other)
  if preview.sentAt ~= other.sentAt then
    return preview.sentAt > other.sentAt
  end
  return (tonumber(preview.lineID) or 0) > (tonumber(other.lineID) or 0)
end

-- options: accountState, badgeFilter, runtime (its guild chat takes part) and
-- runtimeStore (default: the runtime's store).
function WidgetPreview.Create(options)
  options = options or {}

  local accountState = options.accountState or {}
  local runtime = options.runtime
  local runtimeStore = options.runtimeStore or (runtime and runtime.store) or {}
  local badgeFilter = options.badgeFilter or BadgeFilter

  -- The newest whisper and its chat.
  local function findLatestWhisper(contacts, includeQuiet)
    local storeConversations = runtimeStore.conversations or {}
    local savedConversations = accountState.conversations or {}
    local latest = nil
    local latestChat

    for _, item in ipairs(contacts or {}) do
      local conversation = savedConversations[item.conversationKey] or storeConversations[item.conversationKey]
      -- Of the group chats only the player's own guild can show, and only
      -- when they turned it on: GuildPreview picks that line. Muted whispers
      -- and message requests never pop the preview.
      if not badgeFilter.IsGroupChannel(item.channel) and (includeQuiet or AlertPolicy.ShouldAlert(conversation, accountState.settings)) then
        local sentAt = conversation and tonumber(conversation.lastIncomingAt) or nil
        local messageText = conversation and conversation.lastIncomingPreview or nil
        if sentAt and type(messageText) == "string" and messageText ~= "" then
          local senderName = DisplayName.Format(conversation.lastIncomingSender or item.displayName or conversation.displayName)
          if type(senderName) == "string" and senderName ~= "" then
            if latest == nil or sentAt > latest.sentAt then
              latestChat = conversation
              latest = {
                sentAt = sentAt,
                lineID = conversation.lastIncomingLineID,
                conversationKey = item.conversationKey,
                senderName = senderName,
                messageText = AddonGreetingText.ForIncomingPreview(conversation, messageText),
                classTag = item.classTag or conversation.classTag,
                channel = item.channel,
              }
            end
          end
        end
      end
    end

    return latest, latestChat
  end

  -- includeQuiet: also count muted chats, message requests and the player's
  -- guild whatever its settings (used to acknowledge, so unmuting, accepting
  -- or switching it on later never pops a message that was already on screen).
  local function findLatestIncomingPreview(contacts, includeQuiet)
    local latest, latestChat = findLatestWhisper(contacts, includeQuiet)
    local guild = GuildPreview.Candidate(runtime, accountState.settings, includeQuiet)
    if guild and (latest == nil or isNewer(guild, latest)) then
      return guild
    end

    -- Switching back to Groups after reading a whisper must not replay it.
    -- Check after choosing the latest so no older card takes its place.
    if not includeQuiet and latestChat and latestChat.unreadCount == 0 then
      return nil
    end
    return latest
  end

  local function buildLatestIncomingPreview(contacts)
    GuildPreview.NoteLiveKey(runtime)
    if accountState.settings and accountState.settings.showWidgetMessagePreview == false then
      return nil
    end

    local acknowledgedAt = tonumber(accountState.widgetPreviewAcknowledgedAt)
    local latest = findLatestIncomingPreview(contacts)
    if latest and acknowledgedAt and latest.sentAt <= acknowledgedAt then
      return nil
    end

    return latest
  end

  -- Acknowledge one message (the one being answered) without touching newer ones.
  local function acknowledgeWidgetPreviewThrough(sentAt)
    local stamp = tonumber(sentAt)
    if stamp == nil then
      return
    end

    local acknowledgedAt = tonumber(accountState.widgetPreviewAcknowledgedAt) or 0
    if stamp > acknowledgedAt then
      accountState.widgetPreviewAcknowledgedAt = stamp
    end
  end

  -- closedSentAt: the message on the card that was closed (nil: the messenger
  -- opened or closed). A newer one that could show still waits for its redraw:
  -- guild lines take a moment.
  local function acknowledgeLatestWidgetPreview(contacts, closedSentAt)
    local showable = closedSentAt and findLatestIncomingPreview(contacts)
    if showable and showable.sentAt > closedSentAt then
      acknowledgeWidgetPreviewThrough(closedSentAt)
      return
    end
    local latest = findLatestIncomingPreview(contacts, true)
    acknowledgeWidgetPreviewThrough(latest and latest.sentAt)
  end

  return {
    findLatestIncomingPreview = findLatestIncomingPreview,
    buildLatestIncomingPreview = buildLatestIncomingPreview,
    acknowledgeLatestWidgetPreview = acknowledgeLatestWidgetPreview,
    acknowledgeWidgetPreviewThrough = acknowledgeWidgetPreviewThrough,
  }
end

ns.BootstrapWindowRuntimeWidgetPreview = WidgetPreview

return WidgetPreview
