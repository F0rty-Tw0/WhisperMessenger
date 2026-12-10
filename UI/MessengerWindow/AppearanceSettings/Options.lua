local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Fonts = ns.ThemeFonts or require("WhisperMessenger.UI.Theme.Fonts")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local Presets = ns.ThemePresets or require("WhisperMessenger.UI.Theme.Presets")
local BubbleColors = ns.ThemeBubbleColors or require("WhisperMessenger.UI.Theme.BubbleColors")
local FontFamilies = ns.ThemeFontFamilies or require("WhisperMessenger.UI.Theme.FontFamilies")

local Options = {}

local OUTLINE_OPTION_SPECS = {
  { key = "NONE", label = "None", tooltip = "No outline on text.", fontFlags = "" },
  { key = "OUTLINE", label = "Outline", tooltip = "Thin outline for readability.", fontFlags = "OUTLINE" },
  { key = "THICKOUTLINE", label = "Thick", tooltip = "Thick outline for maximum contrast.", fontFlags = "THICKOUTLINE" },
}

-- Theme preset display labels are branding (Midnight, Shadowlands, Draenor,
-- Azeroth) — they identify the preset to the player, not the underlying
-- expansion's color palette.
local PRESET_LABELS = {
  wow_default = { label = "Midnight", tooltip = "Default colors and contrasts." },
  elvui_dark = { label = "Shadowlands", tooltip = "Dark UI style inspired by ElvUI." },
  plumber_warm = { label = "Draenor", tooltip = "Warm tones with softer contrast." },
  jade_dark = { label = "Pandaria", tooltip = "Dark charcoal with jade accents, inspired by EllesmereUI." },
  wow_native = { label = "Azeroth", tooltip = "Native WoW colors with gold accents." },
  -- Offered only while EllesmereUI is loaded.
  ellesmere_ui = { label = "EllesmereUI", tooltip = "Matches your EllesmereUI accent color, panel color and font." },
}

local HUD_STYLE_SPECS = {
  { key = "off", label = "Off", tooltip = "Uses the messenger's own window style. Requires /reload to apply." },
  {
    key = "classic",
    label = "Classic",
    tooltip = "Replaces the messenger window border, title bar, and close button with Blizzard's default UI style. Requires /reload to apply.",
  },
  { key = "retail", label = "Modern", tooltip = "Uses the modern game window style. Requires /reload to apply." },
}

local SCREEN_EDGE_SPECS = {
  { key = "off", label = "Off", tooltip = "The compact window stays where you move it." },
  {
    key = "left",
    label = "Left",
    tooltip = "Holds the compact window against this edge of the screen at full height. It slides out when it opens and back in when it closes. Only while Compact window is on.",
  },
  {
    key = "right",
    label = "Right",
    tooltip = "Holds the compact window against this edge of the screen at full height. It slides out when it opens and back in when it closes. Only while Compact window is on.",
  },
}

local BUBBLE_COLOR_LABELS = {
  default = { label = "Default", tooltip = "Uses your theme's bubble colors." },
  shadow = { label = "Shadow", tooltip = "Muted dark tones." },
  ember = { label = "Ember", tooltip = "Warm earthy tones." },
  arcane = { label = "Arcane", tooltip = "Purple arcane-infused tones." },
  frost = { label = "Frost", tooltip = "Cool steel-blue tones." },
  fel = { label = "Fel", tooltip = "Eerie fel-green tones." },
}

local function localizeOptionSpecs(specs)
  local localized = {}
  for _, spec in ipairs(specs) do
    localized[#localized + 1] = {
      key = spec.key,
      label = Localization.Text(spec.label),
      tooltip = Localization.Text(spec.tooltip),
      fontFlags = spec.fontFlags,
    }
  end
  return localized
end

-- The active theme's palette: "default" bubble and text swatches follow it, not Theme.COLORS.
local function activePalette()
  return Presets.Get(Theme.GetPreset()) or Presets.Get(Presets.WOW_DEFAULT)
end

function Options.BuildFontOptions()
  local families = Fonts.ListFontFamilies and Fonts.ListFontFamilies() or { { key = "default", label = "Default" } }
  local result = {}
  for _, family in ipairs(families) do
    result[#result + 1] = {
      key = family.key,
      label = family.key == "default" and Localization.Text(family.label) or family.label,
      fontPath = FontFamilies.FetchPath(family.key),
    }
  end
  return result
end

function Options.BuildOutlineOptions()
  return localizeOptionSpecs(OUTLINE_OPTION_SPECS)
end

function Options.BuildFontColorOptions()
  local presets = Fonts.ListFontColorPresets and Fonts.ListFontColorPresets() or {}
  local palette = activePalette()
  local result = {}
  for _, p in ipairs(presets) do
    result[#result + 1] = {
      key = p.key,
      label = Localization.Text(p.label),
      tooltip = p.rgba and (Localization.Text(p.label) .. Localization.Text(" text color")) or Localization.Text("Use theme colors"),
      swatches = { p.rgba or palette.text_received },
    }
  end
  return result
end

-- Retail needs game templates some clients lack; it shows but can't be picked.
function Options.BuildHudStyleOptions()
  local options = localizeOptionSpecs(HUD_STYLE_SPECS)
  if Hud.RetailAvailable() then
    return options
  end
  for _, option in ipairs(options) do
    if option.key == "retail" then
      option.disabled = true
      option.disabledReason = Localization.Text("Not available on this game version.")
    end
  end
  return options
end

function Options.BuildScreenEdgeOptions()
  return localizeOptionSpecs(SCREEN_EDGE_SPECS)
end

function Options.BuildThemePresetOptions()
  local keys = Theme.ListPresets and Theme.ListPresets() or { "wow_default", "elvui_dark", "plumber_warm" }
  local options = SettingsControls.ProjectLabeledOptions(keys, PRESET_LABELS, function(key)
    return { label = key, tooltip = "Theme preset" }
  end, Localization.Text)
  for _, option in ipairs(options) do
    local palette = Presets.Get(option.key)
    if palette then
      option.swatches = { palette.bg_primary, palette.accent, palette.bg_bubble_out }
    end
  end
  return options
end

function Options.BuildBubbleColorOptions()
  local keys = Theme.ListBubblePresets and Theme.ListBubblePresets() or { "default" }
  local options = SettingsControls.ProjectLabeledOptions(keys, BUBBLE_COLOR_LABELS, function(key)
    return { label = key, tooltip = "Bubble color preset" }
  end, Localization.Text)
  local palette = activePalette()
  for _, option in ipairs(options) do
    local colors = BubbleColors.GetPresetColors(option.key) or palette
    option.swatches = { colors.bg_bubble_in, colors.bg_bubble_out }
  end
  return options
end

-- Slider value labels: 0.7 → "70%", 12 → "12px".
function Options.PercentLabel(v)
  return tostring(math.floor(v * 100 + 0.5)) .. "%"
end

function Options.PixelLabel(v)
  return tostring(math.floor(v + 0.5)) .. "px"
end

ns.AppearanceSettingsOptions = Options
return Options
