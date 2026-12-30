-- The "New" label belongs to a ready-made rule, not to a place in the list:
-- rules above it can be added and removed.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local FiltersSettingsUI = require("tests.helpers.filters_settings_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local Localization = require("WhisperMessenger.Locale.Localization")
local FiltersSettings = require("WhisperMessenger.UI.MessengerWindow.FiltersSettings")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

local FEATURES = { { id = "buyers", page = "filters" } }

local function rule(presetId, name, word)
  return { presetId = presetId, name = name, words = { word }, enabled = false, blocked = 0 }
end

-- An own rule, the new ready-made one, then an older ready-made one.
local function openPage()
  Tracker.Configure({}, false, FEATURES)
  NewFeatureLabels.Reset()
  local factory = FakeUI.NewFactory()
  rawset(_G, "CreateFrame", factory.CreateFrame)
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local filters = { ignored = {}, rules = { rule(nil, "Mine", "gold"), rule("buyers", "WTB", "wtb"), rule("wtsWtb", "WTS / LFW", "wts") } }
  local page = FiltersSettings.Create(factory, parent, { filters = filters }, { onChange = function() end })
  NewFeatureLabels.OpenPage("filters")
  return page.frame, filters
end

-- The names of the visible rules that carry a label.
local function labelledRules(root)
  local names = {}
  for _, label in ipairs(NewFeatureRig.LabelsBelow(root)) do
    local toggleRow = label:GetParent()
    if label:IsShown() and toggleRow:GetParent():IsShown() then
      local name = NewFeatureRig.Anchor(label)
      names[#names + 1] = name.text
    end
  end
  return table.concat(names, ", ")
end

local function removeRule(root, position)
  FindUI.click(FiltersSettingsUI.trashButtons(root)[position])
end

return function()
  local savedCreateFrame = rawget(_G, "CreateFrame")
  Localization.Configure({ language = "enUS" })

  -- test_a_new_ready_made_rule_carries_the_label
  do
    local root = openPage()
    assert(labelledRules(root) == "WTB", "expected WTB, got: " .. labelledRules(root))
  end

  -- test_the_label_stays_with_its_rule_when_the_one_above_goes
  do
    local root, filters = openPage()
    removeRule(root, 1)
    assert(filters.rules[1].presetId == "buyers", "the own rule is gone")
    assert(labelledRules(root) == "WTB", "expected WTB, got: " .. labelledRules(root))
  end

  -- test_the_label_goes_away_with_its_rule
  do
    local root, filters = openPage()
    removeRule(root, 2)
    assert(filters.rules[2].presetId == "wtsWtb", "the new rule is gone")
    assert(labelledRules(root) == "", "expected no label, got: " .. labelledRules(root))
  end

  -- test_two_saved_rules_from_one_preset_are_both_listed
  do
    local root, filters = openPage()
    filters.rules[3] = rule("buyers", "WTB", "wtb")
    root:GetScript("OnShow")(root)
    assert(#FiltersSettingsUI.trashButtons(root) == 3, "a damaged save still shows every rule")
  end

  Tracker.Configure(nil)
  NewFeatureLabels.Reset()
  rawset(_G, "CreateFrame", savedCreateFrame)
end
