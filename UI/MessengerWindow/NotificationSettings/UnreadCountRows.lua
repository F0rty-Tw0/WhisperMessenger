local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local ButtonSelector = ns.MessengerWindowButtonSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")

-- The Notifications page rows that choose where unread counts show per chat
-- type. Model/UnreadVisibility.lua decides which chats each key covers.
local UnreadCountRows = {}

local LIST_TOOLTIP = "Unread numbers show in the chat list only."

-- Whispers have no mention detection, so their tooltip promises none.
local WHISPER_TOOLTIPS = {
  hidden = "No unread numbers for these chats. Unread messages are still kept.",
  list = LIST_TOOLTIP,
  widget = "Unread numbers also count on the widget and the minimap button.",
}
local GROUP_TOOLTIPS = {
  hidden = "No unread numbers for these chats. Unread messages are still kept, and a mention of your name still shows.",
  list = LIST_TOOLTIP,
  widget = "Unread numbers also count on the widget and the minimap button. They go down when you read the chat here, not in the game's own chat.",
}

local ROWS = {
  { key = "unreadCountWhispers", label = "Unread counts: whispers", tooltips = WHISPER_TOOLTIPS },
  { key = "unreadCountGuild", label = "Unread counts: guild", tooltips = GROUP_TOOLTIPS },
  { key = "unreadCountGroups", label = "Unread counts: party, raid and instance", tooltips = GROUP_TOOLTIPS },
  { key = "unreadCountCommunities", label = "Unread counts: communities", tooltips = GROUP_TOOLTIPS },
}

local CHOICES = {
  { key = "hidden", label = "Hidden" },
  { key = "list", label = "Chat list" },
  { key = "widget", label = "Chat list and widget" },
}

local function text(key)
  return Localization.Text(key)
end

local function choiceOptions(tooltips)
  local options = {}
  for index, choice in ipairs(CHOICES) do
    options[index] = { key = choice.key, label = text(choice.label), tooltip = text(tooltips[choice.key]) }
  end

  return options
end

-- controls: selectorColors, rowSpacing and anchor (the row the first selector
-- hangs below).
function UnreadCountRows.Create(factory, frame, panel, config, onChange, controls)
  local selectors = {}
  local lastRow = controls.anchor

  for index, row in ipairs(ROWS) do
    local default = UnreadVisibility.DEFAULTS[row.key]
    local selector = panel:bind(
      ButtonSelector.Create(factory, frame, {
        labelText = text(row.label),
        optionsList = choiceOptions(row.tooltips),
        fallbackKey = default,
        initial = config[row.key],
        colors = controls.selectorColors,
        onChange = function(value)
          onChange(row.key, value)
        end,
        rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
        labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
      }),
      { type = "selector", key = row.key, default = default }
    )
    selector.row:SetPoint("TOPLEFT", lastRow, "BOTTOMLEFT", 0, controls.rowSpacing)
    selectors[index] = selector
    lastRow = selector.row
  end

  local function setLanguage()
    for index, row in ipairs(ROWS) do
      selectors[index].label:SetText(text(row.label))
      selectors[index].setOptionsList(choiceOptions(row.tooltips))
    end
  end

  return {
    lastRow = lastRow,
    setLanguage = setLanguage,
  }
end

ns.NotificationSettingsUnreadCountRows = UnreadCountRows
return UnreadCountRows
