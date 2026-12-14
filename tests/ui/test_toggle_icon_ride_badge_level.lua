local FakeUI = require("tests.helpers.fake_ui")
local ToggleIcon = require("WhisperMessenger.UI.ToggleIcon")
local IconFace = require("WhisperMessenger.UI.ToggleIcon.IconFace")

-- The badge's level is set by number, so a ride that re-levels the button
-- must lift the badge with it, or the badge would hide under the button.

local function buildRiding()
  local factory = FakeUI.NewFactory()
  local slot = factory.CreateFrame("Frame", "Slot", factory.CreateFrame("Frame", "UIParent", nil))
  local icon = ToggleIcon.Create(factory, {})
  icon.rideTo({ region = slot, relativePoint = "CENTER", x = 0, y = 0, scale = 2, level = 3000 }, nil, true)

  return icon
end

return function()
  -- test_ride_lifts_the_badge_above_the_new_level
  do
    local icon = buildRiding()
    local level = icon.badge:GetFrameLevel()
    assert(level == 3000 + IconFace.BADGE_LEVEL_OFFSET, "test_ride_lifts_the_badge_above_the_new_level: got " .. tostring(level))
  end
end
