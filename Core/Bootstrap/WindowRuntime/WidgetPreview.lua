local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local AlertPolicy = ns.AlertPolicy or require("WhisperMessenger.Model.AlertPolicy")
local DisplayName = ns.DisplayName or require("WhisperMessenger.Util.DisplayName")
local AddonGreetingText = ns.ChatBubbleAddonGreetingText or require("WhisperMessenger.UI.ChatBubble.AddonGreetingText")

local WidgetPreview = {}

-- ESC and close-all can bypass setWindowVisible, so both paths use this rule.
function WidgetPreview.AcknowledgeWindowChange(options)
  local guild = options.runtime.guildWidget
  if not (guild and guild.keepsWhisperPreview()) then
    options.acknowledgeLatestWidgetPreview(options.buildContacts())
  end
end

function WidgetPreview.Create(options)
  options = options or {}

  local accountState = options.accountState or {}
  local runtimeStore = options.runtimeStore or {}
  local badgeFilter = options.badgeFilter or BadgeFilter

  -- includeQuiet: also count muted chats and message requests (used to
  -- acknowledge, so unmuting or accepting later never pops a message that
  -- was already on screen).
  local function findLatestIncomingPreview(contacts, includeQuiet)
    local storeConversations = runtimeStore.conversations or {}
    local savedConversations = accountState.conversations or {}
    local latest = nil
    local latestChat

    for _, item in ipairs(contacts or {}) do
      local conversation = savedConversations[item.conversationKey] or storeConversations[item.conversationKey]
      -- Only whispers share this acknowledgement timestamp. Guild previews
      -- are driven by live lines and never enter the whisper queue.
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

    -- Switching back to Groups after reading a whisper must not replay it.
    -- Check after choosing the latest so no older card takes its place.
    if not includeQuiet and latestChat and latestChat.unreadCount == 0 then
      return nil
    end
    return latest
  end

  local function buildLatestIncomingPreview(contacts)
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

  local function acknowledgeLatestWidgetPreview(contacts)
    local latest = findLatestIncomingPreview(contacts, true)
    if latest == nil then
      return
    end

    local acknowledgedAt = tonumber(accountState.widgetPreviewAcknowledgedAt) or 0
    if latest.sentAt > acknowledgedAt then
      accountState.widgetPreviewAcknowledgedAt = latest.sentAt
    end
  end

  -- Acknowledge one whisper (the one being answered) without touching newer ones.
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

  return {
    findLatestIncomingPreview = findLatestIncomingPreview,
    buildLatestIncomingPreview = buildLatestIncomingPreview,
    acknowledgeLatestWidgetPreview = acknowledgeLatestWidgetPreview,
    acknowledgeWidgetPreviewThrough = acknowledgeWidgetPreviewThrough,
  }
end

ns.BootstrapWindowRuntimeWidgetPreview = WidgetPreview

return WidgetPreview
