local Fixture = require("tests.helpers.settings_search_fixture")
local Controller = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SettingsSearchController")
local ContactsSearchController = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactsSearchController")
local PageDim = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")

local function start(options)
  local fx = Fixture.Build(options)
  local c = Controller.Create(fx.options)
  c.bindInputScripts()

  return fx, c
end

local function test_clear_button_restores_rows_and_tabs()
  local fx, c = start()
  Fixture.Type(fx, "opacity")
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA)
  fx.clearButton.scripts.OnClick(fx.clearButton)
  assert(fx.input:GetText() == "")
  assert(fx.rows.opacity:GetAlpha() == 1 and fx.rows.scale:GetAlpha() == 1)
  assert(fx.tabs[1]:GetAlpha() == 1 and fx.tabs[9]:GetAlpha() == 1)
  assert(not c.isSearching())
end

local function test_escape_with_text_ends_the_search_and_keeps_focus()
  local fx, c = start()
  fx.input:SetFocus()
  Fixture.Type(fx, "opacity")
  fx.input.scripts.OnEscapePressed(fx.input)
  assert(fx.input:GetText() == "" and not c.isSearching())
  assert(fx.input:HasFocus() == true and fx.hidden == 0)
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_erasing_the_query_ends_the_search()
  local fx, c = start()
  Fixture.Type(fx, "opacity")
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA)
  Fixture.Type(fx, "  ")
  assert(not c.isSearching())
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_typing_waits_for_the_debounce()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  Fixture.Type(fx, "opa")
  Fixture.Type(fx, "opacity")
  assert(timer.delays[1] == ContactsSearchController.DEBOUNCE_SECONDS)
  assert(not c.isSearching() and fx.built[2] == 0, "nothing runs before the timer fires")
  timer.Flush()
  assert(c.isSearching() and fx.built[2] == 1)
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA and fx.rows.opacity:GetAlpha() == 1)
end

local function test_clearing_cancels_the_pending_search()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  Fixture.Type(fx, "opacity")
  fx.clearButton.scripts.OnClick(fx.clearButton)
  timer.Flush()
  assert(not c.isSearching() and fx.built[2] == 0)
end

local function test_after_relayout_dims_rows_added_while_searching()
  local fx, c = start()
  c.setQuery("opacity")
  local newRow = fx.settings[2].frame:CreateFontString(nil, "OVERLAY")
  newRow:SetText("Fade delay")
  newRow:Show()
  fx.wrappers[2]._wmAfterRelayout()
  assert(newRow:GetAlpha() == PageDim.DIM_ALPHA)
end

local function test_after_relayout_leaves_other_pages_alone()
  local fx, c = start()
  c.setQuery("opacity")
  fx.wrappers[1]._wmAfterRelayout()
  assert(fx.rows.general:GetAlpha() == 1, "page 1 is not the current page")
end

local function test_after_relayout_does_nothing_when_idle()
  local fx, c = start()
  c.setQuery("opacity")
  c.endSearch()
  fx.wrappers[2]._wmAfterRelayout()
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function addSection(parent, text)
  local section = parent:CreateFontString(nil, "OVERLAY")
  section:SetText(text)
  section:Show()
  section._wmSearchSection = true

  return section
end

-- Each frame reports its top only while isLaidOut() holds.
local function stubTops(tops, isLaidOut)
  for frame, top in pairs(tops) do
    rawset(frame, "GetTop", function()
      return isLaidOut() and top or nil
    end)
  end
end

local function test_after_relayout_retries_once_the_page_has_laid_out()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  fx.getPanel(2)
  local section = addSection(fx.settings[2].frame, "Privacy")
  local laidOut = true
  stubTops({ [section] = 900, [fx.rows.opacity] = 880, [fx.rows.scale] = 860 }, function()
    return laidOut
  end)
  c.setQuery("privacy")
  timer.Flush()
  assert(fx.rows.scale:GetAlpha() == 1, "the section lights its rows")
  fx.selectTab(1)
  laidOut = false
  fx.selectTab(2)
  laidOut = true
  timer.Flush()
  assert(fx.rows.scale:GetAlpha() == 1 and fx.rows.opacity:GetAlpha() == 1, "lit again a frame later")
