local FakeUI = require("tests.helpers.fake_ui")
local EscapeOrder = require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.EscapeOrder")
local PopupEscape = require("WhisperMessenger.UI.Shared.PopupEscape")
local SettingsWindow = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindow")

local WINDOW_NAME, SETTINGS_NAME = "WhisperMessengerWindow", "WhisperMessengerSettingsWindow"
local SAVED_NAMES = { "UISpecialFrames", "GetUIPanel", "GetMouseFoci", "C_Timer" }

local function withWorld(fn)
  local saved = {}
  for _, name in ipairs(SAVED_NAMES) do
    saved[name] = rawget(_G, name)
  end
  local factory = FakeUI.NewFactory()
  local env = { factory = factory, timers = {}, focus = nil }
  env.uiParent = factory.CreateFrame("Frame", "UIParent", nil)
  env.uiParent:SetSize(1920, 1080)
  env.window = factory.CreateFrame("Frame", WINDOW_NAME, nil)
  env.window:Show()
  env.named = { [WINDOW_NAME] = env.window }
  _G.UISpecialFrames = { WINDOW_NAME }
  rawset(_G, "GetUIPanel", function()
    return nil
  end)
  rawset(_G, "GetMouseFoci", function()
    return { env.focus }
  end)
  rawset(_G, "C_Timer", {
    After = function(_delay, callback)
      table.insert(env.timers, callback)
    end,
  })
  function env.nextFrame()
    local due = env.timers
    env.timers = {}
    for _, callback in ipairs(due) do
      callback()
    end
  end
  function env.pressEscape()
    local listed = {}
    for _, name in ipairs(_G.UISpecialFrames) do
      table.insert(listed, name)
    end
    for _, name in ipairs(listed) do
      local special = env.named[name]
      if special and special:IsShown() then
        special:Hide()
      end
    end
  end
  function env.settings()
    local win = SettingsWindow.Create(factory, {
      parent = env.uiParent,
      title = "Settings",
      state = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
      onMoved = function() end,
      getMessengerFrame = function()
        return env.window
      end,
    })
    env.named[SETTINGS_NAME] = win.frame
    return win
  end
  function env.popup()
    local popup = env.factory.CreateFrame("Frame", "WMSettingsPickerPopup", env.uiParent)
    popup:Hide()
    env.named.WMSettingsPickerPopup = popup
    PopupEscape.RegisterEscape("WMSettingsPickerPopup", popup)
    return popup
  end
  local ok, err = pcall(fn, env)
  PopupEscape.SetEscapeFrameShownHandler(nil)
  PopupEscape.SetEscapeFrameShownHandler(nil, "settings")
  PopupEscape.SetGamepadPopupHooks(nil, nil)
  for _, name in ipairs(SAVED_NAMES) do
    rawset(_G, name, saved[name])
  end
  assert(ok, err)
end

local function test_esc_after_a_settings_menu_closes_only_settings(env)
  EscapeOrder.New(env.window).claim()
  local win = env.settings()
  win.show()
  local popup = env.popup()
  popup:Show()
  popup:Hide()
  env.nextFrame()
  env.pressEscape()
  assert(not win.isShown() and env.window:IsShown(), "ESC after a settings popup closes settings only")
end

local function test_clicking_back_to_settings_keeps_esc_on_settings(env)
  local order = EscapeOrder.New(env.window)
  order.claim()
  local win = env.settings()
  win.show()
  local other = env.factory.CreateFrame("Frame", "OtherAddonWindow", nil)
  other:Show()
  env.named.OtherAddonWindow = other
  table.insert(_G.UISpecialFrames, "OtherAddonWindow")
  env.focus = other
  order.yieldToClickedWindow()
  other:Hide()
  env.focus = win.frame
  order.claim()
  env.nextFrame()
  env.pressEscape()
  assert(not win.isShown() and env.window:IsShown(), "ESC after clicking back on settings closes settings only")
end

local function test_esc_with_a_popup_over_settings_closes_only_the_popup(env)
  EscapeOrder.New(env.window).claim()
  local win = env.settings()
  win.show()
  local popup = env.popup()
  popup:Show()
  env.pressEscape()
  assert(not popup:IsShown() and win.isShown(), "first ESC closes the popup only")
  env.nextFrame()
  env.pressEscape()
  assert(not win.isShown() and env.window:IsShown(), "second ESC closes settings only")
end

-- Alt+Z: the game's close-all sweep runs from UIParent's OnShow when the UI
-- comes back, before any hook.
local function test_alt_z_round_trip_leaves_settings_open(env)
  env.uiParent:Show()
  env.uiParent:SetScript("OnShow", env.pressEscape)
  local win = env.settings()
  win.show()
  env.uiParent:Hide()
  env.uiParent:Show()
  assert(win.isShown(), "the UI coming back leaves settings open")
  env.pressEscape()
  assert(not win.isShown(), "ESC closes settings again afterwards")
end

local function test_messenger_popup_close_skips_settings(env)
  local win = env.settings()
  win.show()
  assert(PopupEscape.HideShownEscapeFrame() == false and win.isShown(), "the messenger's popup close leaves settings alone")
end

local function test_gamepad_popup_hooks_never_see_settings(env)
  local seen = {}
  PopupEscape.SetGamepadPopupHooks(function(popup)
    table.insert(seen, popup)
  end, function(popup)
    table.insert(seen, popup)
  end)
  local win = env.settings()
  win.show()
  win.hide()
  assert(#seen == 0, "pad popup hooks skip the settings window, saw " .. #seen)
end

return function()
  -- test_escape_closes_settings_first_then_the_messenger
  withWorld(function(env)
    EscapeOrder.New(env.window).claim()
    local win = env.settings()
    win.show()
    env.pressEscape()
    assert(not win.isShown() and env.window:IsShown(), "first ESC closes settings only")
    env.nextFrame()
    env.pressEscape()
    assert(not env.window:IsShown(), "second ESC closes the messenger")
  end)

  -- test_click_on_the_messenger_keeps_escape_with_open_settings
  withWorld(function(env)
    local order = EscapeOrder.New(env.window)
    order.claim()
    local win = env.settings()
    win.show()
    env.focus = env.window
    order.claim()
    env.pressEscape()
    assert(not win.isShown() and env.window:IsShown(), "settings still close first")
  end)

  -- test_escape_closes_settings_with_the_window_escape_setting_off
  withWorld(function(env)
    EscapeOrder.New(env.window, nil, function()
      return false
    end)
    local win = env.settings()
    win.show()
    env.pressEscape()
    assert(not win.isShown(), "ESC closes settings whatever the setting")
    assert(env.window:IsShown(), "the messenger keeps ignoring ESC")
  end)

  withWorld(test_esc_after_a_settings_menu_closes_only_settings)
  withWorld(test_clicking_back_to_settings_keeps_esc_on_settings)
  withWorld(test_esc_with_a_popup_over_settings_closes_only_the_popup)
  withWorld(test_alt_z_round_trip_leaves_settings_open)
  withWorld(test_messenger_popup_close_skips_settings)
  withWorld(test_gamepad_popup_hooks_never_see_settings)
end
