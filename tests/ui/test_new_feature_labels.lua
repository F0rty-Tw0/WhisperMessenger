local FakeUI = require("tests.helpers.fake_ui")
local SearchFixture = require("tests.helpers.settings_search_fixture")
local TemplateFactory = require("tests.helpers.template_factory")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")

local TEMPLATE = "NewFeatureLabelTemplate"
local FEATURES = {
  { id = "a", page = "behavior" },
  { id = "b", page = "behavior" },
  { id = "c", page = "chats" },
}

local function newRow(factory, text)
  local row = factory.CreateFrame("Frame", nil, nil)
  row:SetSize(350, 24)
  local label = row:CreateFontString(nil, "OVERLAY")
  label:SetText(text)
  return { row = row, label = label }
end

local function newTab(factory, text)
  local tab = factory.CreateFrame("Button", nil, nil)
  tab:SetSize(188, 24)
  tab.label = tab:CreateFontString(nil, "OVERLAY")
  tab.label:SetText(text)
  return tab
end

-- Two pages, three rows, nothing seen; _G.C_Timer is `timer` meanwhile.
-- body(world): settings, factory, the labels of rows a, b, c and of both tabs.
local function withLabels(timer, body)
  local savedTimer = rawget(_G, "C_Timer")
  rawset(_G, "C_Timer", timer)
  local ok, err = pcall(function()
    local factory = FakeUI.NewFactory()
    local world = { settings = {}, factory = factory }
    Tracker.Configure(world.settings, false, FEATURES)
    NewFeatureLabels.Reset()
    world.behaviorTab = NewFeatureLabels.AttachTab(factory, newTab(factory, "Behavior"), "behavior")
    world.chatsTab = NewFeatureLabels.AttachTab(factory, newTab(factory, "Chats"), "chats")
    for _, feature in ipairs(FEATURES) do
      world[feature.id] = NewFeatureLabels.AttachRow(factory, newRow(factory, "Name"), feature.id)
    end
    body(world)
  end)
  rawset(_G, "C_Timer", savedTimer)
  assert(ok, err)
end

local function assertShown(world, expected, context)
  for _, key in ipairs({ "behaviorTab", "chatsTab", "a", "b", "c" }) do
    local shown = expected[key] == true
    assert(world[key]:IsShown() == shown, context .. ": " .. key .. " should be " .. (shown and "shown" or "hidden"))
  end
end

local function isSeen(world, id)
  return world.settings.seenNewFeatures[id] == true
end

