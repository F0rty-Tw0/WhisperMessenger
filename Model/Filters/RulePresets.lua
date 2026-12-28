local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Ready-made keyword rules, adapted from Global Ignore List's default spam
-- filters (GlobalIgnoreList.lua, 2026-08). Each is seeded once per account as
-- an ordinary rule the player can edit, switch off or remove; ids recorded in
-- `filters.seededPresets` keep a removed preset from coming back. Words are
-- lowercase. "|H<type>:" link codes match as "h<type>:" because rule text
-- never contains "|", WoW's escape character. GIL's non-Latin and politics
-- filters need whole-word or script matching and are left out. Presets only
-- filter channels, say and yell (scope "channel"): guild, party and raid lines
-- are people the player plays with, not spam.
local RulePresets = {}

local ipairs = ipairs

local SCOPE = "channel"

local ANY_LINK = "hitem:/hspell:/hachievement:/hmount:/hbattlepet:/hjournal:/hquest:"

-- Someone asking for a service, who may be the player's next customer.
local NOT_A_CUSTOMER = '-"lf"/"wtb"/"looking for"'
-- "guild" in English, Polish, German, Italian and Spanish. "gilde" quoted:
-- "gilded" is in item names.
local GUILD_NAMED = 'guild/gildia/"gilde"/gilda/hermandad/</hclubfinder:'
-- Only guilds "recruit", so these words count without a guild's name.
local GUILD_OR_RECRUITING = GUILD_NAMED .. "/recruiting/reclut/recrut/rekrut"
-- Recruiting words in English, Spanish, Romanian, French, German and Czech.
-- "hleda" quoted: "hledam" is a player looking for a guild.
local GUILD_AD = 'recruit/reclut/recrut/rekrut/progress/seek/raidteam/"raid team"/openings/"active community"/"social"/hledame/"hleda"/nabira'
-- Ads that say none of those: Spanish, Swedish and English. Not "busca" or
-- "buscamos" alone: "Mago busca guild" is a player looking for one. "lkomna" is
-- "välkomna" (welcome) without its "ä", which string.lower can damage.
local MORE_GUILD_AD = '/"busca gente"/raidea/horario/lkomna/"active raiders"'
local LOOKING_FOR_GUILD = '-"busco"'

-- Ids are saved; never rename or reuse one. Names are English locale keys.
RulePresets.LIST = {
  { id = "analSpam", name = '"Anal" link spam', words = { '"anal"/analan', ANY_LINK }, enabled = true },
  { id = "thunderfury", name = "Thunderfury links", words = { "hitem:19019:" }, enabled = true },
  {
    id = "mythicSellers",
    name = "Mythic+ and raid sellers",
    words = {
      "wts/sell/offer/cheap/starting",
      "m+/boost/carry/raid/mythic/keys/afk/hachievement:/hjournal:",
    },
  },
  {
    id = "professionSellers",
    name = "Profession sellers",
    words = { "lfw/trade/order/tip/%/max/free/craft/mats/pay", "htrade:/hitem:", NOT_A_CUSTOMER },
    previousWords = { { "lfw/trade/order/tip/%/max/free/craft/mats/pay", "htrade:/hitem:" } },
  },
  {
    id = "powerLeveling",
    name = "Power-leveling sellers",
    words = { "wts/service/sell/fast/afk", "power/pwr", "level/lvl" },
  },
  -- previousWords: older default word lists, upgraded at load when unedited.
  -- "we need" is left out: "guild run, we need a healer" is a group ad.
  {
    id = "guildRecruitment",
    name = "Guild recruitment",
    words = { GUILD_OR_RECRUITING .. '/"active raiders"', GUILD_AD .. MORE_GUILD_AD, LOOKING_FOR_GUILD },
    previousWords = {
      { "guild/</hclubfinder:", "recruit/progress/seek" },
      { "guild/</hclubfinder:", 'recruit/progress/seek/raidteam/"raid team"/openings/"active community"' },
      { "guild/</hclubfinder:", GUILD_AD },
      { GUILD_NAMED, GUILD_AD },
      { GUILD_OR_RECRUITING, GUILD_AD },
    },
  },
  { id = "communityRecruitment", name = "Community recruitment", words = { "hclubfinder:" } },
  -- Buyers have their own rule below; the id is from when this one hid them too.
  -- "lfw" quoted: as a bare substring it also caught "halfway" and "Wolfwood".
  {
    id = "wtsWtb",
    name = "WTS / LFW",
    words = { 'wts/"lfw"/"looking for work"' },
    previousWords = { { "wts/wtb" }, { "wts/wtb/lfw" }, { 'wts/wtb/"lfw"' } },
  },
  { id = "buyers", name = "WTB", words = { "wtb" } },
  -- Whole words: "port" is in "support" and "tip" in "multiple". Prices are
  -- left out: "LF TB port 50s" is a buyer.
  {
    id = "portalSellers",
    name = "Portal sellers",
    words = { '"port"/"ports"/"portal"/"portals"/"portas"', 'sell/"free"/"tip"/"tips"/"service"/"services"', NOT_A_CUSTOMER },
    previousWords = {
      { '"port"/"ports"/"portal"/"portals"/"portas"', 'sell/"free"/"tip"/"tips"/"service"/"services"' },
    },
  },
  {
    id = "lockpickingOffers",
    name = "Lockpicking offers",
    words = { 'lockpick/"pick lock"/lockbox/junkbox', '"tip"/"tips"/"free"/"service"/"services"/offering', NOT_A_CUSTOMER },
    previousWords = {
      { 'lockpick/"pick lock"/lockbox/junkbox', '"tip"/"tips"/"free"/"service"/"services"/offering' },
    },
  },
}

