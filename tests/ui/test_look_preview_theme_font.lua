require("tests.helpers.fake_ui")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Presets = require("WhisperMessenger.UI.Theme.Presets")
local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
local FontColors = require("WhisperMessenger.UI.Theme.FontColors")
local BadgeColors = require("WhisperMessenger.UI.Theme.BadgeColors")
local LookPreview = require("WhisperMessenger.UI.Theme.LookPreview")

local FRIZQT = "Fonts\\FRIZQT__.TTF"
local ELLESMERE_FONT = "Interface\\AddOns\\EllesmereUI\\media\\Font.ttf"
local HIGHLIGHT = "WM_Highlight"

local function withClientLocale(locale, fn)
  local saved = rawget(_G, "GetLocale")
  rawset(_G, "GetLocale", function()
    return locale
  end)
  local ok, err = pcall(fn)
  rawset(_G, "GetLocale", saved)
  if not ok then
    error(err, 0)
  end
end

-- Real presets, colors and fonts; only EllesmereUI's font comes from a fake bridge.
local function deps(bridgeFont)
  return {
    Presets = Presets,
    BubbleColors = BubbleColors,
    FontColors = FontColors,
    Fonts = Fonts,
    BadgeColors = BadgeColors,
    EllesmereBridge = {
      FontPath = function()
        return bridgeFont
      end,
    },
  }
end

local function fontPath(activeThemeFont, saved, overrides, bridgeFont)
  Fonts.Initialize("default")
  Fonts.SetThemeFontPath(activeThemeFont)
  return LookPreview.Resolve(saved, overrides, deps(bridgeFont)).font.path
end

-- name, active preset's theme font, saved theme, hovered theme, bridge font, expected path
local ROWS = {
  { "hover_ellesmere_while_default_active_shows_ellesmere_font", nil, "wow_default", Presets.ELLESMERE_UI, ELLESMERE_FONT, ELLESMERE_FONT },
  { "hover_default_while_ellesmere_active_drops_ellesmere_font", ELLESMERE_FONT, Presets.ELLESMERE_UI, "wow_default", ELLESMERE_FONT, FRIZQT },
  { "saved_ellesmere_without_hover_keeps_ellesmere_font", ELLESMERE_FONT, Presets.ELLESMERE_UI, nil, ELLESMERE_FONT, ELLESMERE_FONT },
  { "hover_ellesmere_without_bridge_font_uses_game_font", nil, "wow_default", Presets.ELLESMERE_UI, nil, FRIZQT },
}

return function()
  withClientLocale("enUS", function()
    for _, row in ipairs(ROWS) do
      local name, active, savedTheme, hovered, bridgeFont, expected = row[1], row[2], row[3], row[4], row[5], row[6]
      local path = fontPath(active, { themePreset = savedTheme }, hovered and { themePreset = hovered } or nil, bridgeFont)
      assert(path == expected, "test_" .. name .. ": got " .. tostring(path))
    end

    -- test_hover_preview_leaves_the_real_chat_font_alone
    Fonts.Initialize("default")
    Fonts.SetThemeFontPath(nil)
    local before, revision = _G[HIGHLIGHT]:GetFont(), Fonts.Revision()
    LookPreview.Resolve({ themePreset = "wow_default" }, { themePreset = Presets.ELLESMERE_UI }, deps(ELLESMERE_FONT))
    assert(_G[HIGHLIGHT]:GetFont() == before and Fonts.Revision() == revision, "test_preview_leaves_chat_font: font objects touched")
    assert(Fonts.ResolveFor("default", 12, "NONE", "GameFontHighlight") == FRIZQT, "test_preview_leaves_chat_font: theme font state changed")
  end)
end
