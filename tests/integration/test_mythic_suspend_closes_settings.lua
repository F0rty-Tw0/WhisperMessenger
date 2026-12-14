-- Starting a Mythic+ key closes the settings window through the real
-- Bootstrap wiring, not only in the suspend controller on its own.
local Bootstrap = require("WhisperMessenger.Bootstrap")
local FakeUI = require("tests.helpers.fake_ui")

return function()
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  local savedSlashCmdList = _G.SlashCmdList
  local savedSlash1 = _G.SLASH_WHISPERMESSENGER1
  local savedSlash2 = _G.SLASH_WHISPERMESSENGER2

  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.SlashCmdList = {}
  _G.SLASH_WHISPERMESSENGER1 = nil
  _G.SLASH_WHISPERMESSENGER2 = nil

  local ok, err = pcall(function()
    local runtime = Bootstrap.Initialize(factory, {
      accountState = { schemaVersion = 1, conversations = {} },
      characterState = {
        window = { x = 0, y = 0, width = 900, height = 560, minimized = false },
        icon = { anchorPoint = "TOPLEFT", relativePoint = "TOPLEFT", x = 25, y = -40 },
      },
      localProfileId = "me",
    })

    -- test_suspend_closes_open_settings_through_bootstrap
    runtime.toggle()
    local window = assert(runtime.window, "window created on toggle")
    window.setOptionsVisible(true)
    assert(window.settingsWindow.isShown(), "settings open before the key")

    runtime.suspend()
    assert(not window.settingsWindow.isShown(), "test_suspend_closes_open_settings_through_bootstrap: settings closed")

    runtime.resume()
  end)

  _G.UIParent = savedUIParent
  _G.SlashCmdList = savedSlashCmdList
  _G.SLASH_WHISPERMESSENGER1 = savedSlash1
  _G.SLASH_WHISPERMESSENGER2 = savedSlash2
  assert(ok, err)
end
