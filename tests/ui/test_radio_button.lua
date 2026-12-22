local FakeUI = require("tests.helpers.fake_ui")
local TemplateFactory = require("tests.helpers.template_factory")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local NativeControls = require("WhisperMessenger.UI.Helpers.NativeControls")
local RadioButton = require("WhisperMessenger.UI.Helpers.RadioButton")

-- One radio button: drawn in the modern look, Blizzard's with the HUD on.

local function assertColor(texture, expected, alpha, case)
  local actual = texture.vertexColor
  for i = 1, 3 do
    assert(actual[i] == expected[i], case .. ": colour part " .. i)
  end
  assert(actual[4] == alpha, case .. ": alpha " .. tostring(actual[4]))
end

local function test_drawn_button_is_a_ring_without_a_dot_until_chosen(create)
  local colors = Theme.COLORS
  local button = create()
  assert(button.frameType == "Button", "a plain button")
  assert(button.width == RadioButton.SIZE and button.height == RadioButton.SIZE, "square")

  RadioButton.Paint(button, false, false)
  assertColor(button.ring, colors.text_secondary, colors.text_secondary[4], "at rest")
  assertColor(button.hole, colors.bg_primary, 1, "the hole hides the disc behind it")
  assert(button.dot.shown == false and button._selected == false, "no dot at rest")

  RadioButton.Paint(button, false, true)
  assertColor(button.ring, colors.text_primary, colors.text_primary[4], "hovered")
  assert(button.dot.shown == false, "no dot on hover")
end

local function test_drawn_button_shows_an_accent_dot_when_chosen(create)
  local accent = Theme.COLORS.accent_bar
  for _, hovered in ipairs({ false, true }) do
    local button = create()
    RadioButton.Paint(button, true, hovered)
    assertColor(button.ring, accent, accent[4], "chosen ring")
    assertColor(button.dot, accent, accent[4], "chosen dot")
    assert(button.dot.shown == true and button._selected == true, "dot shown")
  end
end

local function test_native_button_is_checked_again_after_the_game_unchecks_it(create)
  local button = create()
  assert(button.frameType == "CheckButton" and button._native == true, "Blizzard's radio button")
  assert(button.width == RadioButton.SIZE, "same size as the drawn one")
  RadioButton.Paint(button, true, false)
  assert(button:GetChecked() and button._selected == true, "checked when chosen")
  button:SetChecked(false)
  RadioButton.Paint(button, true, false)
  assert(button:GetChecked(), "checked again")
  RadioButton.Paint(button, false, false)
  assert(not button:GetChecked(), "unchecked when not chosen")
end

return function()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  local function create()
    return RadioButton.Create(factory, parent)
  end

  Hud.Configure("off")
  test_drawn_button_is_a_ring_without_a_dot_until_chosen(create)
  test_drawn_button_shows_an_accent_dot_when_chosen(create)

  Hud.Configure("classic")
  test_native_button_is_checked_again_after_the_game_unchecks_it(create)

  -- test_a_client_without_the_template_gets_the_drawn_button
  local bare = TemplateFactory.missing(factory, NativeControls.RADIO_TEMPLATE)
  assert(RadioButton.Create(bare, parent).ring ~= nil, "drawn button instead")
  Hud.Configure("off")
end
