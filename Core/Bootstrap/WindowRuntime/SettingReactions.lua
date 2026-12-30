local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ConversationSnapshot = ns.ConversationSnapshot or require("WhisperMessenger.Model.ConversationSnapshot")
local CurrentGroupChat = ns.CurrentGroupChat or require("WhisperMessenger.Core.CurrentGroupChat")
local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local Badge = ns.Badge or require("WhisperMessenger.UI.Badge")

-- What a saved setting does right away, without a reload. One table per
-- concern; SettingsHandler calls each of them for every changed key.
local SettingReactions = {}

-- "Esc closes the window": flipping it re-lists the open window and hands the
-- Esc key back or takes it again right away.
local EscapeSetting = {}

-- Applies key when it is the Esc setting; other keys are ignored.
function EscapeSetting.Apply(runtime, key)
  local window = runtime.window
  if key == "escapeClosesWindow" and window and window.refreshEscapeSetting then
    window.refreshEscapeSetting()
  end
end

-- "Lock window position": drags read the setting themselves; only the resize
-- corner has to show or hide right away.
local WindowLockSetting = {}

function WindowLockSetting.Apply(runtime, key)
  local window = runtime.window
  if key == "lockWindowPosition" and window and window.refreshWindowLock then
    window.refreshWindowLock()
  end
end

-- The unread badge colors: the theme gets both saved values, then every badge
-- repaints. Nothing else uses them, so the window needs no refresh.
local BadgeColorSetting = {}

function BadgeColorSetting.Apply(theme, key, accountSettings)
  if key ~= "badgeColor" and key ~= "badgeTextColor" then
    return
  end
  if theme.SetBadgeColors then
    theme.SetBadgeColors(accountSettings.badgeColor, accountSettings.badgeTextColor)
  end
  Badge.RepaintAll()
end

-- Pushes the settings that change how sender names look into DisplayName.
local DisplayNameSetting = {}

-- Returns true when key is a display name setting and was applied.
function DisplayNameSetting.Apply(displayName, key, value, seenLevelEvents)
  if not (displayName and displayName.Configure) then
    return false
  end
  if key == "hideBattleTagNumbers" then
    displayName.Configure({ hideBattleTagNumbers = value ~= false })
    return true
  end
  if key == "showPlayerLevels" then
    displayName.Configure({ showPlayerLevels = value == true })
    if seenLevelEvents and seenLevelEvents.SetEnabled then
      seenLevelEvents.SetEnabled(value == true)
    end
    return true
  end
  return false
end

-- Settings whose change repaints the open window (contacts, bubbles, labels).
local RefreshingSettings = {}

local REFRESHING_KEYS = {
  hideMessagePreview = true,
  hideBattleTagNumbers = true,
  showPlayerLevels = true,
  whoLookups = true,
  showRelationshipMarks = true,
  showWidgetMessagePreview = true,
  widgetPreviewGuild = true,
  widgetPreviewReply = true,
  fontFamily = true,
  fontSize = true,
  fontOutline = true,
  fontColor = true,
  bubbleColorPreset = true,
  timeFormat = true,
  timeSource = true,
  interfaceLanguage = true,
  enabledChannels = true,
  showInviteLink = true,
  showChannelContext = true,
  showTwitchEmotes = true,
  unreadCountWhispers = true,
  unreadCountGuild = true,
  unreadCountGroups = true,
  unreadCountCommunities = true,
}

function RefreshingSettings.Has(key)
  return key ~= nil and REFRESHING_KEYS[key] == true
end

-- What a changed Icons-page setting does to the floating widget and the
-- minimap button once the value is saved. Either icon may be absent.
local IconSettingReactions = {}

