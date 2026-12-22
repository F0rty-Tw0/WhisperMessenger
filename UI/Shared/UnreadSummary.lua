local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The one place that words the icon number: whispers, and the group chats and
-- panel items (addon pages) that the number also counts. Widget tooltip,
-- minimap tooltip, compartment tooltip, LDB text and LDB tooltip all call Format.
local UnreadSummary = {}

local GROUPS_KEY = "%d in group chats"
local PANEL_KEY = "%d in addon pages"

local function positive(value)
  local number = tonumber(value) or 0

  return number > 0 and number or 0
end

--- Splits the shown total into whispers, group chats and panel items.
-- @param total number|nil — the number on the icon
-- @param whispers number|nil — whispers inside it; nil means all of it
-- @param groups number|nil — group chat lines inside it; nil means none
-- @return number whispers, number groups, number panelItems
function UnreadSummary.Split(total, whispers, groups)
  local shown = positive(total)
  local whisperCount = whispers == nil and shown or positive(whispers)
  local groupCount = positive(groups)

  return whisperCount, groupCount, math.max(0, shown - whisperCount - groupCount)
end

--- "2 unread, 3 in group chats, 1 in addon pages"; zero parts are left out,
-- so nothing waiting is "".
function UnreadSummary.Format(whispers, groups, panelItems)
  local whisperCount = positive(whispers)
  local groupCount = positive(groups)
  local panelCount = positive(panelItems)
  local parts = {}
  if whisperCount > 0 then
    parts[#parts + 1] = whisperCount .. " " .. Localization.Text("unread")
  end
  if groupCount > 0 then
    parts[#parts + 1] = string.format(Localization.Text(GROUPS_KEY), groupCount)
  end
  if panelCount > 0 then
    parts[#parts + 1] = string.format(Localization.Text(PANEL_KEY), panelCount)
  end

  return table.concat(parts, ", ")
end

ns.UnreadSummary = UnreadSummary
return UnreadSummary
