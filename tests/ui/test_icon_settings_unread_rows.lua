local FakeUI = require("tests.helpers.fake_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local Localization = require("WhisperMessenger.Locale.Localization")
local SettingsControls = require("WhisperMessenger.UI.Shared.SettingsControls")
local FindUI = require("tests.helpers.find_ui")
local UnreadRows = require("WhisperMessenger.UI.MessengerWindow.IconSettings.UnreadRows")

return function()
  Localization.Configure({ language = "enUS" })
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)

  local function build(config, onChange)
    local frame = factory.CreateFrame("Frame", nil, parent)
    local anchor = factory.CreateFrame("Frame", nil, frame)
    local panel = SettingsControls.NewPanelRegistry()
    local rows = UnreadRows.Create(factory, frame, panel, config, onChange or function() end, {
      toggleColors = SettingsControls.ToggleColors(Theme),
      toggleLayout = { width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, height = 24 },
      selectorColors = SettingsControls.SelectorColors(Theme),
      rowSpacing = -8,
      anchor = anchor,
    })
    return frame, rows, anchor, panel
  end

  -- test_first_row_hangs_below_anchor

  do
    local _, rows, anchor = build({})
    local point = rows.showBadgeToggle.row.points[1]
    assert(point[2] == anchor, "test_first_row_hangs_below_anchor: badge row should anchor to the given row")
    assert(point[5] == -8, "test_first_row_hangs_below_anchor: badge row should use the row spacing, got " .. tostring(point[5]))
  end

  -- test_toggle_reports_its_setting_key

  do
    local changedKey, changedValue
    local frame = build({}, function(key, value)
      changedKey, changedValue = key, value
    end)
    FindUI.click(FindUI.toggle(frame, "Show unread badge"))
    assert(changedKey == "showUnreadBadge", "test_toggle_reports_its_setting_key: got " .. tostring(changedKey))
    assert(changedValue == false, "test_toggle_reports_its_setting_key: badge starts on, so a click turns it off")
  end

  -- test_position_selector_offers_five_choices

  do
    local frame = build({ widgetPreviewPosition = "left" })
    local buttons = FindUI.selectorButtons(frame, "Main widget preview position")
    assert(#buttons == 5, "test_position_selector_offers_five_choices: got " .. tostring(#buttons))
  end

  -- test_position_selector_offers_detached_last

  do
    local frame = build({ widgetPreviewPosition = "left" })
    local buttons = FindUI.selectorButtons(frame, "Main widget preview position")
    local last = buttons[#buttons]
    assert(FindUI.text(last, "Detached") ~= nil, "test_position_selector_offers_detached_last: last button reads Detached")
  end

  -- test_guild_position_is_disabled_until_previews_are_enabled_and_keeps_its_selection
  do
    local changes = {}
    local frame, rows, _, panel = build({ showGuildPreview = false, guildPreviewPosition = "left" }, function(key, value)
      changes[key] = value
    end)
    local buttons = FindUI.selectorButtons(frame, "Guild widget preview position")
    local toggle = FindUI.toggle(frame, "Show guild message preview")
    assert(buttons[2]._selected, "keep the saved position visible")
    for _, button in ipairs(buttons) do
      assert(FindUI.disabledCover(button), "dim unavailable directions")
      FindUI.click(button)
    end
    assert(not changes.guildPreviewPosition, "a disabled selector must not write a setting")
    FindUI.click(toggle)
    FindUI.click(buttons[3])
    assert(changes.guildPreviewPosition == "top", "turning previews on enables the selector")
    FindUI.click(toggle)
    rows.setLanguage()
    assert(FindUI.disabledCover(buttons[3]) and buttons[3]._selected, "disabling keeps the last selection")
    panel:reset(rows.changed)
    assert(not FindUI.disabledCover(buttons[1]) and buttons[1]._selected, "reset restores enabled previews on the right")
  end

  -- test_auto_dismiss_row_sits_under_badge_pulse

  do
    local _, rows = build({})
    local point = rows.autoDismissRow.row.points[1]
    assert(point[2] == rows.badgePulseToggle.row, "test_auto_dismiss_row_sits_under_badge_pulse")
  end

  -- test_preview_rows_left_icons

  do
    local frame = build({})
    assert(FindUI.text(frame, "Show widget message preview") == nil, "test_preview_rows_left_icons: preview toggle moved to Whispers")
    assert(FindUI.text(frame, "Reply from widget preview") == nil, "test_preview_rows_left_icons: reply toggle moved to Whispers")
  end
end
