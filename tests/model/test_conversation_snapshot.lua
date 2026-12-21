local ConversationSnapshot = require("WhisperMessenger.Model.ConversationSnapshot")

local SEND_FIELDS = {
  "conversationKey",
  "displayName",
  "battleTag",
  "channel",
  "bnetAccountID",
  "conversationID",
  "guid",
  "gameAccountName",
}

return function()
  local function test_send_payload_copies_contact_send_fields()
    local contact = {
      conversationKey = "bnet::7",
      displayName = "Thrall",
      battleTag = "Thrall#1234",
      channel = "BN",
      bnetAccountID = 7,
      conversationID = 3,
      guid = "Player-1",
      gameAccountName = "Thrall-Area52",
      unreadCount = 4,
    }

    local payload = ConversationSnapshot.SendPayload(contact, "hi")

    assert(payload.target == contact.displayName, "target is the display name")
    assert(payload.text == "hi", "text is passed through")
    for _, field in ipairs(SEND_FIELDS) do
      assert(payload[field] == contact[field], field .. " comes from the contact")
    end
    assert(payload.unreadCount == nil, "non-send contact fields stay out")
  end

  local function test_build_marks_a_switched_off_chat_type()
    local off = { showUnreadGuild = false }
    local snapshot = ConversationSnapshot.Build("g", { channel = "GUILD", unreadCount = 2 }, off)

    assert(snapshot.unreadHidden == true, "guild switched off: count hidden")
    assert(snapshot.unreadCount == 2, "the real count stays")
    assert(ConversationSnapshot.Build("g", { channel = "GUILD" }, {}).unreadHidden == nil, "unset: count shown")
  end

  local function test_build_leaves_a_message_request_visible()
    local settings = { showUnreadWhispers = false, requestsInbox = true }
    local snapshot = ConversationSnapshot.Build("w", { channel = "WHISPER", request = true }, settings)

    assert(snapshot.isRequest == true and snapshot.unreadHidden == nil, "requests keep their own counter")
  end

  test_send_payload_copies_contact_send_fields()
  test_build_marks_a_switched_off_chat_type()
  test_build_leaves_a_message_request_visible()
end
