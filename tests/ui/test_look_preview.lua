require("tests.helpers.fake_ui")
local BadgeColors = require("WhisperMessenger.UI.Theme.BadgeColors")
local LookPreview = require("WhisperMessenger.UI.Theme.LookPreview")

local function c(r, g, b)
  return { r, g, b, 1 }
end
local ALPHA = {
  bg_primary = c(0.1, 0, 0),
  text_secondary = c(0.2, 0, 0),
  bg_bubble_in = c(0.3, 0, 0),
  bg_bubble_out = c(0.4, 0, 0),
  text_received = c(0.5, 0, 0),
  text_sent = c(0.6, 0, 0),
  unread_badge = c(0.7, 0, 0),
  unread_badge_text = c(0.8, 0, 0),
}
local BETA = {
  bg_primary = c(0, 0.1, 0),
  text_secondary = c(0, 0.2, 0),
  bg_bubble_in = c(0, 0.3, 0),
  bg_bubble_out = c(0, 0.4, 0),
  text_received = c(0, 0.5, 0),
  text_sent = c(0, 0.6, 0),
  unread_badge = c(0, 0.7, 0),
  unread_badge_text = c(0, 0.8, 0),
}
local EMBER = { bg_bubble_in = c(0.7, 0.7, 0), bg_bubble_out = c(0.8, 0.8, 0) }
local GOLD = c(1, 0.82, 0)
local RED = c(1, 0, 0)
local INHERITED = { name = "GameTooltipText" }

local function clone(t)
  local out = {}
  for k, v in pairs(t) do
    out[k] = { v[1], v[2], v[3], v[4] }
  end
  return out
