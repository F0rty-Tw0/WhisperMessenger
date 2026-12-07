local FakeUI = require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local SeenLevelEvents = require("WhisperMessenger.Core.SeenLevelEvents")
local RestrictionState = require("tests.helpers.restriction_state")
local Migrations = require("WhisperMessenger.Persistence.Migrations")

local function initialize(settings)
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  local savedSuspended = RestrictionState.Suspended()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  RestrictionState.SetSuspended(false)
  SeenLevelEvents._reset()

  local ok, runtime = pcall(Bootstrap.Initialize, factory, {
    accountState = {
      schemaVersion = Migrations.CURRENT_VERSION,
      conversations = {},
      settings = settings,
    },
    characterState = {
      window = { x = 0, y = 0, width = 900, height = 560 },
      icon = {},
    },
  })

  _G.UIParent = savedUIParent
  RestrictionState.SetSuspended(savedSuspended)
  assert(ok, runtime)
  return runtime
end

return function()
  Fake.Install()

  -- test_a_saved_off_starts_with_emotes_off
  do
    initialize({ showTwitchEmotes = false })
    assert(Source.IsActive() == false, "the saved choice holds from the first paint")
  end

  -- test_an_unset_choice_starts_with_emotes_on
  do
    initialize({})
    assert(Source.IsActive() == true, "emotes are on by default")
  end

  SeenLevelEvents._reset()
  Fake.Uninstall()
end
