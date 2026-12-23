local CompactRuntime = require("tests.helpers.compact_runtime")
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local TemplateFactory = require("tests.helpers.template_factory")
local ChromeBuilder = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

-- The "New" label on the messenger's gear button.

local SCALE = 0.8
-- The fake label's text is 21 px wide: 8.4 on screen to its middle.
local BESIDE_X = -(4 + 8.4) / SCALE
local ON_TOP_Y = -2 / SCALE
local FEATURES = {
  { id = "a", page = "behavior" },
  { id = "b", page = "chats" },
}

local function sideFree()
  return false
end

-- A label on a bare button.
local function attach(factory, isSideTaken, settings)
  Tracker.Configure(settings or {}, false, FEATURES)
  NewFeatureLabels.Reset()
  local gear = factory.CreateFrame("Button", nil, nil)
  gear:SetSize(24, 24)
  return NewFeatureLabels.AttachGear(factory, gear, isSideTaken), gear
end

local function assertSpot(label, gear, expected, context)
  assert(label:GetNumPoints() == 1, context .. ": one anchor")
  local point, region, framePoint, x, y = label:GetPoint(1)
  assert(point == "CENTER" and region == gear, context .. ": its center hangs on the gear")
  assert(framePoint == expected, context .. ": expected " .. expected .. ", got " .. tostring(framePoint))
  local expectedX, expectedY = 0, ON_TOP_Y
  if expected == "LEFT" then
    expectedX, expectedY = BESIDE_X, 0
  end
  assert(math.abs(x - expectedX) < 0.001 and math.abs(y - expectedY) < 0.001, context .. ": at " .. x .. ", " .. y)
end

-- body(chrome, label) on the real title bar.
local function withTitleBar(compactLayout, body)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(1920, 1080)
  local chrome = ChromeBuilder.Build(factory, parent, {}, { compactLayout = compactLayout })
  Tracker.Configure({}, false, FEATURES)
  NewFeatureLabels.Reset()
  body(chrome, NewFeatureLabels.AttachGear(factory, chrome.optionsButton, chrome.isGearSideTaken))
end

return function()
  -- test_the_gear_label_stays_until_the_last_page_opens
  do
    local label = attach(FakeUI.NewFactory(), sideFree)
    assert(label:IsShown(), "shown while something is unseen")
    NewFeatureLabels.OpenPage("general")
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage(nil)
    assert(label:IsShown(), "chats is left")
    NewFeatureLabels.OpenPage("chats")
    assert(not label:IsShown(), "every page was opened")
  end

  -- test_the_label_belongs_to_the_gear_and_takes_no_mouse
  do
    local label, gear = attach(FakeUI.NewFactory(), sideFree)
    assert(NewFeatureRig.IsLabel(label), "Blizzard's own label")
    assert(label:GetScale() == SCALE, "drawn at Blizzard's own scale")
    assert(label:GetParent() == gear, "the gear owns it")
    assert(not label.mouseEnabled, "clicks reach what is under it")
  end

  -- test_nothing_unseen_makes_no_gear_label
  do
    local label, gear = attach(FakeUI.NewFactory(), sideFree, { seenNewFeatures = { a = true, b = true } })
    assert(label == nil, "no label")
    assert(#{ gear:GetChildren() } == 0, "and no frame")
    NewFeatureLabels.PlaceGear()
  end

  -- test_a_client_without_the_template_has_no_gear_label
  do
    local label = attach(TemplateFactory.missing(FakeUI.NewFactory(), "NewFeatureLabelTemplate"), sideFree)
    assert(label == nil, "no label")
    NewFeatureLabels.PlaceGear()
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage("chats")
    assert(not Tracker.HasUnseen(), "the pages still count as seen")
  end

  -- test_reset_forgets_the_gear_label
  do
    local label = attach(FakeUI.NewFactory(), sideFree)
    NewFeatureLabels.Reset()
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage("chats")
    assert(label:IsShown(), "a forgotten label is left alone")
  end

  -- test_the_label_moves_on_top_while_a_button_is_beside_the_gear
  do
    local taken = false
    local label, gear = attach(FakeUI.NewFactory(), function()
      return taken
    end)
    assertSpot(label, gear, "LEFT", "free")
    taken = true
    NewFeatureLabels.PlaceGear()
    assertSpot(label, gear, "TOP", "taken")
    taken = false
    NewFeatureLabels.PlaceGear()
    assertSpot(label, gear, "LEFT", "free again")
  end

  -- test_back_for_an_addon_panel_takes_the_side
  withTitleBar(false, function(chrome, label)
    chrome.setDeleteAllShown(true)
    assertSpot(label, chrome.optionsButton, "LEFT", "delete all is far left in the regular layout")
    chrome.setBackVisible(true)
    assertSpot(label, chrome.optionsButton, "TOP", "addon panel open")
    chrome.setBackVisible(false)
    assertSpot(label, chrome.optionsButton, "LEFT", "addon panel closed")
  end)

  -- test_delete_all_takes_the_side_in_the_compact_layout
  withTitleBar(true, function(chrome, label)
    assertSpot(label, chrome.optionsButton, "LEFT", "nothing to delete")
    chrome.setDeleteAllShown(true)
    assertSpot(label, chrome.optionsButton, "TOP", "delete all shows")
    chrome.setCompactChatView(true)
    assertSpot(label, chrome.optionsButton, "LEFT", "in a chat, back is far left")
    chrome.setBackVisible(true)
    assertSpot(label, chrome.optionsButton, "LEFT", "also with a panel open there")
    chrome.setCompactChatView(false)
    assertSpot(label, chrome.optionsButton, "TOP", "back returns beside the gear")
  end)

  -- test_the_real_gear_carries_the_label_until_all_four_pages_were_opened
  NewFeatureRig.UseFirstFeatures()
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    runtime.toggle()
    local window = runtime.window
    local label = NewFeatureRig.LabelsBelow(window.optionsButton)[1]
    assert(label and label:IsShown(), "at login")
    assertSpot(label, window.optionsButton, "LEFT", "regular layout")
    window.setOptionsVisible(true)
    assert(label:IsShown(), "General has nothing new")
    for _, name in ipairs({ "appearanceTab", "behaviorTab", "chatsTab" }) do
      FindUI.click(window[name])
      assert(label:IsShown(), "still there after " .. name)
    end
    FindUI.click(window.notificationsTab)
    assert(not label:IsShown(), "gone after the fourth page")
  end)

  -- test_a_compact_list_with_chats_to_delete_has_the_label_on_top
  CompactRuntime.Run({}, function(runtime)
    runtime.toggle()
    local gear = runtime.window.optionsButton
    assert(runtime.window.deleteAllButton:IsShown(), "precondition: there are chats to delete")
    assertSpot(NewFeatureRig.LabelsBelow(gear)[1], gear, "TOP", "compact list")
  end)
end
