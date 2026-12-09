local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Options = ns.AppearanceSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")

-- The Screen edge row on Appearance, slotted into the window style toggles
-- under Compact window. It also shows or hides the Edge glow toggle below it.
local ScreenEdgeRows = {}

local SCREEN_EDGE_DEFAULT = "off"

-- Slots a row into the toggle list between two toggles.
local function slotRow(row, above, below, gap)
  row:SetPoint("TOPLEFT", above.row, "BOTTOMLEFT", 0, gap)
  below.row:ClearAllPoints()
  below.row:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, gap)
end

-- sel: AppearanceSettings' ButtonSelector builder; toggles: the window style
-- toggles (Compact window, Edge glow, Window animation, ...). config.compactLayout
-- (nil reads as on, like the toggle) picks whether the rows start shown;
-- onLayoutChanged (optional) remeasures the page after a later show or hide.
function ScreenEdgeRows.Create(sel, panel, config, onChange, toggles, gap, onLayoutChanged)
  local compact = config.compactLayout ~= false
  local side = config.screenEdge or SCREEN_EDGE_DEFAULT
  local screenEdge

  local function setShown(row, shown)
    if shown then
      row:Show()
    else
      row:Hide()
    end
  end

  -- Screen edge does nothing without Compact window, and Edge glow nothing
  -- without a screen edge: hidden rows close up, the toggle below moves under
  -- the last row still shown.
  local function place()
    local glowShown = compact and side ~= SCREEN_EDGE_DEFAULT
    setShown(screenEdge.row, compact)
    setShown(toggles[2].row, glowShown)
    local below = toggles[3].row
    below:ClearAllPoints()
    if glowShown then
      below:SetPoint("TOPLEFT", toggles[2].row, "BOTTOMLEFT", 0, -Theme.LAYOUT.SETTINGS_TOGGLE_ROW_SPACING)
    elseif compact then
      below:SetPoint("TOPLEFT", screenEdge.row, "BOTTOMLEFT", 0, gap)
    else
      below:SetPoint("TOPLEFT", toggles[1].row, "BOTTOMLEFT", 0, -Theme.LAYOUT.SETTINGS_TOGGLE_ROW_SPACING)
    end
  end

  local function relayout()
    place()
    if onLayoutChanged then
      onLayoutChanged()
    end
  end

  local function setSide(nextSide)
    side = nextSide or SCREEN_EDGE_DEFAULT
    relayout()
  end

  screenEdge = panel:bind(
    sel(Localization.Text("Screen edge"), Options.BuildScreenEdgeOptions(), SCREEN_EDGE_DEFAULT, side, function(v)
      onChange("screenEdge", v)
      setSide(v)
    end),
    {
      type = "selector",
      -- Reset does not run the selector's callback, so it re-places the rows itself.
      reset = function(control, resetOnChange)
        control.setSelected(SCREEN_EDGE_DEFAULT)
        if resetOnChange then
          resetOnChange("screenEdge", SCREEN_EDGE_DEFAULT)
        end
        setSide(SCREEN_EDGE_DEFAULT)
      end,
    }
  )
  slotRow(screenEdge.row, toggles[1], toggles[2], gap)
  place()

  local function setCompact(on)
    compact = on
    relayout()
  end

  return {
    setCompact = setCompact,
    setLanguage = function()
      screenEdge.label:SetText(Localization.Text("Screen edge"))
      screenEdge.setOptionsList(Options.BuildScreenEdgeOptions())
    end,
  }
end

ns.AppearanceSettingsScreenEdgeRows = ScreenEdgeRows
return ScreenEdgeRows
