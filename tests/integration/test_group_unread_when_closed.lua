local CompactRuntime = require("tests.helpers.compact_runtime")
local GroupChatIngest = require("WhisperMessenger.Core.Ingest.GroupChatIngest")

local COMMUNITY_EVENT = "CHAT_MSG_COMMUNITIES_CHANNEL"
local BN_CONVERSATION_EVENT = "CHAT_MSG_BN_CONVERSATION"
local EVENTS = { "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_RAID", "CHAT_MSG_INSTANCE_CHAT", COMMUNITY_EVENT, BN_CONVERSATION_EVENT }

local function receive(runtime, event, lineID)
  local payload = { text = "Anyone online?", playerName = "Jaina-Area52", guid = "Player-1-JAINA", lineID = lineID }
  if event == COMMUNITY_EVENT then
    payload.clubId, payload.streamId = "7", "1"
  elseif event == BN_CONVERSATION_EVENT then
    payload.conversationID = 3
  end
  local _, conversation = GroupChatIngest.HandleEvent(runtime, event, payload)
  return assert(conversation, event .. ": expected the line to be stored")
end

local function openChat(runtime, event)
  local chat = receive(runtime, event, 1)
  runtime.toggle()
  runtime.window.setTabMode("groups")
  assert(runtime.window.selectConversation(chat.conversationKey), event .. ": expected to select the chat")
  assert(chat.unreadCount == 0, event .. ": opening the chat should clear the first message")
  return chat
end

return function()
  for _, event in ipairs(EVENTS) do
    -- test_group_line_after_closing_the_selected_chat_stays_unread
    CompactRuntime.Run({ compactLayout = false }, function(runtime)
      local chat = openChat(runtime, event)
      runtime.toggle()
      receive(runtime, event, 2)
      assert(chat.unreadCount == 1, event .. ": closed chat should have one unread message, got " .. chat.unreadCount)
    end)

    -- test_group_line_in_the_visible_chat_is_read_immediately
    CompactRuntime.Run({ compactLayout = false }, function(runtime)
      local chat = openChat(runtime, event)
      receive(runtime, event, 2)
      assert(chat.unreadCount == 0, event .. ": a visible message should already be read, got " .. chat.unreadCount)
    end)
  end
end
