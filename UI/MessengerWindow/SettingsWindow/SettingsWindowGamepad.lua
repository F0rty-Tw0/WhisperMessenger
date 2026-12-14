local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local GamepadDeps = ns.MessengerWindowGamepadDeps or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.GamepadDeps")
local GamepadNav = ns.MessengerWindowGamepadNav or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.GamepadNav")
local GamepadSettings = ns.MessengerWindowGamepadSettings or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.GamepadSettings")
local PopupEscape = ns.PopupEscape or require("WhisperMessenger.UI.Shared.PopupEscape")
local DropdownSelector = ns.MessengerWindowDropdownSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")
local TabGrey = ns.SettingsSearchTabGrey or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.TabGrey")

-- The settings window's part of the WoW: Forever gamepad UI. It is a pad
-- frame of its own: while it shows, the messenger's nav pauses and the
-- settings take pad focus; on hide the messenger gets it back if it is
-- still shown. The D-pad reaches every settings control and walks the
-- settings tabs up / down; the right stick scrolls the open page. B closes
-- our popup, then an open drop-down list, then the settings. No X menu and
-- no popup hooks here: those stay with the messenger.
local SettingsWindowGamepad = {}

local function activeTabOf(layout)
  return function()
    local tabs = layout.settingsTabs or {}
    local index = TabGrey.ActiveIndex(tabs)
    return index and tabs[index] or nil
  end
end

-- Pages built before attach (General) are scanned now; later ones when
-- SettingsTabs reports through onNavTargetsChanged. An inactive nav
-- (no gamepad UI API) gets no walk: every mark would be a no-op.
local function attachSettings(nav, layout, settingsPanels)
  if not settingsPanels or not nav.isActive() then
    return
  end
  local onTargetsChanged, onMenuToggled = GamepadSettings.Attach(nav, {
    contentScrollView = layout.optionsScrollView,
    optionsPanel = layout.optionsPanel,
    panels = settingsPanels,
    createFrame = GamepadDeps.defaultCreateFrame,
    menuScrollView = layout.optionsMenuScrollView,
    activeTab = activeTabOf(layout),
    after = GamepadDeps.defaultAfter,
    isMenuOpen = DropdownSelector.IsMenuShown,
  })
  settingsPanels.onNavTargetsChanged = onTargetsChanged
  DropdownSelector.SetMenuToggledHook(onMenuToggled)
end

local function orderTabs(nav, layout)
  if nav.isActive() then
    nav.setOrder("settingsTabs", layout.settingsTabs or {}, "UP", "DOWN")
  end
end

-- B on settings: the first layer that is open closes. Always handled, so
-- the game never falls through to its own close.
local function closeTopLayer(win)
  if not win.isShown() then
    return true
  end
  if PopupEscape.HideShownEscapeFrame() then
    return true
  end
  if DropdownSelector.HideShownMenu() then
    return true
  end
  win.hide()
  return true
end

-- win: SettingsWindow.Create's result. opts: layout (the messenger
-- layout), settingsPanels, messengerFrame, messengerNav, nav (for tests;
-- defaults to the game's on win.frame). Returns the nav.
function SettingsWindowGamepad.Attach(win, opts)
  local layout = opts.layout or {}
  local messengerFrame, messengerNav = opts.messengerFrame, opts.messengerNav
  local nav = opts.nav or GamepadNav.New(win.frame)

  -- A messenger closing hides settings while its frame is already hidden,
  -- and Alt+Z hides both while they stay shown: either way its nav stays
  -- paused, and its own OnHide finds it unregistered.
  win.onVisibilityChanged(function(shown)
    if shown then
      messengerNav.onHide()
      nav.onShow()
      orderTabs(nav, layout)
      nav.refresh()
      return
    end
    nav.onHide()
    if messengerFrame:IsVisible() then
      messengerNav.onShow()
    end
  end)
  -- The messenger's own OnShow hook registers it; when Alt+Z brings both
  -- windows back, settings keep the pad. Hooked after it, so runs after it.
  messengerFrame:HookScript("OnShow", function()
    if win.isShown() then
      messengerNav.onHide()
    end
  end)
  nav.setCloseHandler(function()
    return closeTopLayer(win)
  end)
  attachSettings(nav, layout, opts.settingsPanels)
  orderTabs(nav, layout)
  return nav
end

ns.MessengerWindowSettingsWindowGamepad = SettingsWindowGamepad

return SettingsWindowGamepad
