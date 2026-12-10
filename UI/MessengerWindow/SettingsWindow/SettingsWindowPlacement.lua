local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Where the settings window opens next to the messenger. Pure math in
-- UIParent units: no frames, so it can be tested and reused for resets.
local SettingsWindowPlacement = {}

-- messengerRect = { left, right, top, bottom }, size = { width, height },
-- screen = { width, height }. Returns the settings window's left edge and
-- top edge, for SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y).
-- Right of the messenger when it fits, else left of it, else screen-centered.
function SettingsWindowPlacement.Beside(messengerRect, size, screen, gap)
  local x = messengerRect.right + gap
  if x + size.width > screen.width then
    x = messengerRect.left - gap - size.width
    if x < 0 then
      return (screen.width - size.width) / 2, (screen.height + size.height) / 2
    end
  end
  -- Top no higher than the screen, bottom no lower than it.
  local y = math.max(math.min(messengerRect.top, screen.height), size.height)
  return x, y
end

ns.MessengerWindowSettingsWindowPlacement = SettingsWindowPlacement
return SettingsWindowPlacement
