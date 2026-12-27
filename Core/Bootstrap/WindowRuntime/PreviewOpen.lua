local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Guards = ns.PublicApiGuards or require("WhisperMessenger.Core.PublicApi.Guards")
local ConversationSelector = ns.BootstrapWindowRuntimeConversationSelector
  or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.ConversationSelector")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local WhoTriggers = ns.BootstrapWindowRuntimeWhoTriggers or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.WhoTriggers")

local PreviewOpen = {}

-- Left-click on the widget, minimap or detached preview: open the messenger on
-- the chat it shows. Same refusals as OpenConversation. Opening the window
-- acknowledges the preview and the selection's refresh clears it. runtime
-- members are read at click time: they are bound after this is built.
-- The card passes the conversationKey it shows; without one the latest
-- preview's chat opens. Returns true when the chat was opened.
function PreviewOpen.Create(options)
  local runtime = options.runtime
  local buildContacts = options.buildContacts
  local buildLatestIncomingPreview = options.buildLatestIncomingPreview
  local selectConversation = options.selectConversation

  local function openChat(conversationKey)
    -- A click on a preview card is a hardware event: ask /who inside it, before
    -- the window opens. Asked after the open, the game blocked SendWho.
    WhoTriggers.AskFor(runtime, conversationKey)
    runtime.ensureWindow()
    runtime.setWindowVisible(true, { selectionFollows = true })
    local window = runtime.window
    if window and window.hidePanel then
      window.hidePanel(true)
    end
    ConversationSelector.ShowTabFor(runtime, window, conversationKey)
    selectConversation(conversationKey)
    return true
  end

  local function isGuildChat(conversationKey)
    local conversation = runtime.store and Store.Find(runtime.store, conversationKey)
    return conversation ~= nil and conversation.channel == "GUILD"
  end

  local function openPreview(conversationKey)
    if Guards.IsRefused(runtime) then
      return false
    end

    if conversationKey == nil then
      local preview = buildLatestIncomingPreview(buildContacts())
      conversationKey = preview and preview.conversationKey or nil
    end
    if conversationKey == nil then
      return false
    end

    -- The card may still carry the key from before the guild name arrived.
    conversationKey = ConversationKey.Follow(runtime, conversationKey)
    -- Never through openChat: its open acknowledges every card, even when the
    -- messenger was open already, and it knows no Groups tab.
    if isGuildChat(conversationKey) then
      return runtime.guildChat.openGuildKey(conversationKey)
    end
    return openChat(conversationKey)
  end

  -- A click on the widget opens the chat directly: the widget is a toggle,
  -- allowed in combat and under content restrictions.
  return openPreview, openChat
end

ns.BootstrapWindowRuntimePreviewOpen = PreviewOpen

return PreviewOpen
