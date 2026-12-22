local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local FakeColorPicker = require("tests.helpers.fake_color_picker")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local ColorPicker = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")
local Badge = require("WhisperMessenger.UI.Badge")
local Localization = require("WhisperMessenger.Locale.Localization")
local Presets = require("WhisperMessenger.UI.Theme.Presets")
local Theme = require("WhisperMessenger.UI.Theme")

-- The sample badge on the Appearance page's preview card.

local INCOMING = "Ready for the raid tonight?"
local RED = { 1, 0, 0, 1 }

local function same(got, want)
  for i = 1, 4 do
    if math.abs((got[i] or 1) - (want[i] or 1)) > 0.0001 then
      return false
    end
  end
  return true
end

-- body(case, picker) on a fresh page in the Midnight theme.
local function on(config, body)
  FakeColorPicker.With("retail", function(picker)
    Theme.SetPreset("wow_default")
    config.themePreset = "wow_default"
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    local page = AppearanceSettings.Create(factory, parent, config, { onChange = function() end })
    local preview = FindUI.byLabel(page.frame, "Preview")
    local label = FindUI.text(preview, "3")
    assert(label, "the card shows a sample count")
    local case = { page = page, preview = preview, badge = label.parent }
    case.circle = function()
      return FindUI.ofType(case.badge, "Texture")[1].vertexColor
    end
    case.number = function()
      return label.textColor
    end
    case.button = function(row, key)
      for _, btn in ipairs(FindUI.selectorButtons(page.frame, row)) do
        if btn._key == key then
          return btn
        end
      end
      error("no " .. key .. " button in " .. row)
    end
    case.pick = function(index)
      return FindUI.selectorButtons(page.frame, "Unread Badge Colors")[index]
    end
    local ok, err = pcall(body, case, picker)
    ColorPicker.Close()
    assert(ok, err)
  end)
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_the_sample_shows_a_count
  on({}, function(case)
    assert(case.badge.shown == true, "the badge shows")
    assert(not case.badge.mouseEnabled, "it takes no mouse")
    assert(same(case.circle(), Theme.COLORS.unread_badge) and same(case.number(), Theme.COLORS.unread_badge_text), "in the theme's colors")
  end)

  -- test_it_sits_right_of_the_incoming_bubble
  on({}, function(case)
    local bubble = FindUI.text(case.preview, INCOMING).parent
    local point, relativeTo, relativePoint, x, y = case.badge:GetPoint(1)
    assert(point == "LEFT" and relativeTo == bubble and relativePoint == "RIGHT", "beside the bubble")
    assert(x == 8 and y == 0, "8 px away, centered on it")
  end)

  -- test_hovering_a_theme_shows_that_themes_badge
  on({}, function(case)
    local draenor = case.button("Theme Preset", "plumber_warm")
    draenor:GetScript("OnEnter")(draenor)
    assert(same(case.circle(), Presets.Get("plumber_warm").unread_badge), "hovered theme's circle")
    assert(same(case.number(), Presets.Get("plumber_warm").unread_badge_text), "hovered theme's number")
    draenor:GetScript("OnLeave")(draenor)
    assert(same(case.circle(), Presets.Get("wow_default").unread_badge), "leaving puts it back")
  end)

  -- test_hovering_keeps_a_custom_circle
  on({ badgeColor = "ff0000" }, function(case)
    local draenor = case.button("Theme Preset", "plumber_warm")
    draenor:GetScript("OnEnter")(draenor)
    assert(same(case.circle(), RED), "the picked circle stays")
    assert(same(case.number(), Presets.Get("plumber_warm").unread_badge_text), "the number is the hovered theme's")
  end)

  -- test_a_drag_a_cancel_and_a_reset_move_it
  on({}, function(case, picker)
    local themeCircle = Presets.Get("wow_default").unread_badge
    FindUI.click(case.pick(1))
    picker:drag(1, 0, 0)
    assert(same(case.circle(), RED), "a drag")
    picker:cancel()
    assert(same(case.circle(), themeCircle), "a cancel")
    for _, back in ipairs({ case.pick(3), FindUI.byLabel(case.page.frame, "Reset to Defaults") }) do
      FindUI.click(case.pick(1))
      picker:drag(1, 0, 0)
      assert(same(case.circle(), RED), "picked again")
      FindUI.click(back)
      assert(same(case.circle(), themeCircle), "back to the theme")
    end
  end)

  -- test_the_sample_number_follows_a_drag_and_a_cancel
  on({}, function(case, picker)
    FindUI.click(case.pick(2))
    picker:drag(1, 0, 0)
    assert(same(case.number(), RED), "a drag")
    picker:cancel()
    assert(same(case.number(), Presets.Get("wow_default").unread_badge_text), "a cancel")
  end)

  -- test_repaint_all_keeps_the_shown_look
  on({}, function(case)
    local draenor = case.button("Theme Preset", "plumber_warm")
    draenor:GetScript("OnEnter")(draenor)
    Badge.RepaintAll()
    assert(same(case.circle(), Presets.Get("plumber_warm").unread_badge), "still the hovered theme")
  end)

  Theme.SetPreset("wow_default")
end
