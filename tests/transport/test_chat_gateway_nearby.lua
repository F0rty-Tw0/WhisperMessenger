local ChatGateway = require("WhisperMessenger.Transport.ChatGateway")

-- Nearby is not a joined channel: it has no number, so it can always send, and
-- goes out as a say or a yell.
local NEARBY_KEY = "channel::arthas-area52::nearby"

local function makeApi(sent)
  return {
    SendChatMessage = function(text, chatType, _, target)
      sent[#sent + 1] = { text = text, chatType = chatType, target = target }
    end,
  }
end

local function withGlobals(globals, fn)
  local saved = {}
  for name, value in pairs(globals) do
    saved[name] = rawget(_G, name)
    rawset(_G, name, value)
  end
  local ok, err = pcall(fn)
  for name in pairs(globals) do
    rawset(_G, name, saved[name])
  end
  assert(ok, err)
end

local function noChannels() end

local function sendNearby(speech)
  local sent = {}
  withGlobals({ GetChannelList = noChannels }, function()
    ChatGateway.Send(makeApi(sent), { channel = "CHANNEL", conversationKey = NEARBY_KEY, speech = speech }, "hi")
  end)
  assert(#sent == 1 and sent[1].text == "hi", "one message with the typed text goes out")
  assert(sent[1].target == nil, "a say or yell has no target, got " .. tostring(sent[1].target))
  return sent[1].chatType
end

return function()
  local nearby = { channel = "CHANNEL", conversationKey = NEARBY_KEY }

  -- test_can_send_nearby_without_a_joined_channel
  withGlobals({ GetChannelList = noChannels }, function()
    assert(ChatGateway.CanSend(makeApi({}), nearby) == true, "Nearby can send whenever a chat sender exists")
  end)

  -- test_cannot_send_nearby_without_a_chat_sender
  withGlobals({ GetChannelList = noChannels, C_ChatInfo = {} }, function()
    assert(ChatGateway.CanSend({}, nearby) == false, "Nearby cannot send without a chat sender")
  end)

  -- test_nearby_without_speech_is_said
  assert(sendNearby(nil) == "SAY", "a payload without speech is a say")

  -- test_nearby_yell_is_yelled
  assert(sendNearby("YELL") == "YELL", "a yell payload is a yell")

  -- test_nearby_with_unknown_speech_is_said
  assert(sendNearby("GUILD") == "SAY", "any other speech is a say")

  -- test_trade_still_uses_its_live_number
  do
    local sent = {}
    withGlobals({
      GetChannelList = function()
        return 1, "General", false, 3, "Trade", false
      end,
    }, function()
      local trade = {
        channel = "CHANNEL",
        conversationKey = "channel::arthas-area52::trade",
        channelIndex = 5,
        channelBaseName = "Trade - Stormwind City",
      }
      assert(ChatGateway.CanSend(makeApi({}), trade) == true, "a joined channel can send")
      ChatGateway.Send(makeApi(sent), trade, "WTB ore")
    end)
    assert(#sent == 1 and sent[1].chatType == "CHANNEL", "Trade goes out as a channel message")
    assert(sent[1].target == 3, "the live channel number is used, got " .. tostring(sent[1].target))
  end
end
