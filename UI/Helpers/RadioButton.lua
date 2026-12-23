local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local Base = ns.UIHelpersBase or require("WhisperMessenger.UI.Helpers.Base")
local NativeControls = ns.UIHelpersNativeControls or require("WhisperMessenger.UI.Helpers.NativeControls")

-- One round choice button without a label. Native WoW HUD: Blizzard's radio
-- button. Modern look: three stacked discs, a ring (a disc with a smaller one
-- in the window colour over it) and a dot while chosen. The caller sets the
-- scripts and calls Paint.
local RadioButton = {}

RadioButton.SIZE = 16
local HOLE_SIZE = 14
local DOT_SIZE = 8
local DISC_TEXTURE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

local function createDisc(button, size, subLayer)
  local disc = button:CreateTexture(nil, "ARTWORK", nil, subLayer)
  disc:SetTexture(DISC_TEXTURE)
  disc:SetSize(size, size)
  disc:SetPoint("CENTER", button, "CENTER", 0, 0)
  return disc
end

local function createDrawn(factory, parent)
  local button = factory.CreateFrame("Button", nil, parent)
  button.ring = createDisc(button, RadioButton.SIZE, 1)
  button.hole = createDisc(button, HOLE_SIZE, 2)
  button.dot = createDisc(button, DOT_SIZE, 3)
  return button
end

function RadioButton.Create(factory, parent)
  local button = Hud.IsOn() and NativeControls.CreateRadioButton(factory, parent) or nil
  if button then
    button._native = true
  else
    button = createDrawn(factory, parent)
  end
  button:SetSize(RadioButton.SIZE, RadioButton.SIZE)
  return button
end

local function paintDrawn(button, selected, hovered)
  local colors = Theme.COLORS
  local ringColor = colors.text_secondary
  if selected then
    ringColor = colors.accent_bar
  elseif hovered then
    ringColor = colors.text_primary
  end
  local hole = colors.bg_primary
  Base.applyVertexColor(button.ring, ringColor)
  button.hole:SetVertexColor(hole[1], hole[2], hole[3], 1)
  Base.applyVertexColor(button.dot, colors.accent_bar)
  button.dot:SetShown(selected)
end

-- A click makes the game flip a native button's check mark by itself, so
-- paint after every click, chosen or not.
function RadioButton.Paint(button, selected, hovered)
  button._selected = selected
  if button._native then
    button:SetChecked(selected)
    return
  end
  paintDrawn(button, selected, hovered)
end

ns.UIHelpersRadioButton = RadioButton
return RadioButton
