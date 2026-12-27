local PositionSlots = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PositionSlots")

local function withLayout(fn)
  local saved, savedTimer = _G.EditModeManagerFrame, _G.C_Timer
  local state = { name = "pc", queued = {} }
  _G.EditModeManagerFrame = {
    GetActiveLayoutInfo = function()
      return { layoutName = state.name }
    end,
  }
  _G.C_Timer = {
    After = function(_delay, callback)
      state.queued[#state.queued + 1] = callback
    end,
  }
  local ok, err = pcall(fn, state)
  _G.EditModeManagerFrame, _G.C_Timer = saved, savedTimer
  assert(ok, err)
end

local function flush(state)
  local queued = state.queued
  state.queued = {}
  for _, callback in ipairs(queued) do
    callback()
  end
end

local function makeFrame()
  local frame = { events = {} }
  function frame.RegisterEvent(_, event)
    frame.events[event] = true
  end
  function frame.SetScript(_, name, fn)
    if name == "OnEvent" then
      frame.onEvent = fn
    end
  end
  return frame
end

local function watch(onChange)
  local frame = makeFrame()
  PositionSlots.WatchLayout({
    CreateFrame = function()
      return frame
    end,
  }, onChange)
  return frame
end

local function test_both_the_layout_and_the_spec_events_are_watched()
  withLayout(function()
    local frame = watch(function() end)
    assert(frame.events.EDIT_MODE_LAYOUTS_UPDATED, "a layout picked or loaded")
    assert(frame.events.PLAYER_SPECIALIZATION_CHANGED, "a spec change can switch the layout")
  end)
end

local function test_a_changed_layout_is_applied_a_frame_after_the_event()
  withLayout(function(state)
    local calls = 0
    local frame = watch(function()
      calls = calls + 1
    end)
    state.name = "laptop"
    frame.onEvent(frame, "PLAYER_SPECIALIZATION_CHANGED")

    assert(calls == 0, "nothing runs inside the event itself")
    flush(state)
    assert(calls == 1, "the new layout is applied once the timers run")
  end)
end

local function test_an_unchanged_layout_applies_nothing()
  withLayout(function(state)
    local calls = 0
    local frame = watch(function()
      calls = calls + 1
    end)
    frame.onEvent(frame, "EDIT_MODE_LAYOUTS_UPDATED")
    flush(state)

    assert(calls == 0, "the same layout moves nothing")
  end)
end

local function test_a_switch_is_applied_only_once_across_both_timers()
  withLayout(function(state)
    local calls = 0
    local frame = watch(function()
      calls = calls + 1
    end)
    state.name = "laptop"
    frame.onEvent(frame, "EDIT_MODE_LAYOUTS_UPDATED")
    frame.onEvent(frame, "PLAYER_SPECIALIZATION_CHANGED")
    flush(state)

    assert(calls == 1, "the late check sees the layout already applied")
  end)
end

local function test_a_layout_that_loads_after_login_is_applied()
  withLayout(function(state)
    state.name = nil
    local calls = 0
    local frame = watch(function()
      calls = calls + 1
    end)
    state.name = "pc"
    frame.onEvent(frame, "EDIT_MODE_LAYOUTS_UPDATED")
    flush(state)

    assert(calls == 1, "going from no layout to a layout moves the surfaces")
  end)
end

return function()
  test_both_the_layout_and_the_spec_events_are_watched()
  test_a_changed_layout_is_applied_a_frame_after_the_event()
  test_an_unchanged_layout_applies_nothing()
  test_a_switch_is_applied_only_once_across_both_timers()
  test_a_layout_that_loads_after_login_is_applied()
end
