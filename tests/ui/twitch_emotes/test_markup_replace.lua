require("tests.helpers.fake_ui") -- installs CreateFont before Fonts loads
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local Markup = require("WhisperMessenger.UI.TwitchEmotes.Markup")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local P = Fake.PATHS

local KAPPA = "|T" .. P.Kappa .. ":12:12|t"
local MOD0 = "|T" .. P.modCheck .. ":12:12:0:0:32:1024:0:32:0:32|t"
local HEHE = "|T" .. P[":hehe:"] .. ":12:12|t"

return function()
  local savedSize = Fonts.GetFontSize()
  Fonts.SetFontSize(12)
  Fake.Install()

  do -- test_known_word_becomes_markup
    assert(Markup.Replace("gg Kappa") == "gg " .. KAPPA, "gg Kappa")
  end

  do -- test_twitch_delimiters_split_words
    assert(Markup.Replace("Kappa, Kappa!") == KAPPA .. ", " .. KAPPA .. "!", "comma and bang")
    assert(Markup.Replace("-Kappa-") == "-" .. KAPPA .. "-", "dashes")
  end

  do -- test_only_exact_whole_words_match
    assert(Markup.Replace("kappa KappaKappa") == "kappa KappaKappa", "case and glued")
  end

  do -- test_colon_names_match
    assert(Markup.Replace(":hehe: hi") == HEHE .. " hi", ":hehe:")
  end

  do -- test_wide_emote_is_capped
    assert(Markup.Replace("widestpeepoHappy") == "|T" .. P.widestpeepoHappy .. ":6:48|t", "4x cap")
    local capped = Markup.Replace("widestpeepoHappy", { maxWidth = 36 })
    assert(capped == "|T" .. P.widestpeepoHappy .. ":5:36|t", "maxWidth cap")
  end

  do -- test_caller_can_ask_for_a_taller_emote
    assert(Markup.Replace("Kappa", { emoteHeight = 24 }) == "|T" .. P.Kappa .. ":24:24|t", "emoteHeight")
  end

  do -- test_colour_run_text_is_replaced_but_not_the_code
    assert(Markup.Replace("|cffff0000Kappa|r") == "|cffff0000" .. KAPPA .. "|r", "colour run")
  end

  do -- test_escaped_bar_stays_literal
    assert(Markup.Replace("||Kappa") == "||" .. KAPPA, "escaped bar then word")
    assert(Markup.Replace("a ||cffff0000Kappa") == "a ||cffff0000Kappa", "escaped colour code")
  end

  do -- test_unknown_escape_code_does_not_glue_to_the_next_word
    assert(Markup.Replace("hi|nKappa") == "hi|n" .. KAPPA, "newline code")
  end

  do -- test_named_colour_code_is_skipped_but_its_text_is_scanned
    local named = "|cnGREEN_FONT_COLOR:"
    assert(Markup.Replace(named .. "Kappa|r") == named .. KAPPA .. "|r", "named colour")
  end

  do -- test_unclosed_escapes_run_to_the_end
    assert(Markup.Replace("|Tfoo Kappa") == "|Tfoo Kappa", "unclosed texture")
    assert(Markup.Replace("|Hitem:1|h[Kappa") == "|Hitem:1|h[Kappa", "unclosed link")
    assert(Markup.Replace("|K Kappa") == "|K Kappa", "unclosed protected name")
  end

  do -- test_links_and_textures_are_not_scanned
    local original = Source.Lookup
    local seen = {}
    rawset(Source, "Lookup", function(word)
      seen[#seen + 1] = word
      return original(word)
    end)
    local heart = assert(ReactionAssets.GetInlineTextureMarkup("heart"))
    local link = "|cffffd000|Hitem:1::|h[Kappa]|h|r"
    local result = Markup.Replace(heart .. " " .. link .. " Kappa")
    rawset(Source, "Lookup", original)
    assert(result == heart .. " " .. link .. " " .. KAPPA, "link and texture copied")
    assert(#seen == 1 and seen[1] == "Kappa", "lookups " .. table.concat(seen, ","))
  end

  do -- test_animated_emotes_collected_once
    local list = {}
    local result = Markup.Replace("modCheck modCheck Kappa", { animated = list })
    assert(result == MOD0 .. " " .. MOD0 .. " " .. KAPPA, "animated markup")
    assert(#list == 1 and list[1].markup == MOD0 and list[1].path == P.modCheck, "one item")
    assert(list[1].height == 12 and list[1].width == 12 and list[1].anim.nFrames == 28, "item fields")
    Markup.Replace("modCheck Aldentge", { animated = list })
    assert(#list == 2, "deduped across calls, got " .. #list)
  end

  do -- test_inactive_or_absent_leaves_text_unchanged
    Source.SetEnabled(false)
    assert(Markup.Replace("gg Kappa") == "gg Kappa", "disabled")
    Source.SetEnabled(true)
    Fake.Uninstall()
    assert(Markup.Replace("gg Kappa") == "gg Kappa", "absent")
  end

  do -- test_non_string_text_is_returned_as_is
    Fake.Install()
    assert(Markup.Replace(nil) == nil, "nil")
    assert(Markup.Replace(42) == 42, "number")
  end

  Fake.Uninstall()
  Fonts.SetFontSize(savedSize)
end
