local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Turns saved look settings plus one hovered option into the colors and font
-- a preview draws. Pure: reads presets, never Theme.COLORS, writes nothing.
local LookPreview = {}

local KEYS = { "themePreset", "bubbleColorPreset", "fontFamily", "fontOutline", "fontColor", "badgeColor", "badgeTextColor" }

local function defaultDeps()
  return {
    Presets = ns.ThemePresets or require("WhisperMessenger.UI.Theme.Presets"),
    BubbleColors = ns.ThemeBubbleColors or require("WhisperMessenger.UI.Theme.BubbleColors"),
    FontColors = ns.ThemeFontColors or require("WhisperMessenger.UI.Theme.FontColors"),
    Fonts = ns.ThemeFonts or require("WhisperMessenger.UI.Theme.Fonts"),
    BadgeColors = ns.ThemeBadgeColors or require("WhisperMessenger.UI.Theme.BadgeColors"),
    EllesmereBridge = ns.ThemeEllesmereBridge or require("WhisperMessenger.UI.Theme.EllesmereBridge"),
  }
end

local function copy(rgba)
  return { rgba[1], rgba[2], rgba[3], rgba[4] }
end

local function effectiveKeys(saved, overrides, deps)
  local keys = {
    themePreset = deps.Presets.WOW_DEFAULT,
    bubbleColorPreset = "default",
    fontFamily = "default",
    fontOutline = "NONE",
    fontColor = "default",
    badgeColor = "default",
    badgeTextColor = "default",
  }
  for _, key in ipairs(KEYS) do
    if overrides and overrides[key] ~= nil then
      keys[key] = overrides[key]
    elseif saved and saved[key] ~= nil then
      keys[key] = saved[key]
    end
  end
  keys.fontSize = (saved and saved.fontSize) or deps.Fonts.DEFAULT_BASE_SIZE
  return keys
end

-- The font the shown theme brings, as Theme.SetPreset would set it; false for none.
local function themeFontFor(themeKey, deps)
  if themeKey ~= deps.Presets.ELLESMERE_UI then
    return false
  end
  return deps.EllesmereBridge.FontPath() or false
end

local function resolveFont(keys, deps)
  local themeFont = themeFontFor(keys.themePreset, deps)
  local path, size, flags, inherited = deps.Fonts.ResolveFor(keys.fontFamily, keys.fontSize, keys.fontOutline, "GameFontHighlight", themeFont)
  if path == nil then
    return { object = inherited }
  end
  return { path = path, size = size, flags = flags }
end

function LookPreview.Resolve(saved, overrides, deps)
  deps = deps or defaultDeps()
  local keys = effectiveKeys(saved, overrides, deps)
  local palette = deps.Presets.Get(keys.themePreset) or deps.Presets.Get(deps.Presets.WOW_DEFAULT)
  local bubbles = deps.BubbleColors.GetPresetColors(keys.bubbleColorPreset)
  local fontColor = deps.FontColors.Get(keys.fontColor)
  local textRgba = fontColor and fontColor.rgba
  local badgeBg, badgeText = deps.BadgeColors.Resolve(keys.badgeColor, keys.badgeTextColor, palette)
  return {
    surface = copy(palette.bg_primary),
    meta = copy(palette.text_secondary),
    bubbleIn = copy((bubbles or palette).bg_bubble_in),
    bubbleOut = copy((bubbles or palette).bg_bubble_out),
    textIn = copy(textRgba or palette.text_received),
    textOut = copy(textRgba or palette.text_sent),
    badgeBg = copy(badgeBg),
    badgeText = copy(badgeText),
    font = resolveFont(keys, deps),
  }
end

ns.LookPreview = LookPreview
return LookPreview
