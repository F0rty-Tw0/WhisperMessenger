local FakeUI = require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local Hyperlinks = require("WhisperMessenger.UI.Hyperlinks")
local RowElements = require("WhisperMessenger.UI.ContactsList.RowElements")
local RowTooltip = require("WhisperMessenger.UI.ContactsList.RowTooltip")
local IncomingPreview = require("WhisperMessenger.UI.ToggleIcon.IncomingPreview")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local P = Fake.PATHS

local KAPPA = "|T" .. P.Kappa .. ":12:12|t"

-- Every caller of the emoji formatter shows Twitch emotes, at the 4x cap.
return function()
  local savedSize = Fonts.GetFontSize()
  Fonts.SetFontSize(12)
  Fake.Install()

  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(260, 400)

  local function rowLabel(item)
    local row = factory.CreateFrame("Button", nil, parent)
    local label = RowElements.createPreview(row, item, 260)
    RowElements.updatePreview(row, item, 260, false, "selected")
    return label.text
  end
  local function previewRow()
    return rowLabel({ displayName = "Alice", lastActivityAt = 100, lastPreview = "gg Kappa" })
  end
  local function draftRow()
    return rowLabel({ displayName = "Alice", lastActivityAt = 100, lastPreview = "hi", draft = "Kappa", conversationKey = "other" })
  end
  local function tooltipTexts()
    local item = {
      conversationKey = "me::WOW::jaina",
      displayName = "Jaina-Proudmoore",
      lastPreview = "gg Kappa",
      unreadCount = 3,
      lastActivityAt = 100,
      channel = "WOW",
      classTag = "MAGE",
      availability = { status = "CanWhisper", canWhisper = true },
    }
    local out = {}
    for index, line in ipairs(RowTooltip.Lines(item, false)) do
      out[index] = line.text
    end
    return out
  end
  local function widgetText()
    local wparent = factory.CreateFrame("Frame", "UIParent", nil)
    wparent:SetSize(48, 48)
    wparent:Show()
    local preview = IncomingPreview.Create(factory, wparent, {})
    preview.setExternalPreview({
      sender = "Crafter",
      text = "gg Kappa",
      classTag = "WARRIOR",
      onClick = function() end,
      onDismiss = function() end,
      onShown = function() end,
    })
    return preview.messageLabel.text
  end
  local function contains(list, value)
    for _, entry in ipairs(list) do
      if entry == value then
        return true
      end
    end
    return false
  end

  do -- test_row_preview
    local text = previewRow()
    assert(text == "gg " .. KAPPA, "row preview, got: " .. tostring(text))
  end

  do -- test_row_draft
    local text = draftRow()
    assert(string.sub(text, -#KAPPA) == KAPPA, "draft preview, got: " .. tostring(text))
  end

  do -- test_row_tooltip
    assert(contains(tooltipTexts(), "gg " .. KAPPA), "tooltip shows the emote")
  end

  do -- test_widget_preview_card
    local text = widgetText()
    assert(text == "gg " .. KAPPA, "widget preview, got: " .. tostring(text))
  end

  do -- test_direct_caller_skips_hyperlinks
    local link = "|cffffd000|Hitem:1::|h[Kappa]|h|r"
    local text = ReactionAssets.FormatTextForDisplay(link .. " Kappa")
    assert(text == link .. " " .. KAPPA, "link kept, got: " .. tostring(text))
  end

  do -- test_setting_off_no_caller_replaces (AC4)
    Source.SetEnabled(false)
    local texts = { previewRow(), draftRow(), widgetText(), Hyperlinks.FormatTextForDisplay("gg Kappa") }
    for _, line in ipairs(tooltipTexts()) do
      texts[#texts + 1] = line
    end
    for _, text in ipairs(texts) do
      assert(not string.find(text, "|T", 1, true), "no markup when off, got: " .. tostring(text))
    end
    assert(texts[1] == "gg Kappa" and string.sub(texts[2], -5) == "Kappa", "row texts keep Kappa")
    assert(texts[3] == "gg Kappa" and texts[4] == "gg Kappa", "widget and hyperlinks keep Kappa")
    assert(contains(tooltipTexts(), "gg Kappa"), "tooltip keeps Kappa")
    Source.SetEnabled(true)
  end

  Fake.Uninstall()
  Fonts.SetFontSize(savedSize)
end
