require("tests.helpers.fake_ui") -- installs CreateFont before Fonts loads
local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local Markup = require("WhisperMessenger.UI.TwitchEmotes.Markup")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local P = Fake.PATHS

local function L(name)
  return assert(Source.Lookup(name))
end

local function W(...)
  return table.concat({ ... }, ",")
end

return function()
  local savedSize = Fonts.GetFontSize()
  Fonts.SetFontSize(12)
  Fake.Install()

  do -- test_square_emote_is_height_by_height
    assert(W(Markup.Size(L("Kappa"), 12, nil)) == "12,12", "kappa size")
  end

  do -- test_wide_emote_over_four_times_height_scales_down
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, nil))
    assert(got == "6,48", "4x cap, got " .. got)
  end

  do -- test_max_width_replaces_the_four_times_cap
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, 200))
    assert(got == "12,96", "wide cap, got " .. got)
  end

  do -- test_max_width_scales_both_keeping_aspect
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, 36))
    assert(got == "5,36", "cap 36, got " .. got)
  end

  do -- test_scaled_height_never_drops_below_four
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, 20))
    assert(got == "4,20", "min height, got " .. got)
  end

  do -- test_fractional_max_width_rounds_down_to_whole_pixels
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, 36.4))
    assert(got == "5,36", "fractional cap, got " .. got)
  end

  do -- test_tiny_or_negative_max_width_keeps_a_minimum_box
    local got = W(Markup.Size(L("widestpeepoHappy"), 12, -10))
    assert(got == "4,4", "negative cap, got " .. got)
  end

  do -- test_animated_aspect_comes_from_frame_size
    local got = W(Markup.Size(L("Aldentge"), 12, nil))
    assert(got == "12,24", "aspect 64/32, got " .. got)
  end

  do -- test_width_rounds_to_the_nearest_pixel
    Fake.Install({ extraEmotes = { Odd = "Odd.tga:28:41" } })
    local got = W(Markup.Size(L("Odd"), 12, nil))
    assert(got == "12,18", "12 * 41/28 = 17.6, got " .. got)
    Fake.Install()
  end

  do -- test_very_narrow_emote_keeps_one_pixel_of_width
    Fake.Install({ extraEmotes = { Tall = "Tall.tga:224:4" } })
    local got = W(Markup.Size(L("Tall"), 12, nil))
    assert(got == "12,1", "12 * 4/224 rounds to 0, got " .. got)
    Fake.Install()
  end

  do -- test_static_build_is_plain_texture_markup
    assert(Markup.Build(L("Kappa"), 12, 12, 0) == "|T" .. P.Kappa .. ":12:12|t", "static build")
  end

  do -- test_animated_build_crops_the_frame
    local frame0 = "|T" .. P.modCheck .. ":12:12:0:0:32:1024:0:32:0:32|t"
    local frame3 = "|T" .. P.modCheck .. ":12:12:0:0:32:1024:0:32:96:128|t"
    assert(Markup.Build(L("modCheck"), 12, 12, 0) == frame0, "frame 0")
    assert(Markup.Build(L("modCheck"), 12, 12, 3) == frame3, "frame 3")
  end

  do -- test_animated_build_wraps_past_the_last_frame
    assert(Markup.Build(L("modCheck"), 12, 12, 28) == Markup.Build(L("modCheck"), 12, 12, 0), "wraps")
  end

  do -- test_pack_animation_uses_image_frame_height_and_width
    local expected = "|T" .. P.Aldentge .. ":12:24:0:0:124:6592:0:124:128:192|t"
    assert(Markup.Build(L("Aldentge"), 12, 24, 2) == expected, "pack frame 2")
  end

  Fake.Uninstall()
  Fonts.SetFontSize(savedSize)
end
