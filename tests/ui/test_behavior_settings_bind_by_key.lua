-- Reset to Defaults and relabeling must find each toggle by its setting key,
-- not by its position in the spec list, so specs can move between pages.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local BehaviorSettings = require("WhisperMessenger.UI.MessengerWindow.BehaviorSettings")
local ToggleSpecs = require("WhisperMessenger.UI.MessengerWindow.BehaviorSettings.ToggleSpecs")

local function withReversedSpecs(fn)
  local originalBuild = ToggleSpecs.Build
  rawset(ToggleSpecs, "Build", function(...)
    local specs = originalBuild(...)
    local reversed = {}
    for i = #specs, 1, -1 do
      reversed[#reversed + 1] = specs[i]
    end
    return reversed
  end)
  local ok, err = pcall(fn)
  rawset(ToggleSpecs, "Build", originalBuild)
  assert(ok, err)
end

return function()
  -- test_reset_restores_each_toggle_by_key_when_spec_order_changes
  withReversedSpecs(function()
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    local result = BehaviorSettings.Create(factory, parent, { autoFocusComposer = true, shareTypingStatus = false }, {
      onChange = function() end,
    })

    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))

    local autoFocus = FindUI.toggle(result.frame, "Auto-focus chat input")
    assert(FindUI.isToggleOn(autoFocus) == false, "reset must turn auto-focus off (its own default)")
  end)

  -- test_send_quick_reply_on_pick_is_listed_and_defaults_off
  do
    assert(ToggleSpecs.DEFAULTS.sendQuickReplyOnPick == false, "sending on pick is opt-in")
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    local changes = {}
    local result = BehaviorSettings.Create(factory, parent, { sendQuickReplyOnPick = true }, {
      onChange = function(key, value)
        changes[key] = value
      end,
    })
    local toggle = FindUI.toggle(result.frame, "Send quick replies right away")
    assert(FindUI.isToggleOn(toggle) == true, "the toggle shows the saved value")
    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))
    assert(changes.sendQuickReplyOnPick == false, "Reset to Defaults turns it off")
  end

  -- test_lock_window_position_is_listed_and_defaults_off
  do
    assert(ToggleSpecs.DEFAULTS.lockWindowPosition == false, "the window is unlocked by default")
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    local changes = {}
    local result = BehaviorSettings.Create(factory, parent, { lockWindowPosition = true }, {
      onChange = function(key, value)
        changes[key] = value
      end,
    })
    local toggle = FindUI.toggle(result.frame, "Lock window position")
    assert(FindUI.isToggleOn(toggle) == true, "the toggle shows the saved value")
    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))
    assert(changes.lockWindowPosition == false, "Reset to Defaults unlocks the window")
    FindUI.click(toggle)
    assert(changes.lockWindowPosition == true, "a click on the switch saves the lock")
  end

  -- test_lock_window_position_sits_right_above_the_esc_toggle
  do
    local specs = ToggleSpecs.Build({}, function() end)
    local aboveEsc
    for i, spec in ipairs(specs) do
      if spec.key == "escapeClosesWindow" then
        aboveEsc = specs[i - 1].key
      end
    end
    assert(aboveEsc == "lockWindowPosition", "the lock sits above Esc, so Double ESC stays under Esc, got " .. tostring(aboveEsc))
  end
end
