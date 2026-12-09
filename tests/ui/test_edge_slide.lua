local FakeUI = require("tests.helpers.fake_ui")
local CompactSlideClock = require("tests.helpers.compact_slide_clock")
local GrowRig = require("tests.helpers.grow_rig")
local Theme = require("WhisperMessenger.UI.Theme")
local EdgeSlide = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.EdgeSlide")

local WIDTH = 360

-- A hidden window at sideName ("left", "right" or nil) with the Window
-- animation setting animationOn (default on). case.side and case.on change live.
local function build(sideName, animationOn)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:Show()
  local frame = factory.CreateFrame("Frame", "Window", parent)
  frame:SetWidth(WIDTH)
  frame:SetClampedToScreen(true)
  local case = { frame = frame, side = sideName, on = animationOn ~= false }
  case.slide = EdgeSlide.Create({
    factory = factory,
    frame = frame,
    theme = Theme,
    side = function()
      return case.side
    end,
    isOn = function()
      return case.on
    end,
  })
  return case
end

-- The x of the window's top point.
local function x(case)
  return case.frame.points[1][4]
end

local function ticking(case)
  local clock = case.slide.clock
  return clock.scripts ~= nil and clock.scripts.OnUpdate ~= nil
end

local function tick(case, frames)
  for _ = 1, frames do
    case.slide.clock.scripts.OnUpdate(case.slide.clock, 1 / 60)
  end
end

local function finish(case)
  CompactSlideClock.Finish(case.slide.clock)
end

local function opened(sideName)
  local case = build(sideName)
  case.frame:Show()
  finish(case)
  return case
end

