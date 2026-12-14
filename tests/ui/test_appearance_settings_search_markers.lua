-- The Appearance page builds its own footer and preview, so it marks them for
-- the settings search itself: the footer is never dimmed, the preview is
-- skipped.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")

local function create()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)

  return AppearanceSettings.Create(factory, parent, {}, {
    onChange = function() end,
    onLayoutChanged = function() end,
  })
end

return function()
  _G.date = _G.date or os.date

  -- test_reset_button_is_kept_by_search
  do
    local result = create()
    assert(FindUI.byLabel(result.frame, "Reset to Defaults")._wmSearchKeep == true, "search keeps the reset button")
  end

  -- test_bottom_marker_is_kept_by_search
  do
    local result = create()
    assert(result.frame._wmBottomMarker._wmSearchKeep == true, "search keeps the bottom marker")
  end

  -- test_preview_row_is_ignored_by_search
  do
    local result = create()
    assert(FindUI.byLabel(result.frame, "Preview")._wmSearchIgnore == true, "search skips the preview row")
  end
end
