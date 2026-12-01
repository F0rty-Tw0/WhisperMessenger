local FakeUI = require("tests.helpers.fake_ui")
local ComposerWindowPointer = require("WhisperMessenger.UI.Composer.ComposerWindowPointer")

local FOCUS_GLOBALS = { "GetMouseFoci", "GetMouseFocus", "WhisperMessengerToggleIcon" }

-- window > area > pane, with the window under UIParent.
local function buildChain()
  local factory = FakeUI.NewFactory()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  local window = factory.CreateFrame("Frame", nil, _G.UIParent)
  local area = factory.CreateFrame("Frame", nil, window)
  local pane = factory.CreateFrame("Frame", nil, area)
  return window, pane
end

-- Runs fn with nothing under the cursor, then restores the globals.
local function withNoFocus(fn)
  local saved = {}
  for _, name in ipairs(FOCUS_GLOBALS) do
    saved[name] = rawget(_G, name)
    rawset(_G, name, nil)
  end
  rawset(_G, "GetMouseFoci", function()
    return {}
  end)
  local ok, err = pcall(fn)
  for _, name in ipairs(FOCUS_GLOBALS) do
    rawset(_G, name, saved[name])
  end
  assert(ok, err)
end

return function()
  local savedUIParent = _G.UIParent

  -- test_window_of_returns_topmost_ancestor_below_uiparent
  do
    local window, pane = buildChain()
    assert(ComposerWindowPointer.WindowOf(pane) == window, "the window is the pane's topmost ancestor below UIParent")
  end

  -- test_mouse_is_over_when_window_reports_it
  do
    local window, pane = buildChain()
    withNoFocus(function()
      window.mouseOver = true
      assert(ComposerWindowPointer.MouseIsOver(pane) == true, "the cursor over the window's rect counts")
      window.mouseOver = false
      assert(ComposerWindowPointer.MouseIsOver(pane) == false, "the cursor elsewhere does not count")
    end)
  end

  _G.UIParent = savedUIParent
end
