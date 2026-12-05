local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PointerFocus = ns.MessengerWindowWindowScriptsFramePointerFocus
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.PointerFocus")

-- Where the composer's window is, and whether the cursor is over it.
local ComposerWindowPointer = {}

local TOGGLE_ICON_NAME = "WhisperMessengerToggleIcon"

-- The window is the pane's topmost ancestor below UIParent.
function ComposerWindowPointer.WindowOf(pane)
  local frame = pane
  while type(frame.GetParent) == "function" do
    local parent = frame:GetParent()
    if parent == nil or parent == _G.UIParent then
      break
    end
    frame = parent
  end
  return frame
end

-- region is `ancestor` or sits somewhere below it.
local function isWithin(region, ancestor)
  local current = region
  while current ~= nil do
    if current == ancestor then
      return true
    end
    if type(current.GetParent) ~= "function" then
      return false
    end
    current = current:GetParent()
  end
  return false
end

-- The toggle icon (UIParent's child) while it is pinned to the window's icon
-- spot; nil while it floats on its own or glides between the two.
local function dockedToggleIcon(window)
  local icon = _G[TOGGLE_ICON_NAME]
  if icon == nil or type(icon.GetPoint) ~= "function" then
    return nil
  end
  local _, relativeTo = icon:GetPoint()
  if relativeTo ~= nil and isWithin(relativeTo, window) then
    return icon
  end
  return nil
end

-- The Retail template's portrait sticks out past the window's corner and
-- takes no mouse, so the frame under the cursor there is whatever is behind it.
local function overProtrudingPart(window)
  local portrait = window.PortraitContainer
  return portrait ~= nil and type(portrait.IsMouseOver) == "function" and portrait:IsMouseOver() == true
end

-- The window's own rect, its portrait, or a frame under the cursor that
-- belongs to the window (drawn outside it) or to the docked toggle icon.
function ComposerWindowPointer.MouseIsOver(pane)
  local window = ComposerWindowPointer.WindowOf(pane)
  if type(window.IsMouseOver) == "function" and window:IsMouseOver() == true then
    return true
  end
  if overProtrudingPart(window) then
    return true
  end
  local toggleIcon = dockedToggleIcon(window)
  return PointerFocus.FindFocusAncestor(function(frame)
    return frame == window or (toggleIcon ~= nil and frame == toggleIcon)
  end) ~= nil
end

ns.ComposerWindowPointer = ComposerWindowPointer

return ComposerWindowPointer
