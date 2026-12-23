local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local ReactionAssets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local LauncherButton = ns.ComposerLauncherButton or require("WhisperMessenger.UI.Composer.LauncherButton")
local SpeechButton = ns.ComposerSpeechButton or require("WhisperMessenger.UI.Composer.SpeechButton")
local EmojiPicker = ns.ComposerEmojiPicker or require("WhisperMessenger.UI.Composer.EmojiPicker")
local QuickReplyPicker = ns.ComposerQuickReplyPicker or require("WhisperMessenger.UI.Composer.QuickReplyPicker")
local QuickReplies = ns.QuickReplies or require("WhisperMessenger.Model.QuickReplies")
local ComposerLayout = ns.ComposerLayout or require("WhisperMessenger.UI.Composer.ComposerLayout")

-- The composer's picker buttons (quick replies, emoji) and their pickers, and
-- the Nearby chat's Say / Yell button.
-- Picks are inserted at the input's cursor. A quick reply is also sent
-- right away (through options.submit) when getSendQuickReplyOnPick() is true
-- and the reply fit in the box.
local ComposerLaunchers = {}

-- options = { enabled, getMaxBytes, getQuickReplies, showEmoji,
--   getSendQuickReplyOnPick, submit }
-- showEmoji false hides the emoji button; anything else shows it.
-- submit() runs the composer's send, the same as Enter.
function ComposerLaunchers.Create(factory, pane, input, options)
  local enabled = options.enabled == true
  local emojiShown = options.showEmoji ~= false
  local speechShown = false
  local function isEnabled()
    return enabled
  end
  local emojiPicker, quickReplyPicker

  local emojiButton = LauncherButton.Create(factory, pane, {
    tooltip = "Emojis",
    isEnabled = isEnabled,
    onClick = function()
      emojiPicker:toggle()
    end,
  })
  emojiButton.icon:SetTexture(ReactionAssets.TEXTURE)
  local emojiCoords = ReactionAssets.GetTexCoords("wink")
  emojiButton.icon:SetTexCoord(emojiCoords[1], emojiCoords[2], emojiCoords[3], emojiCoords[4])

  local quickReplyButton = LauncherButton.Create(factory, pane, {
    tooltip = "Quick replies",
    hint = "Edit this list in Options > Behavior.",
    isEnabled = isEnabled,
    onClick = function()
      quickReplyPicker:toggle()
    end,
  })
  quickReplyButton.icon:SetTexture(Theme.TEXTURES.quick_reply_icon)
  UIHelpers.applyVertexColor(quickReplyButton.icon, LauncherButton.IconColor())

  local function focusInput()
    if input.SetFocus then
      input:SetFocus()
    end
  end

  local speechButton = SpeechButton.Create(factory, pane, { isEnabled = isEnabled, onChanged = focusInput })

  -- Insert only when the whole text still fits the current cap. Returns
  -- whether the text was inserted.
  local function insertAtCursor(text)
    if not enabled then
      return false
    end
    local fits = #(input:GetText() or "") + #text <= options.getMaxBytes()
    if fits then
      input:Insert(text)
    end
    focusInput()
    return fits
  end

  emojiPicker = EmojiPicker.Create(factory, pane, emojiButton, function(key)
    insertAtCursor(":" .. key .. ":")
  end, insertAtCursor)
  quickReplyPicker = QuickReplyPicker.Create(factory, pane, quickReplyButton, function()
    return QuickReplies.List(options.getQuickReplies and options.getQuickReplies() or nil)
  end, function(text)
    if not insertAtCursor(text) then
      return
    end
    if options.getSendQuickReplyOnPick and options.getSendQuickReplyOnPick() then
      options.submit()
    end
  end)

  local launchers = {
    emojiButton = emojiButton,
    emojiPicker = emojiPicker,
    quickReplyButton = quickReplyButton,
    quickReplyPicker = quickReplyPicker,
    speechButton = speechButton,
  }

  function launchers.setEnabled(nextEnabled)
    enabled = nextEnabled == true
    emojiButton.paint(false)
    quickReplyButton.paint(false)
    speechButton.paint(false)
    emojiPicker:setEnabled(enabled)
    quickReplyPicker:setEnabled(enabled)
  end

  function launchers.refreshTheme()
    emojiButton.paint(enabled and emojiButton:IsMouseOver())
    quickReplyButton.paint(enabled and quickReplyButton:IsMouseOver())
    UIHelpers.applyVertexColor(quickReplyButton.icon, LauncherButton.IconColor())
    speechButton.paint(enabled and speechButton:IsMouseOver())
    speechButton.refreshTheme()
    emojiPicker:refreshTheme()
    quickReplyPicker:refreshTheme()
  end

  -- True only when the shown state changed. Hiding also closes the picker.
  -- `shown` is a boolean; Composer converts the setting at its edge.
  function launchers.setEmojiShown(shown)
    if shown == emojiShown then
      return false
    end
    emojiShown = shown
    emojiButton:SetShown(shown)
    local pickerOpen = emojiPicker.frame:IsShown()
    if not shown and pickerOpen then
      emojiPicker:close()
    end

    return true
  end

  -- True only when the shown state changed. Always goes back to Say.
  function launchers.setSpeechShown(shown)
    speechButton.reset()
    if shown == speechShown then
      return false
    end
    speechShown = shown
    speechButton:SetShown(shown)

    return true
  end

  -- "SAY" or "YELL"; nil while the button is hidden.
  function launchers.getSpeech()
    return speechShown and speechButton.current() or nil
  end

  -- Which optional buttons the row shows; count adds quick reply and send.
  function launchers.shownButtons()
    local count = ComposerLayout.DEFAULT_BUTTON_COUNT
    if not emojiShown then
      count = count - 1
    end
    if speechShown then
      count = count + 1
    end

    return { count = count, emoji = emojiShown, speech = speechShown }
  end

  emojiButton:SetShown(emojiShown)
  speechButton:SetShown(speechShown)
  launchers.setEnabled(enabled)
  return launchers
end

ns.ComposerLaunchers = ComposerLaunchers
return ComposerLaunchers
