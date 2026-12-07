local FakeUI = require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local Layout = require("WhisperMessenger.UI.ChatBubble.Layout")
local RowSignature = require("WhisperMessenger.UI.ContactsList.RowSignature")

local function newItem()
  return {
    conversationKey = "me::WOW::alice",
    displayName = "Alice-Realm",
    lastPreview = "gg Kappa",
    unreadCount = 0,
    lastActivityAt = 100,
    channel = "WOW",
    conversation = { messages = {} },
  }
end

return function()
  -- test_turning_emotes_off_redraws_kept_bubbles
  do
    Fake.Install()
    local before = Layout.GetGeometryRevision()
    Source.SetEnabled(false)
    assert(Layout.GetGeometryRevision() > before, "the bubble revision moves")
    Fake.Uninstall()
  end

  -- test_turning_emotes_off_rebinds_contact_rows
  do
    Fake.Install()
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", nil, nil)
    local item = newItem()
    local options = {}
    local row = {}
    RowSignature.Store(row, item, RowSignature.Context(parent, options))
    assert(RowSignature.Matches(row, item, RowSignature.Context(parent, options)) == true, "unchanged rows match")
    Source.SetEnabled(false)
    assert(RowSignature.Matches(row, item, RowSignature.Context(parent, options)) == false, "the row rebinds")
    Fake.Uninstall()
  end
end
