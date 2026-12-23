local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local SearchFixture = require("tests.helpers.settings_search_fixture")
local Localization = require("WhisperMessenger.Locale.Localization")
local NewFeatures = require("WhisperMessenger.Core.NewFeatures")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

-- The "New" labels in the real settings window.

local APPEARANCE, BEHAVIOR, CHATS = 2, 3, 5
local LAST_SEARCHED_PAGE = 8
local FEATURE_IDS = { "unreadCounts", "lockWindowPosition", "badgeColor", "nearby" }
local LABELLED_TABS = { "appearanceTab", "behaviorTab", "chatsTab", "notificationsTab" }
local PLAIN_TABS = { "generalTab", "whispersTab", "filtersTab", "iconsTab", "whatsNewTab" }
-- The page names an entry in Core/NewFeatures.lua can use.
local TAB_PAGES = {
  generalTab = "general",
  appearanceTab = "appearance",
  behaviorTab = "behavior",
  whispersTab = "whispers",
  chatsTab = "chats",
  filtersTab = "filters",
  notificationsTab = "notifications",
  iconsTab = "icons",
}

-- body(window, runtime) on a fresh boot of an account that updated, in
-- `language` or English.
local function run(body, language)
  NewFeatureRig.UseFirstFeatures()
  CompactRuntime.Run({ compactLayout = false, interfaceLanguage = language or "enUS" }, function(runtime)
    runtime.toggle()
    body(runtime.window, runtime)
  end)
end

-- body(window, timer), with a C_Timer whose frames end on timer.Flush().
local function runQueued(body)
  local savedTimer = rawget(_G, "C_Timer")
  local timer = SearchFixture.QueuedTimer()
  local ok, err = pcall(run, function(window)
    rawset(_G, "C_Timer", timer)
    body(window, timer)
  end)
  rawset(_G, "C_Timer", savedTimer)
  assert(ok, err)
end

local function assertUnseen(ids, context)
  for _, id in ipairs(ids) do
    assert(Tracker.IsUnseen(id), context .. ": " .. id .. " is still unseen")
  end
end

local function tabLabel(tab)
  return NewFeatureRig.LabelsBelow(tab)[1]
end

local function rowLabel(window, page)
  return NewFeatureRig.LabelsBelow(window.settingsPanels[page])[1]
end

-- The fake UI starts every frame hidden, the game shown. The labels start
-- hidden in both.
local function showTree(node)
  for _, child in ipairs(node.children or {}) do
    if not NewFeatureRig.IsLabel(child) then
      child:Show()
      showTree(child)
    end
  end
end

-- Ends the search's frames one by one, showing the rows of each page it builds.
local function flushSearch(window, timer)
  local isShown = {}
  while #timer.queue > 0 do
    table.remove(timer.queue, 1)()
    for index = 1, LAST_SEARCHED_PAGE do
      local panel = window.settingsPanels[index]
      if panel and not isShown[index] then
        isShown[index] = true
        showTree(panel)
      end
    end
  end
end

