local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The Icons panel's defaults, selector option lists and slider value formats.
local Options = {}

Options.DEFAULTS = {
  badgePulse = true,
  showUnreadBadge = true,
  showGuildWidget = false,
  showGuildPreview = true,
  guildPreviewPosition = "right",
  iconSize = 42,
  iconDesaturated = true,
  iconBackground = true,
  iconBorder = true,
  iconBorderThemed = true,
  widgetShape = "circle",
  widgetStrata = "HIGH",
  lockToggleIcon = false,
  shareWidgetPosition = false,
  widgetTransparency = 0,
  widgetPreviewAutoDismissSeconds = 30,
  guildPreviewAutoDismissSeconds = 30,
  widgetPreviewPosition = "right",
  iconMode = "widget",
}

-- Largest Icon Size the slider allows; the preview's sample box fits it.
Options.ICON_SIZE_MAX = 64

-- The keys of the look ResolveLook builds.
Options.LOOK_KEYS = {
  "iconSize",
  "iconDesaturated",
  "widgetShape",
  "iconBackground",
  "iconBorder",
  "iconBorderThemed",
  "widgetTransparency",
  "showUnreadBadge",
  "badgePulse",
}

-- The widget look from saved settings, with override keys (a hovered option)
-- on top. Same rules as the real widget's getters: toggles are on unless false.
function Options.ResolveLook(settings, override)
  local function pick(key)
    if override and override[key] ~= nil then
      return override[key]
    end

    return settings[key]
  end

  local look = {
    iconSize = pick("iconSize") or Options.DEFAULTS.iconSize,
    widgetShape = pick("widgetShape") == "square" and "square" or "circle",
    widgetTransparency = pick("widgetTransparency") or 0,
    showUnreadBadge = pick("showUnreadBadge") ~= false,
    badgePulse = pick("badgePulse") ~= false,
    iconDesaturated = pick("iconDesaturated") ~= false,
    iconBackground = pick("iconBackground") ~= false,
    iconBorder = pick("iconBorder") ~= false,
    iconBorderThemed = pick("iconBorderThemed") ~= false,
  }

  return look
end

-- Button size and gap of the panel's selector rows.
Options.SELECTOR_BUTTON_WIDTH = 60
Options.SELECTOR_BUTTON_HEIGHT = 26
Options.SELECTOR_BUTTON_SPACING = 4

local POSITION_OPTION_SPECS = {
  { key = "right", label = "Right" },
  { key = "left", label = "Left" },
  { key = "top", label = "Above" },
  { key = "bottom", label = "Below" },
}

local function text(key)
  return Localization.Text(key)
end

local function attachedPositions()
  local options = {}
  for _, spec in ipairs(POSITION_OPTION_SPECS) do
    options[#options + 1] = { key = spec.key, label = text(spec.label) }
  end
  return options
end

function Options.GuildPreviewDisabledReason()
  return text('Turn on "Show guild message preview" to use this.')
end

function Options.BuildGuildPositionOptions(enabled)
  local options = attachedPositions()
  if not enabled then
    local reason = Options.GuildPreviewDisabledReason()
    for _, option in ipairs(options) do
      option.disabled = true
      option.disabledReason = reason
    end
  end
  return options
end

function Options.BuildPositionOptions()
  local options = attachedPositions()
  options[#options + 1] = { key = "detached", label = text("Detached") }
  return options
end

function Options.BuildIconModeOptions()
  return {
    { key = "widget", label = text("Widget") },
    { key = "minimap", label = text("Minimap") },
    { key = "both", label = text("Both") },
    { key = "none", label = text("None") },
  }
end

function Options.BuildWidgetShapeOptions()
  local options = {
    { key = "circle", label = text("Circle") },
    { key = "square", label = text("Square") },
  }

  return options
end

function Options.BuildStrataOptions()
  return {
    { key = "BACKGROUND", label = text("Background") },
    { key = "LOW", label = text("Low") },
    { key = "MEDIUM", label = text("Medium") },
    { key = "HIGH", label = text("High") },
  }
end

function Options.PxFormat(v)
  return tostring(math.floor(v + 0.5)) .. "px"
end

function Options.PercentFormat(v)
  return tostring(math.floor(v * 100 + 0.5)) .. "%"
end

function Options.SecondsFormat(v)
  local n = math.floor(v + 0.5)
  if n <= 0 then
    return text("Off")
  end
  return tostring(n) .. "s"
end

ns.IconSettingsOptions = Options
return Options