end
local fontCalls = {}
local function fakeDeps(inherited)
  return {
    Presets = {
      WOW_DEFAULT = "alpha",
      Get = function(key)
        local p = ({ alpha = ALPHA, beta = BETA })[key]
        return p and clone(p)
      end,
    },
    BubbleColors = {
      GetPresetColors = function(key)
        return key == "ember" and clone(EMBER) or nil
      end,
    },
    FontColors = {
      Get = function(key)
        if key == "gold" then
          return { rgba = GOLD }
        elseif key == "default" then
          return { rgba = nil }
        end
      end,
    },
    Fonts = {
      DEFAULT_BASE_SIZE = 12,
      ResolveFor = function(mode, size, outline, gameFont)
        fontCalls[#fontCalls + 1] = { mode, size, outline, gameFont }
        if inherited then
          return nil, nil, nil, INHERITED
        end
        return "path/" .. mode, size, outline == "NONE" and "" or outline
      end,
    },
    BadgeColors = BadgeColors,
  }
end

local function same(a, b)
  return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end
local SAVED =
  { themePreset = "alpha", bubbleColorPreset = "default", fontFamily = "default", fontSize = 14, fontOutline = "NONE", fontColor = "default" }
local BASE = {
  surface = ALPHA.bg_primary,
  meta = ALPHA.text_secondary,
  bubbleIn = ALPHA.bg_bubble_in,
  bubbleOut = ALPHA.bg_bubble_out,
  textIn = ALPHA.text_received,
  textOut = ALPHA.text_sent,
  badgeBg = ALPHA.unread_badge,
  badgeText = ALPHA.unread_badge_text,
  font = { path = "path/default", size = 14, flags = "" },
}

-- name, saved patch, overrides, expected changes on top of BASE
local ROWS = {
  { "no_overrides_equals_saved", {}, nil, {} },
  {
    "theme_override_moves_surface_meta_default_bubbles_and_text",
    {},
    { themePreset = "beta" },
    {
      surface = BETA.bg_primary,
      meta = BETA.text_secondary,
      bubbleIn = BETA.bg_bubble_in,
      bubbleOut = BETA.bg_bubble_out,
      textIn = BETA.text_received,
      textOut = BETA.text_sent,
      badgeBg = BETA.unread_badge,
      badgeText = BETA.unread_badge_text,
    },
  },
  { "bubble_override_changes_only_bubbles", {}, { bubbleColorPreset = "ember" }, { bubbleIn = EMBER.bg_bubble_in, bubbleOut = EMBER.bg_bubble_out } },
  { "font_color_override_changes_only_text", {}, { fontColor = "gold" }, { textIn = GOLD, textOut = GOLD } },
  { "font_family_override_changes_only_font", {}, { fontFamily = "Expressway" }, { font = { path = "path/Expressway", size = 14, flags = "" } } },
  { "outline_override_changes_only_flags", {}, { fontOutline = "OUTLINE" }, { font = { path = "path/default", size = 14, flags = "OUTLINE" } } },
  {
    "theme_override_keeps_custom_bubbles",
    { bubbleColorPreset = "ember" },
    { themePreset = "beta" },
    {
      surface = BETA.bg_primary,
      meta = BETA.text_secondary,
      bubbleIn = EMBER.bg_bubble_in,
      bubbleOut = EMBER.bg_bubble_out,
      textIn = BETA.text_received,
      textOut = BETA.text_sent,
      badgeBg = BETA.unread_badge,
      badgeText = BETA.unread_badge_text,
    },
  },
  {
    "theme_override_keeps_custom_text_color",
    { fontColor = "gold" },
    { themePreset = "beta" },
    {
      surface = BETA.bg_primary,
      meta = BETA.text_secondary,
      bubbleIn = BETA.bg_bubble_in,
      bubbleOut = BETA.bg_bubble_out,
      textIn = GOLD,
      textOut = GOLD,
      badgeBg = BETA.unread_badge,
      badgeText = BETA.unread_badge_text,
    },
  },
  { "saved_circle_changes_only_the_circle", { badgeColor = "ff0000" }, nil, { badgeBg = RED } },
  { "saved_number_changes_only_the_number", { badgeTextColor = "ff0000" }, nil, { badgeText = RED } },
  { "broken_badge_color_follows_the_theme", { badgeColor = "red" }, nil, {} },
  {
    "theme_override_keeps_a_custom_circle",
    { badgeColor = "ff0000" },
    { themePreset = "beta" },
    {
      surface = BETA.bg_primary,
      meta = BETA.text_secondary,
      bubbleIn = BETA.bg_bubble_in,
      bubbleOut = BETA.bg_bubble_out,
      textIn = BETA.text_received,
      textOut = BETA.text_sent,
      badgeBg = RED,
      badgeText = BETA.unread_badge_text,
    },
  },
  { "font_size_override_ignored", {}, { fontSize = 20 }, {} },
  { "unknown_theme_falls_back_to_wow_default", { themePreset = "gone" }, nil, {} },
}

return function()
  for _, row in ipairs(ROWS) do
    local name, patch, overrides, changes = row[1], row[2], row[3], row[4]
    local saved = {}
    for k, v in pairs(SAVED) do
      saved[k] = v
    end
    for k, v in pairs(patch) do
      saved[k] = v
    end
    local look = LookPreview.Resolve(saved, overrides, fakeDeps(false))
    for _, field in ipairs({ "surface", "meta", "bubbleIn", "bubbleOut", "textIn", "textOut", "badgeBg", "badgeText" }) do
      assert(same(look[field], changes[field] or BASE[field]), "test_" .. name .. ": " .. field)
    end
    local font = changes.font or BASE.font
    assert(look.font.path == font.path and look.font.size == font.size and look.font.flags == font.flags, "test_" .. name .. ": font")
  end

  -- test_resolve_for_called_with_message_game_font
  do
    fontCalls = {}
    LookPreview.Resolve(SAVED, nil, fakeDeps(false))
    local call = fontCalls[1]
    assert(call[1] == "default" and call[2] == 14 and call[3] == "NONE" and call[4] == "GameFontHighlight", "test_resolve_for_args")
  end

  -- test_missing_saved_keys_use_defaults
  do
    local look = LookPreview.Resolve({}, nil, fakeDeps(false))
    assert(
      same(look.surface, ALPHA.bg_primary) and look.font.path == "path/default" and look.font.size == 12 and look.font.flags == "",
      "test_missing_saved_defaults"
    )
  end

  -- test_multi_script_returns_inherited_object
  do
    local look = LookPreview.Resolve(SAVED, { fontFamily = "Expressway" }, fakeDeps(true))
    assert(look.font.object == INHERITED and look.font.path == nil, "test_multi_script_inherited")
  end

  -- test_resolve_does_not_mutate_inputs
  do
    local saved, overrides = { themePreset = "alpha" }, { themePreset = "beta" }
    LookPreview.Resolve(saved, overrides, fakeDeps(false))
    assert(saved.themePreset == "alpha" and overrides.themePreset == "beta" and saved.fontSize == nil, "test_no_mutation")
  end

  -- test_default_bubbles_read_presets_not_theme_colors (Am. 8, real deps)
  do
    local Theme = require("WhisperMessenger.UI.Theme")
    local Presets = require("WhisperMessenger.UI.Theme.Presets")
    local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
    Theme.SetPreset("wow_default")
    BubbleColors.SetPreset("ember") -- overwrites Theme.COLORS bubble entries
    local look = LookPreview.Resolve({ themePreset = "wow_default", bubbleColorPreset = "default" }, nil)
    local palette = Presets.Get("wow_default")
    assert(same(look.bubbleIn, palette.bg_bubble_in) and same(look.bubbleOut, palette.bg_bubble_out), "test_default_bubbles_from_presets")
    assert(not same(look.bubbleIn, { 0.24, 0.18, 0.14, 0.90 }), "test_default_bubbles_not_theme_colors")
    BubbleColors.SetPreset("default")
  end
end