return function()
  -- test_open_at_the_left_edge_starts_fully_past_the_edge
  do
    local case = build("left")
    case.frame:Show()
    assert(x(case) == -WIDTH, "starts one width past the left edge, got " .. tostring(x(case)))
    assert(ticking(case), "glides")
    assert(case.frame.clamped == false, "the clamp is off while sliding")
  end

  -- test_open_at_the_right_edge_starts_past_the_right_edge
  do
    local case = build("right")
    case.frame:Show()
    assert(x(case) == WIDTH, "starts one width past the right edge, got " .. tostring(x(case)))
  end

  -- test_open_glides_in_and_rests_at_the_edge
  do
    local case = build("left")
    case.frame:Show()
    tick(case, 3)
    local mid = x(case)
    assert(mid > -WIDTH and mid < 0, "moving in, got " .. mid)
    finish(case)
    assert(x(case) == 0, "rests flush, got " .. x(case))
    assert(case.frame.clamped == true, "clamped again at rest")
  end

  -- test_open_slide_takes_the_compact_slide_time
  do
    local case = build("left")
    case.frame:Show()
    local frames = math.ceil(Theme.LAYOUT.COMPACT_SLIDE_SECONDS * 60)
    tick(case, frames - 2)
    assert(ticking(case), "still sliding just before the compact slide time")
    tick(case, 3)
    assert(not ticking(case), "done at the compact slide time")
  end

  -- test_hide_glides_out_then_hides
  do
    local case = opened("left")
    case.slide.hide()
    assert(case.frame:IsShown(), "still shown while sliding out")
    assert(case.slide.isHiding(), "hiding")
    tick(case, 3)
    local mid = x(case)
    assert(mid < 0 and mid > -WIDTH, "moving out, got " .. mid)
    finish(case)
    assert(not case.frame:IsShown(), "hidden once out")
    assert(not case.slide.isHiding(), "done hiding")
    assert(case.frame.clamped == true, "clamped again")
  end

  -- test_second_hide_during_the_slide_out_hides_at_once
  do
    local case = opened("left")
    case.slide.hide()
    tick(case, 3)
    case.slide.hide()
    assert(not case.frame:IsShown(), "a second close (ESC again) does not wait for the slide")
    assert(not ticking(case) and case.slide.isHiding() == false, "slide stopped")
  end

  -- test_hide_takes_keyboard_focus_from_a_box_in_the_window
  do
    local case = opened("left")
    -- Nested like the composer: box -> pane -> window.
    local pane = {}
    function pane.GetParent()
      return case.frame
    end
    local box = { cleared = 0 }
    function box.GetParent()
      return pane
    end
    function box.ClearFocus()
      box.cleared = box.cleared + 1
    end
    local saved = rawget(_G, "GetCurrentKeyBoardFocus")
    rawset(_G, "GetCurrentKeyBoardFocus", function()
      return box
    end)
    case.slide.hide()
    rawset(_G, "GetCurrentKeyBoardFocus", saved)
    assert(box.cleared == 1, "typing after a close must not land in the sliding window")
  end

  -- test_hide_never_touches_a_forbidden_focus
  do
    local case = opened("left")
    local box = { cleared = 0 }
    function box.IsForbidden()
      return true
    end
    function box.GetParent()
      error("addon code touched a forbidden frame")
    end
    function box.ClearFocus()
      box.cleared = box.cleared + 1
    end
    local saved = rawget(_G, "GetCurrentKeyBoardFocus")
    rawset(_G, "GetCurrentKeyBoardFocus", function()
      return box
    end)
    case.slide.hide()
    rawset(_G, "GetCurrentKeyBoardFocus", saved)
    assert(box.cleared == 0 and case.slide.isHiding(), "skipped, and the slide still runs")
  end

  -- test_hide_leaves_focus_outside_the_window_alone
  do
    local case = opened("left")
    local box = { cleared = 0 }
    function box.GetParent()
      return nil
    end
    function box.ClearFocus()
      box.cleared = box.cleared + 1
    end
    local saved = rawget(_G, "GetCurrentKeyBoardFocus")
    rawset(_G, "GetCurrentKeyBoardFocus", function()
      return box
    end)
    case.slide.hide()
    rawset(_G, "GetCurrentKeyBoardFocus", saved)
    assert(box.cleared == 0, "the game's chat box keeps its focus")
  end

  -- test_cancel_hide_glides_back_from_where_it_is
  do
    local case = opened("left")
    case.slide.hide()
    tick(case, 4)
    local out = x(case)
    case.slide.cancelHide()
    assert(not case.slide.isHiding(), "no longer hiding")
    tick(case, 1)
    assert(x(case) > out, "turns back in, got " .. x(case) .. " from " .. out)
    finish(case)
    assert(case.frame:IsShown() and x(case) == 0, "open and flush")
  end

  -- test_cancel_hide_when_not_hiding_does_nothing
  do
    local case = opened("left")
    case.slide.cancelHide()
    assert(not ticking(case) and x(case) == 0, "nothing moves")
  end

  -- test_hide_while_opening_turns_back_out
  do
    local case = build("left")
    case.frame:Show()
    tick(case, 4)
    local inward = x(case)
    case.slide.hide()
    tick(case, 1)
    assert(x(case) < inward, "turns back out")
    finish(case)
    assert(not case.frame:IsShown(), "hidden")
  end

  -- test_animation_off_shows_and_hides_at_once
  do
    local case = build("left", false)
    case.frame:Show()
    assert(case.slide.offset("left") == 0 and not ticking(case), "flush at once")
    case.slide.hide()
    assert(not case.frame:IsShown() and not ticking(case), "hidden at once")
  end

  -- test_off_the_edge_hide_is_a_plain_hide
  do
    local case = build(nil)
    case.frame:Show()
    assert(case.frame.points == nil and not ticking(case), "nothing placed")
    case.slide.hide()
    assert(not case.frame:IsShown(), "hidden at once")
  end

  -- test_other_hides_are_instant_and_stop_the_slide
  do
    local case = build("left")
    case.frame:Show()
    tick(case, 2)
    case.frame:Hide()
    assert(not ticking(case) and case.frame.clamped == true, "stopped, clamped")
    case.on = false
    case.frame:Show()
    assert(case.slide.offset("left") == 0 and not ticking(case), "the next instant open is flush")
  end

  -- test_finish_mid_close_snaps_and_hides
  do
    local case = opened("left")
    case.slide.hide()
    tick(case, 2)
    case.side = nil
    case.slide.finish()
    assert(not case.frame:IsShown() and not ticking(case), "hidden, no clock")
    assert(case.frame.clamped == true, "clamped again")
  end

  -- test_finish_mid_open_snaps_flush
  do
    local case = build("left")
    case.frame:Show()
    tick(case, 2)
    case.slide.finish()
    assert(x(case) == 0 and not ticking(case) and case.frame:IsShown(), "open and flush")
  end

  -- test_offset_follows_the_slide_for_a_re_placement
  do
    local case = build("left")
    case.frame:Show()
    tick(case, 3)
    assert(case.slide.offset("left") == x(case), "re-placing keeps the slide's spot")
    case.frame:SetWidth(WIDTH * 2)
    assert(case.slide.offset("left") == x(case) * 2, "a wider window keeps the same share past the edge")
  end

  -- test_alt_z_does_not_replay_the_slide
  do
    local case = opened("left")
    GrowRig.parentHides(case.frame)
    for _, hook in ipairs(case.frame._hookScripts.OnShow) do
      hook(case.frame)
    end
    assert(not ticking(case) and x(case) == 0, "no slide on Alt+Z")
  end
end
