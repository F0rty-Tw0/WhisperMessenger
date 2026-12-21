local ConversationOpen = require("WhisperMessenger.Core.Ingest.ConversationOpen")

return function()
  -- test_selected_chat_counts_closed_when_the_window_says_so
  do
    local state = {
      activeConversationKey = "guild::knights",
      isConversationOpen = function()
        return false
      end,
    }
    assert(ConversationOpen.Is(state, "guild::knights") == false, "the window's answer wins over the selected key")
  end

  -- test_window_answer_is_asked_with_the_chat_key
  do
    local asked
    local state = {
      isConversationOpen = function(key)
        asked = key
        return true
      end,
    }
    assert(ConversationOpen.Is(state, "party::me") == true, "an open chat counts as open")
    assert(asked == "party::me", "the window is asked about that chat")
  end

  -- test_without_a_window_answer_the_selected_chat_counts_as_open
  do
    local state = { activeConversationKey = "raid::me" }
    assert(ConversationOpen.Is(state, "raid::me") == true, "the selected chat counts as open")
    assert(ConversationOpen.Is(state, "party::me") == false, "another chat does not")
  end
end
