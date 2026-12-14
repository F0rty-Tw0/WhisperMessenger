local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local LayoutMetrics = ns.MessengerWindowLayoutMetrics or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.Metrics")
local LayoutApply = ns.MessengerWindowLayoutApply or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.Apply")
local LayoutThemeApply = ns.MessengerWindowLayoutThemeApply or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.ThemeApply")
local ContactsSection = ns.MessengerWindowLayoutContactsSection or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.ContactsSection")
local ContentSection = ns.MessengerWindowLayoutContentSection or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.ContentSection")
local OptionsMenuButtons = ns.MessengerWindowLayoutOptionsMenuButtons
  or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.OptionsMenuButtons")
local OptionsPanelLayout = ns.MessengerWindowLayoutOptionsPanelLayout
  or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.OptionsPanelLayout")
local CompactViewport = ns.MessengerWindowLayoutCompactViewport or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder.CompactViewport")
local RetailChrome = ns.MessengerWindowChromeBuilderRetail or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.RetailChrome")
local applyColorTexture = UIHelpers.applyColorTexture
local L = Theme.LAYOUT

local LayoutBuilder = {}

LayoutBuilder.ClampContactsWidth = LayoutMetrics.ClampContactsWidth

-- Creates all layout panes inside the window frame.
--
-- factory      : frame factory
-- frame        : the outer window frame (from ChromeBuilder)
-- initialState : { width, height, contactsWidth? }
-- options      : { contactsWidth?, compactLayout?, optionsParent?, optionsHeight? }
--                optionsParent defaults to the window's content area and
--                optionsHeight to the fixed settings window's content height.
--
-- Returns:
--   contactsPane, contactsDivider, contactsResizeHandle, contentPane, headerDivider,
--   threadPane, composerPane, optionsPanel, optionsHint,
--   resetWindowButton, resetIconButton, clearAllChatsButton, contactsView
function LayoutBuilder.Build(factory, frame, initialState, options)
  options = options or {}
  local sizing = LayoutMetrics.CalculateRelayout(
    { nativeChrome = frame.contentArea ~= nil, contactsCollapsed = initialState.contactsCollapsed == true, compactLayout = options.compactLayout },
    initialState.width,
    initialState.height,
    options.contactsWidth or initialState.contactsWidth,
    Theme
  )
  local contactsWidth = sizing.contactsWidth
  local searchHeight = sizing.searchHeight
  local searchMargin = sizing.searchMargin
  local searchTotalHeight = sizing.searchTotalHeight
  local contactsListHeight = sizing.contactsListHeight

  local contentParent = frame.contentArea or frame
  local compactViewport = nil
  if options.compactLayout then
    compactViewport = CompactViewport.Build(factory, contentParent, frame.contentArea and 0 or -Theme.LAYOUT.TOP_BAR_HEIGHT, Theme)
  end

  local contactsSection = ContactsSection.Build(factory, frame, sizing, {
    theme = Theme,
    paneParent = compactViewport,
  })
  local contactsPane = contactsSection.contactsPane
  local contactsPaneBg = contactsSection.contactsPaneBg
  local contactsSearch = contactsSection.contactsSearch
  local contactsSearchFrame = contactsSearch.frame
  local contactsSearchInput = contactsSearch.input
  local contactsSearchPlaceholder = contactsSearch.placeholder
  local contactsSearchClearButton = contactsSearch.clearButton
  local contactsSearchClearLabel = contactsSearch.clearLabel
  local contactsView = contactsSection.contactsView
  local contactsDivider = contactsSection.contactsDivider
  local contactsResizeHandle = contactsSection.contactsResizeHandle
  local contactsHandleWidth = contactsSection.contactsHandleWidth

  local contentSection = ContentSection.Build(factory, compactViewport or contentParent, contactsPane, sizing, {
    theme = Theme,
  })
  local contentPane = contentSection.contentPane
  local threadPane = contentSection.threadPane
  local composerPane = contentSection.composerPane
  local headerDivider = nil
  if compactViewport then
    -- The strip slides under one still background; there is no split to drag.
    RetailChrome.AnchorInsets(frame, compactViewport, compactViewport)
    contactsDivider:Hide()
    contactsResizeHandle:Hide()
    CompactViewport.Place({ compactViewport = compactViewport, contactsPane = contactsPane, contentPane = contentPane })
  else
    RetailChrome.AnchorInsets(frame, contactsPane, contentPane)
  end

  -- The options pane lives in the fixed-size settings window, so it is sized
  -- from that window, never from the messenger.
  local settingsWidth, settingsHeight, navWidth = L.SETTINGS_WINDOW_WIDTH, L.SETTINGS_WINDOW_HEIGHT, L.SETTINGS_NAV_WIDTH
  local optionsSizing = LayoutMetrics.CalculateRelayout({ nativeChrome = frame.contentArea ~= nil }, settingsWidth, settingsHeight, navWidth, Theme)
  local optionsHeight = options.optionsHeight or optionsSizing.contactsHeight
  local optionsPanelLayout = OptionsPanelLayout.Build(factory, options.optionsParent or contentParent, {
    width = settingsWidth,
    height = settingsHeight,
  }, {
    contactsWidth = navWidth,
    contactsHeight = optionsHeight,
    optionsContentWidth = optionsSizing.optionsContentWidth,
    nativeChrome = contactsSection.nativeChrome,
    theme = Theme,
    scrollView = ScrollView,
    applyColorTexture = applyColorTexture,
  })
  local optionsPanel = optionsPanelLayout.optionsPanel
  local optionsMenu = optionsPanelLayout.optionsMenu
  local optionsMenuBg = optionsPanelLayout.optionsMenuBg
  local menuPadding = optionsPanelLayout.menuPadding
  local optionsMenuDivider = optionsPanelLayout.optionsMenuDivider
  local optionsContentPane = optionsPanelLayout.optionsContentPane
  local optionsContentBg = optionsPanelLayout.optionsContentBg
  local optionsScrollView = optionsPanelLayout.optionsScrollView
  local optionsMenuScrollView = optionsPanelLayout.optionsMenuScrollView
  local OPTIONS_CONTENT_HEIGHT = optionsPanelLayout.optionsContentHeight
  local refreshOptionsMenuScrollGeometry = optionsPanelLayout.refreshOptionsMenuScrollGeometry

  local optionsMenuButtons = OptionsMenuButtons.Build(factory, optionsMenuScrollView.content, {
    menuPadding = menuPadding,
    contactsWidth = navWidth,
    nativeChrome = contactsSection.nativeChrome,
    theme = Theme,
  })
  optionsPanelLayout.setMenuContentMeasure(optionsMenuButtons.contentHeight)
  refreshOptionsMenuScrollGeometry()
  local generalTab = optionsMenuButtons.generalTab
  local appearanceTab = optionsMenuButtons.appearanceTab
  local behaviorTab = optionsMenuButtons.behaviorTab
  local notificationsTab = optionsMenuButtons.notificationsTab
  local iconsTab = optionsMenuButtons.iconsTab
  local whatsNewTab = optionsMenuButtons.whatsNewTab
  local resetWindowButton = optionsMenuButtons.resetWindowButton
  local resetIconButton = optionsMenuButtons.resetIconButton
  local clearAllChatsButton = optionsMenuButtons.clearAllChatsButton
  local optionsHint = optionsMenuButtons.optionsHint
  local layoutTheme = LayoutThemeApply.Create({
    theme = Theme,
    contactsPaneBg = contactsPaneBg,
    nativeChrome = contactsSection.nativeChrome,
    nativeSearch = contactsSearch.native == true,
    applySearchSkin = contactsSearch.applySkin,
    contactsSearchInput = contactsSearchInput,
    contactsSearchPlaceholder = contactsSearchPlaceholder,
    contactsSearchClearLabel = contactsSearchClearLabel,
    settingsSearch = optionsPanelLayout.settingsSearch,
    contactsDivider = contactsDivider,
    optionsMenuBg = optionsMenuBg,
    optionsMenuDivider = optionsMenuDivider,
    optionsContentBg = optionsContentBg,
    optionsHint = optionsHint,
    settingsTabs = optionsMenuButtons.settingsTabs,
    resetWindowButton = resetWindowButton,
    resetIconButton = resetIconButton,
    clearAllChatsButton = clearAllChatsButton,
  })
  local applyTheme = layoutTheme.applyTheme
  applyTheme(Theme)

  -- Live-language refresh: each sub-builder owns the labels it created and
  -- exposes its own setLanguage. Aggregating here keeps callers from having
  -- to know which builder owns which strings.
  local function setLanguage()
    if optionsMenuButtons.setLanguage then
      optionsMenuButtons.setLanguage()
    end
    if contactsSearch.setLanguage then
      contactsSearch.setLanguage()
    end
    optionsPanelLayout.settingsSearch.setLanguage()
  end

  local layout = {
    compactLayout = options.compactLayout == true,
    compactViewport = compactViewport,
    compactProgress = 0,
    contactsPane = contactsPane,
    contactsPaneBg = contactsPaneBg,
    contactsTopOffset = contactsSection.contactsTopOffset,
    nativeChrome = contactsSection.nativeChrome,
    contactsDivider = contactsDivider,
    contactsResizeHandle = contactsResizeHandle,
    contactsWidth = contactsWidth,
    contactsCollapsed = initialState.contactsCollapsed == true,
    expandedContactsWidth = sizing.expandedContactsWidth,
    contactsHandleWidth = contactsHandleWidth,
    contactsSearchFrame = contactsSearchFrame,
    contactsSearchInput = contactsSearchInput,
    contactsSearchPlaceholder = contactsSearchPlaceholder,
    contactsSearchClearButton = contactsSearchClearButton,
    contactsRailSearchButton = contactsSection.railSearchButton,
    contactsSearchHeight = searchHeight,
    contactsSearchMargin = searchMargin,
    contactsSearchTotalHeight = searchTotalHeight,
    contactsListHeight = contactsListHeight,
    contactsView = contactsView,
    optionsContentHeight = OPTIONS_CONTENT_HEIGHT,
    contentPane = contentPane,
    headerDivider = headerDivider,
    threadPane = threadPane,
    composerPane = composerPane,
    optionsPanel = optionsPanel,
    optionsMenu = optionsMenu,
    optionsMenuBg = optionsMenuBg,
    optionsMenuDivider = optionsMenuDivider,
    optionsContentPane = optionsContentPane,
    optionsContentBg = optionsContentBg,
    optionsScrollView = optionsScrollView,
    optionsMenuScrollView = optionsMenuScrollView,
    refreshOptionsMenuScrollGeometry = refreshOptionsMenuScrollGeometry,
    settingsSearch = optionsPanelLayout.settingsSearch,
    settingsSearchBlockHeight = optionsPanelLayout.settingsSearchBlockHeight,
    generalTab = generalTab,
    appearanceTab = appearanceTab,
    behaviorTab = behaviorTab,
    notificationsTab = notificationsTab,
    iconsTab = iconsTab,
    whatsNewTab = whatsNewTab,
    whispersTab = optionsMenuButtons.whispersTab,
    chatsTab = optionsMenuButtons.chatsTab,
    filtersTab = optionsMenuButtons.filtersTab,
    settingsTabs = optionsMenuButtons.settingsTabs,
    optionsHint = optionsHint,
    resetWindowButton = resetWindowButton,
    resetIconButton = resetIconButton,
    clearAllChatsButton = clearAllChatsButton,
    applyTheme = applyTheme,
    setLanguage = setLanguage,
  }
  LayoutApply.SizeOptions(layout, {
    optionsMenuWidth = navWidth,
    optionsContentWidth = optionsSizing.optionsContentWidth,
    contactsHeight = optionsHeight,
  }, Theme)
  return layout
end

-- Recalculate all pane sizes after a frame resize.
-- layout: the table returned by LayoutBuilder.Build
-- width, height: new frame dimensions
-- requestedContactsWidth: optional target contacts pane width
-- Returns: { contactsWidth, contentWidth, contactsHeight, threadHeight }
function LayoutBuilder.Relayout(layout, width, height, requestedContactsWidth)
  local relayout = LayoutMetrics.CalculateRelayout(layout, width, height, requestedContactsWidth, Theme)
  return LayoutApply.Relayout(layout, relayout, Theme)
end

ns.MessengerWindowLayoutBuilder = LayoutBuilder

return LayoutBuilder
