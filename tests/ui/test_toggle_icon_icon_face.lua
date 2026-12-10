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
  -- test_create_returns_every_face_part
  do
    local _frame, face = buildFace()
    assert(face.art ~= nil, "test_create_returns_every_face_part: art")
    assert(face.border ~= nil, "test_create_returns_every_face_part: border")
    assert(face.pulseGlow ~= nil, "test_create_returns_every_face_part: pulseGlow")
    assert(face.squareLook ~= nil, "test_create_returns_every_face_part: squareLook")
    assert(face.badgeResult ~= nil, "test_create_returns_every_face_part: badgeResult")
  end

  -- test_badge_sits_above_the_frame_by_the_offset
  do
    local frame, face = buildFace()
    assert(IconFace.BADGE_LEVEL_OFFSET == 10, "test_badge_sits_above_the_frame_by_the_offset: offset is 10")
    local level = face.badgeResult.frame:GetFrameLevel()
    assert(
      level == frame:GetFrameLevel() + 10,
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
