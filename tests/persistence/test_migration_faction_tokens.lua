local Migrations = require("WhisperMessenger.Persistence.Migrations")
local Schema = require("WhisperMessenger.Persistence.Schema")

local LOCALES = { "ruRU", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "koKR", "zhCN", "zhTW" }

local function migrateFaction(factionName)
  local state = Migrations.Apply({
    schemaVersion = 7,
    conversations = { ["me::WOW::thrall-area52"] = { channel = "WOW", factionName = factionName, messages = {} } },
  }, Schema)
  return state.conversations["me::WOW::thrall-area52"].factionName
end

return function()
  -- Older versions saved the translated faction name; it goes back to the English token.
  assert(migrateFaction("Орда") == "Horde", "ruRU Horde should become Horde")

  -- English tokens and missing factions stay as they are.
  assert(migrateFaction("Horde") == "Horde", "Horde should stay Horde")
  assert(migrateFaction("Alliance") == "Alliance", "Alliance should stay Alliance")
  assert(migrateFaction(nil) == nil, "a missing faction should stay missing")

  -- Every catalog's translation is mapped back.
  for _, code in ipairs(LOCALES) do
    local catalog = require("WhisperMessenger.Locale." .. code)
    for _, token in ipairs({ "Alliance", "Horde" }) do
      local translated = catalog[token]
      assert(translated ~= nil, code .. " has no translation for " .. token)
      local migrated = migrateFaction(translated)
      assert(migrated == token, code .. " " .. tostring(translated) .. " should become " .. token .. ", got " .. tostring(migrated))
    end
  end

  assert(Migrations.CURRENT_VERSION == 8, "faction repair bumps the schema to 8")
end
