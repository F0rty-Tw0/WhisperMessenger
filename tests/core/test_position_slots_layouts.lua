local PositionSlots = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PositionSlots")
local TableUtils = require("WhisperMessenger.Util.TableUtils")

local function spot(x)
  return { anchorPoint = "CENTER", relativePoint = "CENTER", x = x, y = 0 }
end

local function makeSlots(shared, account, character, layout)
  account.settings = account.settings or {}
  account.settings.shareWidgetPosition = shared
  return PositionSlots.Create({
    accountState = account,
    characterState = character,
    tableUtils = TableUtils,
    layoutKey = function()
      return layout.name
    end,
  })
end

local function test_a_drag_is_saved_for_the_layout_and_for_the_plain_key()
  local character = { icon = spot(1) }
  local layout = { name = "pc" }
  local slots = makeSlots(false, {}, character, layout)

  slots.write("icon", spot(50))

  assert(character["icon@pc"].x == 50, "the drag lands on the layout's own key")
  assert(character.icon.x == 50, "the plain key follows every save")
end

local function test_each_layout_reads_its_own_spot()
  local layout = { name = "pc" }
  local slots = makeSlots(false, {}, {}, layout)
  slots.write("window", spot(10))
  layout.name = "laptop"
  slots.write("window", spot(20))

  assert(slots.read("window").x == 20, "laptop reads its own spot")
  layout.name = "pc"
  assert(slots.read("window").x == 10, "pc reads its own spot")
end

local function test_a_new_or_renamed_layout_opens_where_the_last_save_was()
  local layout = { name = "Modern" }
  local slots = makeSlots(false, {}, {}, layout)
  slots.write("window", spot(33))

  layout.name = "Modern 2"

  assert(slots.read("window").x == 33, "a layout with no spot of its own reads the plain key")
end

local function test_a_layout_without_a_spot_falls_back_to_the_older_one()
  local layout = { name = "laptop" }
  local slots = makeSlots(false, {}, { window = spot(7) }, layout)

  assert(slots.read("window").x == 7, "the unsuffixed spot is the fallback")
end

local function test_compact_window_marker_still_applies_without_any_spot()
  local layout = { name = "laptop" }
  local slots = makeSlots(false, {}, {}, layout)

  local state = slots.read("compactWindow")
  assert(type(state) == "table" and next(state) == nil, "no spot reads as the default marker")
end

local function test_reset_in_a_layout_does_not_bring_the_older_spot_back()
  local layout = { name = "laptop" }
  local slots = makeSlots(false, {}, { settingsWindow = spot(9), compactWindow = spot(9) }, layout)

  slots.reset("settingsWindow")
  slots.reset("compactWindow")

  assert(next(slots.read("settingsWindow")) == nil, "settings window is back at the default")
  assert(next(slots.read("compactWindow")) == nil, "compact window is back at the default")
  layout.name = "pc"
  assert(slots.read("settingsWindow") == nil, "another layout does not get the older spot either")
end

local function test_the_minimap_button_is_not_layout_bound()
  local character = {}
  local layout = { name = "pc" }
  local slots = makeSlots(false, {}, character, layout)

  slots.write("minimapIcon", { angle = 3 })

  assert(character.minimapIcon and character.minimapIcon.angle == 3, "the minimap spot keeps its plain key")
end

local function test_without_a_layout_the_plain_keys_are_used()
  local character = {}
  local layout = {}
  local slots = makeSlots(false, {}, character, layout)

  slots.write("icon", spot(5))

  assert(character.icon.x == 5, "no layout name means the plain key")
end

local function test_sharing_ignores_edit_mode_layouts()
  local account = {}
  local character = {}
  local layout = { name = "Tank" }
  local slots = makeSlots(true, account, character, layout)

  slots.write("window", spot(300))
  layout.name = "Healer"

  assert(slots.read("window").x == 300, "a tank and a healer layout share the one spot")
  assert(account.sharedWindow.x == 300, "the shared spot stays on the plain account key")
  assert(account["sharedWindow@Tank"] == nil and character["window@Tank"] == nil, "no layout key is written while sharing")
end

local function test_turning_sharing_off_returns_to_the_last_personal_spot()
  local account = { settings = { shareWidgetPosition = false } }
  local layout = { name = "Tank" }
  local slots = makeSlots(false, account, {}, layout)
  slots.write("icon", spot(12))

  account.settings.shareWidgetPosition = true
  slots.onToggle(true)
  assert(account.sharedWidgetPosition.x == 12, "sharing starts from the last personal spot")
  account.settings.shareWidgetPosition = false
  layout.name = "Healer"

  assert(slots.read("icon").x == 12, "turning sharing off shows the personal spot again")
end

local function test_held_writes_change_nothing()
  local character = {}
  local layout = { name = "pc" }
  local slots = makeSlots(false, {}, character, layout)

  slots.holdWrites(function()
    slots.write("icon", spot(99))
  end)
  assert(character.icon == nil and character["icon@pc"] == nil, "a write during a reapply is dropped")

  slots.write("icon", spot(1))
  assert(character.icon.x == 1, "writes work again afterwards")
end

local function test_held_writes_are_released_after_an_error()
  local slots = makeSlots(false, {}, {}, { name = "pc" })

  local ok = pcall(slots.holdWrites, function()
    error("boom")
  end)

  assert(not ok, "the error still surfaces")
  slots.write("icon", spot(2))
  assert(slots.read("icon").x == 2, "writes are not stuck on hold")
end

return function()
  test_a_drag_is_saved_for_the_layout_and_for_the_plain_key()
  test_each_layout_reads_its_own_spot()
  test_a_new_or_renamed_layout_opens_where_the_last_save_was()
  test_a_layout_without_a_spot_falls_back_to_the_older_one()
  test_compact_window_marker_still_applies_without_any_spot()
  test_reset_in_a_layout_does_not_bring_the_older_spot_back()
  test_the_minimap_button_is_not_layout_bound()
  test_without_a_layout_the_plain_keys_are_used()
  test_sharing_ignores_edit_mode_layouts()
  test_turning_sharing_off_returns_to_the_last_personal_spot()
  test_held_writes_change_nothing()
  test_held_writes_are_released_after_an_error()
end
