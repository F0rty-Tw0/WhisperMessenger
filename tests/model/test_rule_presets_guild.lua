-- The ready-made "Guild recruitment" rule; the other rules are in
-- test_rule_presets.lua.
local RulePresets = require("WhisperMessenger.Model.Filters.RulePresets")
local KeywordRules = require("WhisperMessenger.Model.Filters.KeywordRules")

-- Whether a fresh "Guild recruitment" rule, the only one on, hides the line.
local function isGuildAd(line)
  local filters = { ignored = {}, rules = {} }
  RulePresets.Seed(filters)
  for _, rule in ipairs(filters.rules) do
    rule.enabled = rule.presetId == "guildRecruitment"
  end
  return KeywordRules.Match(filters, string.lower(line)) ~= nil
end

return function()
  -- test_guild_recruitment_catches_ads_without_the_word_recruit
  do
    local ad = "<Pew Pew> Nordic/Eng We need  you for our raidteam into Hyjal (13/13) & BD (8/9). Friendly, active community. "
      .. "Raids Sun + Wed. Whisper for an [invite]! (Openings, all roles, High Need: Healer, rDPS, Tank or Offtank)"
    assert(isGuildAd(ad), "raid team ad")
    assert(isGuildAd("<Late Night> has openings for all roles"), "openings")
    assert(isGuildAd("Join <Late Night>, a friendly and active community"), "active community")
    assert(isGuildAd("<Late Night> raid team needs healers"), "raid team in two words")
    assert(not isGuildAd("guild run tonight, we need a healer"), "a group ad is not recruitment")
    assert(not isGuildAd("our raidteam needs a healer tonight"), "no guild named")
  end

  -- test_guild_recruitment_catches_ads_in_other_languages
  do
    for _, ad in ipairs({
      "<Clan Luna> recluta nuevos miembros para su manada!",
      "FRESH RO GUILD <<Late Night>> recruteaza!! Req: bun simt",
      "<Late Night> rekrutiert Heiler",
      "<LATE NIGHT> nabiraji! CZ/SK Horde guilda",
      "CZ/SK guilda <Late Night> hleda novacky i veterany",
      "We are a new social, leveling guild. come join now",
      "Gildia Pod Lasem rekrutuje! Hyjal Summit 9/13",
      "Unsere Gilde rekrutiert Heiler",
      "La gilda recluta nuovi membri",
      "Hermandad nueva recluta gente activa",
    }) do
      assert(isGuildAd(ad), "not caught: " .. ad)
    end
    assert(not isGuildAd("hledam guildu"), "a player looking for a guild is no ad")
    assert(not isGuildAd("seeking a Gilded Thorium Plate"), "gilded is not a guild")
  end

  -- test_untouched_guild_recruitment_words_are_upgraded
  do
    -- The second list shipped only to players on the nightly build.
    for _, second in ipairs({ "recruit/progress/seek", 'recruit/progress/seek/raidteam/"raid team"/openings/"active community"' }) do
      local saved = { presetId = "guildRecruitment", scope = "channel", words = { "guild/</hclubfinder:", second }, enabled = true }
      local filters = { rules = { saved }, seededPresets = { guildRecruitment = true } }
      RulePresets.Seed(filters)
      assert(KeywordRules.Match(filters, "<late night> recluta", "channel") == saved, "a saved rule catches the new ads")
      assert(saved.enabled == true, "on/off state kept")
    end
  end

  -- test_guild_words_saved_from_nightly_are_upgraded
  do
    local second = 'recruit/reclut/recrut/rekrut/progress/seek/raidteam/"raid team"/openings/"active community"/"social"/hledame/"hleda"/nabira'
    local saved = { presetId = "guildRecruitment", scope = "channel", words = { "guild/</hclubfinder:", second }, enabled = true }
    local filters = { rules = { saved }, seededPresets = { guildRecruitment = true } }
    RulePresets.Seed(filters)
    assert(KeywordRules.Match(filters, "gildia pod lasem rekrutuje", "channel") == saved, "the newest saved list is upgraded too")
  end

  -- test_a_recruiting_word_is_enough_without_a_guild_name
  do
    for _, ad in ipairs({
      "Reclutamiento abierto para RAID 20. Buscamos DPS y HEALER para completar roster estable.",
      "[Frente Orco] Reclutamos para roster estable PvE 10/20",
      "Recruiting healers for our 20 man raid, two nights a week",
      "Recrutement ouvert, raid 20, tous roles",
      "Rekrutierung offen: Heiler und DDs",
    }) do
      assert(isGuildAd(ad), "not caught: " .. ad)
    end
    assert(not isGuildAd("Buscamos healer para RAID 20, /w me"), "a group ad is not recruitment")
  end

  -- test_guild_words_saved_before_recruiting_was_enough_are_upgraded
  do
    local second = 'recruit/reclut/recrut/rekrut/progress/seek/raidteam/"raid team"/openings/"active community"/"social"/hledame/"hleda"/nabira'
    local first = 'guild/gildia/"gilde"/gilda/hermandad/</hclubfinder:'
    local saved = { presetId = "guildRecruitment", scope = "channel", words = { first, second }, enabled = true }
    local filters = { rules = { saved }, seededPresets = { guildRecruitment = true } }
    RulePresets.Seed(filters)
    assert(KeywordRules.Match(filters, "reclutamiento abierto", "channel") == saved, "the list from the last nightly is upgraded")
  end
end
