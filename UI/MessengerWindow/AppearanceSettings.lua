local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")

local ButtonSelector = ns.MessengerWindowButtonSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")
local Options = ns.AppearanceSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")
local WindowStyleSpecs = ns.AppearanceSettingsWindowStyleSpecs or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.WindowStyleSpecs")
local ScreenEdgeRows = ns.AppearanceSettingsScreenEdgeRows or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ScreenEdgeRows")
local LookRows = ns.AppearanceSettingsLookRows or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.LookRows")
local PreviewCard = ns.AppearanceSettingsPreviewCard or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.PreviewCard")
local LookPreview = ns.LookPreview or require("WhisperMessenger.UI.Theme.LookPreview")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")

local AppearanceSettings = {}

local PADDING = Theme.CONTENT_PADDING
local function text(key)
  return Localization.Text(key)
end

local DEFAULTS = {
  -- Must sit on the slider's 0.05 step grid: the slider rounds to steps, so
  -- an off-grid default (previously 0.72) made "Reset to Defaults" persist a
  -- different value (0.70) than the declared default.
  windowOpacityInactive = 0.7,
  windowOpacityActive = 1.0,
  fontFamily = "default",
  fontSize = 12,
  fontOutline = "NONE",
  fontColor = "default",
  bubbleColorPreset = "default",
  windowScale = 1.0,
  compactLayout = false,
  edgeGlow = true,
  windowAnimation = true,
  iconDock = true,
  openAtSavedSpot = true,
  showEmojiButton = true,
  showTwitchEmotes = true,
}

local pctFormat = Options.PercentLabel

-- Settings the preview card draws; the page keeps their saved values itself.
local LOOK_KEYS = { themePreset = true, bubbleColorPreset = true, fontFamily = true, fontSize = true, fontOutline = true, fontColor = true }
-- Matches ButtonSelector's label block above its buttons.
local PREVIEW_LABEL_HEIGHT = 20

-- The look as saved when the page opens; config is not read again for the card.
local function initialLook(config)
  local saved = {}
  for key in pairs(LOOK_KEYS) do
    local default = key == "themePreset" and Hud.DefaultPreset() or DEFAULTS[key]
    saved[key] = config[key] or default
  end
  return saved
end

-- "Preview" label with the sample chat card under it.
local function buildPreviewRow(factory, frame, anchor, gap, saved)
  local spacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING
  local row = factory.CreateFrame("Frame", nil, frame)
  row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, gap)
  local label = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.icon_label)
  label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  label:SetText(text("Preview"))
  local card = PreviewCard.Create(factory, row, {
    width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
    getSaved = function()
      return saved
    end,
    resolve = LookPreview.Resolve,
  })
  card.frame:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -spacing)
  row:SetSize(Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, PREVIEW_LABEL_HEIGHT + spacing + card.height)
  return { row = row, label = label, card = card }
end

