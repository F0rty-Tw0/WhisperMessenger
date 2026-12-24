local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")
local ButtonSelector = ns.MessengerWindowButtonSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Options = ns.IconSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local WidgetPreview = ns.IconSettingsWidgetPreview or require("WhisperMessenger.UI.MessengerWindow.IconSettings.WidgetPreview")

-- The main and Guild previews have independent timers and positions.
local UnreadRows = {}

local DEFAULTS = Options.DEFAULTS

local function text(key)
  return Localization.Text(key)
end

-- controls: toggleColors, toggleLayout, selectorColors, rowSpacing, anchor
-- (the row the first unread row hangs below), and optional preview (the
-- sample widgets that hovering the badge toggles previews).
function UnreadRows.Create(factory, frame, panel, config, onChange, controls)
  local toggleColors = controls.toggleColors
  local toggleLayout = controls.toggleLayout
  local selectorColors = controls.selectorColors
  local rowSpacing = controls.rowSpacing

  local showBadgeToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text("Show unread badge"), config.showUnreadBadge ~= false, toggleColors, toggleLayout, function(value)
      onChange("showUnreadBadge", value)
    end, {
      text("Show unread badge"),
      text("Displays an unread message count on the toggle icon."),
    }),
    { type = "toggle", key = "showUnreadBadge", default = DEFAULTS.showUnreadBadge }
  )
  showBadgeToggle.row:SetPoint("TOPLEFT", controls.anchor, "BOTTOMLEFT", 0, rowSpacing)

  local badgePulseToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text("Badge pulse animation"), config.badgePulse ~= false, toggleColors, toggleLayout, function(value)
      onChange("badgePulse", value)
    end, {
      text("Badge pulse animation"),
      text("Plays a pulsing glow on the unread badge when new whispers arrive."),
    }),
    { type = "toggle", key = "badgePulse", default = DEFAULTS.badgePulse }
  )
  badgePulseToggle.row:SetPoint("TOPLEFT", showBadgeToggle.row, "BOTTOMLEFT", 0, rowSpacing)
  if controls.preview then
    WidgetPreview.HoverToggle(showBadgeToggle, "showUnreadBadge", controls.preview)
    WidgetPreview.HoverToggle(badgePulseToggle, "badgePulse", controls.preview)
  end

  local function durationRow(key, label, anchor)
    local saved = tonumber(config[key]) or DEFAULTS[key]
    local restoring = false
    local control
    control = panel:bind(
      SettingsControls.CreateSliderRow(factory, frame, {
        label = text(label),
        min = 0,
        max = 120,
        step = 5,
        initial = saved,
        formatFn = Options.SecondsFormat,
        onChange = function(value)
          -- Controller steps can reach a slider through its disabled cover.
          if control.row._wmDisabled then
            if not restoring and value ~= saved then
              restoring = true
              control.slider:SetValue(saved)
              restoring = false
            end
            return
          end
          saved = value
          onChange(key, value)
        end,
      }),
      { type = "slider", key = key, default = DEFAULTS[key] }
    )
    control.row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, rowSpacing)
    return control
  end

  local mainTimerLabel = "Auto-dismiss main preview"
  local autoDismissRow = durationRow("widgetPreviewAutoDismissSeconds", mainTimerLabel, badgePulseToggle.row)

  local function positionRow(key, label, optionsList, anchor)
    local selector = panel:bind(
      ButtonSelector.Create(factory, frame, {
        labelText = text(label),
        optionsList = optionsList,
        fallbackKey = DEFAULTS[key],
        initial = config[key] or DEFAULTS[key],
        colors = selectorColors,
        onChange = function(value)
          onChange(key, value)
        end,
        rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
        labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
        buttonWidth = Options.SELECTOR_BUTTON_WIDTH,
        buttonHeight = Options.SELECTOR_BUTTON_HEIGHT,
        buttonSpacing = Options.SELECTOR_BUTTON_SPACING,
        maxPerRow = 4,
      }),
      { type = "selector", key = key, default = DEFAULTS[key] }
    )
    selector.row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, rowSpacing)
    return selector
  end

  local mainLabel = "Main widget preview position"
  local positionSelector = positionRow("widgetPreviewPosition", mainLabel, Options.BuildPositionOptions(), autoDismissRow.row)
  local guildSection = SettingsControls.CreateSectionLabel(frame, text("Guild widget"))
  guildSection.region:SetPoint("TOPLEFT", positionSelector.row, "BOTTOMLEFT", 0, -Theme.LAYOUT.SETTINGS_SLIDER_ROW_SPACING)

  local guildLabel = "Show separate guild widget"
  local guildToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text(guildLabel), config.showGuildWidget == true, toggleColors, toggleLayout, function(value)
      onChange("showGuildWidget", value)
    end, {
      text(guildLabel),
      text("Shows unread guild messages on a movable button. Click it to open guild chat. Requires group chats and a visible widget."),
    }),
    { type = "toggle", key = "showGuildWidget", default = DEFAULTS.showGuildWidget }
  )
  guildToggle.row:SetPoint("TOPLEFT", guildSection.region, "BOTTOMLEFT", 0, rowSpacing)

  local enabled = config.showGuildPreview ~= false
  local guildPosition, timerAvailability
  local function refreshGuildControls()
    timerAvailability.set(enabled, not enabled and Options.GuildPreviewDisabledReason() or nil)
    if guildPosition then
      guildPosition.setOptionsList(Options.BuildGuildPositionOptions(enabled))
    end
  end

  -- Both toggle clicks and Reset to Defaults go through this callback.
  local function changed(key, value)
    if key == "showGuildPreview" then
      enabled = value
      refreshGuildControls()
    end
    onChange(key, value)
  end

  local previewLabel = "Show guild message preview"
  local guildPreview = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text(previewLabel), enabled, toggleColors, toggleLayout, function(value)
      changed("showGuildPreview", value)
    end, {
      text(previewLabel),
      text("Show the sender and latest incoming message beside the guild widget. Dismissing the preview leaves the message unread."),
    }),
    { type = "toggle", key = "showGuildPreview", default = DEFAULTS.showGuildPreview }
  )
  guildPreview.row:SetPoint("TOPLEFT", guildToggle.row, "BOTTOMLEFT", 0, rowSpacing)

  local guildTimerLabel = "Auto-dismiss guild preview"
  local guildTimer = durationRow("guildPreviewAutoDismissSeconds", guildTimerLabel, guildPreview.row)
  timerAvailability = UIHelpers.attachDisabledState(factory, guildTimer.row)
  refreshGuildControls()
  local guildPositionLabel = "Guild widget preview position"
  guildPosition = positionRow("guildPreviewPosition", guildPositionLabel, Options.BuildGuildPositionOptions(enabled), guildTimer.row)

  local function setLanguage()
    showBadgeToggle.label:SetText(text("Show unread badge"))
    badgePulseToggle.label:SetText(text("Badge pulse animation"))
    autoDismissRow.label:SetText(text(mainTimerLabel))
    guildTimer.label:SetText(text(guildTimerLabel))
    positionSelector.label:SetText(text(mainLabel))
    positionSelector.setOptionsList(Options.BuildPositionOptions())
    guildSection.label:SetText(text("Guild widget"))
    guildToggle.label:SetText(text(guildLabel))
    guildPreview.label:SetText(text(previewLabel))
    guildPosition.label:SetText(text(guildPositionLabel))
    refreshGuildControls()
  end

  return {
    showBadgeToggle = showBadgeToggle,
    badgePulseToggle = badgePulseToggle,
    autoDismissRow = autoDismissRow,
    positionSelector = positionSelector,
    guildSection = guildSection,
    guildPosition = guildPosition,
    changed = changed,
    setLanguage = setLanguage,
  }
end

ns.IconSettingsUnreadRows = UnreadRows
return UnreadRows
