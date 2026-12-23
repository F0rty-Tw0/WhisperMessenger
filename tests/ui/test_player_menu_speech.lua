local PlayerMenu = require("WhisperMessenger.UI.ChatBubble.PlayerMenu")

-- The chat type the sender's menu passes on for "Report".
local function reportedChatType(message)
  local opened
  local stub = {
    Open = function(item)
      opened = item
      return true
    end,
  }
  message.direction = "in"
  message.playerName = "Thrall-Doomhammer"
  assert(PlayerMenu.Open(message, nil, stub) == true, "expected the menu to open")
  return opened.chatType
end

local function assertChatType(message, expected)
  local actual = reportedChatType(message)
  assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

return function()
  -- test_yell_line_reports_as_yell
  assertChatType({ channel = "CHANNEL", speech = "YELL" }, "YELL")

  -- test_say_line_reports_as_say
  assertChatType({ channel = "CHANNEL", speech = "SAY" }, "SAY")

  -- test_trade_line_reports_as_channel
  assertChatType({ channel = "CHANNEL" }, "CHANNEL")

  -- test_whisper_reports_no_chat_type
  assertChatType({ channel = "WOW" }, nil)
end
