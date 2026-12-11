-- Picking a quick reply: inserted at the cursor, and sent right away only
-- when the "Send quick replies right away" setting is on.
local Composer = require("WhisperMessenger.UI.Composer")
local FakeUI = require("tests.helpers.fake_ui")
local TextLimits = require("WhisperMessenger.Util.TextLimits")

-- options.sendOnPick: the setting. options.result: what onSend returns.
local function build(options)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "parent", nil)
  parent:SetSize(600, 50)
  local contact = { conversationKey = "me::WOW::arthas", displayName = "Arthas", channel = "WOW" }
  local sends = {}
  local composerOptions = {
    getQuickReplies = function()
      return { "brb" }
    end,
    getSendQuickReplyOnPick = function()
      return options.sendOnPick
    end,
  }
  local composer = Composer.Create(factory, parent, contact, function(payload)
    table.insert(sends, payload.text)
    return options.result
  end, nil, nil, nil, composerOptions)
  composer.setMaxBytes("WOW")
  return composer, sends
end

local function pickQuickReply(composer)
  composer.quickReplyButton.scripts.OnClick(composer.quickReplyButton)
  local row = composer.quickReplyPicker.rows[1]
  row.scripts.OnClick(row)
end

return function()
  -- test_setting_off_inserts_without_sending
  do
    local composer, sends = build({ sendOnPick = false })
    pickQuickReply(composer)
    assert(composer.input:GetText() == "brb", "the reply is inserted, got " .. tostring(composer.input:GetText()))
    assert(#sends == 0, "nothing is sent while the setting is off")
  end

  -- test_setting_on_sends_the_reply_once
  do
    local composer, sends = build({ sendOnPick = true })
    pickQuickReply(composer)
    assert(#sends == 1, "the reply is sent once, got " .. #sends)
    assert(sends[1] == "brb", "the reply text is sent, got " .. tostring(sends[1]))
    assert(composer.input:GetText() == "", "the box clears after the send")
  end

  -- test_setting_on_sends_typed_text_with_the_reply
  do
    local composer, sends = build({ sendOnPick = true })
    composer.input:SetText("ok ")
    pickQuickReply(composer)
    assert(sends[1] == "ok brb", "the whole box goes out as one message, got " .. tostring(sends[1]))
  end

  -- test_refused_send_keeps_the_reply_in_the_box
  do
    local composer, sends = build({ sendOnPick = true, result = false })
    pickQuickReply(composer)
    assert(#sends == 1, "the send was tried")
    assert(composer.input:GetText() == "brb", "a refused send leaves the reply in the box")
  end

  -- test_reply_that_does_not_fit_sends_nothing
  do
    local composer, sends = build({ sendOnPick = true })
    local typed = string.rep("a", TextLimits.LONG_MESSAGE_MAX_BYTES - 2)
    composer.input:SetText(typed)
    pickQuickReply(composer)
    assert(#sends == 0, "a reply that does not fit must not send the typed text without it, sent " .. #sends)
    assert(composer.input:GetText() == typed, "the typed text stays in the box")
  end
end
