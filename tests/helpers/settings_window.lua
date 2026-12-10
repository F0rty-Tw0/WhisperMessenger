local SettingsWindow = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindow")

local SettingsWindowHelper = {}

-- A real settings window on a fake 1920 x 1080 UIParent, placed beside
-- messengerFrame.
function SettingsWindowHelper.New(factory, messengerFrame)
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(1920, 1080)
  return SettingsWindow.Create(factory, {
    parent = parent,
    nativeChrome = false,
    title = "Settings",
    state = {},
    getMessengerFrame = function()
      return messengerFrame
    end,
  })
end

return SettingsWindowHelper
