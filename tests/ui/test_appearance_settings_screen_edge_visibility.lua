-- Screen edge shows only while Compact window is on; Edge glow only while a
-- screen edge is picked too. Hidden rows close the gap. There is no Glow color
-- row: the glow always uses the theme's accent.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local Theme = require("WhisperMessenger.UI.Theme")

local EDGE_ROWS = { "Screen edge", "Edge glow" }

local function create(config)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local case = { changes = {}, relayouts = 0 }
  case.result = AppearanceSettings.Create(factory, parent, config or {}, {
    onChange = function(key, value)
      case.changes[#case.changes + 1] = { key = key, value = value }
    end,
    onLayoutChanged = function()
      case.relayouts = case.relayouts + 1
    end,
  })
  return case
end

local function anchorOf(case, label)
  return select(2, FindUI.byLabel(case.result.frame, label):GetPoint())
end

-- state: "compact_off" (both hidden), "edge_off" (only Screen edge),
-- "edge_on" (both).
local SHOWN = {
  compact_off = { ["Screen edge"] = false, ["Edge glow"] = false },
  edge_off = { ["Screen edge"] = true, ["Edge glow"] = false },
  edge_on = { ["Screen edge"] = true, ["Edge glow"] = true },
}
local ABOVE = { compact_off = "Compact window", edge_off = "Screen edge", edge_on = "Edge glow" }

local function assertEdgeRows(case, state, why)
  local frame = case.result.frame
  for _, label in ipairs(EDGE_ROWS) do
    local shown = SHOWN[state][label]
    assert(FindUI.byLabel(frame, label):IsShown() == shown, label .. (shown and " shown" or " hidden") .. ": " .. why)
  end
  local above = ABOVE[state]
  assert(anchorOf(case, "Window animation") == FindUI.byLabel(frame, above), "Window animation sits under " .. above .. ": " .. why)
  -- Under the Screen edge selector the slider gap; under a toggle the usual toggle-to-toggle gap.
  local spacing = state == "edge_off" and Theme.LAYOUT.SETTINGS_SLIDER_ROW_SPACING or Theme.LAYOUT.SETTINGS_TOGGLE_ROW_SPACING
  local offsetY = select(5, FindUI.byLabel(frame, "Window animation"):GetPoint())
  assert(offsetY == -spacing, "gap " .. spacing .. " under " .. above .. ", got " .. tostring(offsetY) .. ": " .. why)
end

local function pickEdge(case, key)
  for _, btn in ipairs(FindUI.selectorButtons(case.result.frame, "Screen edge")) do
    if btn._key == key then
      btn.scripts.OnClick(btn)
      return
    end
  end
  error("no Screen edge button " .. key)
end

return function()
  -- test_compact_off_hides_the_edge_rows_and_closes_the_gap
  assertEdgeRows(create({ compactLayout = false, screenEdge = "left" }), "compact_off", "compact off")

  -- test_compact_on_with_the_edge_off_shows_only_the_screen_edge_row
  assertEdgeRows(create({ compactLayout = true }), "edge_off", "edge off")
  assertEdgeRows(create(), "edge_off", "nothing saved: compact reads as on, the edge as off")

  -- test_compact_on_with_an_edge_shows_both
  assertEdgeRows(create({ compactLayout = true, screenEdge = "right" }), "edge_on", "edge right")

  -- test_picking_a_side_shows_the_glow_row_and_off_hides_it
  do
    local case = create({ compactLayout = true })
    pickEdge(case, "left")
    assertEdgeRows(case, "edge_on", "picked left")
    assert(case.relayouts == 1, "page remeasured once, got " .. case.relayouts)
    pickEdge(case, "off")
    assertEdgeRows(case, "edge_off", "picked off")
    assert(case.relayouts == 2, "page remeasured again, got " .. case.relayouts)
  end

  -- test_flipping_compact_shows_and_hides_them_and_relayouts_the_page
  do
    local case = create({ compactLayout = false, screenEdge = "left" })
    local toggle = FindUI.toggle(case.result.frame, "Compact window")
    FindUI.click(toggle)
    assertEdgeRows(case, "edge_on", "turned on")
    assert(case.relayouts == 1, "page remeasured once, got " .. case.relayouts)
    FindUI.click(toggle)
    assertEdgeRows(case, "compact_off", "turned off")
    assert(case.relayouts == 2, "page remeasured again, got " .. case.relayouts)
  end

  -- test_a_cancelled_reload_puts_the_rows_back_with_the_toggle
  do
    local case = create({ compactLayout = true, screenEdge = "left" })
    FindUI.click(FindUI.toggle(case.result.frame, "Compact window"))
    case.result.setCompactLayout(true)
    assertEdgeRows(case, "edge_on", "reload cancelled")
  end

  -- test_reset_to_defaults_hides_them_with_compact_off
  do
    local case = create({ compactLayout = true, screenEdge = "left" })
    FindUI.click(FindUI.byLabel(case.result.frame, "Reset to Defaults"))
    assertEdgeRows(case, "compact_off", "reset")
  end

  -- test_reset_with_compact_kept_on_hides_the_glow_row
  do
    local case = create({ compactLayout = true, screenEdge = "left" })
    FindUI.click(FindUI.byLabel(case.result.frame, "Reset to Defaults"))
    case.result.setCompactLayout(true)
    assertEdgeRows(case, "edge_off", "reset sends the edge back to off")
  end

  -- test_no_glow_color_row_while_an_edge_is_picked
  do
    local case = create({ compactLayout = true, screenEdge = "left" })
    assert(FindUI.text(case.result.frame, "Glow color") == nil, "no Glow color row")
  end
end
