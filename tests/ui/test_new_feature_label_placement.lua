local FakeUI = require("tests.helpers.fake_ui")
local NavItem = require("WhisperMessenger.UI.Helpers.NavItem")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")

-- The fake label's text is 21 px wide: 16.8 on screen, 8.4 to its middle.
local SCALE = 0.8
local HALF_TEXT = 8.4
-- 7 px per character.
local NAME = "Ten chars."
local LONG_NAME = "Twenty characters..."
local BEFORE_NAME = -(4 + HALF_TEXT) / SCALE

local function newLabelledRow(rowWidth, labelRoom)
  local factory = FakeUI.NewFactory()
  Tracker.Configure({}, false, { { id = "a", page = "behavior" } })
  NewFeatureLabels.Reset()
  local row = factory.CreateFrame("Frame", nil, nil)
  row:SetSize(rowWidth, 24)
  local name = row:CreateFontString(nil, "OVERLAY")
  name:SetText(NAME)
  local control = { row = row, label = name, labelRoom = labelRoom }
  return NewFeatureLabels.AttachRow(factory, control, "a"), name
end

local function newLabelledTab(text, icon)
  local factory = FakeUI.NewFactory()
  Tracker.Configure({}, false, { { id = "a", page = "behavior" } })
  NewFeatureLabels.Reset()
  local tab = factory.CreateFrame("Button", nil, nil)
  tab:SetSize(188, 24)
  tab.nav = NavItem.Attach(tab, icon)
  tab.label = tab:CreateFontString(nil, "OVERLAY")
  tab.label:SetText(text)
  return NewFeatureLabels.AttachTab(factory, tab, "behavior"), tab
end

local function assertCenter(label, relativeTo, relativePoint, x, y, context)
  assert(label:GetNumPoints() == 1, context .. ": one anchor, got " .. label:GetNumPoints())
  local point, frame, framePoint, offsetX, offsetY = label:GetPoint(1)
  assert(point == "CENTER" and frame == relativeTo, context .. ": anchored by its center to the right region")
  assert(framePoint == relativePoint, context .. ": expected " .. relativePoint .. ", got " .. tostring(framePoint))
  assert(math.abs(offsetX - x) < 0.001, context .. ": x expected " .. x .. ", got " .. offsetX)
  assert(math.abs(offsetY - y) < 0.001, context .. ": y expected " .. y .. ", got " .. offsetY)
end

local function room(width)
  return function()
    return width
  end
end

return function()
  local afterName = (70 + 6 + HALF_TEXT) / SCALE

  -- test_a_label_with_room_sits_after_the_name
  do
    local label, name = newLabelledRow(400, room(350))
    assert(label:GetScale() == SCALE, "drawn at Blizzard's own scale")
    assertCenter(label, name, "LEFT", afterName, 0, "room 350")
  end

  -- test_an_exact_fit_still_sits_after_the_name
  do
    local label, name = newLabelledRow(400, room(92.8))
    assertCenter(label, name, "LEFT", afterName, 0, "room 92.8")
  end

  -- test_a_label_without_room_sits_before_the_name
  do
    local label, name = newLabelledRow(400, room(92.7))
    assertCenter(label, name, "LEFT", BEFORE_NAME, 0, "room 92.7")
  end

  -- test_a_control_that_names_no_room_has_its_whole_row
  do
    local label, name = newLabelledRow(93)
    assertCenter(label, name, "LEFT", afterName, 0, "row 93")
    label, name = newLabelledRow(92)
    assertCenter(label, name, "LEFT", BEFORE_NAME, 0, "row 92")
  end

  -- test_refresh_follows_a_longer_name
  do
    local label, name = newLabelledRow(350)
    name:SetText(LONG_NAME)
    NewFeatureLabels.Refresh()
    assertCenter(label, name, "LEFT", (140 + 6 + HALF_TEXT) / SCALE, 0, "longer name")
  end

  -- test_opening_the_page_places_its_labels_again
  do
    local label, name = newLabelledRow(350)
    name:SetText(LONG_NAME)
    NewFeatureLabels.OpenPage("behavior")
    assertCenter(label, name, "LEFT", (140 + 6 + HALF_TEXT) / SCALE, 0, "page opened")
  end

  -- test_a_name_cut_short_by_its_row_is_measured_whole
  do
    local label, name = newLabelledRow(120)
    name.GetStringWidth = room(20)
    name:SetText(LONG_NAME)
    NewFeatureLabels.Refresh()
    assertCenter(label, name, "LEFT", BEFORE_NAME, 0, "cut name")
    name.GetUnboundedStringWidth = nil
    NewFeatureLabels.Refresh()
    assertCenter(label, name, "LEFT", (20 + 6 + HALF_TEXT) / SCALE, 0, "client without the unbounded width")
  end

  -- test_a_tab_label_sits_at_the_right_edge
  do
    local label, tab = newLabelledTab("Chats", "icon")
    assert(label:GetScale() == SCALE, "drawn at Blizzard's own scale")
    assertCenter(label, tab, "RIGHT", BEFORE_NAME, 0, "short tab name")
  end

  -- test_a_long_tab_name_moves_the_label_to_the_corner
  do
    -- Text right edge 188 - 4 = 184, left edge 167.2; the icon tab's name starts at 36.
    local label, tab = newLabelledTab(string.rep("x", 17), "icon")
    assertCenter(label, tab, "RIGHT", BEFORE_NAME, 0, "12.2 px left after the name")
    label, tab = newLabelledTab(string.rep("x", 18), "icon")
    assertCenter(label, tab, "TOPRIGHT", 0, -2 / SCALE, "5.2 px left after the name")
  end

  -- test_a_tab_without_an_icon_has_more_room
  do
    -- Its name starts at 12.
    local label, tab = newLabelledTab(string.rep("x", 21))
    assertCenter(label, tab, "RIGHT", BEFORE_NAME, 0, "8.2 px left after the name")
    tab.label:SetText(string.rep("x", 22))
    NewFeatureLabels.Refresh()
    assertCenter(label, tab, "TOPRIGHT", 0, -2 / SCALE, "1.2 px left after the name")
  end
end