end

local function test_after_relayout_ungreys_the_tab_of_a_page_that_gained_a_match()
  local fx, c = start()
  fx.getPanel(2)
  fx.selectTab(2)
  c.setQuery("fade")
  assert(fx.tabs[2]:GetAlpha() ~= 1, "no match yet")
  local newRow = fx.settings[2].frame:CreateFontString(nil, "OVERLAY")
  newRow:SetText("Fade delay")
  newRow:Show()
  fx.wrappers[2]._wmAfterRelayout()
  assert(fx.tabs[2]:GetAlpha() == 1)
  newRow:Hide()
  fx.wrappers[2]._wmAfterRelayout()
  assert(fx.tabs[2]:GetAlpha() ~= 1, "greyed again once the match is gone")
end

local function test_refresh_reruns_the_query_over_new_text()
  local fx, c = start()
  c.setQuery("opacity")
  fx.rows.scale:SetText("Window Opacity Scale")
  c.refresh()
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_refresh_when_idle_builds_nothing()
  local fx, c = start()
  c.refresh()
  for i = 1, 9 do
    assert(fx.built[i] == 0)
  end
  assert(#fx.selected == 0 and not c.isSearching())
end

local function attachTo(fx, listeners)
  return Controller.Attach({
    layout = {
      settingsSearch = { frame = fx.input, input = fx.input, placeholder = fx.placeholder, clearButton = fx.clearButton },
      settingsTabs = fx.tabs,
      optionsScrollView = fx.scrollView,
      settingsWindow = {
        hide = fx.hideWindow,
        onVisibilityChanged = function(listener)
          listeners[#listeners + 1] = listener
        end,
      },
    },
    settingsRuntime = { getPanel = fx.getPanel, getSettings = fx.getSettings },
    scriptResult = { selectSettingsTab = fx.selectTab },
  })
end

local function test_attach_ends_the_search_when_the_window_hides()
  local fx = Fixture.Build()
  local listeners = {}
  local c = attachTo(fx, listeners)
  Fixture.Type(fx, "opacity")
  assert(c.isSearching() and fx.built[9] == 0)
  assert(#listeners == 1)
  listeners[1](true)
  assert(c.isSearching(), "showing keeps the search")
  listeners[1](false)
  assert(not c.isSearching() and fx.input:GetText() == "")
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_hiding_the_window_mid_build_stops_the_build()
  local timer = Fixture.QueuedTimer()
  local fx = Fixture.Build({ timer = timer })
  local listeners = {}
  local c = attachTo(fx, listeners)
  c.setQuery("opacity")
  listeners[1](false)
  timer.Flush()
  assert(fx.built[1] == 1 and fx.built[2] == 0, "no page built after the hide")
  assert(#fx.selected == 0)
end

local function test_attach_without_a_search_box_returns_nil()
  assert(Controller.Attach({ layout = {}, settingsRuntime = {}, scriptResult = {} }) == nil)
end

return function()
  test_clear_button_restores_rows_and_tabs()
  test_escape_with_text_ends_the_search_and_keeps_focus()
  test_erasing_the_query_ends_the_search()
  test_typing_waits_for_the_debounce()
  test_clearing_cancels_the_pending_search()
  test_after_relayout_dims_rows_added_while_searching()
  test_after_relayout_leaves_other_pages_alone()
  test_after_relayout_does_nothing_when_idle()
  test_after_relayout_retries_once_the_page_has_laid_out()
  test_after_relayout_ungreys_the_tab_of_a_page_that_gained_a_match()
  test_refresh_reruns_the_query_over_new_text()
  test_refresh_when_idle_builds_nothing()
  test_attach_ends_the_search_when_the_window_hides()
  test_hiding_the_window_mid_build_stops_the_build()
  test_attach_without_a_search_box_returns_nil()
  Fixture.RestoreTimer()
end
