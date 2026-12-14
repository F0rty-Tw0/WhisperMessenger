local Fixture = require("tests.helpers.settings_search_fixture")
local Controller = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SettingsSearchController")
local PageDim = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")
local DisabledState = require("WhisperMessenger.UI.Helpers.DisabledState")

local function isDim(frame)
  return math.abs(frame:GetAlpha() - PageDim.DIM_ALPHA) < 0.01
end

local function start(options)
  local fx = Fixture.Build(options)
  local c = Controller.Create(fx.options)
  c.bindInputScripts()

  return fx, c
end

local function test_first_query_builds_every_page_but_whats_new()
  local fx, c = start()
  c.setQuery("opacity")
  for i = 1, 8 do
    assert(fx.built[i] == 1, "page " .. i .. " built " .. fx.built[i] .. " times")
  end
  assert(fx.built[9] == 0)
  assert(fx.selected[1] == 1, "re-selects the current page first")
  assert(c.isSearching() == true)
end

local function test_tabs_without_a_match_and_whats_new_grey_out()
  local fx, c = start()
  c.setQuery("opacity")
  assert(fx.tabs[1]:GetAlpha() == DisabledState.ALPHA)
  assert(fx.tabs[9]:GetAlpha() == DisabledState.ALPHA)
  assert(fx.tabs[2]:GetAlpha() == 1)
end

local function test_jumps_to_the_first_page_with_a_match()
  local fx, c = start()
  c.setQuery("opacity")
  assert(fx.selected[#fx.selected] == 2)
  assert(fx.rows.opacity:GetAlpha() == 1)
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA)
end

local function test_stays_when_no_page_matches()
  local fx, c = start()
  c.setQuery("opacity")
  local selections = #fx.selected
  c.setQuery("zzz")
  assert(fx.selected[#fx.selected] == 2)
  assert(#fx.selected == selections, "no jump")
  assert(isDim(fx.rows.opacity) and isDim(fx.rows.scale))
end

local function test_stays_on_the_current_page_when_it_matches()
  local fx, c = start()
  fx.selectTab(2)
  local selections = #fx.selected
  c.setQuery("scale")
  -- Only the re-select of the current page on starting the search.
  assert(#fx.selected == selections + 1 and fx.selected[#fx.selected] == 2)
end

local function test_leaves_whats_new_for_the_first_match()
  local fx, c = start()
  fx.getPanel(9)
  fx.selectTab(9)
  c.setQuery("patch")
  assert(fx.selected[#fx.selected] == 9, "no other page matches: stay")
  assert(fx.rows.notes:GetAlpha() == 1, "What's New is never dimmed")
  c.setQuery("opacity")
  assert(fx.selected[#fx.selected] == 2)
end

local function test_scroll_lands_on_the_first_match()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  fx.getPanel(2)
  Fixture.StubTop(fx.scrollView.content, 1000)
  Fixture.StubTop(fx.rows.opacity, 700)
  Fixture.StubTop(fx.rows.scale, 650)
  c.setQuery("opacity")
  assert(fx.scrolledTo == nil, "scroll waits a frame")
  timer.Flush()
  assert(fx.scrolledTo == 300)
  assert(fx.scrolledView == fx.scrollView)
end

local function test_ending_the_search_drops_the_queued_scroll()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  fx.getPanel(2)
  Fixture.StubTop(fx.scrollView.content, 1000)
  Fixture.StubTop(fx.rows.opacity, 700)
  Fixture.StubTop(fx.rows.scale, 650)
  c.setQuery("opacity")
  c.endSearch()
  timer.Flush()
  assert(fx.scrolledTo == nil)
end

-- Pages already built: the first query runs at once instead of a page per frame.
local function buildPages(fx)
  for i = 1, 8 do
    fx.getPanel(i)
  end
end

local function test_unordered_page_retries_once_then_skips_the_scroll()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  buildPages(fx)
  c.setQuery("opacity")
  assert(#timer.queue == 1, "one retry queued")
  timer.Flush()
  assert(#timer.queue == 0 and fx.scrolledTo == nil)
end

local function test_retry_scrolls_when_the_page_laid_out_meanwhile()
  local timer = Fixture.QueuedTimer()
  local fx, c = start({ timer = timer })
  buildPages(fx)
  c.setQuery("opacity")
  Fixture.StubTop(fx.scrollView.content, 1000)
  Fixture.StubTop(fx.rows.opacity, 760)
  Fixture.StubTop(fx.rows.scale, 650)
  timer.Flush()
  assert(fx.scrolledTo == 240)
end

local function test_scroll_runs_at_once_without_a_timer()
  local fx, c = start()
  fx.getPanel(2)
  Fixture.StubTop(fx.scrollView.content, 1000)
  Fixture.StubTop(fx.rows.opacity, 700)
  Fixture.StubTop(fx.rows.scale, 650)
  c.setQuery("opacity")
  assert(fx.scrolledTo == 300)
end

local function test_a_new_query_restores_before_dimming_again()
  local fx, c = start()
  c.setQuery("opacity")
  c.setQuery("scale")
  assert(fx.rows.opacity:GetAlpha() == PageDim.DIM_ALPHA)
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_a_new_query_ungreys_tabs_that_now_match()
  local fx, c = start()
  c.setQuery("opacity")
  c.setQuery("general")
  assert(fx.tabs[1]:GetAlpha() == 1)
  assert(fx.tabs[2]:GetAlpha() == DisabledState.ALPHA)
  assert(fx.selected[#fx.selected] == 1)
end

local function test_blank_query_ends_the_search()
  local fx, c = start()
  c.setQuery("opacity")
  c.setQuery("   ")
  assert(c.isSearching() == false)
  assert(fx.rows.scale:GetAlpha() == 1 and fx.tabs[1]:GetAlpha() == 1)
end

return function()
  test_first_query_builds_every_page_but_whats_new()
  test_tabs_without_a_match_and_whats_new_grey_out()
  test_jumps_to_the_first_page_with_a_match()
  test_stays_when_no_page_matches()
  test_stays_on_the_current_page_when_it_matches()
  test_leaves_whats_new_for_the_first_match()
  test_scroll_lands_on_the_first_match()
  test_ending_the_search_drops_the_queued_scroll()
  test_unordered_page_retries_once_then_skips_the_scroll()
  test_retry_scrolls_when_the_page_laid_out_meanwhile()
  test_scroll_runs_at_once_without_a_timer()
  test_a_new_query_restores_before_dimming_again()
  test_a_new_query_ungreys_tabs_that_now_match()
  test_blank_query_ends_the_search()
  Fixture.RestoreTimer()
end
