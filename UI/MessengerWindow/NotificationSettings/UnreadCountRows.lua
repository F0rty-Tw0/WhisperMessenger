local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local UnreadCountTable = ns.NotificationSettingsUnreadCountTable
  or require("WhisperMessenger.UI.MessengerWindow.NotificationSettings.UnreadCountTable")
local UnreadVisibility = ns.UnreadVisibility or require("WhisperMessenger.Model.UnreadVisibility")

-- The Notifications page table that chooses where unread counts show per chat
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
  { key = "unreadCountWhispers", label = "Whispers", tooltips = WHISPER_TOOLTIPS },
  { key = "unreadCountGuild", label = "Guild", tooltips = GROUP_TOOLTIPS },
  { key = "unreadCountGroups", label = "Party, raid, instance", tooltips = GROUP_TOOLTIPS },
  { key = "unreadCountCommunities", label = "Communities", tooltips = GROUP_TOOLTIPS },
}

local CHOICES = {
  { key = "hidden", label = "Hidden" },
  { key = "list", label = "Chat list" },
  { key = "widget", label = "Everywhere" },
}

local function text(key)
  return Localization.Text(key)
end

local function keysOf(list)
  local keys = {}
  for index, entry in ipairs(list) do
    keys[index] = entry.key
  end

  return keys
end

local function tableTexts()
  local texts = { title = text("Unread counts"), columns = {}, rows = {} }
  for index, choice in ipairs(CHOICES) do
    texts.columns[index] = text(choice.label)
  end
  for index, row in ipairs(ROWS) do
    local tooltips = {}
    for choiceIndex, choice in ipairs(CHOICES) do
      tooltips[choiceIndex] = text(row.tooltips[choice.key])
    end
    texts.rows[index] = { label = text(row.label), tooltips = tooltips }
  end

  return texts
end

-- The saved choice of each row, its default when unset or broken.
local function savedChoices(config)
  local selected = {}
  for _, row in ipairs(ROWS) do
    selected[row.key] = UnreadVisibility.DEFAULTS[row.key]
    for _, choice in ipairs(CHOICES) do
      if config[row.key] == choice.key then
        selected[row.key] = choice.key
      end
    end
  end

  return selected
end

-- controls: rowSpacing and anchor (the row the table hangs below).
function UnreadCountRows.Create(factory, frame, panel, config, onChange, controls)
  local unreadTable = UnreadCountTable.Create(factory, frame, {
    rowKeys = keysOf(ROWS),
    choiceKeys = keysOf(CHOICES),
    texts = tableTexts(),
    selected = savedChoices(config),
    width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
    onChange = onChange,
  })
  unreadTable.row:SetPoint("TOPLEFT", controls.anchor, "BOTTOMLEFT", 0, controls.rowSpacing)

  -- One control for four settings. As a "selector" the registry sends it theme changes.
  panel:bind(unreadTable, {
    type = "selector",
    newFeature = "unreadCounts",
    reset = function(_control, save)
      for _, row in ipairs(ROWS) do
        local default = UnreadVisibility.DEFAULTS[row.key]
        unreadTable.setSelected(row.key, default)
        save(row.key, default)
      end
    end,
  })

  return {
    lastRow = unreadTable.row,
    setLanguage = function()
      unreadTable.setTexts(tableTexts())
    end,
  }
end

ns.NotificationSettingsUnreadCountRows = UnreadCountRows
return UnreadCountRows