function IconSettingReactions.Apply(key, value, icon, minimap)
  if key == "iconDesaturated" then
    if icon and icon.refreshDesaturation then
      icon.refreshDesaturation()
    end
    if minimap and minimap.refreshDesaturation then
      minimap.refreshDesaturation()
    end
  end
  -- Widget-only looks: the minimap always wears the gold ring.
  local repaintsIcon = key == "iconBorder" or key == "iconBorderThemed" or key == "iconBackground" or key == "widgetShape"
  if repaintsIcon and icon and icon.refreshTheme then
    icon.refreshTheme()
  end
  if key == "widgetTransparency" and icon and icon.refreshTransparency then
    icon.refreshTransparency()
  end
  if key == "lockToggleIcon" and icon and icon.refreshLockGlyph then
    icon.refreshLockGlyph()
  end

  -- Widget-only: the minimap button and the preview card keep their strata.
  if key == "widgetStrata" and icon and icon.applyStrata then
    icon.applyStrata(value)
  end

  if key == "widgetPreviewPosition" then
    if icon and icon.applyPreviewPosition then
      icon.applyPreviewPosition(value)
    end
    if minimap and minimap.applyPreviewPosition then
      minimap.applyPreviewPosition(value)
    end
  end
end

-- Settings that show or hide a contacts tab. Turning a tab off while it is
-- open falls back to the whispers tab with no chat open there: settings can
-- cover the chat, so opening the tab's last one would read lines not yet seen.
local TabVisibilitySetting = {}

local function leaveTab(window, tabMode)
  if window and window.getTabMode and window.getTabMode() == tabMode and window.setTabMode then
    window.setTabMode("whispers", false)
  end
end

local function refreshToggles(window)
  if window and window.refreshTabToggleVisibility then
    window.refreshTabToggleVisibility()
  end
end

local function refreshWindow(runtime)
  if runtime.refreshWindow then
    runtime.refreshWindow()
  end
end

-- Applies key when it is a tab visibility setting; other keys are ignored.
function TabVisibilitySetting.Apply(runtime, accountSettings, key, value)
  local window = runtime.window
  if key == "showGroupChats" then
    if value == false then
      leaveTab(window, "groups")
    else
      CurrentGroupChat.Sync(runtime)
    end
    refreshToggles(window)
    refreshWindow(runtime)
  elseif key == "requestsInbox" then
    if value ~= true then
      leaveTab(window, "requests")
    end
    refreshToggles(window)
    refreshWindow(runtime)
  elseif key == "enabledChannels" then
    if not ConversationSnapshot.HasChannelsTab(accountSettings) then
      leaveTab(window, "channels")
    end
    refreshToggles(window)
  end
end

-- The composer's own settings, applied to the open window's composer.
local ComposerSetting = {}

function ComposerSetting.Apply(runtime, key, value)
  if key ~= "showEmojiButton" then
    return
  end
  local composer = runtime.window and runtime.window.composer
  if composer and composer.setEmojiButtonShown then
    composer.setEmojiButtonShown(value ~= false)
  end
end

-- "Show Twitch emotes": starts or stops emote markup; the refresh repaints,
-- and the emoji picker shows or hides its Twitch emotes.
local TwitchEmotesSetting = {}

function TwitchEmotesSetting.Apply(key, value, runtime)
  if key ~= "showTwitchEmotes" then
    return
  end
  TwitchEmoteSource.SetEnabled(value ~= false)
  local composer = runtime and runtime.window and runtime.window.composer
  if composer and composer.emojiPicker then
    composer.emojiPicker:refreshTwitch()
  end
end

SettingReactions.EscapeSetting = EscapeSetting
SettingReactions.WindowLockSetting = WindowLockSetting
SettingReactions.BadgeColorSetting = BadgeColorSetting
SettingReactions.DisplayNameSetting = DisplayNameSetting
SettingReactions.RefreshingSettings = RefreshingSettings
SettingReactions.IconSettingReactions = IconSettingReactions
SettingReactions.TabVisibilitySetting = TabVisibilitySetting
SettingReactions.ComposerSetting = ComposerSetting
SettingReactions.TwitchEmotesSetting = TwitchEmotesSetting

ns.BootstrapWindowRuntimeSettingReactions = SettingReactions
return SettingReactions
