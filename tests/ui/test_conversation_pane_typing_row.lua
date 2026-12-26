-- While the peer types, the chat ends in a "..." bubble laid out exactly
-- like the message they are about to send.

local ConversationPane = require("WhisperMessenger.UI.ConversationPane")
local FakeUI = require("tests.helpers.fake_ui")
local ScrollView = require("WhisperMessenger.UI.ScrollView")
local Theme = require("WhisperMessenger.UI.Theme")
local TranscriptRows = require("WhisperMessenger.UI.ConversationPane.TranscriptRows")
local TypingBubble = require("WhisperMessenger.UI.ChatBubble.TypingBubble")

local NOW = 100000

local function line(direction, text, sentAt)
  return {
    direction = direction,
    kind = "user",
    playerName = "Arthas-Area52",
    classTag = "MAGE",
    channel = "WOW",
    sentAt = sentAt or NOW,
    text = text,
  }
end

local function history(count)
  local messages = {}
  for index = 1, count do
    messages[index] = line(index % 3 == 0 and "out" or "in", "message " .. index)
  end
  return messages
end

local function makeContact(overrides)
  local contact = {
    displayName = "Arthas-Area52",
    conversationKey = "wow::WOW::arthas-area52",
    channel = "WOW",
    classTag = "MAGE",
    isTyping = true,
  }
  for key, value in pairs(overrides or {}) do
    contact[key] = value
  end
  return contact
end

local function openPane(contact, messages)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "Parent", nil)
  parent:SetSize(600, 420)
  local conversation = { messages = messages }
  return ConversationPane.Create(factory, parent, contact, conversation), conversation
end

local function lastRow(view)
  local rows = view.transcript._virtualState.rows
  return rows[#rows]
end

local function typingShown(view)
  local row = lastRow(view)
  return row ~= nil and row.message.kind == "typing"
end

-- The sender label and picture drawn for a row, if any.
local function rowParts(view, row)
  local label, icon
  local active = view.transcript.content._activeFrames
  for index = row.frameFirst, row.frameLast do
    local frame = active[index]
    label = frame._wmSenderNameFS and frame or label
    icon = frame._wmCircularIconTexture and frame or icon
  end
  return label, icon
end

return function()
  local originalTime = rawget(_G, "time")
  rawset(_G, "time", function()
    return NOW
  end)

  -- test_no_typing_row_while_peer_is_idle
  do
    local view = openPane(makeContact({ isTyping = false }), history(2))
    assert(not typingShown(view), "nothing extra in the chat")
  end

  -- test_typing_after_my_message_shows_name_and_picture
  do
    local view = openPane(makeContact(), { line("in", "hi"), line("out", "hey") })
    assert(typingShown(view), "the chat ends in the typing bubble")
    local label, icon = rowParts(view, lastRow(view))
    assert(label and string.find(label._wmSenderNameFS:GetText(), "Arthas", 1, true), "their name is above it")
    assert(icon and icon._wmCircularIconTexture:GetTexture() == Theme.ClassIcon("MAGE"), "their picture is beside it")
  end

  -- test_typing_label_has_no_time
  do
    local view = openPane(makeContact(), { line("out", "hey") })
    local label = rowParts(view, lastRow(view))
    assert(label._wmSenderTimeFS:GetText() == "", "nothing was sent yet, got " .. tostring(label._wmSenderTimeFS:GetText()))
  end

  -- test_typing_right_after_their_message_joins_its_group
  do
    local view = openPane(makeContact(), { line("out", "hey"), line("in", "hi") })
    local row = lastRow(view)
    local label, icon = rowParts(view, row)
    assert(label == nil and icon == nil, "no second name and picture")
    assert(row.height == Theme.LAYOUT.BUBBLE_SPACING + TypingBubble.Height(), "tucked under their message, got " .. row.height)
  end

  -- test_typing_long_after_their_message_opens_a_group
  do
    local view = openPane(makeContact(), { line("in", "hi", NOW - 600) })
    assert(rowParts(view, lastRow(view)) ~= nil, "their name shows again after a pause")
  end

  -- test_battle_net_friend_typing_after_me_shows_friend_name
  do
    local contact = makeContact({ channel = "BN", displayName = "Jaina#1234", conversationKey = "bn" })
    local view = openPane(contact, { line("out", "hey") })
    local label = rowParts(view, lastRow(view))
    assert(string.find(label._wmSenderNameFS:GetText(), "Jaina", 1, true), "friend's name, got " .. label._wmSenderNameFS:GetText())
  end

  -- test_typing_does_not_touch_the_saved_chat
  do
    local messages = history(4)
    openPane(makeContact(), messages)
    assert(#messages == 4, "the typing row is never stored")
  end

  -- test_refresh_while_typing_keeps_the_bubble
  do
    local contact = makeContact()
    local view, conversation = openPane(contact, history(2))
    local message, frames = lastRow(view).message, lastRow(view).frames
    local first = frames[#frames]
    ConversationPane.Refresh(view, contact, conversation)
    assert(lastRow(view).message == message, "same row")
    assert(lastRow(view).frames[#lastRow(view).frames] == first, "same frame, so the dots do not restart")
  end

  -- test_bubble_goes_away_when_typing_stops
  do
    local contact = makeContact()
    local view, conversation = openPane(contact, history(2))
    contact.isTyping = false
    ConversationPane.Refresh(view, contact, conversation)
    assert(not typingShown(view) and #view.transcript._virtualState.rows == 2, "only the messages are left")
  end

  -- test_typing_stays_in_view_at_the_end_of_a_long_chat
  do
    local contact = makeContact({ isTyping = false })
    local view, conversation = openPane(contact, history(80))
    contact.isTyping = true
    ConversationPane.Refresh(view, contact, conversation)
    local row = lastRow(view)
    local transcript = view.transcript
    local gap = ScrollView.GetOffset(transcript) + transcript.scrollFrame:GetHeight() - (row.offset + row.height)
    assert(gap == TranscriptRows.CONTENT_PAD, "bubble rests on the bottom pad, got " .. gap)
  end

  -- test_typing_does_not_move_someone_reading_history
  do
    local contact = makeContact({ isTyping = false })
    local view, conversation = openPane(contact, history(80))
    ScrollView.SetVerticalScroll(view.transcript, 0)
    contact.isTyping = true
    ConversationPane.Refresh(view, contact, conversation)
    assert(ScrollView.GetOffset(view.transcript) == 0, "stays where they were, got " .. ScrollView.GetOffset(view.transcript))
  end

  -- test_typing_shows_in_an_empty_chat
  do
    local view = openPane(makeContact(), {})
    assert(typingShown(view), "works before the first message")
  end

  rawset(_G, "time", originalTime)
end
