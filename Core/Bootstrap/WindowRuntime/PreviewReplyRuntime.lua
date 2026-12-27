local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Guards = ns.PublicApiGuards or require("WhisperMessenger.Core.PublicApi.Guards")
local SendHandler = ns.BootstrapSendHandler or require("WhisperMessenger.Core.Bootstrap.SendHandler")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local GuildPreview = ns.BootstrapWindowRuntimeGuildPreview or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildPreview")
local ConversationSnapshot = ns.ConversationSnapshot or require("WhisperMessenger.Model.ConversationSnapshot")

local PreviewReplyRuntime = {}

local function findContact(contacts, conversationKey)
  for _, contact in ipairs(contacts or {}) do
    if contact.conversationKey == conversationKey then
      return contact
    end
  end
  return nil
end

-- Runtime side of the reply row under the widget / minimap message preview.
-- meta is the preview table ({ conversationKey, sentAt, channel }). submit
-- never checks Guards.IsRefused: a reply in combat with the window closed is
-- the main use, and under a lock the send path queues a whisper and refuses
-- a guild line, whose text then stays in the row.
-- Nothing here opens the window except open().
function PreviewReplyRuntime.Create(options)
  local runtime = options.runtime
  local accountState = options.accountState or {}
  local buildContacts = options.buildContacts
  local onSend = options.onSend
  local setDraft = options.setDraft
  local acknowledgeThrough = options.acknowledgeThrough
  local refreshWindow = options.refreshWindow
  local openConversation = options.openConversation

  -- A reply typed during login outlives the guild chat's first key.
  local function keyOf(meta)
    return ConversationKey.Follow(runtime, meta.conversationKey)
  end

  local function submit(meta, text)
    local contact = findContact(buildContacts(), keyOf(meta))
    if contact == nil then
      return false
    end
    -- A card held while the player changed guild: the game would send the text
    -- to the new one. The key tells them apart also before the name is known.
    if contact.channel == "GUILD" and contact.conversationKey ~= GuildPreview.LiveKey(runtime) then
      return false
    end

    -- Built from the contact (not the preview), so channel, BN ids and guid
    -- always match the window's send.
    local accepted = onSend(ConversationSnapshot.SendPayload(contact, text))
    if accepted == false then
      return false
    end

    -- Only the answered message: a newer one from someone else still shows.
    acknowledgeThrough(meta.sentAt)
    return true
  end

  local function saveDraft(meta, text)
    setDraft(keyOf(meta), text)
  end

  local function dismissThrough(meta)
    acknowledgeThrough(meta.sentAt)
    refreshWindow()
  end

  local function open(meta, text)
    local key = keyOf(meta)
    if key == nil or Guards.IsRefused(runtime) then
      return false
    end
    if Guards.IsNonEmptyString(text) then
      setDraft(key, text)
    end
    return openConversation(key) == true
  end

  local quickReply = {
    isEnabled = function()
      local settings = accountState.settings
      return type(settings) == "table" and settings.widgetPreviewReply == true
    end,
    getLockReasonText = function()
      local reason = SendHandler.LockReason(runtime)
      return reason and Localization.Text(reason) or nil
    end,
    onSubmit = submit,
    onSaveDraft = saveDraft,
    onDismissThrough = dismissThrough,
    onOpen = open,
    onRefresh = function()
      refreshWindow()
    end,
  }

  return {
    submit = submit,
    saveDraft = saveDraft,
    dismissThrough = dismissThrough,
    open = open,
    quickReply = quickReply,
  }
end

ns.BootstrapWindowRuntimePreviewReplyRuntime = PreviewReplyRuntime

return PreviewReplyRuntime
