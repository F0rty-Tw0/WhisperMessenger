local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local NewFeatureTracker = ns.NewFeatureTracker or require("WhisperMessenger.Model.NewFeatureTracker")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local NavItem = ns.UIHelpersNavItem or require("WhisperMessenger.UI.Helpers.NavItem")

-- Blizzard's glowing "New" label on the settings rows, the page tabs and the
-- messenger's gear button that lead to a feature this account has not seen. A
-- tab's label goes away when its page opens, a row's when that page closes, the
-- gear's when the last page with one opens. NewFeatureTracker knows what was seen.
local NewFeatureLabels = {}

local TEMPLATE = "NewFeatureLabelTemplate"
-- As Blizzard draws it in its own settings.
local SCALE = 0.8
-- Space between the name and the label's text: after the name, or before it.
local GAP_AFTER_NAME = 6
local GAP_BEFORE_NAME = 4
local TAB_RIGHT_INSET = 4
local CORNER_DROP = 2

-- Label entries: { frame, control } by feature id, { frame, tab } by page.
local rowLabels = {}
local tabLabels = {}
-- { frame, button, isSideTaken }
local gearLabel = nil
local openPage = nil
local openIds = {}
-- The page report still waiting for its frame to end, as a unique token.
local waiting = nil

local function createLabel(factory, parent)
  local label = UIHelpers.createTemplatedFrame(factory or _G, "Frame", nil, parent, TEMPLATE)
  if label then
    label:SetScale(SCALE)
  end
  return label
end

-- Width of the label's text in its parent's units. The frame itself is wider
-- and resizes when first shown.
local function labelWidth(label)
  return label:GetTextWidth() * SCALE
end

local function nameWidth(name)
  local measure = name.GetUnboundedStringWidth or name.GetStringWidth
  return measure(name)
end

-- The text sits in the frame's center, so anchoring that keeps it in place when
-- the frame resizes. x and y are in the parent's units.
local function placeCenter(label, relativeTo, relativePoint, x, y)
  label:ClearAllPoints()
  label:SetPoint("CENTER", relativeTo, relativePoint, x / SCALE, y / SCALE)
end

local function placeRowLabel(entry)
  local label, control = entry.frame, entry.control
  local width = labelWidth(label)
  local room = control.labelRoom and control.labelRoom() or control.row:GetWidth()
  local start = nameWidth(control.label) + GAP_AFTER_NAME
  if start + width <= room then
    placeCenter(label, control.label, "LEFT", start + width / 2, 0)
  else
    placeCenter(label, control.label, "LEFT", -(GAP_BEFORE_NAME + width / 2), 0)
  end
end

local function placeTabLabel(entry)
  local label, tab = entry.frame, entry.tab
  local width = labelWidth(label)
  local nameStart = NavItem.PADDING_X
  if tab.nav and tab.nav.icon then
    nameStart = nameStart + NavItem.ICON_SIZE + NavItem.ICON_GAP
  end
  local labelStart = tab:GetWidth() - TAB_RIGHT_INSET - width
  if labelStart - (nameStart + nameWidth(tab.label)) >= GAP_AFTER_NAME then
    placeCenter(label, tab, "RIGHT", -(TAB_RIGHT_INSET + width / 2), 0)
  else
    placeCenter(label, tab, "TOPRIGHT", 0, -CORNER_DROP)
  end
end

local function closeRows()
  for _, id in ipairs(openIds) do
    if rowLabels[id] then
      rowLabels[id].frame:Hide()
    end
  end
  openIds = {}
end

-- control: row, label (the name's FontString) and optionally labelRoom(), the
-- px from the name's left edge to the first thing right of it. The label stays
-- hidden until its page opens. Returns it, nil when there is nothing to label.
function NewFeatureLabels.AttachRow(factory, control, id)
  if not NewFeatureTracker.IsUnseen(id) or not control.row or not control.label then
    return nil
  end
  local label = createLabel(factory, control.row)
  if label then
    rowLabels[id] = { frame = label, control = control }
    placeRowLabel(rowLabels[id])
  end
  return label
end

-- page: the settings page the tab opens, nil for one that never has a label.
function NewFeatureLabels.AttachTab(factory, tab, page)
  tab._wmSettingsPage = page
  if not NewFeatureTracker.PageHasUnseen(page) then
    return nil
  end
  local label = createLabel(factory, tab)
  if label then
    tabLabels[page] = { frame = label, tab = tab }
    placeTabLabel(tabLabels[page])
    label:Show()
  end
  return label
end

-- Left of the gear, or on its top edge while another button is beside it.
function NewFeatureLabels.PlaceGear()
  if not gearLabel then
    return
  end
  local label, button = gearLabel.frame, gearLabel.button
  if gearLabel.isSideTaken() then
    placeCenter(label, button, "TOP", 0, -CORNER_DROP)
  else
    placeCenter(label, button, "LEFT", -(GAP_BEFORE_NAME + labelWidth(label) / 2), 0)
  end
end

-- isSideTaken(): whether a button sits directly left of the gear. Call PlaceGear
-- when its answer may have changed.
function NewFeatureLabels.AttachGear(factory, button, isSideTaken)
  if not NewFeatureTracker.HasUnseen() then
    return nil
  end
  local label = createLabel(factory, button)
  if label then
    gearLabel = { frame = label, button = button, isSideTaken = isSideTaken }
    NewFeatureLabels.PlaceGear()
    label:Show()
  end
  return label
end

-- page nil: a page without features opened.
function NewFeatureLabels.OpenPage(page)
  waiting = nil
  if page == openPage then
    return
  end
  closeRows()
  openPage = page
  openIds = NewFeatureTracker.UnseenOnPage(page)
  NewFeatureTracker.MarkPageSeen(page)
  if tabLabels[page] then
    tabLabels[page].frame:Hide()
  end
  if gearLabel and not NewFeatureTracker.HasUnseen() then
    gearLabel.frame:Hide()
  end
  for _, id in ipairs(openIds) do
    if rowLabels[id] then
      placeRowLabel(rowLabels[id])
      rowLabels[id].frame:Show()
    end
  end
end

-- Opens the page when the frame ends, if it is still the last one selected: the
-- "?" button shows the last used page and leaves it at once for What's New.
function NewFeatureLabels.SelectPage(page)
  local timer = _G.C_Timer
  if not (timer and timer.After) then
    NewFeatureLabels.OpenPage(page)
    return
  end
  local token = {}
  waiting = token
  timer.After(0, function()
    if waiting == token then
      NewFeatureLabels.OpenPage(page)
    end
  end)
end

function NewFeatureLabels.ClosePage()
  NewFeatureLabels.OpenPage(nil)
end

-- Places every row and tab label again, after a name, a font or a width changed.
function NewFeatureLabels.Refresh()
  for _, entry in pairs(rowLabels) do
    placeRowLabel(entry)
  end
  for _, entry in pairs(tabLabels) do
    placeTabLabel(entry)
  end
end

-- Forgets every label and the open page: a new settings window starts over.
function NewFeatureLabels.Reset()
  rowLabels = {}
  tabLabels = {}
  gearLabel = nil
  openPage = nil
  openIds = {}
  waiting = nil
end

ns.NewFeatureLabels = NewFeatureLabels

return NewFeatureLabels
