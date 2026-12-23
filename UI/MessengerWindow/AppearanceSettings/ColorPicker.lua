local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeColors = ns.ThemeBadgeColors or require("WhisperMessenger.UI.Theme.BadgeColors")
local PopupEscape = ns.PopupEscape or require("WhisperMessenger.UI.Shared.PopupEscape")

-- The game's color picker (ColorPickerFrame), one window shared by the game
-- and every addon. Each Open is its own session: callbacks from an earlier
-- one do nothing. A session ends on Cancel, Close or the next Open. Okay and
-- a plain hide leave it alive: the picker keeps our callbacks, and we never
-- hook its hiding. Until another addon sets its own, colors count only while
-- the picker is shown, and Cancel only while its swatchFunc is ours.
local ColorPicker = {}

-- { report, last, opening }: the swatchFunc we passed, the last color we know
-- as hex, and whether the setup call is still running. nil when none.
local session = nil

local function usablePicker()
  local frame = _G.ColorPickerFrame
  if frame and frame.SetupColorPickerAndShow and frame.GetColorRGB then
    return frame
  end
  return nil
end

-- Shown, and still ours: another addon that opens the picker replaces its
-- swatchFunc.
function ColorPicker.IsOpen()
  local frame = usablePicker()
  return frame ~= nil and session ~= nil and frame:IsShown() and frame.swatchFunc == session.report
end

-- Ends the session. Hides the picker only while it is ours, with its plain
-- Hide: the game refuses HideUIPanel to addons in combat.
function ColorPicker.Close()
  local isOurs = ColorPicker.IsOpen()
  session = nil
  if isOurs then
    _G.ColorPickerFrame:Hide()
  end
end

-- Opens the picker on `hex` (six digits). onColor(hex) runs for each new
-- color, onCancel() on Cancel. False when the client has no usable picker.
function ColorPicker.Open(hex, onColor, onCancel)
  local frame = usablePicker()
  if frame == nil then
    return false
  end
  local start = BadgeColors.Parse(hex)
  -- Compared as hex, so the picker's rounding never counts as a change.
  local current = { last = BadgeColors.Hex(start[1], start[2], start[3]), opening = true }

  -- The game reports every color change while the picker is shown, so the
  -- report Classic sends after Okay hid it never brings a new color.
  function current.report()
    if session ~= current or current.opening or not frame:IsShown() then
      return
    end
    local color = BadgeColors.Hex(frame:GetColorRGB())
    if color ~= current.last then
      current.last = color
      onColor(color)
    end
  end

  -- Also runs while hidden: Classic hides the picker before it cancels.
  local function cancel()
    if session == current and frame.swatchFunc == current.report then
      session = nil
      onCancel()
    end
  end

  session = current
  frame:SetupColorPickerAndShow({
    r = start[1],
    g = start[2],
    b = start[3],
    hasOpacity = false,
    swatchFunc = current.report,
    cancelFunc = cancel,
  })
  current.opening = false
  PopupEscape.ReportMenuShown(frame)
  return true
end

ns.AppearanceSettingsColorPicker = ColorPicker
return ColorPicker
