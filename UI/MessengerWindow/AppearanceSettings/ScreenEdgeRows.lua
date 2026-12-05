local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Options = ns.AppearanceSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")
local ColorPicker = ns.AppearanceSettingsColorPicker or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")
local ScreenEdgeGlow = ns.ToggleIconScreenEdgeGlow or require("WhisperMessenger.UI.ToggleIcon.ScreenEdgeGlow")

-- The Screen edge rows on Appearance, slotted into the window style toggles:
-- "Screen edge" under Compact window, "Glow color" under Edge glow. Glow color
-- is Theme (nothing saved: the active preset's accent), a theme preset's accent
-- or a custom colour from the game's picker.
local ScreenEdgeRows = {}

local SCREEN_EDGE_DEFAULT = "off"
local CUSTOM = "custom"
local THEME = "theme"
local SWATCH_SIZE = 10
local SWATCH_INSET = 6

local function createGlowColor(sel, panel, config, onChange)
  local saved = { edgeGlowColor = config.edgeGlowColor, edgeGlowCustom = config.edgeGlowCustom }
  local selector, swatch, before

  local function shownKey()
    local key = saved.edgeGlowColor
    if key == CUSTOM and not ScreenEdgeGlow.CustomColor(saved.edgeGlowCustom) then
      key = nil -- a broken saved colour glows in the active preset's accent
    end
    return key or THEME
  end

  local function paintSwatch()
    local c = ScreenEdgeGlow.CustomColor(saved.edgeGlowCustom)
    if c then
      swatch:SetColorTexture(c[1], c[2], c[3], 1)
      swatch:Show()
    else
      swatch:Hide()
    end
  end

  local function set(color, custom)
    saved.edgeGlowColor, saved.edgeGlowCustom = color, custom
    onChange("edgeGlowColor", color)
    onChange("edgeGlowCustom", custom)
    paintSwatch()
    selector.setSelected(shownKey())
  end

  local function openPicker()
    -- Custom clicked again while the picker is open keeps the choice from before it first opened.
    if not (before and ColorPicker.IsOpen()) then
      before = { edgeGlowColor = saved.edgeGlowColor, edgeGlowCustom = saved.edgeGlowCustom }
    end
    local c = ScreenEdgeGlow.ResolveColor(saved, Theme)
    local opened = ColorPicker.Open(c[1], c[2], c[3], function(r, g, b)
      set(CUSTOM, { r, g, b })
    end, function()
      local restore = before
      if not restore then
        return -- already cancelled
      end
      before = nil
      set(restore.edgeGlowColor, restore.edgeGlowCustom)
    end)
    if not opened then
      selector.setSelected(shownKey())
    end
  end

  selector = sel(Localization.Text("Glow color"), Options.BuildGlowColorOptions(), shownKey(), shownKey(), function(key)
    if key == CUSTOM then
      openPicker()
      return
    end
    if key == THEME then
      key = nil -- the custom colour stays saved for the swatch
    end
    -- A Cancel of a still-open picker comes back to this pick, not to the one
    -- before it, with the custom colour from before the picker's drags.
    local keptCustom = saved.edgeGlowCustom
    if before and ColorPicker.IsOpen() then
      keptCustom = before.edgeGlowCustom
    end
    before = { edgeGlowColor = key, edgeGlowCustom = keptCustom }
    saved.edgeGlowColor = key
    onChange("edgeGlowColor", key)
  end)

  local customButton = selector.buttons[#selector.buttons]
  swatch = customButton:CreateTexture(nil, "OVERLAY")
  swatch:SetSize(SWATCH_SIZE, SWATCH_SIZE)
  swatch:SetPoint("RIGHT", customButton, "RIGHT", -SWATCH_INSET, 0)
  customButton.swatch = swatch
  paintSwatch()

  function selector.setLanguage()
    selector.label:SetText(Localization.Text("Glow color"))
    selector.setOptionsList(Options.BuildGlowColorOptions())
  end

  return panel:bind(selector, {
    type = "selector",
    reset = function()
      before = {} -- a still-open picker's Cancel comes back to the reset
      set(nil, nil)
    end,
  })
end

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
  local screenEdge, glowColor

  local function setShown(row, shown)
    if shown then
      row:Show()
    else
      row:Hide()
    end
  end

  -- Screen edge does nothing without Compact window, and the two glow rows
  -- nothing without a screen edge: hidden rows close up, the toggle below
  -- moves under the last row still shown.
  local function place()
    local glowShown = compact and side ~= SCREEN_EDGE_DEFAULT
    setShown(screenEdge.row, compact)
    setShown(toggles[2].row, glowShown)
    setShown(glowColor.row, glowShown)
    local below = toggles[3].row
    below:ClearAllPoints()
    if glowShown then
      below:SetPoint("TOPLEFT", glowColor.row, "BOTTOMLEFT", 0, gap)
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
  glowColor = createGlowColor(sel, panel, config, onChange)
  slotRow(glowColor.row, toggles[2], toggles[3], gap)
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
      glowColor.setLanguage()
    end,
  }
end

ns.AppearanceSettingsScreenEdgeRows = ScreenEdgeRows
return ScreenEdgeRows
