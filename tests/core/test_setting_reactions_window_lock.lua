local WindowLockSetting = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingReactions").WindowLockSetting

local function fakeRuntime()
  local calls = { refreshes = 0 }
  local runtime = {
    window = {
      refreshWindowLock = function()
        calls.refreshes = calls.refreshes + 1
      end,
    },
  }
  return runtime, calls
end

return function()
  -- test_lock_key_refreshes_the_window
  do
    local runtime, calls = fakeRuntime()
    WindowLockSetting.Apply(runtime, "lockWindowPosition")
    assert(calls.refreshes == 1, "the window re-reads its lock once, got " .. tostring(calls.refreshes))
  end

  -- test_other_keys_ignored
  do
    local runtime, calls = fakeRuntime()
    WindowLockSetting.Apply(runtime, "escapeClosesWindow")
    assert(calls.refreshes == 0, "other settings leave the lock alone, got " .. tostring(calls.refreshes))
  end

  -- test_missing_window_is_safe
  do
    local ok, err = pcall(WindowLockSetting.Apply, {}, "lockWindowPosition")
    assert(ok, "no window yet must not error: " .. tostring(err))
  end

  -- test_missing_refresh_is_safe
  do
    local ok, err = pcall(WindowLockSetting.Apply, { window = {} }, "lockWindowPosition")
    assert(ok, "a window without the refresh must not error: " .. tostring(err))
  end
end
