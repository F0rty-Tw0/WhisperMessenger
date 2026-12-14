local Fixture = require("tests.helpers.settings_search_fixture")
local SearchRun = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SearchRun")
local PageDim = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")

local function test_run_jumps_and_dims_then_stop_restores()
  local fx = Fixture.Build()
  local engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  assert(engine.isSearching() == true)
  assert(fx.selected[#fx.selected] == 2)
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA)
  engine.stop()
  assert(engine.isSearching() == false)
  assert(fx.rows.scale:GetAlpha() == 1)
end

local function test_refresh_reruns_the_last_terms_only_while_searching()
  local fx = Fixture.Build()
  local engine = SearchRun.New(fx.options)
  engine.refresh()
  assert(#fx.selected == 0, "idle refresh does nothing")
  engine.run({ "opacity" })
  fx.selectTab(1)
  engine.refresh()
  assert(fx.selected[#fx.selected] == 2, "refresh jumps to the match again")
end

local DisabledState = require("WhisperMessenger.UI.Helpers.DisabledState")

-- A queued timer, and new pages shown on creation like a real CreateFrame.
local function startQueued()
  local timer = Fixture.QueuedTimer()
  local fx = Fixture.Build({ timer = timer })
  local getPanel = fx.options.getPanel
  fx.shownOnce = {}
  fx.options.getPanel = function(index)
    local wrapper = getPanel(index)
    if wrapper and not fx.shownOnce[index] then
      fx.shownOnce[index] = true
      wrapper:Show()
    end

    return wrapper
  end

  return fx, timer, SearchRun.New(fx.options)
end

local function tick(timer)
  table.remove(timer.queue, 1)()
end

local function test_first_run_builds_one_page_per_tick()
  local fx, timer, engine = startQueued()
  engine.run({ "opacity" })
  assert(fx.built[1] == 1 and fx.built[2] == 0, "one page in the typing frame")
  assert(#timer.queue == 1, "the next page waits a tick")
  tick(timer)
  assert(fx.built[2] == 1 and fx.built[3] == 0, "one more page per tick")
  assert(fx.wrappers[2]:IsShown() == false, "a page built in the background stays hidden")
end

local function test_results_apply_after_the_last_page()
  local fx, timer, engine = startQueued()
  engine.run({ "opacity" })
  assert(fx.tabs[1]:GetAlpha() == 1 and #fx.selected == 0, "nothing applied mid-build")
  timer.Flush()
  for i = 1, 8 do
    assert(fx.built[i] == 1, "page " .. i .. " built")
  end
  assert(fx.tabs[1]:GetAlpha() == DisabledState.ALPHA)
  assert(fx.selected[#fx.selected] == 2)
  assert(fx.rows.scale:GetAlpha() == PageDim.DIM_ALPHA)
end

local function test_stop_mid_build_stops_further_builds()
  local fx, timer, engine = startQueued()
  engine.run({ "opacity" })
  tick(timer)
  engine.stop()
  timer.Flush()
  assert(fx.built[3] == 0 and fx.built[8] == 0, "no build after the stop")
  assert(#fx.selected == 0 and fx.tabs[1]:GetAlpha() == 1, "no results after the stop")
end

local function test_a_query_typed_mid_build_applies_once_built()
  local fx, timer, engine = startQueued()
  engine.run({ "opacity" })
  engine.run({ "scale" })
  timer.Flush()
  assert(fx.rows.scale:GetAlpha() == 1 and fx.rows.opacity:GetAlpha() == PageDim.DIM_ALPHA)
end

local function test_a_stale_tick_drops_after_a_restart()
  local fx, timer, engine = startQueued()
  engine.run({ "opacity" })
  engine.stop()
  engine.run({ "general" })
  timer.Flush()
  assert(fx.selected[#fx.selected] == 1)
  assert(#fx.selected == 1, "the stale tick ran no second search")
end

local function test_a_run_reads_each_row_once_when_it_stays_on_the_page()
  local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
  local fx = Fixture.Build()
  local engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  local collect = RowText.Collect
  local calls = 0
  RowText.Collect = function(row)
    calls = calls + 1
    return collect(row)
  end
  engine.run({ "scale" })
  RowText.Collect = collect
  assert(fx.selected[#fx.selected] == 2 and fx.rows.opacity:GetAlpha() == PageDim.DIM_ALPHA)
  assert(calls == 10, "10 rows over pages 1-8, read " .. calls .. " times")
end

-- A queued timer and every page built up front, so a run applies at once.
local function startBuilt()
  local timer = Fixture.QueuedTimer()
  local fx = Fixture.Build({ timer = timer })
  for i = 1, 8 do
    fx.getPanel(i)
  end

  return fx, timer
end

local function test_stop_drops_a_queued_retry()
  local fx, timer = startBuilt()
  local engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  assert(#timer.queue == 1, "the unordered page queues a retry")
  engine.stop()
  timer.Flush()
  assert(engine.isSearching() == false)
  assert(fx.rows.scale:GetAlpha() == 1, "the retry queued before the stop dims nothing")
end

local function test_stop_drops_a_queued_scroll()
  local fx, timer = startBuilt()
  Fixture.StubTop(fx.rows.opacity, 880)
  Fixture.StubTop(fx.rows.scale, 860)
  Fixture.StubTop(fx.scrollView.content, 900)
  local engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  assert(#timer.queue == 1, "the scroll waits a frame")
  engine.stop()
  timer.Flush()
  assert(fx.scrolledTo == nil, "no scroll after the stop")
end

local function test_a_page_shown_by_the_jump_dims_the_rows_it_adds()
  local fx = Fixture.Build()
  local selectTab = fx.options.selectTab
  local added
  fx.options.selectTab = function(index)
    if index == 2 and added == nil then
      added = fx.settings[2].frame:CreateFontString(nil, "OVERLAY")
      added:SetText("Fade delay")
      added:Show()
    end
    selectTab(index)
  end
  local engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  assert(fx.selected[#fx.selected] == 2)
  assert(added:GetAlpha() == PageDim.DIM_ALPHA, "a row added on show is dimmed too")
end

local function test_a_page_that_fails_to_build_does_not_stall_later_queries()
  local fx, timer, engine = startQueued()
  local getPanel = fx.options.getPanel
  local failed = false
  fx.options.getPanel = function(index)
    if index == 3 and not failed then
      failed = true
      error("page 3 broke")
    end

    return getPanel(index)
  end
  engine = SearchRun.New(fx.options)
  engine.run({ "opacity" })
  tick(timer)
  assert(not pcall(tick, timer), "the build error still surfaces")
  assert(#timer.queue == 0)
  engine.run({ "scale" })
  timer.Flush()
  assert(fx.selected[#fx.selected] == 2, "the later query jumps to its match")
  assert(fx.rows.opacity:GetAlpha() == PageDim.DIM_ALPHA, "and dims the rows that miss")
end

return function()
  test_run_jumps_and_dims_then_stop_restores()
  test_refresh_reruns_the_last_terms_only_while_searching()
  test_first_run_builds_one_page_per_tick()
  test_results_apply_after_the_last_page()
  test_stop_mid_build_stops_further_builds()
  test_a_query_typed_mid_build_applies_once_built()
  test_a_stale_tick_drops_after_a_restart()
  test_a_run_reads_each_row_once_when_it_stays_on_the_page()
  test_stop_drops_a_queued_retry()
  test_stop_drops_a_queued_scroll()
  test_a_page_shown_by_the_jump_dims_the_rows_it_adds()
  test_a_page_that_fails_to_build_does_not_stall_later_queries()
  Fixture.RestoreTimer()
end
