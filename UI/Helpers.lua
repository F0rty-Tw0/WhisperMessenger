local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Base = ns.UIHelpersBase or require("WhisperMessenger.UI.Helpers.Base")
local Shapes = ns.UIHelpersShapes or require("WhisperMessenger.UI.Helpers.Shapes")
local Controls = ns.UIHelpersControls or require("WhisperMessenger.UI.Helpers.Controls")
local DisabledState = ns.UIHelpersDisabledState or require("WhisperMessenger.UI.Helpers.DisabledState")

-- Strictly true: a stubbed or odd return value never counts as shift.
local function isShiftDown()
  return type(_G.IsShiftKeyDown) == "function" and _G.IsShiftKeyDown() == true
end

-- An on/off option read through an optional getter: a missing getter or any
-- value but false means on.
local function isOn(getter)
  if getter == nil then
    return true
  end

  return getter() ~= false
end

local UIHelpers = {
  TRANSPARENT = Base.TRANSPARENT,
  setBorderEdgesShown = Base.setBorderEdgesShown,
  hoverButtonFill = Base.hoverButtonFill,
  applyHorizontalFade = Base.applyHorizontalFade,
  applyHorizontalFadeLeft = Base.applyHorizontalFadeLeft,
  applyVerticalFade = Base.applyVerticalFade,
  applyVerticalFadeDown = Base.applyVerticalFadeDown,
  createSheen = Shapes.createSheen,
  applySheen = Shapes.applySheen,
  sizeValue = Base.sizeValue,
  createTemplatedFrame = Base.createTemplatedFrame,
  hideTextures = Base.hideTextures,
  createInputScroll = Base.createInputScroll,
  applyColor = Base.applyColor,
  applyColorTexture = Base.applyColorTexture,
  applyBorderBoxColor = Base.applyBorderBoxColor,
  applyVertexColor = Base.applyVertexColor,
  colorEscape = Base.colorEscape,
  applyClassColor = Base.applyClassColor,
  captureFramePosition = Base.captureFramePosition,
  setFontObject = Base.setFontObject,
  setTextColor = Base.setTextColor,
  fitTextWithEllipsis = Base.fitTextWithEllipsis,
  createBorderBox = Shapes.createBorderBox,
  hairlineThickness = Shapes.hairlineThickness,
  snapToPixelGrid = Shapes.snapToPixelGrid,
  unsnapTexture = Shapes.unsnapTexture,
  polishBadge = Shapes.polishBadge,
  createCircularIcon = Shapes.createCircularIcon,
  resizeCircularIcon = Shapes.resizeCircularIcon,
  createRoundedBackground = Shapes.createRoundedBackground,
  createOptionButton = Controls.createOptionButton,
  createToggleRow = Controls.createToggleRow,
  attachTooltip = Controls.attachTooltip,
  attachDisabledState = DisabledState.Attach,
  isShiftDown = isShiftDown,
  isOn = isOn,
}

ns.UIHelpers = UIHelpers

return UIHelpers
