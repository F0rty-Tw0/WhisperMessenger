local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local GuildWidget = ns.GuildWidget or require("WhisperMessenger.UI.ToggleIcon.GuildWidget")
local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local ChatCover = ns.BootstrapWindowCoordinatorChatCover or require("WhisperMessenger.Core.Bootstrap.WindowCoordinator.ChatCover")
local Guards = ns.PublicApiGuards or require("WhisperMessenger.Core.PublicApi.Guards")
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

  local function toggleGuild()
    local key, name = currentGuild()
    if not key or Guards.IsRefused(runtime) then
      return
    end
    if runtime.isConversationOpen(key) then
      runtime.toggle()
      return
    end
    runtime.ensureWindow()
    ChatCover.ShowTab(runtime.window, "groups", key)
    -- Show the correct tab on the first refresh, so a waiting whisper keeps its timer.
    if not runtime.isWindowVisible() then
      openedFromGuild = true
      runtime.setWindowVisible(true)
    end
    local guild = Store.EnsureConversation(runtime.store, key, { channel = "GUILD" })
    guild.guildName = name
    selectConversation(key)
  end

  local function applySavedSpot()
    if not widget then
      return
    end
    local spot = slots.read("guildIcon")
    if not spot or not spot.anchorPoint then
      spot = GuildWidget.DefaultSpot(slots.read("icon"), settings.iconSize)
    end
    IconPosition.Apply(widget, spot, options.uiParent)
  end

  -- The detached card belongs to whispers. Guild always stays by its button.
  local function previewPosition()
    local position = IconRuntime.ResolvePreviewPosition(settings)
    return position == "detached" and "right" or position
  end

  local function ensureWidget()
    if not widget then
      widget = GuildWidget.Create(options.uiFactory, options.uiParent, settings, {
        onOpen = toggleGuild,
        getPreviewPosition = previewPosition,
        getPreviewAutoDismissSeconds = function()
          return IconRuntime.ResolveAutoDismissSeconds(settings)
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
    local unread = guild and BadgeFilter.BadgeUnread(guild) or 0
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
    elseif key == "widgetPreviewPosition" and widget then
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
