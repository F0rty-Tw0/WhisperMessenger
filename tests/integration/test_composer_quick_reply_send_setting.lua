-- The saved "Send quick replies right away" setting reaches the composer
-- and is read live, like the other composer settings.

local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")
local FakeUI = require("tests.helpers.fake_ui")

local function makeWindow(settingsConfig, sends)
  return MessengerWindow.Create(FakeUI.NewFactory(), {
    title = "WhisperMessenger",
    contacts = {},
    selectedContact = { conversationKey = "me::WOW::arthas", displayName = "Arthas", channel = "WOW" },
    settingsConfig = settingsConfig,
    onSend = function(payload)
      table.insert(sends, payload.text)
      return true
    end,
  })
end

local function pickQuickReply(composer)
  composer.quickReplyButton.scripts.OnClick(composer.quickReplyButton)
  local row = composer.quickReplyPicker.rows[1]
  row.scripts.OnClick(row)
end

return function()
  -- test_setting_on_sends_the_picked_reply
  do
    local sends = {}
    local window = makeWindow({ sendQuickReplyOnPick = true, quickReplies = { "brb" } }, sends)
    pickQuickReply(window.composer)
    assert(sends[1] == "brb", "the setting must reach the composer, got " .. tostring(sends[1]))
  end

  -- test_setting_read_live
  do
    local sends = {}
    local settingsConfig = { sendQuickReplyOnPick = true, quickReplies = { "brb" } }
    local window = makeWindow(settingsConfig, sends)
    settingsConfig.sendQuickReplyOnPick = false
    pickQuickReply(window.composer)
    assert(#sends == 0, "turning the setting off must apply without a rebuild")
    assert(window.composer.input:GetText() == "brb", "the reply is still inserted")
  end
end
