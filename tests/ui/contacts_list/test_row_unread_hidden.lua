local RowElements = require("WhisperMessenger.UI.ContactsList.RowElements")
local FakeUI = require("tests.helpers.fake_ui")

return function()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(260, 400)
  local row = factory.CreateFrame("Button", nil, parent)
  local badge = RowElements.createUnreadBadge(factory, row)

  -- test_hidden_count_shows_no_badge
  RowElements.updateUnreadBadge(row, { unreadCount = 3, unreadHidden = true })
  assert(badge.frame.shown == false, "a hidden count shows no badge")

  -- test_count_returns_when_no_longer_hidden
  RowElements.updateUnreadBadge(row, { unreadCount = 3 })
  assert(badge.frame.shown == true and badge.label.text == "3", "the count returns")
end
