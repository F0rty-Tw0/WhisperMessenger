local CompactWindow = require("tests.helpers.compact_window")
local Theme = require("WhisperMessenger.UI.Theme")

-- What the window owes the button docked on it: its place in the draw order,
-- room on screen for the spot that sticks out past its corner, and saving
-- where it goes.

local L = Theme.LAYOUT

local build = CompactWindow.Build

local function at(region, left, top)
  rawset(region, "GetLeft", function()
    return left
  end)
  rawset(region, "GetTop", function()
    return top
  end)
end

-- A spot sticking out 7 left of the window and 17 above it.
local function layOut(case)
  at(case.window.frame, 100, 900)
  at(case.rodeTo.region, 93, 917)
end

local function titleOffset(case)
  return select(4, case.window.newConversationButton:GetPoint())
end

return function()
  -- test_the_docked_button_follows_the_window_back_and_forward
  do
    local case = build()
    local frame = case.window.frame
    frame:Show()
    frame.scripts.OnEvent(frame, "GLOBAL_MOUSE_DOWN")
    assert(frame:GetFrameStrata() == "MEDIUM", "a click elsewhere sends the window back")
    assert(case.rideStrata == "MEDIUM", "and the button with it")
    frame.scripts.OnMouseDown(frame)
    assert(case.rideStrata == "HIGH", "a click on the window brings both forward")
  end

  -- test_pressing_the_docked_button_keeps_the_window_forward
  do
    local case = build()
    local frame = case.window.frame
    frame:Show()
    local saved = rawget(_G, "GetMouseFocus")
    rawset(_G, "GetMouseFocus", function()
      return case.fab
    end)
    frame.scripts.OnEvent(frame, "GLOBAL_MOUSE_DOWN")
    rawset(_G, "GetMouseFocus", saved)
    assert(frame:GetFrameStrata() == "HIGH", "a press to close or drag is on the window, not elsewhere")
    assert(case.rideStrata == "HIGH", "so the button stays with it")
  end

  -- test_the_button_takes_the_windows_strata_on_docking
  do
    local case = build()
    case.window.frame:Show()
    assert(case.rideStrata == "HIGH", "a reopen mid-glide may find it still down with the old window")
  end

  -- test_dragging_by_the_button_saves_the_window
  do
    local case = build({
      isOpenAtSavedSpot = function()
        return true
      end,
    })
    case.window.frame:Show()
    case.rideHandlers.beginDrag()
    case.rideHandlers.endDrag()
    assert(case.saved.state ~= nil, "players who later lose the button reopen it there")
    assert(case.saved.state.width == L.COMPACT_WINDOW_WIDTH, "got " .. tostring(case.saved.state.width))
    assert(case.homeMoves == 0 and case.adopted == 0, "the button's home stays put")
  end

  -- test_dragging_by_the_button_moves_the_button_home_when_the_option_is_off
  do
    local case = build({
      isOpenAtSavedSpot = function()
        return false
      end,
    })
    case.window.frame:Show()
    case.rideHandlers.beginDrag()
    case.rideHandlers.endDrag()
    assert(case.saved.state ~= nil, "the window is still saved")
    assert(case.adopted == 1, "the button's spot becomes its home, got " .. case.adopted)
  end

  -- test_reset_brings_the_window_to_the_screen_centre
  do
    local case = build()
    local frame = case.window.frame
    frame:Show()
    frame:SetSize(500, 700)
    local reset = case.window.resetWindowButton
    reset.scripts.OnClick(reset)
    local point, relativeTo, relativePoint, x, y = frame:GetPoint()
    assert(point == "TOPLEFT" and relativePoint == "CENTER", "got " .. tostring(point) .. "," .. tostring(relativePoint))
    assert(relativeTo == frame:GetParent(), "on the screen")
    assert(x == -L.COMPACT_WINDOW_WIDTH / 2 and y == L.COMPACT_WINDOW_HEIGHT / 2, "got " .. tostring(x) .. "," .. tostring(y))
    assert(frame.width == L.COMPACT_WINDOW_WIDTH, "compact size, got " .. tostring(frame.width))
    assert(case.homeMoves == 0, "the button's own home stays: it has its own reset")
  end

  -- test_reset_with_settings_open_centres_the_narrow_window
  do
    local case = build()
    local frame = case.window.frame
    frame:Show()
    case.window.setOptionsVisible(true)
    local reset = case.window.resetWindowButton
    reset.scripts.OnClick(reset)
    local _, _, _, x = frame:GetPoint()
    assert(x == -L.COMPACT_WINDOW_WIDTH / 2, "settings close to a centred compact window, got " .. tostring(x))
    assert(frame.width == L.COMPACT_WINDOW_WIDTH, "settings leave the window narrow, got " .. tostring(frame.width))
  end

  -- test_the_rail_saves_through_the_compact_window
  do
    local case = build({ state = { contactsCollapsed = true } })
    case.window.frame:Show()
    case.window.setOptionsVisible(true)
    local search = case.window.contactsRailSearchButton
    search.scripts.OnClick(search)
    assert(case.saved.state ~= nil, "settings never widen the window, so the rail's change saves")
  end

  -- test_with_no_button_the_title_buttons_use_the_corner
  do
    local case = build({
      getDockIcon = function()
        return nil
      end,
    })
    case.window.frame:Show()
    assert(titleOffset(case) == L.TITLE_BAR_INSET_X, "got " .. tostring(titleOffset(case)))
  end

  -- test_a_docked_button_keeps_the_corner_clear
  do
    local case = build()
    case.window.frame:Show()
    assert(titleOffset(case) == L.TITLE_BAR_INSET_X + L.COMPACT_ICON_SLOT_CLEARANCE, "got " .. tostring(titleOffset(case)))
  end

  -- test_the_corner_follows_the_icon_mode_with_the_window_open
  do
    local dockable = true
    local case
    case = build({
      getDockIcon = function()
        return dockable and case.icon or nil
      end,
    })
    case.window.frame:Show()
    dockable = false
    case.window.dockCompactIcon()
    assert(titleOffset(case) == L.TITLE_BAR_INSET_X, "the button left, so the room comes back")
    dockable = true
    case.window.dockCompactIcon()
    assert(titleOffset(case) == L.TITLE_BAR_INSET_X + L.COMPACT_ICON_SLOT_CLEARANCE, "and it is back on the spot")
  end

  -- test_a_button_appearing_on_an_open_window_docks_at_once
  do
    local dockable = false
    local case
    case = build({
      getDockIcon = function()
        return dockable and case.icon or nil
      end,
    })
    local frame = case.window.frame
    frame:Show()
    local point, _, _, x, y = frame:GetPoint()
    dockable = true
    case.window.dockCompactIcon()
    assert(case.rides == 1, "rides to the spot")
    assert(case.rideHandlers ~= nil, "a drag moves the window, like any docked button")
    assert(case.rideStrata == "HIGH", "with the window")
    assert(titleOffset(case) == L.TITLE_BAR_INSET_X + L.COMPACT_ICON_SLOT_CLEARANCE, "the title buttons move clear")
    local nextPoint, _, _, nextX, nextY = frame:GetPoint()
    assert(nextPoint == point and nextX == x and nextY == y, "the open window stays where it is")
    frame:Hide()
    assert(case.homes == 1, "and it goes home on close")
  end

  -- test_a_closed_window_docks_nothing
  do
    local case = build()
    case.window.dockCompactIcon()
    assert(case.rides == 0, "it docks when the window opens")
  end

  -- test_a_button_not_on_the_window_keeps_its_strata
  do
    local case = build({
      getDockIcon = function()
        return nil
      end,
    })
    local frame = case.window.frame
    frame:Show()
    frame.scripts.OnEvent(frame, "GLOBAL_MOUSE_DOWN")
    assert(case.rideStrata == nil, "nothing docked")
  end

  -- test_opening_clamps_the_window_over_its_spot
  do
    local case = build()
    local frame = case.window.frame
    frame:Show()
    layOut(case)
    frame:Hide()
    frame:Show()
    local left, _, top = frame:GetClampRectInsets()
    assert(left == -7 and top == 17, "got " .. tostring(left) .. "," .. tostring(top))
  end

  -- test_a_spot_laid_out_a_frame_late_still_clamps
  do
    local case = build()
    local saved = rawget(_G, "C_Timer")
    local later = {}
    rawset(_G, "C_Timer", {
      After = function(_seconds, fn)
        later[#later + 1] = fn
      end,
    })
    case.window.frame:Show()
    rawset(_G, "C_Timer", saved)
    assert(#later == 1, "asks again next frame")
    layOut(case)
    later[1]()
    assert(select(3, case.window.frame:GetClampRectInsets()) == 17, "measured once it exists")
  end
end
