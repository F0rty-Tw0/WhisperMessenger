local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- While the open contact types, the transcript ends in a display-only
-- message of kind "typing". As a row like any other it gets the name,
-- picture, grouping, fading and scrolling of the message they will send.
local TypingRow = {}

-- Typing right after their own line, they most likely go on as the same
-- character, so the row takes that line's sender and joins its group.
-- Anywhere else it shows the contact.
local function senderOf(messages, contact)
  local last = messages[#messages]
  if last and last.direction == "in" and last.kind == "user" then
    return last.playerName, last.channel, last.classTag or contact.classTag, last.senderDisplayName
  end
  return contact.displayName, contact.channel, contact.classTag, nil
end

-- The same table while the same sender types: the transcript follows rows by
-- message, so a new one each refresh would restart the dots.
local function typingMessage(transcript, messages, contact)
  local playerName, channel, classTag, senderDisplayName = senderOf(messages, contact)
  local message = transcript._typingMessage
  if message and message.playerName == playerName and message.channel == channel and message.classTag == classTag then
    return message
  end
  local last = messages[#messages]
  message = {
    kind = "typing",
    direction = "in",
    playerName = playerName,
    senderDisplayName = senderDisplayName,
    channel = channel,
    classTag = classTag,
    sentAt = type(_G.time) == "function" and _G.time() or (last and last.sentAt) or 0,
  }
  transcript._typingMessage = message
  return message
end

-- messages, plus the typing row while the contact types. The conversation's
-- own list is never touched.
function TypingRow.ForPane(transcript, messages, contact)
  if contact == nil or contact.isTyping ~= true then
    transcript._typingMessage = nil
    return messages
  end
  local shown = {}
  for index, message in ipairs(messages) do
    shown[index] = message
  end
  shown[#shown + 1] = typingMessage(transcript, messages, contact)
  return shown
end

ns.ConversationPaneTypingRow = TypingRow
return TypingRow
