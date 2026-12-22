-- Picking a quick reply: inserted at the cursor, and sent right away only
-- when the "Send quick replies right away" setting is on. Plus which buttons
-- the row reports as shown.
local Composer = require("WhisperMessenger.UI.Composer")
local ComposerLaunchers = require("WhisperMessenger.UI.Composer.ComposerLaunchers")
local FakeUI = require("tests.helpers.fake_ui")
local LauncherButton = require("WhisperMessenger.UI.Composer.LauncherButton")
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

-- The launchers alone, on an enabled row.
local function buildLaunchers()
  local factory = FakeUI.NewFactory()
  local pane = factory.CreateFrame("Frame", "pane", nil)
  local input = factory.CreateFrame("EditBox", nil, pane)
  return ComposerLaunchers.Create(factory, pane, input, { enabled = true })
end

local function assertShown(launchers, count, emoji, speech)
  local shown = launchers.shownButtons()
  local got = tostring(shown.count) .. "/" .. tostring(shown.emoji) .. "/" .. tostring(shown.speech)
  assert(shown.count == count and shown.emoji == emoji and shown.speech == speech, "shown buttons, got " .. got)
end

return function()
  -- test_new_row_shows_three_buttons
  assertShown(buildLaunchers(), 3, true, false)

  -- test_showing_speech_adds_a_button
  do
    local launchers = buildLaunchers()
    assert(launchers.setSpeechShown(true) == true, "showing it is a change")
    assertShown(launchers, 4, true, true)
    assert(launchers.speechButton:IsShown(), "the button shows")
  end

  -- test_showing_speech_again_goes_back_to_say
  do
    local launchers = buildLaunchers()
    launchers.setSpeechShown(true)
    launchers.speechButton.scripts.OnClick(launchers.speechButton)
    assert(launchers.getSpeech() == "YELL", "precondition: on Yell")
    assert(launchers.setSpeechShown(true) == false, "a shown button is no change")
    assert(launchers.getSpeech() == "SAY", "a Yell goes back to Say, got " .. tostring(launchers.getSpeech()))
  end

  -- test_hidden_speech_button_has_no_speech
  assert(buildLaunchers().getSpeech() == nil, "no speech while the button is hidden")

  -- test_speech_without_emoji_counts_three
  do
    local launchers = buildLaunchers()
    launchers.setSpeechShown(true)
    launchers.setEmojiShown(false)
    assertShown(launchers, 3, false, true)
  end

  -- test_disabling_the_row_drops_the_speech_highlight
  do
    local launchers = buildLaunchers()
    local hovered = true
    launchers.speechButton.paint = function(nextHovered)
      hovered = nextHovered
    end
    launchers.setEnabled(false)
    assert(hovered == false, "the highlight is gone")
  end

  -- test_theme_change_repaints_the_speech_button
  do
    local launchers = buildLaunchers()
    local button = launchers.speechButton
    local painted = false
    button.paint = function()
      painted = true
    end
    button.icon:SetTextColor(0, 0, 0, 1)
    launchers.refreshTheme()
    local red = button.icon:GetTextColor()
    assert(painted, "the highlight is painted again")
    assert(red == LauncherButton.IconColor()[1], "the mark takes the theme's icon color, got " .. tostring(red))
  end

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
