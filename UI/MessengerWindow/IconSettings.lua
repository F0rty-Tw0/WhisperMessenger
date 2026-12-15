local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")
local PageFooter = ns.SettingsControlsPageFooter or require("WhisperMessenger.UI.Shared.SettingsControls.PageFooter")
local ButtonSelector = ns.MessengerWindowButtonSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Options = ns.IconSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local UnreadRows = ns.IconSettingsUnreadRows or require("WhisperMessenger.UI.MessengerWindow.IconSettings.UnreadRows")
local LookRows = ns.IconSettingsLookRows or require("WhisperMessenger.UI.MessengerWindow.IconSettings.LookRows")
local WidgetPreview = ns.IconSettingsWidgetPreview or require("WhisperMessenger.UI.MessengerWindow.IconSettings.WidgetPreview")

local IconSettings = {}

local DEFAULTS = Options.DEFAULTS

local function text(key)
  return Localization.Text(key)
end

-- The four Widget layer buttons; each explains the setting on hover.
local function strataOptions()
  local options = Options.BuildStrataOptions()
  for _, option in ipairs(options) do
    option.tooltip = text("Sets which game windows the widget sits above. Pick a lower layer to keep bags and other windows on top of it.")
  end
  return options
end

function IconSettings.Create(factory, parent, config, options)
  local onChange = options.onChange or function(...)
    local _ = ...
  end

  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetAllPoints(parent)

  local header = SettingsControls.CreateHeader(frame, {
    title = text("Widget"),
    hint = text("Configure icon and widget settings."),
  })
  local hint = header.hint

  local preview = WidgetPreview.Create(factory, frame, config)
  preview.row:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -24)

  -- Every save also redraws the sample widgets.
  local function changed(key, value)
    preview.onChange(key, value)
    onChange(key, value)
  end

  local toggleColors = SettingsControls.ToggleColors(Theme)
  local toggleLayout = { width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, height = 24 }
  local selectorColors = SettingsControls.SelectorColors(Theme)
  local rowSpacing = -Theme.LAYOUT.SETTINGS_TOGGLE_ROW_SPACING
  local panel = SettingsControls.NewPanelRegistry()

  local iconSizeRow = panel:bind(
    SettingsControls.CreateSliderRow(factory, frame, {
      label = text("Icon Size"),
      min = 24,
      max = Options.ICON_SIZE_MAX,
      step = 2,
      initial = config.iconSize or DEFAULTS.iconSize,
      formatFn = Options.PxFormat,
      onChange = function(value)
        changed("iconSize", value)
      end,
    }),
    { type = "slider", key = "iconSize", default = DEFAULTS.iconSize }
  )
  iconSizeRow.row:SetPoint("TOPLEFT", preview.row, "BOTTOMLEFT", 0, -24)

  local iconDesaturatedToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Desaturate icon when idle"),
      config.iconDesaturated ~= false,
      toggleColors,
      toggleLayout,
      function(value)
        changed("iconDesaturated", value)
      end,
      {
        text("Desaturate icon when idle"),
        text("Grays the back chat bubble when there are no unread messages."),
      }
    ),
    { type = "toggle", key = "iconDesaturated", default = DEFAULTS.iconDesaturated }
  )
  iconDesaturatedToggle.row:SetPoint("TOPLEFT", iconSizeRow.row, "BOTTOMLEFT", 0, rowSpacing)
  WidgetPreview.HoverToggle(iconDesaturatedToggle, "iconDesaturated", preview)

  local lookRows = LookRows.Create(factory, frame, panel, config, changed, {
    toggleColors = toggleColors,
    toggleLayout = toggleLayout,
    selectorColors = selectorColors,
    rowSpacing = rowSpacing,
    anchor = iconDesaturatedToggle.row,
    preview = preview,
  })

  local initialWidgetTransparency = tonumber(config.widgetTransparency)
  if initialWidgetTransparency == nil then
    initialWidgetTransparency = DEFAULTS.widgetTransparency
  end
  local widgetTransparencyRow = panel:bind(
    SettingsControls.CreateSliderRow(factory, frame, {
      label = text("Widget transparency"),
      tooltip = {
        text("Widget transparency"),
        text("Controls how transparent the widget is when not hovered."),
      },
      min = 0,
      max = 1,
      step = 0.05,
      initial = initialWidgetTransparency,
      formatFn = Options.PercentFormat,
      onChange = function(value)
        changed("widgetTransparency", value)
      end,
    }),
    { type = "slider", key = "widgetTransparency", default = DEFAULTS.widgetTransparency }
  )
  widgetTransparencyRow.row:SetPoint("TOPLEFT", lookRows.lastRow, "BOTTOMLEFT", 0, rowSpacing)

  local lockToggleIconToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text("Lock icon position"), config.lockToggleIcon == true, toggleColors, toggleLayout, function(value)
      changed("lockToggleIcon", value)
    end, {
      text("Lock icon position"),
      text("Prevents the chat icon from being dragged. A small padlock appears on the icon while locked."),
    }),
    { type = "toggle", key = "lockToggleIcon", default = DEFAULTS.lockToggleIcon }
  )
  lockToggleIconToggle.row:SetPoint("TOPLEFT", widgetTransparencyRow.row, "BOTTOMLEFT", 0, rowSpacing)

  local widgetStrataSelector = panel:bind(
    ButtonSelector.Create(factory, frame, {
      labelText = text("Widget layer"),
      optionsList = strataOptions(),
      fallbackKey = DEFAULTS.widgetStrata,
      initial = config.widgetStrata or DEFAULTS.widgetStrata,
      colors = selectorColors,
      onChange = function(value)
        changed("widgetStrata", value)
      end,
      rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
      labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
      buttonWidth = Options.SELECTOR_BUTTON_WIDTH,
      buttonHeight = Options.SELECTOR_BUTTON_HEIGHT,
      buttonSpacing = Options.SELECTOR_BUTTON_SPACING,
      maxPerRow = 4,
    }),
    { type = "selector", key = "widgetStrata", default = DEFAULTS.widgetStrata }
  )
  widgetStrataSelector.row:SetPoint("TOPLEFT", lockToggleIconToggle.row, "BOTTOMLEFT", 0, rowSpacing)

  local shareWidgetPositionToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Same position on every character"),
      config.shareWidgetPosition == true,
      toggleColors,
      toggleLayout,
      function(value)
        changed("shareWidgetPosition", value)
      end,
      {
        text("Same position on every character"),
        text("Keeps the widget, minimap button, message preview and window in the same place on all characters of this WoW account."),
      }
    ),
    { type = "toggle", key = "shareWidgetPosition", default = DEFAULTS.shareWidgetPosition }
  )
  shareWidgetPositionToggle.row:SetPoint("TOPLEFT", widgetStrataSelector.row, "BOTTOMLEFT", 0, rowSpacing)

  local iconModeSelector = panel:bind(
    ButtonSelector.Create(factory, frame, {
      labelText = text("Icon Mode"),
      optionsList = Options.BuildIconModeOptions(),
      fallbackKey = DEFAULTS.iconMode,
      initial = config.iconMode or DEFAULTS.iconMode,
      colors = selectorColors,
      onChange = function(value)
        changed("iconMode", value)
      end,
      rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
      labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
      buttonWidth = Options.SELECTOR_BUTTON_WIDTH,
      buttonHeight = Options.SELECTOR_BUTTON_HEIGHT,
      buttonSpacing = Options.SELECTOR_BUTTON_SPACING,
      maxPerRow = 4,
    }),
    { type = "selector", key = "iconMode", default = DEFAULTS.iconMode }
  )
  iconModeSelector.row:SetPoint("TOPLEFT", shareWidgetPositionToggle.row, "BOTTOMLEFT", 0, rowSpacing)

  local guildLabel = "Show separate guild widget"
  local guildToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text(guildLabel), config.showGuildWidget == true, toggleColors, toggleLayout, function(value)
      changed("showGuildWidget", value)
    end, {
      text(guildLabel),
      text("Shows unread guild messages on a movable button. Click it to open guild chat. Requires group chats and a visible widget."),
    }),
    { type = "toggle", key = "showGuildWidget", default = DEFAULTS.showGuildWidget }
  )
  guildToggle.row:SetPoint("TOPLEFT", iconModeSelector.row, "BOTTOMLEFT", 0, rowSpacing)

  local previewLabel = "Show guild message preview"
  local guildPreview = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text(previewLabel), config.showGuildPreview ~= false, toggleColors, toggleLayout, function(value)
      changed("showGuildPreview", value)
    end, {
      text(previewLabel),
      text("Show the sender and latest incoming message beside the guild widget. Dismissing the preview leaves the message unread."),
    }),
    { type = "toggle", key = "showGuildPreview", default = DEFAULTS.showGuildPreview }
  )
  guildPreview.row:SetPoint("TOPLEFT", guildToggle.row, "BOTTOMLEFT", 0, rowSpacing)

  local unreadRows = UnreadRows.Create(factory, frame, panel, config, changed, {
    toggleColors = toggleColors,
    toggleLayout = toggleLayout,
    selectorColors = selectorColors,
    rowSpacing = rowSpacing,
    anchor = guildPreview.row,
    preview = preview,
  })

  local resetButton = PageFooter.CreateResetButton(factory, frame, panel, text("Reset to Defaults"), function()
    panel:reset(lookRows.changed)
  end)
  resetButton:SetPoint("TOPLEFT", unreadRows.positionSelector.row, "BOTTOMLEFT", 0, -24)
  PageFooter.AddBottomMarker(factory, frame, resetButton)

  local function refreshTheme(activeTheme)
    activeTheme = activeTheme or Theme
    header.refreshTheme(activeTheme)
    panel:refreshTheme(activeTheme)
    lookRows.refreshAvailability()
    preview.refreshTheme()
  end

  refreshTheme(Theme)

  local function setLanguage()
    header.title:SetText(text("Widget"))
    header.hint:SetText(text("Configure icon and widget settings."))
    preview.setLanguage()
    iconSizeRow.label:SetText(text("Icon Size"))
    iconDesaturatedToggle.label:SetText(text("Desaturate icon when idle"))
    lookRows.setLanguage()
    widgetTransparencyRow.label:SetText(text("Widget transparency"))
    lockToggleIconToggle.label:SetText(text("Lock icon position"))
    widgetStrataSelector.label:SetText(text("Widget layer"))
    widgetStrataSelector.setOptionsList(strataOptions())
    shareWidgetPositionToggle.label:SetText(text("Same position on every character"))
    iconModeSelector.label:SetText(text("Icon Mode"))
    iconModeSelector.setOptionsList(Options.BuildIconModeOptions())
    guildToggle.label:SetText(text(guildLabel))
    guildPreview.label:SetText(text(previewLabel))
    unreadRows.setLanguage()
    resetButton.label:SetText(text("Reset to Defaults"))
  end

  local function refreshLayout(width)
    local effective = PageFooter.ClampPanelWidth(width)
    if not effective then
      return
    end
    header.refreshLayout(effective)
    panel:refreshLayout(effective)
  end

  return {
    frame = frame,
    refreshTheme = refreshTheme,
    refreshLayout = refreshLayout,
    setLanguage = setLanguage,
    preview = preview,
  }
end

ns.IconSettings = IconSettings
return IconSettings
