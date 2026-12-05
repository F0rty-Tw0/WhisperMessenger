-- Surfaces.Create with fake icon and minimap runtimes, for the Surfaces tests.
local FakeUI = require("tests.helpers.fake_ui")
local PanelRegistry = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PanelRegistry")
local PositionSlots = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PositionSlots")
local Surfaces = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.Surfaces")
local TableUtils = require("WhisperMessenger.Util.TableUtils")

local function noop() end

local function fakeToggleIcon(calls)
  return {
    Create = function(_uiFactory, iconOptions)
      calls.iconCreates = calls.iconCreates + 1
      calls.iconOptions = iconOptions
      return {
        frame = { SetPoint = noop, Show = noop, Hide = noop },
        setUnreadCount = noop,
        setIncomingPreview = noop,
        refreshTheme = function()
          calls.iconTheme = calls.iconTheme + 1
        end,
      }
    end,
  }
end

local function fakeMinimapIconRuntime(calls)
  return {
    Create = function(minimapOptions)
      calls.minimapCreates = calls.minimapCreates + 1
      calls.minimapOptions = minimapOptions
      return {
        minimapIcon = {
          setShown = noop,
          refreshTheme = function()
            calls.minimapTheme = calls.minimapTheme + 1
          end,
        },
        getLdbObject = function()
          return calls.ldbObject
        end,
      }
    end,
  }
end

local function fakeUiParent(factory)
  local uiParent = factory.CreateFrame("Frame", "UIParent", nil)
  uiParent:Show()
  uiParent.GetCenter = function()
    return 500, 400
  end
  uiParent.GetTop = function()
    return 800
  end
  return uiParent
end

-- Surfaces as Create returns them: no handlers bound yet.
-- extra.factory and extra.buildContacts stand in for the defaults.
local function buildUnbound(settings, extra)
  extra = extra or {}
  local calls = { iconCreates = 0, minimapCreates = 0, iconTheme = 0, minimapTheme = 0, detachedTheme = 0, ldbObject = {} }
  local factory = extra.factory or FakeUI.NewFactory()
  local accountState = { settings = settings }
  local characterState = { window = {}, icon = {} }
  local runtime = { accountState = accountState, panelRegistry = PanelRegistry.New(), store = { conversations = {}, config = {} } }
  local surfaces = Surfaces.Create({
    runtime = runtime,
    accountState = accountState,
    characterState = characterState,
    uiFactory = factory,
    uiParent = fakeUiParent(factory),
    tableUtils = TableUtils,
    positionSlots = PositionSlots.Create({ accountState = accountState, characterState = characterState, tableUtils = TableUtils }),
    toggleIcon = fakeToggleIcon(calls),
    minimapIconRuntime = fakeMinimapIconRuntime(calls),
    buildContacts = extra.buildContacts or function()
      return {}
    end,
    buildLatestIncomingPreview = noop,
  })
  return surfaces, calls, runtime
end

local function build(settings, extra)
  local surfaces, calls, runtime = buildUnbound(settings, extra)
  local handlers = {
    onToggle = noop,
    onOpenPreview = noop,
    onMarkAllRead = noop,
    quickReply = {},
    acknowledgeLatestWidgetPreview = noop,
    refreshWindow = noop,
  }
  surfaces.setHandlers(handlers)
  return surfaces, calls, settings, handlers, runtime
end

return { buildUnbound = buildUnbound, build = build }
