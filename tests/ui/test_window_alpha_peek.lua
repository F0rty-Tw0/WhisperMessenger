local WindowAlpha = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowAlpha")
local AlphaController = require("WhisperMessenger.UI.MessengerWindow.AlphaController")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")
local FakeUI = require("tests.helpers.fake_ui")
local FakeClock = require("tests.helpers.fake_clock")

local ACTIVE, INACTIVE = 1, 0.4

local function build(dimWhenMoving)
  local factory = FakeUI.NewFactory()
  local frame = factory.CreateFrame("Frame", nil, nil)
  local input = factory.CreateFrame("EditBox", nil, nil)
  local windowAlpha = WindowAlpha.Create({
    alphaController = AlphaController,
    frame = frame,
    composerInput = input,
    settingsConfig = { dimWhenMoving = dimWhenMoving, windowOpacityActive = ACTIVE, windowOpacityInactive = INACTIVE },
  })
  return windowAlpha, frame
end

return function()
  FakeClock.Install(100)
  local ok, err = pcall(function()
    -- test_peek_shows_inactive_alpha_while_the_player_stands_still
    do
      local windowAlpha, frame = build(true)
      windowAlpha.refreshWindowAlpha()
      assert(frame:GetAlpha() == ACTIVE, "precondition: a still player sees the active alpha")
      windowAlpha.peekInactive()
      assert(frame:GetAlpha() == INACTIVE, "peek dims at once")
      FakeClock.Set(101)
      windowAlpha.refreshWindowAlpha()
      assert(frame:GetAlpha() == INACTIVE, "the ticker keeps the peek")
      windowAlpha.refreshWindowAlpha(true)
      assert(frame:GetAlpha() == INACTIVE, "composer focus keeps the peek")
    end

    -- test_peek_shows_inactive_alpha_with_dim_while_moving_off
    do
      FakeClock.Set(100)
      local windowAlpha, frame = build(false)
      windowAlpha.peekInactive()
      assert(frame:GetAlpha() == INACTIVE, "peek ignores dim while moving")
    end

    -- test_peek_ends_after_peek_seconds
    do
      FakeClock.Set(100)
      local windowAlpha, frame = build(true)
      windowAlpha.peekInactive()
      FakeClock.Set(101.4)
      windowAlpha.refreshWindowAlpha()
      assert(frame:GetAlpha() == INACTIVE, "still peeking before 1.5 s")
      FakeClock.Set(101.6)
      windowAlpha.refreshWindowAlpha()
      assert(frame:GetAlpha() == ACTIVE, "normal alpha rules resume after 1.5 s")
    end

    -- test_peek_on_a_hidden_frame_does_not_error
    do
      local windowAlpha, frame = build(true)
      frame:Hide()
      local peeked, peekErr = pcall(windowAlpha.peekInactive)
      assert(peeked, peekErr)
    end

    -- test_opening_animation_hold_wins_over_peek
    do
      FakeClock.Set(100)
      local windowAlpha, frame = build(true)
      windowAlpha.setHeld(true)
      frame:SetAlpha(0)
      windowAlpha.peekInactive()
      assert(frame:GetAlpha() == 0, "the opening animation owns the alpha")
      windowAlpha.setHeld(false)
      windowAlpha.refreshWindowAlpha()
      assert(frame:GetAlpha() == INACTIVE, "released inside the peek: dimmed")
    end

    -- test_built_window_exposes_the_peek
    do
      FakeClock.Set(100)
      local factory = FakeUI.NewFactory()
      local savedUIParent = rawget(_G, "UIParent")
      local uiParent = factory.CreateFrame("Frame", "UIParent", nil)
      uiParent:SetSize(1920, 1080)
      _G.UIParent = uiParent
      local built, window = pcall(MessengerWindow.Create, factory, {
        title = "WhisperMessenger",
        contacts = {},
        settingsConfig = { dimWhenMoving = true, windowOpacityActive = ACTIVE, windowOpacityInactive = INACTIVE },
      })
      _G.UIParent = savedUIParent
      assert(built, window)
      assert(type(window.peekInactiveOpacity) == "function", "window exposes the opacity peek")
      window.peekInactiveOpacity()
      assert(window.frame:GetAlpha() == INACTIVE, "the chat window frame dims")
    end
  end)
  FakeClock.Uninstall()
  assert(ok, err)
end
