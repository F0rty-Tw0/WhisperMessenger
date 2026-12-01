local Env = require("tests.helpers.composer_send_focus_env")

local newEnv = Env.NewEnv

local INTERVAL = 0.1

local function tickMany(env, count)
  for _ = 1, count do
    env.tick(INTERVAL)
  end
end

return function()
  local savedUIParent = _G.UIParent

  -- test_mouse_away_holds_no_key
  do
    local env = newEnv()
    assert(#env.bound == 0, "with the mouse away, Enter must stay the game's chat key")
  end

  -- test_mouse_enters_binds_once
  do
    local env = newEnv()
    env.window.mouseOver = true
    env.tick(INTERVAL)
    assert(#env.bound == 1, "the mouse over the window takes the key")
    assert(env.binds == 1, "the key is bound once")
  end

  -- test_mouse_leaves_releases_key
  do
    local env = newEnv({ mouseOver = true })
    env.input:SetFocus()
    env.window.mouseOver = false
    env.tick(INTERVAL)
    assert(#env.bound == 0, "the mouse leaving the window gives the key back")
    assert(env.input._hasFocus == true, "giving the key back leaves a focused composer alone")
  end

  -- test_still_mouse_many_ticks_no_rebind
  do
    local env = newEnv({ mouseOver = true })
    tickMany(env, 20)
    assert(env.binds == 1, "a still mouse makes no binding calls")
  end

  -- test_tick_below_throttle_does_nothing
  do
    local env = newEnv()
    env.window.mouseOver = true
    env.tick(INTERVAL / 2)
    assert(#env.bound == 0, "the check waits for a full interval")
    env.tick(INTERVAL / 2)
    assert(#env.bound == 1, "a full interval later the check runs")
  end

  -- test_check_waits_a_full_interval_after_each_run
  do
    local env = newEnv()
    env.window.mouseOver = true
    env.tick(INTERVAL)
    env.window.mouseOver = false
    env.tick(INTERVAL / 2)
    assert(#env.bound == 1, "the check must not run again before a full interval")
    env.tick(INTERVAL / 2)
    assert(#env.bound == 0, "a full interval later the key is released")
  end

  -- test_combat_tick_makes_no_binding_calls
  do
    local env = newEnv({ mouseOver = true })
    env.startCombat()
    env.window.mouseOver = false
    tickMany(env, 3)
    env.window.mouseOver = true
    tickMany(env, 3)
    assert(env.blocked == 0, "bindings can't change in combat")
  end

  -- test_setting_off_tick_never_binds
  do
    local env = newEnv({ on = false, mouseOver = true })
    tickMany(env, 5)
    assert(env.binds == 0, "the setting is off: no override")
  end

  _G.UIParent = savedUIParent
end
