-- The compact window at a screen edge slides in and out itself, the way the
-- list and chat slide: the real window moves, no grow panel, no fade.
local CompactWindow = require("tests.helpers.compact_window")
local EdgeSlideRig = require("tests.helpers.edge_slide_rig")
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local GrowRig = require("tests.helpers.grow_rig")

local x = EdgeSlideRig.x

local function build(edgeSide, extra)
  extra = extra or {}
  local config = { showGroupChats = true, screenEdge = edgeSide }
  extra.settingsConfig = config
  local case = CompactWindow.Build(extra)
  case.config = config
  CompactWindow.Lay(case)
  case.frame = case.window.frame
  case.width = case.frame:GetWidth()
  return case
end

local function opened(edgeSide)
  local case = build(edgeSide)
  case.frame:Show()
  EdgeSlideRig.finish(case)
  return case
end

local function animationOff()
  return {
    isGrowAnimationOn = function()
      return false
    end,
  }
end

return function()
  -- test_open_slides_the_real_window_in_from_past_the_edge
  do
    local case = build("left")
    assert(case.width > 0, "the window has a width")
    case.frame:Show()
    assert(x(case) == -case.width, "starts one width past the edge, got " .. tostring(x(case)))
    assert(EdgeSlideRig.running(case), "slides")
    assert(not GrowRig.running(CompactWindow.Panel(case)), "no grow panel")
    assert(case.frame:GetAlpha() ~= 0, "no fade")
    EdgeSlideRig.finish(case)
    assert(x(case) == 0, "flush once in")
  end

  -- test_right_edge_slides_in_from_the_right
  do
    local case = build("right")
    case.frame:Show()
    assert(x(case) == case.width, "starts past the right edge")
  end

  -- test_own_close_slides_out_then_hides
  do
    local case = opened("left")
    case.window.hideAnimated()
    assert(case.frame:IsShown() and case.window.isHiding(), "still shown while sliding out")
    assert(not GrowRig.running(CompactWindow.Panel(case)), "no grow panel")
    EdgeSlideRig.tick(case, 3)
    assert(x(case) < 0 and x(case) > -case.width, "moving out")
    EdgeSlideRig.finish(case)
    assert(not case.frame:IsShown() and not case.window.isHiding(), "hidden once out")
  end

  -- test_show_during_the_close_turns_back_in
  do
    local case = opened("left")
    case.window.hideAnimated()
    EdgeSlideRig.tick(case, 4)
    local out = x(case)
    case.window.cancelHide()
    EdgeSlideRig.tick(case, 1)
    assert(x(case) > out, "turns back in")
    EdgeSlideRig.finish(case)
    assert(case.frame:IsShown() and x(case) == 0, "open and flush")
  end

  -- test_escape_key_slides_the_window_out
  do
    local savedCreateFrame = rawget(_G, "CreateFrame")
    rawset(_G, "CreateFrame", FakeUI.NewFactory().CreateFrame)
    local ok, err = pcall(function()
      local case = opened("left")
      local button = FindUI.find(case.frame, function(node)
        return node.GetName ~= nil and node:GetName() == "WhisperMessengerEscapeButton"
      end)
      assert(button, "the ESC button exists")
      button:GetScript("OnClick")(button, "LeftButton", true)
      assert(case.frame:IsShown() and case.window.isHiding(), "ESC slides the window out")
      EdgeSlideRig.finish(case)
      assert(not case.frame:IsShown(), "then hides it")
    end)
    rawset(_G, "CreateFrame", savedCreateFrame)
    assert(ok, err)
  end

  -- test_a_plain_hide_is_instant
  do
    local case = opened("left")
    case.frame:Hide()
    assert(not case.frame:IsShown() and not EdgeSlideRig.running(case), "hidden at once")
  end

  -- test_animation_off_opens_and_closes_at_once
  do
    local case = build("left", animationOff())
    case.frame:Show()
    assert(x(case) == 0 and not EdgeSlideRig.running(case), "flush at once")
    assert(not GrowRig.running(CompactWindow.Panel(case)), "no grow panel")
    case.window.hideAnimated()
    assert(not case.frame:IsShown(), "hidden at once")
  end

  -- test_off_the_edge_own_close_is_a_plain_hide
  do
    local case = build("off")
    case.frame:Show()
    case.window.hideAnimated()
    assert(not case.frame:IsShown() and not EdgeSlideRig.running(case), "hidden at once")
  end

  -- test_a_resize_mid_slide_keeps_the_slide_going
  do
    local case = build("left")
    case.frame:Show()
    EdgeSlideRig.tick(case, 3)
    local before = x(case)
    case.window.setScale(1)
    assert(x(case) == before, "re-placed where the slide has it, got " .. x(case) .. " want " .. before)
    assert(EdgeSlideRig.running(case), "still sliding")
    EdgeSlideRig.finish(case)
    assert(x(case) == 0, "flush")
  end

  -- test_leaving_the_edge_mid_close_hides_at_once
  do
    local case = opened("left")
    case.window.hideAnimated()
    EdgeSlideRig.tick(case, 3)
    case.config.screenEdge = "off"
    case.window.applyScreenEdge({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 50, y = 700 })
    assert(not case.frame:IsShown() and not EdgeSlideRig.running(case), "hidden, no slide")
    assert(case.frame:IsMovable(), "off the edge")
  end

  -- test_leaving_the_edge_mid_open_snaps_to_the_saved_spot
  do
    local case = build("left")
    case.frame:Show()
    EdgeSlideRig.tick(case, 3)
    case.config.screenEdge = "off"
    case.window.applyScreenEdge({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 50, y = 700 })
    assert(case.frame:IsShown() and not EdgeSlideRig.running(case), "open, no slide")
    local _, _, _, px, py = case.frame:GetPoint()
    assert(px == 50 and py == 700, "at the saved spot, got " .. tostring(px) .. "," .. tostring(py))
  end
end
