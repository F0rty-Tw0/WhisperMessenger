local RulePresets = require("WhisperMessenger.Model.Filters.RulePresets")
local KeywordRules = require("WhisperMessenger.Model.Filters.KeywordRules")

local THUNDERFURY = "|cffff8000|Hitem:19019::::::::80:::::|h[Thunderfury, Blessed Blade of the Windseeker]|h|r"

local function seeded()
  local filters = { ignored = {}, rules = {} }
  RulePresets.Seed(filters)
  return filters
end

local function ruleById(filters, id)
  for index, rule in ipairs(filters.rules) do
    if rule.presetId == id then
      return rule, index
    end
  end
  return nil
end

-- Only this rule enabled, so Match answers for it alone.
local function matchesOnly(filters, id, line)
  for _, rule in ipairs(filters.rules) do
    rule.enabled = rule.presetId == id
  end
  return KeywordRules.Match(filters, string.lower(line)) ~= nil
end

return function()
  -- test_seed_adds_every_preset_as_a_named_rule
  do
    local filters = seeded()
    assert(#filters.rules == #RulePresets.LIST, "one rule per preset")
    for index, preset in ipairs(RulePresets.LIST) do
      local rule = filters.rules[index]
      assert(rule.presetId == preset.id and rule.name == preset.name, "rule carries the preset id and name")
      assert(rule.blocked == 0, "starts with nothing blocked")
      assert(rule.words ~= preset.words, "rule gets its own copy of the words")
    end
  end

  -- test_seed_runs_once_per_preset
  do
    local filters = seeded()
    local count = #filters.rules
    RulePresets.Seed(filters)
    assert(#filters.rules == count, "a second load adds nothing")
  end

  -- test_removed_preset_stays_removed
  do
    local filters = seeded()
    local _, index = ruleById(filters, "wtsWtb")
    KeywordRules.Remove(filters, index)
    RulePresets.Seed(filters)
    assert(ruleById(filters, "wtsWtb") == nil, "removed preset is not seeded again")
  end

  -- test_seed_keeps_player_rules_first
  do
    local filters = { ignored = {}, rules = {} }
    local own = assert(KeywordRules.Add(filters, "gold"))
    RulePresets.Seed(filters)
    assert(filters.rules[1] == own, "existing rules keep their place")
  end

  -- test_only_link_spam_presets_start_on
  do
    local filters = seeded()
    assert(ruleById(filters, "analSpam").enabled == true, "anal spam on, like Global Ignore List")
    assert(ruleById(filters, "thunderfury").enabled == true, "Thunderfury on, like Global Ignore List")
    assert(ruleById(filters, "wtsWtb").enabled == false, "sellers and recruiting start off")
  end

  -- test_presets_catch_their_spam
  do
    local filters = seeded()
    assert(matchesOnly(filters, "thunderfury", "Did someone say " .. THUNDERFURY), "Thunderfury link")
    assert(matchesOnly(filters, "analSpam", "anal " .. THUNDERFURY), "anal plus a link")
    assert(not matchesOnly(filters, "analSpam", "anal"), "the word alone is not link spam")
    assert(not matchesOnly(filters, "analSpam", "canal " .. THUNDERFURY), "canal is not the word")
    assert(not matchesOnly(filters, "analSpam", "analysis of " .. THUNDERFURY), "analysis is not the word")
    assert(matchesOnly(filters, "mythicSellers", "WTS +10 keys, cheap carry"), "key seller")
    assert(matchesOnly(filters, "powerLeveling", "selling fast power leveling 10-80"), "power leveling seller")
    assert(matchesOnly(filters, "guildRecruitment", "<Raid Team> is recruiting for mythic"), "guild recruitment")
    assert(matchesOnly(filters, "wtsWtb", "WTS [Linen Cloth]"), "WTS")
    assert(not matchesOnly(filters, "wtsWtb", "WTB crusader enchant"), "a buyer shows")
    assert(matchesOnly(filters, "wtsWtb", "Enchanter (300) looking for work"), "looking for work")
    assert(matchesOnly(filters, "wtsWtb", "LFW any enchanter, tips welcome"), "LFW")
    assert(not matchesOnly(filters, "wtsWtb", "gotta go halfway across the map"), "halfway is not LFW")
    assert(not matchesOnly(filters, "wtsWtb", "Wolfwood Guild LF members"), "Wolfwood is not LFW")
    assert(matchesOnly(filters, "professionSellers", "Free crafting |Htrade:Player-1:2:3|h[Tailoring]|h"), "profession seller")
    assert(matchesOnly(filters, "communityRecruitment", "Join us |HclubFinder:ClubFinder-1-2|h[Community]|h"), "community link")
    assert(not matchesOnly(filters, "mythicSellers", "LF healer for +10 keys"), "a group ad is not a sale")
  end

  -- test_guild_recruitment_catches_ads_without_the_word_recruit
  do
    local filters = seeded()
    local ad = "<Pew Pew> Nordic/Eng We need  you for our raidteam into Hyjal (13/13) & BD (8/9). Friendly, active community. "
      .. "Raids Sun + Wed. Whisper for an [invite]! (Openings, all roles, High Need: Healer, rDPS, Tank or Offtank)"
    assert(matchesOnly(filters, "guildRecruitment", ad), "raid team ad")
    assert(matchesOnly(filters, "guildRecruitment", "<Late Night> has openings for all roles"), "openings")
    assert(matchesOnly(filters, "guildRecruitment", "Join <Late Night>, a friendly and active community"), "active community")
    assert(matchesOnly(filters, "guildRecruitment", "<Late Night> raid team needs healers"), "raid team in two words")
    assert(not matchesOnly(filters, "guildRecruitment", "guild run tonight, we need a healer"), "a group ad is not recruitment")
    assert(not matchesOnly(filters, "guildRecruitment", "our raidteam needs a healer tonight"), "no guild named")
  end

  -- test_guild_recruitment_catches_ads_in_other_languages
  do
    local filters = seeded()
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
      assert(matchesOnly(filters, "guildRecruitment", ad), "not caught: " .. ad)
    end
    assert(not matchesOnly(filters, "guildRecruitment", "hledam guildu"), "a player looking for a guild is no ad")
    assert(not matchesOnly(filters, "guildRecruitment", "seeking a Gilded Thorium Plate"), "gilded is not a guild")
  end

  -- test_portal_sellers_catches_offers_not_buyers
  do
    local filters = seeded()
    for _, ad in ipairs({
      "SELLING UC PORTS - 50s",
      "Free portal from Orgrimmar to Undercity, tips welcome",
      "Mage portals to Thunder Bluff, tip what you like",
      "Liminal Portal Service - I come to you",
    }) do
      assert(matchesOnly(filters, "portalSellers", ad), "not caught: " .. ad)
    end
    for _, line in ipairs({ "LF TB port 50s", "need portal to UC pls", "free support for multiple addons" }) do
      assert(not matchesOnly(filters, "portalSellers", line), "wrongly caught: " .. line)
    end
  end

  -- test_lockpicking_offers_catches_offers_not_buyers
  do
    local filters = seeded()
    for _, ad in ipairs({
      "FREE Lockpicking 300/300 at Org Bank! Tips welcome!",
      "Rogue offering Pick Lock. Whisper me",
      "Opening ALL lockboxes at Org Bank! Tips appreciated!",
    }) do
      assert(matchesOnly(filters, "lockpickingOffers", ad), "not caught: " .. ad)
    end
    for _, line in ipairs({ "LF lockpicker", "Any Lockpicker for Reinforced Steel Lockbox ?" }) do
      assert(not matchesOnly(filters, "lockpickingOffers", line), "wrongly caught: " .. line)
    end
  end

  -- test_seller_rules_never_hide_customers
  do
    local filters = seeded()
    local item = "|Hitem:12345::::|h[Grimstitch Spaulders]|h"
    assert(matchesOnly(filters, "professionSellers", "Crafting " .. item .. " your mats, tip"), "a crafter is caught")
    for _, line in ipairs({
      "LF LW to craft " .. item .. " I have all mats, tip 10g",
      "WTB " .. item .. " craft, have mats",
      "looking for a crafter for " .. item .. ", have mats",
    }) do
      assert(not matchesOnly(filters, "professionSellers", line), "customer hidden: " .. line)
    end
    assert(not matchesOnly(filters, "portalSellers", "LF portal to UC, tip 1g"), "a portal customer shows")
    assert(not matchesOnly(filters, "lockpickingOffers", "LF lockpicker, will tip. tips ready"), "a lockbox owner shows")
  end

  -- test_untouched_seller_rules_are_upgraded
  do
    local filters = {
      rules = {
        { presetId = "professionSellers", words = { "lfw/trade/order/tip/%/max/free/craft/mats/pay", "htrade:/hitem:" } },
        { presetId = "portalSellers", words = { '"port"/"ports"/"portal"/"portals"/"portas"', 'sell/"free"/"tip"/"tips"/"service"/"services"' } },
        { presetId = "lockpickingOffers", words = { 'lockpick/"pick lock"/lockbox/junkbox', '"tip"/"tips"/"free"/"service"/"services"/offering' } },
      },
    }
    RulePresets.Seed(filters)
    for index = 1, 3 do
      assert(#filters.rules[index].words == 3, filters.rules[index].presetId .. " got its exception")
    end
  end

  -- test_new_presets_start_off_for_players_who_have_the_older_ones
  do
    local filters = { rules = {}, seededPresets = { analSpam = true, thunderfury = true, wtsWtb = true } }
    RulePresets.Seed(filters)
    assert(ruleById(filters, "portalSellers").enabled == false, "portal rule added, off")
    assert(ruleById(filters, "lockpickingOffers").enabled == false, "lockpicking rule added, off")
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

  -- test_reset_restores_presets_and_drops_own_rules
  do
    local filters = seeded()
    local rules = filters.rules
    KeywordRules.Remove(filters, 1)
    KeywordRules.SetWords(filters, 1, "edited")
    filters.rules[1].blocked = 9
    KeywordRules.Add(filters, "my own rule")
    RulePresets.Reset(filters)
    assert(filters.rules == rules, "the same list is reset in place")
    assert(#filters.rules == #RulePresets.LIST, "only the presets remain")
    for index, preset in ipairs(RulePresets.LIST) do
      local rule = filters.rules[index]
      assert(rule.presetId == preset.id, "presets back in their original order")
      assert(rule.words[1] == preset.words[1] and rule.blocked == 0, "original words, counter zeroed")
      assert(rule.enabled == (preset.enabled == true), "original on/off state")
    end
  end

  -- test_every_preset_name_is_translated
  do
    for _, code in ipairs({ "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
      local catalog = require("WhisperMessenger.Locale." .. code)
      for _, preset in ipairs(RulePresets.LIST) do
        assert(catalog[preset.name] ~= nil, code .. " has no translation for preset " .. preset.name)
      end
    end
  end
  -- test_presets_apply_to_channels_only
  do
    local filters = seeded()
    for _, rule in ipairs(filters.rules) do
      assert(rule.scope == "channel", "preset " .. rule.presetId .. " is channel-only")
    end
    local own = assert(KeywordRules.Add(filters, "gold"))
    assert(own.scope == nil, "the player's own rules have no scope")
  end

  -- test_seed_scopes_presets_saved_by_older_builds
  do
    local filters = seeded()
    for _, rule in ipairs(filters.rules) do
      rule.scope = nil
    end
    local own = assert(KeywordRules.Add(filters, "gold"))
    RulePresets.Seed(filters)
    for _, rule in ipairs(filters.rules) do
      if rule ~= own then
        assert(rule.scope == "channel", "saved preset " .. rule.presetId .. " becomes channel-only")
      end
    end
    assert(own.scope == nil, "the player's own rule keeps applying everywhere")
  end

  -- test_saved_preset_takes_the_current_title_and_default_words
  do
    -- A ready-made rule saved under an older title and default words picks
    -- up the new ones at load; words the player edited stay.
    local old = { name = "WTS / WTB", presetId = "wtsWtb", scope = "channel", words = { "wts/wtb" }, enabled = true, blocked = 0 }
    local filters = { rules = { old }, seededPresets = { wtsWtb = true } }
    RulePresets.Seed(filters)
    assert(old.name == "WTS / LFW", "title follows the preset, got " .. tostring(old.name))
    assert(old.words[1] == 'wts/"lfw"/"looking for work"' and #old.words == 1, "untouched default words upgraded, got " .. tostring(old.words[1]))
    assert(old.enabled == true, "on/off state kept")

    local edited = { name = "WTS / WTB", presetId = "wtsWtb", scope = "channel", words = { "wts" }, enabled = false, blocked = 0 }
    filters = { rules = { edited }, seededPresets = { wtsWtb = true } }
    RulePresets.Seed(filters)
    assert(edited.words[1] == "wts", "the player's own words stay")

    -- An earlier build saved "lfw" unquoted, which also caught "halfway".
    local unquoted = { name = "WTS / WTB / LFW", presetId = "wtsWtb", scope = "channel", words = { "wts/wtb/lfw" }, enabled = true, blocked = 0 }
    filters = { rules = { unquoted }, seededPresets = { wtsWtb = true } }
    RulePresets.Seed(filters)
    assert(unquoted.words[1] == 'wts/"lfw"/"looking for work"', "unquoted lfw upgraded, got " .. tostring(unquoted.words[1]))
  end
end
