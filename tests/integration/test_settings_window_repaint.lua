local FakeUI = require("tests.helpers.fake_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local Localization = require("WhisperMessenger.Locale.Localization")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")

local function sameColor(a, b)
  return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function buildWindow(hudStyle)
  Hud.Configure(hudStyle)
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1920, 1080)
  local ok, window = pcall(MessengerWindow.Create, factory, { title = "WhisperMessenger", contacts = {} })
  Hud.Configure("off")
  _G.UIParent = savedUIParent
  assert(ok, window)
  return window
end

local function inLanguage(language, fn)
  Localization.Configure({ language = language })
  local ok, err = pcall(fn)
  Localization.Configure({ language = "enUS" })
  assert(ok, err)
end

return function()
  local previousPreset = Theme.GetPreset()
  local ok, err = pcall(function()
    -- test_theme_refresh_repaints_the_settings_window_chrome
    Theme.SetPreset("wow_default")
    local window = buildWindow("off")
    local background = window.settingsWindow.frame.background
    local c = background.color
    local before = { c[1], c[2], c[3] }
    Theme.SetPreset("wow_native")
    assert(not sameColor(before, Theme.COLORS.bg_primary), "precondition: the two presets differ in bg_primary")
    window.refreshTheme()
    assert(sameColor(background.color, Theme.COLORS.bg_primary), "settings background repainted for the new preset")

    -- test_language_refresh_retitles_the_modern_settings_window
    inLanguage("deDE", function()
      window.refreshLanguage()
      local text = window.settingsWindow.frame.title.text
      assert(text == "Einstellungen", "settings title follows the language, got " .. tostring(text))
      window.refreshTheme()
      assert(window.settingsWindow.frame.title.text == "Einstellungen", "a theme repaint keeps the translated title")
    end)
    window.refreshLanguage()
    assert(window.settingsWindow.frame.title.text == "Settings", "back to English")

    -- test_language_refresh_retitles_the_hud_settings_window
    local hudWindow = buildWindow("classic")
    inLanguage("deDE", function()
      hudWindow.refreshLanguage()
      assert(hudWindow.settingsWindow.frame.title == "Einstellungen", "HUD template title follows the language")
    end)
  end)
  Theme.SetPreset(previousPreset)
  assert(ok, err)
end
