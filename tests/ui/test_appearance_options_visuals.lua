require("tests.helpers.fake_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local Presets = require("WhisperMessenger.UI.Theme.Presets")
local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
local Localization = require("WhisperMessenger.Locale.Localization")
local Options = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")

local function same(a, b)
  return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

local function byKey(list, key)
  for _, option in ipairs(list) do
    if option.key == key then
      return option
    end
  end
  error("no option " .. key)
end

return function()
  Localization.Configure({ language = "enUS" })
  Theme.SetPreset("wow_default")
  BubbleColors.SetPreset("ember") -- overwrites Theme.COLORS bubble entries

  -- test_theme_options_carry_surface_accent_and_outgoing_bubble
  for _, option in ipairs(Options.BuildThemePresetOptions()) do
    local palette = Presets.Get(option.key)
    if palette then
      local s = option.swatches
      assert(s and #s == 3, option.key .. ": three theme swatches")
      assert(
        same(s[1], palette.bg_primary) and same(s[2], palette.accent) and same(s[3], palette.bg_bubble_out),
        option.key .. ": surface, accent, outgoing bubble"
      )
    end
  end
  assert(byKey(Options.BuildThemePresetOptions(), "wow_default").label == "Midnight", "labels unchanged")

  -- test_bubble_sets_carry_in_and_out
  do
    local ember = byKey(Options.BuildBubbleColorOptions(), "ember")
    assert(same(ember.swatches[1], { 0.24, 0.18, 0.14, 0.90 }) and same(ember.swatches[2], { 0.55, 0.30, 0.18, 0.84 }), "ember: in, out")
  end

  -- test_default_bubble_set_reads_the_theme_palette_not_theme_colors (Am. 8)
  do
    local palette = Presets.Get("wow_default")
    local default = byKey(Options.BuildBubbleColorOptions(), "default")
    assert(same(default.swatches[1], palette.bg_bubble_in) and same(default.swatches[2], palette.bg_bubble_out), "default: theme palette bubbles")
    assert(not same(default.swatches[1], Theme.COLORS.bg_bubble_in), "default: not Theme.COLORS (ember overwrote it)")
  end

  -- test_default_swatches_follow_a_theme_change
  do
    Theme.SetPreset("elvui_dark")
    local palette = Presets.Get("elvui_dark")
    local default = byKey(Options.BuildBubbleColorOptions(), "default")
    assert(same(default.swatches[1], palette.bg_bubble_in), "default bubbles follow the new theme")
    assert(same(byKey(Options.BuildFontColorOptions(), "default").swatches[1], palette.text_received), "default text color follows the new theme")
    Theme.SetPreset("wow_default")
  end

  -- test_text_colors_carry_one_swatch
  do
    local list = Options.BuildFontColorOptions()
    local gold = byKey(list, "gold")
    assert(#gold.swatches == 1 and same(gold.swatches[1], { 1, 0.82, 0, 1 }), "gold: one gold dot")
    assert(same(byKey(list, "default").swatches[1], Presets.Get("wow_default").text_received), "default: theme text_received")
  end

  -- test_outline_options_carry_their_flags
  do
    local list = Options.BuildOutlineOptions()
    assert(
      byKey(list, "NONE").fontFlags == ""
        and byKey(list, "OUTLINE").fontFlags == "OUTLINE"
        and byKey(list, "THICKOUTLINE").fontFlags == "THICKOUTLINE",
      "outline flags"
    )
    assert(byKey(list, "THICKOUTLINE").label == "Thick", "labels unchanged")
  end

  -- test_other_lists_carry_no_visuals
  for _, option in ipairs(Options.BuildHudStyleOptions()) do
    assert(option.swatches == nil and option.fontFlags == nil, option.key .. ": HUD style has no visuals")
  end

  BubbleColors.SetPreset("default")
end
