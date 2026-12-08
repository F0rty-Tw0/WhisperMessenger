local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Fonts = ns.ThemeFonts or require("WhisperMessenger.UI.Theme.Fonts")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")

local Options = {}

local OUTLINE_OPTION_SPECS = {
  { key = "NONE", label = "None", tooltip = "No outline on text." },
  { key = "OUTLINE", label = "Outline", tooltip = "Thin outline for readability." },
  { key = "THICKOUTLINE", label = "Thick", tooltip = "Thick outline for maximum contrast." },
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
    }
  end
  return localized
end

function Options.BuildFontOptions()
  local families = Fonts.ListFontFamilies and Fonts.ListFontFamilies() or { { key = "default", label = "Default" } }
  local result = {}
  for _, family in ipairs(families) do
    result[#result + 1] = {
      key = family.key,
      label = family.key == "default" and Localization.Text(family.label) or family.label,
    }
  end
  return result
end

function Options.BuildOutlineOptions()
  return localizeOptionSpecs(OUTLINE_OPTION_SPECS)
end

function Options.BuildFontColorOptions()
  local presets = Fonts.ListFontColorPresets and Fonts.ListFontColorPresets() or {}
  local result = {}
  for _, p in ipairs(presets) do
    result[#result + 1] = {
      key = p.key,
      label = Localization.Text(p.label),
      tooltip = p.rgba and (Localization.Text(p.label) .. Localization.Text(" text color")) or Localization.Text("Use theme colors"),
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
  return SettingsControls.ProjectLabeledOptions(keys, PRESET_LABELS, function(key)
    return { label = key, tooltip = "Theme preset" }
  end, Localization.Text)
end

local GLOW_THEME_SPEC = { key = "theme", label = "Theme", tooltip = "Follows the active theme's accent color." }
local GLOW_CUSTOM_SPEC = { key = "custom", label = "Custom", tooltip = "Pick your own glow color." }

-- Theme (nothing saved), the theme presets (each meaning that preset's accent), then Custom.
function Options.BuildGlowColorOptions()
  local options = { localizeOptionSpecs({ GLOW_THEME_SPEC })[1] }
  for _, opt in ipairs(Options.BuildThemePresetOptions()) do
    opt.tooltip = Localization.Text("Glows in this theme's accent color.")
    options[#options + 1] = opt
  end
  options[#options + 1] = localizeOptionSpecs({ GLOW_CUSTOM_SPEC })[1]
  return options
end

function Options.BuildBubbleColorOptions()
  local keys = Theme.ListBubblePresets and Theme.ListBubblePresets() or { "default" }
  return SettingsControls.ProjectLabeledOptions(keys, BUBBLE_COLOR_LABELS, function(key)
    return { label = key, tooltip = "Bubble color preset" }
  end, Localization.Text)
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
