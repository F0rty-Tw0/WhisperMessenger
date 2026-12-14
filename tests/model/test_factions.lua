local Factions = require("WhisperMessenger.Model.Identity.Factions")
local Localization = require("WhisperMessenger.Locale.Localization")

local function inferUnderLocale(locale, raceTag)
  Localization.Configure({
    getLocale = function()
      return locale
    end,
  })
  local ok, result = pcall(Factions.InferFaction, raceTag)
  Localization.Configure({
    getLocale = function()
      return "enUS"
    end,
  })
  assert(ok, tostring(result))
  return result
end

return function()
  -- Faction is a data token compared with UnitFactionGroup("player"), which is
  -- English in every client language, so it must never be translated.
  local horde = inferUnderLocale("ruRU", "Orc")
  assert(horde == "Horde", "ruRU Orc should be Horde, got " .. tostring(horde))
  local alliance = inferUnderLocale("ruRU", "Human")
  assert(alliance == "Alliance", "ruRU Human should be Alliance, got " .. tostring(alliance))

  -- Normal lookups
  assert(Factions.InferFaction("Human") == "Alliance", "Human should be Alliance")
  assert(Factions.InferFaction("Orc") == "Horde", "Orc should be Horde")
  assert(Factions.InferFaction("Pandaren") == nil, "Pandaren should be nil (neutral)")
  assert(Factions.InferFaction(nil) == nil, "nil raceTag should return nil")

  -- Non-string types must not crash (guards against tainted/unexpected values)
  assert(Factions.InferFaction(42) == nil, "numeric raceTag should return nil")
  assert(Factions.InferFaction(true) == nil, "boolean raceTag should return nil")
  assert(Factions.InferFaction({}) == nil, "table raceTag should return nil")
end
