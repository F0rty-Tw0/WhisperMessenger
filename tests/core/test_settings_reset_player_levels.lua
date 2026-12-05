local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local GeneralSettings = require("WhisperMessenger.UI.MessengerWindow.GeneralSettings")
local DisplayName = require("WhisperMessenger.Util.DisplayName")
local Localization = require("WhisperMessenger.Locale.Localization")

return function()
  Localization.Configure({ language = "enUS" })
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(600, 500)

  -- test_reset_of_general_page_turns_player_levels_back_on

  do
    DisplayName.Configure({ showPlayerLevels = false })
    local accountSettings = { showPlayerLevels = false }
    local onChange = SettingsHandler.Create({
      runtime = { store = { config = {}, conversations = {} } },
      accountSettings = accountSettings,
    })
    local settings = GeneralSettings.Create(factory, parent, accountSettings, { onChange = onChange })
    FindUI.click(FindUI.byLabel(settings.frame, "Reset to Defaults"))
    assert(accountSettings.showPlayerLevels == true, "reset saves player levels as on")
    assert(DisplayName.ShowPlayerLevels() == true, "reset shows player levels right away")
  end

  DisplayName.Configure({ showPlayerLevels = false })
end
