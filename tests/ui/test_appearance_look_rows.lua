local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local Localization = require("WhisperMessenger.Locale.Localization")

local HINT = "Customize theme presets, fonts, and window opacity."
-- Each row and the row it hangs under, top to bottom.
local CHAIN = {
  { "Theme Preset", "Preview" },
  { "Bubble Colors", "Theme Preset" },
  { "Font Family", "Bubble Colors" },
  { "Font Size", "Font Family" },
  { "Font Outline", "Font Size" },
  { "Chat Font Color", "Font Outline" },
  { "Unread Badge Colors", "Chat Font Color" },
  { "Native WoW HUD", "Unread Badge Colors" },
  { "Compact window", "Native WoW HUD" },
  { "Window Scale", "Show emoji button" },
  { "Window Opacity (Inactive)", "Window Scale" },
  { "Window Opacity (Active)", "Window Opacity (Inactive)" },
  { "Reset to Defaults", "Window Opacity (Active)" },
}

local function anchorOf(frame, label)
  return select(2, FindUI.byLabel(frame, label):GetPoint())
end

return function()
  Localization.Configure({ language = "enUS" })
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local frame = AppearanceSettings.Create(factory, parent, {}, { onChange = function() end }).frame

  -- test_preview_is_the_first_row_under_the_header
  assert(anchorOf(frame, "Preview") == FindUI.text(frame, HINT), "Preview sits under the page hint")

  -- test_rows_follow_the_look_first_order
  for _, pair in ipairs(CHAIN) do
    assert(anchorOf(frame, pair[1]) == FindUI.byLabel(frame, pair[2]), pair[1] .. " sits under " .. pair[2])
  end

  -- test_look_rows_module_exports_build
  local LookRows = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.LookRows")
  assert(type(LookRows.Build) == "function", "LookRows.Build")
end