return function()
  -- test_a_language_change_places_every_label_again
  -- First: a boot drops every language but its own for the rest of the file.
  run(function(window)
    window.setOptionsVisible(true)
    FindUI.click(window.appearanceTab)
    local label = rowLabel(window, APPEARANCE)
    local name, _, before = NewFeatureRig.Anchor(label)
    assert(before < 0, "precondition: the long Russian name leaves no room after it")
    local _, tabPoint = NewFeatureRig.Anchor(tabLabel(window.notificationsTab))
    assert(tabPoint == "TOPRIGHT", "precondition: nor does the Russian tab name")
    Localization.Configure({ language = "enUS" })
    window.refreshLanguage("enUS")
    assert(name:GetText() == "Unread Badge Colors", "precondition: the row is in English")
    local _, _, after = NewFeatureRig.Anchor(label)
    assert(after > 0, "the row label moves after the shorter name")
    _, tabPoint = NewFeatureRig.Anchor(tabLabel(window.notificationsTab))
    assert(tabPoint == "RIGHT", "the tab label moves back in line, got " .. tabPoint)
  end, "ruRU")

  -- test_only_the_tabs_of_pages_with_new_features_carry_a_label
  run(function(window)
    assertUnseen(FEATURE_IDS, "before settings open")
    for _, name in ipairs(LABELLED_TABS) do
      local label = tabLabel(window[name])
      assert(label and label:IsShown(), name .. " carries a label")
    end
    for _, name in ipairs(PLAIN_TABS) do
      assert(tabLabel(window[name]) == nil, name .. " carries none")
    end
  end)

  -- test_every_tab_names_the_page_it_opens
  run(function(window)
    for name, page in pairs(TAB_PAGES) do
      local actual = window[name]._wmSettingsPage
      assert(actual == page, name .. " opens " .. page .. ", got " .. tostring(actual))
    end
    assert(window.whatsNewTab._wmSettingsPage == nil, "What's New never has a label")
  end)

  -- test_building_the_window_opens_no_page
  -- General is selected while the window is built, before anyone can see it.
  NewFeatureRig.UseFirstFeatures()
  table.insert(NewFeatures, { id = "onGeneral", page = "general" })
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    runtime.toggle()
    assertUnseen({ "onGeneral" }, "settings never opened")
    runtime.window.setOptionsVisible(true)
    assert(not Tracker.IsUnseen("onGeneral"), "opening settings opens the page they show")
  end)

  -- test_a_new_window_starts_with_no_page_open
  -- The window before it was left on General.
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    assert(not Tracker.IsUnseen("onGeneral"), "General opens in the new window too")
  end)

  -- test_the_page_settings_open_on_needs_no_click
  runQueued(function(window, timer)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    window.setOptionsVisible(false)
    timer.Flush()
    assertUnseen(FEATURE_IDS, "closed within the frame")
    window.setOptionsVisible(true)
    timer.Flush()
    assert(not Tracker.IsUnseen("lockWindowPosition"), "the shown page counts as opened")
    assert(rowLabel(window, BEHAVIOR):IsShown(), "and its row label shows")
  end)

  -- test_clicking_a_tab_swaps_its_label_for_the_rows
  run(function(window)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    assert(not Tracker.IsUnseen("lockWindowPosition"), "the feature is seen")
    assert(not tabLabel(window.behaviorTab):IsShown(), "the tab label is gone")
    assert(rowLabel(window, BEHAVIOR):IsShown(), "the row label shows")
    assertUnseen({ "unreadCounts", "badgeColor", "nearby" }, "the other pages")
  end)

  -- test_whats_new_closes_the_open_page
  run(function(window)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    FindUI.click(window.whatsNewTab)
    assert(not rowLabel(window, BEHAVIOR):IsShown(), "What's New took its place")
  end)

  -- test_a_reopened_page_has_no_label
  run(function(window)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    window.setOptionsVisible(false)
    assert(not rowLabel(window, BEHAVIOR):IsShown(), "closing settings closes the page")
    window.setOptionsVisible(true)
    assert(window.behaviorTab._wmIsActiveTab, "precondition: settings reopen on Behavior")
    assert(not rowLabel(window, BEHAVIOR):IsShown(), "seen once is enough")
  end)

  -- test_the_whats_new_button_leaves_the_last_used_page_unseen
  runQueued(function(window, timer)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    window.setOptionsVisible(false)
    FindUI.click(window.patchNotesButton)
    timer.Flush()
    assert(window.whatsNewTab._wmIsActiveTab, "precondition: What's New is open")
    assertUnseen({ "lockWindowPosition" }, "Behavior was only passed through")
    assert(tabLabel(window.behaviorTab):IsShown(), "its tab keeps the label")
  end)

  -- test_a_search_sees_only_the_page_it_opens
  runQueued(function(window, timer)
    window.setOptionsVisible(true)
    timer.Flush()
    SearchFixture.Type({ input = window.settingsSearch.input }, "nearby")
    flushSearch(window, timer)
    assert(window.chatsTab._wmIsActiveTab, "precondition: the search opened Chats")
    assert(rowLabel(window, CHATS):IsShown(), "Nearby shows its label")
    assert(not Tracker.IsUnseen("nearby"), "and is seen")
    assert(rowLabel(window, BEHAVIOR), "precondition: the search built Behavior")
    assertUnseen({ "unreadCounts", "lockWindowPosition", "badgeColor" }, "pages only built")
  end)

  -- test_reset_to_defaults_brings_no_label_back
  run(function(window, runtime)
    window.setOptionsVisible(true)
    FindUI.click(window.behaviorTab)
    FindUI.click(window.generalTab)
    FindUI.click(window.behaviorTab)
    FindUI.click(FindUI.byLabel(window.settingsPanels[BEHAVIOR], "Reset to Defaults"))
    local seen = runtime.accountState.settings.seenNewFeatures
    assert(seen.lockWindowPosition == true, "the feature stays seen")
    assertUnseen({ "unreadCounts", "badgeColor", "nearby" }, "the other pages")
    assert(not rowLabel(window, BEHAVIOR):IsShown(), "no row label")
    assert(not tabLabel(window.behaviorTab):IsShown(), "no tab label")
  end)

  -- test_a_font_change_places_every_label_again
  run(function(window)
    window.setOptionsVisible(true)
    FindUI.click(window.appearanceTab)
    local panel = window.settingsPanels[APPEARANCE]
    local label = rowLabel(window, APPEARANCE)
    local _, _, before = NewFeatureRig.Anchor(label)
    -- The fake text width ignores the font size, so longer names stand in for it.
    FindUI.text(panel, "Unread Badge Colors"):SetText("Unread Badge Colors, bigger")
    window.chatsTab.label:SetText("Chats in much bigger letters")
    FindUI.slider(panel, "Font Size"):SetValue(15)
    local _, _, after = NewFeatureRig.Anchor(label)
    assert(after > before, "the row label follows its name")
    local _, point = NewFeatureRig.Anchor(tabLabel(window.chatsTab))
    assert(point == "TOPRIGHT", "the tab label moves out of its name's way, got " .. point)
  end)
end
