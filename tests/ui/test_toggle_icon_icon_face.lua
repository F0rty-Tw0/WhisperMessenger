-- IconFace draws the widget face (art, rim, pulse glow, square look, badge)
-- on any frame, so the settings page can show a sample widget.
local FakeUI = require("tests.helpers.fake_ui")
local IconFace = require("WhisperMessenger.UI.ToggleIcon.IconFace")
local SquareLook = require("WhisperMessenger.UI.ToggleIcon.SquareLook")

local function yes()
  return true
end

local function buildFace()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetSize(42, 42)
  local face = IconFace.Create(factory, frame, {
    iconSize = 42,
    getWidgetShape = function()
      return "square"
    end,
    getIconBackground = yes,
    getIconBorder = yes,
    getIconBorderThemed = yes,
  })
  return frame, face
end

return function()
  -- test_create_draws_every_face_part_on_the_frame
  do
    local frame, face = buildFace()
    local parts = {
      art = face.art.background,
      border = face.border.ring,
      badge = face.badgeResult.frame,
    }
    for name, part in pairs(parts) do
      assert(part:GetParent() == frame, "test_create_draws_every_face_part_on_the_frame: " .. name)
    end
    assert(type(face.pulseGlow.start) == "function", "test_create_draws_every_face_part_on_the_frame: pulseGlow")
    assert(type(face.squareLook.apply) == "function", "test_create_draws_every_face_part_on_the_frame: squareLook")
  end

  -- test_badge_sits_above_the_frame_by_the_offset
  do
    local frame, face = buildFace()
    local level = face.badgeResult.frame:GetFrameLevel()
    assert(
      level == frame:GetFrameLevel() + IconFace.BADGE_LEVEL_OFFSET,
      "test_badge_sits_above_the_frame_by_the_offset: badge level " .. tostring(level) .. ", frame " .. tostring(frame:GetFrameLevel())
    )
  end

  -- test_shape_getter_reaches_square_look
  do
    local _frame, face = buildFace()
    face.squareLook.apply(false)
    local texture = face.art.background.texturePath
    assert(texture == SquareLook.SQUARE_TEXTURE, "test_shape_getter_reaches_square_look: square fill, got " .. tostring(texture))
  end
end