function AppearanceSettings.Create(factory, parent, config, options)
  local saveSetting = options.onChange or function(...)
    local _ = ...
  end
  local screenEdgeRows
  local saved = initialLook(config)
  local preview
  -- Every Compact window change (its toggle, Reset to Defaults) shows or hides the edge rows.
  -- A look change (click, slider, Reset to Defaults) redraws the preview card.
  local function onChange(key, value)
    if key == "compactLayout" then
      screenEdgeRows.setCompact(value ~= false)
    end
    if LOOK_KEYS[key] then
      saved[key] = value
    end
    saveSetting(key, value)
    if LOOK_KEYS[key] then
      preview.card.refresh()
    end
  end

  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetAllPoints(parent)

  local header = SettingsControls.CreateHeader(frame, {
    title = text("Appearance"),
    hint = text("Customize theme presets, fonts, and window opacity."),
  })
  local hint = header.hint

  local selectorColors = SettingsControls.SelectorColors(Theme)
  local gap = -Theme.LAYOUT.SETTINGS_SLIDER_ROW_SPACING
  local panel = SettingsControls.NewPanelRegistry()
  preview = buildPreviewRow(factory, frame, hint, gap, saved)

  local function sel(labelText, opts, fallback, initial, onCh, extra)
    local spec = {
      labelText = labelText,
      optionsList = opts,
      fallbackKey = fallback,
      initial = initial,
      colors = selectorColors,
      onChange = onCh,
      rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
      labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
    }
    if extra then
      for k, v in pairs(extra) do
        spec[k] = v
      end
    end
    return ButtonSelector.Create(factory, frame, spec)
  end

  local function slider(label, min, max, step, initial, fmt, onCh, commitOnRelease)
    return SettingsControls.CreateSliderRow(factory, frame, {
      label = label,
      min = min,
      max = max,
      step = step,
      initial = initial,
      formatFn = fmt,
      onChange = onCh,
      commitOnRelease = commitOnRelease,
    })
  end

  local hudDefault = Hud.DefaultStyle()
  local rows = LookRows.Build(frame, preview.row, {
    factory = factory,
    panel = panel,
    sel = sel,
    slider = slider,
    config = config,
    onChange = onChange,
    text = text,
    gap = gap,
    colors = selectorColors,
    defaults = DEFAULTS,
    presetDefault = Hud.DefaultPreset(),
    -- Hovering an option shows it on the card only; nothing is saved.
    previewHover = function(settingKey)
      return function(optionKey)
        if optionKey == nil then
          preview.card.clearHover()
        else
          preview.card.setHover(settingKey, optionKey)
        end
      end
    end,
  })

  local hudStyleSelector = panel:bind(
    sel(text("Native WoW HUD"), Options.BuildHudStyleOptions(), hudDefault, config.hudStyle or hudDefault, function(v)
      onChange("hudStyle", v)
    end),
    { type = "selector", key = "hudStyle", default = hudDefault }
  )
  hudStyleSelector.row:SetPoint("TOPLEFT", rows.lastRow, "BOTTOMLEFT", 0, gap)

  local windowStyleSpecs = WindowStyleSpecs.Build(config, onChange, text, gap)
  local windowStyleToggles = SettingsControls.BuildToggleList(factory, frame, hudStyleSelector.row, windowStyleSpecs)
  SettingsControls.BindToggleSpecs(panel, windowStyleToggles, windowStyleSpecs, DEFAULTS)

  screenEdgeRows = ScreenEdgeRows.Create(sel, panel, config, onChange, windowStyleToggles, gap, options.onLayoutChanged)

  local windowScaleRow = panel:bind(
    slider(text("Window Scale"), 0.75, 1.50, 0.05, config.windowScale or DEFAULTS.windowScale, pctFormat, function(v)
      onChange("windowScale", v)
    end, true),
    { type = "slider", key = "windowScale", default = DEFAULTS.windowScale }
  )
  windowScaleRow.row:SetPoint("TOPLEFT", windowStyleToggles[#windowStyleToggles].row, "BOTTOMLEFT", 0, gap)

  local opacityInactiveRow = panel:bind(
    slider(text("Window Opacity (Inactive)"), 0.3, 1.0, 0.05, config.windowOpacityInactive or DEFAULTS.windowOpacityInactive, pctFormat, function(v)
      onChange("windowOpacityInactive", v)
    end),
    { type = "slider", key = "windowOpacityInactive", default = DEFAULTS.windowOpacityInactive }
  )
  opacityInactiveRow.row:SetPoint("TOPLEFT", windowScaleRow.row, "BOTTOMLEFT", 0, gap)

  local opacityActiveRow = panel:bind(
    slider(text("Window Opacity (Active)"), 0.5, 1.0, 0.05, config.windowOpacityActive or DEFAULTS.windowOpacityActive, pctFormat, function(v)
      onChange("windowOpacityActive", v)
    end),
    { type = "slider", key = "windowOpacityActive", default = DEFAULTS.windowOpacityActive }
  )
  opacityActiveRow.row:SetPoint("TOPLEFT", opacityInactiveRow.row, "BOTTOMLEFT", 0, gap)

  local resetButton = panel:bind(
    UIHelpers.createOptionButton(
      factory,
      frame,
      text("Reset to Defaults"),
      SettingsControls.OptionButtonColors(Theme),
      { height = Theme.LAYOUT.OPTION_BUTTON_HEIGHT, width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, ghost = true }
    ),
    { type = "optionButton" }
  )
  resetButton:SetPoint("TOPLEFT", opacityActiveRow.row, "BOTTOMLEFT", 0, gap)
  resetButton:SetScript("OnClick", function()
    panel:reset(onChange)
  end)

  local bottomSpacer = factory.CreateFrame("Frame", nil, frame)
  bottomSpacer:SetSize(1, PADDING)
  bottomSpacer:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", 0, 0)
  frame._wmBottomMarker = bottomSpacer

  local function refreshTheme(activeTheme)
    activeTheme = activeTheme or Theme
    header.refreshTheme(activeTheme)
    panel:refreshTheme(activeTheme)
    UIHelpers.setTextColor(preview.label, activeTheme.COLORS.text_primary)
    preview.card.refresh()
  end

  refreshTheme(Theme)

  local function setLanguage()
    header.title:SetText(text("Appearance"))
    header.hint:SetText(text("Customize theme presets, fonts, and window opacity."))
    hudStyleSelector.label:SetText(text("Native WoW HUD"))
    hudStyleSelector.setOptionsList(Options.BuildHudStyleOptions())
    SettingsControls.RelabelToggles(windowStyleToggles, windowStyleSpecs, text)
    screenEdgeRows.setLanguage()
    rows.themeSelector.label:SetText(text("Theme Preset"))
    rows.themeSelector.setOptionsList(Options.BuildThemePresetOptions())
    rows.bubbleSelector.label:SetText(text("Bubble Colors"))
    rows.bubbleSelector.setOptionsList(Options.BuildBubbleColorOptions())
    rows.fontFamilySelector.label:SetText(text("Font Family"))
    rows.fontFamilySelector.setOptionsList(Options.BuildFontOptions())
    rows.fontSizeSlider.label:SetText(text("Font Size"))
    rows.fontOutlineSelector.label:SetText(text("Font Outline"))
    rows.fontOutlineSelector.setOptionsList(Options.BuildOutlineOptions())
    rows.fontColorSelector.label:SetText(text("Chat Font Color"))
    rows.fontColorSelector.setOptionsList(Options.BuildFontColorOptions())
    windowScaleRow.label:SetText(text("Window Scale"))
    opacityInactiveRow.label:SetText(text("Window Opacity (Inactive)"))
    opacityActiveRow.label:SetText(text("Window Opacity (Active)"))
    resetButton.label:SetText(text("Reset to Defaults"))
    preview.label:SetText(text("Preview"))
    preview.card.refresh()
  end

  local function refreshLayout(width)
    if type(width) ~= "number" or width <= 0 then
      return
    end
    local maxWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH
    local effective = math.min(maxWidth, math.max(160, math.floor(width)))
    header.refreshLayout(effective)
    panel:refreshLayout(effective)
  end

  return {
    frame = frame,
    refreshLayout = refreshLayout,
    refreshTheme = refreshTheme,
    setLanguage = setLanguage,
    -- Shows a style on the picker without saving it (a cancelled reload).
    setHudStyle = function(style)
      hudStyleSelector.setSelected(style or hudDefault)
    end,
    -- Same, for the window style's toggle.
    setCompactLayout = function(enabled)
      windowStyleToggles[1].setValue(enabled)
      screenEdgeRows.setCompact(enabled ~= false)
    end,
  }
end

ns.AppearanceSettings = AppearanceSettings
return AppearanceSettings
