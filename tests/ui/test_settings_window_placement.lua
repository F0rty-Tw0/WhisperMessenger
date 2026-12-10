local FakeUI = require("tests.helpers.fake_ui")
local Placement = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindowPlacement")
local SettingsWindow = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindow")

local SIZE, SCREEN, GAP = { width = 720, height = 580 }, { width = 1920, height = 1080 }, 12

local function rect(left, right, top)
  return { left = left, right = right, top = top, bottom = top - 500 }
end

-- A fake UIParent and a messenger stub with edges in its own (scaled) units.
local function world(edges)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(1920, 1080)
  local messenger = factory.CreateFrame("Frame", "WhisperMessengerWindow", parent)
  messenger:SetScale(edges.scale or 1)
  function messenger:GetLeft()
    return edges.left
  end
  function messenger:GetRight()
    return edges.right
  end
  function messenger:GetTop()
    return edges.top
  end
  function messenger:GetBottom()
    return edges.top - 500
  end
  return factory, parent, messenger
end

local function build(state, edges)
  local factory, parent, messenger = world(edges)
  local moved = {}
  local win = SettingsWindow.Create(factory, {
    parent = parent,
    title = "Settings",
    state = state,
    onMoved = function(spot)
      table.insert(moved, spot)
    end,
    getMessengerFrame = function()
      return messenger
    end,
  })
  return win, parent, messenger, moved
end

local function assertTopLeft(win, parent, x, y, label)
  local point, relativeTo, relativePoint, px, py = win.frame:GetPoint(1)
  assert(point == "TOPLEFT" and relativeTo == parent and relativePoint == "BOTTOMLEFT", label .. ": TOPLEFT to UIParent BOTTOMLEFT")
  assert(px == x and py == y, label .. ": expected " .. x .. "," .. y .. " got " .. tostring(px) .. "," .. tostring(py))
end

return function()
  -- test_beside_goes_right_when_it_fits
  local x, y = Placement.Beside(rect(100, 1000, 900), SIZE, SCREEN, GAP)
  assert(x == 1012 and y == 900, "right of the messenger, tops aligned")
  -- test_beside_right_edge_exactly_fits
  x = Placement.Beside(rect(300, 1188, 900), SIZE, SCREEN, GAP)
  assert(x == 1200, "1200 + 720 = 1920 still fits on the right")
  -- test_beside_goes_left_when_right_does_not_fit
  x, y = Placement.Beside(rect(1000, 1900, 900), SIZE, SCREEN, GAP)
  assert(x == 268 and y == 900, "left of the messenger")
  -- test_beside_centers_when_neither_side_fits
  x, y = Placement.Beside(rect(300, 1700, 900), SIZE, SCREEN, GAP)
  assert(x == 600 and y == 830, "centered on the screen")
  -- test_beside_clamps_the_top_to_the_screen
  _, y = Placement.Beside(rect(100, 1000, 1200), SIZE, SCREEN, GAP)
  assert(y == 1080, "top never above the screen")
  _, y = Placement.Beside(rect(100, 1000, 400), SIZE, SCREEN, GAP)
  assert(y == 580, "bottom never below the screen")

  -- test_first_open_without_a_spot_places_beside_the_scaled_messenger
  do
    local win, parent, _, moved = build(nil, { left = 100, right = 700, top = 600, scale = 1.5 })
    win.show()
    assertTopLeft(win, parent, 1062, 900, "scaled messenger edges (150..1050, top 900)")
    assert(win.isShown() and #moved == 0, "shown, and the spot is not saved")
  end

  -- test_empty_marker_counts_as_no_spot
  do
    local win, parent = build({}, { left = 100, right = 1000, top = 900 })
    win.show()
    assertTopLeft(win, parent, 1012, 900, "{} marker")
  end

  -- test_saved_spot_wins_over_placement
  do
    local win, parent = build({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 }, { left = 100, right = 1000, top = 900 })
    win.show()
    assertTopLeft(win, parent, 40, 700, "saved spot")
  end

  -- test_reset_position_re_places_beside_and_forgets_the_spot
  do
    local win, parent, messenger = build(
      { anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 },
      { left = 1000, right = 1900, top = 900 }
    )
    win.show()
    win.resetPosition(messenger)
    assertTopLeft(win, parent, 268, 900, "reset re-places beside")
    win.hide()
    win.show()
    assertTopLeft(win, parent, 268, 900, "the old spot is gone")
  end

  -- test_apply_saved_spot_moves_the_window
  do
    local win, parent = build(nil, { left = 100, right = 1000, top = 900 })
    win.show()
    win.applySavedSpot({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 5, y = 600 })
    assertTopLeft(win, parent, 5, 600, "a new shared spot moves it")
  end

  -- test_place_beside_centers_when_messenger_has_no_edges (plain fake frame: no GetLeft/GetRight/GetTop/GetBottom)
  do
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    parent:SetSize(1920, 1080)
    local plain = factory.CreateFrame("Frame", "WhisperMessengerWindow", parent)
    local win = SettingsWindow.Create(factory, {
      parent = parent,
      title = "Settings",
      getMessengerFrame = function()
        return plain
      end,
    })
    win.show()
    local point, relativeTo, relativePoint = win.frame:GetPoint(1)
    assert(point == "CENTER" and relativeTo == parent and relativePoint == "CENTER", "no messenger edges: centered, got " .. tostring(point))
  end
end
