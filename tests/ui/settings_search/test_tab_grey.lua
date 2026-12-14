local FakeUI = require("tests.helpers.fake_ui")
local DisabledState = require("WhisperMessenger.UI.Helpers.DisabledState")
local TabGrey = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.TabGrey")

local function makeTabs(count, active)
  local factory = FakeUI.NewFactory()
  local tabs = {}
  for i = 1, count do
    tabs[i] = factory.CreateFrame("Button", nil, nil)
    tabs[i]._wmIsActiveTab = i == active
  end

  return tabs
end

local function test_current_index_is_the_active_tab()
  assert(TabGrey.CurrentIndex(makeTabs(3, 2)) == 2)
end

local function test_current_index_is_1_without_an_active_tab()
  assert(TabGrey.CurrentIndex(makeTabs(3, nil)) == 1)
end

local function test_active_index_is_nil_without_an_active_tab()
  assert(TabGrey.ActiveIndex(makeTabs(3, nil)) == nil)
  assert(TabGrey.ActiveIndex(makeTabs(3, 3)) == 3)
end

local function test_pick_target_keeps_a_current_page_with_a_match()
  assert(TabGrey.PickTarget({ 1, 0, 2 }, 3, 9) == 3)
end

local function test_pick_target_leaves_the_skipped_page_for_the_first_match()
  assert(TabGrey.PickTarget({ 0, 1, 0 }, 3, 3) == 2)
end

local function test_pick_target_stays_when_nothing_matches()
  assert(TabGrey.PickTarget({ 0, 0, 0 }, 2, 3) == 2)
end

local function test_apply_greys_tabs_without_a_count_and_restore_undoes_it()
  local tabs = makeTabs(3, 1)
  local grey = TabGrey.New(tabs)
  grey.apply({ 1 })
  assert(tabs[1]:GetAlpha() == 1)
  assert(tabs[2]:GetAlpha() == DisabledState.ALPHA and tabs[3]:GetAlpha() == DisabledState.ALPHA)
  grey.restore()
  assert(tabs[2]:GetAlpha() == 1 and tabs[3]:GetAlpha() == 1)
end

local function test_mark_ungreys_a_tab_that_gained_a_match()
  local tabs = makeTabs(2, 1)
  local grey = TabGrey.New(tabs)
  grey.apply({ 0, 0 })
  grey.mark(2, 1)
  assert(tabs[2]:GetAlpha() == 1)
  grey.mark(2, 0)
  assert(tabs[2]:GetAlpha() == DisabledState.ALPHA)
  grey.mark(5, 0)
end

return function()
  test_current_index_is_the_active_tab()
  test_current_index_is_1_without_an_active_tab()
  test_active_index_is_nil_without_an_active_tab()
  test_pick_target_keeps_a_current_page_with_a_match()
  test_pick_target_leaves_the_skipped_page_for_the_first_match()
  test_pick_target_stays_when_nothing_matches()
  test_apply_greys_tabs_without_a_count_and_restore_undoes_it()
  test_mark_ungreys_a_tab_that_gained_a_match()
end
