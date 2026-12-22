-- The Say / Yell button from the click to the game's send call: the real
-- composer, selection sync and send policy, with only SendChatMessage stubbed.
local ChatGateway = require("WhisperMessenger.Transport.ChatGateway")
local Composer = require("WhisperMessenger.UI.Composer")
local FakeUI = require("tests.helpers.fake_ui")
local GroupSendPolicy = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GroupSendPolicy")
local SelectionSync = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SelectionSync")
local SlashCommand = require("WhisperMessenger.UI.Composer.SlashCommand")

local PROFILE = "arthas-area52"
local NEARBY = { conversationKey = "channel::arthas-area52::nearby", displayName = "Nearby", channel = "CHANNEL" }
local TRADE = { conversationKey = "channel::arthas-area52::trade", displayName = "Trade", channel = "CHANNEL" }
local WHISPER = { conversationKey = "me::WOW::jaina", displayName = "Jaina", channel = "WOW" }

-- env.sent: what reached the game; env.payloads: what the composer handed over;
-- env.nav: gamepad rescans; env.ticked: the Nearby setting.
local function build()
  local env = { sent = {}, payloads = {}, nav = 0 }
  local settings = { enabledChannels = { nearby = true } }
  local runtime = {
    localProfileId = PROFILE,
    accountState = { settings = settings },
    store = { conversations = {} },
    chatApi = {
      SendChatMessage = function(text, chatType)
        env.sent[#env.sent + 1] = { text = text, chatType = chatType }
      end,
    },
  }
  local policy = GroupSendPolicy.Create({ runtime = runtime, chatGateway = ChatGateway })
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "parent", nil)
  parent:SetSize(600, 44)
  local target = {}
  local composer = Composer.Create(
    factory,
    parent,
    target,
    function(payload)
      env.payloads[#env.payloads + 1] = payload
      return policy.shouldRoutePayload(payload) and policy.sendPayload(payload)
    end,
    nil,
    nil,
    nil,
    {
      getQuickReplies = function()
        return { "brb" }
      end,
      getSendQuickReplyOnPick = function()
        return true
      end,
      onNavTargetsChanged = function()
        env.nav = env.nav + 1
      end,
    }
  )
  env.composer = composer
  function env.select(contact)
    SelectionSync.SyncComposerSelectedContact(target, contact, composer, nil)
    SelectionSync.SetComposerEnabled(composer, contact, nil)
  end
  function env.refuseSends()
    settings.enabledChannels.nearby = false
  end
  function env.clickSpeech()
    composer.speechButton.scripts.OnClick(composer.speechButton)
  end
  function env.hoverSpeech()
    composer.speechButton.scripts.OnEnter(composer.speechButton)
  end
  function env.enter(text)
    composer.input:SetText(text)
    composer.input.scripts.OnEnterPressed(composer.input)
  end
  return env
end

local function buildOnYell()
  local env = build()
  env.select(NEARBY)
  env.clickSpeech()
  assert(env.composer.speechButton.current() == "YELL", "precondition: the button is on Yell")
  return env
end

-- Runs body with a stand-in for the game's tooltip; body gets isShown() and
-- the tooltip.
local function withTooltip(body)
  local shown, owner = false, nil
  local saved = rawget(_G, "GameTooltip")
  rawset(_G, "GameTooltip", {
    SetOwner = function(_self, nextOwner)
      owner = nextOwner
    end,
    IsOwned = function(_self, frame)
      return shown and owner == frame
    end,
    SetText = function() end,
    AddLine = function() end,
    Show = function()
      shown = true
    end,
    Hide = function()
      shown = false
    end,
  })
  body(function()
    return shown
  end, _G.GameTooltip)
  rawset(_G, "GameTooltip", saved)
end

return function()
  -- test_button_shows_only_in_nearby
  do
    local env = build()
    local button = env.composer.speechButton
    assert(not button:IsShown(), "hidden with no chat selected")
    env.select(NEARBY)
    assert(button:IsShown() and env.nav == 1, "Nearby shows it and tells the gamepad, got " .. env.nav)
    assert(env.composer.box.width == 464, "the box makes room for it, got " .. tostring(env.composer.box.width))
    env.select(TRADE)
    assert(not button:IsShown() and env.nav == 2, "Trade hides it and tells the gamepad, got " .. env.nav)
    assert(env.composer.box.width == 494, "the box takes the room back, got " .. tostring(env.composer.box.width))
    env.select(WHISPER)
    assert(not button:IsShown() and env.nav == 2, "a whisper keeps it hidden")
  end

  -- test_click_keeps_the_cursor_in_the_text_box
  do
    local env = build()
    env.select(NEARBY)
    env.composer.input:ClearFocus()
    env.clickSpeech()
    assert(env.composer.input:HasFocus(), "the cursor is in the text box after a click")
  end

  -- test_yell_goes_out_once_then_back_to_say
  do
    local env = buildOnYell()
    env.enter("hi")
    assert(#env.sent == 1 and env.sent[1].text == "hi" and env.sent[1].chatType == "YELL", "the message is yelled")
    assert(env.composer.input:GetText() == "", "the box is empty")
    assert(env.composer.speechButton.current() == "SAY", "the button is back at Say")
    env.enter("again")
    assert(env.sent[2].chatType == "SAY", "the next message is said, got " .. tostring(env.sent[2].chatType))
  end

  -- test_refused_send_keeps_text_and_yell
  do
    local env = buildOnYell()
    env.refuseSends()
    env.enter("hi")
    assert(#env.payloads == 1 and #env.sent == 0, "precondition: the send was tried and refused")
    assert(env.composer.input:GetText() == "hi", "the text stays")
    assert(env.composer.speechButton.current() == "YELL", "and so does Yell")
  end

  -- test_another_chat_and_back_is_say
  do
    local env = buildOnYell()
    env.select(TRADE)
    env.select(NEARBY)
    assert(env.composer.speechButton.current() == "SAY", "another chat puts it back to Say")
  end

  -- test_disabling_the_box_keeps_yell
  do
    local env = buildOnYell()
    env.composer.setEnabled(false)
    env.clickSpeech()
    env.composer.setEnabled(true)
    env.select(NEARBY)
    assert(env.composer.speechButton.current() == "YELL", "a pause with the chat open keeps Yell")
  end

  -- test_a_new_line_keeps_the_tooltip_under_the_mouse
  do
    local env = build()
    env.select(NEARBY)
    local afterLine, afterPause
    withTooltip(function(isShown)
      env.hoverSpeech()
      -- What the window does for every line that arrives in the open chat.
      env.select(NEARBY)
      afterLine = isShown()
      SelectionSync.SetComposerEnabled(env.composer, NEARBY, "Paused")
      afterPause = isShown()
    end)
    assert(afterLine, "a new line leaves the tooltip up")
    assert(not afterPause, "switching the box off takes it away")
  end

  -- test_a_sent_yell_takes_the_yell_tooltip_away
  do
    local env = buildOnYell()
    local beforeSend, afterSend
    withTooltip(function(isShown)
      env.hoverSpeech()
      beforeSend = isShown()
      env.enter("hi")
      afterSend = isShown()
    end)
    assert(beforeSend, "precondition: the tooltip is up")
    assert(not afterSend, "the button is back at Say, so the Yell tooltip is gone")
  end

  -- test_a_sent_yell_leaves_another_tooltip_alone
  do
    local env = buildOnYell()
    local afterSend
    withTooltip(function(isShown, tooltip)
      tooltip:SetOwner(env.composer.input)
      tooltip:Show()
      env.enter("hi")
      afterSend = isShown()
    end)
    assert(afterSend, "a tooltip of something else stays up")
  end

  -- test_button_sits_left_of_the_quick_replies
  do
    local env = build()
    local composer = env.composer
    env.select(NEARBY)
    local point, neighbor = composer.speechButton:GetPoint()
    assert(point == "RIGHT" and neighbor == composer.quickReplyButton, "left of the quick replies, got " .. tostring(point))
    composer.setEmojiButtonShown(false)
    point, neighbor = composer.speechButton:GetPoint()
    assert(point == "RIGHT" and neighbor == composer.quickReplyButton, "and still without the emoji button")
    local _, quickNeighbor = composer.quickReplyButton:GetPoint()
    assert(quickNeighbor == composer.sendButton, "the quick replies move next to Send")
  end

  -- test_slash_command_goes_back_to_say
  do
    local env = buildOnYell()
    local originalRun = SlashCommand.Run
    rawset(SlashCommand, "Run", function()
      return true
    end)
    env.enter("/dance")
    rawset(SlashCommand, "Run", originalRun)
    assert(#env.payloads == 0, "the command is not sent as chat")
    assert(env.composer.speechButton.current() == "SAY", "a run command puts it back to Say")
  end

  -- test_quick_reply_on_yell_is_yelled
  do
    local env = buildOnYell()
    local composer = env.composer
    composer.quickReplyButton.scripts.OnClick(composer.quickReplyButton)
    local row = composer.quickReplyPicker.rows[1]
    row.scripts.OnClick(row)
    assert(#env.sent == 1 and env.sent[1].text == "brb" and env.sent[1].chatType == "YELL", "the quick reply is yelled")
  end

  -- test_whisper_payload_has_no_speech
  do
    local env = buildOnYell()
    env.select(WHISPER)
    env.enter("psst")
    assert(#env.payloads == 1 and env.payloads[1].speech == nil, "a whisper carries no speech, got " .. tostring(env.payloads[1].speech))
  end
end
