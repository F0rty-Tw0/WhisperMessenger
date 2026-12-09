local Migrations = require("WhisperMessenger.Persistence.Migrations")
local Schema = require("WhisperMessenger.Persistence.Schema")

return function()
  -- test_saved_glow_colour_choice_is_removed
  do
    local state = { settings = { edgeGlowColor = "custom", edgeGlowCustom = { 1, 0, 0 }, edgeGlow = false } }
    local migrated = Migrations.Apply(state, Schema)
    assert(migrated.settings.edgeGlowColor == nil, "the glow colour choice is removed")
    assert(migrated.settings.edgeGlowCustom == nil, "the custom glow colour is removed")
    assert(migrated.settings.edgeGlow == false, "the Edge glow toggle stays")
  end
end
