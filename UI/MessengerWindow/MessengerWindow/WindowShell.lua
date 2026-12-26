local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local WindowBounds = ns.MessengerWindowWindowBounds or require("WhisperMessenger.UI.MessengerWindow.WindowBounds")
local WindowScale = ns.MessengerWindowWindowScale or require("WhisperMessenger.UI.MessengerWindow.WindowScale")
local ChromeBuilder = ns.MessengerWindowChromeBuilder or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder")
local LayoutBuilder = ns.MessengerWindowLayoutBuilder or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder")
local RetailChrome = ns.MessengerWindowChromeBuilderRetail or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.RetailChrome")
local SettingsWindow = ns.MessengerWindowSettingsWindow or require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindow")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local SettingsRuntime = ns.MessengerWindowSettingsRuntime or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsRuntime")
local WindowGeometry = ns.MessengerWindowWindowGeometry or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowGeometry")
local WindowSizing = ns.MessengerWindowWindowSizing or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowSizing")
local WindowSurface = ns.MessengerWindowWindowSurface or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowSurface")
local CompactDock = ns.MessengerWindowCompactDock or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.CompactDock")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local StyledTextInputPopup = ns.StyledTextInputPopup or require("WhisperMessenger.UI.Shared.StyledTextInputPopup")
local NewFeatureLabels = ns.NewFeatureLabels or require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local TwitchEmoteAnimator = ns.TwitchEmoteAnimator or require("WhisperMessenger.UI.TwitchEmotes.Animator")
local sizeValue = UIHelpers.sizeValue
local captureFramePosition = UIHelpers.captureFramePosition

local WindowShell = {}

-- The window's static structure: geometry, chrome, panes and settings panels.
function WindowShell.Build(factory, options)
  local parent = options.parent or _G.UIParent
  local settingsConfig = options.settingsConfig or {}
  local initialScale = WindowScale.Normalize(settingsConfig.windowScale)
  settingsConfig.windowScale = initialScale
  local state = options.state or {}
  local compactLayout = options.compactLayout == true
  local initialState = WindowSizing.InitialState(parent, state, initialScale, compactLayout)
  local windowGeometry = WindowGeometry.Create({
    parent = parent,
    theme = Theme,
    clampState = WindowBounds.ClampState,
    clampContactsWidth = LayoutBuilder.ClampContactsWidth,
    captureFramePosition = compactLayout and CompactDock.CapturePosition or captureFramePosition,
    sizeValue = sizeValue,
    initialState = initialState,
    initialContactsWidth = state.contactsWidth,
    initialScale = initialScale,
  })
  local currentContactsWidth = windowGeometry.getContactsWidth()

  -- Build chrome (outer frame, buttons, etc.). useNativeChrome flips the
  -- frame to the HUD style's Blizzard template (see ChromeBuilder), set at
  -- boot, so a change applies after /reload.
  local nativeChrome = Hud.IsOn()
  StyledTextInputPopup.nativeChrome = nativeChrome
  local chrome = ChromeBuilder.Build(factory, parent, initialState, {
    title = options.title,
    useNativeChrome = nativeChrome,
    windowScale = initialScale,
    onMarkAllRead = options.onMarkAllRead,
    compactLayout = compactLayout,
  })
  local frame = chrome.frame
  -- Animated Twitch emotes step while (and only while) this window shows.
  TwitchEmoteAnimator.Attach(frame, factory)

  -- The settings window hosts the options pane; it is its own frame.
  local settingsWindow = SettingsWindow.Create(factory, {
    parent = parent,
    nativeChrome = nativeChrome,
    title = Localization.Text("Settings"),
    state = options.settingsWindowState or {},
    onMoved = options.onSettingsWindowMoved,
    getMessengerFrame = function()
      return frame
    end,
  })

  -- Build layout (panes)
  local layout = LayoutBuilder.Build(factory, frame, initialState, {
    contactsWidth = currentContactsWidth,
    compactLayout = compactLayout,
    optionsParent = settingsWindow.contentArea,
    optionsHeight = settingsWindow.contentHeight,
  })
  -- After the layout: its settings tabs start the labels over.
  NewFeatureLabels.AttachGear(factory, chrome.optionsButton, chrome.isGearSideTaken)
  -- Retail look: the settings window's insets frame its nav and page.
  RetailChrome.AnchorInsets(settingsWindow.frame, layout.optionsMenu, layout.optionsContentPane)
  layout.settingsWindow = settingsWindow
  currentContactsWidth = layout.expandedContactsWidth or layout.contactsWidth or currentContactsWidth
  windowGeometry.setContactsWidth(currentContactsWidth)
  local optionsScrollContent = layout.optionsScrollView and layout.optionsScrollView.content or layout.optionsContentPane
  -- Construct each settings panel when its tab is selected.
  local settingsResult, onPanelCreated = WindowSurface.CollectSettings()
  local settingsRuntime = SettingsRuntime.Create(factory, {
    parent = optionsScrollContent,
    settingsConfig = settingsConfig,
    storeConfig = options.storeConfig or {},
    filters = options.filters,
    integrations = options.integrations,
    onSettingChanged = options.onSettingChanged,
    theme = Theme,
    chrome = chrome,
    layout = layout,
    onPanelCreated = onPanelCreated,
  })

  return {
    parent = parent,
    settingsConfig = settingsConfig,
    compactLayout = compactLayout,
    initialState = initialState,
    windowGeometry = windowGeometry,
    contactsWidth = currentContactsWidth,
    nativeChrome = nativeChrome,
    chrome = chrome,
    frame = frame,
    layout = layout,
    settingsWindow = settingsWindow,
    settingsRuntime = settingsRuntime,
    settingsResult = settingsResult,
  }
end

ns.MessengerWindowWindowShell = WindowShell

return WindowShell
