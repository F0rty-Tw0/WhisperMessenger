local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local DropdownSelector = ns.MessengerWindowDropdownSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")
local BadgeColorRow = ns.AppearanceSettingsBadgeColorRow or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.BadgeColorRow")
local Options = ns.AppearanceSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")

-- The rows that set the chat's look: Theme Preset, Bubble Colors, Font Family,
-- Font Size, Font Outline, Chat Font Color, Unread Badge Colors, top to bottom
-- under `anchor`.
local LookRows = {}

local function bindSelector(ctx, label, opts, key, default, extra)
  local config = ctx.config
  return ctx.panel:bind(
    ctx.sel(ctx.text(label), opts, default, config[key] or default, function(v)
      ctx.onChange(key, v)
    end, extra),
    { type = "selector", key = key, default = default }
  )
end

local function buildFontFamily(parent, ctx)
  local default = ctx.defaults.fontFamily
  return ctx.panel:bind(
    DropdownSelector.Create(ctx.factory, parent, {
      labelText = ctx.text("Font Family"),
      optionsList = Options.BuildFontOptions(),
      getOptions = Options.BuildFontOptions,
      fallbackKey = default,
      initial = ctx.config.fontFamily or default,
      colors = ctx.colors,
      onChange = function(v)
        ctx.onChange("fontFamily", v)
      end,
      onHover = ctx.previewHover("fontFamily"),
      rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
      labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
      buttonHeight = 26,
      menuHeight = 156,
    }),
    { type = "selector", key = "fontFamily", default = default }
  )
end

local function buildFontSize(ctx)
  local default = ctx.defaults.fontSize
  return ctx.panel:bind(
    ctx.slider(ctx.text("Font Size"), 9, 17, 1, ctx.config.fontSize or default, Options.PixelLabel, function(v)
      ctx.onChange("fontSize", v)
    end),
    { type = "slider", key = "fontSize", default = default }
  )
end

function LookRows.Build(parent, anchor, ctx)
  local defaults = ctx.defaults
  local rows = {}
  local hover = ctx.previewHover
  rows.themeSelector =
    bindSelector(ctx, "Theme Preset", Options.BuildThemePresetOptions(), "themePreset", ctx.presetDefault, { onHover = hover("themePreset") })
  rows.bubbleSelector = bindSelector(
    ctx,
    "Bubble Colors",
    Options.BuildBubbleColorOptions(),
    "bubbleColorPreset",
    defaults.bubbleColorPreset,
    { maxPerRow = 3, onHover = hover("bubbleColorPreset") }
  )
  rows.fontFamilySelector = buildFontFamily(parent, ctx)
  rows.fontSizeSlider = buildFontSize(ctx)
  rows.fontOutlineSelector =
    bindSelector(ctx, "Font Outline", Options.BuildOutlineOptions(), "fontOutline", defaults.fontOutline, { onHover = hover("fontOutline") })
  rows.fontColorSelector = bindSelector(
    ctx,
    "Chat Font Color",
    Options.BuildFontColorOptions(),
    "fontColor",
    defaults.fontColor,
    { maxPerRow = 3, onHover = hover("fontColor") }
  )
  rows.badgeColorRow = BadgeColorRow.Build(ctx)

  -- Swatches and outline faces depend on the active theme and font: rebuild them after a change.
  function rows.refreshOptionVisuals()
    rows.themeSelector.setOptionsList(Options.BuildThemePresetOptions())
    rows.bubbleSelector.setOptionsList(Options.BuildBubbleColorOptions())
    rows.fontColorSelector.setOptionsList(Options.BuildFontColorOptions())
    rows.fontOutlineSelector.setOptionsList(Options.BuildOutlineOptions())
    rows.badgeColorRow.refresh()
  end

  local order = {
    rows.themeSelector,
    rows.bubbleSelector,
    rows.fontFamilySelector,
    rows.fontSizeSlider,
    rows.fontOutlineSelector,
    rows.fontColorSelector,
    rows.badgeColorRow,
  }
  local previous = anchor
  for _, control in ipairs(order) do
    control.row:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, ctx.gap)
    previous = control.row
  end
  rows.lastRow = previous
  return rows
end

ns.AppearanceSettingsLookRows = LookRows
return LookRows
