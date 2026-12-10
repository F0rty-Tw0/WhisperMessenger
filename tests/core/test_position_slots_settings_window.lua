local PositionSlots = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PositionSlots")
local TableUtils = require("WhisperMessenger.Util.TableUtils")

local function makeSlots(shared, accountState, characterState)
  accountState.settings = { shareWidgetPosition = shared }
  return PositionSlots.Create({ accountState = accountState, characterState = characterState, tableUtils = TableUtils })
end

local function spot(x)
  return { anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = x, y = 700 }
end

return function()
  -- test_read_without_a_spot_is_nil
  assert(makeSlots(false, {}, {}).read("settingsWindow") == nil, "no spot: placed beside the messenger")

  -- test_drag_without_sharing_writes_a_copy_to_this_character
  do
    local account, character = {}, {}
    local slots = makeSlots(false, account, character)
    local moved = spot(40)
    slots.write("settingsWindow", moved)
    assert(character.settingsWindow.x == 40 and character.settingsWindow ~= moved, "a copy on this character")
    assert(account.sharedSettingsWindow == nil, "account untouched")
  end

  -- test_shared_read_seeds_the_account_from_this_character
  do
    local account, character = {}, { settingsWindow = spot(40) }
    local slots = makeSlots(true, account, character)
    assert(slots.read("settingsWindow").x == 40 and account.sharedSettingsWindow.x == 40, "seeded from this character")
  end

  -- test_shared_read_without_any_spot_is_the_marker
  do
    local slots = makeSlots(true, {}, {})
    assert(next(slots.read("settingsWindow")) == nil, "{} marker: no anchor")
  end

  -- test_drag_while_sharing_writes_the_account_spot
  do
    local account, character = { sharedSettingsWindow = spot(1) }, { settingsWindow = spot(40) }
    makeSlots(true, account, character).write("settingsWindow", spot(55))
    assert(account.sharedSettingsWindow.x == 55 and character.settingsWindow.x == 40, "account moves, character stays")
  end

  -- test_reset_without_sharing_clears_this_character
  do
    local character = { settingsWindow = spot(40) }
    local shown = makeSlots(false, {}, character).reset("settingsWindow")
    assert(shown == nil and character.settingsWindow == nil, "cleared")
  end

  -- test_reset_while_sharing_stores_the_marker_and_never_reseeds
  do
    local account, character = { sharedSettingsWindow = spot(1) }, { settingsWindow = spot(40) }
    local slots = makeSlots(true, account, character)
    local shown = slots.reset("settingsWindow")
    slots.seedAll()
    assert(shown == nil and next(account.sharedSettingsWindow) == nil, "account spot is the marker")
    assert(character.settingsWindow.x == 40, "this character's own spot is untouched")
  end

  -- test_toggle_on_copies_this_characters_spot_to_the_account
  do
    local account, character = {}, { settingsWindow = spot(40) }
    makeSlots(true, account, character).onToggle(true)
    assert(account.sharedSettingsWindow.x == 40, "sharing starts from this character's spot")
  end

  -- test_reapply_moves_the_settings_window_and_skips_it_when_missing
  do
    local character = { settingsWindow = spot(40) }
    local slots = makeSlots(false, {}, character)
    local applied = {}
    PositionSlots.Reapply(slots, {
      settingsWindow = {
        applySavedSpot = function(s)
          table.insert(applied, s)
        end,
      },
    })
    assert(#applied == 1 and applied[1] == character.settingsWindow, "settings window gets its slot's spot")
    PositionSlots.Reapply(slots, {})
  end
end
