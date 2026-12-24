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

local function test_a_drag_is_saved_for_the_active_layout_only()
  local character = { icon = spot(1) }
  local layout = { name = "pc" }
  local slots = makeSlots(false, {}, character, layout)

  slots.write("icon", spot(50))

  assert(character["icon@pc"].x == 50, "the drag lands on the layout's own key")
  assert(character.icon.x == 1, "the older spot is left alone")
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
  assert(slots.read("settingsWindow").x == 9, "another layout keeps the older spot")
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

local function test_sharing_keeps_a_spot_per_layout_on_the_account()
  local account = { sharedWidgetPosition = spot(300) }
  local layout = { name = "pc" }
  local slots = makeSlots(true, account, {}, layout)

  assert(slots.read("icon").x == 300, "a layout without a shared spot seeds from the older account spot")
  slots.write("icon", spot(310))
  layout.name = "laptop"
  assert(slots.read("icon").x == 300, "another layout is unaffected by the first one's drag")
  assert(account["sharedWidgetPosition@pc"].x == 310, "the account spot is per layout")
end

local function test_watch_layout_runs_the_callback_on_the_event()
  local registered, onEvent
  local frame = {
    RegisterEvent = function(_, event)
      registered = event
    end,
    SetScript = function(_, name, fn)
      if name == "OnEvent" then
        onEvent = fn
      end
    end,
  }
  local calls = 0
  PositionSlots.WatchLayout({
    CreateFrame = function()
      return frame
    end,
  }, function()
    calls = calls + 1
  end)

  assert(registered == "EDIT_MODE_LAYOUTS_UPDATED", "the layout event is watched")
  onEvent()
  assert(calls == 1, "the callback runs on the event")
end

local function test_active_layout_key_reads_the_edit_mode_manager()
  local saved = _G.EditModeManagerFrame
  _G.EditModeManagerFrame = {
    GetActiveLayoutInfo = function()
      return { layoutName = "pc" }
    end,
  }
  assert(PositionSlots.ActiveLayoutKey() == "pc", "the active layout's name")
  _G.EditModeManagerFrame = nil
  assert(PositionSlots.ActiveLayoutKey() == nil, "no manager means no key")
  _G.EditModeManagerFrame = saved
end

return function()
  test_a_drag_is_saved_for_the_active_layout_only()
  test_each_layout_reads_its_own_spot()
  test_a_layout_without_a_spot_falls_back_to_the_older_one()
  test_compact_window_marker_still_applies_without_any_spot()
  test_reset_in_a_layout_does_not_bring_the_older_spot_back()
  test_the_minimap_button_is_not_layout_bound()
  test_without_a_layout_the_plain_keys_are_used()
  test_sharing_keeps_a_spot_per_layout_on_the_account()
  test_watch_layout_runs_the_callback_on_the_event()
  test_active_layout_key_reads_the_edit_mode_manager()
end
