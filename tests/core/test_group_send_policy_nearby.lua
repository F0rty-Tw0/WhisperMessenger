local ChatGateway = require("WhisperMessenger.Transport.ChatGateway")
local GroupSendPolicy = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GroupSendPolicy")

-- Sending from the Nearby chat: open while the character has Nearby ticked, and
-- the say or yell choice on the payload survives.
local NEARBY_KEY = "channel::arthas-area52::nearby"
local FOREIGN_KEY = "channel::thrall-draenor::nearby"
local TURN_ON = "Turn on Nearby in Options > Chats to talk here."
local READ_ONLY = "Another character's history — read-only."

local function makePolicy(ticked, sendChatMessage)
  local conversation = {
    conversationKey = NEARBY_KEY,
    channel = "CHANNEL",
    ownerProfileId = "arthas-area52",
  }
  local runtime = {
    localProfileId = "arthas-area52",
    accountState = { settings = { enabledChannels = { nearby = ticked } } },
    store = { conversations = { [NEARBY_KEY] = conversation } },
    chatApi = { SendChatMessage = sendChatMessage },
  }
  return GroupSendPolicy.Create({ runtime = runtime, chatGateway = ChatGateway }), conversation, runtime
end

local function recordInto(sent)
  return function(text, chatType, _, target)
    sent[#sent + 1] = { text = text, chatType = chatType, target = target }
  end
end

local function yell()
  return { channel = "CHANNEL", conversationKey = NEARBY_KEY, text = "hi", speech = "YELL" }
end

return function()
  -- test_ticked_nearby_shows_no_notice
  do
    local policy, conversation = makePolicy(true, recordInto({}))
    assert(policy.getNotice(conversation) == nil, "a ticked Nearby is open, got: " .. tostring(policy.getNotice(conversation)))
  end

  -- test_ticked_nearby_keeps_the_yell_choice
  do
    local sent = {}
    local policy = makePolicy(true, recordInto(sent))
    assert(policy.sendPayload(yell()) == true, "the send is accepted")
    assert(#sent == 1 and sent[1].text == "hi", "one message goes out")
    assert(sent[1].chatType == "YELL", "it is a yell, got " .. tostring(sent[1].chatType))
  end

  -- test_unticked_nearby_says_where_to_turn_it_on
  -- Unticked by the player, or never decided.
  for _, enabledChannels in ipairs({ { nearby = false }, {} }) do
    local policy, conversation, runtime = makePolicy(true, recordInto({}))
    runtime.accountState.settings.enabledChannels = enabledChannels
    assert(policy.getNotice(conversation) == TURN_ON, "got: " .. tostring(policy.getNotice(conversation)))
  end

  -- test_unticked_nearby_refuses_to_send
  do
    local sent = {}
    local policy = makePolicy(false, recordInto(sent))
    assert(policy.sendPayload(yell()) == false, "the send is refused")
    assert(#sent == 0, "nothing goes out")
  end

  -- test_other_characters_nearby_is_read_only
  for _, ticked in ipairs({ true, false }) do
    local policy, conversation = makePolicy(ticked, recordInto({}))
    conversation.conversationKey = FOREIGN_KEY
    conversation.ownerProfileId = "thrall-draenor"
    assert(policy.getNotice(conversation) == READ_ONLY, "got: " .. tostring(policy.getNotice(conversation)))
  end

  -- test_failed_nearby_send_is_reported
  do
    local attempts = 0
    local policy = makePolicy(true, function()
      attempts = attempts + 1
      error("blocked")
    end)
    assert(policy.sendPayload(yell()) == false, "a send that raises is a failed send")
    assert(attempts == 1, "the send is tried once, got " .. attempts)
  end
end
