-- Regression: SettingsPanels.Create must forward every persisted settings key
-- to its owning panel so saved choices survive /reload or relog.

local FakeUI = require("tests.helpers.fake_ui")
local SettingsPanels = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsPanels")

local function captureCreate(capture)
  return function(_factory, _parent, config, options)
    capture.config = config
    capture.options = options
    return { frame = {}, refreshLayout = function() end, refreshTheme = function() end }
  end
end

return function()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)

  local generalCapture = {}
  local appearanceCapture = {}
  local behaviorCapture = {}
  local whispersCapture = {}
  local chatsCapture = {}
  local filtersCapture = {}
  local notificationCapture = {}
  local iconsCapture = {}

  local settingsConfig = {
    -- general
    clearOnLogout = true,
    hideMessagePreview = true,
    hideBattleTagNumbers = false,
    showPlayerLevels = true,
    whoLookups = false,
    showRelationshipMarks = false,
    timeFormat = "24h",
    timeSource = "server",
    interfaceLanguage = "ruRU",
    -- appearance
    themePreset = "elvui_dark",
    windowScale = 1.25,
    fontFamily = "friz",
    fontSize = 14,
    fontOutline = "OUTLINE",
    fontColor = "custom",
    bubbleColorPreset = "azeroth",
    badgeColor = "ff0000",
    badgeTextColor = "ffffff",
    windowOpacityInactive = 0.4,
    windowOpacityActive = 0.9,
    hudStyle = "classic",
    compactLayout = false,
    windowAnimation = false,
    iconDock = false,
    openAtSavedSpot = true,
    showEmojiButton = false,
    showTwitchEmotes = false,
    -- behavior
    dimWhenMoving = false,
    autoFocusComposer = true,
    deselectComposerOnSend = true,
    sendQuickReplyOnPick = true,
    hideFromDefaultChat = true,
    closeGameWhisperTab = true,
    autoOpenIncoming = true,
    autoOpenOutgoing = true,
    doubleEscapeToClose = true,
    escapeClosesWindow = false,
    lockWindowPosition = true,
    allowAddonIntegration = false,
    showGroupChats = false,
    requestsInbox = true,
    quickReplies = { "brb" },
    shareTypingStatus = false,
    shareReadReceipts = false,
    showInviteLink = false,
    showChannelContext = false,
    addonGreetings = "hide",
    -- chats
    enabledChannels = { trade = true },
    collapseDuplicates = false,
    hideChannelsFromDefaultChat = false,
    -- notifications and icons
    lockToggleIcon = true,
    shareWidgetPosition = true,
    badgePulse = false,
    playSoundOnWhisper = true,
    showUnreadBadge = false,
    notificationSound = "chime",
    flashTaskbarOnWhisper = false,
    unreadCountWhispers = "list",
    unreadCountGuild = "widget",
    unreadCountGroups = "hidden",
    unreadCountCommunities = "widget",
    playSoundOnRequest = true,
    requestSound = "bell",
    mentionSound = "orb",
    playSoundOnSend = true,
    sentSound = "ding",
    muteAllSounds = true,
    iconSize = 56,
    iconDesaturated = false,
    iconBackground = false,
    showWidgetMessagePreview = false,
    transparentWidget = true,
    widgetTransparency = 0.4,
    widgetPreviewAutoDismissSeconds = 15,
    iconMode = "both",
    widgetShape = "square",
    widgetStrata = "LOW",
    iconBorder = false,
    iconBorderThemed = false,
    widgetPreviewPosition = "top",
    widgetPreviewGuild = true,
    widgetPreviewReply = true,
  }

  local filters = { ignored = {}, rules = {} }
  local panels = SettingsPanels.Create(factory, {
    parent = parent,
    settingsConfig = settingsConfig,
    filters = filters,
    storeConfig = {
      maxMessagesPerConversation = 200,
      maxConversations = 100,
      messageMaxAge = 86400,
    },
    onSettingChanged = function() end,
    generalCreate = captureCreate(generalCapture),
    appearanceCreate = captureCreate(appearanceCapture),
    behaviorCreate = captureCreate(behaviorCapture),
    whispersCreate = captureCreate(whispersCapture),
    chatsCreate = captureCreate(chatsCapture),
    filtersCreate = captureCreate(filtersCapture),
    notificationCreate = captureCreate(notificationCapture),
    iconCreate = captureCreate(iconsCapture),
  })
  for index = 1, SettingsPanels.PATCH_NOTES_INDEX - 1 do
    panels.getPanel(index)
  end

  -- General: timeFormat and timeSource must round-trip.
  assert(generalCapture.config.timeFormat == "24h", "expected general config.timeFormat=24h, got: " .. tostring(generalCapture.config.timeFormat))
  assert(
    generalCapture.config.timeSource == "server",
    "expected general config.timeSource=server, got: " .. tostring(generalCapture.config.timeSource)
  )
  assert(generalCapture.config.hideBattleTagNumbers == false, "general config should carry hideBattleTagNumbers")
  assert(generalCapture.config.showPlayerLevels == true, "general config should carry showPlayerLevels")
  assert(generalCapture.config.whoLookups == false, "general config should carry whoLookups")
  assert(generalCapture.config.showRelationshipMarks == false, "general config should carry showRelationshipMarks")
  assert(
    generalCapture.config.interfaceLanguage == "ruRU",
    "expected general config.interfaceLanguage=ruRU, got: " .. tostring(generalCapture.config.interfaceLanguage)
  )

  -- Behavior: the saved quick replies reach the page, which can ask the
  -- options scroll view to re-measure after the list grows or shrinks.
  assert(behaviorCapture.config.quickReplies == settingsConfig.quickReplies, "behavior config should carry quickReplies")
  assert(behaviorCapture.config.allowAddonIntegration == false, "behavior config should carry allowAddonIntegration")
  assert(behaviorCapture.config.deselectComposerOnSend == true, "behavior config should carry deselectComposerOnSend")
  assert(behaviorCapture.config.sendQuickReplyOnPick == true, "behavior config should carry sendQuickReplyOnPick")
  assert(behaviorCapture.config.escapeClosesWindow == false, "behavior config should carry escapeClosesWindow")
  assert(behaviorCapture.config.lockWindowPosition == true, "behavior config should carry lockWindowPosition")
  assert(behaviorCapture.config.hideFromDefaultChat == nil, "whisper keys moved off the Behavior page")
  assert(behaviorCapture.config.showGroupChats == nil, "group chat key moved off the Behavior page")

  -- Whispers owns the whisper toggles.
  assert(whispersCapture.config.hideFromDefaultChat == true, "whispers config should carry hideFromDefaultChat")
  assert(whispersCapture.config.autoOpenIncoming == true, "whispers config should carry autoOpenIncoming")
  assert(whispersCapture.config.autoOpenOutgoing == true, "whispers config should carry autoOpenOutgoing")
  assert(whispersCapture.config.requestsInbox == true, "whispers config should carry requestsInbox")
  assert(whispersCapture.config.shareTypingStatus == false, "whispers config should carry shareTypingStatus")
  assert(whispersCapture.config.shareReadReceipts == false, "whispers config should carry shareReadReceipts")
  assert(whispersCapture.config.showInviteLink == false, "whispers config should carry showInviteLink")
  assert(whispersCapture.config.showChannelContext == false, "whispers config should carry showChannelContext")
  assert(whispersCapture.config.closeGameWhisperTab == true, "whispers config should carry closeGameWhisperTab")
  assert(whispersCapture.config.addonGreetings == "hide", "whispers config should carry addonGreetings")
  assert(whispersCapture.config.showWidgetMessagePreview == false, "whispers config should carry showWidgetMessagePreview")
  assert(whispersCapture.config.widgetPreviewGuild == true, "whispers config should carry widgetPreviewGuild")
  assert(whispersCapture.config.widgetPreviewReply == true, "whispers config should carry widgetPreviewReply")

  -- Chats owns group chats and channels.
  assert(chatsCapture.config.showGroupChats == false, "chats config should carry showGroupChats")
  assert(chatsCapture.config.enabledChannels == settingsConfig.enabledChannels, "chats config should carry enabledChannels")
  assert(chatsCapture.config.collapseDuplicates == false, "chats config should carry collapseDuplicates")
  assert(chatsCapture.config.hideChannelsFromDefaultChat == false, "chats config should carry hideChannelsFromDefaultChat")

  -- Filters edits the saved filters table in place.
  assert(filtersCapture.config.filters == filters, "filters config should carry the saved filters")
  assert(type(behaviorCapture.options.onLayoutChanged) == "function", "behavior page gets an onLayoutChanged hook")

  -- Appearance: bubbleColorPreset must round-trip.
  assert(
    appearanceCapture.config.bubbleColorPreset == "azeroth",
    "expected appearance config.bubbleColorPreset=azeroth, got: " .. tostring(appearanceCapture.config.bubbleColorPreset)
  )
  assert(appearanceCapture.config.badgeColor == "ff0000", "appearance config should carry badgeColor")
  assert(appearanceCapture.config.badgeTextColor == "ffffff", "appearance config should carry badgeTextColor")
  assert(
    appearanceCapture.config.hudStyle == "classic",
    "appearance config should carry hudStyle, got: " .. tostring(appearanceCapture.config.hudStyle)
  )
  assert(
    appearanceCapture.config.windowScale == 1.25,
    "expected appearance config.windowScale=1.25, got: " .. tostring(appearanceCapture.config.windowScale)
  )
  assert(appearanceCapture.config.showPlayerLevels == nil, "player levels key moved off the Appearance page")
  -- Window style toggles: a missing key shows the default after /reload.
  assert(appearanceCapture.config.compactLayout == false, "appearance config should carry compactLayout")
  assert(appearanceCapture.config.windowAnimation == false, "appearance config should carry windowAnimation")
  assert(appearanceCapture.config.iconDock == false, "appearance config should carry iconDock")
  assert(appearanceCapture.config.openAtSavedSpot == true, "appearance config should carry openAtSavedSpot")
  assert(appearanceCapture.config.showEmojiButton == false, "appearance config should carry showEmojiButton")
  assert(appearanceCapture.config.showTwitchEmotes == false, "appearance config should carry showTwitchEmotes")

  -- Notifications owns sound settings only.
  assert(
    notificationCapture.config.playSoundOnWhisper == true,
    "expected notification config.playSoundOnWhisper=true, got: " .. tostring(notificationCapture.config.playSoundOnWhisper)
  )
  assert(
    notificationCapture.config.notificationSound == "chime",
    "expected notification config.notificationSound=chime, got: " .. tostring(notificationCapture.config.notificationSound)
  )
  assert(notificationCapture.config.flashTaskbarOnWhisper == false, "Notifications config should forward flashTaskbarOnWhisper")
  assert(notificationCapture.config.unreadCountWhispers == "list", "Notifications config should forward unreadCountWhispers")
  assert(notificationCapture.config.unreadCountGuild == "widget", "Notifications config should forward unreadCountGuild")
  assert(notificationCapture.config.unreadCountGroups == "hidden", "Notifications config should forward unreadCountGroups")
  assert(notificationCapture.config.unreadCountCommunities == "widget", "Notifications config should forward unreadCountCommunities")
  assert(notificationCapture.config.playSoundOnRequest == true, "Notifications config should forward playSoundOnRequest")
  assert(notificationCapture.config.requestSound == "bell", "Notifications config should forward requestSound")
  assert(notificationCapture.config.mentionSound == "orb", "Notifications config should forward mentionSound")
  assert(notificationCapture.config.playSoundOnSend == true, "Notifications config should forward playSoundOnSend")
  assert(notificationCapture.config.sentSound == "ding", "Notifications config should forward sentSound")
  assert(notificationCapture.config.muteAllSounds == true, "Notifications config should forward muteAllSounds")
  assert(notificationCapture.config.iconMode == nil, "Notifications config should not include iconMode")
  assert(notificationCapture.config.iconSize == nil, "Notifications config should not include iconSize")

  assert(iconsCapture.config.iconMode == "both", "expected icons config.iconMode=both, got: " .. tostring(iconsCapture.config.iconMode))
  assert(iconsCapture.config.widgetShape == "square", "Icons config should forward widgetShape, got: " .. tostring(iconsCapture.config.widgetShape))
  assert(iconsCapture.config.iconBorder == false, "Icons config should forward iconBorder, got: " .. tostring(iconsCapture.config.iconBorder))
  assert(
    iconsCapture.config.iconBorderThemed == false,
    "Icons config should forward iconBorderThemed, got: " .. tostring(iconsCapture.config.iconBorderThemed)
  )
  assert(iconsCapture.config.iconSize == 56, "expected icons config.iconSize=56, got: " .. tostring(iconsCapture.config.iconSize))
  assert(
    iconsCapture.config.iconDesaturated == false,
    "expected icons config.iconDesaturated=false, got: " .. tostring(iconsCapture.config.iconDesaturated)
  )
  assert(
    iconsCapture.config.lockToggleIcon == true,
    "expected icons config.lockToggleIcon=true, got: " .. tostring(iconsCapture.config.lockToggleIcon)
  )
  assert(
    iconsCapture.config.shareWidgetPosition == true,
    "expected icons config.shareWidgetPosition=true, got: " .. tostring(iconsCapture.config.shareWidgetPosition)
  )
  assert(
    iconsCapture.config.showUnreadBadge == false,
    "expected icons config.showUnreadBadge=false, got: " .. tostring(iconsCapture.config.showUnreadBadge)
  )
  assert(iconsCapture.config.iconBackground == false, "Icons config should forward iconBackground")
  assert(iconsCapture.config.badgePulse == false, "expected icons config.badgePulse=false, got: " .. tostring(iconsCapture.config.badgePulse))
  assert(iconsCapture.config.showWidgetMessagePreview == nil, "preview key moved off the Icons page")
  assert(iconsCapture.config.transparentWidget == nil, "Icons config should not include transparentWidget")
  assert(
    iconsCapture.config.widgetTransparency == 0.4,
    "expected icons config.widgetTransparency=0.4, got: " .. tostring(iconsCapture.config.widgetTransparency)
  )
  assert(
    iconsCapture.config.widgetPreviewAutoDismissSeconds == 15,
    "expected icons config.widgetPreviewAutoDismissSeconds=15, got: " .. tostring(iconsCapture.config.widgetPreviewAutoDismissSeconds)
  )
  assert(
    iconsCapture.config.widgetPreviewPosition == "top",
    "expected icons config.widgetPreviewPosition=top, got: " .. tostring(iconsCapture.config.widgetPreviewPosition)
  )
  assert(iconsCapture.config.widgetStrata == "LOW", "Icons config should forward widgetStrata, got: " .. tostring(iconsCapture.config.widgetStrata))
  assert(iconsCapture.config.widgetPreviewReply == nil, "reply key moved off the Icons page")
end
