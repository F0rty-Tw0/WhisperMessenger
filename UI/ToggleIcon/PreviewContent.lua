local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local ReactionAssets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local GlyphCoverage = ns.ThemeGlyphCoverage or require("WhisperMessenger.UI.Theme.GlyphCoverage")
local Hyperlinks = ns.UIHyperlinks or require("WhisperMessenger.UI.Hyperlinks")
local ItemLinkColor = ns.UIHyperlinksItemLinkColor or require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")
local applyClassColor = UIHelpers.applyClassColor
local setTextColor = UIHelpers.setTextColor

-- Writes a message into the preview card's widgets: sender, text, detail line
-- and icon.
local PreviewContent = {}

-- card: what PreviewCard.Create returns.
function PreviewContent.Create(card, initialTheme)
  local theme = initialTheme
  local senderLabel, messageLabel = card.senderLabel, card.messageLabel
  local shownClassTag = nil
  ItemLinkColor.Watch(messageLabel, ItemLinkColor.Refresh)

  local content = {}

  local function paintSender()
    applyClassColor(senderLabel, shownClassTag, theme.COLORS.text_primary)
  end

  -- The sender's class; without one a guild line wears the Groups list's guild
  -- icon and anything else the Battle.net icon.
  local function iconPath(classTag, channel)
    return theme.ClassIcon(classTag) or (channel == "GUILD" and theme.ChannelIcon(channel)) or theme.TEXTURES.bnet_icon
  end

  -- channel and detail are optional.
  function content.render(senderName, messageText, classTag, channel, detail)
    shownClassTag = classTag
    senderLabel:SetText(GlyphCoverage.Apply(senderLabel, type(senderName) == "string" and senderName or ""))
    paintSender()
    local messageBody = Hyperlinks.EncodePlayerLinks(ReactionAssets.FormatTextForDisplay(messageText))
    messageLabel:SetText(GlyphCoverage.Apply(messageLabel, messageBody))
    card.detailRow.render(detail)
    card.classIcon:SetTexture(iconPath(classTag, channel))
    card.classIconFrame:Show()
  end

  function content.clear()
    shownClassTag = nil
    senderLabel:SetText("")
    messageLabel:SetText("")
    card.detailRow.render(nil)
    card.classIcon:SetTexture(nil)
    card.classIconFrame:Hide()
  end

  function content.applyTheme(activeTheme)
    theme = activeTheme
    if card.background and card.background.setColor then
      card.background.setColor(theme.COLORS.bg_secondary or theme.COLORS.bg_primary)
    end
    paintSender()
    setTextColor(messageLabel, theme.COLORS.text_secondary)
    setTextColor(card.detailRow.label, theme.COLORS.text_secondary)
  end

  return content
end

ns.ToggleIconPreviewContent = PreviewContent

return PreviewContent
