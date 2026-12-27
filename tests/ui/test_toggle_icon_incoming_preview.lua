local FakeUI = require("tests.helpers.fake_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local IncomingPreview = require("WhisperMessenger.UI.ToggleIcon.IncomingPreview")

return function()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(48, 48)

  local dismissed = false
  local preview = IncomingPreview.Create(factory, parent, {
    onDismissPreview = function()
      dismissed = true
    end,
  })

  assert(preview.frame ~= nil, "preview frame should exist")
  assert(preview.frame.shown == false, "preview should start hidden")

  -- test_dismiss_label_idles_neutral: red is reserved for hover
  local idle = preview.dismissLabel.textColor or {}
  local neutral = Theme.COLORS.text_secondary
  assert(idle[1] == neutral[1] and idle[2] == neutral[2] and idle[3] == neutral[3], "dismiss x should idle in text_secondary, not red")

  local rawMessageText = "Need assistance? :heart:"
  preview.setIncomingPreview("Jaina-Proudmoore", rawMessageText, "MAGE")
  assert(preview.frame.shown == true, "preview should show after setting content")
  assert(preview.senderLabel.text == "Jaina-Proudmoore", "sender label should render sender name")
  assert(
    preview.messageLabel.text == "Need assistance? |TInterface\\AddOns\\WhisperMessenger\\Media\\reactions.png:12:12:0:0:1024:256:28:100:28:100|t",
    "message label should render known reaction shortcodes as atlas markup"
  )

  local onClick = preview.dismissButton:GetScript("OnClick")
  assert(type(onClick) == "function", "dismiss button should expose OnClick handler")
  onClick(preview.dismissButton)

  assert(dismissed == true, "dismiss callback should fire on dismiss button click")
  assert(preview.frame.shown == false, "preview should hide after dismiss")
  assert(preview.senderLabel.text == "", "sender label should clear after dismiss")
  assert(preview.messageLabel.text == "", "message label should clear after dismiss")

  -- test_a_message_without_a_class_shows_the_guild_icon_only_for_guild_chat
  preview.setIncomingPreview("Jaina (Guild)", "hi", nil, { conversationKey = "guild::knights", channel = "GUILD" })
  assert(preview.classIcon.texturePath == Theme.ChannelIcon("GUILD"), "guild line: the guild icon")
  preview.setIncomingPreview("Jaina", "hi", nil, { conversationKey = "bnet::7", channel = "BN" })
  assert(preview.classIcon.texturePath == Theme.TEXTURES.bnet_icon, "whisper: the Battle.net icon")
  preview.setIncomingPreview("Jaina (Guild)", "hi", "MAGE", { conversationKey = "guild::knights", channel = "GUILD" })
  assert(preview.classIcon.texturePath == Theme.ClassIcon("MAGE"), "a known class wins")
end
