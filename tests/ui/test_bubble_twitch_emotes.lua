local FakeUI = require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local Theme = require("WhisperMessenger.UI.Theme")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local P = Fake.PATHS

-- Twitch emotes in chat bubbles: our emoji height, scaled to the text width.
return function()
  local savedSize = Fonts.GetFontSize()
  Fonts.SetFontSize(12)
  Fake.Install()

  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(400, 600)

  local function bubble(text, paneWidth)
    return BubbleFrame.CreateBubble(factory, parent, { text = text, kind = "user", direction = "in" }, { paneWidth = paneWidth })
  end
  local function shown(b)
    return b.frame._textFS.text
  end
  local function markupSize(s)
    return string.match(s, "%.tga:(%d+):(%d+)")
  end

  do -- test_kappa_renders_at_our_emoji_height (AC1)
    local size = ReactionAssets.GetIconSize()
    local expected = "hey |T" .. P.Kappa .. ":" .. size .. ":" .. size .. "|t"
    local text = shown(bubble("hey Kappa", 400))
    assert(text == expected, "Kappa markup, got: " .. tostring(text))
  end

  do -- test_wide_emote_fits_the_text_width (AC2)
    local avail = 80 * Theme.LAYOUT.BUBBLE_MAX_WIDTH_PCT - Theme.LAYOUT.BUBBLE_PADDING_H * 2
    local wide = bubble("widestpeepoHappy", 80)
    local h, w = markupSize(shown(wide))
    assert(tonumber(w) <= avail and tonumber(h) <= ReactionAssets.GetIconSize(), "wide emote scaled to " .. tostring(w))
  end

  do -- test_wide_emote_before_a_link_fits_the_text_width (AC2)
    local avail = 80 * Theme.LAYOUT.BUBBLE_MAX_WIDTH_PCT - Theme.LAYOUT.BUBBLE_PADDING_H * 2
    local itemLink = "|cff1eff00|Hitem:19019::::::::::::|h[Thunderfury]|h|r"
    for _, tail in ipairs({ itemLink, "https://example.com" }) do
      local _, w = markupSize(shown(bubble("widestpeepoHappy " .. tail, 80)))
      assert(tonumber(w) and tonumber(w) <= avail, "emote before " .. tail .. " scaled to " .. tostring(w))
    end
  end

  -- The fake FontString ignores |T heights, so only the markup height is
  -- checked here; the real line height is the in-game check (AC9).
  do -- test_giga_style_animated_emote_keeps_one_line_height (AC3)
    local h = markupSize(shown(bubble("modCheck", 400)))
    assert(h == tostring(ReactionAssets.GetIconSize()), "animated emote height " .. tostring(h))
  end

  do -- test_without_twitch_emotes_text_is_unchanged (AC1)
    Fake.Uninstall()
    local text = shown(bubble("hey Kappa", 400))
    assert(text == "hey Kappa", "plain text, got: " .. tostring(text))
  end

  Fake.Uninstall()
  Fonts.SetFontSize(savedSize)
end
