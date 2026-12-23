local CompactWindow = require("tests.helpers.compact_window")
local EdgeSlideRig = require("tests.helpers.edge_slide_rig")
local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local Theme = require("WhisperMessenger.UI.Theme")

-- "Lock window position": dragging the window, its docked button or its resize
-- corner does nothing while the setting is on, in both layouts and window styles.

local L = Theme.LAYOUT

local COMPACT = { name = "compact", compactMode = true }
local REGULAR = { name = "regular", compactMode = false }
-- The Native HUD window has its own resize corner widget.
local LAYOUTS = {
  COMPACT,
  REGULAR,
  { name = "compact native HUD", compactMode = true, hudStyle = "retail" },
  { name = "regular native HUD", compactMode = false, hudStyle = "retail" },
}

-- settings: the window's saved settings. Open at saved spot is off, so a saved
-- move would also move the button's home (case.adopted).
local function open(layout, settings)
  local compactMode = layout.compactMode
  settings.showGroupChats = true
  settings.compactLayout = compactMode
  local case = CompactWindow.Build({
    compactLayout = compactMode,
    hudStyle = layout.hudStyle,
    settingsConfig = settings,
    isOpenAtSavedSpot = function()
      return false
    end,
    onResetWindowPosition = function()
      return not compactMode and { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 } or nil
    end,
  })
  CompactWindow.Lay(case)
  case.frame = case.window.frame
  case.grip = case.window.resizeGrip
  case.change = SettingsHandler.Create({
    runtime = { store = { config = {} }, window = case.window },
    accountSettings = settings,
  })
  case.frame:Show()
  case.saved.state = nil
  return case
end

local function drag(frame)
  frame.scripts.OnDragStart(frame, "LeftButton")
  frame.scripts.OnDragStop(frame)
end

return function()
  for _, layout in ipairs(LAYOUTS) do
    local name, compactMode = layout.name .. ": ", layout.compactMode

    -- test_locked_window_ignores_a_frame_drag
    do
      local case = open(layout, { lockWindowPosition = true })
      drag(case.frame)
      assert(case.frame.startedMoving == nil, name .. "a locked window does not start moving")
      assert(case.saved.state == nil and case.adopted == 0, name .. "a locked drag saves nothing")
    end

    -- test_locked_window_ignores_a_chat_header_drag
    do
      local case = open(layout, { lockWindowPosition = true })
      drag(case.window.conversation.headerFrame)
      assert(case.frame.startedMoving == nil, name .. "the chat header does not move a locked window")
      assert(case.saved.state == nil and case.adopted == 0, name .. "a locked header drag saves nothing")
    end

    -- test_locked_window_ignores_a_docked_button_drag
    do
      local case = open(layout, { lockWindowPosition = true })
      case.rideHandlers.beginDrag()
      case.rideHandlers.endDrag()
      assert(case.frame.startedMoving == nil, name .. "the docked button does not move a locked window")
      assert(case.saved.state == nil and case.adopted == 0, name .. "the button keeps its home")
    end

    -- test_unlocked_window_still_moves_and_saves
    do
      local case = open(layout, {})
      drag(case.frame)
      assert(case.frame.startedMoving == true and case.saved.state ~= nil, name .. "unlocked: the frame drags")
      case.frame.startedMoving, case.saved.state = nil, nil
      case.rideHandlers.beginDrag()
      case.rideHandlers.endDrag()
      assert(case.frame.startedMoving == true and case.saved.state ~= nil, name .. "unlocked: the button drags the window")
    end

    -- test_a_drag_after_unlocking_saves_again
    do
      local case = open(layout, { lockWindowPosition = true })
      case.frame.scripts.OnDragStart(case.frame, "LeftButton")
      case.rideHandlers.beginDrag()
      case.change("lockWindowPosition", false)
      drag(case.frame)
      assert(case.saved.state ~= nil, name .. "a frame drag saves after unlocking")
      case.saved.state = nil
      case.rideHandlers.beginDrag()
      case.rideHandlers.endDrag()
      assert(case.saved.state ~= nil, name .. "a button drag saves after unlocking")
    end

    -- test_corner_hides_and_returns_live
    do
      local case = open(layout, {})
      assert(case.grip:IsShown(), name .. "unlocked: the corner shows")
      case.change("lockWindowPosition", true)
      assert(not case.grip:IsShown(), name .. "the corner hides as soon as the lock is on")
      case.change("lockWindowPosition", false)
      assert(case.grip:IsShown(), name .. "the corner returns as soon as the lock is off")
    end

    -- test_window_built_locked_has_no_corner
    do
      local case = open(layout, { lockWindowPosition = true })
      assert(not case.grip:IsShown(), name .. "a saved lock applies when the window is built")
    end

    -- test_press_on_the_corner_starts_no_resize_while_locked
    do
      local case = open(layout, { lockWindowPosition = true })
      case.grip.scripts.OnMouseDown(case.grip, "LeftButton")
      assert(not case.grip.preview.bg:IsShown(), name .. "no resize preview")
      case.grip.scripts.OnMouseUp(case.grip, "LeftButton")
      assert(case.saved.state == nil, name .. "nothing resized, nothing saved")
    end

    -- test_reset_window_works_while_locked
    do
      local case = open(layout, { lockWindowPosition = true })
      local reset = case.window.resetWindowButton
      reset.scripts.OnClick(reset)
      local x = select(4, case.frame:GetPoint())
      assert(x == (compactMode and -L.COMPACT_WINDOW_WIDTH / 2 or 0), name .. "reset centres the locked window, got " .. tostring(x))
    end

    -- test_window_scale_works_while_locked
    do
      local case = open(layout, { lockWindowPosition = true })
      case.change("windowScale", 1.25)
      assert(case.frame:GetScale() == 1.25, name .. "a locked window still scales, got " .. tostring(case.frame:GetScale()))
    end
  end

  -- test_contact_list_divider_still_drags_while_locked
  do
    local case = open(REGULAR, { lockWindowPosition = true })
    local handle = case.window.contactsResizeHandle
    handle.scripts.OnMouseDown(handle, "LeftButton")
    handle.scripts.OnMouseUp(handle, "LeftButton")
    assert(case.saved.state ~= nil, "the list width is saved")
  end

  -- test_edge_turned_off_while_locked_keeps_the_corner_hidden
  do
    local settings = { lockWindowPosition = true, screenEdge = "left" }
    local case = open(COMPACT, settings)
    EdgeSlideRig.finish(case)
    settings.screenEdge = "off"
    case.window.applyScreenEdge(nil)
    assert(case.frame:IsMovable(), "off the edge")
    assert(not case.grip:IsShown(), "still locked, so no corner")
  end

  -- test_unlocking_at_the_edge_shows_the_corner_only_off_the_edge
  do
    local settings = { lockWindowPosition = true, screenEdge = "left" }
    local case = open(COMPACT, settings)
    EdgeSlideRig.finish(case)
    case.change("lockWindowPosition", false)
    assert(not case.grip:IsShown(), "at the edge: no corner")
    settings.screenEdge = "off"
    case.window.applyScreenEdge(nil)
    assert(case.grip:IsShown(), "off the edge and unlocked: the corner returns")
  end
end
