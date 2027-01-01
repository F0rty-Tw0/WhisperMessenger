-- Composition test: switching Edit Mode layout (or spec) moves the window to that
-- layout's spot, saves nothing while doing so, and does nothing when the layout
-- is the same or one spot is shared by every character.

local FakeUI = require("tests.helpers.fake_ui")
local PanelRegistry = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PanelRegistry")
local WindowRuntime = require("WhisperMessenger.Core.Bootstrap.WindowRuntime")

local function fakeCoordinatorModule(trackers)
  return {
    Create = function(coordOptions)
      trackers.coordOptions = coordOptions
      local visible = false
      local coord = {}
      function coord.buildSelectionState(contacts)
        return { selectedContact = contacts[1], conversation = nil, status = nil }
      end
      function coord.refreshWindow()
        return nil
      end
      function coord.setWindowVisible(nextVisible)
        visible = nextVisible
      end
      function coord.isWindowVisible()
        return visible
      end
      function coord.findLatestUnreadKey()
        return nil
      end
      function coord.scheduleAvailabilityRefresh() end
      function coord.scheduleIncomingRefresh() end
      function coord.updateIconSurfaces() end
      return coord
    end,
  }
end

-- The widget's frame records every SetPoint it receives.
local function fakeToggleIcon(trackers)
  local noop = function() end
  return {
    Create = function(_uiFactory, options)
      trackers.capturedIconOptions = options
      return {
        frame = {
          SetPoint = function(_self, ...)
            trackers.widgetPoints[#trackers.widgetPoints + 1] = { ... }
          end,
          Show = noop,
          Hide = noop,
        },
        setUnreadCount = noop,
        setIncomingPreview = noop,
        refreshTheme = noop,
      }
    end,
  }
end

-- The minimap button records every state applyRadialPosition receives.
local function fakeMinimapIconRuntime(trackers, factory)
  local noop = function() end
  return {
    Create = function()
      return {
        minimapIcon = {
          frame = factory.CreateFrame("Button", nil, nil),
          setShown = noop,
          setIncomingPreview = noop,
          setUnreadCount = noop,
          refreshTheme = noop,
          applyRadialPosition = function(state)
            trackers.minimapApplied[#trackers.minimapApplied + 1] = state
          end,
        },
        getLdbObject = function()
          return {}
        end,
      }
    end,
  }
end

local function build(accountExtras, characterState)
  local accountState = { settings = { iconMode = "both", shareWidgetPosition = true } }
  for key, value in pairs(accountExtras) do
    accountState[key] = value
  end
  local runtime = {
    accountState = accountState,
    localProfileId = "me",
    chatApi = {},
    store = { conversations = {}, config = {} },
    panelRegistry = PanelRegistry.New(),
  }
  local trackers = { widgetPoints = {}, minimapApplied = {}, windowApplied = {} }
  local factory = FakeUI.NewFactory()
  local uiParent = factory.CreateFrame("Frame", "UIParent", nil)
  uiParent:Show()

  local options = {
    runtime = runtime,
    accountState = accountState,
    characterState = characterState,
    defaultCharacterState = { window = {}, icon = {} },
    uiFactory = factory,
    uiParent = uiParent,
    bootstrap = {},
    contactsList = {
      BuildItemsForProfile = function()
        return {}
      end,
    },
    messengerWindow = {
      Create = function(_factory, windowOptions)
        trackers.windowOptions = windowOptions
        return {
          frame = factory.CreateFrame("Frame", nil, nil),
          applySavedState = function(state)
            trackers.windowApplied[#trackers.windowApplied + 1] = state
            -- With "Open at saved spot" off the dock hands the window's spot to the widget.
            trackers.capturedIconOptions.onPositionChanged({ anchorPoint = "CENTER", relativePoint = "CENTER", x = 999, y = 999 })
          end,
        }
      end,
    },
    toggleIcon = fakeToggleIcon(trackers),
    minimapIconRuntime = fakeMinimapIconRuntime(trackers, factory),
    windowCoordinator = fakeCoordinatorModule(trackers),
    sendHandler = { HandleSend = function() end },
    tableUtils = {
      copyState = function(value)
        local copy = {}
        for key, nextValue in pairs(value or {}) do
          copy[key] = nextValue
        end
        return copy
      end,
    },
    presenceCache = { RefreshPresence = function() end },
    fonts = {},
    theme = {
      DEFAULT_PRESET = "wow_default",
      ResolvePreset = function(key)
        return key, true
      end,
    },
    markConversationRead = function() end,
    requestAvailability = function() end,
  }
  return options, accountState, trackers
end

local function spot(x)
  return { anchorPoint = "CENTER", relativePoint = "CENTER", x = x, y = 0 }
end

local function withLayout(fn)
  local saved, savedTimer = _G.EditModeManagerFrame, _G.C_Timer
  local state = { name = "pc", queued = {} }
  _G.EditModeManagerFrame = {
    GetActiveLayoutInfo = function()
      return { layoutName = state.name }
    end,
  }
  _G.C_Timer = {
    After = function(_delay, callback)
      state.queued[#state.queued + 1] = callback
    end,
  }
  local ok, err = pcall(fn, state)
  _G.EditModeManagerFrame, _G.C_Timer = saved, savedTimer
  assert(ok, err)
end

-- The frame the runtime watches layouts with: the one registered for the layout event.
local function findLayoutFrame(factory)
  for _, frame in ipairs(factory.frames or {}) do
    if frame.IsEventRegistered and frame:IsEventRegistered("EDIT_MODE_LAYOUTS_UPDATED") then
      return frame
    end
  end
  return nil
end

local function switchTo(state, frame, name, event)
  state.name = name
  frame:GetScript("OnEvent")(frame, event or "EDIT_MODE_LAYOUTS_UPDATED")
  local queued = state.queued
  state.queued = {}
  for _, callback in ipairs(queued) do
    callback()
  end
end

local function setup(shared, state)
  local characterState = {
    window = spot(1),
    ["window@pc"] = spot(10),
    ["window@laptop"] = spot(20),
    compactWindow = spot(1),
    ["compactWindow@pc"] = spot(10),
    ["compactWindow@laptop"] = spot(20),
    icon = spot(5),
    ["icon@laptop"] = spot(6),
  }
  local options, accountState, trackers = build({}, characterState)
  accountState.settings.shareWidgetPosition = shared
  local created = {}
  local createFrame = options.uiFactory.CreateFrame
  options.uiFactory.CreateFrame = function(...)
    local frame = createFrame(...)
    created[#created + 1] = frame
    return frame
  end
  options.uiFactory.frames = created
  local controller = WindowRuntime.Create(options)
  controller.ensureWindow()
  local frame = findLayoutFrame(options.uiFactory)
  assert(frame, "the runtime watches the layout event")
  state.name = "pc"
  return frame, characterState, trackers, accountState
end

return function()
  local function test_the_runtime_watches_the_layout_events()
    withLayout(function(state)
      local frame = setup(false, state)
      assert(frame:IsEventRegistered("PLAYER_SPECIALIZATION_CHANGED"), "a spec change is watched too")
    end)
  end

  local function test_a_layout_switch_puts_the_window_at_that_layouts_spot()
    withLayout(function(state)
      local frame, _, trackers = setup(false, state)
      local before = #trackers.windowApplied

      switchTo(state, frame, "laptop")

      assert(#trackers.windowApplied == before + 1, "the window is reapplied once")
      assert(trackers.windowApplied[#trackers.windowApplied].x == 20, "with the laptop layout's spot")
    end)
  end

  local function test_a_layout_switch_saves_nothing()
    withLayout(function(state)
      local frame, characterState = setup(false, state)

      switchTo(state, frame, "laptop")

      assert(characterState.icon.x == 5 and characterState["icon@laptop"].x == 6, "the widget's spots are not overwritten")
      assert(characterState["window@laptop"].x == 20 and characterState.window.x == 1, "nor the window's")
      assert(characterState["compactWindow@laptop"].x == 20 and characterState.compactWindow.x == 1, "nor the compact window's")
    end)
  end

  local function test_the_same_layout_moves_nothing()
    withLayout(function(state)
      local frame, _, trackers = setup(false, state)
      local before = #trackers.windowApplied

      switchTo(state, frame, "pc")

      assert(#trackers.windowApplied == before, "an event without a layout change leaves the window where it is")
    end)
  end

  local function test_a_spec_change_that_switches_the_layout_is_followed()
    withLayout(function(state)
      local frame, _, trackers = setup(false, state)

      switchTo(state, frame, "laptop", "PLAYER_SPECIALIZATION_CHANGED")

      assert(trackers.windowApplied[#trackers.windowApplied].x == 20, "the spec change moves the window")
    end)
  end

  local function test_one_shared_spot_ignores_layout_switches()
    withLayout(function(state)
      local frame, _, trackers = setup(true, state)
      local before = #trackers.windowApplied

      switchTo(state, frame, "laptop")

      assert(#trackers.windowApplied == before, "with sharing on the layout does not matter")
    end)
  end

  test_the_runtime_watches_the_layout_events()
  test_a_layout_switch_puts_the_window_at_that_layouts_spot()
  test_a_layout_switch_saves_nothing()
  test_the_same_layout_moves_nothing()
  test_a_spec_change_that_switches_the_layout_is_followed()
  test_one_shared_spot_ignores_layout_switches()
end
