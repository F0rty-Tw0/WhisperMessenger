local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PickerStyles = ns.PickerStyles or require("WhisperMessenger.UI.Shared.PickerStyles")
local PickerPopup = ns.PickerPopup or require("WhisperMessenger.UI.Shared.PickerPopup")
local NativeArt = ns.UIHelpersNativeArt or require("WhisperMessenger.UI.Helpers.NativeArt")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteMarkup = ns.TwitchEmoteMarkup or require("WhisperMessenger.UI.TwitchEmotes.Markup")

local ceil, floor, min, max = math.ceil, math.floor, math.min, math.max

local TwitchEmoteGrid = {}

-- Rows on screen at once; the wheel and the D-pad page through the rest.
TwitchEmoteGrid.VISIBLE_ROWS = 5
local VISIBLE_ROWS = TwitchEmoteGrid.VISIBLE_ROWS
-- A still picture: the first frame of an animated emote.
local STILL_FRAME = 0

local function createCell(factory, grid, index, options)
  local layout = options.layout
  local size = layout.buttonSize
  local col, row = (index - 1) % layout.columns, floor((index - 1) / layout.columns)
  local cell = factory.CreateFrame("Button", nil, grid.frame)
  cell:SetSize(size, size)
  cell:SetPoint("TOPLEFT", grid.frame, "TOPLEFT", col * size, -row * size)
  cell.label = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  cell.label:SetPoint("CENTER", cell, "CENTER", 0, 0)

  local highlight = Hud.IsOn() and NativeArt.AddHighlight(cell, PickerPopup.ICON_HIGHLIGHT) or PickerPopup.CreateHoverFill(cell)
  highlight:Hide()
  cell._highlight = highlight

  cell:SetScript("OnEnter", function(self)
    if options.isEnabled() then
      highlight:Show()
      PickerStyles.ShowTooltipText(self, self.name)
    end
  end)
  cell:SetScript("OnLeave", function()
    highlight:Hide()
    PickerStyles.HideTooltip()
  end)
  cell:SetScript("OnClick", function(self)
    PickerStyles.HideTooltip()
    if options.isEnabled() and self.name then
      options.onSelect(self.name)
    end
  end)
  cell:EnableMouseWheel(true)
  cell:SetScript("OnMouseWheel", grid.onWheel)
  return cell
end

local function paintCell(cell, name, iconSize)
  local entry = name and TwitchEmoteSource.Lookup(name)
  if not entry then
    cell.name = nil
    cell:Hide()
    return false
  end
  local height, width = TwitchEmoteMarkup.Size(entry, iconSize, iconSize)
  cell.name = name
  cell.label:SetText(TwitchEmoteMarkup.Build(entry, height, width, STILL_FRAME))
  cell:Show()
  return true
end

function TwitchEmoteGrid.Create(factory, parent, options)
  local layout = options.layout
  local columns, size = layout.columns, layout.buttonSize
  local grid = { cells = {}, names = {}, offset = 0, shown = 0 }
  grid.frame = factory.CreateFrame("Frame", nil, parent)
  grid.frame:EnableMouseWheel(true)

  local function totalRows()
    return ceil(#grid.names / columns)
  end

  local function maxOffset()
    return max(0, totalRows() - VISIBLE_ROWS)
  end

  local function setTargets()
    local nav = grid.nav
    local bottom = (VISIBLE_ROWS - 1) * columns
    local more = grid.offset < maxOffset()
    -- Names the bottom row holds after one more row: a short last row
    -- takes DOWN to its last cell, which stays shown after the scroll.
    local nextRow = #grid.names - (grid.offset + VISIBLE_ROWS) * columns
    for col = 1, columns do
      local top = grid.cells[col]
      nav.setJumpTarget(top, "UP", grid.offset > 0 and top or nil)
      nav.setJumpTarget(grid.cells[bottom + col], "DOWN", more and grid.cells[bottom + min(col, nextRow)] or nil)
    end
  end

  local function paint()
    local shown, first = 0, grid.offset * columns
    for i, cell in ipairs(grid.cells) do
      if paintCell(cell, grid.names[first + i], layout.iconSize) then
        shown = shown + 1
      end
    end
    local changed = shown ~= grid.shown
    grid.shown = shown
    if grid.nav then
      setTargets()
      if changed then
        grid.nav.refresh()
      end
    end
  end

  function grid:setNames(names)
    self.names = names
    self.offset = 0
    paint()
    local rows = min(VISIBLE_ROWS, totalRows())
    self.frame:SetHeight(rows * size)
    self.frame:SetWidth(columns * size)
    return rows
  end

  function grid:scrollBy(delta)
    local offset = min(max(self.offset + delta, 0), maxOffset())
    if offset == self.offset then
      return false
    end
    self.offset = offset
    paint()
    return true
  end

  function grid.onWheel(_, delta)
    grid:scrollBy(delta > 0 and -1 or 1)
  end
  grid.frame:SetScript("OnMouseWheel", grid.onWheel)

  for index = 1, columns * VISIBLE_ROWS do
    grid.cells[index] = createCell(factory, grid, index, options)
  end

  function grid:attachNav(nav)
    self.nav = nav
    local bottom = (VISIBLE_ROWS - 1) * columns
    for col = 1, columns do
      nav.onJump(self.cells[col], "UP", function()
        self:scrollBy(-1)
      end)
      nav.onJump(self.cells[bottom + col], "DOWN", function()
        self:scrollBy(1)
      end)
    end
    setTargets()
  end

  function grid:refreshTheme()
    local color = PickerStyles.HighlightColor(PickerStyles.HOVER_ALPHA)
    for _, cell in ipairs(self.cells) do
      PickerStyles.ApplyColor(cell._highlight, color)
    end
  end

  return grid
end

ns.ComposerTwitchEmoteGrid = TwitchEmoteGrid
return TwitchEmoteGrid
