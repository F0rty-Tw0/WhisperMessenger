-- A new setting or ready-made rule must be announced in Core/NewFeatures.lua or be left out on
-- purpose, and every announced feature must get its label on the page its entry
-- names. Nothing here reads source text: the release reruns this on minified code.
local FakeUI = require("tests.helpers.fake_ui")
local UnlabeledSettings = require("tests.helpers.unlabeled_settings")
local NewFeatures = require("WhisperMessenger.Core.NewFeatures")
local RulePresets = require("WhisperMessenger.Model.Filters.RulePresets")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local SettingsPanels = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsPanels")
local SettingsRuntime = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsRuntime")

local LABEL_TEMPLATE = "NewFeatureLabelTemplate"

-- The page keys entries use, in the order SettingsPanels builds the pages.
local PAGE_INDEX = {
  general = 1,
  appearance = 2,
  behavior = 3,
  whispers = 4,
  chats = 5,
  filters = 6,
  notifications = 7,
  icons = 8,
}

-- Every setting key the settings pages are given: SettingsPanels.Create reads
-- them all at once, before it builds a page. Ready-made rules count by their id.
local function readSettingKeys()
  local keys = {}
  local recorder = setmetatable({}, {
    __index = function(_self, key)
      keys[#keys + 1] = key
      return nil
    end,
  })
  SettingsPanels.Create(nil, { settingsConfig = recorder, storeConfig = recorder })
  for _, preset in ipairs(RulePresets.LIST) do
    keys[#keys + 1] = preset.id
  end
  table.sort(keys)
  return keys
end

local function findForgottenSettings(keys, features, unlabeled)
  local known = {}
  for _, feature in ipairs(features) do
    known[feature.id] = true
  end
  for _, key in ipairs(unlabeled) do
    known[key] = true
  end
  local problems = {}
  for _, key in ipairs(keys) do
    if not known[key] then
      problems[#problems + 1] = 'New setting "'
        .. key
        .. '": add it to Core/NewFeatures.lua, or to tests/helpers/unlabeled_settings.lua if players need no label for it.'
    end
  end
  return problems
end

-- Builds only the page the entry names, with that entry as the only new feature.
local function countLabelsOnPage(feature)
  local index = PAGE_INDEX[feature.page]
  if not index then
    return 0
  end
  local factory = FakeUI.NewFactory()
  local count = 0
  local realCreateFrame = factory.CreateFrame
  factory.CreateFrame = function(frameType, name, parent, template)
    if template == LABEL_TEMPLATE then
      count = count + 1
    end
    return realCreateFrame(frameType, name, parent, template)
  end
  rawset(_G, "CreateFrame", factory.CreateFrame)

  NewFeatureLabels.Reset()
  Tracker.Configure({}, false, { feature })
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local filters = { ignored = {}, rules = {} }
  RulePresets.Seed(filters)
  SettingsRuntime.Create(factory, { parent = parent, settingsConfig = {}, storeConfig = {}, filters = filters }).getPanel(index)
  return count
end

local function findMissingLabels(features)
  local problems = {}
  for _, feature in ipairs(features) do
    if countLabelsOnPage(feature) ~= 1 then
      problems[#problems + 1] = 'New feature "'
        .. feature.id
        .. '": no label on the "'
        .. feature.page
        .. '" settings page. Check its id and page in Core/NewFeatures.lua; a row bound without a key also needs newFeature there.'
    end
  end
  return problems
end

return function()
  local savedCreateFrame = rawget(_G, "CreateFrame")

  -- test_every_setting_is_announced_or_left_out_on_purpose
  do
    local keys = readSettingKeys()
    assert(#keys > 0, "the recorder must see the settings")
    local problems = findForgottenSettings(keys, NewFeatures, UnlabeledSettings)
    assert(#problems == 0, table.concat(problems, "\n"))
  end

  -- test_a_forgotten_setting_is_reported
  do
    local keys = readSettingKeys()
    keys[#keys + 1] = "brandNewSetting"
    local problems = findForgottenSettings(keys, NewFeatures, UnlabeledSettings)
    local expected =
      'New setting "brandNewSetting": add it to Core/NewFeatures.lua, or to tests/helpers/unlabeled_settings.lua if players need no label for it.'
    assert(#problems == 1 and problems[1] == expected, "unexpected report: " .. table.concat(problems, "\n"))
  end

  -- test_every_announced_feature_has_a_label_on_its_page
  do
    local problems = findMissingLabels(NewFeatures)
    assert(#problems == 0, table.concat(problems, "\n"))
  end

  -- test_an_entry_with_a_wrong_page_or_id_is_reported
  do
    local problems = findMissingLabels({
      { id = "lockWindowPosition", page = "behavior" },
      { id = "lockWindowPosition", page = "general" },
      { id = "lockWindowPosition", page = "behaviour" },
      { id = "lockWindowPositon", page = "behavior" },
    })
    assert(#problems == 3, "expected the last three entries, got:\n" .. table.concat(problems, "\n"))
  end

  Tracker.Configure(nil)
  NewFeatureLabels.Reset()
  rawset(_G, "CreateFrame", savedCreateFrame)
end
