local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local FakeColorPicker = require("tests.helpers.fake_color_picker")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local ColorPicker = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")
local Localization = require("WhisperMessenger.Locale.Localization")
local BadgeColors = require("WhisperMessenger.UI.Theme.BadgeColors")
local Theme = require("WhisperMessenger.UI.Theme")

-- The "Unread Badge Colors" row, clicked on the real Appearance page.

local LABEL = "Unread Badge Colors"
local TOOLTIP = "Press Okay in the color picker to keep your color. Muted chats and the number on the Requests tab stay gray."
local RED = { 1, 0, 0 }

-- Dots are always drawn opaque, so alpha does not count.
local function same(got, want)
  for i = 1, 3 do
    if math.abs(got[i] - want[i]) > 0.0001 then
      return false
    end
  end
  return true
end

local function lit(btn)
  return btn._selected
end

local function dot(btn, index)
  return btn.swatchDots[index or 1].vertexColor
end

-- body(case, picker) on a fresh page; case holds the page, its three buttons
-- and the badge color changes it saved.
local function on(kind, config, body)
  FakeColorPicker.With(kind, function(picker)
    Theme.SetPreset("wow_default")
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    local changes = {}
    local page = AppearanceSettings.Create(factory, parent, config, {
      onChange = function(key, value)
        if key == "badgeColor" or key == "badgeTextColor" then
          changes[#changes + 1] = { key = key, value = value }
        end
      end,
    })
    local buttons = FindUI.selectorButtons(page.frame, LABEL)
    local case = { page = page, changes = changes, circle = buttons[1], number = buttons[2], theme = buttons[3] }
    -- The value saved last for `key`, or nil.
    case.saved = function(key)
      for i = #changes, 1, -1 do
        if changes[i].key == key then
          return changes[i].value
        end
      end
      return nil
    end
    local ok, err = pcall(body, case, picker)
    ColorPicker.Close()
    Theme.SetPreset("wow_default")
    assert(ok, err)
  end)
end

-- Both ways back to the theme close the picker for good.
local function assertBackOnTheTheme(case, picker, name)
  assert(case.saved("badgeColor") == "default" and case.saved("badgeTextColor") == "default", name .. ": both back to default")
  assert(not picker:IsShown(), name .. ": the picker closes")
  local before = #case.changes
  picker.info.cancelFunc()
  assert(#case.changes == before, name .. ": a late Cancel saves nothing")
  assert(lit(case.theme) and same(dot(case.circle), Theme.COLORS.unread_badge), name .. ": Theme colors is lit")
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_the_buttons_say_what_they_do
  on("retail", {}, function(case)
    assert(case.circle.label.text == "Circle" and case.number.label.text == "Number" and case.theme.label.text == "Theme colors", "labels")
    assert(case.circle._tooltipText == TOOLTIP and case.number._tooltipText == TOOLTIP, "the picker's rule is in the tooltip")
    assert(case.theme._tooltipText == nil, "Theme colors has no tooltip")
  end)

  -- test_unset_shows_theme_dots_and_lights_theme_colors
  on("retail", {}, function(case)
    assert(same(dot(case.circle), Theme.COLORS.unread_badge), "circle dot")
    assert(same(dot(case.number), Theme.COLORS.unread_badge_text), "number dot")
    assert(#case.theme.swatchDots == 2 and lit(case.theme) and not lit(case.circle) and not lit(case.number), "on the theme")
    assert(same(dot(case.theme, 1), Theme.COLORS.unread_badge) and same(dot(case.theme, 2), Theme.COLORS.unread_badge_text), "both theme dots")
  end)

  -- test_one_saved_color_shows_its_dot_and_lights_nothing
  on("retail", { badgeColor = "ff0000" }, function(case)
    assert(same(dot(case.circle), RED), "saved circle dot")
    assert(same(dot(case.number), Theme.COLORS.unread_badge_text), "the number stays on the theme")
    assert(same(dot(case.theme, 1), Theme.COLORS.unread_badge), "Theme colors keeps the theme's dots")
    assert(not lit(case.circle) and not lit(case.number) and not lit(case.theme), "nothing lit")
  end)

  -- test_a_drag_saves_and_moves_the_dot
  on("retail", {}, function(case, picker)
    FindUI.click(case.circle)
    picker:drag(1, 0, 0)
    local first = case.changes[1]
    assert(first.key == "badgeColor" and first.value == "ff0000" and #case.changes == 1, "saved once")
    assert(same(dot(case.circle), RED) and not lit(case.circle) and not lit(case.theme), "dot moved, nothing lit")
  end)

  -- test_opening_alone_saves_nothing_and_keeps_the_light
  on("retail", {}, function(case, picker)
    FindUI.click(case.circle)
    local circle = Theme.COLORS.unread_badge
    local shown = BadgeColors.Hex(picker:GetColorRGB())
    assert(picker:IsShown() and shown == BadgeColors.Hex(circle[1], circle[2], circle[3]), "opens on the badge's color")
    assert(#case.changes == 0 and lit(case.theme) and not lit(case.circle), "nothing changed")
  end)

  -- test_cancel_puts_the_setting_back
  for _, row in ipairs({ { nil, "default" }, { "00ff00", "00ff00" }, { "red", "default" } }) do
    on("retail", { badgeColor = row[1] }, function(case, picker)
      FindUI.click(case.circle)
      picker:drag(1, 0, 0)
      picker:cancel()
      assert(case.saved("badgeColor") == row[2], "cancel from " .. tostring(row[1]))
      assert(lit(case.theme) == (row[2] == "default"), "the light follows")
    end)
  end

  -- test_a_color_event_after_okay_leaves_the_setting_alone
  for _, kind in ipairs({ "retail", "classic" }) do
    on(kind, {}, function(case, picker)
      FindUI.click(case.circle)
      picker:drag(1, 0, 0)
      picker:okay()
      picker:drag(0, 0, 1)
      assert(#case.changes == 1 and case.saved("badgeColor") == "ff0000", kind .. ": the picked color stays")
      assert(same(dot(case.circle), RED), kind .. ": so does its dot")
    end)
  end

  -- test_number_writes_its_own_key
  on("retail", {}, function(case, picker)
    FindUI.click(case.number)
    picker:drag(1, 0, 0)
    assert(case.saved("badgeTextColor") == "ff0000" and case.saved("badgeColor") == nil, "only the number")
    assert(same(dot(case.number), RED) and same(dot(case.circle), Theme.COLORS.unread_badge), "only its dot moves")
  end)

  -- test_classic_a_second_click_on_the_same_button_keeps_the_picker
  on("classic", { badgeColor = "00ff00" }, function(case, picker)
    local setup, opened = picker.SetupColorPickerAndShow, 0
    function picker:SetupColorPickerAndShow(info)
      opened = opened + 1
      setup(self, info)
    end
    FindUI.click(case.circle)
    picker:drag(1, 0, 0)
    FindUI.click(case.circle)
    assert(opened == 1 and picker:IsShown() and not lit(case.circle), "the picker stays as it is")
    picker:cancel()
    assert(case.saved("badgeColor") == "00ff00", "back to before the first click")
  end)

  -- test_classic_switching_buttons_keeps_the_first_color
  on("classic", {}, function(case, picker)
    FindUI.click(case.circle)
    picker:drag(1, 0, 0)
    FindUI.click(case.number)
    picker:drag(0, 1, 0)
    picker:cancel()
    assert(case.saved("badgeColor") == "ff0000" and case.saved("badgeTextColor") == "default", "only the number goes back")
  end)

  -- test_theme_colors_closes_the_picker_and_resets_both
  on("classic", { badgeTextColor = "00ff00" }, function(case, picker)
    FindUI.click(case.circle)
    picker:drag(1, 0, 0)
    FindUI.click(case.theme)
    assertBackOnTheTheme(case, picker, "Theme colors")
  end)

  -- test_reset_to_defaults_does_the_same
  on("classic", { badgeTextColor = "00ff00" }, function(case, picker)
    FindUI.click(case.circle)
    picker:drag(1, 0, 0)
    FindUI.click(FindUI.byLabel(case.page.frame, "Reset to Defaults"))
    assertBackOnTheTheme(case, picker, "Reset to Defaults")
  end)

  -- test_no_picker_on_this_client
  on("retail", {}, function(case)
    rawset(_G, "ColorPickerFrame", nil)
    FindUI.click(case.circle)
    assert(#case.changes == 0 and lit(case.theme) and not lit(case.circle), "the click does nothing")
  end)

  -- test_theme_change_moves_only_default_dots
  on("retail", { badgeColor = "ff0000" }, function(case)
    local old = Theme.COLORS.unread_badge_text
    local oldNumber = { old[1], old[2], old[3] }
    Theme.SetPreset("plumber_warm")
    case.page.refreshTheme(Theme)
    assert(not same(oldNumber, Theme.COLORS.unread_badge_text), "the themes differ")
    assert(same(dot(case.circle), RED), "the picked circle stays")
    assert(same(dot(case.number), Theme.COLORS.unread_badge_text), "the number follows the theme")
    assert(same(dot(case.theme, 1), Theme.COLORS.unread_badge), "so does Theme colors")
  end)

  -- test_language_change_relabels
  on("retail", {}, function(case)
    Localization.Configure({ language = "ruRU" })
    case.page.setLanguage()
    Localization.Configure({ language = "enUS" })
    local row = FindUI.byLabel(case.page.frame, "Цвета счетчиков непрочитанных")
    assert(row == case.circle.parent, "row label")
    assert(case.number.label.text == "Число" and case.theme.label.text == "Цвета темы", "button labels")
  end)
end
