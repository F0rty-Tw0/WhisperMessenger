local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The Notifications page switches that hide unread counts per chat type.
-- Model/UnreadVisibility.lua decides which chats each key covers.
local UnreadToggles = {}

-- Whispers have no mention detection, so their tooltip promises none.
local WHISPERS_TOOLTIP = "Hides the unread number on whispers. They still keep their unread messages."
local GROUPS_TOOLTIP = "Hides the unread number on these chats. They still keep their unread messages, and a mention of your name still shows."

local SWITCHES = {
  { key = "showUnreadWhispers", label = "Show unread counts for whispers", tooltip = WHISPERS_TOOLTIP },
  { key = "showUnreadGuild", label = "Show unread counts for guild", tooltip = GROUPS_TOOLTIP },
  { key = "showUnreadGroups", label = "Show unread counts for party, raid and instance", tooltip = GROUPS_TOOLTIP },
  { key = "showUnreadCommunities", label = "Show unread counts for communities", tooltip = GROUPS_TOOLTIP },
}

local function text(key)
  return Localization.Text(key)
end

-- controls: toggleColors, toggleLayout, rowSpacing and anchor (the row the
-- first switch hangs below).
function UnreadToggles.Create(factory, frame, panel, config, onChange, controls)
  local toggles = {}
  local lastRow = controls.anchor

  for index, switch in ipairs(SWITCHES) do
    local toggle = panel:bind(
      UIHelpers.createToggleRow(
        factory,
        frame,
        text(switch.label),
        config[switch.key] ~= false,
        controls.toggleColors,
        controls.toggleLayout,
        function(value)
          onChange(switch.key, value)
        end,
        { text(switch.label), text(switch.tooltip) }
      ),
      { type = "toggle", key = switch.key, default = true }
    )
    toggle.row:SetPoint("TOPLEFT", lastRow, "BOTTOMLEFT", 0, controls.rowSpacing)
    toggles[index] = toggle
    lastRow = toggle.row
  end

  local function setLanguage()
    for index, switch in ipairs(SWITCHES) do
      toggles[index].label:SetText(text(switch.label))
    end
  end

  return {
    lastRow = lastRow,
    setLanguage = setLanguage,
  }
end

ns.NotificationSettingsUnreadToggles = UnreadToggles
return UnreadToggles