return function()
  -- test_before_a_page_opens_only_the_tabs_show_a_label
  withLabels(nil, function(world)
    assertShown(world, { behaviorTab = true, chatsTab = true }, "no page open")
    assert(not isSeen(world, "a"), "attaching a label sees nothing")
  end)

  -- test_opening_a_page_shows_its_rows_and_saves_them_as_seen
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    assert(isSeen(world, "a") and isSeen(world, "b"), "both features of the page are seen")
    assert(not isSeen(world, "c"), "another page's feature is not")
    assertShown(world, { chatsTab = true, a = true, b = true }, "behavior open")
  end)

  -- test_opening_the_same_page_again_keeps_its_row_labels
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage("behavior")
    assertShown(world, { chatsTab = true, a = true, b = true }, "behavior opened twice")
  end)

  -- test_opening_another_page_hides_the_first_pages_rows
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage("chats")
    assertShown(world, { c = true }, "chats after behavior")
  end)

  -- test_opening_no_page_hides_the_open_rows
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.OpenPage(nil)
    assertShown(world, { chatsTab = true }, "no page after behavior")
  end)

  -- test_a_closed_page_shows_no_row_label_again
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.ClosePage()
    assertShown(world, { chatsTab = true }, "closed")
    NewFeatureLabels.OpenPage("behavior")
    assertShown(world, { chatsTab = true }, "opened again")
  end)

  -- test_only_the_last_page_selected_in_a_frame_opens
  local timer = SearchFixture.QueuedTimer()
  withLabels(timer, function(world)
    NewFeatureLabels.SelectPage("behavior")
    NewFeatureLabels.SelectPage(nil)
    timer.Flush()
    assert(not isSeen(world, "a"), "the page in between was never seen")
    assertShown(world, { behaviorTab = true, chatsTab = true }, "behavior then no page")
  end)

  -- test_a_selected_page_opens_when_the_frame_ends
  withLabels(timer, function(world)
    NewFeatureLabels.SelectPage("behavior")
    assert(not isSeen(world, "a"), "not before the frame ends")
    timer.Flush()
    assertShown(world, { chatsTab = true, a = true, b = true }, "after the frame")
  end)

  -- test_closing_drops_a_waiting_page
  withLabels(timer, function(world)
    NewFeatureLabels.SelectPage("behavior")
    NewFeatureLabels.ClosePage()
    timer.Flush()
    assert(not isSeen(world, "a"), "a page closed within the frame was never seen")
  end)

  -- test_without_a_timer_a_selected_page_opens_at_once
  withLabels(nil, function(world)
    NewFeatureLabels.SelectPage("behavior")
    assert(isSeen(world, "a") and world.a:IsShown(), "opened at once")
  end)

  -- test_nothing_unseen_makes_no_label
  do
    local factory = FakeUI.NewFactory()
    Tracker.Configure({ seenNewFeatures = { a = true, c = true } }, false, FEATURES)
    NewFeatureLabels.Reset()
    for _, id in ipairs({ "a", "zzz" }) do
      local control = newRow(factory, "Name")
      assert(NewFeatureLabels.AttachRow(factory, control, id) == nil, id .. " gets no label")
      assert(#{ control.row:GetChildren() } == 0, id .. " creates no frame")
    end
    local tab = newTab(factory, "Chats")
    assert(NewFeatureLabels.AttachTab(factory, tab, "chats") == nil, "a fully seen page gets no label")
    assert(#{ tab:GetChildren() } == 0, "and creates no frame")
    assert(tab._wmSettingsPage == "chats", "the tab still knows its page")
  end

  -- test_a_client_without_the_template_goes_without_labels
  do
    local factory = TemplateFactory.missing(FakeUI.NewFactory(), TEMPLATE)
    local settings = {}
    Tracker.Configure(settings, false, FEATURES)
    NewFeatureLabels.Reset()
    assert(NewFeatureLabels.AttachRow(factory, newRow(factory, "Name"), "a") == nil, "no row label")
    assert(NewFeatureLabels.AttachTab(factory, newTab(factory, "Behavior"), "behavior") == nil, "no tab label")
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.Refresh()
    assert(settings.seenNewFeatures.a, "the page still counts as seen")
  end

  -- test_a_label_belongs_to_its_row_or_tab_and_takes_no_mouse
  do
    local factory = FakeUI.NewFactory()
    Tracker.Configure({}, false, FEATURES)
    NewFeatureLabels.Reset()
    local control, tab = newRow(factory, "Name"), newTab(factory, "Behavior")
    local rowLabel = NewFeatureLabels.AttachRow(factory, control, "a")
    local tabLabel = NewFeatureLabels.AttachTab(factory, tab, "behavior")
    assert(rowLabel.template == TEMPLATE and tabLabel.template == TEMPLATE, "Blizzard's own label")
    assert(rowLabel:GetParent() == control.row, "the row owns its label")
    assert(tabLabel:GetParent() == tab, "the tab owns its label")
    assert(not rowLabel.mouseEnabled and not tabLabel.mouseEnabled, "clicks reach what is under the label")
  end

  -- test_reset_forgets_labels_and_the_open_page
  withLabels(nil, function(world)
    NewFeatureLabels.OpenPage("behavior")
    NewFeatureLabels.Reset()
    NewFeatureLabels.OpenPage("chats")
    assert(not world.c:IsShown(), "a forgotten label is left alone")
  end)
end
