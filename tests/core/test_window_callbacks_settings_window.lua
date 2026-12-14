local WindowCallbacks = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.WindowCallbacks")

local function build(active, shared)
  local characterState = {
    window = { width = 900 },
    settingsWindow = { anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 },
  }
  local accountState = { settings = { shareWidgetPosition = shared == true } }
  local callbacks = WindowCallbacks.Create({
    runtime = { compactLayoutActive = active },
    accountState = accountState,
    characterState = characterState,
    defaultCharacterState = { window = { width = 900, height = 560 } },
  })
  return callbacks, characterState, accountState
end

return function()
  local function test_settings_drag_saves_this_characters_spot()
    local callbacks, characterState = build(false, false)
    callbacks.onSettingsWindowMoved({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 77, y = 600 })
    assert(characterState.settingsWindow.x == 77, "saved per character")
  end

  local function test_shared_settings_drag_saves_the_account_spot()
    local callbacks, _, accountState = build(false, true)
    callbacks.onSettingsWindowMoved({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 77, y = 600 })
    assert(accountState.sharedSettingsWindow.x == 77, "saved to the account spot")
  end

  local function test_reset_window_position_clears_the_settings_spot()
    for _, active in ipairs({ false, true }) do
      local cb, cs = build(active, false)
      cs.settingsWindow = { x = 1 }
      cb.onResetWindowPosition()
      assert(cs.settingsWindow == nil, "settings spot cleared, compact=" .. tostring(active))
    end
  end

  local function test_shared_reset_leaves_the_empty_marker()
    local callbacks, _, accountState = build(false, true)
    accountState.sharedSettingsWindow = { x = 1 }
    callbacks.onResetWindowPosition()
    assert(next(accountState.sharedSettingsWindow) == nil, "shared spot reset to {}")
  end

  local function test_messenger_reset_result_is_unchanged()
    assert(build(true, false).onResetWindowPosition() == nil, "compact still redocks itself")
  end

  test_settings_drag_saves_this_characters_spot()
  test_shared_settings_drag_saves_the_account_spot()
  test_reset_window_position_clears_the_settings_spot()
  test_shared_reset_leaves_the_empty_marker()
  test_messenger_reset_result_is_unchanged()
end
