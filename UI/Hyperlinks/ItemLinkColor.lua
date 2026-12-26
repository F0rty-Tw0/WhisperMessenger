local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local find, sub, concat = string.find, string.sub, table.concat

-- Battle.net whispers strip the quality colour from item links: they arrive
-- as "|Hitem:...|h[Name]|h" with no "|c...|r" around them. Apply puts the
-- colour back from the item's quality. A link that already has a colour is
-- left as it is. One whose item the game has not loaded yet (right after a
-- /reload) stays white: Apply asks the game to load it, and once it arrives
-- the watchers (conversation panes, the chat list, the preview cards) redraw.
local ItemLinkColor = {}

-- itemID -> true while a drawn link waits for that item's data.
local pendingItems = {}
-- owner -> callback; weak keys so a released owner drops out on its own.
local watchers = setmetatable({}, { __mode = "k" })
local notifyQueued = false
local eventFrame

local ITEM_LINK_PATTERN = "|Hitem:(%d+).-|h.-|h"
-- How far back to look for a colour code that opens right before a link;
-- named colours ("|cnGREEN_FONT_COLOR:") run longer than hex ones.
local COLOUR_LOOKBEHIND = 32

local function hasColourBefore(text, linkStart)
  local before = sub(text, math.max(1, linkStart - COLOUR_LOOKBEHIND), linkStart - 1)
  return find(before, "|c%x%x%x%x%x%x%x%x$") ~= nil or find(before, "|cn[^:|]*:$") ~= nil
end

local function itemQuality(itemID)
  local itemApi = _G.C_Item
  if type(itemApi) == "table" and type(itemApi.GetItemQualityByID) == "function" then
    return itemApi.GetItemQualityByID(itemID)
  end
  if type(_G.GetItemInfo) == "function" then
    local _, _, quality = _G.GetItemInfo(itemID)
    return quality
  end
  return nil
end

local function listenForItemData()
  if eventFrame ~= nil or type(_G.CreateFrame) ~= "function" then
    return
  end
  eventFrame = _G.CreateFrame("Frame")
  eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  eventFrame:SetScript("OnEvent", function(_frame, _event, itemID, success)
    ItemLinkColor.HandleItemInfo(itemID, success)
  end)
end

local function waitForItem(itemID)
  pendingItems[itemID] = true
  listenForItemData()
  local itemApi = _G.C_Item
  if type(itemApi) == "table" and type(itemApi.RequestLoadItemDataByID) == "function" then
    itemApi.RequestLoadItemDataByID(itemID)
  end
end

local function notifyWatchers()
  notifyQueued = false
  for owner, callback in pairs(watchers) do
    callback(owner)
  end
end

local function qualityColour(itemID)
  local quality = itemQuality(itemID)
  if quality == nil then
    waitForItem(itemID)
    return nil
  end
  local colours = _G.ITEM_QUALITY_COLORS
  local entry = quality ~= nil and type(colours) == "table" and colours[quality] or nil
  return type(entry) == "table" and entry.hex or nil
end

function ItemLinkColor.Apply(text)
  if type(text) ~= "string" or find(text, "|Hitem:", 1, true) == nil then
    return text
  end
  local output = {}
  local cursor = 1
  while true do
    local linkStart, linkEnd, itemID = find(text, ITEM_LINK_PATTERN, cursor)
    if linkStart == nil then
      break
    end
    output[#output + 1] = sub(text, cursor, linkStart - 1)
    local link = sub(text, linkStart, linkEnd)
    local colour = not hasColourBefore(text, linkStart) and qualityColour(tonumber(itemID)) or nil
    output[#output + 1] = colour and (colour .. link .. "|r") or link
    cursor = linkEnd + 1
  end
  output[#output + 1] = sub(text, cursor)
  return concat(output)
end

-- Colours the links a label already shows, once their items are loaded. Only
-- the colour codes are new, so nothing around the label has to be redrawn.
function ItemLinkColor.Refresh(label)
  local shown = label:GetText()
  local coloured = ItemLinkColor.Apply(shown)
  if coloured ~= shown then
    label:SetText(coloured)
  end
end

-- callback(owner) runs after item data a drawn link waited for arrives; nil
-- stops watching. Several items arriving in one frame call it once.
function ItemLinkColor.Watch(owner, callback)
  watchers[owner] = callback
end

-- GET_ITEM_INFO_RECEIVED fires for every item any addon or tooltip asks
-- about; only items a drawn link waits for go further.
function ItemLinkColor.HandleItemInfo(itemID, success)
  if itemID == nil or not pendingItems[itemID] then
    return
  end
  pendingItems[itemID] = nil
  if success == false or notifyQueued then
    return
  end
  notifyQueued = true
  local timer = _G.C_Timer
  if type(timer) == "table" and type(timer.After) == "function" then
    timer.After(0, notifyWatchers)
  else
    notifyWatchers()
  end
end

ns.UIHyperlinksItemLinkColor = ItemLinkColor
return ItemLinkColor
