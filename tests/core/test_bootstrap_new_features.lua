local FakeUI = require("tests.helpers.fake_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

-- Logs in with these saved account settings and returns them.
local function logIn(settings)
  local savedParent, savedSlash = rawget(_G, "UIParent"), rawget(_G, "SlashCmdList")
  local factory = FakeUI.NewFactory()
  rawset(_G, "UIParent", factory.CreateFrame("Frame", "UIParent", nil))
  rawset(_G, "SlashCmdList", {})
  local ok, err = pcall(Bootstrap.Initialize, factory, {
    localProfileId = "me",
    accountState = { schemaVersion = 1, conversations = {}, settings = settings },
    characterState = { window = { x = 0, y = 0, width = 900, height = 560 }, icon = {} },
  })
  rawset(_G, "UIParent", savedParent)
  rawset(_G, "SlashCmdList", savedSlash)
  assert(ok, err)
  return settings
end

return function()
  NewFeatureRig.UseFirstFeatures()

  -- test_a_new_install_has_nothing_new
  do
    local settings = logIn({})
    assert(not Tracker.IsUnseen("nearby"), "everything is new to a new player, so nothing is marked")
    assert(settings.seenNewFeatures.nearby == true, "and it stays that way at the next login")
  end

  -- test_an_updated_account_has_the_new_features_unseen
  do
    logIn({ patchNotesSeenVersion = "2.2.4" })
    assert(Tracker.IsUnseen("nearby"), "a player who updated is shown the new features")
  end

  Tracker.Configure(nil)
end
