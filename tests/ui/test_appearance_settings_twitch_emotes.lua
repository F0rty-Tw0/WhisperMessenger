local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local WindowStyleSpecs = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.WindowStyleSpecs")

local LABEL = "Show Twitch emotes"
local TOOLTIP = "Shows emotes from the Twitch Emotes addon in your chats."

local function create(config)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local changes = {}
  local result = AppearanceSettings.Create(factory, parent, config or {}, {
    onChange = function(key, value)
      changes[#changes + 1] = { key = key, value = value }
    end,
  })
  return result, changes
end

return function()
  Fake.Install()

  -- test_the_switch_lives_on_the_appearance_page
  do
    local result = create()
    assert(FindUI.byLabel(result.frame, LABEL) ~= nil, "on Appearance")
  end

  -- test_the_row_sits_below_the_emoji_button_row
  do
    local result = create()
    local emoji = FindUI.byLabel(result.frame, "Show emoji button")
    local row = assert(FindUI.byLabel(result.frame, LABEL))
    assert(select(2, row:GetPoint()) == emoji, "anchored under the emoji button row")
  end

  -- test_it_starts_on_when_nothing_is_saved
  do
    local result = create()
    assert(FindUI.isToggleOn(FindUI.toggle(result.frame, LABEL)), "missing means on")
  end

  -- test_a_saved_off_shows_off
  do
    local result = create({ showTwitchEmotes = false })
    assert(not FindUI.isToggleOn(FindUI.toggle(result.frame, LABEL)), "saved off")
  end

  -- test_clicking_it_saves_off
  do
    local result, changes = create()
    local toggle = FindUI.toggle(result.frame, LABEL)
    toggle.scripts.OnClick(toggle)
    assert(#changes == 1 and changes[1].key == "showTwitchEmotes" and changes[1].value == false, "asks for off")
  end

  -- test_reset_turns_it_back_on
  do
    local result, changes = create({ showTwitchEmotes = false })
    local reset = FindUI.byLabel(result.frame, "Reset to Defaults")
    reset.scripts.OnClick(reset)
    local saved
    for _, change in ipairs(changes) do
      if change.key == "showTwitchEmotes" then
        saved = change
      end
    end
    assert(saved ~= nil and saved.value == true, "the default is on")
  end

  -- test_the_label_survives_a_language_refresh
  do
    local result = create()
    result.setLanguage()
    assert(FindUI.byLabel(result.frame, LABEL) ~= nil, "relabelled with the page")
  end

  -- test_the_tooltip_names_the_twitch_emotes_addon
  do
    local found
    local specs = WindowStyleSpecs.Build({}, function() end, function(s)
      return s
    end, 0)
    for _, spec in ipairs(specs) do
      if spec.key == "showTwitchEmotes" then
        found = spec
      end
    end
    assert(found ~= nil and found.tooltipLines[2] == TOOLTIP, "the tooltip names the addon")
  end

  -- test_the_row_is_absent_without_twitch_emotes
  do
    Fake.Uninstall()
    local result = create()
    assert(FindUI.byLabel(result.frame, "Show emoji button") ~= nil, "the page still builds")
    assert(FindUI.text(result.frame, LABEL) == nil, "no row without the addon")
  end

  Fake.Uninstall()
end
