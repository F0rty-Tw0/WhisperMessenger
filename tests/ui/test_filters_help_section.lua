local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local Theme = require("WhisperMessenger.UI.Theme")
local Localization = require("WhisperMessenger.Locale.Localization")
local FiltersSettings = require("WhisperMessenger.UI.MessengerWindow.FiltersSettings")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

local HELP_TITLE = "How filters work"
local HELP_LINES = {
  "Blocked players: their whispers, group and channel messages are hidden in Whisper Messenger, and their say, yell, emote and channel messages in the game's chat too.",
  "Keyword rules: hide matching group, channel, say and yell messages in Whisper Messenger, and matching channel, say and yell messages in the game's chat. Never whispers, emotes or your own messages.",
  "Ready-made rules only filter say, yell and channels such as Trade, never group chats.",
  "Whisper Messenger never hides anything from the game's chat in Mythic+, boss fights or PvP.",
  "gold + cheap: both words must appear, in any order.",
  "wts/wtb: either word is enough.",
  '"lf": whole word only, so "half" doesn\'t match.',
  'wts -"lf": hides lines with WTS, unless LF appears too.',
}
local OLD_SYNTAX_HINT = 'Words joined by + must all appear; words split by / need only one; "quoted" words match whole words only'
local CLICK_HINT = "Click a rule to edit its words."

local function create()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  return FiltersSettings.Create(factory, parent, { filters = { ignored = {}, rules = {} } }, { onChange = function() end })
end

local function startsWith(root, prefix)
  return FindUI.find(root, function(node)
    return node.frameType == "FontString" and type(node.text) == "string" and string.sub(node.text, 1, #prefix) == prefix
  end)
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_help_block_lists_every_line
  do
    local result = create()
    assert(FindUI.text(result.frame, HELP_TITLE) ~= nil, "help title shown")
    for _, line in ipairs(HELP_LINES) do
      assert(FindUI.text(result.frame, line) ~= nil, "help line shown: " .. line)
    end
  end

  -- test_help_block_sits_above_ignored_players
  do
    local result = create()
    local ignoredTitle = assert(startsWith(result.frame, "Blocked players ("), "ignored players title")
    local lastLine = FindUI.text(result.frame, HELP_LINES[#HELP_LINES])
    assert(ignoredTitle.point[2] == lastLine, "ignored players hangs below the last help line")
  end

  -- test_help_lines_wrap_to_the_page_width
  do
    local result = create()
    for _, line in ipairs(HELP_LINES) do
      local fontString = assert(FindUI.text(result.frame, line), "help line: " .. line)
      assert(fontString.wordWrap == true, "help line wraps: " .. line)
      assert(fontString.width == Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, "help line spans the page")
    end
    result.refreshLayout(200)
    for _, line in ipairs(HELP_LINES) do
      assert(FindUI.text(result.frame, line).width == 200, "help line follows the page width")
    end
  end

  -- test_new_rule_exceptions_are_announced_at_the_help_title
  do
    Tracker.Configure({}, false, { { id = "ruleExceptions", page = "filters" } })
    NewFeatureLabels.Reset()
    local savedCreateFrame = rawget(_G, "CreateFrame")
    rawset(_G, "CreateFrame", FakeUI.NewFactory().CreateFrame)
    local result = create()
    NewFeatureLabels.OpenPage("filters")
    local labels = NewFeatureRig.LabelsBelow(result.frame)
    assert(#labels == 1 and labels[1]:IsShown(), "expected one visible label, got " .. #labels)
    assert(NewFeatureRig.Anchor(labels[1]):GetText() == HELP_TITLE, "the label sits at the help title")
    rawset(_G, "CreateFrame", savedCreateFrame)
    Tracker.Configure(nil)
    NewFeatureLabels.Reset()
  end

  -- test_syntax_hint_replaced_by_click_to_edit
  do
    local result = create()
    assert(FindUI.text(result.frame, OLD_SYNTAX_HINT) == nil, "syntax is not stated twice")
    assert(FindUI.text(result.frame, CLICK_HINT) ~= nil, "rules say click to edit")
  end

  -- test_set_language_translates_help_block
  do
    local result = create()
    Localization.Configure({ language = "deDE" })
    result.setLanguage()
    assert(Localization.Text(HELP_TITLE) ~= HELP_TITLE, "help title has a German translation")
    assert(FindUI.text(result.frame, Localization.Text(HELP_TITLE)) ~= nil, "help title switches language")
    for _, line in ipairs(HELP_LINES) do
      assert(Localization.Text(line) ~= line, "help line has a German translation: " .. line)
      assert(FindUI.text(result.frame, Localization.Text(line)) ~= nil, "help line switches language: " .. line)
    end
    assert(FindUI.text(result.frame, Localization.Text(CLICK_HINT)) ~= nil, "click hint switches language")
    Localization.Configure({ language = "enUS" })
  end
end
