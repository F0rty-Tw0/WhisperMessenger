local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")

return function()
  local peeks, seen = 0, nil
  local accountSettings = {}
  local runtime = { store = { config = {} }, refreshWindow = function() end }
  runtime.window = {
    peekInactiveOpacity = function()
      peeks = peeks + 1
      seen = accountSettings.windowOpacityInactive
    end,
  }
  local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

  -- test_inactive_opacity_change_peeks_the_window
  onChange("windowOpacityInactive", 0.45)
  assert(peeks == 1, "an inactive-opacity change peeks the window")
  assert(seen == 0.45, "the peek reads the new value")

  -- test_active_opacity_change_does_not_peek
  onChange("windowOpacityActive", 0.9)
  assert(peeks == 1, "only the inactive slider peeks")

  -- test_inactive_opacity_change_without_a_window_does_not_error
  runtime.window = nil
  onChange("windowOpacityInactive", 0.5)
end
