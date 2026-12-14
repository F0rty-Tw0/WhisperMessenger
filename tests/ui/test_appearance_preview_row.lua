-- The Preview row on Appearance follows its card's height, and the page is
-- re-measured when a saved look change resizes it.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local Theme = require("WhisperMessenger.UI.Theme")

-- Preview label block (matches ButtonSelector's) + label spacing.
local LABEL_BLOCK = 20 + Theme.LAYOUT.SETTINGS_LABEL_SPACING

local function create()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local case = { relayouts = 0 }
  case.result = AppearanceSettings.Create(factory, parent, {}, {
    onChange = function() end,
    onLayoutChanged = function()
      case.relayouts = case.relayouts + 1
    end,
  })
  case.row = FindUI.byLabel(case.result.frame, "Preview")
  case.cardFrame = FindUI.text(case.row, "On my way!").parent:GetParent()
  return case
end

return function()
  _G.date = _G.date or os.date

  -- test_row_is_the_label_block_plus_the_fitted_card
  do
    local case = create()
    assert(case.cardFrame:GetHeight() > 0, "card has a height")
    assert(case.row:GetHeight() == LABEL_BLOCK + case.cardFrame:GetHeight(), "row = label block + card, got " .. case.row:GetHeight())
  end

  -- test_a_bigger_font_grows_the_row_and_remeasures_the_page
  do
    local case = create()
    local before = case.row:GetHeight()
    local relayoutsBefore = case.relayouts
    for _, text in ipairs({ "Ready for the raid tonight?", "On my way!" }) do
      FindUI.text(case.row, text).lineHeight = 22
    end
    FindUI.slider(case.result.frame, "Font Size"):SetValue(16)
    assert(case.row:GetHeight() > before, "row grows with the card")
    assert(case.row:GetHeight() == LABEL_BLOCK + case.cardFrame:GetHeight(), "row still label block + card")
    assert(case.relayouts > relayoutsBefore, "page re-measured")
  end
end
