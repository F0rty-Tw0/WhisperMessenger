-- WidgetSample draws one non-interactive widget from a resolved look, so the
-- Widget settings page can show Idle and Unread samples.
local AnimatedFactory = require("tests.helpers.animated_factory")
local WidgetSample = require("WhisperMessenger.UI.MessengerWindow.IconSettings.WidgetSample")
local Desaturation = require("WhisperMessenger.UI.ToggleIcon.Desaturation")
local SquareLook = require("WhisperMessenger.UI.ToggleIcon.SquareLook")
local Theme = require("WhisperMessenger.UI.Theme")

local EPSILON = 1e-6

local function newLook()
  return {
    iconSize = 42,
    iconDesaturated = true,
    widgetShape = "circle",
    iconBackground = true,
    iconBorder = true,
    iconBorderThemed = true,
    widgetTransparency = 0.4,
    showUnreadBadge = true,
    badgePulse = true,
  }
end

-- Returns the sample and the look table its getLook reads, so a test can change it.
local function buildSample(unread, changes)
  local factory = AnimatedFactory.newAnimatedFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local box = factory.CreateFrame("Frame", nil, parent)
  box:SetSize(84, 84)
  local look = newLook()
  for key, value in pairs(changes or {}) do
    look[key] = value
  end
  local sample = WidgetSample.Create(factory, box, {
    unread = unread,
    getLook = function()
      return look
    end,
  })
  return sample, look
end

local function near(a, b)
  return math.abs(a - b) < EPSILON
end

local function sameColor(actual, expected)
  if type(actual) ~= "table" then
    return false
  end
  for i = 1, 3 do
    if not near(actual[i], expected[i]) then
      return false
    end
  end
  return true
end

local function glyphColor(sample)
  local glyph = assert(sample.face.squareLook.accentGlyph, "accentGlyph")
  return glyph.vertexColor
end

local function badgeShown(sample)
  return sample.face.badgeResult.frame:IsShown() == true
end

return function()
  -- test_idle_sample_alpha_is_one_minus_transparency
  do
    local sample = buildSample(false)
    local alpha = sample.frame:GetAlpha()
    assert(near(alpha, 0.6), "test_idle_sample_alpha_is_one_minus_transparency: got " .. tostring(alpha))
  end

  -- test_unread_sample_is_opaque
  do
    local sample = buildSample(true)
    local alpha = sample.frame:GetAlpha()
    assert(near(alpha, 1), "test_unread_sample_is_opaque: got " .. tostring(alpha))
  end

  -- test_render_rereads_transparency
  do
    local sample, look = buildSample(false)
    look.widgetTransparency = 0.2
    sample.render()
    local alpha = sample.frame:GetAlpha()
    assert(near(alpha, 0.8), "test_render_rereads_transparency: got " .. tostring(alpha))
  end

  -- test_unread_badge_shows_three
  do
    local sample = buildSample(true)
    assert(badgeShown(sample), "test_unread_badge_shows_three: badge shown")
    local text = sample.face.badgeResult.label:GetText()
    assert(text == "3", "test_unread_badge_shows_three: label 3, got " .. tostring(text))
  end

  -- test_unread_badge_hides_when_the_setting_is_off
  do
    local sample, look = buildSample(true)
    look.showUnreadBadge = false
    sample.render()
    assert(not badgeShown(sample), "test_unread_badge_hides_when_the_setting_is_off")
  end

  -- test_idle_sample_never_shows_badge
  do
    local sample = buildSample(false)
    assert(not badgeShown(sample), "test_idle_sample_never_shows_badge")
  end

  -- test_pulse_needs_badge_and_pulse
  do
    local sample, look = buildSample(true)
    local animation = assert(sample.face.pulseGlow.animation, "pulse animation")
    assert(animation.playing == true, "test_pulse_needs_badge_and_pulse: plays with badge and pulse on")
    look.badgePulse = false
    sample.render()
    assert(animation.playing == false, "test_pulse_needs_badge_and_pulse: stops with pulse off")
    look.badgePulse = true
    look.showUnreadBadge = false
    sample.render()
    assert(animation.playing == false, "test_pulse_needs_badge_and_pulse: stops with badge off")
  end

  -- test_idle_grey_out_follows_setting
  do
    local sample, look = buildSample(false)
    assert(sameColor(glyphColor(sample), Desaturation.DESAT_BACK), "test_idle_grey_out_follows_setting: idle is grey")
    look.iconDesaturated = false
    sample.render()
    assert(sameColor(glyphColor(sample), Theme.COLORS.accent), "test_idle_grey_out_follows_setting: accent when off")
  end

  -- test_unread_sample_is_never_grey
  do
    local sample = buildSample(true)
    assert(sameColor(glyphColor(sample), Theme.COLORS.accent), "test_unread_sample_is_never_grey")
  end

  -- test_restart_plays_a_pulse_lost_while_hidden
  do
    local sample = buildSample(true)
    local animation = assert(sample.face.pulseGlow.animation, "pulse animation")
    animation.playing = false
    sample.restart()
    assert(animation.playing == true, "test_restart_plays_a_pulse_lost_while_hidden")
  end

  -- test_size_follows_look
  do
    local sample, look = buildSample(false)
    look.iconSize = 64
    sample.render()
    local width = sample.frame:GetWidth()
    assert(width == 64, "test_size_follows_look: got " .. tostring(width))
  end

  -- test_square_shape_uses_square_texture
  do
    local sample, look = buildSample(false)
    look.widgetShape = "square"
    sample.render()
    local texture = sample.face.art.background.texturePath
    assert(texture == SquareLook.SQUARE_TEXTURE, "test_square_shape_uses_square_texture: got " .. tostring(texture))
  end

  -- test_sample_frame_takes_no_mouse
  do
    local sample = buildSample(false)
    assert(sample.frame.mouseEnabled ~= true, "test_sample_frame_takes_no_mouse")
  end
end
