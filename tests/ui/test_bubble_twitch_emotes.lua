local FakeUI = require("tests.helpers.fake_ui")
local Fake = require("tests.helpers.fake_twitch_emotes")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local Theme = require("WhisperMessenger.UI.Theme")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local P = Fake.PATHS

local FONT_SIZE = 12
local EMOTE_HEIGHT = FONT_SIZE * 2

-- Twitch emotes in chat bubbles: twice the text size, scaled to the text width.
return function()
  local savedSize = Fonts.GetFontSize()
  Fonts.SetFontSize(FONT_SIZE)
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

  do -- test_kappa_renders_at_twice_the_text_size
    local expected = "hey |T" .. P.Kappa .. ":" .. EMOTE_HEIGHT .. ":" .. EMOTE_HEIGHT .. "|t"
    local text = shown(bubble("hey Kappa", 400))
    assert(text == expected, "Kappa markup, got: " .. tostring(text))
  end

  do -- test_emote_height_follows_the_font_size
    for _, fontSize in ipairs({ 9, 17 }) do
      Fonts.SetFontSize(fontSize)
      local h = markupSize(shown(bubble("Kappa", 400)))
      assert(h == tostring(fontSize * 2), "emote height at font " .. fontSize .. ": " .. tostring(h))
    end
    Fonts.SetFontSize(FONT_SIZE)
  end

  do -- test_messenger_emoji_in_a_bubble_keeps_the_text_size
    local h = string.match(shown(bubble("hey :heart:", 400)), "reactions%.png:(%d+):")
    assert(h == tostring(FONT_SIZE), "emoji height " .. tostring(h))
  end

  do -- test_wide_emote_with_room_is_twice_the_text_size
    local h, w = markupSize(shown(bubble("widestpeepoHappy", 400)))
    assert(h == tostring(EMOTE_HEIGHT) and w == tostring(EMOTE_HEIGHT * 8), "wide emote " .. tostring(h) .. "x" .. tostring(w))
  end

  do -- test_wide_emote_fits_the_text_width (AC2)
    local avail = 80 * Theme.LAYOUT.BUBBLE_MAX_WIDTH_PCT - Theme.LAYOUT.BUBBLE_PADDING_H * 2
    local wide = bubble("widestpeepoHappy", 80)
    local h, w = markupSize(shown(wide))
    assert(tonumber(w) <= avail and tonumber(h) < EMOTE_HEIGHT, "wide emote scaled to " .. tostring(w))
  end

  do -- test_wide_emote_before_a_link_fits_the_text_width (AC2)
    local avail = 80 * Theme.LAYOUT.BUBBLE_MAX_WIDTH_PCT - Theme.LAYOUT.BUBBLE_PADDING_H * 2
    local itemLink = "|cff1eff00|Hitem:19019::::::::::::|h[Thunderfury]|h|r"
    for _, tail in ipairs({ itemLink, "https://example.com" }) do
      local _, w = markupSize(shown(bubble("widestpeepoHappy " .. tail, 80)))
      assert(tonumber(w) and tonumber(w) <= avail, "emote before " .. tail .. " scaled to " .. tostring(w))
    end
  end

  do -- test_animated_emote_is_twice_the_text_size
    local h = markupSize(shown(bubble("modCheck", 400)))
    assert(h == tostring(EMOTE_HEIGHT), "animated emote height " .. tostring(h))
  end

  -- The fake FontString ignores |T heights. This one reports the tallest
  -- texture, as WoW does in the oversized GIGA bubbles of issue #345.
  do -- test_bubble_height_holds_the_emote
    local tallFactory = {
      CreateFrame = function(...)
        local frame = factory.CreateFrame(...)
        local createFontString = frame.CreateFontString
        frame.CreateFontString = function(self, ...)
          local fontString = createFontString(self, ...)
          fontString.GetStringHeight = function(fs)
            return math.max(FONT_SIZE, tonumber((markupSize(fs.text or ""))) or 0)
          end
          return fontString
        end
        return frame
      end,
    }
    local message = { text = "gg Kappa", kind = "user", direction = "in" }
    local height = BubbleFrame.CreateBubble(tallFactory, parent, message, { paneWidth = 400 }).height
    assert(height == EMOTE_HEIGHT + Theme.LAYOUT.BUBBLE_PADDING_V * 2, "bubble height " .. tostring(height))
  end

  do -- test_without_twitch_emotes_text_is_unchanged (AC1)
    Fake.Uninstall()
    local text = shown(bubble("hey Kappa", 400))
    assert(text == "hey Kappa", "plain text, got: " .. tostring(text))
  end

  Fake.Uninstall()
  Fonts.SetFontSize(savedSize)
end
