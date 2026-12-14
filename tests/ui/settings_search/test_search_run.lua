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

return function()
  test_run_jumps_and_dims_then_stop_restores()
  test_refresh_reruns_the_last_terms_only_while_searching()
  Fixture.RestoreTimer()
end
