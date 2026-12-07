require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local SettingReactions = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingReactions")
local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")

local function createHandler()
  local accountSettings = {}
  local counts = { refreshes = 0 }
  local runtime = {
    store = { config = {} },
    refreshWindow = function()
      counts.refreshes = counts.refreshes + 1
      counts.activeAtRefresh = Source.IsActive()
    end,
  }
  local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings, fonts = {} })
  return onChange, accountSettings, counts
end

return function()
  Fake.Install()

  -- test_switching_it_off_saves_stops_emotes_and_repaints
  do
    local onChange, accountSettings, counts = createHandler()
    onChange("showTwitchEmotes", false)
    assert(accountSettings.showTwitchEmotes == false, "the choice is saved")
    assert(Source.IsActive() == false, "emotes stop")
    assert(counts.refreshes == 1, "the open window repaints once")
    assert(counts.activeAtRefresh == false, "the repaint already sees emotes off")
  end

  -- test_switched_off_emote_names_stay_plain_text
  do
    assert(ReactionAssets.FormatTextForDisplay("Kappa") == "Kappa", "no emote markup while off")
  end

  -- test_switching_it_on_starts_emotes
  do
    local onChange = createHandler()
    onChange("showTwitchEmotes", true)
    assert(Source.IsActive() == true, "emotes start")
  end

  -- test_other_keys_leave_emotes_alone
  do
    SettingReactions.TwitchEmotesSetting.Apply("showEmojiButton", false)
    assert(Source.IsActive() == true, "other keys are ignored")
  end

  Fake.Uninstall()
end