local function copyWords(words)
  local copy = {}
  for index, word in ipairs(words) do
    copy[index] = word
  end
  return copy
end

local function sameWords(a, b)
  if #a ~= #b then
    return false
  end
  for index, word in ipairs(a) do
    if b[index] ~= word then
      return false
    end
  end
  return true
end

-- A saved ready-made rule takes the preset's current title (players can't
-- rename rules) and its current words if it still holds an older default.
local function refreshSaved(rule, preset)
  rule.name = preset.name
  for _, oldWords in ipairs(preset.previousWords or {}) do
    if type(rule.words) == "table" and sameWords(rule.words, oldWords) then
      rule.words = copyWords(preset.words)
      return
    end
  end
end

function RulePresets.Seed(filters)
  local seededIds = filters.seededPresets
  if type(seededIds) ~= "table" then
    seededIds = {}
    filters.seededPresets = seededIds
  end
  local presetsById = {}
  for _, preset in ipairs(RulePresets.LIST) do
    presetsById[preset.id] = preset
  end
  for _, rule in ipairs(filters.rules) do
    if type(rule) == "table" and rule.presetId ~= nil then
      -- Presets saved before scopes existed applied to group lines too.
      if rule.scope == nil then
        rule.scope = SCOPE
      end
      if presetsById[rule.presetId] then
        refreshSaved(rule, presetsById[rule.presetId])
      end
    end
  end
  for _, preset in ipairs(RulePresets.LIST) do
    if not seededIds[preset.id] then
      filters.rules[#filters.rules + 1] = {
        presetId = preset.id,
        name = preset.name,
        scope = SCOPE,
        words = copyWords(preset.words),
        enabled = preset.enabled == true,
        blocked = 0,
      }
      seededIds[preset.id] = true
    end
  end
end

-- Back to a fresh install: the player's own rules go, every preset returns
-- with its original words, state and a zero count. Lists are cleared in place
-- because the Filters page and the chat filter hold them.
function RulePresets.Reset(filters)
  for index = #filters.rules, 1, -1 do
    filters.rules[index] = nil
  end
  if type(filters.seededPresets) == "table" then
    for id in pairs(filters.seededPresets) do
      filters.seededPresets[id] = nil
    end
  end
  RulePresets.Seed(filters)
end

ns.RulePresets = RulePresets
return RulePresets
