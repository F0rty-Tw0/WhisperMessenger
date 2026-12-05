local Migrations = require("WhisperMessenger.Persistence.Migrations")
local Schema = require("WhisperMessenger.Persistence.Schema")

return function()
  -- test_v6_saved_off_is_reset_to_unset
  do
    local migrated = Migrations.Apply({ schemaVersion = 6, settings = { showPlayerLevels = false } }, Schema)
    assert(migrated.settings.showPlayerLevels == nil, "a v6 saved false is reset")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_v3_saved_off_is_reset_to_unset
  do
    local migrated = Migrations.Apply({ schemaVersion = 3, settings = { showPlayerLevels = false } }, Schema)
    assert(migrated.settings.showPlayerLevels == nil, "a v3 saved false is reset")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_v7_saved_off_is_kept
  do
    local migrated = Migrations.Apply({ schemaVersion = 7, settings = { showPlayerLevels = false } }, Schema)
    assert(migrated.settings.showPlayerLevels == false, "a choice made after the update stays")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_v6_saved_on_is_kept
  do
    local migrated = Migrations.Apply({ schemaVersion = 6, settings = { showPlayerLevels = true } }, Schema)
    assert(migrated.settings.showPlayerLevels == true, "a saved true stays")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_v6_empty_settings_stay_empty
  do
    local migrated = Migrations.Apply({ schemaVersion = 6, settings = {} }, Schema)
    assert(next(migrated.settings) == nil, "no key is added to empty settings")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_v6_without_settings_migrates
  do
    local ok, migrated = pcall(Migrations.Apply, { schemaVersion = 6 }, Schema)
    assert(ok, "a v6 save without settings migrates: " .. tostring(migrated))
    assert(migrated.settings == nil, "settings are not created")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end

  -- test_save_without_version_keeps_saved_off
  do
    local migrated = Migrations.Apply({ settings = { showPlayerLevels = false } }, Schema)
    assert(migrated.settings.showPlayerLevels == false, "a save without a version is left alone")
  end

  -- test_new_state_has_no_settings
  do
    local migrated = Migrations.Apply(nil, Schema)
    assert(migrated.settings == nil, "settings are not created for a new state")
    assert(migrated.schemaVersion == Migrations.CURRENT_VERSION, "schema version is current")
  end
end
