local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")

-- Opens a guild chat in the messenger, and toggles the current guild's chat
-- for the Toggle Guild Chat key.
local GuildChatToggle = {}

-- options: runtime, accountState, selectConversation.
function GuildChatToggle.Create(options)
  local runtime = options.runtime
  local accountState = options.accountState
  local selectConversation = options.selectConversation
  local lastOpenedGuild

  -- Only a live guild name can identify the player's guild across alts.
  local function liveGuild()
    local settings = accountState.settings
    if settings and settings.showGroupChats == false then
      return nil
    end
    local key, _, _, name = ConversationKey.Resolve(runtime, "GUILD")
    if name then
      return key, name
    end
    return nil
  end

  local function isSelected(key)
    local window = runtime.window
    return key ~= nil and runtime.activeConversationKey == key and window ~= nil and window.getTabMode() == "groups"
  end

  -- Opens the guild chat `key`. Only the live guild's chat gets a name and an
  -- owner: any other one (this login's chat before the name is known) keeps
  -- what it has.
  local function openGuildKey(key)
    runtime.ensureWindow()
    runtime.window.hidePanel(true)
    -- The tab opens on this chat, not on its last one, which would be read
    -- unseen. Set before the window shows, so its first draw is on Groups.
    runtime.window.setTabMode("groups", key)
    if not runtime.isWindowVisible() then
      runtime.setWindowVisible(true, { selectionFollows = true })
    end
    local guild = Store.EnsureConversation(runtime.store, key, { channel = "GUILD" })
    lastOpenedGuild = key
    local liveKey, liveName = liveGuild()
    if key == liveKey then
      guild.guildName = liveName
      guild.ownerProfileId = runtime.localProfileId
    end
    selectConversation(key)
    return true
  end

  -- Opens the chat of a preview card when it is a guild chat, else returns
  -- false. The card may still carry the key from before the name arrived.
  local function openGuildCard(cardKey)
    local key = ConversationKey.Follow(runtime, cardKey)
    local conversation = key and runtime.store and Store.Find(runtime.store, key)
    if not conversation or conversation.channel ~= "GUILD" then
      return false
    end
    return openGuildKey(key)
  end

  -- Opens and closes everywhere, combat and content restrictions included,
  -- like the widget and the Toggle Window key.
  local function toggle()
    local key = liveGuild()
    if not key then
      return
    end
    -- Settings hold read state but leave the current chat selected.
    if runtime.isWindowVisible() and isSelected(key) and runtime.window.isConversationPaneShown() then
      runtime.toggle()
      return
    end
    openGuildKey(key)
  end

  return {
    toggle = toggle,
    openGuildKey = openGuildKey,
    openGuildCard = openGuildCard,
    -- True while the guild chat opened last is still the selected chat, also
    -- after the window closed.
    isGuildSelected = function()
      return isSelected(ConversationKey.Follow(runtime, lastOpenedGuild))
    end,
  }
end

ns.BootstrapWindowRuntimeGuildChatToggle = GuildChatToggle
return GuildChatToggle
