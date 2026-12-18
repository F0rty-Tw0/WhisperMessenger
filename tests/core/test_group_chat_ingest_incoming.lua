local Store = require("WhisperMessenger.Model.ConversationStore")
local Ingest = require("WhisperMessenger.Core.Ingest.GroupChatIngest")

return function()
  local state = { store = Store.New({}), localProfileId = "arthas-area52", localPlayerGuid = "Player-1-ME" }
  local function send(guid)
    return Ingest.HandleEvent(state, "CHAT_MSG_GUILD", { text = "Hello", playerName = "Jaina-Area52", guid = guid })
  end

  -- test_new_incoming_line_is_available_directly_to_the_router
  local _, guild, _, incoming = send("Player-1-JAINA")
  assert(incoming and incoming.text == "Hello" and incoming.direction == "in", "return the incoming line")

  -- test_a_visible_line_is_not_a_notification
  state.activeConversationKey = assert(guild).conversationKey
  assert(select(4, send("Player-1-JAINA")) == nil)

  -- test_a_self_echo_is_not_a_notification
  state.activeConversationKey = nil
  assert(select(4, send("Player-1-ME")) == nil)
end
