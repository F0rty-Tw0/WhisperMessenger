local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local GuildWidget = ns.GuildWidget or require("WhisperMessenger.UI.ToggleIcon.GuildWidget")
local Guards = ns.PublicApiGuards or require("WhisperMessenger.Core.PublicApi.Guards")
local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")
local GameChatRead = ns.BootstrapGameChatRead or require("WhisperMessenger.Core.Bootstrap.GameChatRead")
local IconMode = ns.BootstrapWindowRuntimeIconMode or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconMode")
local IconRuntime = ns.BootstrapWindowRuntimeIconRuntime or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconRuntime")
local IconPosition = ns.BootstrapWindowRuntimeIconPosition or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconPosition")

local GuildWidgetRuntime = {}

local APPEARANCE_KEYS = {
  iconSize = true,
  iconBorder = true,
  iconBorderThemed = true,
  iconDesaturated = true,
  widgetStrata = true,
  widgetTransparency = true,
  lockToggleIcon = true,
  showUnreadBadge = true,
}

function GuildWidgetRuntime.Create(options, selectConversation)
  local runtime = options.runtime
  local settings = options.accountState.settings or {}
  local slots = options.positionSlots
  local widget
  local displayedGuild
  local lastOpenedGuild
  local openedFromGuild = false

  -- Only a live guild name can identify the player's guild across alts.
  local function currentGuild()
    if settings.showGroupChats ~= false then
      local key, _, _, name = ConversationKey.Resolve(runtime, "GUILD")
      if name then
        return key, name
      end
    end
  end

  local function isGuildSelected(key)
    local window = runtime.window
    return key ~= nil and runtime.activeConversationKey == key and window and window.getTabMode() == "groups"
  end

  local function openGuild(key, name)
    runtime.ensureWindow()
    runtime.window.hidePanel(true)
    runtime.window.setTabMode("groups", key)
    -- Show the correct tab on the first refresh, so a waiting whisper keeps its timer.
    if not runtime.isWindowVisible() then
      openedFromGuild = true
      runtime.setWindowVisible(true, { selectionFollows = true })
    end
    local guild = Store.EnsureConversation(runtime.store, key, { channel = "GUILD" })
    lastOpenedGuild = key
    guild.guildName = name
    guild.ownerProfileId = runtime.localProfileId
    selectConversation(key)
  end

  -- Opens and closes everywhere, content restrictions included, like the
  -- whisper button and the Toggle Window key.
  local function toggleGuild()
    local key, name = currentGuild()
    if not key then
      return
    end
    -- Settings hold read state but leave the current chat selected.
    if runtime.isWindowVisible() and isGuildSelected(key) and runtime.window.isConversationPaneShown() then
      runtime.toggle()
      return
    end
    openGuild(key, name)
  end

  -- While settings cover the chat, a line shows its card although Guild is
  -- already open, so the card only opens. Refused under content restrictions
  -- like a whisper card. Returns true when it opened.
  local function openPreview()
    local key, name = currentGuild()
    if not key or Guards.IsContentRestricted(runtime) then
      return false
    end
    openGuild(key, name)
    return true
  end

  local function applySavedSpot()
    if not widget then
      return
    end
    local spot = slots.read("guildIcon")
    if not spot or not spot.anchorPoint then
      spot = GuildWidget.DefaultSpot(slots.read("icon"), settings.iconSize)
      slots.write("guildIcon", spot)
    end
    IconPosition.Apply(widget, spot, options.uiParent)
  end

  -- The detached card belongs to whispers. Guild always stays by its button.
  local function previewPosition()
    local position = settings.guildPreviewPosition or "right"
    return position == "detached" and "right" or position
  end

  local function ensureWidget()
    if not widget then
      widget = GuildWidget.Create(options.uiFactory, options.uiParent, settings, {
        onToggle = toggleGuild,
        onOpenPreview = openPreview,
        getPreviewPosition = previewPosition,
        getPreviewAutoDismissSeconds = function()
          return IconRuntime.ResolveAutoDismissSeconds(settings, "guildPreviewAutoDismissSeconds")
        end,
        onMarkRead = function()
          local keyToRead = currentGuild()
          if keyToRead then
            GameChatRead.Mark(runtime, keyToRead)
          end
        end,
        onPositionChanged = function(spot)
          slots.write("guildIcon", spot)
        end,
      })
      applySavedSpot()
    end
  end

  -- Badge refreshes never replay history. Only ingest supplies a new line.
  local function refresh(incomingKey, message)
    local mode = IconMode.Resolve(settings)
    local key = settings.showGuildWidget == true and IconMode.ShowsWidget(mode) and currentGuild()
    if widget and key ~= displayedGuild then
      widget.hidePreview()
    end
    displayedGuild = key
    if not key then
      if widget then
        widget.frame:Hide()
      end
      return
    end
    ensureWidget()
    local guild = Store.Find(runtime.store, key)
    local unread = guild and not UnreadVisibility.IsHidden(guild, settings) and BadgeFilter.BadgeUnread(guild) or 0
    widget.setUnreadCount(unread)
    widget.frame:Show()
    if not guild or not message or incomingKey ~= key or unread == 0 or settings.showGuildPreview == false then
      return
    end
    if not guild.muted or message.mention then
      widget.showPreview(message)
    end
  end

  local function refreshTheme()
    if widget then
      widget.refreshTheme()
    end
  end

  local function onSettingChanged(key)
    if key == "showGuildWidget" or key == "showGroupChats" then
      refresh()
    elseif key == "showGuildPreview" and widget and settings.showGuildPreview == false then
      widget.hidePreview()
    elseif key == "guildPreviewPosition" and widget then
      widget.applyPreviewPosition(previewPosition())
    elseif APPEARANCE_KEYS[key] then
      refreshTheme()
      if key == "iconSize" then
        applySavedSpot()
      end
    end
  end

  return {
    toggle = toggleGuild,
    isGuildSelected = function()
      return isGuildSelected(lastOpenedGuild)
    end,
    keepsWhisperPreview = function()
      return openedFromGuild and runtime.window.getTabMode() == "groups"
    end,
    openingIcon = function()
      return openedFromGuild and widget and widget.frame:IsShown() and widget or nil
    end,
    onWindowHidden = function()
      openedFromGuild = false
    end,
    refresh = refresh,
    refreshTheme = refreshTheme,
    onSettingChanged = onSettingChanged,
    applySavedSpot = applySavedSpot,
  }
end

ns.BootstrapWindowRuntimeGuildWidgetRuntime = GuildWidgetRuntime
return GuildWidgetRuntime
